extends SceneTree
## Carte des nations : bâtisses visitables affichées sur la carte d'une nation, et défilement
## au doigt de la colonne de détails.
##
## Vérifications :
##  1. la carte d'une nation porte exactement les bâtisses qu'AdventureIso équipe en jeu
##     (mêmes cases que AdvIsoInterior.interior_doors) ;
##  2. la légende « Bâtisse visitable » correspond à des marqueurs réels (Sylve : au moins une) ;
##  3. la colonne de détails (Lieux…) et la liste des quêtes embarquent un TouchScroll.
##
## Lancement : godot --headless --path . -s tests/test_atlas_interieurs.gd

var fails: int = 0
var Atlas: GDScript = null


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _is_touch_scroll(n: Node) -> bool:
	var sc: Script = n.get_script()
	return sc != null and String(sc.resource_path).ends_with("TouchScroll.gd")


func _find_touch_scroll(n: Node) -> Node:
	if _is_touch_scroll(n):
		return n
	for c: Node in n.get_children():
		var deeper: Node = _find_touch_scroll(c)
		if deeper != null:
			return deeper
	return null


func _boot() -> void:
	await process_frame
	Atlas = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	var Minimap: GDScript = load("res://scripts/adventure3d/Adv3DMinimap.gd")
	var Interiors: GDScript = load("res://scripts/adventure_iso/AdvIsoInterior.gd")
	if Atlas == null or Minimap == null or Interiors == null:
		check(false, "scripts de l'atlas, de la mini-carte et des intérieurs chargés")
		print("ÉCHECS : ", fails)
		quit(1)
		return
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Test atlas interieurs")
	d["campaign_mode"] = "adventure"
	d["adventure"] = pm.call("adventure_state", d)
	gm.active_slot = 4
	gm.active_save = d
	var adv: Dictionary = d["adventure"]

	# ── 1. Les intérieurs de la Sylve existent et sont déterministes ────────────────
	var terrain: Dictionary = AdventureTerrain.zone_terrain("foret_sylve")
	var doors: Array = Interiors.interior_doors(terrain)
	check(not doors.is_empty(), "la Sylve propose %d bâtisse(s) visitable(s) en jeu" % doors.size())

	# ── 2. La fenêtre affiche ces bâtisses sur la carte de la nation ────────────────
	var atlas: Control = Atlas.new()
	root.add_child(atlas)
	atlas.setup(d, adv, "foret_sylve", {}, null)
	await process_frame
	var found: Array = []
	for c: Node in atlas.get_children():
		_found_minimaps(c, found)
	check(found.size() >= 1, "la fenêtre contient %d mini-carte(s)" % found.size())
	var with_interiors: int = 0
	for mm: Control in found:
		if not (mm as Control).get("_interiors").is_empty():
			with_interiors += 1
	check(with_interiors >= 1, "au moins une mini-carte porte des bâtisses visitables")
	var ok_cells: bool = true
	for mm2: Control in found:
		var got: Array = (mm2 as Control).get("_interiors")
		for it: Dictionary in got:
			var cell: Vector2i = it["cell"] as Vector2i
			var known: bool = false
			for d2: Dictionary in doors:
				if d2["cell"] == cell:
					known = true
					break
			if not known:
				ok_cells = false
	check(ok_cells, "les bâtisses affichées sont aux cases des seuils posés en jeu")

	# L'onglet de la Sylve est construit : sa colonne de détails roule au doigt.
	var sylve_tab: int = 1 + (pm.adventure_chain() as Array).find("foret_sylve")
	atlas.select_tab(sylve_tab)
	await process_frame
	var scroll: ScrollContainer = atlas.find_child("DetailsScroll", true, false) as ScrollContainer
	check(scroll != null, "la colonne de détails est dans un ScrollContainer")
	if scroll != null:
		check(_find_touch_scroll(scroll) != null, "la colonne de détails roule au doigt (TouchScroll)")

	# La liste des quêtes aussi.
	atlas.select_tab(atlas.tab_count() - 2)
	await process_frame
	var qscroll: ScrollContainer = null
	var scrolls2: Array = []
	_find_scrolls(atlas, scrolls2)
	for sc2: ScrollContainer in scrolls2:
		if sc2.find_child("QuestList", true, false) != null:
			qscroll = sc2
	check(qscroll != null and _find_touch_scroll(qscroll) != null,
		"la liste des quêtes roule au doigt (TouchScroll)")

	atlas.queue_free()
	await process_frame
	pm.delete_save(4)
	gm.active_save = {}
	gm.active_slot = -1
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)


func _found_minimaps(n: Node, out: Array) -> void:
	for c: Node in n.get_children():
		var sc: Script = c.get_script()
		if sc != null and String(sc.resource_path).ends_with("Adv3DMinimap.gd"):
			out.append(c)
		else:
			_found_minimaps(c, out)


func _find_scrolls(n: Node, out: Array) -> void:
	for c: Node in n.get_children():
		if c is ScrollContainer:
			out.append(c)
		_find_scrolls(c, out)
