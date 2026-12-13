#!/usr/bin/env python3
"""Découpe d'une planche de salles intérieures (château / donjon) en arènes de combat.

    python3 tools/planches_salles.py prompts_sprites/interieurs/sylvestre_salles_chateau.png [--check] [--out DIR]

Entrée : planche 2048 × 2048, grille 2 × 2, une salle complète par case (voir
`prompts_sprites/interieurs/README.md`). Sortie par défaut : les quatre cases entières, JAMAIS recadrées,
dans `prototype/zimut/assets/sprites/decor/salles/<dossier de la Nation>/<type>/` :

    salle_1.png … salle_4.png    fond blanc retiré (alpha), case de 1024 px conservée telle quelle
    salles.json                  géométrie de l'arène, identique pour les quatre salles

La case est gardée entière parce que la géométrie de l'arène est verrouillée dans le prompt : losange de sol
aux coins (50 %/16 %), (5 %/50 %), (95 %/50 %), (50 %/88 %), aire jouable centrale, porte au coin haut. Le jeu
projette la grille de combat sur ce losange ; recadrer la case casserait ce repère.

`--check` ne découpe rien : il contrôle la planche (dimensions, quatre cases remplies, rien sur les bords,
mêmes empreintes dans les quatre cases) et sort en 1 si la planche est à refaire.
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GAME = os.path.join(ROOT, "prototype", "zimut")
DST = os.path.join(GAME, "assets", "sprites", "decor", "salles")

# Dossier de décor de la Nation dans le jeu (AdvIsoWorld.NATION_DIR, suffixe « _wk ») : c'est là que le jeu
# cherchera les salles quand les planches remplaceront les murs construits en code.
NATION = {"sylvestre": "sylve_wk", "brasier": "brasier_wk", "brumes": "brumes_wk", "cimes": "cimes_wk",
          "vents": "vents_wk", "ombres": "ombres_wk", "sables": "sables_wk", "marees": "marees_wk",
          "cristaux": "cristaux_wk", "rouages": "rouages_wk"}

SHEET = 2048
GRID = 2
CELL = SHEET // GRID

# Verrou de géométrie du prompt (fractions de la case) : le jeu s'y fie, ne pas le changer sans refaire les fiches.
FLOOR = [[0.50, 0.16], [0.95, 0.50], [0.50, 0.88], [0.05, 0.50]]
ARENA = [0.20, 0.33, 0.60, 0.34]          # x, y, largeur, hauteur de l'aire jouable (laissée vide)
PORTAL = [0.41, 0.16, 0.18, 0.22]          # porte du coin haut : futur portail vers la salle suivante
GRID_CELLS = 12                            # cases de combat tenues dans la largeur du losange de sol
ROLES = {
    "chateau": ["vestibule", "galerie", "sanctuaire", "salle_gardien"],
    "donjon": ["crypte", "oubliettes", "reserve", "antre_gardien"],
}


def key_white(rgb: np.ndarray, tol: int = 26) -> np.ndarray:
    """Alpha : le blanc relié au bord de la case devient transparent, bord adouci, couleurs décontaminées."""
    h, w, _ = rgb.shape
    near_white = (rgb.min(axis=2) > 255 - tol).astype(np.uint8)
    lab, n = ndi.label(near_white, structure=np.ones((3, 3), np.uint8))
    edge = set(np.unique(np.concatenate([lab[0, :], lab[-1, :], lab[:, 0], lab[:, -1]])).tolist())
    edge.discard(0)
    bg = np.isin(lab, list(edge)) & (near_white > 0)
    counts = np.bincount(lab.ravel())                       # grande plage blanche enfermée (ciel sous une arche)
    big = [i for i in range(1, n) if counts[i] > 40000 and i not in edge]
    if big:
        bg |= np.isin(lab, big) & (near_white > 0)
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    a = alpha.astype(np.float32)[..., None] / 255.0
    col = rgb.astype(np.float32)
    dec = np.where(a > 0.02, (col - (1.0 - a) * 255.0) / np.maximum(a, 0.02), col)
    return np.dstack([np.clip(dec, 0, 255).astype(np.uint8), alpha])


def cells(img: np.ndarray) -> list[np.ndarray]:
    return [img[cy * CELL:(cy + 1) * CELL, cx * CELL:(cx + 1) * CELL]
            for cy in range(GRID) for cx in range(GRID)]


def footprint(rgba: np.ndarray) -> tuple[int, int, int, int]:
    """Boîte du dessin dans la case ((x0, y0, x1, y1)), en pixels."""
    ys, xs = np.nonzero(rgba[..., 3] > 8)
    if not len(xs):
        return (0, 0, 0, 0)
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def check(sheet: np.ndarray) -> list[str]:
    """Défauts de la planche (liste vide = planche bonne à découper)."""
    bad: list[str] = []
    h, w, _ = sheet.shape
    if (w, h) != (SHEET, SHEET):
        bad.append("dimensions %d × %d au lieu de %d × %d" % (w, h, SHEET, SHEET))
    quads = cells(sheet) if (w, h) == (SHEET, SHEET) else []
    feet = []
    for i, q in enumerate(quads):
        non = q.mean(axis=2) < 235
        fill = float(non.mean())
        if fill < 0.05:
            bad.append("case %d presque vide (%.1f %% de dessin)" % (i + 1, fill * 100.0))
        if non[:, 0].any() or non[:, -1].any() or non[0, :].any() or non[-1, :].any():
            bad.append("case %d touche le bord de sa case" % (i + 1))
        feet.append(footprint(key_white(q)))
    if len(feet) == 4:
        w0 = feet[0][2] - feet[0][0]
        h0 = feet[0][3] - feet[0][1]
        for i, f in enumerate(feet[1:], start=2):
            dw = abs((f[2] - f[0]) - w0) / max(w0, 1)
            dh = abs((f[3] - f[1]) - h0) / max(h0, 1)
            if dw > 0.03 or dh > 0.03:
                bad.append("case %d : emprise %.0f × %.0f px, case 1 : %.0f × %.0f px (géométrie non verrouillée)"
                           % (i, f[2] - f[0], f[3] - f[1], w0, h0))
    return bad


def geometry(source: str, kind: str) -> dict:
    return {
        "source": source,
        "cell": CELL,
        "floor": FLOOR,
        "arena": ARENA,
        "portal": PORTAL,
        "grid": GRID_CELLS,
        "roles": ROLES.get(kind, []),
        "rooms": ["salle_%d.png" % (i + 1) for i in range(GRID * GRID)],
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("planche")
    ap.add_argument("--check", action="store_true", help="contrôle seulement, n'écrit rien")
    ap.add_argument("--out", default="", help="dossier de sortie (défaut : decor/salles/<nation_du_jeu>/<type>)")
    args = ap.parse_args()

    if not os.path.isfile(args.planche):
        print("planche absente : %s" % args.planche)
        return 1
    stem = os.path.splitext(os.path.basename(args.planche))[0]
    parts = stem.split("_")
    nation = parts[0] if parts else "inconnue"
    kind = parts[-1] if parts[-1] in ROLES else "chateau"

    sheet = np.array(Image.open(args.planche).convert("RGB"))
    bad = check(sheet)
    if bad:
        for b in bad:
            print("REJET " + b)
        return 1

    if args.check:
        print("%s : OK (4 salles, géométrie identique)" % stem)
        return 0

    out = args.out or os.path.join(DST, NATION.get(nation, nation), kind)
    os.makedirs(out, exist_ok=True)
    for i, q in enumerate(cells(sheet)):
        Image.fromarray(key_white(q), "RGBA").save(os.path.join(out, "salle_%d.png" % (i + 1)))
    geo = geometry(args.planche, kind)
    with open(os.path.join(out, "salles.json"), "w", encoding="utf-8") as f:
        json.dump(geo, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("%s -> %s (salle_1..4.png + salles.json)" % (stem, os.path.relpath(out, ROOT)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
