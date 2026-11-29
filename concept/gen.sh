#!/usr/bin/env bash
# Concept art con Codex image_gen. Uso: ./gen.sh <nome> "<prompt>"
set -uo pipefail
cd "$(dirname "$0")"
NAME="$1"; P="$2"
STYLE="Style reference: the attached image (soft dreamy pixel art, pastel sage greens, mint, pale sky blue, cream light, limited palette, visible crisp square pixels, gentle dithering, no outlines on far shapes, atmospheric haze). Fantasy medieval, a dreamy adventurous mysterious mood like a classic top-tier adventure game, but fully original: no existing characters, logos or text from any game. 16:9 landscape image, 1920x1080 composition, true pixel art look as if rendered at 480x270 and upscaled with nearest neighbour."
codex exec -s workspace-write --skip-git-repo-check \
  "Use your image generation tool to create ONE image and save it as $NAME.png in the current directory. $P $STYLE Do not write code, only generate and save the image." -i ref/stile.png < /dev/null > "log-$NAME.txt" 2>&1
echo "done $NAME"
