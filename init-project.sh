#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
# init-project.sh — Initialise un projet pour le système multi-agent
# GÉNÉRIQUE : aucun projet codé en dur. Idempotent (n'écrase rien d'existant).
#
# Crée dans le projet :
#   .claudeignore · PROJECT_STATE.md · PROJECT_CONTEXT.md (squelette) ·
#   CLAUDE.md (squelette si absent) · .claude/guard-rules.tsv (selon la stack) ·
#   .claude/commands/{status,audit-rules,guard}.md
#
# Usage : bash init-project.sh /chemin/vers/projet
# ══════════════════════════════════════════════════════════════════════
set -e
GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
ok(){ echo -e "  ${GREEN}✓${NC} $1"; }
warn(){ echo -e "  ${YELLOW}⚠${NC} $1"; }

SELF="${BASH_SOURCE[0]}"
if [ -f "$SELF" ]; then _M="INIT_EOF"; _M="${_M}_MARKER"
  grep -q "$_M" "$SELF" || { echo "✗ init-project.sh INCOMPLET (téléchargement tronqué). Re-télécharge-le puis relance."; exit 1; }
fi

DIR="${1:-.}"
[ -d "$DIR" ] || { echo -e "${RED}✗${NC} Dossier introuvable : $DIR"; exit 1; }
DIR=$(cd "$DIR" && pwd)
NAME=$(basename "$DIR")
echo -e "${BLUE}Initialisation : ${YELLOW}$NAME${NC}  ($DIR)"
mkdir -p "$DIR/.claude/commands"

# ── .claudeignore ─────────────────────────────────────────────────────
if [ ! -f "$DIR/.claudeignore" ]; then
cat > "$DIR/.claudeignore" << 'EOF'
node_modules/
vendor/
dist/
build/
.next/
.nuxt/
.output/
coverage/
.git/
storage/logs/
storage/framework/
public/build/
*.log
*.lock
*.min.js
*.min.css
*.map
__pycache__/
.idea/
.vscode/
EOF
ok ".claudeignore"
else warn ".claudeignore existant — conservé"; fi

# ── PROJECT_STATE.md ──────────────────────────────────────────────────
if [ ! -f "$DIR/PROJECT_STATE.md" ]; then
cat > "$DIR/PROJECT_STATE.md" << EOF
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
ok "PROJECT_STATE.md"
else warn "PROJECT_STATE.md existant — conservé"; fi

# ── PROJECT_CONTEXT.md (squelette) ────────────────────────────────────
if [ ! -f "$DIR/PROJECT_CONTEXT.md" ]; then
cat > "$DIR/PROJECT_CONTEXT.md" << 'EOF'
# CONTEXT — Quoi exactement on construit
<!-- Lu À LA DEMANDE par les agents (jamais chargé à chaque session). -->

## Produit
<!-- Une phrase : pour qui, quoi, pourquoi. -->

## Terminologie du projet
<!-- Les mots EXACTS du domaine (ex : "Espace" pas "profil"). -->

## Règles métier
<!-- Listes exhaustives : entités, statuts, contraintes, limites. -->

## Flows utilisateur
<!-- Parcours critiques, étape par étape. -->

## Design system
<!-- Tokens (couleurs/espacement/rayons/typo), interdits, durée max animations. -->

## Schéma de données / routes / config
<!-- Le détail lourd va ici, PAS dans CLAUDE.md. -->
EOF
ok "PROJECT_CONTEXT.md (squelette)"
else warn "PROJECT_CONTEXT.md existant — conservé"; fi

# ── CLAUDE.md projet (squelette si absent) ────────────────────────────
if [ ! -f "$DIR/CLAUDE.md" ]; then
cat > "$DIR/CLAUDE.md" << EOF
# $NAME

<!-- Court (< 800 tokens). Invariants + stack + conventions. Le détail → PROJECT_CONTEXT.md -->

## Fichiers de référence
- PROJECT_STATE.md → où on en est (lu au démarrage, injecté par le hook SessionStart).
- PROJECT_CONTEXT.md → référence complète, lue À LA DEMANDE avant une feature.

## Stack
- Frontend : <!-- React 18 + TS / Vue 3 + TS / Nuxt 3 -->
- Backend  : <!-- Laravel 11 / FastAPI -->
- DB       : <!-- MySQL / PostgreSQL -->
- Tests    : <!-- Vitest / Pest / PHPUnit / Playwright -->

## Conventions
Composants PascalCase · fonctions camelCase · fichiers kebab-case · constantes SCREAMING_SNAKE_CASE.

## INVARIANTS (vérifiés par hook — voir .claude/guard-rules.tsv)
1. <!-- ex : auth via X, jamais Y -->
2. <!-- ex : images via medialibrary, jamais de path en colonne -->

## État du projet
Après chaque modif significative → mets à jour PROJECT_STATE.md
(✅ Done · 🔄 Active · 📋 Queue · 🏗️ Decisions · ⚠️ Known issues — entrées concises).
EOF
ok "CLAUDE.md (squelette)"
else warn "CLAUDE.md existant — conservé"; fi

# ── guard-rules.tsv (selon la stack détectée) ─────────────────────────
RULES="$DIR/.claude/guard-rules.tsv"
if [ -f "$RULES" ]; then
  warn "guard-rules.tsv existant — conservé (supprime-le pour régénérer)"
else
  HAS_LARAVEL=0; HAS_VUE=0; HAS_TS=0; HAS_NEXT=0; HAS_RN=0; HAS_PY=0; HAS_FASTAPI=0; HAS_NUXT=0; HAS_NITRO=0
  PKG=$(find "$DIR" -maxdepth 3 -name package.json 2>/dev/null | head -1)
  find "$DIR" -maxdepth 3 -name composer.json 2>/dev/null | head -1 | xargs grep -ls "laravel/framework" 2>/dev/null | grep -q . && HAS_LARAVEL=1
  [ -n "$PKG" ] && grep -qsE '"(vue|nuxt)"' "$PKG" && HAS_VUE=1
  [ -n "$PKG" ] && grep -qs '"nuxt"' "$PKG" && HAS_NUXT=1
  [ -n "$PKG" ] && grep -qs '"next"' "$PKG" && HAS_NEXT=1
  [ -n "$PKG" ] && grep -qsE '"(react-native|expo)"' "$PKG" && HAS_RN=1
  find "$DIR" -maxdepth 4 -name "tsconfig.json" 2>/dev/null | grep -q . && HAS_TS=1
  find "$DIR" -maxdepth 3 \( -name requirements.txt -o -name pyproject.toml \) 2>/dev/null | head -1 | xargs grep -lsiE 'fastapi' 2>/dev/null | grep -q . && HAS_FASTAPI=1
  find "$DIR" -maxdepth 3 -name "*.py" 2>/dev/null | grep -q . && HAS_PY=1
  { [ "$HAS_NUXT" -eq 1 ] && { [ -d "$DIR/server" ] || [ -d "$DIR/app/server" ]; }; } && HAS_NITRO=1
  echo "  Stack : Laravel=$HAS_LARAVEL Vue/Nuxt=$HAS_VUE Nitro=$HAS_NITRO Next=$HAS_NEXT RN/Expo=$HAS_RN TS=$HAS_TS FastAPI=$HAS_FASTAPI Python=$HAS_PY"
  T=$'\t'
  {
    echo "# guard-rules.tsv — 1 ligne = 1 invariant bloquant (hook PreToolUse)"
    echo "# FORMAT (TAB) : GLOBS_INCLUS <TAB> GLOBS_EXCLUS(- si aucun) <TAB> REGEX(grep -E) <TAB> MESSAGE"
    echo "# Ajout : à la main, ou via la commande /guard dans Claude Code"
    echo "#"
    printf '%s\n' "*${T}*.md,*.env.example,*node_modules*${T}(sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{36})${T}SECRET: clé/credential en dur → variable d'environnement + config"
    if [ "$HAS_TS" -eq 1 ] || [ "$HAS_VUE" -eq 1 ] || [ "$HAS_NEXT" -eq 1 ] || [ "$HAS_RN" -eq 1 ]; then
      printf '%s\n' "*.ts,*.tsx,*.vue${T}*.d.ts,*node_modules*,*.config.ts${T}(:[[:space:]]*any([^a-zA-Z]|\$)|as any)${T}TS: 'any' interdit → type strict ou unknown + type guard"
    fi
    [ "$HAS_VUE" -eq 1 ] && printf '%s\n' "*.vue${T}*node_modules*${T}export default defineComponent${T}VUE: Options API interdite → <script setup lang=\"ts\">"
    if [ "$HAS_NEXT" -eq 1 ]; then
      printf '%s\n' "*.tsx,*.jsx${T}*node_modules*${T}dangerouslySetInnerHTML${T}NEXT/React: dangerouslySetInnerHTML = risque XSS → sanitize (DOMPurify) ou évite. Rappel : secret serveur jamais dans un composant client ('use client')."
    fi
    if [ "$HAS_RN" -eq 1 ]; then
      printf '%s\n' "*.tsx,*.ts${T}*node_modules*,*.web.*${T}(localStorage|window\\.document|document\\.)${T}RN: DOM/localStorage inexistant en natif → AsyncStorage / API RN"
    fi
    if [ "$HAS_LARAVEL" -eq 1 ]; then
      printf '%s\n' "*.php${T}*vendor*${T}\\\$guarded[[:space:]]*=[[:space:]]*\\[[[:space:]]*\\]${T}PHP: \$guarded=[] interdit → \$fillable explicite"
      printf '%s\n' "*.php${T}*/config/*,*vendor*${T}[^_a-zA-Z]env\\(${T}PHP: env() hors config/ → config('xxx.yyy')"
      printf '%s\n' "*.php${T}*vendor*${T}response\\(\\)->json\\(${T}PHP: response()->json() → new JsonResponse(\$data, \$code)"
    fi
    if [ "$HAS_PY" -eq 1 ] || [ "$HAS_FASTAPI" -eq 1 ]; then
      printf '%s\n' "*.py${T}*venv*,*/.venv/*,*/tests/*${T}except[[:space:]]*:${T}PY: except nu interdit → capture une exception précise"
      printf '%s\n' "*.py${T}*venv*,*/.venv/*${T}verify[[:space:]]*=[[:space:]]*False${T}PY: verify=False (TLS désactivé) interdit"
    fi
    if [ "$HAS_NITRO" -eq 1 ]; then
      printf '%s\n' "*/server/*.ts${T}*node_modules*${T}process\\.env\\.${T}NITRO: process.env dans server/ → useRuntimeConfig(event)"
      printf '%s\n' "*/server/*.ts${T}*node_modules*,*/utils/*,*/lib/*${T}new[[:space:]]+PrismaClient\\(${T}NITRO: PrismaClient réinstancié → singleton dans server/utils/db.ts"
    fi
  } > "$RULES"
  ok "guard-rules.tsv ($(grep -vc '^#' "$RULES" | xargs) règles selon la stack)"
fi

# ── commandes projet ──────────────────────────────────────────────────
cat > "$DIR/.claude/commands/status.md" << 'EOF'
Lis PROJECT_STATE.md et vérifie-le contre le code réel :
1. ✅ Done correspond-il aux fichiers existants ? 2. Affine 🔄 Active (fait/manquant).
3. Réordonne 📋 Queue par priorité. 4. Ajoute les ⚠️ Known issues détectés.
5. Écris la version à jour. Affiche : X faites / Y en cours / Z en queue + tâche active.
Si PROJECT_STATE.md n'existe pas, crée-le en analysant le projet.
EOF
cat > "$DIR/.claude/commands/audit-rules.md" << 'EOF'
Délègue au subagent reviewer : audit du code EXISTANT contre les invariants
(section INVARIANTS du CLAUDE.md + règles de .claude/guard-rules.tsv).
1. Pour chaque règle du TSV : grep -rnE sur les sources (hors node_modules/vendor/dist).
2. Pour chaque invariant du CLAUDE.md sans règle mécanique : vérifie manuellement + PROPOSE
   la règle grep à ajouter au TSV.
3. Invariants transversaux (médias, IA, plans…) : vérifie TOUTES les entités concernées.
Corrige CRITICAL/MAJOR directement, liste MINOR. Termine par le décompte + maj PROJECT_STATE.md.
EOF
cat > "$DIR/.claude/commands/guard.md" << 'EOF'
Transforme cet invariant en règle mécanique : $ARGUMENTS
1. Traduis en : GLOBS inclus · GLOBS exclus (- si aucun ; exclure *vendor*/*node_modules*) ·
   REGEX grep -E détectant la VIOLATION · MESSAGE (nom invariant + correction).
2. Ajoute la ligne dans .claude/guard-rules.tsv avec de VRAIES tabulations
   (printf '%s\t%s\t%s\t%s\n').
3. TESTE : fichier violant + fichier conforme dans /tmp, passe chacun à
   .claude/../hooks guard (echo '{"tool_input":{"file_path":"...","content":"..."}}' | bash ~/.claude/hooks/guard-pretool.sh),
   vérifie exit 2 puis exit 0. Affine si faux positifs sur le code existant. Confirme le résultat.
EOF
ok "commandes /status /audit-rules /guard"

# ── .gitignore ────────────────────────────────────────────────────────
if [ -f "$DIR/.gitignore" ]; then
  grep -q ".claude/settings.local" "$DIR/.gitignore" 2>/dev/null || \
  printf "\n# Claude Code\n.claude/settings.local.json\n" >> "$DIR/.gitignore"
fi

echo ""
echo -e "  1. Remplis ${YELLOW}PROJECT_CONTEXT.md${NC} (métier) et la stack + invariants dans ${YELLOW}CLAUDE.md${NC}"
echo -e "  2. ${YELLOW}cd $DIR && claude${NC} puis ${YELLOW}/status${NC} (initialise l'état), ${YELLOW}/audit-rules${NC} (nettoie l'existant)"
echo -e "  3. Nouvel invariant → ${YELLOW}/guard \"...\"${NC}"

# INIT_EOF_MARKER
