extends SceneTree
## V476 : deux règles de positionnement — le guet (riposte sur le premier adversaire qui vient au
## contact) et l'encerclement (une cible prise sur deux côtés encaisse des dégâts majorés).
##
## Lancement : godot --headless --path . -s tests/test_encerclement_guet.gd

var fails: int = 0
var _messages: Array = []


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
	# Plateau nu : le terrain aléatoire (V477) coûterait des PM et fausserait les déplacements testés.
	gm.terrain = {}
	gm._refresh_board_markers()
	gm.message_requested.connect(func(txt: String) -> void: _messages.append(txt))

	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	check(not tank.is_empty() and by_class.has("Chasseur"), "équipe de test : Tank, Mage, Chasseur")
	if tank.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 1. L'étiquette [guet] est bien lue et reste invisible dans l'infobulle.
	var garde: Dictionary = _spell_named(gm._build_spells("Tank", 100), "Garde haute")
	var mur: Dictionary = _spell_named(gm._build_spells("Tank", 100), "Mur vivant")
	check(not garde.is_empty() and not mur.is_empty(), "postures de garde trouvées (Garde haute, Mur vivant)")
	if garde.is_empty() or mur.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return
	var p_garde: Dictionary = Combat.parse(garde)
	var p_mur: Dictionary = Combat.parse(mur)
	check(int(p_garde["guet"]) == 1 and int(p_mur["guet"]) == 1, "l'étiquette [guet] est lue sur les deux postures")
	check(Combat.describe(garde).find("[guet]") < 0, "l'étiquette technique n'apparaît pas dans l'infobulle")
	check(Combat.describe(garde).contains("Riposte"), "l'infobulle annonce la riposte")
	check(String(Combat.status_info("guet")["label"]) == "En garde", "statut « En garde » déclaré pour la fiche")

	# 2. Guet : la garde se pose par le sort, riposte une fois, puis se consomme.
	var foe: Dictionary = gm.enemies[0]
	var mate: Dictionary = gm.enemies[1]
	_park(gm, [tank, foe])
	gm._teleport_entity(tank, Vector2i(4, 4))
	gm.obstacles.clear()
	tank["current_pa"] = int(tank["max_pa"])
	tank["current_pm"] = int(tank["max_pm"])
	tank["casts"] = {}
	check(gm.cast_spell(tank, garde, Vector2i(4, 4)), "le Tank lance Garde haute")
	check(Combat.has_status(tank, "guet"), "… et se retrouve en garde")
	foe["max_pv"] = 2000
	foe["current_pv"] = 2000
	gm._teleport_entity(foe, Vector2i(8, 4))
	foe["current_pm"] = 3
	var pv_before: int = int(foe["current_pv"])
	_messages.clear()
	check(gm.try_move(foe, Vector2i(5, 4)), "un ennemi vient se coller au Tank")
	check(int(foe["current_pv"]) < pv_before, "… et encaisse la riposte (%d → %d PV)" % [pv_before, int(foe["current_pv"])])
	check(not Combat.has_status(tank, "guet"), "la garde est consommée par la riposte")
	var riposte_msg: bool = false
	for m: String in _messages:
		if m.contains("riposte"):
			riposte_msg = true
	check(riposte_msg, "le journal annonce la riposte")

	# 3. Sans garde, personne ne riposte.
	gm._teleport_entity(foe, Vector2i(8, 4))
	foe["current_pm"] = 3
	var pv2: int = int(foe["current_pv"])
	check(gm.try_move(foe, Vector2i(5, 4)), "l'ennemi revient au contact")
	check(int(foe["current_pv"]) == pv2, "sans garde, aucune riposte")

	# 4. Encerclement : la cible prise sur deux côtés encaisse des dégâts majorés.
	var tir: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Tir précis")
	check(not tir.is_empty(), "sort de test trouvé (Tir précis)")
	if not tir.is_empty():
		_park(gm, [tank, foe, mate])
		tank["current_pv"] = int(tank["max_pv"])
		tank["facing"] = Vector2i.ZERO        # pas de bonus de dos : on isole l'encerclement
		gm._teleport_entity(tank, Vector2i(4, 4))
		gm._teleport_entity(foe, Vector2i(4, 5))
		gm._teleport_entity(mate, Vector2i(0, 6))
		check(int(tank.get("flanked", 0)) == 1, "un seul assaillant : la cible n'est pas encerclée")
		var seul: int = gm.estimate_damage(foe, tir, tank)
		gm._teleport_entity(mate, Vector2i(4, 3))
		check(int(tank.get("flanked", 0)) >= 2, "deux assaillants sur deux côtés : cible encerclée")
		var encercle: int = gm.estimate_damage(foe, tir, tank)
		check(encercle > seul, "l'encerclement augmente les dégâts (%d > %d)" % [encercle, seul])
		gm._teleport_entity(mate, Vector2i(0, 6))
		check(gm.estimate_damage(foe, tir, tank) == seul, "le bonus disparaît quand l'encerclement se rompt")

	# 5. L'IA évite de se coller à une unité en garde (score de case).
	var tm: Node = (load("res://scripts/TurnManager.gd") as GDScript).new()
	tm.game_manager = gm
	tm.legacy_teams = []
	tm._cur_smart = true
	Combat.add_status(tank, "guet", 2, 0.0)
	var dmap: Dictionary = {}
	dmap[Vector2i(4, 5)] = 1
	dmap[Vector2i(4, 3)] = 1
	var pres: float = tm._cell_score(foe, Vector2i(4, 5), Vector2i(4, 4), dmap, 1, 1, 0)
	Combat.remove_status(tank, "guet")
	var loin: float = tm._cell_score(foe, Vector2i(4, 5), Vector2i(4, 4), dmap, 1, 1, 0)
	check(pres < loin, "l'IA évite la case collée à une unité en garde (%.0f < %.0f)" % [pres, loin])

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
