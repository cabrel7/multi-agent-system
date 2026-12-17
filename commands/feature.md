---
managed-by: claude-system-v5
description: Orchestration explicite d'une feature de bout en bout (le même protocole s'applique de toute façon par défaut)
---
Implémente de bout en bout : $ARGUMENTS

Applique le PROTOCOLE ORCHESTRATION V5 (v5.4) du CLAUDE.md global :
1. Classe : triviale → direct · petite/moyenne (une zone, ~10 fichiers au plus) → TU écris · grande à zones
   indépendantes → contrat figé + agents en parallèle, un par zone (`.claude/state/zones.tsv`).
   Tier injecté au démarrage ; auto-escalade critique si auth / paiement / données perso / nouveau modèle de données.
2. Critères Given/When/Then : toi en lean/standard ; **architect** en complexe/critique (avec les zones si parallèle).
3. Skills de la stack lus AVANT de coder (toi comme les agents).
4. TDD vérifié : tests RED par critère → `bash .claude/scripts/tdd.sh red <tests>` (**tester** en critique) → code →
   `tdd.sh done`. Mocks hors critère seulement. Test à changer = validation humaine (`tdd.sh unlock`).
5. Le gate tourne seul (fin d'agent et fin de tour) : tests liés, formatage, migrations, verrous, zones.
6. **reviewer** (contexte propre) sur le diff + les critères → tu corriges ; 2ᵉ passage seulement en complexe/critique.
   e2e / ux-reviewer seulement si l'UI change (standard+) · regression-checker seulement si un contrat change ou
   si le codebase est legacy.
7. Finale : `bash ~/.claude/scripts/metrics-report.sh` (mesure) + ISSUES.log → propositions inline, tu choisis.
Mets à jour PROJECT_STATE.md. Livrable : fichiers + sortie brute (`tdd.sh done`, gate) + résumé 3 lignes.
