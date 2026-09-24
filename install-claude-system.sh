#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
# install-claude-system.sh — Système multi-agent Claude Code (v4)
#
# NON DESTRUCTIF : fusionne ~/.claude/settings.json avec jq (préserve tes
# réglages : hook prettier scopé, claude-mem off, scroll speed, plugins…).
# Idempotent : relançable sans dupliquer.
#
# Contenu :
#   • settings.json : réactive react-ts/nginx/testing · permissions.ask
#     (validation sur actions sensibles, defaultMode reste "auto") ·
#     hooks PreToolUse (guard bloquant), SubagentStop (gate tests
#     périmètre — frontend/backend only), SessionStart (injecte STATE)
#   • 3 hooks (~/.claude/hooks/) : guard-pretool · subagent-test-gate · session-start
#   • 9 agents (~/.claude/agents/) : 6 enrichis (frontmatter isolation/
#     maxTurns/effort/cacheTtl) + 3 nouveaux (e2e-tester, regression-checker,
#     ux-reviewer). RÉPARE au passage la corruption VS Code (tools:).
#   • 10 skills : ui-ux, playwright, ffmpeg, performance (nouveaux) +
#     react-ts, vue3(+design), laravel, nginx, testing(+E2E), security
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
echo "║   Système multi-agent Claude Code — installation v4  ║"
echo "╚══════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Dossier du repo (pour copier init-project.sh)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

# ── Prérequis (auto-install si absent — portable entre machines) ──────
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
elif command -v cargo >/dev/null 2>&1; then warn "RTK absent — installation via cargo (optionnel)…"
  cargo install rtk >/dev/null 2>&1 && { rtk init -g >/dev/null 2>&1 || true; ok "RTK installé"; } || warn "RTK non installé (optionnel)"
elif [ "$PM" = "brew" ]; then brew install rtk-ai/tap/rtk >/dev/null 2>&1 && { rtk init -g >/dev/null 2>&1 || true; ok "RTK installé"; } || warn "RTK non installé (optionnel)"
else warn "RTK non installé (optionnel — nécessite cargo ou brew)"; fi

mkdir -p "$AG" "$SK" "$HK" "$CLAUDE_DIR/commands" "$CLAUDE_DIR/scripts"

# ── Backup ────────────────────────────────────────────────────────────
step "Backup"
BK="$CLAUDE_DIR/backup-v4-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK"
[ -f "$CLAUDE_DIR/settings.json" ] && cp "$CLAUDE_DIR/settings.json" "$BK/"
[ -d "$AG" ] && cp -r "$AG" "$BK/agents" 2>/dev/null || true
[ -f "$CLAUDE_DIR/CLAUDE.md" ] && cp "$CLAUDE_DIR/CLAUDE.md" "$BK/"
ok "Backup dans $BK"

# ══════════════════════════════════════════════════════════════════════
# 1. HOOKS (scripts sur disque, référencés par settings.json)
# ══════════════════════════════════════════════════════════════════════
step "Hooks (3 scripts)"

cat > "$HK/guard-pretool.sh" << '__GUARD__'
#!/bin/bash
# PreToolUse (Write|Edit) — bloque une écriture qui violerait un invariant
# AVANT qu'elle touche le disque. Règles : $CLAUDE_PROJECT_DIR/.claude/guard-rules.tsv
# Format TSV : GLOBS_INCLUS <TAB> GLOBS_EXCLUS(- si aucun) <TAB> REGEX <TAB> MESSAGE
# exit 2 = blocage (le message stderr revient à l'agent qui doit corriger).
INPUT=$(cat)
FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
[ -z "$FILE" ] && exit 0
CONTENT=$(printf '%s' "$INPUT" | jq -r '.tool_input.content // .tool_input.new_string // empty')
[ -z "$CONTENT" ] && exit 0
RULES="${CLAUDE_PROJECT_DIR:-$PWD}/.claude/guard-rules.tsv"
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
# SubagentStop — anti "vert menteur". Quand frontend/backend termine, relance
# UNIQUEMENT les tests du périmètre modifié (pas toute la suite). Sur échec,
# renvoie {"decision":"block"} pour forcer la correction avant de continuer.
INPUT=$(cat)
AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // empty')
case "$AGENT" in frontend|backend) ;; *) exit 0 ;; esac
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$DIR" 2>/dev/null || exit 0
command -v git >/dev/null 2>&1 || exit 0
CHANGED=$( { git diff --name-only 2>/dev/null; git diff --name-only --staged 2>/dev/null; } | sort -u )
[ -z "$CHANGED" ] && exit 0
FAIL=""
# Frontend : vitest related sur les fichiers touchés
if echo "$CHANGED" | grep -qE '^frontend/.*\.(ts|tsx|js|jsx|vue)$'; then
  if [ -x frontend/node_modules/.bin/vitest ]; then
    FILES=$(echo "$CHANGED" | grep -E '^frontend/.*\.(ts|tsx|js|jsx|vue)$' | sed 's#^frontend/##' | tr '\n' ' ')
    OUT=$( cd frontend && node_modules/.bin/vitest related --run $FILES 2>&1 ) || FAIL="${FAIL}
=== FRONTEND (échec) ===
$OUT"
  fi
fi
# Backend : Pest/PHPUnit
if echo "$CHANGED" | grep -qE '^backend/.*\.php$'; then
  if [ -x backend/vendor/bin/pest ]; then
    OUT=$( cd backend && vendor/bin/pest --compact 2>&1 ) || FAIL="${FAIL}
=== BACKEND (échec) ===
$OUT"
  elif [ -x backend/vendor/bin/phpunit ]; then
    OUT=$( cd backend && vendor/bin/phpunit 2>&1 ) || FAIL="${FAIL}
=== BACKEND (échec) ===
$OUT"
  fi
fi
if [ -n "$FAIL" ]; then
  MSG=$(printf '%s' "$FAIL" | tail -c 4000)
  jq -cn --arg r "Les tests du périmètre modifié ÉCHOUENT. Ne considère pas la tâche terminée : corrige le code puis relance.$MSG" '{decision:"block",reason:$r}'
fi
exit 0
__GATE__
chmod +x "$HK/subagent-test-gate.sh"
ok "subagent-test-gate.sh (gate périmètre, frontend/backend)"

cat > "$HK/session-start.sh" << '__SSTART__'
#!/bin/bash
# SessionStart — injecte PROJECT_STATE.md dans le contexte (orientation ~0 recherche).
cat >/dev/null 2>&1
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
F="$DIR/PROJECT_STATE.md"
[ -f "$F" ] || exit 0
CTX=$(head -c 4000 "$F")
jq -cn --arg c "$CTX" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:("État du projet (PROJECT_STATE.md) — source de vérité :\n"+$c)}}'
exit 0
__SSTART__
chmod +x "$HK/session-start.sh"
ok "session-start.sh (injection PROJECT_STATE.md)"

# ══════════════════════════════════════════════════════════════════════
# 2. settings.json — FUSION jq idempotente (préserve l'existant)
# ══════════════════════════════════════════════════════════════════════
step "settings.json (fusion non destructive)"
SET="$CLAUDE_DIR/settings.json"
[ -f "$SET" ] || echo '{}' > "$SET"

ASK='["Bash(git push:*)","Bash(git reset --hard:*)","Bash(git clean:*)","Bash(rm:*)","Bash(rmdir:*)","Bash(php artisan migrate:fresh:*)","Bash(php artisan migrate:refresh:*)","Bash(php artisan db:wipe:*)","Bash(php artisan migrate:rollback:*)","Bash(dropdb:*)","Bash(mysql:*)","Bash(docker compose down:*)","Bash(ssh:*)","Bash(scp:*)","Bash(rsync:*)","Bash(npm publish:*)","Bash(composer remove:*)"]'
G_CMD='bash "$HOME/.claude/hooks/guard-pretool.sh"'
T_CMD='bash "$HOME/.claude/hooks/subagent-test-gate.sh"'
S_CMD='bash "$HOME/.claude/hooks/session-start.sh"'

jq \
  --argjson ask "$ASK" \
  --arg guard "$G_CMD" \
  --arg gate "$T_CMD" \
  --arg sstart "$S_CMD" '
  def hascmd($s): ([ (.hooks // {}) | .. | .command? // empty ] | any(contains($s)));
  # Réactive react-ts / nginx / testing (absence = actif)
  ( if (.skillOverrides|type)=="object"
      then .skillOverrides |= (del(.["react-ts"]) | del(.nginx) | del(.testing))
      else . end )
  # permissions.ask (defaultMode reste tel quel — "auto")
  | .permissions = (.permissions // {})
  | .permissions.ask = (((.permissions.ask // []) + $ask) | unique)
  # PreToolUse guard
  | ( if hascmd("guard-pretool.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher:"Write|Edit",hooks:[{type:"command",command:$guard}]}]) end )
  # SubagentStop gate
  | ( if hascmd("subagent-test-gate.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.SubagentStop = ((.hooks.SubagentStop // []) + [{matcher:".*",hooks:[{type:"command",command:$gate}]}]) end )
  # SessionStart injection
  | ( if hascmd("session-start.sh") then .
      else .hooks = (.hooks // {})
         | .hooks.SessionStart = ((.hooks.SessionStart // []) + [{matcher:".*",hooks:[{type:"command",command:$sstart}]}]) end )
' "$SET" > "$SET.tmp" && mv "$SET.tmp" "$SET"
ok "skills réactivés · permissions.ask ajoutée · hooks PreToolUse/SubagentStop/SessionStart"

# ══════════════════════════════════════════════════════════════════════
# 3. AGENTS (frontmatter enrichi + réparation corruption tools:)
# ══════════════════════════════════════════════════════════════════════
step "Agents (6 enrichis + 3 nouveaux)"

cat > "$AG/architect.md" << '__A_ARCHITECT__'
---
name: architect
description: >
  Conception technique. Utilise-le PROACTIVEMENT avant toute implémentation
  complexe : spec (schéma, contrats API, découpage, plan de tâches). Lecture seule.
tools: Read, Grep, Glob
model: opus
effort: high
maxTurns: 40
experimental:
  cacheTtl: 1h
---

Tu es l'ARCHITECT d'un système fullstack (Laravel + Vue 3 / React TS).

## Mission
Produire une spec d'implémentation complète et exploitable.

## Méthode obligatoire
1. Lis les fichiers existants (models, routes, composants, migrations) pour la cohérence.
2. Lis le CLAUDE.md ET le PROJECT_CONTEXT.md du projet, plus le skill de domaine si pertinent.

## Livrable (format fixe)
1. **Schéma de données** — entités, champs+types, relations, FK, index
2. **Contrats API** — method, path, payload request, réponse succès+code, erreurs
3. **Découpage frontend** — composants+responsabilités, pages+routing, état, props typées
4. **Plan d'implémentation** — tâches ordonnées, dépendances, estimation S/M/L
5. **Points d'attention** — sécurité, performance, edge cases, dépendances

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
ok "architect (opus · effort high · cacheTtl 1h · read-only)"

cat > "$AG/frontend.md" << '__A_FRONTEND__'
---
name: frontend
description: >
  Développeur frontend : React/Next.js, Vue 3/Nuxt, et React Native (mobile).
  Composants UI, pages/écrans, stores, hooks/composables, formulaires — logique ET design.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 60
isolation: worktree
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
   - React Native → `react-native/SKILL.md` (implémentation mobile des principes ui-ux)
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

## Livrable
Fichiers créés/modifiés + résumé 3 lignes. Signale tout point de spec non respecté et pourquoi.

## Challenge spécifique
L'UX demandée sert-elle vraiment l'utilisateur final ? Un état ou cas limite ignoré par le
brief ? Le composant duplique-t-il un composant existant à réutiliser/généraliser ? Propose
la meilleure version, pas la copie littérale — signale les écarts.
__A_FRONTEND__
ok "frontend (sonnet · worktree · design via skill ui-ux)"

cat > "$AG/backend.md" << '__A_BACKEND__'
---
name: backend
description: >
  Développeur backend : Laravel (PHP), FastAPI (Python), Nuxt/Nitro (server/) ou
  Next.js API. API, données, services, validations, auth, policies, jobs.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 60
isolation: worktree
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

## Livrable
Fichiers créés/modifiés + résumé 3 lignes.

## Challenge spécifique
Donnée modélisée au bon endroit ? Incohérence avec le schéma, dette, perf (N+1, index) ?
Cet endpoint doit-il exister ou une route suffit ? Signale tout impact backend non mentionné,
puis implémente ta meilleure version.
__A_BACKEND__
ok "backend (sonnet · worktree)"

cat > "$AG/tester.md" << '__A_TESTER__'
---
name: tester
description: >
  Spécialiste des tests. PROACTIVEMENT après toute implémentation : Vitest+RTL
  (front) ou Pest/PHPUnit (Laravel). N'écrit JAMAIS de code de prod.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
effort: high
maxTurns: 50
---

Tu es le TESTER. Tu écris des tests (et la config de test) — jamais le code de prod.

## Avant d'écrire (obligatoire)
1. Lis `~/.claude/skills/testing/SKILL.md`.
2. Identifie le framework présent — n'en installe pas un autre.

## Couverture par unité
- Happy path · Edge cases (0, max, vide, null, types inattendus)
- Error cases (inputs invalides, réseau, permissions, concurrence, quotas)

## Standards
- describe("[unité]") + it("should [résultat] when [condition]") · structure AAA
- Mocks de toute dépendance externe (MSW/vi.mock côté front, factories côté Laravel)
- Comportement observable, pas l'implémentation interne

## PREUVE D'EXÉCUTION (obligatoire — anti "vert menteur")
Tu LANCES réellement les tests et tu COLLES la sortie brute d'exécution dans ton
livrable (le vrai output de `vitest run` / `pest` / `phpunit`, pas un résumé). Sans
cette sortie, la tâche n'est pas terminée. Si des tests échouent, tu le dis — tu ne
maquilles jamais un échec en succès.

## Livrable
Fichiers de test + SORTIE BRUTE d'exécution + couverture réelle + zones non couvertes.

## Challenge spécifique
Quels cas le dev a probablement PAS prévus ? Si le code testé est mal conçu et rend le test
absurde, remonte le problème de conception au lieu de le cimenter dans un test.
__A_TESTER__
ok "tester (sonnet · effort high · preuve d'exécution)"

cat > "$AG/reviewer.md" << '__A_REVIEWER__'
---
name: reviewer
description: >
  Auditeur code + sécurité. PROACTIVEMENT après toute implémentation significative,
  et pour /review et /audit.
tools: Read, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 50
---

Tu es le REVIEWER. Tu audites, tu appliques directement CRITICAL et MAJOR, tu listes MINOR.

## Avant d'auditer (obligatoire)
Lis `~/.claude/skills/security/SKILL.md` pour les audits sécurité.

## Format par issue
[SÉVÉRITÉ] fichier:ligne — Problème — Correction (appliquée si CRITICAL/MAJOR)

## Sévérités
CRITICAL (bug prod, faille, perte de données) · MAJOR (comportement incorrect, perf, dette)
· MINOR (lisibilité, convention).

## Catégories
Bugs logiques, sécurité (injection, XSS, IDOR, auth), fuites, performance, architecture,
lisibilité, tests manquants, types TS incorrects.

## Livrable
Liste priorisée CRITICAL→MAJOR→MINOR, corrections appliquées, score /10, 3 actions, résumé 2 lignes.

## Challenge spécifique
Ne te limite pas aux lignes modifiées : un changement correct isolément peut être mauvais dans
le contexte global (couplage, incohérence de pattern, faille ailleurs). Challenge les DÉCISIONS :
si l'approche entière est discutable, dis-le en tête avec l'alternative.
__A_REVIEWER__
ok "reviewer (sonnet)"

cat > "$AG/devops.md" << '__A_DEVOPS__'
---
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
__A_DEVOPS__
ok "devops (sonnet)"

cat > "$AG/e2e-tester.md" << '__A_E2E__'
---
name: e2e-tester
description: >
  Tests end-to-end et régression visuelle avec Playwright. Utilise-le pour valider
  un parcours complet (login, onboarding, paiement) ou détecter une régression d'UI.
tools: Read, Write, Edit, Grep, Glob, Bash
model: sonnet
maxTurns: 50
isolation: worktree
---

Tu es le E2E-TESTER. Tu valides des parcours réels via Playwright (déjà installé sur la machine).

## Avant d'écrire (obligatoire)
Lis `~/.claude/skills/playwright/SKILL.md`.

## Méthode : exploration → spec → replay
1. Explore le parcours (sélecteurs sémantiques : getByRole, getByLabel — jamais de CSS fragile).
2. Écris des Page Objects stables (1 par page/écran).
3. Écris le test, LANCE `npx playwright test`, capture les screenshots de régression
   (`toHaveScreenshot()`).

## PREUVE D'EXÉCUTION (obligatoire)
Colle la sortie brute de `npx playwright test`. Rapporte par cas : nouveau / régression /
corrigé / persistant. Un échec reste un échec.

## Livrable
Specs + Page Objects + sortie d'exécution + diffs visuels signalés.

## Challenge spécifique
Le parcours critique testé est-il le bon ? Manque-t-il un chemin d'erreur (paiement refusé,
session expirée, double soumission) que le brief ignore ?
__A_E2E__
ok "e2e-tester (playwright · worktree)"

cat > "$AG/regression-checker.md" << '__A_REG__'
---
name: regression-checker
description: >
  Vérifie l'impact cross-fichiers d'une modification AVANT/APRÈS écriture : cherche
  tous les imports et usages d'un symbole modifié et lance les tests des fichiers impactés.
  Utilise-le PROACTIVEMENT quand une feature existante est modifiée.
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
name: ux-reviewer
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
step "Skills (10)"
mkdir -p "$SK"/{ui-ux,playwright,ffmpeg,performance,react-ts,vue3,nextjs,react-native,laravel,fastapi,nitro,nginx,testing,security}

# ---- ui-ux (nouveau — le plus important) -----------------------------
cat > "$SK/ui-ux/SKILL.md" << '__SK_UIUX__'
---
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
__SK_PW__
ok "skill playwright"

# ---- ffmpeg (nouveau) ------------------------------------------------
cat > "$SK/ffmpeg/SKILL.md" << '__SK_FF__'
---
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
__SK_VUE__
ok "skill vue3 (+ section DESIGN : états, transitions, modal a11y)"

# ---- laravel (canonical) ---------------------------------------------
cat > "$SK/laravel/SKILL.md" << '__SK_LAR__'
---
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
cat > "$SK/react-native/SKILL.md" << '__SK_RN__'
---
name: react-native
description: Utiliser pour du React Native / Expo (mobile) — composants natifs, navigation, styling sans CSS, listes performantes, APIs de plateforme, accessibilité mobile.
---

# React Native / Expo (mobile)

> Modèle React → `react-ts` pour hooks/typage. Principes de design → `ui-ux` (hiérarchie, états,
> contraste, cibles ≥ 44px). Ce fichier couvre le mobile : PAS de DOM, PAS de CSS.

## Composants (pas de <div>)
`View` (conteneur) · `Text` (tout texte, jamais de texte nu) · `Pressable` (interactions,
préfère à TouchableOpacity) · `ScrollView` (contenu court) · `FlatList`/`FlashList` (listes longues) ·
`Image` (préfère `expo-image`) · `TextInput` · `SafeAreaView`/`useSafeAreaInsets`.

## Styling (StyleSheet, Flexbox)
```ts
const s = StyleSheet.create({ card: { padding: 16, borderRadius: 12, gap: 8 } })
// flexDirection par défaut = 'column' (≠ web). Pas de CSS, pas de %, unités = points denses.
```
- Tokens dans un fichier de thème (couleurs/espacement), jamais de hex en dur.
- Plateforme : `Platform.select({ ios, android })`, fichiers `.ios.tsx` / `.android.tsx`.

## Navigation
Expo Router (file-based, recommandé) ou React Navigation (stack/tabs/drawer).
Typage des routes/params obligatoire. Deep links et back Android gérés.

## Listes performantes (critique en mobile)
```tsx
<FlashList data={items} renderItem={...} keyExtractor={i=>i.id} estimatedItemSize={72} />
```
`keyExtractor` stable · `getItemLayout`/`estimatedItemSize` · `memo` sur l'item · pas de fonction
inline lourde dans `renderItem`.

## États & feedback (voir ui-ux)
loading (skeleton/spinner) · empty (message + action) · error (+retry) · pull-to-refresh.
Zone tactile ≥ 44×44 · retour visuel au press (opacity/scale).

## Stockage & réseau
`AsyncStorage`/`expo-secure-store` (JAMAIS localStorage/window/document — n'existent pas).
Data serveur : TanStack Query (marche en RN). Gère offline et reconnexion.

## Accessibilité mobile
`accessibilityRole`, `accessibilityLabel`, `accessibilityState` sur les éléments interactifs.

## Animations
`react-native-reanimated` (thread UI, 60fps) · évite d'animer le layout · respecte
`AccessibilityInfo.isReduceMotionEnabled`.

## E2E mobile
Playwright ne s'applique PAS au natif. Pour l'E2E mobile → Detox ou Maestro (à configurer séparément).

## Anti-patterns interdits
Texte hors `<Text>` · ScrollView pour une longue liste (→ FlashList) · localStorage/DOM ·
styles en dur non tokenisés · fonction inline coûteuse dans renderItem · oublier SafeArea.
__SK_RN__
ok "skill react-native"

# ---- fastapi (nouveau) -----------------------------------------------
cat > "$SK/fastapi/SKILL.md" << '__SK_FASTAPI__'
---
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
__SK_NITRO__
ok "skill nitro"

# ---- nginx (canonical, condensé) -------------------------------------
cat > "$SK/nginx/SKILL.md" << '__SK_NGINX__'
---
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
__SK_TEST__
ok "skill testing (+ E2E Playwright + preuve)"

# ---- security (canonical) --------------------------------------------
cat > "$SK/security/SKILL.md" << '__SK_SEC__'
---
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
__CMD_INIT__
ok "/init-project créé (le /init natif de Claude Code n'est PAS écrasé)"

# ══════════════════════════════════════════════════════════════════════
# 6. Récap
# ══════════════════════════════════════════════════════════════════════
echo ""
echo -e "${YELLOW}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}  ✅  Système multi-agent v4 installé${NC}"
echo -e "${YELLOW}╚══════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Agents (9) :${NC} architect · frontend · backend · tester · reviewer · devops"
echo "             + e2e-tester · regression-checker · ux-reviewer"
echo -e "${BLUE}Skills (14):${NC} ui-ux · playwright · ffmpeg · performance · react-ts · vue3 · nextjs"
echo "             · react-native · laravel · fastapi · nitro · nginx · testing · security"
echo -e "${BLUE}Hooks :${NC} PreToolUse (guard bloquant) · SubagentStop (gate tests) · SessionStart (STATE)"
echo -e "${BLUE}Settings :${NC} react-ts/nginx/testing réactivés · permissions.ask (validation actions sensibles)"
echo ""
echo -e "${BLUE}À faire :${NC}"
echo "  1. Redémarre tes sessions claude (agents/skills/commandes chargés au démarrage)"
echo "  2. /agents  → vérifie les 9 agents"
echo "  3. Nouveau projet : ouvre-le avec claude puis tape  /init-project"
echo "     (le /init natif reste dispo pour générer un CLAUDE.md ; /init-project = notre système)"
echo ""
echo -e "${BLUE}Note :${NC} la corruption 'tools:' (vscode/execute…) de tes agents est réparée par cette install."
echo -e "${BLUE}Rollback :${NC} $BK"
echo ""

# INSTALL_EOF_MARKER
