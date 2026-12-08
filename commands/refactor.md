Agis comme REVIEWER puis FRONTEND/BACKEND. Refactorise : $ARGUMENTS

Objectifs par ordre de priorité :
1. Lisibilité : nommage explicite, fonctions courtes (<20 lignes), commentaires sur le pourquoi
2. DRY : extraire la duplication en abstractions nommées
3. Architecture : aligner sur les patterns existants du projet
4. Types : renforcer le typage TypeScript, éliminer les any
5. Performance : uniquement les optimisations mesurables et justifiées

Contraintes :
- Zéro régression fonctionnelle
- Un commit par responsabilité distincte (Conventional Commits)
- Commentaire inline sur chaque décision non évidente

Liste les changements prévus et leur justification avant de commencer.

**Phase finale — Update state**
Si PROJECT_STATE.md existe, mets-le à jour :
- Déplace la tâche de 📋 Queue → ✅ Done avec les fichiers touchés + date [MM-JJ]
- Affine 🔄 Active si la tâche est partielle (fait / manquant)
- Ajoute toute décision architecturale prise dans 🏗️ Decisions (justification courte)
- Ajoute tout bug identifié non résolu dans ⚠️ Known issues
Entrées concises, pas de phrases.
