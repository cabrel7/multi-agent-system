#!/bin/bash
# tdd.sh — TDD vérifié mécaniquement : le test RED validé devient la SPÉCIFICATION, verrouillée jusqu'au GREEN.
#   red <test>...   lance ces tests : ils DOIVENT échouer (et exister, sans test sauté) → verrouille leur contenu
#   status          tests verrouillés et état (intact / MODIFIÉ / supprimé)
#   done            tous les tests verrouillés passent, intacts, sans test sauté → retire le verrou (fin du cycle)
#   unlock [test]   POINT DE CONTRÔLE HUMAIN (règle ask) : déverrouille un test (ou tous) quand la spécification change
# Verrou : <projet>/.claude/state/tdd-lock (sha256 <TAB> chemin relatif au projet). Le guard PreToolUse refuse toute
# écriture d'un test verrouillé ; le gate de tests refuse un test verrouillé modifié par un autre moyen.
# Lanceurs : vitest / jest (package.json le plus proche), pest / phpunit (composer.json), pytest (.py).
set -u
nl=$'\n'
# Racine du projet (celle que lisent le guard et le gate) : CLAUDE_PROJECT_DIR > projet du kit (.claude/scripts/ d'un
# projet initialisé, reconnu à .claude/guard-rules.tsv ou workspace.json — jamais ~/.claude) > dépôt git > dossier courant.
SELF_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)
ROOT="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$ROOT" ]; then
  case "$SELF_DIR" in */.claude/scripts) K="${SELF_DIR%/.claude/scripts}"
    { [ -f "$K/.claude/guard-rules.tsv" ] || [ -f "$K/.claude/workspace.json" ]; } && [ "$K" != "$HOME" ] && ROOT="$K" ;; esac
fi
[ -z "$ROOT" ] && ROOT=$(git rev-parse --show-toplevel 2>/dev/null)
[ -z "$ROOT" ] && ROOT="$PWD"
LOCKF="$ROOT/.claude/state/tdd-lock"
strip(){ sed 's/\x1b\[[0-9;]*m//g'; }
hash256(){ if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
relpath(){ # chemin (relatif au dossier courant ou absolu) → relatif à ROOT ; vide si hors projet / introuvable
  local a; [ -e "$1" ] || { echo ""; return; }
  a="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
  case "$a" in "$ROOT"/*) echo "${a#"$ROOT"/}" ;; *) echo "" ;; esac
}
nearest(){ local d; d=$(dirname "$1"); while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$ROOT/$d/$2" ]; do d=$(dirname "$d"); done; [ -f "$ROOT/$d/$2" ] && echo "$d" || echo ""; }
# Lance UN fichier de test (chemin relatif à ROOT) → OUT, RC, RUNNER ; RC=127 = aucun lanceur utilisable.
run_one(){
  local f="$1" pd rel b
  OUT=""; RC=127; RUNNER=""
  case "$f" in
    *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.vue)
      pd=$(nearest "$f" package.json); [ -z "$pd" ] && { OUT="aucun package.json au-dessus de $f"; return; }
      if grep -q '"vitest"' "$ROOT/$pd/package.json"; then RUNNER=vitest; elif grep -qE '"(jest|jest-expo)"' "$ROOT/$pd/package.json"; then RUNNER=jest; fi
      [ -z "$RUNNER" ] && [ -f "$ROOT/package.json" ] && { grep -q '"vitest"' "$ROOT/package.json" && RUNNER=vitest || { grep -qE '"(jest|jest-expo)"' "$ROOT/package.json" && RUNNER=jest; }; }
      [ -z "$RUNNER" ] && { OUT="ni vitest ni jest déclaré pour $pd"; return; }
      b=""; for c in "$ROOT/$pd/node_modules/.bin/$RUNNER" "$ROOT/node_modules/.bin/$RUNNER"; do [ -x "$c" ] && { b="$c"; break; }; done
      [ -z "$b" ] && { OUT="$RUNNER non installé (installe les dépendances de $pd)"; return; }
      if [ "$pd" = "." ]; then rel="$f"; else rel="${f#"$pd"/}"; fi
      if [ "$RUNNER" = "jest" ]; then OUT=$(cd "$ROOT/$pd" && timeout 600 "$b" --ci --runTestsByPath "$rel" </dev/null 2>&1); RC=$?
      else OUT=$(cd "$ROOT/$pd" && timeout 600 "$b" run "$rel" </dev/null 2>&1); RC=$?; fi ;;
    *.php)
      pd=$(nearest "$f" composer.json); [ -z "$pd" ] && { OUT="aucun composer.json au-dessus de $f"; return; }
      for c in vendor/bin/pest vendor/bin/phpunit; do [ -x "$ROOT/$pd/$c" ] && { b="$c"; RUNNER=$(basename "$c"); break; }; done
      [ -z "$RUNNER" ] && { OUT="ni pest ni phpunit dans $pd/vendor/bin (composer install)"; return; }
      if [ "$pd" = "." ]; then rel="$f"; else rel="${f#"$pd"/}"; fi
      OUT=$(cd "$ROOT/$pd" && timeout 600 "$b" "$rel" </dev/null 2>&1); RC=$? ;;
    *.py)
      RUNNER=pytest; command -v pytest >/dev/null 2>&1 || { OUT="pytest introuvable"; RUNNER=""; return; }
      OUT=$(cd "$ROOT" && timeout 600 pytest -q "$f" </dev/null 2>&1); RC=$? ;;
    *) OUT="type de fichier de test non géré : $f" ;;
  esac
  OUT=$(printf '%s' "$OUT" | strip)
}
no_tests(){ printf '%s' "$OUT" | grep -qiE 'no test files found|no test suite found|no tests found|no tests ran|must contain at least one test|collected 0 items|no tests executed' && return 0
  [ "$RUNNER" = "pytest" ] && [ "$RC" -eq 5 ] && return 0; return 1; }
skipped(){ # tests sautés / todo / incomplets dans OUT (vitest, jest, pest « Tests: », phpunit « Skipped: n », pytest)
  { printf '%s' "$OUT" | grep -E '^[[:space:]]*Tests:?[[:space:]]' | grep -oE '[0-9]+ (skipped|todo|incomplete)' | grep -oE '^[0-9]+'
    printf '%s' "$OUT" | grep -oE '(Skipped|Incomplete): [0-9]+' | grep -oE '[0-9]+$'
    [ "$RUNNER" = "pytest" ] && printf '%s' "$OUT" | tail -3 | grep -oE '[0-9]+ (skipped|xfailed)' | grep -oE '^[0-9]+'
  } 2>/dev/null | awk '{s+=$1} END{print s+0}'
}
lock_has(){ [ -f "$LOCKF" ] && cut -f2 "$LOCKF" | grep -qxF -- "$1"; }
lock_del(){ [ -f "$LOCKF" ] || return 0; awk -F'\t' -v p="$1" '$2!=p' "$LOCKF" > "$LOCKF.tmp" && mv "$LOCKF.tmp" "$LOCKF"; [ -s "$LOCKF" ] || rm -f "$LOCKF"; }

cmd="${1:-status}"; shift || true
case "$cmd" in
  red)
    [ $# -gt 0 ] || { echo "usage : tdd.sh red <fichier de test>..." >&2; exit 2; }
    OKS=""; ERR=""
    for a in "$@"; do
      r=$(relpath "$a"); [ -z "$r" ] && { ERR="${ERR}${nl}✗ $a : introuvable ou hors du projet ($ROOT)"; continue; }
      # Statique : un test sauté / todo / .only ne peut pas devenir une spécification (même si le fichier ne s'exécute pas encore).
      SKL=$(grep -nE '(^|[^[:alnum:]_])(it|test|describe)\.(skip|todo|only)([^[:alnum:]_]|$)|(^|[^[:alnum:]_.])x(it|test|describe)[[:space:]]*\(|@pytest\.mark\.(skip|xfail)|->(skip|todo)\(|markTestSkipped|markTestIncomplete' "$ROOT/$r" 2>/dev/null | cut -d: -f1 | paste -sd, -)
      [ -n "$SKL" ] && { ERR="${ERR}${nl}✗ $r : test sauté / todo / only (lignes $SKL) — un RED se prouve avec des tests qui S'EXÉCUTENT tous"; continue; }
      run_one "$r"
      if [ "$RC" -eq 127 ]; then ERR="${ERR}${nl}✗ $r : non lancé — $OUT"; continue; fi
      if no_tests; then ERR="${ERR}${nl}✗ $r : aucun test exécuté (un fichier vide n'est pas un RED)"; continue; fi
      SK=$(skipped); [ "${SK:-0}" -gt 0 ] && { ERR="${ERR}${nl}✗ $r : $SK test(s) sauté(s)/todo — un RED se prouve avec des tests qui S'EXÉCUTENT"; continue; }
      if [ "$RC" -eq 124 ]; then ERR="${ERR}${nl}✗ $r : délai dépassé (600 s) — RED non prouvé"; continue; fi
      if [ "$RC" -eq 0 ]; then ERR="${ERR}${nl}✗ $r : PASSE déjà — ce n'est pas un RED (le test ne vérifie rien de nouveau, ou le code existe déjà)"; continue; fi
      mkdir -p "$(dirname "$LOCKF")"; lock_del "$r"; printf '%s\t%s\n' "$(hash256 "$ROOT/$r")" "$r" >> "$LOCKF"
      OKS="${OKS}${nl}✓ RED vérifié et verrouillé : $r ($RUNNER)${nl}$(printf '%s' "$OUT" | grep -E '(✗|×|FAIL|●|Error|expected|Expected|AssertionError|Failed)' | head -6 | sed 's/^/    /')"
    done
    [ -n "$OKS" ] && printf '%s\n' "${OKS#"$nl"}"
    if [ -n "$ERR" ]; then printf '%s\n' "${ERR#"$nl"}" >&2; exit 1; fi
    echo "→ Implémente le code jusqu'au vert SANS toucher ces tests, puis : bash .claude/scripts/tdd.sh done"
    exit 0 ;;
  status)
    [ -f "$LOCKF" ] || { echo "aucun test verrouillé ($ROOT)"; exit 0; }
    while IFS=$'\t' read -r h p; do
      [ -z "$p" ] && continue
      if [ ! -f "$ROOT/$p" ]; then echo "SUPPRIMÉ  $p"; elif [ "$(hash256 "$ROOT/$p")" = "$h" ]; then echo "intact    $p"; else echo "MODIFIÉ   $p"; fi
    done < "$LOCKF"; exit 0 ;;
  done)
    [ -f "$LOCKF" ] || { echo "aucun test verrouillé : rien à clore"; exit 0; }
    ERR=""; N=0
    while IFS=$'\t' read -r h p; do
      [ -z "$p" ] && continue; N=$((N+1))
      [ -f "$ROOT/$p" ] || { ERR="${ERR}${nl}✗ $p : supprimé"; continue; }
      [ "$(hash256 "$ROOT/$p")" = "$h" ] || { ERR="${ERR}${nl}✗ $p : MODIFIÉ depuis le RED (restaure-le : git checkout -- $p, ou demande unlock)"; continue; }
      run_one "$p"
      if [ "$RC" -eq 127 ]; then ERR="${ERR}${nl}✗ $p : non lancé — $OUT"; continue; fi
      SK=$(skipped); [ "${SK:-0}" -gt 0 ] && { ERR="${ERR}${nl}✗ $p : $SK test(s) sauté(s)/todo — sauté n'est pas réussi"; continue; }
      [ "$RC" -eq 0 ] || ERR="${ERR}${nl}✗ $p : toujours ROUGE${nl}$(printf '%s' "$OUT" | tail -15 | sed 's/^/    /')"
    done < "$LOCKF"
    if [ -n "$ERR" ]; then printf 'GREEN non atteint :%s\n' "$ERR" >&2; exit 1; fi
    rm -f "$LOCKF"; echo "✓ GREEN vérifié : $N test(s) verrouillé(s) passent, intacts. Verrou retiré (refactor possible, tests au vert)."; exit 0 ;;
  unlock)
    [ -f "$LOCKF" ] || { echo "aucun test verrouillé"; exit 0; }
    if [ $# -eq 0 ]; then rm -f "$LOCKF"; echo "verrou TDD retiré (tous les tests)"; exit 0; fi
    for a in "$@"; do r=$(relpath "$a"); [ -z "$r" ] && r="$a"
      if lock_has "$r"; then lock_del "$r"; echo "déverrouillé : $r"; else echo "non verrouillé : $r"; fi; done
    exit 0 ;;
  *) sed -n '2,7p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac
