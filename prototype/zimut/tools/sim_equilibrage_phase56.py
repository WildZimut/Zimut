#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Simulation d'équilibrage Phase 5.6 (Zimut 2.0).

Reproduit en Python les formules lues dans le moteur GDScript à la date du commit
de la branche zimut-2.0 :
  - StatEffects.gd  : multiplicateurs de stats, résistances, critique, variance ;
  - Combat.gd       : scale_value (au moins +1 par niveau de sort), parse du texte
                      des sorts (dégâts directs, dégâts/tour, soins, contrôles) ;
  - ClassRules.gd   : capital, coûts par affinité, répartition automatique, paliers PA/PM ;
  - GameManager.gd  : ennemis (PV x3, attaque x1,5, ligne de niveau <= la plus proche),
                      difficulté Normal x1,26 / x1,26, kits des ennemis (Gobelin...) ;
  - MasteryCombat.gd: boosts d'attaque des paliers de maîtrise (conditions courantes).

Hors périmètre du modèle (annoncé dans le rapport) : voies/rangs, talents communs,
passifs, équipement, pierres, bonus de trio, terrain, esquive, projections/collisions,
familiers, zones et balises. Ce sont des budgets de référence, pas des combats runtime ;
les taux de victoire restent à confirmer par tests Godot (tests/sim_balance.gd) et sur appareil.

Usage :
  python3 tools/sim_equilibrage_phase56.py                 # rapport "avant"
  python3 tools/sim_equilibrage_phase56.py --variantes     # ajoute les variantes "après"
  python3 tools/sim_equilibrage_phase56.py --json          # sortie JSON brute
"""

import argparse
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"

SEED = 20261221
REPS = 30
CLASSES = ["Tank", "Chasseur", "Assassin", "Heal", "Mage", "Sylvain"]
LEVELS = [1, 10, 30, 60]
ENEMY_TYPE = "Gobelin"
DIFF_HP, DIFF_ATK = 1.26, 1.26          # Normal (GameSettings DIFFICULTY_*_POWER[1])
ENEMY_HP_MULT, ENEMY_ATK_MULT = 3.0, 1.5  # GameManager
SPELL_STEP = 0.06                        # Combat.SPELL_LEVEL_STEP
SPELL_POINTS_PER_LEVEL = 3               # ClassRules
SPELL_MAX_LEVEL = 10
PA_CAP, PM_CAP = 14, 6

# Conditions de maîtrise jugées "courantes" dans le scénario de référence :
# mêlée : héros au contact après avance ; distance : héros posé à 5 cases.
MELEE_CLASSES = {"Tank", "Assassin"}
CONDITIONS_MELEE = {"always", "melee", "moved_melee", "moved_two", "moved",
                    "poisoned", "controlled", "marked", "critical_hp",
                    "low_self", "stationary", "isolated_target"}
CONDITIONS_RANGED = {"always", "stationary_ranged", "long_range", "moved_ranged",
                     "moved", "marked", "controlled", "critical_hp", "low_self",
                     "stationary", "mag_grouped", "mag_far", "near_beacon",
                     "bonded_target"}


# ── Lecture des données ──────────────────────────────────────────────────────

def load_classes():
    rows = {}
    with open(DATA / "classes.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) < 10:
                continue
            rows[(p[0], int(p[1]))] = {
                "pa": int(p[2]), "pm": int(p[3]), "vita": int(p[4]),
                "force": int(p[5]), "intelligence": int(p[6]),
                "agility": int(p[7]), "wisdom": int(p[8]), "defense": int(p[9]),
            }
    return rows


def load_sorts():
    sorts = []
    with open(DATA / "sorts.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) < 8:
                continue
            sorts.append({
                "classe": p[0], "nom": p[1], "pa": int(p[2]), "pm": int(p[3]),
                "portee": int(p[4]), "effet": p[5].lower(), "niveau": int(p[6]),
                "type": p[7],
            })
    return sorts


def load_ennemis():
    rows = []
    with open(DATA / "ennemis.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) < 8:
                continue
            rows.append({
                "type": p[0], "niveau": int(p[1]), "pv": int(p[2]),
                "attaque": int(p[3]), "defense": int(p[4]),
                "pa": int(p[5]), "pm": int(p[6]),
            })
    return rows


# ── Profil d'un sort (miroir de Combat._parse_base, partie chiffrée) ─────────

def spell_profile(sp):
    t = sp["effet"]
    p = {"direct": 0, "dot_value": 0, "dot_turns": 0, "heal": 0, "regen": 0,
         "control": False, "dtype": "mag" if sp["classe"] in
         ["Mage", "Druide", "Invocateur", "Heal", "Géomancien", "Magnétiseur"] or
         "magique" in t else "phys"}
    m = re.search(r"(\d+) dégâts(?!/)", t)
    p["direct"] = int(m.group(1)) if m else 0
    m = re.search(r"(\d+) dégâts/tour", t)
    if m:
        p["dot_value"] = int(m.group(1))
        after = t[t.find("dégâts/tour"):]
        mt = re.search(r"(\d+) tours?", after)
        p["dot_turns"] = int(mt.group(1)) if mt else 2
    mh = re.search(r"restaure (\d+) pv(?!/)", t)
    if mh or "soigne" in t:
        col = 0  # colonne Soins non fiable (audit §3.1) : le texte fait foi pour l'échantillon
        txt = int(mh.group(1)) if mh else 0
        p["heal"] = col if col > 0 else txt
    mr = re.search(r"(?:restaure|soigne) (\d+) pv/tour", t)
    if mr:
        p["regen"] = int(mr.group(1))
    if any(k in t for k in ("étourdit", "immobilise", "ralentit", "réduit 1 pm",
                            "force l'ennemi", "-1 pa", "-2 pa")):
        p["control"] = True
    if p["direct"] == 0 and sp["type"] == "Attaque":
        p["direct"] = 0  # repli colonnes non utilisé ici (audit : texte prioritaire)
    return p


def scale_value(base, slvl):
    if base <= 0:
        return 0
    smult = 1.0 + (slvl - 1) * SPELL_STEP
    r = round(base * smult)
    if slvl > 1:
        other = round(base * smult / (1.0 + (slvl - 1) * SPELL_STEP))
        return max(r, other + (slvl - 1))
    return r if r > base else base + 1


# ── ClassRules : capital et répartition automatique ─────────────────────────

AFF = {
    "Tank": {"vita": "A", "defense": "A", "force": "B", "agility": "C", "wisdom": "C", "intelligence": "C"},
    "Assassin": {"force": "A", "agility": "A", "wisdom": "B", "vita": "B", "defense": "C", "intelligence": "C"},
    "Chasseur": {"force": "A", "agility": "A", "wisdom": "B", "vita": "B", "defense": "B", "intelligence": "C"},
    "Mage": {"intelligence": "A", "wisdom": "A", "agility": "B", "vita": "B", "defense": "C", "force": "C"},
    "Heal": {"wisdom": "A", "intelligence": "A", "vita": "A", "defense": "B", "agility": "C", "force": "C"},
    "Sylvain": {"intelligence": "A", "agility": "A", "wisdom": "B", "vita": "B", "defense": "C", "force": "C"},
}
AUTO = {
    "Tank": {"vita": 3, "defense": 3, "force": 2},
    "Assassin": {"force": 3, "agility": 3, "vita": 1},
    "Chasseur": {"force": 3, "agility": 2, "vita": 1, "defense": 1},
    "Mage": {"intelligence": 4, "wisdom": 1, "vita": 1},
    "Heal": {"wisdom": 3, "intelligence": 3, "vita": 2},
    "Sylvain": {"intelligence": 3, "agility": 3, "wisdom": 1, "vita": 1},
}
TIER_COST = {"A": [(40, 1), (90, 2), (9999, 3)], "B": [(40, 2), (9999, 3)], "C": [(9999, 3)]}
STATS = ["vita", "force", "intelligence", "agility", "wisdom", "defense"]
STAT_GAIN = {"vita": 3, "force": 1, "intelligence": 1, "agility": 1, "wisdom": 1, "defense": 1}
MILESTONES = {"Tank": {"pa": [70], "pm": []}, "Assassin": {"pa": [90], "pm": [40]},
              "Chasseur": {"pa": [90], "pm": [60]}, "Mage": {"pa": [80], "pm": []},
              "Heal": {"pa": [80], "pm": []}, "Sylvain": {"pa": [90], "pm": [70]}}


def point_cost(classe, stat, invested):
    for cap, cost in TIER_COST[AFF[classe][stat]]:
        if invested < cap:
            return cost
    return 3


def auto_allocate(classe, unspent):
    recipe = AUTO[classe]
    invested = {s: 0 for s in STATS}
    guard = 0
    while unspent > 0 and guard < 5000:
        guard += 1
        best, best_ratio = "", 1e18
        for stat in recipe:
            cost = point_cost(classe, stat, invested[stat])
            if cost > unspent:
                continue
            ratio = (invested[stat] + 1) / max(1, recipe[stat])
            if ratio < best_ratio:
                best_ratio, best = ratio, stat
        if not best:
            break
        unspent -= point_cost(classe, best, invested[best])
        invested[best] += 1
    return invested


def milestone(classe, level):
    ms = {"pa": 0, "pm": 0}
    for k in ("pa", "pm"):
        for lv in MILESTONES[classe][k]:
            if level >= lv:
                ms[k] += 1
    return ms


# ── Maîtrise : meilleur boost d'attaque "fiable" par palier ─────────────────

def mastery_rules():
    src = (ROOT / "scripts" / "MasteryCombat.gd").read_text(encoding="utf-8")
    rules = {}
    current = None
    for line in src.splitlines():
        m = re.match(r'\t"(Tank|Chasseur|Assassin|Heal|Mage|Sylvain)": \{', line)
        if m:
            current = m.group(1)
            continue
        if current and re.match(r'\t\},?$', line):
            current = None
            continue
        m = re.match(r'\t\t"(\w+)": \["(\w+)", "(\w+)", (-?\d+),', line)
        if m and current:
            rules.setdefault(current, {})[m.group(1)] = (m.group(2), m.group(3), int(m.group(4)))
    return rules


def mastery_stage_ids():
    """IDs accessibles par palier : 0 = approche (mastery_choices stade 0),
    1 = voie (voies.txt), 2 = technique (mastery_choices stade 2, par voie),
    3 = vocation (classes_avancees.txt). Miroir de MasteryProgression._load."""
    ids = {c: {0: set(), 1: set(), 2: set(), 3: set()} for c in CLASSES}
    with open(DATA / "mastery_choices.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) < 5 or not p[1].isdigit() or int(p[1]) not in (0, 2):
                continue
            ids.setdefault(p[0], {0: set(), 1: set(), 2: set(), 3: set()})[int(p[1])].add(p[3])
    with open(DATA / "voies.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) >= 4 and p[0] in ids:
                ids[p[0]][1].add(p[1])
    with open(DATA / "classes_avancees.txt", encoding="utf-8") as f:
        next(f)
        for line in f:
            p = line.rstrip("\n").split(",")
            if len(p) >= 4 and p[0] in ids:
                ids[p[0]][3].add(p[2])
    return ids


def mastery_attack_boost(rules, classe, hero_level, kit, melee):
    """Boost d'attaque des choix de maîtrise retenus, conditions courantes.
    Un choix par palier (approche/voie/technique/vocation), ids réellement
    disponibles au niveau du héros ; le moteur plafonne la somme appliquée
    à un coup à MAX_BOOST = +30 % (MasteryCombat)."""
    cond_ok = CONDITIONS_MELEE if melee else CONDITIONS_RANGED
    ids = mastery_stage_ids()[classe]
    stages = [0]
    if hero_level >= 10:
        stages.append(1)
    if hero_level >= 30:
        stages.append(2)
    if hero_level >= 60:
        stages.append(3)
    total = 0.0
    for st in stages:
        candidates = [val for cid, (ev, cond, val) in rules.get(classe, {}).items()
                      if cid in ids[st] and ev == "attack" and cond in cond_ok and val > 0]
        if candidates:
            total += max(candidates)
    return min(total, 30.0)  # MAX_BOOST : plafond moteur par coup


# ── Résolution ───────────────────────────────────────────────────────────────

def phys_res(defense):
    return min(0.85, defense / (defense + 100.0))


def mag_res(defense):
    d = defense * 0.5
    return min(0.85, d / (d + 100.0))


def expected_damage(base, stat, dtype, tgt_defense, mastery_pct=0.0):
    mult = (1.0 + stat / 200.0) * (1.0 + mastery_pct / 100.0)
    res = phys_res(tgt_defense) if dtype == "phys" else mag_res(tgt_defense)
    return base * mult * (1.0 - res)


def crit_chance(agility):
    return min(0.60, 0.05 + agility / 400.0)


def enemy_row(rows, etype, level):
    best = None
    for r in rows:
        if r["type"] == etype and r["niveau"] <= level:
            if best is None or r["niveau"] > best["niveau"]:
                best = r
    if best is None:
        best = min((r for r in rows if r["type"] == etype), key=lambda r: r["niveau"])
    return best


def calendar_enemy_count(level):
    if level < 10:
        return 2
    if level < 20:
        return 3
    return 4


def kit_for(classe, sorts, hero_level, spell_points_budget):
    unlocked = [s for s in sorts if s["classe"] == classe and s["niveau"] <= hero_level and s["pa"] > 0]
    profs = {}
    for s in unlocked:
        profs[s["nom"]] = dict(spell_profile(s), pa=s["pa"], pm=s["pm"],
                               portee=s["portee"], niveau_sort=1, base=s)
    # points de sort : montée n -> n+1 coûte n ; gain marginal sur la valeur clé
    def value_of(prof, slvl):
        if prof["direct"] > 0:
            return scale_value(prof["direct"], slvl)
        if prof["dot_value"] > 0:
            return scale_value(prof["dot_value"], slvl) * prof["dot_turns"]
        if prof["heal"] > 0:
            return scale_value(prof["heal"], slvl)
        if prof["regen"] > 0:
            return scale_value(prof["regen"], slvl) * 3
        return 1
    while spell_points_budget > 0 and profs:
        best, best_gain = None, 0.0
        for nom, prof in profs.items():
            if prof["niveau_sort"] >= SPELL_MAX_LEVEL:
                continue
            gain = value_of(prof, prof["niveau_sort"] + 1) - value_of(prof, prof["niveau_sort"])
            per_point = gain / prof["niveau_sort"] if prof["niveau_sort"] > 0 else gain
            if per_point > best_gain:
                best_gain, best = per_point, nom
        if best is None or profs[best]["niveau_sort"] > spell_points_budget:
            break
        spell_points_budget -= profs[best]["niveau_sort"]
        profs[best]["niveau_sort"] += 1
    return profs


def best_rotation(profs, stats, tgt_defense, mastery_pct):
    """Dégâts par tour en spammant le meilleur sort par PA, puis les suivants."""
    best = None
    for nom, prof in profs.items():
        if prof["direct"] > 0:
            base = scale_value(prof["direct"], prof["niveau_sort"])
            dmg = expected_damage(base, stats["force"] if prof["dtype"] == "phys"
                                  else stats["intelligence"], prof["dtype"], tgt_defense, mastery_pct)
            crit = min(0.60, 0.05 + stats["agility"] / 400.0)
            dmg *= 1.0 + crit * 0.5
            per_pa = dmg / prof["pa"]
            if best is None or per_pa > best[1]:
                best = (nom, per_pa, dmg, prof["pa"])
    return best


def best_dot(profs):
    best = None
    for nom, prof in profs.items():
        if prof["dot_value"] > 0:
            val = scale_value(prof["dot_value"], prof["niveau_sort"]) * prof["dot_turns"]
            per_pa = val / prof["pa"]
            if best is None or per_pa > best[1]:
                best = (nom, per_pa, val, prof["pa"], prof["dot_turns"])
    return best


def best_heal(profs, stats):
    best = None
    for nom, prof in profs.items():
        v = prof["heal"] or prof["regen"] * 3
        if v <= 0:
            continue
        base = scale_value(prof["heal"] if prof["heal"] else prof["regen"], prof["niveau_sort"])
        mult = (1.0 + stats["intelligence"] / 300.0) * (1.0 + stats["wisdom"] / 300.0)
        if prof["regen"] > 0:  # régénération : valeur fixe, sans multiplicateurs (audit §5.4)
            mult = 1.0
        total = base * mult * (3 if prof["regen"] > 0 else 1)
        per_pa = total / prof["pa"]
        if best is None or per_pa > best[1]:
            best = (nom, per_pa, total, prof["pa"])
    return best


def hero_build(classe, sorts, classes_rows, rules, level, variant=None):
    row = classes_rows[(classe, level)]
    invested = auto_allocate(classe, (level - 1) * 2)
    ms = milestone(classe, level)
    stats = {k: row[k] + invested[k] * STAT_GAIN[k] for k in STATS}
    max_pv = round((row["vita"] + invested["vita"] * 3))
    spell_points = (level - 1) * SPELL_POINTS_PER_LEVEL
    kit = kit_for(classe, sorts, level, spell_points)
    if variant:
        kit = {k: dict(v) for k, v in kit.items()}
        if variant == "dot_budget" and "Poison" in kit:
            kit["Poison"]["dot_value"], kit["Poison"]["dot_turns"] = 25, 3
        if variant == "dot_pa4" and "Poison" in kit:
            kit["Poison"]["pa"] = 4
    melee = classe in MELEE_CLASSES
    return {
        "classe": classe, "pv": max_pv, "max_pv": max_pv, "stats": stats,
        "pa": min(PA_CAP, row["pa"] + ms["pa"]), "pm": min(PM_CAP, row["pm"] + ms["pm"]),
        "defense": row["defense"] + invested["defense"],
        "kit": kit, "m_boost": mastery_attack_boost(rules, classe, level, kit, melee),
    }


def enemy_build(ennemis, enemy_type, level, count):
    erow = enemy_row(ennemis, enemy_type, level)
    return {
        "type": enemy_type, "niveau": erow["niveau"], "pv": int(erow["pv"] * ENEMY_HP_MULT * DIFF_HP),
        "atk": int(erow["attaque"] * ENEMY_ATK_MULT * DIFF_ATK), "defense": erow["defense"],
        "pa": erow["pa"], "count": count,
    }


def simulate_fight(team_classes, sorts, classes_rows, ennemis, rules, hero_level,
                   n_enemies, enemy_type=ENEMY_TYPE, seed=SEED, variant=None):
    """Combat d'équipe simplifié : les héros spammnent leur meilleur sort par PA,
    le Heal soigne l'allié le plus blessé sous 50 %, les ennemis frappent un
    héros vivant au hasard. Gagne si tous les ennemis tombent et qu'un héros
    reste debout. Hors modèle : placement, terrain, contrôle ennemi, balises."""
    heroes = [hero_build(c, sorts, classes_rows, rules, hero_level, variant)
              for c in team_classes]
    enemy = enemy_build(ennemis, enemy_type, hero_level, n_enemies)
    e_def = enemy["defense"]

    wins, turns_sum, hp_left_sum, dead_sum = 0, 0, 0.0, 0.0
    for rep in range(REPS):
        rng = random.Random(f"{seed}|{hero_level}|{rep}|{'+'.join(team_classes)}|{variant}")
        foes = [enemy["pv"]] * n_enemies
        hps = [h["pv"] for h in heroes]
        dots = [0] * len(heroes)
        turns = 0
        while turns < 60:
            turns += 1
            for i in range(len(heroes)):
                hps[i] -= dots[i]
                dots[i] = 0
            # tours héros
            for i, h in enumerate(heroes):
                if hps[i] <= 0:
                    continue
                pa = h["pa"]
                if h["classe"] in ("Heal", "Sylvain"):
                    bh = best_heal(h["kit"], h["stats"])
                    lowest = min(range(len(heroes)), key=lambda j: hps[j] / heroes[j]["max_pv"])
                    if bh and hps[lowest] < 0.5 * heroes[lowest]["max_pv"] and pa >= bh[3]:
                        hps[lowest] = min(heroes[lowest]["max_pv"], hps[lowest] + bh[2])
                        pa -= bh[3]
                rot = best_rotation(h["kit"], h["stats"], e_def, h["m_boost"])
                while pa > 0 and rot and any(f > 0 for f in foes):
                    if pa >= rot[3]:
                        pa -= rot[3]
                        dmg = max(1, round(rot[2] * (1.0 + rng.uniform(-0.07, 0.07))))
                        alive = [j for j, f in enumerate(foes) if f > 0]
                        foes[alive[0]] -= dmg
                    else:
                        break
            if all(f <= 0 for f in foes):
                break
            # tours ennemis : Coup de massue (1,2 x force, 2 PA) puis Jet de dague (0,85)
            for _ in range(n_enemies):
                epa = enemy["pa"]
                while epa >= 2:
                    standing = [j for j in range(len(heroes)) if hps[j] > 0]
                    if not standing:
                        break
                    j = rng.choice(standing)
                    base = enemy["atk"] * (1.2 if epa == 2 else 0.85)
                    res = phys_res(heroes[j]["defense"])
                    dmg = max(1, round(base * (1.0 + enemy["atk"] / 200.0) * (1 - res) *
                                       rng.uniform(0.93, 1.07)))
                    hps[j] -= dmg
                    epa -= 2
                if all(v <= 0 for v in hps):
                    break
            if all(v <= 0 for v in hps):
                break
        standing = sum(1 for v in hps if v > 0)
        if standing > 0 and all(f <= 0 for f in foes):
            wins += 1
        turns_sum += turns
        hp_left_sum += sum(max(0, v) for v in hps) / sum(h["max_pv"] for h in heroes)
        dead_sum += (len(heroes) - standing) / len(heroes)
    n = REPS
    return {"equipe": "+".join(team_classes), "niveau": hero_level,
            "ennemis": f"{n_enemies}x {enemy['type']} Lv{enemy['niveau']}",
            "victoires": f"{wins}/{n}", "tours_moy": round(turns_sum / n, 1),
            "pv_restants_pct": round(100 * hp_left_sum / n),
            "morts_moy": round(dead_sum / n, 2)}


def trio_matrix(sorts, classes_rows, ennemis, rules, level, variant=None):
    from itertools import combinations
    out = []
    for trio in combinations(CLASSES, 3):
        out.append(simulate_fight(list(trio), sorts, classes_rows, ennemis, rules,
                                  level, calendar_enemy_count(level), variant=variant))
    return out


# ── Budgets comparés ─────────────────────────────────────────────────────────

def budgets(classe, sorts, classes_rows, ennemis, rules, level, variant=None):
    row = classes_rows[(classe, level)]
    invested = auto_allocate(classe, (level - 1) * 2)
    ms = milestone(classe, level)
    stats = {k: row[k] + invested[k] * STAT_GAIN[k] for k in STATS}
    max_pv = round((row["vita"] + invested["vita"] * 3))
    defense = row["defense"] + invested["defense"]
    kit = kit_for(classe, sorts, level, (level - 1) * SPELL_POINTS_PER_LEVEL)
    melee = classe in MELEE_CLASSES
    m_boost = mastery_attack_boost(rules, classe, level, kit, melee)
    if variant:
        kit = {k: dict(v) for k, v in kit.items()}
        if variant == "dot_budget" and "Poison" in kit:
            kit["Poison"]["dot_value"], kit["Poison"]["dot_turns"] = 25, 3
        if variant == "dot_pa4" and "Poison" in kit:
            kit["Poison"]["pa"] = 4
    erow = enemy_row(ennemis, ENEMY_TYPE, level)
    e_def = erow["defense"]
    e_hp = int(erow["pv"] * ENEMY_HP_MULT * DIFF_HP)
    rot = best_rotation(kit, stats, e_def, m_boost)
    dot = best_dot(kit)
    heal = best_heal(kit, stats)
    direct_ref = rot[1] if rot else 0.0
    out = {
        "classe": classe, "niveau": level,
        "pv": max_pv, "defense": defense,
        "ehp_phys": round(max_pv / (1 - phys_res(defense))),
        "ehp_mag": round(max_pv / (1 - mag_res(defense))),
        "pa": min(PA_CAP, row["pa"] + ms["pa"]), "pm": min(PM_CAP, row["pm"] + ms["pm"]),
        "dmg_pa": round(direct_ref, 1),
        "sort_ref": rot[0] if rot else "-",
        "maitrise_pct": round(m_boost),
        "dot_pa": round(dot[1], 1) if dot else 0.0,
        "dot_sort": dot[0] if dot else "-",
        "dot_ratio": round(dot[1] / direct_ref, 2) if dot and direct_ref > 0 else 0.0,
        "heal_pa": round(heal[1], 1) if heal else 0.0,
        "heal_sort": heal[0] if heal else "-",
        "controles": sum(1 for p in kit.values() if p["control"]),
        "sorts_kit": len(kit),
        "gobelin_pv": e_hp,
        "tours_kill_gobelin": round(e_hp / (direct_ref * min(PA_CAP, row["pa"] + ms["pa"])), 1) if direct_ref else None,
    }
    return out


def rapport_markdown(r):
    L = []
    L.append("# Phase 5.6 — Rapport d'équilibrage mesuré (simulation déterministe)\n")
    L.append(f"Généré par `tools/sim_equilibrage_phase56.py` — graine `{r['seed']}`, "
             f"{r['reps']} répétitions par combat, difficulté **{r['difficulty']}**.\n")
    L.append("## Méthode et limites\n")
    L.append("- Formules reproduites du moteur : `StatEffects.gd` (résistances, critique, variance ±7 %), "
             "`Combat.scale_value` (au moins +1 par niveau de sort), `ClassRules` (capital, répartition "
             "automatique, paliers), `GameManager` (ennemis PV ×3 / attaque ×1,5, ligne de niveau la plus "
             "proche, kits `Combat.enemy_spells`), difficulté Normal ×1,26/×1,26, `MasteryCombat` "
             "(boost d'attaque des choix, plafonné à +30 % par coup).\n"
             "- **Hors modèle** : voies/rangs, talents communs, passifs, équipement, pierres, bonus de trio, "
             "terrain, esquive, projections et collisions, familiers, zones et balises, mouvement (les héros "
             "frappent dès le tour 1). Les budgets sont donc pessimistes côté joueur ; les taux de victoire "
             "doivent être confirmés par `tests/sim_balance.gd` sous Godot et sur appareil (Android, lot 5.7).\n"
             "- Le texte de `sorts.txt` fait foi pour les valeurs (audit §3.1) ; la colonne `Soins` n'est pas utilisée.\n")
    L.append("## Budgets par classe (hors équipement/voies, répartition automatique)\n")
    L.append("| Niv | Classe | PV | Déf | EHP phys | EHP mag | PA | PM | Dégâts/PA | Sort de référence | DoT/PA | Ratio DoT/direct | Soins/PA | Contrôles | Maîtrise |")
    L.append("|---:|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---:|---:|")
    for b in r["budgets"]:
        if "variante" in b:
            continue
        L.append("| {niveau} | {classe} | {pv} | {defense} | {ehp_phys} | {ehp_mag} | {pa} | {pm} | "
                 "{dmg_pa} | {sort_ref} | {dot_pa} | {dot_ratio} | {heal_pa} | {controles} | +{maitrise_pct} % |"
                 .format(**b))
    L.append("\n## Combats calendaires (taille d'équipe conforme : solo 2 ennemis, duo 3, trio 4)\n")
    L.append("| Niv | Équipe | Ennemis | Victoires | Tours moy. | PV restants | Variante |")
    L.append("|---:|---|---|---|---:|---:|---|")
    for c in r["combats"]:
        L.append(f"| {c['niveau']} | {c['equipe']} | {c['ennemis']} | {c['victoires']} | "
                 f"{c['tours_moy']} | {c['pv_restants_pct']} % | {c.get('variante', 'avant')} |")
    L.append("\n## Matrice des 20 trios — niveau 30, 4 ennemis\n")
    L.append("| Trio | Victoires | Tours moy. | PV restants |")
    L.append("|---|---|---:|---:|")
    for t in r["trios"]:
        if "variante" in t:
            continue
        L.append(f"| {t['equipe']} | {t['victoires']} | {t['tours_moy']} | {t['pv_restants_pct']} % |")
    if any("variante" in t for t in r["trios"]):
        L.append("\n## Variantes proposées (avant/après)\n")
        L.append("| Variante | Trio min | Trio médian | Trio max |")
        L.append("|---|---:|---:|---:|")
        import statistics as st
        for var in ("avant", "dot_budget", "dot_pa4"):
            ws = [int(t["victoires"].split("/")[0]) for t in r["trios"]
                  if t.get("variante") == var or (var == "avant" and "variante" not in t)]
            L.append(f"| {var} | {min(ws)} | {st.median(ws)} | {max(ws)} |")
        L.append("\n| Niv | Assassin DoT/PA (avant → 25/tour → 4 PA) | Ratio DoT/direct |")
        L.append("|---:|---|---:|")
        for lvl in sorted({b["niveau"] for b in r["budgets"]}):
            vals = {}
            for b in r["budgets"]:
                if b["classe"] == "Assassin" and b["niveau"] == lvl:
                    vals[b.get("variante", "avant")] = (b["dot_pa"], b["dot_ratio"])
            if vals:
                L.append(f"| {lvl} | {vals['avant'][0]} → {vals.get('dot_budget', ('-',))[0]} → "
                         f"{vals.get('dot_pa4', ('-',))[0]} | "
                         f"{vals['avant'][1]} → {vals.get('dot_budget', (0, '-'))[1]} → "
                         f"{vals.get('dot_pa4', (0, '-'))[1]} |")
    return "\n".join(L) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variantes", action="store_true")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--rapport", type=str, default="")
    args = ap.parse_args()

    classes_rows = load_classes()
    sorts = load_sorts()
    ennemis = load_ennemis()
    rules = mastery_rules()

    result = {"seed": SEED, "reps": REPS, "difficulty": "Normal",
              "budgets": [], "combats": [], "trios": []}
    variants = [None, "dot_budget", "dot_pa4"] if args.variantes else [None]
    for level in LEVELS:
        for classe in CLASSES:
            for var in variants:
                b = budgets(classe, sorts, classes_rows, ennemis, rules, level, var)
                if var:
                    b["variante"] = var
                result["budgets"].append(b)
    # combats calendaires : solo (2 ennemis), duo (3), trio (4) — taille d'équipe conforme
    for level in LEVELS:
        for classe in CLASSES:
            if level < 10:
                team = [classe]
            elif level < 20:
                team = [classe, "Heal"]
            else:
                team = ["Tank", classe, "Heal"]
            for var in variants:
                c = simulate_fight(team, sorts, classes_rows, ennemis, rules, level,
                                   calendar_enemy_count(level), variant=var)
            if var:
                c["variante"] = var
            result["combats"].append(c)
    if args.variantes:
        for var in ["dot_budget", "dot_pa4"]:
            result["trios"].extend({"variante": var, **t}
                                   for t in trio_matrix(sorts, classes_rows, ennemis, rules, 30, var))
    result["trios"].extend(trio_matrix(sorts, classes_rows, ennemis, rules, 30))

    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=1))
        return 0
    if args.rapport:
        Path(args.rapport).write_text(rapport_markdown(result), encoding="utf-8")
        print(f"rapport écrit : {args.rapport}")
        return 0
    print(json.dumps(result, ensure_ascii=False, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
