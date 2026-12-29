extends "res://tests/test_phase6_sylve.gd"

func dungeon(iso: bool) -> Dictionary:
	setup(0, iso)
	var adv: Dictionary = gm.active_save.adventure
	adv.pending_challenge = "foret_sylve,45,27"
	adv.pending_level = 12
	adv.dungeon_rooms = {"Forêt": 4}
	gm.init_grid()
	gm.init_entities()
	for monster: Dictionary in gm.enemies:
		if monster.get("boss", false):
			return monster
	return {}

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	for iso in [false, true]:
		for mode in ["strike", "escape", "fail", "stun", "lethal", "other"]:
			var boss := dungeon(iso)
			if boss.is_empty():
				printerr("Gardien introuvable ", gm.fight_dungeon_room, gm.fight_biome)
				quit(1)
				return
			var hero: Dictionary = gm.players[0]
			if mode == "other":
				gm.fight_dungeon_room = 0
			gm._apply_damage(hero, boss, int(boss.max_pv) if mode == "lethal" else ceili(0.55 * boss.max_pv), "phys", false, false, true)
			check(not gm.pending_danger_of(boss), "aucune frappe au seuil")
			gm._announce_roots(boss)
			if mode in ["lethal", "other"]:
				check(not gm.pending_danger_of(boss), "mort ou hors donjon")
				continue
			var hp := int(hero.current_pv)
			check(gm.danger_at(gm.pos_of(hero), hero.team), "case annoncée " + mode)
			check(boss.has("roots_armed"), "seuil franchi")
			if not boss.has("roots_armed"):
				continue
			if mode == "strike":
				var amount := int(boss.roots_armed)
				gm._apply_damage(hero, boss, amount - 1, "phys", false, false, true)
				check(gm.pending_danger_of(boss), "cumul")
				gm._apply_damage(hero, boss, 1, "phys", false, false, true)
				check(not gm.pending_danger_of(boss), "racines rompues")
			elif mode == "escape":
				gm.grid[hero.y][hero.x] = null
				var next: Vector2i = gm.move_cells(hero)[0]
				hero.x = next.x
				hero.y = next.y
				gm.grid[hero.y][hero.x] = hero
			elif mode == "stun":
				Combat.add_status(boss, "stun", 1)
			gm._resolve_dangers(boss)
			check((int(hero.current_pv) < hp) == (mode == "fail"), "contre " + mode)
			check(Combat.has_status(boss, "def_down") == (mode in ["escape", "strike"]), "faiblesse " + mode)
			check(Combat.has_status(boss, "stun") == (mode in ["escape", "stun"]), "seule l’esquive totale étourdit")
			gm._check_boss_phase(boss)
			gm._announce_roots(boss)
			check(not gm.pending_danger_of(boss) and not boss.has("roots_armed"), "seuil unique")
	print("Gardien · erreurs ", failures)
	quit(int(failures > 0))
