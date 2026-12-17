#!/bin/bash
# Gate de tests anti « vert menteur » — UN SEUL script (global ET kit projet), dépôt simple comme workspace.
# SubagentStop (frontend/backend/database) : périmètre = fichiers ÉCRITS par l'agent (son journal) + contrôle de zone ;
# Stop (thread principal, incrémental ; GATE_MAIN=0 désactive) : git diff ∪ indexé ∪ non suivi, hors .claude/.
# Lit .claude/workspace.json si présent (plusieurs dépôts git indépendants sous un dossier SANS .git) ; sinon le dossier
# du projet = UN dépôt. Chaque dépôt : `git -C <dépôt>`. Tests liés PAR PAQUET (jamais toute la suite) ; sauté/todo = échec ;
# migrations ; alignement Expo ; tests verrouillés (tdd.sh) et zones ; formatage groupé (prettier/biome du projet).
# Un outil/une dépendance manquant(e) (vendor/, node_modules/, runner) est SIGNALÉ (« tests non lancés : … »),
# jamais passé sous silence. Un test SAUTÉ n'est PAS réussi. Anti-boucle : stop_hook_active.
INPUT=$(cat)
if ! command -v jq >/dev/null 2>&1; then
  printf '%s' "$INPUT" | grep -qE '"(agent_type|subagent_type)" *: *"(frontend|backend|database)"' \
    && printf '%s\n' '{"systemMessage":"Gate tests : jq absent — AUCUN test lancé (installe jq : apt-get install jq)."}'
  exit 0
fi
EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // empty')
AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // empty')
LOOP=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false')
if [ "$EVENT" = "Stop" ]; then
  [ "${GATE_MAIN:-1}" = "0" ] && exit 0
  BG=$(printf '%s' "$INPUT" | jq -r '(.background_tasks // []) | if type=="array" or type=="object" then length else 0 end' 2>/dev/null)
  [ "${BG:-0}" -gt 0 ] && exit 0   # agents encore en cours : leurs fichiers sont en chantier
  AGENT=main
fi
case "$AGENT" in frontend|backend|database|main) ;; *) exit 0 ;; esac
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; cd "$DIR" 2>/dev/null || exit 0
if ! command -v git >/dev/null 2>&1; then
  printf '%s\n' '{"systemMessage":"Gate tests : git absent — AUCUN test lancé."}'; exit 0
fi
nl=$'\n'; NOTES=""; FAIL=""; SKIPS=""; ANY=0; TIMEOUTS=""; LOCKED=""; RAN=""
note(){ NOTES="${NOTES}${nl}- $1"; }
strip(){ sed 's/\x1b\[[0-9;]*m//g'; }

WS=".claude/workspace.json"; REPOS=""
if [ -f "$WS" ]; then
  REPOS=$(jq -r '.repos[]? | [.name, .path] | join("|")' "$WS" 2>/dev/null)
  [ -z "$REPOS" ] && note "workspace.json illisible ou sans dépôt — relance init-project.sh --sync"
else REPOS="$(basename "$DIR")|."; fi
wsget(){ [ -f "$WS" ] && jq -r --arg n "$1" "$2" "$WS" 2>/dev/null; }

# Portée : fichiers réellement écrits par l'agent (journal), sinon git de CHAQUE dépôt.
AGENT_ID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty')
TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
ATP=$(printf '%s' "$INPUT" | jq -r '.agent_transcript_path // empty')
[ -z "$ATP" ] && [ -n "$AGENT_ID" ] && [ -n "$TRANSCRIPT" ] && ATP="${TRANSCRIPT%.jsonl}/subagents/agent-${AGENT_ID}.jsonl"
SCOPE="git"; WRITTEN=""
if [ "$AGENT" != "main" ] && [ -n "$ATP" ] && [ -f "$ATP" ]; then
  SCOPE="agent"
  WRITTEN=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="MultiEdit" or .name=="NotebookEdit")) | (.input.file_path // .input.notebook_path // empty)' "$ATP" 2>/dev/null | sort -u)
fi

# Verrou non bloquant + durée bornée (jamais deux lanceurs simultanés ; dépassement = information, pas échec).
BASE=$(basename "$DIR")
# Verrou : VITEST_LOCK (environnement) ou `env.VITEST_LOCK` du `.claude/settings.json` du projet, sinon /tmp/<projet>-vitest.lock.
PROJ_LOCK=$(jq -r '.env.VITEST_LOCK // empty' "$DIR/.claude/settings.json" 2>/dev/null)
LOCK="${VITEST_LOCK:-${PROJ_LOCK:-/tmp/${BASE}-vitest.lock}}"; GATE_TIMEOUT="${GATE_TIMEOUT:-300}"
PENDING="${GATE_PENDING:-/tmp/${BASE}-gate-pending.txt}"   # fichiers non testés faute de verrou, à lancer par le thread principal
gate_run(){ if command -v flock >/dev/null 2>&1; then flock -n -E 99 "$LOCK" timeout "$GATE_TIMEOUT" "$@" </dev/null; else timeout "$GATE_TIMEOUT" "$@" </dev/null; fi; }
chlist(){ # $1 = dépôt (abs) → fichiers du périmètre, relatifs au dépôt (hors .claude/, fichiers existants seulement)
  if [ "$SCOPE" = "agent" ]; then
    printf '%s\n' "$WRITTEN" | while IFS= read -r f; do case "$f" in "$1"/*) r="${f#"$1"/}"; [ -f "$1/$r" ] && printf '%s\n' "$r" ;; esac; done
  else
    { git -C "$1" diff --name-only --relative; git -C "$1" diff --name-only --relative --staged; git -C "$1" ls-files --others --exclude-standard; } 2>/dev/null \
      | grep -v '^\.claude/' | sort -u | while IFS= read -r f; do [ -f "$1/$f" ] && printf '%s\n' "$f"; done
  fi
}
has_pcfg(){ local c; for c in "$1"/.prettierrc* "$1"/prettier.config.*; do [ -e "$c" ] && return 0; done; return 1; }  # config prettier présente
fmt_batch(){ # $1 = dépôt (abs) · $2 = fichiers (relatifs) → prettier/biome du paquet le plus proche, une fois par paquet
  [ "${GATE_FORMAT:-1}" = "0" ] && return 0
  local f d k t FL; unset FG; declare -A FG
  while IFS= read -r f; do
    case "$f" in *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.vue|*.css|*.scss|*.json|*.md) ;; *) continue ;; esac
    d=$(dirname "$f")
    while :; do
      if [ -x "$1/$d/node_modules/.bin/biome" ] && ls "$1/$d"/biome.json* >/dev/null 2>&1; then FG["biome|$d"]="${FG["biome|$d"]:-} $f"; break; fi
      if [ -x "$1/$d/node_modules/.bin/prettier" ] && { has_pcfg "$1/$d" || grep -q '"prettier"' "$1/$d/package.json" 2>/dev/null; }; then FG["prettier|$d"]="${FG["prettier|$d"]:-} $f"; break; fi
      { [ "$d" = "." ] || [ "$d" = "/" ]; } && break; d=$(dirname "$d")
    done
  done <<< "$2"
  for k in "${!FG[@]}"; do
    t="${k%%|*}"; d="${k#*|}"; FL=""; for f in ${FG[$k]}; do if [ "$d" = "." ]; then FL="$FL $f"; else FL="$FL ${f#"$d"/}"; fi; done
    if [ "$t" = "biome" ]; then ( cd "$1/$d" && timeout 60 node_modules/.bin/biome format --write --no-errors-on-unmatched $FL >/dev/null 2>&1 ) || true
    else ( cd "$1/$d" && timeout 60 node_modules/.bin/prettier --cache --write --ignore-unknown $FL >/dev/null 2>&1 ) || true; fi
  done
  return 0
}

# ── Tests verrouillés (tdd.sh red, chemins relatifs à la racine du projet) : aucune modification, même via Bash ──
hash256(){ if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
if [ -f ".claude/state/tdd-lock" ]; then
  TL=""
  while IFS=$'\t' read -r h p; do
    case "$h" in ''|'#'*) continue ;; esac
    if [ ! -f "$p" ]; then TL="$TL $p(supprimé)"; elif [ "$(hash256 "$p")" != "$h" ]; then TL="$TL $p"; fi
  done < ".claude/state/tdd-lock"
  [ -n "$TL" ] && FAIL="${FAIL}${nl}=== TEST VERROUILLÉ MODIFIÉ :$TL ===${nl}Le test RED validé est la spécification : restaure-le et corrige le CODE. Changement voulu = déverrouillage humain : bash .claude/scripts/tdd.sh unlock <fichier>."
fi
# ── Zones (travail parallèle) : .claude/state/zones.tsv = agent<TAB>préfixe,préfixe (relatifs à la racine du projet) ──
if [ "$SCOPE" = "agent" ] && [ -f ".claude/state/zones.tsv" ] && [ -n "$WRITTEN" ]; then
  ZN=$(awk -F'\t' -v a="$AGENT" '$1==a {print $2}' ".claude/state/zones.tsv" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$')
  if [ -n "$ZN" ]; then
    OUTZ=$(printf '%s\n' "$WRITTEN" | while IFS= read -r f; do [ -z "$f" ] && continue; r="${f#"$DIR"/}"; ok=0; while IFS= read -r p; do case "$r" in "$p"*) ok=1; break ;; esac; done <<< "$ZN"; [ "$ok" -eq 0 ] && printf ' %s' "$r"; done)
    [ -n "$OUTZ" ] && FAIL="${FAIL}${nl}=== HORS ZONE ($AGENT, zone : $(printf '%s' "$ZN" | paste -sd, -)) :$OUTZ ===${nl}Un autre agent travaille en parallèle : annule ces écritures ou signale le besoin au thread principal."
  fi
fi

# ── Pré-passage : formatage groupé par dépôt ; thread principal = signature incrémentale (rien de changé → rien ne tourne) ──
# Formatage : seulement les fichiers écrits par Claude (agent : son journal ; thread principal : Write/Edit de la session).
MAINW=""
if [ "$AGENT" = "main" ] && [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
  MAINW=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="MultiEdit")) | (.input.file_path // empty)' "$TRANSCRIPT" 2>/dev/null | sort -u)
fi
SIGSRC=""
while IFS='|' read -r NAME RP; do
  [ -z "$NAME" ] && continue
  RA="$DIR/$RP"; [ "$RP" = "." ] && RA="$DIR"
  git -C "$RA" rev-parse --git-dir >/dev/null 2>&1 || continue
  CH=$(chlist "$RA"); [ -z "$CH" ] && continue
  if [ "$AGENT" != "main" ]; then fmt_batch "$RA" "$CH"
  elif [ -n "$MAINW" ]; then
    FM=$(printf '%s\n' "$MAINW" | while IFS= read -r f; do case "$f" in "$RA"/*) printf '%s\n' "${f#"$RA"/}" ;; esac; done | grep -xF -f <(printf '%s\n' "$CH") || true)
    [ -n "$FM" ] && fmt_batch "$RA" "$FM"
  fi
  [ "$AGENT" = "main" ] && SIGSRC="${SIGSRC}$(cd "$RA" && printf '%s\n' "$CH" | while IFS= read -r f; do cksum "$f" 2>/dev/null; done | sed "s|^|$NAME |")${nl}"
done <<< "$REPOS"
SIGF=""
if [ "$AGENT" = "main" ]; then
  [ -z "$SIGSRC" ] && [ -z "$FAIL" ] && exit 0
  [ "$(printf '%s' "$SIGSRC" | grep -c .)" -gt "${GATE_MAIN_MAX:-300}" ] && exit 0   # pas le diff d'une feature
  SIGF="${TMPDIR:-/tmp}/claude-gate-$(printf '%s' "$DIR" | cksum | cut -d' ' -f1).sig"
  SIG=$(printf '%s%s' "$SIGSRC" "$FAIL" | cksum | cut -d' ' -f1)
  OLD_SIG=""; OLD_ST=""; [ -f "$SIGF" ] && read -r OLD_SIG OLD_ST < "$SIGF"
  if [ "$SIG" = "$OLD_SIG" ]; then
    [ "$OLD_ST" = "fail" ] && [ "$LOOP" = "true" ] && jq -cn '{systemMessage:"Gate : échec toujours présent (rien n a changé depuis le signalement) — à toi de trancher."}'
    exit 0
  fi
fi
nearest(){ # $1 dépôt abs · $2 fichier relatif · $3 manifeste → dossier (relatif au dépôt) du manifeste le plus proche
  local d; d=$(dirname "$2")
  while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$1/$d/$3" ]; do d=$(dirname "$d"); done
  [ -f "$1/$d/$3" ] && echo "$d" || echo "."
}
record(){ # $1 libellé · $2 sortie · $3 code retour · $4 clé (dossier)
  local SK
  [ "$3" -eq 0 ] && RAN="${RAN} $1:$4"
  if [ "$3" -eq 99 ]; then LOCKED="${LOCKED} $4"
  elif [ "$3" -eq 124 ]; then TIMEOUTS="${TIMEOUTS} $4"
  elif [ "$3" -ne 0 ]; then FAIL="${FAIL}${nl}=== $1 $4 (échec) ===${nl}$(printf '%s' "$2" | strip | tail -25)"; fi
  SK=$(printf '%s' "$2" | strip | grep -E '^[[:space:]]*Tests:?[[:space:]]' | grep -oE '[0-9]+ (skipped|todo)' | grep -oE '^[0-9]+' | awk '{s+=$1} END{print s+0}')
  [ -n "$SK" ] && [ "$SK" -gt 0 ] && SKIPS="$SKIPS $4:$SK"
  return 0
}

while IFS='|' read -r NAME RP; do
  [ -z "$NAME" ] && continue
  RA="$DIR/$RP"; RPL="$RP"; [ "$RP" = "." ] && { RA="$DIR"; RPL="$NAME"; }
  if ! git -C "$RA" rev-parse --git-dir >/dev/null 2>&1; then note "$NAME : '$RP' n'est pas un dépôt git — diff non calculable, tests non lancés"; continue; fi
  CH=$(chlist "$RA")
  [ -z "$CH" ] && continue
  ANY=1
  unset JSF PHPF; declare -A JSF PHPF
  while IFS= read -r f; do
    case "$f" in
      *.ts|*.tsx|*.js|*.jsx|*.vue) d=$(nearest "$RA" "$f" package.json); if [ "$d" = "." ]; then JSF[$d]="${JSF[$d]:-} $f"; else JSF[$d]="${JSF[$d]:-} ${f#"$d"/}"; fi ;;
      *.php) d=$(nearest "$RA" "$f" composer.json); PHPF[$d]=1 ;;
    esac
  done <<< "$CH"

  # ── JS/TS : runner déclaré dans workspace.json (tests.js) sinon détecté dans le package.json ──
  for pd in "${!JSF[@]}"; do
    REL="${JSF[$pd]}"; PA="$RA/$pd"; KEY="$NAME"; [ "$pd" != "." ] && KEY="$NAME/$pd"
    if [ ! -f "$PA/package.json" ]; then note "$KEY : fichier JS/TS modifié hors de tout package.json — tests non lancés"; continue; fi
    RUN=$(wsget "$NAME" '.repos[]? | select(.name==$n) | .tests.js // ""')
    if [ -z "$RUN" ]; then
      if grep -q '"vitest"' "$PA/package.json" 2>/dev/null; then RUN="vitest"; elif grep -q '"jest"' "$PA/package.json" 2>/dev/null; then RUN="jest"; fi
    fi
    if [ -z "$RUN" ]; then note "$KEY : aucun runner de test (vitest/jest) déclaré — rien lancé pour $(echo $REL | wc -w) fichier(s) JS/TS"; continue; fi
    BIN=""; for b in "$PA/node_modules/.bin/$RUN" "$RA/node_modules/.bin/$RUN"; do [ -x "$b" ] && { BIN="$b"; break; }; done
    if [ -z "$BIN" ]; then
      PM=$(wsget "$NAME" '[.repos[]? | select(.name==$n) | .package_managers[]? | select(. != "composer" and . != "pip")][0] // "npm"'); [ -z "$PM" ] && PM="npm"
      note "$KEY : tests $RUN non lancés : $PM install requis dans $RPL"; continue
    fi
    if [ "$RUN" = "jest" ]; then OUT=$( cd "$PA" && gate_run "$BIN" --findRelatedTests --passWithNoTests --ci $REL 2>&1 ); RC=$?
    else OUT=$( cd "$PA" && gate_run "$BIN" related --run --passWithNoTests $REL 2>&1 ); RC=$?; fi
    [ "$RC" -eq 99 ] && { printf '# %s agent=%s\n' "$(date -Is)" "$AGENT"; printf '%s/%s\n' "$RPL" "$KEY"; printf '%s\n' $REL; } >> "$PENDING"
    record "$(echo "$RUN" | tr a-z A-Z)" "$OUT" "$RC" "$KEY"
  done

  # ── PHP : Pest/PHPUnit du projet composer le plus proche ──
  for pd in "${!PHPF[@]}"; do
    PA="$RA/$pd"; KEY="$NAME"; [ "$pd" != "." ] && KEY="$NAME/$pd"
    if [ ! -f "$PA/composer.json" ]; then note "$KEY : fichier PHP modifié hors de tout composer.json — tests non lancés"; continue; fi
    DECL=$(wsget "$NAME" '.repos[]? | select(.name==$n) | .tests.php // ""')
    BIN=""; for c in $DECL vendor/bin/pest vendor/bin/phpunit; do [ -x "$PA/$c" ] && { BIN="$c"; break; }; done
    if [ -z "$BIN" ]; then
      if [ ! -d "$PA/vendor" ]; then note "$KEY : tests PHP non lancés : composer install requis dans $RPL$([ "$pd" != "." ] && echo "/$pd")"
      else note "$KEY : tests PHP non lancés : ni pest ni phpunit dans vendor/bin (composer install --dev requis dans $RPL)"; fi
      continue
    fi
    case "$BIN" in *pest) PA_ARGS="--compact" ;; *) PA_ARGS="" ;; esac
    OUT=$( cd "$PA" && gate_run "$BIN" $PA_ARGS 2>&1 ); RC=$?
    record "$(basename "$BIN" | tr a-z A-Z)" "$OUT" "$RC" "$KEY"
  done

  # ── Expo : dépendances alignées sur le SDK (seulement si package.json / app.json / app.config a changé) ──
  for ed in $(printf '%s\n' "$CH" | grep -E '(^|/)(package\.json|app\.json|app\.config\.(js|ts))$' | while IFS= read -r f; do dirname "$f"; done | sort -u); do
    [ -f "$RA/$ed/package.json" ] && grep -qE '"expo"[[:space:]]*:' "$RA/$ed/package.json" || continue
    EB=""; for b in "$RA/$ed/node_modules/.bin/expo" "$RA/node_modules/.bin/expo"; do [ -x "$b" ] && { EB="$b"; break; }; done
    if [ -z "$EB" ]; then note "$NAME/$ed : alignement Expo non vérifié (dépendances non installées)"; continue; fi
    OUT=$( cd "$RA/$ed" && timeout 120 "$EB" install --check </dev/null 2>&1 ); RC=$?
    if [ "$RC" -eq 0 ]; then :
    elif [ "$RC" -eq 124 ] || printf '%s' "$OUT" | grep -qiE 'ENOTFOUND|ECONN|EAI_AGAIN|fetch failed|network|offline|timed out'; then
      note "$NAME/$ed : alignement Expo non vérifié (réseau indisponible)"
    else FAIL="${FAIL}${nl}=== EXPO $NAME/$ed : dépendances non alignées sur le SDK → npx expo install --fix ===${nl}$(printf '%s' "$OUT" | strip | tail -15)"; fi
  done

  # ── Migrations : .sql (migrate:up/down) et migrations Laravel (méthode down) ──
  if [ "$AGENT" = "database" ] || printf '%s\n' "$CH" | grep -qiE '(migrat|/db/|\.sql$|schema\.(ts|prisma))'; then
    SQLCH=0
    for m in $(printf '%s\n' "$CH" | grep -E '\.sql$' || true); do
      [ -f "$RA/$m" ] || continue
      [ -f "$(dirname "$RA/$m")/meta/_journal.json" ] && continue
      SQLCH=1
      grep -q '^-- migrate:up'   "$RA/$m" 2>/dev/null || FAIL="${FAIL}${nl}=== MIGRATION $NAME/$m : '-- migrate:up' manquant ==="
      grep -q '^-- migrate:down' "$RA/$m" 2>/dev/null || FAIL="${FAIL}${nl}=== MIGRATION $NAME/$m : '-- migrate:down' manquant (migration NON réversible) ==="
      command -v squawk >/dev/null 2>&1 && { OUT=$(squawk "$RA/$m" 2>&1) || FAIL="${FAIL}${nl}=== SQUAWK $NAME/$m ===${nl}$(printf '%s' "$OUT" | strip | tail -15)"; }
    done
    for m in $(printf '%s\n' "$CH" | grep -E '(^|/)database/migrations/.*\.php$' || true); do
      [ -f "$RA/$m" ] || continue
      grep -qE 'function[[:space:]]+down[[:space:]]*\(' "$RA/$m" 2>/dev/null || FAIL="${FAIL}${nl}=== MIGRATION $NAME/$m : méthode down() manquante (migration NON réversible) ==="
    done
    if [ "$SQLCH" -eq 1 ] && [ -n "${DATABASE_URL:-}" ] && command -v dbmate >/dev/null 2>&1; then
      OUT=$( cd "$RA" && { dbmate up && dbmate down && dbmate up; } 2>&1 ) || FAIL="${FAIL}${nl}=== DBMATE $NAME up→down→up (réversibilité non prouvée) ===${nl}$(printf '%s' "$OUT" | strip | tail -20)"
    fi
  fi
done <<< "$REPOS"

# ── Verdict (jamais de silence quand un changement a été détecté) ──
[ "$ANY" -eq 0 ] && [ -z "$NOTES" ] && [ -z "$FAIL" ] && exit 0
[ -n "$LOCKED" ] && note "un autre lanceur de tests tourne (verrou $LOCK) : non lancés pour$LOCKED — fichiers mis en file : $PENDING (à lancer par le thread principal)"
[ -n "$TIMEOUTS" ] && note "tests non conclus en ${GATE_TIMEOUT}s pour$TIMEOUTS (pas un échec : à lancer par le thread principal)"
[ -n "$SKIPS" ] && FAIL="${FAIL}${nl}=== TESTS SAUTÉS (un test sauté n'est PAS réussi) :$SKIPS ==="
if [ -n "$FAIL" ]; then
  if [ "$LOOP" = "true" ]; then
    jq -cn --arg m "Gate : échec PERSISTANT après une 1ʳᵉ correction — je n'arrête plus la boucle, à toi de trancher.$(printf '%s' "$FAIL${NOTES:+${nl}Notes :$NOTES}" | tail -c 2500)" '{systemMessage:$m}'
  else
    jq -cn --arg r "Périmètre en ÉCHEC — ne marque pas terminé, corrige puis relance.$(printf '%s' "$FAIL${NOTES:+${nl}Notes :$NOTES}" | tail -c 3000)" '{decision:"block",reason:$r}'
  fi
elif [ -n "$NOTES" ] || { [ -n "$RAN" ] && [ "$AGENT" != "main" ]; }; then
  jq -cn --arg m "Gate tests (info, non bloquant) :${RAN:+ OK —$RAN}$NOTES" '{systemMessage:$m}'
fi
# Thread principal : mémorise l'état signalé (sauf tests non lancés faute de verrou : on retentera au prochain Stop).
[ -n "$SIGF" ] && [ -z "$LOCKED" ] && { printf '%s %s\n' "$SIG" "$([ -n "$FAIL" ] && echo fail || echo ok)" 2>/dev/null > "$SIGF" || true; }
exit 0
