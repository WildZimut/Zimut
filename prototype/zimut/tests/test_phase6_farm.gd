extends SceneTree
const Farm := preload("res://scripts/SylveFarm.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var pm := root.get_node("ProgressionManager")
	var save := {"gold": 19}
	var adv := {"zone":"foret_sylve"}
	check(Farm.trade(save, adv, false, pm) == "" and not Farm.restored(adv), "fonds insuffisants")
	save.gold = 100
	check(Farm.trade(save, adv, false, pm) != "" and save.gold == 80, "restauration")
	for i in range(2):
		adv = JSON.parse_string(JSON.stringify(adv))
		check(Farm.restored(adv) and Farm.trade(save, adv, false, pm) == "" and save.gold == 80, "pas de deuxième réparation")
	check(Farm.trade(save, adv, true, pm) != "" and save.gold == 45 and pm.consumable_qty(save, "tonique_vita") == 1, "marché")
	adv.zone = "brasier_cendres"
	check(Farm.trade(save, adv, true, pm) == "" and save.gold == 45, "hors Sylve")
	var world: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var terrain: GDScript = load("res://scripts/AdventureTerrain.gd")
	var map: Dictionary = terrain.zone_terrain("foret_sylve")
	var paths: Dictionary = map.paths.duplicate()
	var plot := Farm.plot(world.settlement_plan(map))
	check(not plot.is_empty() and terrain.walkable("foret_sylve", plot.door) and map.paths == paths, "seuil praticable et chemins conservés")
	for key in ["acc_charrette", "art_etal_local"]:
		var card: Node3D = world.make_card("sylve_wk/" + key, 2.0)
		check(card != null, key)
		if card != null:
			card.free()
	print("Ferme · erreurs ", failures)
	quit(int(failures > 0))
