# Tavolozza dal concept: k-means (quantize di Pillow) su 01-04 + personaggio -> assets/palette.png (N x 1)
import sys
from PIL import Image
N = int(sys.argv[1]) if len(sys.argv) > 1 else 40
import glob
srcs = [f"concept/{n}.png" for n in ["01-gameplay", "03-ponti", "04-caverna", "05-personaggio"]]
srcs += ["concept/ref/stile2-chibi.png", "concept/ref/stile2-chibi.png"]  # pesa doppio: colori saturi
srcs += sorted(glob.glob("tools/raw/pano_*.png")) + sorted(glob.glob("tools/raw/tex_*.png")) + ["tools/raw/title_bg.png"]
imgs = []
for f in srcs:
    im = Image.open(f).convert("RGB").resize((480, 270), Image.BOX)
    imgs.append(im)
for f in sorted(glob.glob("tools/raw/card_*.png")):
    im = Image.open(f).convert("RGB").resize((480, 270), Image.BOX)
    a = __import__("numpy").array(im)
    mag = (a[..., 0].astype(int) > 200) & (a[..., 2].astype(int) > 200) & (a[..., 1].astype(int) < 90)
    a[mag] = a[~mag].mean(0).astype("uint8") if (~mag).any() else 0
    imgs.append(Image.fromarray(a))
sheet = Image.new("RGB", (480, 270 * len(imgs)))
for i, im in enumerate(imgs):
    sheet.paste(im, (0, 270 * i))
q = sheet.quantize(N, method=Image.Quantize.KMEANS if hasattr(Image.Quantize, "KMEANS") else 0, kmeans=4)
pal = q.getpalette()[: N * 3]
cols = [tuple(pal[i:i + 3]) for i in range(0, N * 3, 3)]
# extra: colori di accento (rosa dei fiori, gialli delle lucciole)
cols_extra = [(255, 160, 190), (250, 120, 160), (255, 230, 120), (255, 250, 200), (255, 222, 196), (246, 196, 170), (226, 166, 146), (255, 176, 196), (120, 84, 64), (150, 104, 74), (92, 64, 52)]
# extra: colori di accento che il k-means perde (blu dei fiori/rune, ciano dei cristalli, ambra, scuri del nemico)
cols += [(120, 150, 235), (170, 210, 255), (230, 250, 255), (150, 240, 220), (240, 200, 120), (200, 110, 90),
         (40, 44, 60), (70, 60, 90), (250, 246, 230),
         # skin: autunno, notte, brina, druido, oro, volpe
         (176, 98, 58), (214, 140, 80), (120, 70, 50), (52, 58, 104), (92, 96, 160), (150, 140, 210),
         (196, 226, 240), (150, 60, 70), (220, 100, 100), (200, 160, 70), (250, 220, 130), (230, 120, 60),
         (90, 110, 60), (30, 32, 40), (123, 90, 64), (150, 115, 80), (100, 75, 55), (176, 140, 100)]
cols += cols_extra
cols.sort(key=lambda c: sum(c))
out = Image.new("RGB", (len(cols), 1))
out.putdata(cols)
out.save("assets/palette.png")
print(len(cols), cols)
