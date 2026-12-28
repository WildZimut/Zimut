extends SceneTree
## Phase 6.3 — vrais sorts du catalogue, avec et sans état d'un autre héros.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func _initialize() -> void:
	run.call_deferred()

func spell_of(gm: Node, hero: String, title: String) -> Dictionary:
	for s: Dictionary in gm._build_spells(hero, 100):
		if s.name == title:
			return s
	return {}

func run() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_slot = -1
	gm.set_combat_seed(603)
	for pair: Array in [
		["Sylvain", "Étreinte végétale", "Chasseur", "Tir ciblé", "root", 50],
		["Chasseur", "Flèche de feu", "Heal", "Colère céleste", "burn", 40],
		["Assassin", "Poison", "Sylvain", "Fouet épineux", "poison", 40],
	]:
		gm.set_custom_team([{"classe": pair[0]}, {"classe": pair[2]}])
		gm.init_grid()
		gm.init_entities()
		gm.obstacles.clear()
		gm.terrain.clear()
		for unit: Dictionary in gm.all_entities():
			gm.grid[unit.y][unit.x] = null
		var first: Dictionary = gm.players[0]
		var second: Dictionary = gm.players[1]
		var foe: Dictionary = gm.enemies[0]
		gm.enemies = [foe]
		for unit: Dictionary in [first, second, foe]:
			unit.x = 1 if unit == second else 4
			unit.y = 2 if unit == first else 4
			gm.grid[unit.y][unit.x] = unit
		foe.max_pv = 5000
		foe.current_pv = 5000
		gm.active_entity = first
		gm._refresh_board_markers()
		var opener := spell_of(gm, pair[0], pair[1])
		var answer := spell_of(gm, pair[2], pair[3])
		check(not opener.is_empty() and not answer.is_empty(), pair[3])
		if opener.is_empty() or answer.is_empty():
			continue
		var pos: Vector2i = gm.pos_of(foe)
		check(gm.cast_spell(first, opener, pos), "préparation " + str(pair[1]))
		gm.active_entity = second
		check(Combat.has_status(foe, pair[4]), "état " + str(pair[4]))
		check(gm.validate_cast(second, answer, pos) == "", "réponse licite " + str(pair[3]))
		var profile := Combat.parse(answer)
		check(Combat.synergy_pct(profile, foe, second.casts) == pair[5], "bonus catalogue")
		check(Combat.describe(answer).contains("+%d %%" % pair[5]), "bonus décrit")
		var before: int = gm.estimate_damage(second, answer, foe)
		var bounds: Vector2i = gm.estimate_damage_range(second, answer, foe)
		# Même focus, mêmes positions, seul l'état diffère.
		Combat.remove_status(foe, pair[4])
		check(Combat.synergy_pct(profile, foe, second.casts) == 0, "fin du bonus")
		check(before > gm.estimate_damage(second, answer, foe), "score IA " + str(pair[3]))
		check(bounds.x > gm.estimate_damage_range(second, answer, foe).x, "aperçu " + str(pair[3]))
	var follow := spell_of(gm, "Assassin", "Estoc rapide")
	if not follow.is_empty():
		check(Combat.synergy_pct(Combat.parse(follow), {}, {"Lame fatale": 1}) == 30, "enchaînement solo")
		check(Combat.synergy_pct(Combat.parse(follow), {}, {}) == 0, "aucun transfert de l'historique")
	else:
		check(false, "Estoc rapide absent")
	print("Phase 6.3 — erreurs ", failures)
	quit(1 if failures else 0)
