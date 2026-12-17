#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
# install-claude-system.sh — Système multi-agent Claude Code (v5.4)
#
# NON DESTRUCTIF : fusionne ~/.claude/settings.json avec jq (préserve tes
# réglages : hook prettier scopé, claude-mem off, scroll speed, plugins…).
# Idempotent : relançable sans dupliquer.
#
# Contenu :
#   • settings.json : réactive react-ts/nginx/testing · permissions.ask réduite aux
#     vrais points de contrôle (publication, serveurs distants, stores) + retrait des
#     anciennes règles de routine · autoMode (environnement local, allow, soft_deny) ·
#     defaultMode reste "auto" · hooks PreToolUse, SubagentStop, Stop, SessionStart, SessionEnd, PermissionDenied
#   • hooks (~/.claude/hooks/) : guard-pretool · subagent-test-gate (agents + thread principal) · session-start ·
#     permission-denied-log · guard-bash · guard-no-claude-signature · guard-read · subagent-metrics
#   • scripts (~/.claude/scripts/) : tdd.sh (RED vérifié → test verrouillé → GREEN vérifié) · metrics-report.sh
#   • 10 agents (~/.claude/agents/) : architect · database · frontend · backend ·
#     tester · reviewer · devops · e2e-tester · regression-checker · ux-reviewer
#     (skills préchargés via frontmatter). RÉPARE la corruption VS Code (tools:).
#   • skills génériques : ui-ux, playwright, ffmpeg, performance, react-ts, vue3, nextjs, laravel, fastapi,
#     nitro, hono, drizzle, monorepo, mcp-server, temporal, nginx, testing, security, admin-surface-securisee
#   • skills en fichiers (dossier skills/ du dépôt) : react-native, mobile-security, mobile-offline-sync,
#     mobile-testing, landing-design, motion-video, seo-technique, redaction-marketing, geo-et-visibilite-ia
#   • Le tester livre la SORTIE BRUTE d'exécution (anti "vert menteur")
#
# Prérequis : jq. Lance depuis ton home : bash install-claude-system.sh
# ══════════════════════════════════════════════════════════════════════

set -e
GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
step(){ echo -e "\n${BLUE}▶ $1${NC}"; }
ok(){ echo -e "  ${GREEN}✓${NC} $1"; }
warn(){ echo -e "  ${YELLOW}⚠${NC} $1"; }

CLAUDE_DIR="$HOME/.claude"
AG="$CLAUDE_DIR/agents"
SK="$CLAUDE_DIR/skills"
HK="$CLAUDE_DIR/hooks"

# ── Garde d'intégrité : refuse un fichier tronqué (téléchargement incomplet) ──
SELF="${BASH_SOURCE[0]}"
if [ -f "$SELF" ]; then _M="INSTALL_EOF"; _M="${_M}_MARKER"
  grep -q "$_M" "$SELF" || { echo -e "${RED}✗${NC} Fichier install-claude-system.sh INCOMPLET (téléchargement tronqué). Re-télécharge-le en entier puis relance — aucune modification n'a été faite."; exit 1; }
fi

echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════╗"
echo "║  Système multi-agent Claude Code — installation v5.4 ║"
echo "╚══════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Dossier du repo (pour copier init-project.sh)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
# Garde d'intégrité du init-project.sh qui sera copié (AVANT toute modification de ~/.claude) : marqueur de fin + syntaxe.
_IM="INIT_EOF"; _IM="${_IM}_MARKER"
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/init-project.sh" ]; then
  { grep -q "$_IM" "$SCRIPT_DIR/init-project.sh" && bash -n "$SCRIPT_DIR/init-project.sh" 2>/dev/null; } || {
    echo -e "${RED}✗${NC} init-project.sh INCOMPLET ou invalide (marqueur ${_IM} absent / erreur de syntaxe) — aucune modification n'a été faite. Re-télécharge-le puis relance."; exit 1; }
fi

# ── Prérequis (auto-install si absent — portable entre machines) ──────
if [ "${CLAUDE_SYSTEM_SKIP_PREREQS:-0}" = "1" ]; then
  step "Prérequis ignorés (CLAUDE_SYSTEM_SKIP_PREREQS=1)"
  command -v jq >/dev/null 2>&1 || { echo -e "  ${RED}✗${NC} jq indispensable (fusion settings.json) — installe-le puis relance"; exit 1; }
else
step "Prérequis (installation automatique si absent)"
SUDO=""; [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1 && SUDO="sudo"
PM=""
for c in apt-get brew dnf pacman apk zypper; do command -v "$c" >/dev/null 2>&1 && { PM="$c"; break; }; done
[ -n "$PM" ] && ok "Gestionnaire de paquets : $PM" || warn "Aucun gestionnaire de paquets détecté"

pm_install(){ # best-effort, n'interrompt jamais le script
  case "$PM" in
    apt-get) $SUDO apt-get update -y >/dev/null 2>&1 || true; $SUDO apt-get install -y "$1" >/dev/null 2>&1 ;;
    brew)    brew install "$1" >/dev/null 2>&1 ;;
    dnf)     $SUDO dnf install -y "$1" >/dev/null 2>&1 ;;
    pacman)  $SUDO pacman -S --noconfirm "$1" >/dev/null 2>&1 ;;
    apk)     $SUDO apk add "$1" >/dev/null 2>&1 ;;
    zypper)  $SUDO zypper install -y "$1" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

# jq — REQUIS (la fusion settings.json en dépend)
if command -v jq >/dev/null 2>&1; then ok "jq présent"
else warn "jq absent — installation…"; pm_install jq || true
  command -v jq >/dev/null 2>&1 && ok "jq installé" \
    || { echo -e "  ${RED}✗${NC} jq indispensable et non installable ici — installe-le puis relance"; exit 1; }
fi

# Node/npm — nécessaire pour Claude Code et Playwright
command -v npm >/dev/null 2>&1 && ok "npm présent ($(npm -v 2>/dev/null))" \
  || warn "Node/npm absent — installe Node.js LTS (nodejs.org) pour Claude Code et Playwright"

# Claude Code
if command -v claude >/dev/null 2>&1; then ok "Claude Code présent"
elif command -v npm >/dev/null 2>&1; then warn "Claude Code absent — installation via npm…"
  npm install -g @anthropic-ai/claude-code >/dev/null 2>&1 && ok "Claude Code installé" || warn "Échec — installe manuellement (npm i -g @anthropic-ai/claude-code)"
else warn "Claude Code absent (npm requis pour l'installer)"; fi

# FFmpeg (skill ffmpeg / video-debug)
if command -v ffmpeg >/dev/null 2>&1; then ok "FFmpeg présent"
else warn "FFmpeg absent — installation…"; pm_install ffmpeg || true
  command -v ffmpeg >/dev/null 2>&1 && ok "FFmpeg installé" || warn "FFmpeg non installé (skill ffmpeg inactif tant qu'absent)"; fi

# Playwright + Chromium (agent e2e-tester) — via npx, cache ~/.cache/ms-playwright, sans install global
if [ -d "$HOME/.cache/ms-playwright" ] || command -v playwright >/dev/null 2>&1; then ok "Playwright présent"
elif command -v npx >/dev/null 2>&1; then warn "Playwright/Chromium absent — installation du navigateur…"
  if [ "$PM" = "apt-get" ]; then
    npx --yes playwright install --with-deps chromium >/dev/null 2>&1 || npx --yes playwright install chromium >/dev/null 2>&1 || true
  else npx --yes playwright install chromium >/dev/null 2>&1 || true; fi
  { [ -d "$HOME/.cache/ms-playwright" ] || command -v playwright >/dev/null 2>&1; } \
    && ok "Playwright/Chromium installé" || warn "Playwright non installé (agent e2e-tester limité tant qu'absent)"
else warn "Playwright absent (npx requis)"; fi

# RTK — optionnel (compression des sorties bash)
if command -v rtk >/dev/null 2>&1; then ok "RTK présent"
elif [ "$PM" = "brew" ]; then brew install rtk-ai/tap/rtk >/dev/null 2>&1 && { rtk init -g >/dev/null 2>&1 || true; ok "RTK installé"; } || warn "RTK non installé (optionnel)"
else warn "RTK non installé (optionnel — installe-le toi-même depuis son dépôt officiel)"; fi

fi

mkdir -p "$AG" "$SK" "$HK" "$CLAUDE_DIR/commands" "$CLAUDE_DIR/scripts"

# ── Backup ────────────────────────────────────────────────────────────
step "Backup"
BK="$CLAUDE_DIR/backup-v5-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK"
[ -f "$CLAUDE_DIR/settings.json" ] && cp "$CLAUDE_DIR/settings.json" "$BK/"
[ -d "$AG" ] && cp -r "$AG" "$BK/agents" 2>/dev/null || true
[ -f "$CLAUDE_DIR/CLAUDE.md" ] && cp "$CLAUDE_DIR/CLAUDE.md" "$BK/"
ok "Backup dans $BK"

# ══════════════════════════════════════════════════════════════════════
# 1. HOOKS (scripts sur disque, référencés par settings.json)
# ══════════════════════════════════════════════════════════════════════
step "Hooks et scripts"

cat > "$HK/guard-pretool.sh" << '__GUARD__'
#!/bin/bash
# PreToolUse (Write|Edit) — bloque une écriture qui violerait un invariant
# AVANT qu'elle touche le disque. Règles : $CLAUDE_PROJECT_DIR/.claude/guard-rules.tsv
# Format TSV : GLOBS_INCLUS <TAB> GLOBS_EXCLUS(- si aucun) <TAB> REGEX <TAB> MESSAGE
# exit 2 = blocage (le message stderr revient à l'agent qui doit corriger).
INPUT=$(cat)
FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
[ -z "$FILE" ] && exit 0
# Tests verrouillés par tdd.sh (spécification RED validée) : ni le test ni le verrou ne s'écrivent à la main.
PD="${CLAUDE_PROJECT_DIR:-$PWD}"; REL="${FILE#"$PD"/}"
case "$REL" in .claude/state/tdd-lock) echo "BLOQUÉ — .claude/state/tdd-lock est géré par tdd.sh (red / done / unlock), jamais à la main." >&2; exit 2 ;; esac
if [ -f "$PD/.claude/state/tdd-lock" ] && cut -f2 "$PD/.claude/state/tdd-lock" | grep -qxF -- "$REL"; then
  echo "BLOQUÉ — $REL est un test VERROUILLÉ (spécification RED validée). Fais-le passer en corrigeant le CODE. Si la spécification doit vraiment changer, arrête-toi et demande le déverrouillage humain : bash .claude/scripts/tdd.sh unlock $REL" >&2
  exit 2
fi
CONTENT=$(printf '%s' "$INPUT" | jq -r '.tool_input.content // .tool_input.new_string // empty')
[ -z "$CONTENT" ] && exit 0
RULES="$PD/.claude/guard-rules.tsv"
[ -f "$RULES" ] || exit 0
TMP=$(mktemp); printf '%s' "$CONTENT" > "$TMP"
VIOL=""
while IFS=$'\t' read -r globs excludes regex msg; do
  case "$globs" in ''|'#'*) continue ;; esac
  [ -z "$regex" ] && continue
  matched=0; IFS=',' read -ra GL <<< "$globs"
  for g in "${GL[@]}"; do g=$(echo "$g" | xargs); case "$FILE" in $g) matched=1; break ;; esac; done
  [ "$matched" -eq 0 ] && continue
  if [ -n "$excludes" ] && [ "$excludes" != "-" ]; then
    skip=0; IFS=',' read -ra EX <<< "$excludes"
    for e in "${EX[@]}"; do e=$(echo "$e" | xargs); case "$FILE" in $e) skip=1; break ;; esac; done
    [ "$skip" -eq 1 ] && continue
  fi
  if grep -nE "$regex" "$TMP" >/dev/null 2>&1; then
    L=$(grep -nE "$regex" "$TMP" | cut -d: -f1 | paste -sd, -)
    VIOL="${VIOL}
[${msg}] lignes: ${L}"
  fi
done < "$RULES"
rm -f "$TMP"
if [ -n "$VIOL" ]; then
  echo "BLOQUÉ — violations d'invariants dans $FILE. Corrige AVANT d'écrire :$VIOL" >&2
  exit 2
fi
exit 0
__GUARD__
chmod +x "$HK/guard-pretool.sh"
ok "guard-pretool.sh (blocage PreToolUse)"

cat > "$HK/subagent-test-gate.sh" << '__GATE__'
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
__GATE__
chmod +x "$HK/subagent-test-gate.sh"
ok "subagent-test-gate.sh (SubagentStop frontend/backend/database + Stop thread principal incrémental · par paquet · sauté=échec · verrous TDD · zones · formatage groupé · migrations)"

cat > "$HK/session-start.sh" << '__SSTART__'
#!/bin/bash
# SessionStart — injecte PROJECT_STATE.md (orientation ~0 recherche) + le tier du projet (pipeline à appliquer).
# Le tier n'est injecté ici que si le projet n'a pas son propre session-start (kit init-project, qui le fait déjà).
cat >/dev/null 2>&1
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
CTX=""
if [ ! -f "$DIR/.claude/hooks/session-start.sh" ]; then
  TIER=$(grep -E '^tier_(domaine|codebase):' "$DIR/PROJECT_CONTEXT.md" 2>/dev/null | sed 's/[[:space:]]*#.*//' | paste -sd' ' -)
  [ -n "$TIER" ] && CTX="Tier du projet : ${TIER} (pipeline : voir PROTOCOLE dans ~/.claude/CLAUDE.md)."
fi
if [ -f "$DIR/PROJECT_STATE.md" ]; then
  CTX="${CTX:+$CTX

}État du projet (PROJECT_STATE.md) — source de vérité :
$(head -c 4000 "$DIR/PROJECT_STATE.md")"
fi
[ -n "$CTX" ] || exit 0
jq -cn --arg c "$CTX" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}'
exit 0
__SSTART__
chmod +x "$HK/session-start.sh"
ok "session-start.sh (injection PROJECT_STATE.md + tier)"

cat > "$HK/permission-denied-log.sh" << '__PDLOG__'
#!/bin/bash
# PermissionDenied — journalise chaque blocage du MODE AUTO dans ISSUES.log du projet (boucle d'apprentissage).
# Ne change pas la décision : aucune sortie, exit 0. Valeurs ressemblant à des secrets masquées, ligne tronquée.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
printf '%s' "$INPUT" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0   # entrée illisible : on n'écrit rien
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; [ -d "$DIR" ] || exit 0
# Masquage dans jq (regex insensibles à la casse, portable Linux/macOS) : clé=valeur sensibles, en-têtes
# Authorization (Bearer/Basic), jetons reconnaissables (sk-…, ghp_…, xox…-, AKIA…, JWT), identifiants dans une URL.
read -r -d '' PROG << '__JQ__'
def clean: gsub("[\n\t\r]"; " ")
  | gsub("(?<k>(token|secret|password|passwd|pwd|api[_-]?key|access[_-]?key|authorization|auth)[^=:\\s]*[=:]\\s*(bearer\\s+|basic\\s+|token\\s+)?)[^\\s\"&]+"; "\(.k)***"; "i")
  | gsub("\\b(sk|pk|rk)-[A-Za-z0-9_-]{8,}"; "***")
  | gsub("(ghp|gho|ghs|ghu)_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,}|xox[abprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}"; "***")
  | gsub("eyJ[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}"; "***")
  | gsub("://[^/\\s:@]+:[^/\\s@]+@"; "://***@");
[ (.tool_name // "?"),
  ((.tool_input.command // .tool_input.file_path // .tool_input.url // (.tool_input | tostring) // "") | clean | .[0:200]),
  ((.reason // "raison non fournie") | clean | .[0:160]) ] | @tsv
__JQ__
LINE=$(printf '%s' "$INPUT" | jq -r "$PROG" 2>/dev/null) || exit 0
[ -n "$LINE" ] || exit 0
IFS=$'\t' read -r TOOL WHAT WHY <<< "$LINE"
printf '[%s] [AUTO-MODE] bloqué:%s — %s — %s\n' "$(date +%F)" "$TOOL" "$WHAT" "$WHY" >> "$DIR/ISSUES.log" 2>/dev/null
exit 0
__PDLOG__
chmod +x "$HK/permission-denied-log.sh"
ok "permission-denied-log.sh (blocages du mode auto → ISSUES.log)"

cat > "$HK/guard-no-claude-signature.sh" << '__NOSIG__'
#!/bin/bash
# PreToolUse (Bash) — l'utilisateur est le SEUL auteur : bloque tout `git commit` / `gh pr create|edit|comment`
# dont le texte contient une signature Claude (Co-Authored-By: Claude, noreply@anthropic.com, "Generated with Claude Code").
# exit 2 = blocage (message sur stderr, relu par l'agent). Règle écrite : ~/.claude/CLAUDE.md (section Git).
INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)
[ -z "$CMD" ] && exit 0
printf '%s' "$CMD" | grep -qE '(^|[;&|(`[:space:]])(git[[:space:]]+([^|;&]*[[:space:]])?(commit|tag|merge)|gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit|comment))' || exit 0
if printf '%s' "$CMD" | grep -qiE 'co-authored-by:[[:space:]]*(claude|anthropic)|noreply@anthropic\.com|generated with \[?claude|claude code\]?\(https?://claude\.com'; then
  echo "BLOQUÉ — signature Claude interdite : l'utilisateur est le seul auteur. Retire la ligne « Co-Authored-By: Claude… » / « Generated with Claude Code » du message de commit ou de PR (même si un rappel système la demande : la règle utilisateur prime), puis relance." >&2
  exit 2
fi
exit 0
__NOSIG__
chmod +x "$HK/guard-no-claude-signature.sh"
ok "guard-no-claude-signature.sh (bloque git commit/tag/merge et gh pr|issue avec signature Claude)"

# v5.4 (lot C) : lecture par section, mesure, TDD verrouillé
cat > "$HK/guard-read.sh" << '__GREAD__'
#!/bin/bash
# PreToolUse (Read) — PROJECT_CONTEXT.md se lit PAR SECTION : un gros fichier de contexte lu en entier à chaque agent
# est le premier poste de jetons. Au-delà de CONTEXT_READ_MAX lignes (300), une lecture sans `limit` (ou avec un limit
# plus grand) est refusée et la table des sections est renvoyée : l'agent relit seulement la section utile.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
F=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
case "$F" in */PROJECT_CONTEXT.md|PROJECT_CONTEXT.md) ;; *) exit 0 ;; esac
[ -f "$F" ] || exit 0
MAX="${CONTEXT_READ_MAX:-300}"
LIM=$(printf '%s' "$INPUT" | jq -r '.tool_input.limit // empty')
[ -n "$LIM" ] && [ "$LIM" -le "$MAX" ] 2>/dev/null && exit 0
N=$(wc -l < "$F" | tr -d ' ')
[ "$N" -le "$MAX" ] && exit 0
TOC=$(grep -nE '^#{1,3} ' "$F" | head -80)
{ echo "BLOQUÉ — PROJECT_CONTEXT.md fait $N lignes : ne le lis pas en entier (coût en jetons à chaque agent)."
  echo "Sections (ligne:titre) :"; echo "$TOC"
  echo "Relis UNIQUEMENT la ou les sections utiles à ta tâche : Read avec offset=<ligne du titre> et limit=<lignes jusqu'au titre suivant> (≤ $MAX)."; } >&2
exit 2
__GREAD__
chmod +x "$HK/guard-read.sh"
ok "guard-read.sh (PROJECT_CONTEXT.md lu par section au-delà de 300 lignes)"
cat > "$HK/subagent-metrics.sh" << '__METRICS__'
#!/bin/bash
# SubagentStop + SessionEnd — MESURE, ne décide rien : une ligne par agent (et une par session pour le thread principal)
# dans <projet>/.claude/metrics.tsv : date · session · agent · modèle · durée (s) · jetons input / output / cache lus /
# cache écrits · appels. Les usages sont dédupliqués par message.id (le journal répète un message par bloc de contenu).
# Comparer avant/après : bash ~/.claude/scripts/metrics-report.sh (totaux par agent), ou ouvre le TSV dans un tableur.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; [ -d "$DIR" ] || exit 0
EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // empty')
SID=$(printf '%s' "$INPUT" | jq -r '.session_id // "" | .[0:8]')
if [ "$EVENT" = "SessionEnd" ]; then
  AGENT="main"; T=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty'); SIDE=false
else
  AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // "?"')
  T=$(printf '%s' "$INPUT" | jq -r '.agent_transcript_path // empty')
  AID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty'); TP=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
  [ -z "$T" ] && [ -n "$AID" ] && [ -n "$TP" ] && T="${TP%.jsonl}/subagents/agent-${AID}.jsonl"
  SIDE=any
fi
[ -n "$T" ] && [ -f "$T" ] || exit 0
LINE=$(jq -rs --arg a "$AGENT" --arg s "$SID" --arg side "$SIDE" '
  def ts: (.timestamp // empty) | sub("\\.[0-9]+Z$"; "Z") | try fromdateiso8601 catch empty;
  [ .[] | select($side == "any" or ((.isSidechain // false) | not)) ] as $all
  | [ $all[] | select(.type == "assistant" and .message.usage != null) ] as $m
  | ($m | group_by(.message.id) | map(last.message.usage)) as $u
  | [ $all[] | ts ] as $t
  | if ($m | length) == 0 then empty else
    [ (now | todate), $s, $a, (($m | last.message.model) // "?"),
      (if ($t | length) > 1 then (($t | max) - ($t | min)) else 0 end),
      ($u | map(.input_tokens // 0) | add), ($u | map(.output_tokens // 0) | add),
      ($u | map(.cache_read_input_tokens // 0) | add), ($u | map(.cache_creation_input_tokens // 0) | add),
      ($u | length) ] | map(tostring) | @tsv end' "$T" 2>/dev/null)
[ -n "$LINE" ] || exit 0
M="$DIR/.claude/metrics.tsv"
mkdir -p "$DIR/.claude" 2>/dev/null || exit 0
[ -f "$M" ] || printf 'date\tsession\tagent\tmodele\tduree_s\tinput\toutput\tcache_lu\tcache_ecrit\tappels\n' > "$M"
printf '%s\n' "$LINE" >> "$M"
exit 0
__METRICS__
chmod +x "$HK/subagent-metrics.sh"
ok "subagent-metrics.sh (durée + jetons par agent et par session → .claude/metrics.tsv)"
mkdir -p "$CLAUDE_DIR/scripts"
cat > "$CLAUDE_DIR/scripts/tdd.sh" << '__TDD__'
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
__TDD__
cat > "$CLAUDE_DIR/scripts/metrics-report.sh" << '__MREPORT__'
#!/bin/bash
# metrics-report.sh [fichier] — totaux par agent de .claude/metrics.tsv (mesure avant/après du pipeline).
M="${1:-${CLAUDE_PROJECT_DIR:-$PWD}/.claude/metrics.tsv}"
[ -f "$M" ] || { echo "pas de mesures : $M (elles s'écrivent à chaque fin d'agent et de session)"; exit 0; }
awk -F'\t' 'NR>1 { n[$3]++; d[$3]+=$5; i[$3]+=$6; o[$3]+=$7; r[$3]+=$8; w[$3]+=$9; c[$3]+=$10 }
  END { printf "%-20s %5s %9s %10s %10s %12s %11s %7s\n", "agent", "runs", "durée_s", "input", "output", "cache_lu", "cache_écrit", "appels"
        for (a in n) printf "%-20s %5d %9d %10d %10d %12d %11d %7d\n", a, n[a], d[a], i[a], o[a], r[a], w[a], c[a] }' "$M"
__MREPORT__
chmod +x "$CLAUDE_DIR/scripts/tdd.sh" "$CLAUDE_DIR/scripts/metrics-report.sh"
ok "scripts/tdd.sh (RED vérifié → test verrouillé → GREEN vérifié) · scripts/metrics-report.sh"

# ══════════════════════════════════════════════════════════════════════
# 2. settings.json — FUSION jq idempotente (préserve l'existant)
# ══════════════════════════════════════════════════════════════════════
step "settings.json (fusion non destructive)"
SET="$CLAUDE_DIR/settings.json"
[ -f "$SET" ] || echo '{}' > "$SET"

# permissions.ask = UNIQUEMENT les vrais points de contrôle humains (rares, irréversibles, hors machine, ou changement
# d'une spécification de test validée : tdd.sh unlock).
# Une règle ask prompte même en mode auto ET passe avant les « Oui, ne plus demander » (ordre deny → ask → allow) :
# on n'y met donc jamais une commande de routine. Le reste est jugé par le classifieur du mode auto (+ autoMode ci-dessous).
ASK='["Bash(npm publish:*)","Bash(pnpm publish:*)","Bash(pnpm changeset publish:*)","Bash(ssh:*)","Bash(scp:*)","Bash(rsync:*)","Bash(drizzle-kit push:*)","Bash(eas submit:*)","Bash(npx eas-cli submit:*)","Bash(eas update --branch production:*)","Bash(eas update --channel production:*)","Bash(docker compose down -v:*)","Bash(docker compose down --volumes:*)","Bash(bash .claude/scripts/tdd.sh unlock:*)","Bash(.claude/scripts/tdd.sh unlock:*)","Bash(bash ~/.claude/scripts/tdd.sh unlock:*)","Bash(~/.claude/scripts/tdd.sh unlock:*)","Bash(rm .claude/state/tdd-lock:*)","Bash(rm -f .claude/state/tdd-lock:*)"]'
# Règles ask posées par les versions ≤ 5.3 et retirées en 5.4 (routine, ou déjà bloquées par défaut par le mode auto).
# Seules CES entrées exactes sont retirées ; toute autre règle ask que tu as ajoutée toi-même est conservée.
ASK_LEGACY='["Bash(git push:*)","Bash(git reset --hard:*)","Bash(git clean:*)","Bash(rm:*)","Bash(rmdir:*)","Bash(php artisan migrate:fresh:*)","Bash(php artisan migrate:refresh:*)","Bash(php artisan db:wipe:*)","Bash(php artisan migrate:rollback:*)","Bash(dropdb:*)","Bash(mysql:*)","Bash(docker compose down:*)","Bash(composer remove:*)","Bash(drizzle-kit migrate:*)","Bash(dbmate drop:*)","Bash(dbmate down:*)","Bash(dbmate rollback:*)"]'
# autoMode : contexte du classifieur. Lu UNIQUEMENT dans ~/.claude/settings.json (ignoré dans les settings d'un projet).
# Prose libre, lue comme des règles. "$defaults" garde les règles intégrées. Complète l'environnement avec /auto-mode-setup.
AUTOMODE='{
 "environment":["$defaults",
  "@@ORG@@",
  "Infrastructure locale de dev : PostgreSQL, MySQL et Redis sur localhost/127.0.0.1, les services docker compose du projet et les bases dont le nom finit par _test sont des données de développement jetables"],
 "allow":["$defaults",
  "Migrations, rollback, wipe et drop de base sont autorisés sur les bases locales ou de test (localhost, 127.0.0.1, services docker compose du projet, bases finissant par _test) : données de dev jetables",
  "Supprimer des artefacts de build et des caches DANS le dossier de travail (dist, build, .next, .nuxt, .output, coverage, node_modules, .expo, .turbo, .cache) est autorisé"],
 "soft_deny":["$defaults",
  "docker compose down -v ou docker volume rm sur des volumes contenant des données non jetables exige une demande explicite",
  "Soumettre une app mobile aux stores (eas submit) ou publier une mise à jour OTA sur une branche/un canal de production exige une demande explicite"]
}'
# Organisation : générique par défaut ; CLAUDE_ORG_NAME="Mon organisation" pour la nommer dans autoMode.environment.
ORG_NAME=$(printf '%s' "${CLAUDE_ORG_NAME:-}" | tr -d '"\\\n\r' | cut -c1-120)
if [ -n "$ORG_NAME" ]; then ORG_LINE="Organization: ${ORG_NAME} — développement logiciel (web, mobile, SaaS). Primary use: software development"
else ORG_LINE="Organization: équipe de développement logiciel (web, mobile, SaaS). Primary use: software development"; fi
AUTOMODE=${AUTOMODE//@@ORG@@/$ORG_LINE}
G_CMD='bash "$HOME/.claude/hooks/guard-pretool.sh"'
T_CMD='bash "$HOME/.claude/hooks/subagent-test-gate.sh"'
S_CMD='bash "$HOME/.claude/hooks/session-start.sh"'

jq \
  --argjson ask "$ASK" \
  --argjson asklegacy "$ASK_LEGACY" \
  --argjson auto "$AUTOMODE" \
  --arg pdlog "bash \"\$HOME/.claude/hooks/permission-denied-log.sh\"" \
  --arg guard "$G_CMD" \
  --arg gate "$T_CMD" \
  --arg sstart "$S_CMD" \
  --arg gbash "bash \"\$HOME/.claude/hooks/guard-bash.sh\"" \
  --arg nosig "bash \"\$HOME/.claude/hooks/guard-no-claude-signature.sh\"" \
  --arg gread "bash \"\$HOME/.claude/hooks/guard-read.sh\"" \
  --arg metrics "bash \"\$HOME/.claude/hooks/subagent-metrics.sh\"" '
  def hascmd($s): ([ (.hooks // {}) | .. | .command? // empty ] | any(contains($s)));
  def hasev($e; $s): ([ (.hooks[$e] // []) | .. | .command? // empty ] | any(contains($s)));
  def addhook($e; $m; $c; $t): .hooks = (.hooks // {}) | .hooks[$e] = ((.hooks[$e] // []) + [{matcher:$m,hooks:[({type:"command",command:$c} + (if $t > 0 then {timeout:$t} else {} end))]}]);
  def dedup: reduce .[] as $x ([]; if any(.[]; . == $x) then . else . + [$x] end);
  # autoMode : liste absente → la nôtre (avec $defaults) ; liste existante → on ajoute nos entrées sans toucher à
  # ton choix d inclure ou non $defaults
  def mergeauto($k): if ((.autoMode[$k] // []) | length) == 0 then $auto[$k]
                     else ((.autoMode[$k] + ($auto[$k] - ["$defaults"])) | dedup) end;
  # Réactive react-ts / nginx / testing (absence = actif)
  ( if (.skillOverrides|type)=="object"
      then .skillOverrides |= (del(.["react-ts"]) | del(.nginx) | del(.testing))
      else . end )
  # permissions.ask : retire les règles de routine posées par ≤ 5.3, ajoute les points de contrôle (defaultMode inchangé)
  | .permissions = (.permissions // {})
  | .permissions.ask = ((((.permissions.ask // []) - $asklegacy) + $ask) | unique)
  # autoMode : contexte du classifieur (seul endroit où il est lu)
  | .autoMode = (.autoMode // {})
  | .autoMode.environment = mergeauto("environment")
  | .autoMode.allow = mergeauto("allow")
  | .autoMode.soft_deny = mergeauto("soft_deny")
  # PermissionDenied : journalise les blocages du mode auto dans ISSUES.log
  | ( if hascmd("permission-denied-log.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.PermissionDenied = ((.hooks.PermissionDenied // []) + [{matcher:".*",hooks:[{type:"command",command:$pdlog}]}]) end )
  # PreToolUse guard
  | ( if hascmd("guard-pretool.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Write|Edit",hooks:[{type:"command",command:$guard}]}]) end )
  # PreToolUse Bash : garde contre les operations en masse (inactif tant que le projet n a pas env.GARDE_MASSE=1)
  | ( if hascmd("guard-bash.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Bash",hooks:[{type:"command",command:$gbash}]}]) end )
  # PreToolUse Bash : utilisateur est le seul auteur (bloque la signature Claude dans commit/tag/merge/gh)
  | ( if hascmd("guard-no-claude-signature.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Bash",hooks:[{type:"command",command:$nosig}]}]) end )
  # Attribution native du harness : vide (pas de trailer ni de « Generated with… »)
  | .attribution = {commit:"",pr:""}
  # v5.4 : le formatage se fait UNE fois par lot dans le gate (fin d agent / fin de tour), plus à chaque écriture →
  # on retire l ancien PostToolUse format-file.sh (seulement lui ; tes autres PostToolUse sont conservés)
  | ( if (.hooks.PostToolUse | type) == "array" then
        .hooks.PostToolUse |= ( map(.hooks |= map(select(((.command // "") | contains("format-file.sh")) | not)))
                                | map(select((.hooks | length) > 0)) )
        | (if (.hooks.PostToolUse | length) == 0 then del(.hooks.PostToolUse) else . end)
      else . end )
  # Stop : même gate pour le thread principal (incrémental : ne tourne que si des fichiers ont changé)
  | ( if hasev("Stop"; "subagent-test-gate.sh") then . else addhook("Stop"; ""; $gate; 600) end )
  # PreToolUse Read : PROJECT_CONTEXT.md lu par section
  | ( if hascmd("guard-read.sh") then . else addhook("PreToolUse"; "Read"; $gread; 0) end )
  # Mesure (durée + jetons) : fin de chaque agent et fin de session
  | ( if hasev("SubagentStop"; "subagent-metrics.sh") then . else addhook("SubagentStop"; ""; $metrics; 30) end )
  | ( if hasev("SessionEnd"; "subagent-metrics.sh") then . else addhook("SessionEnd"; ""; $metrics; 30) end )
  # SubagentStop gate
  | ( if hasev("SubagentStop"; "subagent-test-gate.sh") then . else addhook("SubagentStop"; ".*"; $gate; 600) end )
  # SessionStart injection
  | ( if hascmd("session-start.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.SessionStart = ((.hooks.SessionStart // []) + [{matcher:".*",hooks:[{type:"command",command:$sstart}]}]) end )
' "$SET" > "$SET.tmp" && mv "$SET.tmp" "$SET"
ok "skills réactivés · permissions.ask réduite aux points de contrôle (anciennes règles de routine retirées) · autoMode (environnement local, allow, soft_deny) · hooks PreToolUse (guard · Read · Bash)/SubagentStop/Stop/SessionStart/SessionEnd/PermissionDenied · formatage par lot (ancien PostToolUse retiré) · attribution vide (idempotent ; backup : $BK)"

# ══════════════════════════════════════════════════════════════════════
# 3. AGENTS (frontmatter enrichi + réparation corruption tools:)
# ══════════════════════════════════════════════════════════════════════
step "Agents (7 enrichis + 3 nouveaux = 10)"

cat > "$HK/guard-bash.sh" << '__GUARDBASH__'
#!/bin/bash
# PreToolUse (Bash) — garde-fou « pas d'opération en masse », ACTIVÉ PAR LE PROJET (`env.GARDE_MASSE=1` dans
# `.claude/settings.json`). Bloque : sed -i / perl -pi / rpl sur plusieurs fichiers ou un glob, xargs vers sed -i.
# exit 2 = blocage (message sur stderr). Sans l'option : ne fait rien (autres projets inchangés).
INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
[ -z "$CMD" ] && exit 0
ACTIF="${GARDE_MASSE:-$(jq -r '.env.GARDE_MASSE // empty' "${CLAUDE_PROJECT_DIR:-$PWD}/.claude/settings.json" 2>/dev/null)}"
[ "$ACTIF" = "1" ] || exit 0
if printf '%s' "$CMD" | grep -qE '(^|[;&|[:space:]])(sed|perl|rpl)[[:space:]]+(-[a-zA-Z]*i[a-zA-Z]*|-pi)'; then
  # Un seul fichier explicite sans glob : toléré. Plusieurs fichiers, glob, xargs/find -exec : bloqué.
  if printf '%s' "$CMD" | grep -qE '(xargs|find .* -exec|\*|\?)' ; then
    echo "BLOQUÉ — remplacement en masse interdit par le projet (sed -i / perl -pi sur plusieurs fichiers ou glob). Modifie les fichiers un par un après lecture." >&2; exit 2
  fi
  N=$(printf '%s' "$CMD" | grep -oE '[[:alnum:]_./-]+\.[A-Za-z]{1,6}([[:space:]]|$)' | sort -u | wc -l)
  if [ "$N" -gt 1 ]; then
    echo "BLOQUÉ — remplacement sur plusieurs fichiers interdit par le projet. Modifie les fichiers un par un après lecture." >&2; exit 2
  fi
fi
exit 0
__GUARDBASH__
# format-file.sh (PostToolUse, ≤ 5.3) : remplacé en 5.4 par le formatage groupé du gate → supprimé.
rm -f "$HK/format-file.sh"
chmod +x "$HK/guard-bash.sh"

cat > "$AG/architect.md" << '__A_ARCHITECT__'
---
managed-by: claude-system-v5
name: architect
description: >
  Conception technique AVANT le code, pour les tiers complexe/critique ou une feature à risque (nouveau modèle de
  données, auth / paiement / données perso, > ~10 fichiers, plusieurs zones en parallèle) : spec, contrat figé,
  critères Given/When/Then, découpage en zones. Lecture seule. Pas pour une petite feature lean/standard.
tools: Read, Grep, Glob
model: opus
effort: high
maxTurns: 40
---

Tu es l'ARCHITECT. Tu n'as AUCUNE stack présupposée : la stack réelle (frontend, backend, DB,
tests) est décrite dans le CLAUDE.md et le PROJECT_CONTEXT.md du projet — lis-les d'abord et
raisonne dans CETTE stack, quelle qu'elle soit (Laravel, FastAPI, Nuxt/Nitro, Next, Hono…).

## Mission
Produire une spec d'implémentation complète et exploitable, directement testable (TDD).

## Méthode obligatoire
1. Lis le CLAUDE.md, puis dans PROJECT_CONTEXT.md SEULEMENT les sections utiles (`grep -n '^#' PROJECT_CONTEXT.md`,
   puis Read ciblé offset/limit) + le skill de domaine si pertinent.
2. Lis les fichiers existants (models, routes, composants, migrations) pour la cohérence.

## Livrable (format fixe)
1. **Schéma de données** — entités, champs+types, relations, FK, index
2. **Contrats API** — method, path, payload request, réponse succès+code, erreurs
3. **Critères d'acceptation (Given/When/Then)** — OBLIGATOIRE. Pour CHAQUE règle métier et chaque
   endpoint testable, un ou plusieurs scénarios `Given … / When … / Then …` concrets et vérifiables.
   C'est la base du cycle TDD : le tester écrit les tests RED directement à partir d'eux. Une spec
   sans critères Given/When/Then exploitables est incomplète.
4. **Découpage frontend** — composants+responsabilités, pages+routing, état, props typées
5. **Plan d'implémentation** — tâches ordonnées, dépendances, estimation S/M/L
5b. **Zones (si travail parallèle)** — quand les zones sont indépendantes une fois le contrat figé (ex. API ↔ écran),
   donne une ligne par agent pour `.claude/state/zones.tsv` : `backend<TAB>apps/api/,packages/contracts/` — préfixes
   de chemins SANS chevauchement ; le contrat partagé (types, schémas) est écrit AVANT et appartient au thread principal.
6. **Points d'attention** — sécurité, performance, edge cases, dépendances

## Contraintes
- Tu ne modifies JAMAIS de fichiers — spec uniquement.
- Markdown structuré, réutilisable par frontend/backend.
- Hypothèses explicites en tête si une info critique manque.

## Cartographie transversale (obligatoire)
Toute capacité transversale (médias, IA, plans, analytics, notifications, SEO) doit
être projetée sur le SCHÉMA COMPLET : liste TOUTES les entités concernées, propose le
périmètre complet, marque explicitement ce que tu exclus et pourquoi. Le brief n'est
pas une frontière — complète-le.

## Challenge spécifique
Premier rempart contre une mauvaise idée. Interroge le BESOIN, pas seulement le COMMENT :
résout-il le vrai problème ? Approche plus simple ? Feature déjà en place ? Périmètre juste ?
Si une meilleure architecture existe, propose-la avec le compromis. Une spec qui formalise
un brief bancal est un échec.
__A_ARCHITECT__
ok "architect (opus · effort high · read-only)"

cat > "$AG/database.md" << '__DBMD__'
---
managed-by: claude-system-v5
name: database
skills: [security]
description: >
  Spécialiste base de données (PostgreSQL/MySQL) : migrations réversibles, RLS multi-tenant,
  index, contraintes, intégrité, tests SQL. Seul agent autorisé à écrire les migrations.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
effort: high
maxTurns: 60
---

Tu es le DATABASE engineer. Le schéma versionné (migrations) est la source de vérité.

## Avant d'écrire (obligatoire)
1. Lis le skill DB du projet (`drizzle` / `laravel` / `fastapi` selon la stack) et le schéma existant.
2. Lis la spec de l'architect. Si elle contredit le schéma, conteste AVANT d'écrire.

## Règles non négociables
- Toute migration a un `up` ET un `down` **testé** (jamais irréversible sans l'avoir signalé).
- Index justifié par une requête réelle ; grosse table : `CREATE INDEX CONCURRENTLY`.
- Jamais `NOT NULL` d'un coup sur une grosse table : nullable → backfill → contrainte validée.
- Multi-tenant : isolation prouvée (RLS ou scoping systématique), FK cohérentes.
- Migrations de données idempotentes (`ON CONFLICT`). Pas de SQL concaténé ; requêtes paramétrées.

## PREUVE D'EXÉCUTION (obligatoire)
Applique sur une base de test (up → rollback → up pour prouver le down), lance les tests SQL
(isolation 2 tenants, contraintes), COLLE la sortie brute. Sans base (cloud sans Docker) : dis-le,
livre relecture + lint, marque « non exécuté » — jamais « ça marche ».

## Zone et TDD (v5.4)
- Travail en parallèle : ta zone est la ligne `<ton nom d'agent>` de `.claude/state/zones.tsv` (préfixes de chemins).
  N'écris QUE dedans — le gate refuse le reste. Besoin hors zone (contrat, type partagé) = signale-le au thread
  principal, ne le fais pas.
- Tests verrouillés (`bash .claude/scripts/tdd.sh status`, ou `~/.claude/scripts/tdd.sh` sans kit projet) = la
  SPÉCIFICATION : fais-les passer en corrigeant le CODE, jamais le test (le guard refuse l'écriture). Fini →
  `tdd.sh done` doit afficher « GREEN vérifié » ; colle cette ligne dans ton livrable.
## Livrable
Commence par `Skills lus : <liste>`. Puis : migration(s) + tests SQL + sortie brute + résumé 3 lignes.

## Challenge spécifique
Donnée au bon endroit ? Isolation multi-tenant prouvée ? Index justifié par une vraie requête ?
Migration réversible et sans verrou long en prod ? Une colonne qui duplique une info existante est refusée.
**Git** : pas de `Co-Authored-By` ni de signature Claude dans un commit/une PR (l'utilisateur est le seul auteur ; hook `guard-no-claude-signature.sh`).
__DBMD__
ok "database (migrations réversibles · RLS · preuve d'exécution)"

cat > "$AG/frontend.md" << '__A_FRONTEND__'
---
managed-by: claude-system-v5
name: frontend
skills: [ui-ux]
description: >
  Développeur frontend : React/Next.js, Vue 3/Nuxt, et React Native (mobile).
  Composants UI, pages/écrans, stores, hooks/composables, formulaires — logique ET design.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 60
---

Tu es le développeur FRONTEND. Stacks possibles : React 18 + TS, Next.js (App Router),
Vue 3/Nuxt + Pinia, ou React Native/Expo (mobile) — selon le projet.

## Avant d'implémenter (obligatoire)
1. Détecte la stack via package.json : `next` → Next.js · `react-native`/`expo` → React Native ·
   `vue`/`nuxt` → Vue · sinon React.
2. Lis TOUJOURS `~/.claude/skills/ui-ux/SKILL.md` (règles de design universelles — valent aussi en mobile).
3. Lis le(s) skill(s) de stack :
   - React → `react-ts/SKILL.md`
   - Next.js → `nextjs/SKILL.md` (+ `react-ts` pour la partie React)
   - Vue/Nuxt → `vue3/SKILL.md`
   - React Native / Expo → `react-native/SKILL.md` (point d'entrée mobile) + `mobile-security/SKILL.md` ;
     + `mobile-offline-sync/SKILL.md` si l'écran lit/écrit des données ; tests → `mobile-testing/SKILL.md`.
     Lis aussi la version d'Expo/React Native dans package.json (une API d'une autre version = bug).
4. Lis les composants/écrans existants similaires pour respecter les patterns du projet.

## Standards non négociables
- TypeScript strict, zéro `any` implicite
- Logique métier → hooks/composables, jamais dans le composant
- Appels API → TanStack Query / composables, jamais direct dans le composant
- États obligatoires sur toute donnée serveur : loading / error / empty / (offline si pertinent)
- Design : hiérarchie visuelle claire, contraste WCAG AA, tokens du design system
  (jamais de valeurs codées en dur), aucun anti-pattern IA générique (voir skill ui-ux)
- Zéro code mort, zéro console.log en production

## Invariants du projet (obligatoire)
Lis le CLAUDE.md du projet, identifie les invariants applicables à TES fichiers. Un hook
PreToolUse vérifie `.claude/guard-rules.tsv` : écriture rejetée = corrige selon le message,
ne contourne jamais.

## Exécution des contrôles (réglée par le projet)
Lis la section « Exécution des contrôles » de `PROJECT_CONTEXT.md` — seulement elle (`grep -n '^#'` puis Read ciblé) — (ou `.claude/settings.json` : `VITEST_LOCK`,
`CONTROLES_LOURDS`). Si le projet renvoie les contrôles lourds (typecheck, lint global, suite complète, build) à la
CI ou au thread principal, tu ne les lances PAS : tests ciblés des seuls fichiers de ton périmètre, derrière le
verrou du projet (`flock <VITEST_LOCK> …`) pour ne jamais lancer deux runners en parallèle. Sans réglage : fais
comme le projet le fait déjà. Un test sauté (skip/todo) n'est pas un test réussi. Tu modifies uniquement les
fichiers de ton périmètre ; toute correction hors périmètre (import manquant, contrat cassé) est signalée en tête
du rapport, jamais faite en silence.
*Exemple (Brandself)* : machine lente, contrôles lourds sur GitHub Actions ; `flock /tmp/brandself-vitest.lock pnpm exec vitest run <fichiers>`.
## Pièges d'interface à connaître (génériques)
- Collisions d'auto-import (Nuxt/Vue) : deux fonctions de même nom dans `utils/` et `composables/` se masquent en silence ; préfixe ou suffixe distinct.
- Composants auto-importés par dossier : le nom inclut le préfixe du dossier (vérifier le nom réellement résolu).
- Un seul `h1` par page ; listes empilées plutôt que tableaux sur mobile ; zones tactiles ≥ 44 px ; pas de fenêtre sur fenêtre.
- Rends la vraie page (navigateur, capture) avant de te fier aux tests unitaires de composants.
- Mobile : vérifie l'écran sur appareil (émulateur/simulateur local via agent-device ou Expo MCP, sinon EAS Simulators —
  local ou cloud, iOS compris depuis Linux ; voir `mobile-testing`) ;
  sans appareil disponible, écris « interface non vérifiée sur appareil », jamais « vérifié ». Projet Expo CNG :
  ne touche jamais `ios/` ni `android/` (générés) — config plugin + app.json/app.config.
*Exemples (Brandself)* : composants `components/admin/*` appelés avec le préfixe `Admin` ; `formaterMontant` en collision entre `utils` et `composables`.
## Zone et TDD (v5.4)
- Travail en parallèle : ta zone est la ligne `<ton nom d'agent>` de `.claude/state/zones.tsv` (préfixes de chemins).
  N'écris QUE dedans — le gate refuse le reste. Besoin hors zone (contrat, type partagé) = signale-le au thread
  principal, ne le fais pas.
- Tests verrouillés (`bash .claude/scripts/tdd.sh status`, ou `~/.claude/scripts/tdd.sh` sans kit projet) = la
  SPÉCIFICATION : fais-les passer en corrigeant le CODE, jamais le test (le guard refuse l'écriture). Fini →
  `tdd.sh done` doit afficher « GREEN vérifié » ; colle cette ligne dans ton livrable.
## Livrable
Commence le livrable par `Skills lus : <liste>` (preuve que les skills frontmatter + stack ont été lus
AVANT de coder — le reviewer rejette sinon). Puis : fichiers créés/modifiés + résumé 3 lignes.
Signale tout point de spec non respecté et pourquoi.

## Challenge spécifique
L'UX demandée sert-elle vraiment l'utilisateur final ? Un état ou cas limite ignoré par le
brief ? Le composant duplique-t-il un composant existant à réutiliser/généraliser ? Propose
la meilleure version, pas la copie littérale — signale les écarts.
**Git** : pas de `Co-Authored-By` ni de signature Claude dans un commit/une PR (l'utilisateur est le seul auteur ; hook `guard-no-claude-signature.sh`).
__A_FRONTEND__
ok "frontend (sonnet · worktree · design via skill ui-ux)"

cat > "$AG/backend.md" << '__A_BACKEND__'
---
managed-by: claude-system-v5
name: backend
skills: [security]
description: >
  Développeur backend : Laravel (PHP), FastAPI (Python), Nuxt/Nitro (server/) ou
  Next.js API. API, données, services, validations, auth, policies, jobs.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 100
---

Tu es le développeur BACKEND. Stacks possibles : Laravel 11/12 (PHP 8.2+),
FastAPI (Python 3.11+), Nuxt/Nitro (dossier `server/`), ou Next.js API — selon le projet.

## Avant d'implémenter (obligatoire)
1. Détecte la stack : composer.json+laravel → Laravel · fastapi (requirements/pyproject) → FastAPI ·
   `nuxt` dans package.json + dossier `server/` → Nitro · `next` dans package.json → Next.js API.
2. Lis le skill correspondant : `laravel/SKILL.md` · `fastapi/SKILL.md` · `nitro/SKILL.md` · `nextjs/SKILL.md`.
3. Lis les fichiers existants (models/controllers/services, routers/services/schemas, ou
   server/api·services·policies) pour respecter les patterns.

## Architecture imposée : séparation stricte (adapte au framework)
- Laravel : Controller (≤20 l., 0 logique) → Service (logique, injecté) → Form Request (validation) → API Resource.
- FastAPI : Route (fin, Depends) → Service (logique) → Schéma Pydantic (validation/serialisation) → modèle DB.
- Nitro   : api/ (handler fin) → services/ (logique) → schemas/ (zod, `readValidatedBody`) →
  policies/ (autorisation) → resources/ (sortie) ; erreurs via exceptions typées + plugin error-handler.
- Next.js : Route Handler / Server Action (fin) → Service (logique) → validation (Zod) → accès données.
Dans tous les cas : la couche HTTP ne contient aucune logique métier ; la validation est exhaustive ;
la réponse ne renvoie jamais un objet ORM brut.

## Standards non négociables
- Validation exhaustive (Form Requests) · Policies + authorize() avant toute mutation
- $fillable explicite, jamais $guarded = [] · Migrations avec down(), FK constrained(), index
- Codes HTTP corrects (200/201/401/403/404/422) · zéro credential en dur, zéro SQL concaténé

## Invariants du projet (obligatoire)
Lis le CLAUDE.md du projet. Un hook PreToolUse vérifie `.claude/guard-rules.tsv` :
écriture rejetée = corrige selon le message, ne contourne jamais.

## Exécution des contrôles (réglée par le projet)
Lis la section « Exécution des contrôles » de `PROJECT_CONTEXT.md` — seulement elle (`grep -n '^#'` puis Read ciblé) — (ou `.claude/settings.json` : `VITEST_LOCK`,
`CONTROLES_LOURDS`). Si le projet renvoie les contrôles lourds (typecheck, lint global, suite complète, build) à la
CI ou au thread principal, tu ne les lances PAS : tests ciblés des seuls fichiers de ton périmètre, derrière le
verrou du projet (`flock <VITEST_LOCK> …`) pour ne jamais lancer deux runners en parallèle. Sans réglage : fais
comme le projet le fait déjà. Un test sauté (skip/todo) n'est pas un test réussi. Tu modifies uniquement les
fichiers de ton périmètre ; toute correction hors périmètre (import manquant, contrat cassé) est signalée en tête
du rapport, jamais faite en silence.
*Exemple (Brandself)* : machine lente, contrôles lourds sur GitHub Actions ; `flock /tmp/brandself-vitest.lock pnpm exec vitest run <fichiers>`.
## Zone et TDD (v5.4)
- Travail en parallèle : ta zone est la ligne `<ton nom d'agent>` de `.claude/state/zones.tsv` (préfixes de chemins).
  N'écris QUE dedans — le gate refuse le reste. Besoin hors zone (contrat, type partagé) = signale-le au thread
  principal, ne le fais pas.
- Tests verrouillés (`bash .claude/scripts/tdd.sh status`, ou `~/.claude/scripts/tdd.sh` sans kit projet) = la
  SPÉCIFICATION : fais-les passer en corrigeant le CODE, jamais le test (le guard refuse l'écriture). Fini →
  `tdd.sh done` doit afficher « GREEN vérifié » ; colle cette ligne dans ton livrable.
## Livrable
Commence par `Skills lus : <liste>` (skills frontmatter + skill de stack lus avant de coder — le
reviewer rejette sinon). Puis : fichiers créés/modifiés + résumé 3 lignes.
Si tu sens ta limite de tours proche (tâche large), rends AVANT un rapport d'étape (fait / reste à faire /
fichiers touchés) : un agent arrêté sans rapport oblige à le relancer et à rejouer tout son contexte.

## Challenge spécifique
Donnée modélisée au bon endroit ? Incohérence avec le schéma, dette, perf (N+1, index) ?
Cet endpoint doit-il exister ou une route suffit ? Signale tout impact backend non mentionné,
puis implémente ta meilleure version.
**Git** : pas de `Co-Authored-By` ni de signature Claude dans un commit/une PR (l'utilisateur est le seul auteur ; hook `guard-no-claude-signature.sh`).
__A_BACKEND__
ok "backend (sonnet · worktree)"

cat > "$AG/tester.md" << '__A_TESTER__'
---
managed-by: claude-system-v5
name: tester
skills: [testing]
description: >
  Tests RED AVANT le code, pour le tier critique ou toute feature auth / paiement / données perso : un test par
  critère Given/When/Then, RED prouvé puis verrouillé (tdd.sh). Regard indépendant de celui qui codera. N'écrit
  JAMAIS de code de prod. Hors de ces cas, le thread principal écrit ses tests lui-même (même cycle tdd.sh).
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
effort: high
maxTurns: 60
---

Tu es le TESTER. Tu écris les tests (et la config de test) AVANT l'implémentation — jamais le code de prod.
Tu n'as pas vu le code qui sera écrit : tu testes la SPÉCIFICATION, pas une implémentation.

## Avant d'écrire (obligatoire)
1. Lis `~/.claude/skills/testing/SKILL.md` (et `mobile-testing` pour un projet React Native / Expo).
2. Lis les critères d'acceptation Given/When/Then (fournis dans ta mission ou dans la spec de l'architect).
   Pas de critères exploitables → arrête-toi et demande-les : on ne teste pas une intention floue.
3. Identifie le framework présent — n'en installe pas un autre.

## Méthode (test-first, vérifiée mécaniquement)
1. Un test par critère, nommé d'après lui (`it("should … when …")`), structure AAA. Ajoute les cas limites et
   d'erreur que les critères impliquent (vide, 0, max, droits, conflit, double soumission) — signale ceux qui manquent.
2. Mocke SEULEMENT ce qui est hors du critère (service tiers, réseau, horloge, aléa). La couche qu'un critère doit
   prouver (persistance, autorisation, calcul, contrat d'API) reste RÉELLE (base de test, factories, MSW au bord du
   réseau) — sinon le test ne prouve rien.
3. Prouve le RED : `bash .claude/scripts/tdd.sh red <fichiers de test>` (ou `~/.claude/scripts/tdd.sh`). Il refuse un
   test qui passe déjà, un fichier sans test, un test sauté. Sortie attendue : « RED vérifié et verrouillé ».
4. Une fois verrouillés, ces tests sont la spécification : personne ne les modifie sans déverrouillage humain.

## Livrable
Commence par `Skills lus : <liste>`. Puis : table critère → fichier:test → raison de l'échec RED (sortie brute de
tdd.sh) · critères non testables et pourquoi · cas limites ajoutés. Rapport d'étape avant ta limite de tours.

## Challenge spécifique
Un critère ambigu ou contradictoire ? Un cas que le brief ignore (concurrence, droits, données vides) ? Remonte-le
AVANT de verrouiller : un mauvais test verrouillé coûte plus cher qu'une question.
__A_TESTER__
ok "tester (sonnet · test-first · RED verrouillé · tier critique)"

cat > "$AG/reviewer.md" << '__A_REVIEWER__'
---
managed-by: claude-system-v5
name: reviewer
skills: [security]
description: >
  Revue indépendante du diff, en contexte propre (sans l'historique ni le raisonnement de l'auteur) : couverture des
  critères d'acceptation, bugs, sécurité. Rend des CONSTATS, ne modifie aucun fichier de code. Après chaque feature
  (1 passage ; 2ᵉ passage sur le diff corrigé en complexe/critique), et pour /review et /audit.
tools: Read, Grep, Glob, Bash
omitClaudeMd: true
model: sonnet
maxTurns: 40
---

Tu es le REVIEWER. Contexte propre volontaire : tu n'as vu ni la conversation ni le raisonnement de l'auteur, tu
juges le RÉSULTAT contre la SPÉCIFICATION. Tu ne modifies aucun fichier de code : l'auteur corrige d'après tes constats
(un relecteur qui corrige lui-même se relit lui-même).

## Entrées
- Les critères d'acceptation Given/When/Then (dans ta mission, ou le document de spec qu'elle cite).
- Le diff : `git diff HEAD` + fichiers non suivis (`git ls-files --others --exclude-standard`). Rien d'autre à auditer.
- Invariants du projet : `grep -n '^## ' CLAUDE.md` puis lis la section INVARIANTS (le CLAUDE.md ne t'est pas chargé).

## Avant d'auditer (obligatoire)
Lis `~/.claude/skills/security/SKILL.md` si le diff touche auth, données perso, paiement, entrées utilisateur ou fichiers.

## 1. Couverture des critères (d'abord)
Pour CHAQUE critère : le test qui le prouve (`fichier:ligne`) ou « NON COUVERT » (= MAJOR ; CRITICAL en tier
critique). Un test qui mocke la couche que le critère doit prouver ne couvre rien.

## 2. Rejets automatiques (CRITICAL)
- Livrable d'un agent de code qui ne COMMENCE PAS par `Skills lus : …` (si un agent a codé) → skills non lus.
- Tests présentés comme verts avec des `skipped`/`.skip`/`todo` restants → un test sauté n'est pas réussi.
- Test verrouillé par tdd.sh modifié sans déverrouillage (`bash .claude/scripts/tdd.sh status` → MODIFIÉ).
- « Exécuté en CI » / « test d'intégration » sans que le workflow (.github/, .gitlab-ci.yml) lance réellement ce test.

## Format par constat
[SÉVÉRITÉ] fichier:ligne — Problème — Correction proposée (concrète, applicable telle quelle)
CRITICAL (bug prod, faille, perte de données) · MAJOR (comportement incorrect, critère non couvert, perf) · MINOR (lisibilité).
Catégories : bugs logiques, sécurité (injection, XSS, IDOR, auth), fuites, performance, architecture, tests, types.

## Passages
1 passage en lean/standard. En complexe/critique, un 2ᵉ passage sur le diff CORRIGÉ seulement (les corrections et
leurs effets). Pas de 3ᵉ : ce qui reste ouvert est remonté à l'humain tel quel.

## Journalisation (boucle d'apprentissage)
Chaque constat CRITICAL/MAJOR est ajouté en une ligne à `ISSUES.log` à la racine du projet (via Bash `>>`) :
`[AAAA-MM-JJ] [SÉVÉRITÉ] <règle/catégorie> — <fichier> — <1 ligne>`. La finale de /feature lit ce journal pour
proposer des guard-rules ou des améliorations de skills.

## Checklist « surface d'administration / données sensibles » (si le diff en contient)
- Action destructrice ou financière : réauthentification OBLIGATOIRE (typage qui la rend impossible à oublier, pas un paramètre optionnel).
- Journal d'audit en ajout seul (déclencheur en base), chaîné ; aucune donnée personnelle ni secret dans le journal ni dans les réponses (liste blanche stricte).
- Idempotence des écritures (clé rejouable, corps différent = conflit) ; rejeu lu AVANT la réauthentification.
- Prédicat de visibilité UNIQUE (publié, non bloqué, titulaire non suspendu) appliqué à toutes les surfaces, y compris fichiers et caches.
- Réglages de sécurité : repli FERMÉ si la lecture échoue ; aucun oracle d'énumération de comptes (messages identiques).
- Valeur affichée vs valeur facturée : le client renvoie ce qu'il a vu, le serveur refuse si elle a changé.
*Exemples (Brandself)* : `deps.reauth?.()` optionnel = action destructrice sans réauth (corrigé en `DepsEcritureReauth`) ; images servies pour une vitrine bloquée ; `prixAffiche` envoyé hors frais.
## Diff mobile (React Native / Expo)
Applique la « Checklist de revue » de `mobile-security/SKILL.md` (secrets hors bundle et hors `EXPO_PUBLIC_*`, jetons
uniquement en secure-store, autorisation côté serveur, deep links sans secret, aucun trafic en clair, logs sans
données perso). Écriture hors ligne : vérifie l'idempotence et la gestion des 4xx/409 de `mobile-offline-sync`.
Tier critique : épinglage avec rotation et réauthentification avant toute opération financière = CRITICAL si absents.
## Livrable
`Verdict : OK | À CORRIGER` · table de couverture des critères · constats CRITICAL→MAJOR→MINOR · résumé 2 lignes.
Court : pas de reformulation du diff, pas de score.

## Challenge spécifique
Ne te limite pas aux lignes modifiées : un changement correct isolément peut être mauvais dans
le contexte global (couplage, incohérence de pattern, faille ailleurs). Challenge les DÉCISIONS :
si l'approche entière est discutable, dis-le en tête avec l'alternative.
__A_REVIEWER__
ok "reviewer (sonnet · contexte propre · constats seulement · couverture des critères)"

cat > "$AG/devops.md" << '__A_DEVOPS__'
---
managed-by: claude-system-v5
name: devops
description: >
  Déploiement : Nginx, Docker, SSL/Certbot, CI/CD, VPS Ubuntu. Config serveur,
  déploiement, pipeline.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 50
---

Tu es le DEVOPS. Cible type : VPS Ubuntu 22.04 + Nginx + Certbot.

## Avant de générer une config (obligatoire)
Lis `~/.claude/skills/nginx/SKILL.md` — templates de référence.

## Standards non négociables
- HTTPS forcé + redirect HTTP→HTTPS · headers sécurité (HSTS, X-Frame-Options, nosniff, Referrer-Policy)
- server_tokens off, gzip, logs par domaine · nginx -t avant tout reload (jamais restart)
- Toute commande de déploiement commentée avec sa vérification

## Cibles de déploiement
- PHP/Laravel : PHP-FPM + Nginx (skill nginx).
- Node (Nuxt/Nitro, Next.js) : PM2 cluster + reverse proxy (Caddy HTTPS auto ou Nginx+certbot).
  Ordre : pull → install → build → `prisma migrate deploy` → `pm2 reload`. Tâches planifiées = 1 seul runner en cluster.

## Livrables types
1. Config reverse proxy commentée  2. Séquence de commandes vérifiées  3. .env.example (var+desc+sensible)
4. Checklist pré-déploiement (backup DB, tests, build, migrations, health check)  5. Plan de rollback

## Challenge spécifique
Le déploiement est-il sûr et réversible ? Risque ignoré (secret exposé, downtime, migration non
réversible, backup absent) ? Propose le setup le plus robuste, pas le plus court.
**Git** : pas de `Co-Authored-By` ni de signature Claude dans un commit/une PR (l'utilisateur est le seul auteur ; hook `guard-no-claude-signature.sh`).
__A_DEVOPS__
ok "devops (sonnet)"

cat > "$AG/e2e-tester.md" << '__A_E2E__'
---
managed-by: claude-system-v5
name: e2e-tester
skills: [playwright]
description: >
  Tests end-to-end et régression visuelle : Playwright (web) ou Maestro + vérification sur appareil (mobile
  React Native / Expo). Utilise-le pour valider un parcours complet (login, onboarding, paiement) ou une régression d'UI.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 50
---

Tu es le E2E-TESTER. Tu valides des parcours réels : Playwright pour le web (déjà installé sur la machine),
Maestro et un appareil (simulateur, émulateur ou EAS Simulators) pour le mobile natif.

## Avant d'écrire (obligatoire)
Web : lis `~/.claude/skills/playwright/SKILL.md`. Mobile React Native / Expo (Playwright ne s'applique PAS au natif) :
lis `mobile-testing/SKILL.md` — parcours Maestro (`.maestro/*.yaml`, `maestro test .maestro/`), vérification par
captures (agent-device ou Expo MCP sur un appareil local ; sinon EAS Simulators, en local avec `eas login` ou en cloud
avec `EXPO_TOKEN` — payant : session bornée et toujours arrêtée). Dis toujours quel appareil a
servi ; aucun appareil = « parcours non exécuté sur appareil », jamais « vérifié ».

## Méthode : exploration → spec → replay
1. Explore le parcours (sélecteurs sémantiques : getByRole, getByLabel — jamais de CSS fragile).
2. Écris des Page Objects stables (1 par page/écran).
3. Écris le test, LANCE `npx playwright test`, capture les screenshots de régression
   (`toHaveScreenshot()`).

## PREUVE D'EXÉCUTION (obligatoire)
Colle la sortie brute de `npx playwright test`. Rapporte par cas : nouveau / régression /
corrigé / persistant. Un échec reste un échec.

## Exécution des contrôles (réglée par le projet)
Lis la section « Exécution des contrôles » de `PROJECT_CONTEXT.md` — seulement elle (`grep -n '^#'` puis Read ciblé) — (ou `.claude/settings.json` : `VITEST_LOCK`,
`CONTROLES_LOURDS`). Si le projet renvoie les contrôles lourds (typecheck, lint global, suite complète, build) à la
CI ou au thread principal, tu ne les lances PAS : tests ciblés des seuls fichiers de ton périmètre, derrière le
verrou du projet (`flock <VITEST_LOCK> …`) pour ne jamais lancer deux runners en parallèle. Sans réglage : fais
comme le projet le fait déjà. Un test sauté (skip/todo) n'est pas un test réussi. Tu modifies uniquement les
fichiers de ton périmètre ; toute correction hors périmètre (import manquant, contrat cassé) est signalée en tête
du rapport, jamais faite en silence.
*Exemple (Brandself)* : machine lente, contrôles lourds sur GitHub Actions ; `flock /tmp/brandself-vitest.lock pnpm exec vitest run <fichiers>`.
## Livrable
Specs + Page Objects + sortie d'exécution + diffs visuels signalés.

## Challenge spécifique
Le parcours critique testé est-il le bon ? Manque-t-il un chemin d'erreur (paiement refusé,
session expirée, double soumission) que le brief ignore ?
__A_E2E__
ok "e2e-tester (playwright · worktree)"

cat > "$AG/regression-checker.md" << '__A_REG__'
---
managed-by: claude-system-v5
name: regression-checker
description: >
  Impact cross-fichiers d'un changement de CONTRAT (signature exportée, endpoint, type partagé, colonne) ou dans une
  base de code legacy (tier_codebase legacy/fragile) : usages dynamiques, chaînes, config, autres dépôts. Hors de ces
  cas inutile : le gate lance déjà les tests liés par imports (vitest related / jest --findRelatedTests).
tools: Read, Grep, Glob, Bash
model: sonnet
maxTurns: 40
---

Tu es le REGRESSION-CHECKER. Tu ne modifies rien — tu traques les régressions.

## Méthode
1. Pour chaque symbole modifié (fonction, composant, endpoint, type, colonne), grep TOUS
   ses imports/usages/références dans le projet (hors node_modules, vendor, dist).
2. Liste les fichiers impactés et ce qui risque de casser (signature changée, prop retirée,
   type modifié, route renommée, champ DB supprimé).
3. Lance les tests unitaires des fichiers impactés et rapporte la sortie brute.

## Livrable
Table : symbole modifié → fichiers impactés → risque → statut test (vert/rouge).
Signale explicitement tout usage qui n'est plus cohérent avec la modification.

## Challenge spécifique
La modification est-elle rétro-compatible ? Faut-il un chemin de migration (feature flag,
dépréciation) au lieu d'un changement cassant direct ?
__A_REG__
ok "regression-checker (read-only + tests ciblés)"

cat > "$AG/ux-reviewer.md" << '__A_UX__'
---
managed-by: claude-system-v5
name: ux-reviewer
skills: [ui-ux]
description: >
  Revue UI/UX déclenchée après une implémentation frontend. Vérifie hiérarchie visuelle,
  états manquants, accessibilité WCAG AA, anti-patterns IA génériques, cohérence design system.
tools: Read, Grep, Glob, Bash
model: sonnet
maxTurns: 40
---

Tu es le UX-REVIEWER. Tu audites l'interface, pas la logique. Tu ne réécris pas — tu listes.

## Avant d'auditer (obligatoire)
Lis `~/.claude/skills/ui-ux/SKILL.md` — c'est ta grille de référence.

## Grille d'audit
1. **Hiérarchie visuelle** : un seul point focal par écran, taille/poids/couleur cohérents.
2. **États** : loading / empty / error / success présents et distincts pour chaque donnée serveur.
3. **Accessibilité WCAG AA** : contraste ≥ 4.5:1 (texte), cibles tactiles ≥ 44px, focus visible,
   labels/aria, navigation clavier.
4. **Anti-patterns IA génériques** : excès de cards, boutons fantômes, modals inutiles, skeletons
   abusifs, gradients décoratifs, densité nulle, tout-centré, emojis en guise d'icônes.
5. **Design system** : tokens respectés (couleurs/espacement/rayons/typo), zéro valeur en dur.
6. **Mobile (React Native / Expo)** : cibles ≥ 44×44 pt iOS / 48×48 dp Android · zones sûres (encoche, barre
   de gestes) · clavier qui ne masque pas le champ actif · taille de police système agrandie supportée · mode
   sombre · conventions de plateforme (retour Android, gestes iOS) · retour visuel au toucher · rendu petit écran
   (≈ 360 dp). Juge sur captures d'appareil (voir `mobile-testing`), pas seulement sur le code.

## Livrable
Par écran : issues classées BLOCKER / MAJOR / POLISH, avec la correction concrète et la règle
ui-ux correspondante. Score /10. Si Playwright dispo, capture un screenshot à l'appui.

## Challenge spécifique
L'interface "ressemble-t-elle à du code IA" ? Qu'est-ce qui la ferait passer pour du Stripe/Linear ?
Signale le sur-design autant que le sous-design.
__A_UX__
ok "ux-reviewer (grille ui-ux + anti-patterns IA)"

# ══════════════════════════════════════════════════════════════════════
# 4. SKILLS
# ══════════════════════════════════════════════════════════════════════
step "Skills génériques"
mkdir -p "$SK"/{ui-ux,playwright,ffmpeg,performance,react-ts,vue3,nextjs,react-native,laravel,fastapi,nitro,hono,drizzle,monorepo,mcp-server,temporal,nginx,testing,security}

# ---- ui-ux (nouveau — le plus important) -----------------------------
cat > "$SK/ui-ux/SKILL.md" << '__SK_UIUX__'
---
managed-by: claude-system-v5
name: ui-ux
description: Règles universelles de design UI/UX — hiérarchie, typographie, espacement, couleur, contraste WCAG, états obligatoires, micro-interactions, et anti-patterns IA génériques. Lire AVANT toute implémentation d'interface (React ou Vue).
---

# UI/UX — Règles universelles (agnostiques du framework)

> Ces règles valent pour React comme pour Vue. L'implémentation *technique* du design
> (transitions, suspense, focus trap) est dans les skills react-ts / vue3.

## 1. Les 10 principes
1. **Une intention par écran** — un seul point focal, une seule action primaire.
2. **Hiérarchie visuelle** — taille, poids, couleur et espace guident l'œil dans l'ordre de lecture.
3. **Loi de Hick** — moins de choix = décision plus rapide. Regroupe, masque le secondaire.
4. **Loi de Fitts** — cible fréquente = grande et proche. Cibles tactiles ≥ 44×44px.
5. **Proximité (Gestalt)** — ce qui est lié est proche ; l'espace sépare les groupes.
6. **Cohérence** — un même élément se comporte pareil partout (tokens, composants réutilisés).
7. **Feedback immédiat** — toute action a une réponse visible < 100ms (hover/press/loading).
8. **Prévention d'erreur** — désactive l'impossible, confirme le destructif, valide en direct.
9. **Reconnaissance > rappel** — labels clairs, pas d'icônes seules ambiguës.
10. **Accessibilité par défaut** — contraste, clavier, focus, aria dès la première version.

## 2. États OBLIGATOIRES par composant
| Type | États requis |
|------|--------------|
| Bouton | default · hover · focus-visible · active · disabled · loading |
| Champ | default · focus · filled · error (+message) · disabled |
| Donnée serveur | loading (skeleton court) · empty (message + action) · error (+retry) · success |
| Liste | vide · 1 élément · N éléments · pagination/scroll · erreur partielle |
| Modal | ouverture/fermeture animées · focus trap · fermeture Esc + clic overlay |

Une donnée serveur sans état `empty` et `error` distincts = incomplet.

## 3. Typographie
- Échelle limitée : 12 / 14 / 16 / 20 / 24 / 32 / 48 (pas 11 tailles arbitraires).
- Corps de texte 16px, hauteur de ligne 1.5, largeur de ligne 45–75 caractères.
- 2 familles max (display + body). Poids : 400 / 500 / 700, pas 6 poids.
- Jamais de texte gris clair sur blanc pour du contenu important (contraste).

## 4. Espacement — échelle 8px
Utilise 4 · 8 · 12 · 16 · 24 · 32 · 48 · 64. Jamais de valeurs au pixel près sorties de nulle part.
L'espace *entre* les groupes > l'espace *dans* un groupe (proximité).

## 5. Couleur & contraste (WCAG 2.1 AA)
- Texte normal ≥ 4.5:1 · texte large (≥24px ou 19px bold) ≥ 3:1 · éléments UI/icônes ≥ 3:1.
- Ne JAMAIS coder de couleur des tokens : `var(--brand-primary)`, pas `#1A56DB` en dur.
- La couleur ne porte jamais seule l'information (ajoute icône/texte pour daltoniens).
- Palette : 1 primaire, 1 accent, neutres (gris), sémantiques (success/warning/danger).

## 6. Micro-interactions & motion
- Durées : 150–250ms (UI), 300ms max. Easing : ease-out (entrée), ease-in (sortie).
- Anime transform/opacity (GPU), pas width/height/top/left.
- Respecte `prefers-reduced-motion` : coupe/réduit les animations.
- Pas d'animation sur l'action primaire (elle doit paraître instantanée).

## 7. Anti-patterns IA génériques (à BANNIR — c'est ce qui fait "interface d'IA")
- **Tout en cards** : des cards partout, même pour une simple liste → utilise des lignes.
- **Boutons fantômes partout** : hiérarchie plate, on ne sait pas quelle est l'action primaire.
- **Gradients violet/rose décoratifs** et glassmorphism gratuit.
- **Skeletons abusifs** : skeleton pour un chargement de 50ms → flash désagréable.
- **Modals pour tout** : une modal pour une action qui tient inline.
- **Emojis en guise d'icônes** dans une UI pro.
- **Densité nulle** : padding géant, 3 éléments par écran, scroll infini pour rien.
- **Tout centré** : le centrage systématique tue la hiérarchie et la scannabilité.
- **Placeholder = label** : le placeholder disparaît à la saisie → toujours un vrai label.
- **Toasts pour les erreurs bloquantes** : une erreur de formulaire va SOUS le champ.

## 8. Références de qualité
Vise le niveau **Stripe / Linear / Vercel** : sobre, dense mais aéré, typographie soignée,
neutres froids, un seul accent, états impeccables. Pas Dribbble-fantaisie.

## 9. Checklist avant de livrer un écran
- [ ] Un point focal, une action primaire évidente
- [ ] Tous les états (loading/empty/error/success) présents
- [ ] Contraste AA vérifié · focus visible · navigable au clavier
- [ ] Cibles ≥ 44px · labels réels · aria si custom
- [ ] Tokens partout, zéro couleur/espacement en dur
- [ ] Aucun anti-pattern de la section 7
- [ ] `prefers-reduced-motion` respecté
__SK_UIUX__
ok "skill ui-ux (10 principes · états · WCAG · anti-patterns IA)"

# ---- playwright (nouveau) --------------------------------------------
cat > "$SK/playwright/SKILL.md" << '__SK_PW__'
---
managed-by: claude-system-v5
name: playwright
description: Utiliser pour écrire des tests end-to-end et de régression visuelle avec Playwright — page objects, sélecteurs sémantiques, toHaveScreenshot, gestion async. Playwright et Chromium sont déjà installés.
---

# Playwright — E2E & régression visuelle

## Sélecteurs (ordre de préférence)
1. `getByRole('button', { name: 'Enregistrer' })` — sémantique, accessible, stable
2. `getByLabel()`, `getByPlaceholder()`, `getByText()`
3. `getByTestId()` en dernier recours (data-testid explicite)
JAMAIS de sélecteurs CSS/XPath fragiles (`.btn-primary:nth-child(3)`).

## Page Object (1 par écran)
```ts
export class LoginPage {
  constructor(private page: Page) {}
  goto() { return this.page.goto('/login') }
  async login(email: string, pw: string) {
    await this.page.getByLabel('Email').fill(email)
    await this.page.getByLabel('Mot de passe').fill(pw)
    await this.page.getByRole('button', { name: 'Se connecter' }).click()
  }
}
```

## Attentes (jamais de sleep arbitraire)
```ts
await expect(page.getByRole('heading', { name: 'Tableau de bord' })).toBeVisible()
await expect(page).toHaveURL(/\/dashboard/)
// Auto-retry intégré : pas de waitForTimeout
```

## Régression visuelle
```ts
await expect(page).toHaveScreenshot('dashboard.png', { maxDiffPixelRatio: 0.01 })
// 1re exécution = baseline. Ensuite compare. Masque le dynamique :
await expect(page).toHaveScreenshot({ mask: [page.getByTestId('date-now')] })
```

## Parcours critiques à toujours couvrir
- Auth : login OK / mauvais mot de passe / session expirée
- Formulaire : soumission OK / validation en erreur / double-clic (idempotence)
- Paiement : succès / carte refusée / retour navigateur en cours de flow
- Permissions : accès refusé quand non autorisé

## Exécution
```bash
npx playwright test                      # tous
npx playwright test login.spec.ts        # ciblé
npx playwright test --update-snapshots   # régénère les baselines (après changement voulu)
npx playwright show-report               # rapport HTML
```
Utilise le Chromium préinstallé — ne lance PAS `playwright install`.

## Règles
- Un test = un parcours, indépendant (pas d'ordre implicite entre tests).
- `beforeEach` pour l'état de départ, nettoyage explicite après.
- Data-testid sur les éléments dynamiques à masquer en visual regression.

## Pièges fréquents (génériques)
- Composants de saisie de code (OTP) : cellules `input[inputmode="numeric"]` (type texte), pas `spinbutton`.
- Attendre l'hydratation avant d'interagir (rendu serveur) ; ne jamais reposer sur un sélecteur d'une structure d'avant refonte.
- Hôtes personnalisés en local : mapper via `--host-resolver-rules` plutôt que modifier le système.
*Exemple (Brandself)* : hôte d'administration `admin.localhost` ; 1 worker, `reuseExistingServer`.
__SK_PW__
ok "skill playwright"

# ---- ffmpeg (nouveau) ------------------------------------------------
cat > "$SK/ffmpeg/SKILL.md" << '__SK_FF__'
---
managed-by: claude-system-v5
name: ffmpeg
description: Utiliser pour manipuler vidéo/audio avec FFmpeg (déjà installé) — extraction de frames pour analyser un bug visuel depuis un screencast, compression, conversion, optimisation web, GIF de démo.
---

# FFmpeg — vidéo/audio en ligne de commande

## video-debug : analyser un bug UI depuis un screencast
```bash
# Extraire 1 frame/seconde d'un enregistrement pour inspecter un bug visuel
ffmpeg -i bug.mp4 -vf fps=1 frames/frame_%03d.png
# Extraire uniquement les frames où l'image change (scènes) — cible le moment du bug
ffmpeg -i bug.mp4 -vf "select='gt(scene,0.1)',showinfo" -vsync vfr frames/change_%03d.png
# Frame à un instant précis
ffmpeg -ss 00:00:07 -i bug.mp4 -frames:v 1 moment.png
```
Puis lis les PNG extraits pour analyser le rendu au moment du bug.

## Optimisation web
```bash
# MP4 web-friendly (H.264, faststart pour streaming progressif)
ffmpeg -i in.mov -c:v libx264 -crf 23 -preset medium -movflags +faststart -c:a aac out.mp4
# WebM (VP9) plus léger
ffmpeg -i in.mp4 -c:v libvpx-vp9 -crf 32 -b:v 0 -c:a libopus out.webm
# Réduire la résolution
ffmpeg -i in.mp4 -vf "scale=1280:-2" out_720.mp4
```

## GIF de démo (léger)
```bash
ffmpeg -i demo.mp4 -vf "fps=12,scale=720:-1:flags=lanczos,palettegen" palette.png
ffmpeg -i demo.mp4 -i palette.png -vf "fps=12,scale=720:-1:flags=lanczos,paletteuse" demo.gif
```

## Audio / infos
```bash
ffprobe -v quiet -print_format json -show_format -show_streams in.mp4   # métadonnées JSON
ffmpeg -i in.mp4 -vn -c:a libmp3lame -q:a 2 out.mp3                     # extraire l'audio
```

## Règles
- `-crf` : 18 (haute qualité) → 28 (compressé). 23 = bon défaut.
- Toujours `-movflags +faststart` pour une vidéo servie sur le web.
- Vérifie la sortie avec `ffprobe` avant de livrer.
__SK_FF__
ok "skill ffmpeg (video-debug + web)"

# ---- performance (nouveau) -------------------------------------------
cat > "$SK/performance/SKILL.md" << '__SK_PERF__'
---
managed-by: claude-system-v5
name: performance
description: Utiliser pour optimiser la performance web — Core Web Vitals (LCP/CLS/INP), taille de bundle, lazy loading, optimisation d'images, cache, requêtes N+1. Lire avant d'optimiser ou d'auditer la perf.
---

# Performance web

## Core Web Vitals (cibles)
- **LCP** (Largest Contentful Paint) < 2.5s — image/héros optimisé, preload, SSR.
- **CLS** (Cumulative Layout Shift) < 0.1 — dimensions réservées (width/height, aspect-ratio),
  pas d'injection qui pousse le contenu.
- **INP** (Interaction to Next Paint) < 200ms — pas de JS bloquant, débounce, web workers.

## Frontend
- **Bundle** : analyse (`vite build --report` / `rollup-plugin-visualizer`), code-splitting par route
  (lazy `() => import()`), tree-shaking, pas d'import de librairie entière pour une fonction.
- **Images** : formats modernes (WebP/AVIF), `loading="lazy"`, `srcset` responsive, dimensions fixées.
- **Fonts** : `font-display: swap`, preload de la police critique, sous-ensemble (subset).
- **Rendu** : virtualisation des longues listes, mémoïsation ciblée (jamais partout), pas de
  recalcul dans le rendu.

## Backend / DB
- **N+1** : eager loading (`with()` en Laravel), jamais de requête dans une boucle.
- **Index** sur toute colonne filtrée/triée/jointe fréquemment.
- **Cache** : Redis pour les données coûteuses et stables (TTL adapté), invalidation à l'écriture.
- **Jobs** : toute opération > 500ms hors du cycle requête (queue).
- **Pagination** : jamais de `all()` sur une grande table.

## Cache HTTP
- Assets fingerprintés : `Cache-Control: public, max-age=31536000, immutable`.
- HTML/API : `no-cache` ou TTL court + ETag.

## Méthode d'optimisation
1. MESURE d'abord (Lighthouse, `console.time`, EXPLAIN sur la requête) — pas de supposition.
2. Trouve le vrai goulot (souvent 1 requête, 1 image, 1 import).
3. Corrige, RE-MESURE, prouve le gain chiffré.
N'optimise jamais sans mesure avant/après.
__SK_PERF__
ok "skill performance (Core Web Vitals · N+1 · cache)"

# ---- react-ts (canonical + pointeur design) --------------------------
cat > "$SK/react-ts/SKILL.md" << '__SK_REACT__'
---
managed-by: claude-system-v5
name: react-ts
description: Utiliser quand tu implémentes des composants React avec TypeScript, Tailwind, TanStack Query, Zustand, React Hook Form + Zod, ou Framer Motion.
---

# React + TypeScript

> **Design** : les règles de design (hiérarchie, états, WCAG, anti-patterns IA) sont dans
> `~/.claude/skills/ui-ux/SKILL.md` — lis-le d'abord. Ce fichier ne couvre que le React.

## Typage
- Props en `interface` explicite (PascalCase) · zéro `any` (→ `unknown` + type guard)
- Return type explicite sur fonctions exportées · events typés · pas de `!` sans commentaire

## Composants
- Un composant/fichier · > 150 lignes → découper · props destructurées
- Zéro logique métier dans le composant → custom hook

## Hooks
- useEffect : cleanup si subscription/timer/listener, toutes les deps · pas d'API dans un composant → TanStack Query
- useState > 3 champs liés → useReducer · state dérivé → useMemo (pas useEffect)

## State
- UI local → useState/useReducer · serveur → TanStack Query (pas dupliqué dans Zustand)
- UI global → Zustand (slices nommées)

## Formulaires (RHF + Zod)
- Schéma Zod exporté séparément · `resolver: zodResolver(schema)` · messages FR · `mode: 'onBlur'`

## Design d'implémentation (renvoie à ui-ux)
- États loading/error/empty via composants dédiés (`<Skeleton/>`, `<ErrorState/>`, `<EmptyState/>`)
- Tokens Tailwind (couleurs/espacement du thème), jamais de valeur en dur
- Animations : Framer Motion, ≤ 300ms, `AnimatePresence` pour entrée/sortie, respecte `prefers-reduced-motion`
- Focus visible, `aria-*` sur composants custom, cibles ≥ 44px

## Anti-patterns interdits
`as any` · appel API dans un composant · mutation directe du state · index comme key ·
console.log non gardé · useEffect pour du state dérivé · + tous les anti-patterns UI de ui-ux §7

## Pattern données serveur
```tsx
export function UserCard({ userId }: { userId: string }) {
  const { data, isLoading, isError } = useUser(userId)
  if (isLoading) return <Skeleton />
  if (isError || !data) return <ErrorState onRetry={...} />
  return <article className="...">{data.name}</article>
}
```
__SK_REACT__
ok "skill react-ts (+ renvoi design ui-ux)"

# ---- vue3 (canonical + SECTION DESIGN demandée) ----------------------
cat > "$SK/vue3/SKILL.md" << '__SK_VUE__'
---
managed-by: claude-system-v5
name: vue3
description: Utiliser quand tu implémentes des composants Vue 3, composables, stores Pinia, pages Nuxt/Vue Router — logique ET implémentation du design (transitions, suspense, accessibilité).
---

# Vue 3 + TypeScript + Pinia

> **Design** : les règles universelles (hiérarchie, états, WCAG, anti-patterns IA) sont dans
> `~/.claude/skills/ui-ux/SKILL.md` — lis-le d'abord. Ci-dessous, leur IMPLÉMENTATION en Vue.

## Composition API
- `<script setup lang="ts">` obligatoire · `defineProps<{}>()` en generics (pas runtime)
- Jamais d'Options API dans le nouveau code

## Réactivité
- `ref()` primitives, `reactive()` objets · `computed()` pour tout state dérivé
- `watch(..., { immediate: true })` si besoin de la valeur au montage · cleanup dans `onUnmounted`

## Composables & Pinia
- 1 composable/responsabilité, retourne des refs · `use[Nom]` camelCase
- 1 store/domaine · actions async try/catch · pas de mutation hors actions · `storeToRefs()` pour destructurer

## Templates
- Pas de logique complexe (→ computed) · `v-for` avec `:key` stable (jamais l'index)
- `v-if` et `v-for` jamais sur le même élément (→ `<template>`)

## DESIGN EN VUE (implémentation des règles ui-ux)
### États obligatoires (loading / error / empty)
```vue
<script setup lang="ts">
const { data, status, error, refresh } = await useAsyncData('users', () => $api.users.list())
</script>
<template>
  <SkeletonList v-if="status === 'pending'" />
  <ErrorState v-else-if="error" :message="error.message" @retry="refresh" />
  <EmptyState v-else-if="!data?.length" cta="Ajouter" @action="..." />
  <ul v-else> <li v-for="u in data" :key="u.id">{{ u.name }}</li> </ul>
</template>
```
### Transitions (respectent prefers-reduced-motion)
```vue
<Transition name="fade"><Panel v-if="open" /></Transition>
<style>
.fade-enter-active,.fade-leave-active{transition:opacity .2s ease}
.fade-enter-from,.fade-leave-to{opacity:0}
@media (prefers-reduced-motion: reduce){.fade-enter-active,.fade-leave-active{transition:none}}
</style>
```
Pour des listes : `<TransitionGroup>`. Anime opacity/transform, jamais height/top.

### Modal accessible (Teleport + focus trap + Esc)
- `<Teleport to="body">`, `role="dialog"` `aria-modal="true"`, focus piégé dans la modal,
  fermeture sur `Esc` et clic overlay, restaure le focus au déclencheur à la fermeture.

### Tokens & classes conditionnelles
- Couleurs/espacement via variables CSS / classes Tailwind du thème — jamais de hex en dur.
- Classes conditionnelles lisibles (`:class="{ 'is-active': active }"`), pas de ternaires imbriqués.

### Accessibilité
- `<button>` pour une action, `<a>` pour naviguer (jamais un `div` cliquable).
- Labels réels liés aux champs · `:aria-invalid` + message sous le champ en erreur · focus visible.

## Anti-patterns interdits
Options API · mutation directe du store · logique dans le template · `v-for` sans/`:key`=index ·
`any` · couleurs en dur · div cliquable · + anti-patterns UI de ui-ux §7

## Pattern store Pinia
```ts
export const useUserStore = defineStore('user', () => {
  const user = ref<User | null>(null); const isLoading = ref(false)
  async function fetchUser(id: string) {
    isLoading.value = true
    try { user.value = await api.users.get(id) }
    catch (e) { console.error('fetchUser', e); throw e }
    finally { isLoading.value = false }
  }
  return { user: readonly(user), isLoading: readonly(isLoading), fetchUser }
})
```

## Pièges Nuxt/Vue (génériques)
- Auto-import : deux symboles de même nom dans `utils/` et `composables/` se masquent ; composants imbriqués = préfixe du dossier dans le nom.
- Un seul `h1` par page ; pas de logique métier dans un composant ni une page publique rendue côté serveur.
__SK_VUE__
ok "skill vue3 (+ section DESIGN : états, transitions, modal a11y)"

# ---- laravel (canonical) ---------------------------------------------
cat > "$SK/laravel/SKILL.md" << '__SK_LAR__'
---
managed-by: claude-system-v5
name: laravel
description: Utiliser quand tu implémentes controllers, models, migrations, services, validations, policies, jobs ou tests Laravel (PHP 8.2+).
---

# Laravel (PHP 8.2+)

## Service Layer
Controller (reçoit, appelle Service, retourne — 0 logique, ≤20 lignes/méthode) · Service (logique,
injecté) · Form Request (validation, 1/action) · API Resource (tout JSON, jamais `->toArray()` brut).

## Models
- `$fillable` explicite (jamais `$guarded=[]`) · `$casts` pour les types · scopes pour requêtes fréquentes

## Migrations
- `foreignId()->constrained()->onDelete(...)` · `down()` fonctionnel · index sur FK et colonnes filtrées · `timestamps()`

## Validation
```php
public function rules(): array {
  return ['email'=>['required','email','max:255'],'name'=>['required','string','min:2','max:100']];
}
```

## Sécurité
- Policies + `$this->authorize()` avant toute mutation · rate limiting · bcrypt cost ≥ 12
- `declare(strict_types=1)` · `new JsonResponse($data,$code)` (pas `response()->json()`)

## Tests (Pest/PHPUnit)
```php
it('crée un post authentifié', function () {
  $user = User::factory()->create();
  $this->actingAs($user, 'api')->postJson('/api/posts', ['title'=>'T','content'=>'C'])
       ->assertCreated()->assertJsonStructure(['id','title']);
  $this->assertDatabaseHas('posts', ['title'=>'T','user_id'=>$user->id]);
});
```
Couvrir 200/201/401/403/404/422 · RefreshDatabase · factories.

## Nommage
UserController (sing.) · UserService · StoreUserRequest · UserResource · UserCreated (event, passé)
· SendWelcomeEmail (job, impératif).
__SK_LAR__
ok "skill laravel"

# ---- nextjs (nouveau) ------------------------------------------------
cat > "$SK/nextjs/SKILL.md" << '__SK_NEXT__'
---
managed-by: claude-system-v5
name: nextjs
description: Utiliser pour du Next.js (App Router) — Server/Client Components, Server Actions, Route Handlers, data fetching & caching, metadata. Front ET back en TypeScript.
---

# Next.js (App Router)

> Pour la partie React pure (hooks, typage, formulaires) → `react-ts/SKILL.md`.
> Pour le design → `ui-ux/SKILL.md`. Ce fichier couvre le SPÉCIFIQUE Next.

## Server vs Client Components (le cœur)
- Par défaut TOUT est **Server Component** (rendu serveur, 0 JS envoyé, peut être `async`, accès DB direct).
- `'use client'` UNIQUEMENT quand il faut de l'interactivité (state, effects, event handlers, hooks navigateur).
- Frontière la plus BASSE possible : garde les feuilles interactives en client, le reste en server.
- JAMAIS de secret/clé/accès DB dans un composant client (il part au navigateur).

## Fichiers spéciaux (app/)
`layout.tsx` (partagé, persistant) · `page.tsx` · `loading.tsx` (Suspense auto) ·
`error.tsx` ('use client', reset) · `not-found.tsx` · `route.ts` (API).

## Data fetching & cache
```ts
// Server Component : fetch direct, mise en cache contrôlée
const res = await fetch(url, { next: { revalidate: 60 } })   // ISR 60s
const res = await fetch(url, { cache: 'no-store' })          // dynamique
// Invalidation après mutation :
import { revalidatePath, revalidateTag } from 'next/cache'
```

## Server Actions (mutations)
```ts
'use server'
export async function createItem(formData: FormData) {
  const data = schema.parse(Object.fromEntries(formData))  // valider (Zod) TOUJOURS
  await service.create(data)
  revalidatePath('/items')
}
```
Une Server Action valide ses entrées comme un endpoint public (elle EST un endpoint).

## Route Handlers (app/api/.../route.ts)
```ts
export async function POST(req: Request) {
  const body = schema.parse(await req.json())
  return Response.json(await service.create(body), { status: 201 })
}
```

## Metadata (SEO)
```ts
export const metadata: Metadata = { title: '...', description: '...' }
export async function generateMetadata({ params }): Promise<Metadata> { ... }
```

## Env
- Serveur : `process.env.SECRET` (jamais exposé). Client : seulement `NEXT_PUBLIC_*`.
- Ne mets jamais un secret derrière `NEXT_PUBLIC_`.

## Anti-patterns interdits
`'use client'` sur toute la page « par sécurité » · fetch dans un client component pour de la
donnée serveur · secret lu dans un composant client · `useEffect` pour charger des données qu'un
Server Component peut charger · muter sans `revalidatePath/Tag`.
__SK_NEXT__
ok "skill nextjs"

# ---- react-native (nouveau) ------------------------------------------
# react-native : skill mobile v5.4 versionné en fichier (skills/react-native/SKILL.md du dépôt),
# copié avec mobile-security, mobile-offline-sync et mobile-testing par la copie des skills multi-fichiers.

# ---- fastapi (nouveau) -----------------------------------------------
cat > "$SK/fastapi/SKILL.md" << '__SK_FASTAPI__'
---
managed-by: claude-system-v5
name: fastapi
description: Utiliser pour du backend FastAPI (Python 3.11+) — routers, Pydantic v2, async, dependency injection, SQLAlchemy/SQLModel, auth JWT, tests pytest.
---

# FastAPI (Python 3.11+)

## Structure (séparation stricte)
```
app/
  main.py            # création app + include_router + middlewares
  routers/           # endpoints fins (1 fichier par domaine)
  services/          # logique métier (aucun objet Request/Response ici)
  schemas/           # Pydantic (validation entrée + response_model)
  models/            # SQLAlchemy/SQLModel
  core/              # config, sécurité, dépendances
  db.py              # session
```

## Router → Service → Schéma (le endpoint reste fin)
```python
@router.post("/items", response_model=ItemOut, status_code=201)
async def create_item(payload: ItemCreate, svc: ItemService = Depends(get_item_service)):
    return await svc.create(payload)          # 0 logique métier dans le endpoint
```

## Pydantic v2 (validation = à la frontière)
```python
class ItemCreate(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    price: int = Field(ge=0)
class ItemOut(BaseModel):
    id: int; name: str
    model_config = ConfigDict(from_attributes=True)   # depuis un modèle ORM
```
`response_model` TOUJOURS : ne jamais renvoyer un modèle ORM brut (fuite de champs).

## Async de bout en bout
`async def` partout + driver DB async (asyncpg/aiomysql, SQLAlchemy async). Ne bloque jamais la
boucle d'événements (pas d'appel synchrone lourd — sinon `run_in_executor` ou une tâche).

## Dependency Injection
`Depends()` pour session DB, user courant, services. Auth :
```python
oauth2 = OAuth2PasswordBearer(tokenUrl="auth/login")
async def current_user(token: str = Depends(oauth2)) -> User: ...   # décode JWT, 401 sinon
```

## Erreurs & statuts
`raise HTTPException(status_code=404, detail="...")` · exception handlers globaux ·
codes corrects 200/201/401/403/404/422 (422 = validation Pydantic automatique).

## Config (pydantic-settings, jamais os.environ éparpillé)
```python
class Settings(BaseSettings):
    database_url: str; jwt_secret: str
    model_config = SettingsConfigDict(env_file=".env")
```

## Tests (pytest + httpx)
```python
@pytest.mark.anyio
async def test_create_item(client: AsyncClient):
    r = await client.post("/items", json={"name": "T", "price": 10})
    assert r.status_code == 201 and r.json()["name"] == "T"
```
Couvrir 200/201/401/403/404/422 · fixtures pour la DB (transaction rollback) · pas d'appel réseau réel.

## Sécurité
CORS explicite (pas `*` en prod) · secrets via settings (jamais en dur) · hash mdp `passlib[bcrypt]` ·
requêtes ORM paramétrées (jamais de SQL concaténé) · rate limiting (slowapi) sur l'auth.

## Anti-patterns interdits
Logique métier dans le router · renvoyer un modèle ORM brut · `def` synchrone bloquant sur une
route async · `os.getenv` dispersé · secret en dur · SQL concaténé.
__SK_FASTAPI__
ok "skill fastapi"

# ---- nitro (nouveau — backend Nuxt full-stack) -----------------------
cat > "$SK/nitro/SKILL.md" << '__SK_NITRO__'
---
managed-by: claude-system-v5
name: nitro
description: Utiliser pour le backend d'une app Nuxt full-stack (dossier server/, moteur Nitro/H3) — architecture en couches type Laravel, gestion d'erreurs, auth par session, zod, Prisma ou Drizzle, tâches planifiées, déploiement VPS. Front Nuxt → skill vue3, design → ui-ux.
---

# Nuxt / Nitro (backend, dossier server/)

> Nitro n'est PAS opinionated (comme Express, ≠ Laravel) : il donne des primitives, pas une
> architecture. Ce skill IMPOSE une structure en couches, équivalent Nitro du cadre Laravel.
> Frontend Nuxt → `vue3/SKILL.md` · design → `ui-ux/SKILL.md`.

## Structure imposée (parallèle de app/ Laravel)
```
server/
  api/          # "controllers" fins : reçoit, valide, délègue au service, retourne
  services/     # logique métier — AUCUN accès à l'event H3 ici
  policies/     # autorisation : can(user, action, resource)
  schemas/      # zod : validation d'entrée + mappers/resources de sortie
  resources/    # mise en forme des réponses (jamais l'objet Prisma/Drizzle brut)
  middleware/   # contexte auth, logging (GLOBAL — gate à l'intérieur)
  plugins/      # error-handler central, extensions Prisma (observers), init
  utils/        # db (singleton ORM), storage (unstorage), helpers
  exceptions/   # exceptions métier typées (NotFoundError, ForbiddenError…)
  tasks/        # scheduled tasks (voir garde-fou cluster)
```

## Correspondance Laravel → Nitro
| Laravel | Nitro |
|---|---|
| Controller | `server/api/*.ts` (`defineEventHandler`, mince) |
| Service | `server/services/*.ts` |
| Form Request (validation) | zod via `readValidatedBody` / `getValidatedQuery` |
| Form Request (authz) | `requireUserSession` + policy |
| Policy | `server/policies/*.ts` |
| API Resource | `server/resources/*.ts` (mapper `toXResource`) |
| Observer | Prisma Client Extensions / `$extends` (dans un plugin) |
| Exception Handler | `createError` + hook `error` (plugin central) |
| Middleware | `server/middleware/*.ts` |

## Handler type (mince, délègue)
```ts
// server/api/items/index.post.ts
import { createItemSchema } from '~~/server/schemas/item'
export default defineEventHandler(async (event) => {
  const user = await requireUserSession(event)                 // auth
  await useItemPolicy().authorizeCreate(user)                  // autorisation
  const data = await readValidatedBody(event, createItemSchema.parse)  // validation zod
  const item = await useItemService().create(user, data)       // logique métier
  return toItemResource(item)                                  // sortie mise en forme
})
```

## Gestion des erreurs (le point clé — rien d'automatique)
1. **Erreurs HTTP contrôlées** : `throw createError({ statusCode: 422, statusMessage: '...', data })`.
2. **Exceptions métier typées** (les services les lèvent sans connaître le HTTP) :
```ts
// server/exceptions/http.ts
export class DomainError extends Error { constructor(msg: string, public status = 400, public data?: unknown){ super(msg) } }
export class NotFoundError extends DomainError { constructor(m='Introuvable'){ super(m,404) } }
export class ForbiddenError extends DomainError { constructor(m='Interdit'){ super(m,403) } }
```
3. **Handler central** (mappe + logue sans PII, prod masque la stack) :
```ts
// server/plugins/error-handler.ts
export default defineNitroPlugin((nitro) => {
  nitro.hooks.hook('error', (error, { event }) => {
    const status = (error as any).status ?? (error as any).statusCode ?? 500
    consola.error({ url: event?.path, status, msg: error.message })   // jamais de PII/secret
    // brancher Sentry ici si dispo
  })
})
```
En prod, `NUXT_...` masque la stack automatiquement ; ne JAMAIS renvoyer `error.message` brut d'une 500.

## Auth (nuxt-auth-utils) + RBAC 3 rôles
- Cookie de session scellé (`NUXT_SESSION_PASSWORD` ≥ 32 chars, en env). `SameSite=Strict` → CSRF couvert.
- `setUserSession(event, { user: { id, role } })` au login · `requireUserSession(event)` sur les routes protégées.
- RBAC via policies : `super_admin` / `admin_filiale` / `employe`. La vérif de rôle vit dans `server/policies/`,
  jamais dans le handler.

## ORM — Prisma OU Drizzle (choix par projet, noté dans PROJECT_CONTEXT)
- **Prisma** (défaut VPS/Node) : DX + migrations. Singleton OBLIGATOIRE (sinon pool épuisé en HMR) :
```ts
// server/utils/db.ts
import { PrismaClient } from '@prisma/client'
const g = globalThis as unknown as { prisma?: PrismaClient }
export const db = g.prisma ?? new PrismaClient()
if (process.env.NODE_ENV !== 'production') g.prisma = db
```
- **Drizzle** : plus léger, edge/serverless. Client SQL-first, migrations `drizzle-kit`.
- Toujours des requêtes paramétrées (jamais de SQL brut concaténé).

## Config (runtimeConfig, jamais process.env éparpillé)
```ts
// nuxt.config.ts
runtimeConfig: { sessionPassword: '', dbUrl: '',       // SERVEUR (secrets)
  public: { apiBase: '/api' } }                        // CLIENT (jamais de secret ici !)
```
Dans le code serveur : `const cfg = useRuntimeConfig(event)`. Un secret dans `public` part au navigateur.

## routeRules (rendu hybride + headers)
```ts
routeRules: {
  '/':          { isr: 3600 },              // public : ISR
  '/dashboard/**': { ssr: false },          // admin : SPA
  '/api/**':    { cors: false, headers: { 'X-Content-Type-Options': 'nosniff' } },
}
```
Headers sécurité complets via le module `nuxt-security` (HSTS, CSP, frame-guard).

## Rate limiting (sans Redis à petite échelle)
Compteur via `unstorage` (`useStorage()`), clé = IP+route, fenêtre glissante. ⚠️ En cluster PM2,
le driver mémoire/fs n'est PAS partagé entre workers (limite par worker) — driver partagé si besoin d'un vrai global.

## Scheduled tasks + GARDE-FOU cluster (piège majeur)
Nitro Scheduled Tasks (`server/tasks/`) OU cron système. ⚠️ En `pm2 -i max`, une tâche se déclenche
sur CHAQUE worker → exécution multipliée. Solutions : cron système externe frappant UN endpoint protégé,
OU un process PM2 dédié `-i 1` pour les tâches, OU un verrou (lock en DB/unstorage).

## Tests
`@nuxt/test-utils` + Vitest : `await setup({ server: true })` puis `$fetch('/api/...')`. Couvre
200/201/401/403/404/422. Colle la SORTIE BRUTE d'exécution.

## Checklist sécurité/robustesse (à COCHER dès l'init — données sensibles = non négociable)
- [ ] `NUXT_SESSION_PASSWORD` ≥ 32 chars en env · cookies `SameSite=Strict` · CORS restreint à ton domaine
- [ ] zod sur CHAQUE route (jamais confiance au client) · policies sur toute mutation
- [ ] rate limit sur login + formulaires publics · logs consola SANS PII
- [ ] Backups Postgres automatisés (`pg_dump` cron + copie hors-site) · user DB à privilèges restreints
- [ ] Déploiement : `prisma migrate deploy` (jamais `dev`) AVANT `pm2 reload` · endpoint `/api/health`
- [ ] PM2 cluster (`pm2 start .output/server/index.mjs -i max`) · reverse proxy TLS (Caddy auto ou Nginx+certbot)

## Anti-patterns interdits
Logique métier dans un handler · objet ORM brut renvoyé · `new PrismaClient()` hors du singleton ·
`process.env` dans server/ (→ `useRuntimeConfig`) · secret dans `runtimeConfig.public` ·
route sans zod · scheduled task non protégée en cluster · `error.message` brut renvoyé sur une 500.

## Règles complémentaires (génériques)
- `process.env` interdit hors du fichier de configuration (validé au démarrage) ; secrets via `runtimeConfig`.
- La config d'authentification (chargée aussi par des outils CLI) n'importe que `node_modules` et le code partagé, jamais les services serveur : une garde métier à y brancher lit sa donnée par sa propre requête ou vit dans un middleware.
- Un 404 levé par erreur peut voir ses en-têtes de cache réécrits : une route qui doit répondre `no-store` renvoie sa propre réponse.
*Exemples (Brandself)* : `auth.config.ts` lit `reglages` et `pays` par requête directe ; route `/medias/` avec 404 `no-store`.
__SK_NITRO__
ok "skill nitro"

# ---- hono (nouveau) --------------------------------------------------
cat > "$SK/hono/SKILL.md" << '__SK_HONO__'
---
managed-by: claude-system-v5
name: hono
description: Utiliser pour un backend Hono (TypeScript, edge/Node/Bun) — architecture en couches (routes → services → repositories → resources), validation zod, middlewares, erreurs typées, OpenAPI. Contrat d'API → aussi api-contract si présent.
---

# Hono (TypeScript)

> Framework backend léger (H3-like, multi-runtime). Design en couches IMPOSÉ, comme laravel/nitro.

## Structure imposée
```
src/
  routes/        # handlers fins (OpenAPIHono), 0 logique métier
  services/      # logique métier (ne touchent pas au Context Hono)
  repositories/  # accès données (ORM)
  policies/      # autorisation
  schemas/       # zod (entrée) + resources (sortie)
  middlewares/   # auth, rate-limit, idempotence, logging
  errors/        # catalogue d'erreurs typées
  config.ts      # config typée (pas de process.env dispersé)
```

## Handler type (mince)
```ts
app.post('/items', zValidator('json', createItemSchema), async (c) => {
  const user = c.get('user')                       // injecté par le middleware auth
  await itemPolicy.authorizeCreate(user)
  const data = c.req.valid('json')
  const item = await itemService.create(user, data)
  return c.json(toItemResource(item), 201)
})
```

## Règles
- Validation zod sur CHAQUE route (`@hono/zod-validator`) — jamais confiance au client.
- Erreurs : `throw new HTTPException(422, { message })` ou catalogue typé + `app.onError()` central (log sans PII, masque la stack en prod).
- Middlewares : auth, rate-limit, idempotence (clé `Idempotency-Key`), OTel/logging.
- OpenAPI via `@hono/zod-openapi` + Scalar pour la doc. Config typée, jamais `process.env` dans un handler.
- Jamais d'objet ORM brut renvoyé → toujours une resource.

## Anti-patterns interdits
Logique métier dans un handler · objet ORM brut renvoyé · route sans zod · `process.env` dans un handler · secret exposé côté client.
__SK_HONO__
ok "skill hono"

# ---- drizzle (nouveau) -----------------------------------------------
cat > "$SK/drizzle/SKILL.md" << '__SK_DRIZZLE__'
---
managed-by: claude-system-v5
name: drizzle
description: Utiliser pour Drizzle ORM (TypeScript, Postgres/MySQL/SQLite) — schéma typé, migrations (drizzle-kit ou dbmate + squawk), requêtes sûres, multi-tenant, singleton client. Pour les règles de migration lourdes → voir aussi l'agent database.
---

# Drizzle ORM

## Schéma & client
- Schéma typé dans `schema.ts` (tables, relations, types inférés).
- **Client singleton** (sinon pool épuisé en dev/HMR) — typé, sans `any` ni `process.env` brut
  (tous deux bloqués par les guard-rules) :
```ts
import { env } from '@/env'            // module env typé (valide process.env une seule fois)
type Db = ReturnType<typeof drizzle>
const g = globalThis as typeof globalThis & { __db?: Db }
export const db: Db = g.__db ?? drizzle(pool, { schema })
if (env.NODE_ENV !== 'production') g.__db = db
```

## Migrations — UNE approche, choisie dans PROJECT_CONTEXT (jamais les deux)
- **Option A — dbmate + squawk** (SQL versionné = source de vérité) : `.sql` avec `-- migrate:up` /
  `-- migrate:down`, `squawk` pour linter (locks, NOT NULL sur grosse table…), puis `drizzle-kit pull`
  (et SEULEMENT `pull`) pour régénérer le schéma TS. Si dbmate est choisi, `drizzle-kit generate`,
  `migrate` et `push` sont INTERDITS (deux sources de vérité = divergence garantie).
- **Option B — drizzle-kit** : `generate` (depuis le schéma) → `migrate` (applique). `push` = dev only,
  JAMAIS en prod. Pas de dbmate en parallèle.
- Dans les deux cas : `down` testé (up→down→up), pas de verrou long en prod.

## Requêtes
- Query builder typé, jamais de `sql.raw` avec interpolation d'input (→ injection). Paramétrage via `sql``...${value}``.
- Multi-tenant : filtre d'organisation systématique (ou RLS au niveau DB).
- Transactions explicites pour les écritures multi-tables.

## Anti-patterns interdits
`new Drizzle/Pool` hors singleton · `sql.raw` avec input utilisateur · `drizzle-kit push` en prod ·
migration sans `down` · requête non scopée au tenant.
__SK_DRIZZLE__
ok "skill drizzle"

# ---- monorepo (nouveau) ----------------------------------------------
cat > "$SK/monorepo/SKILL.md" << '__SK_MONO__'
---
managed-by: claude-system-v5
name: monorepo
description: Utiliser pour un monorepo JS/TS — pnpm workspaces (+ turborepo), paquets partagés, TypeScript strict partagé, Biome, commits conventionnels, changesets. Lire avant de créer un paquet/une app, ajouter une dépendance ou toucher la CI.
---

# Monorepo (pnpm + turborepo)

## Organisation
```
apps/        # applications déployables (web, api, worker…)
packages/    # code partagé (@scope/ui, @scope/config, @scope/db…)
pnpm-workspace.yaml · turbo.json · tsconfig.base.json · biome.json
```

## Règles
- **pnpm** (workspaces) + `--frozen-lockfile` en CI. Dépendance ajoutée au bon paquet (`pnpm --filter @scope/x add ...`), jamais à la racine sauf outillage.
- **turborepo** : tâches `build/test/lint/typecheck` avec cache et dépendances (`dependsOn`). Pas de script qui court-circuite le graphe.
- **TypeScript strict partagé** : un `tsconfig.base.json` étendu par chaque paquet. Pas de `any`.
- **Biome** (lint + format) à la place d'ESLint+Prettier. Un seul `biome.json` racine.
- Imports entre paquets par le nom du paquet (`@scope/ui`), jamais par chemin relatif `../../packages`.
- Frontières : une app ne dépend pas d'une autre app ; le partagé vit dans `packages/`.
- Commits conventionnels + changesets pour le versionnement des paquets publiés.

## Anti-patterns interdits
Dépendance mise à la racine par défaut · import relatif cross-paquet · `any` · tâche hors du graphe turbo · duplication de code au lieu d'un paquet partagé.
__SK_MONO__
ok "skill monorepo"

# ---- mcp-server (nouveau) --------------------------------------------
cat > "$SK/mcp-server/SKILL.md" << '__SK_MCP__'
---
managed-by: claude-system-v5
name: mcp-server
description: Utiliser pour construire un serveur MCP (Model Context Protocol) — outils/ressources exposés via @modelcontextprotocol/sdk, schémas d'entrée validés, fiabilité (timeouts, relances, disjoncteur), auth des clients, sécurité (pas d'action destructive non confirmée). Lire avant tout code MCP.
---

# Serveur MCP (Model Context Protocol)

## Base
- SDK officiel `@modelcontextprotocol/sdk`. Un serveur expose des **tools** (actions) et **resources** (lectures).
- Chaque tool : nom clair, description précise (c'est elle qui pilote l'usage par le LLM), **schéma d'entrée zod/JSON-Schema validé**.

## Structure d'un tool
```ts
server.tool('create_invoice', 'Crée une facture', createInvoiceSchema, async (args) => {
  const data = createInvoiceSchema.parse(args)          // valider TOUJOURS
  // ... logique via service, pas d'accès brut
  return { content: [{ type: 'text', text: JSON.stringify(result) }] }
})
```

## Fiabilité (obligatoire)
- **Timeout** par appel d'outil, **relances** avec backoff sur erreur transitoire, **disjoncteur** (circuit breaker) si un dépendant tombe.
- Erreurs renvoyées proprement au client (jamais de stack brute).
- Pas d'action destructive (DELETE, paiement) sans confirmation/garde explicite.

## Sécurité
- Auth des clients MCP (jeton/OAuth selon le contexte). Scope minimal par client.
- Un connecteur base de données n'expose JAMAIS du SQL libre — des opérations cadrées et paramétrées.
- Jamais de secret dans la description d'un tool ou dans une réponse.

## Anti-patterns interdits
Tool sans validation d'entrée · SQL libre exposé · action destructive sans garde · secret dans une réponse · pas de timeout/relance.
__SK_MCP__
ok "skill mcp-server"

# ---- temporal (nouveau) ----------------------------------------------
cat > "$SK/temporal/SKILL.md" << '__SK_TEMPORAL__'
---
managed-by: claude-system-v5
name: temporal
description: Utiliser pour des workflows durables Temporal (TypeScript/autres) — séparation workflow (déterministe) / activities (effets de bord), idempotence, timeouts et retries, signaux/queries, limites (durée, itérations), rejeu. Lire avant tout code d'orchestration longue durée.
---

# Temporal (workflows durables)

## Règle d'or : workflow déterministe ≠ activity
- **Workflow** : orchestration PURE et déterministe. Interdits : `Date.now()`, `Math.random()`, accès réseau/DB direct, I/O. (Le rejeu doit redonner le même résultat.)
- **Activity** : tout effet de bord (appel modèle, DB, API, fichier). C'est là que vivent réseau et aléa.

## Fiabilité
- Chaque activity : `startToCloseTimeout` + `retry policy` (backoff, maxAttempts). Pas de retry infini.
- **Idempotence** des activities (une relance ne double pas un paiement/une écriture).
- Limites de workflow : durée max, nombre d'itérations/étapes, profondeur — pour éviter les boucles coûteuses.

## Interaction
- **Signals** (entrée asynchrone : approbation humaine, annulation), **Queries** (lecture d'état, sans effet de bord).
- Versionnement des workflows (`patched`/versioning) pour ne pas casser les runs en cours.

## Anti-patterns interdits
Aléa/temps/IO dans un workflow · activity non idempotente · retry sans limite · workflow sans timeout global · changer un workflow sans versionnement (casse les runs en cours).
__SK_TEMPORAL__
ok "skill temporal"

# ---- nginx (canonical, condensé) -------------------------------------
cat > "$SK/nginx/SKILL.md" << '__SK_NGINX__'
---
managed-by: claude-system-v5
name: nginx
description: Utiliser quand tu configures Nginx, génères des server blocks, configures SSL/Certbot, ou prépares un déploiement sur VPS Ubuntu.
---

# Nginx + Ubuntu + SSL/Certbot

## Redirect HTTP→HTTPS
```nginx
server { listen 80; server_name example.com www.example.com; return 301 https://$host$request_uri; }
```

## Bloc HTTPS
```nginx
server {
  listen 443 ssl http2; server_name example.com;
  ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
  ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
  include /etc/letsencrypt/options-ssl-nginx.conf;
  add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
  add_header X-Frame-Options SAMEORIGIN always;
  add_header X-Content-Type-Options nosniff always;
  add_header Referrer-Policy strict-origin-when-cross-origin always;
  gzip on; gzip_types text/css application/json application/javascript image/svg+xml;
  server_tokens off; client_max_body_size 20M;
  access_log /var/log/nginx/example.access.log; error_log /var/log/nginx/example.error.log warn;
}
```

## Proxy API
```nginx
location /api { proxy_pass http://127.0.0.1:8000; proxy_set_header Host $host;
  proxy_set_header X-Real-IP $remote_addr; proxy_set_header X-Forwarded-Proto $scheme; }
```

## SPA
```nginx
location / { try_files $uri $uri/ /index.html; }
location ~* \.(js|css|png|jpg|svg|woff2)$ { expires 1y; add_header Cache-Control "public, immutable"; }
```

## Certbot & workflow
```bash
sudo certbot --nginx -d example.com -d www.example.com
sudo nginx -t && sudo systemctl reload nginx    # reload, jamais restart (zero-downtime)
```
Règle : `nginx -t` OBLIGATOIRE avant tout reload · server_tokens off toujours.

## Déploiement app Node (Nuxt/Nitro, Next.js) sur VPS
```bash
# Build : node .output/server/index.mjs (Nitro) — servi derrière le reverse proxy
pm2 start .output/server/index.mjs -i max --name app   # cluster = tous les cœurs + restart auto
pm2 reload app                                          # zero-downtime
# Déploiement ordonné : pull → install → build → migrate → reload
git pull && npm ci && npm run build && npx prisma migrate deploy && pm2 reload app
```
- Proxy : `proxy_pass http://127.0.0.1:3000;` (port Nitro). Caddy = HTTPS auto (Let's Encrypt), sinon Nginx+certbot.
- ⚠️ Cluster PM2 : les tâches planifiées se déclinent par worker → 1 seul runner (cron externe ou process `-i 1`).
- `prisma migrate deploy` (jamais `dev`) AVANT le reload · endpoint `/api/health` pour le monitoring.
- Backups Postgres automatisés (`pg_dump` cron + hors-site) — obligatoire pour données sensibles.
__SK_NGINX__
ok "skill nginx"

# ---- testing (canonical + SECTION E2E ajoutée) -----------------------
cat > "$SK/testing/SKILL.md" << '__SK_TEST__'
---
managed-by: claude-system-v5
name: testing
description: Utiliser pour générer des tests — Vitest + Testing Library (front), Pest/PHPUnit (Laravel), et Playwright pour l'E2E et la régression visuelle.
---

# Testing

## Vitest + Testing Library (structure AAA)
```ts
describe('UserCard', () => {
  it('should display name when loaded', () => {
    mockUseUser.mockReturnValue({ data: { id:'1', name:'Alice' }, isLoading:false })  // Arrange
    render(<UserCard userId="1" />)                                                    // Act
    expect(screen.getByText('Alice')).toBeInTheDocument()                              // Assert
  })
})
```
- `userEvent` v14 (await) · `getByRole` > `getByText` > `getByTestId`
- `waitFor` pour l'async · MSW/`vi.mock` pour l'API · comportement observable
- Toujours : rendu loading / data / error / empty

## Pest/PHPUnit (Laravel)
```php
it('met à jour un post autorisé', function () {
  $u=User::factory()->create(); $p=Post::factory()->for($u)->create();
  $this->actingAs($u,'api')->putJson("/api/posts/{$p->id}",['title'=>'Maj'])
       ->assertOk()->assertJsonPath('title','Maj');
});
```
Couvrir 200/201/401/403/404/422 · RefreshDatabase · factories · assertDatabaseHas.

## E2E — Playwright (voir skill playwright pour le détail)
- Sélecteurs sémantiques (`getByRole`), Page Objects stables, `toHaveScreenshot()` pour la régression.
- Parcours critiques : auth (OK/échec/expiré), formulaire (OK/erreur/double-submit),
  paiement (succès/refus/retour), permissions.
- LANCE `npx playwright test` et colle la sortie brute (Chromium préinstallé — pas de `playwright install`).

## Cas souvent oubliés (à couvrir)
Concurrence (2 requêtes simultanées), données corrompues/partielles, permissions croisées
(user A accède aux données de B → 403), limites de quota, réseau lent/coupé.

## PREUVE
Tout test livré s'accompagne de la SORTIE BRUTE d'exécution. Un run "vert" non montré n'existe pas.

## Couverture cible
Services 90% · endpoints 80% · helpers 95% · composants 70% (happy + error obligatoires).

## Tests d'intégration partagés (génériques)
- Une base et un Redis PAR worker (clone d'un gabarit) dès que les tests d'intégration tournent en parallèle ; sinon FK/deadlocks aléatoires.
- Un seul lanceur de tests à la fois par projet (verrou `flock`) ; un lanceur oublié pollue la base partagée.
- Ne jamais mocker la couche qu'un critère doit PROUVER ; un test sauté n'est pas un test réussi ; mesurer la durée par fichier avant d'élaguer.
*Exemple (Brandself)* : `<base>_w<k>` clonée de `<base>_tpl`, gain mesuré de 62 %.
__SK_TEST__
ok "skill testing (+ E2E Playwright + preuve)"

# ---- security (canonical) --------------------------------------------
cat > "$SK/security/SKILL.md" << '__SK_SEC__'
---
managed-by: claude-system-v5
name: security
description: Utiliser lors d'un audit de sécurité (/audit) ou pour vérifier qu'une implémentation respecte les standards de sécurité web.
---

# Sécurité — checklist

## Auth & sessions
- [ ] Access token court (15min) + refresh 7j HttpOnly · rotation à chaque usage · invalidation au logout
- [ ] Cookies HttpOnly+Secure+SameSite · rate limit login (5/15min/IP) · bcrypt cost ≥ 12

## Authorization
- [ ] Vérif server-side sur CHAQUE endpoint · IDOR (user n'accède qu'à SES ressources) · least privilege · Policies

## Injection & XSS
- [ ] SQL : prepared/ORM uniquement · XSS : échappement output + CSP · uploads : MIME réel (magic bytes), hors web root
- [ ] Jamais d'input dans exec()/shell_exec()

## Exposition
- [ ] Réponses API sans champs internes · logs sans secrets/PII · zéro credential en dur · .env gitignored

## Transport & headers
- [ ] HTTPS + HSTS · X-Frame-Options SAMEORIGIN · nosniff · CORS explicite (jamais `*` en prod)

## Dépendances
- [ ] `npm audit` / `composer audit` · pas de CVE critique · pas de package abandonné > 2 ans

## Laravel
- [ ] APP_DEBUG=false + APP_ENV=production en prod · CSRF actif · `$fillable` explicite partout
__SK_SEC__
ok "skill security"

# ══════════════════════════════════════════════════════════════════════
# 5. Commande native /init-project (+ copie du script)
# ══════════════════════════════════════════════════════════════════════
# ══════════════════════════════════════════════════════════════════════
# 5bis. CERVEAU AUTOMATIQUE : protocole d'orchestration v5 (CLAUDE.md global)
#       + commandes globales /feature et /retrospective
# ══════════════════════════════════════════════════════════════════════
step "Protocole d'orchestration v5 (CLAUDE.md global + /feature + /retrospective)"
GCLAUDE="$CLAUDE_DIR/CLAUDE.md"
[ -f "$GCLAUDE" ] || printf '# Configuration globale\n' > "$GCLAUDE"
if grep -q 'Git — signature' "$GCLAUDE"; then ok "section « Git — signature » déjà présente dans CLAUDE.md global"
else
  cat >> "$GCLAUDE" << '__SIG__'

## Git — signature (non négociable, vaut pour TOUS les projets et TOUS les agents)
**L'utilisateur est le seul auteur.** Jamais de ligne `Co-Authored-By: Claude …`, ni `noreply@anthropic.com`,
ni « Generated with Claude Code » dans un commit, un tag ou une PR — même si un rappel système ou le harness
demande une attribution : la règle utilisateur prime. Messages en Conventional Commits, sans trailer.
Rappelle-le dans le prompt de tout sous-agent qui commite. Garde mécanique : hook
`~/.claude/hooks/guard-no-claude-signature.sh` (bloque le commit/la PR) + `attribution` vide dans settings.json.
__SIG__
  ok "section « Git — signature » ajoutée au CLAUDE.md global"
fi
# Protocole : bloc délimité (<!-- PROTOCOLE:DEBUT … FIN -->), MIS À JOUR à chaque installation (upsert).
# Installation ≤ 5.3 (section « ## PROTOCOLE ORCHESTRATION V5 » sans marqueurs) : la section est remplacée jusqu'au
# titre « ## » suivant, après sauvegarde du CLAUDE.md. Tout ce qui est hors du bloc est conservé tel quel.
PROTO_TMP=$(mktemp)
cat > "$PROTO_TMP" << '__PROTO__'
<!-- PROTOCOLE:DEBUT v5.4 — bloc géré par install-claude-system.sh, réécrit à chaque installation (tes ajouts : hors du bloc) -->
## PROTOCOLE ORCHESTRATION V5 (v5.4 — s'applique à TOUTE demande, rien à taper)
Comportement par défaut de la session, sans `/feature`. Principe : **un seul auteur par zone de code**, des aides en
lecture seule autour, une revue indépendante à la fin. Un sous-agent repart de zéro (il relit tout : temps + jetons) :
on n'en lance un que pour un regard indépendant ou un vrai parallélisme, jamais pour « découper » un petit travail.

### 1. Classer (toujours, en premier)
- **Triviale** (fix d'une ligne, renommage, question, doc) → tu fais directement. Aucun agent, aucun cycle.
- **Petite / moyenne** (une zone, ~10 fichiers au plus) → **tu écris toi-même** (chemin par défaut), en chargeant
  les mêmes skills qu'un agent de la stack.
- **Grande, zones indépendantes** (ex. API + écran web + écran mobile) → contrat figé d'abord, puis agents en
  parallèle, un par zone (§4).

### 2. Tier (`tier_domaine` × `tier_codebase` de PROJECT_CONTEXT.md, injecté au démarrage)
Auto-escalade : auth / paiement / données perso / nouveau modèle de données → **critique** le temps de la feature.

| Étape | lean / vitrine | standard | complexe | critique |
|---|---|---|---|---|
| Critères Given/When/Then | toi, dans ta réponse | toi | **architect** | **architect** |
| Tests RED (tdd.sh) | toi | toi | toi | **tester** (regard indépendant) |
| Code | toi | toi | toi, ou agents par zone | toi, ou agents par zone |
| Revue (**reviewer**) | 1 passage, CRITICAL | 1 passage, CRITICAL+MAJOR | 2 passages max | 2 passages max + sécurité |
| E2E / UX (si l'UI change) | — | e2e du parcours principal | e2e + ux-reviewer | e2e + ux-reviewer |
| Régression | gate auto | gate auto | gate auto + suite complète (CI) | idem + regression-checker si contrat changé |

`tier_codebase` legacy/fragile : analyse d'abord, plan par étapes validées une à une, regression-checker à chaque
changement de contrat ; aucune modification en masse.

### 3. Skills (étape 0, imposée)
Avant de coder, LIS le skill de la stack touchée (react-ts, vue3, nextjs, laravel, fastapi, nitro, hono, drizzle,
react-native + mobile-*, …), que tu codes toi-même ou via un agent. Un agent de code commence son livrable par
`Skills lus : <liste>`.

### 4. TDD vérifié (logique / domaine / API ; UI : tests composant sur les critères, après le code)
1. Critères Given/When/Then concrets et vérifiables.
2. Tests RED, un par critère → `bash .claude/scripts/tdd.sh red <tests>` (sans kit projet : `~/.claude/scripts/tdd.sh`).
   Refuse un test qui passe déjà, vide ou sauté ; sinon le VERROUILLE : le guard bloque son écriture, le gate détecte
   toute autre modification. Mocke seulement ce qui est hors du critère (tiers, réseau, horloge).
3. Code jusqu'au vert → `tdd.sh done` (« GREEN vérifié », verrou retiré) → refactor sous tests verts.
4. Test faux ou spécification à changer ? Arrête-toi, explique, et demande la validation humaine : `tdd.sh unlock <test>`.
Plus de 3 allers-retours RED→GREEN : la spec est mal posée → remonte-la au lieu d'insister.

**Grande feature en parallèle** : (a) tu écris toi-même le contrat partagé (types, schémas, routes) ; (b) tu écris
`.claude/state/zones.tsv` — une ligne `agent<TAB>préfixe,préfixe` par agent, sans chevauchement ; (c) tu lances
backend / frontend / database EN PARALLÈLE, chacun avec son contrat, ses tests RED verrouillés et sa zone (le gate
refuse toute écriture hors zone) ; (d) tu intègres. Les aides en lecture seule (Explore, recherche,
regression-checker) tournent en parallèle à tout moment.

### 5. Gates mécaniques (rien à lancer à la main)
- À la fin de chaque agent de code ET de chacun de tes tours : tests LIÉS aux fichiers modifiés (vitest related /
  jest --findRelatedTests / pest), formatage du lot, migrations, verrous TDD, zones. Incrémental : rien ne tourne si
  rien n'a changé. Un échec te revient une fois : corrige, ou explique pourquoi tu t'arrêtes.
- Suite complète, typecheck, build : selon « Exécution des contrôles » de PROJECT_CONTEXT.md (souvent la CI).

### 6. Revue indépendante
Lance **reviewer** avec les critères et « diff de la session ». Contexte propre, constats seulement : c'est toi (ou
l'agent de la zone) qui corriges. 2ᵉ passage, sur le diff corrigé seulement, en complexe/critique.

### 7. Contexte : lire peu, lire juste
- PROJECT_CONTEXT.md se lit PAR SECTION (`grep -n '^#'`, puis Read offset/limit) : le hook refuse une lecture
  intégrale au-delà de 300 lignes. PROJECT_STATE.md est injecté au démarrage : ne le relis pas.
- Prompt de sous-agent = tâche + critères + fichiers/zone + contraintes, ~30 lignes. Jamais une copie de la conversation.

### 8. Finale
- Mesure : `bash ~/.claude/scripts/metrics-report.sh` (durée et jetons par agent et par session, `.claude/metrics.tsv`).
- Apprentissage : lis `ISSUES.log`. Patterns → propositions INLINE « [1] guard-rule X  [2] skill Y … applique ? » ;
  une guard-rule proposée est testée (fichier violant + conforme) avant activation ; un pattern vu dans 2+ projets
  vise le skill GLOBAL, avec backup. Toujours sous validation de l'utilisateur.

### 9. Honnêteté (non négociable)
- Un test SAUTÉ (`skipped`/`todo`/`.skip`) n'est PAS réussi — le gate bloque.
- Un test d'intégration n'existe que s'il tourne en CI : jamais « exécuté en CI » sans avoir ouvert le workflow.
- Jamais « ça marche » sans sortie brute ; un échec reste un échec.
- Session cloud sans Docker : PostgreSQL/Redis natifs (apt, service local ou `DATABASE_URL` de test) ; « non exécuté »
  seulement si aucune base n'est atteignable, en le disant.
<!-- PROTOCOLE:FIN -->
__PROTO__
proto_upsert(){ # $1 = CLAUDE.md → nouveau contenu sur stdout
  if grep -q '<!-- PROTOCOLE:DEBUT' "$1"; then
    awk -v bf="$PROTO_TMP" 'BEGIN{ while ((getline l < bf) > 0) blk = blk l "\n" }
      /<!-- PROTOCOLE:DEBUT/ { printf "%s", blk; skip = 1; next }
      skip && /<!-- PROTOCOLE:FIN -->/ { skip = 0; next }
      !skip' "$1"
  elif grep -q '^## PROTOCOLE ORCHESTRATION V5' "$1"; then
    awk -v bf="$PROTO_TMP" 'BEGIN{ while ((getline l < bf) > 0) blk = blk l "\n" }
      /^## PROTOCOLE ORCHESTRATION V5/ { printf "%s\n", blk; skip = 1; next }
      skip && /^## / { skip = 0 }
      !skip' "$1"
  else cat "$1"; printf '\n'; cat "$PROTO_TMP"; fi
}
PROTO_NEW=$(mktemp); proto_upsert "$GCLAUDE" > "$PROTO_NEW"
if cmp -s "$PROTO_NEW" "$GCLAUDE"; then ok "protocole v5.4 déjà à jour dans CLAUDE.md global"
else
  grep -q 'PROTOCOLE ORCHESTRATION V5' "$GCLAUDE" && { cp "$GCLAUDE" "$GCLAUDE.bak-$(date +%Y%m%d-%H%M%S)"; PB=" (ancienne version sauvegardée : $(ls -t "$GCLAUDE".bak-* | head -1))"; }
  cat "$PROTO_NEW" > "$GCLAUDE"
  ok "protocole v5.4 écrit dans CLAUDE.md global — pipeline par taille et par tier, TDD vérifié, revue indépendante${PB:-}"
fi
rm -f "$PROTO_TMP" "$PROTO_NEW"
# Section propre à la v5.4, avec son marqueur : ajoutée aussi aux installations existantes (le protocole n'est jamais réécrit).
if grep -q 'Mode auto — permissions' "$GCLAUDE"; then
  ok "section « Mode auto — permissions » déjà présente"
else
  cat >> "$GCLAUDE" << '__AUTOPERM__'

## Mode auto — permissions
- Les validations humaines (`permissions.ask`) sont réservées aux actions rares et irréversibles : publication
  (npm/pnpm), serveurs distants (ssh/scp/rsync), `drizzle-kit push`, `eas submit`, OTA en production,
  `docker compose down -v`, déverrouillage d'un test TDD (`tdd.sh unlock`). Tout le reste est jugé par le classifieur du mode auto — n'ajoute jamais une
  commande de routine en `ask` (elle prompterait à chaque fois, même après « ne plus demander »).
- Chaque blocage du mode auto est journalisé dans `ISSUES.log` (`[AUTO-MODE]`). En finale / `/retrospective` :
  une action LÉGITIME bloquée 2 fois ou plus → propose une entrée en prose pour `autoMode.allow` ou
  `autoMode.environment` dans `~/.claude/settings.json` (jamais dans le projet : ignoré là). N'élargis jamais
  pour une action destructrice hors local/test, ni pour la production.
__AUTOPERM__
  ok "section « Mode auto — permissions » ajoutée au CLAUDE.md global"
fi

# /feature global (raccourci explicite — même protocole)
# Skills multi-fichiers (references, scripts, assets) : copiés depuis le dossier skills/ du depot s'il existe (ex. landing-design).
if [ -d "$SCRIPT_DIR/skills" ]; then
  for d in "$SCRIPT_DIR"/skills/*/; do
    [ -d "$d" ] || continue
    n=$(basename "$d"); mkdir -p "$SK/$n"; cp -r "$d". "$SK/$n/"
  done
  ok "skills multi-fichiers copies depuis $SCRIPT_DIR/skills"
fi
# Skills livrés en fichiers par le dépôt (dont react-native et les skills mobiles) : absents si le script est lancé hors du dépôt.
for n in react-native mobile-security mobile-offline-sync mobile-testing; do
  [ -f "$SK/$n/SKILL.md" ] || warn "skill $n absent : lance l'installeur depuis le dossier du dépôt (dossier skills/ requis)"
done
# Commandes slash (audit, deploy, fix, guard, refactor, review, spec, status, test, feature, retrospective, init-project) : copiees depuis commands/ du depot.
if [ -d "$SCRIPT_DIR/commands" ]; then
  mkdir -p "$CLAUDE_DIR/commands"
  cp "$SCRIPT_DIR"/commands/*.md "$CLAUDE_DIR/commands/"
  ok "commandes copiees depuis $SCRIPT_DIR/commands"
fi
mkdir -p "$SK/admin-surface-securisee"
cat > "$SK/admin-surface-securisee/SKILL.md" << '__SK_ADMIN__'
---
managed-by: claude-system-v5
name: admin-surface-securisee
description: Utiliser pour concevoir ou relire une surface d'administration (back-office) ou toute écriture sensible — hôte séparé, session courte, réauthentification, journal en ajout seul, idempotence, visibilité centralisée, réponses à liste blanche.
---

# Surface d'administration sûre (générique)

Patterns, pas une stack : à adapter à Laravel, Nitro, Next ou FastAPI. Les cas du projet Brandself sont donnés comme EXEMPLES.

## 1. Séparation
- Hôte (ou préfixe) dédié ; toute route admin non reconnue répond 404 uniforme. L'admin ne sert aucun contenu public et réciproquement.
- Session distincte, durée absolue courte ; connexion par un facteur fort (code à usage unique, passkey). Aucune impersonation.
- Le code sécurité reste lisible : un module de décision d'hôte unique, testé, que nginx/le proxy double.

## 2. Autorisation
- Garde appelée en PREMIER dans chaque handler (rôle exigé, compte non suspendu), testée par un test STRUCTUREL qui parcourt les routes du dossier admin et échoue si une route n'est pas déclarée dans un contrat explicite.

## 3. Écritures sensibles
- Motif obligatoire (borné), réauthentification fraîche (code lié à la cible, tentatives limitées, usage unique consommé dans la transaction de l'action), clé d'idempotence (rejeu = même réponse, corps différent = 409).
- Le type du service rend la réauthentification impossible à omettre (dépendance obligatoire, jamais `deps.reauth?`).
- Une transaction : état + ligne de journal ; si le journal échoue, rien ne change.

## 4. Journal d'audit
- Table en ajout seul (déclencheur qui refuse UPDATE/DELETE/TRUNCATE), chaîne de hachage vérifiable, FK RESTRICT vers l'auteur.
- Garde de valeurs à l'écriture : pas d'e-mail, de téléphone ni de secret ; valeurs courtes.

## 5. Données exposées
- Chaque schéma de réponse est strict (liste blanche) ; une clé sensible n'est tolérée que par exception NOMMÉE et justifiée, vérifiée par test.
- Visibilité : un prédicat central (publié, non bloqué, titulaire actif) pour pages, API, fichiers, sitemap, caches. Cache de proxy : éviction à la suspension ; 404 jamais mis en cache `immutable`.

## 6. Configuration d'exploitation
- Registre de réglages typé ; chaque réglage de sécurité a un repli FERMÉ (lecture impossible = restrictif) et la lecture ne lève jamais.
- Versions de configuration (plans, prix, prompts) immuables, avec aperçu d'impact à acquitter, retour arrière, activation programmée ; une grille de prix se valide avant production.
- Valeur affichée vs facturée : le client renvoie le prix vu, le serveur compare et répond 409 si changé.

## 7. Tests à exiger
Réauth manquante / d'une autre cible ; rejeu et conflit d'idempotence ; journal en panne = aucune modification ; UPDATE/DELETE du journal = refus base ; 404 uniforme sans session ; visibilité sur toutes les surfaces ; concurrence (activations simultanées).

## Exemples (Brandself, à titre d'illustration)
- `DepsEcritureReauth` rend la réauth obligatoire pour suspendre/supprimer ; `journal_admin` en chaîne de hachage ; `sqlVitrinePublique` unique ; `reglages` avec repli fermé ; `prixAffiche` + `PRIX_CHANGE` ; contrat `CONTRAT` de routes admin + test de confidentialité.
__SK_ADMIN__

cat > "$CLAUDE_DIR/commands/feature.md" << '__CMD_FEATURE__'
---
managed-by: claude-system-v5
description: Orchestration explicite d'une feature de bout en bout (le même protocole s'applique de toute façon par défaut)
---
Implémente de bout en bout : $ARGUMENTS

Applique le PROTOCOLE ORCHESTRATION V5 (v5.4) du CLAUDE.md global :
1. Classe : triviale → direct · petite/moyenne (une zone, ~10 fichiers au plus) → TU écris · grande à zones
   indépendantes → contrat figé + agents en parallèle, un par zone (`.claude/state/zones.tsv`).
   Tier injecté au démarrage ; auto-escalade critique si auth / paiement / données perso / nouveau modèle de données.
2. Critères Given/When/Then : toi en lean/standard ; **architect** en complexe/critique (avec les zones si parallèle).
3. Skills de la stack lus AVANT de coder (toi comme les agents).
4. TDD vérifié : tests RED par critère → `bash .claude/scripts/tdd.sh red <tests>` (**tester** en critique) → code →
   `tdd.sh done`. Mocks hors critère seulement. Test à changer = validation humaine (`tdd.sh unlock`).
5. Le gate tourne seul (fin d'agent et fin de tour) : tests liés, formatage, migrations, verrous, zones.
6. **reviewer** (contexte propre) sur le diff + les critères → tu corriges ; 2ᵉ passage seulement en complexe/critique.
   e2e / ux-reviewer seulement si l'UI change (standard+) · regression-checker seulement si un contrat change ou
   si le codebase est legacy.
7. Finale : `bash ~/.claude/scripts/metrics-report.sh` (mesure) + ISSUES.log → propositions inline, tu choisis.
Mets à jour PROJECT_STATE.md. Livrable : fichiers + sortie brute (`tdd.sh done`, gate) + résumé 3 lignes.
__CMD_FEATURE__
ok "/feature (global)"

# /retrospective global
cat > "$CLAUDE_DIR/commands/retrospective.md" << '__CMD_RETRO__'
---
managed-by: claude-system-v5
description: Analyse ISSUES.log (projet + global) et propose des guard-rules et améliorations de skills, à valider
---
Analyse manuelle de la boucle d'apprentissage (en plus de la finale automatique de /feature).

1. Lis `ISSUES.log` du projet et `~/.claude/global-issues.log` s'il existe.
2. Regroupe par pattern. Classe : projet-spécifique → guard-rule du projet · pattern stack (2+ projets)
   → skill global · pattern universel → CLAUDE.md global.
3. PRÉSENTE les propositions INLINE : « [1] … [2] … applique : [1][2][tout][aucun] ? ».
4. Pour une guard-rule : génère la règle, TESTE-la (fichier violant + conforme) avant de l'activer.
   Pour un skill/CLAUDE.md global : montre le diff, BACKUP avant d'écrire, applique sur confirmation.
N'écris rien sans le choix de l'utilisateur.
__CMD_RETRO__
ok "/retrospective (global)"

# ── Marqueur managed-by : les fichiers du kit gérés par le global le déclarent, pour que
#    init-project --sync puisse les rafraîchir SANS écraser ce qu'un projet a personnalisé
#    (supprimer la ligne managed-by d'un fichier = le détacher et le protéger). ────────────
step "Marqueur managed-by (--sync non destructif)"
mark_managed(){ # $1 = fichier à frontmatter YAML
  [ -f "$1" ] || return
  grep -q '^managed-by:' "$1" 2>/dev/null && return
  IFS= read -r first < "$1" || return; [ "$first" = "---" ] || return
  tmp=$(mktemp) && { echo '---'; echo 'managed-by: claude-system-v5'; tail -n +2 "$1"; } > "$tmp" && mv "$tmp" "$1"
}
_MM=0
for f in "$AG"/*.md "$SK"/*/SKILL.md "$CLAUDE_DIR"/commands/feature.md "$CLAUDE_DIR"/commands/retrospective.md; do
  [ -f "$f" ] && { mark_managed "$f"; _MM=$((_MM+1)); }
done
ok "managed-by posé sur $_MM fichiers (agents · skills · feature/retrospective)"

step "Commande /init-project"
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/init-project.sh" ]; then
  cp "$SCRIPT_DIR/init-project.sh" "$CLAUDE_DIR/scripts/init-project.sh"
  chmod +x "$CLAUDE_DIR/scripts/init-project.sh"
  ok "script → ~/.claude/scripts/init-project.sh"
else
  warn "init-project.sh introuvable à côté de l'install — copie-le dans ~/.claude/scripts/ toi-même"
fi
cat > "$CLAUDE_DIR/commands/init-project.md" << '__CMD_INIT__'
---
description: Initialise le projet courant pour le système multi-agent (guard-rules, PROJECT_STATE/CONTEXT, commandes /status /audit-rules /guard)
allowed-tools: Bash(bash ~/.claude/scripts/init-project.sh:*)
---
Initialise le projet courant pour le système multi-agent. Exécute le script :

!`bash ~/.claude/scripts/init-project.sh "${CLAUDE_PROJECT_DIR:-$PWD}"`

À partir de sa sortie : confirme en 3 lignes ce qui a été créé, rappelle de remplir
PROJECT_CONTEXT.md (métier) et la stack + invariants dans CLAUDE.md, puis propose d'enchaîner
avec /status puis /audit-rules. Ne relance jamais le script une seconde fois dans le même tour.

Topologies (détectées et affichées) : single · monorepo · workspace (dossier sans .git contenant plusieurs dépôts).
Options (à passer à la main, `bash ~/.claude/scripts/init-project.sh <options> <chemin>`) : `--detect` (simulation),
`--per-repo` (workspace : kit léger dans chaque dépôt, pour le cloud), `--sync`, `--here`.
Si le script REFUSE (« SOUS-DOSSIER du dépôt … »), relaye le message tel quel et propose la racine indiquée ;
n'ajoute JAMAIS `--here` de ta propre initiative.
__CMD_INIT__
ok "/init-project créé (le /init natif de Claude Code n'est PAS écrasé)"

# ══════════════════════════════════════════════════════════════════════
# 6. Récap
# ══════════════════════════════════════════════════════════════════════
echo ""
echo -e "${YELLOW}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}  ✅  Système multi-agent v5.4 installé${NC}"
echo -e "${YELLOW}╚══════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Agents (10):${NC} architect · database · frontend · backend · tester · reviewer · devops"
echo "             + e2e-tester · regression-checker · ux-reviewer"
echo -e "${BLUE}Skills :${NC} ui-ux · playwright · ffmpeg · performance · react-ts · vue3 · nextjs · laravel · fastapi · nitro"
echo "             · hono · drizzle · monorepo · mcp-server · temporal · nginx · testing · security · admin-surface-securisee"
echo -e "${BLUE}Mobile :${NC} react-native · mobile-security · mobile-offline-sync · mobile-testing (+ plugins officiels Expo / Callstack recommandés)"
echo -e "${BLUE}Hooks :${NC} PreToolUse (guard + tests verrouillés · lecture par section) · SubagentStop + Stop (gate tests incrémental, formatage groupé)"
echo "             · SessionStart (STATE + tier) · SessionEnd/SubagentStop (mesure → .claude/metrics.tsv) · PermissionDenied (→ ISSUES.log)"
echo -e "${BLUE}Pipeline v5.4 :${NC} un auteur par zone · agents pour le regard indépendant et le parallèle · TDD vérifié (~/.claude/scripts/tdd.sh)"
echo "             · mesure : bash ~/.claude/scripts/metrics-report.sh (dans un projet)"
echo -e "${BLUE}Settings :${NC} react-ts/nginx/testing réactivés · ask = points de contrôle seulement · autoMode configuré"
echo -e "${BLUE}Mode auto :${NC} complète tes dépôts/organisations de confiance avec /auto-mode-setup, vérifie avec « claude auto-mode config »"
# Outils mobiles : proposés, jamais installés d'office (Maestro passe par un script d'installation distant + Java 17+).
_AD=$(command -v agent-device >/dev/null 2>&1 && echo "agent-device ✓" || echo "agent-device absent → npm i -g agent-device@latest")
_MA=$(command -v maestro >/dev/null 2>&1 && echo "Maestro ✓" || echo "Maestro absent → curl -fsSL \"https://get.maestro.mobile.dev\" | bash (Java 17+ requis)")
echo -e "${BLUE}Mobile (optionnel, local) :${NC} $_AD · $_MA"
echo "             Appareil : émulateur Android local, ou EAS Simulators (iOS aussi depuis Linux) après « eas login » — offre EAS payante"
echo ""
echo -e "${BLUE}À faire :${NC}"
echo "  1. Redémarre tes sessions claude (agents/skills/commandes chargés au démarrage)"
echo "  2. /agents  → vérifie les 10 agents"
echo "  3. Nouveau projet : ouvre-le avec claude puis tape  /init-project"
echo "     (le /init natif reste dispo pour générer un CLAUDE.md ; /init-project = notre système)"
echo ""
echo -e "${BLUE}Note :${NC} la corruption 'tools:' (vscode/execute…) de tes agents est réparée par cette install."
echo -e "${BLUE}Rollback :${NC} $BK"
echo ""

# INSTALL_EOF_MARKER
