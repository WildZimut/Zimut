#!/usr/bin/env python3
"""Décor « façon Wakfu » d'une Nation : planches prompts_sprites/decors_wk/<nation>_vegetation.* et _elements.*
(grilles 5 × 5 sur fond blanc, ordre du prompt) -> assets/sprites/decor/<dossier>_wk/<rôle>.png.

Les planches envoyées par le chat sont petites (≈ 180 px par objet) : chaque élément est agrandi ×2
(bicubique + accentuation douce), ce qui garde des aplats nets dans ce style dessiné.

    python3 tools/decor_wk.py [nation]          # défaut : sylvestre -> decor/sylve_wk/
"""
from __future__ import annotations

import importlib.util
import os
import sys

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.normpath(os.path.join(ROOT, "..", "..", "prompts_sprites", "decors_wk"))
DST = os.path.join(ROOT, "assets", "sprites", "decor")
_spec = importlib.util.spec_from_file_location("dp", os.path.join(ROOT, "tools", "decor_planches.py"))
dp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(dp)

OUT_DIR = {"sylvestre": "sylve_wk"}
VEGETATION = [
    "arbre", "arbre_2", "arbre_3", "arbre_4", "sapin",
    "sapin_2", "saule", "arbre_ancien", "buisson", "buisson_2",
    "buisson_3", "haie", "ble", "soja", "mais",
    "potager", "meule", "cloture", "epouvantail", "herbe",
    "herbe_2", "fougeres", "fleur", "rocher_mousse", "souche_champignons",
]
ELEMENTS = [
    "maison", "tour", "dome", "forge", "echoppe",
    "maison_2", "tour_2", "mausolee", "souche", "puits",
    "fontaine", "statue", "lanterne", "banniere", "borne",
    "pont", "escalier", "grotte", "portail", "arche",
    "chariot", "rocher", "rocher_2", "tronc", "caisses",
]
GRANDS = [
    "grande_maison", "auberge", "marche_couvert", "eglise",
    "chapelle", "sanctuaire", "temple", "bibliotheque",
    "mairie", "moulin", "grange", "caserne",
    "entrepot", "atelier_alchimiste", "manoir", "ecole_magie",
]
SITES = [
    "cimetiere", "tombe", "crypte", "grotte_colline",
    "gouffre", "carriere", "mine", "cercle_pierres",
    "ruines", "cascade", "source_sacree", "campement",
    "autel", "arbre_maison", "ponton", "eboulis",
]
DONJONS = [
    "donjon_crypte", "donjon_grotte", "donjon_escalier", "donjon_portail",
    "donjon_arbre", "donjon_tour", "donjon_trappe", "donjon_mine",
    "donjon_temple", "donjon_terrier", "donjon_gouffre", "donjon_forteresse",
    "donjon_crypte_ferme", "donjon_grotte_ferme", "donjon_portail_ferme", "donjon_arbre_ferme",
]
# Salles de donjon et abords (V549, prompts_sprites/mistral/salles_et_abords.md) : accessoires rangés le long
# des murs de la salle, et éléments semés dans le paysage autour.
SALLES = [
    "sal_trone", "sal_autel", "sal_ratelier", "sal_armure",
    "sal_brasero", "sal_coffre", "sal_sarcophage", "sal_cage",
    "sal_cranes", "sal_bibliotheque", "sal_banquet", "sal_reserve",
    "sal_eboulis", "sal_nation_1", "sal_nation_2", "sal_nation_3",
]
ABORDS = [
    "ab_rocher", "ab_bloc", "ab_tour_ruine", "ab_muraille",
    "ab_colonne", "ab_menhir", "ab_souche", "ab_arbre_mort",
    "ab_gravats", "ab_tente", "ab_feu", "ab_statue",
    "ab_portique", "ab_nation_1", "ab_nation_2", "ab_nation_3",
]
# planche -> (côté de la grille, noms). Les planches « _v3 » / « village » remplacent les premières si présentes.
KINDS = {
    "vegetation_v3": (5, None), "vegetation": (5, None), "village": (5, None), "elements": (5, None),
    "grands_batiments": (4, GRANDS), "sites": (4, SITES), "donjons": (4, DONJONS),
    "salles": (4, SALLES), "abords": (4, ABORDS),
}
OPEN = {"cloture", "pont", "arche"}
# Pierre rose saumon (générateur) ramenée à une pierre beige-gris, cohérente avec les pavés du sol.
RECOLOR = {"pont", "escalier", "arche", "crypte", "grotte_colline", "gouffre", "carriere", "mine",
           "cercle_pierres", "ruines", "cascade", "source_sacree", "autel", "eboulis", "cimetiere", "tombe", "mausolee",
           "sal_eboulis", "ab_muraille", "ab_colonne", "ab_portique", "ab_tour_ruine"}


def recolor_stone(rgba: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    hue, sat, val = hsv[..., 0] * 2.0, hsv[..., 1] / 255.0, hsv[..., 2] / 255.0
    pink = ((hue < 22) | (hue > 330)) & (sat > 0.08) & (sat < 0.72) & (val > 0.22) & (rgba[..., 3] > 0)
    w = np.clip((0.72 - sat) / 0.14, 0, 1) * pink           # transition douce vers les rouges francs
    hsv[..., 0] = np.where(pink, 19.0, hsv[..., 0])          # 38° : beige
    hsv[..., 1] = np.where(pink, hsv[..., 1] * (1.0 - 0.62 * w), hsv[..., 1])
    rgb = cv2.cvtColor(np.clip(hsv, 0, 255).astype(np.uint8), cv2.COLOR_HSV2RGB)
    out = rgba.copy()
    out[..., :3] = np.where(pink[..., None], rgb, rgba[..., :3])
    return out
UP = 2.0
# Planches dont les objets sont posés sur un losange au trait fin (contour seul) : on efface ce trait.
THIN_FIX = {("ombres", "sites"), ("marees", "sites"), ("marees", "grands_batiments")}


def remove_thin(rgba: np.ndarray) -> np.ndarray:
    """Retire les traits fins (≤ 4 px) détachés de la masse de l'objet : contour d'un losange de sol, étiquette."""
    a = rgba[..., 3]
    solid = cv2.morphologyEx((a > 40).astype(np.uint8), cv2.MORPH_OPEN, np.ones((6, 6), np.uint8))
    keep = cv2.dilate(solid, np.ones((5, 5), np.uint8)) > 0
    out = rgba.copy()
    out[..., 3] = np.where(keep, a, 0)
    ys, xs = np.nonzero(out[..., 3] > 8)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def find(nation: str, kind: str) -> str:
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = os.path.join(SRC, f"{nation}_{kind}{ext}")
        if os.path.exists(p) and cv2.imread(p) is not None:
            return p
    return ""


def enlarge(rgba: np.ndarray) -> np.ndarray:
    h, w = rgba.shape[:2]
    s = min(UP, dp.MAX_H / max(1, h))
    if s <= 1.0:
        return rgba
    big = cv2.resize(rgba, (round(w * s), round(h * s)), interpolation=cv2.INTER_CUBIC)
    rgb = big[..., :3].astype(np.float32)
    blur = cv2.GaussianBlur(rgb, (0, 0), 1.2)
    rgb = np.clip(rgb + (rgb - blur) * 0.6, 0, 255)
    big[..., :3] = rgb.astype(np.uint8)
    return big


# Rôles posés sur une petite plaque de sable dans certaines planches : on retire la plaque (taches sur l'herbe).
NO_PAD = {"rocher_mousse", "potager"}


# Nations dont la végétation repose sur une petite plaque grise (et non beige)
PAD_GREY = {"ombres"}
NO_PAD_GREY = {"ble", "rocher_mousse", "potager", "meule", "haie"}


def remove_pad(rgba: np.ndarray, grey: bool = False) -> np.ndarray:
    """Plaque de sol beige sous le pied : pixels beige clair peu saturés dans le bas de l'image, reliés au bord
    transparent, rendus transparents ; on nettoie ensuite le liseré sombre resté seul."""
    h = rgba.shape[0]
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    hue, sat, val = hsv[..., 0] * 2.0, hsv[..., 1] / 255.0, hsv[..., 2] / 255.0
    zone = np.zeros(rgba.shape[:2], bool)
    zone[int(h * 0.68):] = True
    beige = zone & (hue > 20) & (hue < 55) & (sat > 0.08) & (sat < 0.48) & (val > 0.68) & (rgba[..., 3] > 0)
    if grey:
        beige |= zone & (sat < 0.12) & (val > 0.55) & (val < 0.92) & (rgba[..., 3] > 0)
    if beige.sum() < 30:
        return rgba
    out = rgba.copy()
    a = out[..., 3].copy()
    a[beige] = 0
    # liseré et miettes du bas : ouverture morphologique limitée à la zone de la plaque
    opened = cv2.morphologyEx(a, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    a = np.where(zone, opened, a)
    # garder la plus grande composante (l'objet)
    n, lab, st, _ = cv2.connectedComponentsWithStats((a > 20).astype(np.uint8), connectivity=8)
    if n > 2:
        big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
        keep = (lab == big) | (np.isin(lab, [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] > st[big, cv2.CC_STAT_AREA] * 0.08]))
        a = np.where(keep, a, 0)
    out[..., 3] = a
    ys, xs = np.nonzero(a > 8)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main(nation: str = "sylvestre", out_dir: str = "") -> None:
    out = os.path.join(DST, out_dir or OUT_DIR.get(nation, nation + "_wk"))
    done: set[str] = set()
    for kind, (grid, names) in KINDS.items():
        base = "vegetation" if kind.startswith("vegetation") else ("elements" if kind in ("village", "elements") else kind)
        if base in done:
            continue
        names = names or (VEGETATION if base == "vegetation" else ELEMENTS)
        path = find(nation, kind)
        if not path:
            continue
        done.add(base)
        img = dp.strip_lines(cv2.cvtColor(cv2.imread(path), cv2.COLOR_BGR2RGB))
        cells = dp.find_objects(img, grid, len(names))
        if len(cells) < len(names) * 0.75:
            print(f"  {nation} {kind} : {len(cells)} objets seulement — ignorée")
            continue
        missing = [names[k] for k in range(len(names)) if k not in cells]
        for k, b in sorted(cells.items()):
            if k >= len(names):
                continue
            name = names[k]
            sp = dp.cut_sprite(img, b, name in OPEN)
            if (nation, base if base != "elements" else "village") in THIN_FIX or (nation, kind) in THIN_FIX:
                sp = remove_thin(sp)
            if base == "vegetation" and name not in NO_PAD:
                sp = remove_pad(sp, nation in PAD_GREY and name not in NO_PAD_GREY)
            if name in RECOLOR:
                sp = recolor_stone(sp)
            dp.save_png(os.path.join(out, name + ".webp"), enlarge(sp))
        print(f"  {nation} {kind} : {len(cells)} éléments -> {os.path.relpath(out, ROOT)}" + (f" (absents : {', '.join(missing)})" if missing else ""))
    for kind in KINDS:
        if not any(kind.startswith(d) or (kind in ("village", "elements") and d == "elements") for d in done):
            print(f"  {nation} {kind} : planche absente ou illisible")


if __name__ == "__main__":
    main(*sys.argv[1:])
