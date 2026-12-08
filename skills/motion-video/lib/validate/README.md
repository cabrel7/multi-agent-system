# Validateurs QC vidéo

Trois outils de contrôle qualité pour les rendus motion. Tous tournent en local
(ffmpeg + python3 + Pillow), écrivent leurs journaux dans un dossier temporaire
et ne modifient jamais la vidéo analysée.

| Outil            | Rôle                                                              |
| ---------------- | ----------------------------------------------------------------- |
| `qc-video.sh`    | contrôle complet d'un fichier vidéo (noirs, gel, loudness, bords) |
| `edge_bright.py` | détecte un élément coupé par le bord haut/bas d'une image         |
| `palette_check.py` | détecte un rendu hors palette ou terne                          |

---

## 1. `qc-video.sh`

```bash
./qc-video.sh <video> [options]
```

Options :

| Option                  | Effet                                                              |
| ----------------------- | ------------------------------------------------------------------ |
| `--allow-black "a-b,c-d"` | intervalles de noir acceptés, en secondes (ex. `82.8-84.0`)      |
| `--frames "1130,2400"`  | extrait ces numéros de frame puis lance `edge_bright.py` dessus    |
| `--extract-dir DIR`     | conserve les frames extraites dans DIR (sinon dossier temporaire)  |
| `--fail-freeze`         | un gel devient un échec (sinon simple avertissement)               |
| `--pix-th VALEUR`       | seuil pixel de `blackdetect`, défaut `0.10`                        |
| `--pic-th VALEUR`       | seuil ratio de `blackdetect`, défaut `0.98`                        |
| `-h`, `--help`          | aide                                                               |

Codes retour : `0` = QC PASS, `1` = QC FAIL, `2` = erreur technique
(fichier absent, ffmpeg échoue, argument invalide). Un FAIL est un résultat de
contrôle, une erreur technique est un problème d'exécution.

### Étapes

1. **SANITE** — ffprobe : codec, résolution, fps, durée, nombre de frames,
   présence d'un flux audio. Échec si codec ≠ `h264` ou dimensions impaires.
2. **NOIR** — `blackdetect=d=0.05:pix_th=0.10:pic_th=0.98`. Chaque intervalle
   détecté est soustrait des intervalles `--allow-black` ; tout ce qui reste est
   un `[ECHEC]`.
3. **GEL** — `freezedetect=n=-60dB:d=1.5`. Une image fixe de plus de 1,5 s
   (plan statique, cartes qui s'immobilisent) est un `[AVERTISSEMENT]`, et un
   `[ECHEC]` seulement avec `--fail-freeze`. Étape la plus lente (~60 s sur une
   vidéo d'1 min 24).
4. **SON** — `ebur128` : `I` (loudness intégrée) et `TP` (true peak).
   `[AVERTISSEMENT]` si `I` hors de `-16.5 .. -15.5 LUFS` ou `TP > -1.0 dBFS`.
   Un problème de loudness n'est jamais un échec seul : corrigez le mix.
5. **FRAMES** — si `--frames` est fourni, extraction en une seule passe
   (`<frame sur 5 chiffres>.png`) puis `edge_bright.py`. Chaque signalement est
   un `[ECHEC]`.
6. **RECAP** — `problemes=` / `avertissements=` puis `QC: PASS` ou
   `QC: FAIL (n problemes)`.

### Exemple

```bash
./qc-video.sh /chemin/vers/final.mp4 --allow-black "82.8-84.0" --frames "1130,2400"
```

### Lecture d'un FAIL

| Message                                          | Cause probable                                   | Correctif                                             |
| ------------------------------------------------ | ------------------------------------------------ | ----------------------------------------------------- |
| `noir non autorise: Xs -> Ys`                    | intervalle non déclaré dans `--allow-black`      | vérifier la frame, puis ajouter l'intervalle s'il est voulu |
| `codec vp9 != h264`                              | mauvais codec de rendu                           | réencoder en h264                                     |
| `largeur/hauteur impaire`                        | scaling non conforme au format H.264             | rendre en dimensions paires                           |
| `gel non desire` (avec `--fail-freeze`)          | plan figé trop long                              | animer ou retirer `--fail-freeze`                     |
| `element coupe par le bord de la frame N`        | texte ou maquette coupé par le bord du cadre     | voir la frame N extraite, décaler l'élément           |

**Attention au noir « décor »** : avec `pix_th=0.10`, tout fond dont la luminance
est inférieure à environ 25/255 est compté comme noir, et une frame est déclarée
noire si plus de 98 % (`pic_th=0.98`) de ses pixels en dessous. Un fond très sombre
type `#0B0D13` (luminance ≈ 13/255) **est** dans ce cas : les scènes qui n'ont que
peu de texte sont alors signalées. Deux leviers :

- `--pic-th 0.999` : ne déclarer noir que les frames réellement vides (utile pour
  les transitions sans aucun contenu) ;
- `--pix-th 0.04` : ne détecter que le noir absolu (luminance < 10/255). Un fond
  de marque n'est alors jamais signalé, mais un fondu vers ce fond non plus.

### Recettes vérifiées

Sur un rendu de 84 s, 1920x1080, h264, 30 fps, fond `#0B0D13` :

| Commande                                                     | Résultat                                                     |
| ------------------------------------------------------------ | ------------------------------------------------------------ |
| `./qc-video.sh final.mp4 --allow-black "82.8-84.0"`          | `QC: FAIL (18 problemes)` : 18 scènes à fond sombre signalées |
| `./qc-video.sh final.mp4 --allow-black "82.8-84.0" --pix-th 0.04` | `QC: PASS` : aucun noir absolu dans la vidéo            |

Le FAIL par défaut est donc attendu sur ce type de graphisme : la question est de
savoir si les intervalles listés sont des vides involontaires (à corriger) ou des
scènes sombres voulues (à passer en `--pix-th 0.04`).

---

## 2. `edge_bright.py`

```bash
python3 edge_bright.py <dir_frames> [--full] [--fail]
```

Analyse les 6 premières et 6 dernières rangées de chaque image png/jpg en niveaux
de gris, avec deux polarités :

- **fond sombre** (médiane du bandeau ≤ 90) : une run horizontale ≥ 120 px dont la
  luminance ≥ 190 → du clair touche le bord ;
- **fond clair** (médiane ≥ 160) : une run ≥ 120 px dont la luminance ≤ 70 → du
  sombre touche le bord.

Par défaut, les 2 % gauche et droite sont ignorés (les coins arrondis d'une
maquette et les débordements de bords génèrent des faux positifs) ; `--full`
analyse toute la largeur.

Sortie JSONL sur stdout, un objet par signalement :

```json
{"frame": 1130, "edge": "top", "run_px": 412, "median": 12}
```

- `frame` : numéro déduit du nom de fichier (les chiffres finaux du nom) ;
- `edge` : `top` ou `bottom` ;
- `run_px` : longueur de la run détectée, en pixels ;
- `median` : luminance médiane du bandeau (qualifie la polarité du fond).

Récapitulatif sur stderr : `[edge_bright] frames=12 signalements=1`.

Codes retour : `0` (rapport, même avec signalements), `1` avec `--fail` s'il y a
au moins un signalement, `2` si le dossier est absent ou une image illisible.

**Numéros de frame** : `frame` est lu dans le nom de fichier (dernier groupe de
chiffres). Nommez les extractions avec le vrai index de frame
(`01130.png`) comme fait `qc-video.sh` ; un `frame_00017.png` issu d'un
extraction 1 fps signifiera « 17e image extraite », pas « frame 17 de la vidéo ».

---

## 3. `palette_check.py`

```bash
python3 palette_check.py <dir_frames> [--palette "0B0D13,FF6A1A,F2E9D8"] \
  [--tol 95] [--min-coverage 0.8] [--min-warmth 0] [--fail]
```

Par image : quantification PIL (`FASTOCTREE`, 64 couleurs), distance RGB de chaque
couleur dominante à la couleur autorisée la plus proche, et
`warmth = moyenne(R) - moyenne(B)`.

```json
{"frame": 1130, "dominant": ["#0B0D13", "#FF6A1A"], "offpalette_pct": 31.2, "warmth": 14.0}
```

- `offpalette_pct` : part des pixels dont aucune couleur autorisée n'est proche à
  `--tol`. Alerte si elle dépasse `(1 - min-coverage) * 100`, soit 20 % par défaut ;
- `warmth` : positif = dominante chaude (orange/ocre), négatif = dominante froide
  (bleu/noir).

Codes retour : `0`, `1` avec `--fail` si au moins une alerte, `2` sur erreur
dossier/palette.

### Interpréter `warmth`

C'est le contrôle du rendu terne. Comparez les scènes censées être chaudes (accent
orange, plan « produit », CTA) : leur `warmth` doit être **nettement supérieur à
celui des scènes neutres**, et typiquement `> 0` si l'orange occupe une part
visible du cadre. Un `warmth` proche de zéro — voire négatif — sur une scène censée
être chaude signale un rendu éteint (fond filtré, calque d'opacité oublié, couleur
de marque délavée). Exemple de seuil :

```bash
python3 palette_check.py ./frames_chaudes --min-warmth 0 --fail
```

---

## Quand les lancer

1. **Sur les frames QC, avant le rendu final.** Extraire les frames de contrôle du
   rendu en cours (`ffmpeg -ss … -i rendu.mp4 -frames:v 1 frame_01130.png` dans un
   dossier hors projet), puis `edge_bright.py` et `palette_check.py` dessus. C'est
   le moment de corriger un titre coupé : une fois la vidéo muxée, il faut
   re-rendre.
2. **Après chaque rendu final**, sur le fichier muxé :

```bash
./qc-video.sh out/final.mp4 --allow-black "82.8-84.0" --frames "0,1130,2400"
```

3. **Avant de livrer** : relancer une fois sans `--frames` pour ne garder que le
   contrôle du fichier (plus rapide), et vérifier la dernière ligne.

Durées typiques sur 84 s de 1080p30 : noirs ~60 s, gel ~60 s, loudness ~10 s,
extraction de frames ~10 s. Le gel est volontairement lent : il compare chaque
frame à la précédente.
