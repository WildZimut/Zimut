extends SceneTree
## V563 : défilement de la « Carte des nations » — flèches, onglet actif toujours visible, glisser sans ouvrir
## d'onglet, légende de la carte entière visible.
## Lancement : godot --headless --path . -s tests/test_carte_defilement_v563.gd
var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Test défilement")
	d["campaign_mode"] = "adventure"
	d["adventure"] = pm.call("adventure_state", d)
	gm.active_slot = 4
	gm.active_save = d
	var Atlas: GDScript = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	var atlas: Control = Atlas.new()
	root.add_child(atlas)
	atlas.setup(d, d["adventure"], "foret_sylve", {}, null)
	for _k in 4:
		await process_frame
	var sc: ScrollContainer = atlas.find_child("TabsScroll", true, false)
	var prev: Button = atlas.find_child("TabsPrev", true, false)
	var nxt: Button = atlas.find_child("TabsNext", true, false)
	check(sc != null and prev != null and nxt != null, "bande d'onglets avec flèches")
	check(sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "plus de grosse barre de défilement")
	check(nxt.visible and not nxt.disabled, "flèche ▶ active : des onglets sont masqués à droite")
	var x0: int = sc.scroll_horizontal
	nxt.pressed.emit()
	await create_timer(0.4).timeout
	check(sc.scroll_horizontal > x0, "▶ fait défiler la bande (%d → %d)" % [x0, sc.scroll_horizontal])
	check(not prev.disabled, "◀ devient active")
	# dernier onglet : il est ramené entièrement dans la vue
	var last: int = atlas.tab_count() - 1
	atlas.select_tab(last)
	await create_timer(0.5).timeout
	var b: Button = atlas._buttons[last]
	check(b.position.x + b.size.x <= sc.scroll_horizontal + sc.size.x + 1.0, "onglet sélectionné entièrement visible")
	check(nxt.disabled, "▶ grisée au bout de la bande")
	# un onglet relâché après un glisser ne s'ouvre pas
	var cur: int = atlas.current_tab()
	atlas._tabs_press_x = sc.scroll_horizontal + 200
	atlas._on_tab_pressed(1)
	check(atlas.current_tab() == cur, "glisser sur un onglet ne l'ouvre pas")
	atlas._tabs_press_x = sc.scroll_horizontal
	atlas._on_tab_pressed(1)
	check(atlas.current_tab() == 1, "toucher un onglet l'ouvre")
	# légende de la carte : autant de lignes que nécessaire
	var Mini: GDScript = load("res://scripts/adventure3d/Adv3DMinimap.gd")
	var mm: Control = Mini.new()
	mm.full = true
	mm.size = Vector2(900, 700)
	root.add_child(mm)
	mm.set_player(Vector2(2, 2), 0.0)      # légende complète (avec « Vous »)
	check(mm._legend_height() >= 20.0 + 34.0 * 3.0, "légende sur 3 lignes à 900 px (%.0f px)" % mm._legend_height())
	mm.size = Vector2(1800, 700)
	check(mm._legend_height() < 20.0 + 34.0 * 3.0, "légende plus courte quand la place le permet")
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
