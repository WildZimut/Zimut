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
