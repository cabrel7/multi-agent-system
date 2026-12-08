# Contrat art-direction (`artdirection.json`)

Fichier à produire et à remplir **avant toute ligne de code de scène**, dérivé du
prompt + des assets + des références visuelles éventuelles. Copie
`artdirection.template.json` (déjà faite par `init-video.sh`).

Pourquoi : sur la vidéo v1 (test), la palette était correcte mais **sans règle
d'usage** → « les chauds pas nettes » (glow diffus, aucune trame), fond statique,
aucune variation de plan. Un contrat en JSON devient vérifiable par les
validateurs, pas seulement par l'œil.

## Comment le remplir à partir d'un prompt

1. **Palette** : reprendre les couleurs du prompt/identité de l'app. S'il n'y en a
   pas, garder le starter neutre (ink + accent chaud + accent froid) et le dire.
   Jamais de marque en dur dans le code : les couleurs vivent ici et dans
   `theme.ts` du projet.
2. **usage.accentWarm** (ou l'accent choisi) : c'est la règle de netteté.
   - `maxSurfacePct` : surface max occupée par l'accent (≤ 6 %).
   - `glowMaxRadiusPx` / `glowMaxAlpha` : le glow a un **noyau serré et lisible**
     (radius ≤ 340, alpha ≤ 0.34), pas un voile diffus plein cadre.
   - `allow` / `deny` : où la couleur a le droit de briller (soulignements,
     contours, chiffres clés) et où elle est interdite (fond plein, texte courant).
3. **background** : le fond est **toujours vivant** — noyaux + blobs en dérive
   lente (`Background` du kit), grain animé, `seed` différent par scène (variation
   de plan/angle), sweep sur ~40 % des scènes, grille sur ~25 %.
4. **transitions.vocabulary** : liste fermée (5 max) pour toute la vidéo ; le
   storyboard choisit par adjacence. Interdits : fondu noir uniforme partout,
   transitions flashy (glitch, shake), cut brut sans motif.
5. **camera** : chaque capture bouge sur **≥ 2 axes** (ex. zoom + pan, zoom +
   rotation légère), parallaxe `Layer depth` activée, jamais deux captures
   consécutives au même mouvement linéaire.
6. **vo** : chaîne de traitement obligatoire (voir skill section 6) ; cible -16 LUFS.
7. **qc** :
   - `blackdetectPixTh` : 0.10 pour visuel clair, **0.04 pour fond quasi-noir**
     (sinon le fond de marque est pris pour du noir — piège constaté en v1) ;
   - `minWarmthScenesChaudes` : seuil de `warmth` (moy. R − moy. B) exigé sur les
     scènes censées être chaudes. En v1, `warmth` était négatif partout → défaut
     mesurable des « chauds pas nets ».

## Vérification automatique

```bash
python3 lib/validate/palette_check.py <frames> \
  --palette "0B0D13,FF6A1A,F2E9D8,FDFDFD,848894" \
  --min-warmth 0 --tol 95
```

Les frames hors palette ou trop froides ressortent en JSONL avant tout rendu final.
