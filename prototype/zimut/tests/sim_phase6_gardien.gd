extends "res://tests/test_phase6_sylve.gd"
## Recette longue, après intégration du Gardien (#726).
## Les graines illustrent quatre victoires possibles, sans estimation du taux de victoire.
## Aucun slot ni bonus synthétique. Le niveau et les objets suivent les règles de la partie.

var room_layout := {}
var survey := false
var results := {}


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
	var room: GDScript = load("res://scripts/adventure_iso/AdvIsoRoom.gd")
	var scene: Dictionary = room.build("Forêt", room.kind_for("Forêt"), 4)
	room_layout = scene.layout
	scene.root.free()
	survey = OS.get_cmdline_user_args().has("serie_iso")
	if survey:
		# Série fixe, défaites incluses. Une partie inachevée reste une erreur.
		for value in range(802, 824):
			for hero in ["Tank", "Chasseur"]:
				for esc in [true, false]:
					run_battle(true, esc, value, hero)
					await process_frame
		for strategy in results:
			var r: Dictionary = results[strategy]
			print("ISO · ", strategy, " · combats ", r.total, " · victoires ", r.wins,
					" · contres ", r.counters, " · victoires avec contre ", r.both)
			check(r.total == 44, "série ISO complète")
	else:
		for config in [[false, true, 803, "Tank"], [false, false, 803, "Tank"],
				[true, true, 809, "Chasseur"], [true, false, 822, "Chasseur"]]:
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
	if iso:
		gm.grid_size = room_layout.n
	gm.init_grid()
	if iso:
		gm.obstacles = room_layout.obs.duplicate()
		for c in gm.terrain.keys():
			if gm.obstacles.has(c):
				gm.terrain.erase(c)
		gm.board_shape = "square"
		gm.proc_monsters = true
	gm.init_entities()
	if iso:
		place_room(combat_seed)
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
				var target: Dictionary = gm.entity_at(action.cell)
				if not gm.cast_spell(unit, action.spell, action.cell):
					check(false, "sort refusé")
					break
				acted = true
				if not target.is_empty() and target.team != unit.team:
					ai._focus[unit.team] = target.uid
				if not escape and counter and exposed(boss):
					reacted = true
		if not gm.game_over and not gm.active_entity.is_empty():
			if not Combat.has_status(unit, "stun"):
				ai._pivot_toward_foe(unit)
				ai._maybe_prepare(unit)
			gm.end_current_turn()
		# Ignorer uniquement les délais de présentation du combat.
		gm._epoch += 1
		gm.advance_turn()
		if escape and moved_out and exposed(boss) and Combat.has_status(boss, "stun"):
			reacted = true
	var label := "%s · %s · %d" % ["ISO" if iso else "Classique", "sortie" if escape else "frappe", combat_seed]
	print(label, " · ", hero, " · objets équipés ", equipped, " · rounds ", gm.turn_count, " · contre ", reacted, " · victoire ", gm.victory)
	if survey:
		check(gm.game_over, label + " · combat terminé")
		var strategy := "sortie" if escape else "frappe"
		if not results.has(strategy):
			results[strategy] = {"total":0, "wins":0, "counters":0, "both":0}
		var r: Dictionary = results[strategy]
		r.total += 1
		r.wins += int(gm.victory)
		r.counters += int(reacted)
		r.both += int(reacted and gm.victory)
	else:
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
		# Hors de la zone, garder les soins et les attaques sur les sbires.
		if fallback.get("type") == "cast":
			var profile := Combat.parse(fallback.spell)
			if profile.kind != "attack" or not gm._attack_targets(unit, profile, fallback.cell, fallback.spell).has(boss):
				return fallback
		return {}
	for spell: Dictionary in unit.spells:
		if Combat.parse(spell).kind == "attack" and gm.validate_cast(unit, spell, gm.pos_of(boss)) == "":
			return {"type":"cast", "spell":spell, "cell":gm.pos_of(boss)}
	return fallback

# Reprendre la géométrie, les sbires et les PV de la salle. Seule la graine
# du placement est fixée ici pour reproduire exactement chaque départ.
func place_room(combat_seed: int) -> void:
	var scene: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	var arena: Node = scene.new()
	arena.gm = gm
	for foe: Dictionary in gm.enemies:
		foe.max_pv = roundi(foe.max_pv * scene.ENEMY_HP_ISO)
		foe.current_pv = foe.max_pv
	var rng := RandomNumberGenerator.new()
	rng.seed = combat_seed
	var units: Array = gm.players + gm.summons + gm.enemies
	for unit: Dictionary in units:
		var old: Vector2i = gm.pos_of(unit)
		gm.grid[old.y][old.x] = null
	var free: Array[Vector2i] = arena._free_cells()
	var taken := {}
	for unit: Dictionary in units:
		var at: Vector2i = arena._random_spot(free, taken, rng)
		if at.x < 0:
			check(false, "placement impossible")
			break
		arena._put(unit, at)
		taken[at] = true
	for unit: Dictionary in units:
		arena._face_nearest_foe(unit)
	gm._refresh_grid()
	arena.free()
