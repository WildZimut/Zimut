extends "res://tests/test_phase6_sylve.gd"
## godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20
## Moteur sans animation. Départs tirés par init_entities sur les obstacles du lieu,
## sans le second tirage de placement ni le choix manuel de départ ISO.
func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	var args := OS.get_cmdline_user_args()
	var count := clampi(int(args[0]), 1, 100) if not args.is_empty() else 1
	ai = (load("res://scripts/TurnManager.gd") as GDScript).new()
	ai.game_manager = gm
	gm.auto_mode = true
	var ic: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	var aw: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var terrain: GDScript = load("res://scripts/AdventureTerrain.gd")
	var world: Dictionary = terrain.zone_terrain("foret_sylve")
	for i in range(3):
		var spot: Vector3 = aw.cell_center(terrain.parse(SITES[i].trim_prefix("foret_sylve,")))
		var arena: Dictionary = ic.layout(world, ic.best_center(world, spot))
		for iso in [false, true]:
			for hero: String in HeroUnlock.ACTIVE_CLASSES:
				for sample in range(1, count + 1):
					setup(i, iso, hero, sample, arena if iso else {})
					ai._focus.clear()
					var player: Dictionary = gm.players[0]
					var log_spells := {}
					var charges := 0
					gm.start_battle()
					var turns := 0
					var returns := 0
					while not gm.game_over and gm.turn_count <= 40 and turns < 300:
						turns += 1
						var unit: Dictionary = gm.active_entity
						var acted := false
						var last_cell := Vector2i(-1, -1)
						for step in range(14):
							if unit.is_empty() or gm.game_over or not gm.is_alive(unit) or Combat.has_status(unit, "stun"):
								break
							var action: Dictionary = ai.plan(unit, acted, last_cell)
							if action.is_empty():
								break
							if action.type == "move":
								var start: Vector2i = gm.pos_of(unit)
								if not gm.try_move(unit, action.cell):
									break
								if last_cell == action.cell and unit.entity_type == "Player":
									returns += 1
								last_cell = start
							else:
								last_cell = Vector2i(-1, -1)
								var target: Dictionary = gm.entity_at(action.cell)
								if not gm.cast_spell(unit, action.spell, action.cell):
									break
								if not target.is_empty() and target.team != unit.team:
									ai._focus[unit.team] = target.uid
								if unit.entity_type == "Player":
									log_spells[action.spell.name] = int(log_spells.get(action.spell.name, 0)) + 1
								if action.spell.get("boar_charge", false):
									charges += 1
								acted = true
							check(unit.current_pm >= 0 and unit.current_pa >= 0, "budget négatif")
						if not gm.game_over and not gm.active_entity.is_empty():
							if not gm.pending_danger_of(unit):
								ai._pivot_toward_foe(unit)
							ai._maybe_prepare(unit)
							gm.end_current_turn()
						# Rendre les minuteries d'animation caduques avant d'avancer à la main.
						gm._epoch += 1
						gm.advance_turn()
					print("P6 ", JSON.stringify({"site": i, "iso": iso, "class": hero, "seed": 610 + i + 10 * sample,
						"rounds": gm.turn_count, "win": gm.victory and gm.game_over, "timeout": not gm.game_over,
						"hp": player.current_pv, "max_hp": player.max_pv, "returns": returns, "charges": charges, "spells": log_spells}))
					if not gm.game_over:
						failures += 1
					await process_frame
	ai.free()
	quit(1 if failures else 0)
