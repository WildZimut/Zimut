class_name HeroCrests
extends RefCounted
## Coiffures des six modèles GLB. Les ornements sont intégrés à la chevelure
## pour disparaître sous la coiffe, sans surface ni squelette supplémentaire.
const IVORY := Color("fff1bf")
const HONEY := Color("e49d48")
const TEAL := Color("207d79")

static func draw(a: HeroMetalwork) -> void:
	_strands(a)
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
				a.rod(root + dir*0.026 + Vector3.BACK*0.035, root + dir*0.084 + Vector3.BACK*0.022,
					0.009, Color("f5b578"), 0.001, 5)
			a.jewel(root + Vector3.BACK * 0.036, Vector3(0.043, 0.043, 0.028), HONEY, 8)
			a.jewel(root + Vector3(-0.009, 0.009, 0.056), Vector3.ONE * 0.014, IVORY)
		"Sylvain":
			# Rameau de chêne en diagonale, écho à l'angle des oreilles.
			var root := Vector3(0.214, 1.979, 0.224)
			leaf(a, root, Vector3(0.257, 0.097, -0.17), 0.052, Color("177652"))
			leaf(a, root, Vector3(0.181, 0.25, -0.109), 0.065, Color("70ad32"))
			leaf(a, root, Vector3(0.042, 0.218, 0.01), 0.05, Color("bad64c"))
			for vein: Vector3 in [Vector3(0.257,0.097,-0.17),Vector3(0.181,0.25,-0.109),Vector3(0.042,0.218,0.01)]:
				var mid := root + vein*0.50 + Vector3.BACK*0.04
				a.rod(root,mid,0.007,IVORY,0.005,5)
				a.rod(mid,root + vein,0.005,IVORY,0.001,5)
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
				a.jewel(root + Vector3.BACK * 0.055, Vector3(0.019,0.039,0.015), Color("7627b0"))
				a.jewel(root + Vector3(0,0.008,0.067), Vector3(0.008,0.022,0.008), IVORY)
				_stroke(a, Color("ffd8ff"), 5.3, [
					Vector3(338*s,2064,204), Vector3(362*s,2121,169), Vector3(365*s,2161,141), Vector3(356*s,2244,44)])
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
				a.jewel(tie+Vector3.BACK*0.054, Vector3(0.024,0.030,0.009), HONEY)
				a.jewel(tie+Vector3.BACK*0.061, Vector3(0.013,0.019,0.006), Color("68ddf3"))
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

## Les filets sont inclus dans la surface du visage ou de la chevelure.
## Points en millimètres dans la pose de référence des six GLB, axe +Z vers le regard.
## La crête plus claire donne une arête fine même de trois quarts.
static func _stroke(a: HeroMetalwork, tint: Color, radius: float, path: Array[Vector3]) -> void:
	# Échantillons intermédiaires pour lisser les virages sans lisser la coiffure.
	var curve := PackedVector3Array()
	for i in range(path.size()-1):
		curve.append(path[i])
		curve.append(path[i].cubic_interpolate(path[i+1], path[maxi(0,i-1)], path[mini(i+2,path.size()-1)], 0.5))
	curve.append(path[-1])
	for i in curve.size():
		var p := curve[i] * 0.001
		var d := curve[mini(i+1,curve.size()-1)] - curve[maxi(i-1,0)]
		var side := d.cross(Vector3.BACK).normalized()
		var u := float(i) / float(curve.size()-1)
		var width := radius * 0.001 * (0.03 + 0.97*sin(PI*u))
		var n := Vector3(p.x*1.6, (p.y-1.85)*1.3, 1.0).normalized()
		var j := a.v.size()
		a.vertex(p-width*side, n, tint.darkened(0.23))
		a.vertex(p+n*width*0.52, n, tint)
		a.vertex(p+width*side, n, tint.darkened(0.09))
		if i > 0:
			for k in [j,j+1]:
				a.triangle(k-3,k-2,k)
				a.triangle(k-2,k+1,k)

static func _strands(a: HeroMetalwork) -> void:
	match a.hero:
		"Tank":
			_stroke(a, Color("fff7da"), 10.0, [
				Vector3(-300,2053,169), Vector3(-287,2050,187), Vector3(-275,2047,212), Vector3(-221,2067,247),
				Vector3(-168,2086,270), Vector3(-121,2109,282), Vector3(-74,2132,281), Vector3(-44,2123,294),
				Vector3(-14,2113,283)])
			_stroke(a, Color("9c86a9"), 7.9, [
				Vector3(-333,2019,172), Vector3(-296,2011,213), Vector3(-260,2003,246), Vector3(-208,2022,275),
				Vector3(-156,2040,287), Vector3(-91,2072,297)])
			_stroke(a, Color("fff8d5"), 7.4, [
				Vector3(38,2207,267), Vector3(109,2192,301), Vector3(133,2155,304), Vector3(137,2084,293),
				Vector3(108,2000,272)])
		"Chasseur":
			_stroke(a, Color("ffaf59"), 9.0, [
				Vector3(-308,1937,143), Vector3(-259,1953,223), Vector3(-211,1968,265), Vector3(-188,2000,282),
				Vector3(-165,2031,288), Vector3(-142,2056,296), Vector3(-119,2081,293), Vector3(-95,2096,290),
				Vector3(-71,2110,276)])
			_stroke(a, Color("961c32"), 9.5, [
				Vector3(-245,1916,221), Vector3(-221,1928,240), Vector3(-197,1939,252), Vector3(-172,1965,267),
				Vector3(-147,1990,277), Vector3(-100,2057,282)])
			_stroke(a, Color("ff9651"), 7.0, [
				Vector3(3,2155,314), Vector3(94,2115,334), Vector3(116,2065,337), Vector3(99,1991,330),
				Vector3(74,1949,315), Vector3(48,1907,293)])
			_stroke(a, Color("ffad5c"), 8.9, [
				Vector3(203,2090,283), Vector3(212,2057,298), Vector3(221,2024,298), Vector3(233,1983,296),
				Vector3(245,1941,287), Vector3(273,1912,275), Vector3(301,1882,256), Vector3(310,1883,256)])
		"Assassin":
			_stroke(a, Color("9561ac"), 10.0, [
				Vector3(-347,2034,193), Vector3(-297,2030,235), Vector3(-248,2026,257), Vector3(-209,2039,273),
				Vector3(-171,2052,284), Vector3(-125,2076,301), Vector3(-80,2100,309), Vector3(3,2114,302),
				Vector3(68,2104,281)])
			_stroke(a, Color("ce3b68"), 7.6, [
				Vector3(-245,1954,231), Vector3(-221,1957,255), Vector3(-197,1960,274), Vector3(-147,1977,297),
				Vector3(-98,1994,308), Vector3(-41,2028,312), Vector3(16,2062,300), Vector3(32,2063,296),
				Vector3(48,2063,286)])
			_stroke(a, Color("7d568b"), 7.4, [
				Vector3(-222,2150,249), Vector3(-166,2175,272), Vector3(-111,2199,277), Vector3(-72,2205,285),
				Vector3(-34,2211,279), Vector3(6,2197,279), Vector3(45,2183,272)])
			_stroke(a, Color("f56177"), 7.4, [
				Vector3(135,2095,218), Vector3(151,2070,205), Vector3(167,2044,211), Vector3(178,2026,213),
				Vector3(188,2008,206), Vector3(203,1997,199), Vector3(217,1986,185)])
		"Heal":
			_stroke(a, Color("ffeda3"), 12.0, [
				Vector3(-338,1926,136), Vector3(-300,1924,171), Vector3(-263,1921,193), Vector3(-235,1941,215),
				Vector3(-208,1961,228), Vector3(-185,2015,235), Vector3(-168,2036,232), Vector3(-151,2056,224)])
			_stroke(a, Color("fff5ad"), 9.5, [
				Vector3(-105,2066,248), Vector3(-69,2068,277), Vector3(-34,2070,292), Vector3(9,2046,304),
				Vector3(52,2021,308), Vector3(99,2003,303), Vector3(145,1984,285), Vector3(178,1983,265),
				Vector3(210,1981,239)])
			_stroke(a, Color("d68839"), 8.9, [
				Vector3(-24,2026,288), Vector3(12,2008,294), Vector3(47,1989,294), Vector3(81,1979,295),
				Vector3(114,1968,285), Vector3(143,1964,278), Vector3(171,1960,265)])
			_stroke(a, Color("ffed9c"), 8.9, [
				Vector3(-56,2117,240), Vector3(-17,2137,239), Vector3(22,2156,231), Vector3(75,2160,227),
				Vector3(127,2163,214), Vector3(162,2151,210), Vector3(196,2138,199)])
		"Mage":
			_stroke(a, Color("f9e4ff"), 8.7, [
				Vector3(-288,2020,150), Vector3(-281,2022,159), Vector3(-246,2035,190), Vector3(-211,2048,199),
				Vector3(-177,2051,204), Vector3(-143,2054,225)])
			_stroke(a, Color("fff6dc"), 8.1, [
				Vector3(-54,2100,279), Vector3(-37,2132,275), Vector3(-21,2164,250), Vector3(32,2207,220),
				Vector3(109,2223,189), Vector3(169,2210,158)])
			_stroke(a, Color("e5c1fa"), 8.1, [
				Vector3(57,2043,242), Vector3(122,2097,241), Vector3(155,2106,236), Vector3(187,2114,222),
				Vector3(226,2108,201), Vector3(265,2102,174)])
		"Sylvain":
			_stroke(a, Color("ee9042"), 11.0, [
				Vector3(-321,1926,136), Vector3(-287,1928,172), Vector3(-253,1929,189), Vector3(-218,1971,213),
				Vector3(-176,2032,244), Vector3(-149,2045,263), Vector3(-123,2058,266)])
			_stroke(a, Color("ffbd5b"), 8.7, [
				Vector3(-95,2125,233), Vector3(-57,2127,254), Vector3(-20,2129,269), Vector3(25,2109,283),
				Vector3(70,2089,291), Vector3(111,2055,293), Vector3(151,2020,286), Vector3(178,1971,270),
				Vector3(205,1922,232)])
			_stroke(a, Color("df7233"), 8.1, [
				Vector3(-29,2059,266), Vector3(-7,2051,284), Vector3(14,2042,295), Vector3(32,2023,300),
				Vector3(49,2003,299), Vector3(43,1977,296), Vector3(36,1950,288)])
			_stroke(a, Color("ffd375"), 8.1, [
				Vector3(69,2146,263), Vector3(137,2119,263), Vector3(183,2082,258), Vector3(195,2063,259),
				Vector3(207,2044,255)])

static func features(a: HeroMetalwork) -> void:
	match a.hero:
		"Tank":
			for s: float in [-1,1]:
				_stroke(a, Color("fff4db"), 7.0, [
					Vector3(19*s,1855,238), Vector3(43*s,1870,279), Vector3(67*s,1884,282), Vector3(96*s,1899,294),
					Vector3(124*s,1913,288), Vector3(148*s,1921,280), Vector3(171*s,1928,267), Vector3(207*s,1920,233)])
				_stroke(a, Color("c4a4b7"), 7.5, [
					Vector3(77*s,1619,349),
					Vector3(79*s,1589,361), Vector3(73*s,1553,377), Vector3(67*s,1517,386), Vector3(55*s,1488,395),
					Vector3(43*s,1459,389)])
				_stroke(a, Color("903e37"), 5.2, [
					Vector3(157*s,1781,211), Vector3(179*s,1784,197), Vector3(198*s,1796,178)])
		"Chasseur":
			for s: float in [-1,1]:
				_stroke(a, Color("ffdab1"), 7.0, [
					Vector3(104*s,1755,213), Vector3(132*s,1754,203), Vector3(166*s,1759,182), Vector3(187*s,1768,163)])
				_stroke(a, Color("cc6137"), 5.5, [
					Vector3(68*s,1857,219), Vector3(111*s,1878,208), Vector3(156*s,1881,187), Vector3(189*s,1869,162)])
				_stroke(a, Color("ffad80"), 5.2, [
					Vector3(33*s,1690,215), Vector3(69*s,1694,208), Vector3(83*s,1700,206)])
		"Assassin":
			for s: float in [-1,1]:
				_stroke(a, Color("622a55"), 3.8, [
					Vector3(82*s,1779,209), Vector3(139*s,1770,191), Vector3(176*s,1783,168), Vector3(215*s,1810,132)])
				_stroke(a, Color("ac447c"), 3.0, [
					Vector3(136*s,1765,194), Vector3(158*s,1748,182), Vector3(180*s,1747,164), Vector3(201*s,1751,141)])
				_stroke(a, Color("592448"), 2.8, [
					Vector3(24*s,1844,224), Vector3(47*s,1854,239), Vector3(70*s,1863,242), Vector3(117*s,1882,231),
					Vector3(159*s,1894,215)])
		"Heal":
			for s: float in [-1,1]:
				_stroke(a, Color("ffe2b7"), 5.5, [
					Vector3(106*s,1753,209), Vector3(142*s,1750,196), Vector3(174*s,1756,175), Vector3(194*s,1768,156)])
				_stroke(a, Color("ffb281"), 4.3, [
					Vector3(139*s,1750,197), Vector3(148*s,1745,192), Vector3(165*s,1745,184)])
				_stroke(a, Color("db8040"), 4.1, [
					Vector3(81*s,1897,241), Vector3(123*s,1909,234), Vector3(176*s,1906,208), Vector3(201*s,1893,186)])
		"Mage":
			for s: float in [-1,1]:
				_stroke(a, Color("fff3de"), 4.0, [
					Vector3(25*s,1859,264), Vector3(53*s,1872,274), Vector3(81*s,1885,277), Vector3(149*s,1902,255),
					Vector3(178*s,1912,237), Vector3(207*s,1921,166)])
				_stroke(a, Color("8c536e"), 3.2, [
					Vector3(89*s,1760,213), Vector3(115*s,1758,214), Vector3(140*s,1756,205), Vector3(173*s,1761,190),
					Vector3(186*s,1767,175), Vector3(198*s,1772,166)])
				_stroke(a, Color("eadcfa"), 3.0, [
					Vector3(18*s,1604,241), Vector3(13*s,1579,248), Vector3(22*s,1536,238), Vector3(20*s,1523,236),
					Vector3(18*s,1509,223)])
		"Sylvain":
			for s: float in [-1,1]:
				_stroke(a, Color("287240"), 7.0, [
					Vector3(127*s,1774,197), Vector3(166*s,1777,179), Vector3(191*s,1792,161), Vector3(213*s,1817,143)])
				_stroke(a, Color("91c23c"), 5.1, [
					Vector3(138*s,1763,197), Vector3(179*s,1760,175), Vector3(204*s,1769,152), Vector3(232*s,1795,117)])
