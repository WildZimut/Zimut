extends SceneTree
## Simulation des passifs (déc. 2026) : même combat automatique que sim_balance.gd, avec un passif
## donné à chacun des 3 héros (« none » = sans passif). Mesure victoires et PV restants.
## Usage : godot --headless --path . -s tests/sim_passifs.gd -- <victoires> <niveau héros> <n combats> <passif> [Classe,Classe,Classe]
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var vic: int = int(args[0]) if args.size() > 0 else 0
	var lvl: int = int(args[1]) if args.size() > 1 else 1
	var n: int = int(args[2]) if args.size() > 2 else 3
	Engine.time_scale = 16.0
	root.get_node("GameSettings").speed_override = 16.0
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var team: Array = ["Tank", "Mage", "Heal"]
	if args.size() > 4:
		team = Array(args[4].split(","))
	var wins: int = 0
	var hp_sum: float = 0.0
	var turns: Array = []
	for k in range(n):
		var data: Dictionary = pm.new_game(4, "Sim")
		pm.rebuild_team(data, team)
		for c in team:
			var e: Dictionary = pm._new_entry(lvl)
			e["unspent"] = ClassRules.auto_allocate(c, e["invested"], int(e["unspent"]))
			data["roster"][c] = e
		pm.ensure_roster(data)
		data["victories"] = vic
		var pid: String = String(args[3]) if args.size() > 3 else "none"
		if pid != "none":
			for c3 in team:
				Passives.set_slot(data, String(c3), 0, pid)
		gm.active_save = data
		gm.active_slot = 4
		var ct: Array = []
		for c2 in team:
			ct.append({"classe": c2})
		gm.set_custom_team(ct)
		gm.auto_mode = true
		print("niveau ennemis : ", pm.enemy_level_for(data))
		var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		var t0: int = Time.get_ticks_msec()
		while not gm.game_over and Time.get_ticks_msec() - t0 < 240000:
			await create_timer(0.5).timeout
		var alive: int = 0
		var hp_now: float = 0.0
		var hp_max: float = 0.0
		for e0 in gm.players:
			if e0.get("team", "") == "player" and e0.get("entity_type", "") != "Summon":
				hp_now += maxf(0.0, float(e0.get("current_pv", 0)))
				hp_max += float(e0.get("max_pv", e0.get("pv_max", 1)))
		for e in gm.players:
			if e.get("team", "") == "player" and int(e.get("current_pv", 0)) > 0 and e.get("entity_type", "") != "Summon":
				alive += 1
		print("combat %d : %s en %d tours, héros debout %d, PV restants %d %%" % [k, "VICTOIRE" if gm.victory else ("DÉFAITE" if gm.game_over else "TIMEOUT"), gm.turn_count, alive, int(100.0 * hp_now / maxf(1.0, hp_max))])
		if gm.victory:
			wins += 1
			hp_sum += 100.0 * hp_now / maxf(1.0, hp_max)
		turns.append(gm.turn_count)
		main.queue_free()
		await create_timer(0.3).timeout
		gm.game_over = false
	print("RÉSUMÉ %s : %d/%d gagnés, PV restants moyens %d %%, tours %s" % [String(args[3]) if args.size() > 3 else "none", wins, n, int(hp_sum / float(n)), str(turns)])
	pm.delete_save(4)
	quit(0)
