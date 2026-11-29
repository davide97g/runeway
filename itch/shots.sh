#!/usr/bin/env bash
# Copertina itch (630x500) + screenshot 1280x720 dalla build web locale, audio muto. Usa agent-browser.
# Uscita: itch/cover.png, itch/out/screenshots/*.png
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/itch/out/screenshots"
PORT=5242
SES=runeway-shots
export AGENT_BROWSER_HEADED=1 # il Chromium senza finestra (rendering software) regge male il WebGL
mkdir -p "$OUT" build/web
godot --headless --path . --export-release Web build/web/index.html >/dev/null 2>&1
(cd build/web && python3 -m http.server $PORT >/dev/null 2>&1) &
SRV=$!
trap 'kill $SRV 2>/dev/null; agent-browser --session $SES close >/dev/null 2>&1 || true' EXIT
until curl -s -o /dev/null localhost:$PORT/; do sleep 0.5; done
ab() { agent-browser --session $SES "$@" >/dev/null; }

ab set viewport 1280 720 1
ab open "http://localhost:$PORT/?cover&mute&fresh"
sleep 10
ab screenshot "$PWD/build/cover-raw.png"
# 630x500: ritaglio attorno a logo ed eroe
uv run --with pillow python - <<'PY'
from PIL import Image
im = Image.open("build/cover-raw.png").convert("RGB")
w, h = im.size
cw = int(h * 630 / 500)
x0 = (w - cw) // 2
im.crop((x0, 0, x0 + cw, h)).resize((630, 500), Image.LANCZOS).save("itch/cover.png")
PY

ab open "http://localhost:$PORT/?mute&fresh"
sleep 8
ab screenshot "$OUT/01-titolo.png"
n=2
for b in "0 valle" "1 montagna" "2 caverna" "3 ponti"; do
  set -- $b
  ab open "http://localhost:$PORT/?mute&fresh&bot&biome=$1&seed=$((11 + $1))"
  sleep 16
  ab screenshot "$OUT/0$n-$2.png"
  n=$((n + 1))
done
ab open "http://localhost:$PORT/?mute&fresh&bot&biome=0&seed=5&power=iper"
sleep 12
ab screenshot "$OUT/06-ipervelocita.png"
ab open "http://localhost:$PORT/?mute&fresh&ui=wardrobe&skin=volpe"
sleep 8
ab screenshot "$OUT/07-guardaroba.png"
ls "$OUT"
