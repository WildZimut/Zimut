extends SceneTree
## Phase 6.8 · Le regroupement propose les mêmes cases que le placement manuel.
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors < 8:
			printerr("ÉCHEC ", label)


func positions(gm: Node, units: Array) -> Array:
	var result := []
	for unit: Dictionary in units:
		result.append(gm.pos_of(unit))
		check(gm.entity_at(gm.pos_of(unit)) == unit, "occupant de la grille")
	return result


func run() -> void:
	var gm: Node = root.get_node("GameManager")
	var room: GDScript = load("res://scripts/adventure_iso/AdvIsoRoom.gd")
	var scene: Dictionary = room.build("Forêt", room.kind_for("Forêt"), 4)
	var arena: Node = load("res://scripts/adventure_iso/IsoCombat.gd").new()
	arena.gm = gm
	arena.dungeon_key = "Forêt"
	arena.room_no = 4
	gm.active_slot = -1
	gm.grid_size = scene.layout.n
	gm.init_grid()
	gm.obstacles = scene.layout.obs.duplicate()
	scene.root.free()
	gm.enemies = []
	gm.players = []
	gm.summons = []
	var uid := 0
	for role: String in ["Gardien", "Sbire", "Sbire", "Sbire", "Chasseur", "Tank", "Heal"]:
		uid += 1
		var team := "enemy" if uid <= 4 else "player"
		var unit := {"uid":uid, "team":team, "classe":role, "current_pv":50, "x":-1, "y":-1}
		if team == "enemy":
			gm.enemies.append(unit)
		else:
			gm.players.append(unit)
	var third: Dictionary = gm.players.pop_back()
	var tank: Dictionary = gm.players.pop_back()
	check(not arena._line_available(), "solo")
	gm.players.append(tank)
	arena.room_no = 3
	check(not arena._line_available(), "autres salles")
	arena.room_no = 4
	arena.dungeon_key = "Forêt#2"
	check(not arena._line_available(), "autres donjons")
	arena.dungeon_key = "Forêt"
	var rng := RandomNumberGenerator.new()
	rng.seed = 61234
	arena._build_place_ui()
	var button: Button = arena._line_button
	var panel: CanvasLayer = arena._place_ui
	arena.remove_child(panel)
	root.add_child(panel)
	await process_frame
	await process_frame
	var row: HBoxContainer = button.get_parent()
	check(row.get_child_count() == 3 and row.get_combined_minimum_size().x <= 660, "trois commandes dans le bandeau")
	check(button.size.y >= 84 and not row.get_child(0).get_global_rect().intersects(button.get_global_rect()), "taille et séparation du bouton")
	var changed := 0
	for count in [2, 3]:
		if count == 3:
			gm.players.append(third)
		for trial in range(100):
			arena._place_teams(rng)
			arena._roll_starts(rng)
			var allies := positions(gm, gm.players)
			var foes := positions(gm, gm.enemies)
			var blue: Dictionary = arena._starts.duplicate()
			arena._placing = false
			if not button.disabled:
				button.pressed.emit()
			check(positions(gm, gm.players) == allies, "hors placement")
			arena._placing = true
			button.pressed.emit()
			var grouped := positions(gm, gm.players)
			if grouped != allies:
				changed += 1
				check(button.text == "Annuler" and not button.disabled, "annulation disponible")
			else:
				check(button.disabled and button.text == "Déjà groupés", "aucun déplacement utile")
			for c: Vector2i in grouped:
				check((blue.has(c) or allies.has(c)) and not arena._starts.has(c), "case autorisée")
			for c: Vector2i in arena._starts:
				check(gm.entity_at(c).is_empty() and not gm.obstacles.has(c), "case bleue libre")
			check(arena._starts.size() == blue.size() and positions(gm, gm.enemies) == foes, "sans relance")
			if not button.disabled:
				button.pressed.emit()
			check(positions(gm, gm.players) == allies and arena._starts == blue, "annulation complète")
			check(positions(gm, gm.enemies) == foes, "aucun ennemi déplacé")
			arena._toggle_line()
			arena._roll_starts(rng)
			check(arena._previous_line.is_empty() and not button.disabled and button.text == "Grouper", "relance sans annulation périmée")
	check(changed > 0, "au moins une proposition différente")
	panel.free()
	arena.free()
	print("Placement · 200 essais · propositions différentes ", changed, " · erreurs ", errors)
	quit(int(errors > 0))
