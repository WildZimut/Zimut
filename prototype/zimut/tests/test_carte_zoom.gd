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

	# ── 1 bis. Passe 03 (01) : glisser et pincement, événements réels injectés ─────
	check(mm.mouse_filter == Control.MOUSE_FILTER_STOP,
		"carte plein écran : mouse_filter STOP (elle ne peut plus ignorer le doigt)")
	mm.reset_view()
	mm.zoom_step(2.0)
	await process_frame
	var f0: Vector2 = mm._zoom_focus
	check(f0.x > 0.0, "zoom 2 : un point focal est défini (%s)" % str(f0))
	# glisser au doigt : la carte suit (point de départ = point d'arrivée)
	var t1: InputEventScreenTouch = InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(400, 300)
	root.push_input(t1, true)
	var d1: InputEventScreenDrag = InputEventScreenDrag.new()
	d1.index = 1
	d1.position = Vector2(460, 340)
	root.push_input(d1, true)
	await process_frame
	var f1: Vector2 = mm._zoom_focus
	check(not f1.is_equal_approx(f0), "glisser au doigt : la carte se déplace (%s → %s)" % [str(f0), str(f1)])
	# le point visé suit le doigt : delta attendu = -(dépacement écran) / pas de dessin
	var want: Vector2 = -(Vector2(460, 340) - Vector2(400, 300)) / mm._last_cell
	check(f1.is_equal_approx(f0 + want) or (f1 - f0).length() < 0.01,
		"glisser : la carte suit le doigt (delta %.1f vs %.1f cases)" % [(f1 - f0).length(), want.length()])
	var t1u: InputEventScreenTouch = InputEventScreenTouch.new()
	t1u.index = 1
	t1u.pressed = false
	t1u.position = Vector2(460, 340)
	root.push_input(t1u, true)
	await process_frame
	# butée sur le bord, puis glisser inverse : la carte doit repartir (focal borné)
	var td: InputEventScreenTouch = InputEventScreenTouch.new()
	td.index = 1
	td.pressed = true
	td.position = Vector2(450, 300)
	root.push_input(td, true)
	for i: int in range(12):
		var dd: InputEventScreenDrag = InputEventScreenDrag.new()
		dd.index = 1
		dd.position = Vector2(450 + (i + 1) * 40, 300)
		root.push_input(dd, true)
	var t1u2: InputEventScreenTouch = InputEventScreenTouch.new()
	t1u2.index = 1
	t1u2.pressed = false
	t1u2.position = Vector2(930, 300)
	root.push_input(t1u2, true)
	await process_frame
	var fb: Vector2 = mm._zoom_focus
	check(fb.x <= float(mm._size.x), "butée droite : le focal est borné (%.1f ≤ %.1f)" % [fb.x, float(mm._size.x)])
	var t2: InputEventScreenTouch = InputEventScreenTouch.new()
	t2.index = 1
	t2.pressed = true
	t2.position = Vector2(450, 300)
	root.push_input(t2, true)
	var d2: InputEventScreenDrag = InputEventScreenDrag.new()
	d2.index = 1
	d2.position = Vector2(350, 300)
	root.push_input(d2, true)
	var t2u: InputEventScreenTouch = InputEventScreenTouch.new()
	t2u.index = 1
	t2u.pressed = false
	t2u.position = Vector2(350, 300)
	root.push_input(t2u, true)
	await process_frame
	check(float(mm._zoom_focus.x) > fb.x, "après la butée, le glisser inverse fait repartir la carte")
	# pincement à deux doigts : écarter → zoom in, sous le milieu des doigts
	mm.reset_view()
	mm.zoom_step(1.0)
	await process_frame
	var z0: float = float(mm.zoom)
	var tp1: InputEventScreenTouch = InputEventScreenTouch.new()
	tp1.index = 1
	tp1.pressed = true
	tp1.position = Vector2(300, 300)
	root.push_input(tp1, true)
	var tp2: InputEventScreenTouch = InputEventScreenTouch.new()
	tp2.index = 2
	tp2.pressed = true
	tp2.position = Vector2(420, 300)
	root.push_input(tp2, true)
	var dp1: InputEventScreenDrag = InputEventScreenDrag.new()
	dp1.index = 1
	dp1.position = Vector2(240, 300)
	root.push_input(dp1, true)
	var dp2: InputEventScreenDrag = InputEventScreenDrag.new()
	dp2.index = 2
	dp2.position = Vector2(480, 300)
	root.push_input(dp2, true)
	await process_frame
	check(float(mm.zoom) > z0, "pincement écarté : la carte zoome (%.2f → %.2f)" % [z0, float(mm.zoom)])
	check(mm._pinching, "deux doigts : mode pincement actif (pas de pan en même temps)")
	# relever un doigt puis glisser avec l'autre : la carte ne saute pas
	var tp1u: InputEventScreenTouch = InputEventScreenTouch.new()
	tp1u.index = 1
	tp1u.pressed = false
	tp1u.position = Vector2(240, 300)
	root.push_input(tp1u, true)
	await process_frame
	check(not mm._pinching and mm._dragging, "un doigt relevé : retour au pan avec le doigt restant")
	var f2: Vector2 = mm._zoom_focus
	var dr3: InputEventScreenDrag = InputEventScreenDrag.new()
	dr3.index = 2
	dr3.position = Vector2(270, 300)
	root.push_input(dr3, true)
	await process_frame
	var got: Vector2 = mm._zoom_focus - f2
	var want2: Vector2 = -(Vector2(270, 300) - Vector2(480, 300)) / mm._last_cell
	check((got - want2).length() < 0.75, "relever un doigt : pas de saut (delta %.2f vs attendu %.2f cases)" % [got.length(), want2.length()])
	var tp2u: InputEventScreenTouch = InputEventScreenTouch.new()
	tp2u.index = 2
	tp2u.pressed = false
	tp2u.position = Vector2(270, 300)
	root.push_input(tp2u, true)
	# souris émulée par le tactile : ignorée (pas de double traitement)
	var emu: InputEventMouseButton = InputEventMouseButton.new()
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.pressed = true
	emu.position = Vector2(400, 300)
	root.push_input(emu, true)
	var emu2: InputEventMouseButton = InputEventMouseButton.new()
	emu2.button_index = MOUSE_BUTTON_LEFT
	emu2.device = InputEvent.DEVICE_ID_EMULATION
	emu2.pressed = false
	emu2.position = Vector2(400, 300)
	root.push_input(emu2, true)
	await process_frame
	check(not mm._dragging, "souris émulée (device = émulation) ignorée sur la carte plein écran")
	# légende : « Monstres » seulement quand la carte en montre
	check(not mm._legend_items().any(func(it: Array) -> bool: return String(it[0]) == "mob"),
		"légende sans monstres : pas de ligne « Monstres »")
	mm.set_markers([], [], [Vector2i(3, 3)])
	check(mm._legend_items().any(func(it: Array) -> bool: return String(it[0]) == "mob"),
		"légende avec monstres : ligne « Monstres » présente")
	mm.queue_free()
	await process_frame
	# mini-carte ronde : le toucher ouvre toujours la carte plein écran
	var mm2: Control = MM.new()
	mm2.full = false
	root.add_child(mm2)
	mm2.setup(AdventureTerrain.zone_terrain("foret_sylve"), {"ground": [Color(0.3, 0.6, 0.3), Color(0.25, 0.5, 0.25)], "path": Color(0.7, 0.6, 0.4)})
	await process_frame
	mm2.size = Vector2(200, 200)
	var sink: Array = []            # les lambdas capturent par valeur : on passe par un tableau
	mm2.tapped.connect(func() -> void: sink.append(1))
	var tt: InputEventScreenTouch = InputEventScreenTouch.new()
	tt.index = 0
	tt.pressed = true
	tt.position = mm2.global_position + Vector2(100, 100)
	root.push_input(tt, true)
	var ttu: InputEventScreenTouch = InputEventScreenTouch.new()
	ttu.index = 0
	ttu.pressed = false
	ttu.position = mm2.global_position + Vector2(100, 100)
	root.push_input(ttu, true)
	await process_frame
	check(sink.size() == 1, "mini-carte ronde : un toucher ouvre la carte (tapped émis)")
	mm2.queue_free()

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
