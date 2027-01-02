class_name SylveSkin
extends SylveSculpture
## Construction en coordonnées de repos. Chaque appel à _bind sélectionne
## l'articulation des prochains sommets, sans découper le modèle en surfaces.
var _ids := {}
var _parents := PackedInt32Array()
var _points := PackedVector3Array()
var _owner := PackedInt32Array()
var _selected := 0

func _seal() -> void:
	var start := _owner.size()
	_owner.resize(v.size())
	for i in range(start, v.size()):
		_owner[i] = _selected

func _bind(label: String, pivot := Vector3.ZERO, parent := "Corps") -> void:
	_seal()
	if not _ids.has(label):
		_parents.append(-1 if parent == "" else _ids[parent])
		_points.append(pivot)
		_ids[label] = _points.size() - 1
	_selected = _ids[label]

func _bake() -> Dictionary:
	_seal()
	var links := PackedInt32Array()
	var strength := PackedFloat32Array()
	links.resize(v.size()*4)
	strength.resize(v.size()*4)
	for i in v.size():
		links[4*i] = _owner[i]
		strength[4*i] = 1.0
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = indices
	a[Mesh.ARRAY_BONES] = links
	a[Mesh.ARRAY_WEIGHTS] = strength
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var skin := Skin.new()
	for i in _points.size():
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -_points[i]))
	return {"ids":_ids, "points":_points, "parents":_parents, "mesh":mesh, "skin":skin}

## Genou des antérieurs et jarret des postérieurs de sens opposés.
func _paw(index: int, foot: Vector3, hip: Vector3, width: float, fur: Color, sock: Color, hoof: Color, rear := false) -> void:
	var upper := "Cuisse%d" % index
	var lower := "Genou%d" % index
	var bend := foot.lerp(hip, 0.51)
	bend.z += (0.117 if rear else -0.105) * (hip.y-foot.y) / 0.43
	_bind(upper, hip, "Base")
	rod(hip, bend, width*1.41, fur, width*0.79, 8)
	_bud(hip.lerp(bend, 0.39), Vector3(1.34,1.58,1.42)*width, fur)
	_bind(lower, bend, upper)
	_bud(bend, Vector3.ONE*width*0.81, fur, 0, 7)
	rod(bend, foot, width*0.74, sock, width*0.63)
	_bind("Pied%d" % index, foot, lower)
	_bud(foot, Vector3(width*1.13, foot.y, width*1.46), hoof, 0, 9)
	for toe in [-1,1]:
		_bud(foot+Vector3(toe*0.45*width,-foot.y*0.21,0.83*width),
			Vector3(0.57*width,foot.y*0.75,0.80*width),hoof.darkened(0.065),0,7)
	_bind("Corps")

func _sheep() -> void:
	var wool := Color("f6e5bb")
	var fur := Color("574053")
	_bud(Vector3(0,0.57,-0.05),Vector3(0.435,0.425,0.578),wool)
	for i in 3:
		for j in 8:
			var a := TAU*(j+0.32*i)/8.0
			var p := Vector3(0.305*sin(a),0.60+0.272*cos(a),0.237-0.298*i)
			_bud(p,Vector3(0.184,0.213,0.216),wool.lightened(0.14*(j%3)),0,7)
	for s in [-1,1]:
		for t in [-1,1]:
			var foot := Vector3(s*0.208,0.062,t*0.312+s*0.03)
			_paw((2 if s>0 else 0)+(1 if t>0 else 0),foot,foot+Vector3.UP*0.407,0.083,fur,fur,INK,t<0)
	_bind("Queue",Vector3(0,0.626,-0.56))
	_bud(Vector3(0,0.601,-0.66),Vector3(0.105,0.142,0.104),wool)
	var ring := Vector3(0,0.412,0.562)
	for s in [-1,1]:
		rod(Vector3(0.263*s,0.533,0.353),ring,0.053,JADE,0.041)
	_bind("Cloche",ring)
	rod(ring,Vector3(0,0.288,0.584),0.045,HONEY_GOLD,0.095,9)
	rod(Vector3(0,0.295,0.584),Vector3(0,0.268,0.588),0.102,HEART,0.107,9)
	_bud(Vector3(0,0.251,0.588),Vector3.ONE*0.038,BARK)
	_bind("Tete",Vector3(0,0.599,0.323))
	_bud(Vector3(0,0.696,0.541),Vector3(0.289,0.303,0.307),fur,0,14)
	_bud(Vector3(0,0.596,0.792),Vector3(0.192,0.136,0.121),Color("986265"))
	_bud(Vector3(0,0.646,0.888),Vector3(0.079,0.042,0.039),INK)
	_eyes(Vector3(0,0.748,0.806),0.126,0.071,HEART,0.04,0.96,0.078,0.38)
	for i in range(-2,3):
		_bud(Vector3(0.093*i,0.956-0.028*absf(i),0.637-0.017*absf(i)),Vector3.ONE*0.123,wool)
	_bud(Vector3(0,1.024,0.519),Vector3(0.164,0.119,0.153),CREAM)
	for s: float in [-1,1]:
		_bind("Tete")
		_arc(Vector3(0,0.586,0.914),Vector3(0.046*s,0.539,0.913),Vector3(s*0.097,0.594,0.899),0.008,INK)
		_arc(Vector3(0.056*s,0.834,0.797),Vector3(0.131*s,0.864,0.774),Vector3(0.188*s,0.799,0.751),0.012,Color("b67b61"))
		_bud(Vector3(0.181*s,0.673,0.787),Vector3(0.039,0.014,0.014),Color("dd8c7d"),0,6)
		var last := Vector3(s*0.205,0.949,0.474)
		for j in 11:
			var a := (j+1)*0.46
			var end := Vector3(s*(0.206+0.166*sin(a)+0.011*j),0.813+cos(a)*(0.149-0.005*j),0.478+0.019*j)
			rod(last,end,0.069-0.003*j,HONEY_GOLD if j%2 else Color("b0723a"),0.064-0.003*j,8)
			last = end
		_bind("Oreille%d" % int(s),Vector3(s*0.217,0.734,0.548),"Tete")
		_bud(Vector3(s*0.358,0.691,0.602),Vector3(0.172,0.081,0.07),fur,-s*0.36)
		_bud(Vector3(s*0.369,0.692,0.652),Vector3(0.118,0.046,0.024),Color("d18777"),-s*0.36)

func _jay() -> void:
	var navy := Color("252648")
	var blue := Color("2382b1")
	var frost := Color("7dfbe7")
	var rust := Color("e89241")
	_bud(Vector3(0,0.27,0.0),Vector3(0.158,0.159,0.288),blue,0,9)
	_bud(Vector3(0,0.226,0.09),Vector3(0.142,0.134,0.192),rust,0,9)
	_bind("Tete",Vector3(0,0.345,0.142))
	_bud(Vector3(0,0.391,0.189),Vector3(0.146,0.149,0.159),navy)
	_bud(Vector3(0,0.333,0.241),Vector3(0.124,0.071,0.114),CREAM)
	_eyes(Vector3(0,0.406,0.316),0.076,0.042,HEART,0.28,0.49)
	rod(Vector3(0,0.372,0.299),Vector3(0,0.35,0.475),0.057,HONEY_GOLD,0.001,6)
	rod(Vector3(0,0.398,0.321),Vector3(0,0.351,0.469),0.024,HEART,0.001,5)
	for i in [-1,0,1]:
		_leaf(Vector3(i*0.042,0.488,0.177),Vector3(i*0.061,0.155-absf(i)*0.039,-0.173),0.056,blue if i else frost)
	for s: float in [-1,1]:
		_leaf(Vector3(0.082*s,0.359,0.313),Vector3(s*0.098,-0.011,-0.112),0.016,CREAM)
		_leaf(Vector3(0.074*s,0.445,0.318),Vector3(s*0.07,0.048,-0.095),0.014,frost)
		_leaf(Vector3(0.056*s,0.402,0.334),Vector3(s*0.104,0.046,-0.13),0.023,frost)
	_bind("Queue",Vector3(0,0.267,-0.176))
	for i in range(-2,3):
		_bud(Vector3(0.042*i,0.29,-0.32),Vector3(0.043,0.026,0.247-0.036*absf(i)),blue if absf(i)==1 else navy,0,6)
	for s: float in [-1,1]:
		_bind("Aile%d" % int(s),Vector3(0.098*s,0.317,0.047))
		var wrist := Vector3(0.329*s,0.361,0.064)
		_bud(Vector3(0.231*s,0.331,0.024),Vector3(0.217,0.063,0.132),blue,s*0.153,8)
		for j in 4:
			_bud(Vector3(s*(0.171+0.047*j),0.311,-0.081),Vector3(0.055,0.034,0.121),navy,0,6)
		_bind("Plumes%d" % int(s),wrist,"Aile%d" % int(s))
		for j in 6:
			var tip := Vector3(s*(0.703-0.048*j),0.362-0.021*j,0.035-0.061*j)
			var start := wrist+Vector3(0,-0.009*j,0.067-0.032*j)
			rod(start,tip,0.059,navy,0.004,6)
			rod(start,start.lerp(tip,0.67),0.061,frost if j%2 else blue,0.036,6)
