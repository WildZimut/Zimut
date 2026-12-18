extends RefCounted
## Baies et contreforts montés dans la marge des deux murs du fond.
## Deux surfaces pour toute la pièce, une seule en Économie.
const SURFACE := preload("res://scripts/adventure_iso/IsoArcades.gdshader")
const LIGHT := preload("res://scripts/adventure_iso/IsoReflections.gdshader")
const GOLD := Color("eab666")
const INK := Color("261d28")
const BRONZE := Color("935731")
const WOOD := Color("69432c")
const IRON := Color("534554")
const JADE := Color("23ad89")
const LEAF := Color("8acc55")
const LAVA := Color("fc531c")
const HONEY := Color("ffbf43")

var stone := SurfaceTool.new()
var light := SurfaceTool.new()
var origin: Vector3
var along: Vector3
var inward: Vector3
var hot: bool
var rich: bool


func build(root: Node3D, theme: String, fire: bool, lo: float, door_x: float) -> void:
	hot = fire
	rich = not GfxQuality.low()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	for across: bool in [true, false]:
		along = Vector3.RIGHT if across else Vector3.BACK
		inward = Vector3.BACK if across else Vector3.RIGHT
		# Travées libres entre les étais ou en façade des rayonnages.
		var slots := [5.9, 10.5, 15.1, 19.7]
		match theme:
			"bibliotheque": slots = [3.15, 10.43, 17.71]
			"trone": slots = [4.1, 13.9] if across else [4.1, 9.0, 13.9, 19.3]
			"cachot": slots = [2.4, 8.3, 14.0] if across else [2.4, 8.3, 18.5]
			"arbre_ancien", "volcan": slots = [3.6, 8.2, 12.8, 17.4]
		for x: float in slots:
			if across and absf(door_x - x) < 3.3:
				continue
			origin = along * x + inward * (lo + 0.72)
			match theme:
				"volcan": _basalt(x)
				"arbre_ancien": _bough(x)
				"trone": _standard()
				"forge", "cachot": _furnace(theme == "cachot")
				_: _glass(theme == "bibliotheque")
	_finish(root, stone, SURFACE, "Arcades")
	if rich:
		_finish(root, light, LIGHT, "RefletsDesBaies")


func _finish(root: Node3D, builder: SurfaceTool, shader: Shader, label: String) -> void:
	var model := MeshInstance3D.new()
	model.name = label
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("fire", hot)
	if shader == SURFACE:
		mat.set_shader_parameter("motion", 1.0 if rich else 0.0)
	model.material_override = mat
	model.mesh = builder.commit()
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(model)


func _pt(v: Vector2, d: float) -> Vector3:
	return origin + along * v.x + Vector3.UP * v.y + inward * d


func _tri(a: Vector2, b: Vector2, c: Vector2, depth: float, color: Color, lit := false) -> void:
	stone.set_color(color)
	for v: Vector2 in [a, b, c]:
		stone.set_uv(Vector2(1.0 if lit else 0.0, v.y))
		stone.add_vertex(_pt(v, depth))


# Tronçon biseauté avec deux flancs, ombre à droite et filet clair à gauche.
func _rib(a: Vector2, b: Vector2, r: float, d: float, col: Color) -> void:
	var normal := (b - a).normalized().orthogonal() * r
	var ridge := inward * minf(r * 0.6, 0.10)
	stone.set_uv(Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		var edge := normal * side
		var shade := col.lightened(0.12) if edge.y - edge.x > 0.0 else col.darkened(0.38)
		var p := _pt(a + edge, d)
		var q := _pt(b + edge, d)
		var u := _pt(a, d) + ridge
		var v := _pt(b, d) + ridge
		stone.set_color(shade)
		for point: Vector3 in [p, q, v, v, u, p]:
			stone.add_vertex(point)


func _gem(center: Vector2, radius: Vector2, d: float, col: Color) -> void:
	var x := Vector2(radius.x, 0)
	var y := Vector2(0, radius.y)
	_tri(center - x, center + y, center - y, d, col.lightened(0.30), true)
	_tri(center + x, center + y, center - y, d, col, true)


func _pool(y: float, col: Color) -> void:
	if not rich:
		return
	# Lumière additive limitée à la maçonnerie et au sol, avec test de profondeur.
	for floor_patch: bool in [false, true]:
		light.set_color(col)
		for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
			var p := (uv - Vector2.ONE * 0.5) * 4.8
			light.set_uv(uv)
			if floor_patch:
				light.add_vertex(_pt(Vector2(p.x, 0.012), p.y + 1.4))
			else:
				light.add_vertex(_pt(Vector2(p.x, y + p.y), 0.57))


func _rose(center: Vector2, size: float, petals: int, col: Color) -> void:
	for i: int in petals:
		var a := Vector2.from_angle(TAU * i / petals)
		var b := Vector2.from_angle(TAU * (i + 1) / petals)
		var tip := (a + b).normalized()
		_tri(center, center + a * size, center + b * size, 0.31, INK)
		_tri(center + tip * size * 0.92, center + a * size * 0.44, center + b * size * 0.44, 0.33, col, true)
		_rib(center + a * size, center + b * size, 0.053, 0.34, GOLD)
	_gem(center, Vector2(0.16, 0.22), 0.37, HONEY)


func _glass(library: bool) -> void:
	var r := 1.17 if library else 1.52
	var h := 2.08 if library else 3.02
	var rise := 1.20 if library else 2.0
	var accent := HONEY if library else LEAF
	var base := Color("74412c") if library else Color("145352")
	var pivot := Vector2(0, h)
	# Vitrail en ogive. Les panneaux partagent une armature en bois doré.
	for side: float in [-1.0, 1.0]:
		var x := r * side
		var foot := Vector2(x, 0.26)
		var start := Vector2(x, h)
		_tri(Vector2(0, 0.26), foot, start, 0.07, base, true)
		_tri(Vector2(0, 0.26), start, pivot, 0.07, base.lightened(0.07), true)
		_rib(foot, start, 0.17, 0.13, WOOD)
		_rib(foot * Vector2(0.89, 1), start * Vector2(0.89, 1), 0.045, 0.21, GOLD)
		var prev := start
		for i: int in range(1, 7):
			var t := float(i) / 6.0
			var cur := Vector2(x * (1.0 - t * t), h + rise * t)
			_tri(pivot, prev, cur, 0.07, base.lerp(accent, 0.07 * i), true)
			_rib(prev, cur, 0.16, 0.13, WOOD)
			_rib(prev, cur, 0.042, 0.24, GOLD)
			prev = cur
		for i: int in 2:
			var xx := side * r * (0.25 + 0.45 * i)
			_gem(Vector2(xx, 0.54 * h), Vector2(r * 0.20, h * 0.37), 0.12, accent if i == 0 else JADE)
		_rib(Vector2(x * 0.46, 0.28), Vector2(x * 0.46, h), 0.04, 0.16, BRONZE)
	_rib(Vector2(-r - 0.25, 0.26), Vector2(r + 0.25, 0.26), 0.19, 0.2, BRONZE)
	_rose(pivot + Vector2(0, 0.26), r * 0.60, 8 if library else 12, JADE if library else LEAF)
	_pool(h, accent if library else JADE)


func _standard() -> void:
	var cloth := Color("962c25") if hot else Color("11655b")
	var accent := LAVA if hot else JADE
	for side: float in [-1.0, 1.0]:
		var x := side * 1.16
		_tri(Vector2(0, 0.62), Vector2(x, 1.51), Vector2(x, 5.6), 0.12, cloth.darkened(0.24))
		_tri(Vector2(0, 0.62), Vector2(0, 5.6), Vector2(x, 5.6), 0.12, cloth)
		_rib(Vector2(0, 0.69), Vector2(x, 1.55), 0.074, 0.14, GOLD)
		_rib(Vector2(x, 1.51), Vector2(x, 5.6), 0.07, 0.14, GOLD)
		_rib(Vector2(0, 2.1), Vector2(x * 0.72, 2.78), 0.07, 0.23, GOLD)
		_gem(Vector2(x, 1.29), Vector2(0.13, 0.27), 0.18, HONEY)
		# Cornes du bélier de la cour de lave ou ramure du cerf de la Sylve.
		if hot:
			var prev := Vector2(0.32 * side, 4.31)
			for i: int in range(1, 13):
				var t := i / 12.0
				var turn := Vector2.from_angle(2.98 - 5.2 * t)
				var point := Vector2(0.86 * side, 4.70) + turn * Vector2(side, 1) * (0.78 - t * 0.55)
				_rib(prev, point, 0.14 - t * 0.09, 0.39, GOLD)
				prev = point
		else:
			var tine := Vector2(0.79 * side, 4.75)
			_rib(Vector2(0.36 * side, 4.37), tine, 0.08, 0.36, GOLD)
			_rib(tine, Vector2(0.90 * side, 5.33), 0.055, 0.36, GOLD)
			_rib(tine, Vector2(1.37 * side, 5.08), 0.055, 0.36, GOLD)
			_rib(tine, Vector2(0.48 * side, 5.18), 0.048, 0.36, GOLD)
	_rib(Vector2(-1.5, 5.6), Vector2(1.5, 5.6), 0.11, 0.22, GOLD)
	_rose(Vector2(0, 3.68), 0.91, 6 if hot else 10, accent)
	_gem(Vector2(0, 1.72), Vector2(0.18, 0.40), 0.21, accent)
	_pool(2.35, accent)


func _furnace(prison: bool) -> void:
	var h := 3.6 if prison else 1.93
	var r := 1.36
	var core := Color("c23b20") if prison else LAVA
	var center := Vector2(0, h)
	var a := Vector2(r, h)
	for i: int in range(1, 11):
		var b := center + Vector2.from_angle(PI * i / 10.0) * r
		_tri(center, a, b, 0.09, core.darkened(0.34), true)
		_rib(a, b, 0.28, 0.12, IRON if i % 2 else BRONZE)
		a = b
	_tri(Vector2(-r, 0.2), Vector2(r, 0.2), Vector2(r, h), 0.09, core, true)
	_tri(Vector2(-r, 0.2), Vector2(-r, h), Vector2(r, h), 0.09, core, true)
	for side: float in [-1.0, 1.0]:
		_rib(Vector2(r * side, 0.1), Vector2(r * side, h), 0.31, 0.12, IRON)
	if prison:
		for i: int in range(-4, 5):
			var x := 0.29 * i
			_rib(Vector2(x, 0.12), Vector2(x, h + sqrt(r * r - x * x)), 0.085, 0.24, INK)
	else:
		for i: int in range(-3, 4):
			var x := 0.32 * i
			var tip := Vector2(x + 0.16 * sin(origin.x + origin.z + i), 2.3 - absf(x) + 0.26 * cos(i * 5.0))
			_tri(Vector2(x - 0.21, 0.28), Vector2(x + 0.21, 0.28), tip, 0.22, HONEY, true)
	for y: float in [0.26, h * 0.57, h]:
		_rib(Vector2(-1.6, y), Vector2(1.6, y), 0.115, 0.30, IRON)
		if rich:
			for x: float in [-1.37, 1.37]:
				_gem(Vector2(x, y), Vector2.ONE * 0.075, 0.40, GOLD)
	if not prison:
		_rose(center + Vector2(0, 1.57), 0.80, 10, LAVA)
	else:
		_gem(Vector2(0, h * 0.57), Vector2(0.32, 0.48), 0.40, HONEY)
	_pool(1.35, core)


func _basalt(x: float) -> void:
	for i: int in range(-3, 4):
		var at := i * 0.52
		var top := 1.8 + 0.84 * absf(i) + sin(x + i * 5.2) * 0.79
		_rib(Vector2(at, 0.0), Vector2(at, top), 0.26, 0.08, IRON if i % 2 else INK)
		_tri(Vector2(at - 0.26, top), Vector2(at + 0.26, top), Vector2(at + 0.08, top + 0.33), 0.08, IRON.lightened(0.15))
		if i % 2:
			var a := Vector2(at - 0.12, top)
			var b := Vector2(at + 0.09, top * 0.64)
			var c := Vector2(at - 0.13, 0.07)
			_rib(a, b, 0.03, 0.22, LAVA)
			_rib(b, c, 0.04, 0.22, HONEY)
	_pool(1.24, LAVA)


func _bough(x: float) -> void:
	_rib(Vector2(0, 0), Vector2(0, 6.4), 0.44, 0.07, WOOD)
	for side: float in [-1.0, 1.0]:
		var a := Vector2(0, 0.34)
		for i: int in range(1, 9):
			var t := i / 8.0
			var b := Vector2(side * (sin(t * PI) * 0.69 + t * t * 1.5), 5.8 * t)
			_rib(a, b, 0.36 - 0.22 * t, 0.20, WOOD)
			if i > 2:
				var fork := b + Vector2(side * (0.57 + 0.28 * sin(i + x)), 0.58 * sin(x + i))
				_rib(b, fork, 0.086, 0.31, WOOD)
				for k: int in range(3 if rich else 1):
					var axis := Vector2.from_angle(0.91 * (k - 1) + 0.51 * cos(x + i)) * Vector2(side, 1)
					var tip := fork + axis * (0.56 + 0.16 * sin(i * x))
					var mid := fork.lerp(tip, 0.5)
					var edge := axis.orthogonal() * 0.21
					_tri(fork, tip, mid + edge, 0.39, LEAF if (i + k) % 2 else JADE)
					_tri(fork, tip, mid - edge, 0.39, Color("266553"))
			a = b
		_rib(Vector2(0, 1.08), Vector2(side * 1.42, 0.12), 0.24, 0.16, WOOD)
	_gem(Vector2(0, 2.19), Vector2(0.42, 0.86), 0.35, JADE)
	_pool(2.2, JADE)
