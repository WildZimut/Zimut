extends SceneTree
## Phase 6.2 — bornes du terrain existant, communes aux deux camps.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_slot = -1
	gm.set_combat_seed(602)
	gm.set_custom_team([{"classe": "Mage"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	gm.terrain.clear()
	# Positions fixes pour dissocier les limites de zone du placement aléatoire.
	for unit: Dictionary in gm.all_entities():
		gm.grid[unit.y][unit.x] = null
	var mage: Dictionary = gm.players[0]
	var enemy: Dictionary = gm.enemies[0]
	gm.players = [mage]
	gm.enemies = [enemy]
	for reverse in [false, true]:
		var source: Dictionary = enemy if reverse else mage
		var victim: Dictionary = mage if reverse else enemy
		for unit: Dictionary in [source, victim]:
			unit.x = 2 if unit == source else 3
			unit.y = 3
			gm.grid[3][unit.x] = unit
		for spec: Array in [["Mage", "Mur de flammes", "herbe", "brule"], ["Chasseur", "Gerbe de glace", "eau", "glace"]]:
			var spell: Dictionary = {}
			for s: Dictionary in gm._build_spells(spec[0], 100):
				if s.name == spec[1]:
					spell = s
			check(not spell.is_empty(), spec[1])
			if spell.is_empty():
				continue
			var target := Vector2i(3, 3)
			var profile := Combat.parse(spell)
			var area: Array = gm.get_aoe_cells(source, spell, target)
			check(area.has(target) and area.size() > 1, "zone réelle " + str(spec[1]))
			if area.size() < 2:
				continue
			var other: Vector2i = area[0] if area[0] != target else area[1]
			var far := Vector2i(0, 0)
			# Le feu fond désormais la glace. L’eau reste un témoin inerte au feu.
			var inert := "eau" if spec[2] == "herbe" else "glace"
			gm.terrain = {target: spec[2], other: inert, far: spec[2]}
			gm._refresh_board_markers()
			check(gm._transform_terrain(source, target, spell, profile) == 1, "une source compatible")
			check(victim.tile == spec[3] and gm.terrain[other] == inert and gm.terrain[far] == spec[2], "borne et marqueur")
			check(gm._transform_terrain(source, target, spell, profile) == 0, "transition idempotente")
		gm.terrain.clear()
		var wall := Vector2i(5, 3)
		gm.obstacles[wall] = "rock"
		var preview: Dictionary = gm.preview_displacement(source, victim, 3)
		var hp := int(victim.current_pv)
		check(preview.collided and preview.block == wall and preview.path == [Vector2i(4, 3)], "mur annoncé")
		gm._push(source, victim, 3)
		check(gm.pos_of(victim) == Vector2i(4, 3) and victim.current_pv < hp, "choc réel")
		check(gm.obstacles.has(wall) and gm.entity_at(wall).is_empty(), "obstacle intact")
		gm.obstacles.clear()
		gm.grid[3][2] = null
		gm.grid[3][4] = null
	print("Phase 6.2 — erreurs ", failures)
	quit(1 if failures else 0)
