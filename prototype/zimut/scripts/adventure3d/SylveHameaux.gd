extends Node3D
## Le plan ISO fournit les seuils et les parcelles. Les maisons ne remplacent
## que des obstacles existants et l'animation du village ne modifie pas la grille.
const Chimes = preload("res://scripts/SylveCarillons.gd")
const Plan = preload("res://scripts/adventure_iso/AdvIsoSettlement.gd")
const M = preload("res://scripts/adventure3d/Adv3DMeshes.gd")
const OAK := Color("75452c")
const LINEN := Color("f6d69d")
const ROOFS := [Color("c34d30"), Color("306466"), Color("8c4a49"), Color("bb7431")]
var _sheep: Array[SylveRig] = []
var _workers: Array[Dictionary] = []
var _clock := 0.0
var _tick := 0.0


static func layout(t: Dictionary) -> Dictionary:
	var plan := Plan.plan(t)
	var houses := {}
	for c: Vector2i in plan.doors:
		var role := String(plan.claims.get(c, ""))
		if role.begins_with("building:") and t.obstacles.has(c):
			houses[c] = plan.doors[c]
	plan.houses = houses
	# Une arche ou un mur peut dépasser sur la case voisine.
	var reserved: Dictionary = plan.fields.duplicate()
	for cell: Vector2i in Chimes.PATH:
		reserved[cell] = true
	for cell: Vector2i in reserved.keys():
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			reserved[cell + d] = true
	plan.reserved = reserved
	return plan


static func _cottage(style: int) -> ArrayMesh:
	var st := M._begin()
	var rng := M._rng(183 + style)
	var roof: Color = ROOFS[style]
	var eaves := 1.62 + 0.17 * (style % 3)
	# Soubassement et murs ronds à pans de bois, orientés vers la rue.
	M.add_cone(st, Vector3.DOWN * 0.34, 0.99, 0.91, 0.67, 10, Color("554345"), Color("a28970"), rng)
	M.add_cone(st, Vector3.UP * 0.29, 0.89, 0.94, eaves - 0.28, 12, LINEN.darkened(0.28), LINEN, rng)
	for i in range(8):
		var a := (i + 0.5) * TAU / 8.0
		var base := Vector3(sin(a), 0.19, cos(a))
		base.x *= 0.89
		base.z *= 0.89
		M.add_cone(st, base, 0.067, 0.081, eaves - 0.11, 6, OAK.darkened(0.23), OAK, rng)
	for i in range(3):
		var base := Vector3.UP * (eaves - 0.07 + 0.31 * i)
		M.add_cone(st, base, 1.27 - 0.31 * i, 0.84 - 0.31 * i, 0.46, 12, roof.darkened(0.35), roof.lightened(0.14), rng)
	M.add_cone(st, Vector3.UP * (eaves + 0.96), 0.27, 0.035, 0.43, 8, OAK, Color("ffc464"), rng)
	M.add_box(st, Vector3(0.6, eaves + 0.62, -0.32), Vector3(0.29, 1.17, 0.29), Color("755558"), Color("dbad82"))
	M.add_box(st, Vector3(0.6, eaves + 1.2, -0.32), Vector3(0.36, 0.14, 0.36), OAK, LINEN)
	M.add_box(st, Vector3(0, 0.66, 0.90), Vector3(0.63, 1.40, 0.14), OAK.darkened(0.37), OAK)
	for i in [-1, 0, 1]:
		M.add_box(st, Vector3(i * 0.17, 0.66, 0.98), Vector3(0.156, 1.23, 0.04), OAK, OAK.lightened(0.20))
	M.add_box(st, Vector3(0.17, 0.68, 1.02), Vector3.ONE * 0.088, Color("b76225"), Color("ffe28c"))
	for side in [-1, 1]:
		var pos := Vector3(side * 0.91, 1.03, 0)
		M.add_box(st, pos, Vector3(0.09, 0.48, 0.49), Color("f88632"), Color("fff5ad"))
		M.add_box(st, pos, Vector3(0.13, 0.05, 0.56), OAK, OAK)
		M.add_box(st, pos, Vector3(0.13, 0.56, 0.05), OAK, OAK)
	return st.commit()


static func _wheat() -> ArrayMesh:
	var st := M._begin()
	var rng := M._rng(47)
	for i in range(6):
		var x := rng.randf_range(-0.15, 0.15)
		var z := rng.randf_range(-0.13, 0.13)
		var h := rng.randf_range(0.35, 0.65)
		var tip := Vector3(x * 1.5, h, z * 1.5)
		M.add_blade(st, Vector3(x, -0.06, z), tip, 0.063, Color("5e742d"), LINEN)
		M.add_cone(st, tip - Vector3.UP * 0.037, 0.054, 0.008, 0.16, 5, Color("db8a27"), Color("ffe89a"), rng)
	return st.commit()


static func _gardener() -> ArrayMesh:
	var st := M._begin()
	var rng := M._rng(88)
	M.add_cone(st, Vector3.UP * 0.24, 0.26, 0.17, 0.48, 9, Color("214f4e"), Color("4a9580"), rng)
	M.add_blob(st, Vector3.UP * 0.89, Vector3(0.24, 0.26, 0.23), 10, 6, Color("b56d4b"), LINEN, rng)
	M.add_cone(st, Vector3.UP * 1.03, 0.43, 0.24, 0.087, 12, Color("bb722a"), LINEN, rng)
	M.add_cone(st, Vector3.UP * 1.10, 0.24, 0.17, 0.16, 12, Color("d69945"), LINEN, rng)
	for side in [-1, 1]:
		M.add_blob(st, Vector3(side * 0.09, 0.91, 0.21), Vector3(0.028, 0.045, 0.027), 6, 3, Color.BLACK, OAK, rng)
		M.add_blob(st, Vector3(side * 0.23, 0.56, 0.04), Vector3(0.089, 0.18, 0.1), 7, 4, OAK, LINEN, rng)
	# Panier porté dans le dos.
	M.add_cone(st, Vector3(0, 0.30, -0.26), 0.16, 0.23, 0.37, 8, OAK, LINEN, rng)
	return st.commit()


static func _white(count: int) -> Array:
	var colors := []
	colors.resize(count)
	colors.fill(Color.WHITE)
	return colors


func populate(plan: Dictionary) -> void:
	var material := M.solid_material(true, true)
	var groups := [[], [], [], []]
	for c: Vector2i in plan.houses:
		var door: Vector2i = plan.houses[c]
		var d := door - c
		groups[posmod(3 * c.x + c.y, 4)].append(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Adv3DWorld.cell_center(c)))
	for i in groups.size():
		if not groups[i].is_empty():
			Adv3DWorld._multi(self, "Chaumieres_%d" % i, _cottage(i), groups[i], _white(groups[i].size()), material)
	var crops := []
	var rows := [-0.82, 0.82] if GfxQuality.low() else [-1.12, -0.46, 0.46, 1.12]
	var ears := 3 if GfxQuality.low() else 5
	var workers := {}
	var farmer := _gardener()
	var boot := M._begin()
	M.add_box(boot, Vector3(0, 0.16, 0.03), Vector3(0.14, 0.32, 0.20), OAK.darkened(0.3), OAK)
	var shoe := boot.commit()
	for plot: Dictionary in plan.plots:
		if plot.kind == "meadow" and not plot.cells.is_empty():
			var sheep := SylveFauna.add_model(self, "Mouton", 0.98)
			var pos := Adv3DWorld.cell_center(plot.cells[0])
			sheep.position += pos
			sheep.rotation.y = 0.68 + _sheep.size() * 2.4
			sheep.visible = false
			_sheep.append(sheep)
		if plot.kind != "fields":
			continue
		var first: Vector2i = plot.cells[0]
		for cell: Vector2i in plot.cells:
			var center := Adv3DWorld.cell_center(cell)
			for x: float in rows:
				for j in range(ears):
					var pos := center + Vector3(x, 0, (j + 0.5) * 3.0 / ears - 1.5)
					pos.y = Adv3DWorld.height_at(pos.x, pos.z)
					crops.append(Transform3D(Basis.IDENTITY, pos))
		if workers.has(plot.center):
			continue
		workers[plot.center] = true
		var actor := Node3D.new()
		actor.visible = false
		actor.name = "Maraicher_%d" % workers.size()
		add_child(actor)
		for mesh: Mesh in [farmer, shoe, shoe]:
			var part := MeshInstance3D.new()
			part.mesh = mesh
			part.material_override = material
			actor.add_child(part)
		actor.position = Adv3DWorld.cell_center(first)
		_workers.append({"actor": actor, "start": actor.position, "end": Adv3DWorld.cell_center(plot.cells[2] if plot.cells[2].y == first.y else plot.cells[1])})
	Adv3DWorld._multi(self, "Epis", _wheat(), crops, _white(crops.size()), M.foliage_material(0.15))


func advance(delta: float, hero: Vector3, low: bool) -> void:
	_clock += delta
	_tick += delta
	if _tick < (0.12 if low else 0.05):
		return
	_tick = 0.0
	for i in _sheep.size():
		var sheep := _sheep[i]
		sheep.visible = hero.distance_squared_to(sheep.position) < (289.0 if low else 784.0)
		if sheep.visible:
			sheep.pose("idle", fposmod(_clock / 5.2 + i * 0.38, 1.0))
	for i in _workers.size():
		var w := _workers[i]
		var actor: Node3D = w.actor
		actor.visible = hero.distance_squared_to(w.start) < (324.0 if low else 900.0)
		if not actor.visible:
			continue
		var t := fposmod(_clock + i * 2.7, 16.0)
		var step := fmod(t, 8.0)
		var u := smoothstep(0.0, 5.0, step)
		var pick := smoothstep(5.1, 6.0, step) * (1.0 - smoothstep(6.6, 7.6, step))
		actor.position = (w.start as Vector3).lerp(w.end, u if t < 8.0 else 1.0 - u)
		actor.position.y = Adv3DWorld.height_at(actor.position.x, actor.position.z)
		actor.rotation.y = PI * (0.5 + smoothstep(7.2, 8.0, step) + (1.0 if t >= 8.0 else 0.0))
		actor.get_child(0).rotation.x = 0.56 * pick
		for leg in range(2):
			var phase := sin(u * TAU * 4.0 + leg * PI)
			actor.get_child(1 + leg).position = Vector3(0.11 if leg else -0.11, maxf(0.0, phase) * 0.07, 0.14 * phase)
