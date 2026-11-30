#!/usr/bin/env bash
# Screenshot di ogni bioma dal gioco vero, accanto alla tavola del concept: build/confronto-<bioma>.png
cd "$(dirname "$0")/.."
tools/shots.sh "${1:-10}" >/dev/null  # senza finestre (Chrome senza finestra)
uv run --with pillow python - <<'PY'
from PIL import Image
pairs = [("01-gameplay", 0), ("02-montagna", 1), ("04-caverna", 2), ("03-ponti", 3)]
for c, b in pairs:
    a = Image.open(f"concept/{c}.png").convert("RGB").resize((960, 540), Image.LANCZOS)
    g = Image.open(f"build/shots/bioma{b}.png").convert("RGB").resize((960, 540), Image.NEAREST)
    s = Image.new("RGB", (1920, 540))
    s.paste(a, (0, 0)); s.paste(g, (960, 0))
    s.save(f"build/confronto-{b}-{c}.png")
print("ok")
PY
