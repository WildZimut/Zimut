extends SceneTree
## Même état de plateau : moteur et aperçus identiques, quel que soit le mode
## de présentation. Les règles propres au déplacement ISO ne sont pas supprimées.
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func unit(classe: String, uid: int, team: String, x: int, y: int) -> Dictionary:
	return {"classe": classe, "uid": uid, "name": classe, "entity_type": "Player" if team == "player" else "Enemy",
		"team": team, "x": x, "y": y, "facing": Vector2i(-1, 0), "statuses": [], "max_pv": 1000, "current_pv": 1000,
		"level": 30, "force": 50, "intelligence": 50, "agility": 0, "wisdom": 20, "defense": 10,
		"_start_pos": Vector2i(x, y), "elan": 0, "casts": {}, "chain": 0, "fx": {}}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gm: Node = root.get_node("GameManager")
	# Fixture sans scène, slot ou combat réel. Le manager est celui des deux modes.
	gm._stop_turn_timer()
	gm.grid_size = 8
	gm.obstacles = {}
	gm.terrain = {}
	gm.grid = []
	for y in range(8):
		var row := []
		row.resize(8)
		gm.grid.append(row)
	var hunter := unit("Chasseur", 101, "player", 0, 0)
	hunter[MasteryCombat.SNAP] = {"approach": "tir_pose", "technique": "reseau_balises"}
	var tank := unit("Tank", 102, "player", 0, 1)
	tank[MasteryCombat.SNAP] = {"approach": "garde_proximite"}
	var enemy := unit("Gobelin", 103, "enemy", 4, 0)
	var beacon := unit("Balise", 104, "player", 4, 1)
	beacon["owner"] = 101
	beacon["beacon"] = true
	gm.players = [hunter, tank]
	gm.enemies = [enemy]
	gm.summons = [beacon]
	for e: Dictionary in gm.all_entities():
		gm.grid[int(e["y"])][int(e["x"])] = e
	var spell := {}
	for candidate: Dictionary in gm._build_spells("Chasseur", 10):
		var parsed: Dictionary = Combat.parse(candidate)
		if parsed["kind"] == "attack" and float(parsed["dmg"]) > 0.0:
			spell = candidate
			break
	check(not spell.is_empty(), "sort réel de Chasseur")
	if spell.is_empty():
		quit(1)
		return
	gm.dynamic_rules = false
	gm._refresh_board_markers()
	check(hunter.get("_mastery_cover", 0.0) == 8.0, "protection après placement")
	check((enemy.get("_mastery_beacon_owners", []) as Array).has(101), "balise du chasseur")
	var tactique: int = gm.estimate_damage(hunter, spell, enemy)
	var range_t: Vector2i = gm.estimate_damage_range(hunter, spell, enemy)
	var rng := RandomNumberGenerator.new()
	rng.seed = 225
	var hit_t := Combat.calc_damage(hunter, enemy, 100.0, "phys", 0.0, true, false, 0.0, rng)
	gm.dynamic_rules = true
	gm._refresh_board_markers()
	var iso: int = gm.estimate_damage(hunter, spell, enemy)
	rng.seed = 225
	var hit_i := Combat.calc_damage(hunter, enemy, 100.0, "phys", 0.0, true, false, 0.0, rng)
	check(tactique == iso and range_t == gm.estimate_damage_range(hunter, spell, enemy), "aperçus identiques")
	check(hit_t == hit_i, "résolution identique à aléa identique")
	check(hit_i.has("mastery_mult") and float(hit_i["mastery_mult"]) > 1.0, "feedback maîtrise disponible")
	# Repositionnement à la fin de la préparation ISO ou disparition de balise.
	gm.grid[1][4] = null
	beacon["x"] = 7
	beacon["y"] = 7
	gm.grid[7][7] = beacon
	gm._refresh_board_markers()
	check(not (enemy.get("_mastery_beacon_owners", []) as Array).has(101), "aucune balise fantôme")
	check(MasteryCombat.damage_multiplier(hunter, enemy, "phys") < float(hit_i.get("mastery_mult", 1.0)), "condition réévaluée")
	hunter.erase(MasteryCombat.SNAP)
	tank.erase(MasteryCombat.SNAP)
	gm._refresh_board_markers()
	check(not enemy.has("_mastery_beacon_owners"), "aucun index en compatibilité")
	check(hunter.get("_mastery_cover", 0.0) == 0.0, "protection moderne retirée")
	gm.dynamic_rules = false
	print("Phase 5.5 parité : %d échecs" % failures)
	quit(1 if failures else 0)
