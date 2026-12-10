extends SceneTree
## test_combat.gd — Tests headless des règles de combat (zones d'effet, parsing).
## Lancement : godot --headless -s tests/test_combat.gd --path .
##
## NOTE : en mode `-s` (script), les class_name ne sont PAS enregistrés dans
## le ClassDB. Il faut charger explicitement le script avec load().

var failures: int = 0
var Combat = load("res://scripts/Combat.gd")

func _init() -> void:
	_test_zone_shapes()
	_test_zone_parsing()
	_test_new_shapes()
	_test_placement_tags()
	_test_zone_growth()
	print("")
	if failures > 0:
		print("ÉCHEC : %d test(s) en erreur." % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok  %s" % label)
	else:
		failures += 1
		print("  KO  %s" % label)

func _test_zone_shapes() -> void:
	print("zone_cells :")
	var c := Vector2i(5, 5)
	_check(Combat.zone_cells(c, 1, "diamond", 12).size() == 5, "diamant r=1 -> 5 cases (croix)")
	_check(Combat.zone_cells(c, 1, "square", 12).size() == 9, "carré r=1 -> 9 cases")
	_check(Combat.zone_cells(c, 2, "square", 12).size() == 25, "carré r=2 -> 25 cases (5x5)")
	var sq3: Array[Vector2i] = Combat.zone_cells(c, 3, "square_side", 12)
	_check(sq3.size() == 9, "côté 3x3 -> 9 cases")
	var sq2: Array[Vector2i] = Combat.zone_cells(c, 2, "square_side", 12)
	_check(sq2.size() == 4, "côté 2x2 -> 4 cases")
	var sq4: Array[Vector2i] = Combat.zone_cells(c, 4, "square_side", 12)
	_check(sq4.size() == 16, "côté 4x4 -> 16 cases")
	var edge: Array[Vector2i] = Combat.zone_cells(Vector2i(0, 0), 3, "square_side", 12)
	_check(edge.size() == 4, "zone 3x3 au bord -> seulement 4 cases dans la grille")

func _spell(effect: String, stype: String = "Attaque") -> Dictionary:
	return {"name": "Test", "effect": effect, "spell_type": stype, "range": 4,
		"Degats_physiques": 0, "Degats_magiques": 0, "Soins": 0}

func _test_zone_parsing() -> void:
	print("parsing des sorts de zone :")
	var p3: Dictionary = Combat.parse(_spell("120 dégâts en zone (3x3)"))
	_check(p3["aoe"] == "zone", "'en zone (3x3)' détecté comme zone")
	var cells3: Array[Vector2i] = Combat.zone_cells(Vector2i(5, 5), int(p3["zone_r"]), String(p3["zone_shape"]), 12)
	_check(cells3.size() == 9, "sort 3x3 -> 9 cases touchées (obtenu %d)" % cells3.size())
	var p2: Dictionary = Combat.parse(_spell("150 dégâts en zone (2x2)"))
	var cells2: Array[Vector2i] = Combat.zone_cells(Vector2i(5, 5), int(p2["zone_r"]), String(p2["zone_shape"]), 12)
	_check(cells2.size() == 4, "sort 2x2 -> 4 cases touchées (obtenu %d)" % cells2.size())
	var p4: Dictionary = Combat.parse(_spell("210 dégâts en zone (4x4)"))
	var cells4: Array[Vector2i] = Combat.zone_cells(Vector2i(5, 5), int(p4["zone_r"]), String(p4["zone_shape"]), 12)
	_check(cells4.size() == 16, "sort 4x4 -> 16 cases touchées (obtenu %d)" % cells4.size())
	var melee_spell: Dictionary = _spell("Inflige 40 dégâts à tous les ennemis adjacents")
	melee_spell["range"] = 1
	var pc: Dictionary = Combat.parse(melee_spell)
	_check(pc["aoe"] == "adjacent_enemies" and pc["dmg"] == 40, "'à tous les ennemis adjacents' -> adjacent_enemies (mêlée)")
	var pi: Dictionary = Combat.parse(_spell("L'invocation attaque tous les ennemis adjacents (60 dégâts)"))
	_check(pi["aoe"] == "zone" and bool(pi["needs_summon"]), "attaque d'invocation -> zone autour de la case ciblée")
	var pz: Dictionary = Combat.parse(_spell("Attaque tous les ennemis adjacents (20 dégâts)"))
	_check(pz["aoe"] == "zone" and pz["target"] == "cell", "'tous les ennemis adjacents' variante zone")


func _test_new_shapes() -> void:
	print("nouvelles formes de zone :")
	var c := Vector2i(5, 5)
	_check(Combat.zone_cells(c, 2, "cross", 12).size() == 9, "croix 2 -> 9 cases")
	_check(Combat.zone_cells(c, 1, "cross", 12).size() == 5, "croix 1 -> 5 cases")
	_check(Combat.zone_cells(c, 2, "ring", 12).size() == 8, "anneau 2 -> 8 cases")
	_check(Combat.zone_cells(c, 1, "ring", 12).size() == 4, "anneau 1 -> 4 cases")
	_check(Combat.zone_cells(c, 0, "ring", 12).size() == 1, "anneau 0 -> le centre seul")
	var line: Array[Vector2i] = Combat.zone_cells(c, 4, "line", 12, Vector2i(2, 5))
	_check(line.size() == 4, "ligne 4 -> 4 cases (obtenu %d)" % line.size())
	_check(line.has(Vector2i(8, 5)) and not line.has(Vector2i(9, 5)), "ligne projetée à l'opposé du lanceur")
	var up: Array[Vector2i] = Combat.zone_cells(c, 3, "line", 12, Vector2i(5, 9))
	_check(up.has(Vector2i(5, 3)) and not up.has(Vector2i(5, 6)), "ligne orientée vers le haut")
	var edge: Array[Vector2i] = Combat.zone_cells(Vector2i(10, 5), 4, "line", 12, Vector2i(8, 5))
	_check(edge.size() == 2, "ligne arrêtée au bord du plateau (obtenu %d)" % edge.size())
	var lone: Array[Vector2i] = Combat.zone_cells(c, 4, "line", 12)
	_check(lone.size() == 4 and lone.has(Vector2i(6, 5)), "ligne sans lanceur : repli horizontal")
	_check(Combat.align_ok(Vector2i(0, 0), Vector2i(0, 5), "line") and not Combat.align_ok(Vector2i(0, 0), Vector2i(3, 5), "line"), "alignement ligne")
	_check(Combat.align_ok(Vector2i(0, 0), Vector2i(4, 4), "diag") and not Combat.align_ok(Vector2i(0, 0), Vector2i(4, 2), "diag"), "alignement diagonale")
	_check(Combat.align_ok(Vector2i(0, 0), Vector2i(0, 5), "cross") and Combat.align_ok(Vector2i(0, 0), Vector2i(3, 3), "cross") and not Combat.align_ok(Vector2i(0, 0), Vector2i(2, 3), "cross"), "alignement croix")
	_check(Combat.align_ok(Vector2i(0, 0), Vector2i(2, 3), ""), "aucune contrainte par défaut")


func _test_placement_tags() -> void:
	print("étiquettes de placement des sorts :")
	var pm: Dictionary = Combat.parse(_spell("40 dégâts [min 2]"))
	_check(int(pm["min_range"]) == 2, "[min 2] -> portée minimale 2")
	var pbig: Dictionary = Combat.parse(_spell("40 dégâts [min 99]"))
	_check(int(pbig["min_range"]) == 3, "portée minimale bornée à portée - 1 (obtenu %d)" % int(pbig["min_range"]))
	_check(String(Combat.parse(_spell("40 dégâts [ligne]"))["cast_shape"]) == "line", "[ligne] -> tir en ligne")
	_check(String(Combat.parse(_spell("40 dégâts [croix]"))["cast_shape"]) == "cross", "[croix] -> ligne ou diagonale")
	_check(String(Combat.parse(_spell("40 dégâts [diagonale]"))["cast_shape"]) == "diag", "[diagonale] -> diagonale")
	var pz: Dictionary = Combat.parse(_spell("40 dégâts en croix [zone croix 2]"))
	_check(pz["aoe"] == "zone" and pz["target"] == "cell" and String(pz["zone_shape"]) == "cross" and int(pz["zone_r"]) == 2, "[zone croix 2] -> zone en croix")
	_check(Combat.zone_label(pz) == "croix 2", "libellé de zone « croix 2 »")
	var pa: Dictionary = Combat.parse(_spell("40 dégâts en anneau [zone anneau 1]"))
	_check(String(pa["zone_shape"]) == "ring" and int(pa["zone_r"]) == 1, "[zone anneau 1] -> couronne")
	var pline: Dictionary = Combat.parse(_spell("40 dégâts en ligne [zone ligne 5]"))
	_check(String(pline["zone_shape"]) == "line" and int(pline["zone_r"]) == 5, "[zone ligne 5] -> ligne de 5")
	var pc: Dictionary = Combat.parse(_spell("40 dégâts en carré [zone carre 4]"))
	_check(String(pc["zone_shape"]) == "square_side" and int(pc["zone_r"]) == 4, "[zone carre 4] -> 4x4")
	_check(bool(Combat.parse(_spell("40 dégâts [tir ami]"))["friendly_fire"]), "[tir ami] -> touche les alliés")
	_check(not bool(Combat.parse(_spell("40 dégâts"))["friendly_fire"]), "pas de tir ami par défaut")
	var d: String = Combat.describe(_spell("40 dégâts en croix [min 2] [zone croix 2] [tir ami]"))
	_check(not d.contains("["), "description : étiquettes techniques retirées")
	_check(d.contains("Portée minimale") and d.contains("Zone") and d.contains("alliés"), "description : contraintes expliquées")


func _level(effect: String, lvl: int) -> Dictionary:
	return Combat.parse(_level_spell(effect, lvl))


func _test_zone_growth() -> void:
	print("croissance des zones avec le niveau du sort :")
	var base := "100 dégâts en croix [zone croix 1]"
	var z1: int = int(_level(base, 1)["zone_r"])
	var z4: int = int(_level(base, 4)["zone_r"])
	var z8: int = int(_level(base, 8)["zone_r"])
	_check(z1 == 1 and z4 == 2 and z8 == 3, "croix 1 -> 2 au niv. 4 -> 3 au niv. 8 (obtenu %d/%d/%d)" % [z1, z4, z8])
	var l1: int = int(_level("100 dégâts en ligne [zone ligne 4]", 1)["zone_r"])
	var l8: int = int(_level("100 dégâts en ligne [zone ligne 4]", 8)["zone_r"])
	_check(l1 == 4 and l8 == 6, "ligne 4 -> 6 au niv. 8 (obtenu %d/%d)" % [l1, l8])
	var s1: int = int(_level("100 dégâts en carré [zone carre 3]", 1)["zone_r"])
	var s8: int = int(_level("100 dégâts en carré [zone carre 3]", 8)["zone_r"])
	_check(s1 == 3 and s8 == 5, "carré 3x3 -> 5x5 au niv. 8 (obtenu %d/%d)" % [s1, s8])
	var single: int = int(_level("100 dégâts", 8)["zone_r"])
	_check(single == 0, "un sort sans zone ne gagne pas de zone")
	var hint: String = Combat.level_hint(_level_spell(base, 3))
	_check(hint.contains("zone"), "l'infobulle annonce la zone qui grandit : « %s »" % hint)


func _level_spell(effect: String, lvl: int) -> Dictionary:
	var s: Dictionary = _spell(effect)
	s["spell_level"] = lvl
	s["mult"] = 1.0 + float(lvl - 1) * 0.06
	return s
