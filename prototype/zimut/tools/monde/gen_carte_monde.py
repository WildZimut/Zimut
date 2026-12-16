#!/usr/bin/env python3
"""gen_carte_monde.py — carte du monde générée à partir des données du jeu (V566).

Une région par nation, posées en spirale dans l'ordre du voyage (chaque nation touche la suivante, la Porte du
Donjon au centre), sur un continent aux côtes découpées. Chaque région est peinte avec les couleurs de son sol
et parsemée des éléments de décor de sa nation (arbres, rochers, maisons…), ce qui garde le style du jeu.
Routes entre nations voisines, rivières, frontières, villes de la Conquête et nom des régions.

Entrée  : JSON exporté par tools/monde/export_monde.gd (nations, liens, villes).
Sorties : l'image de la carte et un JSON de positions normalisées (médaillons des nations, villes).

Usage :
  godot --headless --path . -s tools/monde/export_monde.gd -- /tmp/monde.json
  python3 tools/monde/gen_carte_monde.py /tmp/monde.json assets/ui/world/carte_monde.jpg data/carte_monde.json
Options : --seed N (variante), --extra zone:Nom:Biome:dossier[:après_zone] (nation de démonstration, répétable),
          --width 3072 --height 2048.
Dépendances : numpy, opencv-python, pillow.
"""
import argparse
import json
import math
import os
import random

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DECOR = os.path.join(ROOT, "assets", "sprites", "decor")
TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

# Sol de chaque biome : tuile dont on tire les couleurs (dans <dossier>_wk), puis réglages de peinture.
BIOME_GROUND = {
    "Forêt": ("herbe_1", 1.0), "Montagne": ("herbe_1", 1.0), "Désert": ("sable", 1.0), "Brasier": ("terre", 1.1),
    "Brumes": ("herbe_1", 0.95), "Ombres": ("herbe_1", 0.9), "Vents": ("herbe_1", 1.0), "Marées": ("sable", 1.0),
    "Cristaux": ("herbe_1", 1.0), "Rouages": ("terre", 1.0), "Donjon": ("dalles", 0.7),
    "Arènes": ("sable", 1.0), "Aimants": ("terre_cailloux", 1.0),
}
# Décor semé dans chaque biome : (rôle, poids, hauteur en px sur une carte de 2048 px de haut).
TREES = [("arbre", 5, 62), ("arbre_2", 4, 58), ("arbre_3", 3, 60), ("arbre_4", 2, 60), ("sapin", 3, 64),
         ("sapin_2", 2, 62), ("buisson", 3, 30), ("buisson_2", 2, 28), ("rocher", 1, 30), ("rocher_mousse", 1, 32)]
BIOME_DECOR = {
    "Forêt": TREES + [("arbre_ancien", 1, 84), ("saule", 1, 64)],
    "Montagne": [("sapin", 6, 60), ("sapin_2", 5, 58), ("rocher", 3, 32), ("rocher_2", 2, 30), ("rel_aiguille", 2, 62),
                 ("buisson", 1, 26)],
    "Désert": [("arbre", 3, 58), ("arbre_2", 2, 46), ("sapin", 2, 52), ("rocher", 4, 30), ("rocher_2", 3, 28),
               ("rel_aiguille", 2, 58), ("buisson", 2, 26)],
    "Brasier": [("arbre", 3, 56), ("arbre_2", 3, 54), ("sapin", 3, 58), ("rocher", 3, 30), ("rel_aiguille", 3, 64),
                ("buisson", 2, 28)],
    "Brumes": TREES + [("saule", 3, 62)],
    "Ombres": [("arbre", 4, 58), ("arbre_2", 3, 56), ("sapin", 4, 60), ("rocher", 2, 30), ("rel_aiguille", 2, 62),
               ("buisson", 3, 28), ("mausolee", 1, 50)],
    "Vents": [("arbre", 3, 58), ("arbre_2", 3, 56), ("sapin", 3, 60), ("rocher", 3, 30), ("rel_aiguille", 3, 60),
              ("buisson", 2, 28)],
    "Marées": [("arbre", 4, 58), ("arbre_2", 4, 56), ("sapin", 2, 58), ("rocher", 3, 30), ("buisson", 3, 28)],
    "Cristaux": [("arbre", 4, 58), ("arbre_2", 3, 56), ("sapin", 2, 60), ("rocher", 3, 32), ("rel_aiguille", 3, 60),
                 ("buisson", 3, 30)],
    "Rouages": [("arbre", 4, 56), ("arbre_2", 3, 56), ("sapin", 3, 58), ("rocher", 3, 32), ("buisson", 3, 28),
                ("forge", 1, 52)],
    "Donjon": [("rocher", 4, 30), ("rel_aiguille", 3, 60), ("mausolee", 2, 50), ("sapin", 1, 56)],
    # nations à venir (Champion, Magnétiseur) : en attendant leurs propres éléments de décor
    "Arènes": [("arbre", 3, 56), ("arbre_2", 2, 50), ("rocher", 4, 30), ("rocher_2", 3, 28), ("tour", 1, 58),
               ("statue", 2, 46), ("buisson", 2, 26)],
    "Aimants": [("sapin", 3, 58), ("rocher", 4, 32), ("rocher_2", 3, 30), ("rel_aiguille", 3, 62), ("forge", 2, 52),
                ("buisson", 1, 26)],
}
# Densité du décor (points par 10 000 px²) et relief (montagnes peintes) par biome.
BIOME_DENSITY = {"Forêt": 1.45, "Brumes": 1.1, "Ombres": 1.0, "Montagne": 0.8, "Désert": 0.45, "Brasier": 0.7,
                 "Vents": 0.7, "Marées": 0.8, "Cristaux": 0.85, "Rouages": 0.75, "Donjon": 0.6}
BIOME_PEAKS = {"Montagne": (1.0, True), "Vents": (0.0, False), "Brasier": (0.4, False), "Cristaux": (0.0, False),
               "Désert": (0.08, False), "Ombres": (0.15, False), "Donjon": (0.35, False),
               "Aimants": (0.5, False), "Arènes": (0.1, False)}
# Teinte appliquée aux couleurs de la tuile (le sable des Dunes est presque blanc à l'état brut).
BIOME_TINT = {"Désert": (1.0, 0.88, 0.66), "Vents": (0.80, 0.86, 0.66), "Marées": (0.98, 0.93, 0.80),
              "Brumes": (0.80, 0.92, 0.86),
              "Arènes": (1.05, 0.78, 0.58), "Aimants": (0.70, 0.78, 0.92)}
# Nations hors du continent : île au large (« island ») ou île flottante dans les airs (« sky »).
BIOME_MODE = {"Vents": "sky", "Brumes": "sky", "Marées": "island"}
CITY_ROLES = ["maison", "maison_2", "tour", "dome", "forge"]
FONT_CANDIDATES = ["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "C:/Windows/Fonts/georgiab.ttf",
                   "/Library/Fonts/Georgia Bold.ttf", "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"]


# ─────────────────────────────────────────────────────────────────────────────
#  Outils
# ─────────────────────────────────────────────────────────────────────────────

def fbm(h, w, rng, octaves=5, base=4, persistence=0.5):
    """Bruit fractal lissé (valeurs ~[0, 1])."""
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        n = base * (2 ** o)
        g = rng.random((n * h // max(h, w) + 2, n * w // max(h, w) + 2)).astype(np.float32)
        out += amp * cv2.resize(g, (w, h), interpolation=cv2.INTER_CUBIC)
        tot += amp
        amp *= persistence
    out /= tot
    lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / max(1e-6, hi - lo), 0, 1)


def folder_of(n):
    f = n.get("folder", "")
    if f and not f.endswith("_wk") and os.path.isdir(os.path.join(DECOR, f + "_wk")):
        f = f + "_wk"
    if not f:
        f = "ombres_wk"
    return f


def ground_colors(folder, biome):
    """Couleurs moyenne / sombre / claire tirées de la tuile de sol de la nation."""
    tile, k = BIOME_GROUND.get(biome, ("herbe_1", 1.0))
    if biome == "Donjon":
        folder = "ombres_wk"
    p = os.path.join(TILES, "%s_%s.png" % (folder, tile))
    if not os.path.exists(p):
        p = os.path.join(TILES, "sylve_wk_herbe_1.png") if os.path.exists(os.path.join(TILES, "sylve_wk_herbe_1.png")) else None
    if p is None:
        return np.array([90, 140, 70.0]), np.array([60, 100, 50.0]), np.array([130, 180, 100.0])
    im = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)
    px = im[im[..., 3] > 200][:, :3]
    lum = px @ np.array([0.3, 0.59, 0.11])
    mid = np.median(px, axis=0) * k
    dark = px[lum <= np.percentile(lum, 20)].mean(axis=0) * k
    light = px[lum >= np.percentile(lum, 85)].mean(axis=0) * k
    return np.clip(mid, 0, 255), np.clip(dark, 0, 255), np.clip(light, 0, 255)


_sprite_cache = {}


def sprite(folder, role, height):
    key = (folder, role, height)
    if key in _sprite_cache:
        return _sprite_cache[key]
    p = os.path.join(DECOR, folder, role + ".webp")
    if not os.path.exists(p):
        _sprite_cache[key] = None
        return None
    im = Image.open(p).convert("RGBA")
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
    s = height / im.height
    im = im.resize((max(1, int(im.width * s)), max(1, int(height))), Image.LANCZOS)
    _sprite_cache[key] = im
    return im


def spiral_layout(n, rng):
    """Positions normalisées (x, y) des n nations : spirale de l'extérieur vers le centre (dernière = centre)."""
    if n == 1:
        return [(0.5, 0.5)]
    pts = []
    turns = 1.05 if n <= 12 else 1.2
    t_end = turns * 2 * math.pi
    # échantillonnage à arc constant sur r(θ) = 1 - θ / t_end
    fine = np.linspace(0, t_end, 4000)
    r = 1 - fine / t_end
    x, y = r * np.cos(fine + math.pi * 0.85), r * np.sin(fine + math.pi * 0.85)
    seg = np.hypot(np.diff(x), np.diff(y))
    arc = np.concatenate([[0], np.cumsum(seg)])
    # les nations proches du centre sont plus serrées (la spirale se resserre) : on espace un peu plus au bout
    targets = np.linspace(0, arc[-1] * 0.93, n - 1) ** 1.0
    for a in targets:
        i = int(np.searchsorted(arc, a))
        i = min(i, len(fine) - 1)
        pts.append((0.5 + 0.40 * x[i], 0.5 + 0.38 * y[i]))
    pts.append((0.5, 0.5))
    return pts


# ─────────────────────────────────────────────────────────────────────────────
#  Génération
# ─────────────────────────────────────────────────────────────────────────────

def generate(data, out_img, out_json, W, H, seed):
    rng = np.random.default_rng(seed)
    prng = random.Random(seed)
    nations = data["nations"]
    N = len(nations)
    seeds = spiral_layout(N, rng)
    for i, n in enumerate(nations):
        n["seed"] = seeds[i]
        n["seed0"] = seeds[i]
        n["folder_wk"] = folder_of(n)
        n["weight"] = 0.55 if n["biome"] == "Donjon" else 1.0
        n["mode"] = BIOME_MODE.get(n["biome"], "land")
    landn = [i for i, n in enumerate(nations) if n["mode"] == "land"]
    special = [i for i, n in enumerate(nations) if n["mode"] != "land"]
    # Les îles (au large ou dans les airs) quittent le continent : poussées vers la mer, dans la direction de
    # leur place sur la spirale (elles restent à côté des nations qu'elles relient), sans se chevaucher.
    CX, CY, RX, RY = 0.5, 0.52, (0.40 if special else 0.47), (0.39 if special else 0.45)
    placed_sp = []
    for i in special:
        sx, sy = nations[i]["seed"]
        ang = math.atan2(sy - CY, (sx - CX) * 1.5) if math.hypot(sx - CX, sy - CY) > 0.03 else -math.pi / 2
        for tries in range(24):
            px_ = CX + math.cos(ang) * RX * 1.02 / 1.0
            py_ = CY + math.sin(ang) * RY * 1.08
            px_ = min(0.89, max(0.11, px_))
            py_ = min(0.86, max(0.14, py_))
            if all(math.hypot((px_ - qx) * 1.5, py_ - qy) > 0.26 for (qx, qy) in placed_sp):
                break
            ang += 0.22 * (1 if tries % 2 == 0 else -1) * (tries // 2 + 1)
        placed_sp.append((px_, py_))
        nations[i]["seed"] = nations[i]["seed0"] = (px_, py_)

    # ── Continent et régions (calculés à 1/4, puis agrandis)
    qw, qh = W // 4, H // 4
    yy, xx = np.mgrid[0:qh, 0:qw].astype(np.float32)
    xn, yn = xx / qw, yy / qh
    # continent : grande ellipse aux bords rongés par le bruit (+ renflements autour des nations)
    ell = 1.0 - np.hypot((xn - CX) / RX, (yn - CY) / RY)
    blob = np.zeros((qh, qw), np.float32)
    for n in [nations[i] for i in landn]:
        sx, sy = n["seed"]
        r = 0.13 * n["weight"]
        blob = np.maximum(blob, np.exp(-(((xn - sx) * 1.5) ** 2 + (yn - sy) ** 2) / (2 * r * r)))
    shape = fbm(qh, qw, rng, octaves=6, base=3)
    landf = ell * 1.25 + blob * 0.35 + (shape - 0.5) * 0.55
    land = landf > 0.16
    for n in [nations[i] for i in landn]:   # chaque capitale est à terre
        cx, cy = int(n["seed"][0] * qw), int(n["seed"][1] * qh)
        cv2.circle(land.view(np.uint8), (cx, cy), int(qh * 0.07), 1, -1)
    land = cv2.morphologyEx(land.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    # garder les grandes terres (+ quelques îles)
    nlab, lab, stats, _ = cv2.connectedComponentsWithStats(land)
    keep = np.zeros_like(land)
    for i in range(1, nlab):
        if stats[i, cv2.CC_STAT_AREA] > 60:
            keep[lab == i] = 1
    land = keep
    # îles des nations hors continent (forme ovale rongée par le bruit), séparées du continent par un bras de mer
    sp_noise = fbm(qh, qw, rng, octaves=5, base=6)
    island = np.zeros((qh, qw), np.uint8)
    sky = np.zeros((qh, qw), np.uint8)
    away = cv2.dilate(land, np.ones((15, 15), np.uint8))
    for i in special:
        sx, sy = nations[i]["seed"]
        big = 1.1 if nations[i]["mode"] == "sky" else 1.0
        # V569 : île flottante vue un peu par en dessous — le dessus est aplati (raccourci
        # de perspective), le socle se déploie dessous (voir « Îles flottantes » plus bas).
        ky = 0.80 if nations[i]["mode"] == "sky" else 1.0
        sy_ = sy - (0.035 if nations[i]["mode"] == "sky" else 0.0)
        rad = np.hypot((xn - sx) / (0.098 * big), (yn - sy_) / (0.118 * big * ky)) + (sp_noise - 0.5) * 0.6
        m = (rad < 1.0).astype(np.uint8)
        if nations[i]["mode"] == "island":
            m &= (away == 0)
            island |= m
        else:
            sky |= m
        nations[i]["mask_q"] = m.astype(bool)
    # sous une île flottante : la mer (on voit son socle et son ombre), le continent se retire
    if sky.any():
        # V569 : on dégage aussi la mer sous l'île, là où pend son socle (≈ 110 px en quart d'échelle)
        sky_down = sky.copy()
        for d in range(4, 80, 4):
            sky_down = np.maximum(sky_down, cv2.warpAffine(sky, np.float32([[1, 0, 0], [0, 1, d]]), (qw, qh)))
        land = land & (cv2.dilate(sky_down, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 61))) == 0)
        land = cv2.morphologyEx(land, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
        nlab, lab, stats, _ = cv2.connectedComponentsWithStats(land)
        keep = np.zeros_like(land)
        for i in range(1, nlab):
            if stats[i, cv2.CC_STAT_AREA] > 60:
                keep[lab == i] = 1
        land = keep
    land_cont = land.copy()
    land = land | island
    # régions : diagramme de puissance sur des coordonnées déformées (frontières organiques)
    wx = (fbm(qh, qw, rng, 4, 4) - 0.5) * 0.17
    wy = (fbm(qh, qw, rng, 4, 4) - 0.5) * 0.17
    landb = land_cont.astype(bool)
    target = np.array([0.35 if n["biome"] == "Donjon" else (1.0 if n["mode"] == "land" else 0.0) for n in nations])
    target = target / max(target.sum(), 1e-6) * landb.sum()
    wts = np.array([n["weight"] for n in nations], np.float32)

    def regions_of():
        best = np.full((qh, qw), 1e9, np.float32)
        reg = np.zeros((qh, qw), np.int32)
        for i, n in enumerate(nations):
            if n["mode"] != "land":
                continue
            sx, sy = n["seed"]
            d = np.hypot((xn + wx - sx) * 1.5, yn + wy - sy) / wts[i]
            m = d < best
            best[m] = d[m]
            reg[m] = i
        return reg

    # équilibrage : chaque nation reçoit une part comparable du continent (Donjon plus petit) et son
    # germe glisse vers le centre de sa région (l'ordre du voyage est conservé : déplacement partiel)
    for it in range(80):
        region = regions_of()
        for i, n in enumerate(nations):
            if n["mode"] != "land":
                continue
            m = (region == i) & landb
            a = float(m.sum())
            wts[i] *= float(np.clip((target[i] / max(a, 1.0)) ** (0.22 / (1.0 + it / 20.0)), 0.88, 1.14))
            if a > 10 and it < 30 and n["biome"] != "Donjon":
                cx, cy = float(xn[m].mean()), float(yn[m].mean())
                sx, sy = n["seed"]
                nx_, ny_ = sx + (cx - sx) * 0.3, sy + (cy - sy) * 0.3
                ox, oy = n["seed0"]
                dd = math.hypot(nx_ - ox, ny_ - oy)
                if dd > 0.07:            # pas plus loin que sa place sur la spirale : l'ordre du voyage reste lisible
                    nx_, ny_ = ox + (nx_ - ox) * 0.07 / dd, oy + (ny_ - oy) * 0.07 / dd
                n["seed"] = (nx_, ny_)
    region = regions_of()
    if os.environ.get("CARTE_DEBUG"):
        for i, n in enumerate(nations):
            if n["mode"] == "land":
                print("aire %-14s %.2f" % (n["biome"], float(((region == i) & landb).sum()) / max(target[i], 1.0)))

    def put_specials():
        for i2 in special:
            region[nations[i2]["mask_q"]] = i2
    put_specials()
    # une seule pièce par région : les morceaux détachés rejoignent la région voisine qui les entoure le plus
    for _pass in range(3):
        changed = False
        for i in landn:
            m = ((region == i) & landb).astype(np.uint8)
            nlab2, lab2, st2, _ = cv2.connectedComponentsWithStats(m)
            if nlab2 <= 2:
                continue
            big = 1 + int(np.argmax(st2[1:, cv2.CC_STAT_AREA]))
            for c in range(1, nlab2):
                if c == big:
                    continue
                piece = (lab2 == c).astype(np.uint8)
                ring = (cv2.dilate(piece, np.ones((5, 5), np.uint8)) > 0) & (piece == 0) & landb
                around = region[ring]
                around = around[around != i]
                if around.size:
                    region[piece > 0] = int(np.bincount(around).argmax())
                    changed = True
        if not changed:
            break
    put_specials()
    groundq = landb | island.astype(bool) | sky.astype(bool)
    # point le plus « intérieur » de chaque région (loin de ses bords) : médaillon, nom et capitale
    for i, n in enumerate(nations):
        m = ((region == i) & groundq).astype(np.uint8)
        nlab2, lab2, st2, _ = cv2.connectedComponentsWithStats(m)
        if nlab2 > 1:
            big = 1 + int(np.argmax(st2[1:, cv2.CC_STAT_AREA]))
            m = (lab2 == big).astype(np.uint8)
        dt = cv2.distanceTransform(np.pad(m, 1), cv2.DIST_L2, 5)[1:-1, 1:-1]
        # un peu au-dessus du centre (le nom s'affiche dessous)
        yy_, xx_ = np.unravel_index(int(np.argmax(dt)), dt.shape)
        n["seed"] = (float(xx_) / qw, float(yy_) / qh - 0.02)
    # ── Agrandissement
    landF = cv2.resize(land.astype(np.float32), (W, H), interpolation=cv2.INTER_LINEAR)
    landF = cv2.GaussianBlur(landF, (0, 0), 3)
    landM = landF > 0.5
    skyF = cv2.GaussianBlur(cv2.resize(sky.astype(np.float32), (W, H), interpolation=cv2.INTER_LINEAR), (0, 0), 3)
    skyM = (skyF > 0.5) & ~landM
    groundM = landM | skyM
    regionF = cv2.resize(region.astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST).astype(np.int32)

    # ── Sol peint par région (fondus doux entre régions)
    tex = fbm(H // 2, W // 2, rng, octaves=6, base=10, persistence=0.55)
    tex = cv2.resize(tex, (W, H), interpolation=cv2.INTER_LINEAR)
    detail = fbm(H // 2, W // 2, rng, octaves=3, base=60, persistence=0.6)
    detail = cv2.resize(detail, (W, H), interpolation=cv2.INTER_LINEAR)
    ground = np.zeros((H, W, 3), np.float32)
    wsum = np.zeros((H, W), np.float32)
    for i, n in enumerate(nations):
        mid, dark, light = ground_colors(n["folder_wk"], n["biome"])
        tint = np.array(BIOME_TINT.get(n["biome"], (1.0, 1.0, 1.0)))
        mid, dark, light = np.clip(mid * tint, 0, 255), np.clip(dark * tint, 0, 255), np.clip(light * tint, 0, 255)
        n["colors"] = (mid, dark, light)
        m = (regionF == i).astype(np.float32)
        w = cv2.GaussianBlur(cv2.resize(m, (W // 8, H // 8), interpolation=cv2.INTER_AREA), (0, 0), 2.0)
        w = cv2.resize(w, (W, H), interpolation=cv2.INTER_LINEAR)
        t = tex[..., None]
        col = np.where(t < 0.5, dark + (mid - dark) * (t / 0.5), mid + (light - mid) * ((t - 0.5) / 0.5))
        col = col * (0.92 + 0.16 * detail[..., None])
        ground += col * w[..., None]
        wsum += w
    ground /= np.maximum(wsum, 1e-4)[..., None]

    # ── Relief : ombrage d'une hauteur fractale, plus marquée en montagne
    hgt = fbm(H // 4, W // 4, rng, octaves=6, base=5)
    mount = np.zeros((H // 4, W // 4), np.float32)
    for i, n in enumerate(nations):
        k = BIOME_PEAKS.get(n["biome"], (0.0, False))[0]
        if k > 0:
            mount += (region == i).astype(np.float32) * k
    mount = cv2.GaussianBlur(mount, (0, 0), 6)
    hgt = hgt * (0.35 + mount)
    gx = cv2.Sobel(hgt, cv2.CV_32F, 1, 0, ksize=5)
    gy = cv2.Sobel(hgt, cv2.CV_32F, 0, 1, ksize=5)
    shade = np.clip(1.0 + (-gx * 0.7 - gy * 0.9) * 0.9, 0.62, 1.32)
    shade = cv2.resize(shade, (W, H), interpolation=cv2.INTER_CUBIC)
    ground *= shade[..., None]

    # ── Brasier : coulées de lave entre les roches (et masque d'animation « lave »)
    lava = np.zeros((H, W), np.float32)
    for i, n in enumerate(nations):
        if n["biome"] != "Brasier":
            continue
        m = (regionF == i).astype(np.float32)
        m = cv2.GaussianBlur(cv2.erode(m, np.ones((25, 25), np.uint8)), (0, 0), 6)
        ln = cv2.resize(fbm(H // 4, W // 4, rng, 5, 7), (W, H))
        crack = np.exp(-((ln - 0.5) / 0.018) ** 2) * m
        glow = cv2.GaussianBlur(crack, (0, 0), 6) * 0.8
        lava = np.maximum(lava, np.clip(crack + glow * 0.5, 0, 1))
        ground = ground * (1 - glow[..., None] * 0.5) + np.array([255, 110, 30.0]) * glow[..., None] * 0.5
        ground = ground * (1 - crack[..., None]) + np.array([255, 196, 70.0]) * crack[..., None]

    # ── Océan et côtes
    dist_in = cv2.distanceTransform(landM.astype(np.uint8), cv2.DIST_L2, 5)
    dist_out = cv2.distanceTransform((~landM).astype(np.uint8), cv2.DIST_L2, 5)
    wave = cv2.resize(fbm(H // 4, W // 4, rng, 4, 8), (W, H))
    deep = np.array([28, 78, 140.0])
    shallow = np.array([62, 170, 196.0])
    t = np.clip(dist_out / 110.0, 0, 1)[..., None]
    ocean = shallow * (1 - t) + deep * t
    ocean *= (0.93 + 0.12 * wave)[..., None]
    # écume : deux lignes le long des côtes
    foam = np.exp(-((dist_out - 6) ** 2) / 10) + 0.45 * np.exp(-((dist_out - 22 - 6 * wave) ** 2) / 14)
    ocean = ocean * (1 - foam[..., None] * 0.6) + np.array([235, 245, 250.0]) * foam[..., None] * 0.6
    # plage : liseré clair (pas sur la neige ni la lave)
    beach = np.exp(-(dist_in ** 2) / 50)[..., None]
    ground = ground * (1 - beach * 0.55) + np.array([226, 206, 150.0]) * beach * 0.55
    img = np.where(landM[..., None], ground, ocean)
    # ourlet sombre du trait de côte
    coast = (np.abs(dist_in - 1.0) < 1.6) & landM
    img[coast] = img[coast] * 0.55

    # ── Frontières : trait sombre et liseré clair
    rb = regionF.astype(np.int16)
    edge_r = np.zeros((H, W), bool)
    edge_r[:, 1:] |= rb[:, 1:] != rb[:, :-1]
    edge_r[1:, :] |= rb[1:, :] != rb[:-1, :]
    edge_r &= landM & (dist_in > 4)
    e = cv2.dilate(edge_r.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
    e = cv2.GaussianBlur(e, (0, 0), 1.2)
    dash = ((np.indices((H, W)).sum(axis=0) // 14) % 2 == 0).astype(np.float32)
    img = img * (1 - (e * (0.35 + 0.25 * dash))[..., None])
    halo = cv2.GaussianBlur(cv2.dilate(edge_r.astype(np.uint8), np.ones((9, 9), np.uint8)).astype(np.float32), (0, 0), 4)
    img = img * (1 + 0.06 * halo[..., None])

    # ── Îles flottantes (V569) : l'île est légèrement basculée vers le spectateur — on voit
    # son dessus aplati, une falaise de terre, puis tout le dessous rocheux en cône bombé
    # (éclairé à gauche, dans l'ombre à droite), des racines qui pendent, des rochers qui
    # flottent sous elle, et une ombre portée loin en contrebas sur la mer.
    dist_sky = cv2.distanceTransform(skyM.astype(np.uint8), cv2.DIST_L2, 5)
    under_vis = np.zeros((H, W), np.float32)
    if skyM.any():
        base = skyM.astype(np.uint8)
        ys, xs = np.nonzero(base)
        sh = cv2.warpAffine(skyM.astype(np.float32), np.float32([[0.9, 0, 0.05 * W * 0.9 + 60], [0, 0.75, 0.25 * ys.mean() + 330]]), (W, H))
        sh = cv2.GaussianBlur(sh, (0, 0), 34)
        img = img * (1 - 0.34 * sh[..., None])
        rock_n = cv2.resize(fbm(H // 4, W // 4, rng, 4, 14), (W, H))
        fine_n = cv2.resize(fbm(H // 2, W // 2, rng, 3, 40), (W, H))
        xs_ = np.arange(W)[None, :].astype(np.float32)
        # 1. dessous : cône bombé, empilement de sections qui rétrécissent en descendant
        under = np.zeros((H, W), np.float32)
        depth = np.zeros((H, W), np.float32)
        steps = 22
        # position horizontale relative dans chaque île : -1 bord gauche … +1 bord droit
        cent = np.full(W, W / 2.0, np.float32)
        half = np.full(W, W / 2.0, np.float32)
        for st in cv2.connectedComponentsWithStats(base)[2][1:]:
            x0, _, bw, _ = st[:4]
            cent[x0:x0 + bw] = x0 + bw / 2.0
            half[x0:x0 + bw] = max(1.0, bw / 2.0)
        colside = np.clip((np.arange(W) - cent) / half, -1, 1)[None, :].repeat(H, 0)
        for k in range(1, steps + 1):
            t = k / steps
            # rétrécit lentement d'abord (ventre bombé), puis vite (pointe)
            ex = int(4 + 300 * t ** 1.5)
            ey = int(2 + 60 * t ** 1.5)
            er = cv2.erode(base, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * ex + 1, 2 * ey + 1)))
            if not er.any():
                break
            dy = 20 + k * 12
            sh_k = cv2.warpAffine(er.astype(np.float32), np.float32([[1, 0, 0], [0, 1, dy]]), (W, H)) > 0.5
            newm = sh_k & (under == 0)
            depth[newm] = t
            under[sh_k] = 1.0
        um = (under > 0.5) & ~skyM
        # bord déchiqueté : quelques pointes sous le cône
        drip = cv2.dilate((um & (rock_n > 0.58)).astype(np.uint8), np.ones((1, 3), np.uint8))
        for k in range(1, 6):
            drip = np.maximum(drip, cv2.warpAffine(drip, np.float32([[1, 0, 0], [0, 1, 6]]), (W, H)) * (rock_n > 0.5 + 0.03 * k))
        um = um | ((drip > 0) & ~skyM)
        under_vis = cv2.GaussianBlur(um.astype(np.float32), (0, 0), 12)
        depth = np.where(um & (depth == 0), 1.0, depth)
        rock = np.array([118, 104, 92.0])
        light = np.clip(0.95 - 0.40 * colside - 0.55 * depth, 0.22, 1.15)       # lumière venant de la gauche
        strata_r = 0.88 + 0.12 * np.sin(np.arange(H)[:, None] / 7.0 + rock_n * 9)
        rc = rock[None, None, :] * (light * strata_r * (0.82 + 0.36 * fine_n))[..., None]
        # veines de minerai bleuté / mousse sur le ventre de l'île
        moss = (fine_n > 0.70) & (rock_n > 0.5) & (depth < 0.25)
        rc[moss] = rc[moss] * np.array([0.78, 0.98, 0.80])
        img = np.where(um[..., None], rc, img)
        # 2. falaise de terre sous le bord du plateau (épaisseur du sol vue de face)
        wall = np.zeros((H, W), np.float32)
        for k in range(1, 9):
            wall = np.maximum(wall, cv2.warpAffine(base.astype(np.float32), np.float32([[1, 0, 0], [0, 1, k * 4]]), (W, H)))
        wallm = (wall > 0.5) & ~skyM
        strata = (0.80 + 0.20 * np.sin(np.arange(H)[:, None] / 3.5 + rock_n * 6))
        wl = np.clip(1.0 - 0.30 * colside, 0.6, 1.2)
        earth = np.array([138, 100, 64.0])[None, None, :] * (strata * wl * (0.8 + 0.3 * rock_n))[..., None]
        img = np.where(wallm[..., None], earth, img)
        # liseré d'herbe qui déborde du plateau
        grass_lip = wallm & (cv2.warpAffine(base.astype(np.float32), np.float32([[1, 0, 0], [0, 1, 5]]), (W, H)) > 0.5) & (fine_n > 0.45)
        img[grass_lip] = img[grass_lip] * 0.45 + np.array([70, 120, 50.0]) * 0.55
        edge_w = (wallm | um) & (cv2.erode((wallm | um | skyM).astype(np.uint8), np.ones((3, 3), np.uint8)) == 0)
        img[edge_w] = img[edge_w] * 0.45
        # 3. racines et lianes qui pendent du dessous
        canvas_r = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
        dr = ImageDraw.Draw(canvas_r, "RGBA")
        bot = {}
        uy, ux = np.nonzero(um)
        for y, x in zip(uy[::7], ux[::7]):
            if bot.get(x, -1) < y:
                bot[x] = y
        rr = np.random.default_rng(seed + 69)
        for x in sorted(bot)[::11]:
            if rr.random() < 0.55:
                continue
            y = bot[x] - int(rr.integers(10, 60))
            if y < 0 or not um[y, x]:
                continue
            ln = int(rr.integers(25, 90))
            pts = [(x + 4 * np.sin(j / 6.0 + x), y + j) for j in range(0, ln, 3)]
            dr.line(pts, fill=(58, 44, 30, 210), width=2)
            if rr.random() < 0.5:
                dr.ellipse((pts[-1][0] - 3, pts[-1][1] - 3, pts[-1][0] + 3, pts[-1][1] + 3), fill=(80, 128, 60, 220))
        # 4. rochers qui flottent sous l'île (avec leur petite ombre sur la mer)
        lbl = cv2.connectedComponentsWithStats(base)[2]
        for li in range(1, len(lbl)):
            x0, y0, bw, bh = lbl[li][:4]
            if bw * bh < 2000:
                continue
            for _ in range(int(rr.integers(4, 7))):
                fx = x0 + bw * rr.uniform(0.1, 0.9)
                fy = y0 + bh + rr.uniform(90, 260)
                r = rr.uniform(10, 26)
                dr.ellipse((fx - r + 40, fy + r * 3 + 150, fx + r + 40, fy + r * 3.6 + 150), fill=(0, 0, 0, 40))
                dr.polygon([(fx - r, fy), (fx + r, fy), (fx + r * 0.4, fy + r * 1.6), (fx - r * 0.2, fy + r * 1.9)], fill=(92, 80, 70, 255))
                dr.polygon([(fx - r, fy), (fx + r, fy), (fx + r * 0.6, fy - r * 0.35), (fx - r * 0.7, fy - r * 0.3)], fill=(96, 134, 64, 255))
                dr.line([(fx - r, fy), (fx - r * 0.2, fy + r * 1.9)], fill=(150, 136, 120, 200), width=2)
        img = np.asarray(canvas_r).astype(np.float32)
        # 5. le dessus : sol peint, bord clair, ourlet sombre
        rim = (np.abs(dist_sky - 1.0) < 2.2) & skyM
        top = np.where(skyM[..., None], ground, img)
        top = top * (1 + 0.10 * np.clip(1 - dist_sky / 30, 0, 1))[..., None]
        img = np.where(skyM[..., None], top, img)
        img[rim] = img[rim] * 0.45
        lip = (dist_sky > 2) & (dist_sky < 9) & skyM
        img[lip] = img[lip] * 1.08

    canvas = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    draw = ImageDraw.Draw(canvas, "RGBA")
    dist_g = np.maximum(dist_in, dist_sky)          # distance au bord des terres (continent, îles, îles flottantes)

    # ── Rivières : depuis les hauteurs vers la mer, en serpentant
    hF = cv2.resize(hgt, (W, H), interpolation=cv2.INTER_LINEAR)
    river_mask = np.zeros((H, W), np.uint8)
    river_srcs = []
    for n in nations:
        if n["biome"] in ("Montagne", "Forêt", "Cristaux", "Ombres") and n["mode"] == "land":
            river_srcs.append(n["seed"])
    for (sx, sy) in river_srcs[:5]:
        x, y = sx * W + prng.uniform(-120, 120), sy * H + prng.uniform(-80, 80)
        pts = [(x, y)]
        ang = prng.uniform(0, 2 * math.pi)
        for _ in range(700):
            xi, yi = int(np.clip(x, 0, W - 1)), int(np.clip(y, 0, H - 1))
            if not landM[yi, xi]:
                break
            # vers la côte la plus proche : remonter la distance à la mer
            g1 = dist_in[yi, min(W - 1, xi + 6)] - dist_in[yi, max(0, xi - 6)]
            g2 = dist_in[min(H - 1, yi + 6), xi] - dist_in[max(0, yi - 6), xi]
            target = math.atan2(-g2, -g1)
            ang += (((target - ang + math.pi) % (2 * math.pi)) - math.pi) * 0.12 + prng.uniform(-0.35, 0.35)
            x += math.cos(ang) * 7
            y += math.sin(ang) * 7
            pts.append((x, y))
        if len(pts) > 30:
            for k in range(len(pts) - 1):
                wdt = int(3 + 6 * k / len(pts))
                cv2.line(river_mask, (int(pts[k][0]), int(pts[k][1])), (int(pts[k + 1][0]), int(pts[k + 1][1])), 255, wdt)
    if river_mask.any():
        rm = cv2.GaussianBlur(river_mask.astype(np.float32) / 255.0, (0, 0), 1.0)
        arr = np.asarray(canvas).astype(np.float32)
        rc = np.array([70, 150, 200, 255.0])
        edge_rm = np.clip(cv2.GaussianBlur(cv2.dilate(river_mask, np.ones((5, 5), np.uint8)).astype(np.float32) / 255.0, (0, 0), 1.5) - rm, 0, 1)
        arr = arr * (1 - edge_rm[..., None] * 0.35)
        arr = arr * (1 - rm[..., None]) + rc * rm[..., None]
        canvas = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        draw = ImageDraw.Draw(canvas, "RGBA")

    # ── Routes entre nations liées (courbes, terre battue en pointillés)
    blocked = np.zeros((H // 8, W // 8), bool)      # zones à garder libres de décor
    roads = []
    done = set()
    idx = {n["zone"]: i for i, n in enumerate(nations)}
    for i, n in enumerate(nations):
        for to in n.get("links", []):
            if to not in idx:
                continue
            a, b = sorted((i, idx[to]))
            if (a, b) in done:
                continue
            done.add((a, b))
            roads.append((a, b))
    for (a, b) in roads:
        ax, ay = nations[a]["seed"][0] * W, nations[a]["seed"][1] * H
        bx, by = nations[b]["seed"][0] * W, nations[b]["seed"][1] * H
        mx, my = (ax + bx) / 2, (ay + by) / 2
        nx_, ny_ = -(by - ay), (bx - ax)
        ln = math.hypot(nx_, ny_) or 1
        off = prng.uniform(-0.18, 0.18) * math.hypot(bx - ax, by - ay)
        cx, cy = mx + nx_ / ln * off, my + ny_ / ln * off
        pts = []
        for k in range(121):
            t = k / 120
            px = (1 - t) ** 2 * ax + 2 * (1 - t) * t * cx + t * t * bx
            py = (1 - t) ** 2 * ay + 2 * (1 - t) * t * cy + t * t * by
            px += math.sin(t * 9 + a) * 10
            py += math.cos(t * 7 + b) * 8
            pts.append((px, py))
        # sur terre : chemin de terre battue ; au-dessus de la mer : route maritime ; vers une île flottante :
        # pont de lumière en pointillés (les portails la relient)
        sky_route = nations[a]["mode"] == "sky" or nations[b]["mode"] == "sky"
        runs, cur, cur_on = [], [], None
        for (px, py) in pts:
            xi, yi = int(np.clip(px, 0, W - 1)), int(np.clip(py, 0, H - 1))
            on = bool(groundM[yi, xi])
            if cur_on is None or on == cur_on:
                cur.append((px, py))
            else:
                runs.append((cur_on, cur + [(px, py)]))
                cur = [(px, py)]
            cur_on = on
        runs.append((cur_on, cur))
        for on, seg in runs:
            if len(seg) < 2:
                continue
            if on and not sky_route:
                draw.line(seg, fill=(92, 66, 40, 200), width=13, joint="curve")
                draw.line(seg, fill=(196, 160, 104, 255), width=8, joint="curve")
                for k in range(0, len(seg) - 1, 3):
                    draw.line([seg[k], seg[k + 1]], fill=(150, 116, 72, 230), width=3)
            elif sky_route:
                for k in range(0, len(seg) - 1, 4):
                    x0, y0 = seg[k]
                    draw.ellipse([x0 - 6, y0 - 6, x0 + 6, y0 + 6], fill=(150, 230, 255, 200), outline=(255, 255, 255, 230), width=2)
            else:
                for k in range(0, len(seg) - 1, 4):
                    draw.line([seg[k], seg[min(k + 2, len(seg) - 1)]], fill=(250, 250, 245, 220), width=5)
        for (px, py) in pts:
            gx_, gy_ = int(px / 8), int(py / 8)
            blocked[max(0, gy_ - 2):gy_ + 3, max(0, gx_ - 2):gx_ + 3] = True
        n_a, n_b = nations[a], nations[b]
        n_a.setdefault("road_pts", []).append(pts)

    # ── Villes de la Conquête : capitale au cœur de sa région, autres réparties (même biome)
    city_pos = {}
    by_biome = {}
    for c in data.get("cities", []):
        by_biome.setdefault(c["biome"], []).append(c)
    for i, n in enumerate(nations):
        cs = by_biome.get(n["biome"], [])
        reg = (regionF == i) & groundM & (dist_g > 40)
        ys, xs = np.nonzero(reg[::8, ::8])
        cand = list(zip(xs * 8, ys * 8))
        prng.shuffle(cand)
        placed = [(n["seed"][0] * W, n["seed"][1] * H)]
        for c in cs:
            if c["kind"] == "capital" or (c["id"] == cs[0]["id"] and "capitale" not in [x["id"] for x in cs]):
                pos = placed[0]
            else:
                pos = None
                for need in (210, 160, 120, 80, 40):
                    for (px, py) in cand:
                        if all(math.hypot(px - qx, py - qy) > need for (qx, qy) in placed):
                            pos = (px, py)
                            break
                    if pos:
                        break
                if pos is None:
                    pos = (placed[0][0] + prng.uniform(-90, 90), placed[0][1] + prng.uniform(-60, 60))
                placed.append(pos)
            city_pos[c["id"]] = (pos[0] / W, pos[1] / H)
            gx_, gy_ = int(pos[0] / 8), int(pos[1] / 8)
            blocked[max(0, gy_ - 6):gy_ + 4, max(0, gx_ - 7):gx_ + 8] = True
        gx_, gy_ = int(n["seed"][0] * W / 8), int(n["seed"][1] * H / 8)
        blocked[max(0, gy_ - 20):gy_ + 8, max(0, gx_ - 20):gx_ + 20] = True   # médaillon (dessous) et nom (dessus)

    # ── Montagnes peintes (sommets enneigés en montagne, pitons sombres ailleurs)
    items = []          # (y_pied, kind, data)
    for i, n in enumerate(nations):
        k, snow = BIOME_PEAKS.get(n["biome"], (0.0, False))
        if k <= 0:
            continue
        reg = (regionF[::8, ::8] == i) & groundM[::8, ::8] & ~blocked
        ys, xs = np.nonzero(reg)
        cnt = int(len(xs) * 0.022 * k)
        sel = prng.sample(range(len(xs)), min(cnt, len(xs))) if len(xs) else []
        for j in sel:
            px, py = xs[j] * 8 + prng.uniform(-4, 4), ys[j] * 8 + prng.uniform(-4, 4)
            items.append((py, "peak", (px, py, prng.uniform(0.7, 1.35) * (1.0 if snow else 0.75), snow, n["colors"])))
            blocked[max(0, ys[j] - 3):ys[j] + 2, max(0, xs[j] - 4):xs[j] + 5] = True

    # ── Décor semé (échantillonnage en grille jittérée)
    step = 22
    for gy in range(step // 2, H, step):
        for gx in range(step // 2, W, step):
            px = gx + prng.uniform(-step * 0.45, step * 0.45)
            py = gy + prng.uniform(-step * 0.45, step * 0.45)
            xi, yi = int(px), int(py)
            if xi < 0 or yi < 0 or xi >= W or yi >= H or not groundM[yi, xi] or dist_g[yi, xi] < 14:
                continue
            if blocked[yi // 8, xi // 8] or river_mask[yi, xi]:
                continue
            n = nations[regionF[yi, xi]]
            dens = BIOME_DENSITY.get(n["biome"], 0.8) * (0.35 + 0.9 * tex[yi, xi])
            if prng.random() > dens * 0.62:
                continue
            table = BIOME_DECOR.get(n["biome"], TREES)
            roles = [r for r in table]
            role = prng.choices(roles, weights=[r[1] for r in roles])[0]
            sp = sprite(n["folder_wk"], role[0], int(role[2] * prng.uniform(0.85, 1.15) * H / 2048))
            if sp is None:
                continue
            items.append((py, "sprite", (px, py, sp, prng.random() < 0.5)))
    # villes : petit groupe de bâtiments sous chaque repère
    for i, n in enumerate(nations):
        for c in by_biome.get(n["biome"], []):
            if c["id"] not in city_pos:
                continue
            cx, cy = city_pos[c["id"]][0] * W, city_pos[c["id"]][1] * H
            big = c["kind"] == "capital"
            for k in range(3 if big else 2):
                role = prng.choice(CITY_ROLES)
                sp = sprite(n["folder_wk"], role, int((70 if big else 54) * H / 2048))
                if sp is None:
                    continue
                ox, oy = prng.uniform(-30, 30) * (1.4 if big else 1), prng.uniform(-10, 14)
                items.append((cy + oy, "sprite", (cx + ox, cy + oy, sp, prng.random() < 0.5)))

    items.sort(key=lambda it: it[0])
    crystal_pts = [(d[0], d[1] - d[2].height * 0.5, d[2].height) for _, kind, d in items
                   if kind == "sprite" and nations[regionF[int(min(H - 1, max(0, d[1]))), int(min(W - 1, max(0, d[0])))]]["biome"] == "Cristaux"]
    shadow_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow_layer)
    for _, kind, d in items:
        if kind == "sprite":
            px, py, sp, _f = d
            sd.ellipse([px - sp.width * 0.38, py - sp.width * 0.10, px + sp.width * 0.38, py + sp.width * 0.10], fill=(0, 0, 0, 70))
        else:
            px, py, s, _snow, _c = d
            sd.ellipse([px - 46 * s, py - 10 * s, px + 46 * s, py + 10 * s], fill=(0, 0, 0, 60))
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(3))
    canvas.alpha_composite(shadow_layer)
    for _, kind, d in items:
        if kind == "sprite":
            px, py, sp, flip = d
            if flip:
                sp = sp.transpose(Image.FLIP_LEFT_RIGHT)
            canvas.alpha_composite(sp, (int(px - sp.width / 2), int(py - sp.height)))
        else:
            _draw_peak(canvas, *d)

    # ── Brumes : île noyée dans la brume ; Vents : nuages accrochés sous l'île
    arr0 = np.asarray(canvas).astype(np.float32)
    for i, n in enumerate(nations):
        if n["mode"] != "sky":
            continue
        m = ((regionF == i) & skyM).astype(np.uint8)
        if not m.any():
            continue
        d_out = cv2.distanceTransform(1 - m, cv2.DIST_L2, 5)
        d_in = cv2.distanceTransform(m, cv2.DIST_L2, 5)
        wisps = cv2.resize(fbm(H // 4, W // 4, rng, 5, 12), (W, H))
        if n["biome"] == "Brumes":
            ring = np.exp(-((d_out - 30) / 75) ** 2) * (m == 0) + np.clip(1 - d_in / 50, 0, 1) * 0.3 * (m > 0)
            below = np.exp(-((d_out - 90) / 110) ** 2) * 0.45
            fog = np.clip((ring + below) * (0.55 + 0.7 * wisps) - 0.15, 0, 0.88)
            fc = np.array([226, 222, 240.0])
        else:
            ring = np.exp(-((d_out - 25) / 70) ** 2) * (m == 0)
            fog = np.clip(ring * (wisps - 0.35) * 2.6, 0, 0.95)
            fc = np.array([250, 250, 252.0])
        # le dessous de l'île reste visible : la brume s'y éclaircit (un voile pour les Brumes)
        fog = fog * (1.0 - (0.55 if n["biome"] == "Brumes" else 0.85) * under_vis)
        arr0[..., :3] = arr0[..., :3] * (1 - fog[..., None]) + fc * fog[..., None]
    canvas = Image.fromarray(np.clip(arr0, 0, 255).astype(np.uint8), "RGBA")

    # ── Nuages sur les bords et voile
    arr = np.asarray(canvas).astype(np.float32)
    cl = cv2.resize(fbm(H // 8, W // 8, rng, 5, 4), (W, H))
    ex_ = np.arange(W, dtype=np.float32)[None, :]
    ey_ = np.arange(H, dtype=np.float32)[:, None]
    edge = np.minimum(np.minimum(ex_, W - 1 - ex_), np.minimum(ey_, H - 1 - ey_)) / float(H)
    cl2 = cv2.resize(fbm(H // 4, W // 4, rng, 5, 10), (W, H))
    cover = np.clip(1 - edge / 0.06, 0, 1)
    cloud = np.clip(((cl * 0.6 + cl2 * 0.4) - 0.70 + cover * 0.38) * 5.0, 0, 1) * np.clip(cover * 3, 0, 1)
    cshade = np.clip(1.0 - (cv2.GaussianBlur(cloud, (0, 0), 6) - cloud) * 0.0 - (1 - cl2) * 0.18, 0.75, 1.0)
    cc = (238 * cshade)[..., None] * np.array([1.0, 1.0, 1.04])
    arr[..., :3] = arr[..., :3] * (1 - cloud[..., None] * 0.92) + cc * cloud[..., None] * 0.92
    vign = 1 - 0.22 * np.clip(np.hypot((np.arange(W)[None, :] - W / 2) / (W / 2), (np.arange(H)[:, None] - H / 2) / (H / 2)) - 0.55, 0, 1)
    arr[..., :3] *= vign[..., None]
    canvas = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")

    # ── Noms des régions (bannière parchemin)
    font = None
    for fp in FONT_CANDIDATES:
        if os.path.exists(fp):
            font = ImageFont.truetype(fp, int(34 * H / 2048))
            break
    if font is None:
        font = ImageFont.load_default()
    d2 = ImageDraw.Draw(canvas, "RGBA")
    for n in nations:
        # au-dessus du cœur de la région : le médaillon de la carte des nations et son nom occupent le dessous
        x, y = n["seed"][0] * W, n["seed"][1] * H - 118 * H / 2048
        txt = n["name"]
        tb = d2.textbbox((0, 0), txt, font=font)
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        acc = tuple(int(255 * v) for v in n.get("accent", [0.8, 0.7, 0.4]))
        box = [x - tw / 2 - 22, y - th / 2 - 12, x + tw / 2 + 22, y + th / 2 + 14]
        d2.rounded_rectangle([box[0] + 3, box[1] + 4, box[2] + 3, box[3] + 4], 12, fill=(0, 0, 0, 90))
        d2.rounded_rectangle(box, 12, fill=(246, 232, 196, 235), outline=acc + (255,), width=4)
        d2.text((x - tw / 2 - tb[0], y - th / 2 - tb[1]), txt, font=font, fill=(62, 44, 26, 255))

    canvas.convert("RGB").save(out_img, quality=90)
    # masques d'animation (même convention que tools/conquest_fx_masks.py) : R eau, G lave, B cristaux
    fw, fh = 768, 512
    water = (~groundM).astype(np.float32)
    water[river_mask > 0] = 1.0
    sky_sh = cv2.resize(skyM.astype(np.float32), (fw, fh), interpolation=cv2.INTER_AREA)
    r = cv2.resize(water, (fw, fh), interpolation=cv2.INTER_AREA) * (1 - np.clip(sky_sh * 2, 0, 1))
    g = cv2.resize(lava, (fw, fh), interpolation=cv2.INTER_AREA)
    b = np.zeros((fh, fw), np.float32)
    for (cx, cy, hh) in crystal_pts:
        cv2.circle(b, (int(cx * fw / W), int(cy * fh / H)), max(2, int(hh * 0.35 * fw / W)), 1.0, -1)
    b = cv2.GaussianBlur(b, (0, 0), 2)
    fx = np.dstack([np.clip(r, 0, 1), np.clip(g * 1.4, 0, 1), np.clip(b, 0, 1)])
    fx_path = os.path.splitext(out_img)[0] + "_fx.png"
    Image.fromarray((fx * 255).astype(np.uint8), "RGB").save(fx_path)
    layout = {
        "size": [W, H], "seed": seed, "image": os.path.basename(out_img), "fx": os.path.basename(fx_path),
        "nations": {n["zone"]: [round(n["seed"][0], 4), round(n["seed"][1], 4)] for n in nations},
        "cities": {k: [round(v[0], 4), round(v[1], 4)] for k, v in city_pos.items()},
    }
    if out_json:
        with open(out_json, "w", encoding="utf-8") as f:
            json.dump(layout, f, ensure_ascii=False, indent=1)
    return layout


def _draw_peak(canvas, px, py, s, snow, colors):
    """Montagne stylisée : deux pans (éclairé / ombré), arête, neige ou roche sombre au sommet."""
    mid, dark, light = colors
    w, h = 92 * s, 86 * s
    base_l = np.array([150, 140, 128.0])
    rock_l = (150, 146, 140) if snow else tuple(int(v) for v in base_l * 0.7 + np.asarray(mid) * 0.3)
    rock_d = (96, 92, 98) if snow else tuple(int(v * 0.62) for v in base_l * 0.7 + np.asarray(mid) * 0.3)
    top = (px + w * 0.05, py - h)
    L, R = (px - w / 2, py), (px + w / 2, py)
    d = ImageDraw.Draw(canvas, "RGBA")
    d.polygon([L, top, (px + w * 0.08, py)], fill=rock_l + (255,))
    d.polygon([(px + w * 0.08, py), top, R], fill=rock_d + (255,))
    if snow:
        sn = [(top[0] - w * 0.17, top[1] + h * 0.30), top, (top[0] + w * 0.19, top[1] + h * 0.32),
              (top[0] + w * 0.06, top[1] + h * 0.24), (top[0] - w * 0.04, top[1] + h * 0.34)]
        d.polygon(sn, fill=(246, 250, 255, 255))
    # crête secondaire et éboulis : relief moins « triangle »
    d.polygon([(px - w * 0.30, py), (px - w * 0.18, py - h * 0.45), (px - w * 0.02, py)], fill=tuple(int(v * 0.88) for v in rock_l) + (255,))
    d.line([(px - w * 0.18, py - h * 0.45), (px - w * 0.02, py)], fill=(40, 36, 40, 90), width=max(1, int(1.2 * s)))
    d.line([L, top, R], fill=(40, 36, 40, 230), width=max(2, int(2.5 * s)))
    d.line([top, (px + w * 0.08, py)], fill=(40, 36, 40, 120), width=max(1, int(1.5 * s)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data")
    ap.add_argument("out_img")
    ap.add_argument("out_json", nargs="?", default="")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--width", type=int, default=3072)
    ap.add_argument("--height", type=int, default=2048)
    ap.add_argument("--extra", action="append", default=[],
                    help="zone:Nom:Biome:dossier[:après_zone] — nation de démonstration")
    a = ap.parse_args()
    with open(a.data, encoding="utf-8") as f:
        data = json.load(f)
    for ex in a.extra:
        parts = ex.split(":")
        zone, name, biome, folder = parts[:4]
        after = parts[4] if len(parts) > 4 else ""
        nat = {"zone": zone, "name": name, "biome": biome, "folder": folder, "accent": [0.8, 0.5, 0.4], "links": []}
        zs = [n["zone"] for n in data["nations"]]
        pos = zs.index(after) + 1 if after in zs else len(zs) - 1
        prev = data["nations"][pos - 1]
        nxt = data["nations"][pos] if pos < len(zs) else None
        nat["links"] = [prev["zone"]] + ([nxt["zone"]] if nxt else [])
        if nxt and nxt["zone"] in prev["links"]:
            prev["links"].remove(nxt["zone"])
        if nxt and prev["zone"] in nxt["links"]:
            nxt["links"].remove(prev["zone"])
        data["nations"].insert(pos, nat)
    generate(data, a.out_img, a.out_json, a.width, a.height, a.seed)
    print("carte :", a.out_img)


if __name__ == "__main__":
    main()
