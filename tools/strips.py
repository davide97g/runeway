# Dalle catture di --strip (build/strips/<nome>/) a GIF e strisce di fotogrammi, prima/dopo affiancati.
# uv run --with pillow python tools/strips.py nome_prima nome_dopo [uscita]
import glob, sys
from PIL import Image

a, b = sys.argv[1], sys.argv[2]
out = sys.argv[3] if len(sys.argv) > 3 else f"build/{b}"
for part in ["eroe", "muro"]:
    fa = sorted(glob.glob(f"build/strips/{a}/{part}_*.png"))
    fb = sorted(glob.glob(f"build/strips/{b}/{part}_*.png"))
    n = min(len(fa), len(fb))
    frames = []
    for i in range(n):
        ia, ib = Image.open(fa[i]).convert("RGB"), Image.open(fb[i]).convert("RGB")
        w, h = ia.size
        f = Image.new("RGB", (w * 2 + 8, h), (255, 255, 255))
        f.paste(ia, (0, 0)); f.paste(ib, (w + 8, 0))
        frames.append(f.resize((f.width * 2, f.height * 2), Image.NEAREST))
    frames[0].save(f"{out}-{part}.gif", save_all=True, append_images=frames[1:], duration=1000 // 30, loop=0)
    # striscia: 10 fotogrammi consecutivi, prima sopra e dopo sotto
    k = min(10, n)
    w, h = Image.open(fa[0]).size
    s = Image.new("RGB", (w * k, h * 2 + 6), (255, 255, 255))
    for i in range(k):
        s.paste(Image.open(fa[i]).convert("RGB"), (i * w, 0))
        s.paste(Image.open(fb[i]).convert("RGB"), (i * w, h + 6))
    s.save(f"{out}-{part}-striscia.png")
print("ok", out)
