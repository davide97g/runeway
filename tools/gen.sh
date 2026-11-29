#!/usr/bin/env bash
# Immagini con Codex image_gen (profilo personale, codex semplice).
# Uso: tools/gen.sh <nome> "<prompt>"  -> tools/raw/<nome>.png (log in tools/raw/log-<nome>.txt)
# Il prompt va PRIMA di -i, e sempre < /dev/null, altrimenti codex resta in attesa.
set -uo pipefail
cd "$(dirname "$0")/raw"
NAME="$1"; P="$2"
STYLE="Style references: the two attached images (first: dreamy fantasy pixel art composition and haze; second: ONLY its rendering style, colours, shading and detail level, never its creature or anything from its franchise). Cute cozy pixel art with visible crisp square pixels, vivid saturated colours: turquoise and teal water, lush layered greens from deep forest green to bright lime, warm browns, pink and white flower accents, golden fireflies, rich shading with several tones per material, soft light. Fantasy medieval, dreamy adventurous mysterious mood, fully original: no existing characters, logos or text from any game. No text, no letters, no watermark."
codex exec -s workspace-write --skip-git-repo-check \
  "Use your image generation tool to create ONE image and save it as $NAME.png in the current directory. $P $STYLE Do not write code, only generate and save the image." -i ../../concept/ref/stile.png ../../concept/ref/stile2-chibi.png < /dev/null > "log-$NAME.txt" 2>&1
if [ ! -f "$NAME.png" ]; then
  SID=$(grep -m1 'session id:' "log-$NAME.txt" | awk '{print $3}')
  F=$(ls -t ~/.codex/generated_images/"$SID"/*.png 2>/dev/null | head -1)
  [ -n "$F" ] && cp "$F" "$NAME.png"
fi
[ -f "$NAME.png" ] && echo "ok $NAME" || echo "FAIL $NAME"
