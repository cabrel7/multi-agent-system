---
name: motion-video-studio
description: Créer des vidéos et animations par le code — motion design, vidéo de présentation produit, explainer, vidéo promo réseaux sociaux, animation de captures d'écran, synchronisation avec une voix off, effets sonores (SFX), musique, mixage audio, montage (couper, assembler, transitions, sous-titres) avec Remotion, HTML/CSS + GSAP/Lottie et FFmpeg. À utiliser dès que l'utilisateur parle de vidéo, motion design, animation, montage, voix off, voice over, sound design, effets audio, captures d'écran animées, démo produit, teaser, reel, story, format vertical 9:16, export mp4, ou veut "faire une vidéo de présentation", même s'il ne cite aucun outil.
---

# Motion Video Studio

Produire des vidéos propres, synchronisées avec la voix off, à partir de code, de captures d'écran et de FFmpeg.

## 0. Règles d'or

1. **Ne jamais modifier les fichiers sources** (voix off, captures, vidéos brutes). Tout sort dans `out/`.
2. **La voix off est la référence du temps.** On construit la vidéo autour d'elle, pas l'inverse.
3. **Vérifier avant de livrer** : rendre un aperçu, extraire des images, contrôler la durée et le volume (section 8). Le modèle ne "voit" pas la vidéo : il doit regarder des frames.
4. **Demander ce qui manque une seule fois** (voir section 1), puis avancer avec des hypothèses annoncées en une ligne.
5. **Simple d'abord** : une animation sobre et lisible vaut mieux qu'un effet compliqué qui casse.

## 1. Brief : ce qu'il faut avoir avant de commencer

**Le skill est générique** : aucune marque, palette ou app en dur. Chaque vidéo =
un projet autonome créé depuis un prompt (une app différente = un dossier
différent, ses propres assets et son `artdirection.json`).

### Démarrage depuis un simple prompt

```bash
bash ~/.claude/skills/motion-video/init-video.sh <dossier-projet> [nom]
```

Copie le TEMPLATE + `lib/motion/` + stub `storyboard.json` +
`artdirection.json`, crée `assets/{voix,captures,logo,musique,sfx}` et `out/`.

Deux modes d'entrée :

1. **Prompt + assets** (idéal) : le prompt donne l'app, le ton, les couleurs ; les
   fichiers (VO, captures, logo) sont dans `assets/`. On déduit tout le reste.
2. **Prompt seul** : poser UNE seule fois les questions manquantes (VO fournie ou
   script à enregistrer ? captures disponibles ? identité visuelle / couleurs ?
   référence d'une vidéo qu'il aime ? format 16:9 ou vertical ?), puis avancer
   avec des hypothèses annoncées en une ligne. Sans VO, le rythme se construit
   sur le storyboard (2-6 s/scène) — mais une VO reste fortement recommandée.

Collecter (ou déduire des fichiers fournis) :
- Fichier de voix off (wav/mp3) + texte du script si disponible
- Captures d'écran / vidéos brutes / logo
- Identité visuelle : couleurs (hex), polices, logo. Si absent, proposer une palette sobre et le dire.
- Format de sortie : 16:9 (1920x1080) par défaut, 30 fps. Variantes possibles : 9:16 (1080x1920), 1:1 (1080x1080)
- Ton : sobre/pro, dynamique, chaleureux
- Musique et SFX : fournis par l'utilisateur ou à choisir (voir section 6)
- Référence visuelle éventuelle : si l'utilisateur cite une vidéo qu'il aime,
  en extraire 5-10 frames (`ffmpeg -ss ... -frames:v 1`) et s'en servir de cible
  de style pour le QC (c'est le principal écart de niveau avec les meilleures
  vidéos).

**Fichiers de méthode du skill** (à lire et suivre) :
- `ARTDIRECTION.md` — contrat visuel à remplir AVANT le code (règles de
  couleurs, fond vivant, vocabulaire de transitions, caméra) : `artdirection.json`
- `QC_RUBRIC.md` — protocole QC complet (frames-frontières, rendu unique,
  validateurs, protocole anti-image-périmée)

## 2. Choisir l'outil

| Besoin | Outil |
|---|---|
| Vidéo finale animée (présentation, explainer, promo) avec captures, texte, audio | **Remotion** (React → mp4) |
| Même chose si Remotion n'est pas utilisable (licence) | **HTML/CSS + GSAP** capturé image par image (Playwright) puis assemblé avec FFmpeg |
| Animation intégrée à un site web | CSS, **GSAP** ou **Lottie** (lottie-web) |
| Montage brut : couper, assembler, redimensionner, mixer l'audio, sous-titres | **FFmpeg** seul |

**Licence Remotion** : gratuit, usage commercial inclus, pour les individus et les entreprises de 3 personnes maximum (collaborateurs compris). À partir de 4 personnes, une licence entreprise payante est requise. Si l'équipe dépasse 3 personnes, ou en cas de doute, passer à l'option HTML + GSAP + Playwright + FFmpeg (section 5) ou FFmpeg seul. Toujours vérifier la page de licence de Remotion avant un usage commercial important.

GSAP et Lottie sont utilisables gratuitement à notre connaissance, mais vérifier la licence actuelle avant un usage commercial.

## 3. Structure de projet

```
mon-projet-video/
├── assets/
│   ├── voix/voix-off.wav
│   ├── captures/01-dashboard.png ...
│   ├── logo.svg
│   ├── musique/fond.mp3
│   └── sfx/whoosh.wav, click.wav, pop.wav
├── storyboard.json        # le plan, scène par scène
├── src/ (ou public/ pour Remotion)
└── out/                   # tout ce qui est généré
```

## 4. Workflow : vidéo de présentation avec voix off

**Timebox visée (projet de taille standard, ~45-60 s de VO)** :
scaffolding ≤ 5 min · VO+storyboard ≤ 15 min · artdirection ≤ 10 min ·
scènes ≤ 25 min · QC ≤ 15 min · rendu final en arrière-plan (~temps réel).
Le rendu ne doit jamais bloquer : on travaille pendant qu'il tourne, un seul
rendu lourd à la fois (jamais d'agent gourmand en RAM pendant un rendu — OOM
constaté en conditions réelles).

### Étape 0 — Scaffolder

```bash
bash ~/.claude/skills/motion-video/init-video.sh <dossier> [nom]
```

Puis installer les deps (voir `TEMPLATE/README.md`, fast-path `node_modules`
hors-ligne) et copier `lib/motion/` (déjà fait par `init-video.sh`).

### Étape 1 — Analyser la voix off
```bash
# Durée totale
ffprobe -v error -show_entries format=duration -of csv=p=0 assets/voix/voix-off.wav

# Pauses (aident à découper en scènes)
ffmpeg -i assets/voix/voix-off.wav -af silencedetect=noise=-35dB:d=0.4 -f null - 2>&1 | grep silence_
```
Si l'utilisateur a le script, découper le texte en scènes d'une idée chacune. Si Whisper (ou whisper.cpp) est installé, l'utiliser pour obtenir des timestamps par phrase : `whisper voix-off.wav --language fr --output_format srt`. Sinon, caler avec les pauses détectées et demander à l'utilisateur de corriger.

### Étape 2 — Écrire le storyboard (`storyboard.json`)
Une entrée par scène : début et fin en secondes (calés sur la voix), contenu visuel, animation, SFX.
```json
{
  "format": { "width": 1920, "height": 1080, "fps": 30 },
  "scenes": [
    {
      "id": "intro", "start": 0.0, "end": 4.2,
      "text": "Titre ou phrase affichée",
      "visual": "logo + titre",
      "animation": "fade-in + léger zoom",
      "sfx": [{ "file": "whoosh.wav", "at": 0.0, "volume": 0.5 }]
    },
    {
      "id": "dashboard", "start": 4.2, "end": 9.8,
      "visual": "assets/captures/01-dashboard.png",
      "animation": "zoom lent vers le tableau + surlignage du chiffre clé",
      "sfx": [{ "file": "pop.wav", "at": 6.1, "volume": 0.4 }]
    }
  ]
}
```
Montrer le storyboard à l'utilisateur et attendre son accord avant de produire la vidéo complète, sauf s'il a dit d'avancer directement.

### Étape 3 — Contrat art-direction (`artdirection.json`)

Avant toute scène : remplir le contrat (cf. `ARTDIRECTION.md`) — règles de
couleurs (où l'accent a le droit de briller, rayon/alpha de glow max, surface
max), système de fond vivant (grain + blobs en dérive + seed par scène),
vocabulaire de transitions (liste fermée, 5 max), exigences caméra (≥ 2 axes,
parallaxe), chaîne VO, seuils QC (dont `warmth` des scènes chaudes). C'est ce
fichier que les validateurs vérifient ensuite — pas seulement l'œil.

### Étape 4 — Construire les scènes

- Une scène = un composant. Une seule idée par scène, 2 à 6 secondes en général.
- **Utiliser le kit `src/components/motion/`** (copié depuis `lib/motion/` par
  `init-video.sh`) : `Background` (fond vivant, `seed` différent par scène,
  `sweep`/`grid` variés), `Camera` + `Layer depth` (parallaxe, chemin de caméra
  sur ≥ 2 axes), `Reveal`/`BlurIn`/`Pop`/`Underline` (texte), `Scene`
  (enter/exit : wipeL, wipeR, whip, zoom, maskUp, fade) et `planSequences()`
  (chevauchements pour que la scène entrante recouvre la sortante).
- Chaque élément entre avec un mouvement, reste lisible au moins 1,5 s, puis sort.
- Transitions courtes (0,3 à 0,5 s) tirées du vocabulaire du contrat — jamais le
  même fondu partout, jamais de glitch/flash/surprise.
- Variation obligatoire entre scènes consécutives : seed de fond, angle de
  caméra, transition (deux plans identiques = fond figé, c'est un défaut QC).

### Étape 5 — Audio : voir section 6.
### Étape 6 — Aperçu, vérification, export final : voir section 8 (et QC_RUBRIC.md).

## 5. Implémentation

### Option A — Remotion (si la licence le permet)

**Démarrage standard : le TEMPLATE du skill** (aucune installation réseau
nécessaire si un projet existant fournit son `node_modules`) :

```bash
bash ~/.claude/skills/motion-video/init-video.sh mon-projet-video
# voir ensuite TEMPLATE/README.md : deps, typecheck, QC
```

Équivalent sans TEMPLATE :

```bash
npx create-video@latest          # choisir le template vide (TypeScript)
npx remotion studio              # aperçu interactif
npx remotion still MaVideo out/frame.png --frame=90
npx remotion render MaVideo out/video-sans-audio.mp4
```
Sur Ubuntu/VPS, le premier rendu télécharge un Chrome headless ; s'il échoue, installer les bibliothèques système manquantes (libnss3, libatk, libgbm, etc.). Si le téléchargement est bloqué (machine d'entreprise/offline), utiliser un navigateur local via `browser-wrapper.sh` + `Config.setBrowserExecutable()` (cf. TEMPLATE `remotion.config.ts`).

Briques de base :
```tsx
import { AbsoluteFill, Img, Sequence, Audio, staticFile,
         useCurrentFrame, useVideoConfig, interpolate, spring } from "remotion";

const SceneCapture: React.FC<{ src: string; titre: string }> = ({ src, titre }) => {
  const frame = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();

  // Zoom lent pendant toute la scène
  const scale = interpolate(frame, [0, durationInFrames], [1, 1.12]);
  // Entrée du titre en ressort
  const y = spring({ frame, fps, config: { damping: 200 } });
  const opacity = interpolate(frame, [0, 12], [0, 1], { extrapolateRight: "clamp" });
  // Sortie en fondu
  const sortie = interpolate(frame, [durationInFrames - 10, durationInFrames], [1, 0],
                             { extrapolateLeft: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#0B1020", opacity: sortie }}>
      <Img src={staticFile(src)} style={{ width: "100%", transform: `scale(${scale})` }} />
      <h1 style={{ position: "absolute", bottom: 80, left: 100, color: "white",
                   fontSize: 64, opacity, transform: `translateY(${(1 - y) * 40}px)` }}>
        {titre}
      </h1>
    </AbsoluteFill>
  );
};

export const MaVideo: React.FC = () => (
  <AbsoluteFill>
    <Sequence from={0} durationInFrames={126}>
      <SceneCapture src="captures/01-dashboard.png" titre="Votre stock en un coup d'œil" />
    </Sequence>
    {/* Audio directement dans la composition (voix, musique, SFX) */}
    <Audio src={staticFile("voix/voix-off.wav")} />
    <Audio src={staticFile("musique/fond.mp3")} volume={0.12} />
    <Sequence from={0}><Audio src={staticFile("sfx/whoosh.wav")} volume={0.5} /></Sequence>
  </AbsoluteFill>
);
```
Règles Remotion : tout dépend de `useCurrentFrame()` (pas de `setTimeout`, pas de CSS transitions, pas d'animation CSS libre) ; convertir les secondes du storyboard en frames (`Math.round(secondes * fps)`) ; les fichiers statiques vont dans `public/` et se référencent avec `staticFile()` ; pour les transitions entre scènes, utiliser `@remotion/transitions`.

### Option B — HTML/CSS + GSAP + Playwright + FFmpeg (sans licence Remotion)
Principe : une page HTML avec une **timeline GSAP en pause**. Un script avance la timeline image par image, fait une capture d'écran à chaque pas, puis FFmpeg assemble les images et l'audio.
```js
// render.mjs  (npm i playwright gsap ; npx playwright install chromium)
import { chromium } from "playwright";
const FPS = 30, DUREE = 42; // secondes
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
await page.goto("file://" + process.cwd() + "/index.html");
await page.evaluate(() => document.fonts.ready);
for (let i = 0; i < FPS * DUREE; i++) {
  await page.evaluate((t) => window.tl.time(t, false), i / FPS); // window.tl = timeline GSAP en pause
  await page.screenshot({ path: `out/frames/f_${String(i).padStart(5, "0")}.png` });
}
await browser.close();
```
```bash
ffmpeg -framerate 30 -i out/frames/f_%05d.png -c:v libx264 -pix_fmt yuv420p -crf 18 out/video-sans-audio.mp4
```
Dans la page : `window.tl = gsap.timeline({ paused: true })`, tout est animé par la timeline (pas de `setTimeout`, pas de vidéo HTML en lecture libre), polices embarquées localement.

### Option C — Animations pour le web (hors vidéo)
CSS (`@keyframes`, `transition`) pour le simple ; GSAP pour les séquences et le défilement ; Lottie pour les animations exportées depuis After Effects ou LottieFiles. Respecter `prefers-reduced-motion` et ne pas animer `width/height/top/left` (préférer `transform` et `opacity`).

## 6. Audio : voix, musique, effets

Trois couches : **voix off** (priorité), **musique de fond** (très discrète), **effets sonores** (ponctuels, calés sur les animations).

Niveaux de départ : voix à -16 LUFS ; musique 18 à 22 dB sous la voix ; SFX discrets (volume 0,3 à 0,6). Fondu d'entrée et de sortie sur la musique.

### Traitement de la voix off (obligatoire)

Ne jamais mixer une VO brute : appliquer la chaîne **avant** le loudnorm —
dénuitage, EQ (coupe de la boue + présence), compression douce (stabilisation
de niveau), dé-esser :

```bash
ffmpeg -i assets/voix/voix-off.wav -af "highpass=f=80,afftdn=nr=12:nf=-40,equalizer=f=260:t=q:w=1.1:g=-2,equalizer=f=3200:t=q:w=1.0:g=2.5,acompressor=threshold=-20dB:ratio=2.5:attack=10:release=200:makeup=2,deesser=i=0.12" -ar 44100 -ac 1 out/voix-treat.wav
```

- Régler `afftdn=nf` près du plancher réel ; le mesurer sur une pause :
  `ffmpeg -ss <t> -t 1 -i VO -af astats=measure_overall=RMS_level:measure_perchannel=none -f null - | grep RMS`.
- Contrôler avant/après sur une pause (plancher) et un passage de parole :
  viser ≥ +6 dB de rapport signal/bruit et **zéro échantillon clipté**
  (astats `Number of clipped samples`).
- Référence fonctionnelle : `mix-audio.py --treat-vo` (chaine intégrée, testée).

Types de SFX utiles : *whoosh* (transition, entrée de texte), *click/tap* (action dans l'interface), *pop* (apparition d'un élément ou d'un chiffre), *ding/success* (résultat positif), *riser* léger (avant une révélation). Rester cohérent : 3 ou 4 sons différents maximum.

**Sources gratuites** : Pixabay (audio), Freesound (filtrer CC0), Mixkit, YouTube Audio Library. Toujours vérifier la licence (usage commercial, attribution) et noter les crédits dans un fichier `CREDITS.md`.

### Mixage avec FFmpeg (musique avec ducking + SFX placés)
```bash
# Normaliser la voix
ffmpeg -i assets/voix/voix-off.wav -af loudnorm=I=-16:TP=-1.5:LRA=11 out/voix-norm.wav

# Musique qui baisse automatiquement quand la voix parle (sidechain) + SFX aux bons instants
ffmpeg -i out/voix-norm.wav -i assets/musique/fond.mp3 -i assets/sfx/whoosh.wav -i assets/sfx/pop.wav \
-filter_complex "
[1:a]volume=0.5,afade=t=in:d=2[mus];
[0:a]asplit=2[vo][sc];
[mus][sc]sidechaincompress=threshold=0.03:ratio=8:attack=20:release=400[bg];
[2:a]adelay=0|0,volume=0.5[s1];
[3:a]adelay=6100|6100,volume=0.4[s2];
[vo][bg][s1][s2]amix=inputs=4:duration=first:normalize=0,afade=t=out:st=41:d=1.5[a]
" -map "[a]" out/mix.wav
```
Les valeurs de `adelay` sont en millisecondes (instant du SFX dans le storyboard x 1000), une valeur par canal. Ajuster `st` du fondu final à (durée totale - 1,5 s).

### Assemblage final vidéo + audio
```bash
ffmpeg -i out/video-sans-audio.mp4 -i out/mix.wav -c:v copy -c:a aac -b:a 192k -shortest \
  -movflags +faststart out/final.mp4
```
Avec Remotion, on peut aussi mettre l'audio dans la composition ; dans ce cas, ne pas le remixer deux fois.

## 7. Recettes FFmpeg (montage)

```bash
# Couper sans réencoder (rapide, coupe sur image clé)
ffmpeg -ss 00:00:05 -to 00:00:20 -i in.mp4 -c copy out/clip.mp4
# Couper précisément (réencode)
ffmpeg -ss 5 -to 20 -i in.mp4 -c:v libx264 -crf 18 -c:a aac out/clip.mp4

# Assembler des clips de mêmes paramètres
printf "file '%s'\n" clip1.mp4 clip2.mp4 > list.txt
ffmpeg -f concat -safe 0 -i list.txt -c copy out/montage.mp4

# Transition en fondu enchaîné entre deux clips (offset = durée clip 1 - durée transition)
ffmpeg -i a.mp4 -i b.mp4 -filter_complex "[0:v][1:v]xfade=transition=fade:duration=0.5:offset=4.5[v]" -map "[v]" out/x.mp4

# Capture d'écran -> clip avec zoom lent (agrandir d'abord pour éviter les saccades)
ffmpeg -loop 1 -i capture.png -vf "scale=3840:-2,zoompan=z='min(zoom+0.0015,1.25)':d=150:s=1920x1080:fps=30" \
  -t 5 -c:v libx264 -pix_fmt yuv420p out/zoom.mp4

# Format vertical 9:16 depuis du 16:9 (recadrage centré)
ffmpeg -i in.mp4 -vf "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920" out/vertical.mp4

# Sous-titres incrustés
ffmpeg -i in.mp4 -vf "subtitles=sous-titres.srt:force_style='FontSize=22,Outline=2'" out/soustitres.mp4

# Export standard compatible partout (réseaux sociaux, WhatsApp, web)
ffmpeg -i in.mp4 -c:v libx264 -pix_fmt yuv420p -crf 18 -preset slow -c:a aac -b:a 192k -movflags +faststart out/final.mp4
```

## 8. Vérification avant livraison

**Protocole normatif : `QC_RUBRIC.md`.** En résumé, dans l'ordre :

1. **Frames de QC dérivées du storyboard** (jamais choisies à la main) :
   ```bash
   FRAMES=$(node lib/qc-frames.mjs --cwd . --storyboard storyboard.json --mode boundaries)
   ```
2. **Tout rendre en UNE commande** (un seul bundle, ~1,5-3 s/image) :
   ```bash
   npx remotion render src/index.ts <Comp> out/qc/ --sequence --frames="$FRAMES" --muted
   ```
3. **Mesurer avant de regarder** :
   ```bash
   python3 lib/validate/palette_check.py out/qc --palette "<palette>" --min-warmth <seuil>
   python3 lib/validate/edge_bright.py out/qc --fail
   ```
4. **Vidéo finalisée** (durée, noirs autorisés, gels, loudness) :
   ```bash
   bash lib/validate/qc-video.sh out/final.mp4 --allow-black "<fin-noire>" --pix-th <selon fond> --frames "$FRAMES"
   ```
5. **Puis l'œil** sur les frames restantes (1 seul agent, protocole
   anti-image-périmée de `QC_RUBRIC.md`) : présence des éléments, lisibilité,
   titres jamais tranchés par un bord, captures nettes, frontières de scènes,
   fond vivant, synchro SFX = storyboard.
6. **Audio** : `I ≈ -16 LUFS`, `TP ≤ -1`, VO présente (fenêtres de parole vs
   silences), pas de saturation ; compatibilité : H.264, `yuv420p`, dims paires,
   `faststart`.

Livrer d'abord un **aperçu basse qualité** (par exemple 960x540, `--scale=0.5`)
pour validation, puis le rendu final (jamais deux rendus lourds en parallèle).

## 9. Design : repères rapides

- Palette : 1 couleur principale, 1 d'accent, fond neutre ; contraste texte/fond suffisant.
- Une ou deux polices maximum ; titres 56 à 80 px, texte courant 32 px minimum en 1080p.
- Marges de sécurité : 5 à 8 % du bord ; en 9:16, éviter le bas de l'écran (interfaces des réseaux sociaux).
- Captures d'écran : haute résolution, sans données personnelles réelles, interface propre ; ajouter un cadre (fenêtre de navigateur ou téléphone), une ombre douce, un surlignage ou un cercle sur la zone importante.
- Mouvement : ease-out pour les entrées, ease-in pour les sorties, durées de 0,3 à 0,6 s ; ne pas tout animer en même temps.
- Rythme : un changement visuel toutes les 3 à 5 secondes, un élément fort à l'ouverture (logo ou accroche) et un appel à l'action clair à la fin.

## 10. Erreurs fréquentes

- Vidéo muette ou audio décalé : vérifier `-map`, `adelay` (millisecondes) et les frames/secondes.
- Image noire ou lecture impossible dans WhatsApp/iOS : oublier `-pix_fmt yuv420p`.
- Erreur "width not divisible by 2" : utiliser des dimensions paires.
- Texte flou ou polices manquantes : embarquer les polices en local plutôt que de les charger sur Internet.
- Rendu Remotion lent : réduire la résolution pendant les tests (`--scale=0.5`), éviter les gros fichiers vidéo non optimisés.
- Capture d'écran déformée : respecter le ratio, utiliser `object-fit: contain` ou `cover` selon le cas.
- **Taxe de bundling** : chaque invocation `remotion render`/`still` re-bundle
  (40 s à 3 min). Regrouper toutes les frames QC dans UNE commande
  `--sequence --frames=a,b,c` ; `qframe.mjs` seulement pour 1-2 images isolées
  (sinon ~17 s/image, navigateur relancé à chaque frame).
- **OOM** : deux rendus ou agents gourmands en parallèle = aperçu/rendu tués en
  cours (constaté en conditions réelles). Un seul rendu lourd à la fois.
- **Lecture d'image périmée** : l'outil Read sert parfois l'image de la lecture
  précédente (surtout les grosses images). Protocole obligatoire dans
  `QC_RUBRIC.md` : montages ≤ 768 px, chemins uniques, double lecture, labels brûlés.
- **`pkill -f <motif>` / `pgrep -f` auto-suicide le shell** (le motif matche sa
  propre commande, y compris un motif du type `[f]fmpeg`) : préférer `pgrep -a ffmpeg`.
- **Ne jamais lancer 2 ffmpegs sur le même fichier de sortie** (corruption) ;
  mux long → `nohup` + poll `ffprobe` ; ne jamais pipe un log vivant sur `tail`.
- **Fond quasi-noir vs détection de noir** : `blackdetect` prend un fond de
  marque type `#0B0D13` pour du noir (`pic_th` par défaut) → `--pix-th 0.04`
  (cf. `artdirection.json → qc.blackdetectPixTh`).

## 11. Livrables

À la fin, fournir : le fichier final (`out/final.mp4`), le mix audio
(`out/mix.wav`), les variantes demandées (9:16, 1:1), le projet source, le
`storyboard.json`, l'`artdirection.json`, le rapport de QC (validateurs :
`qc-video.sh`, `palette_check`, `edge_bright`), le `CREDITS.md` (musique et SFX)
et la commande exacte pour refaire le rendu.
