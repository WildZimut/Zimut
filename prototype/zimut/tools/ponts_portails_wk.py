#!/usr/bin/env python3
"""Lot « ponts, portails, relief » (Mistral) -> assets/sprites/decor/<dossier>_wk/.

  prompts_sprites/ponts/<nation>_<bois|pierre|passerelle>.png  (1024 × 640, fond transparent, diagonale « \\ »)
      -> eau_pont_bois.webp, eau_pont_pierre.webp, eau_passerelle.webp
  prompts_sprites/portails/<nation>.png  (planche 2 × 2, fond blanc)
      -> portail_1.webp … portail_4.webp   (grand anneau sur socle, mur à anneau, petit anneau, porte)
  prompts_sprites/elevation/<nation>.png (planche 5 × 5, fond blanc)
      -> rel_chute, rel_eboulis, rel_aiguille, rel_arche (.webp) — voir RELIEF ; --tout garde rel_00 … rel_24

    python3 tools/ponts_portails_wk.py            # toutes les Nations
    python3 tools/ponts_portails_wk.py sylvestre brasier
"""
from __future__ import annotations

import importlib.util
import os
import sys

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.normpath(os.path.join(ROOT, "..", ".."))
SRC = os.path.join(REPO, "prompts_sprites")
DST = os.path.join(ROOT, "assets", "sprites", "decor")
OUT_DIR = {"sylvestre": "sylve_wk"}
NATIONS = ["sylvestre", "brasier", "brumes", "cimes", "cristaux", "marees", "ombres", "rouages", "sables", "vents"]
PONTS = {"bois": "eau_pont_bois", "pierre": "eau_pont_pierre", "passerelle": "eau_passerelle"}
BRIDGE_MAX_W = 768
# Éléments de relief repérés dans chaque planche (bloc_1..4 : blocs de falaise pleins, pour les plateaux) (rang de la case) -> nom stable utilisé par le jeu.
RELIEF = {
    "sylvestre": {"chute": 20, "eboulis": 21, "aiguille": 22, "arche": 23, "bloc_1": 0, "bloc_2": 2, "bloc_3": 4, "bloc_4": 7},
    "brasier": {"chute": 20, "eboulis": 21, "aiguille": 22, "arche": 23, "bloc_1": 6, "bloc_2": 7, "bloc_3": 13, "bloc_4": 14},
    "brumes": {"chute": 20, "eboulis": 21, "aiguille": 22, "arche": 23, "bloc_1": 0, "bloc_2": 4, "bloc_3": 5, "bloc_4": 6},
    "cimes": {"chute": 18, "eboulis": 23, "aiguille": 19, "arche": 22, "bloc_1": 0, "bloc_2": 1, "bloc_3": 2, "bloc_4": 4},
    "cristaux": {"chute": 18, "eboulis": 20, "aiguille": 21, "arche": 23, "bloc_1": 0, "bloc_2": 1, "bloc_3": 2, "bloc_4": 5},
    "marees": {"chute": 18, "eboulis": 19, "aiguille": 20, "arche": 21, "bloc_1": 0, "bloc_2": 3, "bloc_3": 4, "bloc_4": 6},
    "ombres": {"chute": 20, "eboulis": 21, "aiguille": 22, "arche": 23, "bloc_1": 0, "bloc_2": 2, "bloc_3": 4, "bloc_4": 6},
    "rouages": {"eboulis": 21, "bloc_1": 0, "bloc_2": 1, "bloc_3": 2, "bloc_4": 7},
    "sables": {"chute": 20, "eboulis": 21, "aiguille": 22, "arche": 23, "bloc_1": 0, "bloc_2": 2, "bloc_3": 5, "bloc_4": 7},
    "vents": {"eboulis": 19, "aiguille": 20, "arche": 22, "bloc_1": 0, "bloc_2": 2, "bloc_3": 4, "bloc_4": 6},
}


def _load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


dp = _load("dp", os.path.join(ROOT, "tools", "decor_planches.py"))


def trim(rgba: np.ndarray, pad: int = 2) -> np.ndarray:
    ys, xs = np.nonzero(rgba[..., 3] > 8)
    return rgba[max(0, ys.min() - pad):ys.max() + 1 + pad, max(0, xs.min() - pad):xs.max() + 1 + pad]


def drop_cast_shadow(rgba: np.ndarray) -> np.ndarray:
    """Ombre portée grise (gris clair peu saturé) collée à l'objet : retirée si elle touche le fond."""
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    a = rgba[..., 3]
    shade = (hsv[..., 1] < 26) & (hsv[..., 2] > 140) & (hsv[..., 2] < 236) & (a > 20)
    clear = a <= 20
    n, lab = cv2.connectedComponents(shade.astype(np.uint8), connectivity=4)
    near = cv2.dilate(clear.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    touch = set(np.unique(lab[near & shade]).tolist()) - {0}
    out = rgba.copy()
    h = rgba.shape[0]
    rm = np.isin(lab, list(touch))
    rm[: int(h * 0.35)] = False           # l'ombre est au sol : on ne touche pas au haut de l'objet
    out[..., 3] = np.where(rm, 0, a)
    out[..., 3] = cv2.morphologyEx(out[..., 3], cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    return trim(out)


def ponts(nat: str, out: str) -> int:
    n = 0
    for kind, name in PONTS.items():
        p = os.path.join(SRC, "ponts", f"{nat}_{kind}.png")
        if not os.path.exists(p):
            continue
        im = cv2.imread(p, cv2.IMREAD_UNCHANGED)
        rgba = trim(cv2.cvtColor(im, cv2.COLOR_BGRA2RGBA))
        if rgba.shape[1] > BRIDGE_MAX_W:
            s = BRIDGE_MAX_W / rgba.shape[1]
            rgba = cv2.resize(rgba, (BRIDGE_MAX_W, round(rgba.shape[0] * s)), interpolation=cv2.INTER_AREA)
        dp.save_png(os.path.join(out, name + ".webp"), rgba)
        n += 1
    return n


def planche(nat: str, kind: str, cols: int, prefix: str, out: str, start: int, fmt: str) -> int:
    p = os.path.join(SRC, kind, f"{nat}.png")
    if not os.path.exists(p):
        return 0
    img = cv2.cvtColor(cv2.imread(p), cv2.COLOR_BGR2RGB)
    cells = dp.grid_cells(img, cols)
    for k, box in sorted(cells.items()):
        sp = dp.cut_sprite(img, box, kind == "portails")
        if kind == "portails":
            sp = drop_cast_shadow(sp)
        dp.save_png(os.path.join(out, (prefix + fmt) % (k + start) + ".webp"), sp)
    return len(cells)


def main(nations: list[str]) -> None:
    for nat in nations or NATIONS:
        out = os.path.join(DST, OUT_DIR.get(nat, nat + "_wk"))
        a = ponts(nat, out)
        b = planche(nat, "portails", 2, "portail_", out, 1, "%d")
        c = planche(nat, "elevation", 5, "rel_", out, 0, "%02d")
        for name, k in RELIEF.get(nat, {}).items():
            src = os.path.join(out, "rel_%02d.webp" % k)
            if os.path.exists(src):
                with open(src, "rb") as fi, open(os.path.join(out, "rel_" + name + ".webp"), "wb") as fo:
                    fo.write(fi.read())
        if "--tout" not in sys.argv:
            # seules les pièces nommées servent au jeu pour l'instant (APK léger) ; --tout garde toute la planche
            for k in range(25):
                f = os.path.join(out, "rel_%02d.webp" % k)
                if os.path.exists(f):
                    os.remove(f)
        print(f"  {nat} : {a} ponts, {b} portails, {c} éléments de relief -> {os.path.relpath(out, ROOT)}")


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if not a.startswith("--")])
