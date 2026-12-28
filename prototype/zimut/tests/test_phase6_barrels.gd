extends "res://tests/test_phase6_sylve.gd"
## Embuscade sous les pins. L’obstacle temporaire n’est ni une créature ni une case du monde.
const BLOCK := Vector2i(3, 3)
const ARCHER := Vector2i(5, 3)
const HERO := Vector2i(2, 3)
const BASIC := {"Tank": "Coup de bouclier", "Chasseur": "Tir précis", "Assassin": "Lame fatale",
	"Heal": "Éclair sacré", "Sylvain": "Ronce", "Mage": "Boule de feu"}

func prepare(hero: String, iso: bool) -> Dictionary:
	setup(1, iso, hero)
	arrange([HERO, Vector2i(4, 5), ARCHER])
	gm.obstacles[BLOCK] = SylveEncounter.BARRELS
	gm.active_entity = gm.players[0]
	gm.current_turn = 0
	for s: Dictionary in gm.active_entity.spells:
		if s.name == BASIC[hero]:
			gm.selected_spell = s
			return s
	return {}

func visuals() -> void:
	var prop: Node = (load("res://scripts/Prop.gd") as GDScript).new()
	prop.setup(SylveEncounter.BARRELS, BLOCK)
	check(prop._barrel_tex != null and prop.barrel_cell == BLOCK, "texture tactique")
	prop.free()
	var iso: Node = (load("res://scripts/adventure_iso/IsoGridView.gd") as GDScript).new()
	root.add_child(iso)
	iso.game_manager = gm
	iso.hover_cell = BLOCK
	iso._slab(BLOCK, true, SylveEncounter.BARRELS)
	var barrel: Sprite3D = iso._slabs[BLOCK]
	check(barrel.texture != null and barrel.get_node("BreakHint").visible, "texture et aperçu ISO")
	iso._slab(BLOCK, false)
	check(not barrel.visible, "effacement du tonneau")
	iso.free()

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	for iso in [false, true]:
		for i in [0, 1, 2]:
			setup(i, iso, "Mage", 1)
			check(gm.obstacles.values().count(SylveEncounter.BARRELS) == (1 if i == 1 else 0), "uniquement l’embuscade")
			check(gm._all_free_connected(), "arène connexe")
		for hero: String in HeroUnlock.ACTIVE_CLASSES:
			var spell := prepare(hero, iso)
			var caster: Dictionary = gm.active_entity
			var pa := int(caster.current_pa)
			var rewards: Array = gm.fight_enemies.duplicate(true)
			var hp := int(gm.enemies[1].current_pv)
			check(not gm.is_free(BLOCK) and not Combat.has_los(HERO, ARCHER, gm.los_blockers()), "abri")
			check(not spell.is_empty() and SylveEncounter.break_preview(gm, BLOCK, BLOCK), "visée " + hero)
			if hero == "Chasseur" and iso:
				visuals()
			caster.current_pa = 0
			check(not SylveEncounter.break_preview(gm, BLOCK, BLOCK), "pas de PA")
			caster.current_pa = pa
			check(gm.cast_spell(caster, spell, BLOCK), "destruction " + hero)
			check(caster.current_pa == pa - spell.cost_pa, "coût " + hero)
			check(gm.is_free(BLOCK) and Combat.has_los(HERO, ARCHER, gm.los_blockers()), "voie libérée")
			check(gm.fight_enemies == rewards and gm.enemies.size() == 2 and gm.enemies[1].current_pv == hp, "aucun gain ni tir traversant")
			check(gm.validate_cast(caster, spell, BLOCK) != "", "pas de deuxième destruction")
		var bash := prepare("Tank", iso)
		arrange([Vector2i(1, 3), HERO, ARCHER])
		check(SylveEncounter.break_preview(gm, HERO, BLOCK), "projection annoncée")
		check(gm.cast_spell(gm.active_entity, bash, HERO) and gm.is_free(BLOCK), "choc brisant les tonneaux")
		prepare("Mage", iso)
		for s: Dictionary in gm._build_spells("Mage", 100):
			if s.name == "Mur de flammes":
				gm.selected_spell = s
				check(SylveEncounter.break_preview(gm, BLOCK, BLOCK), "zone annoncée")
				check(gm.cast_spell(gm.active_entity, s, BLOCK) and gm.is_free(BLOCK), "attaque de zone")
		var shot := prepare("Chasseur", iso)
		for protected_kind in ["tree", "rock", "void", "decor"]:
			gm.obstacles[BLOCK] = protected_kind
			check(gm.validate_cast(gm.active_entity, shot, BLOCK) != "", "décor protégé")
			gm._push(gm.active_entity, gm.enemies[1], 2, true)
			check(gm.obstacles.get(BLOCK) == protected_kind, "monde inchangé")
	# Une arène étroite ne doit jamais être séparée en deux.
	setup(1)
	gm.obstacles.clear()
	gm.terrain.clear()
	for y in range(gm.grid_size):
		for x in range(gm.grid_size):
			if y != 5:
				gm.obstacles[Vector2i(x, y)] = "void"
	SylveEncounter.add_barrels(gm)
	check(not gm.obstacles.values().has(SylveEncounter.BARRELS) and gm._all_free_connected(), "couloir préservé")
	print("Phase 6.2 — tonneaux, erreurs ", failures)
	quit(1 if failures else 0)
