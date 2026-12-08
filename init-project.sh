#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
# init-project.sh (v5.3) — stampe un KIT .claude/ AUTO-SUFFISANT (dépôt · monorepo · workspace)
# GÉNÉRIQUE · idempotent · n'écrase aucun fichier projet existant.
#
# But : le kit vit DANS le dépôt (commité) → il fonctionne en session CLOUD
# (où ~/.claude n'existe pas) comme en local. Source du kit : ~/.claude (global).
#
#   bash init-project.sh [chemin]            # stampe le kit (si absent)
#   bash init-project.sh --sync [chemin]     # rafraîchit le kit depuis ~/.claude ; PRÉSERVE les
#                                            # fichiers du kit personnalisés (sans 'managed-by:')
#                                            # ET PROJECT_*/CLAUDE.md/guard-rules
#   bash init-project.sh --sync --force …    # écrase MÊME les fichiers de kit personnalisés
#   bash init-project.sh --detect [chemin]   # SIMULATION : topologie + dépôts + stack + tier, n'écrit RIEN
#   bash init-project.sh --per-repo [chemin] # workspace : + kit LÉGER dans chaque dépôt enfant (sessions cloud)
#   bash init-project.sh --here [chemin]     # force le stamp dans un sous-dossier d'un dépôt git
#
# Topologies (détectées, affichées) : single (1 dépôt) · monorepo (pnpm-workspace/apps/packages) ·
# workspace (dossier SANS .git contenant ≥1 dépôt git enfant/petit-enfant → kit à la racine + workspace.json).
#
# Cohabitation local : les hooks du dépôt se RETIRENT si l'équivalent global est actif
# (pas de double contrôle). En cloud, seuls les hooks du dépôt existent → ils tournent.
# ══════════════════════════════════════════════════════════════════════
set -e
GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
ok(){ echo -e "  ${GREEN}✓${NC} $1"; }
warn(){ echo -e "  ${YELLOW}⚠${NC} $1"; }

SELF="${BASH_SOURCE[0]}"
if [ -f "$SELF" ]; then _M="INIT_EOF"; _M="${_M}_MARKER"
  grep -q "$_M" "$SELF" || { echo "✗ init-project.sh INCOMPLET (téléchargement tronqué). Re-télécharge-le puis relance."; exit 1; }
fi

SYNC=0; FORCE=0; DETECT=0; PERREPO=0; HERE=0
ARGS=()
for a in "$@"; do case "$a" in --sync) SYNC=1 ;; --force) FORCE=1 ;; --detect) DETECT=1 ;; --per-repo) PERREPO=1 ;; --here) HERE=1 ;; *) ARGS+=("$a") ;; esac; done
DIR="${ARGS[0]:-.}"
[ -d "$DIR" ] || { echo -e "${RED}✗${NC} Dossier introuvable : $DIR"; exit 1; }
DIR=$(cd "$DIR" && pwd)
NAME=$(basename "$DIR")
SRC="$HOME/.claude"

# ── Détection de stack d'UN dossier (TOUS les package.json — monorepo-safe, pas de head -1) ──
has_pkg(){ [ -n "$PKGS" ] && printf '%s\n' "$PKGS" | xargs grep -qsE "$1" 2>/dev/null; }
HAS_VARS="LARAVEL FASTAPI PY VUE NUXT NITRO NEXT REACT RN HONO DRIZZLE MONO TEMPORAL MCP"
detect_stack(){ # $1 = racine analysée → positionne PKGS, CJ, PYREQ, HAS_*
  local R="$1"
  PKGS=$(find "$R" -maxdepth 4 -name package.json -not -path '*/node_modules/*' 2>/dev/null)
  HAS_LARAVEL=0; HAS_FASTAPI=0; HAS_PY=0; HAS_VUE=0; HAS_NUXT=0; HAS_NITRO=0
  HAS_NEXT=0; HAS_REACT=0; HAS_RN=0; HAS_HONO=0; HAS_DRIZZLE=0; HAS_MONO=0; HAS_TEMPORAL=0; HAS_MCP=0
  CJ=$(find "$R" -maxdepth 4 -name composer.json -not -path '*/vendor/*' 2>/dev/null)
  [ -n "$CJ" ] && printf '%s\n' "$CJ" | xargs grep -lsE 'laravel/framework' 2>/dev/null | grep -q . && HAS_LARAVEL=1
  PYREQ=$(find "$R" -maxdepth 4 \( -name requirements.txt -o -name pyproject.toml \) -not -path '*/.venv/*' 2>/dev/null)
  [ -n "$PYREQ" ] && printf '%s\n' "$PYREQ" | xargs grep -lsiE 'fastapi' 2>/dev/null | grep -q . && HAS_FASTAPI=1
  find "$R" -maxdepth 4 -name "*.py" -not -path '*/.venv/*' -not -path '*/node_modules/*' 2>/dev/null | grep -q . && HAS_PY=1
  has_pkg '"nuxt"' && { HAS_NUXT=1; HAS_VUE=1; }
  has_pkg '"vue"' && HAS_VUE=1
  { [ "$HAS_NUXT" -eq 1 ] && { [ -d "$R/server" ] || [ -d "$R/app/server" ] || find "$R" -maxdepth 4 -type d -name server -not -path '*/node_modules/*' 2>/dev/null | grep -q .; }; } && HAS_NITRO=1
  has_pkg '"next"' && { HAS_NEXT=1; HAS_REACT=1; }
  has_pkg '"react"' && HAS_REACT=1
  has_pkg '"(react-native|expo)"' && { HAS_RN=1; HAS_REACT=1; }
  has_pkg '"hono"' && HAS_HONO=1
  has_pkg '"drizzle-orm"' && HAS_DRIZZLE=1
  has_pkg '"@temporalio' && HAS_TEMPORAL=1
  has_pkg '"@modelcontextprotocol/sdk"' && HAS_MCP=1
  { [ -f "$R/pnpm-workspace.yaml" ] || [ -d "$R/apps" ] || [ -d "$R/packages" ]; } && HAS_MONO=1
  return 0
}

# ── Tier : domaine (le plus sensible détecté) · taille de code (fichiers) ──
tier_dom_for(){ # $1 = racine ; utilise PKGS du detect_stack courant
  local R="$1" d="lean"
  { has_pkg 'stripe|paydunya|mobile|wallet|payment' || grep -rqsiE 'payment|wallet|transaction|mobile ?money|cotisation|facture|invoice' "$R"/src "$R"/app "$R"/apps 2>/dev/null; } && d="standard"
  { grep -rqsiE 'multi.?tenant|organization_id|tenant_id|RLS|row level security' "$R"/src "$R"/app "$R"/apps "$R"/db 2>/dev/null; } && d="complexe"
  { grep -rqsiE 'national_id|date_of_birth|medical|passport|iban|carte|ssn' "$R"/src "$R"/app "$R"/apps 2>/dev/null; } && d="critique"
  printf '%s' "$d"; return 0
}
count_files(){ find "$1" -type f \( -name '*.ts' -o -name '*.vue' -o -name '*.php' -o -name '*.py' -o -name '*.tsx' \) -not -path '*/node_modules/*' -not -path '*/vendor/*' 2>/dev/null | wc -l; }
tier_rank(){ case "$1" in standard) echo 1 ;; complexe) echo 2 ;; critique) echo 3 ;; *) echo 0 ;; esac; }

# ── Descripteurs d'un dépôt (pour workspace.json et --detect) ──
stack_tokens(){ local s=""
  [ -n "$CJ" ] && s="$s php"; [ "$HAS_LARAVEL" -eq 1 ] && s="$s laravel"
  { [ "$HAS_PY" -eq 1 ] || [ -n "$PYREQ" ]; } && s="$s python"; [ "$HAS_FASTAPI" -eq 1 ] && s="$s fastapi"
  [ -n "$PKGS" ] && s="$s node"; [ "$HAS_NUXT" -eq 1 ] && s="$s nuxt"; [ "$HAS_NITRO" -eq 1 ] && s="$s nitro"
  [ "$HAS_VUE" -eq 1 ] && s="$s vue"; [ "$HAS_NEXT" -eq 1 ] && s="$s next"
  { [ "$HAS_REACT" -eq 1 ] && [ "$HAS_RN" -eq 0 ]; } && s="$s react"; [ "$HAS_RN" -eq 1 ] && s="$s react-native"
  [ "$HAS_HONO" -eq 1 ] && s="$s hono"; [ "$HAS_DRIZZLE" -eq 1 ] && s="$s drizzle"
  [ "$HAS_TEMPORAL" -eq 1 ] && s="$s temporal"; [ "$HAS_MCP" -eq 1 ] && s="$s mcp"; [ "$HAS_MONO" -eq 1 ] && s="$s monorepo"
  printf '%s' "${s# }"; return 0; }
pm_tokens(){ local R="$1" l=""
  [ -n "$CJ" ] && l="composer"
  if [ -n "$PKGS" ]; then
    if [ -f "$R/pnpm-lock.yaml" ]; then l="$l pnpm"; elif [ -f "$R/yarn.lock" ]; then l="$l yarn"
    elif [ -f "$R/bun.lockb" ] || [ -f "$R/bun.lock" ]; then l="$l bun"; else l="$l npm"; fi
  fi
  [ -n "$PYREQ" ] && l="$l pip"
  printf '%s' "${l# }"; return 0; }
test_php(){ # Laravel → vendor/bin/pest si Pest déclaré, sinon vendor/bin/phpunit ; autre stack → rien
  [ "$HAS_LARAVEL" -eq 1 ] || return 0
  local lc ld; lc=$(printf '%s\n' "$CJ" | xargs grep -lsE 'laravel/framework' 2>/dev/null | head -1); ld=$(dirname "$lc")
  if grep -qs '"pestphp/pest"' "$lc" || [ -f "$ld/tests/Pest.php" ]; then printf 'vendor/bin/pest'; else printf 'vendor/bin/phpunit'; fi; return 0; }
test_js(){ # vitest/jest SEULEMENT s'ils figurent dans un package.json du dépôt, sinon aucune
  [ -n "$PKGS" ] || return 0
  if printf '%s\n' "$PKGS" | xargs grep -qsE '"vitest"' 2>/dev/null; then printf 'vitest'
  elif printf '%s\n' "$PKGS" | xargs grep -qsE '"jest"' 2>/dev/null; then printf 'jest'; fi; return 0; }

RP_NAME=(); RP_REL=(); RP_STACK=(); RP_PMS=(); RP_TPHP=(); RP_TJS=(); RP_TIER=(); RP_NF=()
scan_repo(){ # $1 = chemin absolu d'un dépôt (ou du dossier single/monorepo) → remplit RP_*
  local R="$1" rel
  detect_stack "$R"
  if [ "$R" = "$DIR" ]; then rel="."; else rel="${R#"$DIR"/}"; fi
  RP_NAME+=("$(basename "$R")"); RP_REL+=("$rel"); RP_STACK+=("$(stack_tokens)"); RP_PMS+=("$(pm_tokens "$R")")
  RP_TPHP+=("$(test_php)"); RP_TJS+=("$(test_js)"); RP_TIER+=("$(tier_dom_for "$R")"); RP_NF+=("$(count_files "$R")")
  return 0
}

# ── Topologie : single | monorepo | workspace ──
# workspace = dossier SANS .git contenant ≥1 dépôt git enfant ou petit-enfant (hors node_modules/vendor/.claude).
find_child_repos(){ # chemins absolus triés, sans dépôt imbriqué dans un autre
  local r q skip
  while IFS= read -r r; do
    skip=0; for q in "${REPOS[@]}"; do case "$r/" in "$q"/*) skip=1 ;; esac; done
    [ "$skip" -eq 0 ] && REPOS+=("$r")
  done < <(find "$DIR" -mindepth 2 -maxdepth 3 \( -name node_modules -o -name vendor -o -name .claude \) -prune -o -name .git -print 2>/dev/null | sed 's|/\.git$||' | LC_ALL=C sort)
  return 0
}
TOPO="single"; REPOS=()
[ ! -e "$DIR/.git" ] && find_child_repos
if [ "${#REPOS[@]}" -gt 0 ]; then TOPO="workspace"
elif [ -f "$DIR/pnpm-workspace.yaml" ] || [ -d "$DIR/apps" ] || [ -d "$DIR/packages" ]; then TOPO="monorepo"; fi

# Garde E : DIR = sous-dossier d'un dépôt git (≠ toplevel) → le kit serait stampé au mauvais endroit.
GITTOP=""
if [ "$TOPO" != "workspace" ] && command -v git >/dev/null 2>&1; then
  GITTOP=$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null || true)
  [ -n "$GITTOP" ] && [ "$(cd "$GITTOP" && pwd -P)" = "$(cd "$DIR" && pwd -P)" ] && GITTOP=""
fi
if [ -n "$GITTOP" ] && [ "$HERE" -eq 0 ] && [ "$DETECT" -eq 0 ]; then
  echo -e "${RED}✗${NC} $DIR est un SOUS-DOSSIER du dépôt git $GITTOP — le kit serait stampé au mauvais endroit."
  SA=""; [ "$SYNC" -eq 1 ] && SA="--sync "
  echo "  → racine du dépôt (recommandé) :  bash $0 ${SA}\"$GITTOP\""
  echo "  → forcer ici (rare, kit volontairement dans un sous-dossier) :  bash $0 --here \"$DIR\""
  exit 1
fi

# Scan : un dépôt (single/monorepo) ou chaque dépôt enfant (workspace, stack = UNION)
if [ "$TOPO" = "workspace" ]; then
  for U in $HAS_VARS; do printf -v "U_$U" '%s' 0; done
  for R in "${REPOS[@]}"; do
    scan_repo "$R"
    for U in $HAS_VARS; do n="HAS_$U"; [ "${!n}" = "1" ] && printf -v "U_$U" '%s' 1; done
  done
  for U in $HAS_VARS; do n="U_$U"; printf -v "HAS_$U" '%s' "${!n}"; done
  TIER_DOM="lean"; NFILES=0
  for i in "${!RP_NAME[@]}"; do
    [ "$(tier_rank "${RP_TIER[$i]}")" -gt "$(tier_rank "$TIER_DOM")" ] && TIER_DOM="${RP_TIER[$i]}"
    NFILES=$((NFILES + RP_NF[i]))
  done
else
  scan_repo "$DIR"; TIER_DOM="${RP_TIER[0]}"; NFILES="${RP_NF[0]}"
fi
TIER_CODE="nouveau"
[ "$NFILES" -gt 150 ] && TIER_CODE="actif"
[ "$NFILES" -gt 600 ] && TIER_CODE="legacy"

print_topology(){
  echo -e "  Topologie : ${YELLOW}$TOPO${NC}"
  [ -n "$GITTOP" ] && warn "dossier = SOUS-DOSSIER du dépôt $GITTOP (hors --detect : refusé sans --here)"
  [ "$TOPO" != "workspace" ] && [ ! -e "$DIR/.git" ] && [ -z "$GITTOP" ] && warn "pas de .git ici et aucun dépôt enfant détecté (traité comme single)"
  local i
  [ "$TOPO" = "workspace" ] && echo "  Dépôts enfants : ${#REPOS[@]}  (sans .git à la racine : kit LOCAL, pas de commit racine)"
  for i in "${!RP_NAME[@]}"; do
    echo "   - ${RP_NAME[$i]}  (${RP_REL[$i]})  stack: ${RP_STACK[$i]:--}  pm: ${RP_PMS[$i]:--}  tests: php=${RP_TPHP[$i]:--} js=${RP_TJS[$i]:--}  fichiers: ${RP_NF[$i]}  domaine: ${RP_TIER[$i]}"
  done
  echo "  Tier proposé : domaine=$TIER_DOM codebase=$TIER_CODE ($NFILES fichiers)"
  return 0
}
if [ "$DETECT" -eq 1 ]; then
  echo -e "${BLUE}--detect (simulation, rien n'est écrit) : ${YELLOW}$NAME${NC}  ($DIR)"
  print_topology
  echo "  Stack (union) : laravel=$HAS_LARAVEL fastapi=$HAS_FASTAPI nuxt=$HAS_NUXT nitro=$HAS_NITRO next=$HAS_NEXT react=$HAS_REACT rn=$HAS_RN hono=$HAS_HONO drizzle=$HAS_DRIZZLE mono=$HAS_MONO temporal=$HAS_TEMPORAL mcp=$HAS_MCP"
  exit 0
fi

[ -d "$SRC/agents" ] && [ -d "$SRC/skills" ] || { echo -e "${RED}✗${NC} ~/.claude introuvable — lance d'abord install-claude-system.sh sur cette machine."; exit 1; }

MODE=""; [ "$SYNC" -eq 1 ] && MODE=" [--sync]"; [ "$FORCE" -eq 1 ] && MODE="$MODE [--force]"; [ "$PERREPO" -eq 1 ] && MODE="$MODE [--per-repo]"; [ "$HERE" -eq 1 ] && MODE="$MODE [--here]"
echo -e "${BLUE}Kit projet : ${YELLOW}$NAME${NC}  ($DIR)$MODE"
print_topology
mkdir -p "$DIR/.claude"/{agents,skills,hooks,commands,scripts}

HAS_DB=0; { [ "$HAS_LARAVEL" -eq 1 ] || [ "$HAS_DRIZZLE" -eq 1 ] || [ "$HAS_FASTAPI" -eq 1 ]; } && HAS_DB=1
echo "  Stack : laravel=$HAS_LARAVEL fastapi=$HAS_FASTAPI nuxt=$HAS_NUXT nitro=$HAS_NITRO next=$HAS_NEXT react=$HAS_REACT rn=$HAS_RN hono=$HAS_HONO drizzle=$HAS_DRIZZLE mono=$HAS_MONO temporal=$HAS_TEMPORAL mcp=$HAS_MCP"

# Skills pertinents selon la stack (toujours : les transverses)
SKILLS="ui-ux testing security performance playwright ffmpeg nginx"
[ "$HAS_LARAVEL" -eq 1 ] && SKILLS="$SKILLS laravel"
[ "$HAS_FASTAPI" -eq 1 ] && SKILLS="$SKILLS fastapi"
[ "$HAS_VUE" -eq 1 ] && SKILLS="$SKILLS vue3"
[ "$HAS_NITRO" -eq 1 ] && SKILLS="$SKILLS nitro"
[ "$HAS_NEXT" -eq 1 ] && SKILLS="$SKILLS nextjs"
{ [ "$HAS_REACT" -eq 1 ] && [ "$HAS_RN" -eq 0 ]; } && SKILLS="$SKILLS react-ts"
[ "$HAS_RN" -eq 1 ] && SKILLS="$SKILLS react-native react-ts"
[ "$HAS_HONO" -eq 1 ] && SKILLS="$SKILLS hono"
[ "$HAS_DRIZZLE" -eq 1 ] && SKILLS="$SKILLS drizzle"
[ "$HAS_MONO" -eq 1 ] && SKILLS="$SKILLS monorepo"
[ "$HAS_TEMPORAL" -eq 1 ] && SKILLS="$SKILLS temporal"
[ "$HAS_MCP" -eq 1 ] && SKILLS="$SKILLS mcp-server"
# Surface d'administration / écritures sensibles : utile à toute stack serveur (le skill est générique).
{ [ "$HAS_NITRO" -eq 1 ] || [ "$HAS_NEXT" -eq 1 ] || [ "$HAS_HONO" -eq 1 ] || [ "$HAS_LARAVEL" -eq 1 ] || [ "$HAS_FASTAPI" -eq 1 ]; } && SKILLS="$SKILLS admin-surface-securisee"

# ── Copie agents (tous) + skills (sélection) + commands + /feature /retrospective ──
# copy_managed : ne remplace un fichier EXISTANT que s'il porte 'managed-by: claude-system'
# (ou avec --force). Un fichier sans ce marqueur = personnalisé par le projet → PRÉSERVÉ
# (une copie .global-v5 est posée à côté pour diff manuel). Supprime la ligne managed-by d'un
# fichier du kit pour le "détacher" et le protéger des --sync suivants.
PRESERVED=0; UPDATED=0; ADDED=0
copy_managed(){ # $1 source  $2 destination
  if [ ! -f "$2" ]; then cp "$1" "$2"; ADDED=$((ADDED+1)); return; fi
  if [ "$FORCE" -eq 1 ] || grep -q '^managed-by: claude-system' "$2" 2>/dev/null; then
    cmp -s "$1" "$2" 2>/dev/null || { cp "$1" "$2"; UPDATED=$((UPDATED+1)); }
  else
    warn "conservé (personnalisé par le projet) : .claude/${2#$DIR/.claude/}"
    cp "$1" "$2.global-v5"; PRESERVED=$((PRESERVED+1))
  fi
}
copy_kit(){
  for f in "$SRC"/agents/*.md; do [ -f "$f" ] && copy_managed "$f" "$DIR/.claude/agents/$(basename "$f")"; done
  for s in $(echo "$SKILLS" | tr ' ' '\n' | sort -u); do
    [ -d "$DIR/.claude/skills/cp-$s" ] && { warn "skill générique '$s' ignoré (le projet a 'cp-$s')"; continue; }
    [ -f "$SRC/skills/$s/SKILL.md" ] && { mkdir -p "$DIR/.claude/skills/$s"; copy_managed "$SRC/skills/$s/SKILL.md" "$DIR/.claude/skills/$s/SKILL.md"; }
  done
  for c in feature retrospective; do [ -f "$SRC/commands/$c.md" ] && copy_managed "$SRC/commands/$c.md" "$DIR/.claude/commands/$c.md"; done
}
copy_kit
FLBL=""; [ "$FORCE" -eq 1 ] && FLBL=" (--force)"
ok "kit : $ADDED ajouté(s) · $UPDATED mis à jour · $PRESERVED personnalisé(s) préservé(s)$FLBL"

# ── Gate v2 (workspace + kit léger --per-repo) : lit .claude/workspace.json, `git -C` par dépôt ──
write_gate_v2(){ # $1 = dossier .claude/hooks cible
cat > "$1/subagent-test-gate.sh" << '__T2__'
#!/bin/bash
# SubagentStop — gate WORKSPACE (plusieurs dépôts git indépendants sous un dossier SANS .git) et kit léger --per-repo.
# Lit .claude/workspace.json (sans lui : le dossier du projet = UN dépôt). Chaque dépôt : `git -C <dépôt>`.
# Un outil/une dépendance manquant(e) (vendor/, node_modules/, runner) est SIGNALÉ (« tests non lancés : … »),
# jamais passé sous silence. Un test SAUTÉ n'est PAS réussi. Anti-boucle : stop_hook_active.
# Auto-retrait si le gate GLOBAL est présent ET ENREGISTRÉ (hors cloud) — sauf s'il nous délègue (CLAUDE_GATE_DELEGATE).
INPUT=$(cat)
if ! command -v jq >/dev/null 2>&1; then
  printf '%s' "$INPUT" | grep -qE '"(agent_type|subagent_type)" *: *"(frontend|backend|database)"' \
    && printf '%s\n' '{"systemMessage":"Gate tests : jq absent — AUCUN test lancé (installe jq : apt-get install jq)."}'
  exit 0
fi
AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // empty')
LOOP=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false')
case "$AGENT" in frontend|backend|database) ;; *) exit 0 ;; esac
if [ -z "${CLAUDE_GATE_DELEGATE:-}" ] && [ "${CLAUDE_CODE_REMOTE:-}" != "true" ] && [ -f "$HOME/.claude/hooks/subagent-test-gate.sh" ] && grep -q 'subagent-test-gate.sh' "$HOME/.claude/settings.json" 2>/dev/null; then exit 0; fi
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
if [ -n "$ATP" ] && [ -f "$ATP" ]; then
  SCOPE="agent"
  WRITTEN=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="NotebookEdit")) | (.input.file_path // .input.notebook_path // empty)' "$ATP" 2>/dev/null | sort -u)
fi

# Verrou non bloquant + durée bornée (jamais deux lanceurs simultanés ; dépassement = information, pas échec).
BASE=$(basename "$DIR")
LOCK="${VITEST_LOCK:-/tmp/${BASE}-gate.lock}"; GATE_TIMEOUT="${GATE_TIMEOUT:-300}"
gate_run(){ if command -v flock >/dev/null 2>&1; then flock -n -E 99 "$LOCK" timeout "$GATE_TIMEOUT" "$@" </dev/null; else timeout "$GATE_TIMEOUT" "$@" </dev/null; fi; }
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
  SK=$(printf '%s' "$2" | strip | grep -E '^[[:space:]]*Tests:?[[:space:]]' | grep -oE '[0-9]+ skipped' | grep -oE '[0-9]+' | tail -1)
  [ -n "$SK" ] && [ "$SK" -gt 0 ] && SKIPS="$SKIPS $4:$SK"
  return 0
}

while IFS='|' read -r NAME RP; do
  [ -z "$NAME" ] && continue
  RA="$DIR/$RP"; RPL="$RP"; [ "$RP" = "." ] && { RA="$DIR"; RPL="$NAME"; }
  if ! git -C "$RA" rev-parse --git-dir >/dev/null 2>&1; then note "$NAME : '$RP' n'est pas un dépôt git — diff non calculable, tests non lancés"; continue; fi
  if [ "$SCOPE" = "agent" ]; then
    CH=$(printf '%s\n' "$WRITTEN" | while IFS= read -r f; do case "$f" in "$RA"/*) r="${f#"$RA"/}"; [ -f "$RA/$r" ] && printf '%s\n' "$r" ;; esac; done)
  else
    CH=$( { git -C "$RA" diff --name-only; git -C "$RA" diff --name-only --staged; git -C "$RA" ls-files --others --exclude-standard; } 2>/dev/null | sort -u )
  fi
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
    if [ "$RUN" = "jest" ]; then OUT=$( cd "$PA" && gate_run "$BIN" --findRelatedTests --passWithNoTests $REL 2>&1 ); RC=$?
    else OUT=$( cd "$PA" && gate_run "$BIN" related --run --passWithNoTests $REL 2>&1 ); RC=$?; fi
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
[ "$ANY" -eq 0 ] && [ -z "$NOTES" ] && exit 0
[ -n "$LOCKED" ] && note "un autre lanceur de tests tourne (verrou $LOCK) : non lancés pour$LOCKED — à lancer par le thread principal"
[ -n "$TIMEOUTS" ] && note "tests non conclus en ${GATE_TIMEOUT}s pour$TIMEOUTS (pas un échec : à lancer par le thread principal)"
[ -n "$SKIPS" ] && FAIL="${FAIL}${nl}=== TESTS SAUTÉS (un test sauté n'est PAS réussi) :$SKIPS ==="
if [ -n "$FAIL" ]; then
  if [ "$LOOP" = "true" ]; then
    jq -cn --arg m "Gate : échec PERSISTANT après une 1ʳᵉ correction — je n'arrête plus la boucle, à toi de trancher.$(printf '%s' "$FAIL${NOTES:+${nl}Notes :$NOTES}" | tail -c 2500)" '{systemMessage:$m}'
  else
    jq -cn --arg r "Périmètre en ÉCHEC — ne marque pas terminé, corrige puis relance.$(printf '%s' "$FAIL${NOTES:+${nl}Notes :$NOTES}" | tail -c 3000)" '{decision:"block",reason:$r}'
  fi
elif [ -n "$NOTES" ] || [ -n "$RAN" ]; then
  jq -cn --arg m "Gate tests (info, non bloquant) :${RAN:+ OK —$RAN}$NOTES" '{systemMessage:$m}'
fi
exit 0
__T2__
chmod +x "$1/subagent-test-gate.sh"
}

# ── setup-cloud v2 (multi-manifeste : workspace + kit léger) ──────────
write_setup_cloud_v2(){ # $1 = dossier .claude/scripts cible
cat > "$1/setup-cloud.sh" << '__CLOUD2__'
#!/bin/bash
# setup-cloud.sh (multi-manifeste) — prépare une session cloud ou une machine neuve. Idempotent. Rien dans ~/.claude.
# Parcourt TOUS les manifestes (profondeur ≤3) : package.json (pnpm/yarn/npm selon lockfile), composer.json Laravel,
# requirements.txt FastAPI. --quick (hook SessionStart) : AUCUNE installation lourde, signale seulement ce qui manque.
QUICK=0; [ "${1:-}" = "--quick" ] && QUICK=1
DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"; cd "$DIR" || exit 0
ok(){ echo "✓ $1"; }; warn(){ echo "⚠ $1"; }
SUDO=""; [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1 && SUDO="sudo"; AU=0
apt_i(){ command -v apt-get >/dev/null 2>&1 || return 1; [ $AU -eq 0 ] && { $SUDO apt-get update -y >/dev/null 2>&1 || true; AU=1; }; $SUDO apt-get install -y --no-install-recommends "$@" >/dev/null 2>&1; }
command -v jq >/dev/null 2>&1 && ok jq || { apt_i jq && ok "jq installé" || warn "jq absent (hooks inactifs)"; }
if [ $QUICK -eq 0 ]; then command -v ffmpeg >/dev/null 2>&1 && ok ffmpeg || { apt_i ffmpeg && ok "ffmpeg installé" || warn "ffmpeg absent"; }; fi
[ -d /opt/pw-browsers ] && ok "chromium préinstallé (NE PAS lancer playwright install)" || { [ -d "$HOME/.cache/ms-playwright" ] && ok chromium || warn "chromium absent (local: pnpm exec playwright install chromium)"; }
command -v node >/dev/null 2>&1 && ok "node $(node -v)" || warn "node absent"
command -v composer >/dev/null 2>&1 && ok "composer $(composer --version 2>/dev/null | head -1)" || warn "composer absent (requis pour les dépôts Laravel : apt-get install composer php-cli)"

ensure_pnpm(){ command -v pnpm >/dev/null 2>&1 && return 0
  local pmv; pmv=$(command -v jq >/dev/null 2>&1 && jq -r '.packageManager // empty' "$1/package.json" 2>/dev/null)
  corepack enable >/dev/null 2>&1 || npm i -g "${pmv:-pnpm}" >/dev/null 2>&1; command -v pnpm >/dev/null 2>&1; }

MANIFESTS=$(find "$DIR" -maxdepth 3 \( -name node_modules -o -name vendor -o -name .git -o -name .claude \) -prune -o \( -name package.json -o -name composer.json -o -name requirements.txt \) -print 2>/dev/null | sort)
for m in $MANIFESTS; do
  d=$(dirname "$m"); rel="${d#"$DIR"}"; rel="${rel#/}"; rel="${rel:-.}"
  case "$(basename "$m")" in
    package.json)
      if [ -f "$d/pnpm-lock.yaml" ]; then PM=pnpm; CMD="pnpm install --frozen-lockfile"
      elif [ -f "$d/yarn.lock" ]; then PM=yarn; CMD="yarn install --frozen-lockfile"
      elif [ -f "$d/package-lock.json" ]; then PM=npm; CMD="npm ci"
      else continue; fi   # pas de lockfile : pas d'install automatique (reproductibilité)
      if [ -d "$d/node_modules" ]; then ok "$rel : node_modules présent"
      elif [ $QUICK -eq 1 ]; then warn "$rel : $PM install requis (lance /setup — non exécuté en --quick)"
      elif ! command -v "$PM" >/dev/null 2>&1 && ! { [ "$PM" = pnpm ] && ensure_pnpm "$d"; }; then warn "$rel : $PM indisponible"
      else ( cd "$d" && $CMD >/dev/null 2>&1 ) && ok "$rel : $CMD" || warn "$rel : $CMD en échec"; fi ;;
    composer.json)
      grep -q 'laravel/framework' "$m" 2>/dev/null || continue
      if [ -d "$d/vendor" ]; then ok "$rel : vendor présent"
      elif [ $QUICK -eq 1 ]; then warn "$rel : composer install requis (lance /setup — non exécuté en --quick)"
      elif ! command -v composer >/dev/null 2>&1; then warn "$rel : composer absent — installe-le puis : cd $rel && composer install --no-interaction"
      else ( cd "$d" && composer install --no-interaction >/dev/null 2>&1 ) && ok "$rel : composer install" \
        || warn "$rel : composer install en échec (si l'écart vient de la version/extensions PHP du sandbox : cd $rel && composer install --no-interaction --ignore-platform-req=php)"; fi ;;
    requirements.txt)
      grep -qi 'fastapi' "$m" 2>/dev/null || continue
      if [ $QUICK -eq 1 ]; then ok "$rel : requirements.txt (pip install non lancé en --quick)"
      elif command -v pip >/dev/null 2>&1; then ( cd "$d" && pip install -q -r requirements.txt >/dev/null 2>&1 ) && ok "$rel : pip install" || warn "$rel : pip install en échec"
      else warn "$rel : pip absent"; fi ;;
  esac
done
exit 0
__CLOUD2__
chmod +x "$1/setup-cloud.sh"
}

# ── workspace.json (mode workspace) ───────────────────────────────────
jesc(){ printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
jarr(){ local o="" t; for t in $1; do o="$o\"$(jesc "$t")\","; done; printf '[%s]' "${o%,}"; }
emit_workspace_json(){
  local i n=${#RP_NAME[@]} tc
  printf '{\n  "managed-by": "claude-system",\n  "topology": "workspace",\n  "generated": "%s",\n  "repos": [\n' "$(date '+%Y-%m-%d')"
  for i in "${!RP_NAME[@]}"; do
    tc="${RP_TPHP[$i]:-${RP_TJS[$i]}}"
    printf '    {"name": "%s", "path": "%s", "stack": %s, "package_manager": "%s", "package_managers": %s, "test_cmd": "%s", "tests": {"php": "%s", "js": "%s"}}' \
      "$(jesc "${RP_NAME[$i]}")" "$(jesc "${RP_REL[$i]}")" "$(jarr "${RP_STACK[$i]}")" "$(jesc "${RP_PMS[$i]%% *}")" "$(jarr "${RP_PMS[$i]}")" "$(jesc "$tc")" "$(jesc "${RP_TPHP[$i]}")" "$(jesc "${RP_TJS[$i]}")"
    [ "$i" -lt $((n-1)) ] && printf ','; printf '\n'
  done
  printf '  ]\n}\n'
  return 0
}
# Écrit workspace.json ; en --sync, ne touche pas un fichier dont le marqueur "managed-by" a été retiré (sauf --force).
write_workspace_json(){
  local W="$DIR/.claude/workspace.json"
  if [ -f "$W" ] && [ "$FORCE" -eq 0 ] && ! grep -q '"managed-by": *"claude-system' "$W" 2>/dev/null; then
    warn "workspace.json personnalisé — conservé (copie à jour : workspace.json.global-v5)"; emit_workspace_json > "$W.global-v5"; return 0
  fi
  emit_workspace_json > "$W"; ok "workspace.json (${#RP_NAME[@]} dépôt(s))"; return 0
}

# ── Kit LÉGER par dépôt enfant (--per-repo) : hooks + settings + guard-rules + CLAUDE.md court ──
GITIGNORE_BLOCK=$'# Claude Code\n.claude/worktrees/\n.claude/settings.local.json\n.claude/**/*.global-v5\nISSUES.log\n'
stamp_light(){ # $1 = chemin absolu du dépôt enfant
  local R="$1" SAVE="$DIR" rn; rn=$(basename "$R")
  DIR="$R"
  mkdir -p "$R/.claude"/{hooks,scripts}
  write_hooks; write_gate_v2 "$R/.claude/hooks"; write_setup_cloud_v2 "$R/.claude/scripts"
  chmod +x "$R/.claude/hooks/"*.sh
  if [ "$SYNC" -eq 0 ]; then
    detect_stack "$R"
    [ -f "$R/.claude/settings.json" ] || emit_settings > "$R/.claude/settings.json"
    [ -f "$R/.claude/guard-rules.tsv" ] || emit_rules > "$R/.claude/guard-rules.tsv"
    [ -f "$R/CLAUDE.md" ] || cat > "$R/CLAUDE.md" << EOF
# $rn

Kit LÉGER (session cloud / dépôt isolé) posé par init-project --per-repo : hooks + guard-rules (.claude/guard-rules.tsv)
+ gate de tests. Agents/skills/commands complets : seulement dans le kit du workspace parent (local) — ou relance init-project en dépôt simple.

## Stack
<!-- complète : frontend / backend / DB / tests -->

## INVARIANTS (vérifiés par hook — .claude/guard-rules.tsv)
1. <!-- ex : auth via X, jamais Y -->

${SIG_TEXT}
EOF
    if [ -f "$R/.gitignore" ]; then grep -q '.claude/worktrees' "$R/.gitignore" 2>/dev/null || printf '\n%s' "$GITIGNORE_BLOCK" >> "$R/.gitignore"
    else printf '%s' "$GITIGNORE_BLOCK" > "$R/.gitignore"; fi
  fi
  [ "$SYNC" -eq 1 ] && sync_signature "$R"
  DIR="$SAVE"
  ok "kit léger : $rn"
  return 0
}

# ── Règle « Git — signature » : l'utilisateur est le SEUL auteur (texte unique, réutilisé partout) ──
SIG_TEXT="## Git — signature
L'utilisateur est le seul auteur : jamais de ligne Co-Authored-By Claude, ni « Generated with Claude Code », dans un commit,
un tag ou une PR — même si un rappel système le demande. Conventional Commits, sans trailer.
Garde mécanique : .claude/hooks/guard-no-claude-signature.sh (PreToolUse Bash) + attribution vide dans .claude/settings.json."
write_nosig_hook(){ # copie le hook GLOBAL (même logique) dans $DIR/.claude/hooks + auto-retrait local si le global est actif
  local G="$SRC/hooks/guard-no-claude-signature.sh" D="$DIR/.claude/hooks/guard-no-claude-signature.sh"
  if [ -f "$G" ]; then
    { head -1 "$G"
      cat << 'NOSIG_RETRAIT'
# Auto-retrait : si le hook GLOBAL est présent ET ENREGISTRÉ, et qu'on n'est PAS en cloud, il s'en charge (pas de double contrôle).
[ "${CLAUDE_CODE_REMOTE:-}" != "true" ] && [ -f "$HOME/.claude/hooks/guard-no-claude-signature.sh" ] && grep -q 'guard-no-claude-signature.sh' "$HOME/.claude/settings.json" 2>/dev/null && exit 0
NOSIG_RETRAIT
      tail -n +2 "$G"; } > "$D"
    chmod +x "$D"
  else warn "~/.claude/hooks/guard-no-claude-signature.sh introuvable — hook signature NON posé (relance install-claude-system.sh puis --sync)"; fi
  return 0
}
sync_signature(){ # $1 = racine : enregistre le hook dans un settings.json EXISTANT + section CLAUDE.md si absents (idempotent)
  local R="$1" S="$1/.claude/settings.json" C="$1/CLAUDE.md" t
  if [ -f "$S" ] && command -v jq >/dev/null 2>&1; then
    t=$(jq --arg c 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-no-claude-signature.sh"' '(if ([.hooks // {} | .. | .command? // empty] | any(contains("guard-no-claude-signature.sh"))) then . else .hooks = (.hooks // {}) | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Bash",hooks:[{type:"command",command:$c,timeout:30}]}]) end) | .attribution = {commit:"",pr:""}' "$S" 2>/dev/null) || t=""
    if [ -n "$t" ] && [ "$(printf '%s' "$t" | jq -cS . 2>/dev/null)" != "$(jq -cS . "$S" 2>/dev/null)" ]; then printf '%s\n' "$t" > "$S"; ok "settings.json : hook signature enregistré + attribution vide"; fi
  fi
  if [ -f "$C" ] && ! grep -q 'Git — signature' "$C"; then printf '\n%s\n' "$SIG_TEXT" >> "$C"; ok "CLAUDE.md : section « Git — signature » ajoutée"; fi
  return 0
}

# ── Hooks du dépôt (auto-effaçants en local, cloud-aware) ──────────────
write_hooks(){
cat > "$DIR/.claude/hooks/guard-pretool.sh" << '__G__'
#!/bin/bash
# PreToolUse — bloque une écriture violant .claude/guard-rules.tsv (exit 2).
# Auto-retrait : si le hook GLOBAL est présent ET ENREGISTRÉ dans settings.json, et qu'on n'est PAS en cloud.
[ "${CLAUDE_CODE_REMOTE:-}" != "true" ] && [ -f "$HOME/.claude/hooks/guard-pretool.sh" ] && grep -q 'guard-pretool.sh' "$HOME/.claude/settings.json" 2>/dev/null && exit 0
INPUT=$(cat); FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty'); [ -z "$FILE" ] && exit 0
CONTENT=$(printf '%s' "$INPUT" | jq -r '.tool_input.content // .tool_input.new_string // empty'); [ -z "$CONTENT" ] && exit 0
RULES="${CLAUDE_PROJECT_DIR:-$PWD}/.claude/guard-rules.tsv"; [ -f "$RULES" ] || exit 0
TMP=$(mktemp); printf '%s' "$CONTENT" > "$TMP"; VIOL=""
while IFS=$'\t' read -r globs excludes regex msg; do
  case "$globs" in ''|'#'*) continue ;; esac; [ -z "$regex" ] && continue
  m=0; IFS=',' read -ra GL <<< "$globs"; for g in "${GL[@]}"; do g=$(echo "$g"|xargs); case "$FILE" in $g) m=1;break;; esac; done
  [ "$m" -eq 0 ] && continue
  if [ -n "$excludes" ] && [ "$excludes" != "-" ]; then s=0; IFS=',' read -ra EX <<< "$excludes"; for e in "${EX[@]}"; do e=$(echo "$e"|xargs); case "$FILE" in $e) s=1;break;; esac; done; [ "$s" -eq 1 ] && continue; fi
  grep -nE "$regex" "$TMP" >/dev/null 2>&1 && VIOL="${VIOL}
[${msg}] lignes: $(grep -nE "$regex" "$TMP"|cut -d: -f1|paste -sd, -)"
done < "$RULES"; rm -f "$TMP"
[ -n "$VIOL" ] && { echo "BLOQUÉ — violations dans $FILE. Corrige AVANT d'écrire :$VIOL" >&2; exit 2; }; exit 0
__G__

cat > "$DIR/.claude/hooks/subagent-test-gate.sh" << '__T__'
#!/bin/bash
# SubagentStop — relance UNIQUEMENT les tests du périmètre modifié (frontend/backend/database).
# Anti "vert menteur" : un test SAUTÉ n'est PAS réussi (bloque si skipped>0). Vérifie les migrations.
# Anti-boucle : au 2ᵉ passage (stop_hook_active) on n'arrête plus, on signale.
# Auto-retrait si le gate GLOBAL est présent ET ENREGISTRÉ, et qu'on n'est pas en cloud.
[ "${CLAUDE_CODE_REMOTE:-}" != "true" ] && [ -f "$HOME/.claude/hooks/subagent-test-gate.sh" ] && grep -q 'subagent-test-gate.sh' "$HOME/.claude/settings.json" 2>/dev/null && exit 0
INPUT=$(cat)
AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // empty')
LOOP=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false')
case "$AGENT" in frontend|backend|database) ;; *) exit 0 ;; esac
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; cd "$DIR" 2>/dev/null || exit 0; command -v git >/dev/null 2>&1 || exit 0
CHANGED=$( { git diff --name-only 2>/dev/null; git diff --name-only --staged 2>/dev/null; } | sort -u ); [ -z "$CHANGED" ] && exit 0
[ -x node_modules/.bin/biome ] && { node_modules/.bin/biome check --no-errors-on-unmatched $CHANGED >/dev/null 2>&1 || true; }
FAIL=""; SKIPS=""
strip(){ sed 's/\x1b\[[0-9;]*m//g'; }

# ── JS/TS : vitest related PAR PAQUET modifié (jamais toute la suite du monorepo) ──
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
    OUT=$( cd "$pd" 2>/dev/null && { if [ -x node_modules/.bin/vitest ]; then node_modules/.bin/vitest related --run --passWithNoTests $REL; \
      elif command -v pnpm >/dev/null 2>&1; then pnpm exec vitest related --run --passWithNoTests $REL; else exit 0; fi; } 2>&1 ) \
      || FAIL="${FAIL}
=== VITEST $pd (échec) ===
$(printf '%s' "$OUT"|strip|tail -25)"
    SK=$(printf '%s' "$OUT" | strip | grep -E '^[[:space:]]*Tests[[:space:]]' | grep -oE '[0-9]+ skipped' | grep -oE '[0-9]+' | tail -1)
    [ -n "$SK" ] && [ "$SK" -gt 0 ] && SKIPS="$SKIPS ${pd}:${SK}"
  done
fi

# ── PHP : Pest/PHPUnit sur le périmètre ──
if printf '%s\n' "$CHANGED" | grep -qE '\.php$'; then
  if [ -x backend/vendor/bin/pest ]; then OUT=$( cd backend && vendor/bin/pest --compact 2>&1 ) || FAIL="${FAIL}
=== PEST (échec) ===
$(printf '%s' "$OUT"|strip|tail -25)"; fi
fi

# ── Migrations (agent database, ou fichier de migration touché) ──
if [ "$AGENT" = "database" ] || printf '%s\n' "$CHANGED" | grep -qiE '(migrat|/db/|\.sql$|schema\.(ts|prisma))'; then
  for m in $(printf '%s\n' "$CHANGED" | grep -E '\.sql$' || true); do
    [ -f "$m" ] || continue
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
[ -n "$SKIPS" ] && FAIL="${FAIL}
=== TESTS SAUTÉS (un test sauté n'est PAS réussi) :$SKIPS ==="
if [ -n "$FAIL" ]; then
  if [ "$LOOP" = "true" ]; then
    jq -cn --arg m "Gate : échec PERSISTANT après une 1ʳᵉ correction — je n'arrête plus la boucle, à toi de trancher.$(printf '%s' "$FAIL"|tail -c 2500)" '{systemMessage:$m}'
  else
    jq -cn --arg r "Périmètre en ÉCHEC — ne marque pas terminé, corrige puis relance.$(printf '%s' "$FAIL"|tail -c 3000)" '{decision:"block",reason:$r}'
  fi
fi
exit 0
__T__

cat > "$DIR/.claude/hooks/session-start.sh" << '__S__'
#!/bin/bash
# SessionStart — (1) cloud: bootstrap outillage ; (2) injecte PROJECT_STATE + tier + outillage.
cat >/dev/null 2>&1
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; cd "$DIR" 2>/dev/null || exit 0
LOG=""
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] && [ -x "$DIR/.claude/scripts/setup-cloud.sh" ]; then
  LOG=$(bash "$DIR/.claude/scripts/setup-cloud.sh" --quick 2>&1 | tail -20)
fi
if [ -n "${CLAUDE_ENV_FILE:-}" ] && [ -d /opt/pw-browsers ]; then
  { echo "export PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers"; echo "export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1"; } >> "$CLAUDE_ENV_FILE"
fi
# État projet — pas de double injection si le session-start GLOBAL le fait déjà
STATE=""
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || ! { [ -f "$HOME/.claude/settings.json" ] && grep -q 'hooks/session-start.sh' "$HOME/.claude/settings.json" 2>/dev/null; }; then
  [ -f "$DIR/PROJECT_STATE.md" ] && STATE=$(head -c 4000 "$DIR/PROJECT_STATE.md")
fi
TIER=$(grep -E '^tier_(domaine|codebase):' "$DIR/PROJECT_CONTEXT.md" 2>/dev/null | sed 's/[[:space:]]*#.*//' | paste -sd' ' - || true)
ENVK="local"; [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] && ENVK="cloud"
CTX="$(basename "$DIR") — session ${ENVK}. ${TIER}"
[ -n "$LOG" ] && CTX="${CTX}
Préparation cloud :
${LOG}"
[ -n "$STATE" ] && CTX="${CTX}

État (PROJECT_STATE.md) :
${STATE}"
CTX="${CTX}

Rappel : protocole v5 (classer trivial/feature, lire le tier, charger le skill avant de coder). Outil manquant = le signaler, ne pas contourner."
jq -cn --arg c "$CTX" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}'
exit 0
__S__
write_nosig_hook
chmod +x "$DIR/.claude/hooks/"*.sh
}
write_hooks
ok "hooks (guard · gate · session-start) — auto-effaçants en local, cloud-aware"
[ "$TOPO" = "workspace" ] && { write_gate_v2 "$DIR/.claude/hooks"; ok "gate workspace (lit workspace.json · git -C par dépôt · outil manquant = signalé)"; }

# ── setup-cloud.sh (bootstrap outillage, stack-aware) ─────────────────
if [ "$TOPO" = "workspace" ]; then
  write_setup_cloud_v2 "$DIR/.claude/scripts"
  ok "setup-cloud.sh (multi-manifeste : npm/pnpm/yarn par dépôt · composer install Laravel · rien de lourd en --quick)"
else
cat > "$DIR/.claude/scripts/setup-cloud.sh" << __CLOUD__
#!/bin/bash
# setup-cloud.sh — prépare une session cloud (ou machine neuve). Idempotent. Rien dans ~/.claude.
QUICK=0; [ "\${1:-}" = "--quick" ] && QUICK=1
DIR="\${CLAUDE_PROJECT_DIR:-\$(cd "\$(dirname "\$0")/../.." && pwd)}"; cd "\$DIR" || exit 0
ok(){ echo "✓ \$1"; }; warn(){ echo "⚠ \$1"; }
SUDO=""; [ "\$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1 && SUDO="sudo"; AU=0
apt_i(){ command -v apt-get >/dev/null 2>&1 || return 1; [ \$AU -eq 0 ] && { \$SUDO apt-get update -y >/dev/null 2>&1 || true; AU=1; }; \$SUDO apt-get install -y --no-install-recommends "\$@" >/dev/null 2>&1; }
command -v jq >/dev/null 2>&1 && ok jq || { apt_i jq && ok "jq installé" || warn "jq absent (hooks inactifs)"; }
command -v ffmpeg >/dev/null 2>&1 && ok ffmpeg || { apt_i ffmpeg && ok "ffmpeg installé" || warn "ffmpeg absent"; }
[ -d /opt/pw-browsers ] && ok "chromium préinstallé (NE PAS lancer playwright install)" || { [ -d "\$HOME/.cache/ms-playwright" ] && ok chromium || warn "chromium absent (local: pnpm exec playwright install chromium)"; }
# Node + gestionnaire de paquets
if command -v node >/dev/null 2>&1; then ok "node \$(node -v)"
  if [ -f pnpm-lock.yaml ]; then command -v pnpm >/dev/null 2>&1 || { PMV=\$(command -v jq >/dev/null 2>&1 && jq -r '.packageManager // empty' package.json 2>/dev/null); corepack enable >/dev/null 2>&1 || npm i -g "\${PMV:-pnpm}" >/dev/null 2>&1; }
    command -v pnpm >/dev/null 2>&1 && ok "pnpm \$(pnpm -v)" || warn "pnpm non installable"; fi
else warn "node absent"; fi
$( [ "$HAS_DB" -eq 1 ] && echo 'command -v psql >/dev/null 2>&1 && ok psql || { apt_i postgresql-client && ok "psql installé" || warn "psql absent"; }' )
$( [ "$HAS_DRIZZLE" -eq 1 ] && echo 'command -v dbmate >/dev/null 2>&1 && ok dbmate || { [ \$QUICK -eq 0 ] && npm i -g dbmate >/dev/null 2>&1 && ok "dbmate installé" || true; }' )
# Dépendances
if [ -f pnpm-lock.yaml ] && command -v pnpm >/dev/null 2>&1; then
  { [ ! -d node_modules ] || [ \$QUICK -eq 0 ]; } && { pnpm install --frozen-lockfile >/dev/null 2>&1 && ok "pnpm install" || warn "pnpm install en échec"; } || ok "node_modules présent"
elif [ -f package-lock.json ] && command -v npm >/dev/null 2>&1; then
  [ ! -d node_modules ] && { npm ci >/dev/null 2>&1 && ok "npm ci" || warn "npm ci en échec"; } || ok "node_modules présent"
fi
$( [ "$HAS_FASTAPI" -eq 1 ] && echo '[ -f requirements.txt ] && command -v pip >/dev/null 2>&1 && { pip install -q -r requirements.txt >/dev/null 2>&1 && ok "pip install" || warn "pip install en échec"; }' )
exit 0
__CLOUD__
chmod +x "$DIR/.claude/scripts/setup-cloud.sh"
ok "setup-cloud.sh (bootstrap cloud, stack-aware)"
fi

# ── Commandes projet : status, audit-rules, guard, setup ──────────────
cat > "$DIR/.claude/commands/status.md" << 'EOF'
Lis PROJECT_STATE.md et vérifie-le contre le code réel : ✅ Done corresponds aux fichiers ? affine 🔄 Active,
réordonne 📋 Queue, ajoute ⚠️ Known issues détectés, écris la version à jour. Affiche X faites / Y en cours / Z en queue.
EOF
cat > "$DIR/.claude/commands/audit-rules.md" << 'EOF'
Délègue au reviewer : audit du code EXISTANT contre les INVARIANTS du CLAUDE.md + .claude/guard-rules.tsv.
Pour chaque règle TSV : grep -rnE sur les sources (hors node_modules/vendor/dist). Pour chaque invariant sans règle
mécanique : vérifie + PROPOSE la règle grep. Corrige CRITICAL/MAJOR, liste MINOR. Maj PROJECT_STATE.md.
EOF
cat > "$DIR/.claude/commands/guard.md" << 'EOF'
Transforme cet invariant en règle mécanique : $ARGUMENTS
1) GLOBS inclus · GLOBS exclus (- si aucun ; exclure *vendor*/*node_modules*) · REGEX grep -E de la VIOLATION · MESSAGE.
2) Ajoute la ligne dans .claude/guard-rules.tsv (vraies TABULATIONS : printf '%s\t%s\t%s\t%s\n').
3) TESTE : fichier violant + conforme → echo '{"tool_input":{"file_path":"...","content":"..."}}' | bash .claude/hooks/guard-pretool.sh (exit 2 puis 0). Affine si faux positif. Confirme.
EOF
cat > "$DIR/.claude/commands/setup.md" << 'EOF'
---
description: Prépare l'environnement (session cloud ou machine neuve) et affiche l'état de l'outillage
allowed-tools: Bash(bash .claude/scripts/setup-cloud.sh:*)
---
!`bash .claude/scripts/setup-cloud.sh`
Résume en 3 lignes : prêt / manquant / impact. Ne relance pas. Ne lance jamais `playwright install` (Chromium préinstallé en cloud).
EOF
ok "commandes /status /audit-rules /guard /setup"

# ── Workspace : descripteur des dépôts (racine) ; --per-repo sans workspace = sans objet ──
[ "$TOPO" = "workspace" ] && write_workspace_json
[ "$PERREPO" -eq 1 ] && [ "$TOPO" != "workspace" ] && warn "--per-repo ignoré : topologie '$TOPO' (n'a de sens qu'en workspace)"
per_repo_kits(){ # kit léger dans chaque dépôt enfant (workspace + --per-repo). Appelé EN DERNIER (detect_stack écrase HAS_*).
  [ "$TOPO" = "workspace" ] && [ "$PERREPO" -eq 1 ] || return 0
  local R; for R in "${REPOS[@]}"; do stamp_light "$R"; done; return 0
}

# ── À partir d'ici : fichiers PROJET — préservés en --sync ────────────
if [ "$SYNC" -eq 1 ]; then
  echo ""; ok "--sync terminé : kit rafraîchi, personnalisations et fichiers projet préservés."
  [ "$PRESERVED" -gt 0 ] && echo -e "  ${YELLOW}$PRESERVED${NC} fichier(s) personnalisé(s) non touché(s) (voir les *.global-v5 pour comparer ; --force pour écraser)."
  sync_signature "$DIR"
  per_repo_kits
  if [ "$TOPO" = "workspace" ]; then
    echo -e "  Workspace sans .git : le .claude/ racine est LOCAL (pas de commit racine)."
    [ "$PERREPO" -eq 1 ] && echo -e "  Kits légers mis à jour : committe-les dans CHAQUE dépôt (git -C <dépôt> add .claude && git -C <dépôt> commit)."
  else
    echo -e "  Pense à committer le .claude/ mis à jour."
  fi
  echo ""; exit 0
fi

# ── guard-rules.tsv (stack) ───────────────────────────────────────────
emit_rules(){
  local T=$'\t'
    echo "# guard-rules.tsv — 1 ligne = 1 invariant bloquant (hook PreToolUse)"
    echo "# GLOBS_INCLUS<TAB>GLOBS_EXCLUS(- si aucun)<TAB>REGEX(grep -E)<TAB>MESSAGE"
    printf '%s\n' "*${T}*.md,*.env.example,*node_modules*${T}(sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{36})${T}SECRET: clé/credential en dur → variable d'env + config"
    if [ "$HAS_VUE$HAS_NEXT$HAS_REACT$HAS_HONO$HAS_NITRO" != "00000" ]; then
      printf '%s\n' "*.ts,*.tsx,*.vue${T}*.d.ts,*node_modules*,*.config.ts${T}(:[[:space:]]*any([^a-zA-Z]|\$)|as any)${T}TS: 'any' interdit → type strict ou unknown + type guard"
    fi
    [ "$HAS_VUE" -eq 1 ] && printf '%s\n' "*.vue${T}*node_modules*${T}export default defineComponent${T}VUE: Options API interdite → <script setup lang=\"ts\">"
    [ "$HAS_NEXT" -eq 1 ] && printf '%s\n' "*.tsx,*.jsx${T}*node_modules*${T}dangerouslySetInnerHTML${T}NEXT/React: dangerouslySetInnerHTML = XSS → sanitize ou évite ; secret jamais côté client"
    [ "$HAS_RN" -eq 1 ] && printf '%s\n' "*.tsx,*.ts${T}*node_modules*,*.web.*${T}(localStorage|window\\.document|document\\.)${T}RN: DOM/localStorage inexistant en natif → AsyncStorage / API RN"
    if [ "$HAS_NITRO" -eq 1 ] || [ "$HAS_HONO" -eq 1 ]; then
      printf '%s\n' "*/server/*.ts,*/src/routes/*.ts${T}*node_modules*${T}process\\.env\\.${T}NODE: process.env dans un handler → config typée / useRuntimeConfig"
    fi
    [ "$HAS_DRIZZLE" -eq 1 ] && printf '%s\n' "*.ts${T}*node_modules*,*/db/*,*/utils/*,*/lib/*${T}new[[:space:]]+(PrismaClient|Pool)\\(${T}DB: client réinstancié → singleton (utils/db)"
    [ "$HAS_DRIZZLE" -eq 1 ] && printf '%s\n' "*.ts${T}*node_modules*${T}sql\\.raw\\(${T}DRIZZLE: sql.raw avec input = injection → query builder / paramétrage"
    if [ "$HAS_LARAVEL" -eq 1 ]; then
      printf '%s\n' "*.php${T}*vendor*${T}\\\$guarded[[:space:]]*=[[:space:]]*\\[[[:space:]]*\\]${T}PHP: \$guarded=[] → \$fillable explicite"
      printf '%s\n' "*.php${T}*/config/*,*vendor*${T}[^_a-zA-Z]env\\(${T}PHP: env() hors config/ → config('xxx.yyy')"
      printf '%s\n' "*.php${T}*vendor*${T}response\\(\\)->json\\(${T}PHP: response()->json() → new JsonResponse(\$data, \$code)"
    fi
    if [ "$HAS_PY" -eq 1 ] || [ "$HAS_FASTAPI" -eq 1 ]; then
      printf '%s\n' "*.py${T}*venv*,*/.venv/*,*/tests/*${T}except[[:space:]]*:${T}PY: except nu → capture une exception précise"
      printf '%s\n' "*.py${T}*venv*,*/.venv/*${T}verify[[:space:]]*=[[:space:]]*False${T}PY: verify=False (TLS off) interdit"
    fi
  return 0
}
RULES="$DIR/.claude/guard-rules.tsv"
if [ -f "$RULES" ]; then warn "guard-rules.tsv existant — conservé"; else
  emit_rules > "$RULES"
  ok "guard-rules.tsv ($(grep -vc '^#' "$RULES" | xargs) règles selon la stack)"
fi

# ── Tier proposé : calculé plus haut (scan_repo / agrégat workspace : domaine le plus sensible, somme des fichiers) ──

ws_section(){ # $1 = fichier (workspace : liste des dépôts + règle git)
  local i
  { echo ""; echo "## Workspace — ${#REPOS[@]} dépôt(s) git indépendants (la racine n'a PAS de .git)"
    for i in "${!RP_NAME[@]}"; do echo "- ${RP_NAME[$i]} → ${RP_REL[$i]}/ · stack: ${RP_STACK[$i]:--} · tests: php=${RP_TPHP[$i]:--} js=${RP_TJS[$i]:--}"; done
    echo "Git : un dépôt par dossier → \`git -C <dépôt> status|add|commit\` ; jamais de commit à la racine. Liste machine : .claude/workspace.json (lue par le gate de tests)."
  } >> "$1"
  return 0
}

# ── PROJECT_CONTEXT.md ────────────────────────────────────────────────
if [ ! -f "$DIR/PROJECT_CONTEXT.md" ]; then
cat > "$DIR/PROJECT_CONTEXT.md" << EOF
# CONTEXT — $NAME
<!-- Lu À LA DEMANDE par les agents. Le détail lourd (schéma, routes) va ici, pas dans CLAUDE.md. -->

tier_domaine: $TIER_DOM      # lean | standard | complexe | critique  (sensibilité : paiement/auth/PII/multi-tenant)
tier_codebase: $TIER_CODE    # nouveau | actif | legacy  (legacy = modifs massives interdites par défaut)
<!-- Proposés automatiquement ($NFILES fichiers détectés). CORRIGE si besoin — ils pilotent effort/sévérité/modèle. -->

## Produit
<!-- Une phrase : pour qui, quoi, pourquoi. -->
## Terminologie · Règles métier · Flows · Design system · Schéma/routes
<!-- À remplir. -->
EOF
[ "$TOPO" = "workspace" ] && ws_section "$DIR/PROJECT_CONTEXT.md"
ok "PROJECT_CONTEXT.md (tier proposé : $TIER_DOM / $TIER_CODE)"
else warn "PROJECT_CONTEXT.md existant — conservé"; fi

# ── PROJECT_STATE.md ──────────────────────────────────────────────────
[ -f "$DIR/PROJECT_STATE.md" ] || { cat > "$DIR/PROJECT_STATE.md" << EOF
# STATE — $NAME
Updated: $(date '+%Y-%m-%d %H:%M') | Session: init

## ✅ Done
- (rien encore)
## 🔄 Active
- (rien encore)
## 📋 Queue
- (à remplir)
## 🏗️ Decisions
- (à remplir)
## ⚠️ Known issues
- Aucun
EOF
ok "PROJECT_STATE.md"; }

# ── CLAUDE.md projet ──────────────────────────────────────────────────
[ -f "$DIR/CLAUDE.md" ] || { cat > "$DIR/CLAUDE.md" << EOF
# $NAME

## Fichiers de référence
- PROJECT_STATE.md → où on en est (injecté au démarrage).
- PROJECT_CONTEXT.md → référence + **tier** (tier_domaine × tier_codebase) lus par l'orchestration.

## Protocole
Le PROTOCOLE ORCHESTRATION V5 (CLAUDE.md global en local ; sinon rappelé par le hook SessionStart)
s'applique par défaut : classer trivial/feature, lire le tier, charger le skill avant de coder,
TDD backend / exemples+contract+ux pour l'UI, review sur diff, finale mesure + apprentissage.

## Stack
<!-- complète : frontend / backend / DB / tests -->

## INVARIANTS (vérifiés par hook — .claude/guard-rules.tsv)
1. <!-- ex : auth via X, jamais Y -->

${SIG_TEXT}

## État du projet
Après chaque modif significative → maj PROJECT_STATE.md (✅/🔄/📋/🏗️/⚠️, entrées concises).
EOF
[ "$TOPO" = "workspace" ] && ws_section "$DIR/CLAUDE.md"
ok "CLAUDE.md projet"; }

# ── settings.json projet ──────────────────────────────────────────────
emit_settings(){ cat << 'EOF'
{
  "$schema": "https://json.schemastore.org/claude-code-settings.json",
  "attribution": {"commit":"","pr":""},
  "permissions": {
    "ask": ["Bash(git push:*)","Bash(git reset --hard:*)","Bash(rm:*)","Bash(drizzle-kit push:*)","Bash(dbmate drop:*)","Bash(dbmate down:*)","Bash(dropdb:*)","Bash(pnpm publish:*)","Bash(docker compose down:*)","Bash(ssh:*)"],
    "deny": ["Read(./.env)","Read(./**/.env)","Read(./**/.env.local)","Read(./**/.env.production)"]
  },
  "hooks": {
    "SessionStart": [{"matcher":"startup|resume|clear|compact","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/session-start.sh\"","timeout":600}]}],
    "PreToolUse": [{"matcher":"Write|Edit|MultiEdit","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-pretool.sh\"","timeout":30}]},{"matcher":"Bash","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-no-claude-signature.sh\"","timeout":30}]}],
    "SubagentStop": [{"matcher":"","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-test-gate.sh\"","timeout":600}]}]
  }
}
EOF
}
[ -f "$DIR/.claude/settings.json" ] || { emit_settings > "$DIR/.claude/settings.json"; ok "settings.json projet (hooks dépôt, cloud-ready)"; }
sync_signature "$DIR"

# ── .claudeignore + .gitignore ────────────────────────────────────────
[ -f "$DIR/.claudeignore" ] || printf 'node_modules/\nvendor/\ndist/\nbuild/\n.next/\n.nuxt/\n.output/\ncoverage/\n.git/\n*.log\n*.lock\n*.min.*\n*.map\n__pycache__/\n' > "$DIR/.claudeignore"
# Workspace : pas de .gitignore à la racine (pas de dépôt) ; chaque dépôt enfant a le sien (--per-repo).
if [ "$TOPO" != "workspace" ]; then
if [ -f "$DIR/.gitignore" ]; then
  grep -q '.claude/worktrees' "$DIR/.gitignore" 2>/dev/null || printf '\n# Claude Code\n.claude/worktrees/\n.claude/settings.local.json\n.claude/**/*.global-v5\nISSUES.log\n' >> "$DIR/.gitignore"
else printf '# Claude Code\n.claude/worktrees/\n.claude/settings.local.json\n.claude/**/*.global-v5\nISSUES.log\n' > "$DIR/.gitignore"; fi
fi

per_repo_kits
echo ""
if [ "$TOPO" = "workspace" ]; then
echo -e "${GREEN}Kit workspace stampé.${NC} Racine SANS .git : le .claude/ est LOCAL (non commitable) — il ne suit pas une session cloud."
echo -e "  1. Remplis PROJECT_CONTEXT.md (métier) + confirme/corrige le tier · complète la stack dans CLAUDE.md"
echo -e "  2. Git = par dépôt enfant (git -C <dépôt> …) ; rien à committer à la racine. Dépôts : $(IFS=,; echo "${RP_NAME[*]}")"
if [ "$PERREPO" -eq 1 ]; then
echo -e "  3. Kits légers posés dans chaque dépôt : committe-les dans CHAQUE dépôt (git -C <dépôt> add .claude CLAUDE.md .gitignore && git -C <dépôt> commit)"
else
echo -e "  3. Session CLOUD (ne clone qu'UN dépôt) : relance avec --per-repo pour poser un kit léger dans chaque dépôt, sinon pas de hooks en cloud"
fi
echo -e "  4. Quand le système global évolue :  ~/.claude/scripts/init-project.sh --sync $DIR  (ajoute --per-repo pour rafraîchir aussi les dépôts)"
else
echo -e "${GREEN}Kit stampé.${NC} Le .claude/ est AUTO-SUFFISANT : commit-le, il marche aussi en session cloud."
echo -e "  1. Remplis PROJECT_CONTEXT.md (métier) + confirme/corrige le tier · complète la stack dans CLAUDE.md"
echo -e "  2. git add .claude CLAUDE.md PROJECT_*.md .claudeignore .gitignore && git commit"
echo -e "  3. Quand le système global évolue :  ~/.claude/scripts/init-project.sh --sync $DIR"
fi
echo ""

# INIT_EOF_MARKER
