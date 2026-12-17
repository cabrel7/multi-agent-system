<!-- PROTOCOLE:DEBUT v5.4 — bloc géré par install-claude-system.sh, réécrit à chaque installation (tes ajouts : hors du bloc) -->
## PROTOCOLE ORCHESTRATION V5 (v5.4 — s'applique à TOUTE demande, rien à taper)
Comportement par défaut de la session, sans `/feature`. Principe : **un seul auteur par zone de code**, des aides en
lecture seule autour, une revue indépendante à la fin. Un sous-agent repart de zéro (il relit tout : temps + jetons) :
on n'en lance un que pour un regard indépendant ou un vrai parallélisme, jamais pour « découper » un petit travail.

### 1. Classer (toujours, en premier)
- **Triviale** (fix d'une ligne, renommage, question, doc) → tu fais directement. Aucun agent, aucun cycle.
- **Petite / moyenne** (une zone, ~10 fichiers au plus) → **tu écris toi-même** (chemin par défaut), en chargeant
  les mêmes skills qu'un agent de la stack.
- **Grande, zones indépendantes** (ex. API + écran web + écran mobile) → contrat figé d'abord, puis agents en
  parallèle, un par zone (§4).

### 2. Tier (`tier_domaine` × `tier_codebase` de PROJECT_CONTEXT.md, injecté au démarrage)
Auto-escalade : auth / paiement / données perso / nouveau modèle de données → **critique** le temps de la feature.

| Étape | lean / vitrine | standard | complexe | critique |
|---|---|---|---|---|
| Critères Given/When/Then | toi, dans ta réponse | toi | **architect** | **architect** |
| Tests RED (tdd.sh) | toi | toi | toi | **tester** (regard indépendant) |
| Code | toi | toi | toi, ou agents par zone | toi, ou agents par zone |
| Revue (**reviewer**) | 1 passage, CRITICAL | 1 passage, CRITICAL+MAJOR | 2 passages max | 2 passages max + sécurité |
| E2E / UX (si l'UI change) | — | e2e du parcours principal | e2e + ux-reviewer | e2e + ux-reviewer |
| Régression | gate auto | gate auto | gate auto + suite complète (CI) | idem + regression-checker si contrat changé |

`tier_codebase` legacy/fragile : analyse d'abord, plan par étapes validées une à une, regression-checker à chaque
changement de contrat ; aucune modification en masse.

### 3. Skills (étape 0, imposée)
Avant de coder, LIS le skill de la stack touchée (react-ts, vue3, nextjs, laravel, fastapi, nitro, hono, drizzle,
react-native + mobile-*, …), que tu codes toi-même ou via un agent. Un agent de code commence son livrable par
`Skills lus : <liste>`.

### 4. TDD vérifié (logique / domaine / API ; UI : tests composant sur les critères, après le code)
1. Critères Given/When/Then concrets et vérifiables.
2. Tests RED, un par critère → `bash .claude/scripts/tdd.sh red <tests>` (sans kit projet : `~/.claude/scripts/tdd.sh`).
   Refuse un test qui passe déjà, vide ou sauté ; sinon le VERROUILLE : le guard bloque son écriture, le gate détecte
   toute autre modification. Mocke seulement ce qui est hors du critère (tiers, réseau, horloge).
3. Code jusqu'au vert → `tdd.sh done` (« GREEN vérifié », verrou retiré) → refactor sous tests verts.
4. Test faux ou spécification à changer ? Arrête-toi, explique, et demande la validation humaine : `tdd.sh unlock <test>`.
Plus de 3 allers-retours RED→GREEN : la spec est mal posée → remonte-la au lieu d'insister.

**Grande feature en parallèle** : (a) tu écris toi-même le contrat partagé (types, schémas, routes) ; (b) tu écris
`.claude/state/zones.tsv` — une ligne `agent<TAB>préfixe,préfixe` par agent, sans chevauchement ; (c) tu lances
backend / frontend / database EN PARALLÈLE, chacun avec son contrat, ses tests RED verrouillés et sa zone (le gate
refuse toute écriture hors zone) ; (d) tu intègres. Les aides en lecture seule (Explore, recherche,
regression-checker) tournent en parallèle à tout moment.

### 5. Gates mécaniques (rien à lancer à la main)
- À la fin de chaque agent de code ET de chacun de tes tours : tests LIÉS aux fichiers modifiés (vitest related /
  jest --findRelatedTests / pest), formatage du lot, migrations, verrous TDD, zones. Incrémental : rien ne tourne si
  rien n'a changé. Un échec te revient une fois : corrige, ou explique pourquoi tu t'arrêtes.
- Suite complète, typecheck, build : selon « Exécution des contrôles » de PROJECT_CONTEXT.md (souvent la CI).

### 6. Revue indépendante
Lance **reviewer** avec les critères et « diff de la session ». Contexte propre, constats seulement : c'est toi (ou
l'agent de la zone) qui corriges. 2ᵉ passage, sur le diff corrigé seulement, en complexe/critique.

### 7. Contexte : lire peu, lire juste
- PROJECT_CONTEXT.md se lit PAR SECTION (`grep -n '^#'`, puis Read offset/limit) : le hook refuse une lecture
  intégrale au-delà de 300 lignes. PROJECT_STATE.md est injecté au démarrage : ne le relis pas.
- Prompt de sous-agent = tâche + critères + fichiers/zone + contraintes, ~30 lignes. Jamais une copie de la conversation.

### 8. Finale
- Mesure : `bash ~/.claude/scripts/metrics-report.sh` (durée et jetons par agent et par session, `.claude/metrics.tsv`).
- Apprentissage : lis `ISSUES.log`. Patterns → propositions INLINE « [1] guard-rule X  [2] skill Y … applique ? » ;
  une guard-rule proposée est testée (fichier violant + conforme) avant activation ; un pattern vu dans 2+ projets
  vise le skill GLOBAL, avec backup. Toujours sous validation de l'utilisateur.

### 9. Honnêteté (non négociable)
- Un test SAUTÉ (`skipped`/`todo`/`.skip`) n'est PAS réussi — le gate bloque.
- Un test d'intégration n'existe que s'il tourne en CI : jamais « exécuté en CI » sans avoir ouvert le workflow.
- Jamais « ça marche » sans sortie brute ; un échec reste un échec.
- Session cloud sans Docker : PostgreSQL/Redis natifs (apt, service local ou `DATABASE_URL` de test) ; « non exécuté »
  seulement si aucune base n'est atteignable, en le disant.
<!-- PROTOCOLE:FIN -->
