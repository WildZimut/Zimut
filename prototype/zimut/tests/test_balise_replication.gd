extends SceneTree
## Balises du Chasseur : réplication conditionnelle, une touche par zone.
## Le plateau et les positions sont une fixture indépendante du placement aléatoire.
var fails: int = 0

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1

func _init() -> void:
	_run.call_deferred()

func _sp(c: Dictionary, nm: String) -> Dictionary:
	for s: Dictionary in c["spells"]:
		if String(s["name"]) == nm:
			return s
	return {}

func _move(gm: Node, e: Dictionary, to: Vector2i) -> void:
	gm.grid[e["y"]][e["x"]] = null
	e["x"] = to.x
	e["y"] = to.y
	gm.grid[to.y][to.x] = e

func _run() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	# La graine 29 reproduisait l'ancien cas d'échec : aucune case voisine
	# libre et l'ennemi était déplacé en (-1, -1), hors du plateau.
	# La mécanique testée ne dépend ni de ce tirage, ni du terrain.
	var seed_text := OS.get_environment("ZIMUT_BEACON_TEST_SEED")
	gm.set_combat_seed(29 if seed_text.is_empty() else int(seed_text))
	gm.set_custom_team([{"classe": "Chasseur"}])
	gm.init_grid()
	gm.obstacles.clear()
	gm.terrain.clear()
	gm.init_entities()
	if gm.players.is_empty() or gm.enemies.size() < 2 or gm.grid_size < 10:
		ck(false, "fixture : un Chasseur, deux ennemis et un plateau 10x10 requis")
		quit(1)
		return

	var ch: Dictionary = gm.players[0]
	var en: Dictionary = gm.enemies[0]
	var e2: Dictionary = gm.enemies[1]
	# Vider d'abord TOUTES les anciennes positions, même si deux destinations
	# correspondent à des positions tirées au hasard.
	for unit: Dictionary in gm.players + gm.enemies:
		gm.grid[unit["y"]][unit["x"]] = null
	ch["x"] = 4
	ch["y"] = 4
	gm.grid[4][4] = ch
	for i: int in range(gm.enemies.size()):
		var enemy: Dictionary = gm.enemies[i]
		enemy["x"] = 0
		enemy["y"] = i
		gm.grid[i][0] = enemy
	_move(gm, en, Vector2i(6, 5))
	gm._refresh_board_markers()

	ch["spells"] = gm._build_spells("Chasseur", 100)
	ch["current_pa"] = 40
	var bal: Dictionary = _sp(ch, "Balise de chasse")
	var ex: Dictionary = _sp(ch, "Tir explosif")
	var p: Dictionary = Combat.parse(ex)
	var b1 := Vector2i(2, 4)
	var b2 := Vector2i(6, 4)
	ck(gm.cast_spell(ch, bal, b1), "première balise posée")
	ck(gm.cast_spell(ch, bal, b2), "seconde balise posée")
	var bs: Array = gm.beacons_of(ch)
	ck(bs.size() == 2, "2 balises vivantes")
	if bs.size() != 2:
		quit(1)
		return

	var cast_cell := Vector2i(4, 7)
	var epos: Vector2i = gm.pos_of(en)
	var origin_zone: Array[Vector2i] = Combat.zone_cells(b1, int(p["zone_r"]), String(p["zone_shape"]), gm.grid_size, gm.pos_of(ch))
	var replica_zone: Array[Vector2i] = Combat.zone_cells(b2, int(p["zone_r"]), String(p["zone_shape"]), gm.grid_size, gm.pos_of(ch))
	ck(gm.entity_at(epos) == en and replica_zone.has(epos) and not origin_zone.has(epos),
		"ennemi sur le plateau, exclusivement dans la zone répliquée")
	ck(gm.beacon_zones(ch, ex, cast_cell, p).is_empty(), "case de lancer sans balise dans la zone")
	var pv0: int = int(en["current_pv"])
	ck(gm.cast_spell(ch, ex, cast_cell), "Tir explosif lancé hors des balises")
	ck(int(en["current_pv"]) == pv0, "zone sans balise : pas de réplique (%d → %d)" % [pv0, int(en["current_pv"])])
	ch["casts"] = {}
	ch["current_pa"] = 40
	ck(gm.cast_spell(ch, ex, b1), "Tir explosif lancé sur une balise")
	ck(int(en["current_pv"]) < pv0, "zone avec balise : ennemi près de l'autre balise touché (%d → %d)" % [pv0, int(en["current_pv"])])

	# Deux zones recouvrent le même ennemi : chaque réplique doit appliquer
	# exactement un coup. Vérifier également les dégâts, sans dépendre d'un jet.
	_move(gm, bs[0], Vector2i(7, 8))
	_move(gm, bs[1], Vector2i(8, 7))
	var spot := Vector2i(7, 7)
	_move(gm, e2, spot)
	gm._refresh_board_markers()
	var two: int = 0
	var one: int = 0
	var two_hits: int = 0
	var one_hits: int = 0
	for _t: int in range(12):
		e2["current_pv"] = int(e2["max_pv"])
		var pv_a: int = int(e2["current_pv"])
		var rep: Dictionary = gm._beacon_replicas(ch, ex, p, spot, 40.0)
		two_hits += int(rep.get("hits", 0))
		two += pv_a - int(e2["current_pv"])
	bs[1]["current_pv"] = 0
	for _t: int in range(12):
		e2["current_pv"] = int(e2["max_pv"])
		var pv_b: int = int(e2["current_pv"])
		var rep: Dictionary = gm._beacon_replicas(ch, ex, p, spot, 40.0)
		one_hits += int(rep.get("hits", 0))
		one += pv_b - int(e2["current_pv"])
	ck(two_hits == 24 and one_hits == 12, "exactement une touche par zone (%d contre %d)" % [two_hits, one_hits])
	ck(one > 0 and two >= one * 1.6, "2 balises : environ deux fois les dégâts (%d vs %d)" % [two, one])
	for b: Dictionary in gm.beacons_of(ch):
		b["current_pv"] = 0
	ck(gm._beacon_replicas(ch, ex, p, gm.pos_of(ch), 10.0).is_empty(), "sans balise : pas de réplique")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
