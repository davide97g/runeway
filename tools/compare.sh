#!/usr/bin/env bash
# Screenshot di ogni bioma dal gioco vero accanto al riquadro del concept giocattolo (concept/toy/03-mondi.png,
# quattro mondi in una tavola 2x2): build/confronto-<bioma>.png
cd "$(dirname "$0")/.."
tools/shots.sh "${1:-10}" >/dev/null  # senza finestre (Chrome senza finestra)
uv run --with pillow python - <<'PY'
from PIL import Image
c = Image.open("concept/toy/03-mondi.png").convert("RGB")
w, h = c.size
boxes = [(0, 0), (1, 0), (0, 1), (1, 1)]  # valle, montagna, caverna, ponti
for b, (bx, by) in enumerate(boxes):
    a = c.crop((bx * w // 2, by * h // 2, (bx + 1) * w // 2, (by + 1) * h // 2)).resize((540, 540), Image.LANCZOS)
    g = Image.open(f"build/shots/bioma{b}.png").convert("RGB").resize((960, 540), Image.LANCZOS)
    s = Image.new("RGB", (1500, 540))
    s.paste(a, (0, 0)); s.paste(g, (540, 0))
    s.save(f"build/confronto-{b}.png")
print("ok")
PY
