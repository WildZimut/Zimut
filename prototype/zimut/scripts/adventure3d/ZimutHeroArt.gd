class_name ZimutHeroArt
extends RefCounted
## Original, shared mobile character art. The same articulated rig and geometry
## are used in equipment, tactical viewports and exploration. No baked weapons.
## Model coordinates follow Adv3DHeroRig: ground 0, face +Z, height ~2.25.
const LOOK := {
	"Tank": ["#536d8b", "#d9d4c5", "#87919b", "#d4ab84", "#65808d", "beard", 1.12],
	"Assassin": ["#735052", "#30283b", "#675269", "#bd957e", "#a27540", "sweep", 0.94],
	"Chasseur": ["#92705a", "#8b262b", "#e95246", "#f0bb98", "#7f9d55", "pony", 0.93],
	"Mage": ["#77719c", "#26354f", "#607ca7", "#d8b69d", "#8d7cb9", "mage", 0.96],
	"Heal": ["#668f91", "#aeb9c4", "#f6f1e7", "#f0c2a1", "#5a9ba8", "bob", 0.94],
	"Sylvain": ["#65784c", "#8e9291", "#e0e1d4", "#d9b18a", "#80a05c", "wild", 1.00],
}
const LINEN := Color("#c8b38f")
const LEATHER := Color("#624432")
const PANTS := Color("#555749")
const SOLE := Color("#3d302b")
static var _cache: Dictionary = {}
static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.92
		_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _mat

static func _color(v: Variant) -> Color:
	return Color(String(v))

static func _blob(st: SurfaceTool, center: Vector3, radii: Vector3, c: Color, r: RandomNumberGenerator, segs: int = 12, rings: int = 8) -> void:
	Adv3DMeshes.add_blob(st, center, radii, segs, rings, c.darkened(0.13), c.lightened(0.13), r)

## Oval cross-section loft for tailored fabric, boots and organic forms.
## Each ring is [height, x radius, z radius, z offset].
static func _loft(st: SurfaceTool, rings: Array, col: Color, sides: int = 12) -> void:
	for j in range(rings.size() - 1):
		for i in range(sides):
			var a: float = TAU * float(i) / sides
			var b: float = TAU * float(i + 1) / sides
			var p: Array[Vector3] = []
			var n: Array[Vector3] = []
			for ix in [0, 1, 1, 0]:
				var ring: Array = rings[j + ix]
				var ang: float = a if p.size() in [0, 1] else b
				p.append(Vector3(cos(ang) * float(ring[1]), float(ring[0]), sin(ang) * float(ring[2]) + float(ring[3])))
				var prev: Array = rings[maxi(0,j+ix-1)]
				var next: Array = rings[mini(rings.size()-1,j+ix+1)]
				var slope: float = (float(prev[1])-float(next[1]))/maxf(0.001,float(next[0])-float(prev[0]))
				n.append(Vector3(cos(ang), slope, sin(ang)).normalized())
			var c0 := col.darkened(0.10).lerp(col.lightened(0.10), float(j) / maxf(1, rings.size()-1))
			var c1 := col.darkened(0.10).lerp(col.lightened(0.10), float(j+1) / maxf(1, rings.size()-1))
			var mid := Vector3(0, (float(rings[j][0])+float(rings[j+1][0]))*0.5, (float(rings[j][3])+float(rings[j+1][3]))*0.5)
			Adv3DMeshes._tri_n(st, p[0],p[1],p[2],c0,c1,c1,n[0],n[1],n[2],mid)
			Adv3DMeshes._tri_n(st, p[0],p[2],p[3],c0,c1,c0,n[0],n[2],n[3],mid)
	# Close both ends so the garment remains opaque in steep camera angles.
	for ix in [0, rings.size()-1]:
		var ring: Array = rings[ix]
		var normal := Vector3.DOWN if ix==0 else Vector3.UP
		var center := Vector3(0,float(ring[0]),float(ring[3]))
		for i in range(sides):
			var a := TAU*float(i)/sides
			var b := TAU*float(i+1)/sides
			var pp := center + Vector3(cos(a)*float(ring[1]),0,sin(a)*float(ring[2]))
			var qq := center + Vector3(cos(b)*float(ring[1]),0,sin(b)*float(ring[2]))
			Adv3DMeshes._tri_n(st,center,pp,qq,col,col,col,normal,normal,normal,center-normal*0.01)

## Curved, tapered locks / cords, with an elliptical cross section.
static func _strand(st: SurfaceTool, points: Array[Vector3], radii: Array[float], color: Color, sides: int = 8) -> void:
	# A stable frame at each control point; adjacent sections share the same ring.
	var rights: Array[Vector3] = []
	var ups: Array[Vector3] = []
	for j in range(points.size()):
		var d := (points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]).normalized()
		var right := d.cross(Vector3.RIGHT).normalized()
		if right.length_squared() < 0.01:
			right = d.cross(Vector3.UP).normalized()
		if not rights.is_empty() and right.dot(rights[-1]) < 0.0:
			right = -right
		rights.append(right)
		ups.append(right.cross(d).normalized())
	for j in range(points.size()-1):
		var mid := (points[j]+points[j+1])*0.5
		for i in range(sides):
			var a := TAU*float(i)/sides
			var b := TAU*float(i+1)/sides
			var na := rights[j]*cos(a)+ups[j]*sin(a)
			var nb := rights[j]*cos(b)+ups[j]*sin(b)
			var nc := rights[j+1]*cos(b)+ups[j+1]*sin(b)
			var nd := rights[j+1]*cos(a)+ups[j+1]*sin(a)
			var p0 := points[j]+na*radii[j]
			var p1 := points[j]+nb*radii[j]
			var p2 := points[j+1]+nc*radii[j+1]
			var p3 := points[j+1]+nd*radii[j+1]
			var ca := color.darkened(0.10)
			var cb := color.lightened(0.10)
			Adv3DMeshes._tri_n(st,p0,p1,p2,ca,cb,cb,na,nb,nc,mid)
			Adv3DMeshes._tri_n(st,p0,p2,p3,ca,cb,ca,na,nc,nd,mid)


## Eyes are painted on a single curved mesh, not intersecting stacked spheres.
## This removes z-fighting and remains legible at tactical sprite size.
static func _eye_point(x: float, y: float, lift: float = 0.012) -> Vector3:
	var z := 0.018 + 0.218*sqrt(maxf(0.05,1.0-pow(x/0.252,2.0)-pow((y-1.865)/0.267,2.0))) + lift
	return Vector3(x,y,z)

static func _eye_band(st: SurfaceTool, center: Vector2, inner: Vector2, outer: Vector2, col: Color, lift: float = 0.012) -> void:
	for i in range(32):
		var a := TAU*float(i)/32.0
		var b := TAU*float(i+1)/32.0
		var v0 := center+Vector2(cos(a),sin(a))*inner
		var v1 := center+Vector2(cos(b),sin(b))*inner
		var v2 := center+Vector2(cos(b),sin(b))*outer
		var v3 := center+Vector2(cos(a),sin(a))*outer
		var p := _eye_point(v0.x,v0.y,lift)
		var q := _eye_point(v1.x,v1.y,lift)
		var rr := _eye_point(v2.x,v2.y,lift)
		var ss := _eye_point(v3.x,v3.y,lift)
		# The world-mesh helper drops these small facial triangles.
		for tri in [[p,q,rr],[p,rr,ss]]:
			if (tri[1]-tri[0]).cross(tri[2]-tri[0]).length_squared() < 0.000000000001:
				continue
			for v: Vector3 in tri:
				st.set_color(col)
				st.set_normal(Vector3(0,0,1))
				st.add_vertex(v)

static func mesh(part: String, classe: String) -> Mesh:
	var key := classe + "/" + part
	if _cache.has(key):
		return _cache[key]
	var look: Array = LOOK.get(classe, LOOK["Sylvain"])
	var accent := _color(look[0])
	var hair := _color(look[1])
	var hair_light := _color(look[2])
	var skin := _color(look[3])
	var iris := _color(look[4])
	var style: String = look[5]
	var width: float = look[6]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var old := Adv3DMeshes.smooth_mode
	Adv3DMeshes.smooth_mode = true
	var r := RandomNumberGenerator.new()
	r.seed = 932
	var cloth := LINEN.lerp(accent, 0.52)
	match part:
		"pelvis":
			_blob(st,Vector3(0,0.94,0),Vector3(0.20*width,0.14,0.15),PANTS,r)
		"torso":
			_loft(st,[[0.83,0.20*width,0.155,0],[0.92,0.205*width,0.16,0],[1.04,0.17*width,0.137,0],[1.22,0.19*width,0.15,0]],cloth)
			_loft(st,[[0.91,0.213*width,0.17,0],[0.98,0.199*width,0.155,0]],LEATHER)
			_blob(st,Vector3(0,0.945,0.178),Vector3(0.056,0.039,0.018),Color("#c79a57"),r,8,4)
			_blob(st,Vector3(0,0.945,0.19),Vector3(0.028,0.021,0.012),LEATHER,r,8,4)
			_blob(st,Vector3(-0.175*width,0.87,0.095),Vector3(0.063,0.085,0.05),LEATHER,r)
			# Short overlapping linen tails hide the belt/hip seam without
			# adding a rigid skirt that could collide with walking legs.
			for sx in [-1.0,1.0]:
				_strand(st,[Vector3(sx*0.115,0.94,0.143),Vector3(sx*0.12,0.86,0.161),Vector3(sx*0.13,0.79,0.15)],[0.067,0.077,0.025],cloth.darkened(0.13),10)

		"chest":
			_loft(st,[[1.10,0.178*width,0.145,0],[1.23,0.2*width,0.17,0],[1.41,0.24*width,0.158,0],[1.50,0.236*width,0.13,0],[1.57,0.105,0.104,0]],cloth)
			# Tailored neckline and crossed fabric, sewn border rather than armour.
			_blob(st,Vector3(0,1.56,0),Vector3(0.12,0.09,0.115),accent,r)
			_strand(st,[Vector3(-0.10,1.54,0.115),Vector3(-0.03,1.41,0.165),Vector3(0.11,1.23,0.16)],[0.019,0.015,0.008],accent)
			_strand(st,[Vector3(0.10,1.54,0.115),Vector3(0.04,1.44,0.165),Vector3(0.0,1.38,0.172)],[0.017,0.014,0.006],accent)
			for y in [1.32,1.22]:
				_blob(st,Vector3(0.065,y,0.17),Vector3(0.012,0.012,0.007),LEATHER,r,6,4)
			# Asymmetric fabric folds, baked in the same mesh (not extra equipment).
			for sx in [-1.0,1.0]:
				_strand(st,[Vector3(sx*0.17,1.42,0.118),Vector3(sx*0.14,1.35,0.153),Vector3(sx*0.095,1.32,0.169)],[0.013,0.011,0.002],cloth.darkened(0.10),8)
				_strand(st,[Vector3(sx*0.12,1.22,0.145),Vector3(sx*0.07,1.19,0.168),Vector3(sx*0.025,1.18,0.173)],[0.008,0.009,0.002],cloth.lightened(0.08),8)
			# Plain fabric stitching and a class-colored hem, not starting equipment.
			_loft(st,[[1.10,0.184*width,0.15,0],[1.125,0.189*width,0.155,0]],cloth.darkened(0.18))
		"upper":
			_loft(st,[[1.18,0.058,0.06,0],[1.28,0.073,0.073,0],[1.40,0.097,0.10,0],[1.49,0.105,0.103,0],[1.54,0.086,0.080,0],[1.58,0.03,0.03,0]],cloth)
			_blob(st,Vector3(0,1.20,0),Vector3(0.061,0.06,0.061),cloth,r)
		"fore":
			_loft(st,[[0.94,0.055,0.061,0],[0.985,0.058,0.066,0]],accent)
			_blob(st,Vector3(0,0.885,0.023),Vector3(0.059,0.079,0.050),skin,r)
			_blob(st,Vector3(0.025,0.916,0.054),Vector3(0.024,0.037,0.022),skin,r,8,6)
		"leg":
			_loft(st,[[0.50,0.081,0.084,0],[0.62,0.087,0.09,0],[0.82,0.112,0.11,0],[0.97,0.105,0.10,0]],PANTS)
			_blob(st,Vector3(0,0.54,0.0),Vector3(0.085,0.064,0.085),PANTS,r)
		"shin":
			_loft(st,[[0.065,0.103,0.112,0.025],[0.14,0.106,0.11,0.015],[0.27,0.113,0.116,0],[0.32,0.112,0.11,0]],LEATHER)
			_blob(st,Vector3(0,0.088,0.075),Vector3(0.109,0.081,0.174),LEATHER,r)
			_blob(st,Vector3(0,0.028,0.075),Vector3(0.115,0.029,0.179),SOLE,r)
			_loft(st,[[0.277,0.12,0.12,0],[0.319,0.12,0.12,0]],LEATHER.lightened(0.21))
		"head":
			_blob(st,Vector3(0,1.61,0),Vector3(0.077,0.13,0.071),skin,r)
			# Wide cheekbones, narrower jaw; head remains below the tactical camera cap.
			_blob(st,Vector3(0,1.865,0.018),Vector3(0.252,0.267,0.218),skin,r,24,16)
			for sx in [-1.0,1.0]:
				_blob(st,Vector3(sx*0.246,1.83,-0.005),Vector3(0.047,0.068,0.035),skin,r)
				_blob(st,Vector3(sx*0.263,1.83,0.02),Vector3(0.018,0.033,0.012),skin.darkened(0.24),r,8,5)
				_blob(st,Vector3(sx*0.149,1.78,0.185),Vector3(0.039,0.02,0.012),skin.lerp(Color("#cc7968"),0.45),r,10,6)
			_blob(st,Vector3(0,1.826,0.244),Vector3(0.028,0.034,0.029),skin,r,12,8)
			_strand(st,[Vector3(-0.049,1.735,0.209),Vector3(0,1.725,0.211),Vector3(0.049,1.735,0.209)],[0.006,0.007,0.006],skin.darkened(0.50),6)
			if style == "beard":
				_blob(st,Vector3(0,1.701,0.13),Vector3(0.184,0.136,0.125),hair_light,r,20,12)
				for sx in [-1.0,1.0]:
					_blob(st,Vector3(sx*0.106,1.72,0.19),Vector3(0.075,0.099,0.066),hair_light,r,16,10)
				_blob(st,Vector3(0,1.758,0.25),Vector3(0.048,0.009,0.008),hair.darkened(0.35),r)
				for sx in [-1.0,1.0]:
					_blob(st,Vector3(sx*0.051,1.783,0.243),Vector3(0.063,0.022,0.027),hair_light,r,16,8)
		"eyes":
			for sx in [-1.0,1.0]:
				var c := Vector2(sx*0.105,1.875)
				_eye_band(st,c,Vector2(0.051,0.029),Vector2(0.060,0.034),Color("#49302e"))
				_eye_band(st,c,Vector2(0.028,0.026),Vector2(0.051,0.029),Color("#f8eee0"))
				_eye_band(st,c,Vector2(0.015,0.019),Vector2(0.028,0.026),iris)
				_eye_band(st,c,Vector2.ZERO,Vector2(0.015,0.019),Color("#25232c"))
				_eye_band(st,c+Vector2(-0.012,0.013),Vector2.ZERO,Vector2(0.008,0.009),Color.WHITE,0.016)
		"brows":
			for sx in [-1.0,1.0]:
				_strand(st,[Vector3(sx*0.056,1.94,0.240),Vector3(sx*0.109,1.953,0.239),Vector3(sx*0.165,1.938,0.215)],[0.009,0.017 if style=="beard" else 0.012,0.006],hair,8)
		"hair":
			_blob(st,Vector3(0,1.985,-0.043),Vector3(0.267,0.173,0.239),hair,r,24,12)
			# A curved sweep over the forehead; distinct silhouettes instead of recolours.
			for i in range(5):
				var t := float(i)/4.0
				var x := lerpf(-0.20,0.16,t)
				var end_x := x+ (0.14 if style in ["sweep","mage","pony"] else -0.035)
				var end_y := 1.97 if style=="beard" else 1.925 + 0.07*absf(t-0.5)
				_strand(st,[Vector3(x*0.55,2.105,-0.015),Vector3(x,2.08,0.13),Vector3(end_x,end_y+0.07,0.195),Vector3(end_x,end_y,0.218)],[0.07,0.075,0.049,0.002],hair.lerp(hair_light,0.42+t*0.3),10)
			for sx in [-1.0,1.0]:
				_strand(st,[Vector3(sx*0.18,2.045,-0.04),Vector3(sx*0.25,1.94,-0.02),Vector3(sx*0.247,1.82,-0.02)],[0.077,0.062,0.007],hair_light)
			if style=="pony":
				# Higher, lateral ponytail visible in the three-quarter camera,
				# rather than disappearing behind the head.
				_blob(st,Vector3(0.145,2.095,-0.175),Vector3(0.105,0.090,0.095),hair,r)
				_blob(st,Vector3(0.19,2.105,-0.235),Vector3(0.083,0.070,0.067),accent,r)
				for i in range(3):
					var x := float(i-1)*0.045
					_strand(st,[Vector3(0.16+x,2.11,-0.22),Vector3(0.30+x,2.09,-0.25),Vector3(0.36+x,1.93,-0.19),Vector3(0.32+x,1.72,-0.14),Vector3(0.25+x,1.61,-0.13)],[0.061,0.086,0.078,0.052,0.003],hair.lerp(hair_light,0.35+float(i)*0.24),10)
			elif style in ["bob","mage"]:
				for sx in [-1.0,1.0]:
					for i in range(3):
						_strand(st,[Vector3(sx*(0.15+0.03*i),2.03,-0.12),Vector3(sx*(0.25+0.008*i),1.85,-0.10-i*0.035),Vector3(sx*(0.21+0.01*i),1.64 if style=="bob" else 1.73,-0.10-i*0.045)],[0.085,0.080,0.004],hair.lerp(hair_light,0.35+0.2*i),10)
			elif style=="wild":
				for sx in [-1.0,1.0]:
					_strand(st,[Vector3(sx*0.13,2.09,-0.04),Vector3(sx*0.19,2.17,-0.09),Vector3(sx*0.24,2.18,-0.15)],[0.085,0.065,0.002],hair_light,10)
	Adv3DMeshes.smooth_mode = old
	var result := Adv3DHeroModel._fix_winding(st.commit())
	_cache[key] = result
	return result

static func attach(joint: Node3D, part: String, classe: String, pivot: Vector3, label: String = "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label if not label.is_empty() else part.capitalize()
	m.mesh = mesh(part, classe)
	m.material_override = material()
	m.position = -pivot
	joint.add_child(m)
	return m

## Continuous cloth with two-bone weighting. One cached geometry per class/type;
## the sleeves and trousers bend at the elbow/knee instead of splitting into tubes.
static func fabric_mesh(classe: String, sleeve: bool) -> ArrayMesh:
	var key := classe + ("/soft_sleeve" if sleeve else "/soft_trousers")
	if _cache.has(key):
		return _cache[key]
	var look: Array = LOOK.get(classe, LOOK["Sylvain"])
	var col: Color = LINEN.lerp(_color(look[0]),0.52) if sleeve else PANTS
	var joint: float = -0.30 if sleeve else -0.43
	# Rings: y, radius x, radius z. Sleeves overlap the shoulder and wrist;
	# trousers overlap the pelvis and boot, including at a bent knee.
	var rings: Array = [[0.08,0.034,0.035],[0.035,0.095,0.093],[-0.06,0.108,0.107],[-0.16,0.087,0.087],[-0.23,0.075,0.080],[-0.30,0.073,0.078],[-0.37,0.072,0.072],[-0.46,0.062,0.064],[-0.54,0.055,0.060],[-0.565,0.051,0.057]] if sleeve else [[0.06,0.10,0.10],[-0.05,0.115,0.11],[-0.19,0.106,0.102],[-0.32,0.091,0.095],[-0.43,0.087,0.095],[-0.52,0.086,0.096],[-0.62,0.095,0.103],[-0.70,0.090,0.094]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 16
	for j in range(rings.size()-1):
		for i in range(SIDES):
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for ix in [0,1,1,0]:
				var ring: Array = rings[j+ix]
				var a: float = TAU*float(i+(1 if pts.size()>1 else 0))/SIDES
				var wave: float = 1.0+0.035*cos(3.0*a+float(j+ix)*0.8)
				pts.append(Vector3(cos(a)*float(ring[1])*wave,float(ring[0]),sin(a)*float(ring[2])*wave))
				ns.append(Vector3(cos(a),0,sin(a)))
			for ids in [[0,1,2],[0,2,3]]:
				if (pts[ids[1]]-pts[ids[0]]).cross(pts[ids[2]]-pts[ids[0]]).dot(ns[ids[0]])>0:
					ids.reverse()
				for k in ids:
					var v: Vector3 = pts[k]
					var w: float = 1.0-smoothstep(joint-0.12,joint+0.12,v.y)
					st.set_bones(PackedInt32Array([0,1,0,0]))
					st.set_weights(PackedFloat32Array([1.0-w,w,0,0]))
					st.set_color(col.lightened(0.05*cos(float(j)*0.9)).darkened(0.04*(1.0-ns[k].z)))
					st.set_normal(ns[k])
					st.add_vertex(v)
	st.index()
	var m := st.commit()
	_cache[key] = m
	return m

static func attach_fabric(parent: Node3D, classe: String, sleeve: bool, joint_y: float) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "FabricSkeleton"
	parent.add_child(sk)
	sk.add_bone("upper")
	sk.add_bone("lower")
	sk.set_bone_parent(1,0)
	sk.set_bone_rest(0,Transform3D.IDENTITY)
	sk.set_bone_rest(1,Transform3D(Basis.IDENTITY,Vector3(0,joint_y,0)))
	sk.reset_bone_poses()
	var m := MeshInstance3D.new()
	m.name = "ContinuousSleeve" if sleeve else "ContinuousTrousers"
	m.mesh = fabric_mesh(classe,sleeve)
	m.material_override = material()
	m.skin = sk.create_skin_from_rest_transforms()
	parent.add_child(m)
	m.skeleton = m.get_path_to(sk)
	return sk
