extends SceneTree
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
	var rows: Array = gm.get_enemies_data()
	for b: String in Nations.ORDER:
		if not Nations.is_new(b):
			continue
		var boss: String = pm.biome_boss(b)
		var found: bool = false
		for r: Dictionary in rows:
			if String(r.get("Type", "")) == "Boss " + boss:
				found = true
		check(found, "%s : ligne ennemis.txt « Boss %s »" % [b, boss])
		var sp: Array = Combat.nation_boss_spells(boss, 100)
		check(sp.size() == (2 if boss == "Liche des Brumes" else 1), "%s : sorts signature" % boss)
		for skill: Dictionary in sp:
			var pr: Dictionary = Combat.parse(skill)
			check(not pr.is_empty(), "%s : sort analysé" % boss)
			if boss == "Champion Déchu":
				check(pr.zone_shape == "line" and pr.zone_r == 4 and pr.push == 1 and pr.dmg > 0, "charge sur quatre cases")
			if boss == "Titan Magnétique":
				check(pr.zone_shape == "square_side" and pr.zone_r == 3 and pr.pull == 1 and pr.dmg > 0, "attraction sur trois par trois")
	for b2: String in Nations.ORDER:
		if not Nations.is_new(b2):
			continue
		gm.fight_biome = b2
		gm.active_save = {}
		var pos := Vector2i(5, 5)
		gm.enemies = []
		gm.grid = []
		for y: int in range(gm.GRID_SIZE):
			var row: Array = []
			row.resize(gm.GRID_SIZE)
			gm.grid.append(row)
		gm._spawn_boss(pos, 30)
		check(gm.enemies.size() == 1 and bool(gm.enemies[0].get("boss", false)), "%s : boss généré en combat" % b2)
		if gm.enemies.size() == 1:
			var e: Dictionary = gm.enemies[0]
			var names: Array = []
			for sp2: Dictionary in e["spells"]:
				names.append(String(sp2.get("name", sp2.get("nom", ""))))
			check(e["spells"].size() >= 3, "%s : kit de sorts (%s)" % [String(e.get("name", "?")), ", ".join(names)])
	quit(1 if fails > 0 else 0)
