
## Mode auto — permissions
- Les validations humaines (`permissions.ask`) sont réservées aux actions rares et irréversibles : publication
  (npm/pnpm), serveurs distants (ssh/scp/rsync), `drizzle-kit push`, `eas submit`, OTA en production,
  `docker compose down -v`, déverrouillage d'un test TDD (`tdd.sh unlock`). Tout le reste est jugé par le classifieur du mode auto — n'ajoute jamais une
  commande de routine en `ask` (elle prompterait à chaque fois, même après « ne plus demander »).
- Chaque blocage du mode auto est journalisé dans `ISSUES.log` (`[AUTO-MODE]`). En finale / `/retrospective` :
  une action LÉGITIME bloquée 2 fois ou plus → propose une entrée en prose pour `autoMode.allow` ou
  `autoMode.environment` dans `~/.claude/settings.json` (jamais dans le projet : ignoré là). N'élargis jamais
  pour une action destructrice hors local/test, ni pour la production.
