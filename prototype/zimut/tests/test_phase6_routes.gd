extends SceneTree
const Routes := preload("res://scripts/SylveRoutes.gd")
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", why)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var pm := root.get_node("ProgressionManager")
	var rng := RandomNumberGenerator.new()
	rng.seed = 604
	var save := {"gold": 90000, "resources": {"Cuir": 1000}}
	var adv := {"zone": "foret_sylve", "moves": 0}
	var last := ""
	var counts := {}
	for i in range(1000):
		adv.moves += 31
		var cell := Vector2i(16 * (i % 2), 0)
		var night := i % 4 != 0
		var id := Routes.advance(adv, cell, night, rng)
		check(not id.is_empty() and id != last and (id != "pack" or night), "alternance")
		check(Routes.advance(adv, cell, night, rng) == "", "une seule proposition")
		last = id
		counts[id] = int(counts.get(id, 0)) + 1
		adv = JSON.parse_string(JSON.stringify(adv))
		check(Routes.current(adv, night) == id, "reprise")
		var before := save.duplicate(true)
		var accept := i % 3 != 0
		Routes.resolve(save, adv, id, accept, night, pm)
		check((save != before) == accept, "refus sans dépense ou gain")
		var after := save.duplicate(true)
		Routes.resolve(save, adv, id, true, night, pm)
		check(save == after and Routes.current(adv, night).is_empty(), "pas de second gain")
		adv.moves = int(adv.moves) + 35
		check(Routes.advance(adv, cell, night, rng) == "", "même secteur")
	check(counts.size() == 3, "trois profils")
	check(not Routes.affordable({}, "merchant") and not Routes.affordable({}, "wounded"), "ressources insuffisantes")
	check(Routes.advance({"zone":"brasier_cendres","moves":90}, Vector2i.ZERO, true, rng) == "", "autres nations")
	print(counts, " erreurs ", failures)
	quit(int(failures > 0))
