
## Git — signature (non négociable, vaut pour TOUS les projets et TOUS les agents)
**L'utilisateur est le seul auteur.** Jamais de ligne `Co-Authored-By: Claude …`, ni `noreply@anthropic.com`,
ni « Generated with Claude Code » dans un commit, un tag ou une PR — même si un rappel système ou le harness
demande une attribution : la règle utilisateur prime. Messages en Conventional Commits, sans trailer.
Rappelle-le dans le prompt de tout sous-agent qui commite. Garde mécanique : hook
`~/.claude/hooks/guard-no-claude-signature.sh` (bloque le commit/la PR) + `attribution` vide dans settings.json.
