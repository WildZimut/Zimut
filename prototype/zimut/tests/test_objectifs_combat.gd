extends SceneTree
## Passe 02 (03) : objectifs de victoire alternatifs — survivre N rounds, protéger un allié,
## tenir une case N rounds. Chaque objectif atteint → victoire ; échec (protégé KO) → défaite ;
## objectif absent → élimination classique (rétro-compatibilité).
## Lancement : godot --headless --path . -s tests/test_objectifs_combat.gd
var fails: int = 0
var _ended: Array = []
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _fresh_gm() -> Node:
	var gm: Node = root.get_node("GameManager")
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.set_combat_seed(31)
	gm.game_over = false
	gm.victory = false
	gm.combat_stats = {}
	gm.turn_count = 1
	gm.current_turn = 0
	gm.active_entity = {}
	gm._turn_index = -1
	gm.turn_order = []
	gm.graveyard = []
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	gm.dangers = []
	_ended.clear()
	return gm


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.game_ended.connect(func(v: bool) -> void: _ended.append(v))

	# ── 1) survive : survivre 2 rounds (valeur de test) → victoire, sans tuer personne
	_fresh_gm()
	gm.set_combat_goal({"kind": "survive", "rounds": 2})
	gm.start_battle()
	check(not gm.game_over and not gm.combat_goal.is_empty(), "combat lancé avec l'objectif « survive »")
	check(not gm.objectives_status().is_empty() and String((gm.objectives_status()[0] as Dictionary)["icon"]) == "⚑",
		"l'objectif de victoire s'affiche en tête du panneau HUD")
	gm.turn_count = 2
	gm._round_events()
	check(_ended.is_empty(), "après le round 1 : le combat continue")
	gm.turn_count = 3
	gm._round_events()
	check(_ended == [true] and gm.victory and gm.game_over, "2 rounds survécus → VICTOIRE (sans tuer tous les ennemis)")
	gm.clear_combat_goal()

	# ── 2) protect : le protégé tombe → défaite immédiate ; un autre héros KO → combat continue
	_fresh_gm()
	gm.set_combat_goal({"kind": "protect"})
	gm.start_battle()
	var prot: Dictionary = gm.players[0]
	check(int(gm._protect_uid) == int(prot["uid"]), "protégé désigné (chef d'équipe par défaut)")
	gm.remove_entity_from_grid(gm.players[1])
	check(_ended.is_empty() and not gm.game_over, "la mort d'un autre héros ne conclut pas l'objectif « protect »")
	gm.remove_entity_from_grid(prot)
	check(_ended == [false] and not gm.victory and gm.game_over, "protégé KO → DÉFAITE immédiate")
	gm.clear_combat_goal()

	# ── 3) hold : tenir la rune 2 rounds de suite → victoire ; rune perdue → compteur remis à zéro
	_fresh_gm()
	gm.set_combat_goal({"kind": "hold", "rounds": 2})
	gm.start_battle()
	check(gm.objective_cell.x >= 0, "rune dorée posée pour l'objectif « hold »")
	var holder: Dictionary = gm.players[0]
	gm._teleport_entity(holder, gm.objective_cell)
	gm.turn_count = 2
	gm._round_events()
	check(_ended.is_empty() and int(gm._goal_hold) == 1, "round 1 tenu : compteur à 1")
	gm.turn_count = 3
	gm._round_events()
	check(_ended == [true] and gm.victory, "2 rounds consécutifs tenus → VICTOIRE")
	gm.clear_combat_goal()

	# ── 3b) rune perdue en cours de route : le compteur repart de zéro
	_fresh_gm()
	gm.set_combat_goal({"kind": "hold", "rounds": 2})
	gm.start_battle()
	gm._teleport_entity(gm.players[0], gm.objective_cell)
	gm.turn_count = 2
	gm._round_events()
	check(int(gm._goal_hold) == 1, "round tenu : compteur à 1")
	gm._teleport_entity(gm.players[0], Vector2i(0, 0))
	gm.turn_count = 3
	gm._round_events()
	check(_ended.is_empty() and int(gm._goal_hold) == 0, "rune perdue : compteur remis à zéro, combat continue")
	gm.clear_combat_goal()

	# ── 4) rétro-compatibilité : objectif absent → élimination classique uniquement
	_fresh_gm()
	gm.start_battle()
	check(gm.combat_goal.is_empty(), "objectif absent : élimination (rétro-compatible)")
	gm.remove_entity_from_grid(gm.enemies[0])
	check(_ended.is_empty() and not gm.game_over, "un ennemi vaincu ne suffit pas à conclure")
	for e: Dictionary in gm.enemies.duplicate():
		if gm.is_alive(e):
			gm.remove_entity_from_grid(e)
	check(_ended == [true] and gm.victory, "tous les ennemis KO → victoire classique conservée")

	# ── 5) set_combat_goal rejette les kinds inconnus (défaut sûr = élimination)
	_fresh_gm()
	gm.set_combat_goal({"kind": "inconnu", "rounds": 9})
	check(gm.combat_goal.is_empty(), "objectif inconnu refusé (repli élimination)")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
