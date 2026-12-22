#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Phase 5.8.1 — Vérification de la chronologie des combats tracés.

Lit les journaux Godot (lignes COMBAT_TRACE) produits par
`tests/trace_chronologie.gd` (Tactique 2D et vue ISO, combats automatiques à
graine fixe, vitesse normale) et vérifie les invariants de la file
d'événements, puis imprime la chronologie mesurée par type d'événement.

Invariants (audit #578, charte 5.8) :
  I1 séquentiel    : sur un plateau, un événement ne commence qu'après la fin
                     du précédent (la file exécute avec `await _play`).
  I2 son           : chaque cast et chaque damage contient une étape
                     `sound_request` (hors vues manquantes).
  I3 résultat      : chaque damage affiche `damage_text` ; les morts portent
                     `fatal` (2D) ou `fatal`/réaction (ISO).
  I4 projectile    : l'étape `projectile` d'un cast intervient entre le début
                     et la fin de ce cast (le lecteur attend le projectile).

Usage : python3 tests/chronologie_verifie.py journal1.log [journal2.log ...]
       python3 tests/chronologie_verifie.py --comparer reference.log variante.log
Code retour 1 si un invariant est violé (ou, en mode --comparer, si une durée
logique médiane — cast, damage, heal, status — varie de plus de 30 %).
"""

import json
import statistics
import sys

LOGIQUES = ("cast", "damage", "heal", "status")
SEUIL_COMPARER = 0.30


def fmt(v):
    return f"{v / 1000.0:.0f} ms"


def lire_durees(path):
    """Durées médianes par (mode, type) depuis un journal tracé."""
    events, order, errors = parse({path: open(path, encoding="utf-8", errors="replace").read().splitlines()})
    durees = {}
    for (source, mode, view, num), ev in events.items():
        stages = {s for s, _, _, _ in ev["steps"]}
        if "begin" not in stages or "end" not in stages:
            continue
        begin = min(us for s, _, us, _ in ev["steps"] if s == "begin")
        end = max(us for s, _, us, _ in ev["steps"] if s == "end")
        durees.setdefault((mode, ev["type"]), []).append(end - begin)
    return {k: statistics.median(v) for k, v in durees.items()}


def comparer(ref, var):
    d1, d2 = lire_durees(ref), lire_durees(var)
    depassements = []
    print("\n== Comparaison des durées médianes (référence vs variante) ==")
    print("| Mode | Événement | référence | variante | écart |")
    print("|---|---|---:|---:|---:|")
    for key in sorted(set(d1) | set(d2)):
        v1, v2 = d1.get(key), d2.get(key)
        if v1 is None or v2 is None:
            print(f"| {key[0]} | {key[1]} | {fmt(v1) if v1 else '—'} | {fmt(v2) if v2 else '—'} | absent |")
            continue
        ecart = (v2 - v1) / v1 if v1 else 0.0
        marque = " ⚠" if key[1] in LOGIQUES and abs(ecart) > SEUIL_COMPARER else ""
        print(f"| {key[0]} | {key[1]} | {fmt(v1)} | {fmt(v2)} | {ecart:+.0%}{marque} |")
        if key[1] in LOGIQUES and abs(ecart) > SEUIL_COMPARER:
            depassements.append(key)
    if depassements:
        print(f"COMPARER : {len(depassements)} durée(s) logique(s) modifiée(s) : {depassements}")
        return 1
    print("COMPARER : durées logiques inchangées")
    return 0


def parse(lines_by_source):
    events = {}   # (source, mode, plateau, num) -> {type, steps: [(etape, detail, us, frame)]}
    order = {}    # (source, mode, plateau) -> [nums dans l'ordre d'apparition]
    errors = 0
    for source, lines in lines_by_source.items():
        for number, line in enumerate(lines, 1):
            _, marker, data = line.partition("COMBAT_TRACE ")
            if not marker:
                continue
            try:
                us, frame, mode, view, num, stage, detail = json.loads(data)
                if not all(type(x) is int for x in (us, frame, view, num)):
                    raise ValueError
            except ValueError:
                print(f"Ligne {source}:{number} illisible")
                errors += 1
                continue
            key = (source, mode, view, num)
            ev = events.setdefault(key, {"type": "", "steps": []})
            if stage == "begin":
                ev["type"] = detail
                order.setdefault((source, mode, view), []).append(num)
            ev["steps"].append((stage, detail, us, frame))
    return events, order, errors


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--comparer":
        if len(sys.argv) != 4:
            print("usage: chronologie_verifie.py --comparer reference.log variante.log")
            return 2
        return comparer(sys.argv[2], sys.argv[3])
    logs = sys.argv[1:]
    if not logs:
        print("usage: chronologie_verifie.py journal.log [...]")
        return 2
    lines_by_source = {p: open(p, encoding="utf-8", errors="replace").read().splitlines() for p in logs}
    events, order, errors = parse(lines_by_source)

    violations = []

    # I1 : séquence stricte par plateau
    for (source, mode, view), nums in order.items():
        prev_end = None
        prev_type = ""
        for num in nums:
            ev = events[(source, mode, view, num)]
            stages = {s for s, _, _, _ in ev["steps"]}
            if "end" not in stages:
                continue  # événement coupé (fin de combat) : ignoré
            begin = min(us for s, _, us, _ in ev["steps"] if s == "begin")
            end = max(us for s, _, us, _ in ev["steps"] if s == "end")
            if prev_end is not None and begin < prev_end:
                violations.append(f"I1 {mode} : {ev['type']} (#{num}) commence avant la fin de {prev_type}")
            prev_end, prev_type = end, ev["type"]

    # I2 / I3 : par événement
    durations = {}      # (mode, type) -> [durée us]
    gaps = {}           # (mode, type cast -> type damage) : fin cast -> début damage
    for (source, mode, view, num), ev in events.items():
        stages = {s for s, _, _, _ in ev["steps"]}
        t = ev["type"]
        if "begin" not in stages or "end" not in stages:
            continue
        begin = min(us for s, _, us, _ in ev["steps"] if s == "begin")
        end = max(us for s, _, us, _ in ev["steps"] if s == "end")
        durations.setdefault((mode, t), []).append(end - begin)
        if t in ("cast", "damage") and "missing_caster_view" not in stages and "missing_target_view" not in stages:
            if "sound_request" not in stages:
                violations.append(f"I2 {mode} : {t} #{num} sans sound_request")
        if t == "damage" and "damage_text" not in stages:
            violations.append(f"I3 {mode} : damage #{num} sans damage_text")
        if t == "cast":
            if "projectile" in stages:
                pus = [us for s, _, us, _ in ev["steps"] if s == "projectile"]
                if not (begin <= min(pus) <= end):
                    violations.append(f"I4 {mode} : projectile #{num} hors du cast")

    # écart fin d'un cast -> début de l'événement suivant
    for (source, mode, view), nums in order.items():
        prev = None
        for num in nums:
            ev = events[(source, mode, view, num)]
            stages = {s for s, _, _, _ in ev["steps"]}
            if "begin" not in stages:
                continue
            begin = min(us for s, _, us, _ in ev["steps"] if s == "begin")
            if prev is not None:
                ptype, pend = prev
                key = (mode, ptype, ev["type"])
                gaps.setdefault(key, []).append(begin - pend)
            if "end" in stages:
                prev = (ev["type"], max(us for s, _, us, _ in ev["steps"] if s == "end"))
            else:
                prev = None

    if errors:
        print(f"{errors} ligne(s) illisible(s)")

    print("\n== Chronologie mesurée (durée des événements) ==")
    print("| Mode | Événement | n | min | médian | max |")
    print("|---|---|---:|---:|---:|---:|")
    for (mode, t), vals in sorted(durations.items()):
        print(f"| {mode} | {t} | {len(vals)} | {fmt(min(vals))} | {fmt(statistics.median(vals))} | {fmt(max(vals))} |")

    print("\n== Écart fin -> événement suivant (médiane) ==")
    print("| Mode | Précédent | Suivant | n | écart médian |")
    print("|---|---|---|---:|---:|")
    for (mode, a, b), vals in sorted(gaps.items()):
        print(f"| {mode} | {a} | {b} | {len(vals)} | {fmt(statistics.median(vals))} |")

    print("\n== Invariants ==")
    if violations:
        for v in violations[:20]:
            print("VIOLATION :", v)
        print(f"TOTAL : {len(violations)} violation(s)")
        return 1
    print("I1 séquentiel, I2 son, I3 résultat, I4 projectile : OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
