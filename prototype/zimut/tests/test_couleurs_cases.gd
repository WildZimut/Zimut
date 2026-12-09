extends SceneTree
## test_couleurs_cases.gd — Mêmes couleurs de cases en mode Tactique (Cell.gd) et dans les combats
## d'Aventure (IsoGridView.gd) : vert = déplacement, bleu = portée, bleu clair = cible, turquoise = allié,
## orange = zone, gris = sans ligne de vue (BoardColors, déc. 2026).
## Lancement : godot --headless --path . -s tests/test_couleurs_cases.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var cell: String = FileAccess.get_file_as_string("res://scripts/Cell.gd")
	var iso: String = FileAccess.get_file_as_string("res://scripts/adventure_iso/IsoGridView.gd")
	for k: String in ["MOVE", "PATH", "RANGE", "TARGET", "NOLOS", "ALLY", "AOE"]:
		check(cell.contains("BoardColors." + k), "Tactique : couleur %s de BoardColors" % k)
		check(iso.contains("BoardColors." + k), "Aventure : couleur %s de BoardColors" % k)
	check(BoardColors.MOVE.g > BoardColors.MOVE.r and BoardColors.MOVE.g > BoardColors.MOVE.b, "déplacement : vert")
	check(BoardColors.RANGE.b > BoardColors.RANGE.r and BoardColors.RANGE.b > BoardColors.RANGE.g, "portée : bleu")
	check(BoardColors.AOE.r > BoardColors.AOE.b, "zone : orange")
	check(BoardColors.MOVE != BoardColors.RANGE and BoardColors.RANGE != BoardColors.AOE, "trois couleurs distinctes")
	# Plus d'ancienne couleur du Tactique (déplacement bleu, portée orange)
	check(not cell.contains("Color(0.22, 0.52, 1.0, 0.52)"), "Tactique : plus de déplacement en bleu")
	check(not cell.contains("Color(1.0, 0.45, 0.2, 0.38)"), "Tactique : plus de portée en orange")
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
