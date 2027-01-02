class_name Adv3DHeroRig
extends Node3D
## Adv3DHeroRig.gd — Animation procédurale du héros 3D (construit par Adv3DHeroModel.make_hero).
##
## Un seul appel par image : animate(delta, vitesse_réelle_m_s, vitesse_de_rotation_rad_s).
## • Marche → course : mélange continu selon la vitesse ; la cadence suit la distance parcourue
##   (pas de pieds qui glissent), genoux pliés en phase de balancier, bassin qui descend au contact,
##   contre-rotation épaules / bassin, bras opposés aux jambes avec coudes pliés, buste penché en course.
## • Départ et freinage : le corps se penche dans la variation de vitesse (penché en avant à
##   l'accélération, en arrière à la décélération), genou d'impulsion au départ, regard stabilisé.
## • Virages : le corps s'incline vers l'intérieur et la tête anticipe la direction ; les hanches
##   s'enrôlent dans le virage et la cadence raccourcit pour éviter le glissement des pieds.
## • Repos : respiration, transfert de poids, regard qui se promène, clignements d'yeux.
## • Pans du manteau et sac à ressort (inertie), tête stabilisée.

const HIP_Y := 0.95
const LEG_LEN := 0.95
const RUN_FROM := 3.4          # m/s : début de la course (vitesse max de l'explorateur : 5,0)
const RUN_FULL := 4.9

var hips: Node3D
var torso: Node3D
var chest: Node3D
var head: Node3D
var eyes: Node3D
var cape: Node3D
var pack: Node3D
var arms: Array[Node3D] = []
var fores: Array[Node3D] = []
var legs: Array[Node3D] = []
var shins: Array[Node3D] = []
var sleeve_skeletons: Array[Skeleton3D] = []
var trouser_skeletons: Array[Skeleton3D] = []
var weapon_kind: String = ""
var wrists: Array[Skeleton3D] = []
var ankles: Array[Skeleton3D] = []
var held: Array[Node3D] = [null,null]
var strings: Array[MeshInstance3D] = []
var nocked_arrow: MeshInstance3D
var _follow := 0.0
var ring: Node3D
var mantle: Node3D
var hem: Skeleton3D
var locks: Skeleton3D
var two_handed := false
var has_ferrule := false
var _soles: Array[PackedVector3Array] = []
var _ankle_heights: Array[float] = []
var _guard_weight := 0.0
var _aim := 0.0
var _draw := 0.0

## Les contacts sont prélevés une fois sur la semelle de chaque botte.
## On peut ensuite les transformer avec l'os du pied sans relire un maillage.
func _measure_soles() -> void:
	for joint in shins:
		var shoe := joint.get_node("Shin") as MeshInstance3D
		var sole := PackedVector3Array()
		for p: Vector3 in shoe.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.y < -0.5 and not sole.has(p):
				sole.append(p)
		_soles.append(sole)
		var bottom := 0.0
		for point in sole:
			bottom = minf(bottom, point.y)
		_ankle_heights.append(ankles[_ankle_heights.size()].get_bone_rest(1).origin.y - bottom)

func _plant_feet(lift: float = 0.0) -> void:
	if _soles.is_empty(): return
	var floor_y := INF
	for i in range(2):
		var sk := ankles[i]
		var ankle := sk.get_bone_rest(1).origin
		var rot := Basis(sk.get_bone_pose_rotation(1))
		var pose := hips.transform*legs[i].transform*shins[i].transform*Transform3D(rot,ankle-rot*ankle)
		var vertical := pose.basis.transposed().y
		var lowest := INF
		for point in _soles[i]:
			lowest = minf(lowest,vertical.dot(point))
		floor_y = minf(floor_y,lowest+pose.origin.y)
	hips.position.y += lift-floor_y

func reset_gear() -> void:
	held = [null,null]
	strings.clear()
	nocked_arrow = null
	_follow = 0.0
	two_handed = false
	has_ferrule = false
	ring = null
	mantle = null
	hem = null
	_aim = 0.0
	_draw = 0.0

## Repère commun main / poignée / effet de sort. La main et ses bijoux
## pivotent au poignet, le bouclier reste sanglé à l'avant-bras.
func palm(i: int) -> Vector3:
	var side := -1.0 if i==0 else 1.0
	var center := Vector3(side*0.058,-0.281,0.076)
	if wrists.is_empty(): return center
	var pivot := wrists[i].get_bone_rest(1).origin
	return pivot+wrists[i].get_bone_pose_rotation(1)*(center-pivot)

## Solveur analytique dans le repère du thorax. Le coude suit le plan choisi
## par le pôle, sans étirer les membres si la cible sort de portée.
func _reach(i: int, target: Vector3, pole: Vector3, blend: float, roll: float = 0.0) -> void:
	var from := arms[i].position
	var delta := target-from
	var axis := delta.normalized()
	var upper := fores[i].position
	var lower := palm(i)
	var a := upper.length()
	var b := lower.length()
	var d := clampf(delta.length(),absf(a-b)+0.001,a+b-0.001)
	var projection := (a*a+d*d-b*b)/(2.0*d)
	var away := (pole-axis*axis.dot(pole)).normalized()
	var elbow := axis*projection+away*sqrt(maxf(0,a*a-projection*projection))
	var arm_q := Quaternion(upper.normalized(),elbow.normalized())
	var hand_dir := arm_q.inverse()*(axis*d-elbow).normalized()
	var fore_q := Quaternion(lower.normalized(),hand_dir)
	if roll!=0.0:
		# La pronation tourne autour de l'axe coude-paume. Elle préserve
		# exactement la prise calculée, y compris au contact de la corde.
		fore_q = Quaternion(hand_dir,roll)*fore_q
	arms[i].quaternion = arms[i].quaternion.slerp(arm_q,blend)
	fores[i].quaternion = fores[i].quaternion.slerp(fore_q,blend)

func _aim_bow(swing: float) -> void:
	var chest_space := (hips.basis*torso.basis*chest.basis).inverse()
	# Décaler la corde du côté de l'arc pendant le déplacement, puis
	# présenter la poignée devant le buste. La cible reste à portée du coude.
	var carry := arms[0].position+Vector3(-0.253,-0.305+0.048*swing,0.342+0.073*swing)
	var aim := Vector3(-0.346,0.321,0.582)
	# Avancer le bras avant de remonter l'arc. La corde contourne le menton.
	var reach := smoothstep(0.0,0.81,_aim)
	var grip_target := carry.lerp(aim,reach)
	grip_target.z = lerpf(carry.z,aim.z,1.0-pow(1.0-reach,3.0))
	_reach(0,grip_target,Vector3(-1,-1,0),1.0)
	if _aim<=0.0: return
	if nocked_arrow:
		# Éviter la bascule entre deux arcs de rotation opposés lorsque
		# le coude passe de la garde à la visée.
		fores[1].quaternion = fores[1].quaternion.slerp(Quaternion.IDENTITY,smoothstep(0.0,0.85,_aim))
	var grip := arms[0].transform*fores[0].transform*palm(0)
	# La corde repart dès la décoche. Le bras poursuit le geste à sa
	# propre vitesse sans tirer la main vers l'avant avec la corde.
	var hand_pull := maxf(_follow,_draw) if nocked_arrow else _draw
	var nock := grip+chest_space*Vector3(0,0,HeroMetalwork.NOCK.z-0.157*hand_pull)
	var release := _aim*(1.0-hand_pull)
	_reach(1,nock+chest_space*Vector3(0.13,0.04,-0.36)*release,Vector3(1,0.39,0.18),_aim)

func _grip_spacing() -> float:
	return 0.118 if weapon_kind=="staff" else 0.074

## Les deux poings partagent un manche. Les cibles sont exprimées dans le
## thorax pour accompagner sa torsion, y compris entre deux pas.
func _two_hand_grip() -> Basis:
	var long_staff := weapon_kind=="staff"
	var swing := _aim-_draw
	var direction := Vector3(-0.74+0.64*swing,0.57-0.65*swing+0.28*_draw,0.45+0.53*swing).normalized()
	var mid := Vector3(0,0.018+0.12*_aim,0.323+0.077*_aim-0.44*maxf(0.0,arms[1].position.x-0.3))
	if long_staff:
		# Le talon doit passer au-dessus de la cuisse et le fût devant le menton.
		mid = Vector3(0,0.19+0.025*_aim,0.47+0.017*_aim)
		direction = Vector3(-0.82,0.64-0.38*swing,0.204+0.064*swing).normalized()
	var spacing := _grip_spacing()
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		_reach(i,mid-direction*side*spacing,Vector3(side,-1.0,-0.16),1.0)
	var up := direction if long_staff else -direction
	var x := up.cross(Vector3.BACK).normalized()
	return Basis(x,up,x.cross(up))

## Les doigts sont orientés après les deux solveurs de bras. Toute rotation
## du faisceau se fait autour de la prise et ne déplace jamais l'arme.
func _pose_fingers(i: int, both: Basis) -> void:
	var sk := wrists[i]
	if sk.get_bone_count()==2: return
	var side := -1.0 if i==0 else 1.0
	var axis := Vector3.UP
	var openness := 0.0
	var wrist := Basis(sk.get_bone_pose_rotation(1))
	var fore := arms[i].basis*fores[i].basis*wrist
	if two_handed:
		axis = fore.inverse()*both.y
		if weapon_kind!="staff": axis = -axis
	elif held[i]:
		axis = wrist.inverse()*held[i].basis.y
	elif weapon_kind=="bow" and i==1:
		# Libérer d'abord l'index et le majeur. L'annulaire et l'auriculaire
		# restent plus courbés pendant le retour à la bandoulière.
		var up := (hips.basis*torso.basis*chest.basis*fore).inverse()*Vector3.UP
		axis = Vector3.UP.lerp(up,_aim)
		openness = 0.18*(1.0-_guard_weight)+0.87*_aim-1.28*_draw
	else:
		axis = Vector3(0,0.68,0.73)
		openness = 0.82+0.38*_aim
		if i==0 and weapon_kind=="staff":
			# Déployer les doigts de la main qui lance le sort.
			axis = Vector3(0.64,0.39,0.68)
			openness = 1.17+0.51*_aim-0.18*_draw
	var grip := Quaternion(Vector3.UP,axis.normalized())
	if i==1 and weapon_kind=="staff" and not two_handed and held[i]:
		# La verticale seule ne définit pas la torsion du poignet quand
		# le coude dépasse la paume. Laisser le pouce suivre le fût.
		grip = (wrist.inverse()*held[i].basis).orthonormalized().get_rotation_quaternion()
	sk.set_bone_pose_rotation(2,grip)
	for j in range(5):
		var spread: float = [1.0,0.86,0.64,0.47,-0.64][j]
		if i==0 and weapon_kind=="staff" and not held[0] and not two_handed:
			if get_meta("hero_class","")=="Mage" and j in [2,3]:
				spread *= 0.46
			elif get_meta("hero_class","")=="Heal":
				spread = [0.98,0.94,0.87,0.77,-0.72][j]
		var turn := side*openness*spread
		sk.set_bone_pose_rotation(3+j,Quaternion(Vector3.UP,turn*0.56))
		sk.set_bone_pose_rotation(8+j,Quaternion(Vector3.UP,turn*0.84))

func _is_heavy_grip() -> bool:
	return weapon_kind in ["mace", "axe"]

## Orienter le marteau dans le repère du thorax. Le manche pivote dans
## la paume sans tirer le coude. Le pouce suit l'axe de la tête en acier.
func _hammer_frame() -> Basis:
	var impact := maxf(_aim-_draw,0.0)
	var up := Vector3(0.57,0.78,0.44)
	up = up.lerp(Vector3(0.91,0.48,0.45),1.0-_guard_weight)
	up = up.lerp(Vector3(0.78,0.63,0.10),_draw)
	up = up.lerp(Vector3(0.63,-0.49,0.81),impact)
	# Quand le coude plie, éviter de rabattre le pommeau sur l'avant-bras.
	var fore := (arms[1].basis*fores[1].basis*palm(1)).normalized()
	up -= fore*maxf(0.0,up.dot(fore)-0.12)*0.84
	up.x = maxf(up.x,0.61)
	up = up.normalized()
	var edge := up.cross(Vector3.BACK).normalized()
	up = (up-fore*maxf(0.0,up.dot(fore)-0.05)).normalized()
	edge = (edge-up*edge.dot(up)).normalized()
	return Basis(edge,up,edge.cross(up))

func sync_grips() -> void:
	if wrists.is_empty(): return
	var trunk := hips.basis*torso.basis*chest.basis
	var both := _two_hand_grip() if two_handed else Basis.IDENTITY
	for i in range(2):
		var palm_pos := palm(i)
		var rot := Basis(wrists[i].get_bone_pose_rotation(1))
		var socket := held[i]
		if not socket: continue
		if i==0 and weapon_kind not in ["bow","dual"]:
			socket.transform = Transform3D(Basis(Vector3.RIGHT,0.58)*Basis(Vector3.UP,-0.23),Vector3(-0.08,-0.25,0.085))
			continue
		if two_handed:
			rot = (arms[i].basis*fores[i].basis).transposed()*both
			palm_pos += rot.y*_grip_spacing()*(1.0 if weapon_kind=="staff" else -1.0)
		elif _is_heavy_grip():
			rot = (arms[i].basis*fores[i].basis).inverse()*_hammer_frame()
			if weapon_kind=="axe": rot *= Basis(Vector3.UP,PI)
		elif weapon_kind=="dual" and get_meta("hero_class","")=="Assassin":
			# Lame de parade à gauche, lame en prise inversée à droite.
			var side := -1.0 if i==0 else 1.0
			var axis := Vector3(side*0.62,0.74,0.48 if i==0 else -0.14)
			var slash := Vector3(side*0.56,0.35,1.0 if i==0 else -1.0)
			axis = axis.lerp(slash,_aim).normalized()
			rot = (arms[i].basis*fores[i].basis).inverse()*Basis(Quaternion(Vector3.UP,axis))
		elif weapon_kind=="staff" or weapon_kind=="bow":
			# Maintenir le foyer et la corde à la verticale malgré la flexion du coude.
			var arm_basis := trunk*arms[i].basis*fores[i].basis
			var carrying := 0.58*(1.0-_guard_weight) if has_ferrule else 0.0
			var target := Basis(Vector3.RIGHT,lerpf(0.06+carrying,0.92,_aim))*Basis(Vector3.BACK,-0.085)
			if weapon_kind=="bow":
				var rest := Basis(Vector3.UP,0.72)*Basis(Vector3.BACK,0.41)
				target = (trunk.orthonormalized()*rest).slerp(Basis.IDENTITY,smoothstep(0.0,0.73,_aim))
			# Inverser aussi le léger changement d’échelle du thorax à chaque respiration.
			rot = arm_basis.inverse()*target
		else:
			var forward := -0.85 if weapon_kind=="greatsword" else -0.36
			rot = rot*Basis(Vector3.RIGHT,lerpf(forward,0.29,_aim))
			# Présenter le tranchant en garde. Transition continue vers
			# l'axe du poignet pendant la course et les frappes.
			if _guard_weight>0.0 and weapon_kind=="dual":
				var arm := (trunk*arms[i].basis*fores[i].basis).orthonormalized()
				var pose := Basis(Vector3.BACK,-2.62 if i==0 else 0.39)
				rot = rot.slerp(arm.transposed()*pose,_guard_weight)
		socket.transform = Transform3D(rot,palm_pos)
	for i in range(2):
		_pose_fingers(i,both)
	if ring:
		var sk := wrists[1]
		if sk.get_bone_count()>2:
			ring.transform = sk.get_bone_global_pose(5)
		else:
			ring.transform = Transform3D(Basis(sk.get_bone_pose_rotation(1)),palm(1))
	if strings.size()==2:
		var pull := Vector3(0,0,HeroMetalwork.NOCK.z-0.157*_draw)
		if nocked_arrow:
			nocked_arrow.position = pull+Vector3.UP*0.078
		for i in range(2):
			var end := HeroMetalwork.NOCK
			if i==1: end.y *= -1.0
			var dir := end-pull
			var b := Basis(Quaternion(Vector3.UP,dir.normalized())).scaled_local(Vector3(1,dir.length(),1))
			strings[i].transform = Transform3D(b,pull)

## Les phases sont évaluées en absolu (la fiche et le tactique peuvent sauter
## directement à une clé). Aucun retard accumulé ni interpolation dépendante des FPS.
func _extremities(wave: float, stride_weight: float, action: float, pull: float, recoil: float, lift: float, strike_phase := -1.0) -> void:
	if wrists.is_empty(): return
	_aim = action
	_draw = pull
	for i in range(2):
		var side := -1.0 if i==0 else 1.0
		var swing := sin(wave+float(i)*PI-0.43)*stride_weight
		var bend := 0.086*swing+0.035*sin(wave)*(1.0-stride_weight)
		bend += (0.32*pull-0.28*action if i==1 else -0.12*action)+0.15*recoil
		var angles := Vector3(bend,side*0.13*action,side*(0.058+0.075*swing))
		if i==0 and weapon_kind=="staff" and not held[0] and not two_handed:
			angles.x -= 0.29+0.21*action
			angles.z -= 0.31
		wrists[i].set_bone_pose_rotation(1,Quaternion.from_euler(angles))
		var shin := hips.basis*legs[i].basis*shins[i].basis
		var slope := atan2(-shin.z.y,shin.y.y)
		var ankle := clampf(-slope*0.94+0.075*maxf(0.0,swing),-0.65,0.65)
		ankles[i].set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,ankle))
	if _is_heavy_grip() and not two_handed:
		# Laisser passer le manche devant le flanc pendant le balancement.
		arms[1].rotation.z += 0.19*stride_weight
	if strike_phase >= 0.0 and ATTACK_STANCES.has(get_meta("hero_class", "")) and _ankle_heights.size() == 2:
		_brace_strike(strike_phase, pull, action - pull)
	if lift>=0.0: _plant_feet(lift)
	if has_ferrule and not two_handed and stride_weight>0.0:
		var carry := arms[1].position+Vector3(0.268,-0.279,0.346-0.081*sin(wave))
		_reach(1,carry,Vector3(0.53,-1,-0.68),stride_weight)
	if has_ferrule and not two_handed and _guard_weight>0.0:
		# Au repos, placer la main à hauteur de la poignée une fois le
		# bassin stabilisé. Le coude est libre de suivre la respiration.
		var chest_pose := hips.transform*torso.transform*chest.transform
		var point := chest_pose*(arms[1].position+Vector3(0.31,0,0.24))
		point.y = HeroMetalwork.FERRULE*cos(0.06)*cos(0.085)+0.004
		_reach(1,chest_pose.affine_inverse()*point,Vector3(0.4,-1,-0.75),_guard_weight)
	if has_ferrule and not two_handed and action>0.0:
		# Garder le coude sous la poignée, même lorsque le foyer se
		# projette en avant. Le bâton ne bascule pas autour du poignet.
		var launch := arms[1].position+Vector3(0.315,0.04,0.46)
		launch += Vector3(0.073,0.047,-0.20)*pull
		_reach(1,launch,Vector3(0.62,-1,-0.42),action)
	if weapon_kind=="bow" and _guard_weight>0.0 and get_meta("hero_class","")=="Chasseur":
		# La main libre se pose sur la bandoulière et la lâche avant le tir.
		_reach(1,Vector3(0.149,0.236,0.224),Vector3(0.56,-1,0.44),_guard_weight,-2.16)
	if weapon_kind=="bow":
		_aim_bow(sin(wave)*stride_weight)
	if locks:
		var lag := sin(wave-0.64)*(0.024+0.103*stride_weight)
		var tilt := 0.075*action-0.105*recoil+lag
		locks.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(tilt,0,lag*0.52)))
	if mantle:
		var flare := maxf(cape.rotation.x,0.0)
		mantle.rotation = Vector3(0.12+flare*0.52+0.12*action+0.20*recoil,0,cape.rotation.z)
		var flutter := (0.04+0.115*stride_weight)*sin(wave*2.0-0.8)
		hem.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(0.62*flare+flutter+0.16*recoil,0,0.065*sin(wave))))
	sync_grips()


func _sync_fabric() -> void:
	for i in range(sleeve_skeletons.size()):
		sleeve_skeletons[i].set_bone_pose_rotation(1,fores[i].quaternion)
	for i in range(trouser_skeletons.size()):
		trouser_skeletons[i].set_bone_pose_rotation(1,shins[i].quaternion)

var _phase: float = 0.0
var _stride_amp: float = 0.0
var _t: float = 0.0
var _speed: float = 0.0
var _w: float = 0.0            # 0 = immobile, 1 = marche franche
var _r: float = 0.0            # 0 = marche, 1 = course
var _bank: float = 0.0
var _turn_look: float = 0.0
var _cape_a: float = 0.0
var _cape_v: float = 0.0
var _pack_y: float = 0.0
var _pack_v: float = 0.0
var _prev_hip_y: float = HIP_Y
var _prev_speed: float = 0.0
var _acc: float = 0.0           # accélération lissée (m/s²) : penché au départ, freinage en arrière
var _turn_in: float = 0.0       # enrôlement des hanches dans le virage
var _thigh_len: float = 0.43    # hanche → genou (mesuré dans setup, Univers GLB)
var _shin_len: float = 0.52     # genou → plante
var _toe_ext: float = 0.28      # profondeur du bout de botte (mesurée dans setup)
var _look: Vector2 = Vector2.ZERO
var _look_target: Vector2 = Vector2.ZERO
var _look_timer: float = 2.0
var _blink_timer: float = 2.5
var _blink: float = -1.0
var _idle_time: float = 0.0
var _stance: float = 0.0          # -1 / +1 : jambe d'appui au repos (déhanché), 0 en marche
var _stance_target: float = 1.0
var _stance_timer: float = 4.0
var _head_base: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _fidget_t: float = -1.0       # étirement au repos : -1 = inactif, sinon temps écoulé (s)
var _fidget_wait: float = 9.0
const FIDGET_LEN := 2.2


var _face: MeshInstance3D
var _emotion := Vector3.ZERO

## Les copies ISO conservent leurs propres paramètres de profondeur.
## Ne jamais modifier le matériau partagé des portraits ou d'un autre héros.
func _expression(value: Vector3) -> void:
	if _face == null or _emotion.is_equal_approx(value):
		return
	_emotion = value
	var ink := _face.material_override as ShaderMaterial
	if ink:
		ink.set_shader_parameter("expression", value)


func setup() -> void:
	hips = get_node("Hips")
	torso = hips.get_node("Torso")
	chest = torso.get_node("Chest")
	head = chest.get_node("Head")
	eyes = head.get_node("Eyes")
	if has_meta("glb_source"):
		_face = head.get_node_or_null("HeadMesh") as MeshInstance3D
		if _face and _face.material_override is ShaderMaterial:
			_face.material_override = _face.material_override.duplicate()
	cape = hips.get_node("Cape")
	pack = chest.get_node("Pack")
	for side: String in ["L", "R"]:
		var a: Node3D = chest.get_node("Arm" + side)
		arms.append(a)
		fores.append(a.get_node("Forearm" + side))
		var l: Node3D = hips.get_node("Leg" + side)
		legs.append(l)
		shins.append(l.get_node("Shin" + side))
	if not ankles.is_empty(): _measure_soles()
	_head_base = head.position + Vector3(0.0, 0.0, 0.03)   # tête légèrement en avant (cou naturel)
	_thigh_len = absf(shins[0].position.y)
	for m: MeshInstance3D in shins[0].find_children("*", "MeshInstance3D", true, false):
		if m.name == &"Shin" and not ankles.is_empty():
			_toe_ext = m.get_aabb().end.z
			break
		if m.position.y < -0.1:
			_shin_len = absf(m.position.y)
			var bb := m.get_aabb()
			_toe_ext = maxf(absf(bb.position.z), absf(bb.end.z))
			break
	_rng.randomize()
	_stance_target = 1.0 if _rng.randf() < 0.5 else -1.0
	animate(0.0, 0.0, 0.0)


static func _k(delta: float, rate: float) -> float:
	return 1.0 - exp(-delta * rate)


## Ressort amorti (valeur, vitesse) → nouvelle [valeur, vitesse].
static func _spring(x: float, v: float, target: float, stiff: float, damp: float, delta: float) -> Vector2:
	v += (target - x) * stiff * delta
	v *= exp(-damp * delta)
	x += v * delta
	return Vector2(x, v)


## Tangage à chaque réception, contre-rotation et transfert latéral à chaque foulée.
## La course augmente l’amorti vertical et resserre le balancement latéral.
static func _upper_stride(phase: float, run: float, weight: float) -> Vector3:
	var compression := -cos(2.0 * phase - 0.58) * lerpf(0.029, 0.055, run)
	var shoulders := -sin(phase - 0.24) * lerpf(0.155, 0.22, run)
	var roll := cos(phase - 0.32) * lerpf(0.055, 0.035, run)
	return Vector3(compression, shoulders, roll) * weight


func animate(delta: float, speed: float, turn_rate: float) -> void:
	if nocked_arrow:
		nocked_arrow.hide()
		_follow = 0.0
	_t += delta
	_speed = lerpf(_speed, speed, _k(delta, 10.0))
	if delta > 0.0:
		_acc = lerpf(_acc, (_speed - _prev_speed) / delta, _k(delta, 7.0))
		_turn_in = lerpf(_turn_in, clampf(turn_rate * 0.07, -0.32, 0.32), _k(delta, 4.0))
	_prev_speed = _speed
	_w = lerpf(_w, clampf(_speed / 1.4, 0.0, 1.0), _k(delta, 9.0))
	_r = lerpf(_r, clampf((_speed - RUN_FROM) / (RUN_FULL - RUN_FROM), 0.0, 1.0), _k(delta, 6.0))
	var still: float = 1.0 - _w
	if _speed < 0.2:
		_idle_time += delta
	else:
		_idle_time = 0.0

	# ── cycle de pas : 1 tour = 2 pas ; longueur de foulée croissante avec la vitesse,
	#    cadence raccourcie dans un virage serré (pieds qui glissent moins)
	var cycle_len: float = lerpf(1.35, 2.3, _r) * (1.0 - 0.18 * clampf(absf(turn_rate) * 0.3, 0.0, 1.0) * _w)
	_phase = wrapf(_phase + _speed * delta / cycle_len * TAU, 0.0, TAU)
	var leg_amp: float = (0.42 + 0.20 * _r) * _w
	_stride_amp = leg_amp
	var arm_amp: float = (0.34 + 0.40 * _r) * _w
	var accel_lean: float = clampf(_acc * 0.014, -0.14, 0.22)

	# ── déhanché au repos : le poids passe d'une jambe à l'autre de temps en temps
	if _idle_time > 0.6:
		_stance_timer -= delta
		if _stance_timer <= 0.0:
			_stance_target = -_stance_target
			_stance_timer = _rng.randf_range(5.0, 9.0)
	var stance_goal: float = _stance_target * still if _idle_time > 0.6 else 0.0
	_stance = lerpf(_stance, stance_goal, _k(delta, 2.2))
	var st: float = _stance                     # < 0 : appui sur la jambe gauche (x négatif)

	# ── bassin : descend au contact (jambes écartées), monte au croisement ; rebond en course
	var spread: float = absf(sin(_phase))
	var drop: float = LEG_LEN * (1.0 - cos(leg_amp * spread))
	var bounce: float = _r * _w * 0.05 * (1.0 - spread)
	var breath: float = sin(_t * 1.9)
	_bank = lerpf(_bank, clampf(-turn_rate * _speed * 0.018, -0.3, 0.3), _k(delta, 6.0))
	# bassin basculé vers l'avant (cambrure), penché dans l'accélération, roulis du côté de la jambe libre
	hips.rotation = Vector3(0.06 + accel_lean * 0.55, sin(_phase) * 0.10 * _w + _turn_in * _w + st * 0.05, _bank + st * 0.06 + cos(_phase) * 0.035 * _w)

	# Les épaules passent après les hanches, la poitrine absorbe le contact au sol.
	var stride := _upper_stride(_phase, _r, _w)
	var twist := stride.y + _turn_in * _w * 0.48
	var lean: float = 0.045 * _w + 0.17 * _r
	var yaw_rel: float = twist - hips.rotation.y
	torso.rotation = Vector3(-0.02 + lean * 0.50 + accel_lean * 0.6 + stride.x * 0.38,
		yaw_rel * 0.40, -hips.rotation.z * 0.42 + stride.z * 0.50)
	chest.rotation = Vector3(-0.07 + lean * 0.50 + accel_lean * 0.3 + stride.x * 0.62,
		yaw_rel * 0.60, -hips.rotation.z * 0.22 - st * 0.035 - _bank * 0.10 + stride.z * 0.50)
	chest.scale = Vector3(1.0 + breath * 0.008 * still, 1.0 + breath * 0.012 * still, 1.0 + breath * 0.016 * still)

	# ── jambes : balancier, talon qui remonte quand la jambe revient vers l'avant ; au repos, jambe libre détendue
	var reach: float = 0.0
	for i: int in range(2):
		var sgn_l: float = -1.0 if i == 0 else 1.0
		var p: float = _phase + float(i) * PI
		var s: float = sin(p)
		var c: float = cos(p)
		var free: float = maxf(0.0, st * sgn_l)          # cette jambe ne porte pas le poids
		var support: float = maxf(0.0, -st * sgn_l)
		legs[i].rotation = Vector3(-s * leg_amp - 0.06 - free * 0.1, sgn_l * free * 0.04, -hips.rotation.z - sgn_l * (support * 0.035 - 0.012))
		# Genou : flexion au balancier (c < 0, le pied se lève au lieu de fouir le sol),
		# appui presque tendu (c > 0, le tibia ne doit pas se redresser sous la hanche).
		var knee: float = 0.07 + _w * (0.08 + _r * 0.12) - maxf(0.0, -c) * (0.60 + 0.40 * _r) * _w + maxf(0.0, c) * 0.12 * _w + free * 0.2 + maxf(accel_lean, 0.0) * 0.65
		if not ankles.is_empty():
			# +Z vers l'avant. Quand la cuisse revient (cos > 0), le talon
			# passe derrière le genou, puis la jambe s'étend pour le contact.
			var swing := maxf(0.0,c)*_w
			knee = 0.09+0.12*_w+free*0.2+(0.52+0.57*_r)*swing*swing
			legs[i].rotation.x -= 0.52*knee
		shins[i].rotation = Vector3(knee, 0, 0)
		# Point le plus bas de la botte : plante (0,52 sous le genou) + bout/heel qui pivote (±0,28).
		var ang: float = legs[i].rotation.x + knee
		reach = maxf(reach, _thigh_len * cos(legs[i].rotation.x) + _shin_len * cos(ang) + _toe_ext * absf(sin(ang)))

	# ── bassin : descend au contact (jambes écartées), mais jamais plus bas que la portée
	#    réelle de la jambe la plus basse : aucun pied enterré.
	var hip_y: float = maxf(HIP_Y - drop + bounce - 0.015 * _r - absf(st) * 0.012, reach)
	hips.position = Vector3(cos(_phase) * 0.022 * _w + st * 0.035, hip_y, 0.0)

	# ── bras : opposés aux jambes, coudes toujours un peu pliés, mains légèrement vers l'avant
	for i: int in range(2):
		var sgn: float = -1.0 if i == 0 else 1.0
		var s2: float = sin(_phase + float(i) * PI - 0.19)
		var carry := 0.36 if (i==0 and weapon_kind=="bow") or (i==1 and weapon_kind=="staff") else 1.0
		var idle_sway: float = sin(_t * 1.9 + float(i) * 0.8) * 0.03 * still
		arms[i].rotation = Vector3(s2 * arm_amp * carry + idle_sway - 0.05 + lean * 0.3, -sgn * 0.12 * still, sgn * (0.09 + 0.05 * _r + breath * 0.012 * still) + st * 0.03)
		fores[i].rotation = Vector3(-(0.28 + 0.12 * _w + 0.85 * _r * carry + maxf(0.0, -s2) * 0.25 * _w), sgn * 0.25 * still, 0.0)

	# ── étirement : après un long repos, le héros lève les bras, se cambre et lève le nez
	var fid: float = _update_fidget(delta)
	if fid > 0.0:
		var up: float = fid * (1.0 - 0.15 * sin(_t * 9.0))
		for i2: int in range(2):
			var sg: float = -1.0 if i2 == 0 else 1.0
			arms[i2].rotation = arms[i2].rotation.lerp(Vector3(-2.7, -sg * 0.15, sg * 0.35), up)
			fores[i2].rotation = fores[i2].rotation.lerp(Vector3(-0.25, 0.0, 0.0), up)
		chest.rotation.x -= 0.16 * fid
		torso.rotation.x -= 0.06 * fid

	# ── tête : stabilisée, regarde dans le virage, se promène au repos
	_turn_look = lerpf(_turn_look, clampf(turn_rate * 0.09, -0.45, 0.45), _k(delta, 5.0))
	_update_look(delta)
	head.position = _head_base
	head.rotation = Vector3(0.05 - lean * 0.6 - accel_lean * 0.3 - 0.35 * fid + _look.y - stride.x * 0.76,
		-twist * 0.83 + _look.x * still + _turn_look, -_bank * 0.24 - stride.z * 0.78 + _look.x * 0.08 * still)

	# ── yeux : clignements
	_blink_timer -= delta
	if _blink_timer <= 0.0 and _blink < 0.0:
		_blink = 0.0
	if _blink >= 0.0:
		_blink += delta
		var b: float = clampf(1.0 - absf(_blink - 0.07) / 0.07, 0.0, 1.0)
		eyes.scale = Vector3(1.0, maxf(0.08, 1.0 - b), 1.0)
		if _blink > 0.14:
			_blink = -1.0
			eyes.scale = Vector3.ONE
			_blink_timer = _rng.randf_range(0.15, 0.3) if _rng.randf() < 0.18 else _rng.randf_range(2.2, 5.0)

	# ── pans du manteau (ressort) : s'écartent avec la vitesse, ondulent à chaque pas
	var cape_target: float = 0.04 + 0.22 * _w + 0.38 * _r + sin(_phase * 2.0) * 0.05 * _w + sin(_t * 1.3) * 0.02 * still
	if delta > 0.0:
		var cs: Vector2 = _spring(_cape_a, _cape_v, cape_target, 90.0, 7.0, delta)
		_cape_a = maxf(cs.x, -0.05)
		_cape_v = cs.y
		# le sac rebondit avec un temps de retard sur le bassin
		var hv: float = (hip_y - _prev_hip_y) / delta
		var ps: Vector2 = _spring(_pack_y, _pack_v - hv * 0.25, 0.0, 160.0, 10.0, delta)
		_pack_y = clampf(ps.x, -0.04, 0.04)
		_pack_v = ps.y
	_prev_hip_y = hip_y
	cape.rotation = Vector3(_cape_a, 0.0, sin(_phase) * 0.05 * _w)
	pack.position = Vector3(0.0, Adv3DHeroModel.H_PACK.y - Adv3DHeroModel.H_CHEST.y + _pack_y, Adv3DHeroModel.H_PACK.z)
	pack.rotation.x = -_pack_y * 2.0
	_rest_guard(still * (1.0 - fid) * (1.0 - clampf(absf(_acc) * 0.04, 0.0, 0.8)), breath, cos(_t * 1.9))
	if _face:
		_idle_signature(fposmod(_t,6.8)/6.8,still*(1.0-fid)*smoothstep(0.9,1.7,_idle_time))
		_expression(Vector3(0.62,0.24,0.46)*fid)
	_extremities(_phase+still*_t*1.9,_w,0.0,0.0,0.0,bounce)
	_sync_fabric()


## Courbe d'étirement 0 → 1 → 0 ; se déclenche après un long repos, puis toutes les 14-26 s d'immobilité.
func _update_fidget(delta: float) -> float:
	if _idle_time < 0.5:
		_fidget_t = -1.0
		_fidget_wait = maxf(_fidget_wait, 9.0) if _idle_time == 0.0 else _fidget_wait
		return 0.0
	if _fidget_t < 0.0:
		_fidget_wait -= delta
		if _fidget_wait <= 0.0:
			_fidget_t = 0.0
		return 0.0
	_fidget_t += delta
	if _fidget_t >= FIDGET_LEN:
		_fidget_t = -1.0
		_fidget_wait = _rng.randf_range(14.0, 26.0)
		return 0.0
	return smoothstep(0.0, 0.5, _fidget_t) * (1.0 - smoothstep(FIDGET_LEN - 0.6, FIDGET_LEN, _fidget_t))


## Déclenche l'étirement tout de suite (tests / captures).
func force_fidget() -> void:
	_fidget_t = 0.0


## 0 = marche ou repos, 1 = pleine course.
func run_amount() -> float:
	return _r


func _update_look(delta: float) -> void:
	if _idle_time > 1.2:
		_look_timer -= delta
		if _look_timer <= 0.0:
			if _rng.randf() < 0.35:
				_look_target = Vector2.ZERO
			else:
				_look_target = Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.12, 0.14))
			_look_timer = _rng.randf_range(1.8, 4.5)
	else:
		_look_target = Vector2.ZERO
		_look_timer = _rng.randf_range(0.8, 2.0)
	_look = _look.lerp(_look_target, _k(delta, 3.5))


## Pour les tests : amplitude actuelle du pas (radians).
func stride() -> float:
	return _stride_amp * 2.0


## Les deux modèles GLB partagent les articulations, chacun a sa garde.
## La pose est recalculée après la base et avant la synchronisation du tissu.
## Garde de repos par classe : pose asymétrique, appuis et port d'armes distincts.
## thigh : cuisses (L, R) ; upper/lower : bras et avant-bras (L, R) ; knee : flexion du tibia ;
## chest/head : bases de rotation ; shift/turn : déhanché et enrôlement du bassin.
const CLASS_GUARDS := {
	"Chasseur": {"shift": 0.065, "turn": 0.13, "drop": 0.009, "chest": Vector3(-0.06, -0.15, 0.035), "head": Vector3(-0.066, 0.112, -0.097),
		"thigh": [Vector3(-0.33, -0.18, -0.21), Vector3(0.16, 0.18, 0.09)],
		"upper": [Vector3(-0.174, -0.14, -0.47), Vector3(0.36, -0.18, 0.61)],
		"lower": [Vector3(-0.55, -0.12, 0.074), Vector3(-1.41, -0.52, -0.65)], "knee": 0.21},
	"Tank": {"shift": 0.055, "turn": 0.015, "drop": 0.012, "chest": Vector3(-0.034, 0.043, 0.075), "head": Vector3(-0.14, 0.16, -0.021),
		"thigh": [Vector3(-0.36, -0.23, -0.35), Vector3(0.26, 0.21, 0.31)],
		"upper": [Vector3(0.03, -0.21, -0.50), Vector3(0.21, -0.22, 0.39)],
		"lower": [Vector3(-0.69, -0.14, 0.10), Vector3(-0.53, 0.2, 0.09)], "knee": 0.24},
	"Assassin": {"shift": -0.02, "turn": 0.24, "drop": 0.013, "chest": Vector3(0.075, -0.14, -0.07), "head": Vector3(-0.03, 0.02, 0.08),
		"thigh": [Vector3(-0.31, -0.23, -0.28), Vector3(0.14, 0.28, 0.23)],
		"upper": [Vector3(-0.23, -0.18, -0.39), Vector3(0.19, -0.17, 0.48)],
		"lower": [Vector3(-1.41, -0.14, 0.19), Vector3(-0.54, 0.18, 0.06)], "knee": 0.26},
	"Heal": {"shift": -0.03, "turn": 0.10, "drop": 0.011, "chest": Vector3(0.02, -0.12, -0.03), "head": Vector3(0.0, 0.08, 0.05),
		"thigh": [Vector3(-0.24, -0.12, -0.14), Vector3(0.12, 0.18, 0.15)],
		"upper": [Vector3(0.07, -0.24, -0.41), Vector3(-0.13, -0.19, 0.52)],
		"lower": [Vector3(-1.24, -0.53, -0.26), Vector3(-1.02, 0.08, 0.08)], "knee": 0.20},
	"Mage": {"shift": -0.035, "turn": 0.22, "drop": 0.011, "chest": Vector3(0.05, -0.12, -0.06), "head": Vector3(0.04, 0.04, 0.07),
		"thigh": [Vector3(-0.26, -0.21, -0.21), Vector3(0.15, 0.16, 0.12)],
		"upper": [Vector3(-0.08, -0.29, -0.39), Vector3(-0.12, -0.18, 0.48)],
		"lower": [Vector3(-1.62, -0.52, -0.14), Vector3(-1.17, 0.17, 0.08)], "knee": 0.20},
	"Sylvain": {"shift": -0.035, "turn": 0.19, "drop": 0.011, "chest": Vector3(0.035, -0.22, -0.055), "head": Vector3(0.0, 0.0, 0.065),
		"thigh": [Vector3(-0.34, -0.14, -0.27), Vector3(0.17, 0.21, 0.19)],
		"upper": [Vector3(0.03, -0.29, -0.34), Vector3(0.21, -0.2, 0.46)],
		"lower": [Vector3(-0.94, -0.11, 0.1), Vector3(-0.59, 0.18, 0.08)], "knee": 0.21},
}


## Le geste part de la garde de classe. Le solveur des mains et l'appui
## des chaussures sont appliqués ensuite, comme pour les frappes.
func _celebrate(p: float) -> void:
	var gather := smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.16, 0.38, p))
	var rise := smoothstep(0.11, 0.43, p) * (1.0 - smoothstep(0.67, 1.0, p))
	var follow := smoothstep(0.31, 0.57, p) * (1.0 - smoothstep(0.70, 0.97, p))
	var dip := 0.19 * gather
	for i in range(2):
		legs[i].rotation.x -= dip
		shins[i].rotation.x += 2.0 * dip
	torso.rotation.x += 0.09 * gather - 0.075 * rise
	head.rotation.x += 0.12 * gather - 0.10 * follow
	cape.rotation.x += 0.17 * follow
	match get_meta("hero_class", ""):
		"Tank":
			# Poing gauche en l'air, arme près du flanc.
			arms[0].rotation.x -= 1.84 * rise
			arms[0].rotation.z -= 0.19 * rise
			fores[0].rotation.x -= 0.36 * follow
			chest.rotation.y -= 0.21 * rise
		"Chasseur":
			# Salut de la main de corde, sans encocher de flèche.
			_guard_weight *= 1.0 - rise
			arms[1].rotation += Vector3(-1.06, 0.17, 0.33) * rise
			fores[1].rotation.x -= 0.48 * follow
			head.rotation.z -= 0.15 * follow
		"Assassin":
			# Révérence brève, lames rejetées de chaque côté.
			torso.rotation.x += 0.35 * rise
			chest.rotation.y += 0.26 * rise
			head.rotation.x += 0.19 * follow
			arms[0].rotation.z -= 0.63 * rise
			arms[1].rotation.z += 0.73 * rise
		"Heal":
			# Ouvre les bras et relève le regard.
			arms[0].rotation.z -= 0.86 * rise
			arms[1].rotation.z += 0.81 * rise
			fores[0].rotation.x += 0.49 * follow
			chest.rotation.x -= 0.09 * rise
		"Mage":
			# Le bâton reste vertical, le bras libre décrit un arc.
			arms[0].rotation += Vector3(-1.24, 0.0, -0.63) * rise
			fores[0].rotation.x += 0.52 * follow
			chest.rotation.y -= 0.30 * rise
			head.rotation.y += 0.20 * follow
		"Sylvain":
			# Balayage vers l'extérieur avec transfert sur l'appui gauche.
			hips.position.x -= 0.055 * rise
			chest.rotation.z += 0.14 * rise
			arms[0].rotation.x -= 0.83 * rise
			arms[0].rotation.z -= 1.04 * follow
			fores[0].rotation.x += 0.62 * follow


## Sortir rapidement de la ligne puis reprendre l'appui, sans déplacer
## le nœud du combattant ni modifier sa case. La tête garde la cible en vue.
func _sidestep(p: float) -> float:
	var evade := smoothstep(0.0, 0.24, p) * (1.0 - smoothstep(0.33, 0.83, p))
	var load_leg := smoothstep(0.04, 0.31, p) * (1.0 - smoothstep(0.42, 0.94, p))
	var recover := smoothstep(0.46, 0.74, p) * (1.0 - smoothstep(0.74, 1.0, p))
	var side := -1.0 if get_meta("hero_class", "") in ["Chasseur", "Mage", "Tank"] else 1.0
	var lean := side * (evade - 0.13 * recover)
	hips.position.x += 0.092 * lean
	hips.rotation.y += 0.12 * lean
	torso.rotation += Vector3(-0.15 * evade, 0.18 * lean, -0.19 * lean)
	chest.rotation += Vector3(-0.055 * evade, 0.14 * lean, -0.11 * lean)
	head.rotation += Vector3(0.14 * evade, -0.36 * lean, 0.24 * lean)
	cape.rotation.x += 0.21 * load_leg
	for i in range(2):
		var sign_i := -1.0 if i == 0 else 1.0
		var knee := (0.25 + 0.06 * sign_i * side) * load_leg
		legs[i].rotation.x -= knee
		shins[i].rotation.x += 2.0 * knee
		arms[i].rotation.z += sign_i * 0.23 * evade
		fores[i].rotation.x -= 0.20 * load_leg
	return load_leg


func _rest_guard(amount: float, breath: float, sway: float) -> void:
	_guard_weight = amount
	if amount <= 0.0 or not has_meta("glb_source"):
		return
	var g: Dictionary = CLASS_GUARDS.get(get_meta("hero_class", ""), CLASS_GUARDS["Sylvain"])
	var shift: float = g["shift"]
	var turn: float = g["turn"]
	hips.position = hips.position.lerp(Vector3(shift * (0.9 + 0.1 * (0.5 + 0.5 * sway)), HIP_Y - float(g["drop"]) + 0.006 * breath, 0), amount)
	hips.rotation = hips.rotation.lerp(Vector3(0.014 * breath, turn + 0.01 * sway, 0.008 * sway), amount)
	torso.rotation = torso.rotation.lerp(Vector3(0.035 + 0.016 * breath, -turn * 0.55 + 0.02 * sway, -shift + 0.006 * sway), amount)
	var cb: Vector3 = g["chest"]
	chest.rotation = chest.rotation.lerp(Vector3(cb.x + 0.032 * breath, cb.y + 0.03 * sway, cb.z + 0.006 * sway), amount)
	var hb: Vector3 = g["head"]
	head.rotation += Vector3(hb.x - 0.129 + 0.016 * breath, hb.y - 0.135 + turn * 0.55 + 0.03 * sway, hb.z + 0.008 * sway) * amount
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var thigh: Vector3 = g["thigh"][i]
		legs[i].rotation = legs[i].rotation.lerp(thigh, amount)
		# Compenser le roulis de la cuisse avant de régler la cheville.
		var shin := Basis.from_euler(thigh).transposed() * Basis(Vector3.UP, side * float(g["knee"]))
		shins[i].quaternion = shins[i].quaternion.slerp(shin.get_rotation_quaternion(), amount)
		var upper: Vector3 = g["upper"][i]
		var lower: Vector3 = g["lower"][i]
		if weapon_kind=="staff" and i==1 and not two_handed:
			upper.z += 0.16
			lower.z += 0.22
		if weapon_kind=="dual" and i==0:
			upper.z -= 0.27
		if weapon_kind=="bow" and i==0:
			upper.z -= 0.20
		upper.x += 0.012 * sway * side
		upper.z += 0.008 * breath * side
		lower.x += 0.015 * breath
		arms[i].rotation = arms[i].rotation.lerp(upper, amount)
		fores[i].rotation = fores[i].rotation.lerp(lower, amount)


## Le thorax encaisse en premier, le bassin amortit, la tête et les tissus suivent.
## Les trois composantes règlent le recul, la torsion et la flexion des jambes.
const IMPACT_RESPONSE := {
	"Tank": Vector3(0.54, 0.44, 1.12),
	"Chasseur": Vector3(0.91, -0.85, 0.80),
	"Assassin": Vector3(0.74, 1.35, 1.04),
	"Heal": Vector3(1.05, -0.54, 0.80),
	"Mage": Vector3(1.08, 0.70, 0.74),
	"Sylvain": Vector3(0.79, -1.08, 0.96),
}


func _absorb_hit(p: float, strength: float) -> float:
	var response: Vector3 = IMPACT_RESPONSE.get(get_meta("hero_class", ""), Vector3.ONE)
	var force := clampf(strength, 0.0, 1.38)
	var shock := smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.14, 0.54, p)) * force
	var lag := smoothstep(0.055, 0.24, p) * (1.0 - smoothstep(0.24, 0.71, p)) * force
	var settle := smoothstep(0.32, 0.56, p) * (1.0 - smoothstep(0.56, 0.94, p)) * force
	var pitch := (shock - 0.21 * settle) * response.x
	var twist := (shock - 0.24 * settle) * response.y
	var crouch := lag * response.z
	hips.position.y -= 0.066 * crouch
	hips.position.x += 0.028 * response.y * lag
	hips.rotation.y -= 0.055 * response.y * lag
	torso.rotation += Vector3(-0.102 * pitch, 0.115 * twist, 0.052 * twist)
	chest.rotation += Vector3(-0.226 * pitch, 0.116 * twist, 0.042 * twist)
	head.rotation += Vector3((0.115 * shock - 0.16 * lag) * response.x, -0.11 * twist, -0.045 * twist)
	cape.rotation.x += 0.18 * lag
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		arms[i].rotation += Vector3(0.21 * pitch, 0.0, side * 0.09 * lag)
		fores[i].rotation.x -= 0.18 * lag
		legs[i].rotation.x -= 0.28 * crouch
		shins[i].rotation.x += 0.56 * crouch
	return lag


## Accent de classe avant le calcul des prises. Le moment de libération du
## sort, la visée de l'arc et les contraintes des armes restent communs.
func _class_gesture(wind: float, release: float, p: float) -> void:
	var follow := smoothstep(0.46, 0.63, p) * (1.0 - smoothstep(0.63, 0.96, p))
	match get_meta("hero_class", ""):
		"Tank":
			# Engager le poids de l'épaule, puis freiner une arme lourde.
			torso.rotation.x += 0.095 * release + 0.061 * follow
			chest.rotation.z += 0.085 * wind - 0.11 * follow
			arms[1].rotation.x -= 0.19 * wind
		"Chasseur":
			# Tir stable, retour de l'épaule de corde après la décoche.
			torso.rotation.x -= 0.074 * release
			chest.rotation.z += 0.048 * wind - 0.041 * follow
			head.rotation.x += 0.046 * release
		"Assassin":
			# Traverse en diagonale puis ramène le coude près du corps.
			torso.rotation.z += 0.105 * wind - 0.126 * release
			hips.position.x -= 0.034 * release
			fores[0].rotation.x -= 0.31 * follow
		"Heal":
			# Ouvre les deux mains en remontant le buste.
			chest.rotation.x -= 0.085 * release
			for i in range(2):
				arms[i].rotation.z += (-1.0 if i == 0 else 1.0) * (0.36 * release + 0.12 * follow)
		"Mage":
			# Arme haut, projette le foyer puis replie la main libre.
			arms[1].rotation.x -= 0.28 * wind
			torso.rotation.x += 0.13 * release - 0.074 * wind
			fores[0].rotation.x -= 0.37 * follow
		"Sylvain":
			# Balayage latéral guidé par le bras gauche.
			chest.rotation.z += 0.115 * release - 0.068 * wind
			arms[0].rotation.z -= 0.34 * wind + 0.21 * follow
			hips.position.x += 0.044 * follow


## Demi-largeur, avance du pied gauche (+Z), flexion, transfert avant.
## Les chevilles restent à des coordonnées fixes dans le repère du héros
## pendant le passage du poids de la jambe arrière à la jambe avant.
const ATTACK_STANCES := {
	"Chasseur": Vector4(0.335, 0.195, 0.035, 0.026),
	"Tank": Vector4(0.365, 0.155, 0.072, 0.095),
	"Assassin": Vector4(0.275, 0.245, 0.094, 0.132),
	"Heal": Vector4(0.255, 0.115, 0.027, 0.032),
	"Mage": Vector4(0.290, 0.170, 0.048, 0.070),
	"Sylvain": Vector4(0.315, 0.175, 0.060, 0.065),
}


## Les mouvements sont évalués à partir de la phase, même en cas de saut
## d'image. Seuls les sorts munis de leur vrai arc adoptent le tir bas.
var _kneel := 0.0
var _drive := 0.0
var _slam := 0.0
var _rapid := 0.0
var _kick := 0.0


func _spell_gesture(spell: String, p: float, wind: float, release: float) -> void:
	var cls := String(get_meta("hero_class", ""))
	var open := smoothstep(0.0, 0.26, p) * (1.0 - smoothstep(0.70, 1.0, p))
	var strike := smoothstep(0.24, 0.49, p) * (1.0 - smoothstep(0.51, 0.85, p))
	var follow := smoothstep(0.47, 0.64, p) * (1.0 - smoothstep(0.64, 0.94, p))
	if weapon_kind == "bow":
		if spell in ["Tir précis", "Tir ciblé", "Tir de grâce", "Tir perçant ultime"]:
			_kneel = open
			torso.rotation.x += 0.11 * open
			head.rotation.x -= 0.09 * open
		elif spell in ["Tir en rafale", "Volée de flèches", "Tir de dispersion"]:
			_rapid = open
			cape.rotation.z += 0.24 * sin(p * TAU) * open
		elif spell in ["Tir explosif", "Tir de recul", "Tir légendaire", "Flèche du destin"]:
			_kick = smoothstep(0.47, 0.57, p) * (1.0 - smoothstep(0.57, 0.84, p))
			chest.rotation.x -= 0.24 * _kick
			head.rotation.x += 0.17 * _kick
			cape.rotation.x += 0.34 * follow
		return
	match cls:
		"Tank":
			if spell in ["Protection", "Garde haute", "Rempart", "Bouclier légendaire", "Coup de bouclier", "Charge", "Charge du titan", "Revers de bouclier"]:
				var rush := spell in ["Charge", "Charge du titan", "Coup de bouclier", "Revers de bouclier"]
				_drive = strike if rush else 0.0
				chest.rotation.y += 0.42 * open
				torso.rotation.x += 0.24 * _drive
				head.rotation.y -= 0.35 * open
				if not two_handed and weapon_kind != "dual":
					arms[0].rotation = arms[0].rotation.lerp(Vector3(-0.54 - 0.78 * _drive, -0.21, -0.43), open)
					fores[0].rotation.x = lerpf(fores[0].rotation.x, -1.32 + 0.9 * _drive, open)
			elif _is_heavy_grip() or two_handed:
				_slam = strike
				torso.rotation.x += 0.27 * strike - 0.19 * wind
				chest.rotation.y -= 0.32 * wind
				cape.rotation.x += 0.40 * follow
		"Assassin":
			_drive = 0.78 * strike
			torso.rotation.x += 0.21 * strike
			if weapon_kind == "dual":
				# Deux coupes décalées, une seule résolution des dégâts.
				var first := smoothstep(0.12, 0.36, p) * (1.0 - smoothstep(0.37, 0.64, p))
				var second := smoothstep(0.35, 0.56, p) * (1.0 - smoothstep(0.56, 0.86, p))
				chest.rotation.y += 0.52 * first - 0.65 * second
				for i in range(2):
					var cut := first if i == 0 else second
					var side := -1.0 if i == 0 else 1.0
					arms[i].rotation = arms[i].rotation.lerp(Vector3(-1.22, -side * 0.57, side * 0.38), cut)
					fores[i].rotation.x = lerpf(fores[i].rotation.x, -0.26, cut)
			elif not two_handed:
				arms[1].rotation.x -= 0.32 * strike
				fores[1].rotation.x += 0.28 * strike
		"Mage":
			# Les mains se rapprochent du foyer avant la poussée.
			torso.rotation.x += 0.25 * strike - 0.14 * wind
			head.rotation.x -= 0.13 * strike
			chest.rotation.y += 0.33 * wind - 0.20 * strike
			if not two_handed:
				arms[0].rotation.z += 0.61 * wind - 0.47 * strike
				fores[0].rotation.x -= 0.72 * wind
				if not has_ferrule:
					arms[1].rotation.z -= 0.49 * wind - 0.38 * strike
		"Heal":
			var rise := smoothstep(0.13, 0.51, p) * (1.0 - smoothstep(0.59, 0.94, p))
			head.rotation.x -= 0.22 * rise
			chest.rotation.x -= 0.15 * rise
			for i in range(2):
				var side := -1.0 if i == 0 else 1.0
				arms[i].rotation.z += side * (0.90 * rise - 0.33 * wind)
				arms[i].rotation.x -= 0.66 * rise
			cape.rotation.x += 0.27 * follow
		"Sylvain":
			var root := spell in ["Ronce", "Racines étrangleuses", "Racines protectrices", "Lierre", "Épine"]
			_slam = strike if root else 0.0
			chest.rotation.y += 0.47 * sin(p * TAU) * open
			arms[0].rotation.z -= 0.78 * open
			arms[0].rotation.x -= 0.78 * wind - 0.64 * _slam
			torso.rotation.x += 0.48 * _slam
			head.rotation.x -= 0.16 * _slam


func _watch(p: float, vitality: float) -> void:
	var tired := 1.0 - smoothstep(0.08, 0.32, vitality)
	var breath := sin(p * TAU * 2.0)
	var glance := sin(TAU * p) * (0.5 + 0.5 * cos(TAU * p))
	head.rotation.y += 0.31 * glance
	chest.rotation.y += 0.072 * glance
	torso.rotation.x += tired * (0.19 + 0.048 * breath)
	chest.rotation.x += tired * (0.10 + 0.051 * breath)
	head.rotation.x += tired * (0.068 - 0.06 * breath)
	for i in range(2):
		arms[i].rotation.x += 0.17 * tired
		legs[i].rotation.x -= 0.12 * tired
		shins[i].rotation.x += 0.24 * tired


## Un temps d'observation suivi d'un geste plus court. Les deux reviennent
## à zéro aux extrémités de la boucle, avant le calcul des mains et des pieds.
func _idle_signature(p: float, weight: float) -> void:
	var lead := smoothstep(0.08,0.27,p)*(1.0-smoothstep(0.36,0.67,p))*weight
	var echo := smoothstep(0.24,0.46,p)*(1.0-smoothstep(0.51,0.83,p))*weight
	match get_meta("hero_class", ""):
		"Tank":
			# Rehausse l'épaule et serre la garde du bouclier.
			chest.rotation.z -= 0.058*lead
			arms[0].rotation.x -= 0.24*lead
			fores[0].rotation.x -= 0.29*echo
			head.rotation.x += 0.084*echo
		"Chasseur":
			# Contrôle de la corde ou du tranchant de l'arme équipée.
			head.rotation.x += 0.105*lead
			head.rotation.y -= 0.24*lead
			arms[0].rotation.x -= 0.15*lead
			fores[1].rotation.x -= 0.23*echo
		"Assassin":
			head.rotation.y -= 0.47*lead
			head.rotation.z += 0.10*echo
			torso.rotation.x += 0.078*echo
			arms[1].rotation.z += 0.16*echo
		"Heal":
			head.rotation.z -= 0.132*lead
			fores[0].rotation.x -= 0.38*echo
			arms[0].rotation.z -= 0.18*lead
		"Mage":
			arms[0].rotation.x -= 0.37*lead
			fores[0].rotation.x -= 0.41*echo
			head.rotation.x += 0.155*echo
		"Sylvain":
			head.rotation.x -= 0.175*lead
			head.rotation.z += 0.13*echo
			chest.rotation.x -= 0.062*echo


func _combat_expression(role: String, p: float, vitality: float, recoil: float) -> void:
	var face := Vector3.ZERO
	var pulse := smoothstep(0.0,0.28,p)*(1.0-smoothstep(0.57,1.0,p))
	match role:
		"idle":
			var fatigue := 1.0-smoothstep(0.08,0.34,vitality)
			_idle_signature(p,1.0-fatigue)
			face = Vector3(-0.75,0.72,-0.36)*fatigue
		"victory":
			face = Vector3(1.0,0.48,0.62)*pulse
		"attack", "cast", "volley", "ranged":
			face = Vector3(-0.67,-0.82,-0.23)*pulse
		"dodge":
			face = Vector3(-0.6,0.24,1.0)*pulse
		"hit":
			face = Vector3(-1.0,0.84,-0.79)*clampf(recoil*1.65,0,1)
		"dead":
			face = Vector3(-0.8,0.42,-0.4)*smoothstep(0.05,0.51,p)
	_expression(face)


func _brace_strike(p: float, wind: float, release: float) -> void:
	var cls := String(get_meta("hero_class", ""))
	var style: Vector4 = ATTACK_STANCES[cls]
	var bow := weapon_kind == "bow"
	if bow:
		style = ATTACK_STANCES.Chasseur
	var brace := smoothstep(0.0, 0.23, p) * (1.0 - smoothstep(0.72, 1.0, p))
	var drive := maxf(0.0, release) - 0.65 * wind
	var recoil := smoothstep(0.45, 0.54, p) * (1.0 - smoothstep(0.54, 0.76, p))
	# L'archer ouvre le bassin avant de tendre la corde. Conserver l'axe
	# des épaules et de la flèche, y compris avec un arc interclasse.
	var upper := hips.basis * torso.basis
	var turn := 0.47 if bow else 0.17 + drive * 0.13
	hips.rotation.y = lerpf(hips.rotation.y, turn, brace)
	torso.basis = hips.basis.inverse() * upper
	var sink := style.z * (0.55 + 0.45 * wind)
	if cls == "Heal" and not bow:
		sink *= 1.0 - release
	hips.position.y = lerpf(hips.position.y, 0.86 - sink, brace)
	hips.position.z = style.w * drive - (0.032 if bow else 0.012) * recoil
	hips.position.x = lerpf(hips.position.x, 0.012 - style.w * drive * 0.55, brace)
	hips.position.y = lerpf(hips.position.y, 0.455, _kneel)
	hips.position.y -= 0.067 * _drive + 0.077 * _slam
	hips.position.z += 0.091 * _drive - 0.060 * _kick
	cape.rotation.x += 0.14 * wind + 0.28 * recoil
	cape.rotation.z += 0.12 * drive
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var yaw := (0.78 if bow else 0.40) if i == 1 else -0.10
		var knee_axis := Basis(Vector3.UP, yaw * (1.0 - _kneel))
		var sole := Basis(Vector3.UP, yaw)
		var pivot := ankles[i].get_bone_rest(1).origin
		var target := Vector3(side * style.x, _ankle_heights[i], -side * style.y)
		if _kneel > 0.0:
			# Le talon arrière se soulève. Le pivot reste à la hauteur
			# nécessaire pour que la pointe de la botte touche le sol.
			target = target.lerp(Vector3(side * 0.225, target.y, 0.36 if i == 0 else -0.475), _kneel)
			if i == 1:
				sole = knee_axis * Basis(Vector3.RIGHT, 1.14 * _kneel)
				var height := 0.0
				for point in _soles[i]:
					height = maxf(height, -(sole * (point - pivot)).y)
				target.y = height
		# Ouverture en deux temps, jambe arrière puis pied avant. Le pied
		# de départ reste en garde tant que l'autre se met en place.
		var delay := 0.075 if i == 0 else 0.0
		var step := smoothstep(delay, delay + 0.19, p) * (1.0 - smoothstep(0.70 + delay, 0.925 + delay, p))
		var thigh: Vector3 = CLASS_GUARDS[cls].thigh[i]
		var guard_shin := Basis(Vector3.UP, side * float(CLASS_GUARDS[cls].knee))
		var home := Basis.from_euler(thigh) * shins[i].position + guard_shin * pivot + legs[i].position
		var rest := Basis(Vector3.UP, float(CLASS_GUARDS[cls].turn)) * home
		rest.x += float(CLASS_GUARDS[cls].shift)
		rest.y = target.y
		var foot := rest.lerp(target, step)
		foot.y += 0.045 * sin(PI * step)
		# Deux segments de longueur constante. Le genou pointe dans le
		# sens des orteils, même quand les hanches pivotent.
		var delta := foot - hips.transform * legs[i].position
		var reach := minf(delta.length(), _thigh_len + pivot.length() - 0.0001)
		var axis := delta.normalized()
		var pole := knee_axis.z.slide(axis).normalized()
		var along := (reach * reach + _thigh_len * _thigh_len - pivot.length_squared()) / (2.0 * reach)
		var knee := axis * along + pole * sqrt(maxf(0.0, _thigh_len * _thigh_len - along * along))
		var thigh_world := Basis(Quaternion(Vector3.DOWN, knee.normalized())) * knee_axis
		var shin_world := Basis(Quaternion((knee_axis * pivot).normalized(), (axis * reach - knee).normalized())) * knee_axis
		legs[i].quaternion = legs[i].quaternion.slerp((hips.basis.inverse() * thigh_world).get_rotation_quaternion(), brace)
		shins[i].quaternion = shins[i].quaternion.slerp((thigh_world.inverse() * shin_world).get_rotation_quaternion(), brace)
		var sk := ankles[i]
		sk.set_bone_pose_rotation(1, sk.get_bone_pose_rotation(1).slerp((shin_world.inverse() * sole).get_rotation_quaternion(), brace))


func combat_pose(role: String, phase: float, hit_strength: float = 1.0, spell := "", vitality := 1.0, watch_yaw := 0.0) -> void:
	_kneel = 0.0
	_drive = 0.0
	_slam = 0.0
	_rapid = 0.0
	_kick = 0.0
	var p := clampf(phase, 0.0, 1.0)
	var beat := sin(p * PI)
	var locomotion := role in ["walk","run"]
	var step := sin(p * TAU) if locomotion else 0.0
	var gait := 0.66 if role=="run" else 0.43
	var breath := sin(p*TAU) if role=="idle" else 0.0
	# Garde vivante : harmoniques de la période de la pose (boucle sans saut), épaules qui
	# balancent lentement, poids qui se transfère, tête qui scrute.
	var sway := sin(p*TAU*2.0+1.1) if role=="idle" else 0.0
	var shift := cos(p*TAU) if role=="idle" else 0.0
	# Relaxed asymmetrical stance, bent elbows and knees, weight on one foot.
	hips.position = Vector3(0.025+0.022*shift, HIP_Y-0.025+0.011*breath, 0)
	hips.rotation = Vector3(0.025+0.014*breath,-0.05+0.025*sway,0.045+0.01*shift)
	torso.rotation = Vector3(-0.02+0.016*breath,0.035+0.02*sway,-0.025+0.006*shift)
	chest.rotation = Vector3(-0.035+0.032*breath,0.035+0.03*sway,-0.015+0.006*shift)
	chest.scale = Vector3(1+0.006*breath,1+0.009*breath,1+0.012*breath)
	head.position = _head_base
	head.rotation = Vector3(0.025+0.016*breath,0.075+0.05*sin(p*TAU+2.1),-0.03+0.008*sway)
	eyes.scale = Vector3.ONE
	cape.rotation = Vector3(0.04+0.05*breath,0,0.02*sway)
	for i in range(2):
		var sign_i := -1.0 if i == 0 else 1.0
		arms[i].rotation = Vector3(-0.08+step*sign_i*gait,0.11*sign_i,sign_i*(0.14 if i==0 else 0.20)+(sin(p*TAU*2.0+float(i)*1.9)*0.035 if role=="idle" else 0.0))
		fores[i].rotation = Vector3(-0.23-0.10*i-maxf(0.0,step*sign_i)*0.35+0.05*breath,sign_i*0.12,0)
		legs[i].rotation = Vector3(-0.07-step*sign_i*gait,0.04*sign_i,sign_i*0.04)
		shins[i].rotation = Vector3(0.11+maxf(0.0,step*sign_i)*0.65,0,0)
		if locomotion and not ankles.is_empty():
			var swing := maxf(0.0,cos(p*TAU)*sign_i)
			shins[i].rotation.x = 0.19+swing*swing*(1.12 if role=="run" else 0.56)
			legs[i].rotation.x -= 0.49*shins[i].rotation.x
	if locomotion:
		# La jambe d’appel des clips tactiques est opposée à celle de l’exploration.
		var phase_leg := p * TAU + PI
		var stride := _upper_stride(phase_leg, 1.0 if role == "run" else 0.0, 1.0)
		var lean := 0.19 if role == "run" else 0.045
		hips.position = Vector3(cos(phase_leg) * 0.022, HIP_Y-0.04-absf(step)*0.08, 0)
		hips.rotation = Vector3(0.035, -step * 0.10, cos(phase_leg) * 0.035)
		var yaw_rel := stride.y - hips.rotation.y
		torso.rotation = Vector3(0.5 * lean + stride.x * 0.38, yaw_rel * 0.4, stride.z * 0.50)
		chest.rotation = Vector3(0.5 * lean + stride.x * 0.62, yaw_rel * 0.6, stride.z * 0.50 - hips.rotation.z * 0.64)
		head.rotation = Vector3(-lean * 0.6 - stride.x * 0.76, -stride.y * 0.83, -stride.z * 0.78)
		cape.rotation.x = 0.24 if role=="run" else 0.13
	if has_meta("glb_source") and role in ["dodge", "victory"]:
		_rest_guard(1.0, 0.0, 1.0)
		var lag := 0.0
		if role == "victory":
			_celebrate(p)
		else:
			lag = _sidestep(p)
		if nocked_arrow:
			nocked_arrow.hide()
		_follow = 0.0
		_combat_expression(role,p,vitality,lag)
		_extremities(p * TAU, 0.0, 0.0, 0.0, lag, 0.0)
		_sync_fabric()
		return
	# Anticipation → release near the existing keyframe → follow-through.
	var aim_weight := smoothstep(0.0,0.24,p)*(1.0-smoothstep(0.58,1.0,p))
	var wind := smoothstep(0.0,0.24,p)*(1.0-smoothstep(0.24,0.49,p))
	var release := smoothstep(0.25,0.49,p)*(1.0-smoothstep(0.58,1.0,p))
	match role:
		"attack","volley","ranged":
			hips.position.y -= 0.052*wind+0.025*release
			chest.rotation.y += -0.34*wind+0.55*release
			if weapon_kind=="bow":
				# Bow hand reaches toward target, rear hand draws then releases.
				arms[0].rotation = arms[0].rotation.lerp(Vector3(-1.32,-0.27,-0.18),aim_weight)
				fores[0].rotation.x = lerpf(-0.24,-0.10,aim_weight)
				arms[1].rotation = arms[1].rotation.lerp(Vector3(-0.82,0.45,0.55),aim_weight)
				fores[1].rotation.x = -0.30-1.42*wind-0.48*release
			elif role in ["ranged","volley"]:
				# No phantom bow: a projectile spell is cast from a free hand
				# if the equipped weapon is a sword, or from the staff focus.
				var use_left := weapon_kind not in ["staff","dual","bow"]
				var idx := 0 if use_left else 1
				arms[idx].rotation.x -= 0.70*wind+1.50*release
				fores[idx].rotation.x -= 1.0*wind+0.20*release
				arms[1-idx].rotation.x -= 0.24*release
			else:
				arms[1].rotation.x += 0.60*wind-1.75*release
				arms[1].rotation.z += 0.40*wind-0.28*release
				fores[1].rotation.x += -0.95*wind-0.36*release
				arms[0].rotation.x -= (1.45 if weapon_kind=="dual" else 0.55)*release
				fores[0].rotation.x -= 0.65*wind
			torso.rotation.x += 0.12*release
			# Le haut du corps accompagne le geste : torsion de la colonne, transfert de poids,
			# tête qui suit la cible.
			hips.position.x += 0.035*wind-0.05*release
			hips.rotation.y += -0.14*wind+0.24*release
			torso.rotation.y += -0.20*wind+0.34*release
			torso.rotation.x += 0.05*wind
			head.rotation.y += 0.12*wind-0.18*release
			head.rotation.x += 0.05*wind-0.03*release
		"cast":
			chest.rotation.x -= 0.16*wind
			torso.rotation.y += -0.10*wind+0.14*release
			head.rotation.x -= 0.10*wind
			hips.position.x += 0.02*wind-0.03*release
			for i in range(2):
				arms[i].rotation.x -= 0.65*wind+1.15*release
				arms[i].rotation.z += (-1.0 if i==0 else 1.0)*0.24*wind
				fores[i].rotation.x -= 0.62*wind+0.35*release
		"dodge":
			# Esquive : le poids fuit l'impact vers l'arrière-côté, buste creusé, bras qui s'ouvrent,
			# appuis fléchis ; retour à la garde sur la fin de la phase.
			var away: float = sin(p*PI)
			hips.position.x -= 0.09*away
			hips.position.y -= 0.06*away
			hips.rotation.z += 0.10*away
			torso.rotation.x -= 0.22*away
			torso.rotation.z += 0.10*away
			chest.rotation.x -= 0.16*away
			head.rotation.x -= 0.10*away
			cape.rotation.x += 0.18*away
			for i in range(2):
				var sd := -1.0 if i == 0 else 1.0
				arms[i].rotation.x -= 0.5*away
				arms[i].rotation.z += sd*0.30*away
				fores[i].rotation.x -= 0.25*away
				legs[i].rotation.x -= 0.15*away
				shins[i].rotation.x += 0.30*away
		"dead":
			var buckle := smoothstep(0.0, 0.49, p)
			var fall := smoothstep(0.27, 1.0, p)
			hips.position.y = HIP_Y * (1.0 - 0.32 * buckle - 0.46 * fall)
			hips.rotation.z = 1.35 * fall
			chest.rotation.x += 0.39 * buckle
			head.rotation.x += 0.34 * fall
			for i in range(2):
				legs[i].rotation.x -= 0.67 * buckle
				shins[i].rotation.x += 1.34 * buckle
				arms[i].rotation.z += (-0.39 if i == 0 else 0.39) * fall
	var strike := role in ["attack","volley","ranged","cast"]
	if strike:
		_class_gesture(wind, release, p)
		if not spell.is_empty():
			_spell_gesture(spell, p, wind, release)
	# Appliquer la garde après les clés de tir qui imposent les angles du coude.
	_guard_weight = 0.0
	if not locomotion:
		var edge := p if role == "dead" else minf(p, 1.0 - p)
		var guard := 1.0 if role in ["idle", "hit"] else 1.0 - smoothstep(0.0, 0.22, edge)
		_rest_guard(guard, breath, cos(p * TAU))
	if role == "idle" and has_meta("glb_source"):
		_watch(p, vitality)
		head.rotation.y += watch_yaw * (0.72 + 0.24 * cos(TAU * p))
	if weapon_kind=="bow" and role in ["attack","volley","ranged","cast"]:
		var turn := lerpf(0.76,1.08,smoothstep(0.25,0.4,arms[1].position.x))
		# Ouvrir les épaules avant d'encorder pour que les barbes longues
		# restent derrière le trajet de la flèche pendant la montée.
		aim_weight = smoothstep(0.0,0.80,aim_weight)
		chest.rotation.y = lerpf(chest.rotation.y,turn-hips.rotation.y-torso.rotation.y,aim_weight)
		head.rotation.y = lerpf(head.rotation.y,-turn,aim_weight)
	elif role in ["attack","volley","ranged"] and not wrists.is_empty():
		# La rotation s'amortit à la poitrine pour que la frappe reste face à la cible.
		chest.rotation.y -= 0.71*release
		head.rotation.y -= 0.14*release
	# Reporter l'abaissement du bassin sur les genoux pour garder la semelle au sol.
	if not ankles.is_empty() and not locomotion and role!="dead":
		var bend := 0.34*wind+0.18*release if role in ["attack","volley","ranged"] else 0.0
		if role == "dodge": bend = 0.34*beat
		for i in range(2):
			legs[i].rotation.x -= bend
			shins[i].rotation.x += 1.95*bend
	var recoil := beat if role == "dodge" else 0.0
	if role == "hit":
		recoil = _absorb_hit(p, hit_strength)
	var flow := smoothstep(0.0,0.25,p)*(1.0-smoothstep(0.60,1.0,p)) if strike else 0.0
	var tension := smoothstep(0.0,0.31,p)*(1.0-smoothstep(0.425,0.49,p)) if strike else 0.0
	if _rapid > 0.0:
		flow = smoothstep(0.0, 0.19, p) * (1.0 - smoothstep(0.53, 0.89, p))
		tension = smoothstep(0.08, 0.24, p) * (1.0 - smoothstep(0.41, 0.49, p))
	if strike and _is_heavy_grip() and not two_handed:
		# L'inertie de la tête lourde répartit le changement de direction
		# sur toute la frappe, au lieu du bref instant de décoche de l'arc.
		flow = smoothstep(0.0,0.25,p)*(1.0-smoothstep(0.51,0.88,p))
		tension = smoothstep(0.0,0.25,p)*(1.0-smoothstep(0.27,0.57,p))
	if nocked_arrow:
		# La trajectoire au-delà de l'arc reste gérée par le combat.
		nocked_arrow.visible = strike and p>=0.205 and p<0.49
		_follow = smoothstep(0.0,0.31,p)*(1.0-smoothstep(0.425,0.66,p)) if strike else 0.0
	if _face:
		_combat_expression(role,p,vitality,recoil)
	var lift := 0.038*(1.0-absf(step)) if role=="run" else 0.0
	_extremities(p*TAU,1.0 if locomotion else 0.0,flow,tension,recoil,-1.0 if role=="dead" else lift, p if strike else -1.0)
	_sync_fabric()
