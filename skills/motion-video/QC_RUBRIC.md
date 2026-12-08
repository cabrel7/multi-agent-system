# Rubrique QC vidéo

Protocol complet de contrôle qualité. Chaque étape a un outil — l'agent ne
regarde des images QUE là où un script ne peut pas trancher.

## 1. Frames à contrôler (toujours, avant rendu final)

**Ne jamais choisir les frames à la main** (v1 : sauts de layout ratés aux
frontières de scène). Dérivées du storyboard :

```bash
FRAMES=$(node lib/qc-frames.mjs --cwd . --storyboard storyboard.json --mode boundaries)
# --mode extended pour +4 échantillons/scène ; --json pour les raisons
```

Couverture : chaque frontière start/end ± `--pad`, médiane de chaque scène,
frame 0 et dernière frame. Les frontières == end d'une scène et start de la
suente sont exactement là où se produisent les handoffs de layout.

## 2. Rendu en UNE seule invocation

**Chemin canonique : `--sequence` du CLI** (un seul bundle, un seul navigateur,
~1,5-3 s/image, mesuré) :

```bash
npx remotion render src/index.ts <Composition> out/qc/ --sequence \
  --frames="$FRAMES" --muted
```

PNG nommés `element-<frame>.png` (triables tels quels).

Alternative **pour 1-2 frames isolées uniquement** :

```bash
node lib/qframe.mjs --cwd . --composition <id> --frames=90 --out out/qc
```

(bundle ~40 s + ~17 s/image car `renderStill` relance le navigateur — ne jamais
lui passer une longue liste). **Interdiction** : plusieurs runs consécutifs pour
des frames différentes — c'est la « taxe de bundling » qui a coûté ~30 min en v1.

## 3. Regarder (subagent) + mesurer (scripts)

Ordre : d'abord les scripts, puis l'œil sur le reste.

```bash
# 1. contraste/palette/warmth sur les frames QC
python3 lib/validate/palette_check.py out/qc --palette "<palette>" --min-warmth <seuil>

# 2. texte tranché par un bord
python3 lib/validate/edge_bright.py out/qc --fail

# 3. vidéo finalisée : noirs, gels, loudness, sanité
bash lib/validate/qc-video.sh out/final.mp4 --allow-black "82.8-84.0" \
  --pix-th <artdirection.qc.blackdetectPixTh> --frames "$FRAMES"
```

Puis un seul agent regarde les frames restantes.

### Protocole agent anti-image-périmée (bug confirmé : l'outil Read sert
parfois l'image de la lecture précédente)

- Montages de contrôle : PIL, **≤ 768 px de large**, JPEG qualité ~85,
  nom de fichier unique (timestamp), **double lecture** obligatoire.
- Graver les numéros de frame en overlay sur le montage, puis vérifier que les
  labels lus correspondent aux frames attendues avant toute conclusion.
- Si le doute persiste : relire une frame individuelle sous un nouveau chemin.

## 4. Ce qu'on contrôle (checklist)

Présence des éléments du storyboard · légèreté/contraste du texte (jamais
tranché par un bord) · captures nettes et non déformées · hiérarchie des
titres · entrées/sorties de chaque scène sur les frames de frontière ·
fond vivant (grain/dérive non figé : freezedetect du `qc-video.sh`) ·
palette et warmth (artdirection) · synchro SFX = storyboard ·
audio : I ≈ -16 LUFS, TP ≤ -1, VO présente.

## 5. Porte de sortie (blocking)

- `qc-video.sh` → PASS (noirs autorisés explicites uniquement).
- `palette_check` → aucun FAIL sur les frames QC.
- `edge_bright` → 0 signalement.
- Revue code (CRITICAL/MAJOR corrigés).
- Typecheck clean.
- Aucun rendu lourd en parallèle d'un autre rendu (OOM — v1 a perdu 40 min là).
