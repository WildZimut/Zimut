#!/usr/bin/env python3
"""Prépare les planches d'effets de combat (prompts_sprites/effets_combat) pour le jeu.

- fond magenta #FF00FF -> transparence (clé chroma + suppression du liseré magenta) ;
- fond noir -> alpha = luminosité (affichage additif ou normal) ;
- recadrage sur le contenu (les groupes listés partagent le même cadre), 512 px max.
Sortie : assets/vfx_combat/<nom>.png
Lancement : python3 tools/vfx_combat.py  (depuis prototype/zimut)
"""
import os, sys
import numpy as np
from PIL import Image

SRC = os.path.join("..", "..", "prompts_sprites", "effets_combat")
DST = os.path.join("assets", "vfx_combat")
MAXSZ = 512
# planches à découper en éléments séparés (composantes connexes, celles qui touchent le bord sont ignorées)
SPLIT = {"eclairs": "eclair", "eclats_roche": "eclat", "feuilles": "feuille"}
GROUPS = [["plante_carnivore_bouton", "plante_carnivore_ouverte", "plante_carnivore_fermee"]]


def key(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0
    corner = a[:8, :8].reshape(-1, 3).mean(0)
    if corner[0] > 0.8 and corner[2] > 0.8 and corner[1] < 0.2:      # magenta
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        m = np.minimum(r, b) - g                                        # « magentitude »
        alpha = 1.0 - np.clip((m - 0.25) / 0.5, 0.0, 1.0)
        alpha = np.where(m > 0.75, 0.0, alpha)
        safe = np.maximum(alpha, 1e-3)[..., None]
        bg = np.array([1.0, 0.0, 1.0])
        rgb = (a - (1.0 - alpha)[..., None] * bg) / safe
        rgb = np.clip(rgb, 0.0, 1.0)
        # liseré : retire le surplus rouge+bleu par rapport au vert sur les bords
        edge = (alpha < 0.98)[..., None]
        ex = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1], 0, 1)[..., None]
        rgb = np.where(edge, rgb - ex * np.array([0.6, 0.0, 0.6]), rgb)
        kind = "solid"
    elif corner[1] > 0.8 and corner[0] < 0.3 and corner[2] < 0.3:      # vert #00FF00
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        m = g - np.maximum(r, b)
        alpha = 1.0 - np.clip((m - 0.25) / 0.5, 0.0, 1.0)
        safe = np.maximum(alpha, 1e-3)[..., None]
        rgb = np.clip((a - (1.0 - alpha)[..., None] * np.array([0.0, 1.0, 0.0])) / safe, 0, 1)
        edge = (alpha < 0.98)[..., None]
        ex = np.clip(rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2]), 0, 1)[..., None]
        rgb = np.where(edge, rgb - ex * np.array([0.0, 0.7, 0.0]), rgb)
        kind = "solid"
    else:                                                               # noir -> lumière
        a = np.clip(a - corner[None, None, :] - 0.01, 0.0, 1.0)         # fond « presque noir » ramené à 0
        lum = a.max(axis=2)
        alpha = np.clip((lum - 0.03) / 0.97, 0.0, 1.0)
        rgb = np.clip(a / np.maximum(lum, 1e-3)[..., None], 0, 1)
        kind = "glow"
    rgba = np.dstack([np.clip(rgb, 0, 1), alpha])
    return rgba, kind


def bbox(alpha, thr=0.06, pad=10):
    ys, xs = np.where(alpha > thr)
    h, w = alpha.shape
    return (max(0, xs.min() - pad), max(0, ys.min() - pad), min(w, xs.max() + pad + 1), min(h, ys.max() + pad + 1))


def save(rgba, box, name):
    x0, y0, x1, y1 = box
    im = Image.fromarray((rgba[y0:y1, x0:x1] * 255).astype(np.uint8), "RGBA")
    s = MAXSZ / max(im.size)
    if s < 1:
        im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    im.save(os.path.join(DST, name + ".png"), optimize=True)
    return im.size


# planches 3072x1024 en trois cases : elles remplacent les images séparées du même nom
PLANCHES = {"plante_carnivore_planche": ["plante_carnivore_bouton", "plante_carnivore_ouverte", "plante_carnivore_fermee"]}


def main():
    os.makedirs(DST, exist_ok=True)
    names = sorted(f[:-4] for f in os.listdir(SRC) if f.endswith(".png") and not f.endswith("_planche.png"))
    data = {n: key(os.path.join(SRC, n + ".png")) for n in names}
    for pl, parts in PLANCHES.items():
        path = os.path.join(SRC, pl + ".png")
        if os.path.exists(path):
            rgba, kind = key(path)
            w = rgba.shape[1] // len(parts)
            for i, n in enumerate(parts):
                data[n] = (rgba[:, i * w:(i + 1) * w], kind)
    grouped = {}
    for g in GROUPS:
        boxes = [bbox(data[n][0][..., 3]) for n in g if n in data]
        if boxes:
            u = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
            for n in g:
                grouped[n] = u
    for n in names:
        rgba, kind = data[n]
        if n in SPLIT:
            print(f"{n:28s} {kind:5s} (découpée)")
            split(rgba, SPLIT[n])
            continue
        sz = save(rgba, grouped.get(n) or bbox(rgba[..., 3]), n)
        print(f"{n:28s} {kind:5s} {sz}")


def split(rgba, prefix):
    from scipy import ndimage
    a = rgba[..., 3]
    lab, cnt = ndimage.label(ndimage.binary_dilation(a > 0.06, iterations=6))
    h, w = a.shape
    k = 0
    for sl in ndimage.find_objects(lab):
        ys, xs = sl
        if ys.start <= 1 or xs.start <= 1 or ys.stop >= h - 1 or xs.stop >= w - 1:
            continue
        if (ys.stop - ys.start) * (xs.stop - xs.start) < 2500:
            continue
        k += 1
        piece = rgba.copy()
        mask = np.zeros_like(a, dtype=bool)
        mask[sl] = lab[sl] == lab[sl][lab[sl] > 0][0]
        piece[..., 3] = np.where(mask, piece[..., 3], 0.0)
        bx = bbox(piece[..., 3])
        if (bx[2] - bx[0]) < 80 or (bx[3] - bx[1]) < 80:
            k -= 1
            continue
        print("   ", prefix, k, save(piece, bbox(piece[..., 3]), "%s_%d" % (prefix, k)))


if __name__ == "__main__":
    main()
