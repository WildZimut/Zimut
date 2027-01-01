extends SceneTree
## Terrain réel, ressources en mémoire, aucun accès aux slots.
const Routes = preload("res://scripts/SylveRoutes.gd")
const Secrets = preload("res://scripts/SylveSecrets.gd")
const Chimes = preload("res://scripts/SylveCarillons.gd")
const Hameaux = preload("res://scripts/adventure3d/SylveHameaux.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)


func run() -> void:
	var t := AdventureTerrain.zone_terrain("foret_sylve")
	var old_paths: Dictionary = t.paths.duplicate()
	var plan := Hameaux.layout(t)
	check(plan.districts.size() == 5 and plan.houses.size() == 42, "cinq hameaux de la Sylve")
	for c: Vector2i in plan.fields.keys() + Chimes.PATH:
		check(plan.reserved.has(c), "les ruines évitent les cultures et la piste")
	check(t.paths == old_paths, "les chemins de navigation sont intacts")
	for c: Vector2i in plan.houses:
		check(t.obstacles.has(c) and not t.pois.has(c), "bâti sur obstacle existant")
		check(AdventureTerrain.walkable("foret_sylve", plan.houses[c]), "seuil praticable")
	var scene := Hameaux.new()
	root.add_child(scene)
	scene.populate(plan)
	check(scene._workers.size() == 5, "un maraîcher par village")
	check(not scene._sheep.is_empty(), "moutons dans les prés")
	for sheep: SylveRig in scene._sheep:
		scene.advance(0.20, sheep.position, false)
		check(sheep.visible and sheep.bones.find_bone("Cloche") >= 0, "mouton 3D à proximité")
		scene.advance(0.20, Vector3(-200, 0, -200), true)
		check(not sheep.visible, "mouton masqué à distance")
	for w: Dictionary in scene._workers:
		scene.advance(0.20, w.start, false)
		check(w.actor.visible, "animation locale")
		scene.advance(0.20, Vector3(-200, 0, -200), true)
		check(not w.actor.visible, "économie à distance")
	scene.free()
	var prev: Vector2i = t.start
	for cell: Vector2i in [Vector2i(3, 5)] + Chimes.PATH:
		check(cell.distance_squared_to(prev) == 1, "chemin continu depuis le départ")
		check(AdventureTerrain.walkable("foret_sylve", cell) and not t.pois.has(cell) and not t.bridge_clear.has(cell), "chemin praticable")
		prev = cell
	var pm := root.get_node("ProgressionManager")
	var sfx := root.get_node("Sfx")
	var enabled: bool = sfx.enabled
	sfx.enabled = false
	var adv := {"zone": "foret_sylve"}
	var save := {"gold": 0}
	var bells := Chimes.new()
	root.add_child(bells)
	bells.setup()
	var at := Adv3DWorld.cell_center(Chimes.PATH[0])
	var start := Vector2(at.x, at.z)
	var end := Adv3DWorld.cell_center(Chimes.PATH[-1])
	var finish := Vector2(end.x, end.z)
	bells.advance(0.2, at, true, adv)
	check(not Chimes.offer(adv, start).is_empty() and Chimes.offer(adv, finish).is_empty(), "cache cachée")
	check(bells.strike(adv, 1) == -1, "trois traces requises")
	for spot: Array in Secrets.SPOTS.values():
		Secrets.visit(save, adv, spot[0], false)
	check(bells.strike(adv, 1) == 1 and bells.strike(adv, 0) == 0, "une fausse note remet à zéro")
	for i in range(3):
		check(bells.strike(adv, Chimes.TUNE[i]) == i + 1, "mélodie")
	check(bells._tones.is_empty(), "sons désactivés")
	bells.advance(3.0, at, false, adv)
	check(bells._trail.visible, "apparition des plumes")
	bells.free()
	adv = JSON.parse_string(JSON.stringify(adv))
	check(not Chimes.claim(pm, save, adv, start), "pas de récompense à distance")
	check(Chimes.claim(pm, save, adv, finish), "reprise après changement de vue")
	check(not Chimes.claim(pm, save, adv, finish) and save.resources.Bois == 4, "gain unique")
	Secrets.visit(save, adv, Secrets.CHEST, true)
	check(save.gold == 35, "le coffre des pierres reste indépendant")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1873
	var offer := ""
	for i in range(32):
		adv = {"zone": "foret_sylve", "moves": 12}
		offer = Routes.advance(adv, t.villages[0], false, rng, t.villages)
		if offer == "harvest":
			break
	check(offer == "harvest", "entraide près des champs")
	var poor := {"resources": {"Bois": 1}}
	Routes.resolve(poor, adv, "harvest", true, false, pm)
	check(poor.resources.Bois == 1, "pas de débit si le bois manque")
	Routes.resolve(save, adv, "harvest", true, false, pm)
	Routes.resolve(save, adv, "harvest", true, false, pm)
	check(save.resources.Bois == 2, "échange appliqué une fois")
	sfx.enabled = enabled
	print("Sylve – hameaux et carillon, échecs = ", failures)
	quit(1 if failures else 0)
