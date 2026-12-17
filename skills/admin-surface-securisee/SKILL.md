---
managed-by: claude-system-v5
name: admin-surface-securisee
description: Utiliser pour concevoir ou relire une surface d'administration (back-office) ou toute écriture sensible — hôte séparé, session courte, réauthentification, journal en ajout seul, idempotence, visibilité centralisée, réponses à liste blanche.
---

# Surface d'administration sûre (générique)

Patterns, pas une stack : à adapter à Laravel, Nitro, Next ou FastAPI. Les cas du projet Brandself sont donnés comme EXEMPLES.

## 1. Séparation
- Hôte (ou préfixe) dédié ; toute route admin non reconnue répond 404 uniforme. L'admin ne sert aucun contenu public et réciproquement.
- Session distincte, durée absolue courte ; connexion par un facteur fort (code à usage unique, passkey). Aucune impersonation.
- Le code sécurité reste lisible : un module de décision d'hôte unique, testé, que nginx/le proxy double.

## 2. Autorisation
- Garde appelée en PREMIER dans chaque handler (rôle exigé, compte non suspendu), testée par un test STRUCTUREL qui parcourt les routes du dossier admin et échoue si une route n'est pas déclarée dans un contrat explicite.

## 3. Écritures sensibles
- Motif obligatoire (borné), réauthentification fraîche (code lié à la cible, tentatives limitées, usage unique consommé dans la transaction de l'action), clé d'idempotence (rejeu = même réponse, corps différent = 409).
- Le type du service rend la réauthentification impossible à omettre (dépendance obligatoire, jamais `deps.reauth?`).
- Une transaction : état + ligne de journal ; si le journal échoue, rien ne change.

## 4. Journal d'audit
- Table en ajout seul (déclencheur qui refuse UPDATE/DELETE/TRUNCATE), chaîne de hachage vérifiable, FK RESTRICT vers l'auteur.
- Garde de valeurs à l'écriture : pas d'e-mail, de téléphone ni de secret ; valeurs courtes.

## 5. Données exposées
- Chaque schéma de réponse est strict (liste blanche) ; une clé sensible n'est tolérée que par exception NOMMÉE et justifiée, vérifiée par test.
- Visibilité : un prédicat central (publié, non bloqué, titulaire actif) pour pages, API, fichiers, sitemap, caches. Cache de proxy : éviction à la suspension ; 404 jamais mis en cache `immutable`.

## 6. Configuration d'exploitation
- Registre de réglages typé ; chaque réglage de sécurité a un repli FERMÉ (lecture impossible = restrictif) et la lecture ne lève jamais.
- Versions de configuration (plans, prix, prompts) immuables, avec aperçu d'impact à acquitter, retour arrière, activation programmée ; une grille de prix se valide avant production.
- Valeur affichée vs facturée : le client renvoie le prix vu, le serveur compare et répond 409 si changé.

## 7. Tests à exiger
Réauth manquante / d'une autre cible ; rejeu et conflit d'idempotence ; journal en panne = aucune modification ; UPDATE/DELETE du journal = refus base ; 404 uniforme sans session ; visibilité sur toutes les surfaces ; concurrence (activations simultanées).

## Exemples (Brandself, à titre d'illustration)
- `DepsEcritureReauth` rend la réauth obligatoire pour suspendre/supprimer ; `journal_admin` en chaîne de hachage ; `sqlVitrinePublique` unique ; `reglages` avec repli fermé ; `prixAffiche` + `PRIX_CHANGE` ; contrat `CONTRAT` de routes admin + test de confidentialité.
