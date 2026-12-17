extends SceneTree
## V494 : retours de jeu.
##   1. « Volée de flèches » du Chasseur ne touche plus en croix : carré 3x3, lançable uniquement en ligne.
##   2. La croix perdue par la Volée revient au Chasseur sous la forme d'une nouvelle « Flèche enflammée ».
##   3. Codes couleur imposés, identiques dans les deux modes : cases de sort #080f70, déplacement #126b14 (vert foncé depuis déc. 2026).
##   4. HUD : le bouton « ATTENDRE » disparaît, « PIVOTER » devient utilisable et son quart de tour se voit.
##
## Lancement : godot --headless --path . -s tests/test_tirs_couleurs_v494.gd

var fails: int = 0

const MOVE_HEX := "126b14"
const RANGE_HEX := "080f70"


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell_named(list: Array, wanted: String) -> Dictionary:
	for s: Dictionary in list:
		if String(s.get("name", "")) == wanted:
			return s
	return {}


func _boot() -> void:
	# Sous -s, attendre les autoloads (dont Sfx) avant de compiler les dépendances du combat.
	var combat_script: GDScript = load("res://scripts/Combat.gd")
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données chargées")

	# 1. Volée de flèches : carré 3x3 et tir uniquement en ligne.
	var chasseur: Array = gm._build_spells("Chasseur", 100)
	var volee: Dictionary = _spell_named(chasseur, "Volée de flèches")
	check(not volee.is_empty(), "Volée de flèches connue du Chasseur")
	if not volee.is_empty():
		var pv: Dictionary = combat_script.parse(volee)
		check(String(pv["aoe"]) == "zone", "Volée de flèches : sort de zone")
		check(String(pv["zone_shape"]) == "square_side" and int(pv["zone_r"]) == 3,
			"Volée de flèches : carré 3x3 (forme %s, rayon %d)" % [String(pv["zone_shape"]), int(pv["zone_r"])])
		var cells: Array[Vector2i] = combat_script.zone_cells(Vector2i(5, 5), 3, "square_side", 12)
		check(cells.size() == 9, "la zone couvre 9 cases (%d)" % cells.size())
		check(cells.has(Vector2i(4, 4)) and cells.has(Vector2i(6, 6)),
			"les angles du carré sont touchés (ce que la croix ratait)")
		check(String(pv.get("cast_shape", "")) == "line", "Volée de flèches : lançable uniquement en ligne")
		check(combat_script.align_ok(Vector2i(5, 5), Vector2i(5, 9), "line"), "ligne : une cible alignée reste visable")
		check(not combat_script.align_ok(Vector2i(5, 5), Vector2i(8, 8), "line"), "ligne : une diagonale n'est plus visable")
		check(combat_script.align_ok(Vector2i(5, 5), Vector2i(8, 8), ""), "sans contrainte, la diagonale reste ouverte")

	# 2. Flèche enflammée : la croix que la Volée n'a plus.
	var flam: Dictionary = _spell_named(chasseur, "Flèche enflammée")
	check(not flam.is_empty(), "le Chasseur reçoit « Flèche enflammée »")
	if not flam.is_empty():
		check(int(flam.get("level_required", 0)) == 34, "Flèche enflammée : ouverte au niveau 34")
		check(int(flam.get("cost_pa", 0)) == 3, "Flèche enflammée : 3 PA")
		check(int(flam.get("range", 0)) <= 9, "Flèche enflammée : portée dans la limite du Chasseur")
		var pf: Dictionary = combat_script.parse(flam)
		check(String(pf["zone_shape"]) == "cross" and int(pf["zone_r"]) == 2,
			"Flèche enflammée : zone en croix 2 (forme %s, rayon %d)" % [String(pf["zone_shape"]), int(pf["zone_r"])])
		check(combat_script.zone_cells(Vector2i(5, 5), 2, "cross", 12).size() == 9, "croix 2 = 9 cases")
		var dots: Array = pf.get("dots", [])
		check(dots.size() == 1 and String(dots[0]["id"]) == "burn", "Flèche enflammée : pose une brûlure")
		check(SpellIcons.icon_id("Flèche enflammée") != "", "Flèche enflammée : icône déclarée")
		check(SpellIcons.texture_for("Flèche enflammée") != null,
			"Flèche enflammée : icône chargeable (%s)" % SpellIcons.icon_id("Flèche enflammée"))
		var seen: Dictionary = {}
		var dup: String = ""
		for s: Dictionary in chasseur:
			var sid: String = SpellIcons.icon_id(String(s["name"]))
			if seen.has(sid) and sid != "":
				dup = "%s / %s" % [String(seen[sid]), String(s["name"])]
			seen[sid] = String(s["name"])
		check(dup == "", "aucune icône partagée entre deux sorts du Chasseur %s" % dup)
		var prog: String = FileAccess.get_file_as_string("res://data/progression_sorts.txt")
		check(prog.contains("Flèche enflammée"), "Flèche enflammée figure dans la progression des sorts")
		check(prog.contains("Chasseur,34,"), "elle s'ouvre au niveau 34 dans la progression")

	# 3. Codes couleur imposés, dans les deux palettes et dans les deux modes de combat.
	var original_mode := BoardColors.readable()
	var iso = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	iso.game_manager = gm
	var cell := Vector2i.ZERO
	var tile := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	iso.add_child(tile)
	iso._cells[cell] = tile
	iso._mats[cell] = material
	for readable: bool in [false, true]:
		BoardColors.apply_mode(readable)
		var mode := "lisible" if readable else "standard"
		var expected_alpha := 0.81 if readable else 0.60
		check(is_equal_approx(BoardColors.overlay_alpha(), expected_alpha), "opacité tactique en mode " + mode)
		for state: String in ["move", "range"]:
			var expected_hex := MOVE_HEX if state == "move" else RANGE_HEX
			var base := BoardColors.MOVE if state == "move" else BoardColors.RANGE
			check(base.to_html(false) == expected_hex, "%s %s — couleur #%s" % [mode, state, expected_hex])
			iso._paint(cell, state)
			var fill := material.albedo_color
			check(fill.to_html(false) == expected_hex and is_equal_approx(fill.a, 1.0 if readable else 0.92),
				"Aventure %s %s — couleur et opacité du matériau" % [mode, state])
	iso.free()
	BoardColors.apply_mode(original_mode)
	var cell_src: String = FileAccess.get_file_as_string("res://scripts/Cell.gd")
	for key: String in ["MOVE", "RANGE"]:
		check(cell_src.contains("BoardColors.with_alpha(BoardColors.%s, BoardColors.overlay_alpha())" % key),
			"Tactique — couleur et opacité communes pour " + key)
	check(not cell_src.contains("with_alpha(BoardColors.TARGET, 0.32"),
		"Tactique : la cible valable ne repeint plus la case en bleu clair")
	check(cell_src.contains("rim = BoardColors.with_alpha(BoardColors.edge(BoardColors.TARGET)"),
		"Tactique : la cible valable se signale par le contour")
	var iso_src: String = FileAccess.get_file_as_string("res://scripts/adventure_iso/IsoGridView.gd")
	check(not iso_src.contains("with_alpha(BoardColors.TARGET, 0.95)"),
		"Aventure : plus de bleu clair imposé pour la cible valable")

	# 4. HUD : « ATTENDRE » retiré, « PIVOTER » utilisable et son effet visible.
	var ui_src: String = FileAccess.get_file_as_string("res://scripts/UIManager.gd")
	check(not ui_src.contains("_wait_btn"), "le bouton « ATTENDRE » a disparu du HUD")
	check(not ui_src.contains("\"ATTENDRE\""), "plus aucun libellé « ATTENDRE »")
	check(ui_src.contains("signal pivot_requested"), "le signal de pivot subsiste")
	check(ui_src.contains("_pivot_btn.disabled = not my_turn"),
		"PIVOTER n'est plus grisé faute de PM (le clic explique)")
	var view_src: String = FileAccess.get_file_as_string("res://scripts/EntityView.gd")
	check(view_src.contains("Indicateur d'orientation"), "la flèche d'orientation est toujours dessinée")
	check(view_src.contains("var tip: Vector2 = c + sd * Vector2(14, 8)"), "la flèche d'orientation a été agrandie")

	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.start_battle()
	var hero: Dictionary = {}
	for e: Dictionary in gm.players:
		if gm.is_alive(e):
			hero = e
			break
	check(not hero.is_empty(), "un héros est en jeu pour tester le pivot")
	if not hero.is_empty():
		gm.active_entity = hero
		hero["current_pm"] = 3
		gm.current_turn = 0
		var before: Vector2i = hero.get("facing", Vector2i.ZERO)
		check(gm.pivot_active(), "le pivot demandé par le HUD est accepté")
		check(hero.get("facing", Vector2i.ZERO) != before, "l'orientation change réellement (%s → %s)"
			% [str(before), str(hero["facing"])])
		hero["facing"] = Vector2i(1, 1)
		var pm_before: int = int(hero["current_pm"])
		check(gm.pivot_unit(hero), "une orientation héritée (diagonale) se remet d'aplomb")
		check(hero["facing"] == Vector2i(1, 0) and int(hero["current_pm"]) == pm_before,
			"… gratuitement, en repartant de l'est")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
