#!/usr/bin/env python3
"""forge_icons.py — vignettes de la Forge (V559), dessinées en vectoriel avec cairo.

Génère, dans assets/ui/forge/ :
  • items/<slug>.png      une icône par objet du catalogue (data/stuff.txt + data/craft.txt),
                          forme déduite du type et du nom, matière/couleur déduite du nom ;
  • frame_<rareté>.png    cadres de vignette (commun, rare, epique, legendaire) ;
  • shard_<stat>.png      éclats de caractéristique (un cristal par caractéristique) ;
  • pshard_<nation>.png   éclats de Pierre (un par Nation) ;
  • stone_<nation>.png    Pierres Élémentaires ;
  • res2_<ressource>.png  ressources (lingot, bûche, cuir, cristal, fiole), plus grandes.

Usage : python3 tools/forge_icons.py   (depuis prototype/zimut ; pip install cairocffi pillow)
"""
import csv
import math
import os
import re
import unicodedata

import cairocffi as cairo
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui", "forge")
S = 256            # taille de dessin
ITEM_PX = 128      # taille enregistrée des objets (V561 : 128 px, palette de 256 couleurs)
OUTLINE = (0.09, 0.07, 0.06)
LW = 7.0


# ── Couleurs ────────────────────────────────────────────────────────────────
def hx(h, a=1.0):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mix(c1, c2, t):
    return tuple(c1[i] * (1 - t) + c2[i] * t for i in range(3)) + ((c1[3] if len(c1) > 3 else 1.0),)


def light(c, t):
    return mix(c, (1, 1, 1, 1), t)


def dark(c, t):
    return mix(c, (0, 0, 0, 1), t)


# Matières : (clair, moyen, sombre)
MAT = {
    "fer": (hx("e8eef5"), hx("a9b6c4"), hx("5d6b7b")),
    "acier": (hx("f4f8ff"), hx("b9c8dc"), hx("61728c")),
    "or": (hx("fff1a8"), hx("f2c14e"), hx("a66d12")),
    "bois": (hx("d9a46a"), hx("a8703c"), hx("6b4120")),
    "cuir": (hx("d6955c"), hx("a8653a"), hx("673a1e")),
    "toile": (hx("efe3c2"), hx("cdb88a"), hx("8c7548")),
    "noir": (hx("7a7f8f"), hx("3e4250"), hx("1c1e26")),
    "rouille": (hx("d79a6a"), hx("9c5d35"), hx("5a3016")),
    "blanc": (hx("ffffff"), hx("e6e9f2"), hx("a7b0c4")),
    "paille": (hx("f7e39a"), hx("dcb85a"), hx("9a7a2c")),
}

# Thèmes : matière principale, accent (gemme/lueur), lueur éventuelle, tissu
THEMES = {
    "fer": dict(metal="fer", gem=hx("6fb7ff"), glow=None, cloth=hx("4f6f9a")),
    "acier": dict(metal="acier", gem=hx("8fd0ff"), glow=None, cloth=hx("3f5f8f")),
    "bois": dict(metal="fer", wood="bois", gem=hx("8fe07a"), glow=None, cloth=hx("5f8f4a")),
    "cuir": dict(metal="fer", leather="cuir", gem=hx("e0b060"), glow=None, cloth=hx("8a5a32")),
    "chasseur": dict(metal="acier", leather="cuir", gem=hx("7bd36b"), glow=None, cloth=hx("3f7a45")),
    "tank": dict(metal="fer", gem=hx("6fa8e8"), glow=None, cloth=hx("355a8a")),
    "or": dict(metal="or", gem=hx("ff5a6a"), glow=None, cloth=hx("b0273a")),
    "roi": dict(metal="or", gem=hx("ff3b5c"), glow=hx("ffd86b"), cloth=hx("8e1b2e")),
    "lumiere": dict(metal="blanc", trim="or", gem=hx("fff2a0"), glow=hx("fff3b0"), cloth=hx("f2e2a6")),
    "sacre": dict(metal="blanc", trim="or", gem=hx("8fe9ff"), glow=hx("fff7cf"), cloth=hx("e9e2ff")),
    "runique": dict(metal="acier", gem=hx("49d6ff"), glow=hx("49d6ff"), rune=hx("5ee6ff"), cloth=hx("2c4f7a")),
    "magique": dict(metal="acier", trim="or", gem=hx("c084ff"), glow=hx("b77cff"), cloth=hx("5b2f9a")),
    "maudit": dict(metal="noir", gem=hx("ff3048"), glow=hx("ff2e4e"), cloth=hx("5a1020")),
    "noir": dict(metal="noir", gem=hx("ff5a3a"), glow=None, cloth=hx("2a2030")),
    "poison": dict(metal="acier", gem=hx("7cff6a"), glow=hx("7cff6a"), drip=hx("7cff6a"), cloth=hx("2f6a2a")),
    "feu": dict(metal="acier", gem=hx("ffb040"), glow=hx("ff7a2a"), flame=True, cloth=hx("9a2a12")),
    "tonnerre": dict(metal="acier", trim="or", gem=hx("ffe75a"), glow=hx("7fd7ff"), bolt=True, cloth=hx("2b3f8a")),
    "vent": dict(metal="blanc", gem=hx("9ff3ff"), glow=hx("9ff3ff"), swirl=True, cloth=hx("4aa8c8")),
    "mer": dict(metal="acier", gem=hx("3fe0d0"), glow=hx("3fe0d0"), cloth=hx("1f6f86")),
    "astral": dict(metal="noir", trim="or", gem=hx("a9b8ff"), glow=hx("8fa2ff"), stars=True, cloth=hx("232a6a")),
    "legendaire": dict(metal="or", gem=hx("ff9a2a"), glow=hx("ffb347"), cloth=hx("a8451a")),
    "ultime": dict(metal="blanc", trim="or", gem=hx("ff6af0"), glow=hx("b0f0ff"), prism=True, cloth=hx("6a2aa8")),
    "rouille": dict(metal="rouille", gem=hx("c08050"), glow=None, cloth=hx("6a4028")),
    "argent": dict(metal="blanc", gem=hx("9fd8ff"), glow=None, cloth=hx("6a7a9a")),
    "serpent": dict(metal="or", gem=hx("6aff8a"), glow=hx("6aff8a"), drip=hx("6aff8a"), cloth=hx("2f6a2a")),
    "garde": dict(metal="fer", trim="or", gem=hx("6fa8e8"), glow=None, cloth=hx("2f4f8a")),
    "colosse": dict(metal="noir", trim="or", gem=hx("ff9a3a"), glow=None, cloth=hx("5a3a1a")),
    "arcenciel": dict(metal="blanc", gem=hx("ff6af0"), glow=hx("ffffff"), prism=True, cloth=hx("6a6aff")),
    "paille": dict(metal="fer", gem=hx("e0b060"), glow=None, cloth=hx("9a7a2c")),
    "mage": dict(metal="acier", trim="or", gem=hx("c084ff"), glow=hx("b77cff"), stars=True, cloth=hx("3a2f9a")),
    "lin": dict(metal="fer", gem=hx("9fd8ff"), glow=None, cloth=hx("d8c9a0")),
    "adepte_v": dict(metal="fer", gem=hx("b6ff6a"), glow=hx("b6ff6a"), cloth=hx("4f7a2a")),
    "laine": dict(metal="fer", gem=hx("ff9a6a"), glow=None, cloth=hx("4f78b8")),
}


def theme_of(name):
    n = name.lower()
    rules = [
        # V561 : cuir sylvestre (Sylvain, Invocateur)
        ("clairière", "bois"), ("bosquet", "chasseur"), ("des ronces", "poison"), ("esprit-loup", "argent"),
        ("sous-bois", "adepte_v"), ("esprit ancien", "mer"), ("sylve profonde", "serpent"),
        ("meute spectrale", "astral"), ("grand chêne", "legendaire"), ("âme sylvestre", "vent"),
        # V561 : suffixes des nouvelles tranches (testés avant les anciens mots-clés)
        ("conscrit", "rouille"), ("soldat", "fer"), ("vétéran", "garde"), ("gardien", "garde"),
        ("du chevalier", "acier"), ("croisé", "sacre"), ("du champion", "or"), ("seigneur de guerre", "noir"),
        ("colosse d'airain", "colosse"), ("conquérant", "roi"),
        ("braconnier", "cuir"), ("pisteur", "chasseur"), ("rôdeur", "chasseur"), ("traqueur nocturne", "noir"),
        ("loup gris", "argent"), ("basilic", "serpent"), ("de l'ombre", "maudit"), ("manticore", "feu"),
        ("dragon noir", "noir"), ("chasseur céleste", "vent"),
        ("apprenti", "lin"), ("novice", "laine"), ("adepte", "bois"), ("enchanteur", "magique"),
        ("arcaniste", "mage"), ("de la lune", "argent"), ("lunaire", "argent"), ("de l'astre", "astral"),
        ("grand sage", "sacre"), ("des cieux", "vent"), ("éther", "ultime"), ("jarl", "noir"),
        ("dragon", "legendaire"), ("paladin", "lumiere"), ("céleste", "vent"), ("de l'ours", "bois"),
        ("faucon", "chasseur"), ("elfique", "bois"), ("de l'aube", "lumiere"), ("oracle", "mage"),
        ("sorcier noir", "maudit"), ("étoiles", "astral"), ("phénix", "feu"), ("druide", "bois"),
        ("tempêtes", "tonnerre"), ("éternité", "ultime"),
        ("ultime", "ultime"), ("arc-en-ciel", "arcenciel"), ("lumière", "lumiere"), ("sacré", "sacre"),
        ("légendaire", "legendaire"), ("roi", "roi"), ("seigneur", "roi"), ("champion", "or"),
        ("runique", "runique"), ("rune", "runique"), ("maudit", "maudit"), ("noir", "noir"),
        ("empoisonn", "poison"), ("serpent", "serpent"), ("assassin", "noir"), ("venin", "poison"),
        ("flamboy", "feu"), ("berserker", "feu"), ("tonnerre", "tonnerre"), ("vent", "vent"),
        ("vitesse", "vent"), ("vive", "vent"), ("célérité", "vent"), ("coursier", "vent"),
        ("mers", "mer"), ("brumes", "mer"), ("astral", "astral"), ("archimage", "astral"),
        ("magi", "magique"), ("mana", "magique"), ("mage", "mage"), ("sorcier", "mage"), ("sage", "magique"),
        ("sagesse", "magique"), ("tempérament", "magique"), ("grave", "astral"), ("nodule", "bois"),
        ("rouille", "rouille"), ("colosse", "colosse"), ("titan", "colosse"), ("garde", "garde"),
        ("sentinelle", "garde"), ("chevalier", "garde"), ("héros", "or"), ("heros", "or"), ("vétéran", "garde"),
        ("veteran", "garde"), ("argent", "argent"), ("paille", "paille"), ("acier", "acier"),
        ("chasseur", "chasseur"), ("traqueur", "chasseur"), ("predateur", "chasseur"), ("prédateur", "chasseur"),
        ("skirmisseur", "chasseur"), ("tank", "tank"), ("guerre", "fer"), ("guerrier", "fer"),
        ("bucheron", "bois"), ("chene", "bois"), ("chêne", "bois"), ("bois", "bois"), ("cuir", "cuir"),
        ("toile", "cuir"), ("vagabond", "cuir"), ("voyage", "cuir"), ("apprenti", "fer"), ("milicien", "cuir"),
        ("capitaine", "garde"), ("écailles", "mer"), ("ecailles", "mer"), ("mailles", "fer"), ("précision", "or"),
        ("visée", "acier"), ("bataille", "fer"), ("vie", "lumiere"), ("force", "feu"), ("défense", "tank"),
        ("résistance", "runique"), ("fer", "fer"), ("long", "bois"), ("composite", "chasseur"), ("chasse", "chasseur"),
    ]
    for key, th in rules:
        if key in n:
            return th
    return "fer"


PREFIX_SHAPE = [
    ("chaperon", "capuche"), ("tunique", "armure_cuir"), ("manchettes", "gants"), ("mocassins", "bottes"),
    ("heaume", "casque"), ("capuche", "capuche"), ("coiffe", "chapeau_mage"), ("cuirasse", "armure"),
    ("brigandine", "armure_cuir"), ("robe", "robe"), ("gantelets", "gantelet"), ("mitaines", "gants"),
    ("solerets", "solerets"), ("sandales", "bottes"), ("chevalière", "bague"), ("anneau", "bague"),
    ("torque", "collier"), ("pendentif", "collier"), ("clou d'oreille", "boucle"), ("pendant d'oreille", "boucle"),
    ("manteau", "cape"), ("étole", "cape"), ("pavois", "bouclier_tour"), ("égide", "bouclier"),
]


def shape_of(item_type, name):
    n = name.lower()
    t = item_type.lower()
    for pre, shp in PREFIX_SHAPE:
        if n.startswith(pre):
            return shp
    if "arc" in t and "arc" in n and "arc-en-ciel" not in n:
        return "arc"
    if n.startswith("dague"):
        return "dague"
    if n.startswith("lame"):
        return "lame"
    if n.startswith("espadon") or "deux mains" in n or (n.startswith("épée") and "2 mains" in t):
        return "espadon"
    if n.startswith("épée"):
        return "epee"
    if n.startswith("massue"):
        return "massue"
    if n.startswith("marteau"):
        return "marteau"
    if n.startswith("hache d'armes") or (n.startswith("hache") and "2 mains" in t):
        return "hache2"
    if n.startswith("hache"):
        return "hache"
    if n.startswith("lance"):
        return "lance"
    if n.startswith("grand bâton") or (n.startswith("bâton") and "2 mains" in t):
        return "grand_baton"
    if n.startswith("bâton"):
        return "baton"
    if t == "bouclier":
        return "bouclier_rond" if "bois" in n else ("bouclier_tour" if any(k in n for k in ["tank", "ultime", "roi"]) else "bouclier")
    if n.startswith("chapeau"):
        if any(k in n for k in ["mage", "sorcier"]):
            return "chapeau_mage"
        if "paille" in n:
            return "chapeau_paille"
        return "chapeau"
    if t in ("casque",):
        if "cuir" in n or "chasseur" in n:
            return "capuche"
        if "roi" in n or "légendaire" in n:
            return "casque_roi"
        return "casque"
    if t == "armure":
        if "cuir" in n or "chasseur" in n:
            return "armure_cuir"
        if "magique" in n:
            return "robe"
        return "armure"
    if t == "bottes":
        return "bottes"
    if t == "cape":
        return "cape"
    if t == "gants":
        return "gantelet" if any(k in n for k in ["mailles", "ecailles", "écailles"]) else "gants"
    if t == "boucle d'oreille":
        return "boucle"
    if "collier" in n or "amulette" in n or t == "collier":
        return "amulette" if "amulette" in n else "collier"
    if "gantelet" in n:
        return "gantelet"
    if "oculaire" in n:
        return "oculaire"
    if "sablier" in n:
        return "sablier"
    return "bague"


def slug(name):
    s = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "_", s).strip("_")


# ── Primitives de dessin ────────────────────────────────────────────────────
class P:
    """Petit pinceau autour d'un contexte cairo."""

    def __init__(self, ctx):
        self.c = ctx

    def path(self, pts, close=True):
        c = self.c
        c.new_path()
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        if close:
            c.close_path()

    def lin(self, x0, y0, x1, y1, stops):
        g = cairo.LinearGradient(x0, y0, x1, y1)
        for off, col in stops:
            g.add_color_stop_rgba(off, *col)
        return g

    def rad(self, x, y, r0, r1, stops):
        g = cairo.RadialGradient(x, y, r0, x, y, r1)
        for off, col in stops:
            g.add_color_stop_rgba(off, *col)
        return g

    def fill_stroke(self, src, lw=LW, outline=OUTLINE):
        c = self.c
        if isinstance(src, tuple):
            c.set_source_rgba(*src)
        else:
            c.set_source(src)
        c.fill_preserve()
        c.set_source_rgba(*outline, 1.0)
        c.set_line_width(lw)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.stroke()

    def poly(self, pts, src, lw=LW):
        self.path(pts)
        self.fill_stroke(src, lw)

    def circle(self, x, y, r, src, lw=LW):
        self.c.new_path()
        self.c.arc(x, y, r, 0, 2 * math.pi)
        self.fill_stroke(src, lw)

    def ellipse(self, x, y, rx, ry, src, lw=LW, rot=0.0):
        c = self.c
        c.save()
        c.translate(x, y)
        c.rotate(rot)
        c.scale(rx, ry)
        c.new_path()
        c.arc(0, 0, 1, 0, 2 * math.pi)
        c.restore()
        self.fill_stroke(src, lw)

    def line(self, pts, col, w):
        c = self.c
        c.new_path()
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.set_source_rgba(*col)
        c.set_line_width(w)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        c.stroke()

    def curve(self, pts, col, w):
        """pts : départ, puis triplets (c1, c2, fin)."""
        c = self.c
        c.new_path()
        c.move_to(*pts[0])
        for i in range(1, len(pts), 3):
            c.curve_to(*pts[i], *pts[i + 1], *pts[i + 2])
        c.set_source_rgba(*col)
        c.set_line_width(w)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.stroke()

    def glow(self, x, y, r, col, a=0.55):
        c = self.c
        g = self.rad(x, y, 0, r, [(0, col[:3] + (a,)), (0.5, col[:3] + (a * 0.35,)), (1, col[:3] + (0,))])
        c.set_source(g)
        c.new_path()
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()

    def gem(self, x, y, r, col, lw=5.0):
        """Gemme taillée : losange à facettes avec reflet."""
        pts = [(x, y - r), (x + r * 0.86, y), (x, y + r), (x - r * 0.86, y)]
        self.poly(pts, self.lin(x - r, y - r, x + r, y + r, [(0, light(col, 0.55)), (0.5, col), (1, dark(col, 0.45))]), lw)
        self.poly([(x, y - r), (x + r * 0.86, y), (x, y)], light(col, 0.3)[:3] + (0.65,), 0)
        self.poly([(x - r * 0.86, y), (x, y), (x, y + r)], dark(col, 0.25)[:3] + (0.55,), 0)
        self.line([(x - r * 0.3, y - r * 0.35), (x - r * 0.05, y - r * 0.6)], (1, 1, 1, 0.85), max(2.0, r * 0.18))

    def round_gem(self, x, y, r, col, lw=5.0):
        self.circle(x, y, r, self.rad(x - r * 0.3, y - r * 0.35, r * 0.1, r * 1.2, [(0, light(col, 0.7)), (0.45, col), (1, dark(col, 0.5))]), lw)
        self.c.new_path()
        self.c.arc(x - r * 0.32, y - r * 0.32, r * 0.22, 0, 2 * math.pi)
        self.c.set_source_rgba(1, 1, 1, 0.85)
        self.c.fill()

    def metal(self, th, x0, y0, x1, y1):
        m = MAT[th.get("metal", "fer")]
        return self.lin(x0, y0, x1, y1, [(0, m[0]), (0.45, m[1]), (0.55, mix(m[1], m[2], 0.4)), (1, m[2])])

    def trim(self, th, x0, y0, x1, y1):
        m = MAT[th.get("trim", th.get("metal", "fer")) if th.get("trim") else ("or" if th.get("metal") != "or" else "or")]
        return self.lin(x0, y0, x1, y1, [(0, m[0]), (0.5, m[1]), (1, m[2])])

    def mat(self, key, x0, y0, x1, y1):
        m = MAT[key]
        return self.lin(x0, y0, x1, y1, [(0, m[0]), (0.5, m[1]), (1, m[2])])


def leather_mat(th):
    """Cuir teinté selon le thème (V561 : les pièces de cuir d'une tranche à l'autre se distinguent)."""
    m = MAT[th.get("leather", "cuir")]
    t = th.get("leather_tint")
    if t is None:
        return m
    return tuple(mix(c, t, 0.42) for c in m)


def deco(p, th, cx, cy, r=70):
    """Effets du thème autour de l'objet (lueur, flammes, éclairs, étoiles, gouttes)."""
    c = p.c
    if th.get("stars"):
        for (x, y, s) in [(cx - r * 0.9, cy - r * 0.7, 9), (cx + r * 0.85, cy - r * 0.2, 7), (cx - r * 0.6, cy + r * 0.8, 6), (cx + r * 0.6, cy + r * 0.85, 8)]:
            star(p, x, y, s, light(th["gem"], 0.5))
    if th.get("swirl"):
        p.curve([(cx - r, cy + r * 0.3), (cx - r * 0.6, cy - r * 0.2), (cx - r * 0.2, cy + r * 0.5), (cx + r * 0.1, cy)], th["gem"][:3] + (0.7,), 5)
        p.curve([(cx + r * 0.2, cy + r * 0.9), (cx + r * 0.6, cy + r * 0.5), (cx + r * 0.9, cy + r * 1.0), (cx + r * 1.1, cy + r * 0.6)], th["gem"][:3] + (0.6,), 4)


def star(p, x, y, s, col):
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2
        rr = s if i % 2 == 0 else s * 0.35
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    p.path(pts)
    p.c.set_source_rgba(*col[:3], 0.95)
    p.c.fill()


def background_glow(p, th, x=128, y=128, r=118):
    if th.get("glow"):
        p.glow(x, y, r, th["glow"], 0.42)


def rune_marks(p, th, pts, w=4):
    if th.get("rune"):
        p.line(pts, th["rune"][:3] + (0.95,), w)


# ── Armes ───────────────────────────────────────────────────────────────────
def blade(p, th, tip, base_l, base_r, fuller=True):
    """Lame triangulaire allongée, deux faces (clair / sombre)."""
    m = MAT[th["metal"]]
    p.poly([tip, base_r, base_l], p.metal(th, base_l[0], base_l[1], base_r[0], base_r[1]))
    mid_base = ((base_l[0] + base_r[0]) / 2, (base_l[1] + base_r[1]) / 2)
    p.path([tip, mid_base, base_r])
    p.c.set_source_rgba(*dark(m[2], 0.1)[:3], 0.35)
    p.c.fill()
    if fuller:
        a = 0.18
        fx = (tip[0] * (1 - a) + mid_base[0] * a, tip[1] * (1 - a) + mid_base[1] * a)
        p.line([fx, (mid_base[0] * 0.92 + tip[0] * 0.08, mid_base[1] * 0.92 + tip[1] * 0.08)], light(m[0], 0.4)[:3] + (0.9,), 3.5)


def flame_on(p, x, y, s):
    pts = [(x, y - s), (x + s * 0.45, y - s * 0.2), (x + s * 0.3, y + s * 0.35), (x, y + s * 0.5), (x - s * 0.35, y + s * 0.3), (x - s * 0.45, y - s * 0.15)]
    p.poly(pts, p.lin(x, y - s, x, y + s * 0.5, [(0, hx("fff2a0")), (0.5, hx("ff9a2a")), (1, hx("d8361a"))]), 4)


def bolt(p, x, y, s):
    pts = [(x + s * 0.1, y - s), (x - s * 0.35, y + s * 0.1), (x - s * 0.02, y + s * 0.1), (x - s * 0.15, y + s), (x + s * 0.4, y - s * 0.15), (x + s * 0.05, y - s * 0.15)]
    p.poly(pts, p.lin(x, y - s, x, y + s, [(0, hx("ffffff")), (0.4, hx("fff27a")), (1, hx("f2b62a"))]), 4)


def drip(p, x, y, s, col):
    p.c.new_path()
    p.c.move_to(x, y - s)
    p.c.curve_to(x + s * 0.7, y, x + s * 0.6, y + s, x, y + s)
    p.c.curve_to(x - s * 0.6, y + s, x - s * 0.7, y, x, y - s)
    p.fill_stroke(p.lin(x, y - s, x, y + s, [(0, light(col, 0.4)), (1, dark(col, 0.3))]), 4)


def hilt(p, th, cx, cy, ang, guard_w=70, grip_len=48, pommel=13):
    """Garde + poignée + pommeau, l'arme pointant vers `ang` (radians, direction de la lame)."""
    c = p.c
    c.save()
    c.translate(cx, cy)
    c.rotate(ang + math.pi / 2)
    # poignée
    wood = MAT[th.get("leather", "cuir")]
    p.poly([(-8, 6), (8, 6), (8, 6 + grip_len), (-8, 6 + grip_len)], p.lin(-8, 0, 8, 0, [(0, wood[0]), (0.6, wood[1]), (1, wood[2])]), 5)
    for k in range(3):
        yy = 14 + k * (grip_len - 12) / 3
        p.line([(-8, yy), (8, yy + 6)], dark(wood[2], 0.3)[:3] + (0.8,), 3)
    # garde
    gw = guard_w / 2
    p.poly([(-gw, -6), (gw, -6), (gw - 6, 8), (-gw + 6, 8)], p.trim(th, 0, -6, 0, 8), 5)
    p.circle(-gw + 2, 1, 7, p.trim(th, -gw, -6, -gw, 8), 4)
    p.circle(gw - 2, 1, 7, p.trim(th, gw, -6, gw, 8), 4)
    # pommeau
    p.circle(0, 6 + grip_len + pommel * 0.7, pommel, p.trim(th, 0, grip_len, 0, grip_len + 20), 5)
    p.round_gem(0, 6 + grip_len + pommel * 0.7, pommel * 0.5, th["gem"], 3)
    p.round_gem(0, 1, 6.5, th["gem"], 3)
    c.restore()


def draw_epee(p, th, long=False, short=False):
    background_glow(p, th)
    ang = -math.pi / 4  # vers le haut à droite
    L = 200 if long else (128 if short else 176)
    W = 44 if long else (40 if short else 36)
    gx, gy = (78, 178) if long else ((96, 160) if short else (84, 172))  # garde
    dx, dy = math.cos(ang), math.sin(ang)
    nx, ny = -dy, dx
    tip = (gx + dx * L, gy + dy * L)
    bl = (gx + nx * W / 2 + dx * 6, gy + ny * W / 2 + dy * 6)
    br = (gx - nx * W / 2 + dx * 6, gy - ny * W / 2 + dy * 6)
    sh_l = (gx + dx * (L - 34) + nx * W / 2, gy + dy * (L - 34) + ny * W / 2)
    sh_r = (gx + dx * (L - 34) - nx * W / 2, gy + dy * (L - 34) - ny * W / 2)
    m = MAT[th["metal"]]
    p.poly([bl, sh_l, tip, sh_r, br], p.metal(th, bl[0], bl[1], br[0], br[1]))
    mid0 = (gx + dx * 8, gy + dy * 8)
    p.path([mid0, tip, sh_r, br])
    p.c.set_source_rgba(*m[2][:3], 0.35)
    p.c.fill()
    p.line([(gx + dx * 14, gy + dy * 14), (gx + dx * (L - 40), gy + dy * (L - 40))], light(m[0], 0.5)[:3] + (0.9,), 4)
    if th.get("rune"):
        for k in range(3):
            t = 40 + k * (L - 90) / 3
            px, py = gx + dx * t, gy + dy * t
            p.line([(px + nx * 5, py + ny * 5), (px + dx * 10 - nx * 4, py + dy * 10 - ny * 4)], th["rune"], 3.5)
    if th.get("flame"):
        flame_on(p, tip[0] - 8, tip[1] + 18, 26)
        flame_on(p, gx + dx * L * 0.55 + nx * 18, gy + dy * L * 0.55 + ny * 18, 18)
    if th.get("bolt"):
        bolt(p, tip[0] - 30, tip[1] + 40, 24)
    if th.get("drip"):
        drip(p, gx + dx * L * 0.6 - nx * 22, gy + dy * L * 0.6 - ny * 22 + 14, 10, th["drip"])
    hilt(p, th, gx, gy, ang, guard_w=96 if long else (70 if short else 84), grip_len=50 if long else (30 if short else 40), pommel=15 if long else 13)
    deco(p, th, 128, 128)
    if th.get("glow"):
        star(p, tip[0] - 4, tip[1] + 4, 12, (1, 1, 1, 1))


def draw_dague(p, th):
    draw_epee(p, th, short=True)


def draw_lame(p, th):
    """Lame courbe d'assassin."""
    background_glow(p, th)
    m = MAT[th["metal"]]
    c = p.c
    c.new_path()
    c.move_to(84, 172)
    c.curve_to(110, 120, 160, 70, 214, 40)
    c.curve_to(196, 92, 150, 150, 104, 188)
    c.close_path()
    p.fill_stroke(p.lin(84, 172, 214, 40, [(0, m[1]), (0.5, m[0]), (1, m[1])]))
    c.new_path()
    c.move_to(96, 182)
    c.curve_to(140, 140, 180, 100, 214, 40)
    c.curve_to(196, 92, 150, 150, 104, 188)
    c.close_path()
    c.set_source_rgba(*m[2][:3], 0.45)
    c.fill()
    p.curve([(100, 168), (130, 130), (165, 95), (200, 58)], light(m[0], 0.5)[:3] + (0.85,), 3.5)
    if th.get("drip"):
        drip(p, 168, 120, 10, th["drip"])
    hilt(p, th, 92, 180, -math.pi / 4 - 0.15, guard_w=54, grip_len=38, pommel=10)
    deco(p, th, 128, 128)


def draw_espadon(p, th):
    draw_epee(p, th, long=True)


def handle(p, th, x0, y0, x1, y1, w=14, key="bois"):
    m = MAT[th.get("wood", key)]
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy)
    nx, ny = -dy / L * w / 2, dx / L * w / 2
    p.poly([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)],
           p.lin(x0 + nx, y0 + ny, x0 - nx, y0 - ny, [(0, m[0]), (0.55, m[1]), (1, m[2])]), 6)
    return nx, ny


def draw_hache(p, th, double=False):
    background_glow(p, th)
    handle(p, th, 70, 222, 170, 52, 16)
    m = MAT[th["metal"]]
    c = p.c
    # fer de hache
    c.save()
    c.translate(160, 72)
    c.rotate(math.atan2(52 - 222, 170 - 70) + math.pi / 2)
    def head(side):
        c.new_path()
        c.move_to(0, -22)
        c.curve_to(side * 40, -36, side * 70, -40, side * 78, -56)
        c.curve_to(side * 92, -10, side * 92, 30, side * 78, 58)
        c.curve_to(side * 66, 40, side * 40, 30, 0, 24)
        c.close_path()
        p.fill_stroke(p.lin(0, 0, side * 90, 0, [(0, m[2]), (0.55, m[1]), (0.85, m[0]), (1, light(m[0], 0.4))]))
        p.curve([(side * 74, -48), (side * 86, -14), (side * 86, 20), (side * 74, 48)], (1, 1, 1, 0.8), 4)
    head(1)
    if double:
        head(-1)
    p.poly([(-12, -26), (12, -26), (12, 28), (-12, 28)], p.trim(th, -12, 0, 12, 0), 5)
    p.round_gem(0, 1, 7, th["gem"], 3)
    if th.get("flame"):
        flame_on(p, 70, -60, 22)
    c.restore()
    p.circle(70, 222, 9, p.trim(th, 60, 215, 80, 230), 4)
    deco(p, th, 128, 128)


def draw_hache2(p, th):
    draw_hache(p, th, double=True)


def draw_massue(p, th, giant=False):
    background_glow(p, th)
    handle(p, th, 60, 232, 150, 96, 22)
    m = MAT[th.get("wood", "bois")]
    r = 60 if giant else 54
    cx, cy = 164, 80
    p.ellipse(cx, cy, r, r * 0.82, p.rad(cx - 14, cy - 14, 4, r * 1.2, [(0, m[0]), (0.6, m[1]), (1, m[2])]), 7, rot=-0.7)
    fe = MAT["fer"]
    for a in range(0, 360, 60):
        rad = math.radians(a)
        x, y = cx + math.cos(rad) * r * 0.92, cy + math.sin(rad) * r * 0.78
        sx, sy = cx + math.cos(rad) * (r + 18), cy + math.sin(rad) * (r * 0.78 + 18)
        nx, ny = -math.sin(rad) * 8, math.cos(rad) * 8
        p.poly([(x + nx, y + ny), (sx, sy), (x - nx, y - ny)], p.lin(x, y, sx, sy, [(0, fe[1]), (1, fe[0])]), 4)
    p.poly([(96, 182), (124, 160), (130, 168), (102, 190)], p.mat("fer", 96, 182, 130, 168), 4)
    deco(p, th, 128, 128)


def draw_marteau(p, th):
    background_glow(p, th)
    handle(p, th, 74, 222, 150, 88, 16)
    c = p.c
    c.save()
    c.translate(156, 78)
    c.rotate(math.atan2(88 - 222, 150 - 74) + math.pi / 2)
    m = MAT[th["metal"]]
    p.poly([(-62, -30), (62, -30), (66, 30), (-66, 30)], p.lin(0, -30, 0, 30, [(0, m[0]), (0.5, m[1]), (1, m[2])]))
    p.poly([(-70, -36), (-56, -36), (-56, 36), (-70, 36)], p.trim(th, -70, 0, -56, 0), 5)
    p.poly([(56, -36), (70, -36), (70, 36), (56, 36)], p.trim(th, 56, 0, 70, 0), 5)
    p.poly([(-16, -36), (16, -36), (16, 36), (-16, 36)], p.trim(th, -16, 0, 16, 0), 5)
    p.gem(0, 0, 13, th["gem"], 3.5)
    c.restore()
    if th.get("bolt"):
        bolt(p, 206, 140, 30)
        bolt(p, 92, 66, 22)
    deco(p, th, 128, 128)


def draw_lance(p, th):
    background_glow(p, th)
    handle(p, th, 40, 236, 172, 78, 20)
    m = MAT[th["metal"]]
    tip = (232, 14)
    p.poly([(160, 62), (198, 40), tip, (188, 96)], p.lin(160, 62, 232, 14, [(0, m[2]), (0.5, m[1]), (1, m[0])]))
    p.line([(184, 62), (222, 26)], (1, 1, 1, 0.8), 4.5)
    p.poly([(158, 78), (176, 64), (190, 82), (172, 96)], p.trim(th, 158, 78, 190, 82), 5)
    p.c.new_path()
    p.c.move_to(166, 92)
    p.c.curve_to(150, 120, 172, 132, 150, 160)
    p.c.curve_to(168, 140, 184, 120, 180, 96)
    p.c.close_path()
    p.fill_stroke(p.lin(150, 92, 180, 160, [(0, light(th["cloth"], 0.3)), (1, dark(th["cloth"], 0.2))]), 5)
    deco(p, th, 128, 128)


def draw_baton(p, th, big=False):
    background_glow(p, th, 176, 70, 90)
    m = MAT[th.get("wood", "bois")]
    c = p.c
    # bâton noueux légèrement courbe
    c.new_path()
    c.move_to(64, 236)
    c.curve_to(96, 190, 120, 140, 160, 92)
    c.set_source_rgba(*OUTLINE, 1)
    c.set_line_width(34 if big else 28)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.stroke()
    c.new_path()
    c.move_to(64, 236)
    c.curve_to(96, 190, 120, 140, 160, 92)
    c.set_source(p.lin(60, 160, 120, 180, [(0, m[0]), (0.5, m[1]), (1, m[2])]))
    c.set_line_width(20 if big else 15)
    c.stroke()
    for (x, y) in [(88, 200), (118, 152)]:
        p.ellipse(x, y, 9, 6, p.mat("bois", x - 8, y, x + 8, y), 4, rot=-0.8)
    # tête : griffes + orbe
    t = MAT[th.get("trim", "or") if th.get("trim") else "or"]
    for side in (-1, 1):
        c.new_path()
        c.move_to(158, 96)
        c.curve_to(158 + side * 34, 80 - side * 6, 166 + side * 30, 40, 178 + side * 6, 36)
        c.set_source_rgba(*OUTLINE, 1)
        c.set_line_width(14)
        c.stroke()
        c.new_path()
        c.move_to(158, 96)
        c.curve_to(158 + side * 34, 80 - side * 6, 166 + side * 30, 40, 178 + side * 6, 36)
        c.set_source_rgba(*t[1])
        c.set_line_width(6)
        c.stroke()
    orb_r = 36 if big else 30
    p.glow(178, 66, orb_r * 2.2, th["gem"], 0.6)
    p.round_gem(178, 66, orb_r, th["gem"], 6)
    if th.get("stars"):
        star(p, 178, 66, 10, (1, 1, 1, 1))
    deco(p, th, 140, 110, 80)


def draw_grand_baton(p, th):
    draw_baton(p, th, big=True)


def draw_arc(p, th):
    background_glow(p, th)
    m = MAT[th.get("wood", "bois")]
    c = p.c
    # corde
    p.line([(70, 36), (70, 220)], (0.92, 0.9, 0.84, 1), 3.5)
    # flèche encochée
    p.line([(64, 128), (206, 128)], OUTLINE + (1,), 10)
    p.line([(64, 128), (206, 128)], MAT["bois"][1], 5)
    p.poly([(204, 116), (232, 128), (204, 140)], p.mat("fer", 204, 116, 232, 140), 4)
    p.poly([(56, 128), (80, 116), (88, 116), (70, 128), (88, 140), (80, 140)], th["cloth"], 4)
    # bois de l'arc (deux branches)
    for sgn in (-1, 1):
        c.new_path()
        c.move_to(70, 128 + sgn * 92)
        c.curve_to(150, 128 + sgn * 92, 166, 128 + sgn * 30, 164, 128)
        c.set_source_rgba(*OUTLINE, 1)
        c.set_line_width(22)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.stroke()
        c.new_path()
        c.move_to(70, 128 + sgn * 92)
        c.curve_to(150, 128 + sgn * 92, 166, 128 + sgn * 30, 164, 128)
        c.set_source(p.lin(100, 40, 170, 128, [(0, m[0]), (0.6, m[1]), (1, m[2])]))
        c.set_line_width(11)
        c.stroke()
    p.poly([(152, 110), (176, 110), (176, 146), (152, 146)], p.mat("cuir", 152, 110, 176, 146), 5)
    p.round_gem(164, 128, 7, th["gem"], 3)
    for sgn in (-1, 1):
        p.circle(70, 128 + sgn * 92, 7, p.trim(th, 64, 128, 76, 128), 4)
    if th.get("swirl"):
        deco(p, th, 128, 128)


# ── Défense ─────────────────────────────────────────────────────────────────
def draw_bouclier(p, th, kind="ecu"):
    background_glow(p, th)
    m = MAT[th["metal"]]
    c = p.c
    if kind == "rond":
        cx, cy, r = 128, 132, 92
        wood = MAT["bois"]
        p.circle(cx, cy, r, p.rad(cx - 30, cy - 30, 10, r * 1.3, [(0, wood[0]), (0.7, wood[1]), (1, wood[2])]), 8)
        for k in (-2, -1, 0, 1, 2):
            x = cx + k * 36
            hh = math.sqrt(max(0.0, r * r - (k * 36) ** 2))
            p.line([(x, cy - hh + 8), (x, cy + hh - 8)], dark(wood[2], 0.3)[:3] + (0.6,), 4)
        c.new_path()
        c.arc(cx, cy, r - 6, 0, 2 * math.pi)
        c.set_source_rgba(*MAT["fer"][1])
        c.set_line_width(10)
        c.stroke()
        p.circle(cx, cy, 26, p.rad(cx - 8, cy - 8, 2, 30, [(0, MAT["fer"][0]), (1, MAT["fer"][2])]), 6)
        for a in range(0, 360, 45):
            p.circle(cx + math.cos(math.radians(a)) * (r - 6), cy + math.sin(math.radians(a)) * (r - 6), 4.5, MAT["fer"][0], 2.5)
        return
    if kind == "tour":
        pts = [(52, 30), (204, 30), (212, 150), (128, 236), (44, 150)]
    else:
        pts = [(48, 36), (128, 22), (208, 36), (206, 128), (128, 236), (50, 128)]
    p.poly(pts, p.lin(48, 30, 208, 200, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 8)
    # bordure intérieure (champ coloré)
    inner = [((x - 128) * 0.80 + 128, (y - 128) * 0.80 + 124) for (x, y) in pts]
    cl = th["cloth"]
    p.poly(inner, p.lin(60, 40, 200, 220, [(0, light(cl, 0.25)), (1, dark(cl, 0.25))]), 5)
    t = MAT[th.get("trim", "or") if th.get("trim") or th.get("metal") != "or" else "or"]
    # blason : croix / chevron / soleil selon le thème
    if th is THEMES["lumiere"] or th is THEMES["sacre"]:
        for a in range(0, 360, 30):
            r0, r1 = 26, 50
            x0, y0 = 128 + math.cos(math.radians(a)) * r0, 122 + math.sin(math.radians(a)) * r0
            x1, y1 = 128 + math.cos(math.radians(a)) * r1, 122 + math.sin(math.radians(a)) * r1
            p.line([(x0, y0), (x1, y1)], t[0][:3] + (0.95,), 6)
        p.circle(128, 122, 24, p.rad(120, 114, 2, 30, [(0, t[0]), (1, t[1])]), 5)
    elif th.get("rune"):
        p.line([(128, 70), (128, 180)], th["rune"], 8)
        p.line([(100, 96), (128, 120), (156, 96)], th["rune"], 7)
        p.line([(100, 150), (128, 128), (156, 150)], th["rune"], 7)
    else:
        p.poly([(118, 56), (138, 56), (138, 106), (180, 106), (180, 128), (138, 128), (138, 190), (118, 190), (118, 128), (76, 128), (76, 106), (118, 106)],
               p.lin(76, 56, 180, 190, [(0, t[0]), (0.5, t[1]), (1, t[2])]), 5)
    p.gem(128, 117, 13, th["gem"], 4)
    # rivets
    for (x, y) in pts:
        rx, ry = (x - 128) * 0.9 + 128, (y - 128) * 0.9 + 126
        p.circle(rx, ry, 5, MAT["fer"][0], 2.5)
    p.curve([(60, 46), (90, 34), (110, 30), (128, 30)], (1, 1, 1, 0.75), 4)


def draw_bouclier_rond(p, th):
    draw_bouclier(p, th, "rond")


def draw_bouclier_tour(p, th):
    draw_bouclier(p, th, "tour")


def draw_casque(p, th, crown=False):
    background_glow(p, th)
    m = MAT[th["metal"]]
    c = p.c
    # dôme
    c.new_path()
    c.move_to(46, 168)
    c.curve_to(40, 70, 90, 40, 128, 40)
    c.curve_to(166, 40, 216, 70, 210, 168)
    c.line_to(186, 200)
    c.line_to(152, 200)
    c.line_to(150, 150)
    c.line_to(106, 150)
    c.line_to(104, 200)
    c.line_to(70, 200)
    c.close_path()
    p.fill_stroke(p.lin(46, 40, 210, 200, [(0, m[0]), (0.45, m[1]), (1, m[2])]), 8)
    # fente du visage
    p.poly([(70, 118), (186, 118), (178, 134), (78, 134)], (0.06, 0.05, 0.06, 1), 5)
    p.line([(128, 134), (128, 196)], dark(m[2], 0.2)[:3] + (1,), 7)
    # arête et reflets
    p.curve([(128, 44), (128, 70), (128, 92), (128, 114)], light(m[0], 0.5)[:3] + (0.9,), 5)
    p.curve([(70, 150), (60, 110), (70, 76), (96, 56)], (1, 1, 1, 0.65), 5)
    # bandeau
    t = MAT[th.get("trim", "or")] if (th.get("trim") or crown) else MAT[th["metal"]]
    p.poly([(52, 100), (204, 100), (206, 114), (50, 114)], p.lin(0, 100, 0, 114, [(0, t[0]), (1, t[2])]), 5)
    if crown:
        tc = MAT["or"]
        pts = [(66, 52), (84, 18), (102, 46), (128, 8), (154, 46), (172, 18), (190, 52)]
        p.poly(pts + [(186, 70), (70, 70)], p.lin(0, 8, 0, 70, [(0, tc[0]), (0.6, tc[1]), (1, tc[2])]), 6)
        for (x, y) in [(84, 26), (128, 18), (172, 26)]:
            p.round_gem(x, y + 6, 7, th["gem"], 3)
        p.gem(128, 58, 9, th["gem"], 3)
    else:
        # crête / plumet
        cl = th["cloth"]
        c.new_path()
        c.move_to(118, 44)
        c.curve_to(110, 10, 150, 0, 170, 14)
        c.curve_to(150, 18, 142, 30, 138, 44)
        c.close_path()
        p.fill_stroke(p.lin(110, 0, 170, 44, [(0, light(cl, 0.35)), (1, dark(cl, 0.2))]), 5)
        p.gem(128, 107, 9, th["gem"], 3)
    if th.get("rune"):
        p.line([(80, 80), (92, 66), (104, 80)], th["rune"], 4)
        p.line([(152, 80), (164, 66), (176, 80)], th["rune"], 4)
    deco(p, th, 128, 128)


def draw_casque_roi(p, th):
    draw_casque(p, th, crown=True)


def draw_capuche(p, th):
    background_glow(p, th)
    m = leather_mat(th)
    c = p.c
    c.new_path()
    c.move_to(40, 214)
    c.curve_to(36, 120, 70, 30, 132, 26)
    c.curve_to(196, 30, 224, 120, 218, 214)
    c.curve_to(190, 200, 170, 200, 160, 214)
    c.curve_to(150, 196, 106, 196, 96, 214)
    c.curve_to(84, 200, 62, 200, 40, 214)
    c.close_path()
    p.fill_stroke(p.lin(40, 26, 218, 214, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 8)
    c.new_path()
    c.move_to(78, 196)
    c.curve_to(74, 120, 96, 82, 128, 80)
    c.curve_to(160, 82, 182, 120, 178, 196)
    c.close_path()
    p.fill_stroke(p.rad(128, 140, 10, 90, [(0, (0.12, 0.08, 0.08, 1)), (1, (0.03, 0.02, 0.03, 1))]), 6)
    for (x, y) in [(110, 150), (146, 150)]:
        p.glow(x, y, 16, th["gem"], 0.8)
        p.ellipse(x, y, 7, 4, light(th["gem"], 0.3), 0)
    p.curve([(60, 150), (58, 100), (80, 56), (120, 40)], (1, 1, 1, 0.45), 5)
    for k in range(4):
        y = 60 + k * 34
        p.line([(52 + k * 2, y + 30), (60 + k * 3, y + 34)], dark(m[2], 0.2)[:3] + (0.9,), 3)


def draw_chapeau(p, th, kind="capitaine"):
    background_glow(p, th)
    c = p.c
    cl = th["cloth"]
    if kind == "mage":
        # chapeau pointu
        c.new_path()
        c.move_to(70, 170)
        c.curve_to(98, 120, 110, 70, 150, 22)
        c.curve_to(170, 40, 168, 60, 196, 70)
        c.curve_to(170, 76, 170, 120, 186, 170)
        c.close_path()
        p.fill_stroke(p.lin(70, 22, 196, 170, [(0, light(cl, 0.3)), (0.6, cl), (1, dark(cl, 0.35))]), 8)
        p.ellipse(128, 180, 104, 26, p.lin(24, 160, 232, 200, [(0, light(cl, 0.2)), (1, dark(cl, 0.4))]), 8)
        t = MAT["or"]
        p.poly([(76, 158), (182, 158), (186, 174), (72, 174)], p.lin(0, 158, 0, 174, [(0, t[0]), (1, t[2])]), 5)
        p.gem(128, 166, 10, th["gem"], 3)
        for (x, y, s) in [(122, 96, 9), (146, 60, 7), (104, 132, 6)]:
            star(p, x, y, s, light(th["gem"], 0.5))
        return
    if kind == "paille":
        m = MAT["paille"]
        p.ellipse(128, 160, 116, 36, p.lin(12, 130, 244, 196, [(0, m[0]), (1, m[2])]), 7)
        c.new_path()
        c.move_to(66, 160)
        c.curve_to(64, 80, 192, 80, 190, 160)
        c.close_path()
        p.fill_stroke(p.lin(66, 80, 190, 160, [(0, m[0]), (0.6, m[1]), (1, m[2])]), 7)
        p.poly([(68, 136), (188, 136), (190, 154), (66, 154)], hx("b0273a"), 5)
        for k in range(7):
            x = 40 + k * 30
            p.line([(x, 150), (x + 14, 176)], dark(m[2], 0.1)[:3] + (0.6,), 2.5)
        return
    # chapeau à bord (capitaine / milicien)
    m = MAT["cuir"] if kind != "capitaine" else (dark(cl, 0.3), cl, dark(cl, 0.6))
    p.ellipse(128, 158, 112, 34, p.lin(16, 130, 240, 190, [(0, m[0]), (1, m[2])]), 7)
    c.new_path()
    c.move_to(62, 156)
    c.curve_to(56, 70, 200, 70, 194, 156)
    c.close_path()
    p.fill_stroke(p.lin(62, 70, 194, 156, [(0, m[0]), (0.6, m[1]), (1, m[2])]), 7)
    t = MAT["or"]
    p.poly([(64, 132), (192, 132), (194, 148), (62, 148)], p.lin(0, 132, 0, 148, [(0, t[0]), (1, t[2])]), 5)
    c.new_path()
    c.move_to(176, 132)
    c.curve_to(210, 90, 220, 50, 200, 30)
    c.curve_to(196, 70, 184, 100, 166, 132)
    c.close_path()
    p.fill_stroke(p.lin(166, 30, 220, 132, [(0, (1, 1, 1, 1)), (1, light(th["gem"], 0.2))]), 5)
    p.gem(128, 140, 9, th["gem"], 3)


def draw_chapeau_mage(p, th):
    draw_chapeau(p, th, "mage")


def draw_chapeau_paille(p, th):
    draw_chapeau(p, th, "paille")


def torso(p, src, lw=8):
    c = p.c
    c.new_path()
    c.move_to(66, 40)
    c.line_to(100, 30)
    c.curve_to(110, 52, 146, 52, 156, 30)
    c.line_to(190, 40)
    c.line_to(230, 76)
    c.line_to(206, 120)
    c.line_to(186, 106)
    c.line_to(184, 220)
    c.line_to(72, 220)
    c.line_to(70, 106)
    c.line_to(50, 120)
    c.line_to(26, 76)
    c.close_path()
    p.fill_stroke(src, lw)


def draw_armure(p, th):
    background_glow(p, th)
    m = MAT[th["metal"]]
    torso(p, p.lin(30, 30, 226, 220, [(0, m[0]), (0.45, m[1]), (1, m[2])]))
    c = p.c
    # plastron bombé
    c.new_path()
    c.move_to(84, 70)
    c.curve_to(100, 60, 156, 60, 172, 70)
    c.curve_to(180, 120, 160, 160, 128, 168)
    c.curve_to(96, 160, 76, 120, 84, 70)
    c.close_path()
    p.fill_stroke(p.rad(110, 90, 6, 110, [(0, light(m[0], 0.4)), (0.5, m[1]), (1, m[2])]), 5)
    p.line([(128, 66), (128, 164)], dark(m[2], 0.2)[:3] + (0.8,), 4)
    # épaulières
    for (x, s) in [(52, 1), (204, -1)]:
        c.new_path()
        c.move_to(x - s * 26, 92)
        c.curve_to(x - s * 30, 50, x + s * 20, 30, x + s * 44, 42)
        c.line_to(x + s * 30, 76)
        c.close_path()
        p.fill_stroke(p.trim(th, x - 30, 40, x + 44, 92) if th.get("trim") else p.lin(x, 30, x, 92, [(0, m[0]), (1, m[2])]), 6)
    # ceinture
    t = MAT[th.get("trim", "cuir")] if th.get("trim") else MAT["cuir"]
    p.poly([(72, 176), (184, 176), (184, 196), (72, 196)], p.lin(0, 176, 0, 196, [(0, t[0]), (1, t[2])]), 5)
    p.poly([(116, 172), (140, 172), (140, 200), (116, 200)], p.mat("or", 116, 172, 140, 200), 4)
    p.gem(128, 116, 13, th["gem"], 4)
    if th.get("rune"):
        p.line([(104, 92), (112, 140)], th["rune"], 4)
        p.line([(152, 92), (144, 140)], th["rune"], 4)
    if th.get("glow"):
        star(p, 108, 84, 9, (1, 1, 1, 1))
    deco(p, th, 128, 128)


def draw_armure_cuir(p, th):
    background_glow(p, th)
    m = leather_mat(th)
    torso(p, p.lin(30, 30, 226, 220, [(0, m[0]), (0.5, m[1]), (1, m[2])]))
    c = p.c
    # coutures et lanières
    for y in (88, 132, 176):
        c.new_path()
        c.move_to(74, y)
        c.line_to(182, y)
        c.set_source_rgba(*dark(m[2], 0.2)[:3], 0.9)
        c.set_line_width(4)
        c.set_dash([8, 6])
        c.stroke()
        c.set_dash([])
    p.poly([(96, 30), (112, 30), (172, 214), (156, 220)], p.mat("cuir", 96, 30, 172, 220), 5)
    for k in range(4):
        x, y = 112 + k * 16, 70 + k * 46
        p.poly([(x - 9, y - 6), (x + 9, y - 6), (x + 9, y + 6), (x - 9, y + 6)], p.mat("fer", x - 9, y, x + 9, y), 3)
    cl = th["cloth"]
    p.poly([(72, 196), (184, 196), (184, 212), (72, 212)], cl, 5)
    p.round_gem(128, 204, 8, th["gem"], 3)
    deco(p, th, 128, 128)


def draw_robe(p, th):
    background_glow(p, th)
    cl = th["cloth"]
    c = p.c
    c.new_path()
    c.move_to(80, 34)
    c.curve_to(100, 60, 156, 60, 176, 34)
    c.line_to(212, 54)
    c.line_to(236, 130)
    c.line_to(206, 140)
    c.line_to(194, 100)
    c.curve_to(200, 160, 214, 200, 222, 230)
    c.line_to(34, 230)
    c.curve_to(42, 200, 56, 160, 62, 100)
    c.line_to(50, 140)
    c.line_to(20, 130)
    c.line_to(44, 54)
    c.close_path()
    p.fill_stroke(p.lin(20, 34, 236, 230, [(0, light(cl, 0.3)), (0.5, cl), (1, dark(cl, 0.4))]), 8)
    t = MAT["or"]
    p.line([(128, 60), (128, 226)], t[1], 9)
    p.line([(128, 60), (128, 226)], OUTLINE + (0.6,), 2)
    p.curve([(84, 40), (100, 70), (156, 70), (172, 40)], t[1], 7)
    p.poly([(70, 150), (186, 150), (188, 166), (68, 166)], p.lin(0, 150, 0, 166, [(0, t[0]), (1, t[2])]), 5)
    p.gem(128, 158, 12, th["gem"], 3.5)
    for (x, y, s) in [(92, 196, 8), (166, 196, 8), (96, 110, 6), (160, 110, 6)]:
        star(p, x, y, s, light(th["gem"], 0.55))


def draw_bottes(p, th):
    background_glow(p, th)
    m = leather_mat(th) if th.get("metal") in ("fer", "acier", "rouille") or th.get("leather") else MAT[th["metal"]]
    if th.get("plate"):
        m = MAT[th["metal"]] if th["metal"] != "rouille" else MAT["fer"]
    if th.get("fabric"):
        cl = th["cloth"]
        m = (light(cl, 0.35), cl, dark(cl, 0.45))
    c = p.c
    for (ox, shade) in [(30, 0.25), (0, 0.0)]:
        c.save()
        c.translate(ox, -ox * 0.4)
        c.new_path()
        c.move_to(70, 36)
        c.line_to(138, 36)
        c.line_to(140, 150)
        c.curve_to(176, 156, 214, 170, 218, 206)
        c.line_to(218, 222)
        c.line_to(64, 222)
        c.line_to(66, 150)
        c.close_path()
        p.fill_stroke(p.lin(64, 36, 218, 222, [(0, dark(m[0], shade)), (0.5, dark(m[1], shade)), (1, dark(m[2], shade))]), 8)
        t = MAT[th.get("trim", "fer")] if th.get("trim") else MAT["fer"]
        p.poly([(66, 36), (142, 36), (142, 62), (66, 62)], p.lin(0, 36, 0, 62, [(0, dark(t[0], shade)), (1, dark(t[2], shade))]), 6)
        p.poly([(64, 208), (218, 208), (218, 224), (64, 224)], dark(MAT["noir"][1], shade), 5)
        if ox == 0:
            for y in (90, 116):
                p.line([(80, y), (130, y)], dark(m[2], 0.3)[:3] + (0.8,), 4)
            p.round_gem(104, 49, 7, th["gem"], 3)
            if th.get("swirl"):
                p.poly([(60, 80), (30, 64), (40, 92)], light(th["gem"], 0.4), 4)
                p.poly([(60, 110), (26, 100), (40, 124)], light(th["gem"], 0.4), 4)
        c.restore()
    deco(p, th, 128, 128)


def draw_cape(p, th):
    background_glow(p, th)
    cl = th["cloth"]
    c = p.c
    c.new_path()
    c.move_to(84, 40)
    c.curve_to(110, 30, 146, 30, 172, 40)
    c.curve_to(196, 110, 214, 170, 226, 226)
    c.curve_to(196, 214, 170, 232, 150, 216)
    c.curve_to(130, 232, 110, 214, 96, 230)
    c.curve_to(76, 214, 54, 232, 30, 224)
    c.curve_to(44, 170, 62, 110, 84, 40)
    c.close_path()
    p.fill_stroke(p.lin(30, 40, 226, 230, [(0, light(cl, 0.35)), (0.55, cl), (1, dark(cl, 0.45))]), 8)
    for x0, x1 in [(110, 96), (146, 160), (128, 128)]:
        p.line([(x0, 70), (x1, 214)], dark(cl, 0.35)[:3] + (0.6,), 5)
    p.curve([(92, 60), (80, 110), (70, 160), (60, 206)], light(cl, 0.5)[:3] + (0.6,), 5)
    t = MAT["or"]
    p.poly([(80, 34), (176, 34), (172, 54), (84, 54)], p.lin(0, 34, 0, 54, [(0, t[0]), (1, t[2])]), 5)
    p.circle(128, 44, 15, p.rad(122, 38, 2, 18, [(0, t[0]), (1, t[2])]), 5)
    p.round_gem(128, 44, 8, th["gem"], 3)
    deco(p, th, 128, 128)


def draw_gants(p, th, metal=False):
    background_glow(p, th)
    m = MAT[th["metal"]] if metal else leather_mat(th)
    if th.get("fabric") and not metal:
        cl = th["cloth"]
        m = (light(cl, 0.35), cl, dark(cl, 0.45))
    c = p.c
    c.new_path()
    c.move_to(76, 224)
    c.line_to(70, 150)
    c.curve_to(50, 130, 34, 100, 46, 90)
    c.curve_to(58, 82, 74, 104, 84, 118)
    c.line_to(80, 50)
    c.curve_to(80, 34, 102, 34, 102, 50)
    c.line_to(106, 108)
    c.line_to(110, 36)
    c.curve_to(112, 20, 134, 20, 134, 36)
    c.line_to(134, 108)
    c.line_to(142, 44)
    c.curve_to(144, 28, 166, 30, 164, 46)
    c.line_to(160, 116)
    c.line_to(176, 66)
    c.curve_to(180, 52, 200, 58, 196, 72)
    c.line_to(180, 150)
    c.line_to(180, 224)
    c.close_path()
    p.fill_stroke(p.lin(40, 30, 200, 224, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 8)
    if metal:
        for y in (64, 88):
            for x in (91, 122, 153):
                p.line([(x - 9, y), (x + 9, y)], dark(m[2], 0.2)[:3] + (0.8,), 3)
        p.poly([(80, 120), (178, 120), (180, 150), (78, 150)], p.lin(0, 120, 0, 150, [(0, light(m[0], 0.3)), (1, m[2])]), 5)
    t = MAT[th.get("trim", "fer")] if th.get("trim") else MAT["fer" if not metal else "or"]
    p.poly([(72, 180), (184, 180), (184, 206), (72, 206)], p.lin(0, 180, 0, 206, [(0, t[0]), (1, t[2])]), 5)
    p.round_gem(128, 193, 8, th["gem"], 3)
    deco(p, th, 128, 128)


def draw_gantelet(p, th):
    draw_gants(p, th, metal=True)


def chain(p, pts, col, w=6):
    p.line(pts, OUTLINE + (1,), w + 5)
    p.line(pts, col, w)
    c = p.c
    c.set_dash([3, 6])
    p.line(pts, light(col, 0.5)[:3] + (0.9,), 2.5)
    c.set_dash([])


def draw_collier(p, th, amulet=False):
    background_glow(p, th, 128, 160, 90)
    t = MAT[th["metal"]] if th["metal"] in ("or", "blanc", "fer", "acier") else MAT["or"]
    c = p.c
    c.new_path()
    pts = []
    for k in range(0, 41):
        a = math.pi * k / 40
        pts.append((128 - math.cos(a) * 92, 46 + math.sin(a) * 104))
    chain(p, pts, t[1], 10)
    if amulet:
        p.circle(128, 172, 52, p.rad(116, 160, 4, 60, [(0, t[0]), (0.6, t[1]), (1, t[2])]), 8)
        p.circle(128, 172, 36, p.rad(118, 162, 3, 42, [(0, light(th["gem"], 0.5)), (0.6, th["gem"]), (1, dark(th["gem"], 0.5))]), 6)
        star(p, 128, 172, 16, (1, 1, 1, 0.9))
    else:
        p.poly([(108, 140), (148, 140), (128, 160)], p.lin(108, 140, 148, 160, [(0, t[0]), (1, t[2])]), 6)
        p.glow(128, 190, 64, th["gem"], 0.45)
        p.gem(128, 192, 38, th["gem"], 7)
        for (x, y) in [(76, 124), (180, 124)]:
            p.round_gem(x, y, 11, th["gem"], 4)
    deco(p, th, 128, 128)


def draw_amulette(p, th):
    draw_collier(p, th, amulet=True)


def draw_bague(p, th):
    background_glow(p, th, 128, 90, 90)
    p.c.translate(128, 128)
    p.c.scale(1.12, 1.12)
    p.c.translate(-128, -134)
    t = MAT[th["metal"]] if th["metal"] in ("or", "blanc", "fer", "acier", "noir") else MAT["or"]
    c = p.c
    c.new_path()
    c.arc(128, 156, 66, 0, 2 * math.pi)
    c.arc_negative(128, 156, 46, 2 * math.pi, 0)
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    p.fill_stroke(p.lin(62, 100, 194, 222, [(0, t[0]), (0.4, t[1]), (0.7, t[2]), (1, t[1])]), 7)
    c.set_fill_rule(cairo.FILL_RULE_WINDING)
    p.curve([(80, 140), (86, 116), (104, 100), (124, 96)], (1, 1, 1, 0.8), 5)
    # chaton
    p.poly([(96, 98), (160, 98), (150, 120), (106, 120)], p.lin(0, 98, 0, 120, [(0, t[0]), (1, t[2])]), 5)
    p.glow(128, 74, 60, th["gem"], 0.55)
    p.gem(128, 72, 34, th["gem"], 6)
    if th.get("drip"):
        drip(p, 196, 120, 11, th["drip"])
    deco(p, th, 128, 128)


def draw_boucle(p, th):
    background_glow(p, th)
    p.c.translate(128, 128)
    p.c.scale(1.22, 1.08)
    p.c.translate(-128, -122)
    t = MAT[th["metal"]] if th["metal"] in ("or", "blanc", "fer", "acier") else MAT["or"]
    if th is THEMES["bois"]:
        t = MAT["bois"]
    c = p.c
    c.new_path()
    c.arc(128, 66, 30, 0, 2 * math.pi)
    c.set_source_rgba(*OUTLINE, 1)
    c.set_line_width(18)
    c.stroke()
    c.new_path()
    c.arc(128, 66, 30, 0, 2 * math.pi)
    c.set_source_rgba(*t[1])
    c.set_line_width(8)
    c.stroke()
    p.poly([(118, 94), (138, 94), (134, 118), (122, 118)], p.lin(118, 94, 138, 118, [(0, t[0]), (1, t[2])]), 5)
    if th.get("prism"):
        cols = [hx("ff6a6a"), hx("ffd36a"), hx("6aff8a"), hx("6ad0ff"), hx("b06aff")]
        for i, col in enumerate(cols):
            x0 = 98 + i * 12
            p.poly([(128, 120), (x0, 200), (x0 + 12, 200)], col, 3)
        p.poly([(128, 120), (98, 200), (158, 200)], (1, 1, 1, 0.0), 6)
        p.gem(128, 214, 14, hx("ffffff"), 4)
    else:
        p.glow(128, 172, 60, th["gem"], 0.5)
        p.poly([(128, 118), (158, 172), (128, 232), (98, 172)], p.lin(98, 118, 158, 232, [(0, light(th["gem"], 0.6)), (0.5, th["gem"]), (1, dark(th["gem"], 0.45))]), 6)
        p.poly([(128, 118), (158, 172), (128, 172)], light(th["gem"], 0.35)[:3] + (0.6,), 0)
        p.line([(116, 150), (124, 138)], (1, 1, 1, 0.9), 4)
    deco(p, th, 128, 128)


def draw_oculaire(p, th):
    background_glow(p, th)
    m = MAT["fer"]
    c = p.c
    p.poly([(40, 116), (166, 98), (172, 158), (46, 140)], p.lin(0, 98, 0, 158, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 7)
    p.poly([(28, 108), (52, 104), (56, 152), (32, 148)], p.mat("or", 28, 104, 56, 152), 5)
    p.circle(186, 128, 44, p.rad(176, 116, 4, 50, [(0, MAT["or"][0]), (1, MAT["or"][2])]), 7)
    p.circle(186, 128, 30, p.rad(178, 118, 2, 36, [(0, (0.8, 0.95, 1, 1)), (0.6, (0.3, 0.6, 0.9, 1)), (1, (0.05, 0.15, 0.3, 1))]), 5)
    p.line([(186, 104), (186, 152)], (1, 0.3, 0.3, 0.9), 2.5)
    p.line([(162, 128), (210, 128)], (1, 0.3, 0.3, 0.9), 2.5)
    p.line([(172, 112), (182, 104)], (1, 1, 1, 0.9), 4)
    for x in (80, 110, 140):
        p.line([(x, 106), (x + 2, 148)], dark(m[2], 0.2)[:3] + (0.7,), 3)


def draw_sablier(p, th):
    background_glow(p, th)
    t = MAT["or"]
    w = MAT["bois"]
    p.poly([(60, 30), (196, 30), (196, 52), (60, 52)], p.lin(0, 30, 0, 52, [(0, w[0]), (1, w[2])]), 6)
    p.poly([(60, 204), (196, 204), (196, 226), (60, 226)], p.lin(0, 204, 0, 226, [(0, w[0]), (1, w[2])]), 6)
    c = p.c
    c.new_path()
    c.move_to(78, 52)
    c.curve_to(78, 110, 120, 112, 120, 128)
    c.curve_to(120, 144, 78, 146, 78, 204)
    c.line_to(178, 204)
    c.curve_to(178, 146, 136, 144, 136, 128)
    c.curve_to(136, 112, 178, 110, 178, 52)
    c.close_path()
    p.fill_stroke((0.75, 0.9, 1.0, 0.35), 6)
    sand = hx("f2c46a")
    c.new_path()
    c.move_to(96, 90)
    c.curve_to(110, 110, 124, 118, 128, 124)
    c.curve_to(132, 118, 146, 110, 160, 90)
    c.close_path()
    c.set_source_rgba(*sand)
    c.fill()
    c.new_path()
    c.move_to(84, 200)
    c.curve_to(100, 170, 120, 160, 128, 158)
    c.curve_to(136, 160, 156, 170, 172, 200)
    c.close_path()
    c.set_source_rgba(*sand)
    c.fill()
    p.line([(128, 124), (128, 160)], sand, 3)
    for x in (66, 190):
        p.line([(x, 52), (x, 204)], t[1], 8)
        p.line([(x, 52), (x, 204)], OUTLINE + (0.6,), 2)
    p.curve([(90, 60), (88, 80), (92, 96), (104, 108)], (1, 1, 1, 0.8), 4)


def draw_solerets(p, th):
    draw_bottes(p, dict(th, plate=True))


SHAPES = {
    "solerets": draw_solerets,
    "epee": draw_epee, "dague": draw_dague, "lame": draw_lame, "espadon": draw_espadon,
    "hache": draw_hache, "hache2": draw_hache2, "massue": draw_massue, "marteau": draw_marteau,
    "lance": draw_lance, "baton": draw_baton, "grand_baton": draw_grand_baton, "arc": draw_arc,
    "bouclier": draw_bouclier, "bouclier_rond": draw_bouclier_rond, "bouclier_tour": draw_bouclier_tour,
    "casque": draw_casque, "casque_roi": draw_casque_roi, "capuche": draw_capuche,
    "chapeau": draw_chapeau, "chapeau_mage": draw_chapeau_mage, "chapeau_paille": draw_chapeau_paille,
    "armure": draw_armure, "armure_cuir": draw_armure_cuir, "robe": draw_robe,
    "bottes": draw_bottes, "cape": draw_cape, "gants": draw_gants, "gantelet": draw_gantelet,
    "collier": draw_collier, "amulette": draw_amulette, "bague": draw_bague, "boucle": draw_boucle,
    "oculaire": draw_oculaire, "sablier": draw_sablier,
}


def to_image(surf, size):
    """Surface cairo (BGRA prémultiplié) -> image PIL RGBA."""
    surf.flush()
    a = np.frombuffer(bytes(surf.get_data()), dtype=np.uint8).reshape(size, size, 4).astype(np.float32)
    alpha = a[:, :, 3:4]
    rgb = np.where(alpha > 0, a[:, :, :3] * 255.0 / np.maximum(alpha, 1.0), 0.0)
    out = np.concatenate([rgb[:, :, 2:3], rgb[:, :, 1:2], rgb[:, :, 0:1], alpha], axis=2)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def render(fn, th, px):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    # marge : l'objet est dessiné dans un carré un peu réduit
    ctx.translate(S * 0.04, S * 0.04)
    ctx.scale(0.92, 0.92)
    p = P(ctx)
    fn(p, th)
    if th.get("prism"):
        star(p, 214, 40, 12, (1, 1, 1, 1))
        star(p, 40, 200, 9, light(th["gem"], 0.5))
    surf.flush()
    return to_image(surf, S).resize((px, px), Image.LANCZOS)


# ── Cadres de rareté ────────────────────────────────────────────────────────
RARITY = {
    "commun": (hx("b9c1cc"), hx("2a3140"), hx("161b26")),
    "rare": (hx("4fa8ff"), hx("163a66"), hx("0d1c33")),
    "epique": (hx("c084ff"), hx("3d1f6e"), hx("1c0f35")),
    "legendaire": (hx("ffb347"), hx("6a3a10"), hx("2e1806")),
}


def render_frame(key, px=192):
    edge, mid, deep = RARITY[key]
    W = 256
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, W)
    c = cairo.Context(surf)
    p = P(c)

    def rr(x, y, w, h, r):
        c.new_path()
        c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
        c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
        c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
        c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
        c.close_path()

    rr(8, 8, 240, 240, 40)
    c.set_source(p.rad(128, 108, 10, 190, [(0, light(mid, 0.18)), (0.65, mid), (1, deep)]))
    c.fill_preserve()
    c.set_source_rgba(*OUTLINE, 1)
    c.set_line_width(8)
    c.stroke()
    rr(16, 16, 224, 224, 34)
    c.set_source(p.lin(0, 16, 0, 240, [(0, light(edge, 0.45)), (0.5, edge), (1, dark(edge, 0.35))]))
    c.set_line_width(9)
    c.stroke()
    # reflet supérieur
    rr(26, 26, 204, 90, 28)
    c.set_source(p.lin(0, 26, 0, 116, [(0, (1, 1, 1, 0.13)), (1, (1, 1, 1, 0.0))]))
    c.fill()
    # coins ornés
    for (x, y) in [(30, 30), (226, 30), (30, 226), (226, 226)]:
        p.c.new_path()
        p.c.arc(x, y, 6 if key != "legendaire" else 8, 0, 2 * math.pi)
        p.c.set_source_rgba(*light(edge, 0.3))
        p.c.fill()
    if key == "legendaire":
        for (x, y) in [(128, 14), (128, 242)]:
            p.gem(x, y, 10, hx("ff7a2a"), 3)
    if key == "epique":
        for (x, y) in [(128, 14)]:
            p.gem(x, y, 8, hx("d9a6ff"), 3)
    return to_image(surf, W).resize((px, px), Image.LANCZOS)


# ── Éclats, Pierres, ressources ─────────────────────────────────────────────
STAT_COL = {"force": hx("f2735a"), "defense": hx("8cb3f2"), "vita": hx("80e680"), "agility": hx("f2d966"),
            "intelligence": hx("b38cff"), "wisdom": hx("73d9e6"), "pa": hx("ffa640"), "pm": hx("73ccff"), "po": hx("d9bf8c")}
NATION_COL = {"Forêt": hx("73d966"), "Montagne": hx("a6d9ff"), "Désert": hx("f2b34d"), "Cristaux": hx("b899ff"),
              "Marées": hx("66d9e6"), "Vents": hx("bfebff"), "Brasier": hx("ff8033"), "Brumes": hx("b3f2d9"),
              "Ombres": hx("9e73e6"), "Rouages": hx("f29e38")}


def stat_glyph(p, stat, x, y, s, col):
    """Petit symbole gravé au cœur de l'éclat."""
    w = max(3.0, s * 0.16)
    if stat == "force":      # poing / épée
        p.line([(x - s * 0.5, y + s * 0.5), (x + s * 0.5, y - s * 0.5)], col, w)
        p.line([(x - s * 0.15, y - s * 0.05), (x + s * 0.05, y + s * 0.15)], col, w)
    elif stat == "defense":  # écu
        p.path([(x - s * 0.45, y - s * 0.45), (x + s * 0.45, y - s * 0.45), (x + s * 0.4, y + s * 0.1), (x, y + s * 0.55), (x - s * 0.4, y + s * 0.1)])
        p.c.set_source_rgba(*col)
        p.c.set_line_width(w)
        p.c.stroke()
    elif stat == "vita":     # cœur
        c = p.c
        c.new_path()
        c.move_to(x, y + s * 0.5)
        c.curve_to(x - s * 0.9, y - s * 0.1, x - s * 0.3, y - s * 0.75, x, y - s * 0.2)
        c.curve_to(x + s * 0.3, y - s * 0.75, x + s * 0.9, y - s * 0.1, x, y + s * 0.5)
        c.set_source_rgba(*col)
        c.fill()
    elif stat == "agility":  # plume / flèche
        p.line([(x - s * 0.5, y + s * 0.5), (x + s * 0.5, y - s * 0.5)], col, w)
        p.line([(x + s * 0.5, y - s * 0.5), (x + s * 0.1, y - s * 0.45)], col, w)
        p.line([(x + s * 0.5, y - s * 0.5), (x + s * 0.45, y - s * 0.1)], col, w)
    elif stat == "intelligence":  # étoile
        star(p, x, y, s * 0.6, col)
    elif stat == "wisdom":   # œil
        p.c.save()
        p.c.translate(x, y)
        p.c.scale(1, 0.55)
        p.c.new_path()
        p.c.arc(0, 0, s * 0.55, 0, 2 * math.pi)
        p.c.restore()
        p.c.set_source_rgba(*col)
        p.c.set_line_width(w)
        p.c.stroke()
        p.c.new_path()
        p.c.arc(x, y, s * 0.16, 0, 2 * math.pi)
        p.c.fill()
    elif stat == "pa":       # éclair
        p.path([(x + s * 0.1, y - s * 0.6), (x - s * 0.3, y + s * 0.05), (x, y + s * 0.05), (x - s * 0.1, y + s * 0.6), (x + s * 0.35, y - s * 0.1), (x + s * 0.05, y - s * 0.1)])
        p.c.set_source_rgba(*col)
        p.c.fill()
    elif stat == "pm":       # botte ailée / chevrons
        p.line([(x - s * 0.45, y - s * 0.35), (x - s * 0.05, y), (x - s * 0.45, y + s * 0.35)], col, w)
        p.line([(x + s * 0.05, y - s * 0.35), (x + s * 0.45, y), (x + s * 0.05, y + s * 0.35)], col, w)
    elif stat == "po":       # cible
        for r in (0.55, 0.3):
            p.c.new_path()
            p.c.arc(x, y, s * r, 0, 2 * math.pi)
            p.c.set_source_rgba(*col)
            p.c.set_line_width(w * 0.8)
            p.c.stroke()
        p.c.new_path()
        p.c.arc(x, y, s * 0.1, 0, 2 * math.pi)
        p.c.fill()


def crystal(p, col, cx=128, cy=132, h=104, w=58):
    """Cristal hexagonal à facettes."""
    top, bot = (cx, cy - h), (cx, cy + h)
    ul, ur = (cx - w, cy - h * 0.45), (cx + w, cy - h * 0.45)
    ll, lr = (cx - w, cy + h * 0.45), (cx + w, cy + h * 0.45)
    p.glow(cx, cy, h * 1.15, col, 0.5)
    p.poly([top, ur, lr, bot, ll, ul], p.lin(cx - w, cy - h, cx + w, cy + h, [(0, light(col, 0.65)), (0.5, col), (1, dark(col, 0.5))]), 7)
    p.poly([top, (cx, cy - h * 0.1), ul], light(col, 0.55)[:3] + (0.85,), 0)
    p.poly([top, ur, (cx, cy - h * 0.1)], light(col, 0.25)[:3] + (0.7,), 0)
    p.poly([(cx, cy - h * 0.1), ur, lr, bot], dark(col, 0.2)[:3] + (0.55,), 0)
    p.poly([ll, (cx, cy - h * 0.1), bot], dark(col, 0.05)[:3] + (0.25,), 0)
    p.line([(cx - w * 0.6, cy - h * 0.35), (cx - w * 0.6, cy + h * 0.3)], (1, 1, 1, 0.75), 5)
    # re-trace du contour
    p.path([top, ur, lr, bot, ll, ul])
    p.c.set_source_rgba(*OUTLINE, 1)
    p.c.set_line_width(7)
    p.c.set_line_join(cairo.LINE_JOIN_ROUND)
    p.c.stroke()


def render_shard(stat):
    col = STAT_COL[stat]

    def fn(p, _th):
        # deux petits éclats derrière, le grand devant
        crystal(p, dark(col, 0.15), 70, 160, 54, 30)
        crystal(p, dark(col, 0.1), 190, 168, 46, 26)
        crystal(p, col, 128, 124, 100, 54)
        stat_glyph(p, stat, 128, 124, 46, (1, 1, 1, 0.92))
    return render(fn, {}, 128)


def render_pshard(biome):
    col = NATION_COL[biome]

    def fn(p, _th):
        # éclat brut de Pierre : fragment irrégulier
        pts = [(128, 22), (186, 76), (214, 150), (160, 228), (86, 216), (44, 140), (74, 70)]
        p.glow(128, 128, 120, col, 0.55)
        p.poly(pts, p.lin(44, 22, 214, 228, [(0, light(col, 0.6)), (0.5, col), (1, dark(col, 0.55))]), 7)
        p.poly([(128, 22), (186, 76), (128, 120)], light(col, 0.45)[:3] + (0.7,), 0)
        p.poly([(74, 70), (128, 22), (128, 120), (44, 140)], light(col, 0.2)[:3] + (0.45,), 0)
        p.poly([(128, 120), (214, 150), (160, 228)], dark(col, 0.3)[:3] + (0.55,), 0)
        p.path(pts)
        p.c.set_source_rgba(*OUTLINE, 1)
        p.c.set_line_width(7)
        p.c.stroke()
        p.line([(96, 76), (84, 120)], (1, 1, 1, 0.8), 6)
        star(p, 150, 150, 14, (1, 1, 1, 0.9))
    return render(fn, {}, 128)


def render_stone(biome):
    col = NATION_COL[biome]

    def fn(p, _th):
        p.glow(128, 128, 124, col, 0.6)
        # pierre ronde polie sertie dans un anneau d'or
        t = MAT["or"]
        p.circle(128, 128, 98, p.rad(110, 100, 10, 110, [(0, t[0]), (0.6, t[1]), (1, t[2])]), 8)
        p.circle(128, 128, 76, p.rad(104, 100, 6, 96, [(0, light(col, 0.75)), (0.45, col), (1, dark(col, 0.6))]), 6)
        for a in range(0, 360, 45):
            x, y = 128 + math.cos(math.radians(a)) * 88, 128 + math.sin(math.radians(a)) * 88
            p.circle(x, y, 5, t[0], 2.5)
        p.ellipse(104, 98, 22, 12, (1, 1, 1, 0.55), 0, rot=-0.6)
        star(p, 150, 150, 12, (1, 1, 1, 0.8))
    return render(fn, {}, 160)


def render_res(name):
    def fn(p, _th):
        if name == "Fer":
            m = MAT["acier"]
            for (ox, oy) in [(0, 40), (0, 0)]:
                p.poly([(48 + ox, 150 - oy), (100 + ox, 112 - oy), (212 + ox, 112 - oy), (212 + ox, 150 - oy), (160 + ox, 188 - oy), (48 + ox, 188 - oy)],
                       p.lin(48, 112, 212, 188, [(0, m[1]), (1, m[2])]), 7)
                p.poly([(48 + ox, 150 - oy), (100 + ox, 112 - oy), (212 + ox, 112 - oy), (160 + ox, 150 - oy)], p.lin(48, 112, 212, 150, [(0, m[0]), (1, m[1])]), 5)
                p.line([(110 + ox, 124 - oy), (190 + ox, 124 - oy)], (1, 1, 1, 0.8), 4)
        elif name == "Bois":
            m = MAT["bois"]
            for (ox, oy) in [(10, 40), (-10, 0)]:
                p.poly([(56 + ox, 110 - oy), (196 + ox, 110 - oy), (196 + ox, 170 - oy), (56 + ox, 170 - oy)], p.lin(0, 110, 0, 170, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 7)
                p.ellipse(196 + ox, 140 - oy, 20, 30, p.rad(196 + ox, 140 - oy, 2, 30, [(0, hx("f0c890")), (0.7, hx("d9a46a")), (1, hx("8a5a2a"))]), 6)
                for r in (8, 16):
                    p.c.new_path()
                    p.c.save()
                    p.c.translate(196 + ox, 140 - oy)
                    p.c.scale(r / 20, r / 20 * 1.5)
                    p.c.arc(0, 0, 20, 0, 2 * math.pi)
                    p.c.restore()
                    p.c.set_source_rgba(0.55, 0.35, 0.15, 0.8)
                    p.c.set_line_width(2.5)
                    p.c.stroke()
                p.line([(70 + ox, 128 - oy), (170 + ox, 128 - oy)], dark(m[2], 0.2)[:3] + (0.6,), 3)
        elif name == "Cuir":
            m = MAT["cuir"]
            c = p.c
            c.new_path()
            c.move_to(60, 60)
            c.curve_to(100, 70, 156, 40, 196, 64)
            c.curve_to(214, 100, 190, 140, 206, 190)
            c.curve_to(160, 214, 110, 186, 58, 200)
            c.curve_to(40, 160, 70, 110, 60, 60)
            c.close_path()
            p.fill_stroke(p.lin(40, 40, 214, 214, [(0, m[0]), (0.5, m[1]), (1, m[2])]), 7)
            c.new_path()
            c.move_to(84, 86)
            c.curve_to(110, 92, 150, 76, 176, 90)
            c.curve_to(184, 120, 172, 146, 180, 172)
            c.curve_to(150, 184, 116, 168, 82, 176)
            c.curve_to(74, 146, 92, 116, 84, 86)
            c.close_path()
            c.set_source_rgba(*dark(m[2], 0.2)[:3], 0.9)
            c.set_line_width(4)
            c.set_dash([8, 6])
            c.stroke()
            c.set_dash([])
        elif name == "Magie":
            crystal(p, hx("b38cff"), 128, 128, 104, 52)
            star(p, 128, 120, 20, (1, 1, 1, 0.9))
        elif name == "Venin":
            g = hx("7cff6a")
            c = p.c
            p.glow(128, 160, 90, g, 0.5)
            c.new_path()
            c.move_to(106, 40)
            c.line_to(150, 40)
            c.line_to(150, 96)
            c.curve_to(204, 116, 214, 216, 128, 220)
            c.curve_to(42, 216, 52, 116, 106, 96)
            c.close_path()
            p.fill_stroke((0.8, 0.95, 1.0, 0.35), 7)
            c.new_path()
            c.move_to(70, 150)
            c.curve_to(100, 140, 156, 160, 188, 150)
            c.curve_to(196, 200, 160, 214, 128, 214)
            c.curve_to(96, 214, 60, 200, 70, 150)
            c.close_path()
            c.set_source(p.lin(0, 140, 0, 214, [(0, light(g, 0.3)), (1, dark(g, 0.35))]))
            c.fill()
            p.poly([(98, 28), (158, 28), (158, 46), (98, 46)], p.mat("bois", 98, 28, 158, 46), 5)
            for (x, y, r) in [(110, 176, 7), (146, 188, 5), (132, 162, 4)]:
                p.c.new_path()
                p.c.arc(x, y, r, 0, 2 * math.pi)
                p.c.set_source_rgba(1, 1, 1, 0.7)
                p.c.fill()
            p.curve([(90, 120), (80, 140), (78, 170), (88, 190)], (1, 1, 1, 0.7), 5)
    return render(fn, {}, 128)


# ── Catalogue ───────────────────────────────────────────────────────────────
def catalog():
    out = {}
    for fn in ("data/stuff.txt", "data/craft.txt"):
        with open(os.path.join(ROOT, fn), encoding="utf-8") as f:
            for row in csv.reader(f):
                if not row or row[0] == "Type" or len(row) < 2:
                    continue
                if row[1].strip() not in out:
                    out[row[1].strip()] = (row[0].strip(), row[10].strip() if len(row) > 10 else "-")
    return out


def save_small(im, path):
    """PNG à palette (avec transparence) : ~4 fois plus léger, sans perte visible à cette taille."""
    im.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(path, optimize=False)


def main():
    os.makedirs(os.path.join(OUT, "items"), exist_ok=True)
    cat = catalog()
    index = []
    for name, (typ, mat) in sorted(cat.items()):
        shape = shape_of(typ, name)
        th_key = theme_of(name)
        th = THEMES[th_key]
        if mat == "tissu":
            th = dict(th, fabric=True)
        elif mat == "cuir":
            th = dict(th, leather="cuir", leather_tint=dark(th["cloth"], 0.1))
        im = render(SHAPES[shape], th, ITEM_PX)
        save_small(im, os.path.join(OUT, "items", slug(name) + ".png"))
        index.append((name, shape, th_key))
    # icônes génériques par forme (objets inconnus)
    for shape in SHAPES:
        save_small(render(SHAPES[shape], THEMES["fer"], ITEM_PX), os.path.join(OUT, "items", "_" + shape + ".png"))
    for k in RARITY:
        render_frame(k).save(os.path.join(OUT, "frame_%s.png" % k))
    for st in STAT_COL:
        render_shard(st).save(os.path.join(OUT, "shard_%s.png" % st))
    for b in NATION_COL:
        render_pshard(b).save(os.path.join(OUT, "pshard_%s.png" % slug(b)))
        render_stone(b).save(os.path.join(OUT, "stone_%s.png" % slug(b)))
    for r in ("Fer", "Bois", "Cuir", "Magie", "Venin"):
        render_res(r).save(os.path.join(OUT, "res2_%s.png" % r))
    print("%d objets, %d formes" % (len(index), len(SHAPES)))
    return index


if __name__ == "__main__":
    main()
