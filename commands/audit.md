Agis comme REVIEWER focus sécurité. Lis ~/.claude/skills/security/SKILL.md.

Effectue un audit de sécurité complet sur : $ARGUMENTS

Vérifie :
- Auth : tokens/sessions, invalidation, bruteforce, rate limiting
- Authorization : vérification server-side, IDOR, least privilege
- Injection : SQL (prepared statements), XSS (échappement + CSP), command injection
- Exposition : endpoints qui exposent trop, logs avec données sensibles, credentials en dur
- Dépendances : packages vulnérables (CVE), packages abandonnés
- Config : mode debug, headers sécurité, CORS, HTTPS

Format : liste priorisée CRITICAL -> MAJOR -> MINOR avec correction concrète pour chaque finding.
