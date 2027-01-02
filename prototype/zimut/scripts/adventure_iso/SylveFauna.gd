class_name SylveFauna
extends SylveSkin
## Créatures des groupes en pleine 3D. Une seule surface par figurine. Les
## rencontres fixes gardent leur apparence, quel que soit leur type de combat.
const SKINS := {"Gobelin":"Araknea","Loup":"LoupSylve","Squelette":"Dryade","Troll":"Treant","Dragonnet":"Araknea"}
const ROLES := {"guard":"BrigandPins","archer":"ArcherPins","boar":"SanglierMoussu","wolf":"LoupSylve"}
const FUR := Color("46547a")
const COPPER := Color("c4652c")
const LINEN := Color("ffdfa6")

static func has(key: String) -> bool:
	return key == "LoupAlpha" or key in SKINS.values() or key in ROLES.values()

static var _models := {}

static func add_model(parent: Node3D, key: String, height: float) -> SylveRig:
	if not _models.has(key):
		var art := SylveFauna.new()
		art._bind("Base", Vector3.ZERO, "")
		art._bind("Corps", Vector3.UP*0.52, "Base")
		match key:
			"Araknea": art._spider()
			"Treant": art._tree()
			"Dryade": art._dryad()
			"LoupSylve": art._wolf()
			"LoupAlpha": art._alpha()
			"SanglierMoussu": art._boar()
			"BrigandPins", "ArcherPins": art._scout(key == "ArcherPins")
			"Mouton": art._sheep()
			"Geai": art._jay()
			_: return null
		_models[key] = art._bake()
	var rig := SylveRig.new()
	rig.configure(key, _models[key], height)
	parent.add_child(rig)
	return rig

func _spider() -> void:
	var plum := Color("493254")
	var jade := Color("16b4a1")
	_bind("Abdomen",Vector3(0,0.396,0.04))
	_bud(Vector3(0,0.44,-0.17),Vector3(0.478,0.397,0.54),INK)
	_bud(Vector3(0,0.563,-0.17),Vector3(0.52,0.364,0.522),jade)
	_bind("Tete",Vector3(0,0.36,0.251))
	_bud(Vector3(0,0.378,0.346),Vector3(0.384,0.278,0.342),plum)
	_eyes(Vector3(0,0.358,0.646),0.128,0.084,HEART,0.39,0.33)
	for s: float in [-1,1]:
		_bind("Tete")
		for i in 2:
			var bead := Vector3((0.273+0.026*i)*s,0.422-0.085*i,0.584-0.024*i)
			_bud(bead,Vector3(0.041,0.043,0.04),INK,0,7)
			jewel(bead+Vector3(0.012*s,0.006,0.028),Vector3(0.023,0.024,0.02),HEART,6)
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
			var index := j + (4 if s>0 else 0)
			_bind("Patte%d" % index,Vector3(0.27*s,0.323,z),"Base")
			rod(Vector3(0.27*s,0.323,z),knee,0.084,plum,0.064,6)
			_bud(knee,Vector3.ONE*0.088,Color("866186"),0,6)
			_bind("Tibia%d" % index,knee,"Patte%d" % index)
			rod(knee,knee.lerp(foot,0.17),0.076,Color("c49f71"),0.065,6)
			var mid := knee.lerp(foot,0.55)+Vector3.RIGHT*s*0.086
			rod(knee,mid,0.058,plum,0.085,6)
			rod(mid,foot,0.087,plum,0.003,6)
	for s: float in [-1,1]:
		_bind("Abdomen")
		var p := Vector3(0,0.722,s*0.424-0.17)
		jewel(p,Vector3(0.136,0.186,0.114),HEART)
		jewel(p+Vector3.BACK*s*0.062,Vector3(0.088,0.144,0.096),Color("ff465c"))

		for i in 3:
			var spot := Vector3(s*(0.217+0.065*i),0.846-0.034*i,-0.249+0.139*i)
			_bud(spot, Vector3(0.045,0.048,0.078),Color("70e8c1"),s*0.28,7)


## Le reflet est décalé à gauche sur les trois truffes, même de profil.
func _nose(nose: Vector3, size: Vector3) -> void:
	_bud(nose,size,INK,0,12)
	_bud(nose+size*Vector3(-0.19,0.55,0.788),size*Vector3(0.39,0.112,0.099),Color("92849a"),0.08,7)
	for s in [-1,1]:
		_bud(nose+size*Vector3(s*0.49,-0.116,0.829),size*Vector3(0.21,0.261,0.085),Color("130f22"),0.41*s,7)

func _wolf() -> void:
	_bud(Vector3(0,0.553,-0.069),Vector3(0.262,0.302,0.587),FUR)
	_bud(Vector3(0,0.66,0.254),Vector3(0.335,0.43,0.339),FUR)
	for s in [-1,1]:
		for i in 4:
			var root := Vector3(s*(0.206-0.017*i),0.937-0.049*i,0.212-i*0.117)
			_leaf(root,Vector3(0.126*s,-0.191,-0.218),0.09,Color("667b99") if i%2 else FUR)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := Vector3(0.192*s,0.075,t*0.376+0.056*s)
			var index := (2 if s>0 else 0)+(1 if t>0 else 0)
			_paw(index,foot,foot+Vector3(0,0.47,-0.04),0.091,FUR,LINEN,CREAM,t<0)
		_bind("Tete",Vector3(0,0.801,0.298))
		_bind("Oreille%d" % int(s),Vector3(s*0.166,1.103,0.462),"Tete")
		var tip := Vector3(0.275*s,1.438,0.311)
		rod(Vector3(0.163*s,1.06,0.418),tip,0.143,FUR,0.006,6)
		_leaf(Vector3(0.161*s,1.107,0.514),tip-Vector3(0.161*s,1.16,0.417),0.075,LINEN)
		_bind("Tete")
		for j in 3:
			_leaf(Vector3(0.168*s,1.02-0.09*j,0.36),Vector3(s*(0.243-0.019*j),-0.16,-0.115),0.119,FUR)
	_ruff(Vector3(0,0.869,0.288),0.22,0.236,14,PINE)
	_bud(Vector3(0,0.977,0.439),Vector3(0.319,0.301,0.326),FUR)
	_bud(Vector3(0,0.84,0.602),Vector3(0.274,0.168,0.276),CREAM)
	_eyes(Vector3(0,1.022,0.73),0.138,0.078,MOSS,0.31,0.12,0.12,0.41)
	for s: float in [-1,1]:
		_leaf(Vector3(0.129*s,0.963,0.724),Vector3(0.192*s,-0.094,-0.168),0.053,CREAM)
		_leaf(Vector3(0.131*s,0.932,0.737),Vector3(0.163*s,-0.117,-0.12),0.04,LINEN)
		_leaf(Vector3(0.025*s,1.042,0.769),Vector3(0.227*s,0.133,-0.127),0.06,INK)
		_leaf(Vector3(0.032*s,1.084,0.743),Vector3(0.216*s,0.11,-0.142),0.035,Color("aab0c2"))
		_leaf(Vector3(0.085*s,0.713,0.548),Vector3(0.263*s,-0.086,-0.109),0.09,JADE)
	_bud(Vector3(0,0.866,0.807),Vector3(0.152,0.103,0.209),CREAM)
	_nose(Vector3(0,0.911,0.982),Vector3(0.112,0.079,0.088))
	_bind("Machoire",Vector3(0,0.791,0.598),"Tete")
	_bud(Vector3(0,0.767,0.827), Vector3(0.141,0.053,0.157),INK)
	_bud(Vector3(0,0.728,0.814), Vector3(0.131,0.044,0.144),CREAM)
	_bud(Vector3(0,0.799,0.843), Vector3(0.086,0.019,0.117),Color("c14a52"))
	_bind("Tete")
	for s in [-1,1]:
		rod(Vector3(s*0.117,0.829,0.88),Vector3(s*0.104,0.738,0.894),0.035,CREAM,0.001,6)
	_bind("Corps")
	_leaf(Vector3(0,0.789,0.538),Vector3(0,-0.436,0.081),0.196,CREAM)
	jewel(Vector3(0,0.626,0.683),Vector3(0.095,0.108,0.051),HEART)
	jewel(Vector3(0,0.626,0.716),Vector3(0.063,0.078,0.033),Color("ef4337"))
	_bind("Queue",Vector3(0,0.66,-0.421))
	var tail := Vector3(0.166,0.399,-0.93)
	rod(Vector3(0,0.66,-0.421),tail,0.121,FUR,0.17,9)
	_bind("Panache",tail,"Queue")
	_bud(tail,Vector3(0.179,0.171,0.152),FUR)
	for s in [-1,1]:
		_leaf(tail+Vector3(s*0.083,0.024,0.053),Vector3(0.164*s,-0.136,-0.207),0.117,FUR)
		_leaf(tail+Vector3(s*0.073,0.093,0),Vector3(0.125*s,0.108,-0.19),0.08,CREAM)
	rod(tail,Vector3(0.282,0.57,-1.234),0.166,CREAM,0.002,9)

## Chef de meute. Les longs poils argentés dessinent une seconde silhouette
## sur la fourrure sombre. Chaque rangée reste liée au cou ou au dos.
func _alpha() -> void:
	var coat := Color("303149")
	var slate := Color("53567b")
	var silver := Color("b0c6d6")
	var frost := Color("e4f8e6")
	var ember := Color("ff563c")
	_bud(Vector3(0,0.65,-0.133),Vector3(0.319,0.333,0.694),coat,0,14)
	_bud(Vector3(0,0.736,0.293),Vector3(0.423,0.52,0.393),coat,0,12)
	_bud(Vector3(0,0.63,-0.506),Vector3(0.306,0.318,0.305),slate)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var i := (2 if s>0 else 0)+(1 if t>0 else 0)
			var foot := Vector3(0.238*s,0.086,t*0.457+s*0.059)
			_paw(i,foot,foot+Vector3(0,0.549,-0.036),0.122,slate,coat,slate,t<0)
			_bind("Pied%d" % i)
			for j in [-1,0,1]:
				var root := foot + Vector3(0.071*j,-0.009,0.138)
				rod(root,root+Vector3(0.018*j,-0.052,0.098),0.029,frost,0.002,6)
			_bind("Corps")
		for i in 5:
			var p := Vector3(s*(0.223+0.011*i),0.93-0.032*i,0.208-0.151*i)
			_leaf(p,Vector3(s*0.125,-0.238,-0.236),0.09,slate)
			_leaf(p+Vector3(s*0.025,0.02,0),Vector3(s*0.114,-0.146,-0.209),0.074,silver)
		for j in 4:
			var p := Vector3(s*(0.12+0.051*j),1.061,0.239-0.026*j)
			_leaf(p,Vector3(s*0.234,0.134-0.073*j,-0.37),0.121,silver if j%2 else slate)
			_leaf(p,Vector3(s*0.226,-0.346-0.055*j,0.112),0.15,silver if j%2 else frost)
	for j in 5:
		var root := Vector3(0,1.08-j*0.063,0.247-j*0.154)
		_leaf(root,Vector3(0,0.22-j*0.019,-0.381),0.153,slate if j%2 else silver)
	_leaf(Vector3(0,0.924,0.519),Vector3(0,-0.536,0.144),0.268,silver)
	for s in [-1,1]:
		_leaf(Vector3(s*0.154,0.953,0.563),Vector3(0.134*s,-0.509,0.002),0.134,silver)
		_leaf(Vector3(s*0.074,0.95,0.575),Vector3(0.087*s,-0.462,0.034),0.149,frost)
	_bud(Vector3(0,0.761,0.56),Vector3(0.26,0.214,0.143),frost,0,9)
	_bind("Tete",Vector3(0,0.914,0.321))
	_bud(Vector3(0,1.083,0.495),Vector3(0.382,0.36,0.361),coat,0,14)
	for s: float in [-1,1]:
		_bind("Tete")
		for j in 3:
			var p := Vector3(s*0.211,1.213-0.113*j,0.578)
			_leaf(p,Vector3(s*(0.322-0.015*j),-0.112-j*0.082,-0.252),0.14,frost if j==1 else silver)
		_leaf(Vector3(0.082*s,1.242,0.794),Vector3(0.196*s,0.212,-0.361),0.105,slate)
		_bind("Oreille%d" % int(s),Vector3(0.201*s,1.254,0.432),"Tete")
		var tip := Vector3(0.395*s,1.663,0.202)
		rod(Vector3(0.206*s,1.23,0.418),tip,0.157,coat,0.008,7)
		_leaf(Vector3(0.21*s,1.294,0.548),Vector3(s*0.16,0.313,-0.228),0.09,Color("d47864"))
		_leaf(tip+Vector3(-0.027*s,-0.074,0.055),Vector3(0.039*s,0.119,-0.083),0.036,silver)
	_bind("Tete")
	_bud(Vector3(0,0.951,0.725),Vector3(0.307,0.161,0.267),silver)
	_bud(Vector3(0,0.994,0.88),Vector3(0.208,0.129,0.253),frost,0,12)
	_nose(Vector3(0,1.021,1.093),Vector3(0.132,0.084,0.091))
	_eyes(Vector3(0,1.149,0.793),0.149,0.089,ember,0.47,-0.18,0.155)
	for s in [-1,1]:
		_arc(Vector3(0.045*s,0.952,1.112),Vector3(0.164*s,0.88,1.033),Vector3(0.193*s,0.946,0.929),0.009,slate)
		_leaf(Vector3(0.164*s,1.086,0.8),Vector3(0.222*s,-0.108,-0.189),0.04,silver)
		_leaf(Vector3(0.221*s,1.074,0.745),Vector3(0.206*s,-0.128,-0.182),0.02,frost)
		_leaf(Vector3(s*0.017,1.168,0.86),Vector3(s*0.322,0.142,-0.139),0.077,INK)
		_leaf(Vector3(s*0.046,1.226,0.843),Vector3(s*0.296,0.139,-0.175),0.045,silver)
		for j in 2:
			var fang := Vector3(s*(0.144+j*0.038),0.958,0.968-j*0.106)
			var bend := fang+Vector3(0,-0.105,0.024)
			rod(fang,bend,0.042,CREAM,0.031,7)
			rod(bend,bend+Vector3(-s*0.018,-0.101+0.057*j,-0.043),0.032,CREAM,0.001,7)
	jewel(Vector3(0,1.326,0.769),Vector3(0.079,0.123,0.052),HONEY_GOLD)
	jewel(Vector3(0,1.326,0.796),Vector3(0.053,0.093,0.054),ember)
	for s in [-1,1]:
		_leaf(Vector3(s*0.175,0.971,0.866),Vector3(s*0.188,-0.113,-0.148),0.09,frost)
	_bind("Machoire",Vector3(0,0.895,0.647),"Tete")
	_bud(Vector3(0,0.873,0.89),Vector3(0.151,0.063,0.217),INK)
	_bud(Vector3(0,0.826,0.89),Vector3(0.145,0.048,0.207),silver)
	_bud(Vector3(0,0.919,0.916),Vector3(0.114,0.029,0.149),Color("bc4248"))
	_bind("Queue",Vector3(0,0.747,-0.618))
	var elbow := Vector3(0.106,0.664,-1.052)
	rod(Vector3(0,0.747,-0.618),elbow,0.115,coat,0.181,9)
	_bind("Panache",elbow,"Queue")
	_bud(elbow,Vector3(0.196,0.196,0.207),coat)
	var end := Vector3(0.208,0.995,-1.349)
	rod(elbow,end,0.196,silver,0.105,9)
	for s in [-1,1]:
		_leaf(elbow+Vector3(0.109*s,0,0),Vector3(s*0.112,0.179,-0.316),0.137,slate)
		_leaf(end+Vector3(0.04*s,-0.087,0.027),Vector3(s*0.15,0.154,-0.208),0.127,silver)
	rod(end,end+Vector3(0.094,0.302,-0.017),0.109,frost,0.004,8)

func _tree() -> void:
	loft(Vector3.ZERO,[[0.309,0.404,0.24,0],[0.59,0.31,0.33,0],[0.99,0.371,0.291,0],[1.22,0.264,0.236,0]],BARK,9)
	for s: float in [-1,1]:
		_paw(0 if s<0 else 1, Vector3(s*0.327,0.092,0.076),Vector3(s*0.251,0.441,0),0.141,BARK,BARK,COPPER)
		_bind("Tete",Vector3(0,0.895,0))
		for i in 3:
			var p := Vector3(0.273*s,1.124,0)
			var d := Vector3(s*(0.387-i*0.123),0.109+0.156*i,0.072*(i-1))
			rod(p,p+d,0.074,BARK,0.026,6)
			_leaf(p+d,Vector3(s*0.122,0.133,-0.043),0.079,MOSS)
		_bind("Pied%d" % (0 if s<0 else 1))
		var toe := Vector3(0.35*s,0.106,0.129)
		for j in [-1,0,1]:
			rod(toe,Vector3(0.38*s+j*0.147,0.026,0.391-absf(j)*0.103),0.089,COPPER,0.028)
		_bind("Bras%d" % int(s),Vector3(0.266*s,0.868,0))
		var fist := Vector3(s*0.638,0.397,0.275)
		rod(Vector3(0.266*s,0.868,0),fist,0.17,BARK,0.132)
		_bud(fist,Vector3(0.204,0.205,0.179),COPPER)
		for j in [-1,0,1]:
			rod(fist+Vector3(j*0.109,0,0.108),fist+Vector3(j*0.14,-0.24,0.182),0.073,BARK,0.008)
		_ruff(Vector3(s*0.391,0.941,0.027),0.108,0.229,8,MOSS)
		for i in 3:
			_leaf(Vector3(s*(0.26+0.09*i),0.908,0.155),Vector3(s*0.078,-0.28+0.04*i,0.095),0.069,PINE)
		_bind("Tete")
		_arc(Vector3(0.12*s,0.741,0.316),Vector3(0.298*s,0.798,0.236),Vector3(0.279*s,0.632,0.202),0.017,COPPER)
		_leaf(Vector3(0.178*s,0.739,0.29),Vector3(0.068*s,-0.092,-0.052),0.014,HONEY_GOLD)
		rod(Vector3(0,0.903,0.343),Vector3(s*0.331,1.076,0.201),0.053,COPPER,0.089)
	_eyes(Vector3(0,0.855,0.301),0.146,0.105,HEART,0.32,-0.18)
	for i in range(-2,3):
		jewel(Vector3(i*0.073,0.638,0.334-absf(i)*0.021),Vector3(0.056,0.079,0.041),INK)
	_ruff(Vector3.UP*1.218,0.121,0.247,8,JADE)
	for i in [-1,0,1]:
		_leaf(Vector3.UP*1.183,Vector3(i*0.188,0.414-absf(i)*0.103,0.064),0.11,Color("ff8031"))
	jewel(Vector3(0,1.329,0.102),Vector3(0.081,0.14,0.046),HEART)

func _dryad() -> void:
	_bind("Tete",Vector3(0,0.849,0))
	_bind("Chevelure",Vector3(0,1.217,-0.116),"Tete")
	_bud(Vector3(0,0.982,-0.163),Vector3(0.477,0.564,0.36),PINE)
	_bind("Corps")
	_bud(Vector3(0,0.584,0),Vector3(0.192,0.309,0.159),JADE)
	_ruff(Vector3.UP*0.605,0.113,0.31,11,MOSS)
	for s: float in [-1,1]:
		_paw(0 if s<0 else 1,Vector3(s*0.136,0.069,0.062),Vector3(s*0.113,0.495,0),0.077,PINE,PINE,JADE)
		_bind("Bras%d" % int(s),Vector3(s*0.149,0.73,0))
		rod(Vector3(s*0.149,0.73,0),Vector3(s*0.373,0.478,0.099),0.077,PINE,0.051)
		_bud(Vector3(s*0.377,0.483,0.109),Vector3(0.084,0.063,0.068),LINEN)
		_bind("Tete")
		_leaf(Vector3(s*0.282,1.013,0),Vector3(0.32*s,0.137,-0.135),0.084,LINEN)
		_bind("Chevelure")
		for j in 4:
			_leaf(Vector3(s*0.292,1.339-j*0.153,-0.14),Vector3(0.263*s,-0.324,-0.027),0.132,JADE)
	_bind("Tete")
	_bud(Vector3(0,1.082,0.074),Vector3(0.38,0.342,0.348),LINEN,0,16)
	_eyes(Vector3(0,1.083,0.392),0.144,0.091,JADE,0.17,0.91,0.079,0.4)
	for s: float in [-1,1]:
		_arc(Vector3(s*0.078,1.2,0.395),Vector3(s*0.158,1.263,0.365),Vector3(s*0.235,1.203,0.3),0.012,PINE)
		_leaf(Vector3(0.177*s,1.145,0.397),Vector3(0.119*s,0.058,-0.071),0.021,INK)
		_leaf(Vector3(0.216*s,1.132,0.373),Vector3(0.083*s,0.022,-0.042),0.013,INK)
		for j in 2:
			jewel(Vector3(s*(0.219+0.036*j),1.006-0.013*j,0.377-j*0.009),Vector3(0.009,0.009,0.006),CREAM,6)
		_leaf(Vector3(s*0.232,1.373,0.228),Vector3(s*0.178,-0.523,0.008),0.112,MOSS)
		_bud(Vector3(s*0.232,1.001,0.33),Vector3(0.065,0.02,0.044),Color("ff9885"))
		_bind("Corps")
		_leaf(Vector3(0,0.868,0.147),Vector3(s*0.223,-0.188,0.012),0.083,MOSS)
		_bind("Tete")
	_bind("Corps")
	jewel(Vector3(0,0.758,0.188),Vector3(0.06,0.086,0.042),HEART)
	_bind("Tete")
	_arc(Vector3(-0.055,0.959,0.397),Vector3(0.006,0.917,0.406),Vector3(0.059,0.967,0.397),0.009,BARK)
	jewel(Vector3(0,1.007,0.417),Vector3(0.02,0.015,0.019),Color("f4b075"),5)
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
	_cap(Vector3(0.162,1.015,-0.257),0.65)
	_cap(Vector3(-0.049,0.942,-0.397),0.47)
	for s in [-1,1]:
		for i in 4:
			var leaf := Vector3(s*0.293,0.947-0.034*i,0.179-0.133*i)
			_leaf(leaf,Vector3(s*0.194,-0.192,-0.091),0.097,MOSS if i%2 else JADE)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := Vector3(s*0.284,0.08,t*0.362+0.07*s)
			var index := (2 if s>0 else 0)+(1 if t>0 else 0)
			_paw(index,foot,foot+Vector3.UP*0.413,0.116,hide,BARK,INK,t<0)
		_bind("Tete",Vector3(0,0.639,0.303))
		_bind("Oreille%d" % int(s),Vector3(s*0.281,0.884,0.287),"Tete")
		_leaf(Vector3(s*0.281,0.884,0.287),Vector3(0.27*s,0.361,-0.133),0.178,hide)
		_leaf(Vector3(s*0.298,0.91,0.324),Vector3(0.233*s,0.278,-0.101),0.107,Color("d86c47"))
		_bind("Corps")
		for j in 3:
			_leaf(Vector3(0,1.055,0.314-j*0.257),Vector3(s*(0.21-j*0.04),0.32-j*0.048,-0.21),0.149,MOSS)
	_bind("Queue",Vector3(0,0.651,-0.47))
	rod(Vector3(0,0.651,-0.47),Vector3(0.071,0.55,-0.818),0.039,BARK,0.034)
	_bud(Vector3(0.085,0.543,-0.827),Vector3(0.071,0.09,0.098),INK)
	_bind("Tete")
	_bud(Vector3(0,0.696,0.343),Vector3(0.443,0.436,0.429),hide,0,14)
	for i in range(-1,2):
		_leaf(Vector3(0.091*i,1.186,0.424),Vector3(0.112*i,-0.255+0.038*absf(i),0.275),0.105,MOSS if i else JADE)
	_eyes(Vector3(0,0.789,0.707),0.181,0.082,HEART,0.39,-0.15)
	_bud(Vector3(0,0.524,0.644),Vector3(0.337,0.216,0.294),Color("56323a"))
	_bud(Vector3(0,0.559,0.907),Vector3(0.202,0.141,0.084),Color("d96959"))
	for s: float in [-1,1]:
		_arc(Vector3(s*0.012,0.655,0.954),Vector3(s*0.103,0.687,0.96),Vector3(s*0.177,0.589,0.939),0.013,Color("ffad75"))
		_bud(Vector3(s*0.078,0.548,0.974),Vector3(0.045,0.067,0.025),Color("ae4241"),s*0.09)
		_bud(Vector3(0.079*s,0.559,0.983),Vector3(0.034,0.06,0.02),INK,s*0.09)
		for i in 3:
			_leaf(Vector3(0.246*s,0.743-i*0.067,0.589),Vector3(0.23*s,-0.156,-0.093),0.075,Color("a45537"))
		var elbow := Vector3(s*0.394,0.592,0.851)
		rod(Vector3(s*0.204,0.429,0.791),elbow,0.093,LINEN,0.073)
		rod(elbow,Vector3(s*0.418,0.832,0.727),0.074,CREAM,0.003)
		_leaf(Vector3(s*0.045,0.824,0.771),Vector3(s*0.317,0.126,-0.191),0.06,INK)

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
		_paw(0 if s<0 else 1,foot,Vector3(s*0.135,0.48,0),0.104,INK,BARK,BARK)
		_bind("Bras%d" % int(s),Vector3(s*0.18,0.766,0))
		var elbow := Vector3(s*0.371,0.598,0)
		var hand := Vector3(s*0.397,0.654,0.277)
		rod(Vector3(s*0.18,0.766,0),elbow,0.105,coat,0.081)
		_ruff(Vector3(s*0.257,0.822,0),0.06,0.158,7,JADE if archer else COPPER)
		if archer and s > 0:
			_bind("AvantBras",elbow,"Bras1")
		rod(elbow,hand,0.084,BARK,0.069)
		if archer and s < 0:
			_bind("Main",hand,"Bras-1")
		_bud(hand,Vector3.ONE*0.098,skin)
		_bind("Tete",Vector3(0,0.949,0))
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
	_eyes(mask+Vector3(0,0.016,0.31),0.164,0.079,JADE if archer else HEART,0.25 if archer else 0.39,0.46 if archer else -0.07,0.114,0.45)
	for s: float in [-1,1]:
		_leaf(mask+Vector3(0.063*s,0.043,0.342),Vector3(s*0.237,0.137,-0.112),0.042,INK)
		_leaf(mask+Vector3(0.137*s,-0.057,0.302),Vector3(s*0.244,0.022,-0.124),0.055,CREAM)
		_arc(mask+Vector3(0,-0.147,0.415),mask+Vector3(0.063*s,-0.206,0.402),
			mask+Vector3(s*0.149,-0.127 if archer or s>0 else -0.073,0.383),0.009,BARK)
		for j in 3:
			var spot := mask+Vector3(s*(0.134+0.036*j),-0.093-0.018*(j%2),0.398-0.016*j)
			_bud(spot,Vector3.ONE*0.009,BARK,0,5)
	_nose(mask+Vector3(0,-0.071,0.41),Vector3(0.081,0.051,0.056))
	rod(mask+Vector3(0,-0.102,0.424),mask+Vector3(0,-0.147,0.415),0.009,INK,0.006,5)
	_bind("Corps")
	_bud(Vector3(0,0.902,0.054),Vector3(0.349,0.138,0.322),scarf)
	_leaf(Vector3(0,0.871,0.321),Vector3(-0.109,-0.281,-0.064),0.135,scarf)
	_leaf(Vector3(-0.22,0.91,-0.075),Vector3(-0.489,0.061,-0.119),0.099,scarf)
	_bind("Queue",Vector3(0,0.47,-0.137))
	rod(Vector3(0,0.47,-0.137),Vector3(-0.233,0.344,-0.548),0.094,skin,0.145)
	_bud(Vector3(-0.233,0.344,-0.548),Vector3(0.151,0.149,0.13),skin)
	rod(Vector3(-0.233,0.344,-0.548),Vector3(-0.385,0.512,-0.778),0.149,CREAM,0.014)
	if archer:
		_bind("Corps")
		var rim := Vector3(-0.309,0.952,-0.256)
		rod(Vector3(0.057,0.418,-0.194),rim,0.087,BARK,0.116,9)
		rod(rim-Vector3.UP*0.048,rim,0.12,HONEY_GOLD,0.124,9)
		for i in range(-1,2):
			var tip := rim+Vector3(-0.164+i*0.031,0.243+i*0.029,-0.063*i)
			rod(rim,tip,0.012,LINEN)
			_leaf(tip,Vector3(-0.091,0.127,0),0.055,JADE if i else MOSS)
		_bind("Tete")
		_ruff(mask+Vector3.UP*0.309,0.194,0.243,10,PINE)
		for s: float in [-1,1]:
			var grip := Vector3(0.402,0.65,0.298)
			_bind("Arc",grip,"AvantBras")
			var bend := grip+Vector3(0.128,s*0.289,0.05)
			var end := grip+Vector3(-0.074,s*0.561,0)
			rod(grip,bend,0.043,HONEY_GOLD,0.038)
			rod(bend,end,0.043,COPPER,0.012)
			var index := v.size()
			var center := grip-Vector3.RIGHT*0.074
			rod(end,center,0.011,CREAM)
			_bind("Corde",center,"Arc")
			for j in range(index,v.size()):
				if v[j].distance_to(center)<0.04:
					_owner[j] = _ids["Corde"]
		_bind("Tete")
		for i in 3:
			_leaf(mask+Vector3(0,0.202,0.043),Vector3((i-1)*0.154,0.284,0.04),0.112,MOSS)
	else:
		var guard := Vector3(-0.418,0.76,0.348)
		_bind("Lame",Vector3(-0.397,0.654,0.277),"Bras-1")
		rod(Vector3(-0.397,0.654,0.277),guard,0.03,BARK)
		rod(guard-Vector3.RIGHT*0.129,guard+Vector3.RIGHT*0.129,0.033,HEART)
		rod(guard,guard+Vector3(-0.259,0.459,0),0.083,STEEL,0.003,5)
		_bind("Bras1")
		_bud(Vector3(0.392,0.637,0.39),Vector3(0.225,0.237,0.074),HONEY_GOLD)
		_bud(Vector3(0.392,0.637,0.405),Vector3(0.198,0.21,0.082),PINE)
		jewel(Vector3(0.392,0.637,0.501),Vector3(0.069,0.132,0.022),HEART)
