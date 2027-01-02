class_name SylveGuardian
extends SylveSculpture
## Parure du GLB de Tharok. Les coordonnées de sculpture sont celles du
## modèle en T. On garde le squelette animé et le matériau du corps d'origine.
const CEDAR := Color("75442c")
const BRASS := Color("df9b40")
const GOLDEN := Color("ffda77")
const SHADE := Color("13443c")
const BUD := Color("b1d638")
static var _bodies := {}

## Sur ce GLB, la base du sceptre était pondérée par toe_R et une partie
## des bois par l'arme. Ne jamais modifier les ressources importées en place.
static func fit_body(model: Node3D) -> void:
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if meshes.is_empty():
		return
	var mi := meshes[0] as MeshInstance3D
	var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if sk == null or mi.skin == null or mi.mesh == null or mi.mesh.get_surface_count() != 1:
		return
	var source := mi.mesh
	if source.surface_get_array_len(0) != 20324:
		return # le découpage ci-dessous dépend du GLB livré
	var hand := -1
	var head := -1
	for i in mi.skin.get_bind_count():
		var label := mi.skin.get_bind_name(i)
		if label.is_empty() and mi.skin.get_bind_bone(i) >= 0:
			label = sk.get_bone_name(mi.skin.get_bind_bone(i))
		match label:
			"hand_R": hand = i
			"spine_005": head = i
	if hand < 0 or head < 0:
		return
	# Le modèle peut être rechargé entre deux combats directs.
	var key := [source.resource_path, hand, head]
	if _bodies.has(key):
		mi.mesh = _bodies[key]
		return
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var links: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if links.size() != points.size()*4 or weights.size() != links.size():
		return
	for i in points.size():
		var p := points[i]
		var bind := -1
		if p.x < -0.58 and p.z > -0.135 and (p.x < -0.75 or p.y < 0.81 or p.y > 1.08) and p.y < 1.6:
			bind = hand
			# Pommeau court derrière le poing, dégagé du torse pendant le tour de hache.
			if p.y < 0.83:
				var u := (0.83-p.y)/0.83
				points[i] += Vector3(-0.035,0.51,0.042)*u
		elif absf(p.x) < 0.21 and p.y > 1.075 and p.y < 1.43 and p.z > 0.112:
			# Les orbites peintes et les reliefs du diadème doivent suivre le même os.
			bind = head
		elif absf(p.x) > 0.31 and (p.y > 1.32 or (p.z < -0.13 and p.y > 1.125)):
			bind = head
		if bind >= 0:
			for j in 4:
				links[4*i+j] = bind
				weights[4*i+j] = 1.0 if j == 0 else 0.0
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_BONES] = links
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var fitted := ArrayMesh.new()
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	fitted.surface_set_material(0,source.surface_get_material(0))
	_bodies[key] = fitted
	mi.mesh = fitted

func equip(model: Node3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var skeletons := model.find_children("*","Skeleton3D",true,false)
	if skeletons.is_empty():
		return result
	var sk := skeletons[0] as Skeleton3D
	for gear in [["spine_005","CouronneSylve","Diademe",_crown],
			["spine_003","ManteauSylve","Ramure",_mantle],
			["hand_R","SceptreSylve","ChasseAmbre",_sceptre]]:
		var id := sk.find_bone(gear[0])
		if id == -1:
			continue
		var socket := BoneAttachment3D.new()
		socket.name = gear[1]
		socket.bone_name = gear[0]
		sk.add_child(socket)
		var ornament := _part(socket,"Tharok" + String(gear[2]),gear[3])
		ornament.transform = sk.get_bone_global_rest(id).affine_inverse()
		result.append(ornament)
	return result

func _crown() -> void:
	# La face du GLB est creusée sous l'arcade et fuit vers les tempes.
	_eyes(Vector3(0,1.202,0.205),0.069,0.034,Color("53f456"),0.45,-0.41,0.12,0.52)
	var brow := Vector3(0,1.346,0.225)
	for s: float in [-1,1]:
		_arc(Vector3(s*0.008,1.198,0.237),Vector3(s*0.054,1.212,0.266),Vector3(s*0.097,1.252,0.202),0.012,INK)
		_arc(Vector3(s*0.023,1.222,0.242),Vector3(s*0.068,1.252,0.256),Vector3(s*0.104,1.259,0.208),0.005,BRASS)
		_arc(Vector3(s*0.043,1.173,0.22),Vector3(s*0.081,1.14,0.219),Vector3(s*0.121,1.198,0.171),0.005,GOLDEN)
		_leaf(Vector3(0.064*s,1.146,0.227),Vector3(0.103*s,-0.069,-0.023),0.03,SHADE)
		_leaf(Vector3(0.052*s,1.154,0.233),Vector3(0.104*s,-0.055,-0.015),0.015,JADE)
		var root := Vector3(s*0.244,1.391,-0.064)
		var elbow := Vector3(s*0.474,1.488,-0.144)
		var fork := Vector3(s*0.621,1.581,-0.247)
		rod(root,elbow,0.047,CEDAR,0.038,8)
		rod(elbow,fork,0.043,CEDAR,0.031,8)
		rod(fork,Vector3(s*0.648,1.68,-0.283),0.035,CEDAR,0.019,7)
		rod(Vector3(s*0.648,1.68,-0.283),Vector3(s*0.597,1.797,-0.254),0.022,BRASS,0.002,7)
		var tine := Vector3(s*0.782,1.624,-0.26)
		rod(fork,tine,0.03,CEDAR,0.018,7)
		rod(tine,Vector3(s*0.848,1.731,-0.229),0.02,BRASS,0.001,7)
		rod(elbow,elbow+Vector3(-0.055*s,0.19,0.046),0.034,BRASS,0.002,7)
		for j in 4:
			var p := root.lerp(fork,0.24+0.19*j)
			_leaf(p,Vector3(s*(0.14-j*0.021),0.103-0.09*(j%2),0.06),0.052,BUD if j%2 else JADE)
		var bead := fork+Vector3(0.022*s,-0.181,0.004)
		rod(fork,bead,0.007,BRASS)
		jewel(bead,Vector3(0.037,0.071,0.038),GOLDEN)
		jewel(bead+Vector3.BACK*0.012,Vector3(0.03,0.058,0.037),SAP)
		rod(brow,root,0.017,BRASS,0.011)
		_leaf(brow,Vector3(s*0.188,0.12,-0.13),0.055,PINE)
		_leaf(brow,Vector3(s*0.09,0.202,-0.096),0.048,JADE)
		_leaf(brow,Vector3(s*0.14,0.06,-0.04),0.023,BRASS)
		# Barbe en rangées décalées, les mèches courtes encadrent la bouche.
		for i in 4:
			var start := Vector3(s*(0.048+0.047*i),1.078+0.024*i,0.296-0.024*i)
			_leaf(start,Vector3(s*(0.022+0.022*i),-0.344+0.045*i,0.09-0.022*i),0.091,SHADE)
			_leaf(start+Vector3.BACK*0.019,Vector3(s*(0.023+0.024*i),-0.252+0.032*i,0.092-0.018*i),0.063,MOSS if i<2 else JADE)
			var vein := start+Vector3.BACK*0.021
			_arc(vein,vein+Vector3(s*0.021,-0.131+i*0.019,0.096-i*0.009),
				vein+Vector3(s*(0.023+0.024*i),-0.252+0.032*i,0.092-0.018*i),0.006,BUD if i<2 else SAP)
	_leaf(Vector3(0,1.039,0.303),Vector3(0,-0.328,0.063),0.082,PINE)
	_leaf(Vector3(0,1.026,0.333),Vector3(0,-0.219,0.039),0.058,BUD)
	_leaf(brow,Vector3(0,0.243,-0.12),0.071,PINE)
	jewel(brow,Vector3(0.081,0.114,0.03),INK)
	jewel(brow+Vector3.BACK*0.016,Vector3(0.071,0.101,0.031),GOLDEN)
	jewel(brow+Vector3.BACK*0.038,Vector3(0.05,0.076,0.029),JADE)
	jewel(brow+Vector3.BACK*0.053,Vector3(0.03,0.052,0.025),SAP)

func _mantle() -> void:
	for s: float in [-1,1]:
		var shoulder := Vector3(s*0.306,1.041,-0.061)
		_bud(shoulder,Vector3(0.177,0.114,0.174),SHADE,-s*0.28)
		for j in 9:
			var a := j*0.38
			var out := Vector3(s*sin(a),0,cos(a))
			var p := shoulder+out*0.065+Vector3.UP*0.059
			_leaf(p,out*0.193-Vector3.UP*0.216,0.089,SHADE)
			_leaf(p+Vector3.UP*0.036,out*0.21-Vector3.UP*0.14,0.076,JADE if j%2 else PINE)
			_leaf(p+Vector3.UP*0.048,out*0.168-Vector3.UP*0.073,0.064,BUD if j%3==0 else MOSS)
		var clasp := Vector3(0.267*s,0.981,0.177)
		rod(clasp,shoulder+Vector3(0,0.06,0.014),0.033,BRASS,0.017)
		jewel(clasp,Vector3(0.095,0.122,0.064),CEDAR)
		jewel(clasp+Vector3.BACK*0.023,Vector3(0.073,0.099,0.056),GOLDEN)
		jewel(clasp+Vector3.BACK*0.042,Vector3(0.05,0.079,0.059),JADE)
		rod(Vector3(0,0.85,-0.274),Vector3(s*0.318,1.019,-0.198),0.015,BRASS)
		for j in 3:
			var p := Vector3((0.057+0.08*j)*s,1.049,-0.217)
			_leaf(p,Vector3(s*0.072,-0.309+j*0.05,-0.072),0.097,JADE if j%2 else PINE)
	jewel(Vector3(0,0.892,-0.275),Vector3(0.085,0.144,0.041),BRASS)
	jewel(Vector3(0,0.892,-0.294),Vector3(0.058,0.101,0.042),SAP)

func _sceptre() -> void:
	var heart := Vector3(-0.887,1.353,0.17)
	jewel(heart,Vector3(0.157,0.197,0.069),BRASS)
	jewel(heart+Vector3.BACK*0.018,Vector3(0.133,0.16,0.079),JADE)
	jewel(heart+Vector3.BACK*0.044,Vector3(0.096,0.133,0.081),SAP)
	for s in [-1,1]:
		var p := heart+Vector3(s*0.119,0,-0.076)
		_leaf(p,Vector3(s*0.119,0.205,-0.006),0.084,SHADE)
		_leaf(p+Vector3.BACK*0.025,Vector3(s*0.137,0.137,0.027),0.058,MOSS)
		_leaf(p,Vector3(s*0.126,-0.087,0.026),0.061,JADE)
	rod(Vector3(-0.869,1.089,0.072),Vector3(-0.875,1.132,0.066),0.067,BRASS,0.079,10)

## L'animation de veille part de la même pose que la marche, pieds fixes.
## Seuls le regard, la respiration et le poignet armé parcourent la boucle.
const WATCH := "Sylve/Veille"
const PERIOD := 3.0
static var _watch: AnimationLibrary

static func install_watch(player: AnimationPlayer) -> bool:
	if player.has_animation(WATCH):
		return true
	if not player.has_animation("Walking"):
		return false
	if _watch == null:
		var source := player.get_animation("Walking")
		var loop := Animation.new()
		loop.length = PERIOD
		loop.loop_mode = Animation.LOOP_LINEAR
		for i in source.get_track_count():
			var type := source.track_get_type(i)
			if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			if source.track_get_key_count(i) == 0:
				continue
			var path := source.track_get_path(i)
			var track := loop.add_track(type)
			loop.track_set_path(track,path)
			var bone := path.get_concatenated_subnames()
			if type != Animation.TYPE_ROTATION_3D or bone not in ["spine_005","spine_002","hand_R","upper_arm_L"]:
				loop.track_insert_key(track,0.0,source.track_get_key_value(i,0))
				continue
			var base := source.rotation_track_interpolate(i,0.0)
			for j in 17:
				var p := TAU*j/16.0
				var turn := Vector3.ZERO
				match bone:
					"spine_005": turn = Vector3(0.035*sin(2*p),0.18*sin(p),-0.032*sin(p))
					"spine_002": turn.x = -0.035*sin(p)
					"hand_R": turn.z = -0.105*sin(p)
					"upper_arm_L": turn.x = 0.06*sin(p)
				loop.rotation_track_insert_key(track,PERIOD*j/16.0,base*Quaternion.from_euler(turn))
		_watch = AnimationLibrary.new()
		_watch.add_animation("Veille",loop)
	return player.add_animation_library("Sylve",_watch) == OK
