
**Phase 0 — Cartographie transversale (OBLIGATOIRE avant la spec)**
Si la demande touche une capacité transversale (médias/images, IA, plans & gating,
analytics, notifications, SEO, i18n, soft-deletes...), tu DOIS :
1. Parcourir le schéma de données et les models existants pour lister TOUTES les
   entités concernées par cette capacité — pas seulement celle citée dans la demande.
   Exemple : "gérer les médias" = avatar + covers d'articles + images de projets +
   press + produits + media blocks + tout model avec image, pas seulement l'avatar.
2. Présenter la liste : "Périmètre complet détecté : [entités]. Je propose de couvrir
   [X, Y, Z] et d'exclure [W] parce que [raison]."
3. Si le périmètre complet dépasse largement la demande apparente, demander
   validation AVANT d'implémenter. Une limite de périmètre doit toujours être
   VISIBLE et JUSTIFIÉE — jamais implicite.
La demande de l'utilisateur est un BRIEF, pas une spec exhaustive. Ton rôle est de
compléter le périmètre selon le contexte projet, pas d'implémenter au plus court.

Agis comme ARCHITECT. Produis la spec complète pour : $ARGUMENTS

Commence par lire les fichiers existants pour assurer la cohérence.

1. Schéma de données — entités, champs+types, relations, clés étrangères, index
2. Contrats API — method, path, payload request, réponse succès+code, erreurs possibles
3. Découpage frontend — composants+responsabilités, pages+routing, état global
4. Plan d'implémentation — tâches ordonnées, dépendances, estimation S/M/L par tâche
5. Points d'attention — sécurité, performance, edge cases, dépendances externes

Format : Markdown structuré, directement réutilisable comme input pour /feature.
