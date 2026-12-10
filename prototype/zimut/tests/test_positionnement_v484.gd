extends SceneTree
## V484-V487 : positionnement avancé — orientation payante, ligne de front (adjacence), sorts annoncés
## ([annonce] : la zone frappe au tour suivant) et constructions destructibles.
##
## Lancement : godot --headless --path . -s tests/test_positionnement_v484.gd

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
	gm.dangers = []
	gm._refresh_board_markers()

	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	var mage: Dictionary = by_class.get("Mage", {})
	var foe: Dictionary = gm.enemies[0]
	var mate: Dictionary = gm.enemies[1]
	check(not tank.is_empty() and not mage.is_empty(), "équipe de test prête (Tank, Mage)")
	if tank.is_empty() or mage.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 1. Orientation payante : première orientation offerte, puis 1 PM par quart de tour.
	_park(gm, [tank, foe, mate])
	gm._teleport_entity(tank, Vector2i(4, 4))
	tank["facing"] = Vector2i.ZERO
	tank["current_pm"] = 3
	check(gm.pivot_unit(tank), "la première orientation est offerte")
	check(tank["facing"] == Vector2i(1, 0) and int(tank["current_pm"]) == 3,
		"premier quart gratuit (orientation %s, %d PM)" % [str(tank["facing"]), int(tank["current_pm"])])
	check(gm.pivot_unit(tank), "pivoter d'un quart de tour")
	check(tank["facing"] == Vector2i(0, 1) and int(tank["current_pm"]) == 2,
		"chaque quart de tour coûte 1 PM (orientation %s, %d PM)" % [str(tank["facing"]), int(tank["current_pm"])])
	tank["current_pm"] = 0
	check(not gm.pivot_unit(tank), "sans PM, plus de rotation")
	check(tank["facing"] == Vector2i(0, 1), "l'orientation ne change pas sans PM")

	# 2. Ligne de front : allié au contact = couvert mutuel, isolement = frappe plus fort.
	_park(gm, [tank, foe, mage])
	gm._teleport_entity(tank, Vector2i(5, 5))
	gm._teleport_entity(mage, Vector2i(5, 6))
	gm._teleport_entity(foe, Vector2i(5, 9))
	gm._teleport_entity(mate, Vector2i(0, 0))
	# V498 : une place prise ne disparaît plus de la grille quand un allié part d'une case périmée.
	check(int(gm.entity_at(Vector2i(5, 5)).get("uid", -1)) == int(tank["uid"]),
		"téléporter un allié ne chasse pas l'unité de sa case")
	gm._refresh_board_markers()
	check(bool(tank.get("bond", false)) and bool(mage.get("bond", false)),
		"deux alliés au contact : ligne de front")
	check(not bool(tank.get("lonely", false)), "l'unité au contact n'est pas isolée")
	check(bool(foe.get("lonely", false)), "l'ennemi esseulé est isolé")
	gm._teleport_entity(mage, Vector2i(0, 4))
	gm._refresh_board_markers()
	check(not bool(tank.get("bond", false)) and bool(tank.get("lonely", false)),
		"allié parti : le héros devient isolé")

	# Le marqueur se traduit bien en dégâts (dos et encerclement neutralisés : facing 0, aucun contact).
	tank["facing"] = Vector2i.ZERO
	tank["bond"] = false
	tank["lonely"] = false
	foe["bond"] = false
	foe["lonely"] = false
	var neutre: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	foe["lonely"] = true
	var isole: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	foe["lonely"] = false
	tank["bond"] = true
	var couvert: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(isole > neutre, "isolé : +8 % de dégâts (%d > %d)" % [isole, neutre])
	check(couvert < neutre, "en ligne de front : −8 % subis (%d < %d)" % [couvert, neutre])

	# 3. Zone annoncée : rien n'est frappé au lancer, la zone frappe au tour suivant du lanceur.
	var onde: Dictionary = _spell_named(Combat.enemy_spells("Troll", 40), "Onde de choc")
	check(not onde.is_empty(), "sort annoncé trouvé (Onde de choc)")
	if onde.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return
	check(bool(Combat.parse(onde)["annonce"]), "l'étiquette [annonce] est lue")
	check(Combat.describe(onde).find("[") < 0, "l'étiquette n'apparaît pas dans l'infobulle")
	check(Combat.describe(onde).contains("tour suivant"), "l'infobulle annonce le délai")
	gm.dangers = []
	_park(gm, [tank, foe])
	gm._teleport_entity(foe, Vector2i(5, 4))
	gm._teleport_entity(tank, Vector2i(5, 6))
	tank["current_pv"] = int(tank["max_pv"])
	tank["facing"] = Vector2i.ZERO
	foe["current_pa"] = 9
	foe["casts"] = {}
	gm._refresh_board_markers()
	var pv_avant: int = int(tank["current_pv"])
	check(gm.cast_spell(foe, onde, Vector2i(5, 6)), "le Troll peut annoncer son onde de choc")
	check(gm.dangers.size() == 1, "une zone annoncée est en attente (%d)" % gm.dangers.size())
	check(int(tank["current_pv"]) == pv_avant,
		"rien n'est frappé à l'annonce (%d PV)" % int(tank["current_pv"]))
	if gm.dangers.size() == 1:
		check((gm.dangers[0]["cells"] as Array).has(Vector2i(5, 6)), "la zone annoncée couvre la cible")
	gm._resolve_dangers(foe)
	check(int(tank["current_pv"]) < pv_avant,
		"la zone frappe au tour suivant (%d → %d PV)" % [pv_avant, int(tank["current_pv"])])
	check(gm.dangers.is_empty(), "la zone est consommée")

	# 4. Constructions destructibles : un tir qui traverse un mur l'use jusqu'à l'effondrement.
	_park(gm, [tank, foe, mage])
	gm.terrain = {}
	gm._teleport_entity(foe, Vector2i(2, 5))
	gm._teleport_entity(tank, Vector2i(6, 5))
	var mur: Dictionary = {"uid": 9100, "name": "Pilier (inv.)", "team": "player", "x": 4, "y": 5,
		"current_pv": 40, "max_pv": 40, "defense": 0, "force": 0, "agility": 0, "intelligence": 0,
		"terrain": true, "entity_type": "Summon", "statuses": [], "owner": int(tank["uid"])}
	gm.grid[5][4] = mur
	gm.summons.append(mur)
	gm._refresh_board_markers()
	check(int(gm._crossed_construction(foe, tank).get("uid", -1)) == 9100, "la construction est sur la ligne de tir")
	check(is_equal_approx(gm.cover_factor(foe, tank), StatEffects.HEAVY_COVER_MULT),
		"le mur coupe la ligne (couvert lourd)")
	var pv_mur: int = int(mur["current_pv"])
	gm._chip_construction(foe, tank, 100)
	check(int(mur["current_pv"]) < pv_mur, "le tir use le mur (%d → %d PV)" % [pv_mur, int(mur["current_pv"])])
	gm._chip_construction(foe, tank, 100)
	check(int(mur["current_pv"]) <= 0, "à force, le mur tombe (%d PV)" % int(mur["current_pv"]))
	gm._check_deaths()
	check(gm.grid[5][4] == null, "la case de la construction est libérée")
	check(is_equal_approx(gm.cover_factor(foe, tank), 1.0), "le couvert lourd disparaît avec le mur")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
