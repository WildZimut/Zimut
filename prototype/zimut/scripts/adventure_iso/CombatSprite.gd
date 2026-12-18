extends Sprite3D
## Combat ISO. Les deux modes partagent les mêmes images, durées et repères d'arme.
var _sheets: Dictionary = {}
var _clips: Dictionary = {}
var _role := "idle"
var _elapsed := 0.0
var _period := 1.0
var _step := 0.26
var _locomotion := "idle"
var _yaw := PI * 0.25
var species := ""
var _rest_offset := Vector2.ZERO


func setup(h: float, yaw: float, step: float, base: String) -> bool:
	var path_base := base + "_seq"
	species = base.get_file()
	_yaw = yaw
	_step = step
	if not FileAccess.file_exists(path_base + ".txt"):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path_base + ".txt"))
	if not (data is Dictionary):
		return false
	_clips = data["anims"]
	EntityView.prepare_actions(base, _clips)
	for side: String in ["front", "back"]:
		var path := path_base + "_" + side + ".png"
		if not ResourceLoader.exists(path):
			return false
		_sheets[side] = load(path)
		if _sheets[side] == null:
			return false
	var cell := int(data["cell"])
	pixel_size = h / (float(cell) * float(data["char_frac"]))
	offset = Vector2(0, cell * 0.5 - 8.0)
	_rest_offset = offset
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	shaded = false
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	region_enabled = true
	play_role("idle")
	return true


func move_path(steps: int) -> void:
	_locomotion = ("run" if steps >= 3 else "walk") if steps > 0 else "idle"
	play_role(_locomotion)


## En découverte, les groupes au repos n’ont ni orientation à recalculer ni animation.
func world_walk(moving: bool) -> void:
	offset = _rest_offset
	move_path(1 if moving else 0)
	set_process(moving)


## Réactions locales en Découverte uniquement. Les pieds et le centre du
## groupe restent sur leur case. Aucune animation autonome en combat.
func watch(time: float, toward: Vector3, slot: int) -> void:
	if is_processing() or _role != "idle":
		return
	var near := toward.length_squared() < 49.0
	var t := fposmod(time + slot * 0.41, 5.8)
	var pose := 0.0
	var rise := 0.0
	match species:
		"loup_forestier":
			# Deux reniflements, le chef relève la tête en premier.
			if not near and t < 1.6:
				pose = absf(sin(t * PI * 1.25))
				rise = -0.05 * pose
		"araknea":
			# Petites foulées très courtes puis immobilité.
			if t < 0.52:
				pose = absf(sin(t * PI * 3.85))
				rise = 0.07 * pose
		"golem_de_lave", "treant":
			pose = 0.78 if near else 0.0
		"salamandre":
			pose = 0.5 - 0.5 * cos(t * TAU / 5.8)
			rise = 0.045 * pose
		_:
			pose = 0.62 if near else 0.0
	if near:
		rotation.y = atan2(toward.x, toward.z)
	_elapsed = _period * pose * 0.90
	offset.y = _rest_offset.y + rise / pixel_size
	_draw_frame()


func has_volley() -> bool:
	return _clips.has("volley")


func play_role(role: String) -> float:
	if _role == "dead" or not _clips.has(role):
		return 0.0
	_role = role
	_elapsed = 0.0
	_period = 2.0 * _step if role in ["run", "walk"] else float(_clips[role]["dur"])
	_draw_frame()
	return _period


## Les repères de l’arme ou de la main sont en pixels depuis le coin haut gauche de la cellule.
func release_delay() -> float:
	var clip: Dictionary = _clips[_role]
	return _period * float(clip["key"]) / float(clip["frames"]["front"].size())


func weapon_tip(fallback: Vector3, smooth := false) -> Vector3:
	var side := "back" if cos(rotation.y - _yaw) < -0.001 else "front"
	var clip: Dictionary = _clips[_role]
	var tips: Array = clip.get("tips", {}).get(side, [])
	if tips.is_empty():
		return fallback
	var key: int = clampi(int(_elapsed / _period * tips.size()), 0, tips.size() - 1)
	var tip: Array = tips[key]
	if tip[0] < 0:
		return fallback
	var point := Vector2(tip[0], tip[1])
	# Seul le ruban lumineux relie les repères entre deux poses opaques.
	if smooth and key + 1 < tips.size() and tips[key + 1][0] >= 0:
		var next: Array = tips[key + 1]
		point = point.lerp(Vector2(next[0], next[1]), fposmod(_elapsed / _period * tips.size(), 1.0))
	var x: float = (point.x - region_rect.size.x * 0.5) * (-1.0 if flip_h else 1.0)
	var y: float = offset.y + region_rect.size.y * 0.5 - point.y
	var right := Vector3.RIGHT.rotated(Vector3.UP, _yaw)
	return position + (right * x * scale.x + Vector3.UP * y * scale.y) * pixel_size


func _process(delta: float) -> void:
	# Même immobile, le Mage peut se tourner vers une nouvelle cible.
	if _role == "idle":
		_draw_frame()
		return
	_elapsed += delta
	if _role == "cast" and has_meta("channeling"):
		_elapsed = minf(_elapsed, release_delay() + 0.001)
	if _elapsed >= _period:
		if _role == "dead":
			_elapsed = _period
		elif _clips[_role]["loop"]:
			_elapsed = fposmod(_elapsed, _period)
		else:
			play_role(_locomotion)
			return
	_draw_frame()


func _draw_frame() -> void:
	var angle := rotation.y - _yaw
	var back := cos(angle) < -0.001
	var side := "back" if back else "front"
	var frames: Array = _clips[_role]["frames"][side]
	var idx := mini(frames.size() - 1, int(_elapsed / _period * frames.size()))
	var r: Array = frames[idx]
	var rect := Rect2(r[0], r[1], r[2], r[3])
	if texture != _sheets[side]:
		texture = _sheets[side]
	if region_rect != rect:
		region_rect = rect
	flip_h = sin(angle) < 0.0 if back else sin(angle) > 0.0
