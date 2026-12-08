#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
# init-project.sh (v5.4) — stampe un KIT .claude/ AUTO-SUFFISANT (dépôt · monorepo · workspace)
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
[ "$HAS_RN" -eq 1 ] && SKILLS="$SKILLS react-native react-ts mobile-security mobile-offline-sync mobile-testing"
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

# ── guard-rules : générateur (défini tôt : utilisé aussi par --sync) ──
# Règles mobiles v5.4 (React Native / Expo). Préfixe MOBILE- : sert aussi à les ajouter UNE FOIS aux projets existants.
is_cng(){ # $1 = racine : projet Expo dont ios/ et android/ ne sont PAS versionnés → générés par `expo prebuild`
  git -C "$1" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 1
  printf '%s\n' "$PKGS" | xargs grep -qsE '"expo"[[:space:]]*:' 2>/dev/null || return 1
  git -C "$1" ls-files 2>/dev/null | grep -vE '(^|/)(node_modules|modules)/' | grep -qE '(^|/)(ios|android)/' && return 1
  return 0
}
emit_mobile_rules(){
  local T=$'\t'
  printf '%s\n' "*.ts,*.tsx,*.js,*.jsx${T}*node_modules*,*.test.*,*.spec.*,*__tests__*,*__mocks__*${T}AsyncStorage\\.(setItem|multiSet|mergeItem)\\([^)]*([Tt]oken|[Ss]ecret|[Pp]assword|[Jj][Ww][Tt]|[Ss]ession|[Rr]efresh)${T}MOBILE-SEC: jeton/secret dans AsyncStorage (non chiffré) → expo-secure-store (Keychain/Keystore)"
  printf '%s\n' "*.ts,*.tsx,*.js,*.jsx,*.json,*.env*${T}*node_modules*,*.md${T}EXPO_PUBLIC_[A-Z0-9_]*(SECRET|PRIVATE|PASSWORD|SERVICE_ROLE)${T}MOBILE-SEC: EXPO_PUBLIC_* est inclus EN CLAIR dans l'app → garde ce secret côté serveur (l'app appelle ton API)"
  printf '%s\n' "*.ts,*.tsx,*.js,*.jsx,*app.json,*app.config.*${T}*node_modules*,*.test.*,*.spec.*,*__tests__*${T}[\"'\`]http://([^l1\"'\`]|l[^o]|1[^0-9])${T}MOBILE-NET: URL http:// en clair (hors localhost / IP locale) → https ; iOS (ATS) et Android bloquent le trafic en clair"
  is_cng "$DIR" && printf '%s\n' "*/ios/*,*/android/*${T}*node_modules*,*/modules/*${T}.${T}MOBILE-CNG: ios/ et android/ sont GÉNÉRÉS par expo prebuild (non versionnés) → modif perdue ; passe par app.json / app.config + config plugin"
  return 0
}
rn_project_files(){ # $1 = racine : projet React Native / Expo → serveur MCP Expo déclaré + .env.eas-simulator ignoré (idempotent)
  [ "$HAS_RN" -eq 1 ] || return 0
  local R="$1" M="$1/.mcp.json" t
  if [ ! -f "$M" ]; then
    printf '%s\n' '{"mcpServers":{"expo":{"type":"http","url":"https://mcp.expo.dev/mcp"}}}' | jq . > "$M" 2>/dev/null \
      && ok ".mcp.json : serveur MCP Expo déclaré (connexion Expo une fois avec /mcp)"
  elif command -v jq >/dev/null 2>&1 && ! jq -e '.mcpServers.expo' "$M" >/dev/null 2>&1; then
    t=$(jq '.mcpServers = ((.mcpServers // {}) + {expo:{type:"http",url:"https://mcp.expo.dev/mcp"}})' "$M" 2>/dev/null) \
      && [ -n "$t" ] && printf '%s\n' "$t" > "$M" && ok ".mcp.json : serveur MCP Expo ajouté (tes autres serveurs conservés)"
  fi
  if [ "$TOPO" != "workspace" ] && [ -f "$R/.gitignore" ] && ! grep -qxF '.env.eas-simulator' "$R/.gitignore"; then
    printf '%s\n' '.env.eas-simulator' >> "$R/.gitignore"; ok ".gitignore : .env.eas-simulator (session EAS Simulators)"
  fi
  return 0
}
rn_hint(){ # projet React Native / Expo : rappel des plugins officiels (installés par toi, jamais automatiquement)
  [ "$HAS_RN" -eq 1 ] || return 0
  echo -e "  ${BLUE}Mobile :${NC} skills react-native · mobile-security · mobile-offline-sync · mobile-testing posés dans le kit."
  echo -e "  Recommandé en local, une fois, depuis ce projet (skills officiels Expo/EAS + performance Callstack) :"
  echo -e "    claude plugin install expo@claude-plugins-official --scope project"
  echo -e "    claude plugin marketplace add callstackincubator/agent-skills"
  echo -e "    claude plugin install react-native-best-practices@callstack-agent-skills --scope project"
  echo -e "  Appareil de test : émulateur Android local, ou EAS Simulators (iOS compris depuis Linux ; offre EAS payante) —"
  echo -e "    en local : eas login · en cloud : variable EXPO_TOKEN dans l'environnement de la session."
  echo -e "  En local, si absents : npm i -g agent-device@latest · Maestro (Java 17+) : https://docs.maestro.dev"
  return 0
}
merge_mobile_rules(){ # $1 = guard-rules.tsv EXISTANT : ajoute UNE SEULE FOIS les règles MOBILE- (aucune ligne existante modifiée)
  local F="$1" N
  [ "$HAS_RN" -eq 1 ] && [ -f "$F" ] || return 0
  grep -q '^# règles mobiles v5.4' "$F" && return 0
  grep -q 'MOBILE-[A-Z]*:' "$F" && return 0   # fichier généré en v5.4 (règles déjà incluses par emit_rules)
  N=$(emit_mobile_rules | grep -c . || true)
  { printf '%s\n' "# règles mobiles v5.4 — ajoutées une seule fois par init-project ; supprime une ligne pour la désactiver (elle ne sera pas remise)"
    emit_mobile_rules; } >> "$F"
  ok "guard-rules.tsv : $N règle(s) mobile(s) ajoutée(s) (lignes existantes inchangées)"
  return 0
}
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
    [ "$HAS_RN" -eq 1 ] && printf '%s\n' "*.tsx,*.ts${T}*node_modules*,*.web.*${T}(localStorage|window\\.document|document\\.)${T}RN: DOM/localStorage inexistant en natif → AsyncStorage (non sensible) / expo-secure-store (jetons)"
    [ "$HAS_RN" -eq 1 ] && emit_mobile_rules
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

# ── Gate v2 (workspace + kit léger --per-repo) : lit .claude/workspace.json, `git -C` par dépôt ──
write_gate_v2(){ # $1 = dossier .claude/hooks cible
cat > "$1/subagent-test-gate.sh" << '__T2__'
#!/bin/bash
# SubagentStop (frontend/backend/database) + Stop (thread principal, v5.4, incrémental ; GATE_MAIN=0 désactive) —
# gate WORKSPACE (plusieurs dépôts git indépendants sous un dossier SANS .git) et kit léger --per-repo.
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
if [ "$AGENT" != "main" ] && [ -n "$ATP" ] && [ -f "$ATP" ]; then
  SCOPE="agent"
  WRITTEN=$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and (.name=="Write" or .name=="Edit" or .name=="MultiEdit" or .name=="NotebookEdit")) | (.input.file_path // .input.notebook_path // empty)' "$ATP" 2>/dev/null | sort -u)
fi

# Verrou non bloquant + durée bornée (jamais deux lanceurs simultanés ; dépassement = information, pas échec).
BASE=$(basename "$DIR")
LOCK="${VITEST_LOCK:-/tmp/${BASE}-gate.lock}"; GATE_TIMEOUT="${GATE_TIMEOUT:-300}"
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
[ "$ANY" -eq 0 ] && [ -z "$NOTES" ] && [ -z "$FAIL" ] && exit 0
[ -n "$LOCKED" ] && note "un autre lanceur de tests tourne (verrou $LOCK) : non lancés pour$LOCKED — à lancer par le thread principal"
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
GITIGNORE_BLOCK=$'# Claude Code\n.claude/worktrees/\n.claude/settings.local.json\n.claude/**/*.global-v5\nISSUES.log\n.claude/state/\n.claude/metrics.tsv\n'
gitignore_state(){ # $1 = racine d'un dépôt : état de session (verrous TDD, zones) et mesures hors git (idempotent)
  local G="$1/.gitignore" l
  [ -f "$G" ] || return 0
  for l in .claude/state/ .claude/metrics.tsv; do grep -qxF "$l" "$G" || printf '%s\n' "$l" >> "$G"; done
  return 0
}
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
write_pdlog_hook(){ # copie le hook GLOBAL PermissionDenied (blocages du mode auto → ISSUES.log) + auto-retrait local si le global est actif
  local G="$SRC/hooks/permission-denied-log.sh" D="$DIR/.claude/hooks/permission-denied-log.sh"
  if [ -f "$G" ]; then
    { head -1 "$G"
      cat << 'PDLOG_RETRAIT'
# Auto-retrait : si le hook GLOBAL est présent ET ENREGISTRÉ, et qu'on n'est PAS en cloud, il s'en charge (pas de double ligne).
[ "${CLAUDE_CODE_REMOTE:-}" != "true" ] && [ -f "$HOME/.claude/hooks/permission-denied-log.sh" ] && grep -q 'permission-denied-log.sh' "$HOME/.claude/settings.json" 2>/dev/null && exit 0
PDLOG_RETRAIT
      tail -n +2 "$G"; } > "$D"
    chmod +x "$D"
  else warn "~/.claude/hooks/permission-denied-log.sh introuvable — journal des blocages NON posé (relance install-claude-system.sh puis --sync)"; fi
  return 0
}
# Permissions du kit (v5.4) : ask = points de contrôle humains seulement. Même liste que l'installeur global.
# KIT_ASK_LEGACY = règles de routine posées par les kits ≤ 5.3 : retirées des settings.json EXISTANTS (entrées exactes,
# tes autres règles sont conservées). Garder KIT_ASK identique à la liste "ask" d'emit_settings.
KIT_ASK='["Bash(npm publish:*)","Bash(pnpm publish:*)","Bash(pnpm changeset publish:*)","Bash(ssh:*)","Bash(scp:*)","Bash(rsync:*)","Bash(drizzle-kit push:*)","Bash(eas submit:*)","Bash(npx eas-cli submit:*)","Bash(eas update --branch production:*)","Bash(eas update --channel production:*)","Bash(docker compose down -v:*)","Bash(docker compose down --volumes:*)","Bash(bash .claude/scripts/tdd.sh unlock:*)","Bash(.claude/scripts/tdd.sh unlock:*)","Bash(bash ~/.claude/scripts/tdd.sh unlock:*)","Bash(~/.claude/scripts/tdd.sh unlock:*)","Bash(rm .claude/state/tdd-lock:*)","Bash(rm -f .claude/state/tdd-lock:*)"]'
KIT_ASK_LEGACY='["Bash(git push:*)","Bash(git reset --hard:*)","Bash(git clean:*)","Bash(rm:*)","Bash(rmdir:*)","Bash(php artisan migrate:fresh:*)","Bash(php artisan migrate:refresh:*)","Bash(php artisan db:wipe:*)","Bash(php artisan migrate:rollback:*)","Bash(dropdb:*)","Bash(mysql:*)","Bash(docker compose down:*)","Bash(composer remove:*)","Bash(drizzle-kit migrate:*)","Bash(dbmate drop:*)","Bash(dbmate down:*)","Bash(dbmate rollback:*)"]'
sync_permissions(){ # $1 = racine : met à jour les permissions et le hook PermissionDenied d'un settings.json EXISTANT (idempotent)
  local S="$1/.claude/settings.json" t
  [ -f "$S" ] && command -v jq >/dev/null 2>&1 || return 0
  t=$(jq --argjson ask "$KIT_ASK" --argjson legacy "$KIT_ASK_LEGACY" \
        --arg c 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/permission-denied-log.sh"' \
        --arg gate 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-test-gate.sh"' \
        --arg sstart 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/session-start.sh"' \
        --arg guard 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-pretool.sh"' \
        --arg gread 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-read.sh"' \
        --arg metrics 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-metrics.sh"' '
      def hasev($e; $s): ([ (.hooks[$e] // []) | .. | .command? // empty ] | any(contains($s)));
      def addhook($e; $m; $c; $t): .hooks = (.hooks // {}) | .hooks[$e] = ((.hooks[$e] // []) + [{matcher:$m,hooks:[{type:"command",command:$c,timeout:$t}]}]);
      .permissions = (.permissions // {})
      | .permissions.ask = ((((.permissions.ask // []) - $legacy) + $ask) | unique)
      | (if ([.hooks // {} | .. | .command? // empty] | any(contains("permission-denied-log.sh"))) then .
         else .hooks = (.hooks // {}) | .hooks.PermissionDenied = ((.hooks.PermissionDenied // []) + [{matcher:".*",hooks:[{type:"command",command:$c,timeout:30}]}]) end)
      # v5.4 lot C : gate en fin de tour (Stop), lecture par section, mesure
      # Hooks de base du kit, s ils manquent (settings.json du projet antérieur au kit : sans eux, rien ne tourne en cloud)
      | (if hasev("SessionStart"; "session-start.sh") then . else addhook("SessionStart"; "startup|resume|clear|compact"; $sstart; 600) end)
      | (if hasev("PreToolUse"; "guard-pretool.sh") then . else addhook("PreToolUse"; "Write|Edit|MultiEdit"; $guard; 30) end)
      | (if hasev("SubagentStop"; "subagent-test-gate.sh") then . else addhook("SubagentStop"; ""; $gate; 600) end)
      | (if hasev("Stop"; "subagent-test-gate.sh") then . else addhook("Stop"; ""; $gate; 600) end)
      | (if hasev("PreToolUse"; "guard-read.sh") then . else addhook("PreToolUse"; "Read"; $gread; 30) end)
      | (if hasev("SubagentStop"; "subagent-metrics.sh") then . else addhook("SubagentStop"; ""; $metrics; 30) end)
      | (if hasev("SessionEnd"; "subagent-metrics.sh") then . else addhook("SessionEnd"; ""; $metrics; 30) end)' "$S" 2>/dev/null) || t=""
  if [ -n "$t" ] && [ "$(printf '%s' "$t" | jq -cS . 2>/dev/null)" != "$(jq -cS . "$S" 2>/dev/null)" ]; then
    printf '%s\n' "$t" > "$S"; ok "settings.json : ask = points de contrôle · journal des blocages · gate fin de tour · lecture par section · mesure"
  fi
  return 0
}
sync_signature(){ # $1 = racine : enregistre le hook dans un settings.json EXISTANT + section CLAUDE.md si absents (idempotent)
  local R="$1" S="$1/.claude/settings.json" C="$1/CLAUDE.md" t
  if [ -f "$S" ] && command -v jq >/dev/null 2>&1; then
    t=$(jq --arg c 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-no-claude-signature.sh"' '(if ([.hooks // {} | .. | .command? // empty] | any(contains("guard-no-claude-signature.sh"))) then . else .hooks = (.hooks // {}) | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Bash",hooks:[{type:"command",command:$c,timeout:30}]}]) end) | .attribution = {commit:"",pr:""}' "$S" 2>/dev/null) || t=""
    if [ -n "$t" ] && [ "$(printf '%s' "$t" | jq -cS . 2>/dev/null)" != "$(jq -cS . "$S" 2>/dev/null)" ]; then printf '%s\n' "$t" > "$S"; ok "settings.json : hook signature enregistré + attribution vide"; fi
  fi
  if [ -f "$C" ] && ! grep -q 'Git — signature' "$C"; then printf '\n%s\n' "$SIG_TEXT" >> "$C"; ok "CLAUDE.md : section « Git — signature » ajoutée"; fi
  sync_permissions "$R"   # v5.4 : appelé partout où sync_signature l'est (stamp, --sync, kits légers)
  [ -d "$R/.git" ] && gitignore_state "$R"
  return 0
}

# ── Hooks du dépôt (auto-effaçants en local, cloud-aware) ──────────────
# Hooks GLOBAUX recopiés dans le kit (même logique, une seule source) + auto-retrait local quand le global est actif.
copy_global_hook(){ # $1 = nom du hook dans ~/.claude/hooks
  local G="$SRC/hooks/$1" D="$DIR/.claude/hooks/$1"
  if [ ! -f "$G" ]; then warn "~/.claude/hooks/$1 introuvable — hook NON posé (relance install-claude-system.sh puis --sync)"; return 0; fi
  { head -1 "$G"
    echo "# Copie du hook global (kit init-project v5.4). Auto-retrait : si le hook GLOBAL est présent ET ENREGISTRÉ, et qu'on"
    echo "# n'est PAS en cloud, il s'en charge (pas de double contrôle) — sauf délégation explicite (CLAUDE_GATE_DELEGATE)."
    printf '%s\n' "[ -z \"\${CLAUDE_GATE_DELEGATE:-}\" ] && [ \"\${CLAUDE_CODE_REMOTE:-}\" != \"true\" ] && [ -f \"\$HOME/.claude/hooks/$1\" ] && grep -q '$1' \"\$HOME/.claude/settings.json\" 2>/dev/null && exit 0"
    tail -n +2 "$G"; } > "$D"
  chmod +x "$D"; return 0
}
copy_global_script(){ # $1 = nom du script dans ~/.claude/scripts → .claude/scripts du kit (utilisable en cloud)
  [ -f "$SRC/scripts/$1" ] || { warn "~/.claude/scripts/$1 introuvable (relance install-claude-system.sh puis --sync)"; return 0; }
  mkdir -p "$DIR/.claude/scripts"; cp "$SRC/scripts/$1" "$DIR/.claude/scripts/$1"; chmod +x "$DIR/.claude/scripts/$1"; return 0
}
write_hooks(){
copy_global_hook guard-pretool.sh        # guard-rules.tsv + tests verrouillés (tdd.sh)
copy_global_hook subagent-test-gate.sh   # gate : fin d'agent (SubagentStop) + fin de tour du thread principal (Stop)
copy_global_hook guard-read.sh           # PROJECT_CONTEXT.md lu par section
copy_global_hook subagent-metrics.sh     # durée + jetons → .claude/metrics.tsv
copy_global_script tdd.sh
copy_global_script metrics-report.sh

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

Rappel : protocole v5.4 — classer (triviale / petite-moyenne = tu écris / grande = contrat + zones en parallèle), skill de la stack avant de coder, TDD vérifié (bash .claude/scripts/tdd.sh red → done), reviewer en contexte propre. PROJECT_CONTEXT.md se lit par section. Outil manquant = le signaler, ne pas contourner."
jq -cn --arg c "$CTX" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}'
exit 0
__S__
write_nosig_hook
write_pdlog_hook
chmod +x "$DIR/.claude/hooks/"*.sh
}
write_hooks
ok "hooks (guard · gate · session-start · blocages mode auto) — auto-effaçants en local, cloud-aware"
[ "$TOPO" = "workspace" ] && { write_gate_v2 "$DIR/.claude/hooks"; ok "gate workspace (lit workspace.json · git -C par dépôt · outil manquant = signalé)"; }

# ── setup-cloud.sh (bootstrap outillage, stack-aware) ─────────────────
if [ "$TOPO" = "workspace" ]; then
  write_setup_cloud_v2 "$DIR/.claude/scripts"
  ok "setup-cloud.sh (multi-manifeste : npm/pnpm/yarn par dépôt · composer install Laravel · rien de lourd en --quick)"
else
# Blocs insérés TELS QUELS dans setup-cloud.sh (heredocs entre apostrophes : aucune expansion ici).
JS_MORE_DEPS=$(cat << 'XDEPS'
# yarn / bun (fréquents en Expo) quand il n'y a ni pnpm-lock ni package-lock
if [ ! -f pnpm-lock.yaml ] && [ ! -f package-lock.json ] && [ -f package.json ]; then
  if [ -f yarn.lock ]; then
    command -v yarn >/dev/null 2>&1 || corepack enable >/dev/null 2>&1
    if command -v yarn >/dev/null 2>&1; then
      if [ ! -d node_modules ] || [ $QUICK -eq 0 ]; then { yarn install --frozen-lockfile >/dev/null 2>&1 || yarn install --immutable >/dev/null 2>&1; } && ok "yarn install" || warn "yarn install en échec"; else ok "node_modules présent"; fi
    else warn "yarn non installable : dépendances non installées"; fi
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then
    if command -v bun >/dev/null 2>&1; then
      if [ ! -d node_modules ] || [ $QUICK -eq 0 ]; then bun install --frozen-lockfile >/dev/null 2>&1 && ok "bun install" || warn "bun install en échec"; else ok "node_modules présent"; fi
    else warn "bun absent (projet bun) : dépendances non installées"; fi
  fi
fi
XDEPS
)
RN_CLOUD=""
[ "$HAS_RN" -eq 1 ] && RN_CLOUD=$(cat << 'XRN'
# Mobile (React Native / Expo) : version de Node, appareil de test disponible (émulateur local ou EAS Simulators)
if command -v node >/dev/null 2>&1; then NV=$(node -p 'process.versions.node' 2>/dev/null); NM=${NV%%.*}
  case "$NM" in ''|*[!0-9]*) ;; *) [ $((NM % 2)) -eq 1 ] && warn "node $NV : version impaire, non supportée par Expo (SDK 58 : 22.13+, 24.3+ ou 26+)";; esac
fi
DEV=""
if command -v adb >/dev/null 2>&1 && adb devices 2>/dev/null | grep -qE '[[:space:]]device$'; then DEV="android-local"; ok "Android : émulateur ou appareil local détecté (adb)"; fi
if [ $QUICK -eq 0 ]; then
  # Vérification réelle (/setup) : marche avec `eas login` en local comme avec EXPO_TOKEN en cloud
  R=$(timeout 90 npx --yes eas-cli@latest simulator:availability --json 2>/dev/null | tr -d ' \n')
  case "$R" in
    *'"available":true'*)  DEV="$DEV eas"; ok "EAS Simulators accessibles (iOS et Android ; payant : session bornée, toujours arrêtée)" ;;
    *'"available":false'*) warn "EAS Simulators indisponibles pour ce compte Expo (offre EAS payante requise)" ;;
    *) warn "EAS Simulators : accès non vérifié (pas de connexion Expo — eas login en local, EXPO_TOKEN en cloud — ou réseau)" ;;
  esac
elif [ -n "${EXPO_TOKEN:-}" ]; then DEV="$DEV eas"; ok "EXPO_TOKEN défini : EAS Simulators utilisables (accès vérifiable avec /setup)"; fi
[ -z "$DEV" ] && warn "aucun appareil de test détecté : tests Jest uniquement — écrire « interface non vérifiée sur appareil »"
XRN
)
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
${JS_MORE_DEPS}
${RN_CLOUD}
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
  merge_mobile_rules "$DIR/.claude/guard-rules.tsv"
  per_repo_kits
  if [ "$TOPO" = "workspace" ]; then
    echo -e "  Workspace sans .git : le .claude/ racine est LOCAL (pas de commit racine)."
    [ "$PERREPO" -eq 1 ] && echo -e "  Kits légers mis à jour : committe-les dans CHAQUE dépôt (git -C <dépôt> add .claude && git -C <dépôt> commit)."
  else
    echo -e "  Pense à committer le .claude/ mis à jour."
  fi
  rn_project_files "$DIR"
  rn_hint
  echo ""; exit 0
fi

# ── guard-rules.tsv (stack) ───────────────────────────────────────────
RULES="$DIR/.claude/guard-rules.tsv"
if [ -f "$RULES" ]; then warn "guard-rules.tsv existant — conservé"; merge_mobile_rules "$RULES"; else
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

# ── Fichiers de référence (v5.4) : CLAUDE.md (règles courtes, chaque tour) · PROJECT_CONTEXT.md (référence stable,
#    lue par section, mode d'emploi pour l'assistant en § 0) · PROJECT_STATE.md (avancement, injecté au démarrage).
#    Gabarits en heredoc QUOTÉ (aucune expansion) puis jetons @@…@@ remplacés. Jamais écrasés s'ils existent.
fill_tpl(){ # $1 = fichier : remplace les jetons du gabarit
  local t; t=$(cat "$1")
  t=${t//@@NAME@@/$NAME}; t=${t//@@TD@@/$TIER_DOM}; t=${t//@@TC@@/$TIER_CODE}; t=${t//@@N@@/$NFILES}
  t=${t//@@DATE@@/$(date '+%Y-%m-%d %H:%M')}
  printf '%s\n' "$t" > "$1"
}

# ── PROJECT_CONTEXT.md ────────────────────────────────────────────────
if [ ! -f "$DIR/PROJECT_CONTEXT.md" ]; then
cat > "$DIR/PROJECT_CONTEXT.md" << '__CTX__'
# CONTEXT — @@NAME@@

tier_domaine: @@TD@@      # lean | standard | complexe | critique  (sensibilité : paiement / auth / données perso / multi-tenant)
tier_codebase: @@TC@@    # nouveau | actif | legacy  (legacy = pas de modification en masse, plan par étapes)
<!-- Proposés automatiquement (@@N@@ fichiers détectés). CORRIGE si besoin : le tier décide quels agents interviennent. -->

## 0. Mode d'emploi (pour l'assistant — à lire avant de lire ou d'écrire ce fichier)
**Rôle des trois fichiers** — une information n'a qu'une place :
- `CLAUDE.md` : règles de travail courtes, chargées à chaque tour (stack, commandes, conventions, invariants).
- `PROJECT_CONTEXT.md` (ce fichier) : la RÉFÉRENCE stable — ce qui reste vrai d'une session à l'autre.
- `PROJECT_STATE.md` : l'avancement (en cours, fait, bloquant, prochaine action). Jamais ici.

**Lire** : par section, jamais en entier. `grep -n '^## ' PROJECT_CONTEXT.md` donne la table ; lis seulement les
sections utiles (Read avec offset = ligne du titre, limit = jusqu'au titre suivant). Un hook refuse la lecture
intégrale au-delà de 300 lignes.

| Tâche | Sections à lire |
|---|---|
| Nouvelle feature (cadrage, critères Given/When/Then) | 1, 2, 3, 5 |
| Backend / API | 3, 7, 8, 11, 13 |
| Frontend / mobile | 4, 5, 8, 12, 13 |
| Base de données / migrations | 3, 7, 10, 13 |
| Paiement, e-mail, services tiers | 3, 9, 11 |
| Revue, sécurité | 3, 11 |
| Déploiement, CI | 13, 14 |

**Écrire** (tu tiens ce fichier à jour, l'humain valide) :
1. Garde les titres `## N. …` exactement (numéro et nom) : agents et hooks s'y repèrent. Détaille avec des `###`.
2. Une information = un seul endroit. Mets à jour la ligne existante au lieu d'ajouter une variante ; supprime ce
   qui est devenu faux.
3. Factuel et vérifiable : chemins de fichiers, noms exacts (tables, routes, composants, variables), valeurs. Des
   listes et des tableaux, pas de prose.
4. Inconnu ou ambigu → `TODO(question): …` dans la section, et la question dans § 15. Ne jamais supposer ni inventer.
5. Règle métier découverte en codant → § 3 avec un identifiant (`RM-07`) ; décision durable → § 10. Dis-le dans ton
   résumé de fin de tâche.
6. Taille : vise moins de 300 lignes au total. Une section qui dépasse ~60 lignes → déplace le détail dans
   `docs/<sujet>.md` et laisse ici 3 lignes de résumé + le lien.
7. Secrets : jamais de valeur (clé, mot de passe, URL avec identifiants) — seulement le NOM de la variable.

**Tier** : relis les deux lignes `tier_*` en tête. Une feature qui touche auth, paiement, données perso ou crée un
nouveau modèle de données passe en **critique** le temps de cette feature, quel que soit le tier du projet.

## 1. Produit
- Pour qui : <!-- -->
- Problème résolu : <!-- -->
- Proposition de valeur (une phrase) : <!-- -->
- Dans le périmètre : <!-- -->
- Hors périmètre (explicitement) : <!-- -->

## 2. Utilisateurs & rôles
| Rôle | Peut | Ne peut pas |
|---|---|---|
| <!-- visiteur --> | | |

## 3. Règles métier
<!-- Une règle = un identifiant, une phrase testable. Elles deviennent les critères Given/When/Then. -->
- RM-01 : <!-- ex : une commande payée ne peut plus être modifiée, seulement annulée avec remboursement -->

## 4. Terminologie
| Terme métier | Nom dans le code | Définition |
|---|---|---|
| <!-- --> | | |

## 5. Parcours clés
<!-- Parcours principaux, étape par étape (écran ou route à chaque étape) — ce sont eux que couvrent les e2e. -->
1. <!-- ex : inscription → vérification e-mail → onboarding → premier projet -->

## 6. Architecture
- Modules / dossiers et leur responsabilité : <!-- -->
- Frontières (qui appelle qui, ce qui est interdit) : <!-- -->
- Flux de données principal : <!-- -->

## 7. Modèle de données
<!-- Entités, champs clés, relations, contraintes (unicité, cascade, soft delete). Lien vers le schéma source. -->
- Schéma source : <!-- ex : packages/db/schema.ts ou database/migrations/ -->

## 8. API & contrats
- Style et préfixe : <!-- REST /api/v1 · tRPC · GraphQL -->
- Authentification : <!-- -->
- Format d'erreur, pagination, versionnement : <!-- -->
- Types / schémas partagés (le contrat) : <!-- ex : packages/contracts/ -->

## 9. Intégrations externes
| Service | Usage | Mode test / sandbox | Variables (noms seulement) |
|---|---|---|---|
| <!-- agrégateur de paiement, e-mail, stockage… --> | | | |

## 10. Décisions d'architecture
<!-- AAAA-MM-JJ — décision — pourquoi — alternative écartée. Ne pas réécrire l'histoire : une décision
     annulée est barrée et remplacée par une nouvelle ligne. -->
- <!-- -->

## 11. Sécurité & données sensibles
- Données personnelles traitées et où : <!-- -->
- Règles d'accès (qui voit quoi, isolation multi-tenant) : <!-- -->
- Secrets (noms des variables, où ils vivent) : <!-- -->
- Exigences de conformité : <!-- RGPD, PCI (via l'agrégateur), etc. -->

## 12. UI, design system & mobile
- Tokens (couleurs, typo, espacements) et où ils sont définis : <!-- -->
- Composants de base à réutiliser (ne pas en recréer) : <!-- -->
- Accessibilité, responsive, thèmes : <!-- -->
- Mobile (si applicable) : <!-- Expo SDK, navigation, stockage sécurisé, hors-ligne -->

## 13. Exécution des contrôles
<!-- Lu par les agents de code et le gate. Dis ce qui tourne OÙ, pour ne pas lancer deux fois la même chose. -->
- Tests ciblés (local, lancés par le gate) : <!-- ex : pnpm exec vitest related <fichiers> -->
- Verrou des tests : <!-- ex : VITEST_LOCK=/tmp/<projet>-vitest.lock (une seule exécution à la fois) -->
- Contrôles lourds et où ils tournent (CONTROLES_LOURDS) : <!-- ex : typecheck, lint global, suite complète, build → CI -->
- Base de test / données de seed : <!-- ex : DATABASE_URL de test, commande de seed -->
- E2E : <!-- outil, commande, environnement visé -->

## 14. Environnements & déploiement
| Env | URL | Déploiement | Qui valide |
|---|---|---|---|
| dev | | | |
| staging | | | |
| prod | | | |
- CI : <!-- fichier de workflow et ce qu'il lance réellement -->

## 15. Questions ouvertes
<!-- TODO(question) en attente d'une réponse humaine. Retire la ligne une fois tranchée et reporte la réponse
     dans la bonne section. -->
- (aucune)
__CTX__
fill_tpl "$DIR/PROJECT_CONTEXT.md"
[ "$TOPO" = "workspace" ] && ws_section "$DIR/PROJECT_CONTEXT.md"
ok "PROJECT_CONTEXT.md (tier proposé : $TIER_DOM / $TIER_CODE · mode d'emploi assistant en § 0)"
else warn "PROJECT_CONTEXT.md existant — conservé (gabarit v5.4 : voir README § Fichiers de référence)"; fi

# ── PROJECT_STATE.md ──────────────────────────────────────────────────
if [ ! -f "$DIR/PROJECT_STATE.md" ]; then
cat > "$DIR/PROJECT_STATE.md" << '__STATE__'
# STATE — @@NAME@@
Updated: @@DATE@@ | Session: init
<!-- Injecté au démarrage de chaque session — SEULS LES ~4 000 PREMIERS CARACTÈRES : le plus important en haut.
     Règles : une ligne par entrée, factuelle, avec fichier / PR / commande si utile. 🔄 Active ≤ 5 entrées.
     ✅ Done : les 10 dernières ; le reste part dans docs/STATE-ARCHIVE.md. Pas de détail technique ici : ce qui
     reste vrai durablement va dans PROJECT_CONTEXT.md (§ 3 règles métier, § 10 décisions). -->

## 🎯 Objectif courant
- <!-- le jalon en cours, en une phrase, + échéance si elle existe -->

## ⏭️ Reprise (la prochaine session commence ici)
- <!-- où on s'est arrêté · prochaine action concrète · commande à relancer -->

## 🔄 Active
- (rien encore)

## ⚠️ Known issues / bloquants
- Aucun

## 📋 Queue (par priorité)
1. (à remplir)

## 🏗️ Decisions récentes (AAAA-MM-JJ — décision — pourquoi ; les durables migrent dans PROJECT_CONTEXT § 10)
- (à remplir)

## ✅ Done (10 dernières, plus récente en haut)
- (rien encore)
__STATE__
fill_tpl "$DIR/PROJECT_STATE.md"
ok "PROJECT_STATE.md"
fi

# ── CLAUDE.md projet ──────────────────────────────────────────────────
if [ ! -f "$DIR/CLAUDE.md" ]; then
cat > "$DIR/CLAUDE.md" << '__CLAUDEMD__'
# @@NAME@@
<!-- Chargé à CHAQUE tour et dans chaque agent : reste court (~80 lignes). Le détail va dans PROJECT_CONTEXT.md,
     l'avancement dans PROJECT_STATE.md. Ici : seulement ce qui doit être vrai à chaque ligne de code écrite. -->

## Fichiers de référence
- `PROJECT_STATE.md` — où on en est. Injecté au démarrage : ne le relis pas, mets-le à jour.
- `PROJECT_CONTEXT.md` — référence du projet (métier, architecture, contrôles) + **tier**. Se lit PAR SECTION :
  `grep -n '^## ' PROJECT_CONTEXT.md`, puis Read avec offset/limit. Sa section 0 explique comment le tenir à jour.
- `.claude/guard-rules.tsv` — invariants vérifiés mécaniquement avant chaque écriture.

## Protocole
Le PROTOCOLE ORCHESTRATION V5 (v5.4) s'applique à toute demande (CLAUDE.md global ; en cloud, rappelé au démarrage) :
classer par taille (triviale → direct · petite/moyenne → le thread principal écrit · grande → contrat + zones en
parallèle) · le tier décide des agents · skill de la stack lu avant de coder · TDD vérifié
(`bash .claude/scripts/tdd.sh red` → `done`) · reviewer indépendant · gates automatiques en fin d'agent et de tour.

## Stack
- Frontend : <!-- framework + version, UI kit, gestion d'état -->
- Backend : <!-- framework + version -->
- Base de données : <!-- moteur + ORM / outil de migrations -->
- Mobile : <!-- Expo SDK / React Native — supprimer si sans objet -->
- Tests : <!-- runner unitaire · e2e -->
- Paquets : <!-- pnpm / npm / yarn / composer -->

## Commandes
- Dev : `…` · Tests ciblés : `…` · Typecheck : `…` · Lint : `…` · Build : `…`
<!-- Ce qui tourne en local vs en CI, verrou des tests : PROJECT_CONTEXT § 13 « Exécution des contrôles ». -->

## Conventions (celles sur lesquelles un nouveau dev se tromperait — 6 max)
- Arborescence : <!-- où vont features, composants, services, tests -->
- Nommage : <!-- fichiers, composants, routes, tables -->
- <!-- ex : une feature = un dossier src/features/<nom>/ (ui, domain, api, tests) -->

## INVARIANTS (jamais violés — mécanisés dans .claude/guard-rules.tsv quand c'est possible)
1. <!-- ex : tout appel réseau passe par le client API typé, jamais fetch direct -->
2. <!-- ex : montants en entiers (centimes / plus petite unité), jamais en float -->
3. <!-- ex : aucun secret côté client ; seulement des NOMS de variables dans le code et la doc -->
__CLAUDEMD__
fill_tpl "$DIR/CLAUDE.md"
{ printf '\n%s\n' "$SIG_TEXT"
  cat << '__CLAUDEMD2__'

## Tenue des fichiers de référence
- Après chaque changement significatif : mets à jour PROJECT_STATE.md (règles en tête du fichier).
- Règle métier, décision durable ou piège découvert en codant : ajoute-le à la bonne section de PROJECT_CONTEXT.md
  (règles en section 0) et signale-le dans ton résumé.
__CLAUDEMD2__
} >> "$DIR/CLAUDE.md"
[ "$TOPO" = "workspace" ] && ws_section "$DIR/CLAUDE.md"
ok "CLAUDE.md projet"
fi

# ── settings.json projet ──────────────────────────────────────────────
emit_settings(){ cat << 'EOF'
{
  "$schema": "https://json.schemastore.org/claude-code-settings.json",
  "attribution": {"commit":"","pr":""},
  "permissions": {
    "ask": ["Bash(npm publish:*)","Bash(pnpm publish:*)","Bash(pnpm changeset publish:*)","Bash(ssh:*)","Bash(scp:*)","Bash(rsync:*)","Bash(drizzle-kit push:*)","Bash(eas submit:*)","Bash(npx eas-cli submit:*)","Bash(eas update --branch production:*)","Bash(eas update --channel production:*)","Bash(docker compose down -v:*)","Bash(docker compose down --volumes:*)","Bash(bash .claude/scripts/tdd.sh unlock:*)","Bash(.claude/scripts/tdd.sh unlock:*)","Bash(bash ~/.claude/scripts/tdd.sh unlock:*)","Bash(~/.claude/scripts/tdd.sh unlock:*)","Bash(rm .claude/state/tdd-lock:*)","Bash(rm -f .claude/state/tdd-lock:*)"],
    "deny": ["Read(./.env)","Read(./**/.env)","Read(./**/.env.local)","Read(./**/.env.production)"]
  },
  "hooks": {
    "SessionStart": [{"matcher":"startup|resume|clear|compact","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/session-start.sh\"","timeout":600}]}],
    "PreToolUse": [{"matcher":"Write|Edit|MultiEdit","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-pretool.sh\"","timeout":30}]},{"matcher":"Bash","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-no-claude-signature.sh\"","timeout":30}]},{"matcher":"Read","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-read.sh\"","timeout":30}]}],
    "SubagentStop": [{"matcher":"","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-test-gate.sh\"","timeout":600},{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-metrics.sh\"","timeout":30}]}],
    "Stop": [{"matcher":"","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-test-gate.sh\"","timeout":600}]}],
    "SessionEnd": [{"matcher":"","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/subagent-metrics.sh\"","timeout":30}]}],
    "PermissionDenied": [{"matcher":".*","hooks":[{"type":"command","command":"bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/permission-denied-log.sh\"","timeout":30}]}]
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
gitignore_state "$DIR"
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

rn_project_files "$DIR"
rn_hint
# INIT_EOF_MARKER
