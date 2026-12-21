extends SceneTree
## The modular ISO actor must preserve the painted materials from the 3D rig
## and move every visible part ahead of a bridge without affecting other actors.
var fails := 0

func ck(ok: bool, label: String) -> void:
	print(("  ok  " if ok else "  ÉCHEC  ") + label)
	if not ok:
		fails += 1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var gm := root.get_node("GameManager")
	var previous: Dictionary = gm.get("active_save")
	for classe: String in ["Tank", "Chasseur", "Mage", "Assassin", "Heal", "Sylvain"]:
		var save := {"zimut2_roster": true, "team": [{"classe": classe, "equipment": {"casque": {"name": "Casque en cuir"}, "arme": {"name": "Double épée"}, "armure": {"name": "Brigandine"}}}]}
		var before := save.duplicate(true)
		gm.set("active_save", save)
		var reference := HeroGearRig.player(classe, false)
		var actor := AdvIsoActor.player(classe)
		var other := AdvIsoActor.player(classe)
		root.add_child(actor)
		root.add_child(other)
		var glb := HeroGlb.FILES.has(classe)
		ck(actor._inst is Adv3DHeroRig, classe + " modèle modulaire actif")
		ck(save == before, classe + " lecture de l'équipement sans mutation")
		ck(actor._mat != null and not actor._gear_materials.is_empty(), classe + " matériaux corps et équipements présents")
		if glb:
			ck(actor._mat.shader == HeroGlb.INK_SHADER and actor._mat.get_shader_parameter("use_pigment"), classe + " cel-shading et pigments conservés")
			var matching := true
			var independent := true
			var registered := true
			var gear_preserved := false
			var by_source: Dictionary = {}
			for original: MeshInstance3D in reference.find_children("*", "MeshInstance3D", true, false):
				var part := actor._inst.get_node_or_null(reference.get_path_to(original)) as MeshInstance3D
				var next_part := other._inst.get_node_or_null(reference.get_path_to(original)) as MeshInstance3D
				var src := original.material_override as ShaderMaterial
				if part == null or next_part == null or src == null:
					matching = false
					continue
				var dst := part.material_override as ShaderMaterial
				if dst == null or dst.shader != HeroGlb.INK_SHADER:
					matching = false
					continue
				for param: String in ["pigment_is_srgb", "use_pigment", "tint_srgb", "ink_strength"]:
					matching = matching and dst.get_shader_parameter(param) == src.get_shader_parameter(param)
				independent = independent and dst != src and dst != next_part.material_override
				registered = registered and (dst == actor._mat or dst in actor._gear_materials)
				if by_source.has(src):
					registered = registered and by_source[src] == dst
				by_source[src] = dst
				if original.get_parent().has_meta("hero_gear") and dst in actor._gear_materials:
					gear_preserved = true
			ck(matching and gear_preserved, classe + " teintes, pigments et contours de toutes les pièces conservés")
			ck(independent and registered, classe + " un matériau par variante et par acteur")
			ck(not actor._mat.shader.code.contains("if (front_bias"), classe + " profondeur sans branche mobile")
		else:
			ck(actor._mat.get_shader_parameter("use_vertex_color"), classe + " couleurs du corps historique préservées")
		# La calibration des anciens squelettes ne doit jamais utiliser les os du tissu.
		var grounded_origin := actor._inst.position
		actor._ground_feet()
		ck(actor._inst.position.is_equal_approx(grounded_origin), classe + " origine du rig conservée au sol")
		actor.set_on_bridge(0.35)
		actor._ground_feet()
		ck(actor._inst.position.is_equal_approx(grounded_origin), classe + " origine conservée sur le pont")
		ck(is_equal_approx(actor.position.y, 0.35), classe + " surélévation")
		ck(_depth_is(actor, AdvIsoActor.BRIDGE_FRONT_BIAS), classe + " toutes les pièces devant le pont")
		ck(_depth_is(other, 0.0), classe + " autre acteur inchangé")
		if glb:
			var shared_unchanged := true
			for mesh: MeshInstance3D in reference.find_children("*", "MeshInstance3D", true, false):
				var mat := mesh.material_override as ShaderMaterial
				shared_unchanged = shared_unchanged and is_zero_approx(float(mat.get_shader_parameter("front_bias")))
			ck(shared_unchanged, classe + " matériaux partagés hors ISO inchangés")
		actor.set_on_bridge(-1.0)
		ck(is_zero_approx(actor.position.y), classe + " retour à hauteur normale")
		ck(_depth_is(actor, 0.0), classe + " profondeur restaurée sur toutes les pièces")
		actor.free()
		other.free()
		reference.free()
	gm.set("active_save", previous)
	print("ÉCHECS : ", fails)
	quit(1 if fails else 0)

func _depth_is(actor: AdvIsoActor, expected: float) -> bool:
	if not is_equal_approx(float(actor._mat.get_shader_parameter("front_bias")), expected):
		return false
	for mat: ShaderMaterial in actor._gear_materials:
		if not is_equal_approx(float(mat.get_shader_parameter("front_bias")), expected):
			return false
	return true
