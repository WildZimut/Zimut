#!/usr/bin/env python3
"""hero_sprites_proc.py — sprites procéduraux provisoires du Champion et du Magnétiseur (V562).

Remplacés depuis par les sprites tirés des modèles 3D (tools/bake_sprites_3d.gd + tools/finish_sprites_3d.py) :
à ne relancer que pour un futur héros sans modèle.

Dessine, en vectoriel (cairo), les 12 poses attendues par le jeu pour chaque héros :
  <classe>{,_idle_2,_attack,_attack_2,_cast,_cast_2}.png        (de face)
  <classe>_back{,_idle_2,_attack,_attack_2,_cast,_cast_2}.png   (de dos)
dans assets/sprites/players/. Style chibi (grosse tête, contour sombre, ombrage en aplats),
en attendant les personnages définitifs.

Usage : python3 tools/hero_sprites_proc.py   (depuis prototype/zimut ; pip install cairocffi pillow)
"""
import math
import os

import cairocffi as cairo

W, H = 320, 340
OUT = "assets/sprites/players"
INK = (0.10, 0.08, 0.10)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def shade(c, k):
    return tuple(max(0.0, min(1.0, v * k)) for v in c)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


class Pen:
    def __init__(self, ctx):
        self.c = ctx

    def shape(self, path_fn, fill, line=4.0, shadow=True):
        c = self.c
        c.save()
        path_fn(c)
        c.set_source_rgb(*fill)
        c.fill_preserve()
        if shadow:
            # ombrage : bande sombre sur le côté droit / bas (lumière en haut à gauche)
            x0, y0, x1, y1 = c.fill_extents()
            c.save()
            c.clip_preserve()
            g = cairo.LinearGradient(x0, y0, x1, y1)
            g.add_color_stop_rgba(0.0, 1, 1, 1, 0.18)
            g.add_color_stop_rgba(0.45, 1, 1, 1, 0.0)
            g.add_color_stop_rgba(0.62, 0, 0, 0, 0.0)
            g.add_color_stop_rgba(0.63, 0, 0, 0, 0.22)
            g.add_color_stop_rgba(1.0, 0, 0, 0, 0.30)
            c.set_source(g)
            c.paint()
            c.restore()
        c.set_source_rgb(*INK)
        c.set_line_width(line)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        c.stroke()
        c.restore()

    def ellipse(self, cx, cy, rx, ry, fill, line=4.0, shadow=True):
        def p(c):
            c.save()
            c.translate(cx, cy)
            c.scale(rx, ry)
            c.arc(0, 0, 1, 0, 2 * math.pi)
            c.restore()
        self.shape(p, fill, line, shadow)

    def poly(self, pts, fill, line=4.0, shadow=True, curve=False):
        def p(c):
            c.move_to(*pts[0])
            if curve and len(pts) > 2:
                for i in range(1, len(pts)):
                    a, b = pts[i - 1], pts[i]
                    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
                    c.curve_to(a[0], a[1], a[0], a[1], mx, my)
                c.line_to(*pts[-1])
            else:
                for q in pts[1:]:
                    c.line_to(*q)
            c.close_path()
        self.shape(p, fill, line, shadow)

    def rrect(self, x, y, w, h, r, fill, line=4.0, shadow=True):
        def p(c):
            c.new_sub_path()
            c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
            c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
            c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
            c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
            c.close_path()
        self.shape(p, fill, line, shadow)

    def limb(self, a, b, width, fill):
        """Segment épais arrondi (bras, jambe) de a à b."""
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        nx, ny = -math.sin(ang) * width / 2, math.cos(ang) * width / 2

        def p(c):
            c.move_to(a[0] + nx, a[1] + ny)
            c.line_to(b[0] + nx, b[1] + ny)
            c.arc(b[0], b[1], width / 2, ang + math.pi / 2, ang - math.pi / 2 + 2 * math.pi)
            c.line_to(a[0] - nx, a[1] - ny)
            c.arc(a[0], a[1], width / 2, ang - math.pi / 2, ang + math.pi / 2)
            c.close_path()
        self.shape(p, fill)

    def glow(self, cx, cy, r, col, a=0.85):
        c = self.c
        g = cairo.RadialGradient(cx, cy, 0, cx, cy, r)
        g.add_color_stop_rgba(0, 1, 1, 1, a)
        g.add_color_stop_rgba(0.25, col[0], col[1], col[2], a * 0.9)
        g.add_color_stop_rgba(1, col[0], col[1], col[2], 0)
        c.set_source(g)
        c.arc(cx, cy, r, 0, 2 * math.pi)
        c.fill()


# ─────────────────────────────────────────────────────────────────────────────
#  Héros
# ─────────────────────────────────────────────────────────────────────────────

HEROES = {
    "champion": {
        "skin": rgb("f2c29b"), "hair": rgb("5a3420"), "armor": rgb("aab4c0"), "cloth": rgb("b8262e"),
        "trim": rgb("e0b04a"), "boots": rgb("4a3326"), "cape": rgb("8e1c24"), "eye": rgb("3a6ea8"),
        "weapon": "sword", "glow": rgb("ffcf5a"), "plume": rgb("d8323a"),
    },
    "magnetiseur": {
        "skin": rgb("e9bd96"), "hair": rgb("c9ced8"), "armor": rgb("6d7a8a"), "cloth": rgb("2f4a68"),
        "trim": rgb("c06a3a"), "boots": rgb("2a2f38"), "cape": rgb("22364e"), "eye": rgb("4fb4e8"),
        "weapon": "magnet", "glow": rgb("7fd4ff"), "plume": None,
    },
}


def draw_weapon(pen, kind, hand, ang, h, back=False):
    c = pen.c
    c.save()
    c.translate(*hand)
    c.rotate(ang)
    if kind == "sword":
        # lame vers le haut (axe -y), garde et pommeau
        pen.poly([(-9, -20), (9, -20), (8, -132), (0, -150), (-8, -132)], rgb("dfe6ee"))
        c.set_source_rgba(1, 1, 1, 0.6)
        c.set_line_width(3)
        c.move_to(0, -28)
        c.line_to(0, -136)
        c.stroke()
        pen.rrect(-26, -24, 52, 11, 5, h["trim"])
        pen.rrect(-6, -14, 12, 28, 4, rgb("5b3a22"))
        pen.ellipse(0, 18, 8, 8, h["trim"])
    else:
        # bâton surmonté d'un grand aimant en U (pôles rouge et argent)
        pen.rrect(-6, -110, 12, 140, 5, rgb("4a4f5a"))

        def u(cc):
            cc.move_to(-34, -178)
            cc.line_to(-34, -132)
            cc.arc_negative(0, -132, 34, math.pi, 0)
            cc.line_to(34, -178)
            cc.line_to(14, -178)
            cc.line_to(14, -132)
            cc.arc(0, -132, 14, 0, math.pi)
            cc.line_to(-14, -178)
            cc.close_path()
        pen.shape(u, rgb("c0392b"))
        pen.rrect(-36, -190, 24, 18, 3, rgb("dfe6ee"))
        pen.rrect(12, -190, 24, 18, 3, rgb("dfe6ee"))
    c.restore()


def draw_hero(name, pose, back):
    h = HEROES[name]
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(surf)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    pen = Pen(c)
    bob = -5 if pose.endswith("_2") and pose.startswith("idle") else 0
    atk = pose.startswith("attack")
    cast = pose.startswith("cast")
    v2 = pose.endswith("_2")
    cx = W / 2
    feet = 330
    hip_y = 238 + bob
    sh_y = 158 + bob
    head_y = 92 + bob

    # ombre au sol
    c.set_source_rgba(0, 0, 0, 0.22)
    c.save()
    c.translate(cx, feet - 4)
    c.scale(70, 10)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()
    c.fill()

    # aura (lancement de sort) derrière le héros
    if cast:
        pen.glow(cx, 200, 150 if v2 else 120, h["glow"], 0.35 if v2 else 0.22)

    # cape (de face : derrière le corps ; de dos : devant, dessinée plus tard)
    def cape():
        sway = 12 if (atk or v2) else 0
        pen.poly([(cx - 46, sh_y + 2), (cx + 46, sh_y + 2), (cx + 64 + sway, feet - 18),
                  (cx + 20, feet - 8), (cx - 20, feet - 14), (cx - 62 + sway / 2, feet - 22)], h["cape"])

    if not back:
        cape()

    # jambes et bottes
    stance = 22 if atk else 16
    for side in (-1, 1):
        hx = cx + side * 18
        fx = cx + side * (stance + 8) + (10 if (atk and v2 and side > 0) else 0)
        pen.limb((hx, hip_y), (fx, feet - 30), 26, shade(h["cloth"], 0.75))
        pen.rrect(fx - 17, feet - 40, 34, 34, 9, h["boots"])
        pen.rrect(fx - 19, feet - 14, 38, 10, 4, shade(h["boots"], 0.8))

    # bras arrière (main libre) — de face : bras gauche de l'écran = main gauche du héros
    weapon_side = 1 if not back else -1     # côté écran de la main d'arme
    free_side = -weapon_side
    sh_free = (cx + free_side * 46, sh_y + 10)
    if cast:
        free_hand = (cx + free_side * 92, sh_y + (6 if v2 else 26))
    elif atk:
        free_hand = (cx + free_side * 70, sh_y + 70)
    else:
        free_hand = (cx + free_side * 60, hip_y - 2 + (4 if v2 else 0))

    # torse
    pen.rrect(cx - 50, sh_y - 4, 100, hip_y - sh_y + 18, 22, h["cloth"])
    # plastron / plaques
    if name == "champion":
        pen.poly([(cx - 40, sh_y + 4), (cx + 40, sh_y + 4), (cx + 34, hip_y - 22), (cx, hip_y - 6),
                  (cx - 34, hip_y - 22)], h["armor"])
        if not back:
            pen.poly([(cx - 10, sh_y + 30), (cx + 10, sh_y + 30), (cx, sh_y + 58)], h["trim"], 3)
    else:
        for i in range(3):
            yy = sh_y + 12 + i * 22
            pen.rrect(cx - 36 + i * 2, yy, 72 - i * 4, 16, 5, h["armor"], 3)
        if not back:
            pen.ellipse(cx, sh_y + 6, 10, 10, h["trim"], 3)
    # ceinture
    pen.rrect(cx - 52, hip_y - 18, 104, 18, 6, rgb("5b3a22"))
    pen.rrect(cx - 12, hip_y - 20, 24, 22, 4, h["trim"], 3)

    # bras libre
    pen.limb(sh_free, free_hand, 24, h["armor"] if name == "magnetiseur" else h["cloth"])
    pen.ellipse(free_hand[0], free_hand[1], 13, 13, h["skin"] if name == "champion" else shade(h["armor"], 0.85))
    if cast:
        pen.glow(free_hand[0], free_hand[1], 46 if v2 else 34, h["glow"])
        if name == "magnetiseur":
            # limaille et éclats de fer qui gravitent
            for k in range(7 if v2 else 5):
                a = k * 2 * math.pi / (7 if v2 else 5) + (0.4 if v2 else 0)
                rr = 58 if v2 else 46
                px, py = free_hand[0] + math.cos(a) * rr, free_hand[1] + math.sin(a) * rr * 0.6
                pen.poly([(px - 6, py), (px, py - 9), (px + 6, py), (px, py + 9)], rgb("9aa6b4"), 2)
        else:
            c.set_source_rgba(*h["glow"], 0.9)
            c.set_line_width(4)
            for k in range(6):
                a = k * math.pi / 3 + (0.5 if v2 else 0)
                c.move_to(free_hand[0] + math.cos(a) * 18, free_hand[1] + math.sin(a) * 18)
                c.line_to(free_hand[0] + math.cos(a) * (40 if v2 else 32), free_hand[1] + math.sin(a) * (40 if v2 else 32))
            c.stroke()

    # épaulières
    for side in (-1, 1):
        pen.ellipse(cx + side * 46, sh_y + 8, 26, 20, h["armor"])
        pen.ellipse(cx + side * 46, sh_y + 2, 18, 10, mix(h["armor"], (1, 1, 1), 0.25), 3, False)

    # cape de dos
    if back:
        cape()

    # tête
    if back:
        pen.ellipse(cx, head_y, 66, 62, h["hair"])
        c.set_source_rgba(0, 0, 0, 0.18)
        c.set_line_width(3)
        for k in range(5):
            c.move_to(cx - 40 + k * 20, head_y - 40)
            c.curve_to(cx - 44 + k * 22, head_y, cx - 36 + k * 18, head_y + 30, cx - 42 + k * 20, head_y + 50)
        c.stroke()
    else:
        # oreilles
        for side in (-1, 1):
            pen.ellipse(cx + side * 60, head_y + 8, 12, 15, h["skin"])
        pen.ellipse(cx, head_y + 4, 60, 58, h["skin"])
        # cheveux
        if name == "champion":
            pen.poly([(cx - 62, head_y + 4), (cx - 58, head_y - 40), (cx - 20, head_y - 62), (cx + 30, head_y - 62),
                      (cx + 62, head_y - 34), (cx + 62, head_y + 2), (cx + 44, head_y - 22), (cx + 10, head_y - 30),
                      (cx - 26, head_y - 26), (cx - 46, head_y - 14)], h["hair"])
            # bandeau
            pen.rrect(cx - 62, head_y - 26, 124, 14, 6, h["cloth"], 3)
            pen.poly([(cx + 56, head_y - 22), (cx + 92, head_y - 12 + (8 if atk else 0)), (cx + 82, head_y - 2), (cx + 58, head_y - 10)], h["cloth"], 3)
        else:
            pen.poly([(cx - 64, head_y + 30), (cx - 66, head_y - 30), (cx - 36, head_y - 64), (cx + 20, head_y - 70),
                      (cx + 58, head_y - 46), (cx + 68, head_y + 26), (cx + 50, head_y - 10), (cx + 30, head_y - 30),
                      (cx - 10, head_y - 36), (cx - 44, head_y - 16)], h["hair"])
            # lunette monoculaire cuivrée
            pen.ellipse(cx + 26, head_y + 6, 19, 19, h["trim"], 4, False)
        # yeux
        for side in (-1, 1):
            ex = cx + side * 26
            pen.ellipse(ex, head_y + 6, 12, 14, (1, 1, 1), 3, False)
            pen.ellipse(ex + 2, head_y + 8, 7, 9, h["eye"], 2, False)
            c.set_source_rgb(*INK)
            c.arc(ex + 2, head_y + 9, 3.5, 0, 2 * math.pi)
            c.fill()
            c.set_source_rgb(1, 1, 1)
            c.arc(ex + 4, head_y + 5, 2.5, 0, 2 * math.pi)
            c.fill()
            # sourcils (déterminés en attaque)
            c.set_source_rgb(*shade(h["hair"], 0.6))
            c.set_line_width(5)
            tilt = 8 if (atk or cast) else 3
            c.move_to(ex - 13 * side * -1 - 0, head_y - 14 - (tilt if side < 0 else 0))
            c.line_to(ex + 13 * side, head_y - 14 - (tilt if side > 0 else 0))
            c.stroke()
        # bouche
        c.set_source_rgb(*INK)
        c.set_line_width(3)
        if atk:
            pen.ellipse(cx, head_y + 36, 9, 7, rgb("6a2a2a"), 3, False)
        else:
            c.move_to(cx - 9, head_y + 34)
            c.curve_to(cx - 3, head_y + 39, cx + 3, head_y + 39, cx + 9, head_y + 34)
            c.stroke()
        if name == "magnetiseur":
            pen.ellipse(cx + 26, head_y + 6, 19, 19, h["trim"], 4, False)
            c.set_source_rgba(0.6, 0.9, 1.0, 0.25)
            c.arc(cx + 26, head_y + 6, 16, 0, 2 * math.pi)
            c.fill()

    # panache (Champion) : plumet rouge sur le bandeau
    if h["plume"] is not None:
        pen.poly([(cx - 8, head_y - 58), (cx + 6, head_y - 96), (cx + 34, head_y - 110 + (6 if atk else 0)),
                  (cx + 20, head_y - 84), (cx + 10, head_y - 56)], h["plume"], 3)

    # bras d'arme (devant)
    sh_w = (cx + weapon_side * 46, sh_y + 10)
    if atk and not v2:
        hand = (cx + weapon_side * 66, sh_y - 54)       # arme levée
        wang = weapon_side * 0.35
    elif atk:
        hand = (cx + weapon_side * 104, sh_y + 36)      # coup porté, arme à l'horizontale
        wang = weapon_side * 1.75
    elif cast and name == "magnetiseur":
        hand = (cx + weapon_side * 74, sh_y + 52)
        wang = weapon_side * 0.12
    else:
        hand = (cx + weapon_side * 68, hip_y - 6 + (4 if v2 else 0))
        wang = weapon_side * (0.22 if name == "champion" else 0.08)
    if atk and v2:
        # traînée de mouvement
        c.set_source_rgba(1, 1, 1, 0.55)
        c.set_line_width(10)
        c.arc(hand[0] - weapon_side * 40, hand[1] - 10, 120, -2.3 if weapon_side > 0 else -1.6, -0.6 if weapon_side > 0 else -0.8)
        c.stroke()
    draw_weapon(pen, h["weapon"], hand, wang, h, back)
    pen.limb(sh_w, hand, 26, h["cloth"] if name == "champion" else h["armor"])
    pen.rrect(hand[0] - 15, hand[1] - 13, 30, 26, 9, rgb("6a4a30") if name == "champion" else shade(h["armor"], 0.85))
    if name == "magnetiseur" and cast:
        pen.glow(hand[0], hand[1] - 150, 40 if v2 else 28, h["glow"])

    surf.flush()
    return surf


POSES = ["idle", "idle_2", "attack", "attack_2", "cast", "cast_2"]


def fname(name, pose, back):
    base = name + ("_back" if back else "")
    if pose == "idle":
        return base
    return "%s_%s" % (base, pose)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name in HEROES:
        for back in (False, True):
            for pose in POSES:
                surf = draw_hero(name, pose, back)
                path = os.path.join(OUT, fname(name, pose, back) + ".png")
                surf.write_to_png(path)
                print(path)


if __name__ == "__main__":
    main()
