---
managed-by: claude-system-v5
name: mobile-security
description: Utiliser pour la sécurité d'une app React Native / Expo — stockage des jetons, secrets et variables EXPO_PUBLIC_, TLS, deep links, authentification, données sensibles, build et OTA. À lire avant tout code d'auth, de stockage ou d'appel réseau mobile.
---

# Sécurité mobile (React Native / Expo)

> Complète `security` (web/API) et `react-native`. Principe : l'app est un client NON FIABLE — tout ce qu'elle
> contient (JS, variables, assets) est lisible par l'utilisateur ; la décision de sécurité vit côté serveur.

## Secrets et configuration
- Toute variable `EXPO_PUBLIC_*` est incluse EN CLAIR dans le bundle. Jamais de clé secrète, service-role,
  mot de passe ou clé privée dedans : l'app appelle TON API, qui détient le secret.
- Une clé « publique » (analytics, carte) se restreint côté fournisseur (identifiant d'app, quotas).
- Aucun secret en dur dans `app.json` / `app.config.*` ; secrets de build = secrets EAS (`eas secret`), jamais commités.

## Stockage
| Donnée | Où |
|---|---|
| Jeton d'accès / refresh, clé de chiffrement | `expo-secure-store` (Keychain iOS / Keystore Android) |
| Préférences, cache non sensible | `AsyncStorage` / MMKV |
| Données sensibles volumineuses (base locale) | base chiffrée (SQLCipher) dont la clé est dans `expo-secure-store` |
- JAMAIS de jeton dans `AsyncStorage`, les logs, les URL, les analytics ou les rapports de crash.
- Déconnexion = effacer jetons + caches utilisateur + invalider le refresh côté serveur.
- Pas de données sensibles dans les captures d'écran du sélecteur d'apps (écran masqué si nécessaire).

## Réseau
- HTTPS partout ; `http://` interdit hors localhost (iOS ATS et Android bloquent le trafic en clair, ne désactive pas).
- Données très sensibles (paiement, santé) : épinglage de certificat, avec plan de rotation (sinon l'app casse à l'expiration).
- Délais d'expiration et nouvelle tentative bornés ; jamais de `rejectUnauthorized: false` / vérif TLS désactivée.
- Le serveur revalide TOUT : autorisations, montants, prix, droits. Le client n'est qu'un confort d'interface.

## Authentification
- Flux OAuth/OIDC avec PKCE via navigateur système (`expo-auth-session`) ; pas de WebView embarquée pour se connecter.
- Jeton d'accès à courte durée + refresh avec rotation ; refresh invalidé à la déconnexion et sur réutilisation.
- Biométrie (`expo-local-authentication`) = verrouillage local de l'accès au jeton, pas une authentification serveur.
- Pas de mot de passe stocké ; « se souvenir de moi » = refresh dans SecureStore.

## Liens profonds et entrées
- Un deep link / universal link est une ENTRÉE non fiable : valide route et paramètres (zod), jamais d'action
  sensible (paiement, suppression) déclenchée sans confirmation et session valide.
- Universal links / App Links (domaine vérifié) plutôt qu'un schéma personnalisé pour les flux sensibles.
- WebView : liste blanche d'origines, `javaScriptEnabled` seulement si nécessaire, pas de pont natif exposé à des pages tierces.

## Build, distribution, OTA
- `ios/` et `android/` générés par `expo prebuild` (CNG) : ne les modifie pas à la main, passe par `app.config` / config plugin.
- Android : `allowBackup=false` si l'app stocke des données sensibles ; obfuscation/Hermes activés en release.
- Mises à jour OTA : canal de production protégé (validation humaine), jamais de code distant arbitraire.
- Journaux : aucun jeton ni donnée personnelle ; niveau de log réduit en release.

## Checklist de revue
1. Aucun secret dans le bundle ni `EXPO_PUBLIC_*` sensible. 2. Jetons dans SecureStore uniquement.
3. Pas d'`http://` ni de TLS désactivé. 4. Deep links validés. 5. Le serveur ré-autorise chaque action.
6. Déconnexion nettoie tout. 7. Aucune donnée personnelle dans logs/analytics.

Les points 1 à 3 sont aussi vérifiés mécaniquement par les règles `MOBILE-SEC` / `MOBILE-NET` de `.claude/guard-rules.tsv`.
