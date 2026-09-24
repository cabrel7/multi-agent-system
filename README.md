# Système multi-agent Claude Code

Configuration versionnée d'un système de développement multi-agent pour Claude Code :
agents spécialisés, skills, garde-fous mécaniques et optimisation du contexte.
Conçu pour une stack Laravel + Vue 3 / React TS, réutilisable sur tous les projets.

## Installation

```bash
git clone <ce-repo> ~/claude-system
cd ~/claude-system
bash install-claude-system.sh        # config globale (~/.claude/)
```

L'installation **détecte et installe les prérequis manquants** (apt/brew/dnf/pacman/apk/zypper) :
`jq` (requis), Claude Code (via npm), FFmpeg, et Playwright + Chromium. RTK est installé si `cargo`
ou `brew` est présent (optionnel). Node/npm doit préexister (Claude Code et Playwright en dépendent).
Portable : relance simplement `install-claude-system.sh` sur une nouvelle machine.

L'installation est **non destructive** : elle fusionne `~/.claude/settings.json` avec `jq`
(tes réglages existants sont préservés) et fait un backup horodaté dans `~/.claude/backup-v4-*`.

## Par projet — commande `/init-project`

Ouvre le projet avec Claude Code et tape simplement :

```
/init-project
```

La commande (installée dans `~/.claude/commands/`) lance le script sur le projet courant et crée
`.claudeignore`, `PROJECT_STATE.md`, `PROJECT_CONTEXT.md`, un `CLAUDE.md` squelette, et
`.claude/guard-rules.tsv` adapté à la stack détectée. N'écrase aucun fichier existant.

> Le `/init` **natif** de Claude Code (génération de CLAUDE.md) reste disponible et n'est pas
> écrasé — notre commande s'appelle `/init-project`. En dehors de Claude Code, le script reste
> lançable à la main : `bash ~/.claude/scripts/init-project.sh /chemin/projet`.

## Ce que ça installe

### Agents (`~/.claude/agents/`)
| Agent | Modèle | Rôle |
|-------|--------|------|
| architect | opus | Spec complète, lecture seule, cartographie transversale |
| frontend | sonnet | React/Next.js, Vue/Nuxt, React Native — logique **et design** (worktree) |
| backend | sonnet | Laravel / FastAPI / Nuxt-Nitro / Next API — séparation stricte (worktree) |
| tester | sonnet | Tests + **preuve d'exécution brute** (anti "vert menteur") |
| reviewer | sonnet | Audit code + sécurité |
| devops | sonnet | Nginx, SSL, déploiement |
| e2e-tester | sonnet | Playwright : parcours + régression visuelle |
| regression-checker | sonnet | Impact cross-fichiers avant/après modif |
| ux-reviewer | sonnet | Grille UI/UX + anti-patterns IA |

Tous portent un **Protocole de jugement** (challenge → propose → exécute, sans complaisance).

### Skills (`~/.claude/skills/`)
`ui-ux` (règles de design universelles — le cœur), `playwright`, `ffmpeg`, `performance`,
`react-ts`, `vue3` (avec implémentation du design), `nextjs`, `react-native`, `laravel`, `fastapi`,
`nitro` (backend Nuxt full-stack, architecture en couches type Laravel), `nginx`, `testing` (avec E2E),
`security`.

### Hooks (`~/.claude/hooks/`)
- **guard-pretool** (PreToolUse) : bloque une écriture qui violerait un invariant *avant* le disque.
- **subagent-test-gate** (SubagentStop) : relance les tests du **périmètre modifié** après
  frontend/backend, bloque sur échec.
- **session-start** (SessionStart) : injecte `PROJECT_STATE.md` dans le contexte au démarrage.

### settings.json (fusionné)
- Réactive les skills `react-ts` / `nginx` / `testing`.
- Ajoute `permissions.ask` : validation demandée sur les actions sensibles (push, reset, rm,
  migrations destructives, déploiement…) — `defaultMode` reste `auto` pour le travail courant.

## Garde-fous mécaniques

Les invariants d'un projet vivent dans `.claude/guard-rules.tsv` (1 ligne = 1 règle :
globs, exclusions, regex, message). Le hook les vérifie à chaque écriture. Pour transformer
un nouvel invariant en règle : `/guard "description"` (Claude écrit et teste la règle).

## Commandes projet

`/status` (met à jour PROJECT_STATE.md contre le code) · `/audit-rules` (audit du code existant
contre les invariants) · `/guard` (invariant → règle mécanique).

## Notes de conception

- **memory frontmatter non utilisé** : `memory: project` force l'activation de Write/Edit sur
  l'agent, ce qui casserait le read-only de l'architect ; et claude-mem est désactivé. Écarté.
- **Agent Teams non activé** : expérimental. L'architect fournit déjà le contrat API partagé.
- **cacheTtl** est dans une map `experimental:` (seul emplacement valide du frontmatter).
- Les scripts sont **idempotents** : relançables sans dupliquer ni casser l'existant.

## Rollback

Chaque exécution sauvegarde l'état précédent dans `~/.claude/backup-v4-<horodatage>/`.
