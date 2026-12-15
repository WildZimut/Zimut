#!/usr/bin/env python3
"""rig_heros_bpy.py — squelette et poids automatiques pour un héros chibi en pose en T (V562).

Les modèles générés (image → 3D) arrivent sans squelette. Ce script (Blender en module Python : pip install bpy)
  1. repère sur le maillage la hauteur des hanches, des genoux, des épaules, du cou et l'axe des bras ;
  2. crée un squelette aux noms des autres héros (base, thorax, cou, tete, bras/avantbras/main.l|r,
     cuisse/tibia/pied.l|r), axe Z de chaque os tourné vers l'avant (mêmes conventions que les rigs Blender de Charlie :
     bras.l z− = bras abaissé, cuisse x+ = jambe vers l'avant) ;
  3. pose des poids par zones avec des fondus aux articulations (plus fiable que la « chaleur » de Blender sur ces
     maillages générés, souvent non fermés) ;
  4. exporte un .glb riggé, à animer ensuite avec tools/anim_heros_blender.gd.

Usage : python3 tools/rig_heros_bpy.py <entrée.glb> <sortie.glb>
Repère : glTF (Y en haut, le héros regarde +Z, sa gauche est en +X), hauteur ≈ 1,8.
"""
import sys
import numpy as np
import bpy
from mathutils import Vector


def g2b(p):
    """glTF (x, y, z) -> Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def landmarks(P):
    y = P[:, 1]
    H = float(y.max())
    # entrejambe : plus bas niveau où il y a de la matière au centre (|x| < 0.03)
    crotch = None
    for yy in np.arange(0.05 * H, 0.5 * H, 0.01 * H):
        s = P[(y >= yy) & (y < yy + 0.02 * H)]
        if len(s) and (np.abs(s[:, 0]) < 0.03 * H / 1.8).sum() > 3:
            crotch = yy
            break
    crotch = crotch if crotch is not None else 0.24 * H
    # bras : tranches où la largeur dépasse nettement le torse
    torso_w = np.percentile(np.abs(P[(y > crotch + 0.1 * H) & (y < crotch + 0.2 * H)][:, 0]), 98)
    wide = P[np.abs(P[:, 0]) > torso_w * 1.9]
    arm_y = float(np.median(wide[:, 1]))
    arm_z = float(np.median(wide[:, 2]))
    reach = float(np.abs(P[:, 0]).max())
    # bout des mains : première tranche vide en partant de l'épaule (une lame d'épée n'a presque pas de sommets
    # et ne compte pas : elle suit la main)
    hand_end = float(np.abs(wide[:, 0]).min())
    xs = np.abs(wide[:, 0])
    step = 0.012 * H
    xx = hand_end
    while xx < reach:
        if ((xs >= xx) & (xs < xx + step)).sum() < 12:
            break
        xx += step
    hand_end = xx
    arm_lo = float(np.percentile(wide[:, 1], 3))
    arm_hi = float(np.percentile(wide[:, 1], 97))
    # torse au niveau des bras (sous l'aisselle) : largeur du torse juste sous les bras
    s = P[(y > arm_lo - 0.08 * H) & (y < arm_lo - 0.02 * H)]
    sh_x = float(np.percentile(np.abs(s[:, 0]), 95)) if len(s) else torso_w
    # cou : tranche la plus étroite entre le haut des bras et 80 % de la hauteur
    best, neck = 9.9, arm_hi
    for yy in np.arange(arm_lo, 0.85 * H, 0.01 * H):
        s = P[(y >= yy) & (y < yy + 0.02 * H) & (np.abs(P[:, 0]) < sh_x * 1.6)]
        if len(s) > 10:
            w = np.percentile(np.abs(s[:, 0]), 95)
            if w < best - 1e-4 and yy > arm_y:
                best, neck = w, yy
    legs = P[(y < crotch - 0.02 * H) & (y > 0.3 * crotch)]
    leg_x = float(np.median(np.abs(legs[:, 0]))) if len(legs) else 0.12 * H / 1.8
    return {
        "H": H, "crotch": crotch, "hip": crotch + 0.04 * H, "knee": crotch * 0.52, "ankle": crotch * 0.16,
        "leg_x": leg_x, "arm_y": arm_y, "arm_z": arm_z, "arm_lo": arm_lo, "arm_hi": arm_hi,
        "sh_x": sh_x, "neck": max(neck, arm_hi * 0.98), "hand_end": hand_end, "reach": reach,
    }


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def weights(P, L):
    """Poids par zones (glTF) : dict os -> tableau de poids par sommet."""
    n = len(P)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    H = L["H"]
    W = {}
    sx = L["sh_x"]
    span = L["hand_end"] - sx
    elbow = sx + 0.42 * span
    wrist = sx + 0.80 * span
    b = 0.035 * H
    # bras (|x| au-delà de l'épaule, dans la bande des bras)
    band = (y > L["arm_lo"] - 0.05 * H) & (y < L["arm_hi"] + 0.03 * H)
    arm_w = smooth((np.abs(x) - (sx - b)) / (2 * b)) * band
    up = 1 - smooth((np.abs(x) - (elbow - b)) / (2 * b))
    hand = smooth((np.abs(x) - (wrist - b)) / (2 * b))
    fore = 1 - up - hand
    for side, sg in (("l", 1.0), ("r", -1.0)):
        m = (x * sg > 0)
        W["bras." + side] = arm_w * up * m
        W["avantbras." + side] = arm_w * np.clip(fore, 0, 1) * m
        W["main." + side] = arm_w * hand * m
    body = 1 - arm_w
    # jambes
    hip, knee, ankle = L["hip"], L["knee"], L["ankle"]
    leg_w = (1 - smooth((y - (L["crotch"] - b)) / (2.5 * b))) * body
    thigh = smooth((y - (knee - b)) / (2 * b))
    foot = 1 - smooth((y - (ankle - b)) / (2 * b))
    shin = 1 - thigh - foot
    for side, sg in (("l", 1.0), ("r", -1.0)):
        m = (x * sg > 0).astype(float)
        W["cuisse." + side] = leg_w * thigh * m
        W["tibia." + side] = leg_w * np.clip(shin, 0, 1) * m
        W["pied." + side] = leg_w * foot * m
    trunk = body * (1 - leg_w)
    head = smooth((y - (L["neck"] - b)) / (2 * b))
    waist = L["crotch"] + 0.25 * (L["arm_y"] - L["crotch"])
    chest = smooth((y - (waist - b)) / (3 * b))
    W["tete"] = trunk * head
    W["thorax"] = trunk * (1 - head) * chest
    W["base"] = trunk * (1 - head) * (1 - chest)
    tot = sum(W.values())
    tot[tot < 1e-6] = 1.0
    for k in W:
        W[k] = W[k] / tot
    return W, {"elbow": elbow, "wrist": wrist}


def main(src, dst):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    mesh_obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    me = mesh_obj.data
    mw = mesh_obj.matrix_world
    PB = np.array([tuple(mw @ v.co) for v in me.vertices])
    P = np.stack([PB[:, 0], PB[:, 2], -PB[:, 1]], axis=1)   # Blender -> glTF
    L = landmarks(P)
    W, J = weights(P, L)
    print("repères :", {k: round(v, 3) for k, v in {**L, **J}.items()})

    arm = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    front = Vector((0, -1, 0))   # avant du héros dans Blender (glTF +Z)
    H = L["H"]

    def bone(name, h, t, parent=None, connect=False):
        b = eb.new(name)
        b.head = g2b(h)
        b.tail = g2b(t)
        b.align_roll(front)
        if parent is not None:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    hip, ay, az = L["hip"], L["arm_y"], L["arm_z"]
    bone("base", (0, hip, 0), (0, hip + 0.06 * H, 0))
    bone("thorax", (0, hip + 0.06 * H, 0), (0, L["neck"], 0), "base", True)
    bone("cou", (0, L["neck"], 0), (0, L["neck"] + 0.04 * H, 0), "thorax", True)
    bone("tete", (0, L["neck"] + 0.04 * H, 0), (0, H, 0), "cou", True)
    for side, sg in (("l", 1.0), ("r", -1.0)):
        bone("bras." + side, (sg * L["sh_x"], ay, az), (sg * J["elbow"], ay, az), "thorax")
        bone("avantbras." + side, (sg * J["elbow"], ay, az), (sg * J["wrist"], ay, az), "bras." + side, True)
        bone("main." + side, (sg * J["wrist"], ay, az), (sg * L["hand_end"], ay, az), "avantbras." + side, True)
        lx = sg * L["leg_x"]
        bone("cuisse." + side, (lx, hip, 0), (lx, L["knee"], 0.01 * H), "base")
        bone("tibia." + side, (lx, L["knee"], 0.01 * H), (lx, L["ankle"], 0), "cuisse." + side, True)
        bone("pied." + side, (lx, L["ankle"], 0), (lx, 0.01 * H, 0.06 * H), "tibia." + side, True)
    bpy.ops.object.mode_set(mode="OBJECT")

    for name, w in W.items():
        vg = mesh_obj.vertex_groups.new(name=name)
        for i in np.nonzero(w > 1e-3)[0]:
            vg.add([int(i)], float(w[i]), "REPLACE")
    mesh_obj.parent = rig
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=False, export_skins=True,
                              export_animations=False, export_yup=True)
    print("OK", dst)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(a[0], a[1])
