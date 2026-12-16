extends SceneTree
## test_perf_portee.gd — Grandes portées (Tir précis du Chasseur) sans ralentissement (déc. 2026).
## Avant : validate_cast recalculait toute la portée pour chaque case testée, et spell_range_cells
## copiait les obstacles pour chaque case → affichage des cibles 100 à 700 ms et IA du Chasseur
## ~0,5 s par décision sur le plateau 16×16 de l'Aventure (bien pire sur téléphone).
##  • in_spell_range (une case) donne exactement le même résultat que spell_range_cells ;
##  • l'affichage des cibles de Tir précis (portée 9) reste rapide ;
##  • une décision de l'IA du Chasseur reste rapide.
## Lancement : godot --headless --path . -s tests/test_perf_portee.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	seed(42)
	gm.grid_size = 16
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Tank"}, {"classe": "Mage"}])
	gm.init_grid()
	gm.init_entities()
	var h: Dictionary = gm.players[0]
	gm.grid[h["y"]][h["x"]] = null
	gm.obstacles.erase(Vector2i(8, 8))
	h["x"] = 8
	h["y"] = 8
	gm.grid[8][8] = h
	for k: int in 12:   # quelques obstacles pour la ligne de vue
		var oc := Vector2i(3 + (k * 5) % 11, 2 + (k * 7) % 12)
		if gm.entity_at(oc).is_empty() and oc != Vector2i(8, 8):
			gm.obstacles[oc] = "rock"
	var tir: Dictionary = {}
	for s: Dictionary in h["spells"]:
		if String(s["name"]) == "Tir précis":
			tir = s
	check(not tir.is_empty(), "le Chasseur a Tir précis")
	if tir.is_empty():
		quit(1)
		return
	tir["range"] = 9
	# Même résultat, case par case, sur tout le plateau et pour tous les sorts du Chasseur
	var mism: int = 0
	for s2: Dictionary in h["spells"]:
		var cells: Array[Vector2i] = gm.spell_range_cells(h, s2)
		for y: int in 16:
			for x: int in 16:
				var c := Vector2i(x, y)
				if gm.in_spell_range(h, s2, c) != cells.has(c):
					mism += 1
	check(mism == 0, "in_spell_range = spell_range_cells sur tout le plateau (%d écart(s))" % mism)
	# Affichage des cibles (ce que fait IsoGridView.refresh_highlights)
	var t0: int = Time.get_ticks_usec()
	for rep: int in 5:
		for c2: Vector2i in gm.spell_range_cells(h, tir):
			gm.validate_cast(h, tir, c2, true)
	var ms: float = (Time.get_ticks_usec() - t0) / 5000.0
	check(ms < 40.0, "cibles de Tir précis (portée 9, 16×16) : %.1f ms par affichage (avant : 100 à 700 ms)" % ms)
	var t1: int = Time.get_ticks_usec()
	for c3: Vector2i in gm.spell_range_cells(h, tir):
		gm.validate_cast(h, tir, c3)
	var ms2: float = (Time.get_ticks_usec() - t1) / 1000.0
	check(ms2 < 80.0, "validate_cast seul (vérifie la portée lui-même) : %.1f ms pour toutes les cases" % ms2)
	# Décision de l'IA
	tir["range"] = 7
	var tm: Node = load("res://scripts/TurnManager.gd").new()
	tm.set("game_manager", gm)
	var worst: float = 0.0
	for k2: int in 5:
		h["current_pa"] = int(h["max_pa"])
		h["current_pm"] = int(h["max_pm"])
		var t2: int = Time.get_ticks_usec()
		tm.call("plan", h)
		worst = maxf(worst, (Time.get_ticks_usec() - t2) / 1000.0)
	check(worst < 250.0, "décision de l'IA du Chasseur : %.1f ms au pire (avant : ~500 ms)" % worst)
	tm.free()
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
