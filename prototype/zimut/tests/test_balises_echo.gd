extends SceneTree
## Balises du Chasseur : un sort de zone qui touche une balise est répliqué autour des autres balises.
## L'aperçu connaît les zones répliquées (beacon_zones) et la vue reçoit l'écho AVANT les dégâts
## qu'il cause, avec le nom du sort (pour rejouer les flèches qui tombent).
##   godot --headless --path . -s tests/test_balises_echo.gd
var fails: int = 0
var events: Array = []
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _put(gm: Node, e: Dictionary, c: Vector2i) -> void:
	if gm.grid[e["y"]][e["x"]] == e:
		gm.grid[e["y"]][e["x"]] = null
	e["x"] = c.x
	e["y"] = c.y
	gm.grid[c.y][c.x] = e


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Tank"}, {"classe": "Mage"}])
	gm.init_grid()
	gm.init_entities()
	for e: Dictionary in gm.players + gm.enemies + gm.summons:
		if gm.grid[e["y"]][e["x"]] == e:
			gm.grid[e["y"]][e["x"]] = null
	gm.obstacles.clear()
	var ch: Dictionary = gm.players[0]
	_put(gm, ch, Vector2i(1, 1))
	var volee: Dictionary = {}
	for s: Dictionary in gm._build_spells("Chasseur", 100):
		if String(s["name"]) == "Volée de flèches":
			volee = s
	ck(not volee.is_empty(), "sort Volée de flèches trouvé")
	gm._resolve_summon(ch, {}, {"summon": "Balise", "summon_turns": -1}, Vector2i(1, 5))
	gm._resolve_summon(ch, {}, {"summon": "Balise", "summon_turns": -1}, Vector2i(8, 8))
	ck(gm.beacons_of(ch).size() == 2, "deux balises posées")
	var foe: Dictionary = gm.enemies[0]
	_put(gm, foe, Vector2i(8, 7))       # à côté de la 2e balise, loin de la zone visée
	foe["current_pv"] = 9999
	foe["max_pv"] = 9999
	for i: int in range(1, gm.enemies.size()):
		gm.enemies[i]["current_pv"] = 0
		gm.enemies[i]["dead"] = true
	# zone visée centrée sur la 1re balise
	var zones: Array = gm.beacon_zones(ch, volee, Vector2i(1, 5))
	ck(zones.size() == 1 and zones[0]["from"] == Vector2i(8, 8), "aperçu : une zone répliquée autour de la 2e balise")
	ck(zones.size() == 1 and (zones[0]["cells"] as Array).has(Vector2i(8, 7)), "la zone répliquée couvre l'ennemi")
	ck(gm.beacon_zones(ch, volee, Vector2i(5, 1)).is_empty(), "zone qui ne touche aucune balise : pas d'écho")
	gm.fx.connect(func(k: String, d: Dictionary) -> void: events.append([k, d]))
	events.clear()
	var pv0: int = int(foe["current_pv"])
	gm._resolve_attack(ch, volee, Combat.parse(volee), Vector2i(1, 5))
	var i_beacon: int = -1
	var i_dmg: int = -1
	for i2: int in range(events.size()):
		var ev: Array = events[i2]
		if ev[0] == "beacon" and i_beacon < 0:
			i_beacon = i2
			ck(String((ev[1] as Dictionary).get("spell", "")) == "Volée de flèches", "l'écho porte le nom du sort (effet rejoué)")
		if ev[0] == "damage" and (ev[1] as Dictionary)["target"] == foe and i_dmg < 0:
			i_dmg = i2
	ck(int(foe["current_pv"]) < pv0, "l'ennemi près de la 2e balise est touché par l'écho")
	ck(i_beacon >= 0 and i_dmg > i_beacon, "l'écho est annoncé avant ses dégâts (%d < %d)" % [i_beacon, i_dmg])
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
