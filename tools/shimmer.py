# Misura lo "sfarfallio": per ogni coppia di fotogrammi consecutivi trova lo spostamento intero migliore e conta
# i pixel che restano diversi (cambiano forma, non solo posizione). Più basso = più stabile.
# uv run --with pillow --with numpy python tools/shimmer.py nome [nome...]
import glob, sys
import numpy as np
from PIL import Image

def residual(a, b, r=6):
    best = 1.0
    h, w = a.shape[:2]
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            A = a[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)]
            B = b[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
            d = (np.abs(A.astype(int) - B.astype(int)).sum(-1) > 30).mean()
            best = min(best, d)
    return best

for name in sys.argv[1:]:
    for part in ["eroe", "muro"]:
        fs = sorted(glob.glob(f"build/strips/{name}/{part}_*.png"))
        ims = [np.array(Image.open(f).convert("RGB")) for f in fs]
        res = [residual(ims[i], ims[i + 1]) for i in range(len(ims) - 1)]
        print(f"{name:12s} {part}: residuo medio {np.mean(res) * 100:5.2f}%  max {np.max(res) * 100:5.2f}%")
