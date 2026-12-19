extends SceneTree
const Life = preload("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)
func _init() -> void:
	var forge := Vector2i(3, 3)
	var house := Vector2i(7, 7)
	var field := Vector2i(8, 3)
	var home := Vector2i(5, 5)
	var t := {"size": Vector2i(14, 14), "voids": {}, "water": {}, "obstacles": {forge: true, house: true}, "paths": {}, "pois": [], "gates": []}
	var plan := {"claims": {forge: "building:art_forge", house: "building:hab_ronde"}, "fields": {field: true}, "roads": {Vector2i(4, 3): true}, "plaza": {}}
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var work: Variant = Life.work_spot_for_role(t, plan, home, "forgeron", rng)
	check(work != null, "poste de forge réel")
	if work != null:
		var w: Vector2i = work
		check(absi(w.x - forge.x) + absi(w.y - forge.y) == 1, "forge et non maison")
		check(not plan.roads.has(w) and Life.cell_free(t, w), "pas de rue ni obstacle")
	check(Life.work_spot_for_role(t, plan, home, "herboriste", rng) == null, "pas de faux atelier")
	var crop: Variant = Life.work_spot_for_role(t, plan, home, "cultivateur", rng)
	check(crop != null, "poste agricole")
	if crop != null:
		var c: Vector2i = crop
		check(absi(c.x - field.x) + absi(c.y - field.y) <= 1, "champ réel")
	check(Life.work_spot_for_role(t, plan, home, "pecheur", rng) == null, "pas de pêche sans eau")
	check(Life.work_spot_for_role(t, {}, home, "forgeron", rng) != null, "ancien comportement ailleurs")
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
