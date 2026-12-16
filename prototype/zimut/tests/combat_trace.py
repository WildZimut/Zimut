"""Convertir les journaux Godot en CSV : python3 combat_trace.py partie.log > mesures.csv.

Les délais partent du début de chaque événement. Un dégât n'est jamais
attribué automatiquement au dernier sort (poison, pièges, zones).
"""
import csv
import json
import sys
import fileinput


def convert(lines, output):
    writer = csv.writer(output)
    writer.writerow(["source", "mode", "plateau", "evenement", "type", "etape",
                     "detail", "temps_us", "depuis_debut_us", "frames"])
    starts = {}
    errors = 0
    seen = False
    for number, line in enumerate(lines, 1):
        _, marker, data = line.partition("COMBAT_TRACE ")
        if not marker:
            continue
        try:
            row = json.loads(data)
            if not isinstance(row, list) or len(row) != 7:
                raise ValueError
            us, frame, mode, view, event, stage, detail = row
            if (mode not in ("iso", "2D") or not isinstance(stage, str)
                    or not isinstance(detail, str)
                    or not all(type(x) is int for x in (us, frame, view, event))):
                raise ValueError
        except ValueError:
            print(f"Ligne {number} illisible", file=sys.stderr)
            errors += 1
            continue
        source = lines.filename()
        key = source, mode, view, event
        if stage == "begin":
            seen = True
            if key in starts:
                print(f"Début répété : {key}", file=sys.stderr)
                errors += 1
            starts[key] = us, frame, detail
        if key not in starts:
            print(f"Ligne {number} sans début : {key}", file=sys.stderr)
            errors += 1
            continue
        t0, f0, kind = starts[key]
        writer.writerow([source, mode, view, event, kind, stage, detail, us,
                         us - t0, frame - f0])
        if stage == "end":
            del starts[key]
    for key in starts:
        print(f"Événement incomplet : {key}", file=sys.stderr)
    if not seen:
        print("Aucun début de trace", file=sys.stderr)
    return int(bool(errors or starts or not seen))


if __name__ == "__main__":
    with fileinput.input(encoding="utf-8") as logs:
        sys.exit(convert(logs, sys.stdout))
