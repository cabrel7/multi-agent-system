Agis comme TESTER. Génère les tests pour : $ARGUMENTS

Lis d'abord ~/.claude/skills/testing/SKILL.md.

Pour chaque unité, couvre obligatoirement :
- Happy path : comportement normal attendu
- Edge cases : valeurs limites (0, max, vide, null), types inattendus
- Error cases : inputs invalides, erreurs réseau, permissions insuffisantes

Standards :
- Nommage : describe("[composant]") + it("should [résultat] when [condition]")
- Mocks : isoler toutes les dépendances externes
- Assertions : comportement observable, pas implémentation interne

Utilise le framework de test déjà présent dans le projet.
