extends SceneTree
## godot --path . -s tests/shot_sylve_profiles.gd -- 2
## 0 Auto, 1 Économie, 2 Haute, 3 Ultra. Un démarrage à froid par profil.
## Ne charge ni ne crée de partie. Sans écran, vérifie uniquement la scène.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["0","1","2","3"]:
		printerr("Choisir un profil avec -- 0, 1, 2 ou 3")
		quit(2)
		return
	var quality := int(args[0])
	var display := DisplayServer.get_name() != "headless"
	var folder := "user://sylve_%d_%d" % [quality, Time.get_unix_time_from_system()]
	if display and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		quit(2)
		return
	root.get_node("GameSettings").graphics_quality = quality
	root.get_node("GameManager").active_save = {"adventure_view":"iso"}
	var iso: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var cells: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var terrain: Dictionary = load("res://scripts/AdventureTerrain.gd").zone_terrain("foret_sylve")
	var begin := Time.get_ticks_usec()
	var map: Node3D = iso.build("foret_sylve")
	root.add_child(map)
	var hero: Node3D = load("res://scripts/adventure_iso/AdvIsoExplorer.gd").new()
	hero.zone_id = "foret_sylve"
	hero.hero_class = "Tank"
	hero.terrain = terrain
	map.add_child(hero)
	hero.set_physics_process(false)
	var plan: Dictionary = iso.settlement_plan(terrain)
	var lights: Array = iso.add_night_windows(map, plan)
	var layer := hero.get_node_or_null("Meteo") as MultiMeshInstance3D
	var particles := 0 if layer == null else layer.multimesh.instance_count
	var ms := (Time.get_ticks_usec() - begin) / 1000.0
	print("Profil ", quality, " · construction ", ms, " ms · météo ", particles, " · fenêtres ", lights.size())
	if particles != (0 if GfxQuality.low() else (160 if GfxQuality.ultra() else 128)) or lights.is_empty():
		printerr("Budget météo ou fenêtres inattendus")
		quit(1)
		return
	var bridge: Array = terrain.bridges[0].cells
	var stops := [
		["lisiere", terrain.start, 0.02, 13.5],
		["pont", bridge[bridge.size() >> 1], 0.67, 13.5],
		["champ", plan.plots[0].door, 0.38, 18.0],
		["village", terrain.villages[0], 0.86, 27.0],
	]
	for stop in stops:
		iso.day_phase = stop[2]
		iso.advance_day(0.0)
		for light: Sprite3D in lights:
			light.visible = iso.nightness() > 0.0
			light.modulate.a = 0.60 * iso.nightness()
		hero.position = cells.cell_center(stop[1])
		hero.zoom = stop[3]
		hero._place_feet(0.0)
		hero._place_camera(1.0)
		iso.set_focus(hero.position)
		await process_frame
		if not hero.camera.is_position_in_frustum(hero.global_position):
			printerr("Héros hors champ ", stop[0])
			quit(1)
			return
		if display:
			await RenderingServer.frame_post_draw
			var path := "%s/%s.png" % [folder, stop[0]]
			var image := root.get_texture().get_image()
			if image == null or image.is_empty() or image.save_png(path) != OK:
				printerr("Capture impossible ", path)
				quit(1)
				return
			print(ProjectSettings.globalize_path(path))
		else:
			print(stop[0], " · cadrage vérifié sans capture")
	map.queue_free()
	await process_frame
	quit(0)
