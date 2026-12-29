extends "res://tests/test_phase6_sylve.gd"
## Recette longue, après intégration du Gardien (#726).
## Les graines illustrent quatre victoires possibles, sans estimation du taux de victoire.
## Aucun slot ni bonus synthétique. Le niveau et les objets suivent les règles de la partie.

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	if not gm.has_method("_announce_roots"):
		print("Gardien de la Sylve absent. Rejouer après intégration de la PR 726.")
		quit(2)
		return
	ai = load("res://scripts/TurnManager.gd").new()
	ai.game_manager = gm
	gm.auto_mode = true
	for config in [[false, true, 802, "Tank"], [false, false, 802, "Tank"],
			[true, true, 802, "Chasseur"], [true, false, 802, "Chasseur"]]:
		run_battle(config[0], config[1], config[2], config[3])
		await process_frame
	ai.free()
	print("Gardien · erreurs ", failures)
	quit(int(failures > 0))


func run_battle(iso: bool, escape: bool, combat_seed: int, hero: String) -> void:
	setup(0, iso, hero, combat_seed - 801)
	var data: Dictionary = gm.active_save
	data.roster[hero] = pm._new_entry(12)
	pm.ensure_roster(data)
	var ally := "Tank" if hero == "Chasseur" else "Chasseur"
	data.player.level = 12
	check(HeroUnlock.unlock(data, ally), "recrutement")
	data.roster[ally] = pm._new_entry(12)
	pm.rebuild_team(data, [hero, ally])
	pm._rng.seed = 61234
	for level in range(1, 13):
		data.inventory.append_array(pm._roll_loots(level))
	var equipped: int = pm.auto_equip(data)
	var adv: Dictionary = data.adventure
	adv.pending_challenge = "foret_sylve,45,27"
	adv.pending_level = 12
	adv.dungeon_rooms = {"Forêt": 4}
	gm.set_custom_team([{"classe":hero}, {"classe":ally}])
	# Le profil des sbires et le délai des annonces dépendent des identifiants.
	# Simuler un premier combat quelle que soit la position du cas dans la série.
	gm._uid_counter = 0
	gm.set_combat_seed(combat_seed)
	gm.init_grid()
	gm.init_entities()
	var bosses: Array = gm.enemies.filter(func(e: Dictionary) -> bool: return e.get("boss", false))
	if bosses.size() != 1 or gm.players.size() != 2:
		check(false, "un gardien et deux héros")
		return
	var boss: Dictionary = bosses[0]
	var reacted := false
	var moved_out := false
	ai._focus.clear()
	gm.start_battle()
	var turns := 0
	while not gm.game_over and gm.turn_count < 35 and turns < 170:
		turns += 1
		var unit: Dictionary = gm.active_entity
		var acted := false
		var prev := Vector2i(-1, -1)
		for step in range(14):
			if unit.is_empty() or gm.game_over or not gm.is_alive(unit) or Combat.has_status(unit, "stun"):
				break
			var action: Dictionary = ai.plan(unit, acted, prev)
			var counter: bool = unit.entity_type == "Player" and boss.has("roots_armed")
			if counter:
				action = response(unit, boss, escape, action)
			if action.is_empty():
				break
			if action.type == "move":
				prev = gm.pos_of(unit)
				if not gm.try_move(unit, action.cell):
					check(false, "déplacement refusé")
					break
				if escape and counter and not gm.danger_at(gm.pos_of(unit), unit.team):
					moved_out = true
			else:
				prev = Vector2i(-1, -1)
				if not gm.cast_spell(unit, action.spell, action.cell):
					check(false, "sort refusé")
					break
				acted = true
				if not escape and counter and exposed(boss):
					reacted = true
		if not gm.game_over and not gm.active_entity.is_empty():
			if not gm.pending_danger_of(unit):
				ai._pivot_toward_foe(unit)
			ai._maybe_prepare(unit)
			gm.end_current_turn()
		# Ignorer uniquement les délais de présentation du combat.
		gm._epoch += 1
		gm.advance_turn()
		if escape and moved_out and exposed(boss):
			reacted = true
	var label := "%s · %s · %d" % ["ISO" if iso else "Classique", "sortie" if escape else "frappe", combat_seed]
	print(label, " · objets équipés ", equipped, " · rounds ", gm.turn_count, " · contre ", reacted, " · victoire ", gm.victory)
	check(reacted and gm.victory and gm.game_over, label)
	if not gm.victory or not gm.game_over:
		return
	# active_slot = -1. Enregistrer le résultat uniquement dans le dictionnaire de test.
	pm.register_victory(data, gm._combat_result_info())
	var result: Dictionary = data.last_result.dungeon
	check(result.cleared and result.first_clear and data.adventure.pending_challenge == "", "salle terminée")
	check(result.gold > 0 and result.stone_roll in ["won", "missed"], "récompense du donjon")
	check((result.stone_roll == "won") == Stones.has(data, "Forêt"), "pierre conforme au tirage")


func exposed(boss: Dictionary) -> bool:
	return not boss.has("roots_armed") and gm.is_alive(boss) and Combat.has_status(boss, "def_down")


func response(unit: Dictionary, boss: Dictionary, escape: bool, fallback: Dictionary) -> Dictionary:
	if escape:
		if gm.danger_at(gm.pos_of(unit), unit.team):
			for c: Vector2i in gm.move_cells(unit):
				if not gm.danger_at(c, unit.team) and c != gm.pos_of(unit):
					return {"type":"move", "cell":c}
		return {}
	for spell: Dictionary in unit.spells:
		if Combat.parse(spell).kind == "attack" and gm.validate_cast(unit, spell, gm.pos_of(boss)) == "":
			return {"type":"cast", "spell":spell, "cell":gm.pos_of(boss)}
	return fallback
