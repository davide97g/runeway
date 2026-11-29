# Dalle immagini grandi di Codex (tools/raw) agli asset del gioco in pixel veri.
# uv run --with pillow --with numpy python tools/process.py [nome...]
#  - tex_*: ritaglio centrale, riduzione a NxN, bordi resi ripetibili, tavolozza
#  - card_*: magenta -> trasparente, ritaglio al contenuto, riduzione all'altezza in pixel, tavolozza
#  - pano_*: riduzione a 640x360, cucitura orizzontale (dissolvenza delle due estremità), tavolozza
#  - title_bg: 480x270
import sys
import numpy as np
from PIL import Image

RAW = "tools/raw/"
PAL = Image.open("assets/palette.png").convert("RGB")
PALC = np.array(PAL).reshape(-1, 3).astype(np.float32)

TEX = {"tex_stone": 64, "tex_wall": 64, "tex_cliff": 64, "tex_cave": 64, "tex_planks": 64, "tex_leaves": 64}
# altezza massima in pixel; se la griglia nativa del disegno è più piccola si usa quella (pixel veri, niente sfocato)
CARDS = {"card_ruin": 224, "card_island": 128, "card_tree": 224, "card_bush": 72, "card_pine": 160, "card_spire": 256,
         "card_statue": 192, "card_crystals": 112, "card_mushrooms": 96, "card_bigisland": 256, "card_ferns": 80,
         "card_flowers": 72, "card_lilypads": 48}


def native_block(im):
    """Lato del 'pixel' del disegno di Codex: mediana delle corse di colore uguale lungo le righe."""
    a = np.array(im.convert("RGB")).astype(np.int32)
    runs = []
    for y in range(0, a.shape[0], max(1, a.shape[0] // 64)):
        row = a[y]
        d = np.abs(np.diff(row, axis=0)).sum(1) > 24
        idx = np.flatnonzero(d)
        if len(idx) > 2:
            runs += list(np.diff(idx))
    if not runs:
        return 1
    r = np.array(runs)
    r = r[(r >= 2) & (r <= 24)]
    return int(np.median(r)) if len(r) else 1
PANOS = ["pano_forest", "pano_mountain", "pano_cave", "pano_sky"]


def quant(arr, alpha=None, strength=1.0):
    """Ogni pixel al colore più vicino della tavolozza (pesi come nello shader)."""
    a = arr.reshape(-1, 3).astype(np.float32)
    w = np.array([0.9, 1.2, 0.7], np.float32)
    d = (((a[:, None, :] - PALC[None, :, :]) * w) ** 2).sum(-1)
    q = PALC[d.argmin(1)]
    q = a + (q - a) * strength
    return q.reshape(arr.shape).clip(0, 255).astype(np.uint8)


def tileable(img, band=6):
    a = np.array(img).astype(np.float32)
    h, w = a.shape[:2]
    for i in range(band):
        t = 0.5 * (1 - i / band)
        # colonne e righe vicino al bordo verso il lato opposto
        a[:, i] = a[:, i] * (1 - t) + a[:, w - 1 - i] * t
        a[:, w - 1 - i] = a[:, w - 1 - i] * (1 - t) + a[:, i] * t
        a[i, :] = a[i, :] * (1 - t) + a[h - 1 - i, :] * t
        a[h - 1 - i, :] = a[h - 1 - i, :] * (1 - t) + a[i, :] * t
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def do_tex(name, n):
    im = Image.open(RAW + name + ".png").convert("RGB")
    w, h = im.size
    s = min(w, h)
    im = im.crop(((w - s) // 2, (h - s) // 2, (w + s) // 2, (h + s) // 2)).resize((n, n), Image.BOX)
    im = tileable(im)
    Image.fromarray(quant(np.array(im))).save(f"assets/tex/{name[4:]}.png")


def key_magenta(im):
    a = np.array(im.convert("RGB")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (np.minimum(r, b) - g)
    alpha = np.where(mag > 70, 0, 255).astype(np.uint8)
    # bordo: togli la tinta magenta residua
    edge = (mag > 25) & (alpha > 0)
    a[edge, 0] = np.minimum(a[edge, 0], a[edge, 1] + 20)
    a[edge, 2] = np.minimum(a[edge, 2], a[edge, 1] + 30)
    out = np.dstack([a.clip(0, 255).astype(np.uint8), alpha])
    return Image.fromarray(out, "RGBA")


def do_card(name, hpx):
    im = key_magenta(Image.open(RAW + name + ".png"))
    bbox = im.getchannel("A").getbbox()
    im = im.crop(bbox)
    w, h = im.size
    wpx = max(1, round(w * hpx / h))
    # premoltiplica per non avere aloni scuri, riduci, soglia l'alfa
    a = np.array(im).astype(np.float32)
    al = a[..., 3:4] / 255.0
    pm = Image.fromarray(np.dstack([(a[..., :3] * al), a[..., 3]]).clip(0, 255).astype(np.uint8), "RGBA")
    sm = np.array(pm.resize((wpx, hpx), Image.BOX)).astype(np.float32)
    al2 = sm[..., 3:4] / 255.0
    rgb = np.where(al2 > 0.01, sm[..., :3] / np.maximum(al2, 0.01), 0)
    alpha = np.where(sm[..., 3] > 110, 255, 0).astype(np.uint8)
    rgb = quant(rgb.clip(0, 255).astype(np.uint8))
    rgb[alpha == 0] = 0
    Image.fromarray(np.dstack([rgb, alpha]), "RGBA").save(f"assets/cards/{name[5:]}.png")
    print(name, wpx, hpx)


def do_pano(name):
    im = Image.open(RAW + name + ".png").convert("RGB").resize((720, 405), Image.BOX)
    a = np.array(im).astype(np.float32)
    band = 80
    w = a.shape[1]
    out = a[:, : w - band].copy()
    ramp = np.linspace(0, 1, band)[None, :, None]
    out[:, :band] = a[:, w - band:] * (1 - ramp) + a[:, :band] * ramp
    Image.fromarray(quant(out.clip(0, 255).astype(np.uint8))).save(f"assets/pano/{name[5:]}.png")


def do_title():
    im = Image.open(RAW + "title_bg.png").convert("RGB").resize((480, 270), Image.BOX)
    Image.fromarray(quant(np.array(im))).save("assets/ui/title_bg.png")


only = set(sys.argv[1:])
import os
for n, s in TEX.items():
    if (not only or n in only) and os.path.exists(RAW + n + ".png"):
        do_tex(n, s)
for n, s in CARDS.items():
    if (not only or n in only) and os.path.exists(RAW + n + ".png"):
        do_card(n, s)
for n in PANOS:
    if (not only or n in only) and os.path.exists(RAW + n + ".png"):
        do_pano(n)
if (not only or "title_bg" in only) and os.path.exists(RAW + "title_bg.png"):
    do_title()
print("ok")
