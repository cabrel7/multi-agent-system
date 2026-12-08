# Système multi-agent Claude Code — v5.3

Config d'un système de dev multi-agent pour Claude Code : agents spécialisés, skills, garde-fous
mécaniques, tiers de rigueur, cycle TDD adapté, boucle d'apprentissage — **et des kits de projet
auto-suffisants qui marchent aussi en session cloud** (où `~/.claude` n'existe pas).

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
- Le kit de `single`/`monorepo` garde le gate et `setup-cloud.sh` de la v5.2 (compat stricte) ; les versions multi-dépôts/multi-manifeste ne sont posées qu'en workspace et par `--per-repo`.

## Agents (10, `~/.claude/agents/`)

architect (opus, lecture seule) · **database** · frontend · backend · tester · reviewer · devops ·
e2e-tester · regression-checker · ux-reviewer. Plus de `isolation: worktree` (voyait l'ancien commit,
pas le non-commité ni node_modules/.env). Tous portent le **Protocole de jugement** (challenge → propose → exécute).

## Skills (19, `~/.claude/skills/`)

ui-ux · playwright · ffmpeg · performance · react-ts · vue3 · nextjs · react-native · laravel · fastapi ·
nitro · **hono** · **drizzle** · **monorepo** · **mcp-server** · **temporal** · nginx · testing · security.
`init-project` n'en copie dans le dépôt que les pertinents à la stack.

## Le cerveau : PROTOCOLE ORCHESTRATION V5 (CLAUDE.md global)

S'applique **par défaut à toute demande** — rien à taper :
1. **Classification** : triviale → chemin rapide (exécution directe, pas de pipeline) ; feature → pipeline.
2. **Tier** (`tier_domaine` × `tier_codebase` dans PROJECT_CONTEXT) : calibre effort/sévérité/modèle,
   ne saute pas d'étapes. Auto-escalation si auth/paiement/PII. Legacy = modifs massives interdites par défaut (plan par étapes).
3. **Skills chargés avant de coder** (pas « à la demande »).
4. **Cycle adapté** : backend/logique = **TDD** (RED→GREEN→refactor, max 3 cycles sinon escalade architect) ;
   UI = injection d'exemples existants + contract/types + ux-reviewer (pas de test-first).
5. **reviewer sur le diff** ; **regression-checker** sur tout le dépôt ; e2e pour l'intégration.
6. **Finale** : mesure temps/tokens par phase + **boucle d'apprentissage** (propositions inline, tu choisis ;
   guard-rules testées avant activation ; patterns cross-projets → skill global via `~/.claude/global-issues.log`, backup avant écriture).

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
