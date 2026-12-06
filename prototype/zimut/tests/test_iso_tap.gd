extends SceneTree
## Toucher l'écran : le héros va jusqu'à la tuile touchée (centre de la tuile de 1,5 m), pas un peu avant.
##   godot --headless --path . -s tests/test_iso_tap.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var EX: GDScript = load("res://scripts/adventure_iso/AdvIsoExplorer.gd")
	var d: Dictionary = pm.new_game(4, "IsoTapTest")
	d["campaign_mode"] = "adventure"
	pm.adventure_state(d)
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await process_frame
	await create_timer(1.5).timeout
	var ex: Node3D = sc.explorer
	var zone: String = String(sc.zone_id)
	var t: Dictionary = AT.zone_terrain(zone)
	var start: Vector2i = AW.world_to_cell(ex.position)
	var ok_n: int = 0
	var tried: int = 0
	for off: Vector2i in [Vector2i(3, 0), Vector2i(0, 3), Vector2i(-2, 2), Vector2i(4, 1)]:
		var c: Vector2i = start + off
		if not AT.walkable(zone, c):
			continue
		# un point quelconque dans la case, hors centre
		var p: Vector3 = AW.cell_center(c) + Vector3(0.9, 0.0, -0.6)
		var tile: Vector3 = EX.tile_center(p)
		if not AW.point_walkable(t, tile):
			continue
		tried += 1
		ex.go_to(p)
		var t0: int = Time.get_ticks_msec()
		while ex.has_path() and Time.get_ticks_msec() - t0 < 12000:
			await physics_frame
		var dist: float = Vector2(ex.position.x - tile.x, ex.position.z - tile.z).length()
		print("  info  vers %s : écart final %.3f m" % [c, dist])
		if dist < 0.05:
			ok_n += 1
	ck(tried > 0 and ok_n == tried, "le héros s'arrête sur la tuile touchée (%d/%d)" % [ok_n, tried])
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
