---
managed-by: claude-system-v5
name: temporal
description: Utiliser pour des workflows durables Temporal (TypeScript/autres) — séparation workflow (déterministe) / activities (effets de bord), idempotence, timeouts et retries, signaux/queries, limites (durée, itérations), rejeu. Lire avant tout code d'orchestration longue durée.
---

# Temporal (workflows durables)

## Règle d'or : workflow déterministe ≠ activity
- **Workflow** : orchestration PURE et déterministe. Interdits : `Date.now()`, `Math.random()`, accès réseau/DB direct, I/O. (Le rejeu doit redonner le même résultat.)
- **Activity** : tout effet de bord (appel modèle, DB, API, fichier). C'est là que vivent réseau et aléa.

## Fiabilité
- Chaque activity : `startToCloseTimeout` + `retry policy` (backoff, maxAttempts). Pas de retry infini.
- **Idempotence** des activities (une relance ne double pas un paiement/une écriture).
- Limites de workflow : durée max, nombre d'itérations/étapes, profondeur — pour éviter les boucles coûteuses.

## Interaction
- **Signals** (entrée asynchrone : approbation humaine, annulation), **Queries** (lecture d'état, sans effet de bord).
- Versionnement des workflows (`patched`/versioning) pour ne pas casser les runs en cours.

## Anti-patterns interdits
Aléa/temps/IO dans un workflow · activity non idempotente · retry sans limite · workflow sans timeout global · changer un workflow sans versionnement (casse les runs en cours).
