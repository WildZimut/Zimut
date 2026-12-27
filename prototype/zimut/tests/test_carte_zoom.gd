extends SceneTree
## « Carte des nations » — zoom et localisation (retour en jeu) :
## la carte d'une nation se zoome (molette, boutons, pinch → zoom_step), se déplace (pan),
## et une ligne des listes de droite (lieu, donjon, portail, quête) centre la carte sur
## l'élément et fait pulser un anneau doré (locate / _locate).
##   godot --headless --path . -s tests/test_carte_zoom.gd

var fails: int = 0
var Atlas: GDScript = null
var MM: GDScript = null


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	Atlas = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	MM = load("res://scripts/adventure3d/Adv3DMinimap.gd")
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var d: Dictionary = pm.new_game(4, "Test zoom carte")
	d["campaign_mode"] = "adventure"
	d["adventure"] = pm.call("adventure_state", d)
	d["level"] = 14
	(d["player"] as Dictionary)["level"] = 14   # Passe 03 : le déblocage des quêtes principales suit le niveau joueur
	gm.active_slot = 4
	gm.active_save = d
	var adv: Dictionary = d["adventure"]
	pm.adventure_unlock_zone(adv, "brasier_cendres")
	pm.adventure_unlock_zone(adv, "foret_sylve")

	# ── 1. Zoom de la mini-carte plein écran ────────────────────────────────────────
	var mm: Control = MM.new()
	mm.full = true
	root.add_child(mm)
	var terrain: Dictionary = AdventureTerrain.zone_terrain("foret_sylve")
	mm.setup(terrain, {"ground": [Color(0.3, 0.6, 0.3), Color(0.25, 0.5, 0.25)], "path": Color(0.7, 0.6, 0.4)})
	await process_frame
	mm.size = Vector2(900, 700)
	check(is_equal_approx(float(mm.zoom), 1.0), "zoom initial = 1 (toute la carte)")
	mm.zoom_step(1.3)
	check(float(mm.zoom) > 1.0, "zoom_step agrandit (%.2f)" % float(mm.zoom))
	var z1: float = float(mm.zoom)
	mm.zoom_step(1.0 / 1.3)
	check(float(mm.zoom) < z1, "zoom_step(1/f) réduit")
	for i: int in range(20):
		mm.zoom_step(1.3)
	check(is_equal_approx(float(mm.zoom), float(MM.ZOOM_MAX)), "zoom borné au maximum (%.2f)" % float(mm.zoom))
	mm.locate(Vector2i(10, 3))
	check((mm.highlight as Vector2i) == Vector2i(10, 3), "locate : la case est surlignée")
	check(float(mm.zoom) <= float(MM.ZOOM_MAX) and float(mm.zoom) >= float(MM.ZOOM_LOCATE) - 0.01,
		"locate : zoom de localisation (%.2f)" % float(mm.zoom))
	mm.reset_view()
	check(is_equal_approx(float(mm.zoom), 1.0) and (mm.highlight as Vector2i).x < 0,
		"reset_view : zoom 1 et plus de surbrillance")
	mm.queue_free()

	# ── 2. L'atlas : boutons de zoom et localisation depuis les listes ─────────────
	var atlas: Control = Atlas.new()
	root.add_child(atlas)
	atlas.setup(d, adv, "foret_sylve", {}, null)
	await process_frame
	var zone: String = "foret_sylve"
	atlas.select_tab(1 + pm.adventure_chain().find(zone))
	await process_frame
	var holder: Control = atlas._nation_panels.get(zone)
	check(holder != null, "l'onglet de la nation se construit")
	var zr: Control = holder.find_child("ZoomRow_" + zone, true, false)
	check(zr != null, "rangée de zoom présente sous la carte")
	var mmn: Control = atlas._nation_maps.get(zone)
	check(mmn != null, "la carte de la nation est enregistrée")
	if mmn != null:
		atlas._locate(zone, Vector2i(6, 2))
		check((mmn.highlight as Vector2i) == Vector2i(6, 2), "_locate depuis une liste : la case est surlignée")
		check(float(mmn.zoom) >= float(MM.ZOOM_LOCATE) - 0.01, "_locate : la carte est zoomée sur l'élément")
	# clic simulé sur la ligne du lieu « Sanctuaire des runes » (6,2) : la carte le surligne
	var clicked: int = 0
	var located: bool = false
	for r: Node in (holder as Node).find_children("*", "HBoxContainer", true, false):
		if String((r as Control).tooltip_text) != "Toucher pour localiser sur la carte":
			continue
		clicked += 1
		var labels: Array = (r as Control).find_children("*", "Label", true, false)
		var is_runes: bool = false
		for l: Label in labels:
			if String(l.text).contains("Sanctuaire des runes"):
				is_runes = true
		if is_runes:
			var ev: InputEventMouseButton = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = Vector2(5, 5)
			(r as Control).gui_input.emit(ev)
			located = mmn != null and (mmn.highlight as Vector2i) == Vector2i(6, 2)
	check(clicked >= 5, "des lignes cliquables existent dans les listes (%d)" % clicked)
	check(located, "un clic sur la ligne « Sanctuaire des runes » localise (6, 2) sur la carte")

	# ── 2 bis. Bâtisses visitables : listées et localisables ───────────────────────
	var IT: GDScript = load("res://scripts/adventure_iso/AdvIsoInterior.gd")
	var inters: Array = IT.interior_doors(AdventureTerrain.zone_terrain(zone))
	var found_b: bool = false
	var located_b: bool = false
	for card_node: Node in (holder as Node).find_children("*", "Label", true, false):
		if String((card_node as Label).text).begins_with("🏠 Bâtisses"):
			found_b = true
	if found_b and not inters.is_empty():
		var door0: Vector2i = inters[0]["door"] as Vector2i
		for r3: Node in (holder as Node).find_children("*", "HBoxContainer", true, false):
			if String((r3 as Control).tooltip_text) != "Toucher pour localiser sur la carte":
				continue
			for l3: Label in (r3 as Control).find_children("*", "Label", true, false):
				if String(l3.text).contains(AdvIsoInterior.title(String(inters[0]["interior"]))):
					var ev3: InputEventMouseButton = InputEventMouseButton.new()
					ev3.button_index = MOUSE_BUTTON_LEFT
					ev3.pressed = true
					(r3 as Control).gui_input.emit(ev3)
					located_b = mmn != null and (mmn.highlight as Vector2i) == door0
					break
			if located_b:
				break
	check(found_b, "carte « 🏠 Bâtisses » présente dans les détails de la nation")
	if not (inters as Array).is_empty():
		check(located_b, "un clic sur une bâtisse localise son seuil %s" % [str(inters[0]["door"])])

	# ── 3. Onglet Quêtes : la carte de la fiche localise le PNJ donneur ────────────
	atlas.open_quests()
	await process_frame
	var qmap: Control = atlas._quest_detail.find_child("QuestMap", true, false)
	check(qmap != null, "la fiche quête affiche une carte")
	if qmap != null:
		check((qmap.highlight as Vector2i).x >= 0, "la carte de la fiche localise le PNJ de la quête")

	# ── 4. Code couleur des quêtes : rouge = principales, jaune = secondaires ──────
	var n_main: int = 0
	var n_sec: int = 0
	for r2: Dictionary in atlas._quest_rows:
		var b2: Button = r2["button"]
		var fc: Color = (b2 as Button).get_theme_color("font_color")
		if String(r2["entry"]["st"]) == "done_all":
			continue
		if bool(r2["entry"].get("main", false)):
			n_main += 1
			check(fc.r > 0.9 and fc.g < 0.55 and fc.b < 0.55, "ligne principale en rouge (%s)" % fc)
		else:
			n_sec += 1
			check(fc.r > 0.9 and fc.g > 0.7 and fc.b < 0.5, "ligne secondaire en jaune (%s)" % fc)
	check(n_main >= 1 and n_sec >= 1, "journal : au moins une quête principale et une secondaire (%d/%d)" % [n_main, n_sec])

	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
