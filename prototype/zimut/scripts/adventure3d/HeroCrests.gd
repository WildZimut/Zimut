class_name HeroCrests
extends RefCounted
## Coiffures des six modèles GLB. Les ornements sont intégrés à la chevelure
## pour disparaître sous la coiffe, sans surface ni squelette supplémentaire.
const IVORY := Color("fff1bf")
const HONEY := Color("e49d48")
const TEAL := Color("207d79")

static func draw(a: HeroMetalwork) -> void:
	match a.hero:
		"Chasseur":
			# Deux rémiges barrées prises dans la queue haute.
			var root := Vector3(-0.219, 2.035, 0.195)
			_feather(a, root, Vector3(-0.28, 0.23, -0.143), TEAL)
			_feather(a, root, Vector3(-0.17, 0.28, -0.083), Color("62c49b"))
			a.jewel(root, Vector3(0.055, 0.069, 0.048), Color("80362b"), 6)
			a.jewel(root + Vector3.BACK * 0.035, Vector3(0.036, 0.048, 0.022), HONEY)
		"Heal":
			# Corolle de six pétales repliés autour d'un cœur ambré.
			var root := Vector3(-0.257, 2.009, 0.209)
			leaf(a, root, Vector3(-0.16, 0.114, -0.08), 0.053, TEAL)
			leaf(a, root, Vector3(-0.14, -0.058, -0.038), 0.043, Color("49bfa9"))
			for i in 6:
				var t := TAU * float(i) / 6.0 + 0.18
				var dir := Vector3(cos(t), sin(t), cos(t) * 0.29)
				leaf(a, root, dir * (0.124 if i%2 else 0.103), 0.043, Color("fff9e7"), 0.42)
			a.jewel(root + Vector3.BACK * 0.036, Vector3(0.043, 0.043, 0.028), HONEY, 8)
			a.jewel(root + Vector3(-0.009, 0.009, 0.056), Vector3.ONE * 0.014, IVORY)
		"Sylvain":
			# Rameau de chêne en diagonale, écho à l'angle des oreilles.
			var root := Vector3(0.214, 1.979, 0.224)
			leaf(a, root, Vector3(0.257, 0.097, -0.17), 0.052, Color("177652"))
			leaf(a, root, Vector3(0.181, 0.25, -0.109), 0.065, Color("70ad32"))
			leaf(a, root, Vector3(0.042, 0.218, 0.01), 0.05, Color("bad64c"))
			for i in 3:
				var p := root + Vector3(0.034*i, 0.017*(i%2), -0.028*i+0.026)
				a.jewel(p, Vector3.ONE * (0.029 if i == 0 else 0.023), Color("fc6330"), 7)
		"Assassin":
			# Deux mèches carmin en contre-courbe de la frange violette.
			_lock(a, [Vector3(-0.02,2.104,0.262), Vector3(-0.119,2.068,0.299),
				Vector3(-0.233,2.052,0.278), Vector3(-0.342,2.089,0.188),
				Vector3(-0.416,2.162,0.072)], [0.008,0.036,0.048,0.033,0.001], Color("a6234a"), Color("ff665a"))
			_lock(a, [Vector3(-0.092,2.005,0.291), Vector3(-0.201,1.987,0.28),
				Vector3(-0.318,2.018,0.229), Vector3(-0.383,2.06,0.178)],
				[0.006,0.017,0.018,0.001], Color("581e46"), Color("d63a54"))
		"Mage":
			# Cristal bifide sur les deux tempes, le front reste dégagé.
			for s: float in [-1,1]:
				var root := Vector3(0.275*s,1.987,0.133)
				_lock(a, [root, Vector3(0.334*s,2.052,0.155), Vector3(0.366*s,2.144,0.113),
					Vector3(0.356*s,2.244,0.043)], [0.047,0.065,0.04,0.001], Color("69388c"), Color("edbaff"))
				leaf(a, root, Vector3(s*0.177,0.088,-0.072), 0.042, Color("a96efa"))
				a.jewel(root + Vector3.BACK * 0.035, Vector3(0.032,0.064,0.026), Color("ffc569"))
			a.jewel(Vector3(0,1.951,0.233), Vector3(0.021,0.041,0.014), Color("7a39ad"))
		"Tank":
			# Mèches en éventail et favoris taillés en pointe.
			for s: float in [-1,1]:
				var tie := Vector3(s*0.163,1.52,0.314)
				_lock(a, [Vector3(s*0.207,1.677,0.205), Vector3(s*0.179,1.59,0.3),
					tie, Vector3(s*0.141,1.441,0.333), Vector3(s*0.104,1.362,0.315)],
					[0.025,0.056,0.042,0.051,0.001], Color("c2aec1"), Color("fff5d5"))
				a.rod(tie-Vector3.UP*0.026, tie+Vector3.UP*0.025, 0.053, Color("254377"), 0.056, 9)
				a.rod(tie+Vector3.UP*0.008, tie+Vector3.UP*0.019, 0.057, HONEY, 0.057, 9)
				_lock(a, [Vector3(s*0.205,2.016,0.158), Vector3(s*0.299,2.029,0.149),
					Vector3(s*0.382,2.063,0.081), Vector3(s*0.469,2.165,-0.016)],
					[0.044,0.073,0.049,0.001], Color("a79cac"), Color("fff6df"))
				_lock(a, [Vector3(s*0.264,1.97,0.119), Vector3(s*0.303,1.914,0.121),
					Vector3(s*0.393,1.91,0.069), Vector3(s*0.431,1.961,0.025)],
					[0.041,0.047,0.024,0.001], Color("9693ad"), Color("f5edda"))

## Quatre arêtes continues, avec une ombre et un filet clair le long de la nervure.
static func _lock(a: HeroMetalwork, path: Array, widths: Array, base: Color, tip: Color) -> void:
	var previous: Array[Vector3] = []
	for i in path.size():
		var dir: Vector3 = path[mini(i+1,path.size()-1)] - path[maxi(i-1,0)]
		var side := dir.cross(Vector3.BACK).normalized() * float(widths[i])
		var ridge := side.cross(dir.normalized()) * 0.73
		var p: Vector3 = path[i]
		var ring: Array[Vector3] = [p+side,p+ridge,p-side,p-ridge]
		if i > 0:
			var center: Vector3 = (p+path[i-1])*0.5
			for j in 4:
				var c := base.lerp(tip, float(i)/path.size() * (0.95 if j==1 else 0.57))
				if j == 0 or j == 3:
					c = c.darkened(0.27)
				a.facet(previous[j-1],previous[j],ring[j],center,c)
				a.facet(previous[j-1],ring[j-1],ring[j],center,c)
		if i == 0 or i == path.size()-1:
			var inside: Vector3 = path[1 if i == 0 else i-1]
			a.facet(ring[0],ring[1],ring[2],inside,base)
			a.facet(ring[2],ring[3],ring[0],inside,base)
		previous = ring

static func leaf(a: HeroMetalwork, root: Vector3, direction: Vector3, width: float, color: Color, roundness: float = 0.04) -> void:
	var curl := direction.cross(Vector3.BACK).normalized()*width*0.24
	_lock(a, [root, root+direction*0.34+curl, root+direction*0.69+curl, root+direction],
		[width*0.12,width,width*0.87,width*roundness], color.darkened(0.29), color.lightened(0.31))

static func _feather(a: HeroMetalwork, root: Vector3, d: Vector3, color: Color) -> void:
	var side := d.cross(Vector3.BACK).normalized()
	var curve := side*0.039
	_lock(a, [root, root+d*0.31+curve, root+d*0.59+curve, root+d*0.74+curve*0.8, root+d],
		[0.009,0.049,0.046,0.031,0.001], color.darkened(0.25), color.lightened(0.25))
	var p := root+d*0.38+curve+Vector3.BACK*0.037
	a.rod(root, p, 0.009, HONEY, 0.007, 5)
	a.rod(p, root+d, 0.007, IVORY, 0.001, 5)
