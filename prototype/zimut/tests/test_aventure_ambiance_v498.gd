extends SceneTree
## V498 : ambiance de particules des deux modes Aventure (vue 3D et vue ISO).
##   • une famille de particules par biome, reprise du plateau tactique (SceneryAmbient) ;
##   • des lucioles en plus dans les forêts et les brumes ;
##   • les deux vues 3D et la vue ISO posent l'ambiance sur leur monde.
##
## Le script est chargé dynamiquement : il dépend des autoloads (GameSettings via GfxQuality),
## que le compilateur ne connaît pas encore quand il compile un script lancé par `-s`.
##
## Lancement : godot --headless --path . -s tests/test_aventure_ambiance_v498.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame

	var ambient: GDScript = load("res://scripts/adventure3d/Adv3DAmbient.gd")
	check(ambient != null, "le constructeur d'ambiance se charge")
	if ambient == null:
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 1. Une famille par biome : forêt, montagne, désert, donjon, Brumes et nations récentes.
	var consts: Dictionary = ambient.get_script_constant_map()
	var kinds: Dictionary = consts.get("KINDS", {})
	check(kinds.size() >= 8, "les familles de particules sont déclarées (%d)" % kinds.size())
	for pair: Array in [["Forêt", "leaves"], ["Montagne", "snow"], ["Désert", "sand"],
			["Donjon", "ember"], ["Brumes", "fog"], ["Marées", "bubble"], ["Cristaux", "sparkle"]]:
		check(String(ambient.call("kind_for", pair[0])) == String(pair[1]),
			"%s : particules « %s »" % [pair[0], pair[1]])

	# 2. La pastille douce est générée une fois et partagée.
	var dot: Texture2D = ambient.call("_dot_texture") as Texture2D
	check(dot != null, "la pastille douce est générée")
	if dot != null:
		check(dot.get_width() == int(consts.get("DOT_PX", 0)), "la pastille a la taille annoncée")
		check(dot == ambient.call("_dot_texture"), "la pastille n'est générée qu'une fois")

	# 3. Une ambiance de forêt : plusieurs particules, toutes dans la colonne d'air, dont des lucioles.
	var amb: Node3D = ambient.call("build", Vector2i(18, 18), 4242, "Forêt") as Node3D
	check(amb != null, "l'ambiance de forêt est construite")
	if amb == null:
		print("ÉCHECS : ", fails)
		quit(1)
		return
	root.add_child(amb)
	await process_frame
	var n: int = int(amb.call("count"))
	check(n >= 8, "l'ambiance compte plusieurs particules (%d)" % n)
	check(amb.get_child_count() == n, "chaque particule est un nœud de l'ambiance")
	var parts: Array = amb.get("_parts")
	var fireflies: int = 0
	var in_air: int = 0
	for p: Dictionary in parts:
		if bool(p["firefly"]):
			fireflies += 1
		var pos: Vector3 = p["pos"]
		if pos.y >= float(consts.get("Y_MIN", 0.0)) and pos.y <= float(consts.get("Y_MIN", 0.0)) + float(consts.get("SPAN_Y", 0.0)):
			in_air += 1
	check(fireflies >= 3, "la forêt compte des lucioles (%d)" % fireflies)
	check(in_air == n, "toutes les particules volent dans la colonne d'air")

	# 4. Chaque particule est un quad doux, facturé écran, insensible à la lumière du biome.
	var first: MeshInstance3D = amb.get_child(0) as MeshInstance3D
	check(first != null and first.mesh is QuadMesh, "une particule est un quad")
	check(first.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "une particule ne projette pas d'ombre")
	var mat: StandardMaterial3D = first.material_override as StandardMaterial3D
	check(mat != null, "la particule a son matériau")
	if mat != null:
		check(mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "la particule ne dépend pas de la lumière")
		check(mat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED, "la particule fait toujours face à la caméra")
		check(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "la particule est translucide")
		check(mat.albedo_texture == dot, "la particule utilise la pastille douce")

	# 5. Les particules vivent : elles se déplacent et restent finies après plusieurs images.
	var before: Vector3 = Vector3(parts[0]["pos"])
	amb.call("_process", 0.5)
	var after: Vector3 = Vector3(parts[0]["pos"])
	check(before != after, "la particule se déplace avec le temps")
	check(is_finite(after.x) and is_finite(after.y) and is_finite(after.z), "la position reste finie")
	check(after.y >= float(consts.get("Y_MIN", 0.0)) - 0.001, "la particule ne passe pas sous le sol")
	amb.queue_free()

	# 6. Une zone sans particules propres garde les feuilles ; la neige tombe, la braise monte.
	var mont: Node3D = ambient.call("build", Vector2i(10, 10), 77, "Montagne") as Node3D
	check(mont != null and int(mont.call("count")) >= 8, "l'ambiance de montagne est construite")
	if mont != null:
		var snow: Array = mont.get("_parts")
		check(snow.size() > 0 and float(snow[0]["vy"]) < 0.0, "la neige descend")
		mont.free()

	# 7. Les deux vues 3D d'Aventure et la vue ISO posent l'ambiance de leur zone.
	for path: String in ["res://scripts/adventure3d/Adventure3D.gd", "res://scripts/adventure3d/AdventureOpen3D.gd",
			"res://scripts/adventure_iso/AdventureIso.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		check(src.contains("Adv3DAmbient.build("), "%s : ambiance ajoutée au monde" % path.get_file())

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
