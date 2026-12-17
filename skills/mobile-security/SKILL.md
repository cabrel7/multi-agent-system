---
managed-by: claude-system-v5
name: mobile-security
description: Utiliser pour la sécurité d'une app React Native / Expo — profil MASVS selon le tier, secrets et EXPO_PUBLIC_, stockage (secure-store), authentification PKCE, deep links, réseau et épinglage, journaux, données personnelles. À lire avant tout code d'auth, de stockage ou d'appel réseau mobile.
---

# Sécurité mobile (React Native / Expo)

> Règle n°1 : **l'app est entre les mains de l'attaquant.** Tout ce qui est dans le bundle est lisible,
> toute vérification faite seulement dans l'app est contournable. Les autorisations se décident **côté serveur**.
> Référentiel : OWASP MASVS (exigences) et MASTG (tests), profils L1 / L2 / R. Côté serveur : skills
> `security` et `admin-surface-securisee`.

## Niveau selon le tier du projet
| tier_domaine | Profil | En plus du socle |
|---|---|---|
| lean / standard | MASVS **L1** | socle ci-dessous |
| complexe (multi-tenant, données perso) | L1 + éléments **L2** | biométrie pour les actions sensibles · contenu masqué dans le sélecteur d'apps · journaux sans données perso |
| critique (paiement, finance, santé) | **L2** (+ **R** si fraude probable) | épinglage de certificat avec rotation · réauthentification forte avant toute opération financière · détection root/jailbreak comme signal (jamais seule défense) · pas de capture d'écran sur les écrans sensibles |

## Socle (tous les tiers)

### Secrets
- **Aucun secret dans l'app.** `EXPO_PUBLIC_*` est inclus **en clair** dans le bundle : seulement des valeurs
  publiques (URL d'API, clé publiable). Un secret (clé privée d'une API tierce, clé secrète de paiement,
  « service role ») reste sur le serveur : l'app appelle TON API, qui appelle le tiers. Un garde-fou bloque
  `EXPO_PUBLIC_*SECRET|PRIVATE|PASSWORD|SERVICE_ROLE`.
- `app.json` et `eas.json` sont versionnés : aucun secret dedans. Secrets de build → variables d'environnement
  EAS en visibilité « secret ».

### Stockage local
| Donnée | Où |
|---|---|
| Jetons d'accès et de rafraîchissement, identifiants, clés | `expo-secure-store` (Keychain iOS / Keystore Android) |
| Préférences, cache non sensible | AsyncStorage, MMKV, SQLite |
| Données perso volumineuses hors ligne | SQLite chiffré si tier ≥ complexe, sinon minimiser |
- **Jamais de jeton dans AsyncStorage** (non chiffré) — un garde-fou bloque ce motif.
- Ne persiste pas un store entier (Redux, Zustand) qui contient des jetons ou des données perso.
- Déconnexion = effacer secure-store, les caches et la file hors ligne de l'utilisateur.

### Authentification
- OAuth 2 / OpenID Connect avec **PKCE** (`expo-auth-session`) dans le navigateur système — jamais de
  WebView pour saisir le mot de passe d'un tiers.
- Jeton d'accès court + jeton de rafraîchissement à rotation, révocable côté serveur. Rafraîchissement
  centralisé dans le client HTTP (une seule requête de rafraîchissement à la fois).
- Biométrie (`expo-local-authentication`) = **déverrouillage local** d'un secret déjà stocké, jamais une
  preuve d'identité envoyée au serveur.

### Deep links
- **Aucun jeton ni donnée sensible dans un lien.** Préfère les universal links (iOS) / app links (Android),
  vérifiés par domaine, aux schémas personnalisés (`monapp://`) qu'une autre app peut revendiquer.
- Chaque paramètre reçu par lien est une entrée non fiable : validé ; une action sensible ouverte par lien
  demande une confirmation.

### Réseau
- HTTPS uniquement. iOS (ATS) et Android bloquent le trafic en clair par défaut : n'ajoute aucune exception
  (`NSAllowsArbitraryLoads`, `usesCleartextTraffic`) hors développement local.
- Délais d'expiration explicites ; aucun corps de requête ou de réponse contenant des données perso dans les logs.
- Épinglage (tier critique) : au moins deux empreintes, dont celle du prochain certificat — sinon l'app
  cesse de fonctionner à l'expiration.

### Journaux, rapports de crash, analytics
- Aucun jeton, mot de passe, numéro de carte ni donnée de santé dans les logs, Sentry ou l'analytics
  (filtre côté SDK, `beforeSend`).
- Pas de `console.log` dans les builds de production.

### Données personnelles
Minimisation (ne collecte que le nécessaire) · consentement explicite pour la localisation, les contacts et
le suivi · suppression du compte possible depuis l'app (exigée par l'App Store et Google Play quand l'app
permet de créer un compte).

## Checklist de revue (diff mobile)
- [ ] aucune valeur sensible dans `EXPO_PUBLIC_*`, `app.json`, `eas.json` ou le code
- [ ] jetons uniquement dans secure-store, effacés à la déconnexion
- [ ] chaque action autorisée côté serveur (pas seulement un bouton masqué)
- [ ] deep links sans secret, paramètres validés
- [ ] aucun trafic en clair ni exception ATS / cleartext hors développement
- [ ] logs, crash et analytics sans données perso
- [ ] tier critique : épinglage avec rotation, réauthentification avant opération financière
