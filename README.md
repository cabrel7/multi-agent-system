# Système multi-agent Claude Code — v5.4

Config d'un système de dev multi-agent pour Claude Code : agents spécialisés, skills, garde-fous
mécaniques, tiers de rigueur, cycle TDD adapté, boucle d'apprentissage — **et des kits de projet
auto-suffisants qui marchent aussi en session cloud** (où `~/.claude` n'existe pas).

## Nouveautés v5.4 — A. mode auto réellement autonome
- **Cause des demandes répétées corrigée.** Une règle `permissions.ask` prompte **même en mode auto** et passe
  **avant** les « Oui, ne plus demander » (ordre deny → ask → allow) : les anciennes règles de routine (`rm`,
  `mysql`, migrations/rollback locales, `docker compose down`, `git push`…) redemandaient donc sans fin.
- **`ask` = points de contrôle humains seulement** : publication npm/pnpm, `ssh`/`scp`/`rsync`, `drizzle-kit push`,
  `eas submit`, OTA en production, `docker compose down -v`. Tout le reste est jugé par le classifieur du mode auto
  (qui bloque déjà par défaut force push, `reset --hard`, `clean -fd`, migrations prod, suppression de fichiers existants).
- **Nettoyage automatique** : l'installeur retire de `~/.claude/settings.json` les anciennes règles posées par le système
  (entrées exactes uniquement — tes propres règles sont conservées) ; `init-project` (stamp et `--sync`) fait de même dans
  le `.claude/settings.json` des projets existants, kits légers `--per-repo` compris.
- **`autoMode` configuré** dans `~/.claude/settings.json` (seul endroit où le classifieur le lit) : infra locale/test
  jetable (migrations, rollback, wipe autorisés), artefacts de build supprimables, `down -v` et publication store/OTA
  prod en demande explicite. `"$defaults"` conservé ; si tu avais déjà une liste, on y ajoute sans la réécrire.
  Complète tes dépôts/organisations de confiance avec `/auto-mode-setup`, vérifie avec `claude auto-mode config`.
- **Hook `PermissionDenied`** (global + kit projet, auto-retrait local) : chaque blocage du mode auto est écrit dans
  `ISSUES.log` (`[AUTO-MODE]`, secrets masqués). La finale / `/retrospective` propose une entrée `autoMode.allow` quand
  une action légitime est bloquée 2 fois ou plus (section « Mode auto — permissions » du CLAUDE.md global).

## Nouveautés v5.4 — B. développement mobile React Native / Expo
- **4 skills mobiles** (fichiers dans `skills/`, copiés par l'installeur, sélectionnés par `init-project` dès que
  `react-native` ou `expo` est détecté) :
  - `react-native` (réécrit) — point d'entrée : version réelle d'abord (repères SDK 58 = RN 0.88, nouvelle
    architecture seule depuis le SDK 55), dossiers natifs générés (CNG), architecture présentation/domaine/données,
    Expo Router, FlashList v2, performance, cycle de vie, permissions, accessibilité ;
  - `mobile-security` — OWASP MASVS calibré par tier (L1 → L2/R), secrets hors bundle (`EXPO_PUBLIC_*` est public),
    jetons en secure-store, OAuth/PKCE, deep links, réseau, journaux, checklist de revue ;
  - `mobile-offline-sync` — file d'opérations persistée, idempotence côté serveur, backoff, conflits (jamais de fusion
    automatique pour l'argent), reprise après interruption ;
  - `mobile-testing` — Jest + React Native Testing Library, Maestro, vérification sur appareil par l'agent
    (appareil local via agent-device / Expo MCP, sinon EAS Simulators en local ou en cloud, iOS compris depuis Linux)
    — « non vérifié sur appareil » si aucun appareil.
- **Garde-fous mobiles** (`guard-rules.tsv`, préfixe `MOBILE-`) : jeton dans AsyncStorage · secret en `EXPO_PUBLIC_*` ·
  URL `http://` en clair (localhost et IP locales tolérés) · écriture dans `ios/`/`android/` d'un projet CNG (règle posée
  seulement si ces dossiers ne sont pas versionnés ; `modules/*/ios|android` autorisés). Ajoutées **une seule fois** aux
  projets existants par `--sync` (une règle supprimée n'est pas remise).
- **Gate de tests** : choisit **vitest ou jest** (`jest-expo`) selon le `package.json` du paquet. Avant, un projet Jest
  donnait un faux échec (pnpm) ou rien du tout. Tests `skip` **et** `todo` comptés pour les deux formats de résumé.
  Lanceur absent ou non installé = message explicite. Si `package.json`/`app.json`/`app.config` change dans un projet
  Expo : `expo install --check` (dépendance désalignée = blocage, réseau absent = message).
- **Appareil de test choisi selon ce qui est disponible, pas selon local/cloud** : émulateur Android local (`adb`) ou
  simulateur iOS sur Mac ; sinon **EAS Simulators** (Expo), en local après `eas login` comme en cloud avec `EXPO_TOKEN`,
  iOS compris depuis Linux. Payant (offre EAS payante, 0,10 $/min, 60 min/mois incluses jusqu'en 2027, 115 min max par
  session) : `mobile-testing` impose vérification d'accès, durée bornée et arrêt systématique ; déroulé complet
  (`simulator:availability` → `start` → `get` → `exec npx agent-device …` → `stop`) écrit dans le skill, sans dépendre du plugin.
- **`setup-cloud.sh`** : installe aussi les projets **yarn** et **bun** ; projet mobile → version de Node et appareil
  disponible (`/setup` vérifie réellement l'accès EAS Simulators ; au démarrage de session, simple présence d'`EXPO_TOKEN`).
- **Projet mobile** : serveur MCP Expo déclaré dans `.mcp.json` (connexion une fois avec `/mcp`) et `.env.eas-simulator`
  ajouté au `.gitignore`. L'installeur signale en local si `agent-device` ou Maestro (Java 17+) manquent, sans les installer.
- **Agents** (pas de nouvel agent qui écrit du code) : frontend lit les skills mobiles et vérifie sur appareil ;
  e2e-tester passe à Maestro + appareil pour le natif ; ux-reviewer a une grille mobile (cibles 44 pt / 48 dp, zones
  sûres, clavier, police système, mode sombre) ; reviewer applique la checklist `mobile-security`.
- **Plugins officiels recommandés** (affichés par `init-project`, installés par toi en local) :
  `expo@claude-plugins-official` et `react-native-best-practices@callstack-agent-skills`. Le kit reste autonome sans
  eux (en cloud, les marketplaces déclarées par un dépôt ne sont pas ajoutées).

## Nouveautés v5.4 — C. pipeline allégé (moins de temps et de jetons, même exigence)
Constat (Anthropic, Cognition, OpenAI) : un système multi-agent consomme ~15× les jetons d'un chat, un agent seul ~4× ;
chaque sous-agent repart de zéro et relit le contexte. Le code gagne à avoir **un seul auteur par zone** ; les agents
servent pour un **regard indépendant** (tests RED, revue) et le **vrai parallélisme**.
- **Pipeline par taille** : triviale → direct · petite/moyenne (une zone, ~10 fichiers) → le thread principal écrit,
  avec les mêmes skills · grande à zones indépendantes → contrat figé, `.claude/state/zones.tsv`, agents
  backend/frontend/database **en parallèle**, chacun confiné à sa zone (le gate refuse une écriture hors zone).
- **Pipeline par tier** (tableau dans le protocole) : architect seulement en complexe/critique (auto-escalade
  auth/paiement/PII/nouveau modèle) · tester indépendant seulement en critique · reviewer 1 passage (2 max en
  complexe/critique) · e2e/ux seulement si l'UI change · regression-checker seulement si un contrat change ou en legacy.
- **TDD vérifié mécaniquement** — `tdd.sh` (`~/.claude/scripts/` et `.claude/scripts/` du kit) :
  `red <tests>` refuse un test qui passe déjà, vide, sauté/todo/only, puis le **verrouille** (sha256) ;
  le guard refuse toute écriture d'un test verrouillé, le gate détecte une modification par un autre moyen ;
  `done` exige le vert et retire le verrou ; `unlock` = **validation humaine** (règle `ask`).
- **Gate aussi en fin de tour du thread principal** (hook `Stop`) : tests liés aux fichiers modifiés (diff + indexé +
  non suivi), **incrémental** (signature : rien ne tourne si rien n'a changé, un échec n'est signalé qu'une fois),
  suspendu tant que des agents tournent en arrière-plan. `GATE_MAIN=0` le désactive.
- **Formatage groupé** dans le gate (prettier/biome du projet, une fois par paquet) au lieu d'un hook à chaque écriture.
- **reviewer en contexte propre** (`omitClaudeMd: true`, lecture seule) : rend des constats, couverture des critères
  Given/When/Then d'abord ; c'est l'auteur qui corrige.
- **PROJECT_CONTEXT.md lu par section** : hook `guard-read.sh` (au-delà de 300 lignes, une lecture intégrale est refusée
  et la table des sections renvoyée). Le tier est injecté au démarrage.
- **`cacheTtl: 1h` retiré** des agents (écriture de cache plus chère, gain non démontré pour des agents courts).
- **Mesure** : `subagent-metrics.sh` (fin d'agent + fin de session) → `.claude/metrics.tsv` (durée, jetons input/output/
  cache) ; `bash ~/.claude/scripts/metrics-report.sh` = totaux par agent, pour comparer avant/après.
- Le **protocole** est désormais un bloc délimité (`<!-- PROTOCOLE:DEBUT … FIN -->`) **mis à jour** à chaque installation
  (ancienne section v5 remplacée, CLAUDE.md sauvegardé, tes autres sections conservées).
- Kit : guard et gate sont des **copies des hooks globaux** (une seule logique) ; un `settings.json` projet existant
  reçoit les hooks manquants du kit. `.claude/state/` et `.claude/metrics.tsv` ajoutés au `.gitignore`.

## Nouveautés v5.3 (topologies : dépôt · monorepo · workspace)
- **`init-project.sh` détecte et affiche la topologie** : `single` · `monorepo` · `workspace` (dossier SANS `.git` avec plusieurs dépôts indépendants). Dépôt simple et monorepo : sortie **identique** à la v5.2 (vérifiée par diff d'arborescence).
- **Mode workspace** : kit complet à la racine (skills = union des stacks) + `.claude/workspace.json` (dépôts, stack, gestionnaire, commande de test). Pas de `.gitignore`/conseil git à la racine. Tier agrégé (domaine le plus sensible, somme des fichiers).
- **Gate de tests multi-dépôts** : `git -C` par dépôt, Pest/PHPUnit (plus de `backend/` en dur), vitest/jest ; outil manquant = **message explicite** (« tests non lancés : composer install requis dans X »), plus de `exit 0` silencieux. Le gate global délègue au gate du projet quand `workspace.json` existe.
- **`--detect`** (simulation, n'écrit rien) · **`--per-repo`** (kit léger dans chaque dépôt enfant → sessions cloud) · **`--here`** (force le stamp dans un sous-dossier d'un dépôt).
- **Garde anti-mauvais-dossier** : lancé depuis un sous-dossier d'un dépôt git, le script refuse et indique le toplevel à utiliser.
- **`setup-cloud.sh` multi-manifeste** (workspace/kit léger) : npm/pnpm/yarn par dépôt, `composer install --no-interaction` pour Laravel ; rien de lourd en `--quick`.
- **Signature** : l'utilisateur est le seul auteur — hook `guard-no-claude-signature.sh` (PreToolUse Bash : bloque commit/tag/merge/`gh pr|issue` contenant une signature Claude), `attribution` vide, section « Git — signature » du CLAUDE.md, installés en global ET stampés dans chaque kit projet (workspace et `--per-repo` inclus ; `--sync` les ajoute aux projets existants).
- L'installeur refuse un `init-project.sh` tronqué (marqueur `INIT_EOF_MARKER` + `bash -n`) AVANT de toucher à `~/.claude`.

## Nouveautés v5.2 (retours d'un projet réel, rendus généraux)
- **Réglages par projet** (`.claude/settings.json` → `env`, `PROJECT_CONTEXT.md` « Exécution des contrôles ») :
  `VITEST_LOCK` (verrou du lanceur de tests), `GARDE_MASSE=1` (bloque `sed -i`/`perl -pi` multi-fichiers),
  `CONTROLES_LOURDS=ci` (typecheck/lint global/suite complète/build hors agents). Aucun nom de projet figé dans les hooks.
- **Gate de tests** : portée = fichiers réellement écrits par l'agent, `flock` non bloquant, timeout, file PENDING, migrations Drizzle ignorées.
- **Nouveaux hooks** : `guard-bash.sh` (opt-in projet), `format-file.sh` (prettier DU PROJET s'il existe) ; l'ancien hook prettier `*/frontend/*` et le `sed Updated:` du Stop sont retirés.
- **Nouveau skill générique** `admin-surface-securisee` (hôte séparé, réauth obligatoire, journal en ajout seul, idempotence, visibilité centralisée).
- **Agents** : section « Exécution des contrôles », pièges d'interface (frontend), checklist surface d'administration (reviewer), rapport d'étape avant la limite de tours.
- **Nouveau skill `landing-design`** (multi-fichiers, `skills/landing-design/`, copié par l'installeur) : méthode générale de conception d'une landing/site vitrine ; deux sorties (maquette Artifact avec scripts `build.py`/`lint.py`, ou implémentation dans le projet) ; les règles du projet priment.
- Principe : le global reste général ; un projet n'y apparaît que comme **exemple** (« *Exemple (Brandself)* »).

## Nouveautés v5.1 (corrections de la revue du 2026-10-06)
- **`--sync` non destructif** : les fichiers du kit portent `managed-by:` ; un fichier personnalisé par
  le projet (marqueur retiré — ex. les agents réécrits de project-cp) est **préservé** (`--force` pour
  écraser). Un skill générique est ignoré si le projet a sa version préfixée (`cp-hono` → pas de `hono`).
- **Détection de stack monorepo** : tous les `package.json`/`composer.json`/etc. sont lus (plus de `head -1`),
  y compris un `server/` Nitro niché dans un sous-package.
- **Gate de tests** : `vitest related` **par paquet** (pas toute la suite), un **test sauté = échec**,
  vérif des **migrations** (`-- migrate:up/down`, squawk, `dbmate up→down→up`), anti-boucle `stop_hook_active`.
- **Tier lu en entier** : `tier_domaine` **et** `tier_codebase` injectés (bug `grep -m1 … | head -2` corrigé).
- **pnpm** respecte `packageManager` (corepack enable ; plus de `pnpm@latest` forcé).
- **Prompt caching étendu aux agents chauds** : `experimental.cacheTtl: 1h` sur architect + frontend +
  backend + database + tester + reviewer. Leur préfixe stable (system prompt + skill préchargé + invariants)
  est mis en cache → recharger les fichiers statiques à chaque appel n'est plus refacturé plein tarif.
- **Honnêteté** : « intégration » = seulement si le test tourne en CI ; mode **sans Docker** en cloud (PG/Redis
  natifs) ; TDD interdit de mocker la couche qu'un critère prouve ; chaque livrable de code commence par
  `Skills lus : …` (sinon le reviewer rejette, et les skills always-needed sont préchargés via le frontmatter).

## Installation (local, une fois par machine)

```bash
git clone <ce-repo> ~/claude-system && cd ~/claude-system
bash install-claude-system.sh        # peuple ~/.claude/ (source des kits projet)
```

Détecte/installe les prérequis manquants (jq, Claude Code, FFmpeg, Playwright+Chromium ; RTK si cargo/brew).
Fusion **non destructive** de `~/.claude/settings.json` (backup `~/.claude/backup-v5-*`). Idempotent.
Garde d'intégrité : un fichier tronqué refuse de s'exécuter (marqueur de fin `*_EOF_MARKER` absent → re-télécharge) ; l'installeur vérifie aussi `init-project.sh` (marqueur + `bash -n`) avant toute modification.

### Structure du dépôt

Tout le contenu installé vit en **fichiers** ; `install-claude-system.sh` les copie et fusionne les réglages :
`agents/` · `hooks/` · `scripts/` (tdd.sh, metrics-report.sh) · `skills/<nom>/SKILL.md` (+ références) · `commands/` ·
`claude-md/` (protocole, signature, mode auto injectés dans `~/.claude/CLAUDE.md`) · `init-project.sh` · `tests/`.
Lancé hors d'un clone complet, l'installeur **refuse** avant toute modification de `~/.claude`.

Options d'environnement : `CLAUDE_ORG_NAME="Mon organisation"` (nom écrit dans `autoMode.environment`, neutre par défaut) ·
`CLAUDE_SYSTEM_SKIP_PREREQS=1` (saute l'installation de jq/ffmpeg/Playwright… ; jq reste exigé, utile en CI).

### Un seul gate de tests

`hooks/subagent-test-gate.sh` sert le global **et** le kit projet : dépôt simple ou workspace (`.claude/workspace.json`),
tests liés par paquet, sauté = échec, migrations, alignement Expo, tests verrouillés (tdd.sh), zones, verrou + file d'attente.
`bash tests/gate-test.sh [chemin du gate]` le vérifie (lanceurs simulés). La CI (`.github/workflows/ci.yml`) lance : syntaxe,
installation dans un HOME vierge **puis idempotence** (2ᵉ installation = aucun fichier modifié), refus hors dépôt, tests du gate
(global et copie projet), génération du kit.

## Par projet — kit auto-suffisant commité dans le dépôt

Dans Claude Code, ouvre le projet et tape **`/init-project`** (ou `bash ~/.claude/scripts/init-project.sh <chemin>`).
Ça **stampe un `.claude/` complet dans le dépôt** : agents (10), skills **taillés à la stack détectée**,
hooks, `scripts/setup-cloud.sh`, `settings.json`, commandes, `guard-rules.tsv`, `PROJECT_STATE/CONTEXT`
(avec le **tier**), `CLAUDE.md`. Commit-le : il fonctionne ensuite **en local ET en cloud**.

- **Rafraîchir** un dépôt quand le global évolue : `~/.claude/scripts/init-project.sh --sync <chemin>`
  (met à jour les fichiers du kit **gérés**, **préserve** ceux personnalisés par le projet + PROJECT_*,
  CLAUDE.md et guard-rules ; `--sync --force` pour tout réécrire).
- **Cloud** : `setup-cloud.sh` (déclenché par le hook SessionStart quand `CLAUDE_CODE_REMOTE=true`)
  installe l'outillage (pnpm/npm, jq, ffmpeg, Chromium déjà présent, client DB si besoin) + `pnpm install`.

## Topologies (`init-project.sh`)

| Topologie | Détection | Où va le kit | Git / cloud |
|---|---|---|---|
| **single** | le dossier a un `.git` | racine du dépôt | commit du `.claude/` ; marche en cloud |
| **monorepo** | `pnpm-workspace.yaml`, `apps/` ou `packages/` | racine du dépôt | idem single |
| **workspace** | dossier SANS `.git` avec ≥1 dépôt git enfant ou petit-enfant | racine du workspace + `workspace.json` | racine **non commitable** (local) ; cloud via `--per-repo` |

```bash
~/.claude/scripts/init-project.sh --detect ~/projects/mon-ws        # simulation : topologie, dépôts, stack, tier (n'écrit rien)
~/.claude/scripts/init-project.sh ~/projects/mon-ws                 # workspace : kit complet à la racine (local)
~/.claude/scripts/init-project.sh --per-repo ~/projects/mon-ws      # + kit léger dans chaque dépôt (puis commit DANS chaque dépôt)
~/.claude/scripts/init-project.sh --sync [--per-repo] ~/projects/mon-ws   # rafraîchit (personnalisations préservées)
~/.claude/scripts/init-project.sh --here ~/projects/repo/sous-dossier     # rare : forcer un kit dans un sous-dossier
```
- **Workspace** : le gate lit `.claude/workspace.json` (liste éditable ; retire la ligne `"managed-by"` pour la protéger des `--sync`) et lance, par dépôt modifié, Pest/PHPUnit (Laravel) ou vitest/jest (si présent dans `package.json`). `vendor/` ou `node_modules/` absent → message « tests non lancés : … install requis », non bloquant ; un test qui échoue ou saute reste bloquant.
- **Kit léger `--per-repo`** : hooks (guard, gate, session-start) + `settings.json` + `guard-rules.tsv` adaptées à la stack du dépôt + `CLAUDE.md` court + `setup-cloud.sh`. **Pas** d'agents/skills/commands dans les dépôts enfants : une session cloud qui ne clone qu'un dépôt a les garde-fous et le gate, pas l'orchestration complète. Pour l'orchestration complète en cloud, il faut un dépôt unique (monorepo) contenant le kit.
- **Limite** : en local, ouvre Claude Code À LA RACINE du workspace (là où est le kit complet) ; dans un dépôt enfant, seul le kit léger (s'il existe) + le global s'appliquent.
- **Sous-dossier d'un dépôt** : le script refuse (il indique la racine du dépôt à utiliser) ; `--here` pour forcer.
- Le kit de `single`/`monorepo` porte une copie du gate global (v5.4) et `setup-cloud.sh` ; les versions multi-dépôts/multi-manifeste ne sont posées qu'en workspace et par `--per-repo`.

## Commandes (`~/.claude/commands/`, dossier `commands/` du dépôt)

`/feature` · `/retrospective` · `/init-project` (écrites par l'installeur) et `/audit` · `/deploy` · `/fix` · `/guard` ·
`/refactor` · `/review` · `/spec` · `/status` · `/test` (copiées depuis `commands/`).

## Fichiers de référence (stampés par `/init-project`)

Une information n'a qu'une place ; ces trois fichiers ne sont jamais écrasés s'ils existent.
- **`CLAUDE.md`** (~80 lignes, chargé à chaque tour) : stack, commandes, conventions, invariants, règle « Git — signature ».
- **`PROJECT_CONTEXT.md`** (référence stable, 15 sections) : `tier_domaine` / `tier_codebase` en tête, § 0 = mode d'emploi pour
  l'assistant (quoi lire selon la tâche, comment écrire). Se lit **par section** (`grep -n '^## '` puis Read offset/limit) ;
  le hook `guard-read.sh` refuse la lecture intégrale au-delà de 300 lignes.
- **`PROJECT_STATE.md`** (avancement) : objectif courant, reprise, actif, bloquants, queue, décisions récentes, fait.
  Injecté au démarrage (4 000 premiers caractères) ; l'assistant le met à jour après chaque changement significatif.

## Agents (10, `~/.claude/agents/`)

architect (opus, lecture seule, complexe/critique) · **database** · frontend · backend (zones en parallèle) ·
tester (RED indépendant, critique) · reviewer (contexte propre, constats) · devops · e2e-tester · regression-checker
(contrat / legacy) · ux-reviewer. Plus de `isolation: worktree` (voyait l'ancien commit,
pas le non-commité ni node_modules/.env). Tous portent le **Protocole de jugement** (challenge → propose → exécute).

## Skills (`~/.claude/skills/`)

Génériques : ui-ux · playwright · ffmpeg · performance · react-ts · vue3 · nextjs · laravel · fastapi · nitro · hono ·
drizzle · monorepo · mcp-server · temporal · nginx · testing · security · admin-surface-securisee.
Mobile : **react-native · mobile-security · mobile-offline-sync · mobile-testing**.
Autres (dossier `skills/` du dépôt, copiés par l'installeur) : landing-design · universal-website-engine · motion-video · seo-technique · redaction-marketing · geo-et-visibilite-ia · pentest-mes-apps (lecture seule par défaut).
Les skills `react-native` et `mobile-*` vivent aussi dans `skills/` : l'installeur ne les écrit plus lui-même.
`init-project` n'en copie dans le dépôt que les pertinents à la stack.

## Le cerveau : PROTOCOLE ORCHESTRATION V5 (CLAUDE.md global, bloc v5.4)

S'applique **par défaut à toute demande** — rien à taper :
1. **Classer par taille** : triviale → direct ; petite/moyenne → le thread principal écrit ; grande à zones
   indépendantes → contrat + agents parallèles par zone.
2. **Tier** (`tier_domaine` × `tier_codebase`, injecté au démarrage) : décide quels agents interviennent (tableau) ;
   auto-escalade critique si auth/paiement/PII/nouveau modèle. Legacy = plan par étapes, pas de modification en masse.
3. **Skills de la stack lus avant de coder** (thread principal comme agents).
4. **TDD vérifié** : critères Given/When/Then → `tdd.sh red` (test verrouillé) → code → `tdd.sh done`.
5. **Gates mécaniques** en fin d'agent et en fin de tour : tests liés, formatage, migrations, verrous, zones.
6. **reviewer indépendant** sur le diff + critères (constats ; 2ᵉ passage seulement en complexe/critique).
7. **Finale** : mesure (`metrics-report.sh`) + **boucle d'apprentissage** (propositions inline, tu choisis ;
   guard-rules testées avant activation ; patterns cross-projets → skill global, backup avant écriture).

Commandes : `/feature` (raccourci explicite) · `/retrospective` (analyse ISSUES.log) · `/status` · `/audit-rules` · `/guard` · `/setup`.

## Garde-fous & cohabitation

`.claude/guard-rules.tsv` (source unique) vérifié par un hook PreToolUse qui **bloque avant écriture**.
Cohabitation dépôt ↔ global : agents par précédence (projet gagne), settings fusionnés, et **les hooks du
dépôt se retirent en local si le global est actif** (zéro double contrôle) ; en cloud seuls ceux du dépôt tournent.

## Tiers

`tier_domaine` : lean · standard · complexe · critique (sensibilité : paiement/auth/PII/multi-tenant).
`tier_codebase` : nouveau · actif · legacy. Proposés automatiquement par `init-project`, à confirmer/corriger
dans PROJECT_CONTEXT — ils pilotent l'intensité, pas le fait de sauter des agents.

## Rollback

`install-claude-system.sh` sauvegarde dans `~/.claude/backup-v5-<horodatage>/`. Les kits projet sont dans git.
