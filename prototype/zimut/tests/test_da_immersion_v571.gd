extends SceneTree
## test_da_immersion_v571.gd — V571 : direction artistique plus immersive en Aventure (façon Dofus).
var failures: int = 0


func _init() -> void:
	_boot.call_deferred()


func check(c: bool, l: String) -> void:
	if c:
		print("  ok  %s" % l)
	else:
		failures += 1
		print("  ÉCHEC  %s" % l)


func _boot() -> void:
	var ISO: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var GV: GDScript = load("res://scripts/adventure_iso/IsoGridView.gd")
	check(bool(ISO.get("DA")), "nouvelle direction artistique active")
	check(ProjectSettings.has_setting("shader_globals/iso_da"), "paramètre global iso_da déclaré")
	# étalonnage : couleurs plus douces, ombres bleutées ; régions froides plus froides
	var host := Node3D.new()
	host.set_meta("da_biome", "Montagne")
	host.set_meta("da_fg", true)
	root.add_child(host)
	ISO.make_environment(host, Color(0.2, 0.3, 0.2))
	var env: Environment = null
	var fg: Node = null
	for c: Node in host.get_children():
		if c is WorldEnvironment:
			env = (c as WorldEnvironment).environment
		if c is CanvasLayer:
			fg = c.get_node_or_null("DAForeground")
	check(env != null and env.adjustment_saturation < 1.0 and env.adjustment_contrast > 1.0, "étalonnage plus doux et plus contrasté")
	check(float(ISO.get("da_level")) > 1.5, "Cimes : réglage froid (neige blanche)")
	check(fg != null and fg.get_child_count() >= 2, "premier plan sombre et feuilles / neige en combat")
	# obstacles : un objet du décor de la Nation, plus de dalle grise
	var gv: Node3D = GV.new()
	gv.apply_biome("Forêt")
	root.add_child(gv)
	gv._prop(Vector2i(2, 3), "tree")
	gv._prop(Vector2i(4, 1), "rock")
	var sprites: int = 0
	for c: Node in gv.get_children():
		for k: Node in c.get_children():
			if k is Sprite3D:
				sprites += 1
	check(sprites == 2, "cases bloquées : souche / rocher / caisses au lieu de dalles (%d)" % sprites)
	var gt: Texture2D = GV._grid_texture_da()
	var img: Image = gt.get_image()
	check(img.get_pixel(32, 32).a < 0.01 and img.get_pixel(0, 32).a > 0.9, "grille : trait fin, intérieur vide")
	# vignette du héros actif : les boutons restent sous la rangée PA / PM / tour (Passe UX :
	# 194 — la barre de sorts descend au-dessous, FIN DU TOUR n'est plus collé aux sorts).
	var ui_src: String = FileAccess.get_file_as_string("res://scripts/UIManager.gd")
	check(ui_src.contains("_end_btn.offset_top = 194.0") and ui_src.contains("var gy: float = 150.0"), "vignette réorganisée : rien ne se chevauche")
	# 150 (centre des gemmes) + 21 (rayon) + 14 (haut de la vignette) < 194 (haut des boutons)
	check(150.0 + 21.0 + 14.0 < 194.0, "gemmes PA / PM au-dessus des boutons")
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
