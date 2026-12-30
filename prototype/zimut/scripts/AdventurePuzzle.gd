extends VBoxContainer
## Surface commune aux trois vues. Le gestionnaire reste seul responsable des gains.
const U = preload("res://scripts/UiKit.gd")
const ACCENT := Color(0.72, 0.58, 1.0)
const RUNE_SHAPES: Array = ["●", "▲", "■", "◆", "★", "✚"]
const RUNE_COLORS: Array = [Color(0.95, 0.40, 0.35), Color(0.35, 0.80, 0.45), Color(0.35, 0.60, 1.0),
	Color(0.98, 0.80, 0.25), Color(0.80, 0.50, 1.0), Color(0.40, 0.90, 0.90)]

var manager: Node
var _rng := RandomNumberGenerator.new()
signal solved(rewards: Dictionary)
signal canceled


func setup(source: Node, cmd: Dictionary) -> void:
	manager = source
	add_theme_constant_override("separation", 12)
	var puzzle: Dictionary = cmd.get("puzzle", {})
	var key: String = String(cmd.get("key", ""))
	match String(puzzle.get("type", "riddle")):
		"runes":
			_puzzle_runes(key, puzzle)
		"lights":
			_puzzle_lights(key, puzzle)
		_:
			_puzzle_riddle(key, puzzle)
	var close := U.btn("FERMER", U.C_BORDER, 18, Vector2(0, 56))
	close.pressed.connect(canceled.emit)
	add_child(close)


func _puzzle_riddle(key: String, puzzle: Dictionary) -> void:
	var col: Color = ACCENT
	var box: VBoxContainer = self
	var q: Label = U.lbl(String(puzzle.get("text", "")), 21, U.C_TXT)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(q)
	var feedback: Label = U.lbl("", 17, U.C_BAD)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var choices: Array = (puzzle.get("choices", []) as Array).duplicate()
	choices.sort_custom(func(a: Variant, b: Variant) -> bool: return (String(a) + key).hash() < (String(b) + key).hash())
	var submit := func(answer: String) -> void:
		if manager.solve_puzzle(key, answer):
			solved.emit({"xp": int(ProgressionManager.ADVENTURE_BASE_XP * 2)})
		else:
			feedback.text = String(puzzle.get("wrong", "Ce n'est pas la bonne réponse."))
	for ch in choices:
		var b := U.btn(String(ch), col, 20, Vector2(0, 56))
		b.pressed.connect(submit.bind(String(ch)))
		box.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var input := LineEdit.new()
	input.placeholder_text = "…ou tapez votre réponse"
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size = Vector2(0, 48)
	input.add_theme_font_size_override("font_size", 18)
	input.text_submitted.connect(func(t: String) -> void: submit.call(t))
	row.add_child(input)
	var ok := U.btn("OK", col, 18, Vector2(80, 48))
	ok.pressed.connect(func() -> void: submit.call(input.text))
	row.add_child(ok)
	box.add_child(feedback)


func _puzzle_runes(key: String, puzzle: Dictionary) -> void:
	var col: Color = ACCENT
	var length: int = int(puzzle.get("length", 4))
	var box: VBoxContainer = self
	var q: Label = U.lbl(String(puzzle.get("text", "")), 18, U.C_TXT)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(q)
	var status: Label = U.lbl("Observez…", 20, U.C_GOLD)
	box.add_child(status)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var buttons: Array[Button] = []
	for i: int in range(RUNE_SHAPES.size()):
		var b := U.btn(String(RUNE_SHAPES[i]), RUNE_COLORS[i], 40, Vector2(150, 96))
		b.add_theme_color_override("font_color", (RUNE_COLORS[i] as Color).lightened(0.4))
		b.modulate = Color(0.55, 0.55, 0.6)
		grid.add_child(b)
		buttons.append(b)
	var st: Dictionary = {"seq": [], "pos": 0, "listening": false}
	var play := func() -> void:
		if not is_instance_valid(box) or not box.is_inside_tree():
			return
		var seq: Array = []
		for i: int in range(length):
			seq.append(_rng.randi_range(0, RUNE_SHAPES.size() - 1))
		st["seq"] = seq
		st["pos"] = 0
		st["listening"] = false
		status.text = "Observez…"
		status.add_theme_color_override("font_color", U.C_GOLD)
		var tw := box.create_tween()
		tw.tween_interval(0.5)
		for idx in seq:
			var bb: Button = buttons[int(idx)]
			tw.tween_property(bb, "modulate", Color(1.4, 1.4, 1.4), 0.12)
			tw.tween_callback(func() -> void: Sfx.play("click"))
			tw.tween_interval(0.32)
			tw.tween_property(bb, "modulate", Color(0.55, 0.55, 0.6), 0.12)
			tw.tween_interval(0.12)
		tw.tween_callback(func() -> void:
			if not is_instance_valid(box):
				return
			st["listening"] = true
			for bb2: Button in buttons:
				bb2.modulate = Color(1, 1, 1)
			status.text = "À vous : reproduisez la suite (%d runes)." % length)
	for i: int in range(buttons.size()):
		buttons[i].pressed.connect(func() -> void:
			if not bool(st["listening"]):
				return
			var seq: Array = st["seq"]
			if int(seq[int(st["pos"])]) == i:
				st["pos"] = int(st["pos"]) + 1
				status.text = "%d / %d" % [int(st["pos"]), length]
				if int(st["pos"]) >= length:
					st["listening"] = false
					var r: Dictionary = manager.complete_puzzle(key)
					if not r.is_empty():
						solved.emit(r)
			else:
				st["listening"] = false
				status.text = String(puzzle.get("wrong", "Fausse note !"))
				status.add_theme_color_override("font_color", U.C_BAD)
				for bb3: Button in buttons:
					bb3.modulate = Color(0.55, 0.55, 0.6)
				var again := box.create_tween()
				again.tween_interval(1.2)
				again.tween_callback(play))
	play.call()


func _puzzle_lights(key: String, puzzle: Dictionary) -> void:
	var col: Color = ACCENT
	var n: int = clampi(int(puzzle.get("size", 3)), 3, 5)
	var box: VBoxContainer = self
	var q: Label = U.lbl(String(puzzle.get("text", "")), 18, U.C_TXT)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(q)
	var status: Label = U.lbl("", 18, U.C_GOLD)
	box.add_child(status)
	var center := CenterContainer.new()
	box.add_child(center)
	var grid := GridContainer.new()
	grid.columns = n
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	center.add_child(grid)
	# Grille mélangée par `scramble` appuis distincts depuis l'état résolu : toujours soluble.
	var start: Array = []
	for i: int in range(n * n):
		start.append(true)
	var presses: Array = []
	while presses.size() < clampi(int(puzzle.get("scramble", 3)), 1, n * n):
		var c: int = _rng.randi_range(0, n * n - 1)
		if not presses.has(c):
			presses.append(c)
	for c2: int in presses:
		_lights_toggle(start, n, c2)
	var st: Dictionary = {"cells": start.duplicate(), "moves": 0}
	var tiles: Array[Button] = []
	var paint := func() -> void:
		var cells: Array = st["cells"]
		var lit: int = 0
		for i: int in range(tiles.size()):
			var on: bool = bool(cells[i])
			if on:
				lit += 1
			tiles[i].add_theme_stylebox_override("normal", U.box(Color(0.98, 0.84, 0.35) if on else Color(0.12, 0.13, 0.20), col if on else U.C_BORDER, 12, 3, 4))
			tiles[i].add_theme_stylebox_override("hover", U.box(Color(1.0, 0.9, 0.5) if on else Color(0.2, 0.22, 0.3), Color.WHITE, 12, 3, 4))
			tiles[i].text = "☀" if on else ""
		status.text = "Dalles allumées : %d / %d  ·  coups : %d" % [lit, n * n, int(st["moves"])]
	for i: int in range(n * n):
		var t := Button.new()
		t.custom_minimum_size = Vector2(96, 96) if n <= 3 else Vector2(80, 80)
		t.add_theme_font_size_override("font_size", 30)
		t.add_theme_color_override("font_color", Color(0.5, 0.3, 0.05))
		t.focus_mode = Control.FOCUS_NONE
		t.pressed.connect(func() -> void:
			_lights_toggle(st["cells"], n, i)
			st["moves"] = int(st["moves"]) + 1
			Sfx.play("click")
			paint.call()
			if not (st["cells"] as Array).has(false):
				var r: Dictionary = manager.complete_puzzle(key)
				if not r.is_empty():
					solved.emit(r))
		grid.add_child(t)
		tiles.append(t)
	paint.call()
	var reset := U.btn("↺  RECOMMENCER", U.C_BORDER, 17, Vector2(0, 46))
	reset.pressed.connect(func() -> void:
		st["cells"] = start.duplicate()
		st["moves"] = 0
		paint.call())
	box.add_child(reset)


static func _lights_toggle(cells: Array, n: int, i: int) -> void:
	var x: int = i % n
	var y: int = i / n
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var xx: int = x + d.x
		var yy: int = y + d.y
		if xx >= 0 and yy >= 0 and xx < n and yy < n:
			cells[yy * n + xx] = not bool(cells[yy * n + xx])
