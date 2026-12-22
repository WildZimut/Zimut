extends SceneTree
## trace_chronologie.gd — Phase 5.8.1 : chronologie des événements de combat tracés
## (--trace-combat) en Tactique 2D et en vue ISO, à vitesse normale, combats
## automatiques à graine fixe. Les lignes COMBAT_TRACE partent sur stdout ; elles
## sont converties et vérifiées par tests/chronologie_verifie.py.
## Usage :
##   godot --headless -s tests/trace_chronologie.gd --path . -- --trace-combat -- 2d
##   godot --headless -s tests/trace_chronologie.gd --path . -- --trace-combat -- iso
## Le mode est le dernier argument (2d ou iso).

const SEED := 20261222

func _init() -> void:
	_boot.call_deferred()

func _mode() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--":
			return args[i + 1] if i + 1 < args.size() else "2d"
	return args[args.size() - 1] if args.size() > 0 else "2d"

func _boot() -> void:
	var mode: String = _mode()
	print("MODE_CHRONO ", mode)
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var data: Dictionary = pm.new_game(4, "Chrono")
	var team: Array = ["Tank", "Chasseur", "Mage", "Heal"] if mode == "2d" else ["Tank", "Chasseur", "Sylvain", "Heal"]
	pm.rebuild_team(data, team)
	for c: String in team:
		var e: Dictionary = pm._new_entry(20)
		e["unspent"] = ClassRules.auto_allocate(c, e["invested"], int(e["unspent"]))
		data["roster"][c] = e
	pm.ensure_roster(data)
	data["victories"] = 20
	data["gold"] = 5000
	gm.active_save = data
	gm.active_slot = 4
	var ct: Array = []
	for c2: String in team:
		ct.append({"classe": c2})
	gm.set_custom_team(ct)
	gm.auto_mode = true
	gm.set_combat_seed(SEED)
	var board: Node
	if mode == "2d":
		board = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	else:
		gm.fight_biome = "Forêt"
		var ISC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
		ISC.set("pending", {"zone_id": "foret_sylve", "center": Vector3.ZERO,
			"player": Vector3.ZERO, "mob": Vector3(0, 0, -14.0)})
		board = (load("res://scenes/IsoCombat.tscn") as PackedScene).instantiate()
	root.add_child(board)
	var t0: int = Time.get_ticks_msec()
	while not gm.game_over and Time.get_ticks_msec() - t0 < 180000:
		await create_timer(0.5).timeout
	print("CHRONO_FIN mode=%s tours=%d victoire=%s" % [mode, gm.turn_count, str(gm.victory)])
	board.queue_free()
	await create_timer(0.3).timeout
	pm.delete_save(4)
	quit(0)
