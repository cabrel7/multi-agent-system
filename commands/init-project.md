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
