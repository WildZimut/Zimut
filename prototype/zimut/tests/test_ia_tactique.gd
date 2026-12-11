extends SceneTree
## V152 : IA tactique — se placer puis frapper, concentrer les attaques, se replier après avoir frappé,
## ancienne IA conservée pour les ennemis en Facile.
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _free_cell_at(gm: Node, from: Vector2i, d: int) -> Vector2i:
	for y: int in range(gm.GRID_SIZE):
		for x: int in range(gm.GRID_SIZE):
			var c := Vector2i(x, y)
			if gm.is_free(c) and Combat.manhattan(from, c) == d:
				return c
	return Vector2i(-1, -1)


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	var tm: Node = (load("res://scripts/TurnManager.gd") as GDScript).new()
	tm.game_manager = gm
	tm.legacy_teams = []

	# Pose les entités : un ennemi acteur, les héros loin sauf une cible
	var foe: Dictionary = gm.enemies[0]
	for x: Dictionary in gm.enemies.slice(1):
		gm.remove_entity_from_grid(x)
	var heroes: Array = gm.players.filter(func(p: Dictionary) -> bool: return String(p.get("team", "")) == "player")
	var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(9, 0), Vector2i(0, 9)]
	for i: int in range(heroes.size()):
		gm._teleport_entity(heroes[i], corners[i])
	gm._teleport_entity(foe, Vector2i(9, 9))
	foe["current_pa"] = int(foe["max_pa"])
	foe["current_pm"] = int(foe["max_pm"])
	foe["casts"] = {}

	check(tm._smart(foe), "Difficile : l'ennemi utilise l'IA tactique")
	gm.active_save = {"difficulty": 0}
	check(not tm._smart(foe), "Facile : l'ennemi garde l'ancienne IA")
	check(tm._smart(heroes[0]), "héros (mode Auto) : IA tactique")
	gm.active_save = {"difficulty": 2}

	# 1. Se placer puis frapper : cible juste hors de portée, mais atteignable en marchant
	var rng: int = tm._attack_range(foe)
	var target: Dictionary = heroes[1]
	var spot: Vector2i = _free_cell_at(gm, gm.pos_of(foe), rng + mini(2, int(foe["max_pm"])))
	gm._teleport_entity(target, spot)
	var act: Dictionary = tm.plan(foe)
	check(tm._best_cast_here(foe).is_empty(), "aucune attaque depuis la case de départ (portée %d)" % rng)
	check(not act.is_empty() and String(act["type"]) == "move", "l'ennemi se déplace d'abord")
	if not act.is_empty() and String(act["type"]) == "move":
		gm.try_move(foe, act["cell"])
		var act2: Dictionary = tm.plan(foe, false)
		check(not act2.is_empty() and String(act2["type"]) == "cast", "… puis frappe dans le même tour")

	# 2. Concentration : un héros blessé et un héros en forme à portée → le blessé
	var a: Dictionary = heroes[0]
	var b: Dictionary = heroes[2]
	var fpos: Vector2i = gm.pos_of(foe)
	var near: Array[Vector2i] = []
	for d: Vector2i in Combat.DIRS:
		var c: Vector2i = fpos + d
		if gm.is_free(c):
			near.append(c)
	if near.size() >= 2:
		gm._teleport_entity(target, Vector2i(0, 5))
		gm._teleport_entity(a, near[0])
		gm._teleport_entity(b, near[1])
		a["current_pv"] = int(a["max_pv"])
		b["current_pv"] = maxi(1, int(float(b["max_pv"]) * 0.3))
		foe["current_pa"] = int(foe["max_pa"])
		foe["casts"] = {}
		var hit: Dictionary = tm._best_cast_here(foe)
		var victim: Dictionary = {} if hit.is_empty() else gm.entity_at(hit["act"]["cell"])
		check(not victim.is_empty() and int(victim["uid"]) == int(b["uid"]), "il vise le héros blessé (%s)" % String(victim.get("classe", "?")))
		tm._focus["enemy"] = int(a["uid"])
		b["current_pv"] = int(b["max_pv"])
		var hit2: Dictionary = tm._best_cast_here(foe)
		var victim2: Dictionary = {} if hit2.is_empty() else gm.entity_at(hit2["act"]["cell"])
		check(not victim2.is_empty() and int(victim2["uid"]) == int(a["uid"]), "à PV égaux, il suit la cible de son équipe")

	# 3. Frapper puis reculer : un ennemi prudent au contact, sans PA, se met à l'abri
	foe["uid"] = 3001   # 3001 % 3 == 1 → prudent
	check(tm._trait(foe) == "cautious" and tm._fragile(foe), "ennemi prudent = fragile")
	foe["current_pa"] = 0
	foe["current_pm"] = int(foe["max_pm"])
	var info: Array = tm._foe_info(foe)
	var before: float = tm._threat_at(gm.pos_of(foe), info)
	var back: Dictionary = tm.plan(foe, true)
	check(not back.is_empty() and String(back["type"]) == "move", "après avoir frappé, il se replie")
	if not back.is_empty():
		# V502 : l'allonge du Chasseur et du Mage sature la zone de contact. Une case de repli peut donc
		# être aussi exposée que la case de départ, mais jamais davantage.
		var after: float = tm._threat_at(back["cell"], info)
		check(after <= before, "la case de repli n'est pas plus exposée (%.1f → %.1f)" % [before, after])

	# 3 bis. V503 : un tireur dont le sort a une zone morte recule avant de tirer
	# Portée 4 pour que les deux héros restés dans les coins (à 8 cases) ne soient pas des cibles :
	# seul l'allié collé au tireur compte.
	var tireur: Dictionary = {"name": "Tireur d'essai", "classe": "Chasseur", "cost_pa": 2, "cost_pm": 0,
		"range": 4, "effect": "30 dégâts [min 3]", "level_required": 1, "spell_type": "Attaque", "Degats_physiques": 30}
	var sorts_gardes: Array = foe["spells"]
	gm._teleport_entity(heroes[1], Vector2i(0, 0))
	gm._teleport_entity(heroes[2], Vector2i(9, 0))
	gm._teleport_entity(foe, Vector2i(4, 4))
	gm._teleport_entity(heroes[0], Vector2i(5, 4))
	foe["spells"] = [tireur]
	foe["current_pa"] = maxi(int(foe["max_pa"]), 6)
	foe["current_pm"] = int(foe["max_pm"])
	foe["casts"] = {}
	check(tm._best_cast_here(foe).is_empty(), "portée minimale : le tireur ne peut pas tirer au contact")
	var kite: Dictionary = tm.plan(foe)
	check(not kite.is_empty() and String(kite["type"]) == "move", "il recule pour retrouver sa distance de tir")
	if not kite.is_empty() and String(kite["type"]) == "move":
		var span: int = Combat.manhattan(kite["cell"], Vector2i(5, 4))
		check(span >= 3, "la case choisie respecte la portée minimale (distance %d)" % span)
		gm._teleport_entity(foe, kite["cell"])
		check(not tm._best_cast_here(foe).is_empty(), "… et il peut tirer depuis cette case")
	foe["spells"] = sorts_gardes

	# 4. Coût : la planification reste légère (téléphone)
	foe["current_pa"] = int(foe["max_pa"])
	foe["current_pm"] = int(foe["max_pm"])
	foe["casts"] = {}
	gm._teleport_entity(foe, Vector2i(5, 5))
	var t0: int = Time.get_ticks_usec()
	for _i: int in range(20):
		tm.plan(foe)
	var ms: float = float(Time.get_ticks_usec() - t0) / 20000.0
	check(ms < 40.0, "planification rapide (%.1f ms / action)" % ms)

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
