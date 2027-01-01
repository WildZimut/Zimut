class_name Adv3DBirds
extends Node3D
## Adv3DBirds.gd — Oiseaux du ciel d'Aventure (V496).
##
## Une ou deux volées tournoient au-dessus de l'île, à hauteur des nuages : le ciel ne reste plus
## vide quand le joueur traverse le monde. Purement décoratif, construit en code (aucun asset).
##
## Chaque oiseau est un corps avec deux ailes en pivot : elles battent à contretemps et l'oiseau
## s'oriente dans le sens de son vol. En qualité Économie, la volée est réduite de moitié et le
## battement ralenti (moins de nœuds animés par image).

const BIRDS_FULL := 9
const BIRDS_LOW := 4
const FLAP_SPEED := 7.0

var _jays: Array[SylveRig] = []
var _nodes: Array[Node3D] = []
var _wings: Array = []          # [pivot gauche, pivot droit]
var _centers: Array[Vector3] = []
var _radii: Array[float] = []
var _speeds: Array[float] = []
var _phases: Array[float] = []
var _t: float = 0.0


## Construit une volée pour le terrain [size] d'une zone donnée (graine stable par zone).
static func build(size: Vector2i, seed_v: int, biome: String) -> Adv3DBirds:
	var b := Adv3DBirds.new()
	b.name = "Oiseaux"
	b._setup(size, seed_v, biome)
	return b


## Nombre d'oiseaux effectivement construits (tests et diagnostic).
func count() -> int:
	return _nodes.size()


func _setup(size: Vector2i, seed_v: int, biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 977
	var full: bool = not GfxQuality.low()
	var n: int = BIRDS_FULL if full else BIRDS_LOW
	var span: float = float(maxi(size.x, size.y)) * Adv3DWorld.CELL
	var tint: Color = {
		"Marées": Color(0.90, 0.92, 0.96), "Montagne": Color(0.20, 0.22, 0.28),
		"Désert": Color(0.24, 0.20, 0.18), "Forêt": Color(0.16, 0.17, 0.20),
	}.get(biome, Color(0.18, 0.19, 0.24))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.55, 0.03, 0.17)
	for i: int in range(n):
		var body := Node3D.new()
		var jay: SylveRig
		if biome == "Forêt":
			jay = SylveFauna.add_model(body, "Geai", 1.13)
			jay.position.y = -0.27
			_wings.append([])
		else:
			var left := Node3D.new()
			var right := Node3D.new()
			for side: Node3D in [left, right]:
				var mi := MeshInstance3D.new()
				mi.mesh = wing_mesh
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = Vector3(-0.27 if side == left else 0.27, 0.0, 0.0)
				side.add_child(mi)
				body.add_child(side)
			_wings.append([left, right])
		add_child(body)
		_nodes.append(body)
		_jays.append(jay)
		var cx: float = rng.randf_range(span * 0.25, span * 0.75)
		var cz: float = rng.randf_range(span * 0.25, span * 0.75)
		var cy: float = Adv3DWorld.height_at(cx, cz) + rng.randf_range(9.0, 15.0)
		_centers.append(Vector3(cx, cy, cz))
		_radii.append(rng.randf_range(7.0, 19.0))
		_speeds.append(rng.randf_range(0.16, 0.34) * (1.0 if full else 0.6))
		_phases.append(rng.randf() * TAU)


func _process(delta: float) -> void:
	if _nodes.is_empty():
		set_process(false)
		return
	_t += delta
	var full: bool = not GfxQuality.low()
	for i: int in range(_nodes.size()):
		var body: Node3D = _nodes[i]
		if not is_instance_valid(body):
			continue
		var a: float = _phases[i] + _t * _speeds[i]
		var c: Vector3 = _centers[i]
		body.position = Vector3(
			c.x + cos(a) * _radii[i],
			c.y + sin(_t * 0.7 + _phases[i]) * 0.8,
			c.z + sin(a) * _radii[i])
		body.rotation.y = -a          # le bec suit la trajectoire
		if _jays[i] != null:
			var phase := _t * (10.0 if full else 7.0) + _phases[i] * 3.0
			var glide := smoothstep(-0.2, 0.8, sin(_t * 1.19 + _phases[i]))
			_jays[i].flap(phase, true, glide)
			body.rotation.z = 0.18 * glide
			continue
		var flap: float = sin(_t * FLAP_SPEED * (1.0 if full else 0.6) + _phases[i] * 3.0) * 0.7
		var w: Array = _wings[i]
		if is_instance_valid(w[0]):
			(w[0] as Node3D).rotation.z = flap
		if is_instance_valid(w[1]):
			(w[1] as Node3D).rotation.z = -flap
