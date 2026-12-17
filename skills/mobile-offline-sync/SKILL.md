---
managed-by: claude-system-v5
name: mobile-offline-sync
description: Utiliser dès qu'une app mobile lit ou modifie des données qui doivent survivre à une perte de réseau — cache hors ligne, file d'opérations persistée (outbox), idempotence, nouvelles tentatives avec backoff, conflits, reprise après interruption. Essentiel sur réseau instable.
---

# Hors ligne et synchronisation (offline-first)

> Objectif : une action de l'utilisateur n'est **jamais perdue** et **jamais appliquée deux fois** — même si
> le réseau tombe au milieu, si l'app est tuée, ou si la requête est rejouée.
> Selon le tier : lean = lecture hors ligne + messages clairs · standard et plus = file d'opérations complète
> ci-dessous · critique (argent, stock, réservation) = jamais de fusion automatique d'une opération.

## 1. Lecture hors ligne
- TanStack Query avec cache persisté (persister AsyncStorage, ou SQLite) ; `onlineManager` relié à
  `@react-native-community/netinfo`.
- Affiche la donnée en cache **avec son âge** (« mis à jour il y a 2 h ») plutôt qu'un écran vide.
- Données volumineuses : SQLite (`expo-sqlite`), pas un gros JSON dans AsyncStorage.

## 2. Écritures : la file d'opérations (outbox)
Chaque écriture devient une **opération persistée avant tout envoi** :
```ts
type PendingOp = {
  id: string              // UUID généré sur l'appareil = clé d'idempotence
  type: string            // 'createOrder' | 'updateProfile' | …
  payload: unknown
  createdAt: string
  attempts: number
  status: 'pending' | 'sending' | 'failed' | 'conflict'
  lastError?: string
}
```
1. L'interface enregistre l'opération (SQLite ou MMKV) puis affiche l'état **« en attente »** — optimiste mais visible.
2. Un seul worker envoie les opérations **dans l'ordre** ; une opération dépendante attend la précédente.
3. Succès → opération supprimée, cache mis à jour avec la réponse du serveur (source de vérité).
4. Erreur réseau, 5xx ou délai dépassé → nouvelle tentative avec **backoff exponentiel + jitter**
   (1 s, 2 s, 4 s… plafond 5 min), relancée aussi au retour du réseau et au retour au premier plan.
5. Erreur 4xx (validation, droits) → **aucune nouvelle tentative** : statut `failed`, message à
   l'utilisateur, action proposée (corriger ou annuler).

## 3. Idempotence (côté serveur — obligatoire)
- Le client envoie `Idempotency-Key: <op.id>` (ou l'identifiant client de l'entité).
- Le serveur garde la clé et la réponse : même clé rejouée → **même réponse, aucun effet en double** ;
  même clé avec un corps différent → 409.
- Création : identifiant généré sur l'appareil (UUID v7) accepté par le serveur → rejouer ne crée pas de doublon.

## 4. Conflits
- Chaque entité porte une `version` (ou un `updatedAt` du serveur) ; une mise à jour dit « je modifie la version N ».
- Version dépassée → 409 avec l'état actuel. Stratégie choisie **par type de donnée** et écrite dans PROJECT_CONTEXT :
  - préférences, brouillons : la dernière écriture gagne ;
  - champs indépendants : fusion champ par champ ;
  - **argent, stock, réservation** : jamais de fusion automatique → statut `conflict`, l'utilisateur ou le serveur tranche.

## 5. Robustesse
- Double tap : une seule opération (bouton désactivé pendant l'enregistrement + clé unique).
- App tuée pendant un envoi : au redémarrage, les opérations `sending` repassent `pending` (le serveur
  dédoublonne grâce à la clé).
- Déconnexion : purge de la file de l'utilisateur, ou envoi forcé s'il le confirme.
- Arrière-plan : `expo-background-task` peut aider à vider la file, sans horaire garanti — l'envoi principal
  se fait app ouverte.

## 6. Tests (voir `mobile-testing`)
TDD sur la file (logique pure) : opération persistée avant envoi · nouvelle tentative sur 5xx et délai
dépassé, jamais sur 4xx · ordre respecté · réponse 409 → statut `conflict`. Côté serveur : rejouer la même
clé = un seul effet, prouvé contre la vraie base de test (pas avec un mock du repository).
