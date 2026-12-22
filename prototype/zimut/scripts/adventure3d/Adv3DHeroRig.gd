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


func setup() -> void:
	hips = get_node("Hips")
	torso = hips.get_node("Torso")
	chest = torso.get_node("Chest")
	head = chest.get_node("Head")
	eyes = head.get_node("Eyes")
	cape = hips.get_node("Cape")
	pack = chest.get_node("Pack")
	for side: String in ["L", "R"]:
		var a: Node3D = chest.get_node("Arm" + side)
		arms.append(a)
		fores.append(a.get_node("Forearm" + side))
		var l: Node3D = hips.get_node("Leg" + side)
		legs.append(l)
		shins.append(l.get_node("Shin" + side))
	_head_base = head.position + Vector3(0.0, 0.0, 0.03)   # tête légèrement en avant (cou naturel)
	_thigh_len = absf(shins[0].position.y)
	for m: MeshInstance3D in shins[0].find_children("*", "MeshInstance3D", true, false):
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


func animate(delta: float, speed: float, turn_rate: float) -> void:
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

	# ── colonne en S : le ventre suit, la poitrine se redresse et compense le bassin
	var twist: float = -sin(_phase) * 0.12 * _w
	var lean: float = 0.03 * _w + 0.16 * _r
	var yaw_rel: float = twist - hips.rotation.y
	torso.rotation = Vector3(-0.02 + lean * 0.45 + accel_lean * 0.6, yaw_rel * 0.45, -hips.rotation.z * 0.55)
	chest.rotation = Vector3(-0.07 + lean * 0.55 + accel_lean * 0.3 + sin(_phase * 2.0) * 0.02 * _w, yaw_rel * 0.55, -hips.rotation.z * 0.25 - st * 0.035 - _bank * 0.15)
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
		var s2: float = sin(_phase + float(i) * PI)
		var idle_sway: float = sin(_t * 1.9 + float(i) * 0.8) * 0.03 * still
		arms[i].rotation = Vector3(s2 * arm_amp + idle_sway - 0.05 + lean * 0.3, -sgn * 0.12 * still, sgn * (0.09 + 0.05 * _r + breath * 0.012 * still) + st * 0.03)
		fores[i].rotation = Vector3(-(0.28 + 0.12 * _w + 0.85 * _r + maxf(0.0, -s2) * 0.25 * _w), sgn * 0.25 * still, 0.0)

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
	head.rotation = Vector3(0.05 - lean * 0.6 - accel_lean * 0.3 - 0.35 * fid + _look.y + sin(_phase * 2.0) * 0.025 * _w, -twist * 0.85 + _look.x * still + _turn_look, -_bank * 0.3 + _look.x * 0.08 * still)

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
	"Chasseur": {"shift": 0.065, "turn": 0.13, "drop": 0.009, "chest": Vector3(-0.06, -0.15, 0.035), "head": Vector3(0.0, 0.0, -0.08),
		"thigh": [Vector3(-0.23, -0.16, 0.14), Vector3(0.18, 0.16, -0.025)],
		"upper": [Vector3(0.07, -0.20, -0.37), Vector3(0.29, -0.22, 0.42)],
		"lower": [Vector3(-0.43, -0.22, 0.20), Vector3(-0.89, -0.28, -0.39)], "knee": 0.21},
	"Tank": {"shift": 0.055, "turn": -0.08, "drop": 0.012, "chest": Vector3(0.05, 0.10, 0.03), "head": Vector3(0.0, 0.06, -0.05),
		"thigh": [Vector3(-0.23, -0.16, 0.16), Vector3(0.18, 0.16, -0.16)],
		"upper": [Vector3(0.10, -0.24, -0.30), Vector3(0.26, -0.14, 0.34)],
		"lower": [Vector3(-0.55, -0.10, 0.12), Vector3(-0.60, 0.10, 0.10)], "knee": 0.24},
	"Assassin": {"shift": -0.02, "turn": 0.24, "drop": 0.013, "chest": Vector3(0.075, -0.14, -0.07), "head": Vector3(-0.03, 0.02, 0.08),
		"thigh": [Vector3(-0.28, -0.16, 0.12), Vector3(0.18, 0.16, -0.12)],
		"upper": [Vector3(0.12, 0.26, -0.32), Vector3(0.10, -0.20, 0.38)],
		"lower": [Vector3(-0.85, -0.10, 0.15), Vector3(-0.80, 0.05, -0.20)], "knee": 0.26},
	"Heal": {"shift": -0.03, "turn": 0.10, "drop": 0.011, "chest": Vector3(0.02, -0.12, -0.03), "head": Vector3(0.0, 0.08, 0.05),
		"thigh": [Vector3(-0.23, -0.16, 0.09), Vector3(0.18, 0.16, -0.09)],
		"upper": [Vector3(0.10, 0.30, -0.26), Vector3(0.14, -0.26, 0.28)],
		"lower": [Vector3(-0.55, 0.0, 0.06), Vector3(-0.55, 0.10, 0.02)], "knee": 0.20},
	"Mage": {"shift": -0.035, "turn": 0.22, "drop": 0.011, "chest": Vector3(0.05, -0.12, -0.06), "head": Vector3(0.04, 0.04, 0.07),
		"thigh": [Vector3(-0.23, -0.16, 0.10), Vector3(0.18, 0.16, -0.10)],
		"upper": [Vector3(0.06, 0.24, -0.24), Vector3(0.22, -0.16, 0.30)],
		"lower": [Vector3(-0.62, -0.06, 0.10), Vector3(-0.44, 0.20, 0.06)], "knee": 0.20},
	"Sylvain": {"shift": -0.035, "turn": 0.19, "drop": 0.011, "chest": Vector3(0.035, -0.22, -0.055), "head": Vector3(0.0, 0.0, 0.065),
		"thigh": [Vector3(-0.23, -0.16, 0.105), Vector3(0.18, 0.16, -0.105)],
		"upper": [Vector3(0.04, 0.22, -0.19), Vector3(0.18, -0.10, 0.24)],
		"lower": [Vector3(-0.67, -0.05, 0.08), Vector3(-0.50, 0.16, 0.045)], "knee": 0.21},
}


func _rest_guard(amount: float, breath: float, sway: float) -> void:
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
	head.rotation += Vector3(hb.x - 0.035 + 0.016 * breath, hb.y + turn * 0.55 + 0.03 * sway, hb.z + 0.008 * sway) * amount
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var thigh: Vector3 = g["thigh"][i]
		legs[i].rotation = legs[i].rotation.lerp(thigh, amount)
		# La botte est solidaire du tibia. Compenser le roulis de la cuisse.
		var shin := Basis.from_euler(thigh).transposed() * Basis(Vector3.UP, side * float(g["knee"]))
		shins[i].quaternion = shins[i].quaternion.slerp(shin.get_rotation_quaternion(), amount)
		var upper: Vector3 = g["upper"][i]
		var lower: Vector3 = g["lower"][i]
		upper.x += 0.012 * sway * side
		upper.z += 0.008 * breath * side
		lower.x += 0.015 * breath
		arms[i].rotation = arms[i].rotation.lerp(upper, amount)
		fores[i].rotation = fores[i].rotation.lerp(lower, amount)


func combat_pose(role: String, phase: float) -> void:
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
	if locomotion:
		hips.position = Vector3(step*0.018,HIP_Y-0.04-absf(step)*0.08,0)
		hips.rotation.y = step*0.10
		chest.rotation.y = -step*0.14
		torso.rotation.x = 0.12 if role=="run" else 0.04
		head.rotation.y = 0
		cape.rotation.x = 0.24 if role=="run" else 0.13
	# Anticipation → release near the existing keyframe → follow-through.
	var wind := smoothstep(0.0,0.24,p)*(1.0-smoothstep(0.24,0.49,p))
	var release := smoothstep(0.25,0.49,p)*(1.0-smoothstep(0.58,1.0,p))
	match role:
		"attack","volley","ranged":
			hips.position.y -= 0.052*wind+0.025*release
			chest.rotation.y += -0.34*wind+0.55*release
			if weapon_kind=="bow":
				# Bow hand reaches toward target, rear hand draws then releases.
				arms[0].rotation = arms[0].rotation.lerp(Vector3(-1.32,-0.27,-0.18),maxf(wind,release))
				fores[0].rotation.x = lerpf(-0.24,-0.10,maxf(wind,release))
				arms[1].rotation = arms[1].rotation.lerp(Vector3(-0.82,0.45,0.55),maxf(wind,release))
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
		"hit":
			chest.rotation.x -= beat*0.30
			torso.rotation.x -= beat*0.10
			torso.rotation.y += beat*0.14
			head.rotation.x -= beat*0.13
			head.rotation.z += beat*0.08
			hips.position.y -= beat*0.10
			for i in range(2):
				shins[i].rotation.x += beat*0.22
				arms[i].rotation.x += beat*0.30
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
			hips.position.y = HIP_Y*(1.0-p*0.78)
			hips.rotation.z = p*1.35
	# Appliquer la garde après les clés de tir qui imposent les angles du coude.
	if not locomotion and role != "dodge":
		var edge := p if role == "dead" else minf(p, 1.0 - p)
		var guard := 1.0 if role == "idle" else 1.0 - smoothstep(0.0, 0.22, edge)
		_rest_guard(guard, breath, cos(p * TAU))
	_sync_fabric()
