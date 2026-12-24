"""PNJ des quêtes principales (Phase 3) — générateur Blender reproductible.

Construit les 11 PNJ de la campagne « Quêtes principales » (bible : mistral/passe_02/
quetes_principales_phase1.md) : style chibi léger (Dofus/Waven sans copie), pieds à l'origine,
armature base/thorax/tete/bras_g/bras_d, animations Idle (4 s, boucle) et Talk (1,2 s),
texture cuite 1024 px, ≤ 20 000 triangles. Livre : .blend, .glb, rendus de face et 3/4.

Nécessite le module bpy (Python 3.13) : pip install bpy
  /tmp/blenv/bin/python tools/gen_npc_quetes.py --out assets/npcs3d --blend tools/blends --previews tools/previews
"""
import bpy
import math
import os
import sys

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ARG = lambda k, d: ARGS[ARGS.index(k) + 1] if k in ARGS else d
OUT = ARG("--out", "assets/npcs3d")
BLEND_DIR = ARG("--blend", "tools/blends")
PREVIEWS = ARG("--previews", "tools/previews")
TRI_CAP = 20000

# ── Palettes (robe/tenue, garniture, peau, cheveux/chapeau, accent) ──────────────────────────
SKIN = (0.96, 0.80, 0.66)
SPECS = [
    {"id": "orlane", "nom": "Orlane, archiviste des Racines",
     "cloth": (0.33, 0.46, 0.27), "trim": (0.85, 0.74, 0.44), "hair": (0.90, 0.88, 0.84),
     "robed": True, "hood": True, "glasses": True, "satchel": True},
    {"id": "lisia", "nom": "Lisia, apprentie druide",
     "cloth": (0.45, 0.62, 0.35), "trim": (0.94, 0.86, 0.55), "hair": (0.82, 0.45, 0.25),
     "robed": False, "skirt": True, "braid": True, "leaves": True, "staff": True},
    {"id": "tudan", "nom": "Tudan, gardien des Ponts",
     "cloth": (0.42, 0.34, 0.24), "trim": (0.55, 0.72, 0.42), "hair": (0.62, 0.70, 0.45),
     "robed": True, "beard": True, "lantern": True, "bark": True},
    {"id": "iarn", "nom": "Capitaine Iarn, garde-milice",
     "cloth": (0.55, 0.60, 0.55), "trim": (0.30, 0.45, 0.35), "hair": (0.45, 0.38, 0.30),
     "armor": True, "horns": True, "halberd": True},
    {"id": "colporteur", "nom": "Colporteur, marchand ambulant",
     "cloth": (0.55, 0.62, 0.72), "trim": (0.88, 0.88, 0.90), "hair": (0.15, 0.16, 0.20),
     "robed": True, "mask": True, "pack": True, "tall": True},
    {"id": "harska", "nom": "Harska, crieuse des Cendres",
     "cloth": (0.78, 0.26, 0.18), "trim": (0.95, 0.62, 0.20), "hair": (0.90, 0.42, 0.16),
     "robed": False, "banner": True, "ember_hair": True},
    {"id": "dulkan", "nom": "Dulkan, maître de Forge-Rouge",
     "cloth": (0.35, 0.28, 0.24), "trim": (0.80, 0.40, 0.18), "hair": (0.25, 0.20, 0.18),
     "robed": False, "apron": True, "hammer": True, "bands": True, "big": True},
    {"id": "vexa", "nom": "Vexa, chasseuse de primes",
     "cloth": (0.50, 0.38, 0.28), "trim": (0.85, 0.70, 0.35), "hair": (0.20, 0.22, 0.26),
     "robed": False, "scarf": True, "daggers": True},
    {"id": "orun", "nom": "Orun, guide des cratères",
     "cloth": (0.55, 0.54, 0.50), "trim": (0.70, 0.55, 0.40), "hair": (0.75, 0.72, 0.68),
     "robed": True, "blindfold": True, "smoke_staff": True},
    {"id": "mere_cendre", "nom": "Mère Cendre, doyenne du Brasier",
     "cloth": (0.62, 0.58, 0.52), "trim": (0.45, 0.42, 0.40), "hair": (0.92, 0.90, 0.86),
     "robed": True, "shawl": True, "cane": True, "milky": True, "hunched": True, "small": True},
    {"id": "tharok_ref", "nom": "Tharok (référence, non exporté)", "skip": True},
]


def clear() -> None:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for blk in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures, bpy.data.actions):
        for x in list(blk):
            if x.users == 0:
                blk.remove(x)


def mat(name: str, color, rough: float = 0.85):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


def prim(name, op, color, **kw):
    """Crée une primitive par op (contexte par défaut), matériau plat, ombres douces."""
    before = set(bpy.data.objects)
    op(**kw)
    obj = (set(bpy.data.objects) - before).pop()
    obj.name = name
    obj.data.materials.clear()
    obj.data.materials.append(mat(f"m_{color}", color))
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def sph(name, loc, r, color, scale=(1, 1, 1), seg=30, ring=22):
    o = prim(name, bpy.ops.mesh.primitive_uv_sphere_add, color,
             radius=r, segments=seg, ring_count=ring, location=loc)
    o.scale = scale
    return o


def cyl(name, loc, r, depth, color, rot=(0, 0, 0), scale=(1, 1, 1), seg=26):
    o = prim(name, bpy.ops.mesh.primitive_cylinder_add, color,
             radius=r, depth=depth, location=loc, rotation=rot, vertices=seg)
    o.scale = scale
    return o


def box(name, loc, size, color, rot=(0, 0, 0)):
    o = prim(name, bpy.ops.mesh.primitive_cube_add, color, size=1.0, location=loc, rotation=rot)
    o.scale = size
    return o


def cone(name, loc, r1, r2, depth, color, rot=(0, 0, 0), seg=30):
    o = prim(name, bpy.ops.mesh.primitive_cone_add, color,
             radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot, vertices=seg)
    return o


def vgroup(obj, name: str) -> None:
    """Groupe de sommets couvrant tout l'objet (skinning 1 os par pièce)."""
    vg = obj.vertex_groups.new(name=name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, "ADD")


def join(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


# ── Corps chibi ───────────────────────────────────────────────────────────────────────────────
def build_npc(sp):
    s = 1.15 if sp.get("big") else (0.85 if sp.get("small") else 1.0)
    parts = []
    # jambes
    for sx in (-1, 1):
        p = cyl(f"jambe_{'g' if sx < 0 else 'd'}", (0.10 * sx, 0, 0.13), 0.065, 0.26, (0.25, 0.22, 0.20))
        vgroup(p, "base")
        parts.append(p)
        # pied (vers l'avant -y? non : +y = face) ; pieds à l'origine
        f = sph(f"pied_{'g' if sx < 0 else 'd'}", (0.10 * sx, 0.04, 0.03), 0.07, (0.2, 0.17, 0.15), scale=(1, 1.3, 0.55))
        vgroup(f, "base")
        parts.append(f)
    # corps
    if sp.get("robed"):
        body = cone("corps", (0, 0, 0.25 + 0.22), 0.24 * s, 0.15 * s, 0.46 * s, sp["cloth"])
    else:
        body = cyl("corps", (0, 0, 0.25 + 0.21), 0.15 * s, 0.42 * s, sp["cloth"], scale=(1.15, 1.0, 1.0))
    vgroup(body, "thorax")
    parts.append(body)
    # ceinture / garniture
    belt = cyl("ceinture", (0, 0, 0.27), 0.165 * s, 0.07, sp["trim"], scale=(1.2, 1.05, 1.0))
    vgroup(belt, "thorax")
    parts.append(belt)
    # épaules + bras (léger écart en A)
    for sx, nm in ((-1, "g"), (1, "d")):
        sh = sph(f"epaule_{nm}", (0.19 * s * sx, 0, 0.60), 0.085 * s, sp["cloth"])
        vgroup(sh, f"bras_{nm}")
        parts.append(sh)
        tilt = math.radians(-14 if sp.get("hunched") else 0)
        arm = cyl(f"bras_{nm}", (0.24 * s * sx, 0.01, 0.46), 0.055, 0.34, sp["cloth"],
                  rot=(0, 0, 0), scale=(1, 1, 1))
        arm.rotation_euler = (0, tilt * (1 if sx < 0 else -1) + math.radians(6 * sx * -1), 0)
        vgroup(arm, f"bras_{nm}")
        parts.append(arm)
        hand = sph(f"main_{nm}", (0.30 * s * sx, 0.03, 0.30), 0.06, SKIN)
        vgroup(hand, f"bras_{nm}")
        parts.append(hand)
    # tête (grande, chibi)
    head_c = (0, 0.0, 0.86 + (0.0 if not sp.get("hunched") else 0.04))
    head = sph("tete", head_c, 0.26 * s, SKIN, scale=(0.95, 0.95, 1.0), seg=40, ring=28)
    vgroup(head, "tete")
    parts.append(head)
    # yeux + bouche (devant = +y)
    eye_c = (0.10 * s, 0.225 * s, head_c[2] + 0.03)
    for sx in (-1, 1):
        e = sph(f"oeil_{sx}", (eye_c[0] * sx, eye_c[1], eye_c[2]), 0.035,
                (0.85, 0.88, 0.92) if sp.get("milky") else (0.10, 0.10, 0.14), scale=(1, 0.5, 1.4))
        vgroup(e, "tete")
        parts.append(e)
    mouth = box("bouche", (0, 0.235 * s, head_c[2] - 0.10), (0.09, 0.02, 0.015), (0.35, 0.18, 0.16))
    vgroup(mouth, "tete")
    parts.append(mouth)
    # cheveux / couvre-chef
    hair = sph("cheveux", (head_c[0], head_c[1] - 0.02, head_c[2] + 0.07), 0.265 * s, sp["hair"],
               scale=(1.0, 0.95, 0.85))
    vgroup(hair, "tete")
    parts.append(hair)
    fringe = sph("frange", (0, 0.16 * s, head_c[2] + 0.16), 0.20 * s, sp["hair"], scale=(1.0, 0.6, 0.5))
    vgroup(fringe, "tete")
    parts.append(fringe)

    # ── attributs par PNJ ────────────────────────────────────────────────────────
    if sp.get("hood"):
        h = cone("capuche", (0, -0.02, head_c[2] + 0.10), 0.30 * s, 0.22 * s, 0.42 * s, sp["cloth"])
        h.rotation_euler = (math.radians(200), 0, 0)
        vgroup(h, "tete")
        parts.append(h)
    if sp.get("glasses"):
        for sx in (-1, 1):
            g = cyl(f"lorgnon_{sx}", (0.10 * s * sx, 0.24 * s, head_c[2] + 0.02), 0.055, 0.012, (0.15, 0.18, 0.22),
                    rot=(math.radians(90), 0, 0))
            vgroup(g, "tete")
            parts.append(g)
        b = box("pont_lorgnons", (0, 0.24 * s, head_c[2] + 0.02), (0.10, 0.02, 0.012), (0.15, 0.18, 0.22))
        vgroup(b, "tete")
        parts.append(b)
    if sp.get("satchel"):
        st = box("besace", (0.26 * s, -0.10, 0.36), (0.16, 0.06, 0.20), (0.45, 0.36, 0.24),
                 rot=(0, math.radians(18), 0))
        vgroup(st, "thorax")
        parts.append(st)
    if sp.get("skirt"):
        sk = cone("jupe", (0, 0, 0.22), 0.20 * s, 0.13 * s, 0.24 * s, sp["trim"])
        vgroup(sk, "base")
        parts.append(sk)
    if sp.get("braid"):
        br = cyl("tresse", (0.10 * s, -0.24 * s, head_c[2] - 0.18), 0.05, 0.34, sp["hair"],
                 rot=(math.radians(18), 0, 0))
        vgroup(br, "tete")
        parts.append(br)
        tip = sph("pointe_tresse", (0.14 * s, -0.32 * s, head_c[2] - 0.34), 0.055, sp["trim"])
        vgroup(tip, "tete")
        parts.append(tip)
    if sp.get("leaves"):
        for i, (dx, dz) in enumerate([(-0.12, 0.16), (0.06, 0.22), (0.15, 0.10)]):
            lf = cone(f"feuille_{i}", (dx, -0.05, head_c[2] + dz), 0.02, 0.0, 0.12, (0.35, 0.62, 0.30),
                      rot=(math.radians(24), math.radians(18 * (i - 1)), 0))
            vgroup(lf, "tete")
            parts.append(lf)
    if sp.get("beard"):
        bd = sph("barbe_lichen", (0, 0.12 * s, head_c[2] - 0.20), 0.16 * s, sp["hair"], scale=(1.0, 0.7, 1.2))
        vgroup(bd, "tete")
        parts.append(bd)
    if sp.get("bark"):
        # manteau d'écorce : anneaux irréguliers sur le corps
        for i, zz in enumerate((0.32, 0.44, 0.56)):
            bk = cyl(f"ecorce_{i}", (0, 0, zz), 0.19 * s, 0.05, (0.36, 0.28, 0.18), scale=(1.18, 1.1, 1.0))
            vgroup(bk, "thorax")
            parts.append(bk)
    if sp.get("lantern"):
        pole = cyl("perche_lanterne", (0.42 * s, 0.02, 0.55), 0.018, 0.9, (0.4, 0.3, 0.2),
                   rot=(0, math.radians(12), 0))
        vgroup(pole, "bras_d")
        parts.append(pole)
        lan = box("lanterne", (0.52 * s, 0.06, 0.28), (0.10, 0.10, 0.16), (0.55, 0.72, 0.42))
        vgroup(lan, "bras_d")
        parts.append(lan)
        core = sph("coeur_lanterne", (0.52 * s, 0.06, 0.28), 0.045, (0.95, 0.90, 0.45))
        vgroup(core, "bras_d")
        parts.append(core)
    if sp.get("armor"):
        for sx in (-1, 1):
            pd = sph(f"pauldron_{sx}", (0.20 * s * sx, 0, 0.64), 0.11 * s, sp["trim"], scale=(1.1, 1.0, 0.8))
            vgroup(pd, f"bras_{'g' if sx < 0 else 'd'}")
            parts.append(pd)
        helm = sph("casque", (0, -0.02, head_c[2] + 0.10), 0.27 * s, sp["cloth"], scale=(1.0, 1.0, 0.85))
        vgroup(helm, "tete")
        parts.append(helm)
        visor = box("visiere", (0, 0.20 * s, head_c[2] + 0.02), (0.34, 0.05, 0.10), sp["trim"])
        vgroup(visor, "tete")
        parts.append(visor)
    if sp.get("horns"):
        for sx in (-1, 1):
            hn = cone(f"corne_{sx}", (0.18 * s * sx, -0.04, head_c[2] + 0.26), 0.035, 0.0, 0.20, (0.75, 0.70, 0.60),
                      rot=(math.radians(-24), math.radians(10 * sx), 0))
            vgroup(hn, "tete")
            parts.append(hn)
    if sp.get("halberd"):
        shaft = cyl("hallebarde_manche", (0.40 * s, -0.04, 1.05), 0.02, 1.5, (0.42, 0.32, 0.22),
                    rot=(0, math.radians(-6), 0))
        vgroup(shaft, "bras_d")
        parts.append(shaft)
        blade = cone("hallebarde_lame", (0.46 * s, -0.04, 1.72), 0.09, 0.0, 0.26, (0.72, 0.74, 0.78),
                     rot=(0, math.radians(-6), 0))
        vgroup(blade, "bras_d")
        parts.append(blade)
    if sp.get("mask"):
        mk = sph("masque", (0, 0.20 * s, head_c[2] - 0.02), 0.24 * s, sp["trim"], scale=(0.9, 0.55, 1.0))
        vgroup(mk, "tete")
        parts.append(mk)
        crack = box("fissure", (0.05 * s, 0.30 * s, head_c[2] + 0.05), (0.012, 0.01, 0.22), (0.4, 0.4, 0.45),
                    rot=(0, 0, math.radians(14)))
        vgroup(crack, "tete")
        parts.append(crack)
        brim = cone("chapeau_large", (0, -0.02, head_c[2] + 0.24), 0.34 * s, 0.10 * s, 0.22 * s, (0.35, 0.40, 0.50))
        vgroup(brim, "tete")
        parts.append(brim)
    if sp.get("pack"):
        pk = box("hotte", (0, -0.20 * s, 0.52), (0.30 * s, 0.16, 0.44), (0.48, 0.38, 0.26),
                 rot=(math.radians(10), 0, 0))
        vgroup(pk, "thorax")
        parts.append(pk)
    if sp.get("banner"):
        pole = cyl("etendard_manche", (-0.40 * s, 0.02, 0.90), 0.018, 1.5, (0.42, 0.32, 0.22),
                   rot=(0, math.radians(6), 0))
        vgroup(pole, "bras_g")
        parts.append(pole)
        flag = box("etendard_tissu", (-0.40 * s, 0.10, 1.32), (0.02, 0.26, 0.42), sp["trim"])
        vgroup(flag, "bras_g")
        parts.append(flag)
    if sp.get("ember_hair"):
        for i, (dx, dz) in enumerate([(-0.16, 0.20), (0.0, 0.26), (0.16, 0.20)]):
            em = cone(f"meche_braise_{i}", (dx, -0.10, head_c[2] + dz), 0.03, 0.0, 0.16, sp["trim"],
                      rot=(math.radians(-30), 0, 0))
            vgroup(em, "tete")
            parts.append(em)
    if sp.get("apron"):
        ap = box("tablier", (0, 0.13 * s, 0.40), (0.30 * s, 0.03, 0.42), (0.55, 0.48, 0.40))
        vgroup(ap, "thorax")
        parts.append(ap)
    if sp.get("hammer"):
        ha = cyl("marteau_manche", (0.42 * s, -0.02, 0.78), 0.022, 0.9, (0.45, 0.33, 0.22),
                 rot=(0, math.radians(-70), 0))
        vgroup(ha, "bras_d")
        parts.append(ha)
        hd = box("marteau_tete", (0.62 * s, -0.02, 0.95), (0.16, 0.12, 0.12), (0.55, 0.56, 0.60))
        vgroup(hd, "bras_d")
        parts.append(hd)
    if sp.get("bands"):
        for nm in ("g", "d"):
            bd = cyl(f"bracelet_{nm}", (0.30 * s * (1 if nm == "d" else -1), 0.03, 0.40), 0.062, 0.05, sp["trim"])
            vgroup(bd, f"bras_{nm}")
            parts.append(bd)
    if sp.get("scarf"):
        sc2 = sph("foulard", (0, 0.02, 0.66), 0.16 * s, sp["trim"], scale=(1.2, 0.9, 0.55))
        vgroup(sc2, "thorax")
        parts.append(sc2)
    if sp.get("daggers"):
        for nm in ("g", "d"):
            dg = cone(f"dague_{nm}", (0.30 * s * (1 if nm == "d" else -1), -0.06, 0.30), 0.02, 0.0, 0.16,
                      (0.75, 0.76, 0.80), rot=(math.radians(140), 0, 0))
            vgroup(dg, f"bras_{nm}")
            parts.append(dg)
    if sp.get("blindfold"):
        bf = cyl("bandeau", (0, 0.01, head_c[2] + 0.02), 0.245 * s, 0.05, (0.30, 0.28, 0.26), scale=(1.0, 0.95, 1.0))
        vgroup(bf, "tete")
        parts.append(bf)
    if sp.get("smoke_staff"):
        stf = cyl("baton_fumoir", (-0.40 * s, 0.0, 0.82), 0.02, 1.4, (0.42, 0.32, 0.22),
                  rot=(0, math.radians(5), 0))
        vgroup(stf, "bras_g")
        parts.append(stf)
        bowl = sph("coupelle", (-0.44 * s, 0.02, 1.48), 0.06, sp["trim"], scale=(1.0, 1.0, 0.6))
        vgroup(bowl, "bras_g")
        parts.append(bowl)
    if sp.get("shawl"):
        sh3 = cone("chale", (0, -0.01, 0.60), 0.26 * s, 0.20 * s, 0.20 * s, sp["trim"])
        vgroup(sh3, "thorax")
        parts.append(sh3)
    if sp.get("cane"):
        cn = cyl("canne", (0.34 * s, 0.04, 0.34), 0.02, 0.68, (0.40, 0.30, 0.22),
                 rot=(0, math.radians(4), 0))
        vgroup(cn, "bras_d")
        parts.append(cn)
        knob = sph("pommeau", (0.37 * s, 0.04, 0.68), 0.045, sp["trim"])
        vgroup(knob, "bras_d")
        parts.append(knob)
    if sp.get("hunched"):
        for p in parts:
            if p.name in ("tete", "cheveux", "frange") or p.name.startswith(("oeil", "bouche", "capuche",
                    "lorgnon", "pont_", "masque", "fissure", "chapeau", "casque", "visiere", "corne",
                    "bandeau", "barbe", "tresse", "pointe_", "feuille", "meche_")):
                p.location.x += 0.06
    return parts


# ── Armature + animations ─────────────────────────────────────────────────────────────────────
BONES = {
    "base": ((0, 0, 0.0), (0, 0, 0.30)),
    "thorax": ((0, 0, 0.30), (0, 0, 0.68)),
    "tete": ((0, 0, 0.68), (0, 0, 1.05)),
    "bras_g": ((-0.19, 0, 0.60), (-0.30, 0.02, 0.30)),
    "bras_d": ((0.19, 0, 0.60), (0.30, 0.02, 0.30)),
}


def make_armature():
    ad = bpy.data.armatures.new("rig")
    arm = bpy.data.objects.new("rig", ad)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ad.edit_bones
    for nm, (h, t) in BONES.items():
        b = eb.new(nm)
        b.head, b.tail = h, t
    eb["thorax"].parent = eb["base"]
    eb["tete"].parent = eb["thorax"]
    eb["bras_g"].parent = eb["thorax"]
    eb["bras_d"].parent = eb["thorax"]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def animate(arm, sp):
    scene = bpy.context.scene
    scene.render.fps = 24

    def action(name, dur, frames):
        a = bpy.data.actions.new(name)
        arm.animation_data_create()
        arm.animation_data.action = a
        for pb in arm.pose.bones:
            pb.rotation_mode = "XYZ"
        for bone, ch, vals in frames:
            pb = arm.pose.bones[bone]
            pb.rotation_euler = [0, 0, 0]
            pb.location = [0, 0, 0]
            for f, v in ((1, vals[0]), (1 + dur * 12, vals[1]), (1 + dur * 24, vals[0])):
                if ch == 4:
                    pb.location = [0, 0, v]
                    pb.keyframe_insert("location", frame=f)
                else:
                    pb.rotation_euler[ch] = v
                    pb.keyframe_insert("rotation_euler", frame=f)
            pb.rotation_euler = [0, 0, 0]
            pb.location = [0, 0, 0]
        a.frame_range = (1, 1 + dur * 24)
        return a

    idle = action("Idle", 4.0, [
        ("thorax", 0, (0.0, math.radians(2.0))),
        ("thorax", 4, (0.0, 0.02)),
        ("tete", 2, (0.0, math.radians(3.0))),
        ("bras_g", 2, (0.0, math.radians(-4.0))),
        ("bras_d", 2, (0.0, math.radians(4.0))),
    ])
    talk = action("Talk", 1.2, [
        ("tete", 0, (math.radians(-4.0), math.radians(4.0))),
        ("thorax", 2, (0.0, math.radians(-2.5))),
        ("bras_g", 2, (math.radians(-6.0), math.radians(6.0))),
        ("bras_d", 2, (math.radians(6.0), math.radians(-6.0))),
    ])
    return idle, talk


# ── Texture : cuisson des aplats ──────────────────────────────────────────────────────────────
def bake_texture(obj, path):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.03)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("albedo", 1024, 1024)
    for slot in obj.material_slots:
        m = slot.material
        nt = m.node_tree
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.select = True
        m.node_tree.nodes.active = n
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    try:
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_clear=True,
                            width=1024, height=1024, margin=8)
    except RuntimeError as e:
        print("cuisson impossible :", e)
        return None
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    # l'unique matériau garde sa couleur via la texture : brancher l'image sur tous les matériaux
    for slot in obj.material_slots:
        m = slot.material
        nt = m.node_tree
        tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
        bsdf = nt.nodes.get("Principled BSDF")
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return img


# ── Rendu de prévisualisation ─────────────────────────────────────────────────────────────────
def render_previews(outdir, npc_id, obj):
    os.makedirs(outdir, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.render.resolution_x = 640
    sc.render.resolution_y = 640
    cam = bpy.data.cameras.new("cam")
    cam_o = bpy.data.objects.new("cam", cam)
    bpy.context.collection.objects.link(cam_o)
    sc.camera = cam_o
    sun = bpy.data.lights.new("soleil", "SUN")
    sun.energy = 3.0
    sun_o = bpy.data.objects.new("soleil", sun)
    sun_o.rotation_euler = (math.radians(50), 0, math.radians(-30))
    bpy.context.collection.objects.link(sun_o)
    # sol léger
    ground = bpy.data.objects.new("sol", bpy.data.meshes.new("sol"))
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, radius=1.2, segments=32)
    bm.to_mesh(ground.data)
    bm.free()
    bpy.context.collection.objects.link(ground)
    gmat = mat("m_sol", (0.35, 0.42, 0.33))
    ground.data.materials.append(gmat)
    top = obj.location.z + 1.75
    for tag, az in (("face", math.radians(90)), ("trois_quarts", math.radians(90 + 40))):
        cam_o.location = (top * math.cos(az) * 1.55, top * math.sin(az) * 1.55, top * 0.82)
        direction = cam_o.location - obj.location
        cam_o.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
        sc.render.filepath = os.path.join(outdir, f"{npc_id}_{tag}.png")
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam_o, do_unlink=True)
    bpy.data.objects.remove(sun_o, do_unlink=True)
    bpy.data.objects.remove(ground, do_unlink=True)


# ── Construction complète ─────────────────────────────────────────────────────────────────────
def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def build_one(sp, out, blend_dir, previews):
    clear()
    parts = build_npc(sp)
    for p in parts:
        p.select_set(True)
    mesh = join(parts)
    mesh.name = "pnj_" + sp["id"]
    arm = make_armature()
    mesh.parent = arm
    mod = mesh.modifiers.new("Arm", "ARMATURE")
    mod.object = arm
    animate(arm, sp)
    tris = tri_count(mesh)
    if tris > TRI_CAP:
        raise SystemExit(f"{sp['id']} : {tris} triangles > {TRI_CAP}")
    os.makedirs(out, exist_ok=True)
    os.makedirs(blend_dir, exist_ok=True)
    glb = os.path.abspath(os.path.join(out, f"{sp['id']}.glb"))
    blend = os.path.abspath(os.path.join(blend_dir, f"{sp['id']}.blend"))
    bake_texture(mesh, os.path.abspath(os.path.join(out, f"{sp['id']}_albedo.png")))
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_animations=True,
                              export_yup=True, export_apply=True)
    render_previews(previews, sp["id"], mesh)
    print(f"{sp['id']} : {tris} triangles · {blend} · {glb}")
    return tris


def main():
    only = ARG("--only", "")
    total = {}
    for sp in SPECS:
        if sp.get("skip"):
            continue
        if only and sp["id"] != only:
            continue
        total[sp["id"]] = build_one(sp, ARG_OUT, ARG_BLEND, ARG_PREVIEWS)
    print("TOTAUX :", total)


ARG_OUT = ARG("--out", "assets/npcs3d")
ARG_BLEND = ARG("--blend", "tools/blends")
ARG_PREVIEWS = ARG("--previews", "tools/previews")

main()
