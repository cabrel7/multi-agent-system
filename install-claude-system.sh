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

# Contenu livré en fichiers (agents/, hooks/, scripts/, skills/, commands/, claude-md/) : l'installeur doit être lancé
# depuis le dépôt complet. Hors dépôt → refus AVANT toute modification de ~/.claude (plus de demi-installation).
_MISS=""
for _d in agents hooks scripts skills commands claude-md; do [ -d "$SCRIPT_DIR/$_d" ] || _MISS="$_MISS $_d/"; done
[ -f "$SCRIPT_DIR/init-project.sh" ] || _MISS="$_MISS init-project.sh"
if [ -n "$_MISS" ]; then
  echo -e "${RED}✗${NC} Dépôt incomplet : manque${_MISS} à côté de install-claude-system.sh — aucune modification n'a été faite."
  echo "  Lance l'installeur depuis un clone complet :  git clone https://github.com/cabrel7/multi-agent-system && cd multi-agent-system && bash install-claude-system.sh"
  exit 1
fi
install_file(){ cp "$SCRIPT_DIR/$1" "$2"; }   # copie un fichier du dépôt vers ~/.claude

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

install_file "hooks/guard-pretool.sh" "$HK/guard-pretool.sh"
chmod +x "$HK/guard-pretool.sh"
ok "guard-pretool.sh (blocage PreToolUse)"

install_file "hooks/subagent-test-gate.sh" "$HK/subagent-test-gate.sh"
chmod +x "$HK/subagent-test-gate.sh"
ok "subagent-test-gate.sh (SubagentStop frontend/backend/database + Stop thread principal incrémental · par paquet · sauté=échec · verrous TDD · zones · formatage groupé · migrations)"

install_file "hooks/session-start.sh" "$HK/session-start.sh"
chmod +x "$HK/session-start.sh"
ok "session-start.sh (injection PROJECT_STATE.md + tier)"

install_file "hooks/permission-denied-log.sh" "$HK/permission-denied-log.sh"
chmod +x "$HK/permission-denied-log.sh"
ok "permission-denied-log.sh (blocages du mode auto → ISSUES.log)"

install_file "hooks/guard-no-claude-signature.sh" "$HK/guard-no-claude-signature.sh"
chmod +x "$HK/guard-no-claude-signature.sh"
ok "guard-no-claude-signature.sh (bloque git commit/tag/merge et gh pr|issue avec signature Claude)"

# v5.4 (lot C) : lecture par section, mesure, TDD verrouillé
install_file "hooks/guard-read.sh" "$HK/guard-read.sh"
chmod +x "$HK/guard-read.sh"
ok "guard-read.sh (PROJECT_CONTEXT.md lu par section au-delà de 300 lignes)"
install_file "hooks/subagent-metrics.sh" "$HK/subagent-metrics.sh"
chmod +x "$HK/subagent-metrics.sh"
ok "subagent-metrics.sh (durée + jetons par agent et par session → .claude/metrics.tsv)"
mkdir -p "$CLAUDE_DIR/scripts"
install_file "scripts/tdd.sh" "$CLAUDE_DIR/scripts/tdd.sh"
install_file "scripts/metrics-report.sh" "$CLAUDE_DIR/scripts/metrics-report.sh"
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

install_file "hooks/guard-bash.sh" "$HK/guard-bash.sh"
# format-file.sh (PostToolUse, ≤ 5.3) : remplacé en 5.4 par le formatage groupé du gate → supprimé.
rm -f "$HK/format-file.sh"
chmod +x "$HK/guard-bash.sh"

install_file "agents/architect.md" "$AG/architect.md"
ok "architect (opus · effort high · read-only)"

install_file "agents/database.md" "$AG/database.md"
ok "database (migrations réversibles · RLS · preuve d'exécution)"

install_file "agents/frontend.md" "$AG/frontend.md"
ok "frontend (sonnet · worktree · design via skill ui-ux)"

install_file "agents/backend.md" "$AG/backend.md"
ok "backend (sonnet · worktree)"

install_file "agents/tester.md" "$AG/tester.md"
ok "tester (sonnet · test-first · RED verrouillé · tier critique)"

install_file "agents/reviewer.md" "$AG/reviewer.md"
ok "reviewer (sonnet · contexte propre · constats seulement · couverture des critères)"

install_file "agents/devops.md" "$AG/devops.md"
ok "devops (sonnet)"

install_file "agents/e2e-tester.md" "$AG/e2e-tester.md"
ok "e2e-tester (playwright · worktree)"

install_file "agents/regression-checker.md" "$AG/regression-checker.md"
ok "regression-checker (read-only + tests ciblés)"

install_file "agents/ux-reviewer.md" "$AG/ux-reviewer.md"
ok "ux-reviewer (grille ui-ux + anti-patterns IA)"

# ══════════════════════════════════════════════════════════════════════
# 4. SKILLS
# ══════════════════════════════════════════════════════════════════════
step "Skills génériques"
mkdir -p "$SK"/{ui-ux,playwright,ffmpeg,performance,react-ts,vue3,nextjs,react-native,laravel,fastapi,nitro,hono,drizzle,monorepo,mcp-server,temporal,nginx,testing,security}

# ---- ui-ux (nouveau — le plus important) -----------------------------
install_file "skills/ui-ux/SKILL.md" "$SK/ui-ux/SKILL.md"
ok "skill ui-ux (10 principes · états · WCAG · anti-patterns IA)"

# ---- playwright (nouveau) --------------------------------------------
install_file "skills/playwright/SKILL.md" "$SK/playwright/SKILL.md"
ok "skill playwright"

# ---- ffmpeg (nouveau) ------------------------------------------------
install_file "skills/ffmpeg/SKILL.md" "$SK/ffmpeg/SKILL.md"
ok "skill ffmpeg (video-debug + web)"

# ---- performance (nouveau) -------------------------------------------
install_file "skills/performance/SKILL.md" "$SK/performance/SKILL.md"
ok "skill performance (Core Web Vitals · N+1 · cache)"

# ---- react-ts (canonical + pointeur design) --------------------------
install_file "skills/react-ts/SKILL.md" "$SK/react-ts/SKILL.md"
ok "skill react-ts (+ renvoi design ui-ux)"

# ---- vue3 (canonical + SECTION DESIGN demandée) ----------------------
install_file "skills/vue3/SKILL.md" "$SK/vue3/SKILL.md"
ok "skill vue3 (+ section DESIGN : états, transitions, modal a11y)"

# ---- laravel (canonical) ---------------------------------------------
install_file "skills/laravel/SKILL.md" "$SK/laravel/SKILL.md"
ok "skill laravel"

# ---- nextjs (nouveau) ------------------------------------------------
install_file "skills/nextjs/SKILL.md" "$SK/nextjs/SKILL.md"
ok "skill nextjs"

# ---- react-native (nouveau) ------------------------------------------
# react-native : skill mobile v5.4 versionné en fichier (skills/react-native/SKILL.md du dépôt),
# copié avec mobile-security, mobile-offline-sync et mobile-testing par la copie des skills multi-fichiers.

# ---- fastapi (nouveau) -----------------------------------------------
install_file "skills/fastapi/SKILL.md" "$SK/fastapi/SKILL.md"
ok "skill fastapi"

# ---- nitro (nouveau — backend Nuxt full-stack) -----------------------
install_file "skills/nitro/SKILL.md" "$SK/nitro/SKILL.md"
ok "skill nitro"

# ---- hono (nouveau) --------------------------------------------------
install_file "skills/hono/SKILL.md" "$SK/hono/SKILL.md"
ok "skill hono"

# ---- drizzle (nouveau) -----------------------------------------------
install_file "skills/drizzle/SKILL.md" "$SK/drizzle/SKILL.md"
ok "skill drizzle"

# ---- monorepo (nouveau) ----------------------------------------------
install_file "skills/monorepo/SKILL.md" "$SK/monorepo/SKILL.md"
ok "skill monorepo"

# ---- mcp-server (nouveau) --------------------------------------------
install_file "skills/mcp-server/SKILL.md" "$SK/mcp-server/SKILL.md"
ok "skill mcp-server"

# ---- temporal (nouveau) ----------------------------------------------
install_file "skills/temporal/SKILL.md" "$SK/temporal/SKILL.md"
ok "skill temporal"

# ---- nginx (canonical, condensé) -------------------------------------
install_file "skills/nginx/SKILL.md" "$SK/nginx/SKILL.md"
ok "skill nginx"

# ---- testing (canonical + SECTION E2E ajoutée) -----------------------
install_file "skills/testing/SKILL.md" "$SK/testing/SKILL.md"
ok "skill testing (+ E2E Playwright + preuve)"

# ---- security (canonical) --------------------------------------------
install_file "skills/security/SKILL.md" "$SK/security/SKILL.md"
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
  cat "$SCRIPT_DIR/claude-md/signature.md" >> "$GCLAUDE"
  ok "section « Git — signature » ajoutée au CLAUDE.md global"
fi
# Protocole : bloc délimité (<!-- PROTOCOLE:DEBUT … FIN -->), MIS À JOUR à chaque installation (upsert).
# Installation ≤ 5.3 (section « ## PROTOCOLE ORCHESTRATION V5 » sans marqueurs) : la section est remplacée jusqu'au
# titre « ## » suivant, après sauvegarde du CLAUDE.md. Tout ce qui est hors du bloc est conservé tel quel.
PROTO_TMP=$(mktemp)
cp "$SCRIPT_DIR/claude-md/protocol.md" "$PROTO_TMP"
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
  cat "$SCRIPT_DIR/claude-md/mode-auto.md" >> "$GCLAUDE"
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
install_file "skills/admin-surface-securisee/SKILL.md" "$SK/admin-surface-securisee/SKILL.md"

install_file "commands/feature.md" "$CLAUDE_DIR/commands/feature.md"
ok "/feature (global)"

# /retrospective global
install_file "commands/retrospective.md" "$CLAUDE_DIR/commands/retrospective.md"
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
install_file "commands/init-project.md" "$CLAUDE_DIR/commands/init-project.md"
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
