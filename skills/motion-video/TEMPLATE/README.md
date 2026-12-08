# Template projet vidéo (Remotion)

Scaffold minimal pour démarrer une vidéo Remotion sans repartir de zéro.

## Installation

```bash
npm i
```

**Fast path (machine hors-ligne)** : si un projet vidéo existant a déjà ses
dépendances installées, copier son `node_modules` est la voie rapide — aucun
accès réseau requis :

```bash
cp -r <chemin>/projet-video/node_modules ./
```

Vérifier ensuite que tout est en place :

```bash
npm run typecheck
```

## Structure

```
TEMPLATE/
├── package.json          # scripts : typecheck
├── tsconfig.json         # TS strict
├── remotion.config.ts    # navigateur via browser-wrapper.sh, overwrite activé
├── browser-wrapper.sh    # lance Brave en headless (chmod +x)
├── .gitignore
├── README.md
└── src/
    ├── index.ts              # registerRoot
    ├── Root.tsx              # composition "Main" — 1920x1080, 30 fps, 300 frames
    ├── theme.ts              # palette (C), polices (FONT), constantes
    ├── Launch.tsx            # scène placeholder : fade-in titre + zoom continu
    └── components/
        └── Scene.tsx         # conteneur fade-in / fade-out
```

## Copier les briques motion partagées

`init-video.sh` copie déjà `lib/motion/` dans `src/components/motion/`. Pour un
projet manuel :

```bash
SKILL=~/.claude/skills/motion-video
if [ -d "$SKILL/lib/motion" ]; then
  mkdir -p src/components/motion
  cp -r "$SKILL/lib/motion/." src/components/motion/
  npm run typecheck
fi
```

## Commandes de rendu

```bash
npx remotion studio
npx remotion still src/index.ts Main out/frame.png --frame=90
npx remotion render src/index.ts Main out/video.mp4
npm run typecheck
```

## QC

1. Calculer les frames à contrôler (frontières de scènes ± `--pad`, médianes
   de scène, frame 0 et dernière frame) :

   ```bash
   node ~/.claude/skills/motion-video/lib/qc-frames.mjs --cwd . --storyboard storyboard.json --mode boundaries
   ```

   Sortie stdout : une seule ligne `f1,f2,...` (les logs vont sur stderr).
   Options : `--mode boundaries|extended`, `--pad`, `--max`, `--json`.

2. Les rendre **toutes en une seule invocation** (un seul bundle, ~1,5-3 s/image) :

   ```bash
   npx remotion render src/index.ts Main out/qc/ --sequence \
     --frames="$(node ~/.claude/skills/motion-video/lib/qc-frames.mjs --cwd . --storyboard storyboard.json --mode boundaries)" \
     --muted
   ```

   Images dans `out/qc/element-<frame>.png`.
   Pour 1-2 frames isolées : `node <skill>/lib/qframe.mjs --cwd .
   --composition Main --frames=90 --out out/qc` (jamais pour de longues listes).

3. Contrôler la vidéo finalisée :

   ```bash
   bash ~/.claude/skills/motion-video/lib/validate/qc-video.sh out/video.mp4
   ```
