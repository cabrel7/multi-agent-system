---
managed-by: claude-system-v5
name: react-native
description: Utiliser pour toute app mobile React Native / Expo — version et dépendances, dossiers natifs générés (CNG), architecture, navigation Expo Router, composants, listes, performance, cycle de vie, permissions, accessibilité. Point d'entrée mobile qui renvoie vers mobile-security, mobile-offline-sync et mobile-testing.
---

# React Native / Expo — point d'entrée mobile

> Le mobile n'est pas du web sur un petit écran : l'app peut être interrompue, mise en arrière-plan,
> perdre le réseau ou une permission à tout moment.
> Skills liés : `mobile-security` (stockage, auth, réseau, secrets) · `mobile-offline-sync` (données hors
> ligne) · `mobile-testing` (tests + vérification sur appareil) · `react-ts` (typage, hooks) · `ui-ux`.
> Si les plugins officiels sont installés (`expo@claude-plugins-official`,
> `react-native-best-practices@callstack-agent-skills`), leurs skills priment pour le détail d'une API
> Expo/EAS ou d'une optimisation de performance.

## Étape 0 — lire la version réelle
Lis `package.json` (versions de `expo` et `react-native`) avant d'écrire du code. N'utilise jamais une API
d'une autre version.
- Repères : Expo SDK 58 = React Native 0.88 · SDK 57 = RN 0.86 · SDK 56 = RN 0.85.
- Depuis le SDK 55 : **nouvelle architecture uniquement** (Fabric, TurboModules). Une bibliothèque non
  compatible est à remplacer, pas à contourner.
- SDK 58 : Node 22.13+, 24.3+ ou 26+ (versions impaires non supportées) · `File.write()` d'expo-file-system
  devient asynchrone · R8 actif par défaut en release · `NODE_ENV` imposé par Expo CLI.
- Montée de SDK : skill `expo-upgrade` (plugin Expo) ou guide officiel — jamais dépendance par dépendance.

## Dossiers natifs : CNG (Continuous Native Generation)
- Si `ios/` et `android/` ne sont **pas versionnés** (ou listés dans `.gitignore`), ils sont **générés** par
  `npx expo prebuild`. Ne les modifie jamais : tout est perdu au prochain prebuild (un garde-fou bloque
  l'écriture). La configuration native passe par `app.json` / `app.config.ts` et des **config plugins**.
- Modules natifs du projet : `modules/<nom>/` (Expo Modules API, Swift/Kotlin) — versionnés, modifiables.
- Projet « bare » (natif versionné) : modification native permise, à documenter dans PROJECT_CONTEXT.

## Dépendances
- `npx expo install <paquet>` (pas `npm install`) : choisit la version compatible avec le SDK.
- Alignement : `npx expo install --check` · diagnostic : `npx expo-doctor`.
- Bibliothèque avec code natif → **development build** (`expo-dev-client`), pas Expo Go.

## Architecture (séparation stricte)
```
src/
  app/              # Expo Router : un fichier = un écran ; layouts ; +not-found
  features/<nom>/   # components/ · hooks/ · api/ (repository) · domain/ (règles pures) · store/
  shared/           # ui/ (design system) · lib/ (http, storage, logger) · theme/
```
- **Présentation** (écrans, composants) : affichage et état d'interface, aucune règle métier.
- **Domaine** (`domain/`) : fonctions pures, sans import React Native → testées en TDD.
- **Données** (`api/`, repository) : HTTP, cache, stockage local. Un écran n'appelle jamais `fetch` directement.
- Données serveur : TanStack Query. État client global minimal (Zustand ou contexte). Jamais de copie
  des données serveur dans un store.

## Navigation — Expo Router
Routes typées (`experiments.typedRoutes`) · paramètres validés (un paramètre de deep link est une entrée
non fiable) · groupes `(tabs)` / `(auth)` · redirection d'authentification dans le layout, pas dans chaque
écran · retour Android et gestes iOS respectés.

## Composants et styles
- `View` · `Text` (tout texte dans `<Text>`) · `Pressable` · `TextInput` · `ScrollView` (contenu court) ·
  `FlashList` / `FlatList` (listes).
- Images : `expo-image` (cache, placeholder), dimensions explicites.
- Styles : `StyleSheet.create` + tokens du thème (couleurs, espacements) — aucune valeur en dur. Flexbox
  (`flexDirection` vaut `column` par défaut).
- Plateformes : `Platform.select` ; fichiers `.ios.tsx` / `.android.tsx` seulement si le comportement diffère vraiment.
- Encoches et barres système : `react-native-safe-area-context` (`useSafeAreaInsets`), jamais de marge en dur.
- Clavier : chaque formulaire gère le clavier (`KeyboardAvoidingView` ou équivalent).

## Performance (fluidité et démarrage)
- Listes : **FlashList v2** — `estimatedItemSize` n'existe plus (supprimé en v2, nouvelle architecture
  requise). `keyExtractor` stable, élément mémoïsé, pas de calcul lourd dans `renderItem`, jamais de liste
  virtualisée dans une `ScrollView`.
- Re-rendus : `memo` / `useCallback` là où une mesure le justifie (Profiler), pas partout.
- Animations : `react-native-reanimated` (thread UI) + `react-native-gesture-handler` ; respecte
  `AccessibilityInfo.isReduceMotionEnabled`.
- Démarrage : écrans lourds chargés à la demande, non critique différé après le premier rendu,
  `expo-splash-screen` tenu jusqu'à ce que les données critiques soient prêtes.
- Mesures détaillées (bundle, mémoire, temps de démarrage) : skill `react-native-best-practices` si installé.

## Cycle de vie et permissions
- `AppState` : rafraîchir au retour au premier plan, suspendre ce qui consomme en arrière-plan.
- Permissions (caméra, localisation, notifications) : demandées **au moment de l'usage**, expliquées avant,
  refus et « ne plus demander » gérés (renvoi vers les réglages). Jamais au lancement.
- Arrière-plan : `expo-background-task` ; iOS et Android le limitent fortement — ne promets jamais une
  exécution à heure fixe.
- Notifications : `expo-notifications` (FCM / APNs) ; le jeton push part au serveur ; aucune donnée sensible
  dans le contenu d'une notification.

## Accessibilité mobile
`accessibilityRole`, `accessibilityLabel`, `accessibilityState` sur tout élément interactif · cibles
≥ 44×44 pt (iOS) / 48×48 dp (Android) · texte qui suit la taille de police système (pas de hauteur fixe sur
du texte) · contraste · ordre de lecture logique.

## Interdits
Texte hors `<Text>` · DOM, `window`, `localStorage` (inexistants en natif) · `ios/` ou `android/` modifiés en
projet CNG · jeton dans AsyncStorage (→ `mobile-security`) · `npm install` d'une bibliothèque Expo à la place
de `expo install` · URL `http://` en clair · permission demandée au lancement · longue liste dans une `ScrollView`.
