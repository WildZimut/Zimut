extends SceneTree
## V477 : terrain de combat (eau conductrice, hautes herbes), zone de contrôle permanente et zones
## en cône. Complète test_encerclement_guet (bonus de flanc) et test_sorts_placement (étiquettes).
##
## Lancement : godot --headless --path . -s tests/test_terrain.gd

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


## Éloigne du centre les unités qui ne participent pas au cas testé.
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
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées")
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()

	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	check(not tank.is_empty(), "équipe de test : Tank, Mage, Chasseur")
	if tank.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return
	var foe: Dictionary = gm.enemies[0]

	# 1. Table de terrain : deux natures, deux effets distincts.
	check(Combat.TERRAIN_TILES.has("eau") and Combat.TERRAIN_TILES.has("herbe"),
		"terrains déclarés (eau, hautes herbes)")
	check(Combat.terrain_info("eau")["label"] == "Eau" and Combat.terrain_info("herbe")["label"] == "Hautes herbes",
		"libellés de terrain pour la fiche")

	# 2. Eau conductrice : la magie frappe plus fort, le physique ne change pas.
	tank["facing"] = Vector2i.ZERO
	tank["current_pv"] = int(tank["max_pv"])
	_park(gm, [tank, foe])
	gm._teleport_entity(tank, Vector2i(5, 5))
	gm._teleport_entity(foe, Vector2i(8, 5))
	gm.terrain = {}
	gm._refresh_board_markers()
	var mag_sec: int = int(Combat.calc_damage(foe, tank, 100.0, "mag", 0.0, false, true)["dmg"])
	var phys_sec: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	gm.terrain = {Vector2i(5, 5): "eau"}
	gm._refresh_board_markers()
	check(String(tank.get("tile", "")) == "eau", "la cible dans l'eau porte son terrain")
	var mag_eau: int = int(Combat.calc_damage(foe, tank, 100.0, "mag", 0.0, false, true)["dmg"])
	var phys_eau: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(mag_eau > mag_sec, "eau conductrice : dégâts magiques amplifiés (%d > %d)" % [mag_eau, mag_sec])
	check(phys_eau == phys_sec, "eau : dégâts physiques inchangés (%d)" % phys_eau)
	var glace: Dictionary = _spell_named(gm._build_spells("Mage", 100), "Trait de glace")
	if not glace.is_empty():
		var est_eau: int = gm.estimate_damage(foe, glace, tank)
		gm.terrain = {}
		gm._refresh_board_markers()
		var est_sec: int = gm.estimate_damage(foe, glace, tank)
		check(est_eau > est_sec, "l'aperçu de dégâts suit le terrain (%d > %d)" % [est_eau, est_sec])

	# 3. Hautes herbes : couvert contre les tirs, sans effet au corps à corps.
	gm.terrain = {Vector2i(5, 5): "herbe"}
	gm._refresh_board_markers()
	var phys_herbe_loin: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(phys_herbe_loin < phys_sec, "hautes herbes : tirs atténués (%d < %d)" % [phys_herbe_loin, phys_sec])
	gm._teleport_entity(foe, Vector2i(6, 5))
	var phys_herbe_cac: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	gm.terrain = {}
	gm._refresh_board_markers()
	var phys_sec_cac: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(phys_herbe_cac == phys_sec_cac, "hautes herbes : aucun effet au corps à corps (%d)" % phys_herbe_cac)

	# 4. Déplacement : l'eau coûte 2 PM, la zone de contrôle aussi.
	gm.terrain = {}
	gm._refresh_board_markers()
	_park(gm, [tank, foe])
	gm._teleport_entity(tank, Vector2i(5, 5))
	gm._teleport_entity(foe, Vector2i(0, 0))
	tank["current_pm"] = 4
	var reach: Dictionary = gm.compute_reach(tank)
	check(int(reach["cost"].get(Vector2i(6, 5), 99)) == 1, "sol normal : 1 PM pour une case")
	check(int(reach["cost"].get(Vector2i(4, 5), 99)) == 1, "sans ennemi au contact : 1 PM")
	gm.terrain = {Vector2i(6, 5): "eau"}
	reach = gm.compute_reach(tank)
	check(int(reach["cost"].get(Vector2i(6, 5), 99)) == 2, "l'eau coûte 2 PM à traverser")
	gm.terrain = {}
	gm._teleport_entity(foe, Vector2i(6, 5))
	reach = gm.compute_reach(tank)
	check(int(reach["cost"].get(Vector2i(4, 5), 99)) == 2, "zone de contrôle : quitter le contact coûte 2 PM")

	# 5. Zone en cône : éventail plein ouvert depuis le lanceur (7 cases à r = 3, 12 à r = 4).
	var cone3: Array[Vector2i] = Combat.zone_cells(Vector2i(20, 20), 3, "cone", 41, Vector2i(20, 23))
	check(cone3.size() == 7, "cône 3 : 7 cases (%d)" % cone3.size())
	var cone4: Array[Vector2i] = Combat.zone_cells(Vector2i(20, 20), 4, "cone", 41, Vector2i(20, 24))
	check(cone4.size() == 12, "cône 4 : 12 cases (%d)" % cone4.size())
	var devant: bool = true
	for c: Vector2i in cone3:
		if c.y >= 20:
			devant = false
	check(devant, "le cône s'ouvre devant le lanceur (aucune case derrière)")
	var lateraux: bool = false
	for c: Vector2i in cone3:
		if c.x != 20:
			lateraux = true
	check(lateraux and cone3.has(Vector2i(20, 19)), "le cône s'élargit sur les côtés")

	# 6. Données : deux sorts déclarent une zone en cône.
	var disp: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Tir de dispersion")
	if not disp.is_empty():
		check(String(Combat.parse(disp)["zone_shape"]) == "cone", "Tir de dispersion : zone en cône")
	var vague: Dictionary = _spell_named(gm._build_spells("Invocateur", 100), "Vague spectrale")
	if not vague.is_empty():
		check(String(Combat.parse(vague)["zone_shape"]) == "cone", "Vague spectrale : zone en cône")
	check(Combat.describe({"name": "x", "effect": "10 dégâts [zone cone 3]", "range": 5}).find("cône") >= 0,
		"l'infobulle nomme la zone en cône")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
