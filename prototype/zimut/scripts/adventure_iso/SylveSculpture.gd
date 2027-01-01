class_name SylveSculpture
extends HeroMetalwork
## Utilise le même atelier de surfaces colorées que les héros. Une géométrie
## par pièce mobile est partagée entre les instances, jamais les pivots.
const HONEY_GOLD := Color("da9336")
const BARK := Color("754033")
const HEART := Color("ffd963")
const SAP := Color("63ffca")
const MOSS := Color("87be31")
const PINE := Color("176353")
const JADE := Color("24a374")
const STONE := Color("586477")
const INK := Color("251a36")
const CREAM := Color("fff3ca")

func _init() -> void:
	super("Sylvain")

func _part(parent: Node3D, label: String, build: Callable) -> MeshInstance3D:
	var m := piece(parent,label,"sylve/"+label,build)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _joint(parts: Dictionary, parent: Node3D, label: String, point: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	parent.add_child(pivot)
	pivot.position = point
	parts[label] = pivot
	return pivot

## Volumes fuselés, ombrés à leur base. Les feuilles se lisent aussi de dos.
func _bud(p: Vector3, radii: Vector3, col: Color, tilt := 0.0, sides := 10) -> void:
	var start := v.size()
	var x := radii.x
	var z := radii.z
	var h := radii.y
	loft(p,[[-h,x*0.25,z*0.25,0],[-h*0.6,x*0.83,z*0.83,0],[0,x,z,0],
		[h*0.63,x*0.8,z*0.8,0],[h,x*0.22,z*0.22,0]],col,sides,Basis(Vector3.BACK,tilt))
	for i in range(start,v.size()):
		var t := smoothstep(-h,h,v[i].y-p.y)
		colors[i] = col.darkened(0.33).lerp(col.lightened(0.095),t)

func _leaf(p: Vector3, d: Vector3, width: float, col: Color) -> void:
	var side := d.cross(Vector3.BACK)
	if side.length_squared() < 0.0001:
		side = d.cross(Vector3.RIGHT)
	side = side.normalized()*width
	var axis := side.cross(d.normalized())*0.31
	var mid := p+d*0.44
	var points := [p,mid+side,p+d,mid-side]
	for i in 4:
		var tint := col if i<2 else col.darkened(0.22)
		facet(points[i-1],points[i],mid+axis,mid,tint)
		facet(points[i-1],points[i],mid-axis,mid,tint.darkened(0.15))

func _ruff(p: Vector3, r: float, length: float, count: int, color: Color) -> void:
	for i in count:
		var angle := TAU*i/count
		var axis := Vector3(sin(angle),0,cos(angle))
		var end := axis*length*0.87-Vector3.UP*length*(0.64+0.15*cos(i*2.7))
		_leaf(p+axis*r,end,length*0.42,color.lightened(0.135*(i%3)))

func _eyes(p: Vector3, spacing: float, radius: float, iris: Color, slant: float) -> void:
	for side: float in [-1,1]:
		var origin := p + Vector3.RIGHT*spacing*side
		_bud(origin,Vector3(1.23,1.0,0.52)*radius,INK,side*slant)
		_bud(origin+Vector3.BACK*radius*0.35,Vector3(0.86,0.80,0.37)*radius,iris,side*slant)
		_bud(origin+Vector3(-0.10*side,0.02,0.66)*radius,Vector3(0.33,0.51,0.13)*radius,INK,0,8)
		_bud(origin+Vector3(-0.30,0.29,0.81)*radius,Vector3.ONE*radius*0.202,CREAM,0,6)

func _cap(p: Vector3, k: float) -> void:
	rod(p,p+Vector3.UP*k*0.24,0.072*k,CREAM,0.05*k)
	var top := p+Vector3.UP*k*0.24
	loft(top,[[-0.06*k,0.18*k,0.18*k,0],[0,0.21*k,0.21*k,0],
		[0.14*k,0.135*k,0.135*k,0],[0.18*k,0.04*k,0.04*k,0]],Color("e14330"),12)
	for i in 6:
		var axis := Vector3(sin(i*TAU/6),0,cos(i*TAU/6))
		_bud(top+(axis*0.16+Vector3.UP*0.071)*k,Vector3.ONE*0.043*k,CREAM,0,6)

func grow(actor: Node3D, parts: Dictionary, family: String) -> void:
	var body := _joint(parts,actor,"body",Vector3.ZERO)
	body.name = "Corps"
	match family:
		"golem": _golem(parts,body)
		"limon": _slime(parts,body)
		"sentinelle": _sentinel(parts,body)

func _golem(parts: Dictionary, body: Node3D) -> void:
	var chest := _joint(parts,body,"torso",Vector3.UP*0.95)
	var head := _joint(parts,chest,"head",Vector3(0,0.54,0.13))
	_part(body,"Sabots",func():
		for s: float in [-1,1]:
			var p := Vector3(0.32*s,0.0,0)
			loft(p,[[0,0.265,0.34,0.04],[0.143,0.28,0.336,0.04],[0.38,0.21,0.2,0],
				[0.56,0.14,0.14,0]],STONE.darkened(0.25),7)
			for i in [-1,0,1]:
				_bud(p+Vector3(i*0.13,0.099,0.271),Vector3(0.077,0.098,0.115),STONE,0,6))
	_part(chest,"Menhir",func():
		loft(Vector3.ZERO,[[-0.65,0.285,0.18,0],[-0.42,0.45,0.32,0],
			[0.03,0.65,0.45,0],[0.26,0.59,0.42,0],[0.47,0.32,0.27,0]],STONE,8)
		for s: float in [-1,1]:
			var p := Vector3(s*0.61,0.26,0)
			_bud(p,Vector3(0.346,0.309,0.386),STONE,-s*0.4,7)
			_bud(p+Vector3.UP*0.169,Vector3(0.34,0.16,0.375),PINE,0,8)
			_ruff(p+Vector3.UP*0.268,0.213,0.34,10,MOSS)
			rod(Vector3(s*0.166,-0.076,0.429),Vector3(s*0.384,0.154,0.345),0.032,SAP,0.015,5)
		_cap(Vector3(-0.655,0.5,-0.09),0.88)
		_cap(Vector3(-0.89,0.45,0.02),0.53)
		jewel(Vector3(0,0,0.45),Vector3(0.245,0.326,0.08),INK)
		jewel(Vector3(0,0,0.488),Vector3(0.19,0.265,0.08),HONEY_GOLD))
	var core := _part(chest,"Ambre",func(): jewel(Vector3.ZERO,Vector3(0.131,0.197,0.125),SAP))
	core.position = Vector3(0,0,0.558)
	parts.core = core
	_part(head,"Visiere",func():
		_bud(Vector3.ZERO,Vector3(0.346,0.28,0.31),STONE,0,8)
		_bud(Vector3(0,0,0.229),Vector3(0.318,0.135,0.125),INK)
		_eyes(Vector3(0,0,0.341),0.127,0.082,SAP,0.28)
		jewel(Vector3(0,0.14,0.324),Vector3(0.049,0.09,0.032),HEART))
	_part(head,"Fougeres",func():
		_ruff(Vector3.UP*0.241,0.139,0.294,10,JADE)
		for i in [-1,0,1]:
			_leaf(Vector3.UP*0.154,Vector3(i*0.189,0.373-absf(i)*0.111,-0.105),0.104,MOSS))
	for s: float in [-1,1]:
		var arm := _joint(parts,chest,"arm"+str(int(s)),Vector3(s*0.73,0.2,0))
		_part(arm,"AvantBras"+str(int(s)),func():
			_bud(Vector3(s*0.09,-0.29,0.04),Vector3(0.212,0.314,0.225),STONE.darkened(0.31),s*0.1,7)
			_bud(Vector3(s*0.12,-0.602,0.122),Vector3(0.271,0.256,0.267),STONE,0,7)
			_ruff(Vector3(s*0.116,-0.408,0.08),0.192,0.238,9,PINE))
		_part(arm,"Poing"+str(int(s)),func():
			var p := Vector3(s*0.12,-0.876,0.202)
			_bud(p,Vector3(0.31,0.25,0.29),STONE,0,7)
			for i in [-1,0,1]:
				_bud(p+Vector3(i*0.161,-0.02,0.216),Vector3(0.09,0.151,0.089),STONE.lightened(0.12),0.1,6)
				jewel(p+Vector3(i*0.161,0.042,0.305),Vector3(0.038,0.062,0.016),SAP))

func _slime(parts: Dictionary, body: Node3D) -> void:
	var belly := _joint(parts,body,"torso",Vector3.UP*0.45)
	var face := _joint(parts,belly,"head",Vector3(0,0.057,0.52))
	_part(belly,"Gelee",func():
		loft(Vector3.ZERO,[[-0.45,0.47,0.435,0],[-0.36,0.67,0.58,0],[-0.19,0.638,0.613,0],
			[0.074,0.586,0.545,0],[0.295,0.468,0.427,0],[0.44,0.285,0.24,0],[0.477,0.09,0.086,0]],Color("a7db42"),20)
		for i in v.size():
			colors[i] = Color("0d8c65").lerp(Color("d0ed47"),smoothstep(-0.4,0.34,v[i].y)))
	_part(belly,"Gouttes",func():
		for i in 9:
			var p := Vector3(sin(i*TAU/9)*0.5,-0.327,cos(i*TAU/9)*0.477)
			_bud(p,Vector3(0.195,0.12,0.166),JADE))
	_part(face,"Pupilles",func():
		_eyes(Vector3(0,0,0.01),0.197,0.128,INK,0.1)
		for s: float in [-1,1]:
			_bud(Vector3(0.208*s,0.055,0.094),Vector3.ONE*0.04,Color.WHITE)
			_bud(Vector3(0.16*s,-0.04,0.095),Vector3(0.048,0.02,0.018),JADE))
	_part(face,"Sourire",func():
		rod(Vector3(-0.081,-0.104,0.071),Vector3(0,-0.146,0.084),0.012,INK,0.023)
		rod(Vector3(0,-0.146,0.084),Vector3(0.09,-0.092,0.071),0.023,INK,0.011))
	_part(belly,"Reflets",func():
		_bud(Vector3(-0.285,0.245,0.355),Vector3(0.105,0.042,0.05),CREAM,0.59)
		_bud(Vector3(-0.395,0.168,0.317),Vector3.ONE*0.03,CREAM))
	_part(belly,"Collerette",func(): _ruff(Vector3(0,0.498,0),0.182,0.36,9,PINE))
	_part(belly,"Amanites",func():
		_cap(Vector3(-0.072,0.36,-0.035),1.11)
		_cap(Vector3(0.201,0.352,0.074),0.68))
	_part(belly,"Pousse",func():
		for i in [-1,1]:
			_leaf(Vector3(0,0.407,0),Vector3(0.41*i,0.209,-0.051),0.114,MOSS))

func _sentinel(parts: Dictionary, body: Node3D) -> void:
	var trunk := _joint(parts,body,"torso",Vector3.UP*0.28)
	var head := _joint(parts,trunk,"head",Vector3.UP*1.03)
	_part(body,"Souche",func():
		loft(Vector3.ZERO,[[0,0.515,0.522,0],[0.18,0.48,0.467,0],[0.5,0.311,0.31,0]],BARK,9))
	_part(body,"Racines",func():
		for i in 8:
			var direction := Vector3(sin(i*TAU/8),0,cos(i*TAU/8))
			rod(direction*0.19+Vector3.UP*0.411,direction*0.716+Vector3.UP*0.041,0.166,BARK.lightened(0.11),0.037,6))
	_part(trunk,"Ecorce",func():
		loft(Vector3.ZERO,[[0,0.368,0.368,0],[0.447,0.323,0.323,0],[0.83,0.431,0.39,0]],BARK,10)
		for i in 8:
			var axis := Vector3(sin(i*TAU/8),0,cos(i*TAU/8))
			rod(axis*0.34,axis*0.445+Vector3.UP*0.82,0.062,Color("a55c32"),0.094,5)
		jewel(Vector3(0,0.336,0.407),Vector3(0.155,0.192,0.061),INK)
		jewel(Vector3(0,0.336,0.458),Vector3(0.092,0.129,0.046),SAP))
	_part(trunk,"Lierre",func():
		_ruff(Vector3.UP*0.797,0.32,0.406,14,PINE)
		_ruff(Vector3.UP*0.87,0.308,0.383,11,MOSS))
	_part(head,"Masque",func():
		loft(Vector3.ZERO,[[-0.333,0.192,0.31,0],[-0.201,0.394,0.4,0],
			[0.187,0.463,0.414,0],[0.38,0.399,0.342,0]],Color("a95b2e"),8)
		for s: float in [-1,1]:
			_leaf(Vector3(0.394*s,0.215,0.24),Vector3(-s*0.171,-0.486,0.117),0.113,HONEY_GOLD)
			rod(Vector3(0.44*s,0.221,0.241),Vector3(0,0.073,0.426),0.085,BARK,0.062))
	_part(head,"Guet",func():
		_eyes(Vector3(0,0.006,0.392),0.167,0.113,HEART,0.31)
		for i in [-1,0,1]:
			jewel(Vector3(i*0.079,-0.192,0.404-absf(i)*0.027),Vector3(0.043,0.072,0.032),INK))
	_part(head,"Bois",func():
		for s: float in [-1,1]:
			var fork := Vector3(s*0.623,0.451,0.028)
			rod(Vector3(s*0.255,0.083,0),fork,0.146,BARK,0.083,7)
			rod(fork,Vector3(s*0.782,0.774,0),0.096,BARK,0.011,6)
			rod(fork,Vector3(s*0.967,0.462,0.042),0.079,BARK,0.009,6)
			_leaf(fork,Vector3(0.316*s,0.179,0.014),0.092,MOSS))
	_part(head,"Diademe",func():
		_ruff(Vector3.UP*0.42,0.185,0.341,13,JADE)
		for i in [-1,0,1]:
			_leaf(Vector3(0,0.294,0.16),Vector3(0.32*i,0.493-0.177*absf(i),0),0.119,MOSS)
		jewel(Vector3(0,0.264,0.438),Vector3(0.111,0.193,0.059),INK)
		jewel(Vector3(0,0.264,0.473),Vector3(0.086,0.143,0.061),SAP))

## L'os crânien de Tharok porte le diadème dans tous ses clips, y compris les
## deux tours de hache. L'attache vient après le cadrage du GLB d'origine.
func crown(model: Node3D) -> MeshInstance3D:
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty():
		return null
	var skeleton := bones[0] as Skeleton3D
	if skeleton.find_bone("spine_005") < 0:
		return null
	var socket := BoneAttachment3D.new()
	socket.name = "CouronneSylve"
	socket.bone_name = "spine_005"
	skeleton.add_child(socket)
	return _part(socket, "Diademe", func():
		var origin := Vector3(0, 0.317, 0.193)
		for s: float in [-1,1]:
			var brow := origin + Vector3(s*0.105,0.01,-0.052)
			var end := origin + Vector3(s*0.129,0.051,-0.19)
			rod(origin-Vector3.UP*0.029,brow,0.016,HONEY_GOLD,0.011,6)
			rod(brow,end,0.012,HONEY_GOLD,0.018,6)
			_leaf(brow,Vector3(s*0.059,0.155,-0.17),0.047,PINE)
			_leaf(brow,Vector3(s*0.037,0.132,-0.072),0.037,JADE)
			_leaf(origin,Vector3(s*0.121,0.102,-0.06),0.03,HONEY_GOLD)
			_leaf(origin,Vector3(s*0.065,0.139,-0.079),0.036,PINE)
		_leaf(origin,Vector3(0,0.198,-0.077),0.047,JADE)
		jewel(origin,Vector3(0.083,0.113,0.03),INK)
		jewel(origin+Vector3.BACK*0.016,Vector3(0.072,0.101,0.029),GOLD)
		jewel(origin+Vector3.BACK*0.039,Vector3(0.048,0.073,0.027),JADE)
		jewel(origin+Vector3.BACK*0.053,Vector3(0.033,0.058,0.02),SAP))
