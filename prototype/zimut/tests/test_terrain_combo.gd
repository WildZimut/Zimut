extends SceneTree
## V481-V483 : terrain transformable (eau gelée, herbes brûlées), couvert lourd des murs invoqués,
## démoralisation des troupes à la mort du chef, et focus d'équipe (frapper la même cible).
##
## Lancement : godot --headless --path . -s tests/test_terrain_combo.gd

var fails: int = 0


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


func _park(gm: Node, keep: Array) -> void:
	var spots: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(0, 3), Vector2i(0, 6), Vector2i(0, 9),
		Vector2i(9, 0), Vector2i(9, 3), Vector2i(9, 6), Vector2i(9, 9),
	]
	var i: int = 0
	for e: Dictionary in gm.all_entities():
		if keep.has(e) or not gm.is_alive(e):
			continue
		gm._teleport_entity(e, spots[i % spots.size()])
		i += 1


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données chargées")
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	gm.terrain = {}
	gm._refresh_board_markers()

	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	var mage: Dictionary = by_class.get("Mage", {})
	var foe: Dictionary = gm.enemies[0]
	var mate: Dictionary = gm.enemies[1]
	check(not tank.is_empty() and not mage.is_empty(), "équipe de test prête")
	if tank.is_empty() or mage.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 1. Terrain transformable : l'eau gèle, les herbes brûlent.
	var mur: Dictionary = _spell_named(gm._build_spells("Mage", 100), "Mur de flammes")
	var gerbe: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Gerbe de glace")
	check(not mur.is_empty() and not gerbe.is_empty(), "sorts de terrain trouvés")
	if mur.is_empty() or gerbe.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return
	check(String(Combat.parse(mur)["terrain"]) == "brule", "Mur de flammes brûle les herbes")
	check(String(Combat.parse(gerbe)["terrain"]) == "glace", "Gerbe de glace gèle l'eau")
	check(String(Combat.terrain_info("brule").get("from", "")) == "herbe", "les cendres viennent des herbes")
	check(String(Combat.terrain_info("glace").get("from", "")) == "eau", "la glace vient de l'eau")

	tank["facing"] = Vector2i.ZERO
	_park(gm, [tank, foe])
	gm._teleport_entity(tank, Vector2i(5, 5))
	gm._teleport_entity(foe, Vector2i(5, 8))
	gm.terrain = {Vector2i(5, 5): "herbe"}
	gm._refresh_board_markers()
	check(String(tank.get("tile", "")) == "herbe", "la cible commence dans les herbes")
	var avant: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	var brules: int = gm._transform_terrain(mage, Vector2i(5, 5), mur, Combat.parse(mur))
	check(brules > 0, "le mur de flammes brûle les herbes (%d case)" % brules)
	check(String(gm.terrain.get(Vector2i(5, 5), "")) == "brule", "la case est devenue « herbes brûlées »")
	var apres: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(apres > avant, "le couvert a disparu : les tirs font plus mal (%d > %d)" % [apres, avant])

	gm.terrain = {Vector2i(5, 5): "eau"}
	gm._refresh_board_markers()
	var mag_eau: int = int(Combat.calc_damage(foe, tank, 100.0, "mag", 0.0, false, true)["dmg"])
	var geles: int = gm._transform_terrain(mage, Vector2i(5, 5), gerbe, Combat.parse(gerbe))
	check(geles > 0, "la gerbe de glace gèle l'eau")
	check(String(gm.terrain.get(Vector2i(5, 5), "")) == "glace", "la case est devenue « eau gelée »")
	var mag_glace: int = int(Combat.calc_damage(foe, tank, 100.0, "mag", 0.0, false, true)["dmg"])
	check(mag_glace < mag_eau, "l'eau gelée n'amplifie plus la magie (%d < %d)" % [mag_glace, mag_eau])
	check(String(Combat.terrain_info("glace")["label"]) == "Eau gelée", "libellé du terrain gelé")

	# 2. Couvert lourd : un mur invoqué coupe la ligne de tir.
	gm.terrain = {}
	gm._refresh_board_markers()
	_park(gm, [tank, foe])
	gm._teleport_entity(foe, Vector2i(2, 5))
	gm._teleport_entity(tank, Vector2i(6, 5))
	check(is_equal_approx(gm.cover_factor(foe, tank), 1.0), "ligne dégagée sans mur")
	# Le Mage pouvait apparaître sur cette ligne au tirage initial.
	gm._teleport_entity(mage, Vector2i(4, 5))
	check(is_equal_approx(gm.cover_factor(foe, tank), StatEffects.COVER_MULT), "couvert partiel derrière le Mage")
	_park(gm, [tank, foe])
	check(is_equal_approx(gm.cover_factor(foe, tank), 1.0), "ligne dégagée après le départ du Mage")
	var wall: Dictionary = {"uid": 9001, "name": "Pilier", "team": "player", "x": 4, "y": 5,
		"current_pv": 95, "max_pv": 95, "terrain": true, "entity_type": "Summon"}
	gm.grid[5][4] = wall
	check(is_equal_approx(gm.cover_factor(foe, tank), StatEffects.HEAVY_COVER_MULT),
		"un mur dans la ligne = couvert lourd (×%.2f)" % StatEffects.HEAVY_COVER_MULT)
	gm.grid[5][4] = null

	# 3. Démoralisation : la mort du chef affaiblit ses troupes.
	Combat.add_status(mate, "chief", 999, 0.0)
	gm._refresh_board_markers()
	check(not Combat.has_status(mate, "demoralise"), "pas de démoralisation tant que le chef vit")
	var avant_dem: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	mate["current_pv"] = 0
	gm._check_deaths()
	check(Combat.has_status(foe, "demoralise"), "la troupe survivante est démoralisée")
	var apres_dem: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(apres_dem < avant_dem, "une troupe démoralisée frappe moins fort (%d < %d)" % [apres_dem, avant_dem])

	# 4. Focus d'équipe : chaque autre héros qui a frappé la cible ajoute +5 %.
	gm.turn_count = 7
	tank["focus_round"] = -1
	tank["focus_uids"] = []
	check(is_equal_approx(gm.focus_mult(mage, tank), 1.0), "aucun focus au premier coup")
	gm._register_focus(mage, tank)
	check(is_equal_approx(gm.focus_mult(mage, tank), 1.0), "le même héros ne se donne pas de bonus")
	check(is_equal_approx(gm.focus_mult(tank, tank), 1.05), "un second héros profite de +5 %")
	gm._register_focus(foe, tank)
	gm._register_focus(tank, tank)
	check(is_equal_approx(gm.focus_mult(mage, tank), 1.10), "deux autres assaillants : +10 %")
	gm._register_focus({"uid": 4242}, tank)
	check(is_equal_approx(gm.focus_mult(mage, tank), 1.15), "plafond à +15 %")
	gm.turn_count = 8
	check(is_equal_approx(gm.focus_mult(mage, tank), 1.0), "le focus se remet à zéro au round suivant")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
