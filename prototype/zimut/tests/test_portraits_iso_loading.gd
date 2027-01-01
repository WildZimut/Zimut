extends SceneTree
## Régression des portraits de combat et de l'entrée en Aventure ISO.
## CI headless : secours, géométrie, image, bouton, chargement et sortie du voile.
## En mode graphique, vérifie aussi la lecture GPU des portraits équipés.
var fails := 0

func check(ok: bool, message: String) -> void:
	print(("  ok  " if ok else "  ÉCHEC  ") + message)
	if not ok:
		fails += 1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var portraits: GDScript = load("res://scripts/Portraits.gd")
	var veil: Node = root.get_node("SceneVeil")
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	root.get_node("GameSettings").tutorial_enabled = false

	var bad := Image.create_empty(160, 160, false, Image.FORMAT_RGBA8)
	bad.fill(Color.TRANSPARENT)
	check(not portraits._usable_face(bad), "capture transparente rejetée")
	bad.fill(Color("#171717"))
	check(not portraits._usable_face(bad), "capture trop sombre rejetée")
	bad.fill(Color("#d1a183"))
	check(portraits._usable_face(bad), "capture éclairée acceptée")
	for c: String in ["Assassin", "Chasseur", "Heal", "Mage", "Sylvain", "Tank"]:
		var tex: Texture2D = portraits.hero(c, true, {})
		var region: Rect2 = portraits.head_region(portraits.HERO_ART[c])
		var art_size: Vector2 = portraits.HERO_ART[c].get_size()
		check(tex != null and tex.get_width() == tex.get_height() and Rect2(Vector2.ZERO, art_size).encloses(region),
			"portrait de secours carré et dans l'image : " + c)

	# Vérifier le cadrage avec un véritable rig, épaules/arme comprises.
	var vp := SubViewport.new()
	vp.size = portraits.SNAPSHOT
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var eq := {"arme": {"name": "Arc de chasse"}, "casque": {"name": "Chaperon en cuir"}}
	var figure := HeroGearRig.build("Chasseur", eq, false)
	vp.add_child(figure)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	camera.position = Vector3(-0.7, 1.53, 5.2)
	vp.add_child(camera)
	camera.look_at(Vector3(0, 1.1, 0))
	camera.current = true
	figure.combat_pose("idle", 0.0)
	portraits._add_portrait_lighting(vp)
	portraits._fit_camera(camera, figure)
	var r: Rect2i = portraits._snapshot_head(camera, figure.head)
	check(r.size.x == r.size.y and r.size.x > 40 and Rect2i(Vector2i.ZERO, vp.size).encloses(r),
		"cadrage équipé carré, dans la texture")
	check(r.has_point(Vector2i(camera.unproject_position(figure.head.to_global(Vector3(0, 0.34, 0))))),
		"cadrage centré sur la tête du rig")
	check(vp.find_children("*", "DirectionalLight3D", true, false).size() == 2,
		"deux lumières dans le viewport indépendant")
	vp.queue_free()

	if DisplayServer.get_name() != "headless":
		var e := {"classe": "Chasseur", "team": "player", "entity_type": "Player", "equipment": eq}
		var equipped: Texture2D = portraits.get_texture(e, true)
		var full: Texture2D = portraits.get_texture(e)
		var initial: PackedByteArray = equipped.get_image().get_data()
		var end := Time.get_ticks_msec() + 10000
		while not portraits._pending.is_empty() and Time.get_ticks_msec() < end:
			await process_frame
		check(portraits._pending.is_empty() and equipped.get_size() == Vector2(160, 160)
			and equipped != full and portraits._usable_face(equipped.get_image()),
			"portrait équipé GPU lisible dans son propre carré")
		check(equipped.get_image().get_data() != initial, "capture GPU a remplacé le secours")

	var data: Dictionary = pm.new_game(4, "Portraits ISO")
	pm.rebuild_team(data, ["Chasseur", "Tank"])
	data["player"] = {"level": 3, "xp": pm.xp_for_level(3)}
	pm.write_save(4, data)
	var menu: Node = (load("res://scenes/SaveSlots.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	if menu._current_slot != 4:
		menu._show_detail(pm.load_save(4), 4)
	await process_frame
	await process_frame

	var iso_button: Button = null
	for node in menu.find_children("*", "Button", true, false):
		var btn := node as Button
		if btn.tooltip_text.begins_with("Aventure ISO"):
			iso_button = btn
			break
	check(iso_button != null and not iso_button.disabled, "vignette Aventure ISO déverrouillée")
	if iso_button != null:
		var art := iso_button.get_child(0) as TextureRect
		var crop := art.texture as AtlasTexture if art != null else null
		check(crop != null and crop.atlas.resource_path == veil.ISO_ART_PATH, "vignette issue du panorama")
		var panorama: TextureRect = veil._iso_panel.find_child("AdventurePanorama", true, false)
		check(panorama.texture.get_size() == Vector2(1536, 512)
			and panorama.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
			"chargement : panorama entier non déformé")
		iso_button.pressed.emit()
		check(veil.is_loading_iso() and veil._iso_panel.is_visible_in_tree() and veil._iso_spinner.is_visible_in_tree(),
			"roue et panorama visibles immédiatement avant changement de scène")
		var duplicate: Error = await veil.load_adventure_iso()
		check(duplicate == ERR_BUSY, "double activation refusée")
		var deadline := Time.get_ticks_msec() + 40000
		while (current_scene == null or current_scene.scene_file_path != veil.ISO_SCENE) and Time.get_ticks_msec() < deadline:
			await process_frame
		check(current_scene != null and current_scene.scene_file_path == veil.ISO_SCENE,
			"arrivée dans la véritable scène Aventure ISO")
		await create_timer(0.7).timeout
		check(not veil.is_loading_iso() and not veil._root.visible, "voile libéré après entrée")
		check(gm.active_slot == 4 and gm.active_save.get("adventure_view") == "iso",
			"partie active et mode ISO préservés")
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails else 0)
