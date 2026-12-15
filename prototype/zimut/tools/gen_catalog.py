#!/usr/bin/env python3
"""gen_catalog.py — étoffe le catalogue d'équipement (V561).

  • Casque, Armure, Gants, Bottes : trois MATIÈRES à chaque tranche de niveau
    (1, 12, 23 … 100) — Fer (défense, vitalité, force : Tank, Artificier, Champion, Magnétiseur),
    Cuir (agilité, force : Assassin, Chasseur ; cuir sylvestre : Sylvain, Invocateur),
    Tissu (intelligence, sagesse : Mage, Heal, Druide, Géomancien).
  • Bagues, colliers, boucles, capes, boucliers : plusieurs objets par tranche,
    orientés guerrier / rôdeur / arcane.
  • Familles d'armes (épées, haches, arcs, bâtons) prolongées jusqu'au niveau 100.
  • Colonne « Matière » (fer, cuir, tissu ou -) ajoutée à stuff.txt.
  • Une recette de forge pour chaque objet du catalogue (craft.txt).
  • Corrige les types : « Collier … » → Collier, « Amulette … » → Amulette,
    « Bague/Anneau … » → Bague ; la ligne mal formée de l'Armure sacrée.

Les statistiques sont des valeurs de BASE (rareté Commune) ; la rareté (tirée au butin
ou choisie à la forge) les multiplie et ajoute des bonus (ItemRules.apply_rarity).

Usage (depuis prototype/zimut) : python3 tools/gen_catalog.py
Idempotent : les objets générés sont reconnus par leur nom et ne sont pas dupliqués.
"""
import csv
import io
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STUFF = os.path.join(ROOT, "data", "stuff.txt")
CRAFT = os.path.join(ROOT, "data", "craft.txt")
TRANCHES = [1, 12, 23, 34, 45, 56, 67, 78, 89, 100]
STATS = ["force", "intelligence", "agility", "wisdom", "vita", "defense"]

# Poids de budget par type (budget = (3 + 0.55 × niveau) × poids ; la vitalité compte pour 1/3)
WEIGHT = {"Armure": 1.5, "Casque": 1.3, "Bottes": 1.3, "Gants": 1.0, "Bague": 0.85, "Collier": 0.9,
          "Amulette": 0.9, "Boucle d'oreille": 0.85, "Cape": 0.95, "Bouclier": 1.2,
          "Épée (1 main)": 1.0, "Épée (2 mains)": 1.3, "Hache (1 main)": 1.0, "Hache (2 mains)": 1.3,
          "Arc": 1.05, "Bâton (1 main)": 1.0, "Bâton (2 mains)": 1.3}

# Répartition du budget
PROFILE = {
    "fer":    {"defense": .38, "vita": .32, "force": .20, "intelligence": .10},
    "cuir_sylvestre": {"agility": .40, "intelligence": .30, "wisdom": .10, "vita": .10, "defense": .10},
    "cuir":   {"agility": .40, "force": .30, "vita": .15, "defense": .15},
    "tissu":  {"intelligence": .40, "wisdom": .35, "vita": .15, "defense": .10},
    "epee":   {"force": .55, "agility": .25, "defense": .10, "vita": .10},
    "hache":  {"force": .70, "vita": .15, "defense": .15},
    "arc":    {"agility": .50, "force": .35, "wisdom": .15},
    "baton":  {"intelligence": .60, "wisdom": .30, "vita": .10},
    "egide":  {"defense": .45, "intelligence": .25, "wisdom": .20, "vita": .10},
}
# Orientation des accessoires -> profil
ORIENT = {"guerrier": "fer", "rodeur": "cuir", "arcane": "tissu"}

SUFFIX = {
    "guerrier": ["du conscrit", "du soldat", "du vétéran", "du gardien", "du chevalier", "du croisé",
                 "du champion", "du seigneur de guerre", "du colosse d'airain", "du conquérant"],
    "rodeur": ["du braconnier", "du pisteur", "du rôdeur", "du traqueur nocturne", "du loup gris",
               "du basilic", "de l'ombre", "de la manticore", "du dragon noir", "du chasseur céleste"],
    "sylvestre": ["de la clairière", "du bosquet", "des ronces", "de l'esprit-loup", "du sous-bois",
                  "de l'esprit ancien", "de la sylve profonde", "de la meute spectrale", "du grand chêne", "de l'âme sylvestre"],
    "arcane": ["de l'apprenti", "du novice", "de l'adepte", "de l'enchanteur", "de l'arcaniste",
               "de la lune", "de l'astre", "du grand sage", "des cieux", "de l'éther"],
}
# Pièces d'armure : (type, nom) par matière
ARMOR = {
    "Casque": {"fer": "Heaume", "cuir": "Capuche", "tissu": "Coiffe"},
    "Armure": {"fer": "Cuirasse", "cuir": "Brigandine", "tissu": "Robe"},
    "Gants":  {"fer": "Gantelets", "cuir": "Gants", "tissu": "Mitaines"},
    "Bottes": {"fer": "Solerets", "cuir": "Bottes", "tissu": "Sandales"},
}
MAT_ORIENT = {"fer": "guerrier", "cuir": "rodeur", "tissu": "arcane"}
# V561 : second cuir (Agilité + Intelligence) pour le Sylvain et l'Invocateur
ARMOR_SYLVESTRE = {"Casque": "Chaperon", "Armure": "Tunique", "Gants": "Manchettes", "Bottes": "Mocassins"}
# Accessoires : (type, nom de base, orientation)
ACCESS = [
    ("Bague", "Chevalière", "guerrier"), ("Bague", "Anneau", "rodeur"), ("Bague", "Bague", "arcane"),
    ("Collier", "Torque", "guerrier"), ("Collier", "Pendentif", "rodeur"), ("Amulette", "Amulette", "arcane"),
    ("Boucle d'oreille", "Clou d'oreille", "rodeur"), ("Boucle d'oreille", "Pendant d'oreille", "arcane"),
    ("Cape", "Manteau", "guerrier"), ("Cape", "Cape", "rodeur"), ("Cape", "Étole", "arcane"),
    ("Bouclier", "Pavois", "guerrier"), ("Bouclier", "Égide", "arcane"),
]
# Familles d'armes prolongées de 45 à 100
WEAPONS = {
    ("Épée (1 main)", "epee"): ["Épée du croisé", "Épée lunaire", "Épée du jarl", "Épée du dragon", "Épée du paladin", "Épée céleste"],
    ("Épée (2 mains)", "epee"): ["Espadon du croisé", "Espadon lunaire", "Espadon du jarl", "Espadon du dragon", "Espadon du paladin", "Espadon céleste"],
    ("Hache (1 main)", "hache"): ["Hache de l'ours", "Hache du croisé", "Hache du jarl", "Hache du dragon", "Hache du conquérant", "Hache céleste"],
    ("Hache (2 mains)", "hache"): ["Hache d'armes de l'ours", "Hache d'armes du croisé", "Hache d'armes du jarl", "Hache d'armes du dragon", "Hache d'armes du conquérant", "Hache d'armes céleste"],
    ("Arc", "arc"): ["Arc du faucon", "Arc elfique", "Arc de l'aube", "Arc du tonnerre", "Arc du dragon", "Arc céleste"],
    ("Bâton (1 main)", "baton"): ["Bâton lunaire", "Bâton de l'oracle", "Bâton du sorcier noir", "Bâton des étoiles", "Bâton du phénix", "Bâton de l'éther"],
    ("Bâton (2 mains)", "baton"): ["Grand bâton du druide", "Grand bâton lunaire", "Grand bâton de l'oracle", "Grand bâton des tempêtes", "Grand bâton du phénix", "Grand bâton de l'éternité"],
}

# Matière des pièces d'armure existantes
EXISTING_MAT = {
    "Armure en cuir": "cuir", "Armure en fer": "fer", "Armure du tank": "fer", "Armure du chasseur": "cuir",
    "Armure magique": "tissu", "Armure de lumière": "fer", "Armure runique": "fer", "Armure légendaire": "fer",
    "Armure sacrée": "tissu", "Armure ultime": "fer",
    "Bottes du vagabond": "cuir", "Bottes en cuir": "cuir", "Bottes du chasseur": "cuir", "Bottes du skirmisseur": "cuir",
    "Bottes du traqueur": "cuir", "Bottes magiques": "tissu", "Bottes de lumière": "tissu", "Bottes du predateur": "cuir",
    "Bottes du vent": "cuir", "Bottes runiques": "fer", "Bottes légendaires": "fer", "Bottes sacrées": "tissu",
    "Bottes ultimes": "fer", "Bottes de vitesse": "cuir",
    "Casque en cuir": "cuir", "Chapeau de paille": "tissu", "Casque en fer": "fer", "Chapeau de milicien": "tissu",
    "Casque du guerrier": "fer", "Chapeau de capitaine": "tissu", "Chapeau de sorcier": "tissu", "Chapeau du mage": "tissu",
    "Casque du chasseur": "cuir", "Casque runique": "fer", "Casque du roi": "fer", "Casque de lumière": "fer",
    "Casque noir": "fer", "Casque légendaire": "fer",
    "Gants de toile": "tissu", "Gants de mailles": "fer", "Gants en cuir bouilli": "cuir", "Gants en ecailles": "fer",
}

# Objets existants dont les statistiques contredisaient leur matière (Force, Int, Agi, Sag, Vita, Déf)
STAT_FIX = {
    "Bottes du vent": [3, 0, 10, 3, 0, 5],
    "Bottes de vitesse": [5, 5, 35, 20, 20, 20],
    "Casque du chasseur": [5, 0, 15, 5, 5, 5],
    "Gants de toile": [0, 1, 0, 1, 2, 1],
}

# Ressources de forge par matière / profil : (principale, secondaire)
RES = {"fer": ("Fer", "Cuir"), "cuir": ("Cuir", "Fer"), "tissu": ("Bois", "Magie"),
       "epee": ("Fer", "Cuir"), "hache": ("Fer", "Bois"), "arc": ("Bois", "Cuir"), "baton": ("Bois", "Magie"),
       "egide": ("Fer", "Magie")}
ACCESS_RES = {"guerrier": ("Fer", "Cuir"), "rodeur": ("Cuir", "Venin"), "arcane": ("Magie", "Bois")}


def budget(level, typ):
    return (3.0 + 0.55 * level) * WEIGHT.get(typ, 1.0)


def make_stats(level, typ, profile):
    b = budget(level, typ)
    out = {k: 0 for k in STATS}
    for k, share in PROFILE[profile].items():
        v = b * share * (3.0 if k == "vita" else 1.0)
        out[k] = max(1, int(round(v)))
    return out


def effect_for(typ, profile, level):
    if profile == "tissu" and typ in ("Casque", "Armure") and level >= 45:
        return "Résistance magie +%d%%" % (5 if level < 78 else 10)
    if profile == "cuir" and typ == "Armure" and level >= 56:
        return "Critique +%d%%" % (5 if level < 89 else 8)
    if profile == "fer" and typ == "Armure" and level >= 67:
        return "Résistance magie +%d%%" % (5 if level < 89 else 8)
    if profile == "cuir_sylvestre" and typ == "Armure" and level >= 56:
        return "Dégâts magiques +%d%%" % (5 if level < 89 else 8)
    if profile == "egide" and level >= 45:
        return "Résistance magie +%d%%" % (10 if level < 78 else 15)
    if profile == "baton" and level >= 67:
        return "Dégâts magiques +%d%%" % (10 if level < 89 else 15)
    if profile == "hache" and level >= 78:
        return "Vol de vie (5% des dégâts)"
    if profile == "arc" and level >= 78:
        return "Critique +10%"
    return "-"


def recipe_cost(level, main, second, extra=True):
    q = int(round((8 + level * 0.55) / 5.0)) * 5
    q = max(5, q)
    out = [(main, q), (second, max(2, q // 4))]
    if extra and level >= 45:
        third = "Magie" if main != "Magie" and second != "Magie" else ("Venin" if level >= 78 else "Cuir")
        if third not in (main, second):
            out.append((third, max(2, q // 6)))
    gold = 0 if level <= 1 else int(round(level * 11 / 10.0)) * 10
    return out, gold


def _pts(vals):
    return sum(v / 3.0 if k == "vita" else v for k, v in vals.items())


def _rescale(r):
    """Objet existant trop faible pour son niveau : remonté au budget, proportions gardées."""
    typ = r[0]
    w = WEIGHT.get(typ, 1.0 if typ not in ("Accessoire",) else 0.85)
    if typ.startswith("Arme"):
        w = 1.3 if "2 mains" in typ else 1.0
    lv = int(r[2]) if r[2].isdigit() else 1
    vals = {k: int(r[3 + i]) if r[3 + i].lstrip("-").isdigit() else 0 for i, k in enumerate(STATS)}
    pts = _pts(vals)
    b = (3.0 + 0.55 * lv) * w
    if pts <= 0 or pts >= 0.8 * b:
        return
    f = b / pts
    for i, k in enumerate(STATS):
        if vals[k] > 0:
            r[3 + i] = str(max(vals[k], int(round(vals[k] * f))))


def read_rows(path):
    with open(path, encoding="utf-8") as f:
        rows = list(csv.reader(f))
    return rows[0], [r for r in rows[1:] if r and any(c.strip() for c in r)]


def retype(typ, name):
    if typ == "Accessoire":
        n = name.lower()
        if n.startswith("collier"):
            return "Collier"
        if n.startswith("amulette"):
            return "Amulette"
        if n.startswith("bague") or n.startswith("anneau"):
            return "Bague"
    return typ


def main():
    head, stuff = read_rows(STUFF)
    _, craft = read_rows(CRAFT)
    # ── stuff.txt : normalisation des lignes existantes
    out = []
    names = set()
    for r in stuff:
        r = [c.strip() for c in r]
        if r[1] == "Armure sacrée" and len(r) == 11 and r[9] == "35":
            r = r[:9] + [r[10]]
        r = r[:10] + [""] * (10 - len(r[:10]))
        r[0] = retype(r[0], r[1])
        mat = EXISTING_MAT.get(r[1], "-")
        if r[1] in STAT_FIX:
            r[3:9] = [str(v) for v in STAT_FIX[r[1]]]
        _rescale(r)
        out.append(r[:10] + [mat])
        names.add(r[1])
    gen = []

    def add(typ, name, level, profile, mat="-"):
        if name in names:
            return
        st = make_stats(level, typ, profile)
        row = [typ, name, str(level)] + [str(st[k]) for k in STATS] + [effect_for(typ, profile, level), mat]
        gen.append(row)
        names.add(name)

    for typ, by_mat in ARMOR.items():
        for mat, noun in by_mat.items():
            for i, lv in enumerate(TRANCHES):
                add(typ, "%s %s" % (noun, SUFFIX[MAT_ORIENT[mat]][i]), lv, mat, mat)
    for typ, noun in ARMOR_SYLVESTRE.items():
        for i, lv in enumerate(TRANCHES):
            add(typ, "%s %s" % (noun, SUFFIX["sylvestre"][i]), lv, "cuir_sylvestre", "cuir")
    for typ, noun, orient in ACCESS:
        prof = ORIENT[orient] if not (typ == "Bouclier" and orient == "arcane") else "egide"
        for i, lv in enumerate(TRANCHES):
            add(typ, "%s %s" % (noun, SUFFIX[orient][i]), lv, prof)
    for (typ, prof), lst in WEAPONS.items():
        for name, lv in zip(lst, TRANCHES[4:]):
            add(typ, name, lv, prof)
    all_rows = out + gen
    with open(STUFF, "w", encoding="utf-8", newline="") as f:
        f.write(",".join(head[:10] + ["Matière"]) + "\n")
        for r in all_rows:
            f.write(",".join(r) + "\n")

    # ── craft.txt : retypage + une recette par objet du catalogue
    chead = "Type,Nom,Niveau requis,Ressource 1,Quantité 1,Ressource 2,Quantité 2,Ressource 3,Quantité 3,Coût or"
    crows = []
    have = set()
    for r in craft:
        r = [c.strip() for c in r] + [""] * 10
        r = r[:10]
        r[0] = retype(r[0], r[1])
        crows.append(r)
        have.add(r[1])
    cat_by_name = {r[1]: r for r in all_rows}
    for r in all_rows:
        typ, name, lv, mat = r[0], r[1], int(r[2]), r[10]
        if name in have:
            continue
        prof = mat if mat in RES else None
        if prof is None:
            for (wt, wp), lst in WEAPONS.items():
                if wt == typ:
                    prof = wp
            if typ == "Bouclier":
                prof = "egide" if name.startswith("Égide") else "fer"
        if prof is None:
            # accessoires : orientation d'après le nom
            orient = "guerrier"
            for o, suf in SUFFIX.items():
                if any(name.endswith(s) for s in suf):
                    orient = o
            main_r, sec = ACCESS_RES[orient]
        else:
            main_r, sec = RES.get(prof, ("Fer", "Cuir"))
            if any(name.startswith(n + " ") for n in ARMOR_SYLVESTRE.values()):
                main_r, sec = "Cuir", "Bois"
        cost, gold = recipe_cost(lv, main_r, sec)
        cells = []
        for k, q in cost:
            cells += [k, str(q)]
        cells += [""] * (6 - len(cells))
        crows.append([typ, name, str(lv)] + cells + [str(gold) if gold else ""])
        have.add(name)
    order = {t: i for i, t in enumerate(["Arme (1 main)", "Arme (2 mains)", "Épée (1 main)", "Épée (2 mains)",
                                          "Hache (1 main)", "Hache (2 mains)", "Arc", "Bâton (1 main)", "Bâton (2 mains)",
                                          "Bouclier", "Casque", "Armure", "Gants", "Bottes", "Cape", "Bague", "Collier",
                                          "Amulette", "Boucle d'oreille", "Accessoire"])}
    crows.sort(key=lambda r: (order.get(r[0], 99), int(r[2]) if r[2].isdigit() else 0, r[1]))
    with open(CRAFT, "w", encoding="utf-8", newline="") as f:
        f.write(chead + "\n")
        for r in crows:
            f.write(",".join(r) + "\n")
    print("catalogue : %d objets (%d ajoutés) · recettes : %d" % (len(all_rows), len(gen), len(crows)))


if __name__ == "__main__":
    main()
