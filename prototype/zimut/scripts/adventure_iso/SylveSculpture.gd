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

## Un œil est formé d’anneaux contigus sur la même cornée, du cerne à la
## pupille. Les sommets héritent de l’articulation de la tête ou des paupières.
const EYE_STEPS := 20

func _eyes(p: Vector3, spacing: float, radius: float, iris: Color, slant: float,
		roundness := 0.0, gaze := 0.12, slope := 0.30) -> void:
	var jelly := iris == INK
	var pigment := Color("58fbc6") if jelly else iris
	var dawn := pigment.lerp(Color("ffec94"),0.36) if pigment.r > 0.45 else pigment.lightened(0.39)
	var opening := 0.87 + 0.21*roundness
	for s: float in [-1,1]:
		var origin := p + Vector3.RIGHT*spacing*s
		var start := v.size()
		for ring in 10:
			for i in EYE_STEPS:
				var t := TAU*i/EYE_STEPS
				var x := cos(t)
				var y := sin(t)
				# Commissure effilée en haut, arrondi plus généreux sur la joue.
				var arch := y*(1.0-(1.0-roundness)*(0.38*x*x+0.07*maxf(0,y)))
				var light := smoothstep(-0.74,0.65,-y)
				var point := Vector3.ZERO
				var col := INK
				match ring:
					0: point = Vector3(x,arch*0.79,-0.23)
					1: point = Vector3(1.285*x,arch*1.04+0.088,0.14)
					2: point = Vector3(1.185*x,arch*0.917,0.34)
					3,4:
						point = Vector3(1.137*x,arch*0.822-0.042,0.41) if ring == 3 else Vector3(0.79*x-gaze,0.746*y-0.049,0.54)
						col = Color("372448") if jelly else Color("be9b9d").lerp(CREAM,0.22+light*0.78)
					5: point = Vector3(0.765*x-gaze,0.707*y-0.049,0.55)
					6,7:
						point = Vector3(0.682*x-gaze,0.648*y-0.048,0.59) if ring == 6 else Vector3(0.445*x-gaze,0.495*y+0.016,0.73)
						col = pigment.darkened(0.64).lerp(pigment,smoothstep(0.0,0.67,light)).lerp(dawn,smoothstep(0.64,1.0,light))
						if jelly:
							col = Color("382044").lerp(col,smoothstep(0.57,0.96,light))
					8: point = Vector3(0.412*x-gaze,0.471*y+0.017,0.735)
					9: point = Vector3(0.12*x-gaze,0.13*y+0.07,0.795)
				var rake := slant*lerpf(0.78,0.13,smoothstep(3,8,ring))
				var depth := point.z*0.69 - slope*point.x - 0.105*point.x*point.x
				var local := Vector3(s*point.x,point.y*opening+rake*point.x,depth)
				var normal := Vector3(s*(slope+point.x*0.41),point.y*0.46,1.0).normalized()
				vertex(origin + local*radius,normal,col)
			if ring > 0:
				for i in EYE_STEPS:
					var here := start + ring*EYE_STEPS + i
					var prev := start + ring*EYE_STEPS + posmod(i-1,EYE_STEPS)
					triangle(prev-EYE_STEPS,here-EYE_STEPS,prev)
					triangle(here-EYE_STEPS,here,prev)
		var center := v.size()
		vertex(origin + Vector3(-s*gaze,0.04,0.556+slope*gaze)*radius,Vector3.BACK,INK)
		for i in EYE_STEPS:
			triangle(center-EYE_STEPS+i,center-EYE_STEPS+(i+1)%EYE_STEPS,center)
		# Deux éclats orientés vers la même source, sans les inverser par symétrie.
		var focus := origin + Vector3(-s*gaze,0.0,slope*gaze)*radius
		_bud(focus + Vector3(-0.215,0.247*opening,0.515+s*slope*0.215)*radius,Vector3(0.202,0.19,0.09)*radius,Color.WHITE,0,8)
		_bud(focus + Vector3(0.19,-0.119,0.539-s*slope*0.19)*radius,Vector3(0.085,0.081,0.042)*radius,CREAM,0,6)

## Trait en relief. Les deux pointes et la tangente suivent la peau.
func _arc(a: Vector3, b: Vector3, c: Vector3, width: float, tint: Color) -> void:
	const SIDES := 5
	for i in 7:
		var u := i/6.0
		var p := a.lerp(b,u)
		var q := b.lerp(c,u)
		var axis := p.direction_to(q)
		var side := axis.cross(Vector3.BACK).normalized()
		var up := side.cross(axis)
		var r := width*sin(PI*u) if i > 0 and i < 6 else 0.0
		var start := v.size()
		for j in SIDES:
			var angle := TAU*j/SIDES
			var n := side*cos(angle)+up*sin(angle)
			vertex(p.lerp(q,u)+n*r,n,tint)
		if i == 0:
			continue
		for j in SIDES:
			var k := start+(j+1)%SIDES
			if i > 1:
				triangle(start+j-SIDES,k-SIDES,start+j)
			if i < 6:
				triangle(k-SIDES,k,start+j)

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
	for s: float in [-1,1]:
		var foot := _joint(parts,body,"sabot"+str(int(s)),Vector3(s*0.32,0,0))
		_part(foot,"Sabot"+str(int(s)),func():
			var p := Vector3.ZERO
			_bud(Vector3(s*0.073,0.274,0.168),Vector3(0.166,0.154,0.134),STONE,0.12*s,7)
			jewel(Vector3(0.074*s,0.286,0.298),Vector3(0.048,0.071,0.026),JADE)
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
			# Nervures de sève au dos et éclats de roche autour du noyau.
			for i in 3:
				var p0 := Vector3(s*(0.217+0.096*i),-0.251+0.069*i,0.346-0.03*i)
				_bud(p0,Vector3(0.087,0.143,0.067),STONE.lightened(0.17),-s*0.39,6)
				_leaf(Vector3(0.052*s,0.247,-0.341),Vector3((0.092+i*0.139)*s,-0.654+i*0.122,-0.066+i*0.044),0.112,JADE if i==1 else PINE)
			rod(Vector3(0,0.193,-0.468),Vector3(0.383*s,-0.055,-0.349),0.023,SAP,0.009)
			rod(Vector3(0.381*s,-0.055,-0.349),Vector3(0.249*s,-0.205,-0.374),0.014,SAP,0.005)
		jewel(Vector3(0,0.003,-0.442),Vector3(0.109,0.178,0.059),INK)
		jewel(Vector3(0,0.003,-0.49),Vector3(0.071,0.132,0.045),SAP)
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
		_eyes(Vector3(0,0,0.341),0.127,0.088,SAP,0.36,-0.34)
		for s in [-1,1]:
			_leaf(Vector3(s*0.105,-0.094,0.338),Vector3(s*0.143,0.061,-0.035),0.012,SAP)
			rod(Vector3(0.024*s,0.058,0.377),Vector3(0.292*s,0.166,0.223),0.028,STONE,0.066,6)
			_leaf(Vector3(0.298*s,0.094,0.127),Vector3(s*0.067,-0.18,0.119),0.069,JADE)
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
		var wrist := _joint(parts,arm,"poignet"+str(int(s)),Vector3(s*0.12,-0.73,0.167))
		_part(wrist,"Poing"+str(int(s)),func():
			var p := Vector3(0,-0.146,0.035)
			_bud(p+Vector3(-s*0.235,0.053,0.093),Vector3(0.129,0.164,0.132),STONE,s*0.33,7)
			rod(Vector3(0,0.047,-0.007),Vector3(0,-0.022,-0.007),0.239,HONEY_GOLD,0.253,9)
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
	var eyes := _joint(parts,face,"paupiere",Vector3.ZERO)
	_part(eyes,"Pupilles",func():
		_eyes(Vector3(0,0.018,0.014),0.209,0.108,INK,0.025,1.0,0.04,0.245))
	_part(face,"Sourire",func():
		_arc(Vector3(-0.103,-0.079,0.059),Vector3(0,-0.228,0.088),Vector3(0.113,-0.062,0.059),0.016,INK))
	_part(belly,"Reflets",func():
		_bud(Vector3(-0.285,0.245,0.355),Vector3(0.105,0.042,0.05),CREAM,0.59)
		_bud(Vector3(-0.395,0.168,0.317),Vector3.ONE*0.03,CREAM))
	_part(belly,"Collerette",func(): _ruff(Vector3(0,0.498,0),0.182,0.36,9,PINE))
	var sprout := _joint(parts,belly,"pousse",Vector3.UP*0.38)
	_part(sprout,"Amanites",func():
		_cap(Vector3(-0.072,-0.02,-0.035),1.11)
		_cap(Vector3(0.201,-0.028,0.074),0.68))
	_part(sprout,"Pousse",func():
		for i in [-1,1]:
			_leaf(Vector3(0,0.027,0),Vector3(0.41*i,0.209,-0.051),0.114,MOSS)
			_leaf(Vector3(0,0.021,0),Vector3(0.25*i,0.194,-0.35),0.115,JADE))
	_part(belly,"Bulles",func():
		for j in 17:
			var a := 0.84+4.57*j/16.0
			var y := 0.015+0.161*sin(4.0*a)
			var r := lerpf(0.64,0.525,smoothstep(-0.135,0.185,y))
			var origin := Vector3(sin(a)*r,y,cos(a)*(r-0.043))
			_bud(origin,Vector3.ONE*(0.029+0.018*(j%3)),SAP if j%3 else CREAM,0,7)
		for s in [-1,1]:
			_bud(Vector3(s*0.322,-0.037,0.459),Vector3(0.067,0.021,0.041),Color("ff976a"),0,8))

func _sentinel(parts: Dictionary, body: Node3D) -> void:
	var trunk := _joint(parts,body,"torso",Vector3.UP*0.28)
	var head := _joint(parts,trunk,"head",Vector3.UP*1.03)
	_part(body,"Souche",func():
		loft(Vector3.ZERO,[[0,0.515,0.522,0],[0.18,0.48,0.467,0],[0.5,0.311,0.31,0]],BARK,9))
	for group in 2:
		var root := _joint(parts,body,"racines%d"%group,Vector3.ZERO)
		_part(root,"Racines%d"%group,func():
			for j in 4:
				var a := (j*2+group)*TAU/8
				var direction := Vector3(sin(a),0,cos(a))
				var bend := direction*0.475+Vector3.UP*0.22
				rod(direction*0.19+Vector3.UP*0.375,bend,0.153,BARK.lightened(0.11),0.122,7)
				rod(bend,direction*0.721+Vector3.UP*0.036,0.119,BARK,0.037,7)
				_leaf(bend,Vector3.UP*0.133+direction*0.172,0.081,JADE))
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
			rod(Vector3(0.44*s,0.221,0.241),Vector3(0,0.073,0.426),0.085,BARK,0.062)
		for j in range(-2,3):
			var p := Vector3(j*0.138,0.184,-0.379+0.033*absf(j))
			_leaf(p,Vector3(j*0.099,-0.521+0.084*absf(j),-0.062),0.135,JADE if j%2 else PINE)
		)
	_part(head,"Guet",func():
		_eyes(Vector3(0,0.006,0.392),0.167,0.113,HEART,0.265,0.14)
		for s in [-1,1]:
			_leaf(Vector3(0.055*s,0.084,0.42),Vector3(0.291*s,0.13,-0.106),0.035,PINE)
			_leaf(Vector3(0.156*s,-0.112,0.393),Vector3(0.141*s,0.07,-0.042),0.013,HONEY_GOLD)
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
	for side: float in [-1,1]:
		var arm := _joint(parts,trunk,"ronce%d"%int(side),Vector3(0.294*side,0.62,0))
		_part(arm,"Fronde%d"%int(side),func():
			var end := Vector3(0.389*side,-0.237,0.107)
			var seed := Vector3(0.453*side,-0.114,0.344)
			rod(Vector3.ZERO,end,0.104,BARK,0.089,7)
			rod(end,seed,0.089,BARK,0.058,7)
			_bud(end,Vector3.ONE*0.121,PINE,0,7)
			_bud(seed,Vector3(0.135,0.159,0.115),HONEY_GOLD,0,8)
			jewel(seed+Vector3.BACK*0.114,Vector3(0.068,0.122,0.053),SAP)
			for j in [-1,0,1]:
				var p := seed+Vector3(0.095*j,-0.137,-0.053)
				_leaf(p,Vector3(0.137*j,0.307,0.037),0.094,MOSS if j else JADE)
				rod(end+Vector3(0.075*j,0,0),seed+Vector3(0.142*j,-0.089,0.12),0.055,BARK,0.006,6))

## L'horloge du combat reste commune à tous les biomes. Ces articulations
## n'existent que sur les trois sculptures de la Sylve.
static func animate(parts: Dictionary, t: float, move: float, strike: float, cast: float, hit: float, kick: float) -> void:
	var body: Node3D = parts.body
	var torso: Node3D = parts.torso
	var head: Node3D = parts.head
	if parts.has("sabot1"):
		# La poussée se transmet au torse, sans soulever les deux pieds.
		torso.position.y = 0.95 + body.position.y - 0.063 * hit
		body.position.y = 0.0
		head.rotation = Vector3(0.04*sin(2.2*t)-0.25*cast, -0.21*strike, -0.08*hit)
		parts.core.scale = Vector3.ONE*(1.0+0.29*cast+0.045*sin(t*3.0))
		for s in [-1,1]:
			var foot: Node3D = parts["sabot%d"%s]
			var lift := maxf(0.0,s*sin(t*6.0))*move
			foot.position = Vector3(s*0.32,0.139*lift,-s*0.183*cos(t*6.0)*move)
			foot.rotation.x = 0.18*lift
			var wrist: Node3D = parts["poignet%d"%s]
			wrist.rotation = Vector3(0.17*move*sin(t*6.0)*s-0.18*strike,0.28*s*cast,-0.36*strike*s)
	elif parts.has("pousse"):
		var blink := pow(maxf(0.0,cos(t*1.52-2.1)),84.0)
		parts.paupiere.scale.y = maxf(0.105,1.0-0.88*blink-0.53*hit)
		parts.pousse.rotation = Vector3(0.085*sin(t*3.0)-0.48*strike+0.19*cast,0.0,
			0.19*sin(t*6.0)*move+0.17*hit)
		# Le pivot de la gelée est à mi-hauteur. Compenser le tassement au sol.
		torso.position.y = 0.45*torso.scale.y
		body.position.y = maxf(0.0,body.position.y)
	elif parts.has("ronce1"):
		for i in 2:
			var side := 1.0 if i else -1.0
			var step := sin(t*5.8)*side*move
			var roots: Node3D = parts["racines%d"%i]
			roots.position = Vector3(0.0,0.097*maxf(0.0,step),-0.101*side*move*cos(t*5.8))
			var arm: Node3D = parts["ronce%d"%int(side)]
			arm.rotation = Vector3(0.12*step-0.88*cast+0.33*kick-0.23*strike,
				-side*(0.66*strike+0.18*cast),side*(0.09*sin(t*2.1)+0.29*cast-0.25*hit))
