extends SceneTree
## V49 : rendu des cases hors plateau (gouffres intérieurs, replats au bord).
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	root.get_node("GameSettings").tutorial_done = true
	var data: Dictionary = pm.new_game(4, "Pits")
	data.erase("progressive_team")
	HeroUnlock.pick_initial(data, ["Tank", "Mage", "Heal"])
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	gm.active_save = data
	gm.active_slot = 4
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.auto_mode = false
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	var grid: Node = main.get_node("GridManager")
	# anneau (trou intérieur) + coin retiré (relié au bord)
	var obs: Dictionary = {}
	for vc: Vector2i in gm.shape_void_cells("ring", gm.GRID_SIZE, 0):
		obs[vc] = "void"
	obs[Vector2i(gm.GRID_SIZE - 1, gm.GRID_SIZE - 1)] = "void"
	gm.obstacles = obs
	grid._sync_props()
	await process_frame
	var pits: Array = grid._void_layer.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	# V394 : le coin relié au bord n'est plus dessiné (plus de replat en demi-hauteur) : un gouffre par case vide intérieure
	check(pits.size() == obs.size() - 1, "un gouffre par case vide intérieure (%d/%d)" % [pits.size(), obs.size() - 1])
	var ledges: int = 0
	for p in pits:
		if p.ledge:
			ledges += 1
	check(ledges == 0, "plus aucun replat en demi-hauteur (%d)" % ledges)
	var corner = grid.cell_nodes[gm.GRID_SIZE - 1][gm.GRID_SIZE - 2]
	check(corner.edge_right, "la case voisine du coin retiré montre sa falaise")
	var c = grid.cell_nodes[2][3]   # (3,2) juste derrière le trou central (3,3) — plateau 10 × 10
	check(c.pit_left and c.visible, "la case derrière le gouffre affiche sa paroi")
	check(not grid.cell_nodes[3][3].visible, "la case vide n'est plus dessinée comme une tuile")
	for b in ["Forêt", "Montagne", "Désert", "Donjon", "Brasier"]:
		check(load("res://scripts/VoidPit.gd").abyss(b).size() == 3, "couleurs de gouffre : %s" % b)
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
