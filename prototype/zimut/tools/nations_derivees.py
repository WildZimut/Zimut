#!/usr/bin/env python3
"""nations_derivees.py — V567 : visuels provisoires des Nations Arènes (Champion) et Aimants (Magnétiseur).

En attendant les planches dessinées, chaque visuel est dérivé d'une Nation existante par un
virage de teinte ciblé (HSV), alpha conservé :
  * Arènes  : Sables (grès doré -> grès rouge / terre cuite), boss et guerriers des Cimes et du Brasier
              passés au cramoisi et au bronze, loup de la Sylve passé en fauve doré ;
  * Aimants : Rouages (cuivre et laiton -> acier bleuté), les bleus et les verts restent en place.

Usage (depuis prototype/zimut) :  python3 tools/nations_derivees.py [--only arenes|aimants] [--force]
Les fichiers déjà présents ne sont pas réécrits sans --force (pour ne pas écraser une vraie planche).
"""
import argparse
import glob
import os
import sys

import cv2
import numpy as np
from PIL import Image

A = "assets/"


def _hsv(rgb):
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    return hsv[..., 0] * (360.0 / 256.0), hsv[..., 1] / 255.0, hsv[..., 2] / 255.0


def _rgb(h, s, v):
    hsv = np.stack([np.mod(h, 360.0) * (256.0 / 360.0), np.clip(s, 0, 1) * 255.0, np.clip(v, 0, 1) * 255.0], -1)
    hsv[..., 0] = np.minimum(hsv[..., 0], 255.0)
    return cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB_FULL)


def _band(h, lo, hi, soft=12.0):
    """Poids 1 dans [lo, hi] (degrés), fondu sur `soft` degrés de chaque côté."""
    d = np.maximum(lo - h, h - hi)
    return np.clip(1.0 - d / soft, 0.0, 1.0)


# ── profils de couleur : (h, s, v) -> (h, s, v) ──────────────────────────
def _skin(h, s, v):
    """Masque des carnations (pêche, hâlé) : on ne les rougit pas."""
    sb = np.clip((s - 0.10) / 0.08, 0, 1) * np.clip((0.72 - s) / 0.1, 0, 1)
    return _band(h, 6, 42, 8) * sb * np.clip((v - 0.45) / 0.12, 0, 1)


def p_gres_rouge(h, s, v, keep_skin=False):
    """Sables -> Arènes : sable doré vers grès rouge (terre cuite), verts un peu olivâtres."""
    w = _band(h, 12, 62, 14) * np.clip(s * 4.0, 0, 1)
    if keep_skin:
        w = w * (1.0 - _skin(h, s, v))
    h2 = h - 20.0 * w
    s2 = s * (1.0 - 0.06 * w)
    v2 = v * (1.0 - 0.12 * w)
    g = _band(h, 70, 160, 15)
    h2 = h2 - 18.0 * g
    return h2, s2, v2


def p_bleu_vers_cramoisi(h, s, v):
    """Boss des Cimes -> Champion déchu : bleus d'acier vers cramoisi, glaces vers bronze."""
    w = _band(h, 175, 255, 15) * np.clip(s * 5.0, 0, 1)
    target = np.where(v > 0.72, 36.0, 356.0)          # reflets clairs dorés, aplats cramoisis
    dh = ((target - h + 180.0) % 360.0) - 180.0
    return h + dh * w, s * (1.0 + 0.35 * w), v * (1.0 - 0.05 * w)


def p_guerrier(h, s, v):
    """Bruns et orangés -> rouge de lice, cuirs plus saturés."""
    w = _band(h, 8, 55, 12) * np.clip(s * 4.0, 0, 1) * (1.0 - _skin(h, s, v))
    return h - 18.0 * w, s * (1.0 + 0.30 * w), v


def p_fauve(h, s, v):
    """Loup gris-vert -> fauve doré."""
    w = _band(h, 55, 200, 20)
    dh = ((32.0 - h + 180.0) % 360.0) - 180.0
    s2 = np.where(w > 0, np.maximum(s, 0.0) * (1.0 + 1.4 * w) + 0.18 * w * (v > 0.25), s)
    return h + dh * w, s2, v * (1.0 + 0.06 * w)


def p_cramoisi(h, s, v):
    """Orange du Brasier -> cramoisi, rouge profond."""
    w = _band(h, 0, 50, 14) * np.clip(s * 4.0, 0, 1) * (1.0 - _skin(h, s, v))
    return h - 16.0 * w, s * (1.0 + 0.10 * w), v * (1.0 - 0.04 * w)


def p_acier_bleu(h, s, v, keep_skin=False):
    """Rouages -> Aimants : cuivre, laiton, briques et rouille vers acier bleuté ; bleus intacts."""
    hw = np.where(h > 330.0, h - 360.0, h)
    w = _band(hw, -12, 58, 10) * np.clip(s * 3.0, 0, 1)
    if keep_skin:
        w = w * (1.0 - _skin(h, s, v))
    h2 = h + (212.0 - 35.0 - (h - hw)) * w + (hw - 35.0) * 0.25 * w   # 35° (laiton) -> 212° (acier bleu)
    # verdure : plus éteinte, tirée vers le vert-de-gris des galeries
    g = _band(h, 62, 165, 14)
    h2 = h2 + (((150.0 - h2 + 180.0) % 360.0) - 180.0) * 0.45 * g
    s = s * (1.0 - 0.35 * g)
    s2 = s * (1.0 - 0.18 * w)
    v2 = v * (1.0 - 0.04 * w)
    # légère dominante froide sur les gris
    grey = 1.0 - np.clip(s * 4.0, 0, 1)
    h2 = np.where(grey > 0.5, h2 * (1 - grey) + 218.0 * grey, h2)
    s2 = s2 + 0.06 * grey * (v > 0.12)
    return h2, s2, v2


PROFILES = {"gres_rouge": p_gres_rouge, "gres_rouge_pnj": lambda h, s, v: p_gres_rouge(h, s, v, True),
            "copie": lambda h, s, v: (h, s, v),
            "acier_bleu_sol": lambda h, s, v: (lambda r: (r[0], r[1] * 0.55, r[2] * 0.92))(p_acier_bleu(h, s, v)), "bleu_vers_cramoisi": p_bleu_vers_cramoisi, "guerrier": p_guerrier,
            "fauve": p_fauve, "cramoisi": p_cramoisi, "acier_bleu": p_acier_bleu}


def recolor_file(src, dst, prof):
    im = Image.open(src)
    has_alpha = im.mode in ("RGBA", "LA", "PA") or (im.mode == "P" and "transparency" in im.info)
    rgba = np.array(im.convert("RGBA"))
    h, s, v = _hsv(np.ascontiguousarray(rgba[..., :3]))
    rgb = _rgb(*PROFILES[prof](h, s, v))
    out = np.dstack([rgb, rgba[..., 3]]) if has_alpha else rgb
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    img = Image.fromarray(out, "RGBA" if has_alpha else "RGB")
    ext = os.path.splitext(dst)[1].lower()
    if ext == ".webp":
        img.save(dst, "WEBP", quality=88, method=4)
    elif ext in (".jpg", ".jpeg"):
        img.convert("RGB").save(dst, "JPEG", quality=88)
    else:
        img.save(dst, "PNG", compress_level=6)


def _files(pattern):
    return sorted(f for f in glob.glob(A + pattern) if not f.endswith(".import"))


def jobs(nation):
    """[(source, destination, profil)]"""
    out = []

    def tree(src_dir, dst_dir, prof):
        for f in sorted(glob.glob(A + src_dir + "/**/*", recursive=True)):
            if os.path.isfile(f) and not f.endswith(".import") and os.path.splitext(f)[1].lower() in (".png", ".webp", ".jpg"):
                out.append((f, f.replace(A + src_dir, A + dst_dir, 1), prof))

    def prefix(src_glob, old, new, prof):
        for f in _files(src_glob):
            d, b = os.path.split(f)
            out.append((f, os.path.join(d, b.replace(old, new, 1)), prof))

    if nation == "arenes":
        tree("sprites/decor/sables_wk", "sprites/decor/arenes_wk", "gres_rouge")
        tree("sprites/npc/sables", "sprites/npc/arenes", "gres_rouge_pnj")
        tree("ui/conquest/city/sables", "ui/conquest/city/arenes", "gres_rouge")
        tree("ui/conquest/cities/batiments/sables", "ui/conquest/cities/batiments/arenes", "gres_rouge")
        prefix("ui/conquest/cities/sables.jpg", "sables", "arenes", "gres_rouge")
        prefix("sprites/tiles/sables_wk_*.png", "sables_wk", "arenes_wk", "gres_rouge")
        prefix("sprites/tiles/desert_ground_0*.png", "desert_ground", "arenes_ground", "gres_rouge")
        prefix("sprites/nations/boss/cimes*.png", "cimes", "arenes", "bleu_vers_cramoisi")
        e = "sprites/nations/ennemis/"
        prefix(e + "cimes/guerrier_des_monts*.png", "guerrier_des_monts", "gladiateur", "guerrier")
        prefix(e + "sylvestre/loup_forestier*.png", "loup_forestier", "fauve_des_arenes", "fauve")
        prefix(e + "brasier/lieutenant*.png", "lieutenant", "retiaire", "cramoisi")
        prefix(e + "cimes/rochebrute*.png", "rochebrute", "colosse_des_arenes", "gres_rouge")
        out[:] = [(s, d.replace(e + "cimes/", e + "arenes/").replace(e + "sylvestre/", e + "arenes/").replace(e + "brasier/", e + "arenes/"), p) for s, d, p in out]
        prefix("ui/forge/stone_desert.png", "desert", "arenes", "gres_rouge")
        prefix("ui/forge/pshard_desert.png", "desert", "arenes", "gres_rouge")
    elif nation == "aimants":
        tree("sprites/decor/rouages_wk", "sprites/decor/aimants_wk", "acier_bleu")
        tree("sprites/npc/rouages", "sprites/npc/aimants", "copie")   # mineurs et mécaniciens : tels quels
        tree("ui/conquest/city/rouages", "ui/conquest/city/aimants", "acier_bleu")
        tree("ui/conquest/cities/batiments/rouages", "ui/conquest/cities/batiments/aimants", "acier_bleu")
        prefix("sprites/tiles/rouages_wk_*.png", "rouages_wk", "aimants_wk", "acier_bleu_sol")
        prefix("sprites/tiles/rouages_ground_0*.png", "rouages_ground", "aimants_ground", "acier_bleu")
        prefix("sprites/nations/boss/rouages*.png", "rouages", "aimants", "acier_bleu")
        e = "sprites/nations/ennemis/rouages/"
        for a, b in (("drone_aerien", "drone_aimante"), ("araignee_mecanique", "araignee_aimantee"),
                     ("roue_engrenee", "roue_polaire"), ("automate_de_combat", "golem_magnetique")):
            for f in _files(e + a + "*.png"):
                out.append((f, f.replace("/rouages/", "/aimants/").replace(a, b, 1), "acier_bleu"))
        prefix("ui/forge/stone_rouages.png", "rouages", "aimants", "acier_bleu")
        prefix("ui/forge/pshard_rouages.png", "rouages", "aimants", "acier_bleu")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", choices=["arenes", "aimants"])
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    for nation in ([a.only] if a.only else ["arenes", "aimants"]):
        todo = jobs(nation)
        n = 0
        for src, dst, prof in todo:
            if os.path.exists(dst) and not a.force:
                continue
            recolor_file(src, dst, prof)
            n += 1
        print("%s : %d fichiers écrits (%d prévus)" % (nation, n, len(todo)))


if __name__ == "__main__":
    sys.exit(main())
