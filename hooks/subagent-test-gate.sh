#!/bin/bash
# Gate de tests anti « vert menteur » — deux déclencheurs :
#  • SubagentStop (frontend/backend/database) : périmètre = fichiers ÉCRITS par l'agent (son journal) + contrôle de zone ;
#  • Stop (thread principal, v5.4) : périmètre = git diff ∪ indexé ∪ non suivi (hors .claude/). Incrémental : rien ne
#    tourne si rien n'a changé depuis le dernier passage, un même état n'est signalé qu'une fois. GATE_MAIN=0 désactive.
# Relance UNIQUEMENT les tests liés, PAR PAQUET (jamais toute la suite). Sauté/todo = échec. Migrations. Tests verrouillés
# par tdd.sh (spécification RED validée) : toute modification = échec. Formatage groupé (prettier/biome du projet).
INPUT=$(cat)
nl=$'\n'
EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // empty')
AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // empty')
LOOP=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false')
if [ "$EVENT" = "Stop" ]; then
  [ "${GATE_MAIN:-1}" = "0" ] && exit 0
  # Agents encore en cours en arrière-plan : leurs fichiers sont en chantier (leur propre gate les vérifiera) → on attend le prochain Stop.
  BG=$(printf '%s' "$INPUT" | jq -r '(.background_tasks // []) | if type=="array" or type=="object" then length else 0 end' 2>/dev/null)
  [ "${BG:-0}" -gt 0 ] && exit 0
  AGENT=main
fi
case "$AGENT" in frontend|backend|database|main) ;; *) exit 0 ;; esac
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; cd "$DIR" 2>/dev/null || exit 0
# Workspace (dossier SANS .git, plusieurs dépôts) : `git diff` à la racine ne verrait rien → on délègue au gate du projet
# (kit v5.3+), qui lit .claude/workspace.json et traite chaque dépôt avec `git -C`. Jamais de silence : s'il manque, on le dit.
if [ -f ".claude/workspace.json" ]; then
  if [ -f ".claude/hooks/subagent-test-gate.sh" ]; then printf '%s' "$INPUT" | CLAUDE_GATE_DELEGATE=1 bash ".claude/hooks/subagent-test-gate.sh"; exit 0; fi
  [ "$AGENT" = "main" ] && exit 0
  printf '%s\n' '{"systemMessage":"Gate tests : workspace sans .claude/hooks/subagent-test-gate.sh — AUCUN test lancé (relance init-project.sh --sync)."}'; exit 0
fi
command -v git >/dev/null 2>&1 || exit 0
CHANGED=""; SCOPE=""; FAIL=""; SKIPS=""; INFO=""
if [ "$AGENT" != "main" ]; then
  # Portée : les fichiers réellement ÉCRITS par cet agent (Write/Edit dans son journal), pas tout l'arbre modifié.
  # Repli (champ absent, journal introuvable) : `git diff`, comme avant.
  AGENT_ID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty')
  TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
  ATP=$(printf '%s' "$INPUT" | jq -r '.agent_transcript_path // empty')
  [ -z "$ATP" ] && [ -n "$AGENT_ID" ] && [ -n "$TRANSCRIPT" ] && ATP="${TRANSCRIPT%.jsonl}/subagents/agent-${AGENT_ID}.jsonl"
  if [ -n "$ATP" ] && [ -f "$ATP" ]; then
    CHANGED=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="MultiEdit" or .name=="NotebookEdit")) | (.input.file_path // .input.notebook_path // empty)' "$ATP" 2>/dev/null \
      | sort -u | while IFS= read -r f; do r="${f#"$DIR"/}"; [ -f "$r" ] && printf '%s\n' "$r"; done)
    SCOPE="agent"
  fi
fi
if [ -z "$CHANGED" ] && [ "$SCOPE" != "agent" ]; then
  CHANGED=$( { git diff --name-only --relative; git diff --name-only --relative --staged; git ls-files --others --exclude-standard; } 2>/dev/null \
    | grep -v '^\.claude/' | sort -u | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done ); SCOPE="git"
fi
# Thread principal : un arbre avec des centaines de fichiers modifiés n'est pas le diff d'une feature (dossier non
# initialisé, import massif) → on ne relance rien ici (GATE_MAIN_MAX, 300 par défaut) ; les gates d'agents restent actifs.
[ "$AGENT" = "main" ] && [ "$(printf '%s\n' "$CHANGED" | grep -c .)" -gt "${GATE_MAIN_MAX:-300}" ] && exit 0

# ── Tests verrouillés (tdd.sh red) : le test RED validé est la spécification → aucune modification, même via Bash ──
hash256(){ if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
if [ -f ".claude/state/tdd-lock" ]; then
  TL=""
  while IFS=$'\t' read -r h p; do
    case "$h" in ''|'#'*) continue ;; esac
    if [ ! -f "$p" ]; then TL="$TL $p(supprimé)"; elif [ "$(hash256 "$p")" != "$h" ]; then TL="$TL $p"; fi
  done < ".claude/state/tdd-lock"
  [ -n "$TL" ] && FAIL="${FAIL}${nl}=== TEST VERROUILLÉ MODIFIÉ :$TL ===${nl}Le test RED validé est la spécification : restaure-le (git checkout -- <fichier>) et corrige le CODE. Changement de spécification voulu = déverrouillage humain : bash .claude/scripts/tdd.sh unlock <fichier>."
fi

# ── Zones (travail parallèle) : .claude/state/zones.tsv = agent<TAB>préfixe,préfixe — un agent n'écrit que dans sa zone ──
if [ "$SCOPE" = "agent" ] && [ -f ".claude/state/zones.tsv" ] && [ -n "$CHANGED" ]; then
  ZN=$(awk -F'\t' -v a="$AGENT" '$1==a {print $2}' ".claude/state/zones.tsv" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$')
  if [ -n "$ZN" ]; then
    OUTZ=$(printf '%s\n' "$CHANGED" | while IFS= read -r f; do ok=0; while IFS= read -r p; do case "$f" in "$p"*) ok=1; break ;; esac; done <<< "$ZN"; [ "$ok" -eq 0 ] && printf ' %s' "$f"; done)
    [ -n "$OUTZ" ] && FAIL="${FAIL}${nl}=== HORS ZONE ($AGENT, zone : $(printf '%s' "$ZN" | paste -sd, -)) :$OUTZ ===${nl}Un autre agent travaille en parallèle : annule ces écritures ou signale le besoin au thread principal (contrat à faire évoluer)."
  fi
fi
[ -z "$CHANGED" ] && [ -z "$FAIL" ] && exit 0

# ── Formatage groupé, une fois par paquet (remplace le formatage à chaque écriture : moins de lancements, même résultat) ──
# Seulement les fichiers écrits par Claude : agent = son journal ; thread principal = Write/Edit de la session
# (journal principal) — jamais tes propres modifications manuelles.
FMTLIST="$CHANGED"
if [ "$AGENT" = "main" ]; then
  FMTLIST=""; TP=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
  if [ -n "$TP" ] && [ -f "$TP" ] && [ -n "$CHANGED" ]; then
    MW=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="MultiEdit")) | (.input.file_path // empty)' "$TP" 2>/dev/null \
      | sort -u | while IFS= read -r f; do printf '%s\n' "${f#"$DIR"/}"; done)
    [ -n "$MW" ] && FMTLIST=$(printf '%s\n' "$CHANGED" | grep -xF -f <(printf '%s\n' "$MW") || true)
  fi
fi
has_pcfg(){ local c; for c in "$1"/.prettierrc* "$1"/prettier.config.*; do [ -e "$c" ] && return 0; done; return 1; }  # config prettier présente
if [ "${GATE_FORMAT:-1}" != "0" ] && [ -n "$FMTLIST" ]; then
  unset FG; declare -A FG
  while IFS= read -r f; do
    case "$f" in *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.vue|*.css|*.scss|*.json|*.md) ;; *) continue ;; esac
    d=$(dirname "$f")
    while :; do
      if [ -x "$d/node_modules/.bin/biome" ] && ls "$d"/biome.json* >/dev/null 2>&1; then FG["biome|$d"]="${FG["biome|$d"]:-} ${f#./}"; break; fi
      if [ -x "$d/node_modules/.bin/prettier" ] && { has_pcfg "$d" || grep -q '"prettier"' "$d/package.json" 2>/dev/null; }; then FG["prettier|$d"]="${FG["prettier|$d"]:-} ${f#./}"; break; fi
      [ "$d" = "." ] || [ "$d" = "/" ] && break; d=$(dirname "$d")
    done
  done <<< "$FMTLIST"
  for k in "${!FG[@]}"; do
    t="${k%%|*}"; d="${k#*|}"; FL=""; for f in ${FG[$k]}; do if [ "$d" = "." ]; then FL="$FL $f"; else FL="$FL ${f#"$d"/}"; fi; done
    if [ "$t" = "biome" ]; then ( cd "$d" && timeout 60 node_modules/.bin/biome format --write --no-errors-on-unmatched $FL >/dev/null 2>&1 ) || true
    else ( cd "$d" && timeout 60 node_modules/.bin/prettier --cache --write --ignore-unknown $FL >/dev/null 2>&1 ) || true; fi
  done
fi

# ── Thread principal : signature incrémentale (contenu des fichiers du périmètre + état des verrous) ──
SIGF=""
if [ "$AGENT" = "main" ]; then
  SIGF="${TMPDIR:-/tmp}/claude-gate-$(printf '%s' "$DIR" | cksum | cut -d' ' -f1).sig"
  SIG=$( { printf '%s\n' "$CHANGED" | while IFS= read -r f; do [ -n "$f" ] && cksum "$f" 2>/dev/null; done; printf '%s' "$FAIL"; } | cksum | cut -d' ' -f1)
  OLD_SIG=""; OLD_ST=""; [ -f "$SIGF" ] && read -r OLD_SIG OLD_ST < "$SIGF"
  if [ "$SIG" = "$OLD_SIG" ]; then
    [ "$OLD_ST" = "fail" ] && [ "$LOOP" = "true" ] && jq -cn '{systemMessage:"Gate : échec toujours présent (rien n a changé depuis le signalement) — à toi de trancher."}'
    exit 0
  fi
fi
strip(){ sed 's/\x1b\[[0-9;]*m//g'; }

# Garde-fous d'exécution (évite les faux rouges d'une base partagée et les attentes interminables) :
# - verrou unique par projet : jamais deux vitest simultanés ; un verrou déjà pris = on n'attend pas, on saute (le thread
#   principal ou le tester lance la vérification complète) ;
# - la portée est réduite aux fichiers de l'agent : le lot lié reste petit, les tests d'intégration liés sont donc lancés aussi ;
# - verrou pris => les fichiers vont dans une file d'attente (PENDING) que le thread principal vérifie ;
# - durée bornée ; dépassement = « non conclu » (information), jamais un échec.
BASE=$(basename "$DIR")
# Verrou : VITEST_LOCK (environnement) ou `env.VITEST_LOCK` du `.claude/settings.json` du projet, sinon /tmp/<projet>-vitest.lock.
PROJ_LOCK=$(jq -r '.env.VITEST_LOCK // empty' "$DIR/.claude/settings.json" 2>/dev/null)
LOCK="${VITEST_LOCK:-${PROJ_LOCK:-/tmp/${BASE}-vitest.lock}}"
GATE_TIMEOUT="${GATE_TIMEOUT:-300}"
PROJ_ARGS=""
PENDING="${GATE_PENDING:-/tmp/${BASE}-gate-pending.txt}"
# Lancement protégé : flock non bloquant (code 99 si pris) + timeout.
gate_run(){ if command -v flock >/dev/null 2>&1; then flock -n -E 99 "$LOCK" timeout "$GATE_TIMEOUT" "$@"; else timeout "$GATE_TIMEOUT" "$@"; fi; }

# ── JS/TS : vitest related PAR PAQUET modifié ──
JSF=$(printf '%s\n' "$CHANGED" | grep -E '\.(ts|tsx|js|jsx|vue)$' || true)
if [ -n "$JSF" ]; then
  PAIRS=""
  for f in $JSF; do
    d=$(dirname "$f")
    while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$d/package.json" ]; do d=$(dirname "$d"); done
    [ -f "$d/package.json" ] || d="."
    if [ "$d" = "." ]; then PAIRS="${PAIRS}.::${f}"$'\n'; else PAIRS="${PAIRS}${d}::${f#$d/}"$'\n'; fi
  done
  for pd in $(printf '%s' "$PAIRS" | sed 's/::.*//' | sort -u); do
    REL=""; while IFS= read -r pr; do [ -z "$pr" ] && continue; [ "${pr%%::*}" = "$pd" ] && REL="$REL ${pr#*::}"; done <<< "$PAIRS"
    [ -z "$REL" ] && continue
    # Lanceur : vitest ou jest (React Native / Expo) selon le package.json du paquet, sinon celui de la racine ;
    # binaire du paquet ou de la racine (monorepo). Rien de déclaré / pas installé = SIGNALÉ, jamais un faux échec.
    RUN=""; for pj in "$pd/package.json" package.json; do [ -f "$pj" ] || continue
      if grep -q '"vitest"' "$pj"; then RUN=vitest; break; elif grep -qE '"(jest|jest-expo)"' "$pj"; then RUN=jest; break; fi; done
    if [ -z "$RUN" ]; then INFO="${INFO:-} Gate : aucun lanceur de tests (vitest/jest) déclaré pour ${pd} — rien lancé."; continue; fi
    BIN=""; for b in "$pd/node_modules/.bin/$RUN" "node_modules/.bin/$RUN"; do [ -x "$b" ] && { BIN="$DIR/$b"; break; }; done
    if [ -z "$BIN" ]; then INFO="${INFO:-} Gate : tests $RUN non lancés pour ${pd} (dépendances non installées)."; continue; fi
    if [ "$RUN" = "jest" ]; then OUT=$( cd "$pd" 2>/dev/null && gate_run "$BIN" --findRelatedTests --passWithNoTests --ci $REL 2>&1 ); RC=$?
    else OUT=$( cd "$pd" 2>/dev/null && gate_run "$BIN" related --run --passWithNoTests $PROJ_ARGS $REL 2>&1 ); RC=$?; fi
    # 99 = verrou pris par un autre lanceur : ce n'est pas un échec de test, on ne bloque pas l'agent.
    if [ "$RC" -eq 99 ]; then SKIPPED_LOCK="${SKIPPED_LOCK} $pd"; { printf '# %s agent=%s\n' "$(date -Is)" "${AGENT}"; printf '%s\n' $REL; } >> "$PENDING"
    elif [ "$RC" -eq 124 ]; then TIMEOUTS="${TIMEOUTS} $pd"
    elif [ "$RC" -ne 0 ]; then FAIL="${FAIL}
=== $(printf '%s' "$RUN" | tr a-z A-Z) $pd (échec) ===
$(printf '%s' "$OUT"|strip|tail -25)"; fi
    # Tests sautés ou « todo » (résumés vitest « Tests  … » et jest « Tests: … ») : un test non exécuté n'est pas réussi.
    SK=$(printf '%s' "$OUT" | strip | grep -E '^[[:space:]]*Tests:?[[:space:]]' | grep -oE '[0-9]+ (skipped|todo)' | grep -oE '^[0-9]+' | awk '{s+=$1} END{print s+0}')
    [ "${SK:-0}" -gt 0 ] && SKIPS="$SKIPS ${pd}:${SK}"
  done
fi

# ── Expo : dépendances alignées sur le SDK (seulement si package.json / app.json / app.config a changé) ──
for ed in $(printf '%s\n' "$CHANGED" | grep -E '(^|/)(package\.json|app\.json|app\.config\.(js|ts))$' | while IFS= read -r f; do dirname "$f"; done | sort -u); do
  [ -f "$ed/package.json" ] && grep -qE '"expo"[[:space:]]*:' "$ed/package.json" || continue
  EB=""; for b in "$ed/node_modules/.bin/expo" "node_modules/.bin/expo"; do [ -x "$b" ] && { EB="$DIR/$b"; break; }; done
  if [ -z "$EB" ]; then INFO="${INFO:-} Gate : alignement Expo non vérifié pour ${ed} (dépendances non installées)."; continue; fi
  OUT=$( cd "$ed" && timeout 120 "$EB" install --check </dev/null 2>&1 ); RC=$?
  if [ "$RC" -eq 0 ]; then :
  elif [ "$RC" -eq 124 ] || printf '%s' "$OUT" | grep -qiE 'ENOTFOUND|ECONN|EAI_AGAIN|fetch failed|network|offline|timed out'; then
    INFO="${INFO:-} Gate : alignement Expo non vérifié pour ${ed} (réseau indisponible)."
  else FAIL="${FAIL}
=== EXPO $ed : dépendances non alignées sur le SDK → npx expo install --fix ===
$(printf '%s' "$OUT"|strip|tail -15)"; fi
done

# ── PHP : Pest/PHPUnit du projet composer le plus proche du fichier (plus de dossier `backend` en dur) ──
PHPDIRS=""
for f in $(printf '%s\n' "$CHANGED" | grep -E '\.php$' || true); do
  d=$(dirname "$f"); while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$d/composer.json" ]; do d=$(dirname "$d"); done
  [ -f "$d/composer.json" ] && PHPDIRS="$PHPDIRS $d"
done
for pd in $(printf '%s\n' $PHPDIRS | sort -u); do
  if [ -x "$pd/vendor/bin/pest" ]; then OUT=$( cd "$pd" && vendor/bin/pest --compact 2>&1 ) || FAIL="${FAIL}
=== PEST $pd (échec) ===
$(printf '%s' "$OUT"|strip|tail -25)"
  elif [ -x "$pd/vendor/bin/phpunit" ]; then OUT=$( cd "$pd" && vendor/bin/phpunit 2>&1 ) || FAIL="${FAIL}
=== PHPUNIT $pd (échec) ===
$(printf '%s' "$OUT"|strip|tail -25)"
  else INFO="${INFO:-} Gate : tests PHP non lancés dans ${pd} (composer install requis : vendor/bin/pest|phpunit absent)."; fi
done

# ── Migrations (agent database, ou fichier de migration touché) ──
if [ "$AGENT" = "database" ] || printf '%s\n' "$CHANGED" | grep -qiE '(migrat|/db/|\.sql$|schema\.(ts|prisma))'; then
  for m in $(printf '%s\n' "$CHANGED" | grep -E '\.sql$' || true); do
    [ -f "$m" ] || continue
    # Drizzle (dossier avec meta/_journal.json) : pas de marqueurs dbmate, la réversibilité est prouvée par les tests de migration du projet.
    [ -f "$(dirname "$m")/meta/_journal.json" ] && continue
    grep -q '^-- migrate:up'   "$m" 2>/dev/null || FAIL="${FAIL}
=== MIGRATION $m : '-- migrate:up' manquant ==="
    grep -q '^-- migrate:down' "$m" 2>/dev/null || FAIL="${FAIL}
=== MIGRATION $m : '-- migrate:down' manquant (migration NON réversible) ==="
    command -v squawk >/dev/null 2>&1 && { OUT=$(squawk "$m" 2>&1) || FAIL="${FAIL}
=== SQUAWK $m ===
$(printf '%s' "$OUT"|strip|tail -15)"; }
  done
  if [ -n "${DATABASE_URL:-}" ] && command -v dbmate >/dev/null 2>&1; then
    OUT=$(dbmate up 2>&1 && dbmate down 2>&1 && dbmate up 2>&1) || FAIL="${FAIL}
=== DBMATE up→down→up (réversibilité non prouvée) ===
$(printf '%s' "$OUT"|strip|tail -20)"
  fi
fi

# ── Verdict ──
[ -n "${SKIPPED_LOCK:-}" ] && INFO="${INFO:-} Gate : un autre vitest tourne (verrou ${LOCK}) ; tests liés non lancés pour${SKIPPED_LOCK}. Fichiers mis en file : ${PENDING} (à lancer par le thread principal)."
[ -n "${TIMEOUTS:-}" ] && INFO="${INFO:-} Gate : tests liés non conclus en ${GATE_TIMEOUT}s pour${TIMEOUTS} (pas un échec : à lancer par le thread principal)."

[ -n "$SKIPS" ] && FAIL="${FAIL}
=== TESTS SAUTÉS (un test sauté n'est PAS réussi) :$SKIPS ==="
if [ -n "$FAIL" ]; then
  if [ "$LOOP" = "true" ]; then
    jq -cn --arg m "Gate : échec PERSISTANT après une 1ʳᵉ correction — je n'arrête plus la boucle, à toi de trancher.$(printf '%s' "$FAIL"|tail -c 2500)" '{systemMessage:$m}'
  else
    jq -cn --arg r "Gate : périmètre en ÉCHEC (tests, verrou TDD ou zone). Ne considère pas la tâche terminée : corrige puis relance.$(printf '%s' "$FAIL"|tail -c 3000)" '{decision:"block",reason:$r}'
  fi
fi
[ -z "$FAIL" ] && [ -n "${INFO:-}" ] && jq -cn --arg m "$INFO" '{systemMessage:$m}'
# Thread principal : mémorise l'état signalé (sauf tests non lancés faute de verrou : on retentera au prochain Stop).
if [ -n "$SIGF" ] && [ -z "${SKIPPED_LOCK:-}" ]; then
  printf '%s %s\n' "$SIG" "$([ -n "$FAIL" ] && echo fail || echo ok)" 2>/dev/null > "$SIGF" || true
fi
exit 0
