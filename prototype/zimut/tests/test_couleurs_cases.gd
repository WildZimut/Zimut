extends SceneTree
## test_couleurs_cases.gd — Mêmes couleurs de cases en mode Tactique (Cell.gd) et dans les combats
## d'Aventure (IsoGridView.gd) : vert = déplacement, bleu = portée, bleu clair = cible, turquoise = allié,
## orange = zone, gris = sans ligne de vue (BoardColors, déc. 2026).
## V474 : la portée est d'un bleu plus soutenu (les cases paraissaient délavées) et la pastille de
## numéro d'ordre des ennemis passe de l'or au rouge, dans les deux modes de combat.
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
	# V474 : la portée doit rester nettement plus foncée que la cible valable (hiérarchie lisible)
	check(BoardColors.RANGE.get_luminance() < BoardColors.TARGET.get_luminance() - 0.2,
		"portée plus foncée que la cible (%.2f < %.2f)" % [BoardColors.RANGE.get_luminance(), BoardColors.TARGET.get_luminance()])
	check(BoardColors.RANGE.get_luminance() < 0.45, "portée franche, pas délavée (luminance %.2f)" % BoardColors.RANGE.get_luminance())
	# V474 : pastille d'ordre rouge pour les ennemis, dans les deux modes (chargée comme dans test_combat :
	# en mode -s, les class_name ne sont pas toujours dans le ClassDB)
	var EV = load("res://scripts/EntityView.gd")
	var foe: Dictionary = {"team": "enemy"}
	var hero: Dictionary = {"team": "player"}
	var summon: Dictionary = {"team": "enemy", "entity_type": "Summon"}
	var foe_col: Color = EV.ord_color(foe)
	check(foe_col.r > 0.6 and foe_col.g < 0.4 and foe_col.b < 0.4,
		"pastille d'ordre ennemie : rouge (%.2f, %.2f, %.2f)" % [foe_col.r, foe_col.g, foe_col.b])
	check(EV.ord_text_color(foe).get_luminance() > 0.85, "chiffre clair sur la pastille ennemie")
	check(EV.ord_text_color(hero).get_luminance() < 0.2, "chiffre sombre sur la pastille des héros")
	check(EV.ord_color(summon).g > EV.ord_color(summon).r, "pastille des invocations : verte")
	var entity_view: String = FileAccess.get_file_as_string("res://scripts/EntityView.gd")
	check(entity_view.contains("ord_text_color"), "Tactique : chiffre de la pastille contrasté")
	check(iso.contains("EntityView.ord_color(e)") and not iso.contains("Color(1.0, 0.78, 0.2)"),
		"Aventure : même pastille d'ordre que le mode Tactique")
	# Plus d'ancienne couleur du Tactique (déplacement bleu, portée orange)
	check(not cell.contains("Color(0.22, 0.52, 1.0, 0.52)"), "Tactique : plus de déplacement en bleu")
	check(not cell.contains("Color(1.0, 0.45, 0.2, 0.38)"), "Tactique : plus de portée en orange")
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
