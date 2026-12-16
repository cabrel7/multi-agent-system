---
managed-by: claude-system-v5
name: react-native
description: Utiliser pour du React Native / Expo (mobile) — composants natifs, navigation, styling sans CSS, listes performantes, APIs de plateforme, accessibilité mobile.
---

# React Native / Expo (mobile)

> Modèle React → `react-ts` pour hooks/typage. Principes de design → `ui-ux` (hiérarchie, états,
> contraste, cibles ≥ 44px). Ce fichier couvre le mobile : PAS de DOM, PAS de CSS.

## Composants (pas de <div>)
`View` (conteneur) · `Text` (tout texte, jamais de texte nu) · `Pressable` (interactions,
préfère à TouchableOpacity) · `ScrollView` (contenu court) · `FlatList`/`FlashList` (listes longues) ·
`Image` (préfère `expo-image`) · `TextInput` · `SafeAreaView`/`useSafeAreaInsets`.

## Styling (StyleSheet, Flexbox)
```ts
const s = StyleSheet.create({ card: { padding: 16, borderRadius: 12, gap: 8 } })
// flexDirection par défaut = 'column' (≠ web). Pas de CSS, pas de %, unités = points denses.
```
- Tokens dans un fichier de thème (couleurs/espacement), jamais de hex en dur.
- Plateforme : `Platform.select({ ios, android })`, fichiers `.ios.tsx` / `.android.tsx`.

## Navigation
Expo Router (file-based, recommandé) ou React Navigation (stack/tabs/drawer).
Typage des routes/params obligatoire. Deep links et back Android gérés.

## Listes performantes (critique en mobile)
```tsx
<FlashList data={items} renderItem={...} keyExtractor={i=>i.id} estimatedItemSize={72} />
```
`keyExtractor` stable · `getItemLayout`/`estimatedItemSize` · `memo` sur l'item · pas de fonction
inline lourde dans `renderItem`.

## États & feedback (voir ui-ux)
loading (skeleton/spinner) · empty (message + action) · error (+retry) · pull-to-refresh.
Zone tactile ≥ 44×44 · retour visuel au press (opacity/scale).

## Stockage & réseau
`AsyncStorage`/`expo-secure-store` (JAMAIS localStorage/window/document — n'existent pas).
Data serveur : TanStack Query (marche en RN). Gère offline et reconnexion.

## Accessibilité mobile
`accessibilityRole`, `accessibilityLabel`, `accessibilityState` sur les éléments interactifs.

## Animations
`react-native-reanimated` (thread UI, 60fps) · évite d'animer le layout · respecte
`AccessibilityInfo.isReduceMotionEnabled`.

## E2E mobile
Playwright ne s'applique PAS au natif. Pour l'E2E mobile → Detox ou Maestro (à configurer séparément).

## Anti-patterns interdits
Texte hors `<Text>` · ScrollView pour une longue liste (→ FlashList) · localStorage/DOM ·
styles en dur non tokenisés · fonction inline coûteuse dans renderItem · oublier SafeArea.
