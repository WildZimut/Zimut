extends SceneTree
## Phase 6.2. Règles des deux camps, sans modification de sauvegarde.
var gm: Node
var failures := 0
var catalog := {}
const ORIGIN := Vector2i(1, 3)
const AIM := Vector2i(4, 3)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func place(e: Dictionary, c: Vector2i) -> void:
	e.x = c.x
	e.y = c.y
	e.current_pv = 5000
	e.max_pv = 5000
	e.current_pa = 50
	e.casts = {}
	e.statuses = []
	gm.grid[c.y][c.x] = e

func setup(reverse: bool, iso: bool) -> Array:
	gm.dynamic_rules = iso
	gm.turn_count = 1
	gm.game_over = false
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	gm.terrain.clear()
	for unit: Dictionary in gm.all_entities():
		gm.grid[unit.y][unit.x] = null
	gm.players = [gm.players[0]]
	gm.enemies = [gm.enemies[0]]
	var caster: Dictionary = gm.enemies[0] if reverse else gm.players[0]
	var target: Dictionary = gm.players[0] if reverse else gm.enemies[0]
	place(caster, ORIGIN)
	place(target, AIM)
	gm.active_entity = caster
	gm._refresh_board_markers()
	return [caster, target]

func terrain_cases(reverse: bool, iso: bool) -> void:
	for spec: Array in [["Boule de feu", "herbe", "brule", 0], ["Gouttes de rosée", "brule", "herbe", 0],
			["Trait de glace", "eau", "glace", 2], ["Flèche de feu", "glace", "vapeur", 1]]:
		var units := setup(reverse, iso)
		var caster: Dictionary = units[0]
		var victim: Dictionary = caster if spec[0] == "Gouttes de rosée" else units[1]
		var c: Vector2i = gm.pos_of(victim)
		var spell: Dictionary = catalog[spec[0]]
		gm.terrain[c] = spec[1]
		gm._refresh_board_markers()
		var before: Dictionary = gm.terrain.duplicate()
		var seed_before: int = gm._rng.state
		var plan: Array = gm.terrain_preview(caster, c, spell, Combat.parse(spell))
		check(plan.size() == 1 and plan[0].to == spec[2] and plan[0].rounds == spec[3], "aperçu " + spec[0])
		check(not gm.terrain_hint(caster, c, spell).is_empty(), "aide " + spec[0])
		check(before == gm.terrain and seed_before == gm._rng.state and gm._terrain_expiry.is_empty(), "lecture seule")
		check(gm.cast_spell(caster, spell, c), "lancement " + spec[0])
		check(gm.terrain_at(c) == spec[2] and victim.tile == spec[2], "application " + spec[0])
		if spec[3] > 0:
			check(gm.terrain_move_extra(c) == 0, "passage à 1 PM")
			for i in range(spec[3]):
				check(gm.terrain_at(c) == spec[2], "pas de fin prématurée")
				gm.turn_count += 1
				gm._round_events()
			check(gm.terrain_at(c) == "eau" and gm.terrain_move_extra(c) == 1 and victim.tile == "eau", "retour sous occupant")
			check(gm._terrain_expiry.is_empty(), "expiration unique")

func neighbor(unit: Dictionary, pos: Vector2i, uid: int) -> Dictionary:
	var other := unit.duplicate(true)
	other.uid = uid
	place(other, pos)
	if other.team == "player":
		gm.players.append(other)
	else:
		gm.enemies.append(other)
	return other

func lightning(reverse: bool, iso: bool) -> void:
	for title in ["Foudre", "Éclair"]:
		var units := setup(reverse, iso)
		var caster: Dictionary = units[0]
		var victim: Dictionary = units[1]
		var left := neighbor(victim, AIM + Vector2i.LEFT, 401)
		var down := neighbor(victim, AIM + Vector2i.DOWN, 402)
		var far := neighbor(victim, AIM + 2 * Vector2i.DOWN, 403)
		var ally := neighbor(caster, AIM + Vector2i.UP, 404)
		var diagonal := neighbor(victim, AIM + Vector2i(1, 1), 405)
		for unit: Dictionary in [left, down, far, ally, diagonal, victim]:
			gm.terrain[gm.pos_of(unit)] = "eau"
		gm._refresh_board_markers()
		var spell: Dictionary = catalog[title]
		var bounds: Vector2i = gm.estimate_damage_range(caster, spell, left)
		var area: Array = gm.get_aoe_cells(caster, spell, AIM)
		check(area.size() == 3 and area.has(AIM) and area.has(gm.pos_of(left)) and area.has(gm.pos_of(down)), "zone " + title)
		check(gm.terrain_hint(caster, AIM, spell).contains("Conduction"), "annonce de conduction")
		check(gm.cast_spell(caster, spell, AIM), "électricité " + title)
		check(victim.current_pv < 5000 and down.current_pv < 5000, "cibles mouillées")
		check(5000 - left.current_pv >= bounds.x - 1 and 5000 - left.current_pv <= bounds.y + 1, "un impact et un bonus d’eau")
		check(ally.current_pv == 5000 and far.current_pv == 5000 and diagonal.current_pv == 5000, "allié, distance 2, diagonale")
		gm.terrain[AIM] = "glace"
		check(gm._conducting_neighbors(caster, AIM).is_empty(), "source gelée")
		gm.terrain[AIM] = "eau"
		gm.obstacles[gm.pos_of(left)] = "void"
		gm.obstacles[gm.pos_of(down)] = "rock"
		check(gm._conducting_neighbors(caster, AIM).is_empty(), "obstacle et vide")

func check_hud(iso: bool) -> void:
	setup(false, iso)
	gm.current_turn = 0
	gm.selected_spell = catalog["Boule de feu"]
	gm.terrain[AIM] = "herbe"
	var scene := Node.new()
	root.add_child(scene)
	var grid: Node = (load("res://scripts/adventure_iso/IsoGridView.gd" if iso else "res://scripts/GridManager.gd") as GDScript).new()
	grid.name = "GridManager"
	grid.game_manager = gm
	scene.add_child(grid)
	var ui: Node = (load("res://scripts/UIManager.gd") as GDScript).new()
	ui.set_meta("force_mobile", true)
	scene.add_child(ui)
	ui.init(gm)
	grid._set_hover(AIM)
	check(ui._tip_panel.visible and ui._tip_label.text.contains("couvert"), "infobulle avant confirmation")
	check(gm.terrain[AIM] == "herbe" and ui._log_history.is_empty(), "aucun effet avant confirmation")
	grid._set_hover(Vector2i(-1, -1))
	check(not ui._tip_panel.visible, "retrait au survol invalide")
	gm.terrain[AIM] = "vapeur"
	gm._terrain_expiry[AIM] = {"kind":"vapeur", "round":gm.turn_count + 1}
	grid._set_hover(AIM)
	check(ui._tip_label.text.contains("retour à l’eau dans 1 round"), "durée restante sur le plateau")
	gm.terrain[AIM] = "herbe"
	check(gm.terrain_countdown(AIM).is_empty(), "ancienne expiration ignorée")
	gm.selected_spell = null
	gm.spell_selected.emit(null)
	check(not ui._tip_panel.visible, "annulation du sort")
	scene.free()

func run() -> void:
	gm = root.get_node("GameManager")
	await process_frame
	gm.active_slot = -1
	gm.set_combat_seed(620)
	gm.set_custom_team([{"classe": "Mage"}])
	for hero: String in ["Mage", "Heal", "Chasseur"]:
		for s: Dictionary in gm._build_spells(hero, 100):
			catalog[s.name] = s
	for reverse in [false, true]:
		for iso in [false, true]:
			terrain_cases(reverse, iso)
			lightning(reverse, iso)
	var units := setup(false, false)
	var mage: Dictionary = units[0]
	gm.terrain[AIM] = "eau"
	var ice: Dictionary = catalog["Trait de glace"]
	var fire: Dictionary = catalog["Boule de feu"]
	check(gm.cast_spell(mage, ice, AIM) and gm.cast_spell(mage, fire, AIM), "glace suivie de feu")
	check(gm.terrain_at(AIM) == "vapeur" and gm._terrain_expiry.size() == 1, "remplacement du délai")
	gm.turn_count += 1
	gm._round_events()
	check(gm.terrain_at(AIM) == "eau" and gm._terrain_expiry.is_empty(), "délai de vapeur")
	gm.terrain[AIM] = "herbe"
	var fake := fire.duplicate(true)
	fake.classe = "Tank"
	check(gm.terrain_preview(mage, AIM, fake, Combat.parse(fake)).is_empty(), "homonyme hors registre")
	gm.terrain[ORIGIN] = "herbe"
	check(gm.terrain_hint(mage, ORIGIN, fire).contains("allié"), "allié exposé")
	var edge := Vector2i.ZERO
	gm.terrain[edge] = "eau"
	gm.terrain[Vector2i.LEFT] = "eau"
	gm.terrain[Vector2i.DOWN] = "eau"
	gm.obstacles[Vector2i.DOWN] = "tree"
	var frost: Dictionary = catalog["Gerbe de glace"]
	check(gm._transform_terrain(mage, edge, frost, Combat.parse(frost)) == 1, "bord et arbre")
	gm.init_grid()
	check(gm._terrain_expiry.is_empty(), "aucun délai entre deux combats")
	check_hud(false)
	check_hud(true)
	print("Phase 6.2 — réactions, erreurs ", failures)
	quit(1 if failures else 0)
