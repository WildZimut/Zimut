extends SceneTree
## Validation sans écran des matériaux et du geste de remplacement, sans chargement de sauvegarde.
var fails := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		print("ÉCHEC ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var actor: GDScript = load("res://scripts/adventure_iso/AdvIsoActor.gd")
	var proc: GDScript = load("res://scripts/adventure_iso/AdvIsoProcActor.gd")
	var hero: GDScript = load("res://scripts/Hero3D.gd")
	var sources := {
		"sol": world.GROUND_SHADER, "île": world.PAINT_SHADER, "eau": world.WATER_SHADER,
		"décor": world.DECOR_SHADER, "taches": world.DECAL_SHADER,
		"tactique": hero.SHADER, "iso": actor.ISO_SHADER, "bestiaire": proc.TOON,
	}
	for key: String in sources:
		var sh := Shader.new()
		sh.code = sources[key]
		var names: Array[String] = []
		for param: Dictionary in sh.get_shader_uniform_list():
			names.append(String(param["name"]))
		check(not names.is_empty(), "compilation du shader " + key)
		if key == "iso":
			check(names.has("front_bias"), "profondeur du personnage sur un pont")
		elif key not in ["tactique", "bestiaire"]:
			check(names.has("daylight") and names.has("noise"), "lumière commune " + key)
			check(names.has("canopy") and names.has("furnace"), "ambiances Sylve et Brasier " + key)
			if key == "décor":
				check(names.has("sway"), "vent dans le feuillage")

	_check_sylve_shadows(world)
	_check_sylve_scene(world)
	var atmosphere: Shader = load("res://scripts/adventure_iso/IsoWeather.gdshader")
	check(atmosphere.get_shader_uniform_list().size() == 3, "pluie, cendres et envolées")
	# Décalage non nul comme sur un modèle dont le pivot n’est pas centré.
	var a: Node3D = actor.new()
	a.set("is_static", true)
	var body := Node3D.new()
	a.add_child(body)
	a.set("_inst", body)
	a.set("_rest_z", 0.13)
	body.position.z = 0.13
	root.add_child(a)
	a.call("freeze_combat_idle")
	a.call("_process", 0.1)
	var idle := body.transform
	a.call("_process", 0.37)
	check(body.transform == idle, "aucun balancement entre les actions")
	a.call("set_moving", 1.0)
	a.call("_process", 0.19)
	check(body.transform != idle, "marche toujours animée")
	a.call("set_moving", 0.0)
	a.call("_process", 0.1)
	check(body.transform == idle, "retour à la pose de combat")
	a.call("play_role", "attack")
	var motion: Tween = a.get("_gesture")
	motion.pause()
	motion.custom_step(0.085)
	check(body.position.z < 0.13, "anticipation")
	motion.custom_step(0.081)
	check(body.position.z > 0.43, "extension à l'impact")
	a.call("play_role", "hit")
	var recoil: Tween = a.get("_gesture")
	recoil.pause()
	recoil.custom_step(0.066)
	check(body.position.z < 0.0 and not motion.is_valid(), "interruption et recul")
	recoil.custom_step(0.20)
	check(is_equal_approx(body.position.z, 0.13), "retour au centre après le coup")
	a.free()
	# Cycle du jour : 480 s, quatre ambiances, aucun effet sur les règles du jeu.
	check(ProjectSettings.has_setting("shader_globals/iso_day_phase"), "phase du jour déclarée")
	check(is_equal_approx(float(world.DAY_CYCLE), 480.0), "cycle de 480 s")
	var before: float = float(world.day_phase)
	world.advance_day(240.0)
	check(is_equal_approx(float(world.day_phase), fposmod(before + 0.5, 1.0)), "avance du cycle du jour")
	var fed: Variant = RenderingServer.global_shader_parameter_get(&"iso_day_phase")
	check(fed == null or is_equal_approx(float(fed), float(world.day_phase)), "uniform global alimenté")
	check(String(world.LANDSCAPE_LIGHT).contains("iso_day_phase"), "cycle du jour câblé dans la lumière commune")
	# Miroir de la courbe du shader : la teinte doit reboucler de la nuit à l'aube sans saut.
	var day_tint := func(ph: float) -> Vector3:
		var aube := Vector3(1.09, 1.02, 0.87)
		var crep := Vector3(1.11, 0.93, 0.76)
		var nuit := Vector3(0.80, 0.86, 1.12)
		if ph < 0.22:
			return aube.lerp(Vector3.ONE, ph / 0.22)
		elif ph < 0.50:
			return Vector3.ONE
		elif ph < 0.72:
			return Vector3.ONE.lerp(crep, (ph - 0.50) / 0.22)
		elif ph < 0.88:
			return crep.lerp(nuit, (ph - 0.72) / 0.16)
		return nuit.lerp(aube, (ph - 0.88) / 0.12)
	check(day_tint.call(0.999).distance_to(day_tint.call(0.0)) < 0.02, "nuit → aube sans saut au rebouclage")
	var step_max: float = 0.0
	for i: int in range(200):
		step_max = maxf(step_max, day_tint.call(i / 200.0).distance_to(day_tint.call((i + 1) / 200.0)))
	check(step_max < 0.05, "teinte du jour continue sur tout le cycle (pas %f)" % step_max)
	print("Lumière et gestes ISO — %d erreur(s)" % fails)
	quit(1 if fails else 0)


func _check_sylve_shadows(world: GDScript) -> void:
	var settings := root.get_node("GameSettings")
	var saved: int = settings.graphics_quality
	var saved_da: bool = world.DA
	world.DA = true
	settings.graphics_quality = 2
	var origin := Vector2i(5, 5)
	var right := Vector2i(1, -1)
	var terrain := {"biome": "Forêt", "obstacles": {origin: "tree"}}
	var tree: Dictionary = world._ground_cover(terrain)
	check(tree.get(origin + right, 0.0) > tree.get(origin - right, 0.0), "ombre vers la droite en ISO")
	terrain.obstacles[origin] = "big_tree"
	var tall: Dictionary = world._ground_cover(terrain)
	check(tall.get(origin + right * 2, 0.0) > tree.get(origin + right * 2, 0.0), "portée du grand arbre")
	terrain.obstacles[origin] = "stump"
	var low: Dictionary = world._ground_cover(terrain)
	check(low.has(origin) and not low.has(origin + right), "ombre courte de la souche")
	terrain.obstacles[origin + right] = "tree"
	var before: Dictionary = terrain.duplicate(true)
	var group: Dictionary = world._ground_cover(terrain)
	check(is_equal_approx(group[origin + right], tree[origin]), "les ombres superposées ne s'additionnent pas")
	check(terrain == before, "aucune modification des obstacles")
	settings.graphics_quality = 3
	check(world._ground_cover(terrain) == group, "mêmes ombres en Haute et Ultra")
	settings.graphics_quality = 1
	check(world._ground_cover(terrain).is_empty(), "pas de masque d'ombre en Économie")
	settings.graphics_quality = 2
	terrain.biome = "Brasier"
	terrain.obstacles = {origin: "rock"}
	var ash: Dictionary = world._ground_cover(terrain)
	check(is_equal_approx(ash[origin], 1.0 - Vector2(0.52, -0.52).length() / 2.15), "dépôt du Brasier conservé")
	terrain.biome = "Forêt"
	world.DA = false
	check(world._ground_cover(terrain) == ash, "empreinte classique sans la nouvelle direction artistique")
	world.DA = saved_da
	settings.graphics_quality = saved


func _check_sylve_scene(world: GDScript) -> void:
	var settings := root.get_node("GameSettings")
	var saved: int = settings.graphics_quality
	var gm := root.get_node("GameManager")
	var previous: Dictionary = gm.active_save
	gm.active_save = {"zimut2_roster": true, "adventure_view": "iso", "team": [{"classe": "Tank"}]}
	var explorer: GDScript = load("res://scripts/adventure_iso/AdvIsoExplorer.gd")
	var terrain: Dictionary = load("res://scripts/AdventureTerrain.gd").zone_terrain("foret_sylve").duplicate(true)
	var water: Dictionary = terrain.water.duplicate()
	var paths: Dictionary = terrain.paths.duplicate()
	settings.graphics_quality = 2
	var wet: Dictionary = world._surface_water(terrain)
	var img: Image = world.ground_mask(terrain).get_image()
	var landings := 0
	for bridge: Dictionary in terrain.bridges:
		var step := Vector2i.RIGHT if bridge.dir == "x" else Vector2i.DOWN
		for c: Vector2i in bridge.cells:
			check(wet.has(c) and not terrain.water.has(c), "eau sous le pont et tablier sec")
		for c: Vector2i in [bridge.cells.front() - step, bridge.cells.back() + step]:
			var pixel: Vector2i = (c + Vector2i.ONE * world.RING) * world.MASK_RES + Vector2i.ONE * (world.MASK_RES >> 1)
			var sample := img.get_pixelv(pixel)
			check(sample.r > 0.66 and sample.b < 0.5, "pavage des deux accès au pont %s" % c)
			landings += 1
	check(landings > 0 and paths == terrain.paths and water == terrain.water, "masques de déplacement conservés")
	check(world._plant_sway("arbre_maison", false) == 0.0 and world._plant_sway("eau_pont_bois", false) == 0.0, "bâtisses et tabliers immobiles")
	check(world._plant_sway("ble", false) > world._plant_sway("sapin", false) and world._plant_sway("eau_roseaux", false) > 0.0, "souplesse des cultures et roseaux")
	for quality: int in [1, 2, 3]:
		settings.graphics_quality = quality
		var ex: Node3D = explorer.new()
		ex.zone_id = "foret_sylve"
		ex.terrain = terrain
		ex.hero_class = "Tank"
		root.add_child(ex)
		var layer := ex.get_node_or_null("Meteo") as MultiMeshInstance3D
		check((layer == null) == (quality == 1), "météo selon la qualité")
		check((ex.actor._mat.get_shader_parameter("sylve_light") == true) == (quality != 1), "éclairage privé de l'explorateur")
		if layer != null:
			check(layer.multimesh.instance_count == (160 if quality == 3 else 128), "budget de la nappe météo")
			var cell: Vector2i = load("res://scripts/adventure3d/Adv3DWorld.gd").world_to_cell(ex.position)
			ex.terrain = {"paths":{cell:true}}
			ex._place_feet(0.1)
			check(ex._dust.emitting and ex._dust_ground == 0, "pas sur pavés")
			ex.terrain.paths.clear()
			ex._place_feet(0.1)
			check(ex._dust.emitting and ex._dust_ground == 1, "pas dans l’herbe")
			ex._place_feet(0.0)
			check(not ex._dust.emitting, "aucun pas à l’arrêt")
			var c := Vector2i(12, 12)
			while absi(hash(c)) % 3 != 0:
				c.x += 1
			ex.terrain = {"obstacles": {c: "rock"}}
			ex._startle(c - Vector2i.RIGHT)
			check(ex._eruption > 5.5, "aucun oiseau déclenché par un rocher")
			ex.terrain.obstacles[c] = "tree"
			ex._startle(c - Vector2i.RIGHT)
			check(ex._eruption == 0.0 and ex._last_flushed == c, "envol depuis un arbre")
		ex.free()
	var counter: Label = load("res://scripts/PerfCounter.gd").new()
	for i in range(3000):
		counter._record_frame(16000 if i < 2400 else 36000)
	check(counter._last_minute.contains("16.0 ms") and counter._last_minute.contains("36.0 ms"), "médiane et p95 sur une minute synthétique")
	check(counter._samples.is_empty() and counter._elapsed_us == 0, "compteur réinitialisé")
	check(counter._last_minute.contains("600 >25 ms") and counter._last_minute.contains("50.0 i/s"), "images lentes et débit réel")
	counter._record_frame(12000)
	counter._record_frame(6000000)
	check(counter._samples.size() == 2, "les longs blocages sont comptés")
	counter.track_minute = true
	counter.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(counter._last_minute.is_empty() and counter._samples.is_empty(), "reprise après veille")
	counter.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	counter.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	counter._record_frame(65000000)
	check(counter._elapsed_us == 0 and counter._minute_text() == "Mesure suspendue", "reprise avant le retour au premier plan")
	counter.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	counter.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	counter.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	counter._record_frame(65000000)
	check(counter._samples.is_empty(), "retour au premier plan avant la reprise")
	counter.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var debug_before: bool = settings.show_perf
	settings.show_perf = true
	settings.graphics_quality = 0
	root.add_child(counter)
	for i in range(2999):
		counter._record_frame(20000)
	check(counter._minute_text() == "Mesure 59 / 60 s", "la mesure ne finit pas en avance")
	counter._record_frame(1020000)
	counter._process(0.6)
	var detail: String = counter._minute_text()
	check(detail.contains("61.0 s") and detail.contains("p99 20.0 ms") and detail.contains("max 1020.0 ms"), "durée du relevé et blocage réel à l’écran")
	check(counter.text.contains(detail) and detail.contains("3000 images") and detail.contains("Auto (") and detail.contains("vue "), "profil et vue accessibles sans les journaux")
	check(counter.mouse_filter == Control.MOUSE_FILTER_IGNORE, "le compteur ne capte pas les gestes")
	for line: String in detail.split("\n"):
		var width := counter.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		check(width < 960, "ligne de mesure sur une demi-largeur de référence")
	counter._record_frame(16000)
	check(counter._minute_text() == detail, "résultat stable pendant le relevé suivant")
	counter.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	counter.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(counter.text == "Mesure 0 / 60 s" and counter._last_frame == 0, "nouvelle série après interruption")
	counter._process(0.6)
	check(not counter.text.contains("10000 i/s") and not counter.text.contains("1020.0 ms"), "aucun débit fictif ou pic périmé à la reprise")
	settings.show_perf = debug_before
	counter.free()
	settings.graphics_quality = saved
	gm.active_save = previous
