extends SceneTree
## V479-V480 : aura de chef, couvert partiel (tir à travers une case occupée) et objectif « tenir la
## rune » du centre du plateau.
##
## Lancement : godot --headless --path . -s tests/test_aura_rune.gd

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
	var pm: Node = root.get_node("ProgressionManager")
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

	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	var foe: Dictionary = gm.enemies[0]
	var mate: Dictionary = gm.enemies[1]
	check(not tank.is_empty(), "équipe de test prête")
	if tank.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 1. Aura de chef : +15 % de dégâts et −10 % subis dans un rayon de 2 cases.
	tank["facing"] = Vector2i.ZERO
	_park(gm, [tank, foe, mate])
	gm._teleport_entity(foe, Vector2i(4, 4))
	gm._teleport_entity(mate, Vector2i(5, 4))
	gm._teleport_entity(tank, Vector2i(4, 8))
	gm._refresh_board_markers()
	check(not bool(mate.get("aura", false)), "sans chef, aucune aura")
	var sans_aura: int = int(Combat.calc_damage(mate, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	Combat.add_status(foe, "chief", 999, 0.0)
	gm._refresh_board_markers()
	check(bool(mate.get("aura", false)), "un allié à 1 case du chef profite de l'aura")
	check(not bool(foe.get("aura", false)), "le chef ne s'inspire pas lui-même")
	var avec_aura: int = int(Combat.calc_damage(mate, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(avec_aura > sans_aura, "l'aura augmente les dégâts des troupes (%d > %d)" % [avec_aura, sans_aura])
	gm._teleport_entity(mate, Vector2i(8, 8))
	gm._refresh_board_markers()
	check(not bool(mate.get("aura", false)), "l'aura ne porte pas à travers tout le plateau")
	var tank_aura_hit: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	tank["aura"] = true
	var protege: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	tank["aura"] = false
	check(protege < tank_aura_hit, "une cible sous aura encaisse moins (%d < %d)" % [protege, tank_aura_hit])

	# 2. Couvert partiel : un tir qui traverse une case occupée perd 20 %.
	var tir: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Tir précis")
	_park(gm, [tank, foe, mate])
	gm._teleport_entity(foe, Vector2i(2, 5))
	gm._teleport_entity(tank, Vector2i(5, 5))
	gm._teleport_entity(mate, Vector2i(9, 9))
	gm._refresh_board_markers()
	check(is_equal_approx(gm.cover_factor(foe, tank), 1.0), "ligne dégagée : aucun couvert")
	var degage: int = gm.estimate_damage(foe, tir, tank)
	gm._teleport_entity(mate, Vector2i(3, 5))
	check(is_equal_approx(gm.cover_factor(foe, tank), StatEffects.COVER_MULT), "un allié dans la ligne couvre la cible (×0,8)")
	var couvert: int = gm.estimate_damage(foe, tir, tank)
	check(couvert < degage, "l'aperçu de dégâts tient compte du couvert (%d < %d)" % [couvert, degage])
	gm._teleport_entity(mate, Vector2i(3, 6))
	check(is_equal_approx(gm.cover_factor(foe, tank), 1.0), "un allié à côté de la ligne ne couvre pas")

	# 3. Objectif « tenir la rune » : case au centre, perdue si personne ne la tient au round 3.
	gm._setup_objective_and_synergies()
	gm.fight_objective = {"kind": "hold", "label": "Tenir la rune", "gold": 10, "resources": {}, "reward_text": "+10 or"}
	gm.objective_cell = gm._pick_rune_cell()
	gm._rune_lost = false
	check(gm.objective_cell.x >= 0, "la rune est placée (%s)" % str(gm.objective_cell))
	check(gm.is_free(gm.objective_cell), "la rune se pose sur une case libre, jamais sous un héros")
	check(not gm._rune_held(), "rune libre au départ")
	gm._teleport_entity(tank, gm.objective_cell)
	check(gm._rune_held(), "un héros sur la rune la tient")
	gm.turn_count = 2
	gm._check_objective_hold()
	check(not gm._rune_lost, "avant le round 3, l'objectif n'est pas encore perdu")
	gm._teleport_entity(tank, Vector2i(0, 0))
	gm.turn_count = 3
	gm._check_objective_hold()
	check(gm._rune_lost, "rune lâchée au round 3 : objectif perdu")
	var statut: Array = gm.objectives_status()
	var ko: bool = false
	for o: Dictionary in statut:
		if String(o.get("label", "")) == "Tenir la rune":
			ko = String(o.get("state", "")) == "ko"
	check(ko, "le panneau d'objectifs affiche l'échec")
	check(pm._objective_met({"kind": "hold"}, {"rune_held": true}), "objectif « rune » validé si elle est tenue")
	check(not pm._objective_met({"kind": "hold"}, {"rune_held": false}), "objectif « rune » manqué sinon")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
