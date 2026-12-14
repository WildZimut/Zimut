#!/usr/bin/env python3
"""Planches de fortifications (Mistral) -> assets/sprites/decor/<dossier>_wk/.

  prompts_sprites/chateaux/<nation>.png    (5 x 5, cases 400 px, marge/gouttiere 8 px) -> fort_01..fort_25.webp
  prompts_sprites/murailles/<nation>.png   (4 x 4, fond blanc) -> mur_01..mur_16.webp
  prompts_sprites/ponts_levis/<nation>.png (4 x 4, fond blanc) -> levi_01..levi_16.webp
  prompts_sprites/marches/<nation>.png    (4 x 4, fond blanc) -> mar_01..mar_16.webp

Ordre de lecture ligne par ligne. Fond blanc retiré (alpha), détourage serré, webp qualité 92.

    python3 tools/fort_wk.py            # toutes les Nations
    python3 tools/fort_wk.py sylvestre brasier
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

NATIONS = ["sylvestre", "brasier", "brumes", "cimes", "cristaux", "marees", "ombres", "rouages", "sables", "vents"]
OUT_DIR = {"sylvestre": "sylve_wk"}          # idem ponts_portails_wk.py / NATION_DIR (Forêt -> sylve_wk)

SHEETS = [("chateaux", "fort", 5), ("murailles", "mur", 4), ("ponts_levis", "levi", 4), ("marches", "mar", 4)]
MAX_H = 640          # les pièces 3x3 (donjon, bastion, porte) montent haut


def _load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


dp = _load("dp", os.path.join(ROOT, "tools", "decor_planches.py"))


def cut_sheet(png_path: str, prefix: str, out_dir: str, cols: int = 4) -> int:
    img = cv2.imread(png_path, cv2.IMREAD_COLOR)
    if img is None:
        raise RuntimeError("lecture impossible: " + png_path)
    img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    # grille fixe 4 x 4 : les planches sont générées en 2048 x 2048, cases exactes de 512 px
    if cols == 5:
        # chateaux v2 : grille 5 x 5 uniforme, marge/gouttiere 8 px, cases de 400 px (8 + 5*408 = 2048)
        boxes = [(8 + x * 408, 8 + y * 408, 400, 400) for y in range(5) for x in range(5)]
    else:
        cw, ch = img.shape[1] // cols, img.shape[0] // cols
        boxes = [(x * cw, y * ch, cw, ch) for y in range(cols) for x in range(cols)]
    n = 0
    for rank, box in enumerate(boxes, start=1):   # ordre de lecture : ligne par ligne, gauche -> droite
        x, y, w, h = box
        if (255 - img[y:y + h, x:x + w].min(axis=2) > 14).sum() < 50:
            print("!! case vide ignorée: %s #%02d" % (os.path.basename(png_path), rank))
            continue
        rgba = dp.cut_sprite(img, box, keep_holes=False)
        if rgba.shape[0] > MAX_H:
            s = MAX_H / rgba.shape[0]
            rgba = cv2.resize(rgba, (max(1, round(rgba.shape[1] * s)), MAX_H), interpolation=cv2.INTER_AREA)
        path = os.path.join(out_dir, "%s_%02d.webp" % (prefix, rank))
        dp.save_png(path, rgba)
        n += 1
    return n


def main(nations: list[str]) -> None:
    for nat in nations:
        out_dir = os.path.join(DST, OUT_DIR.get(nat, nat + "_wk"))
        os.makedirs(out_dir, exist_ok=True)
        for sheet, prefix, cols in SHEETS:
            png = os.path.join(SRC, sheet, "%s.png" % nat)
            if not os.path.exists(png):
                print("!! planche manquante:", png)
                continue
            n = cut_sheet(png, prefix, out_dir, cols)
            print("%s/%s -> %d sprites %s_* dans %s" % (sheet, nat, n, prefix, os.path.basename(out_dir)))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    main(args if args else NATIONS)
