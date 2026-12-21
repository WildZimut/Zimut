#!/usr/bin/env python3
"""Regenerate the level index from the canonical hero spell catalog.

This index is descriptive: advanced-class ownership and mastery gates remain
runtime rules. It does not grant spells or change any combat data.
"""
import argparse
import csv
import io
from collections import defaultdict
from pathlib import Path


def generate(data_dir: Path) -> str:
    by_class: dict[str, dict[int, list[str]]] = {}
    seen: set[tuple[str, str]] = set()
    with (data_dir / "sorts.txt").open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            classe, name = row["Classe"], row["Nom"]
            level = int(row["Niveau_requis"])
            key = (classe, name)
            if key in seen or not classe or not name or ";" in name or not 1 <= level <= 100:
                raise ValueError(f"Invalid or duplicate spell: {key!r} ({level})")
            seen.add(key)
            by_class.setdefault(classe, defaultdict(list))[level].append(name)
    if not seen:
        raise ValueError("Empty spell catalog")
    out = io.StringIO(newline="")
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(["Classe", "Niveau", 'Sorts débloqués (séparés par ";")'])
    for classe, levels in by_class.items():
        for level, names in sorted(levels.items()):
            writer.writerow([classe, level, ";".join(names)])
    return out.getvalue()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if the index is outdated")
    args = parser.parse_args()
    data_dir = Path(__file__).resolve().parents[1] / "data"
    path = data_dir / "progression_sorts.txt"
    generated = generate(data_dir)
    if args.check:
        if path.read_text(encoding="utf-8") != generated:
            print("progression_sorts.txt is outdated; regenerate it from sorts.txt.")
            return 1
        print("Spell progression index is synchronized.")
        return 0
    path.write_text(generated, encoding="utf-8", newline="\n")
    print("Regenerated progression_sorts.txt from sorts.txt.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
