#!/bin/bash
set -euo pipefail

SKILL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${1:-}"
NAME_RAW="${2:-}"

if [ -z "$DEST" ]; then
  echo "Usage: init-video.sh <dossier-destination> [nom-projet]" >&2
  exit 2
fi

if [ -e "$DEST" ] && [ -n "$(ls -A "$DEST" 2>/dev/null)" ]; then
  echo "Erreur : $DEST existe et n'est pas vide" >&2
  exit 2
fi

NAME="${NAME_RAW:-$(basename "$DEST")}"
NAME="$(echo "$NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/-/g; s/^-*//; s/-*$//')"

mkdir -p "$DEST"
cp -r "$SKILL/TEMPLATE/." "$DEST/"
mkdir -p "$DEST/assets/voix" "$DEST/assets/captures" "$DEST/assets/logo" \
  "$DEST/assets/musique" "$DEST/assets/sfx" "$DEST/out" "$DEST/src/components"

if [ -d "$SKILL/lib/motion" ]; then
  mkdir -p "$DEST/src/components/motion"
  cp -r "$SKILL/lib/motion/." "$DEST/src/components/motion/"
fi

if [ -f "$SKILL/artdirection.template.json" ]; then
  cp "$SKILL/artdirection.template.json" "$DEST/artdirection.json"
fi

node -e "
const fs = require('fs');
const p = process.argv[1];
const j = JSON.parse(fs.readFileSync(p, 'utf8'));
j.name = process.argv[2];
fs.writeFileSync(p, JSON.stringify(j, null, 2) + '\n');
" "$DEST/package.json" "$NAME"

cat > "$DEST/storyboard.json" <<'JSON'
{
  "format": {"width": 1920, "height": 1080, "fps": 30},
  "duration": 0,
  "vo": {"file": ""},
  "scenes": []
}
JSON

echo "Projet créé : $DEST (nom npm : $NAME)"
echo ""
echo "Étapes suivantes :"
echo "  1. cd $DEST && npm i      (ou cp -r <projet-avec-deps>/node_modules ./ hors-ligne)"
echo "  2. y déposer la VO dans assets/voix/ et les captures dans assets/captures/"
echo "  3. remplir artdirection.json (cf ARTDIRECTION.md du skill)"
echo "  4. écrire storyboard.json (silencedetect sur la VO, cf skill section 4)"
echo "  5. npx remotion studio puis QC (voir README du TEMPLATE)"
