---
managed-by: claude-system-v5
name: mobile-testing
description: Utiliser pour tester une app React Native / Expo — tests unitaires et composants (Jest, React Native Testing Library), E2E natif (Maestro, Detox), appareil de test (émulateur, EAS Simulators), preuve honnête de ce qui a été vérifié.
---

# Tests mobiles (React Native / Expo)

> Complète `testing` (principes, honnêteté des tests). Playwright ne s'applique PAS au natif.
> Règle d'honnêteté : ce qui n'a pas tourné sur un appareil ou un émulateur est « non vérifié sur appareil ».

## Pyramide
| Niveau | Outil | Ce qu'il prouve |
|---|---|---|
| Logique pure (hooks, utilitaires, réducteurs, validation zod) | Jest (`jest-expo`) | règle métier, sans rendu |
| Composant / écran | React Native Testing Library | états (chargement, vide, erreur), interactions, accessibilité |
| Réseau | MSW (ou client simulé HORS périmètre du critère) | contrat avec l'API |
| Parcours réel | Maestro (recommandé) ou Detox | l'app sur appareil : navigation, natif, permissions |

## Jest + RNTL
- Preset `jest-expo` ; requêtes par rôle / label / texte (`getByRole`, `getByLabelText`), jamais par `testID` en premier choix.
- `userEvent` plutôt que `fireEvent` ; assertions sur ce que l'utilisateur voit.
- Tester les 3 états de chaque écran de données : chargement, vide, erreur (+ « Réessayer »).
- Mocks de modules natifs (`expo-secure-store`, `netinfo`, notifications) dans un fichier de setup unique ;
  ne mocke pas ce que le critère doit prouver (ex. la file d'actions hors-ligne se teste avec le vrai stockage de test).
- Temps : `jest.useFakeTimers()` ; jamais de `setTimeout` réel dans un test.
- Un test sauté (`skip`/`todo`) n'est pas un test réussi.

## E2E avec Maestro
```yaml
appId: com.exemple.app
---
- launchApp:
    clearState: true
- tapOn: "Se connecter"
- inputText: "demo@exemple.com"
- assertVisible: "Bienvenue"
```
- Un flux par parcours clé (`PROJECT_CONTEXT.md` § 5) : inscription/connexion, action principale, hors-ligne → retour réseau.
- Sélecteurs sur texte visible / `accessibilityLabel` ; `testID` seulement s'il n'y a rien de stable.
- Données de test dédiées (compte de démo, backend de staging), jamais la production.
- Java 17+ requis pour Maestro en local.

## Appareil de test
- Local : émulateur Android (`adb devices` doit lister l'appareil) ; iOS seulement sur macOS.
- EAS Simulators (iOS et Android, y compris depuis Linux ; offre EAS payante) : `eas login` en local, `EXPO_TOKEN` en cloud.
  Session bornée et TOUJOURS arrêtée en fin de test.
- Build de test : development build (`eas build --profile development`) ou Expo Go pour ce qui n'exige pas de module natif.
- Aucun appareil disponible → n'affirme pas que l'interface fonctionne : écris « interface non vérifiée sur appareil »
  et limite-toi à Jest.

## Preuve (à fournir dans le livrable)
1. Sortie brute de Jest (nombre de tests, `skipped = 0`). 2. Sortie de Maestro ou « non exécuté : raison ».
3. Appareil/OS utilisé. 4. Ce qui n'est PAS couvert (permissions système, notifications push réelles, performances).

## En CI
Un test n'existe en CI que si le workflow le lance : ouvre `.github/workflows/*` ou `.gitlab-ci.yml` avant d'écrire
« exécuté en CI ». Jest en CI : oui. E2E sur appareil : seulement avec un runner/EAS configuré.

## Anti-patterns
Snapshot géant comme seul test · `testID` partout · attentes par délai fixe · mock du module qu'on doit prouver ·
affirmer « testé sur iOS » sans simulateur · données de production dans les E2E.
