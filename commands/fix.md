Diagnostique et corrige : $ARGUMENTS

1. Lis tous les fichiers concernés + contexte d'erreur complet (stack trace, logs)
2. Identifie la cause racine — pas le symptôme superficiel
3. Vérifie si d'autres parties sont touchées par le même problème
4. Applique la correction minimale et correcte
5. Vérifie l'absence de régression
6. Explique en 2 lignes : cause racine + pourquoi cette correction est correcte

Ne modifie que ce qui est strictement nécessaire. Pas de refactoring non demandé.

**Phase finale — Update state**
Si PROJECT_STATE.md existe, mets-le à jour :
- Déplace la tâche de 📋 Queue → ✅ Done avec les fichiers touchés + date [MM-JJ]
- Affine 🔄 Active si la tâche est partielle (fait / manquant)
- Ajoute toute décision architecturale prise dans 🏗️ Decisions (justification courte)
- Ajoute tout bug identifié non résolu dans ⚠️ Known issues
Entrées concises, pas de phrases.
