class_name SylveRig
extends MeshInstance3D
## Une surface partagée par espèce, une pose indépendante par individu.
## Les sommets sont liés à des os rigides. Les pattes sont animées dans
## leur plan de marche à partir d'une cible au sol et de deux segments.
var species: String
var bones := Skeleton3D.new()
var _ids: Dictionary
var _limbs: Array[Dictionary] = []
var _clock := 0.0
var _wait := 0.0
var _step := 0.0
var _step_duration := 0.0

func configure(key: String, data: Dictionary, height: float) -> void:
	species = key
	name = key
	mesh = data.mesh
	material_override = HeroGlb.cel(true, Color.WHITE, true, 0.55, true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ids = data.ids
	bones.name = "Squelette"
	add_child(bones)
	for label: String in _ids:
		var id := bones.get_bone_count()
		bones.add_bone(label)
		var parent: int = data.parents[id]
		var point: Vector3 = data.points[id]
		if parent >= 0:
			bones.set_bone_parent(id, parent)
			point -= data.points[parent]
		bones.set_bone_rest(id, Transform3D(Basis.IDENTITY, point))
	bones.reset_bone_poses()
	skeleton = get_path_to(bones)
	skin = data.skin
	var box := mesh.get_aabb()
	var factor := height / maxf(box.size.y, box.size.x * 0.80)
	scale = Vector3.ONE * factor
	position.y = -box.position.y * factor
	extra_cull_margin = height * 0.45
	for i in 4:
		if not _ids.has("Pied%d" % i):
			continue
		var knee: int = _ids["Genou%d" % i]
		var foot: int = _ids["Pied%d" % i]
		var a := bones.get_bone_rest(knee).origin
		var b := bones.get_bone_rest(foot).origin
		var upper := Vector2(-a.y, -a.z)
		var lower := Vector2(-b.y, -b.z)
		_limbs.append({"hip": bones.get_bone_parent(knee), "knee":knee, "foot":foot,
			"base":upper + lower, "a":upper.length(), "b":lower.length(), "start":upper.angle(),
			"flex":upper.angle_to(lower), "sign":signf(upper.cross(lower))})
	set_process(false)

func _joint(label: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	bones.set_bone_pose_rotation(_ids[label], Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func _shift(label: String, delta: Vector3) -> void:
	var id: int = _ids[label]
	bones.set_bone_pose_position(id, bones.get_bone_rest(id).origin + delta)

func _leg(index: int, reach: float, lift: float) -> void:
	var leg := _limbs[index]
	var target: Vector2 = leg.base - Vector2(lift, reach)
	var a: float = leg.a
	var b: float = leg.b
	var d := clampf(target.length(), absf(a - b) + 0.00001, a + b - 0.00001)
	var flex: float = leg.sign * acos(clampf((d*d - a*a - b*b) / (2.0*a*b), -1.0, 1.0))
	var hip := target.angle() - atan2(b * sin(flex), a + b * cos(flex)) - float(leg.start)
	var bend := flex - float(leg.flex)
	bones.set_bone_pose_rotation(leg.hip, Quaternion(Vector3.RIGHT, hip))
	bones.set_bone_pose_rotation(leg.knee, Quaternion(Vector3.RIGHT, bend))
	bones.set_bone_pose_rotation(leg.foot, Quaternion(Vector3.RIGHT, -hip - bend))

## Les groupes en exploration sont cadencés par leur monde. On évite
## un _process par figurine, en particulier pour les groupes éloignés.
func begin_step(duration: float) -> void:
	_step_duration = duration
	_step = duration
	_wait = 0.0

func advance(delta: float, phase: float, nearby: bool, economy: bool) -> void:
	_clock += delta
	_step = maxf(0.0, _step - delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = (0.067 if economy else 0.033) if nearby else 0.33
	if _step > 0.0:
		pose("walk", 1.0 - _step / _step_duration)
	else:
		pose("idle", fposmod(_clock / 3.2 + phase, 1.0))

## ph est une phase normalisée. L'impact coïncide avec le repère du lecteur
## de chaque mode. Toutes les valeurs repartent de la pose de liaison.
func pose(action: String, ph: float, contact := 0.5) -> void:
	var p := clampf(ph, 0.0, 1.0)
	var stride := action in ["walk", "run"]
	var t := p * TAU
	var breathing := sin(t) if action == "idle" else 0.0
	var wave := sin(t) if stride else 0.0
	var prep := 0.0
	var hit := 0.0
	var recoil := 0.0
	var fall := 0.0
	if action in ["attack", "cast", "ranged"]:
		prep = smoothstep(0.0, contact * 0.62, p) * (1.0 - smoothstep(contact * 0.62, contact, p))
		hit = smoothstep(contact * 0.62, contact, p) * (1.0 - smoothstep(contact, 1.0, p))
	elif action == "hit":
		recoil = smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.16, 1.0, p))
	elif action == "dead":
		fall = smoothstep(0.0, 0.9, p)
	var bob := absf(wave)
	var rest := 1.0 if action == "idle" else 0.0
	var nod := 0.035 * breathing
	var look := 0.19 * sin(t) * rest
	var roll := wave * 0.065
	var weight := hit - 0.48 * prep - 0.52 * recoil
	var angle := fall * PI * 0.5
	var base_offset := Vector3(0, 0, 0.115 * weight)
	if fall > 0.0:
		var box := mesh.get_aabb()
		base_offset.x = box.get_center().y * sin(angle)
		base_offset.y = box.position.y * (1.0 - cos(angle)) - box.position.x * sin(angle)
	_joint("Base", -0.10 * recoil, 0, angle)
	_shift("Base", base_offset)
	_joint("Corps", 0.10 * weight, 0.045 * wave, roll)
	_shift("Corps", Vector3(0, 0.014 * breathing + 0.023 * bob - 0.043 * prep, 0))
	if species == "Araknea":
		_joint("Tete", -0.22 * weight + nod, look)
		_joint("Abdomen", -0.13 * breathing - 0.33 * prep + 0.19 * hit, wave * 0.12)
		for i in 8:
			var side := -1.0 if i < 4 else 1.0
			var offset := t + PI * (i % 2) + (PI if i >= 4 else 0.0)
			var raise := maxf(0.0, sin(offset)) if stride else 0.0
			var sweep := cos(offset) if stride else 0.0
			var claw := 0.67 * prep + 0.21 * hit if i % 4 == 0 else 0.0
			_joint("Patte%d" % i, 0, side * (0.25 * sweep - 0.22 * claw), side * (0.33 * raise + claw))
			_joint("Tibia%d" % i, 0, 0, -side * (raise * 0.45 + claw * 0.78))
		return
	for i in _limbs.size():
		var pair := i == 0 or i == 3
		var step := t + (0.0 if pair else PI)
		var spread := 0.145 if _limbs.size() == 4 else 0.133
		# La patte avance pendant le lever et recule pendant l'appui.
		var reach := -spread * cos(step) if stride else 0.0
		var lift := 0.105 * maxf(0, sin(step)) if stride else 0.0
		if _limbs.size() == 2:
			reach += (0.12 if pair else -0.07) * hit
			lift += 0.068 * prep if pair else 0.0
		_leg(i, reach, lift)
	match species:
		"LoupSylve", "LoupAlpha", "SanglierMoussu", "Mouton":
			var alpha := species == "LoupAlpha"
			var wolf := alpha or species == "LoupSylve"
			var howl := hit if alpha and action == "cast" else 0.0
			var sheep := species == "Mouton"
			var graze := rest * smoothstep(0.07,0.34,p) * (1.0 - smoothstep(0.58,0.85,p)) if sheep else 0.0
			_joint("Tete", nod + 0.065 * bob + 0.38 * prep - (0.18 if wolf else 0.41) * hit + 0.99 * graze - 0.21 * recoil - 0.71 * howl, look, 0.05 * breathing)
			_joint("Queue", 0.1 * breathing - 0.31 * prep, 0.41 * (breathing + wave) + 0.24 * hit)
			for side in [-1,1]:
				var twitch := pow(maxf(0.0, sin(2.0*t+side*0.8)), 8.0) * rest
				_joint("Oreille%d" % side, 0.24 * twitch - 0.64 * prep, 0.0, side * (0.23 * twitch - 0.29 * recoil))
			if wolf:
				_joint("Panache", 0.18 * bob - 0.27 * hit, 0.35 * sin(t-0.78) * (rest if not stride else 1.0))
				_joint("Machoire", 0.045 + 0.59 * prep + 0.21 * hit + 0.04 * breathing + 0.41 * howl)
			if sheep:
				_joint("Cloche", 0.23 * wave - 0.45 * graze, 0.0, 0.16 * wave)
		"Treant":
			_joint("Corps", 0.22 * weight, -0.38 * weight, roll)
			_joint("Tete", nod, look * 0.35)
			_joint("Bras-1", wave * 0.44 - 1.60 * hit + 0.37 * prep - nod, -0.28 * hit)
			_joint("Bras1", -wave * 0.44 - (1.32 if action == "cast" else -0.21) * hit - 0.52 * prep + nod)
		"Dryade":
			_joint("Tete", nod - 0.16 * prep, look, -0.10 * hit)
			_joint("Chevelure", 0.12 * breathing + 0.36 * hit + 0.11 * bob)
			for side in [-1,1]:
				_joint("Bras%d" % side, -1.23 * hit - 0.52 * prep + side * wave * 0.43, -side * 0.54 * hit, side * (0.54 * prep + nod))
		"BrigandPins", "ArcherPins":
			_joint("Tete", nod - 0.11 * hit, look, -0.04 * wave)
			_joint("Queue", -0.08 * breathing - 0.18 * hit, 0.27 * (breathing + wave))
			if species == "BrigandPins":
				_joint("Corps", 0.12 * weight, 0.51 * prep - 0.54 * hit, roll)
				_joint("Bras-1", -1.54 * prep - 0.45 * hit + 0.41 * wave, -0.18 * prep + 0.72 * hit, 0.27 * hit)
				_joint("Lame", 1.36 * hit + 0.04 * breathing)
				_joint("Bras1", -0.52 * prep + 0.28 * hit - 0.41 * wave + nod)
			else:
				var draw := smoothstep(0.0, contact * 0.86, p) * (1.0 - smoothstep(contact * 0.9, contact + 0.025, p)) if action in ["attack", "cast", "ranged"] else 0.0
				var aim := maxf(draw, hit)
				_joint("Corps", 0.045 * weight, -0.16 * aim, roll)
				_joint("Bras1", -0.66 * aim - 0.31 * wave + nod, -0.22 * aim)
				_joint("AvantBras", 0, 0.48 * aim)
				_joint("Arc", 0.66 * aim, -1.44 * aim)
				_joint("Bras-1", -0.68 * draw + 0.34 * wave, 1.17 * draw)
				# La corde suit les doigts pendant l'armement, puis revient au lâcher.
				var tension := Vector3.ZERO
				if draw > 0.0:
					var grip := bones.get_bone_global_pose(_ids["Arc"])
					var fingers := bones.get_bone_global_pose(_ids["Main"]).origin
					var center := bones.get_bone_rest(_ids["Corde"]).origin
					tension = (grip.affine_inverse() * fingers - center) * draw
				_shift("Corde", tension)

func flap(phase: float, flying: bool, glide := 0.0) -> void:
	var stroke := sin(phase) * (1.0-glide)
	_joint("Tete", -0.08 + 0.045*stroke, 0.17 * sin(phase*0.27))
	_joint("Queue", 0.12 + 0.13 * cos(phase-0.38), 0.08 * sin(phase*0.21))
	for side in [-1,1]:
		var raised := 0.12 + 0.81*stroke if flying else -0.28 + 0.035 * stroke
		_joint("Aile%d" % side, 0.0, side*(0.09 if flying else 0.84), side*raised)
		var dip := -0.13 - 0.42*cos(phase)*(1.0-glide) if flying else -0.21
		_joint("Plumes%d" % side, 0.0, side*(0.07 if flying else 0.86), side*dip)

func walking() -> bool:
	return _step > 0.0
