class_name AdvIsoProcActor
extends Node3D
## AdvIsoProcActor.gd — ESSAI (déc. 2026) : personnages construits entièrement par le code, sans modèle ni image.
##
## Pour comparer avec les modèles peints (assets/heroes3d) : un nain « Tank » (armure, barbe, hache double,
## bouclier) et un golem de pierre (rochers empilés, cœur de cristal). Formes simples (sphères, capsules,
## cylindres, tores, lames extrudées), ombrage « toon » à trois tons, liseré lumineux et contour encré ;
## animation procédurale (respiration, balancement, frappe). Non branché au jeu : sert aux captures d'essai.

const TOON := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0);
uniform vec3 light_dir = vec3(0.45, 0.85, 0.55);
uniform float rim = 0.22;
uniform float emission = 0.0;
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(n, normalize(light_dir));
	float s = d > 0.45 ? 1.0 : (d > 0.0 ? 0.80 : 0.60);
	vec3 c = albedo.rgb * texture(tex, UV * uv_scale).rgb;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c * s + rim * r * vec3(1.0, 0.95, 0.85), c * 1.4, emission);
}
"""

const OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform float width = 0.014;
uniform vec4 ink : source_color = vec4(0.09, 0.07, 0.07, 1.0);
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = ink.rgb; }
"""

static var _toon: Shader = null
static var _outline: Shader = null

var _parts: Dictionary = {}           # nom -> Node3D (pivots animés)
var _kind: String = ""
var _t: float = 0.0
var attack_pose: float = 0.0          # 0 = repos, 1 = hache levée (capture)


static func mat(c: Color, tex: Texture2D = null, uv: Vector2 = Vector2.ONE, outline: float = 0.014, emission: float = 0.0) -> ShaderMaterial:
	if _toon == null:
		_toon = Shader.new()
		_toon.code = TOON
		_outline = Shader.new()
		_outline.code = OUTLINE
	var m := ShaderMaterial.new()
	m.shader = _toon
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("emission", emission)
	if tex != null:
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("uv_scale", uv)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	return m


static func _mi(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sph(r: float, seg: int = 20) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c


static func _cyl(rt: float, rb: float, h: float, seg: int = 18) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _tor(ri: float, ro: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 24
	t.ring_segments = 10
	return t


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


## Lame plate extrudée (contour 2D dans le plan XY, épaisseur en Z).
static func _blade(pts: PackedVector2Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	for side: float in [-1.0, 1.0]:
		st.set_normal(Vector3(0, 0, side))
		for i: int in range(0, tri.size(), 3):
			var idx: Array = [tri[i], tri[i + 1], tri[i + 2]] if side > 0.0 else [tri[i], tri[i + 2], tri[i + 1]]
			for k: int in idx:
				st.set_uv(pts[k] * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(pts[k].x, pts[k].y, side * thick * 0.5))
	for i2: int in range(pts.size()):
		var a: Vector2 = pts[i2]
		var b: Vector2 = pts[(i2 + 1) % pts.size()]
		var n2: Vector2 = (b - a).orthogonal().normalized()
		st.set_normal(Vector3(-n2.x, -n2.y, 0))
		for v: Vector3 in [Vector3(a.x, a.y, -thick * 0.5), Vector3(b.x, b.y, -thick * 0.5), Vector3(b.x, b.y, thick * 0.5),
				Vector3(a.x, a.y, -thick * 0.5), Vector3(b.x, b.y, thick * 0.5), Vector3(a.x, a.y, thick * 0.5)]:
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(v)
	return st.commit()


# ── Le Tank (nain en armure) ─────────────────────────────────────────────────────────────────────────────

static func tank() -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a.name = "TankProcedural"
	a._kind = "tank"
	a.scale = Vector3(0.8, 0.8, 0.8)
	var armor: Color = Color(0.27, 0.43, 0.46)
	var armor_d: Color = Color(0.19, 0.31, 0.34)
	var gold: Color = Color(0.86, 0.66, 0.30)
	var leather: Color = Color(0.40, 0.25, 0.14)
	var skin: Color = Color(0.96, 0.70, 0.56)
	var beard: Color = Color(0.95, 0.94, 0.92)
	var fur: Color = Color(0.48, 0.38, 0.30)
	var steel: Color = Color(0.70, 0.72, 0.76)
	var gem: Color = Color(0.35, 0.85, 0.85)
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	# jambes et bottes
	for s: float in [-1.0, 1.0]:
		_mi(body, _cap(0.13, 0.42), mat(armor_d), Vector3(s * 0.17, 0.33, 0.0))
		_mi(body, _sph(0.17), mat(armor), Vector3(s * 0.19, 0.11, 0.05), Vector3.ZERO, Vector3(1.0, 0.65, 1.35))
		_mi(body, _tor(0.12, 0.17), mat(gold, null, Vector2.ONE, 0.008), Vector3(s * 0.18, 0.2, 0.03), Vector3.ZERO, Vector3(1, 0.6, 1.2))
	# torse : cuirasse ronde, ceinture, boucle
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.82, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	_mi(torso, _sph(0.42), mat(armor), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.05, 0.95, 0.85))
	_mi(torso, _sph(0.3), mat(armor_d), Vector3(0, -0.22, 0.05), Vector3.ZERO, Vector3(1.25, 0.55, 1.0))
	_mi(torso, _tor(0.37, 0.43), mat(leather, null, Vector2.ONE, 0.008), Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(1.02, 1.2, 0.88))
	_mi(torso, _cyl(0.1, 0.1, 0.05, 16), mat(gold), Vector3(0, -0.2, 0.37), Vector3(PI * 0.5, 0, 0))
	_mi(torso, _tor(0.02, 0.06), mat(gold, null, Vector2.ONE, 0.0), Vector3(0, 0.12, 0.33), Vector3(PI * 0.5, 0, 0))
	# col de fourrure et épaulières
	_mi(torso, _tor(0.16, 0.34), mat(fur, null, Vector2.ONE, 0.01), Vector3(0, 0.34, 0), Vector3(0.1, 0, 0), Vector3(1.0, 1.6, 0.9))
	for s2: float in [-1.0, 1.0]:
		var sh := _mi(torso, _sph(0.22), mat(armor), Vector3(s2 * 0.42, 0.2, 0), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
		_mi(sh, _tor(0.19, 0.23), mat(gold, null, Vector2.ONE, 0.006), Vector3(0, -0.06, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
	# tête : visage, nez, yeux, sourcils, oreilles, cheveux en arrière, grande barbe
	var head := Node3D.new()
	head.position = Vector3(0, 0.62, 0.02)
	torso.add_child(head)
	a._parts["head"] = head
	_mi(head, _sph(0.27), mat(skin), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.05, 0.95))
	_mi(head, _sph(0.075), mat(skin.darkened(0.08)), Vector3(0, -0.02, 0.27), Vector3.ZERO, Vector3(1.0, 0.85, 1.1))
	for s3: float in [-1.0, 1.0]:
		_mi(head, _sph(0.055, 12), mat(Color(0.97, 0.97, 0.97), null, Vector2.ONE, 0.006), Vector3(s3 * 0.1, 0.06, 0.225), Vector3.ZERO, Vector3(1.0, 0.75, 0.5))
		_mi(head, _sph(0.03, 10), mat(Color(0.25, 0.5, 0.6), null, Vector2.ONE, 0.0), Vector3(s3 * 0.095, 0.055, 0.25), Vector3.ZERO, Vector3(1, 1, 0.5))
		_mi(head, _box(Vector3(0.15, 0.045, 0.06)), mat(beard, null, Vector2.ONE, 0.006), Vector3(s3 * 0.1, 0.12, 0.23), Vector3(0, 0, s3 * 0.4))
		_mi(head, _sph(0.06, 10), mat(skin), Vector3(s3 * 0.26, 0.02, -0.02), Vector3.ZERO, Vector3(0.6, 1.0, 0.8))
	var hair: ShaderMaterial = mat(beard, null, Vector2.ONE, 0.01)
	for k: int in range(5):
		var x: float = -0.16 + 0.08 * float(k)
		_mi(head, _cyl(0.0, 0.075, 0.42, 10), hair, Vector3(x, 0.2, -0.08), Vector3(-1.2, 0, x * 0.6))
	_mi(head, _sph(0.24), hair, Vector3(0, 0.1, -0.07), Vector3.ZERO, Vector3(1.05, 0.8, 1.0))
	_mi(head, _sph(0.2), mat(beard), Vector3(0, -0.2, 0.17), Vector3.ZERO, Vector3(1.1, 1.0, 0.8))
	_mi(head, _cyl(0.2, 0.02, 0.7, 12), mat(beard), Vector3(0, -0.45, 0.3), Vector3(0.18, 0, 0), Vector3(1.0, 1.0, 0.55))
	for s4: float in [-1.0, 1.0]:
		_mi(head, _sph(0.09, 10), mat(beard), Vector3(s4 * 0.09, -0.08, 0.27), Vector3.ZERO, Vector3(1.3, 0.6, 0.8))    # moustache
	# bras droit + hache double
	var arm_r := Node3D.new()
	arm_r.position = Vector3(-0.52, 0.14, 0)
	torso.add_child(arm_r)
	a._parts["arm_r"] = arm_r
	_mi(arm_r, _cap(0.1, 0.42), mat(armor_d), Vector3(-0.05, -0.15, 0.05), Vector3(0.3, 0, -0.3))
	_mi(arm_r, _sph(0.11), mat(leather), Vector3(-0.12, -0.36, 0.18))
	var axe := Node3D.new()
	axe.position = Vector3(-0.12, -0.36, 0.18)
	axe.rotation = Vector3(-0.15, 0.6, 0.45)
	arm_r.add_child(axe)
	_mi(axe, _cyl(0.035, 0.035, 1.05, 10), mat(leather.darkened(0.1)), Vector3(0, 0.3, 0))
	_mi(axe, _cyl(0.05, 0.05, 0.08, 10), mat(steel), Vector3(0, -0.22, 0))
	var bl: PackedVector2Array = PackedVector2Array([Vector2(0.05, 0.08), Vector2(0.22, 0.2), Vector2(0.36, 0.25), Vector2(0.33, 0.0),
		Vector2(0.36, -0.25), Vector2(0.22, -0.2), Vector2(0.05, -0.08)])
	for s5: float in [-1.0, 1.0]:
		var bm := _mi(axe, _blade(bl, 0.05), mat(steel, null, Vector2.ONE, 0.01), Vector3(0, 0.72, 0), Vector3(0, 0 if s5 > 0 else PI, 0))
		bm.name = "Lame"
		_mi(axe, _sph(0.04, 10), mat(gem, null, Vector2.ONE, 0.006, 0.6), Vector3(s5 * 0.16, 0.72, 0.03), Vector3.ZERO, Vector3(1, 1.3, 0.6))
	_mi(axe, _box(Vector3(0.14, 0.2, 0.08)), mat(steel.darkened(0.15)), Vector3(0, 0.72, 0))
	a._parts["axe"] = axe
	# bras gauche + bouclier rond
	var arm_l := Node3D.new()
	arm_l.position = Vector3(0.5, 0.12, 0)
	torso.add_child(arm_l)
	a._parts["arm_l"] = arm_l
	_mi(arm_l, _cap(0.1, 0.42), mat(armor_d), Vector3(0.05, -0.15, 0.08), Vector3(0.4, 0, 0.3))
	_mi(arm_l, _sph(0.11), mat(leather), Vector3(0.1, -0.33, 0.22))
	var shield := Node3D.new()
	shield.position = Vector3(0.14, -0.33, 0.34)
	shield.rotation = Vector3(0.15, 0.55, 0.0)
	arm_l.add_child(shield)
	_mi(shield, _cyl(0.38, 0.38, 0.07, 28), mat(armor), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	_mi(shield, _tor(0.34, 0.4), mat(gold, null, Vector2.ONE, 0.008), Vector3(0, 0, 0.01), Vector3(PI * 0.5, 0, 0), Vector3(1, 0.5, 1))
	_mi(shield, _sph(0.11), mat(steel), Vector3(0, 0, 0.04), Vector3.ZERO, Vector3(1, 1, 0.55))
	_mi(shield, _sph(0.035, 10), mat(gem, null, Vector2.ONE, 0.006, 0.6), Vector3(0, 0, 0.1))
	return a


# ── Le golem de pierre ───────────────────────────────────────────────────────────────────────────────────

static func golem(stone: Color = Color(0.52, 0.5, 0.46), moss: Color = Color(0.35, 0.55, 0.25), core: Color = Color(0.4, 0.95, 0.8)) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a.name = "GolemProcedural"
	a._kind = "golem"
	a.scale = Vector3(0.72, 0.72, 0.72)
	var rock: Texture2D = AdvIsoDecor.rock_tex(stone, moss, 71)
	var rm: ShaderMaterial = mat(Color(1, 1, 1), rock, Vector2(2, 2), 0.018)
	var rm_d: ShaderMaterial = mat(Color(0.8, 0.8, 0.8), rock, Vector2(2, 2), 0.018)
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	for s: float in [-1.0, 1.0]:
		_mi(body, _sph(0.24, 8), rm_d, Vector3(s * 0.3, 0.2, 0), Vector3(0.3, s, 0.2), Vector3(1.0, 0.9, 1.1))
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.95, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	_mi(torso, _sph(0.55, 9), rm, Vector3.ZERO, Vector3(0.2, 0.4, 0.1), Vector3(1.15, 0.9, 0.85))
	_mi(torso, _sph(0.3, 8), rm_d, Vector3(0, -0.4, 0.05), Vector3(0, 1.0, 0), Vector3(1.2, 0.7, 1.0))
	# cœur de cristal lumineux
	var c := _mi(torso, _sph(0.13, 6), mat(core, null, Vector2.ONE, 0.008, 0.8), Vector3(0.0, 0.05, 0.43), Vector3(0.4, 0.4, 0), Vector3(1, 1.3, 0.7))
	a._parts["core"] = c
	var glow := AdvIsoRoom._face(torso, Vector3(0.0, 0.05, 0.5), 0.9, 0.9, "+z", AdvIsoPiece._glow_mat(Color(core.r, core.g, core.b, 0.55)))
	a._parts["glow"] = glow
	# mousse sur les épaules
	for s2: float in [-1.0, 1.0]:
		var sh := _mi(torso, _sph(0.28, 8), rm, Vector3(s2 * 0.6, 0.28, 0), Vector3(0.5, s2, 0.3))
		_mi(sh, _sph(0.2, 8), mat(moss.lightened(0.1), null, Vector2.ONE, 0.006), Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(1.1, 0.35, 1.0))
	# tête enfoncée, yeux lumineux
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, 0.12)
	torso.add_child(head)
	a._parts["head"] = head
	_mi(head, _sph(0.24, 7), rm, Vector3.ZERO, Vector3(0.2, 0.6, 0), Vector3(1.1, 0.85, 1.0))
	_mi(head, _box(Vector3(0.42, 0.08, 0.12)), rm_d, Vector3(0, 0.07, 0.17), Vector3(0.1, 0, 0))
	for s3: float in [-1.0, 1.0]:
		var eye := _mi(head, _sph(0.045, 8), mat(core, null, Vector2.ONE, 0.0, 1.0), Vector3(s3 * 0.09, 0.0, 0.21))
		a._parts["eye" + str(int(s3))] = eye
	# bras massifs : trois rochers, poing énorme
	for s4: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s4 * 0.72, 0.2, 0)
		torso.add_child(arm)
		a._parts["arm" + str(int(s4))] = arm
		_mi(arm, _sph(0.2, 7), rm_d, Vector3(s4 * 0.06, -0.25, 0.04), Vector3(0.4, 0.2, 0.3))
		_mi(arm, _sph(0.17, 7), rm, Vector3(s4 * 0.1, -0.55, 0.1), Vector3(0.1, 0.8, 0.5))
		_mi(arm, _sph(0.27, 7), rm, Vector3(s4 * 0.12, -0.88, 0.16), Vector3(0.6, 0.3, 0.2), Vector3(1.0, 0.85, 1.0))
		for k: int in range(2):
			_mi(arm, _sph(0.06, 6), mat(core, null, Vector2.ONE, 0.0, 0.8), Vector3(s4 * (0.06 + 0.12 * float(k)), -0.8, 0.38))
	# éclats de cristal sur le dos
	for k2: int in range(4):
		var cr := _mi(torso, _cyl(0.0, 0.08, 0.35 + 0.1 * float(k2 % 2), 5), mat(core.darkened(0.15), null, Vector2.ONE, 0.008, 0.5),
			Vector3(-0.3 + 0.2 * float(k2), 0.42, -0.25), Vector3(-0.5, 0, -0.4 + 0.27 * float(k2)))
		cr.name = "Eclat"
	return a


# ── Animation procédurale ────────────────────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	_pose(_t)


## Pose à l'instant t (respiration, balancement ; attack_pose lève l'arme ou le poing).
func _pose(t: float) -> void:
	var body: Node3D = _parts.get("body")
	var torso: Node3D = _parts.get("torso")
	if body == null or torso == null:
		return
	var breath: float = sin(t * 2.2)
	if _kind == "tank":
		torso.scale = Vector3(1.0 + 0.015 * breath, 1.0 + 0.02 * breath, 1.0)
		(_parts["head"] as Node3D).rotation = Vector3(0.04 * sin(t * 1.1), 0.08 * sin(t * 0.7), 0)
		var arm_r: Node3D = _parts["arm_r"]
		arm_r.rotation = Vector3(-0.05 * breath - attack_pose * 2.3, 0, -0.35 * (1.0 - attack_pose) + attack_pose * 0.3)
		(_parts["arm_l"] as Node3D).rotation = Vector3(0.04 * breath, 0, 0)
		body.position.y = 0.01 * absf(breath)
	else:
		body.position.y = 0.03 * breath
		torso.rotation = Vector3(0.03 * breath, 0.05 * sin(t * 0.6), 0)
		for s: String in ["arm-1", "arm1"]:
			var arm: Node3D = _parts[s]
			arm.rotation = Vector3(0.08 * sin(t * 1.4 + (0.0 if s == "arm1" else 1.3)) - attack_pose * (2.0 if s == "arm-1" else 0.0), 0, 0)
		var core: MeshInstance3D = _parts["core"]
		core.rotation.y = t * 0.8
		var g: MeshInstance3D = _parts["glow"]
		var gm: StandardMaterial3D = g.material_override as StandardMaterial3D
		gm.albedo_color.a = 0.4 + 0.25 * (0.5 + 0.5 * sin(t * 3.0))
