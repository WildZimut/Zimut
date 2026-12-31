extends Node3D
## Une énigme partagée entre les deux vues, sans nouveau blocage sur la grille.
const M = preload("res://scripts/adventure3d/Adv3DMeshes.gd")
const Secrets = preload("res://scripts/SylveSecrets.gd")
const KEY := "sylve_carillons_v1"
const PATH := [Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)]
const NOTES := ["Source · aigu", "Tanière · grave", "Clairière · médium"]
const TUNE := [1, 2, 0]
const HZ := [659.26, 392.0, 493.88]
const GOLD := Color("ffcb58")
const TEAL := Color("247c98")
const DARK := Color("293453")
const WOOD := Color("82452e")
var _pipes: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _bird := Node3D.new()
var _trail := Node3D.new()
var _sound := AudioStreamPlayer3D.new()
var _tones := {}
var _material: ShaderMaterial
var _time := 0.0
var _tick := 0.0
var _depart := -1.0
var _near := false
var _played := -1
var _strike := 0.0
var _cursor := 0


static func ready_to_play(adv: Dictionary) -> bool:
	if adv.get("zone") != "foret_sylve":
		return false
	var book: Dictionary = adv.get(Secrets.KEY, {})
	return book.has_all(Secrets.SPOTS.keys())


static func offer(adv: Dictionary, pos: Vector2) -> String:
	if adv.get("zone") != "foret_sylve" or adv.get(KEY) == "found":
		return ""
	var solved: bool = adv.get(KEY) == "trail"
	var at := Adv3DWorld.cell_center(PATH[-1] if solved else PATH[0])
	if Vector2(at.x, at.z).distance_to(pos) > 2.45:
		return ""
	return "Cache du geai" if solved else "Carillon de la Sylve"


static func claim(pm: Node, save: Dictionary, adv: Dictionary, pos: Vector2) -> bool:
	if adv.get(KEY) != "trail" or offer(adv, pos).is_empty():
		return false
	adv[KEY] = "found"
	pm.add_resources(save, {"Bois": 4})
	return true


func reset_tune() -> void:
	_cursor = 0


func strike(adv: Dictionary, note: int) -> int:
	if not ready_to_play(adv) or adv.has(KEY) or note < 0 or note >= NOTES.size():
		return -1
	_ring(note)
	if TUNE[_cursor] != note:
		_cursor = 0
		return 0
	_cursor += 1
	if _cursor == TUNE.size():
		adv[KEY] = "trail"
		_depart = _time
	return _cursor


func _ring(note: int) -> void:
	_played = note
	_strike = _time
	if not is_inside_tree():
		return
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null or not sfx.enabled:
		return
	if not _tones.has(note):
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes := PackedByteArray()
		bytes.resize(2 * 16538)
		for i in range(16538):
			var t := float(i) / wav.mix_rate
			var a: float = TAU * HZ[note] * t
			var v := sin(a) + 0.28 * sin(2.01 * a) + 0.12 * sin(3.96 * a)
			var envelope := smoothstep(0.0, 0.006, t) * exp(-6.0 * t) * (1.0 - smoothstep(0.66, 0.75, t))
			bytes.encode_s16(i * 2, roundi(v * envelope * 14000.0))
		wav.data = bytes
		_tones[note] = wav
	_sound.stream = _tones[note]
	_sound.play()


func _part(parent: Node3D, st: SurfaceTool, pos: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	part.material_override = _material
	part.position = pos
	parent.add_child(part)
	return part


func setup() -> void:
	_material = M.solid_material(true)
	var base := Adv3DWorld.cell_center(PATH[0]) + Vector3(0, 0, -0.91)
	base.y = Adv3DWorld.height_at(base.x, base.z)
	var rng := M._rng(852)
	var frame := M._begin()
	for side in [-1, 1]:
		M.add_cone(frame, Vector3(side * 0.84, -0.32, 0), 0.15, 0.075, 2.57, 8, WOOD, GOLD, rng)
		M.add_blob(frame, Vector3(side * 0.84, 2.11, 0), Vector3(0.35, 0.17, 0.27), 8, 4, TEAL, Color("8edb84"), rng)
	M.add_box(frame, Vector3.UP * 1.99, Vector3(2.19, 0.15, 0.21), WOOD, GOLD)
	_part(self, frame, base)
	for i in range(3):
		var tube := M._begin()
		var h := 0.50 + (660.0 - float(HZ[i])) * 0.0016
		M.add_cone(tube, Vector3.DOWN * 0.22, 0.019, 0.019, 0.23, 5, WOOD, GOLD, rng)
		M.add_cone(tube, Vector3.DOWN * (h + 0.20), 0.12, 0.083, h, 10, WOOD, GOLD, rng)
		M.add_cone(tube, Vector3.DOWN * (h + 0.24), 0.16, 0.12, 0.11, 10, GOLD, Color("fff7a4"), rng)
		_pipes.append(_part(self, tube, base + Vector3((i - 1) * 0.43, 1.93, 0)))
	_sound.position = base + Vector3.UP * 1.5
	_sound.unit_size = 12.0
	_sound.max_distance = 36.0
	add_child(_sound)
	add_child(_trail)
	add_child(_bird)
	_trail.visible = false
	_bird.position = base + Vector3.UP * 2.34
	var jay := M._begin()
	M.add_blob(jay, Vector3.ZERO, Vector3(0.18, 0.21, 0.32), 9, 6, GOLD, TEAL, rng)
	M.add_blob(jay, Vector3(0, 0.19, 0.18), Vector3.ONE * 0.17, 9, 6, DARK, Color("65d9ff"), rng)
	M.add_box(jay, Vector3(0, 0.16, 0.365), Vector3(0.10, 0.08, 0.16), WOOD, GOLD)
	M.add_blob(jay, Vector3(0, 0, -0.34), Vector3(0.11, 0.055, 0.25), 6, 3, DARK, TEAL, rng)
	for side in [-1, 1]:
		M.add_blob(jay, Vector3(side * 0.117, 0.23, 0.268), Vector3.ONE * 0.038, 6, 3, Color.BLACK, DARK, rng)
		var wing := M._begin()
		M.add_blob(wing, Vector3(side * 0.2, 0, -0.05), Vector3(0.24, 0.048, 0.16), 7, 4, DARK, Color("3ec1e6"), rng)
		_wings.append(_part(_bird, wing, Vector3(side * 0.11, 0.03, 0)))
	_part(_bird, jay, Vector3.ZERO)
	var marks := M._begin()
	for i in range(1, PATH.size()):
		var prev := Adv3DWorld.cell_center(PATH[i - 1])
		var next := Adv3DWorld.cell_center(PATH[i])
		for j in range(1, 4):
			var p := prev.lerp(next, j / 3.0)
			p.y = Adv3DWorld.height_at(p.x, p.z) + 0.20
			M.add_blob(marks, p, Vector3(0.09, 0.055, 0.14), 6, 3, TEAL, Color("9effff"), rng)
	var end := Adv3DWorld.cell_center(PATH[-1]) + Vector3(0, 0, -0.79)
	end.y = Adv3DWorld.height_at(end.x, end.z)
	M.add_box(marks, end + Vector3.UP * 0.26, Vector3(0.91, 0.55, 0.63), WOOD, GOLD)
	M.add_box(marks, end + Vector3.UP * 0.56, Vector3(1.0, 0.16, 0.68), DARK, TEAL)
	M.add_box(marks, end + Vector3(0, 0.46, 0.35), Vector3(0.18, 0.22, 0.06), GOLD, Color("ffffab"))
	_part(_trail, marks, Vector3.ZERO)


func advance(delta: float, hero: Vector3, low: bool, adv: Dictionary) -> void:
	_time += delta
	_tick += delta
	if _tick < (0.10 if low else 0.033):
		return
	_tick = 0.0
	var d := hero.distance_squared_to(_sound.position)
	visible = d < (1156.0 if low else 2304.0)
	if d > 100.0:
		_near = false
	if not visible:
		return
	if not _near and d < 42.0 and not adv.has(KEY):
		_near = true
		_ring(0)
	for i in _pipes.size():
		var a := _time - _strike
		var swing := sin(16.0 * a) * exp(-3.2 * a) * 0.52 if _played == i else 0.0
		_pipes[i].rotation.z = swing + 0.054 * sin(2.7 * _time + i)
	_trail.visible = adv.get(KEY) == "trail"
	if _trail.visible:
		if _depart < 0.0:
			_depart = _time
		# Le guide refait le trajet, même après un rechargement en cours de piste.
		var phase := fposmod(_time - _depart, 12.0)
		var step := minf(5.0, phase) if phase < 9.0 else 5.0 * (1.0 - smoothstep(9.0, 12.0, phase))
		var idx := mini(4, floori(step))
		var start := Adv3DWorld.cell_center(PATH[idx])
		var goal := Adv3DWorld.cell_center(PATH[idx + 1])
		var here := start.lerp(goal, step - idx)
		var offset := 1.0 - smoothstep(0.0, 1.0, step)
		here.z -= 0.91 * offset + 0.79 * smoothstep(4.0, 5.0, step)
		here.y = Adv3DWorld.height_at(here.x, here.z) + 1.31 + offset + sin(_time * 4.0) * 0.11
		_bird.position = here
		_bird.rotation.y = atan2(goal.x - start.x, goal.z - start.z)
		if phase >= 9.0:
			_bird.rotation.y += PI
			_bird.position.y += 1.65 * sin((phase - 9.0) * PI / 3.0)
	else:
		var hop := maxf(0.0, sin(_time * 2.9)) * 0.14
		_bird.position = _sound.position + Vector3(0.43 * sin(_time), 0.84 + hop, 0)
		_bird.rotation.y = sin(_time * 1.2)
	for i in _wings.size():
		var flap := sin(_time * 17.0) * 0.82 if _trail.visible else -1.03 + 0.14 * sin(_time * 3.0)
		_wings[i].rotation.z = flap if i == 1 else -flap
