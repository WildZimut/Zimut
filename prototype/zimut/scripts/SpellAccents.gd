extends RefCounted
## Traits animés en mètres, repère vertical orienté vers le haut. Un seul maillage
## par lancement, même sur une grande zone. Les deux plateaux partagent les poses.
enum Motif { FIRE, FROST, STORM, LEAVES, LIGHT, STEEL, SHADOW, EARTH, ARROW, WATER, WARD, SPORES, CYCLONE, SIGIL }
## Les autres familles déclenchent leur accent au contact du projectile ou de l'arme.
const IMMEDIATE := {
	"quake": Motif.EARTH, "shock": Motif.EARTH, "lightning": Motif.STORM,
	"ice": Motif.FROST, "crystal": Motif.FROST, "roots": Motif.LEAVES,
	"leaves": Motif.LEAVES, "heal": Motif.LIGHT, "angel": Motif.LIGHT,
	"holy": Motif.LIGHT, "shadow": Motif.SHADOW, "bubble": Motif.WARD,
	"poison": Motif.SPORES, "tornado": Motif.CYCLONE, "glyph": Motif.SIGIL,
}
const INK := [
	Color("ff5927"), Color("36caff"), Color("7478ff"), Color("56d35a"), Color("29dfbb"),
	Color("ffbf51"), Color("a055ff"), Color("dd7b35"), Color("ff9f35"), Color("188cd9"), Color("549bff"),
	Color("92c929"), Color("5eafc9"), Color("bf75f1")
]
const EDGE := [
	Color("ffec7a"), Color("e2ffff"), Color("abfaff"), Color("efff76"), Color("fff7a4"),
	Color("fff7de"), Color("ff9dff"), Color("ffdf82"), Color("fff9a6"), Color("acfff6"), Color("e4fbff"),
	Color("f4ffa9"), Color("dcfffb"), Color("fff3ae")
]
const FRAMES := 16
static var _frames: Dictionary = {}
static var _material: StandardMaterial3D
static var _directed: StandardMaterial3D

var _points := PackedVector3Array()
var _colors := PackedColorArray()


static func play_2d(parent: Node2D, at: Vector2, motif: Motif, pixels: float, heading := 0.0) -> void:
	if GfxQuality.low() or not parent.is_inside_tree():
		return
	var node := MeshInstance2D.new()
	node.position = at
	node.scale = Vector2(pixels, -pixels)
	node.rotation = -heading
	parent.add_child(node)
	_animate(node, motif)


static func play_iso(parent: Node3D, at: Vector3, motif: Motif, heading := 0.0) -> void:
	if GfxQuality.low() or not parent.is_inside_tree():
		return
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.no_depth_test = true
		_material.render_priority = 8
	var node := MeshInstance3D.new()
	node.position = at
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if motif in [Motif.STEEL, Motif.ARROW]:
		# Le mode billboard de Godot efface la rotation du nœud. Orienter le
		# plan vers la caméra à l'impact, puis incliner son axe dans ce plan.
		if _directed == null:
			_directed = _material.duplicate() as StandardMaterial3D
			_directed.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		node.material_override = _directed
		var cam := parent.get_viewport().get_camera_3d()
		var plane := cam.global_basis.orthonormalized() if cam != null else Basis.IDENTITY
		node.global_basis = plane * Basis(Vector3.BACK, heading)
	_animate(node, motif)


## Un seul dessin pour l'impact et sa traîne. À partir de la 12e image,
## le second mouvement prend le relais avant la disparition du premier.
const ELEMENTS := [Motif.FIRE, Motif.FROST, Motif.STORM, Motif.LEAVES, Motif.LIGHT, Motif.SHADOW]
const TOTAL := 24
const RELAY := 11
static var _late_frames: Dictionary = {}


static func sequence(motif: Motif, frame: int) -> ArrayMesh:
	if frame < RELAY:
		return pose(motif, frame)
	var key := motif * TOTAL + frame
	if not _late_frames.has(key):
		var drawing := new()
		drawing._residue(motif, (frame - RELAY + 0.5) / (TOTAL - RELAY))
		if frame < FRAMES:
			_late_frames[key] = drawing._draw_pose(motif, (frame + 0.5) / FRAMES)
		else:
			_late_frames[key] = drawing._mesh()
	return _late_frames[key]


static func _element(node: Node, motif: Motif) -> void:
	node.name = "SpellAccent"
	node.set("mesh", sequence(motif, 0))
	# L'animation commence au contact, sans attente supplémentaire pour le tour.
	var tw := node.create_tween().set_ignore_time_scale(true)
	var duration := 0.59 if motif in [Motif.STORM, Motif.SHADOW] else 0.69
	tw.tween_method(func(frame: int) -> void:
		node.set("mesh", sequence(motif, frame)), 0, TOTAL - 1, duration)
	tw.tween_callback(node.queue_free)


func _residue(motif: Motif, t: float) -> void:
	var alpha := smoothstep(0.0, 0.24, t) * (1.0 - smoothstep(0.50, 1.0, t))
	var ink := Color(INK[motif], alpha * 0.86)
	var rim := Color(EDGE[motif], alpha)
	var snow := Color(1.0, 1.0, 1.0, alpha)
	for side: int in [-1, 1]:
		match motif:
			Motif.FIRE:
				# Braises légères entraînées par l'air chaud, scories lourdes en cloche.
				for i in range(6):
					var u := clampf((t - 0.023 * i) * 1.13, 0.0, 1.0)
					var drift := 0.12 * sin(u * TAU + i * 1.77)
					var y := 0.33 + u * (1.4 + 0.23 * i)
					if i % 2 == 0:
						y = 0.78 + (2.6 + 0.24 * i) * u - 4.1 * u * u
					var p := Vector2(side * (0.50 + i * 0.16 + 0.51 * u + drift), maxf(0.04, y))
					var tangent := Vector2(side * 0.42, 1.6 if i % 2 else 2.6 + 0.24 * i - 8.2 * u)
					_shard(p, tangent.normalized() * (0.22 - 0.14 * u), 0.052 * alpha, ink, rim)
			Motif.FROST:
				# Givre ramifié, propagation du centre vers les bords puis fracture.
				for i in range(3):
					var dir := Vector2(side, (i - 1.0) * 0.40)
					var u := smoothstep(0.05 * i, 0.56 + i * 0.05, t)
					var start := Vector2(side * 0.18, 0)
					var end := start + dir * (1.55 * u)
					_stroke(start, end, 0.056 * alpha, 0.008, rim, snow)
					for fork: int in [-1, 1]:
						var split := start.lerp(end, 0.59)
						_stroke(split, split + dir.rotated(fork * 0.72) * 0.43 * u, 0.031, 0.0, rim, ink)
					var air := smoothstep(0.23, 0.96, t)
					var tip := end + Vector2(side * air * 0.36, air * (2.8 + i * 0.4 - 3.1 * air))
					_shard(tip, Vector2.from_angle(air * 4.1 + i) * 0.25, 0.09 * alpha, ink, snow)
			Motif.STORM:
				# L'arc secondaire suit la trace au sol en remontant une fourche.
				var last := Vector2(side * 0.32, 0.0)
				for i in range(1, 8):
					var u := i / 7.0
					var zig := (0.18 if i % 2 else -0.18) * (1.0 - t)
					var p := Vector2(side * (0.40 + 1.20 * u + zig), u * (0.54 + 1.70 * t))
					var width := alpha * (0.10 - 0.062 * u)
					_stroke(last, p, width, width * 0.7, ink, rim)
					_stroke(last, p, width * 0.34, width * 0.21, snow, snow)
					if i % 2 == 1:
						_stroke(p, p + Vector2(side * 0.45, -0.27), width * 0.61, 0.0, rim, ink)
					last = p
			Motif.LEAVES:
				# Deux racines émergent puis se couvrent de jeunes pousses.
				var last := Vector2(side * 0.26, 0.0)
				for i in range(1, 13):
					var u := i / 12.0
					var growth := smoothstep(0.0, 0.48, t)
					var x := 0.26 + 0.99 * sin(2.15 * u) + 0.12 * sin(8.0 * u)
					var p := Vector2(side * x, growth * u * u * 1.92)
					var bark := Color("75442b", alpha)
					_stroke(last, p, (1.08 - u) * 0.14, (1.0 - u) * 0.14, bark, ink)
					_stroke(last, p, 0.028 * alpha, 0.012, ink, rim)
					if i % 3 == 0:
						var axis := Vector2(side * (0.23 if i % 6 else -0.19), 0.17) * growth
						_shard(p + axis, axis, 0.10 * alpha, ink, rim)
					last = p
			Motif.LIGHT:
				# Deux rayons descendants, puis une vague de soin basse.
				for i in range(2):
					var x := side * (0.62 + i * 0.46)
					_stroke(Vector2(x + side * 0.29, 2.94), Vector2(x, 2.0 * (1.0 - smoothstep(0.0, 0.48, t))),
						0.036, 0.092, Color(rim, 0.0), snow)
				var last := Vector2(side * 0.36, 0.0)
				for i in range(1, 7):
					var u := i / 6.0
					var p := Vector2(side * (0.36 + u * 1.49 * t), 0.32 * sin(u * PI))
					_stroke(last, p, 0.048, 0.016, rim, ink)
					last = p
			Motif.SHADOW:
				# Fumée repliée vers les lames, avec un liseré irrégulier.
				var last := Vector2(side * 1.62, -0.2)
				for i in range(1, 13):
					var u := i / 12.0
					var x := 1.62 - (0.53 + 0.43 * t) * u + 0.22 * sin(8.0 * u - t * 5.0)
					var p := Vector2(side * x, -0.2 + u * (1.32 + t))
					var w := sin(u * PI) * (0.10 + 0.09 * t)
					_stroke(last, p, w, w * 0.91, Color("271437", alpha), ink)
					if i % 6 == 0:
						_shard(p, Vector2(side * 0.08, 0.15), 0.057, rim, ink)
					last = p


static func _animate(node: Node, motif: Motif) -> void:
	if motif in ELEMENTS:
		_element(node, motif)
		return
	node.name = "SpellAccent"
	node.set("mesh", pose(motif, 0))
	var duration := 0.34 if motif in [Motif.STEEL, Motif.SHADOW, Motif.ARROW] else 0.52
	# La rémanence de la décoche reste lisible même à vitesse triple.
	var tw := node.create_tween()
	if motif == Motif.ARROW:
		duration = 0.44
		tw.set_ignore_time_scale(true)
	tw.tween_method(func(frame: int) -> void:
		node.set("mesh", pose(motif, frame)), 0, FRAMES - 1, duration)
	tw.tween_callback(node.queue_free)


static func pose(motif: Motif, frame: int) -> ArrayMesh:
	var key := motif * FRAMES + frame
	if not _frames.has(key):
		var drawing := new()
		_frames[key] = drawing._draw_pose(motif, (frame + 0.5) / FRAMES)
	return _frames[key]


## Bande effilée en dégradé, également utilisée pour les facettes des éclats.
func _stroke(a: Vector2, b: Vector2, wa: float, wb: float, ca: Color, cb: Color) -> void:
	var n := (b - a).normalized().orthogonal()
	_ribbon(a, b, n * wa, n * wb, ca, cb)


func _shard(p: Vector2, axis: Vector2, width: float, ink: Color, edge: Color) -> void:
	_stroke(p - axis, p, 0.0, width, ink, edge)
	_stroke(p, p + axis * 0.55, width, 0.0, edge, ink)


## Les deux segments adjacents partagent leur bord et leur couleur.
## Une normale par sommet évite les coutures dans les courbes serrées.
func _ribbon(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, ca: Color, cb: Color) -> void:
	for v: Vector2 in [a + na, a - na, b + nb, b + nb, a - na, b - nb]:
		_points.append(Vector3(v.x, v.y, 0.0))
	_colors.append_array(PackedColorArray([ca, ca, cb, cb, ca, cb]))


## Le point de contact est l'origine. Une tranche fine se dessine du bas
## vers le haut et sa queue se résorbe, sans aplat sur la silhouette.
func _blade(t: float, ink: Color, edge: Color, white: Color) -> void:
	var head := smoothstep(-0.15, 0.54, t)
	var tail := smoothstep(0.10, 0.98, t)
	var reach := 0.10 + 0.42 * (1.0 - pow(1.0 - t, 3.0))
	var rim := Color(0.09, 0.23, 0.48, ink.a * 0.76)
	var blue := Color(0.23, 0.66, 0.97, ink.a)
	var silver := Color(0.76, 0.98, 1.0, edge.a)
	var prev := Vector2.ZERO
	var normal := Vector2.ZERO
	var color := blue
	var off := Vector2.LEFT * (0.17 + 0.17 * t)
	for i in range(25):
		var u := i / 24.0
		var a := lerpf(-1.32, 1.24, lerpf(tail, head, u))
		var p := Vector2(reach + 1.27 * (cos(a) - 1.0), 1.12 * sin(a))
		var n := Vector2(1.12 * cos(a), 1.27 * sin(a)).normalized() * (sin(PI * u) * (0.038 + 0.082 * u) * edge.a)
		var sheen := blue.lerp(silver, smoothstep(0.0, 0.88, u))
		if i > 0:
			_ribbon(prev, p, normal * 1.22, n * 1.22, rim, rim)
			_ribbon(prev, p, normal, n, color, sheen)
			_ribbon(prev + normal * 0.46, p + n * 0.46, normal * 0.32, n * 0.32, white, white)
			_ribbon(prev + off, p + off, normal * 0.13, n * 0.13, color, sheen)
		prev = p
		normal = n
		color = sheen
	# Quelques éclats de métal de longueurs différentes suivent le tranchant.
	for i in range(5):
		var d := Vector2.from_angle(-0.94 + i * 0.46)
		var age := clampf((t - 0.04 * i) * 1.35, 0.0, 1.0)
		var p := d * (0.23 + (1.0 - pow(1.0 - age, 2.0)) * (0.8 + (i % 3) * 0.19))
		_shard(p, d * 0.19, 0.039 * sin(PI * age), ink, white)


## Les éclats de la flèche s'ouvrent dans le prolongement de sa tangente.
## Deux demi-ondes de compression se séparent au point d'impact.
func _arrow_hit(t: float, ink: Color, edge: Color, white: Color) -> void:
	var spread := 1.0 - pow(1.0 - t, 3.0)
	# Éclair dans le sens du tir puis éclats qui ricochent et retombent.
	# La seconde salve reste dans le même maillage que les demi-ondes.
	var flash := 1.0 - smoothstep(0.14, 0.51, t)
	_stroke(Vector2(-0.88 * flash, 0), Vector2(0.62 * flash, 0), 0.0, 0.064 * flash, ink, white)
	for side: int in [-1, 1]:
		for i in range(4):
			var age := clampf((t - 0.10 - i * 0.05) * 1.42, 0.0, 1.0)
			var v := Vector2(0.58 + 0.23 * i, side * (1.36 - 0.15 * i))
			var point := v * (age * (1.7 - age)) + Vector2.DOWN * 0.94 * age * age
			var axis := (v + Vector2.DOWN * 1.88 * age).normalized()
			_shard(point, axis * (0.18 - age * 0.13), 0.045 * sin(PI * age), ink, white)
		var prev := Vector2.ZERO
		var normal := Vector2.ZERO
		var color := edge
		for i in range(21):
			var u := i / 20.0
			var a := lerpf(0.12, 2.50, u)
			var p := Vector2(0.12 + 0.25 * cos(a), side * sin(a) * 0.66) * spread
			var n := Vector2(0.66 * cos(a), side * 0.25 * sin(a)).normalized() * (sin(PI * u) * 0.042 * edge.a)
			var gold := edge.lerp(ink, u)
			if i > 0:
				_ribbon(prev, p, normal, n, color, gold)
				_ribbon(prev, p, normal * 0.30, n * 0.30, white, white)
			prev = p
			normal = n
			color = gold
		for i in range(3):
			var d := Vector2.from_angle(side * (0.17 + i * 0.39))
			var tip := d * (0.16 + spread * (1.35 - i * 0.23))
			var tail := tip - d * (0.68 - i * 0.11) * (1.0 - t)
			_stroke(tail, tip, 0.043 * edge.a, 0.0, ink, edge)
			_stroke(tail, tip, 0.015 * edge.a, 0.0, white, edge)
			_shard(tip + d * 0.12, d * 0.105, 0.027 * edge.a, edge, white)


func _draw_pose(motif: Motif, t: float) -> ArrayMesh:
	var spread := 1.0 - pow(1.0 - t, 3.0)
	var fade := 1.0 - smoothstep(0.36, 1.0, t)
	var ink := Color(INK[motif], fade * 0.9)
	var edge := Color(EDGE[motif], fade)
	var white := Color(1.0, 1.0, 1.0, fade)
	if motif == Motif.STEEL:
		_blade(t, ink, edge, white)
	elif motif == Motif.ARROW:
		_arrow_hit(t, ink, edge, white)
	elif motif == Motif.SHADOW:
		_shadow_blades(t, ink, edge, white)
	elif motif == Motif.SPORES:
		# Chaque bulle enfle puis se rompt à sa propre hauteur.
		for i in range(8):
			var age := fmod(t + i * 0.23, 1.0)
			var p := Vector2(sin(i * 4.2 + age) * spread * 0.82, 0.10 + age * (1.25 + 0.13 * (i % 4)))
			var r := (0.095 + 0.043 * (i % 3)) * sin(age * PI)
			for j in range(8):
				var u := Vector2.from_angle(j * TAU / 8.0)
				var v := Vector2.from_angle((j + 1) * TAU / 8.0)
				_stroke(p + u * r, p + v * r, r * 0.20, r * 0.16, ink, edge if j < 3 else ink)
			_shard(p + Vector2(-0.4, 0.42) * r, Vector2.RIGHT * r * 0.48, r * 0.19, white, edge)
	elif motif == Motif.CYCLONE:
		# Rubans en spirale, étroits au sol et plus ouverts au sommet.
		for i in range(3):
			var prev := Vector2.ZERO
			for j in range(25):
				var f := j / 24.0
				var a := i * TAU / 3.0 + f * 8.6 - t * TAU * 1.35
				var p := Vector2(cos(a) * (0.16 + 0.88 * f) * spread, 0.12 + f * (1.3 + spread) + sin(a) * 0.14)
				var width := (0.028 + 0.046 * f) * fade
				if j > 0:
					_stroke(prev, p, width, width * 0.74, ink, edge if sin(a) > 0.0 else ink)
				prev = p
	elif motif == Motif.SIGIL:
		# Six runes montent du sol autour du centre du glyphe.
		for i in range(6):
			var angle := i * TAU / 6.0 + t * 1.3
			var p := Vector2(cos(angle) * spread, 0.18 + sin(angle) * 0.16 + t * 0.43)
			var peak := p + Vector2.UP * (-0.52 * fade)
			for side: int in [-1, 1]:
				var mid := (p + peak) * 0.5 + Vector2.RIGHT * side * 0.085
				_stroke(p, mid, 0.009, 0.031, ink, edge)
				_stroke(mid, peak, 0.031, 0.008, edge, white)
			_shard(peak, Vector2(0, 0.085), 0.033, ink, white)
	elif motif == Motif.WATER:
		# Deux crêtes au point de contact puis des gouttes en trajectoire balistique.
		for side: int in [-1, 1]:
			var prev := Vector2.ZERO
			for i in range(1, 17):
				var u := i / 16.0
				var angle := u * 3.8 - 1.8
				var p := Vector2(side * (0.32 + 0.85 * u + 0.53 * cos(angle)), 1.0 + 0.85 * sin(angle))
				p *= Vector2(spread, spread * (1.0 - 0.65 * t * t))
				_stroke(prev, p, 0.12 * (1.0 - u) * fade, 0.08 * (1.0 - u) * fade, ink, edge)
				prev = p
			for i in range(6):
				var speed := Vector2(side * (0.62 + 0.34 * i), 4.9 + (i * 3 % 5) * 0.56)
				var drop := Vector2(0, 0.23) + speed * t - Vector2(0, 5.1 * t * t)
				var tangent := (speed - Vector2(0, 10.2 * t)).normalized()
				_shard(drop, tangent * 0.14, 0.047 * fade, edge, white)
	elif motif == Motif.WARD:
		# Deux arcs se referment autour du bouclier. Le centre reste libre.
		var center := Vector2(0.0, 1.09)
		for side: int in [-1, 1]:
			var prev := center + Vector2(0, -1.02)
			for i in range(1, 21):
				var u := i / 20.0
				var angle := PI * u * spread
				var p := center + Vector2(side * sin(angle) * 1.20, -cos(angle) * 1.02)
				_stroke(prev, p, 0.035 * fade, 0.047 * fade, ink, edge)
				if i % 5 == 0 and (i != 20 or side == 1):
					_shard(p, (p - center).normalized() * 0.17, 0.075 * fade, edge, white)
				prev = p
	elif motif == Motif.FROST:
		_frost(t, ink, edge, white)
	elif motif == Motif.LIGHT:
		_radiance(t, ink, edge, white)
	elif motif == Motif.LEAVES:
		# Deux courants montants de feuilles.
		for side: int in [-1, 1]:
			var prev := Vector2.ZERO
			for i in range(19):
				var f := i / 18.0
				var a := t * 5.3 + f * 3.9
				var p := Vector2(side * cos(a) * (0.8 + f * 0.48), 0.08 + t * 1.22 + f * 1.68 * spread + sin(a) * 0.23)
				if i > 0:
					_stroke(prev, p, 0.036 * sin(PI*f), 0.028 * sin(PI*f), ink, edge)
				if i % 4 == 2:
					var v := Vector2.from_angle(a + side) * 0.21
					_shard(p, v, 0.054, ink, edge)
				prev = p
	elif motif == Motif.FIRE:
		_fire(t, ink, edge, white)
	elif motif == Motif.STORM:
		_storm(t, ink, edge, white)
	elif motif == Motif.EARTH:
		var radius := 0.32 + spread * 2.05
		for i in range(36):
			if i % 9 == 0:
				continue
			var a := TAU * i / 36.0 + t
			var r := Vector2(radius, radius * 0.43)
			_stroke(Vector2.from_angle(a)*r, Vector2.from_angle(a+TAU/36.0)*r,
				0.052*fade, 0.043*fade, ink, edge)
		if motif == Motif.EARTH:
			_fault(t, ink, edge)
		for i in range(11):
			var d := Vector2.from_angle(0.12 + i * (PI - 0.24) / 10.0)
			var length := 1.6 + 0.33 * ((i * 7) % 4)
			var tip := d * length * spread
			tip.y = maxf(0.0, tip.y * 0.72 - t*t*1.7)
			_shard(tip, Vector2.from_angle(i + t*5) * 0.22, 0.14, ink, edge)
	return _mesh()


func _mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Deux langues par côté. Le pied s'éteint avant la pointe et laisse monter
## les braises. La courbe commune aux trois couches garde un liseré continu.
func _fire(t: float, ink: Color, edge: Color, white: Color) -> void:
	var red := Color("eb3322", ink.a)
	for side: int in [-1, 1]:
		for branch in range(2):
			var age := clampf((t - 0.095 * branch - 0.026 * side) * 1.12, 0.0, 1.0)
			var head := 1.0 - pow(1.0 - age, 4.0)
			var tail := smoothstep(0.20, 1.0, age)
			var prev := Vector2.ZERO
			var normal := Vector2.ZERO
			var color := edge
			var segments := (7 if t >= 0.70 else 9) - branch
			for i in range(segments + 1):
				var u := float(i) / segments
				var f := lerpf(tail, head, u)
				var phase := f * 7.6 - age * 3.4 + branch * 1.3 + side * 0.38
				var x := 0.38 + branch * 0.32 + f * (0.65 + 0.55 * branch) + sin(phase) * 0.30 * f
				var y := f * (2.24 - 0.93 * branch + 0.16 * side) + age * 0.52
				var p := Vector2(x * side, y)
				var slope := 0.65 + 0.55 * branch + 0.30 * (sin(phase) + 7.6 * f * cos(phase))
				var w := sin(u * PI) * (1.0 - 0.63 * u) * (0.32 - 0.12 * branch) * head * edge.a
				var n := Vector2(side * (2.24 - 0.93 * branch + 0.16 * side), -slope).normalized() * w
				var gold := edge.lerp(ink, u * u)
				if i > 0:
					_ribbon(prev, p, normal, n, red, red)
					_ribbon(prev - normal * 0.16, p - n * 0.16, normal * 0.69, n * 0.69, color, gold)
					_ribbon(prev - normal * 0.40, p - n * 0.40, normal * 0.21, n * 0.21, edge, edge)
				prev = p
				normal = n
				color = gold
		for i in range(5):
			var age := maxf(0.0, t - 0.045 * i)
			var speed := 0.72 + 0.32 * ((i * 3) % 5)
			var lift := 3.3 + 0.42 * ((i * 5 + side + 1) % 6)
			var p := Vector2(side * (0.47 + speed * age), age * (lift - 2.85 * age))
			var v := Vector2(side * speed, lift - 5.7 * age).normalized()
			_shard(p, v * 0.14, 0.046 * sin(PI * age), ink, white)


## L'éclair vertical du sort se prolonge au sol. Les sommets de chaque
## fourche restent fixes pendant le passage du front puis de sa traîne.
func _arc(path: PackedVector2Array, age: float, width: float, ink: Color, edge: Color, white: Color) -> void:
	var last := path.size() - 1
	var head := clampf(age * 3.8, 0.0, 1.0) * last
	var tail := smoothstep(0.28, 1.0, age) * last
	# Partager la bissectrice aux coudes pour éviter les trous dans le cœur blanc.
	var normal := (path[1] - path[0]).normalized().orthogonal()
	for j in range(last):
		var before := normal
		normal = (path[j + 1] - path[j]).normalized().orthogonal()
		if j + 1 < last:
			var after := (path[j + 2] - path[j + 1]).normalized().orthogonal()
			var bisector := (normal + after).normalized()
			normal = bisector / maxf(0.5, normal.dot(bisector))
		var start := clampf(tail - j, 0.0, 1.0)
		var end := clampf(head - j, 0.0, 1.0)
		if end <= start:
			continue
		var a := path[j].lerp(path[j + 1], start)
		var b := path[j].lerp(path[j + 1], end)
		var na := before.lerp(normal, start) * width * (1.0 - (j + start) / last * 0.82) * edge.a
		var nb := before.lerp(normal, end) * width * (1.0 - (j + end) / last * 0.82) * edge.a
		_ribbon(a, b, na, nb, ink, ink)
		_ribbon(a, b, na * 0.61, nb * 0.61, edge, edge)
		_ribbon(a, b, na * 0.27, nb * 0.27, white, white)


func _storm(t: float, ink: Color, edge: Color, white: Color) -> void:
	for side: int in [-1, 1]:
		var d := Vector2(side, 1.0 + 0.14 * side)
		var age := t - 0.018 * side
		var knee := Vector2(0.92, 0.32) * d
		var fork := Vector2(1.32, 1.04) * d
		_arc(PackedVector2Array([Vector2.ZERO, Vector2(0.51, 0.08) * d, knee,
			Vector2(0.82, 0.67) * d, fork, Vector2(1.14, 1.27) * d, Vector2(1.69, 1.96) * d]),
			age, 0.105, ink, edge, white)
		_arc(PackedVector2Array([knee, Vector2(1.39, 0.15) * d, Vector2(1.63, 0.29) * d,
			Vector2(1.95, 0.19) * d, Vector2(2.42, 0.42) * d]), age - 0.088, 0.061, ink, edge, white)
		_arc(PackedVector2Array([fork, Vector2(1.71, 1.16) * d, Vector2(1.83, 1.05) * d,
			Vector2(2.24, 1.42) * d]), age - 0.176, 0.050, ink, edge, white)
		_arc(PackedVector2Array([Vector2.ZERO, Vector2(0.42, -0.29) * d, Vector2(0.78, -0.24) * d,
			Vector2(1.12, -0.52) * d, Vector2(1.92, -0.63) * d]), age - 0.07, 0.066, ink, edge, white)
		for i in range(5):
			var dir := Vector2.from_angle(0.12 + i * 0.24) * d
			var p := dir * (0.28 + 0.19 * (i % 3) + t * 1.84)
			_shard(p, dir * 0.135, 0.038 * edge.a * smoothstep(0.04, 0.27, t), edge, white)


## Le gel file au sol avant la poussée des cristaux. L’axe de la cible reste libre.
func _frost(t: float, ink: Color, edge: Color, white: Color) -> void:
	var spread := 1.0 - pow(1.0 - t, 5.0)
	var cold := Color("3368dd", ink.a)
	for i in range(8):
		var angle := TAU * i / 8.0 + 0.18
		var axis := Vector2.from_angle(angle)
		var reach := (1.55 + 0.24 * (i % 3)) * spread
		var knee := (axis * reach * 0.54 + axis.orthogonal() * 0.14) * Vector2(1.0, 0.39)
		var tip := axis * Vector2(reach, reach * 0.39)
		_stroke(knee * t, knee, 0.008, 0.034, ink, edge)
		_stroke(knee, tip, 0.034, 0.0, edge, ink)
		_stroke(knee, knee + Vector2.from_angle(angle + 0.64) * Vector2(0.52, 0.19) * spread, 0.017, 0.0, white, ink)
	for side: int in [-1, 1]:
		for i in range(3):
			var age := clampf((t - 0.048 * i - (0.035 if side < 0 else 0.0)) * 1.24, 0.0, 1.0)
			if age <= 0.0:
				continue
			var rise := 1.0 - pow(1.0 - age, 4.0)
			var cut := smoothstep(0.33, 1.0, age)
			var base := Vector2(side * (0.57 + 0.32 * i), 0.05 - 0.09 * i)
			var axis := Vector2(side * (0.26 + 0.21 * i), 1.0 - 0.30 * i).normalized()
			var normal := axis.orthogonal()
			var length := (1.75 - 0.35 * i) * rise
			var tip := base + axis * length
			var foot := base + axis * length * cut
			var ridge := foot.lerp(tip, 0.70)
			var w := normal * (0.13 - 0.016 * i) * rise * (1.0 - cut)
			# Deux faces de valeurs distinctes et un trait blanc sur la crête.
			for facet: int in [-1, 1]:
				var shoulder := ridge + w * facet
				for point: Vector2 in [foot, shoulder, ridge, ridge, shoulder, tip]:
					_points.append(Vector3(point.x, point.y, 0.0))
				var tone := cold if facet == side else ink
				var lit := ink if facet == side else white
				_colors.append_array(PackedColorArray([tone, tone, lit, lit, tone, edge]))
			_stroke(ridge, tip, 0.017 * (1.0 - cut), 0.0, white, edge)
			var chip := tip + axis * age * 0.65 + normal * side * 0.12
			_shard(chip, axis * 0.16, 0.045 * rise, ink, white)


## Deux filaments s’élèvent depuis les appuis. Les étincelles apparaissent
## à des instants distincts et évitent le centre du visage.
func _radiance(t: float, ink: Color, edge: Color, white: Color) -> void:
	var lift := 1.0 - pow(1.0 - t, 2.0)
	for side: int in [-1, 1]:
		for layer in range(2):
			var prev := Vector2.ZERO
			var width := 0.0
			var last_color := ink
			for i in range(21):
				var u := i / 20.0
				var phase := u * 4.1 + t * 2.4 + layer * PI + 0.2 * side
				var x := 0.91 + 0.27 * cos(phase) - 0.23 * lift
				var y := 1.54 * t * t + u * (0.32 + 1.64 * lift) + 0.10 * sin(phase)
				var point := Vector2(side * x, y)
				var size := (0.061 - layer * 0.029) * sin(PI * u)
				var color := ink.lerp(edge, smoothstep(0.15, 0.97, u))
				if i > 0:
					# Le mouvement monte toujours. Chaque coupe horizontale est
					# commune à deux segments, même au creux du ruban.
					var a := Vector2(width, 0)
					var b := Vector2(size, 0)
					for vertex: Vector2 in [prev + a, prev - a, point + b, point + b, prev - a, point - b]:
						_points.append(Vector3(vertex.x, vertex.y, 0.0))
					_colors.append_array(PackedColorArray([last_color, last_color, color, color, last_color, color]))
				prev = point
				width = size
				last_color = color
		for i in range(4):
			var age := clampf((t - i * 0.092 - (0.06 if side < 0 else 0.0)) * 1.55, 0.0, 1.0)
			var pulse := sin(PI * age)
			if pulse < 0.001:
				continue
			var p := Vector2(side * (0.69 + 0.47 * (i % 2) + 0.15 * sin(age * PI)), 0.14 + 0.43 * i + age)
			_shard(p, Vector2(0.15, 0.0) * pulse, 0.033 * pulse, edge, white)
			_shard(p, Vector2(0.0, 0.23) * pulse, 0.048 * pulse, edge, white)


## La faille s’ouvre sous les débris. Chaque pan de roche attend que l’onde
## atteigne son pied avant de sortir, puis retombe sur sa propre empreinte.
func _fault(t: float, ink: Color, edge: Color) -> void:
	var basalt := Color("5b3442", edge.a)
	var clay := Color("ac5032", edge.a)
	for side: int in [-1, 1]:
		var last := Vector2.ZERO
		for i in range(4):
			var age := clampf((t - i * 0.083 - 0.02 * side) * 1.65, 0.0, 1.0)
			var foot := Vector2(side * (0.50 + i * 0.45), 0.09 - 0.28 * (i % 2))
			var tip := last.lerp(foot, smoothstep(0.0, 0.18, age))
			_stroke(last, tip, 0.067, 0.047, basalt, clay)
			_stroke(last, tip, 0.026, 0.012, ink, edge)
			last = foot
			var rise := smoothstep(0.09, 0.46, age) * (1.0 - smoothstep(0.47, 1.0, age))
			if rise <= 0.0:
				continue
			var height: float = [0.39, 1.15, 0.83, 0.46][i]
			var peak := foot + Vector2(side * (0.08 + i * 0.071), height + side * 0.073) * rise
			var base := Vector2(side * 0.235, 0.0)
			var top := Vector2(side * 0.15, (0.105 if i % 2 == 0 else -0.097) * rise)
			_ribbon(foot - base * 0.45, peak - top * 0.45, base * 0.55, top * 0.55, clay, ink)
			_ribbon(foot + base * 0.55, peak + top * 0.55, base * 0.45, top * 0.45, basalt, clay)
			_ribbon(peak, peak + Vector2(0, 0.15 * rise), top, top * 0.59, edge, ink)
			_stroke(peak - top, peak + top, 0.026 * rise, 0.009 * rise, edge, edge)
			_stroke(foot + base * 0.10, peak + top * 0.10, 0.0, 0.022 * rise, ink, edge)


## Deux croissants décalés, tranchant clair et dos violet. La pointe entraîne
## la courbe, puis le talon la rattrape. La silhouette reste ouverte au centre.
func _shadow_blades(t: float, ink: Color, edge: Color, white: Color) -> void:
	var dark := Color("35164f", edge.a)
	for side: int in [-1, 1]:
		var age := clampf((t - (0.076 if side < 0 else 0.0)) * 1.09, 0.0, 1.0)
		var head := smoothstep(-0.15, 0.57, age)
		var tail := smoothstep(0.17, 1.0, age)
		var radius := 1.76 - 0.88 * smoothstep(0.05, 0.73, age)
		var prev := Vector2.ZERO
		var normal := Vector2.ZERO
		var color := ink
		var segments := 11 if t >= 0.70 else 16
		for i in range(segments + 1):
			var u := float(i) / segments
			var a := lerpf(-1.11, 1.14, lerpf(tail, head, u))
			var p := Vector2(side * (0.20 + radius * cos(a)), 0.86 + side * 1.46 * sin(a))
			var n := Vector2(1.46 * cos(a), radius * sin(a)).normalized() * side
			n *= sin(PI * u) * (0.23 - 0.14 * u) * smoothstep(0.0, 0.30, head - tail)
			var glow := ink.lerp(edge, u)
			if i > 0:
				_ribbon(prev, p, normal, n, dark, dark)
				_ribbon(prev - normal * 0.30, p - n * 0.30, normal * 0.66, n * 0.66, color, glow)
				_ribbon(prev - normal * 0.83, p - n * 0.83, normal * 0.13, n * 0.13, white, white)
			prev = p
			normal = n
			color = glow
		for i in range(6):
			var drift := clampf((age - i * 0.071) * 1.62, 0.0, 1.0)
			var a := -1.02 + i * 0.34 + 0.39 * drift
			var p := Vector2(side * (0.26 + cos(a) * (radius + 0.55 * drift)), 0.86 + side * 1.61 * sin(a))
			_shard(p, Vector2.from_angle(a).orthogonal() * side * 0.17, 0.054 * sin(PI * drift), ink, edge)
