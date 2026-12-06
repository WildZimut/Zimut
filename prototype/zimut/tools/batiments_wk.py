#!/usr/bin/env python3
"""Lot 2 « bâtiments et vie de village » : planches prompts_sprites/batiments/<nation>_<planche>.png
(habitations, artisans, places, eau, accessoires ; fete_foraine commune) -> assets/sprites/decor/<dossier>_wk/
<rôle>.webp (préfixes hab_, art_, pl_, eau_, acc_, fete_). Les rôles viennent de
prompts_sprites/mistral/batiments/generer.py (ordre des cases).

    python3 tools/batiments_wk.py sylvestre brasier      # fete pour poser la fête foraine (dossier commun)
"""
from __future__ import annotations

import importlib.util
import os
import sys

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.normpath(os.path.join(ROOT, "..", ".."))
SRC = os.path.join(REPO, "prompts_sprites", "batiments")


def _load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


dp = _load("dp", os.path.join(ROOT, "tools", "decor_planches.py"))
wk = _load("wk", os.path.join(ROOT, "tools", "decor_wk.py"))
gen = _load("gen", os.path.join(REPO, "prompts_sprites", "mistral", "batiments", "generer.py"))

KINDS = {kind: (g, [f[0] for f in forms]) for kind, _, g, forms in gen.KINDS}
OPEN = {"eau_pont_pierre", "eau_pont_bois", "eau_passerelle", "eau_ponton", "acc_fanions", "acc_linge",
        "acc_potelets", "acc_cloture", "eau_sechoir", "pl_lampadaire", "fete_guirlande"}
# Planches dont les objets reposent sur une plaque de sol pleine (beige) à retirer.
PAD = {("brasier", "artisans")}
# Planches avec un losange de sol au trait fin ou des étiquettes : traits fins retirés.
THIN = {"artisans", "places", "eau"}
# Planches régulières mal lues par l'ordre de lecture (objet très haut + étiquettes) : grille directe.
GRID = {("brasier", "eau")}


def drop_shadows(rgba: np.ndarray) -> np.ndarray:
    """Retire les petites taches claires peu saturées détachées de l'objet (ombres de pied, empreintes)."""
    a = rgba[..., 3]
    n, lab, st, _ = cv2.connectedComponentsWithStats((a > 20).astype(np.uint8), connectivity=8)
    if n <= 2:
        return rgba
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)
    big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    keep = np.zeros_like(a, bool)
    for i in range(1, n):
        m = lab == i
        if i != big:
            sat, val = hsv[..., 1][m].mean() / 255, hsv[..., 2][m].mean() / 255
            if (sat < 0.22 and val > 0.62) or st[i, cv2.CC_STAT_AREA] < st[big, cv2.CC_STAT_AREA] * 0.03:
                continue
        keep |= m
    out = rgba.copy()
    out[..., 3] = np.where(keep, a, 0)
    ys, xs = np.nonzero(out[..., 3] > 8)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def remove_plate(rgba: np.ndarray) -> np.ndarray:
    """Plaque de sol en losange sous un bâtiment : pixels beige clair de la moitié basse reliés au bord."""
    h = rgba.shape[0]
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    hue, sat, val = hsv[..., 0] * 2.0, hsv[..., 1] / 255.0, hsv[..., 2] / 255.0
    cand = (hue > 18) & (hue < 60) & (sat < 0.40) & (val > 0.70) & (rgba[..., 3] > 0)
    cand[: int(h * 0.45)] = False
    # garder seulement les zones de plaque reliées au contour transparent (pas les murs crème au milieu)
    n, lab = cv2.connectedComponents(cand.astype(np.uint8), connectivity=8)
    edge = cv2.dilate((rgba[..., 3] < 30).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    touch = set(np.unique(lab[edge & cand]).tolist()) - {0}
    plate = np.isin(lab, list(touch))
    out = rgba.copy()
    a = out[..., 3].copy()
    a[plate] = 0
    opened = cv2.morphologyEx(a, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    a[int(h * 0.45):] = opened[int(h * 0.45):]
    out[..., 3] = a
    return drop_shadows(out)


def cut(nation: str, kind: str, grid: int, names: list[str], out: str) -> None:
    path = next((p for p in (os.path.join(SRC, f"{nation}_{kind}{e}") for e in (".png", ".jpg", ".webp"))
                 if os.path.exists(p) and cv2.imread(p) is not None), "")
    if not path:
        print(f"  {nation} {kind} : planche absente")
        return
    img = dp.strip_lines(cv2.cvtColor(cv2.imread(path), cv2.COLOR_BGR2RGB))
    cells = dp.grid_cells(img, grid) if (nation, kind) in GRID else dp.find_objects(img, grid, len(names))
    missing = [names[k] for k in range(len(names)) if k not in cells]
    for k, b in sorted(cells.items()):
        if k >= len(names):
            continue
        name = names[k]
        sp = dp.cut_sprite(img, b, name in OPEN)
        if kind in THIN:
            sp = wk.remove_thin(sp)
        if (nation, kind) in PAD:
            sp = remove_plate(sp)
        sp = drop_shadows(sp)
        dp.save_png(os.path.join(out, name + ".webp"), wk.enlarge(sp))
    print(f"  {nation} {kind} : {len(cells)} éléments -> {os.path.relpath(out, ROOT)}"
          + (f" (absents : {', '.join(missing)})" if missing else ""))


def main(nations: list[str]) -> None:
    for nat in nations:
        if nat == "fete":
            cut("fete", "foraine", 4, [r for r, _, _ in gen.FETE], os.path.join(wk.DST, "fete_wk"))
            continue
        out = os.path.join(wk.DST, wk.OUT_DIR.get(nat, nat + "_wk"))
        for kind, (g, names) in KINDS.items():
            cut(nat, kind, g, names, out)


if __name__ == "__main__":
    main(sys.argv[1:] or ["sylvestre"])
