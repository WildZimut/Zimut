class_name SylveFauna
extends SylveSculpture
## Créatures des groupes en pleine 3D. Une seule surface par figurine. Les
## rencontres fixes gardent leur apparence, quel que soit leur type de combat.
const SKINS := {"Gobelin":"Araknea","Loup":"LoupSylve","Squelette":"Dryade","Troll":"Treant","Dragonnet":"Araknea"}
const ROLES := {"guard":"BrigandPins","archer":"ArcherPins","boar":"SanglierMoussu","wolf":"LoupSylve"}
const FUR := Color("46547a")
const COPPER := Color("c4652c")
const LINEN := Color("ffdfa6")

static func has(key: String) -> bool:
	return key in SKINS.values() or key in ROLES.values()

static func add_model(parent: Node3D, key: String, height: float) -> MeshInstance3D:
	var art := SylveFauna.new()
	var m := art._part(parent,key,func():
		match key:
			"Araknea": art._spider()
			"Treant": art._tree()
			"Dryade": art._dryad()
			"LoupSylve": art._wolf()
			"SanglierMoussu": art._boar()
			"BrigandPins", "ArcherPins": art._scout(key=="ArcherPins")
	)
	var box := m.get_aabb()
	# Même gabarit au sol pour les huit pattes et les bipèdes.
	var factor := height / maxf(box.size.y,box.size.x * 0.80)
	m.scale = Vector3.ONE*factor
	m.position.y = -box.position.y*factor
	return m

func _spider() -> void:
	var plum := Color("493254")
	var jade := Color("16b4a1")
	_bud(Vector3(0,0.44,-0.17),Vector3(0.478,0.397,0.54),INK)
	_bud(Vector3(0,0.563,-0.17),Vector3(0.52,0.364,0.522),jade)
	_bud(Vector3(0,0.378,0.346),Vector3(0.384,0.278,0.342),plum)
	_eyes(Vector3(0,0.358,0.646),0.128,0.082,HEART,0.45)
	for s: float in [-1,1]:
		_leaf(Vector3(s*0.024,0.391,0.655),Vector3(s*0.238,0.163,-0.099),0.065,INK)
		_leaf(Vector3(s*0.067,0.445,0.636),Vector3(s*0.221,0.173,-0.157),0.047,Color("966399"))
		var brow := Vector3(s*0.276,0.584,0.394)
		var bend := Vector3(s*0.413,0.818,0.318)
		rod(brow,bend,0.117,LINEN,0.079,9)
		rod(bend,Vector3(s*0.281,1.055,0.244),0.083,CREAM,0.002,9)
		rod(Vector3(s*0.138,0.24,0.563),Vector3(s*0.072,0.096,0.67),0.064,LINEN,0.004)
		for j in 4:
			var z := 0.368-0.234*j
			var knee := Vector3(s*(0.681+0.147*sin(j)) ,0.529+0.13*sin(j),z*1.6)
			var foot := Vector3(s*(0.686+0.245*sin(j)),0.004,z*1.98)
			rod(Vector3(0.27*s,0.323,z),knee,0.084,plum,0.064,6)
			_bud(knee,Vector3.ONE*0.088,Color("866186"),0,6)
			var mid := knee.lerp(foot,0.55)+Vector3.RIGHT*s*0.086
			rod(knee,mid,0.058,plum,0.085,6)
			rod(mid,foot,0.087,plum,0.003,6)
	for s: float in [-1,1]:
		var p := Vector3(0,0.722,s*0.424-0.17)
		jewel(p,Vector3(0.136,0.186,0.114),HEART)
		jewel(p+Vector3.BACK*s*0.062,Vector3(0.088,0.144,0.096),Color("ff465c"))

func _wolf() -> void:
	_bud(Vector3(0,0.553,-0.069),Vector3(0.262,0.302,0.587),FUR)
	_bud(Vector3(0,0.66,0.254),Vector3(0.335,0.43,0.339),FUR)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := Vector3(0.192*s,0.075,t*0.376+0.056*s)
			_bud(foot,Vector3(0.102,0.076,0.169),CREAM)
			var knee := Vector3(0.188*s,0.302,t*0.356+0.039*s-0.064)
			rod(foot,knee,0.068,LINEN,0.081)
			_bud(knee+Vector3(0,0.147,0.035),Vector3(0.112,0.222,0.141),FUR)
		var tip := Vector3(0.275*s,1.438,0.311)
		rod(Vector3(0.163*s,1.06,0.418),tip,0.143,FUR,0.006,6)
		_leaf(Vector3(0.161*s,1.107,0.514),tip-Vector3(0.161*s,1.16,0.417),0.075,LINEN)
		for j in 3:
			_leaf(Vector3(0.168*s,1.02-0.09*j,0.36),Vector3(s*(0.243-0.019*j),-0.16,-0.115),0.119,FUR)
	_ruff(Vector3(0,0.869,0.288),0.22,0.236,14,PINE)
	_bud(Vector3(0,0.977,0.439),Vector3(0.319,0.301,0.326),FUR)
	_bud(Vector3(0,0.84,0.602),Vector3(0.274,0.168,0.276),CREAM)
	_eyes(Vector3(0,1.022,0.73),0.138,0.073,MOSS,0.37)
	for s: float in [-1,1]:
		_leaf(Vector3(0.025*s,1.042,0.769),Vector3(0.227*s,0.133,-0.127),0.06,INK)
		_leaf(Vector3(0.032*s,1.084,0.743),Vector3(0.216*s,0.11,-0.142),0.035,Color("aab0c2"))
		_leaf(Vector3(0.085*s,0.713,0.548),Vector3(0.263*s,-0.086,-0.109),0.09,JADE)
	_bud(Vector3(0,0.866,0.807),Vector3(0.152,0.103,0.209),CREAM)
	_bud(Vector3(0,0.911,0.982),Vector3(0.112,0.079,0.088),INK)
	_leaf(Vector3(0,0.789,0.538),Vector3(0,-0.436,0.081),0.196,CREAM)
	jewel(Vector3(0,0.626,0.683),Vector3(0.095,0.108,0.051),HEART)
	jewel(Vector3(0,0.626,0.716),Vector3(0.063,0.078,0.033),Color("ef4337"))
	rod(Vector3(0,0.66,-0.421),Vector3(0.166,0.399,-0.93),0.144,FUR,0.161)
	rod(Vector3(0.166,0.399,-0.93),Vector3(0.282,0.524,-1.192),0.159,CREAM,0.002)

func _tree() -> void:
	loft(Vector3.ZERO,[[0.309,0.404,0.24,0],[0.59,0.31,0.33,0],[0.99,0.371,0.291,0],[1.22,0.264,0.236,0]],BARK,9)
	for s: float in [-1,1]:
		rod(Vector3(0.253*s,0.387,0),Vector3(0.344*s,0.006,0.093),0.139,BARK,0.182)
		for i in 3:
			var p := Vector3(0.273*s,1.124,0)
			var d := Vector3(s*(0.387-i*0.123),0.109+0.156*i,0.072*(i-1))
			rod(p,p+d,0.074,BARK,0.026,6)
			_leaf(p+d,Vector3(s*0.122,0.133,-0.043),0.079,MOSS)
		var toe := Vector3(0.35*s,0.106,0.129)
		for j in [-1,0,1]:
			rod(toe,Vector3(0.38*s+j*0.147,0.026,0.391-absf(j)*0.103),0.089,COPPER,0.028)
		var fist := Vector3(s*0.638,0.397,0.275)
		rod(Vector3(0.266*s,0.868,0),fist,0.17,BARK,0.132)
		_bud(fist,Vector3(0.204,0.205,0.179),COPPER)
		for j in [-1,0,1]:
			rod(fist+Vector3(j*0.109,0,0.108),fist+Vector3(j*0.14,-0.24,0.182),0.073,BARK,0.008)
		_ruff(Vector3(s*0.391,0.941,0.027),0.108,0.229,8,MOSS)
		rod(Vector3(0,0.903,0.343),Vector3(s*0.331,1.076,0.201),0.053,COPPER,0.089)
	_eyes(Vector3(0,0.855,0.301),0.146,0.103,HEART,0.42)
	for i in range(-2,3):
		jewel(Vector3(i*0.073,0.638,0.334-absf(i)*0.021),Vector3(0.056,0.079,0.041),INK)
	_ruff(Vector3.UP*1.218,0.121,0.247,8,JADE)
	for i in [-1,0,1]:
		_leaf(Vector3.UP*1.183,Vector3(i*0.188,0.414-absf(i)*0.103,0.064),0.11,Color("ff8031"))
	jewel(Vector3(0,1.329,0.102),Vector3(0.081,0.14,0.046),HEART)

func _dryad() -> void:
	_bud(Vector3(0,0.982,-0.163),Vector3(0.477,0.564,0.36),PINE)
	_bud(Vector3(0,0.584,0),Vector3(0.192,0.309,0.159),JADE)
	_ruff(Vector3.UP*0.605,0.113,0.31,11,MOSS)
	for s: float in [-1,1]:
		_bud(Vector3(s*0.125,0.224,0.043),Vector3(0.093,0.212,0.108),PINE,s*0.115)
		_bud(Vector3(s*0.153,0.074,0.12),Vector3(0.101,0.072,0.142),JADE)
		rod(Vector3(s*0.149,0.73,0),Vector3(s*0.373,0.478,0.099),0.077,PINE,0.051)
		_bud(Vector3(s*0.377,0.483,0.109),Vector3(0.084,0.063,0.068),LINEN)
		_leaf(Vector3(s*0.282,1.013,0),Vector3(0.32*s,0.137,-0.135),0.084,LINEN)
		for j in 4:
			_leaf(Vector3(s*0.292,1.339-j*0.153,-0.14),Vector3(0.263*s,-0.324,-0.027),0.132,JADE)
	_bud(Vector3(0,1.082,0.074),Vector3(0.38,0.342,0.348),LINEN,0,16)
	_eyes(Vector3(0,1.083,0.39),0.144,0.086,JADE,0.13)
	for s: float in [-1,1]:
		_leaf(Vector3(0.153*s,1.115,0.404),Vector3(0.146*s,0.071,-0.041),0.028,INK)
		_leaf(Vector3(s*0.232,1.373,0.228),Vector3(s*0.178,-0.523,0.008),0.112,MOSS)
		_bud(Vector3(s*0.232,1.001,0.33),Vector3(0.065,0.02,0.044),Color("ff9885"))
		_leaf(Vector3(0,0.868,0.147),Vector3(s*0.223,-0.188,0.012),0.083,MOSS)
	jewel(Vector3(0,0.758,0.188),Vector3(0.06,0.086,0.042),HEART)
	_bud(Vector3(0,0.955,0.405),Vector3(0.04,0.014,0.014),BARK)
	_bud(Vector3(0,1.326,0.008),Vector3(0.408,0.21,0.339),MOSS)
	for i in range(-2,3):
		_leaf(Vector3(0.115*i,1.453,0.127),Vector3(-0.19,-0.277-0.04*absf(i),0.245),0.11,JADE if i%2 else MOSS)
	var flower := Vector3(0.296,1.353,0.294)
	for i in 6:
		_leaf(flower,Vector3(sin(i*TAU/6),cos(i*TAU/6),0.02)*0.176,0.069,Color("ff6c91"))
	_bud(flower+Vector3.BACK*0.03,Vector3.ONE*0.063,HEART)

func _boar() -> void:
	var hide := Color("754239")
	_bud(Vector3(0,0.624,-0.014),Vector3(0.471,0.511,0.611),hide)
	_ruff(Vector3.UP*0.971,0.258,0.379,12,PINE)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := Vector3(s*0.284,0.08,t*0.362+0.07*s)
			_bud(foot,Vector3(0.138,0.079,0.168),INK)
			rod(foot,foot+Vector3.UP*0.396,0.074,BARK,0.168,7)
		_leaf(Vector3(s*0.281,0.884,0.287),Vector3(0.27*s,0.361,-0.133),0.178,hide)
		_leaf(Vector3(s*0.298,0.91,0.324),Vector3(0.233*s,0.278,-0.101),0.107,Color("d86c47"))
		for j in 3:
			_leaf(Vector3(0,1.055,0.314-j*0.257),Vector3(s*(0.21-j*0.04),0.32-j*0.048,-0.21),0.149,MOSS)
	_bud(Vector3(0,0.696,0.343),Vector3(0.443,0.436,0.429),hide,0,14)
	_eyes(Vector3(0,0.789,0.707),0.181,0.079,HEART,0.429)
	_bud(Vector3(0,0.524,0.644),Vector3(0.337,0.216,0.294),Color("56323a"))
	_bud(Vector3(0,0.559,0.907),Vector3(0.202,0.141,0.084),Color("d96959"))
	for s: float in [-1,1]:
		_bud(Vector3(0.079*s,0.559,0.983),Vector3(0.034,0.06,0.02),INK,s*0.09)
		var elbow := Vector3(s*0.394,0.592,0.851)
		rod(Vector3(s*0.204,0.429,0.791),elbow,0.093,LINEN,0.073)
		rod(elbow,Vector3(s*0.418,0.832,0.727),0.074,CREAM,0.003)
		_leaf(Vector3(s*0.047,0.825,0.729),Vector3(s*0.325,0.123,-0.146),0.067,INK)

func _scout(archer: bool) -> void:
	var coat := PINE if archer else Color("664036")
	var scarf := Color("e44437") if not archer else MOSS
	var skin := HONEY_GOLD if archer else Color("fd912f")
	var mask := Vector3(0,1.182,0.071)
	loft(Vector3.ZERO,[[0.324,0.274,0.18,0],[0.547,0.176,0.176,0],
		[0.804,0.252,0.218,0],[0.899,0.128,0.129,0]],coat)
	loft(Vector3.ZERO,[[0.493,0.218,0.191,0],[0.57,0.21,0.19,0]],INK)
	jewel(Vector3(0,0.521,0.195),Vector3(0.078,0.075,0.021),HEART)
	for s: float in [-1,1]:
		var foot := Vector3(s*0.227,0.086,s*0.085)
		rod(foot,Vector3(s*0.113,0.475,0),0.117,INK,0.132)
		_bud(foot+Vector3.BACK*0.061,Vector3(0.146,0.086,0.212),BARK)
		var elbow := Vector3(s*0.371,0.598,0)
		var hand := Vector3(s*0.397,0.654,0.277)
		rod(Vector3(s*0.18,0.766,0),elbow,0.105,coat,0.081)
		rod(elbow,hand,0.084,BARK,0.069)
		_bud(hand,Vector3.ONE*0.098,skin)
		_ruff(Vector3(s*0.257,0.822,0),0.06,0.158,7,JADE if archer else COPPER)
		if archer:
			var branch := mask+Vector3(s*0.236,0.123,0)
			rod(branch,branch+Vector3(s*0.122,0.377,-0.114),0.065,BARK,0.017)
			_leaf(branch,Vector3(s*0.295,0.14,0),0.113,MOSS)
		else:
			var tip := mask+Vector3(s*0.363,0.509,-0.068)
			rod(mask+Vector3(s*0.191,0.151,0),tip,0.162,skin,0.009,7)
			_leaf(mask+Vector3(s*0.204,0.169,0.116),Vector3(s*0.13,0.267,-0.132),0.077,INK)
	_bud(mask,Vector3(0.368,0.309,0.334),skin,0,14)
	_bud(mask+Vector3(0,-0.111,0.234),Vector3(0.309,0.14,0.184),CREAM)
	_eyes(mask+Vector3(0,0,0.308),0.164,0.072,JADE if archer else HEART,0.36)
	for s: float in [-1,1]:
		_leaf(mask+Vector3(0.063*s,0.032,0.342),Vector3(s*0.237,0.137,-0.112),0.042,INK)
		_leaf(mask+Vector3(0.137*s,-0.057,0.302),Vector3(s*0.244,0.022,-0.124),0.055,CREAM)
	_bud(mask+Vector3(0,-0.071,0.41),Vector3(0.081,0.051,0.056),INK)
	_bud(Vector3(0,0.902,0.054),Vector3(0.349,0.138,0.322),scarf)
	_leaf(Vector3(0,0.871,0.321),Vector3(-0.109,-0.281,-0.064),0.135,scarf)
	_leaf(Vector3(-0.22,0.91,-0.075),Vector3(-0.489,0.061,-0.119),0.099,scarf)
	if archer:
		_ruff(mask+Vector3.UP*0.309,0.194,0.243,10,PINE)
		for s: float in [-1,1]:
			var grip := Vector3(0.402,0.65,0.298)
			var bend := grip+Vector3(0.128,s*0.289,0.05)
			var end := grip+Vector3(-0.074,s*0.561,0)
			rod(grip,bend,0.043,HONEY_GOLD,0.038)
			rod(bend,end,0.043,COPPER,0.012)
			rod(end,grip-Vector3.RIGHT*0.074,0.008,CREAM)
		for i in 3:
			_leaf(mask+Vector3(0,0.202,0.043),Vector3((i-1)*0.154,0.284,0.04),0.112,MOSS)
	else:
		var guard := Vector3(-0.418,0.76,0.348)
		rod(guard-Vector3.RIGHT*0.129,guard+Vector3.RIGHT*0.129,0.033,HEART)
		rod(guard,guard+Vector3(-0.259,0.459,0),0.083,STEEL,0.003,5)
		_bud(Vector3(0.392,0.637,0.39),Vector3(0.225,0.237,0.074),HONEY_GOLD)
		_bud(Vector3(0.392,0.637,0.405),Vector3(0.198,0.21,0.082),PINE)
		jewel(Vector3(0.392,0.637,0.501),Vector3(0.069,0.132,0.022),HEART)
