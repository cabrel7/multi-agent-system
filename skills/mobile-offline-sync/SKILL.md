---
managed-by: claude-system-v5
name: mobile-offline-sync
description: Utiliser pour le mode hors-ligne d'une app React Native / Expo — cache local, file d'actions en attente, synchronisation, résolution de conflits, idempotence, état réseau. À lire avant d'écrire du code de persistance ou de synchronisation mobile.
---

# Hors-ligne et synchronisation (React Native / Expo)

> Le réseau mobile est lent, coupé, intermittent. Concevoir « hors-ligne d'abord » AVANT d'écrire l'écran :
> sinon on ajoute des rustines. Sécurité des données stockées → `mobile-security`.

## Choisir le niveau (le plus simple qui suffit)
1. **Lecture en cache** (pas d'écriture hors-ligne) : TanStack Query + persistance (`persistQueryClient` avec
   AsyncStorage/MMKV), `staleTime` et `gcTime` explicites. Suffisant pour de la consultation.
2. **Écritures différées** : file d'actions persistée, rejouée au retour du réseau (mutations en pause de TanStack Query
   ou file maison). Pour des actions simples et indépendantes.
3. **Base locale synchronisée** (SQLite/`expo-sqlite`, WatermelonDB, ou moteur de sync) : seulement si on édite
   beaucoup de données hors-ligne avec relations. Coût élevé — ne pas commencer ici par réflexe.

## État réseau
- `@react-native-community/netinfo` : distinguer « connecté » de « internet joignable » (`isInternetReachable`).
- Ne bloque pas l'interface sur l'état réseau : montre un bandeau discret, désactive seulement ce qui exige le réseau.
- Une requête qui échoue réessaie avec délai exponentiel + gigue, nombre borné ; erreur claire avec bouton « Réessayer ».

## File d'actions (écritures)
- Chaque action = `{ id (UUID client), type, payload, createdAt, tentatives }`, persistée AVANT l'envoi.
- **Idempotence** : l'`id` client est envoyé (clé d'idempotence) ; le serveur ignore un rejeu déjà traité.
  Sans cela, un retry après coupure crée un doublon (double paiement, double commande).
- Ordre : conserver l'ordre par entité ; actions indépendantes rejouables en parallèle borné.
- Échec définitif (4xx de validation) : sors l'action de la file, conserve-la dans « à corriger », informe l'utilisateur.
  Échec temporaire (réseau, 5xx) : garde et réessaie.
- Reprise après kill de l'app : la file est relue au démarrage ; aucune action en mémoire seulement.

## Conflits
Décider PAR TYPE DE DONNÉE, par écrit dans `PROJECT_CONTEXT.md` :
- Dernier écrivain gagne (champs simples, `updatedAt` serveur faisant foi — jamais l'horloge du téléphone).
- Fusion par champ (deux modifications de champs différents).
- Conflit montré à l'utilisateur (données à valeur : montants, statuts).
- Données monétaires/stock : le serveur reste la source de vérité, le client propose, le serveur tranche (version/ETag,
  `If-Match` ou numéro de révision → 409 en cas de conflit).

## Synchronisation
- Pull incrémental : `?since=<curseur serveur>` (curseur opaque), pas « tout retélécharger ».
- Suppressions : marqueur de suppression (tombstone) côté serveur, sinon l'appareil ne sait jamais qu'un élément a disparu.
- Déclencheurs : démarrage, retour au premier plan, retour du réseau, action utilisateur. Tâche d'arrière-plan
  (`expo-background-task`) en complément seulement, jamais comme seule voie.
- Migrations de schéma local versionnées ; app mise à jour = migration avant le premier accès.
- Déconnexion / changement de compte : purger base locale ET file d'actions.

## Interface
- Mise à jour optimiste (afficher tout de suite) avec retour arrière lisible si le serveur refuse.
- Indiquer l'état de chaque élément : synchronisé / en attente / en erreur. Ne jamais faire croire qu'une action en
  attente est confirmée (paiement : « en attente de confirmation »).

## Anti-patterns
Écriture sans clé d'idempotence · horloge du téléphone comme référence · file en mémoire seulement · tout retélécharger
à chaque ouverture · base locale « au cas où » sans besoin · jeton ou donnée sensible en cache non chiffré · pas de purge à la déconnexion.
