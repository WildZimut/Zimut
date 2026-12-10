class_name Adv3DAmbient
extends Node3D
## Adv3DAmbient.gd — Particules d'ambiance des deux modes Aventure (V498).
##
## Même vocabulaire que SceneryAmbient (le plateau tactique), transposé en volume : feuilles et
## lucioles en forêt, cristaux, bulles, vent, braises, brume, poussière, neige, sable. Chaque
## particule est un quad doux toujours tourné vers la caméra : elle flotte, oscille et scintille
## dans une colonne d'air posée sur l'île. Purement décoratif, construit en code (aucun asset).
##
## En qualité Économie, les particules sont deux fois moins nombreuses.

const SPAN_Y := 9.0                     # hauteur de la colonne d'air (m)
const Y_MIN := 0.45                     # les particules ne descendent pas sous le sol
const PART_FULL := 26                   # particules en qualité normale
const PART_LOW := 12                    # en qualité Économie
const FIREFLY_FULL := 9
const FIREFLY_LOW := 4
const DOT_PX := 32                      # côté de la pastille douce générée
const FIREFLY := Color(1.0, 0.94, 0.52)         # luciole de forêt
const FIREFLY_BRUME := Color(0.45, 1.0, 0.85)   # feu follet des Brumes
const KINDS := {
	"leaves": {"color": Color(0.58, 0.78, 0.40, 0.62), "size": 0.24, "vx": 0.22, "vy": -0.55, "sway": 0.55, "twinkle": 0.18},
	"snow": {"color": Color(0.96, 0.98, 1.0, 0.85), "size": 0.11, "vx": 0.12, "vy": -1.10, "sway": 0.30, "twinkle": 0.0},
	"sand": {"color": Color(0.95, 0.82, 0.55, 0.55), "size": 0.10, "vx": 1.30, "vy": -0.10, "sway": 0.35, "twinkle": 0.10},
	"ember": {"color": Color(1.0, 0.62, 0.22, 0.85), "size": 0.10, "vx": 0.15, "vy": 1.20, "sway": 0.45, "twinkle": 0.55},
	"sparkle": {"color": Color(0.80, 0.72, 1.0, 0.80), "size": 0.12, "vx": 0.0, "vy": 0.45, "sway": 0.40, "twinkle": 0.65},
	"bubble": {"color": Color(0.82, 0.98, 1.0, 0.60), "size": 0.14, "vx": 0.0, "vy": 0.85, "sway": 0.35, "twinkle": 0.20},
	"motes": {"color": Color(0.82, 0.62, 1.0, 0.70), "size": 0.11, "vx": 0.10, "vy": 0.30, "sway": 0.50, "twinkle": 0.55},
	"wind": {"color": Color(1.0, 1.0, 1.0, 0.28), "size": 0.16, "vx": 2.60, "vy": 0.0, "sway": 0.20, "twinkle": 0.0},
	"fog": {"color": Color(0.86, 1.0, 0.95, 0.10), "size": 0.95, "vx": 0.35, "vy": -0.05, "sway": 0.10, "twinkle": 0.0},
}

static var _dot_tex: ImageTexture = null

var _parts: Array[Dictionary] = []
var _span: Vector2 = Vector2(30.0, 30.0)
var _t: float = 0.0
var _quad_main: QuadMesh = null
var _quad_firefly: QuadMesh = null


## Construit l'ambiance d'une zone : [size] en cases, graine stable par zone.
static func build(size: Vector2i, seed_v: int, biome: String) -> Adv3DAmbient:
	var a := Adv3DAmbient.new()
	a.name = "Ambiance"
	a._setup(size, seed_v, biome)
	return a


## Famille de particules d'un biome (même vocabulaire que le plateau tactique).
static func kind_for(biome: String) -> String:
	var k: String = Nations.ambient(biome)
	if k != "" and KINDS.has(k):
		return k
	match biome:
		"Montagne":
			return "snow"
		"Désert":
			return "sand"
		"Donjon":
			return "ember"
	return "leaves"


## Nombre de particules effectivement construites (tests et diagnostic).
func count() -> int:
	return _parts.size()


func _setup(size: Vector2i, seed_v: int, biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 5471
	_span = Vector2(maxf(9.0, float(maxi(size.x, 1)) * Adv3DWorld.CELL),
		maxf(9.0, float(maxi(size.y, 1)) * Adv3DWorld.CELL))
	var kind: String = kind_for(biome)
	var info: Dictionary = KINDS[kind]
	_quad_main = _quad(float(info["size"]))
	_quad_firefly = _quad(0.085)
	var low: bool = GfxQuality.low()
	var density: float = clampf(GfxQuality.density(), 0.35, 1.0)
	var n: int = maxi(8, roundi(float(PART_LOW if low else PART_FULL) * density))
	for i: int in range(n):
		_add(_quad_main, info, rng, false)
	if kind == "leaves" or kind == "fog":
		var tint: Color = FIREFLY_BRUME if biome == "Brumes" else FIREFLY
		var firefly: Dictionary = {"color": Color(tint.r * 1.7, tint.g * 1.7, tint.b * 1.7, 0.95), "size": 0.085,
			"vx": 0.0, "vy": 0.0, "sway": 0.0, "twinkle": 0.0}
		var nf: int = maxi(3, roundi(float(FIREFLY_LOW if low else FIREFLY_FULL) * density))
		for i: int in range(nf):
			_add(_quad_firefly, firefly, rng, true)
	set_process(true)


func _quad(s: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(s, s)
	return q


## Pose une particule à une hauteur tirée au sort (lucioles : près du sol).
func _add(qmesh: QuadMesh, info: Dictionary, rng: RandomNumberGenerator, firefly: bool) -> void:
	var y: float = rng.randf_range(Y_MIN + 0.4, Y_MIN + 3.4) if firefly else rng.randf_range(Y_MIN, Y_MIN + SPAN_Y)
	var pos := Vector3(rng.randf_range(0.0, _span.x), y, rng.randf_range(0.0, _span.y))
	var col: Color = info["color"]
	var mi := MeshInstance3D.new()
	mi.mesh = qmesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.albedo_texture = _dot_texture()
	mat.albedo_color = col
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_parts.append({"mi": mi, "pos": pos, "alpha": col.a, "vx": float(info["vx"]), "vy": float(info["vy"]),
		"sway": float(info["sway"]), "twinkle": float(info["twinkle"]), "ph": rng.randf() * TAU, "firefly": firefly})


func _process(delta: float) -> void:
	_t += delta
	var top: float = Y_MIN + SPAN_Y
	for p: Dictionary in _parts:
		var mi: MeshInstance3D = p["mi"]
		var pos: Vector3 = p["pos"]
		var ph: float = p["ph"]
		var mat: StandardMaterial3D = mi.material_override
		if bool(p["firefly"]):
			mi.position = pos + Vector3(sin(_t * 0.7 + ph) * 0.55, sin(_t * 1.1 + ph) * 0.30, cos(_t * 0.5 + ph * 1.3) * 0.45)
			var blink: float = 0.30 + 0.70 * pow(maxf(0.0, sin(_t * 1.5 + ph)), 2.0)
			mat.albedo_color.a = blink
			continue
		pos.y += float(p["vy"]) * delta
		pos.x += (float(p["vx"]) + sin(_t * 0.9 + ph) * float(p["sway"])) * delta
		pos.z += cos(_t * 0.7 + ph * 1.7) * float(p["sway"]) * 0.6 * delta
		if pos.y < Y_MIN:
			pos.y = top
		elif pos.y > top:
			pos.y = Y_MIN
		if pos.x < -1.0:
			pos.x = _span.x + 1.0
		elif pos.x > _span.x + 1.0:
			pos.x = -1.0
		if pos.z < -1.0:
			pos.z = _span.y + 1.0
		elif pos.z > _span.y + 1.0:
			pos.z = -1.0
		p["pos"] = pos
		mi.position = pos
		var tw: float = float(p["twinkle"])
		if tw > 0.0:
			mat.albedo_color.a = float(p["alpha"]) * maxf(0.15, 1.0 - tw * (0.5 + 0.5 * sin(_t * 2.3 + ph)))


## Pastille douce (dégradé radial) partagée par toutes les particules : des points ronds,
## pas des carrés, et un halo qui se fond dans le décor.
static func _dot_texture() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var img := Image.create(DOT_PX, DOT_PX, false, Image.FORMAT_RGBA8)
	var half: float = float(DOT_PX) * 0.5
	for y: int in range(DOT_PX):
		for x: int in range(DOT_PX):
			var d: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	img.generate_mipmaps()
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex
