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

var _points := PackedVector3Array()
var _colors := PackedColorArray()


static func play_2d(parent: Node2D, at: Vector2, motif: Motif, pixels: float) -> void:
	if GfxQuality.low() or not parent.is_inside_tree():
		return
	var node := MeshInstance2D.new()
	node.position = at
	node.scale = Vector2(pixels, -pixels)
	parent.add_child(node)
	_animate(node, motif)


static func play_iso(parent: Node3D, at: Vector3, motif: Motif) -> void:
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
	_animate(node, motif)


static func _animate(node: Node, motif: Motif) -> void:
	node.name = "SpellAccent"
	node.set("mesh", pose(motif, 0))
	var duration := 0.34 if motif in [Motif.STEEL, Motif.SHADOW, Motif.ARROW] else 0.52
	var tw := node.create_tween()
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
	for v: Vector2 in [a+n*wa, a-n*wa, b+n*wb, b+n*wb, a-n*wa, b-n*wb]:
		_points.append(Vector3(v.x, v.y, 0.0))
	_colors.append_array(PackedColorArray([ca, ca, cb, cb, ca, cb]))


func _shard(p: Vector2, axis: Vector2, width: float, ink: Color, edge: Color) -> void:
	_stroke(p - axis, p, 0.0, width, ink, edge)
	_stroke(p, p + axis * 0.55, width, 0.0, edge, ink)


func _draw_pose(motif: Motif, t: float) -> ArrayMesh:
	var spread := 1.0 - pow(1.0 - t, 3.0)
	var fade := 1.0 - smoothstep(0.36, 1.0, t)
	var ink := Color(INK[motif], fade * 0.9)
	var edge := Color(EDGE[motif], fade)
	var white := Color(1.0, 1.0, 1.0, fade)
	if motif in [Motif.STEEL, Motif.SHADOW, Motif.ARROW]:
		# La lame traverse la cible, puis se dissipe par la pointe.
		for side: int in [-1, 1]:
			var angle := 0.67 * side if motif != Motif.ARROW else 0.22 * side
			var axis := Vector2.from_angle(angle)
			var p := Vector2(0, 0.86) + axis * (spread - 0.52)
			_shard(p, axis * (1.45 - t), 0.094 * fade, ink, white)
			for i in range(4):
				var d := Vector2.from_angle(angle + (i - 1.5) * 0.29)
				_shard(p + d * spread * (0.65 + 0.15 * i), d * 0.21, 0.036, ink, edge)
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
	elif motif in [Motif.LIGHT, Motif.LEAVES]:
		# Deux courants montants de feuilles ou d'étoiles à quatre branches.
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
					if motif == Motif.LIGHT:
						_shard(p, Vector2(0.14, 0), 0.031, edge, white)
						v = Vector2(0, 0.21)
					_shard(p, v, 0.054, ink, white if motif == Motif.LIGHT else edge)
				prev = p
	else:
		# Front d'onde brisé autour des pieds, puis éventail propre à l'élément.
		var radius := 0.32 + spread * (2.05 if motif == Motif.EARTH else 1.72)
		for i in range(36):
			if i % 9 == 0:
				continue
			var a := TAU * i / 36.0 + t
			var r := Vector2(radius, radius * 0.43)
			_stroke(Vector2.from_angle(a)*r, Vector2.from_angle(a+TAU/36.0)*r,
				0.052*fade, 0.043*fade, ink, edge)
		for i in range(11):
			var d := Vector2.from_angle(0.12 + i * (PI - 0.24) / 10.0)
			var length := 1.6 + 0.33 * ((i * 7) % 4)
			var tip := d * length * spread
			match motif:
				Motif.STORM:
					var prev := Vector2(0, 0.35)
					for k in range(1, 5):
						var p := tip * (k * 0.25) + d.orthogonal() * sin(i*8 + k*11 + floor(t*7)) * 0.24
						_stroke(prev, p, 0.044, 0.021, ink, edge)
						_stroke(prev, p, 0.017, 0.006, white, edge)
						prev = p
				Motif.FIRE:
					# Langues de feu courbes, puis braises détachées en fin de course.
					var prev := tip * t
					for k in range(1, 6):
						var f := k / 5.0
						var bend := d.orthogonal() * sin(f * PI) * (0.19 + t * 0.2)
						var p := tip * lerpf(t, 1.0, f) + bend + Vector2(0, f * t)
						var w := 0.105 * fade
						_stroke(prev, p, w * sin((f-0.2)*PI), w * sin(f*PI), ink, edge)
						prev = p
					_shard(prev + d * t, d * 0.1, 0.038, ink, white)
				Motif.FROST:
					_shard(tip, d * 0.58, 0.12 * fade, ink, white)
				Motif.EARTH:
					tip.y = maxf(0.0, tip.y * 0.72 - t*t*1.7)
					_shard(tip, Vector2.from_angle(i + t*5) * 0.22, 0.14, ink, edge)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
