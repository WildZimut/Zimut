extends SceneTree
## Le hasard de résolution ne dépend plus des tirages des animations ou des autres modes.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)

func _init() -> void:
	var a := {"x": 1, "y": 2, "force": 60, "intelligence": 50, "agility": 80, "fx": {}, "statuses": []}
	var b := {"x": 2, "y": 2, "defense": 20, "facing": Vector2i.LEFT, "fx": {}, "statuses": []}
	var ra := RandomNumberGenerator.new()
	var rb := RandomNumberGenerator.new()
	ra.seed = 123456
	rb.seed = 123456
	var results: Dictionary = {}
	var critical := 0
	for i in range(80):
		var first: Dictionary = Combat.calc_damage(a, b, 75.0, "phys", 0.0, false, false, 0.0, ra)
		for j in range(3):
			randf()
		var second: Dictionary = Combat.calc_damage(a, b, 75.0, "phys", 0.0, false, false, 0.0, rb)
		check(first == second, "résultat reproductible %d" % i)
		results[first["dmg"]] = true
		if first["crit"]:
			critical += 1
	check(ra.state == rb.state, "états RNG identiques")
	check(results.size() > 1, "variance conservée")
	check(critical > 0 and critical < 80, "critiques non systématiques")
	var before := ra.state
	var preview := Combat.calc_damage(a, b, 75.0, "mag", 0.0, false, true, 0.0, ra)
	check(ra.state == before, "simulation sans tirage")
	check(preview == Combat.calc_damage(a, b, 75.0, "mag", 0.0, false, true), "compatibilité aperçu")
	var forced := Combat.calc_damage(a, b, 75.0, "phys", 0.0, true, false, 0.0, ra)
	check(forced["crit"], "critique forcé conservé")
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
