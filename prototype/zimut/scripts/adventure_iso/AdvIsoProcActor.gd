class_name AdvIsoProcActor
extends Node3D
## AdvIsoProcActor.gd — monstres construits entièrement par le code, sans modèle ni image (V556).
##
## Six familles (Bestiaire) : golems, élémentaires, automates, limons, spectres et sentinelles, déclinés aux
## couleurs et à l'élément de chaque Nation. Formes simples (sphères, capsules, cylindres, tores, lames
## extrudées), ombrage « toon » à trois tons, liseré lumineux et contour encré ; animation procédurale
## (respiration, flottement, rotation des pièces, frappe, coup reçu, chute). Le nain « Tank » reste l'essai de
## comparaison avec les modèles peints (non utilisé en jeu).

const TOON := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0);
uniform float rim = 0.22;
uniform float emission = 0.0;
""" + Hero3D.PAINT_LIGHT + """
void fragment() {
	vec3 c = albedo.rgb * texture(tex, UV * uv_scale).rgb;
	ALBEDO = mix(fighter_light(c, normalize(NORMAL), normalize(VIEW), rim), c * 1.4, emission);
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


# ── Monstres du Bestiaire ────────────────────────────────────────────────────────────────────────────────

## Monstre procédural d'un type du Bestiaire, à la hauteur h (m) multipliée par la taille de sa famille.
static func monster(etype: String, h: float) -> AdvIsoProcActor:
	var inf: Dictionary = Bestiaire.info(etype)
	var c1: Color = inf.get("c1", Color(0.6, 0.6, 0.6))
	var c2: Color = inf.get("c2", Color(0.4, 0.4, 0.4))
	var glow: Color = inf.get("glow", Color(1, 1, 1))
	var elem: String = String(inf.get("elem", ""))
	var a: AdvIsoProcActor
	if etype in Bestiaire.NATION_MOBS["Forêt"]:
		a = AdvIsoProcActor.new()
		a._kind = Bestiaire.family(etype)
		SylveSculpture.new().grow(a,a._parts,a._kind)
	else:
		match Bestiaire.family(etype):
			"golem": a = golem(c1, c2, glow, elem)
			"elementaire": a = elemental(c1, c2, glow, elem)
			"automate": a = automaton(c1, c2, glow, elem)
			"limon": a = slime(c1, c2, glow, elem)
			"spectre": a = specter(c1, c2, glow, elem)
			_: a = sentinel(c1, c2, glow, elem)
	a.name = "Monstre"
	a.set_meta("proc", etype)
	a._fit(h * float(Bestiaire.family_info(etype).get("h", 1.0)))
	return a


## Met le modèle à la hauteur voulue (pieds au sol).
func _fit(h: float) -> void:
	var box := AABB()
	var first: bool = true
	for mi: Node in find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		if m.mesh == null or m.mesh is QuadMesh:
			continue
		var b: AABB = _rel_xf(m) * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y <= 0.01:
		return
	var k: float = h / box.size.y
	scale = Vector3(k, k, k)
	_fit_h = h


var _fit_h: float = 1.5


func _rel_xf(n: Node3D) -> Transform3D:
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p != self and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


static func _glow_quad(parent: Node3D, pos: Vector3, size: float, c: Color) -> MeshInstance3D:
	var g := AdvIsoRoom._face(parent, pos, size, size, "+z", AdvIsoPiece._glow_mat(c))
	var m: StandardMaterial3D = g.material_override as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return g


## Golem : rochers empilés, mousse ou givre sur les épaules, cœur lumineux, yeux qui brillent.
static func golem(stone: Color = Color(0.52, 0.5, 0.46), moss: Color = Color(0.35, 0.55, 0.25), core: Color = Color(0.4, 0.95, 0.8), elem: String = "mousse") -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a.name = "GolemProcedural"
	a._kind = "golem"
	var rock: Texture2D = AdvIsoDecor.rock_tex(stone, moss, 71) if elem != "fer" else AdvIsoDecor.metal_tex(stone)
	if elem == "glace":
		rock = AdvIsoDecor.ice_tex(stone)
	var rm: ShaderMaterial = mat(Color(1, 1, 1), rock, Vector2(2, 2), 0.018)
	var rm_d: ShaderMaterial = mat(Color(0.8, 0.8, 0.8), rock, Vector2(2, 2), 0.018)
	var seg: int = 8 if elem != "eau" else 12
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	for s: float in [-1.0, 1.0]:
		_mi(body, _sph(0.24, seg), rm_d, Vector3(s * 0.3, 0.2, 0), Vector3(0.3, s, 0.2), Vector3(1.0, 0.9, 1.1))
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.95, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	_mi(torso, _sph(0.55, seg + 1), rm, Vector3.ZERO, Vector3(0.2, 0.4, 0.1), Vector3(1.15, 0.9, 0.85))
	_mi(torso, _sph(0.3, seg), rm_d, Vector3(0, -0.4, 0.05), Vector3(0, 1.0, 0), Vector3(1.2, 0.7, 1.0))
	var c := _mi(torso, _sph(0.13, 6), mat(core, null, Vector2.ONE, 0.008, 0.8), Vector3(0.0, 0.05, 0.43), Vector3(0.4, 0.4, 0), Vector3(1, 1.3, 0.7))
	a._parts["core"] = c
	a._parts["glow"] = AdvIsoRoom._face(torso, Vector3(0.0, 0.05, 0.5), 0.9, 0.9, "+z", AdvIsoPiece._glow_mat(Color(core.r, core.g, core.b, 0.55)))
	for s2: float in [-1.0, 1.0]:
		var sh := _mi(torso, _sph(0.28, seg), rm, Vector3(s2 * 0.6, 0.28, 0), Vector3(0.5, s2, 0.3))
		_mi(sh, _sph(0.2, 8), mat(moss.lightened(0.1), null, Vector2.ONE, 0.006), Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(1.1, 0.35, 1.0))
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, 0.12)
	torso.add_child(head)
	a._parts["head"] = head
	_mi(head, _sph(0.24, 7), rm, Vector3.ZERO, Vector3(0.2, 0.6, 0), Vector3(1.1, 0.85, 1.0))
	_mi(head, _box(Vector3(0.42, 0.08, 0.12)), rm_d, Vector3(0, 0.07, 0.17), Vector3(0.1, 0, 0))
	for s3: float in [-1.0, 1.0]:
		_mi(head, _sph(0.045, 8), mat(core, null, Vector2.ONE, 0.0, 1.0), Vector3(s3 * 0.09, 0.0, 0.21))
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
	for k2: int in range(4):
		var cr := _mi(torso, _cyl(0.0, 0.08, 0.35 + 0.1 * float(k2 % 2), 5), mat(core.darkened(0.15), null, Vector2.ONE, 0.008, 0.5),
			Vector3(-0.3 + 0.2 * float(k2), 0.42, -0.25), Vector3(-0.5, 0, -0.4 + 0.27 * float(k2)))
		cr.name = "Eclat"
	if elem == "feu":
		for k3: int in range(3):
			AdvIsoRoom._flame(torso, Vector3(-0.35 + 0.35 * float(k3), 0.55, -0.15), 0.45, RandomNumberGenerator.new())
	return a


## Élémentaire : cœur lumineux entouré d'éclats qui tournent, voile de son élément, flotte.
static func elemental(c1: Color, c2: Color, glow: Color, elem: String) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a._kind = "elementaire"
	var body := Node3D.new()
	body.name = "Corps"
	body.position = Vector3(0, 0.35, 0)
	a.add_child(body)
	a._parts["body"] = body
	var pale: bool = c1.v > 0.8 and c1.s < 0.35
	var core_m: ShaderMaterial = mat(c1 if not pale else c1.darkened(0.25), null, Vector2.ONE, 0.014, 0.2 if pale else 0.55)
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.75, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	# corps : goutte inversée (sphère + cône vers le bas), tête, bras flottants
	_mi(torso, _sph(0.38, 16), core_m, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.1, 0.9))
	_mi(torso, _cyl(0.32, 0.0, 0.75, 14), core_m, Vector3(0, -0.6, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.85))
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, 0.05)
	torso.add_child(head)
	a._parts["head"] = head
	# Les yeux blancs disparaissaient sur les têtes de givre ou de lumière.
	var bright := c2.get_luminance() > 0.64
	var eyes := mat(Color(0.06, 0.11, 0.2) if bright else Color.WHITE, null, Vector2.ONE, 0.0, 0.0 if bright else 1.0)
	_mi(head, _sph(0.24, 14), mat(c2, null, Vector2.ONE, 0.012, 0.28 if bright else 0.6), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		_mi(head, _sph(0.05, 8), eyes, Vector3(s * 0.09, 0.02, 0.233), Vector3.ZERO, Vector3(1.0, 1.4, 0.6))
	for s2: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s2 * 0.55, 0.05, 0.05)
		torso.add_child(arm)
		a._parts["arm" + str(int(s2))] = arm
		_mi(arm, _sph(0.15, 10), mat(c2, null, Vector2.ONE, 0.01, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.2, 0.9))
		_mi(arm, _cyl(0.0, 0.12, 0.3, 8), core_m, Vector3(0, -0.28, 0), Vector3(PI, 0, 0))
	# éclats en orbite (forme selon l'élément)
	var orbit := Node3D.new()
	orbit.name = "Orbite"
	orbit.position = Vector3(0, 0.75, 0)
	body.add_child(orbit)
	a._parts["orbit"] = orbit
	for k: int in range(6):
		var ang: float = TAU * float(k) / 6.0
		var p := Vector3(cos(ang) * 0.75, sin(ang * 2.0) * 0.18, sin(ang) * 0.75)
		match elem:
			"vent", "brume":
				_mi(orbit, _sph(0.11, 8), mat(c2.lightened(0.2), null, Vector2.ONE, 0.0, 0.7), p, Vector3.ZERO, Vector3(1.8, 0.5, 1.0))
			"eau":
				_mi(orbit, _sph(0.08, 10), mat(c2, null, Vector2.ONE, 0.008, 0.6), p, Vector3.ZERO, Vector3(1, 1.4, 1))
			"feu":
				AdvIsoRoom._flame(orbit, p, 0.35, RandomNumberGenerator.new())
			"sable":
				_mi(orbit, _sph(0.06, 6), mat(c2, null, Vector2.ONE, 0.006, 0.3), p)
			_:
				_mi(orbit, _cyl(0.0, 0.08, 0.28, 5), mat(c2, null, Vector2.ONE, 0.008, 0.6), p, Vector3(ang, ang, 0.4))
	if elem in ["vent", "brume"]:
		for k2: int in range(2):
			var ring := _mi(orbit, _tor(0.62 + 0.12 * float(k2), 0.66 + 0.12 * float(k2)), mat(c2.lightened(0.3), null, Vector2.ONE, 0.0, 0.8), Vector3(0, -0.4 + 0.5 * float(k2), 0), Vector3(0.25, 0, 0.15))
			ring.name = "Anneau"
	if elem == "feu":
		for k3: int in range(4):
			AdvIsoRoom._flame(torso, Vector3(-0.25 + 0.17 * float(k3), 0.75, -0.05), 0.5, RandomNumberGenerator.new())
	a._parts["glow"] = _glow_quad(body, Vector3(0, 0.8, 0.2), 2.4, Color(glow.r, glow.g, glow.b, 0.45))
	return a


## Automate : chaudière ronde sur jambes à pistons, tête à lentille, canon, engrenage qui tourne, cheminée.
static func automaton(c1: Color, c2: Color, glow: Color, elem: String) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a._kind = "automate"
	var metal: Texture2D = AdvIsoDecor.metal_tex(c1)
	var mm: ShaderMaterial = mat(Color(1, 1, 1), metal, Vector2(2, 1), 0.016)
	var dark: ShaderMaterial = mat(c2, null, Vector2.ONE, 0.014)
	var brass: ShaderMaterial = mat(Color(0.86, 0.66, 0.3), null, Vector2.ONE, 0.01)
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.28, 0.0, 0)
		body.add_child(leg)
		a._parts["leg" + str(int(s))] = leg
		_mi(leg, _box(Vector3(0.3, 0.12, 0.42)), dark, Vector3(0, 0.06, 0.06))
		_mi(leg, _cyl(0.07, 0.07, 0.55, 10), mat(Color(0.8, 0.8, 0.84), null, Vector2.ONE, 0.008), Vector3(0, 0.275, 0))
		_mi(leg, _cyl(0.12, 0.12, 0.35, 12), dark, Vector3(0, 0.55, 0))
	var torso := Node3D.new()
	torso.position = Vector3(0, 1.1, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	_mi(torso, _cyl(0.45, 0.45, 0.75, 20), mm, Vector3(0, -0.375, 0))
	for y: float in [-0.3, 0.3]:
		_mi(torso, _tor(0.43, 0.49), brass, Vector3(0, y, 0))
	_mi(torso, _sph(0.45, 20), mm, Vector3(0, 0.37, 0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))
	# hublot de la chaudière (lueur du foyer)
	_mi(torso, _cyl(0.17, 0.17, 0.06, 16), brass, Vector3(0, -0.05, 0.43), Vector3(PI * 0.5, 0, 0))
	_mi(torso, _cyl(0.13, 0.13, 0.07, 16), mat(glow, null, Vector2.ONE, 0.0, 1.0), Vector3(0, -0.05, 0.44), Vector3(PI * 0.5, 0, 0))
	a._parts["glow"] = AdvIsoRoom._face(torso, Vector3(0, -0.05, 0.52), 0.9, 0.9, "+z", AdvIsoPiece._glow_mat(Color(glow.r, glow.g, glow.b, 0.5)))
	# tête : dôme et lentille
	var head := Node3D.new()
	head.position = Vector3(0, 0.62, 0.05)
	torso.add_child(head)
	a._parts["head"] = head
	_mi(head, _sph(0.22, 16), dark, Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 0.8, 1.0))
	_mi(head, _cyl(0.1, 0.1, 0.12, 14), brass, Vector3(0, 0.0, 0.2), Vector3(PI * 0.5, 0, 0))
	_mi(head, _cyl(0.07, 0.07, 0.13, 14), mat(glow, null, Vector2.ONE, 0.0, 1.0), Vector3(0, 0.0, 0.21), Vector3(PI * 0.5, 0, 0))
	# cheminée
	_mi(torso, _cyl(0.08, 0.1, 0.5, 10), dark, Vector3(-0.22, 0.45, -0.2))
	a._parts["smoke"] = _glow_quad(torso, Vector3(-0.22, 1.1, -0.2), 0.5, Color(0.85, 0.85, 0.85, 0.5))
	# bras : canon à droite, pince à gauche
	var arm_r := Node3D.new()
	arm_r.position = Vector3(-0.55, 0.0, 0.05)
	torso.add_child(arm_r)
	a._parts["arm-1"] = arm_r
	_mi(arm_r, _sph(0.14, 10), brass, Vector3.ZERO)
	_mi(arm_r, _cyl(0.1, 0.12, 0.55, 12), dark, Vector3(0, -0.05, 0.25), Vector3(PI * 0.5, 0, 0))
	_mi(arm_r, _cyl(0.06, 0.06, 0.06, 10), mat(Color(0.05, 0.05, 0.05), null, Vector2.ONE, 0.0), Vector3(0, -0.05, 0.53), Vector3(PI * 0.5, 0, 0))
	var arm_l := Node3D.new()
	arm_l.position = Vector3(0.55, 0.0, 0.05)
	torso.add_child(arm_l)
	a._parts["arm1"] = arm_l
	_mi(arm_l, _sph(0.14, 10), brass, Vector3.ZERO)
	_mi(arm_l, _cyl(0.07, 0.07, 0.4, 10), dark, Vector3(0, -0.25, 0.08), Vector3(0.3, 0, 0))
	for s2: float in [-1.0, 1.0]:
		_mi(arm_l, _box(Vector3(0.06, 0.22, 0.1)), mm, Vector3(s2 * 0.07, -0.52, 0.14), Vector3(0.2, 0, s2 * 0.25))
	# engrenage sur le flanc
	var gear := Node3D.new()
	gear.position = Vector3(0.46, -0.2, -0.05)
	gear.rotation.y = PI * 0.5
	torso.add_child(gear)
	var g := AdvIsoRoom._face(gear, Vector3.ZERO, 0.6, 0.6, "+z", AdvIsoDecor._tex_mat(AdvIsoDecor.gear_tex(), Color(0.85, 0.66, 0.3)))
	a._parts["gear"] = g
	return a


## Limon : gelée translucide avec un noyau, deux gros yeux, bulles ; tremblote.
static func slime(c1: Color, c2: Color, glow: Color, elem: String) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a._kind = "limon"
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.5, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	var jelly: ShaderMaterial = mat(Color(c1.r, c1.g, c1.b), null, Vector2.ONE, 0.016, 0.25)
	_mi(torso, _sph(0.62, 24), jelly, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
	_mi(torso, _sph(0.45, 16), mat(c1.lightened(0.15), null, Vector2.ONE, 0.0, 0.35), Vector3(0, -0.22, 0), Vector3.ZERO, Vector3(1.4, 0.5, 1.4))
	_mi(torso, _sph(0.2, 12), mat(c2, null, Vector2.ONE, 0.0, 0.2), Vector3(0.05, -0.05, -0.1))
	# reflet
	_mi(torso, _sph(0.1, 10), mat(Color(1, 1, 1), null, Vector2.ONE, 0.0, 1.0), Vector3(-0.25, 0.3, 0.38), Vector3.ZERO, Vector3(1.4, 0.7, 0.5))
	var head := Node3D.new()
	head.position = Vector3(0, 0.12, 0.545)
	torso.add_child(head)
	a._parts["head"] = head
	for s: float in [-1.0, 1.0]:
		_mi(head, _sph(0.12, 12), mat(Color(1, 1, 1), null, Vector2.ONE, 0.01), Vector3(s * 0.16, 0.0, 0.06), Vector3.ZERO, Vector3(1, 1.15, 0.6))
		_mi(head, _sph(0.06, 10), mat(Color(0.08, 0.06, 0.06), null, Vector2.ONE, 0.0), Vector3(s * 0.15, 0.01, 0.13), Vector3.ZERO, Vector3(1, 1.2, 0.6))
	_mi(head, _box(Vector3(0.22, 0.04, 0.04)), mat(c2.darkened(0.4), null, Vector2.ONE, 0.0), Vector3(0, -0.155, 0.08), Vector3(0, 0, 0.1))
	if elem == "eau":
		# méduse des abysses : filaments sous la cloche
		for k: int in range(7):
			var ang: float = TAU * float(k) / 7.0
			_mi(torso, _cyl(0.025, 0.01, 0.6, 6), mat(c2, null, Vector2.ONE, 0.0, 0.6), Vector3(cos(ang) * 0.4, -0.5, sin(ang) * 0.4), Vector3(0.1 * cos(ang), 0, 0.1 * sin(ang)))
		torso.position.y = 0.75
	elif elem == "poison":
		for k2: int in range(3):
			AdvIsoDecor._mushroom(torso, Vector3(-0.2 + 0.2 * float(k2), 0.4, -0.15), 0.25, RandomNumberGenerator.new())
	a._parts["glow"] = _glow_quad(body, Vector3(0, 0.05, 0.3), 1.6, Color(glow.r, glow.g, glow.b, 0.35))
	return a


## Spectre : manteau à capuche qui flotte, bas déchiqueté, visage d'ombre et yeux lumineux, mains spectrales.
static func specter(c1: Color, c2: Color, glow: Color, elem: String) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a._kind = "spectre"
	var body := Node3D.new()
	body.name = "Corps"
	body.position = Vector3(0, 0.62, 0)
	a.add_child(body)
	a._parts["body"] = body
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.9, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	var cloak: ShaderMaterial = mat(c1, null, Vector2.ONE, 0.016, 0.15)
	_mi(torso, _cyl(0.22, 0.5, 1.1, 16), cloak, Vector3(0, -0.45, 0))
	for k: int in range(8):
		var ang: float = TAU * float(k) / 8.0
		_mi(torso, _cyl(0.1, 0.0, 0.35 + 0.15 * float(k % 2), 6), cloak, Vector3(cos(ang) * 0.42, -1.12, sin(ang) * 0.42), Vector3(PI, 0, 0))
	_mi(torso, _sph(0.24, 14), cloak, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1.2, 0.9, 1.0))
	var head := Node3D.new()
	head.position = Vector3(0, 0.38, 0.0)
	torso.add_child(head)
	a._parts["head"] = head
	_mi(head, _sph(0.27, 16), cloak, Vector3(0, 0.02, -0.04), Vector3(-0.2, 0, 0), Vector3(1.0, 1.15, 1.1))
	_mi(head, _cyl(0.0, 0.12, 0.3, 8), cloak, Vector3(0, 0.25, -0.18), Vector3(-1.0, 0, 0))
	_mi(head, _sph(0.19, 12), mat(c2.darkened(0.5), null, Vector2.ONE, 0.0), Vector3(0, -0.02, 0.207), Vector3.ZERO, Vector3(1.0, 1.1, 0.6))
	for s: float in [-1.0, 1.0]:
		_mi(head, _sph(0.045, 8), mat(glow, null, Vector2.ONE, 0.0, 1.0), Vector3(s * 0.07, 0.0, 0.315), Vector3.ZERO, Vector3(1.4, 0.8, 0.6))
	a._parts["glow"] = _glow_quad(head, Vector3(0, 0.0, 0.3), 0.8, Color(glow.r, glow.g, glow.b, 0.6))
	for s2: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s2 * 0.3, 0.0, 0.05)
		torso.add_child(arm)
		a._parts["arm" + str(int(s2))] = arm
		_mi(arm, _cyl(0.07, 0.18, 0.55, 10), cloak, Vector3(s2 * 0.12, -0.2, 0.12), Vector3(-0.56, 0, s2 * 0.5))
		_mi(arm, _sph(0.08, 8), mat(glow.lerp(Color(1, 1, 1), 0.4), null, Vector2.ONE, 0.008, 0.6), Vector3(s2 * 0.24, -0.38, 0.275))
	if elem == "ombre":
		var wisp := _glow_quad(body, Vector3(0, 0.0, 0.0), 1.8, Color(0.5, 0.15, 0.8, 0.45))
		wisp.name = "Ombre"
	return a


## Sentinelle : pilier gravé posé sur un socle, œil-gemme qui brille ; variantes écorce, runes, ailes, soleil,
## cristal, tourelle à engrenages.
static func sentinel(c1: Color, c2: Color, glow: Color, elem: String) -> AdvIsoProcActor:
	var a := AdvIsoProcActor.new()
	a._kind = "sentinelle"
	var tex: Texture2D
	match elem:
		"mousse": tex = AdvIsoDecor.rock_tex(c1, c2, 223)
		"sable": tex = AdvIsoDecor.hiero_tex(c1)
		"vapeur": tex = AdvIsoDecor.metal_tex(c1)
		_: tex = AdvIsoDecor.rock_tex(c1, c2, 251)
	var sm: ShaderMaterial = mat(Color(1, 1, 1), tex, Vector2(1, 2), 0.016)
	var body := Node3D.new()
	body.name = "Corps"
	a.add_child(body)
	a._parts["body"] = body
	_mi(body, _cyl(0.55, 0.62, 0.3, 8), sm, Vector3(0, 0.15, 0))
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.3, 0)
	body.add_child(torso)
	a._parts["torso"] = torso
	var head := Node3D.new()
	torso.add_child(head)
	a._parts["head"] = head
	if elem == "vapeur":
		# tourelle : fût, tête pivotante, double canon, engrenage
		_mi(torso, _cyl(0.3, 0.38, 0.9, 12), sm, Vector3(0, 0.45, 0))
		head.position = Vector3(0, 1.1, 0)
		_mi(head, _sph(0.36, 16), sm, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
		for s: float in [-1.0, 1.0]:
			_mi(head, _cyl(0.06, 0.07, 0.7, 10), mat(c2, null, Vector2.ONE, 0.01), Vector3(s * 0.12, 0.0, 0.4), Vector3(PI * 0.5, 0, 0))
		_mi(head, _cyl(0.08, 0.08, 0.06, 12), mat(glow, null, Vector2.ONE, 0.0, 1.0), Vector3(0, 0.15, 0.3), Vector3(PI * 0.5, 0, 0))
		var gear := Node3D.new()
		gear.position = Vector3(0.39, 0.45, 0)
		gear.rotation.y = PI * 0.5
		torso.add_child(gear)
		a._parts["gear"] = AdvIsoRoom._face(gear, Vector3.ZERO, 0.7, 0.7, "+z", AdvIsoDecor._tex_mat(AdvIsoDecor.gear_tex(), c2))
	else:
		# totem : trois blocs, visage gravé, œil-gemme
		for k: int in range(3):
			var w: float = 0.42 - 0.05 * float(k)
			_mi(torso, _box(Vector3(w * 2.0, 0.5, w * 1.8)), sm, Vector3(0, 0.25 + 0.52 * float(k), 0), Vector3(0, 0.15 * float(k - 1), 0))
		head.position = Vector3(0, 1.3, 0)
		var dark := mat(c1.darkened(0.55), null, Vector2.ONE, 0.0)
		for s2: float in [-1.0, 1.0]:
			_mi(head, _box(Vector3(0.18, 0.08, 0.05)), dark, Vector3(s2 * 0.15, 0.05, 0.33), Vector3(0, 0, s2 * 0.3))
		_mi(head, _box(Vector3(0.4, 0.06, 0.05)), dark, Vector3(0, -0.15, 0.33))
		_mi(head, _sph(0.11, 12), mat(glow, null, Vector2.ONE, 0.01, 1.0), Vector3(0, 0.25, 0.32), Vector3.ZERO, Vector3(1, 1.2, 0.6))
		match elem:
			"vent":
				for s3: float in [-1.0, 1.0]:
					var wing := _mi(head, _blade(PackedVector2Array([Vector2(0, 0), Vector2(0.7, 0.35), Vector2(0.9, 0.1), Vector2(0.6, -0.1), Vector2(0.75, -0.3), Vector2(0.2, -0.15)]), 0.04),
						mat(Color(0.95, 0.95, 1.0), null, Vector2.ONE, 0.0), Vector3(s3 * 0.35, 0.1, -0.1), Vector3(0, 0 if s3 > 0 else PI, 0.2))
					wing.name = "Aile"
			"sable":
				var sun := AdvIsoRoom._face(head, Vector3(0, 0.6, 0.0), 0.9, 0.9, "+z", AdvIsoDecor._tex_mat(AdvIsoDecor.gear_tex(), glow))
				sun.name = "Soleil"
			"cristal":
				for k2: int in range(3):
					AdvIsoDecor._crystal(head, Vector3(-0.25 + 0.25 * float(k2), 0.35, -0.1), 0.6 + 0.3 * float(k2 % 2), 0.15, c2, RandomNumberGenerator.new())
			"mousse":
				for k3: int in range(4):
					_mi(torso, _sph(0.16, 8), mat(c2, null, Vector2.ONE, 0.006), Vector3(-0.3 + 0.2 * float(k3), 0.25 + 0.5 * float(k3 % 3), 0.32), Vector3.ZERO, Vector3(1.3, 0.5, 0.6))
			"glace":
				var rune := AdvIsoRoom._face(torso, Vector3(0, 0.75, 0.37), 0.55, 0.55, "+z", AdvIsoDecor._tex_mat(AdvIsoDecor.rune_tex(), glow, true))
				rune.name = "Rune"
	a._parts["glow"] = _glow_quad(head, Vector3(0, 0.2, 0.45), 1.0, Color(glow.r, glow.g, glow.b, 0.5))
	return a


# ── Animation procédurale ────────────────────────────────────────────────────────────────────────────────

const GESTURE_TIME := 0.50
const RELEASE := GESTURE_TIME * 0.55  # même départ que le projectile dans IsoGridView
const HIT_TIME := 0.30

var _moving: float = 0.0
var _dead := false
var _combat_idle := false
var _gesture := -1.0
var _start_pose := 0.0
var _casting := false
var _hit_left := 0.0


func freeze_combat_idle() -> void:
	_combat_idle = true


func _process(delta: float) -> void:
	if _dead:
		return
	if not _combat_idle or _moving > 0.08:
		_t += delta * (1.0 + 1.5 * _moving)
	# Le repos peut rester figé pendant tout le tour, jamais la frappe ni le recul.
	_hit_left = maxf(0.0, _hit_left - delta)
	if _gesture >= 0.0:
		_gesture += delta
		var windup := 0.085 if _casting else 0.13
		var back := -0.14 if _casting else -0.27
		if _gesture < windup:
			attack_pose = lerpf(_start_pose, back, smoothstep(0.0, windup, _gesture))
		elif _gesture < RELEASE:
			attack_pose = lerpf(back, 1.0, smoothstep(windup, RELEASE, _gesture))
		elif _gesture < GESTURE_TIME:
			attack_pose = 1.0 - smoothstep(RELEASE, GESTURE_TIME, _gesture)
		else:
			attack_pose = 0.0
			_gesture = -1.0
			_casting = false
	_pose(_t)


## Même interface que AdvIsoActor : clip ponctuel (attack, cast, hit, dead) ; renvoie sa durée.
func play_role(role: String) -> float:
	if _dead:
		return 0.0
	match role:
		"attack", "cast":
			_start_pose = attack_pose
			_gesture = 0.0
			_casting = role == "cast"
			return GESTURE_TIME
		"hit":
			_hit_left = HIT_TIME
			return HIT_TIME
		"dead":
			_dead = true
			create_tween().tween_property(self, "scale", scale * Vector3(1.1, 0.05, 1.1), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			return 0.5
	return 0.0


func set_moving(amount: float) -> void:
	_moving = amount


## Pose à l'instant t (respiration, flottement ; attack_pose lève l'arme, le poing ou le canon).
func _pose(t: float) -> void:
	var body: Node3D = _parts.get("body")
	var torso: Node3D = _parts.get("torso")
	if body == null or torso == null:
		return
	var breath: float = sin(t * 2.2)
	var hit := 0.0
	if _hit_left > 0.0:
		# Impact bref puis léger contre-mouvement amorti, même à 30 images/s.
		var age := HIT_TIME - _hit_left
		hit = smoothstep(0.0, 0.055, age) * (1.0 - smoothstep(0.055, 0.21, age))
		hit -= 0.14 * smoothstep(0.14, 0.22, age) * (1.0 - smoothstep(0.22, HIT_TIME, age))
	var cast := maxf(0.0, attack_pose) if _casting else 0.0
	var strike := attack_pose - cast  # anticipation commune, puis geste de mêlée uniquement
	var kick := 0.0
	if _casting and _gesture > RELEASE:
		kick = smoothstep(RELEASE, 0.32, _gesture) * (1.0 - smoothstep(0.32, 0.46, _gesture))
	match _kind:
		"tank":
			torso.scale = Vector3(1.0 + 0.015 * breath, 1.0 + 0.02 * breath, 1.0)
			(_parts["head"] as Node3D).rotation = Vector3(0.04 * sin(t * 1.1), 0.08 * sin(t * 0.7), 0)
			(_parts["arm_r"] as Node3D).rotation = Vector3(-0.05 * breath - attack_pose * 2.3, 0, -0.35 * (1.0 - attack_pose) + attack_pose * 0.3)
			(_parts["arm_l"] as Node3D).rotation = Vector3(0.04 * breath, 0, 0)
			body.position.y = 0.01 * absf(breath)
			return
		"golem":
			body.position.y = 0.02 * breath + 0.075 * _moving * absf(sin(t * 5.0))
			# Le poing droit entraîne les épaules, les pieds restent plantés.
			torso.rotation = Vector3(0.03 * breath + 0.19 * strike - 0.12 * cast - 0.14 * hit,
				0.05 * sin(t * 0.6) + 0.34 * strike, 0.06 * hit)
			torso.scale.y = 1.0 - 0.085 * hit
		"elementaire", "spectre":
			body.position.y = (0.35 if _kind == "elementaire" else 0.62) + 0.12 * sin(t * 1.6)
			body.position.y += 0.12 * cast - 0.06 * hit
			body.position.z = (0.20 if _kind == "spectre" else 0.08) * strike - 0.13 * hit
			torso.rotation = Vector3(0.26 * strike - 0.15 * cast - 0.20 * hit, 0.0,
				0.05 * sin(t * 1.1) + 0.12 * hit + (0.18 * cast if _kind == "spectre" else 0.0))
			var orbit: Node3D = _parts.get("orbit")
			if orbit != null:
				orbit.rotation.y = t * 1.4 + 0.62 * cast
				orbit.position.y = 0.75 + 0.22 * cast - 0.09 * hit
		"automate":
			body.position.y = 0.015 * absf(sin(t * 4.0)) * (1.0 + 2.0 * _moving)
			torso.rotation = Vector3(0.14 * strike - 0.13 * hit - 0.07 * kick, 0.0,
				0.09 * hit + 0.03 * sin(t * 3.0) * _moving)
			for s: String in ["leg-1", "leg1"]:
				var leg: Node3D = _parts.get(s)
				if leg != null:
					leg.rotation.x = 0.35 * sin(t * 6.0 + (PI if s == "leg1" else 0.0)) * _moving
			var gear: Node3D = _parts.get("gear")
			if gear != null:
				gear.rotation.z = t * 2.0
			var smoke: Node3D = _parts.get("smoke")
			if smoke != null:
				var k: float = fmod(t * 0.7, 1.0)
				smoke.position.y = 0.9 + k * 0.8
				smoke.scale = Vector3.ONE * (0.6 + 1.2 * k)
		"limon":
			var w: float = sin(t * 3.0)
			var squash := 0.20 * absf(strike) - 0.14 * cast + 0.24 * hit
			var width := 1.0 + 0.06 * w + 0.55 * squash
			torso.scale = Vector3(width, 1.0 - 0.07 * w - squash, width)
			torso.rotation = Vector3(strike * 0.22 - 0.14 * hit, 0.0, 0.08 * hit)
			var u := fposmod(t * 1.90, 1.0)
			var jump := 4.0 * u * (1.0 - u) * _moving
			var landing := (1.0 - smoothstep(0.0, 0.4, jump)) * _moving
			torso.scale += Vector3(0.09, -0.16, 0.09) * landing
			body.position.y = 0.32 * jump + 0.28 * maxf(0.0, strike)
			body.position.y += 0.10 * (cast - hit + minf(0.0, strike))
		"sentinelle":
			var head: Node3D = _parts.get("head")
			if head != null:
				head.rotation.y = 0.25 * sin(t * 0.8) * (1.0 - cast) - strike * 0.25
				head.position.z = -0.075 * kick
			var tilt := 0.11 * strike - 0.12 * hit - 0.055 * kick
			if _casting and _gesture < RELEASE:
				tilt -= 0.10 * sin(PI * _gesture / RELEASE)
			torso.rotation = Vector3(tilt, 0.0, 0.05 * hit)
			var gear2: Node3D = _parts.get("gear")
			if gear2 != null:
				gear2.rotation.z = t * 1.5
	for s2: String in ["arm-1", "arm1"]:
		var arm: Node3D = _parts.get(s2)
		if arm != null and arm.is_inside_tree():
			var side := 1.0 if s2 == "arm1" else -1.0
			var stride := side * _moving * 0.48 * sin(t * 6.0)
			var swing := 0.08 * sin(t * 1.4) + stride
			if _kind == "automate" and side < 0.0:
				# Le canon pointe déjà vers +Z au repos, contrairement aux bras pendants.
				arm.rotation.x = swing * (1.0 - cast) - 0.14 * strike - 0.08 * kick
				arm.position.z = 0.05 - 0.14 * kick
			else:
				var reach := 1.78 if side < 0.0 else (1.45 if _kind == "automate" else 0.58)
				var lift := 1.65
				if _kind == "spectre":
					reach *= 0.68
					lift = 1.06
				arm.rotation = Vector3(swing - reach * strike - lift * cast + 0.17 * hit,
					-side * 0.22 * cast, side * (0.20 * strike + 0.27 * cast))
	if has_meta("proc") and get_meta("proc") in Bestiaire.NATION_MOBS["Forêt"]:
		SylveSculpture.animate(_parts, t, _moving, strike, cast, hit, kick)
	var core: Node3D = _parts.get("core")
	if core != null:
		core.rotation.y = t * 0.8
	var g: MeshInstance3D = _parts.get("glow")
	if g != null:
		var gm: StandardMaterial3D = g.material_override as StandardMaterial3D
		if gm != null:
			gm.albedo_color.a = 0.35 + 0.25 * (0.5 + 0.5 * sin(t * 3.0)) + 0.3 * attack_pose
