extends SceneTree
## P2/P7 — les villages de la Sylve forment des quartiers et des parcelles reliés
## aux sentiers, sans changer les collisions de gameplay ni les lieux.
const Layout = preload("res://scripts/adventure_iso/AdvIsoSettlement.gd")
var failures := 0

func _init() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("OK : " if ok else "ÉCHEC : ") + label)
	if not ok:
		failures += 1

func _free(t: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < t["size"].x and c.y < t["size"].y \
		and not t["obstacles"].has(c) and not t["water"].has(c) and not t["voids"].has(c) \
		and not t["bridge_clear"].has(c) and not t.get("dock_cells", {}).has(c) \
		and c != t["start"] and c not in t["pois"] and c not in t["gates"]

func _connected(network: Dictionary, original: Dictionary) -> Dictionary:
	var seen := original.duplicate()
	var queue: Array = original.keys()
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in Layout.DIRS:
			var n := c + d
			if network.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen

func _verify(t: Dictionary, label: String, require_plots: bool) -> void:
	var before := t.duplicate(true)
	var plan: Dictionary = Layout.plan(t)
	check(t == before, label + " — aucune mutation du terrain")
	check(plan == Layout.plan(t), label + " — plan déterministe")
	var network: Dictionary = t["paths"].duplicate()
	network.merge(plan.roads)
	var reach := _connected(network, t["paths"])
	var roads_ok := true
	for c: Vector2i in plan.roads:
		roads_ok = roads_ok and _free(t, c) and reach.has(c)
	check(roads_ok, label + " — raccords libres et connectés")
	var seen: Dictionary = {}
	var parcels_ok := true
	var owners: Dictionary = {}
	for plot: Dictionary in plan.plots:
		var cells: Array = plot.cells
		parcels_ok = parcels_ok and cells.size() >= 4 and network.has(plot.door) and reach.has(plot.door)
		var adjacent := false
		for c: Vector2i in cells:
			parcels_ok = parcels_ok and _free(t, c) and not seen.has(c) and not network.has(c) and not plan.plaza.has(c)
			parcels_ok = parcels_ok and plan[plot.kind].has(c) and not plan.claims.has(c)
			seen[c] = true
			adjacent = adjacent or absi(c.x - plot.door.x) + absi(c.y - plot.door.y) == 1
		var grid: Dictionary = {}
		for c: Vector2i in cells:
			grid[c] = true
		parcels_ok = parcels_ok and adjacent and _connected(grid, {cells[0]: true}).size() == cells.size()
		var key := str(plot.center) + "|" + String(plot.kind)
		owners[key] = int(owners.get(key, 0)) + 1
	check(parcels_ok, label + " — parcelles continues, disjointes, praticables, sans rue traversante")
	var doors_ok := true
	var house_cells: Array[Vector2i] = []
	for c: Vector2i in plan.claims:
		var claim: String = plan.claims[c]
		doors_ok = doors_ok and t["obstacles"].has(c) and not network.has(c) and not seen.has(c)
		if claim.begins_with("building:"):
			house_cells.append(c)
			var door: Vector2i = plan.doors[c]
			doors_ok = doors_ok and _free(t, door) and reach.has(door) and absi(c.x-door.x)+absi(c.y-door.y) == 1
		elif claim.begins_with("grand:"):
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1,1)]:
				doors_ok = doors_ok and plan.claims.get(c+d) == "skip"
			doors_ok = doors_ok and reach.has(plan.doors[c])
	for i: int in range(house_cells.size()):
		for j: int in range(i+1, house_cells.size()):
			var delta: Vector2i = house_cells[i] - house_cells[j]
			doors_ok = doors_ok and maxi(absi(delta.x), absi(delta.y)) >= 2
	check(doors_ok, label + " — bâtisses sur obstacles existants, espacées et accès reliés")
	var plazas_ok := true
	for c: Vector2i in plan.plaza:
		plazas_ok = plazas_ok and _free(t,c) and reach.has(c) and not plan.claims.has(c) and not seen.has(c)
	check(plazas_ok, label + " — places non encombrées")
	if require_plots:
		for district: Dictionary in plan.districts:
			check(district.houses >= 4 and owners.has(str(district.center)+"|fields") and owners.has(str(district.center)+"|meadow"),
				"%s — quartier %s : logements, champs et pré" % [label, str(district.center)])
	print("%s : %d villages/hameaux, %d maisons/ateliers, %d cases cultivées, %d cases de pré, %d nouveaux raccords" %
		[label, plan.districts.size(), house_cells.size(), plan.fields.size(), plan.meadow.size(), plan.roads.size()])

func _run() -> void:
	await process_frame
	# Le monde charge indirectement le lecteur de combat, qui dépend de Sfx.
	var world: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var terrain: GDScript = load("res://scripts/AdventureTerrain.gd")
	var t: Dictionary = terrain.zone_terrain("foret_sylve").duplicate(true)
	check(t.get("villages", []).size() >= 1, "terrain généré de la Sylve disponible")
	_verify(t, "Sylve", true)
	var plan: Dictionary = world.settlement_plan(t)
	var obstacles: Dictionary = t["obstacles"].duplicate()
	var previous_paths: Dictionary = t["paths"].duplicate()
	world._village_stubs(t)
	check(t["obstacles"] == obstacles, "intégration : collisions d'origine conservées")
	check(t["paths"].size() == previous_paths.size() + plan.roads.size(), "intégration : seules les rues planifiées sont ajoutées")
	var paths_after: Dictionary = t["paths"].duplicate()
	world._village_stubs(t)
	check(t["paths"] == paths_after and world.settlement_plan(t) == plan, "intégration idempotente et plan stable")
	var mask: ImageTexture = world.settlement_mask(t)
	check(mask.get_width() == t["size"].x + world.RING * 2 and mask.get_height() == t["size"].y + world.RING * 2,
		"masque de parcelles aligné avec la grille")
	var image := mask.get_image()
	var pad := Vector2i.ONE * int(world.RING)
	var mapped: bool = not plan.doors.is_empty()
	for c: Vector2i in plan.doors:
		var door: Vector2i = plan.doors[c]
		mapped = mapped and image.get_pixelv(c + pad).b > 0.99 and image.get_pixelv(door + pad).a > 0.99
	check(mapped, "chaque seuil est raccordé à son bâtiment sur le masque")
	var groups := {}
	world._sylve_plantings(plan, groups)
	var count := 0
	var clear := true
	for group: Array in groups.values():
		for tr: Transform3D in group:
			var foot: Vector3 = world.ground_shift(tr.origin)
			var c := Vector2i(floori(foot.x / 3.0), floori(foot.z / 3.0))
			clear = clear and (plan.claims.has(c) or plan.fields.has(c) or plan.meadow.has(c))
			clear = clear and not t.paths.has(c) and not t.water.has(c) and c not in plan.doors.values()
			count += 1
	check(clear and count > plan.doors.size(), "%d plantations hors rues, seuils et eau" % count)
	check(world._facade_flip("maison", Vector2i.RIGHT) == 1.0 and world._facade_flip("hab_ronde", Vector2i.RIGHT) == -1.0,
		"les dessins de sens opposés ouvrent du même côté de la rue")
	var free_scale: float = world._facade_scale("building", Vector2i.ZERO, {})
	var row_scale: float = world._facade_scale("building", Vector2i.ZERO, {"claims": {Vector2i.RIGHT: "building:maison"}})
	check(free_scale > row_scale and row_scale > 1.0, "maisons agrandies, avec une marge en rangée")
	# Toute géométrie défavorable se replie sur de petites implantations (aucune parcelle forcée).
	var constrained := {"size": Vector2i(8,8), "biome": "Forêt", "start": Vector2i(1,1), "villages": [Vector2i(4,4)],
		"pois": [Vector2i(4,4)], "gates": [Vector2i(7,4)], "paths": {Vector2i(3,4): true}, "obstacles": {},
		"voids": {}, "water": {}, "bridge_clear": {}}
	for x: int in range(8):
		constrained.water[Vector2i(x,3)] = true
	_verify(constrained, "terrain contraint", false)
	var other := t.duplicate(true)
	other.biome = "Brasier"
	check(world.settlement_plan(other).is_empty() and Layout.plan(other).claims.is_empty(), "aucun changement de plan pour le Brasier")
	print("ÉCHECS : %d" % failures)
	quit(1 if failures > 0 else 0)
