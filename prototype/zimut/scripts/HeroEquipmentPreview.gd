class_name HeroEquipmentPreview
extends SubViewportContainer
## Prototype isolé de la fiche : maillage temporaire d'un vagabond, sockets indépendants.
## Le vrai modèle riggé remplacera le mannequin sans changer EquipmentLook.
const LOOK = preload("res://scripts/EquipmentLook.gd")
const SKIN := Color("#d5a77f")
const LINEN := Color("#bca685")
const DARK := Color("#514239")
const METAL := Color("#aebdc7")
const WOOD := Color("#95613d")

var _figure: Node3D

func setup(classe: String, equipment: Dictionary) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.name = "EquipmentViewport"
	vp.size = Vector2i(256, 320)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.05
	camera.position = Vector3(3.0, 2.45, 5.2)
	world.add_child(camera)
	camera.transform = Transform3D(Basis.IDENTITY, camera.position).looking_at(Vector3(0, 1.15, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -35, 0)
	light.light_energy = 1.6
	world.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.65
	world.add_child(fill)
	_figure = Node3D.new()
	_figure.name = "Vagabond"
	world.add_child(_figure)
	_build_figure(classe, LOOK.describe(equipment))


static func _color(mat: String, fallback: Color) -> Color:
	match mat:
		"cuir": return Color("#88543a")
		"fer": return METAL
		"tissu": return Color("#657d77")
	return fallback


func _box(p: Node3D, n: String, pos: Vector3, dims: Vector3, col: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dims
	return _mesh(p, n, pos, mesh, col)


func _ball(p: Node3D, n: String, pos: Vector3, radii: Vector3, col: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var node := _mesh(p, n, pos, mesh, col)
	node.scale = radii
	return node


func _mesh(p: Node3D, n: String, pos: Vector3, mesh: Mesh, col: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = n
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	node.material_override = mat
	p.add_child(node)
	node.position = pos
	return node


func _socket(p: Node3D, n: String, pos: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = n
	p.add_child(joint)
	joint.position = pos
	return joint


func _build_figure(classe: String, look: Dictionary) -> void:
	var accent := Color("#526c64") if classe == "Chasseur" else Color("#67536e")
	var chest := _color(look["armure"], LINEN)
	var body := _box(_figure, "Tunique", Vector3(0, 1.13, 0), Vector3(0.65, 0.69, 0.38), chest)
	body.rotation_degrees.z = -3
	_box(_figure, "Ceinture", Vector3(0, 0.92, 0.02), Vector3(0.69, 0.13, 0.43), DARK)
	_box(_figure, "Echarpe", Vector3(0, 1.48, 0.02), Vector3(0.42, 0.18, 0.43), accent)
	_ball(_figure, "Tete", Vector3(0, 1.86, 0.02), Vector3(0.69, 0.72, 0.61), SKIN)
	_ball(_figure, "Cheveux", Vector3(0, 2.07, -0.07), Vector3(0.72, 0.42, 0.64), DARK if classe == "Assassin" else Color("#8c613c"))
	for side in [-1, 1]:
		_ball(_figure, "Oeil", Vector3(0.13 * side, 1.9, 0.305), Vector3(0.064, 0.07, 0.035), Color("#293334"))
		var leg := _socket(_figure, "Jambe", Vector3(side * 0.17, 0.76, 0))
		_box(leg, "Pantalon", Vector3(0, -0.28, 0), Vector3(0.26, 0.56, 0.27), accent.darkened(0.28))
		_box(leg, "Botte", Vector3(0, -0.63, 0.07), Vector3(0.31, 0.24, 0.43), _color(look["bottes"], DARK))
		var arm := _socket(_figure, "BrasD" if side == 1 else "BrasG", Vector3(side * 0.38, 1.37, 0))
		arm.rotation_degrees.z = side * 16
		_box(arm, "Manche", Vector3(0, -0.18, 0), Vector3(0.22, 0.38, 0.24), chest)
		_ball(arm, "Main", Vector3(0, -0.41, 0.02), Vector3(0.22, 0.25, 0.22), _color(look["gants"], SKIN))
		var hand := _socket(arm, "MainD" if side == 1 else "MainG", Vector3(0, -0.41, 0.14))
		var kind: String = look["weapon"]
		if kind == "dual" or (side == 1 and kind != "" and kind != "bow") or (side == -1 and kind == "bow"):
			_weapon(hand, "sword" if kind == "dual" else kind)
		if side == -1 and bool(look["shield"]):
			_ball(hand, "Bouclier", Vector3(-0.02, 0.1, 0.08), Vector3(0.60, 0.72, 0.16), WOOD)
			_ball(hand, "Ombon", Vector3(-0.02, 0.1, 0.17), Vector3(0.16, 0.16, 0.11), METAL)
	if look["casque"] != "":
		_ball(_figure, "Casque", Vector3(0, 2.02, 0.01), Vector3(0.79, 0.52, 0.72), _color(look["casque"], METAL))
		_box(_figure, "BordCasque", Vector3(0, 1.91, 0.07), Vector3(0.76, 0.09, 0.63), _color(look["casque"], METAL).darkened(0.2))
	if look["cape"] != "":
		var cape := _box(_figure, "Cape", Vector3(0, 0.98, -0.27), Vector3(0.67, 1.03, 0.065), _color(look["cape"], accent))
		cape.rotation_degrees.x = 9


func _weapon(hand: Node3D, kind: String) -> void:
	if kind == "bow":
		var prev := Vector3(0, -0.60, 0)
		for i in range(1, 9):
			var t := float(i) / 8.0
			var point := Vector3(0.29 * sin(PI * t), lerpf(-0.60, 0.60, t), 0)
			_rod(hand, "Arc", prev, point, 0.045, WOOD)
			prev = point
		_rod(hand, "Corde", Vector3(0, -0.60, 0), Vector3(0, 0.60, 0), 0.012, LINEN)
		return
	if kind == "staff":
		_rod(hand, "Baton", Vector3(0, -0.65, 0), Vector3(0, 0.83, 0), 0.07, WOOD)
		_ball(hand, "Orbe", Vector3(0, 0.88, 0), Vector3(0.19, 0.21, 0.19), Color("#83c0ca"))
		return
	_box(hand, "Poignee", Vector3(0, 0, 0), Vector3(0.08, 0.30, 0.08), WOOD)
	if kind in ["axe", "mace"]:
		_box(hand, "MancheArme", Vector3(0, 0.27, 0), Vector3(0.07, 0.55, 0.07), WOOD)
		_box(hand, "TeteArme", Vector3(0, 0.54, 0), Vector3(0.34 if kind == "axe" else 0.23, 0.26, 0.12), METAL)
		return
	var length := 0.38 if kind == "dagger" else (0.93 if kind == "greatsword" else 0.65)
	_box(hand, "Garde", Vector3(0, 0.16, 0), Vector3(0.25, 0.055, 0.08), Color("#b3955c"))
	_box(hand, "Lame", Vector3(0, 0.16 + length * 0.5, 0), Vector3(0.13, length, 0.045), METAL)


func _rod(parent: Node3D, n: String, a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var part := _box(parent, n, (a + b) * 0.5, Vector3(width, a.distance_to(b), width), col)
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
