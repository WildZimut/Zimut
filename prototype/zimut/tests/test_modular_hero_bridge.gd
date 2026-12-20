extends SceneTree
## The procedural hero must compile without direct autoload identifiers and
## keep the same bridge depth behaviour for body and attached equipment.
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
	var save := {"zimut2_roster": true, "team": [{"classe": "Tank", "equipment": {"casque": {"name": "Casque en cuir"}, "arme": {"name": "Double épée"}}}]}
	var before := save.duplicate(true)
	gm.set("active_save", save)
	var actor := AdvIsoActor.player("Tank")
	root.add_child(actor)
	ck(actor._inst is Adv3DHeroRig, "Modèle modulaire actif")
	ck(save == before, "Lecture de l'équipement sans mutation")
	ck(actor._mat != null and actor._mat.get_shader_parameter("use_vertex_color"), "Couleurs du corps préservées")
	ck(not actor._gear_materials.is_empty(), "Matériaux des équipements présents")
	actor.set_on_bridge(0.35)
	ck(is_equal_approx(actor.position.y, 0.35), "Surélévation du modèle")
	ck(is_equal_approx(float(actor._mat.get_shader_parameter("front_bias")), AdvIsoActor.BRIDGE_FRONT_BIAS), "Corps devant le pont")
	for mat: ShaderMaterial in actor._gear_materials:
		ck(is_equal_approx(float(mat.get_shader_parameter("front_bias")), AdvIsoActor.BRIDGE_FRONT_BIAS), "Équipement devant le pont")
	actor.set_on_bridge(-1.0)
	ck(is_zero_approx(actor.position.y), "Retour à hauteur normale")
	ck(is_zero_approx(float(actor._mat.get_shader_parameter("front_bias"))), "Profondeur du corps restaurée")
	for mat: ShaderMaterial in actor._gear_materials:
		ck(is_zero_approx(float(mat.get_shader_parameter("front_bias"))), "Profondeur de l'équipement restaurée")
	gm.set("active_save", previous)
	actor.free()
	print("ÉCHECS : ", fails)
	quit(1 if fails else 0)
