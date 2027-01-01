class_name HeroMetalwork
extends RefCounted
## Petites pièces opaques, une surface par articulation. Couleurs sRGB.
## L'alpha des sommets code la finition (1 mat, 0 métal), jamais la transparence.
const GOLD := Color("dba25800")
const STEEL := Color("abbfda00")
const DARK := Color("3b405600")
const GRIP := Color("572e2a")
const PALE := Color("fce2a000")
const PALETTES := {
	"Tank": ["243f68","6cb6fa","334f81"],
	"Chasseur": ["294939","ff8740","986042"],
	"Assassin": ["39243e","fa5166","504660"],
	"Heal": ["155963","54f4e1","52aca7"],
	"Mage": ["402d66","c695ff","686290"],
	"Sylvain": ["214e43","bcf261","739781"],
}

var cloth: Color
var gem: Color
var plate: Color
var hero: String
var v := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
static var cache := {}

func _init(classe: String, kind: String = "fer") -> void:
	hero = classe
	var palette: Array = PALETTES[classe]
	cloth = Color(palette[0])
	gem = Color(String(palette[1]) + "4d")
	plate = Color(String(palette[2]) + "00")
	if kind == "cuir":
		plate = Color("935035")
	elif kind == "tissu":
		plate = cloth.lightened(0.13)

func finish() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return m

func piece(parent: Node3D, label: String, key: String, draw: Callable) -> MeshInstance3D:
	var id := hero + "/" + key
	if not cache.has(id):
		v.clear()
		normals.clear()
		colors.clear()
		indices.clear()
		draw.call()
		cache[id] = finish()
	var node := HeroGlb.attach(parent,cache[id],Vector3.ZERO,label)
	node.material_override = HeroGlb.cel(true,Color.WHITE,true,0.55,true)
	return node

func vertex(p: Vector3, n: Vector3, c: Color) -> void:
	v.append(p)
	normals.append(n)
	colors.append(c)

func triangle(i: int, j: int, k: int) -> void:
	var cross := (v[k]-v[i]).cross(v[j]-v[i])
	if cross.length_squared() < 1e-16:
		return
	if cross.dot(normals[i]+normals[j]+normals[k]) > 0:
		indices.append_array([i,j,k])
	else:
		indices.append_array([i,k,j])

func facet(a: Vector3, b: Vector3, c: Vector3, center: Vector3, color: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.dot((a+b+c)/3.0-center) < 0:
		normal = -normal
	var start := v.size()
	vertex(a,normal,color)
	vertex(b,normal,color)
	vertex(c,normal,color)
	triangle(start,start+1,start+2)

## Juxtaposition de sections elliptiques [hauteur, rayon X, rayon Z, décalage Z].
func loft(origin: Vector3, rows: Array, color: Color, sides: int = 16, basis: Basis = Basis.IDENTITY) -> void:
	var start := v.size()
	for j in range(rows.size()):
		var row: Array = rows[j]
		var lo: Array = rows[maxi(0,j-1)]
		var hi: Array = rows[mini(rows.size()-1,j+1)]
		for i in range(sides):
			var a := TAU*i/sides
			var x := cos(a)
			var z := sin(a)
			var p := Vector3(x*row[1],row[0],z*row[2]+row[3])
			var tangent := Vector3(-z*row[1],0,x*row[2])
			var slope := Vector3(x*(hi[1]-lo[1]),hi[0]-lo[0],z*(hi[2]-lo[2])+hi[3]-lo[3])
			vertex(origin+basis*p,basis*slope.cross(tangent).normalized(),color)
		if j == 0: continue
		for i in range(sides):
			var k := start+j*sides+i
			var l := start+j*sides+(i+1)%sides
			triangle(k-sides,k,l)
			triangle(k-sides,l,l-sides)
	for j: int in [0,rows.size()-1]:
		var center := origin+basis*Vector3(0,rows[j][0],rows[j][3])
		var inside := center+basis.y*(0.01 if j==0 else -0.01)
		for i in range(sides):
			facet(center,v[start+j*sides+i],v[start+j*sides+(i+1)%sides],inside,color)

func rod(a: Vector3, b: Vector3, radius: float, color: Color, end: float = -1.0, sides: int = 8) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.RIGHT).normalized()
	var r := radius if end < 0 else end
	loft(a,[[0,radius,radius,0],[a.distance_to(b),r,r,0]],color,sides,Basis(x,axis,x.cross(axis)))

## Pierre taillée / bosse du bouclier. Pointe et table ont des normales distinctes.
func jewel(p: Vector3, size: Vector3, color: Color, sides: int = 4) -> void:
	for i in range(sides):
		var a := TAU*i/sides
		var b := TAU*(i+1)/sides
		var u := size*Vector3(cos(a),sin(a),0)
		var w := size*Vector3(cos(b),sin(b),0)
		var h := Vector3.BACK*size.z
		facet(p+u,p+w,p+h,p,color)
		facet(p+u,p+w,p-h,p,color.darkened(0.18))

func setting(p: Vector3, r: float) -> void:
	jewel(p,Vector3(r,r*1.22,r*0.52),GOLD)
	jewel(p+Vector3.BACK*r*0.26,Vector3(r*0.66,r*0.86,r*0.64),gem)

func handle(y0: float, y1: float, radius: float) -> void:
	rod(Vector3.UP*y0,Vector3.UP*y1,radius,GRIP)
	for y in [y0,y1]:
		rod(Vector3.UP*(y-0.014),Vector3.UP*(y+0.014),radius*1.22,GOLD)
	for i in range(1,6):
		var y := lerpf(y0,y1,i/6.0)
		rod(Vector3.UP*y,Vector3.UP*(y+0.012),radius*1.04,Color("a3603e"))

func blade(kind: String) -> void:
	var length := 0.41 if kind in ["dagger","dual"] else (0.90 if kind=="greatsword" else 0.64)
	var width := 0.086 if kind=="greatsword" else (0.045 if kind=="dagger" else 0.058)
	handle(-0.109,0.12,0.032)
	jewel(Vector3(0,0.147,0),Vector3(0.053,0.056,0.043),GOLD,6)
	for s: float in [-1,1]:
		var tip := Vector3(s*width*2.35,-0.078,0)
		rod(Vector3(0,-0.107,0),tip,0.037,GOLD,0.018)
		rod(tip,tip+Vector3(s*0.026,-0.043,0),0.019,PALE,0.004)
		var prev := Vector3.ZERO
		for row: Array in [[0,0.78],[0.12,1.21],[0.21,0.88],[0.78,0.68],[1,0]]:
			var edge := Vector3(s*width*row[1],-0.122-length*row[0],0)
			if prev != Vector3.ZERO:
				for side: float in [-1,1]:
					var center := Vector3(0,(prev.y+edge.y)*0.5,0)
					var a := Vector3(0,prev.y,side*0.026*absf(prev.x)/width)
					var b := Vector3(0,edge.y,side*0.026*row[1])
					var c := prev.lerp(a,0.21)
					var d := edge.lerp(b,0.21)
					var steel := STEEL if s>0 else Color("6181a000")
					facet(a,b,c,center,steel)
					facet(b,c,d,center,steel)
					facet(c,d,prev,center,Color("edf7ff00"))
					facet(d,prev,edge,center,Color("edf7ff00"))
			prev = edge
	setting(Vector3(0,-0.124,0.032),0.051)
	if hero=="Assassin" and kind=="dual":
		for side: float in [-1,1]:
			var root := Vector3(0,-0.25,side*0.026)
			rod(root,Vector3(0,-0.455,side*0.013),0.008,cloth,0.001,5)
		rod(Vector3.UP*0.126,Vector3.UP*0.15,0.051,cloth,0.049,8)
		setting(Vector3(0,0.15,0.041),0.024)

func spear() -> void:
	rod(Vector3(0,-0.68,0),Vector3(0,0.618,0),0.025,GRIP,0.032,10)
	handle(-0.18,0.18,0.031)
	rod(Vector3(0,-0.717,0),Vector3(0,-0.625,0),0.008,STEEL,0.033)
	rod(Vector3(0,0.505,0),Vector3(0,0.609,0),0.035,GOLD,0.048)
	jewel(Vector3(0,0.728,0),Vector3(0.086,0.208,0.033),STEEL)
	setting(Vector3(0,0.60,0.037),0.034)

## Cristaux avec faces colorées, table plus claire et culasse ombrée.
const FOCUS := Vector3(0,0.939,0)
const FERRULE := 1.073

func crystal(p: Vector3, r: float, height: float, orb: bool) -> void:
	var rings := [[-1.0,0.06],[-0.66,0.73],[0.06,1.0],[0.71,0.73],[0.98,0.28]] if orb else [[-1.0,0.01],[-0.18,1.0],[0.03,0.96],[1.0,0.01]]
	var sides := 9 if orb else 6
	var last := PackedVector3Array()
	for j in range(rings.size()):
		var ring := PackedVector3Array()
		for i in range(sides):
			var t := TAU*i/sides+0.29*j
			ring.append(p+Vector3(cos(t)*r*rings[j][1],height*rings[j][0],sin(t)*r*rings[j][1]))
		if j>0:
			for i in range(sides):
				var t := float(j)/rings.size()
				var c := gem.darkened(0.52*(1.0-t)).lightened(0.19*t)
				facet(last[i-1],last[i],ring[i],p,c)
				facet(last[i-1],ring[i],ring[i-1],p,c.lightened(0.09 if i%3 else 0.3))
		last = ring
	# La facette haute de la sphère a une table plate.
	for i in range(1,sides-1):
		facet(last[0],last[i],last[i+1],p,gem.lightened(0.42))

func staff() -> void:
	var heal := hero=="Heal"
	var wood := Color("85482b") if heal else Color("4a2d37")
	loft(Vector3.ZERO,[[-FERRULE,0.022,0.022,0],[-0.68,0.028,0.028,0],[-0.25,0.031,0.031,0],[0.37,0.034,0.034,0],[0.67,0.042,0.042,0]],wood,9)
	handle(-0.141,0.145,0.037)
	loft(Vector3.ZERO,[[-FERRULE,0.036,0.036,0],[-FERRULE+0.024,0.046,0.046,0],[-FERRULE+0.116,0.029,0.029,0],[-FERRULE+0.133,0.035,0.035,0]],GOLD,9)
	loft(Vector3.ZERO,[[0.59,0.045,0.045,0],[0.62,0.065,0.065,0],[0.65,0.044,0.044,0],[0.71,0.062,0.062,0],[0.754,0.085,0.085,0]],GOLD,9)
	for s: float in [-1,1]:
		var root := Vector3(0,0.721,0)
		if heal:
			var prev := root
			var radius := 0.058
			for i in range(1,10):
				var a := i*0.287
				var next := Vector3(s*0.172*sin(a),0.914-0.193*cos(a),0)
				var tip := lerpf(0.055,0.002,pow(i/9.0,2))
				rod(prev,next,radius,GOLD,tip)
				radius = tip
				prev = next
		else:
			var fork := Vector3(s*0.155,0.858,0)
			rod(root,fork,0.054,wood,0.037)
			rod(fork-Vector3.UP*0.016,fork+Vector3.UP*0.042,0.052,GOLD,0.044)
			crystal(fork+Vector3.UP*0.10,0.041,0.083,false)
	crystal(FOCUS,0.136 if heal else 0.129,0.144 if heal else 0.204,heal)
	setting(Vector3(0,0.725,0.047),0.062)
	if hero in ["Heal","Mage"]:
		# Deux nervures continues depuis le serti, alignées sur le bois.
		for side: float in [-1,1]:
			var root := Vector3(0,0.38,0.034)
			var tip := Vector3(side*0.036,0.56,0.014)
			rod(root,tip,0.003,GOLD,0.008,6)
			rod(tip,Vector3(side*0.041,0.633,0.033),0.008,GOLD,0.005,6)
		rod(Vector3(0,0.237,0),Vector3(0,0.253,0),0.04,cloth,0.041)
		setting(Vector3(0,0.26,0.035),0.024)

func heavy(kind: String) -> void:
	rod(Vector3(0,0.17,0),Vector3(0,-0.446,0),0.042,GRIP)
	handle(-0.145,0.145,0.039)
	var center := Vector3(0,-0.405,0)
	var rot := Basis(Vector3.BACK,-PI/2)
	if kind=="axe":
		loft(center,[[-0.113,0.041,0.047,0],[-0.048,0.075,0.075,0],[0.085,0.078,0.065,0]],DARK,8,rot)
	else:
		loft(center,[[-0.148,0.079,0.08,0],[-0.112,0.132,0.135,0],[0.082,0.132,0.135,0],[0.135,0.078,0.08,0]],DARK,8,rot)
	for s: float in [-1,1]:
		if kind=="axe" and s<0:
			rod(center-Vector3.RIGHT*0.064,center-Vector3.RIGHT*0.156,0.074,GOLD,0.016)
			continue
		var p := center+Vector3.RIGHT*s*(0.075 if kind=="axe" else 0.128)
		rod(p,p+Vector3.RIGHT*s*0.025,0.143,GOLD,0.143)
		if kind=="axe" and s>0:
			var outline := [Vector2(0.10,0.072),Vector2(0.196,0.207),Vector2(0.276,0.095),Vector2(0.29,0),Vector2(0.276,-0.11),Vector2(0.196,-0.222),Vector2(0.10,-0.07)]
			var mid := center+Vector3(0.179,0,0)
			for i in range(outline.size()):
				var a: Vector3 = center+Vector3(outline[i].x,outline[i].y,0)
				var b: Vector3 = center+Vector3(outline[i-1].x,outline[i-1].y,0)
				for face: float in [-1,1]:
					var peak := mid+Vector3.BACK*0.054*face
					var u := a.lerp(peak,0.26)
					var w := b.lerp(peak,0.26)
					facet(a,b,u,mid,STEEL.lightened(0.28))
					facet(b,u,w,mid,STEEL.lightened(0.28))
					facet(u,w,peak,mid,STEEL)
		else:
			rod(p+Vector3.RIGHT*s*0.025,p+Vector3.RIGHT*s*0.082,0.139,STEEL,0.147)
	setting(center+Vector3.BACK*(0.068 if kind=="axe" else 0.131),0.067)
	if hero=="Sylvain" and kind=="axe":
		# Filet du tranchant et nervure bronze, sur les deux faces.
		for side: float in [-1,1]:
			var ridge := center+Vector3(0.179,0,side*0.055)
			for sy: float in [-1,1]:
				rod(ridge,center+Vector3(0.196,sy*0.19,side*0.007),0.009,GOLD,0.001,6)
		rod(Vector3(0,-0.253,0),Vector3(0,-0.22,0),0.056,GOLD,0.05)
		jewel(Vector3(0,0.166,0),Vector3(0.057,0.044,0.057),GOLD)

func shield() -> void:
	var r := 0.388 if hero=="Tank" else 0.276
	var p := Vector3(0,0.024,0.107)
	rod(Vector3.DOWN*0.084,Vector3.UP*0.095,0.032,GRIP)
	for y: float in [-0.08,0.09]:
		rod(Vector3.UP*y,Vector3(0,y,0.11),0.027,GOLD)
	var rot := Basis(Vector3.RIGHT,PI/2)
	loft(p,[[-0.039,r*0.96,r*0.96,0],[0,r,r,0],[0.039,r*0.98,r*0.98,0]],GOLD,24,rot)
	loft(p,[[0.039,r*0.87,r*0.87,0],[0.054,r*0.83,r*0.83,0],[0.073,r*0.44,r*0.44,0]],plate,24,rot)
	if hero=="Sylvain":
		# Bouclier de la Sylve. Les feuilles suivent la courbure du bois.
		var hub := p+Vector3.BACK*0.075
		for i in range(6):
			var angle := TAU*i/6.0
			var axis := Vector3(sin(angle),cos(angle),0)
			var tangent := Vector3(axis.y,-axis.x,0)
			var tip := hub+axis*0.224-Vector3.BACK*0.016
			var ridge := hub+axis*0.135+Vector3.BACK*0.023
			var root := hub+axis*0.028
			for side: float in [-1,1]:
				var u := hub+axis*0.134+tangent*side*0.052-Vector3.BACK*0.002
				var tint := cloth if side<0 else cloth.lightened(0.13)
				facet(root,ridge,u,p,tint)
				facet(u,ridge,tip,p,tint)
			rod(root,ridge,0.008,GOLD,0.006,5)
			rod(ridge,tip,0.006,GOLD,0.001,5)
			jewel(hub+axis*0.255-Vector3.BACK*0.031,Vector3.ONE*0.015,PALE,6)
		jewel(hub,Vector3(0.083,0.096,0.059),GOLD,6)
		setting(hub+Vector3.BACK*0.041,0.058)
		return
	for i in range(12):
		var a := TAU*i/12
		var dir := Vector3(cos(a),sin(a),0)
		if i%3==0:
			jewel(p+dir*r*0.93+Vector3.BACK*0.043,Vector3.ONE*0.024,PALE,8)
			rod(p+Vector3.BACK*0.075,p+dir*r*0.83+Vector3.BACK*0.055,0.063,GOLD,0.006)
	jewel(p+Vector3.BACK*0.075,Vector3(r*0.42,r*0.42,0.077),GOLD,4)
	setting(p+Vector3.BACK*0.123,r*0.31)

## L'arc est construit dans le plan YZ, extrémités vers le tireur.
const NOCK := Vector3(0,0.662,-0.202)
func arrow() -> void:
	# La flèche de visée partage le repère de la corde. Son origine est
	# l'encoche, sa direction locale est +Z, comme celle du projectile.
	rod(Vector3.ZERO,Vector3.BACK*0.647,0.011,Color("9e572b"))
	rod(Vector3.BACK*0.603,Vector3.BACK*0.647,0.019,GOLD)
	jewel(Vector3.BACK*0.676,Vector3(0.021,0.046,0.093),STEEL)
	for side: float in [-1,1]:
		var a := Vector3(0,0,0.025)
		var b := Vector3(0,side*0.039,0.032)
		var c := Vector3(0,side*0.021,0.139)
		var d := Vector3(0,0,0.151)
		for face: float in [-1,1]:
			var center := Vector3.RIGHT*face
			facet(a,b,c,center,PALE)
			facet(a,c,d,center,PALE)

## Carquois porté avec l'arc. L'écartement suit la profondeur du buste.
func quiver() -> void:
	var start := Vector3(-0.035,-0.085,-FIT[hero].y-0.023)
	var rim := start+Vector3(FIT[hero].x+0.14,0.54,-0.089)
	var axis := (rim-start).normalized()
	rod(start,rim,0.063,GRIP,0.088,10)
	for t: float in [0.15,0.61]:
		var hook := start.lerp(rim,t)
		rod(hook,hook+Vector3(-0.074,0.03,0.168),0.041,GRIP,0.035,6)
	rod(rim-axis*0.066,rim,0.091,Color("965434"),0.093,10)
	rod(rim-axis*0.01,rim+axis*0.005,0.096,GOLD,0.096,10)
	for i in [-1,0,1]:
		var root := rim+Vector3(0.038,-0.022,0.014)*float(i)
		var end := root+axis*(0.223+0.031*float(i))+Vector3.RIGHT*0.036*float(i)
		rod(root,end,0.008,Color("b67c50"),-1.0,6)
		rod(end-axis*0.084,end,0.014,PALE,0.034,4)

func bow() -> void:
	handle(-0.096,0.096,0.035)
	for side: float in [-1,1]:
		var last := Vector3(0,0.09*side,0)
		var radius := 0.036
		for row: Array in [[0.172,0.042,0.048],[0.253,0.032,0.034],[0.38,-0.035,0.033],[0.53,-0.154,0.022],[0.61,-0.224,0.019],[NOCK.y,NOCK.z,0.008]]:
			var end := Vector3(0,row[0]*side,row[1])
			rod(last,end,radius,GOLD if row[0]>0.59 else Color("854526"),row[2])
			rod(last+Vector3.BACK*radius,end+Vector3.BACK*row[2],0.007,PALE,0.004,6)
			last = end
			radius = row[2]
		setting(Vector3(0,0.172*side,0.082),0.041)

## Mesures dans le repère des GLB : largeur du torse, profondeur, rayon d'épaule,
## rayon du poignet, facteur de botte, largeur du casque, attache du lobe.
const FIT := {
	"Tank": Vector4(0.39,0.269,0.207,0.116),
	"Chasseur": Vector4(0.222,0.176,0.154,0.075),
	"Assassin": Vector4(0.241,0.208,0.139,0.077),
	"Heal": Vector4(0.235,0.218,0.136,0.074),
	"Mage": Vector4(0.277,0.235,0.153,0.084),
	"Sylvain": Vector4(0.264,0.225,0.149,0.087)
}
# Même échelle que la sculpture de la main dans duo_hands.py.
const HAND_SCALE := {
	"Tank":1.36, "Chasseur":1.0, "Assassin":1.02, "Heal":1.0, "Mage":1.10, "Sylvain":1.14
}
const SIZES := {
	"Tank": Vector3(1.47,0.315,0.26), "Chasseur": Vector3(0.93,0.302,0.239),
	"Assassin": Vector3(1.0,0.319,0.263), "Heal": Vector3(0.97,0.32,0.314),
	"Mage": Vector3(1.09,0.33,0.277), "Sylvain": Vector3(1.12,0.323,0.339)
}

func helmet() -> void:
	var w: float = SIZES[hero].y
	var tall := 0.065 if hero in ["Mage","Assassin"] else 0.0
	var p := Vector3(0,1.926,-0.014)
	loft(p,[[0,w,0.316,0],[0.086,w*1.025,0.32,0],[0.18,w*0.945,0.291,0],[0.243,w*0.80,0.245,0],[0.30+tall,w*0.51,0.166,-0.018],[0.33+tall,0.065,0.07,-0.025],[0.34+tall,0.012,0.01,-0.027]],plate,24)
	loft(p,[[-0.012,w+0.005,0.322,0],[0.036,w+0.014,0.333,0],[0.066,w+0.012,0.33,0]],cloth,24)
	for y in [-0.01,0.061]:
		loft(p+Vector3.UP*y,[[0,w+0.015,0.335,0],[0.014,w+0.017,0.336,0]],GOLD,24)
	for s: float in [-1,1]:
		var a := Vector3(s*0.085,1.961,0.308)
		var b := Vector3(s*0.23,1.982,0.237)
		rod(a,b,0.013,GOLD)
		jewel(b,Vector3.ONE*0.027,PALE,6)
		var t := Vector3(s*w*0.87,1.991,0.159)
		match hero:
			"Tank":
				rod(t,t+Vector3(s*0.125,0.072,0),0.072,GOLD,0.051)
				rod(t+Vector3(s*0.125,0.072,0),t+Vector3(s*0.145,0.194,-0.02),0.055,PALE,0.002)
			"Assassin":
				rod(t,t+Vector3(s*0.017,-0.22,-0.02),0.055,plate,0.014)
			"Mage":
				jewel(t+Vector3(0,0.104,0),Vector3(0.041,0.165,0.04),gem)
			_:
				for i in range(3):
					var end := t+Vector3(s*(0.133-i*0.024),0.047+i*0.059,-0.10)
					rod(t,end,0.036,PALE if i==1 else plate.lightened(0.26),0.002)
		# Nervures de la calotte.
		var a0 := Vector3(s*w*0.62,1.996,0.254)
		var a1 := Vector3(s*w*0.61,2.095,0.222)
		var a2 := Vector3(s*w*0.47,2.169,0.196)
		var a3 := Vector3(s*w*0.26,2.226+tall,0.124)
		rod(a0,a1,0.012,cloth)
		rod(a1,a2,0.012,cloth)
		rod(a2,a3,0.012,cloth)
		rod(a3,Vector3(0,2.258+tall,0.045),0.012,cloth,0.005)
	var crest := Vector3(0,1.981,0.327)
	rod(crest,Vector3(0,2.127,0.277),0.048,GOLD,0.021)
	rod(Vector3(0,2.127,0.277),Vector3(0,2.237+tall,0.142),0.022,GOLD,0.01)
	setting(crest,0.077)

func shoulder(side: float) -> void:
	var r: float = FIT[hero].z
	_mantling(r,side)
	var p := Vector3(0,-0.018,0)
	# Sous-lame cuir et ourlet sombre séparés du bord poli.
	loft(p,[[-0.108,r*0.88,r*0.94,0],[-0.085,r,r,0],[-0.051,r*0.99,r*1.01,0]],cloth)
	loft(p,[[-0.054,r*1.04,r*1.05,0],[0.017,r*1.075,r*1.06,0],[r*0.59,r*0.92,r*0.94,0],[r*0.9,r*0.66,r*0.66,0],[r*1.04,r*0.28,r*0.29,0]],plate)
	loft(p,[[-0.067,r*1.07,r*1.075,0],[-0.048,r*1.11,r*1.085,0],[-0.035,r*1.08,r*1.078,0]],GOLD)
	if hero in ["Heal","Sylvain","Mage","Assassin"]:
		# Plan médian éclairé et deux pans en retrait au bord de la lame.
		var peak := p+Vector3(0,r*0.78,r*0.84)
		var lower := p+Vector3(0,-r*0.58,r*1.04)
		var ridge := p+Vector3(0,r*0.14,r*1.22)
		for s: float in [-1,1]:
			var wing := p+Vector3(s*r*0.66,r*0.08,r*0.91)
			facet(peak,ridge,wing,p,plate.lightened(0.05))
			facet(lower,ridge,wing,p,cloth.lerp(plate,0.40))
			rod(wing,lower,0.006,GOLD,0.01,6)
		setting(ridge,r*0.24)
	else:
		setting(p+Vector3(0,0.016,r*1.05),r*0.25)

## Ramène le modèle importé dans le repère de l'articulation. Les nouvelles pièces
## fusionnées avec lui se déforment avec la même pondération.
func include_mesh(source: Mesh, pivot: Vector3, slot: String) -> void:
	var a := source.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var tags := PackedVector2Array()
	if slot=="gants":
		tags = a[Mesh.ARRAY_TEX_UV]
	var offset := v.size()
	var elements: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if offset:
		for i in range(elements.size()): elements[i] += offset
	indices.append_array(elements)
	for i in range(pos.size()):
		var p := pos[i]
		var c := cs[i].linear_to_srgb()
		if i<tags.size() and tags[i].x>=1.9:
			# Mitaines. Conserver les couleurs des doigts et de leurs ongles,
			# y compris sur les extrémités repliées derrière le manche.
			if tags[i].x-floorf(tags[i].x+0.01)>0.12:
				var hide := plate if plate.a>0.5 else Color("60392c")
				c = hide.darkened(clampf(0.61-0.46*c.g-0.07*ns[i].y,0.15,0.53))
		elif slot=="gants" and p.y<1.014:
			var leather := plate if plate.a>0.5 else Color("5e3a34")
			c = leather.darkened(0.27-0.10*ns[i].y)
			if hero=="Assassin" and p.y<0.92 and p.z>0.086:
				c = cs[i].linear_to_srgb()
		elif slot=="bottes" and p.y>0.065:
			if plate.a<0.5 and p.y<0.146:
				c = plate.lerp(c,0.20)
			elif p.y>0.285:
				c = c.lerp(plate,0.22)
		elif slot=="armure" and p.y>1.11 and absf(c.r-c.b)<0.14:
			c = plate
		vertex(p-pivot,ns[i],c)

func bracer(sign_x: float, pivot: Vector3, dressed: bool) -> void:
	var r: float = FIT[hero].w
	var p := Vector3(sign_x*0.049,1.013-pivot.y,0.013)
	if dressed and hero in ["Tank","Chasseur"]:
		var size := 1.18 if hero=="Tank" else 1.10
		r *= size
		loft(p,[[-0.064,r*0.86,r,0.012],[-0.034,r,r*1.06,0.01],[0.051,r*1.06,r*1.12,-0.008],[0.103,r*1.17,r*1.21,-0.012]],plate,12)
		for y: float in [-0.038,0.066]:
			var width := r*(1.08 if y<0 else 1.21)
			var band := GRIP if y<0 or hero=="Tank" else GOLD
			loft(p,[[y,width,width*1.05,-y*0.18],[y+0.01,width*1.02,width*1.06,-y*0.18],[y+0.032,width,width*1.05,-y*0.18]],band,12)
		jewel(p+Vector3(0,0.023,r*1.085),Vector3(0.30,0.30,0.18)*r,GOLD)
	elif dressed:
		# Manchette biseautée, revers contrasté et pierre de classe.
		loft(p,[[-0.054,r*0.96,r,0.009],[0,r*1.06,r*1.12,0],[0.091,r*1.23,r*1.27,-0.01]],plate,12)
		loft(p,[[0.059,r*1.24,r*1.27,-0.01],[0.077,r*1.265,r*1.30,-0.01]],GOLD,12)
		loft(p,[[-0.047,r*1.04,r*1.10,0.007],[-0.035,r*1.08,r*1.12,0.006],[-0.021,r*1.07,r*1.12,0.005]],cloth,12)
		setting(p+Vector3(0,0.012,r*1.14),r*0.41)

func boot(sign_x: float, pivot: Vector3, dressed: bool) -> void:
	if not dressed:
		_cuff(sign_x, pivot)
		return
	var k: float = SIZES[hero].x
	var p := Vector3(sign_x*0.066,0.2-pivot.y,0)
	loft(p,[[-0.027,0.11*k,0.14*k,0.021],[0.012,0.107*k,0.132*k,0.015]],GRIP,14)
	if hero!="Tank":
		var b := p+Vector3(sign_x*0.009*k,0,0.134*k)
		rod(b-Vector3.BACK*0.041,b,0.036,GRIP,0.039,6)
		for side: float in [-1,1]:
			var dy := Vector3.UP*0.031
			var dx := Vector3.RIGHT*0.039
			rod(b-dy+side*dx,b+dy+side*dx,0.007,GOLD)
			rod(b-dx+side*dy,b+dx+side*dy,0.007,GOLD)
		rod(b,b+Vector3.RIGHT*0.043,0.006,GOLD)
	else:
		jewel(p+Vector3(0,0.145,0.144*k),Vector3(0.036,0.045,0.019)*k,GOLD)
	# Deux rivets et une patte sur le côté extérieur du revers.
	var flap := p+Vector3(sign_x*0.114*k,0.143,0.069*k)
	rod(flap-Vector3.UP*0.04,flap+Vector3.UP*0.014,0.024*k,GRIP,0.021*k,5)
	jewel(flap+Vector3.BACK*0.022*k,Vector3.ONE*0.015*k,GOLD,6)
	if plate.a<0.5:
		loft(p,[[0.153,0.133*k,0.137*k,0],[0.174,0.134*k,0.139*k,0]],GOLD,16)
		jewel(p+Vector3(0,0.121,0.128*k),Vector3(0.079*k,0.11,0.037),plate)
		setting(p+Vector3(0,0.128,0.155*k),0.029*k)

func tunic(dressed: bool) -> void:
	var w: float = FIT[hero].x
	var d: float = FIT[hero].y
	if dressed and hero in ["Tank","Chasseur"]:
		loft(Vector3.ZERO,[[-0.092,w*0.79,d*0.85,0],[0,w*0.83,d*0.91,0],[0.171,w,d,0],[0.245,w,d*0.982,0],[0.295,w*0.88,d*0.918,0],[0.345,w*0.53,d*0.69,0]],plate,20)
	for s: float in [-1,1]:
		if dressed and hero in ["Chasseur","Tank"]:
			var a := Vector3(0,-0.043,d*0.92)
			var b := Vector3(s*w*0.55,0.101,d*0.877)
			var c := Vector3(s*w*0.64,0.262,d*0.752)
			rod(a,b,0.013,GOLD)
			rod(b,c,0.013,GOLD)
			jewel(b,Vector3.ONE*0.025,PALE)
	if not dressed:
		# La tunique de départ reste en toile, sans insigne ni sertissage.
		return
	var z := d+0.009
	if hero in ["Assassin","Heal","Mage","Sylvain"]:
		# Col chanfreiné, haut de plastron et fermoir dans la palette de classe.
		var clasp := Vector3(0,0.19,d+0.028)
		var low := Vector3(0,0.13,d+0.035)
		for side: float in [-1,1]:
			var neck := Vector3(side*w*0.51,0.347,d*0.67)
			var rim := Vector3(side*w*0.83,0.267,d*0.68)
			var fold := Vector3(side*w*0.41,0.254,d*1.021)
			facet(neck,rim,fold,Vector3.ZERO,cloth)
			facet(neck,clasp,fold,Vector3.ZERO,cloth.lightened(0.12))
			facet(rim,low,fold,Vector3.ZERO,plate.darkened(0.19))
			facet(fold,clasp,low,Vector3.ZERO,cloth)
			rod(neck,fold,0.015,GOLD,0.012,7)
			rod(fold,clasp,0.012,GOLD,0.014,7)
		setting(clasp,0.041)
		z += 0.012
	badge(Vector3(0,0.078,z))

func necklace() -> void:
	var d: float = FIT[hero].y
	var pendant := Vector3(0,0.192,d+0.031)
	for s: float in [-1,1]:
		var shoulder_point := Vector3(s*0.14,0.316,d*0.72)
		rod(shoulder_point,pendant,0.009,GOLD)
	setting(pendant,0.048)

func earring() -> void:
	var p := Vector3(SIZES[hero].z,0.184,0.068)
	rod(p+Vector3(0,0.04,-0.049),p-Vector3.UP*0.046,0.009,GOLD)
	setting(p-Vector3.UP*0.061,0.027)

func ring() -> void:
	# Repère de la première phalange de l'annulaire.
	var size: float = HAND_SCALE[hero]
	var center := Vector3(-0.027,0.004,0.049)*size
	var half := Vector3(0.008,0,-0.003)*size
	rod(center-half,center+half,0.022*size,GOLD)
	setting(center+Vector3(0.007,0,0.021)*size,0.012*size)

## Le haut reste fixé au dos. Les plis s'élargissent et se décalent vers l'ourlet.
func mantle() -> void:
	var width: float = FIT[hero].x
	var depth: float = FIT[hero].y
	for side: float in [-1,1]:
		for j in range(9):
			var t := [0.0,0.04,0.09,0.21,0.40,0.6,0.80,0.915,0.955,1.0]
			for i in range(24):
				var start := v.size()
				for k in range(4):
					var u := float(i+k%2)/24.0
					var h: float = t[j+int(k/2)]
					var flare := 0.21 if hero=="Tank" else 0.265
					var x := (u*2-1)*(width*0.92+flare*h)-0.098*h*h
					var fall := 1.105 if hero in ["Mage","Heal"] else 0.956
					var y := 0.315-h*(fall+0.098*sin(u*PI)+0.024*sin(5*TAU*u)+0.12*(1.0-u))
					var z := -depth+0.074*pow(2*u-1,2)-0.165*h+0.035*h*sin(u*TAU*5+h)
					var n := side*Vector3(-0.94*h*cos(u*TAU*5+h),0.145,-1).normalized()
					var c := GOLD if j in [1,7] or i in [0,23] else cloth.lerp(plate,0.26)
					c.a = 1.0
					vertex(Vector3(x,y,z),n,c.darkened(0.27*h))
				triangle(start,start+1,start+2)
				triangle(start+2,start+1,start+3)

## Insignes lisibles sans casque ni armure, alignés sur le haut de chaque tunique.
func badge(p: Vector3) -> void:
	match hero:
		"Tank":
			jewel(p,Vector3(0.081,0.087,0.03),DARK,6)
			for s: float in [-1,1]:
				rod(p+Vector3(s*0.079,0.034,0),p+Vector3(s*0.102,0.077,0),0.018,GOLD,0.003)
		"Chasseur","Sylvain":
			for s: float in [-1,1]:
				rod(p,p+Vector3(0.061*s,0.046,-0.01),0.012,PALE,0.003)
				rod(p+Vector3(0,-0.03,0),p+Vector3(0.043*s,-0.016,-0.003),0.01,GOLD,0.003)
		"Assassin":
			jewel(p,Vector3(0.062,0.079,0.019),cloth)
			rod(p+Vector3(0.045,-0.034,0),p+Vector3(-0.06,0.066,0),0.013,STEEL,0.002)
		"Heal":
			for i in range(6):
				var t := TAU*i/6.0
				jewel(p+Vector3(sin(t),cos(t),0)*0.041,Vector3(0.019,0.024,0.016),PALE,6)
		"Mage":
			for s: float in [-1,1]:
				jewel(p+Vector3(s*0.055,0.028,-0.006),Vector3(0.018,0.043,0.018),gem)
			rod(p,p-Vector3.UP*0.091,0.014,GOLD,0.002)
	setting(p+Vector3.BACK*0.018,0.038 if hero!="Tank" else 0.051)

## Liserés en toile sur le revers déjà sculpté. La bande suit le V de la
## bottine et s'efface quand le joueur enfile une paire de bottes.
func _cuff(side: float, pivot: Vector3) -> void:
	# Échelle du revers, profondeur et pente de jambe du GLB B.
	var fit: Vector3 = {
		"Tank":Vector3(1.457,1.4725,0.09776), "Chasseur":Vector3(0.89,0.93,0.08544),
		"Assassin":Vector3(0.95,0.95,0.096), "Heal":Vector3(0.92,0.92,0.096),
		"Mage":Vector3(1.04,1.04,0.096), "Sylvain":Vector3(1.08,1.08,0.096)
	}[hero]
	var seam := Color("dfaa64") if hero != "Assassin" else Color("ea6550")
	var start := v.size()
	for i in 16:
		var t := TAU*i/16.0
		var front := maxf(0,sin(t))
		var h := 0.375 + 0.062*pow(front,6) - 0.034*absf(cos(t))
		h += 0.019*cos(t)*side + 0.015*sin(3*t+0.4)*front
		var normal := Vector3(cos(t),0,sin(t))
		var cx: float = side*(HeroGlb.WIDTHS[hero].y+(0.92-h)*fit.z)
		var origin := Vector3(cx,h,0) - pivot
		var line := origin + normal * Vector3(0.137*fit.x,0,0.143*fit.y)
		vertex(line,normal,cloth)
		vertex(line+Vector3.UP*0.022,normal,cloth.lightened(0.13))
		vertex(line+Vector3.UP*0.031,normal,seam)
	for i in 16:
		var cur := start+3*i
		var next := start+3*((i+1)%16)
		for j in 2:
			triangle(cur+j,cur+j+1,next+j)
			triangle(cur+j+1,next+j+1,next+j)

## Les épaules ont un profil distinct même en vue de dessus. Pièces
## rapportées sur la même surface pour conserver le coût par articulation.
func _mantling(r: float, side: float) -> void:
	var root := Vector3(side*0.59, 0.43, 0.63)*r
	match hero:
		"Sylvain", "Heal":
			var leaf_color := Color("79bc45") if hero=="Sylvain" else Color("fff3ce")
			for i in [-1,0,1]:
				var direction := Vector3(side*(0.9+i*0.30), 0.44-i*0.52, -0.27)*r
				HeroCrests.leaf(self,root,direction,r*0.31,leaf_color)
		"Assassin":
			for i in [-1,1]:
				HeroCrests.leaf(self,root,Vector3(side*(0.98+0.21*i),0.49-0.42*i,-0.83)*r,r*0.33,Color("a8314e"))
		"Mage":
			for i in [-1,1]:
				var p := root + Vector3(side*(0.33+0.22*i),-0.08*i,-0.23)*r
				jewel(p,Vector3(0.30,0.86,0.29)*r,gem)
