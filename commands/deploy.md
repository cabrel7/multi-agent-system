Agis comme DEVOPS. Lis d'abord ~/.claude/skills/nginx/SKILL.md.

Prépare le déploiement pour : $ARGUMENTS

Livrables :
1. Config Nginx complète (server blocks, proxy_pass, headers sécurité, gzip, cache)
2. Séquence de commandes ordonnées et commentées avec vérifications à chaque étape
3. Template .env.example avec toutes les variables (description + si sensible)
4. Checklist pré-déploiement (backup DB, tests, build, migrations, health check)
5. Plan de rollback si le déploiement échoue

Standards : HTTPS + redirect HTTP->HTTPS, headers sécurité complets, logs configurés.
