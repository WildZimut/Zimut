extends SceneTree
## Les grands éléments changent le dessin d'un obstacle, jamais le parcours.
var errors := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("ÉCHEC ", label)


func _run() -> void:
	var world: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	for source: String in [world.DECOR_SHADER, world.GROUND_SHADER]:
		var shader := Shader.new()
		shader.code = source
		_check(not shader.get_shader_uniform_list().is_empty(), "compilation des matières filtrées")
	_check(not world.DECOR_SHADER.contains("FRAGCOORD"), "trame indépendante du déplacement de la caméra")
	_check(world.DECOR_SHADER.contains("textureGrad(tex, coords") and world.GROUND_SHADER.contains("textureLod(noise, (cell"), "filtrage des contours et variante de sol stable")
	var terrain: GDScript = load("res://scripts/AdventureTerrain.gd")
	var grid: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	root.get_node("GameManager").active_save = {"adventure_view": "iso"}
	for zone: String in ["foret_sylve", "brasier_cendres"]:
		var t: Dictionary = terrain.zone_terrain(zone)
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(zone.hash()) + 77031
		var clear: Dictionary = t["bridge_clear"]
		for option: Array in world.decor_choices(t.biome, "bridge"):
			_check(world.DECK_ANCHORS.has(option[0]), "appuis du pont " + option[0])
		var names: Array = world.LANDMARKS[t["biome"]]
		var found: Dictionary = {}
		var falls := 0
		var groves := 0
		_check(names.size() == 9, "rotation à 9 variétés " + zone)
		var solids: Dictionary = t.obstacles.duplicate(true)
		for key: String in names:
			var tex: Texture2D = world.decor_texture("paysages/" + key)
			_check(tex != null and tex.get_image().has_mipmaps(), "illustration et mipmaps " + key)
		for e: Array in world.decor_list(t, rng):
			var fam: String = String(e[0]).get_slice("#", 0).get_slice(":", 0)
			var c: Vector2i = grid.world_to_cell(Vector3(e[1], 0.0, e[2]))
			if fam == "chute":
				falls += 1
				_check(c in t.water and (c.x == 0 or c.y == 0), zone + " / cascade à la source")
			var cluster: Array = world._grove(t, fam, e, ["arbre", 2.0], clear)
			if not cluster.is_empty():
				groves += 1
				_check(t.obstacles.has(c) and not clear.has(c) and not t.paths.has(c), "massif sur obstacle " + str(c))
			if fam == "ponton" or fam == "quai":
				var axis := Vector2i.RIGHT if e[0].ends_with(":x") else Vector2i.DOWN
				var delta: Vector3 = Vector3(axis.x, 0, axis.y) * grid.CELL * (0.425 if fam == "ponton" else 0.625)
				var mid := Vector3(e[1], 0, e[2])
				var a: Vector2i = grid.world_to_cell(mid - delta)
				var b: Vector2i = grid.world_to_cell(mid + delta)
				_check((t.dock_cells.has(a) and t.water.has(b)) or (t.dock_cells.has(b) and t.water.has(a)), zone + " / " + fam)
			if fam != "bridge" and clear.has(c):
				_check(false, "%s sur un accès au pont %s" % [fam, str(c)])
			var art: Array = world._landmark(t, fam, e, [])
			if art.is_empty():
				continue
			var key: String = String(art[0]).get_file()
			_check(key in names and world.in_zone(t, c), zone + " / " + key)
			_check(not t.paths.has(c) and not t.water.has(c) and c not in t.pois and c not in t.gates and c != t.start, "passage libre " + str(c))
			_check(float(art[1]) < 1.5 or t.obstacles.has(c), "grand décor hors obstacle " + str(c))
			found[key] = int(found.get(key, 0)) + 1
		_check(falls == 1 and groves > 0, zone + " / source et massifs")
		_check(t.obstacles == solids, zone + " / collisions inchangées par le semis des décors")
		print(zone, " ", found)
		_check_quality(world, t, zone)
		_check(found.size() == names.size(), "variété du paysage " + zone)
	print("Paysages ISO — %d erreur(s)" % errors)
	quit(1 if errors else 0)


func _check_quality(world: GDScript, t: Dictionary, zone: String) -> void:
	var settings := root.get_node("GameSettings")
	var saved: int = settings.graphics_quality
	var walls: Dictionary = t.obstacles.duplicate()
	var wet: Dictionary = t.water.duplicate()
	var surface: Dictionary = world._surface_water(t)
	var expected: Array = []
	for quality: int in [2, 1]:
		settings.graphics_quality = quality
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(zone.hash()) + 77031
		var water: MeshInstance3D = world._build_water(t)
		var liquid := water.material_override as ShaderMaterial
		var woods := zone == "foret_sylve" and quality == 2 and bool(world.DA)
		_check(liquid.shader.get_shader_uniform_list().size() > 0, zone + " / compilation de l'eau")
		_check((liquid.get_shader_parameter("canopy") == 1.0) == woods, zone + " / reflets réservés à la Sylve en Haute")
		_check(float(liquid.get_shader_parameter("speed")) == (1.0 if quality == 2 else 0.0), zone + " / vitesse du clapot")
		_check(wet == t.water and surface == world._surface_water(t), zone + " / rives et tabliers conservés")
		water.free()
		var scene: Node3D = world._build_decor(t, rng)
		var effect := scene.get_node_or_null("Embruns" if zone == "foret_sylve" else "Fumerolles") as MultiMeshInstance3D
		_check((effect != null) == (quality == 2), zone + " / particules en qualité haute uniquement")
		if effect != null:
			var mat := effect.multimesh.mesh.material as ShaderMaterial
			_check(not mat.shader.get_shader_uniform_list().is_empty(), "matière des particules")
		if quality == 2:
			expected = t.decor_solids.duplicate()
		_check(walls == t.obstacles and expected == t.decor_solids, zone + " / collisions inchangées")
		scene.free()
	settings.graphics_quality = saved
