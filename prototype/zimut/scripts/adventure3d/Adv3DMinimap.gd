class_name Adv3DMinimap
extends Control
## Adv3DMinimap.gd — Mini-carte du monde 3D (coin haut-droit) : relief de la zone, lieux, portes,
## groupes de monstres et position / direction du joueur. Trois états (grande, petite, masquée),
## mémorisés pour la session. Nord en haut ; le triangle indique la direction de la caméra.

const MODE_BIG := 0
const MODE_SMALL := 1
const MODE_HIDDEN := 2
const LONG_SIDE := [300.0, 170.0]

static var mode: int = MODE_BIG

signal tapped
signal cell_tapped(cell: Vector2i)

var pins: Array = []  # chaînes « x,y » dans la sauvegarde, sans dépendance au format Vector2i
var selected_pin := -1
var _tap_start := Vector2.ZERO
var _tap_candidate := false

var full: bool = false                 # version plein écran (avec légende), indépendante des 3 états
var _size: Vector2i = Vector2i(1, 1)
var _tex: ImageTexture = null
var _tex_round: ImageTexture = null    # V81 : même carte, centrée dans un carré et masquée en rond
var _pois: Array = []            # [{cell, color, done}]
var _gates: Array = []           # [{cell, open}]
var _mobs: Array = []            # [Vector2i]
## V565 : PNJ de quête [{cell, name, mark ("!", "?", "…", ""), role ("giver", "target", "")}] ; les rôles
## « giver » (donneur de la quête choisie) et « target » (destinataire) sont mis en avant avec leur nom.
var _npcs: Array = []
var _player: Vector2 = Vector2.ZERO   # en cases (flottant)
## V565 : la carte plein écran d'une autre nation n'a pas de héros : pas de repère « Vous » dans un coin.
var _has_player: bool = false
## Portrait du héros explorateur (repère « Vous » : épingle ronde avec son visage) ; null = épingle unie.
var player_portrait: Texture2D = null
var _yaw: float = 0.0

## Plein écran : zoom (1 = toute la carte) et point focal en cases ; pan au doigt/souris,
## molette et boutons +/−. `locate` centre la vue sur une case et la fait pulser (listes à droite).
const ZOOM_MIN := 1.0
const ZOOM_MAX := 6.0
const ZOOM_LOCATE := 2.5
var zoom: float = 1.0
var _zoom_focus := Vector2(-1.0, -1.0)   # (-1, -1) = centre de la carte
var highlight := Vector2i(-9999, -9999)  # case entourée d'un anneau pulsant
var _pulse_t: float = 0.0
var _dragging: bool = false
var _last_cell: float = 1.0              # dernier pas de dessin (conversion écran ↔ cases)
var _last_origin: Vector2 = Vector2.ZERO
## Passe 03 (01) : pincement à deux doigts — position de chaque doigt (par index) et ancrage
## du pincement (distance et milieu au dernier pas). `_pinching` bloque le pan pendant le geste.
var _touches: Dictionary = {}            # index -> Vector2 (écran)
var _pinching: bool = false
var _pinch_dist: float = 0.0
var _pinch_mid := Vector2.ZERO


func _ready() -> void:
	# Passe 03 (01) : STOP dans tous les cas — la carte plein écran ignorait molette et
	# glisser (`_gui_input` / `_input_full` n'étaient jamais appelés).
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Un toucher / clic sur la mini-carte l'ouvre en plein écran.
func _gui_input(event: InputEvent) -> void:
	if full:
		_input_full(event)
		return
	if event is InputEventScreenTouch:
		if not (event as InputEventScreenTouch).pressed and not (event as InputEventScreenTouch).canceled:
			tapped.emit()
		accept_event()
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.device != InputEvent.DEVICE_ID_EMULATION and b.button_index == MOUSE_BUTTON_LEFT:
			if not b.pressed:
				tapped.emit()
			accept_event()


## Construit l'image du terrain (1 pixel = 1 case).
func setup(terrain: Dictionary, pal: Dictionary) -> void:
	_size = terrain["size"]
	var img := Image.create(_size.x, _size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ground: Array = pal["ground"]
	var voids: Dictionary = terrain["voids"]
	var obst: Dictionary = terrain["obstacles"]
	var paths: Dictionary = terrain["paths"]
	# V142 : un vide ENTOURÉ de terre (le ravin) n'est plus un trou noir sur la carte : on le dessine
	# comme une faille rocheuse. Seuls les vides reliés au bord restent transparents (hors de l'île).
	var outside: Dictionary = {}
	var queue: Array[Vector2i] = []
	for cy0: int in range(_size.y):
		for cx0: int in range(_size.x):
			if (cx0 == 0 or cy0 == 0 or cx0 == _size.x - 1 or cy0 == _size.y - 1) and voids.has(Vector2i(cx0, cy0)):
				outside[Vector2i(cx0, cy0)] = true
				queue.append(Vector2i(cx0, cy0))
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if voids.has(n) and not outside.has(n):
				outside[n] = true
				queue.append(n)
	for cy: int in range(_size.y):
		for cx: int in range(_size.x):
			var c := Vector2i(cx, cy)
			if voids.has(c):
				if not outside.has(c):
					img.set_pixel(cx, cy, Color(0.23, 0.20, 0.19) if (cx + cy) % 2 == 0 else Color(0.19, 0.17, 0.17))
				continue
			var col: Color = (ground[1] as Color).darkened(0.12)
			if paths.has(c):
				col = (pal["path"] as Color).lightened(0.05)
			elif obst.has(c):
				var k: String = String(obst[c]).to_lower()
				col = Color(0.38, 0.40, 0.42) if (k.contains("rock") or k.contains("stone") or k.contains("crystal") or k.contains("pillar")) else (ground[0] as Color).darkened(0.45)
			img.set_pixel(cx, cy, col)
	_tex = ImageTexture.create_from_image(img)
	# V81 : version ronde de la mini-carte (style ZimutAdventure) — carte centrée dans un
	# carré, puis masque circulaire (les coins deviennent transparents).
	var s: int = maxi(_size.x, _size.y)
	var img2 := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img2.fill(Color(0, 0, 0, 0))
	img2.blit_rect(img, Rect2i(0, 0, _size.x, _size.y), Vector2i((s - _size.x) / 2, (s - _size.y) / 2))
	var rad: float = float(s) * 0.5
	for yy: int in range(s):
		for xx: int in range(s):
			var dx: float = float(xx) + 0.5 - rad
			var dy: float = float(yy) + 0.5 - rad
			if dx * dx + dy * dy > rad * rad:
				img2.set_pixel(xx, yy, Color(0, 0, 0, 0))
	_tex_round = ImageTexture.create_from_image(img2)
	_apply_size()


func set_markers(pois: Array, gates: Array, mobs: Array) -> void:
	_pois = pois
	_gates = gates
	_mobs = mobs
	queue_redraw()


func set_npcs(list: Array) -> void:
	_npcs = list
	queue_redraw()


## Passe 02 (07) : bâtisses visitables de la carte (intérieurs), identifiables sur la mini-carte.
var _interiors: Array = []        # [{cell, done?}] — cell = case du seuil

func set_interiors(list: Array) -> void:
	_interiors = list
	queue_redraw()


func set_player(cells_pos: Vector2, yaw: float) -> void:
	_player = cells_pos
	_has_player = true
	_yaw = yaw
	queue_redraw()


## Applique l'état (grande / petite / masquée) : taille proportionnelle à la zone.
func set_mode(m: int) -> void:
	mode = m
	_apply_size()


func _apply_size() -> void:
	clip_contents = full
	if full:
		queue_redraw()
		return
	visible = mode != MODE_HIDDEN
	if mode == MODE_HIDDEN:
		return
	var long_side: float = LONG_SIDE[mode]
	# V81 : mini-carte RONDE → zone carrée (la carte tient dans le cercle)
	custom_minimum_size = Vector2(long_side, long_side) + Vector2(16, 16)
	size = custom_minimum_size
	queue_redraw()


## ── Plein écran : zoom, pan et surbrillance ─────────────────────────────────

func _finish_tap(at: Vector2) -> void:
	var valid := _tap_candidate and at.distance_to(_tap_start) < 14.0
	_tap_candidate = false
	if not valid or _last_cell <= 0.0:
		return
	var area := _full_area()
	if not Rect2(area[0], area[1]).has_point(at):
		return
	var cell := Vector2i(_cell_at(at).floor())
	if Rect2i(Vector2i.ZERO, _size).has_point(cell):
		cell_tapped.emit(cell)


func _input_full(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		# piste / trackpad : zoom ancré au point du geste
		zoom_step((event as InputEventMagnifyGesture).factor, (event as InputEventMagnifyGesture).position)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			if mb.pressed:
				zoom_step(1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			if mb.pressed:
				zoom_step(1.0 / 1.15, mb.position)
			accept_event()
		elif mb.device != InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT:
			# Passe 03 (01) : ignorer la souris émulée par le tactile (double traitement) ;
			# wheel et pan souris réels passent, le tactile est traité plus bas.
			_dragging = mb.pressed
			if mb.pressed:
				_tap_start = mb.position
				_tap_candidate = true
				_pan_start(mb.position)
			else:
				_finish_tap(mb.position)
			accept_event()
		return
	if event is InputEventMouseMotion:
		# souris émulée ignorée : le glisser tactile est traité par ScreenDrag
		if (event as InputEventMouseMotion).device != InputEvent.DEVICE_ID_EMULATION and _dragging and not _pinching:
			_pan_by((event as InputEventMouseMotion).position)
			accept_event()
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.canceled:
			_tap_candidate = false
			_touches.erase(t.index)
		elif t.pressed:
			_tap_candidate = _touches.is_empty()
			_tap_start = t.position
			_touches[t.index] = t.position
		else:
			if _touches.has(t.index):
				_finish_tap(t.position)
			_touches.erase(t.index)
		_after_touch_change(t.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.has(d.index):
			_touches[d.index] = d.position
		if _pinching and _touches.size() >= 2:
			var keys: Array = _touches.keys()
			var a: Vector2 = _touches[keys[0]]
			var b: Vector2 = _touches[keys[1]]
			var nd: float = a.distance_to(b)
			var mid: Vector2 = (a + b) * 0.5
			if nd > 0.0 and _pinch_dist > 0.0:
				zoom_step(nd / _pinch_dist, mid)
			_pinch_dist = nd
			_pinch_mid = mid
		elif not _pinching and _touches.size() == 1 and _dragging:
			_pan_by(d.position)
		accept_event()


## Après chaque pression / relâchement : passe du pan au pincement (et inversement),
## sans jamais faire sauter la carte — le glisser repart de la position du doigt restant.
func _after_touch_change(pos: Vector2) -> void:
	var n: int = _touches.size()
	if n >= 2:
		var keys: Array = _touches.keys()
		var a: Vector2 = _touches[keys[0]]
		var b: Vector2 = _touches[keys[1]]
		_pinching = true
		_pinch_dist = a.distance_to(b)
		_pinch_mid = (a + b) * 0.5
		_dragging = false
	elif n == 1:
		_pinching = false
		_pinch_dist = 0.0
		_dragging = true
		_pan_start(_touches.values()[0])   # ré-ancré sur le doigt RESTANT, pas celui relevé
	else:
		_pinching = false
		_pinch_dist = 0.0
		_dragging = false


var _press_cell := Vector2.ZERO

func _pan_start(screen_pos: Vector2) -> void:
	_press_cell = _cell_at(screen_pos)


## Glisse la carte : le point de départ suit le doigt (delta en cases).
func _pan_by(screen_pos: Vector2) -> void:
	if screen_pos.distance_to(_tap_start) >= 14.0:
		_tap_candidate = false
	if _last_cell <= 0.0:
		return
	var cur: Vector2 = _cell_at(screen_pos)
	if _zoom_focus.x < 0.0:
		_zoom_focus = Vector2(_size) * 0.5
	_zoom_focus += _press_cell - cur
	_press_cell = cur
	_clamp_focus()
	queue_redraw()


## Point (écran) converti en coordonnées cases, via le dernier dessin.
func _cell_at(screen_pos: Vector2) -> Vector2:
	if _last_cell <= 0.0:
		return Vector2(_size) * 0.5
	return (screen_pos - _last_origin) / _last_cell


## Passe 03 (01) : borne aussi le FOCAL (pas seulement l'origine dessinée). Sinon, après avoir
## buté sur un bord, le glisser inverse reste « mort » : le focal est hors carte, le point sous
## le doigt ne correspond plus à ce qui est dessiné et les deltas s'annulent.
func _clamp_focus() -> void:
	if _zoom_focus.x < 0.0:
		return
	var fa: Array = _full_area()
	var base_cell: float = float(fa[2])
	if base_cell <= 0.0:
		return
	var cell: float = base_cell * zoom
	var area: Vector2 = fa[1]
	if Vector2(_size) * cell <= area:
		_zoom_focus = Vector2(-1.0, -1.0)   # toute la carte visible : centrée (repère sentinelle)
		return
	var half: Vector2 = area * 0.5 / cell
	_zoom_focus = Vector2(
		clampf(_zoom_focus.x, half.x, float(_size.x) - half.x),
		clampf(_zoom_focus.y, half.y, float(_size.y) - half.y))


## Zone de dessin (même calcul que le _draw plein écran) : aire utile et pas de base.
func _full_area() -> Array:
	var pad := Vector2(8, 8)
	var legend_h: float = _legend_height()
	var area: Vector2 = size - pad * 2.0 - Vector2(0, legend_h)
	var base_cell: float = minf(area.x / float(_size.x), area.y / float(_size.y))
	return [pad, area, base_cell]


## Change le zoom (facteur), ancré au point écran `at` (centre de la vue si absent).
func zoom_step(factor: float, at: Vector2 = Vector2(-1, -1)) -> void:
	if not full or _tex == null:
		return
	var fa: Array = _full_area()
	var base_cell: float = float(fa[2])
	if base_cell <= 0.0:
		return
	var old: float = zoom
	var next: float = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(next, old):
		return
	var f: Vector2 = (_zoom_focus if _zoom_focus.x >= 0.0 else Vector2(_size) * 0.5)
	if at.x >= 0.0 and _last_cell > 0.0:
		# le point de la carte sous le curseur reste sous le curseur
		var w: Vector2 = (at - _last_origin) / _last_cell
		f = w - (w - f) * (old / next)
	_zoom_focus = f
	zoom = next
	_clamp_focus()
	queue_redraw()


## Centre la vue sur une case et fait pulser un anneau doré (depuis une liste à droite).
func locate(cell: Vector2i) -> void:
	highlight = cell
	_zoom_focus = Vector2(cell) + Vector2(0.5, 0.5)
	if zoom < ZOOM_LOCATE:
		zoom = ZOOM_LOCATE
	_clamp_focus()
	_pulse_t = 0.0
	queue_redraw()


## Vue d'ensemble : zoom 1, sans surbrillance.
func reset_view() -> void:
	zoom = 1.0
	_zoom_focus = Vector2(-1.0, -1.0)
	highlight = Vector2i(-9999, -9999)
	queue_redraw()


## Origine du dessin bornée : la carte ne quitte jamais le cadre (centrée si plus petite).
func _clamp_origin(o: Vector2, map_size: Vector2, area: Vector2, pad: Vector2) -> Vector2:
	if map_size.x <= area.x:
		o.x = pad.x + (area.x - map_size.x) * 0.5
	else:
		o.x = clampf(o.x, pad.x + area.x - map_size.x, pad.x)
	if map_size.y <= area.y:
		o.y = pad.y + (area.y - map_size.y) * 0.5
	else:
		o.y = clampf(o.y, pad.y + area.y - map_size.y, pad.y)
	return o


func _draw() -> void:
	if _tex == null or (mode == MODE_HIDDEN and not full):
		return
	var pad := Vector2(8, 8)
	if not full:
		_draw_round(pad)
		return
	var legend_h: float = _legend_height() if full else 0.0   # V563 : autant de lignes que la légende en demande
	var area: Vector2 = size - pad * 2.0 - Vector2(0, legend_h)
	if area.x <= 0.0 or area.y <= 0.0:
		return
	var base_cell: float = minf(area.x / float(_size.x), area.y / float(_size.y))
	var cell: float = base_cell * zoom
	# point focal gardé au centre de la vue (origine bornée : la carte ne quitte jamais le cadre)
	var focus: Vector2 = (_zoom_focus if _zoom_focus.x >= 0.0 else Vector2(_size) * 0.5)
	var map_size: Vector2 = Vector2(float(_size.x), float(_size.y)) * cell
	var origin: Vector2 = _clamp_origin(pad + area * 0.5 - focus * cell, map_size, area, pad)
	_last_cell = cell
	_last_origin = origin
	# Passe 03 (01) : la carte zoomée ne passe plus sous la légende — dessin limité à la
	# zone utile (au-dessus de la légende) par découpage de la texture.
	var area_rect := Rect2(pad, area)
	var vis: Rect2 = area_rect.intersection(Rect2(origin, map_size))
	if vis.size.x > 0.0 and vis.size.y > 0.0:
		var src := Rect2((vis.position - origin) / cell, vis.size / cell)
		draw_texture_rect_region(_tex, vis, src)
	# fond : cadre sombre translucide aux coins arrondis
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.14, 0.72)
	sb.border_color = Color(0.85, 0.72, 0.35, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var sz: float = clampf(cell * 0.95, 10.0, 44.0 if full else 24.0)
	for g: Dictionary in _gates:
		var gc: Vector2i = g["cell"]
		var gp: Vector2 = origin + (Vector2(gc) + Vector2(0.5, 0.5)) * cell
		if not area_rect.grow(sz * 0.5).has_point(gp):
			continue
		_icon_gate(gp, sz, _gate_dir(gc), bool(g["open"]))
	for p: Dictionary in _pois:
		var pc: Vector2i = p["cell"]
		var pp: Vector2 = origin + (Vector2(pc) + Vector2(0.5, 0.5)) * cell
		if not area_rect.grow(sz * 0.5).has_point(pp):
			continue
		var kind: String = "dungeon" if bool(p.get("dungeon", false)) else String(p.get("kind", ""))
		_icon_poi(kind, pp, sz, bool(p["done"]), bool(p.get("locked", false)))
	for m: Vector2i in _mobs:
		var mp: Vector2 = origin + (Vector2(m) + Vector2(0.5, 0.5)) * cell
		if not area_rect.grow(sz * 0.5).has_point(mp):
			continue
		_icon_mob(mp, sz)
	if full:
		_draw_gate_labels(origin, cell, area_rect)
	_draw_npcs(origin, cell, sz, area_rect)
	# Passe 03 (03) : bâtisses visitables — icône plus grande que les autres lieux, nom affiché au
	# zoom ≥ 2, dessinées après les PNJ pour ne pas être masquées.
	if full:
		for it2: Dictionary in _interiors:
			var ip2: Vector2 = origin + (Vector2(it2["cell"]) + Vector2(0.5, 0.5)) * cell
			if not area_rect.grow(sz * 0.5).has_point(ip2):
				continue
			_icon_poi("interior", ip2, sz * 1.35, false)
			if zoom >= 2.0 and String(it2.get("name", "")) != "":
				_interior_label(String(it2["name"]), ip2)
	# joueur : épingle avec le visage du héros
	if _has_player or not full:
		var pl: Vector2 = origin + _player * cell
		if not full or area_rect.has_point(pl):
			_draw_player_pin(pl, maxf(cell * 1.2, 9.0) if not full else clampf(cell * 1.1, 16.0, 30.0))
	_draw_pins(origin, cell, area_rect)
	if full and highlight.x >= 0:
		var hp: Vector2 = origin + (Vector2(highlight) + Vector2(0.5, 0.5)) * cell
		if area_rect.has_point(hp):
			var rr: float = sz * (0.95 + 0.22 * sin(_pulse_t * 5.5))
			draw_arc(hp, rr, 0.0, TAU, 48, Color(1.0, 0.82, 0.25, 0.95), 3.5)
			draw_arc(hp, rr + 6.0, 0.0, TAU, 48, Color(1.0, 0.82, 0.25, 0.35), 2.0)
	if full:
		_draw_legend(Vector2(pad.x + 10.0, size.y - legend_h + 6.0))


## V81 : mini-carte ronde (haut à droite) : fond circulaire, carte masquée en rond,
## marqueurs et joueur dessinés dans le repère de la carte centrée, anneau doré.
func _draw_round(pad: Vector2) -> void:
	var area: Vector2 = size - pad * 2.0
	var side: float = minf(area.x, area.y)
	var origin: Vector2 = pad + (area - Vector2(side, side)) * 0.5
	var center: Vector2 = origin + Vector2(side, side) * 0.5
	var rad: float = side * 0.5
	draw_circle(center, rad, Color(0.06, 0.09, 0.14, 0.72))
	if _tex_round != null:
		draw_texture_rect(_tex_round, Rect2(origin, Vector2(side, side)), false)
	var s: int = maxi(_size.x, _size.y)
	var cell: float = side / float(s)
	var map_origin: Vector2 = origin + Vector2(float(s - _size.x), float(s - _size.y)) * 0.5 * cell
	var sz: float = clampf(cell * 0.95, 10.0, 24.0)
	for g: Dictionary in _gates:
		var gc: Vector2i = g["cell"]
		var gp: Vector2 = map_origin + (Vector2(gc) + Vector2(0.5, 0.5)) * cell
		_icon_gate(gp, sz, _gate_dir(gc), bool(g["open"]))
	for p: Dictionary in _pois:
		var pc: Vector2i = p["cell"]
		var pp: Vector2 = map_origin + (Vector2(pc) + Vector2(0.5, 0.5)) * cell
		var kind: String = "dungeon" if bool(p.get("dungeon", false)) else String(p.get("kind", ""))
		_icon_poi(kind, pp, sz, bool(p["done"]), bool(p.get("locked", false)))
	for it: Dictionary in _interiors:
		var ip: Vector2 = map_origin + (Vector2(it["cell"]) + Vector2(0.5, 0.5)) * cell
		_icon_poi("interior", ip, sz, false)
	for m: Vector2i in _mobs:
		var mp: Vector2 = map_origin + (Vector2(m) + Vector2(0.5, 0.5)) * cell
		_icon_mob(mp, sz)
	# joueur : épingle avec le visage du héros
	var pl: Vector2 = map_origin + _player * cell
	_draw_player_pin(pl, maxf(cell * 1.6, 11.0))
	_draw_pins(map_origin, cell, Rect2(origin, Vector2(side, side)))
	# anneau doré
	draw_arc(center, rad - 1.5, 0.0, TAU, 64, Color(0.85, 0.72, 0.35, 0.95), 3.0)


func _draw_pins(origin: Vector2, cell: float, clip: Rect2) -> void:
	for index: int in range(pins.size()):
		var pos := origin + (Vector2(AdventureTerrain.parse(pins[index])) + Vector2(0.5, 0.5)) * cell
		if not clip.has_point(pos):
			continue
		var r := 13.0 if full else 8.0
		var ink := Color("102035")
		var color := Color("ffdb68") if index == selected_pin else Color("58f3e5")
		var head := pos - Vector2(0, r * 1.5)
		draw_line(pos, head, ink, 5.0, true)
		draw_circle(head, r + 2.0, ink, true, -1.0, true)
		draw_circle(head, r, color, true, -1.0, true)
		if full:
			draw_string(ThemeDB.fallback_font, head + Vector2(-r, 6), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 17, ink)
		else:
			draw_circle(head, 3.0, ink)


## Plein écran : destination et niveau de chaque accès (une étiquette par carte voisine,
## posée vers l'intérieur de la carte, au centre des cases de la sortie).
func _draw_gate_labels(origin: Vector2, cell: float, area_rect: Rect2) -> void:
	var groups: Dictionary = {}
	for g: Dictionary in _gates:
		var to: String = String(g.get("to", ""))
		if to == "" or String(g.get("name", "")) == "":
			continue
		if not groups.has(to):
			groups[to] = {"cells": [], "g": g}
		(groups[to]["cells"] as Array).append(g["cell"])
	var f: Font = ThemeDB.fallback_font
	var map_rect := area_rect
	for to: String in groups.keys():
		var g: Dictionary = groups[to]["g"]
		var sum := Vector2.ZERO
		for c: Vector2i in groups[to]["cells"]:
			sum += Vector2(c)
		var mid: Vector2 = sum / float((groups[to]["cells"] as Array).size())
		var dir: Vector2 = _gate_dir(Vector2i(roundi(mid.x), roundi(mid.y)))
		var anchor: Vector2 = origin + (mid + Vector2(0.5, 0.5)) * cell - dir * maxf(cell * 2.2, 46.0)
		var open: bool = bool(g.get("open", false))
		var lvl: int = int(g.get("level", 0))
		var l1: String = ("→ " if open else "✖ ") + String(g["name"])
		var l2: String = "Niv. %d" % lvl + ("" if open else "  ·  fermé")
		var fs1: int = 22
		var fs2: int = 19
		var w: float = maxf(f.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x, f.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x) + 24.0
		var h: float = 58.0
		var r := Rect2(anchor - Vector2(w, h) * 0.5, Vector2(w, h))
		# reste dans la carte
		r.position.x = clampf(r.position.x, map_rect.position.x + 4.0, map_rect.end.x - w - 4.0)
		r.position.y = clampf(r.position.y, map_rect.position.y + 4.0, map_rect.end.y - h - 4.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.12, 0.88)
		sb.border_color = Color(0.25, 0.95, 0.70) if open else Color(0.95, 0.40, 0.32)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)
		draw_string(f, r.position + Vector2(12, 25), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1, Color(1, 1, 1) if open else Color(1.0, 0.86, 0.80))
		draw_string(f, r.position + Vector2(12, 49), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1.0, 0.85, 0.40))


const LEGEND_ITEMS := [["interior", "Bâtisse visitable"], ["dungeon", "Donjon"], ["dungeon_locked", "Donjon verrouillé"], ["combat", "Combat"], ["puzzle", "Énigme"], ["chest", "Coffre"], ["camp", "Camp"],
	["reveal", "Belvédère"], ["exit", "Sentier"], ["gate", "Accès autre carte"], ["mob", "Monstres"], ["player", "Vous"]]


## V565 : PNJ de quête — pastille portant leur marque ; donneur (or) et destinataire (bleu) agrandis, avec leur nom.
const NPC_COL := {"giver": Color(1.0, 0.80, 0.30), "target": Color(0.45, 0.80, 1.0), "": Color(0.92, 0.90, 0.84)}


## Passe 03 (03) : nom d'une bâtisse visitable sous son icône (carte plein écran, zoom ≥ 2).
func _interior_label(txt: String, c: Vector2) -> void:
	var f: Font = ThemeDB.fallback_font
	var fs: int = 16
	var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(c + Vector2(-tw * 0.5 - 6.0, 9.0), Vector2(tw + 12.0, 24.0))
	box.position.x = clampf(box.position.x, 4.0, size.x - box.size.x - 4.0)
	box.position.y = clampf(box.position.y, 4.0, size.y - box.size.y - 4.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.88)
	sb.border_color = Color(0.95, 0.78, 0.40)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	draw_style_box(sb, box)
	draw_string(f, box.position + Vector2(6.0, 17.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.95, 0.90))


func _draw_npcs(origin: Vector2, cell: float, sz: float, area_rect: Rect2 = Rect2()) -> void:
	if _npcs.is_empty():
		return
	var f: Font = ThemeDB.fallback_font
	# Passe 03 (02) : éventail visuel — des pastilles trop proches s'écartent à l'écran,
	# sans jamais changer la case qu'elles désignent (écart plafonné autour du vrai point).
	var base: Array = []
	for n: Dictionary in _npcs:
		base.append(origin + (Vector2(n["cell"]) + Vector2(0.5, 0.5)) * cell)
	var spread: Array = base.duplicate()
	var min_sep: float = maxf(sz * 1.15, 15.0)
	for a: int in range(spread.size()):
		for b: int in range(a + 1, spread.size()):
			var d: Vector2 = spread[b] - spread[a]
			var l: float = d.length()
			if l <= 0.001:
				spread[b] = spread[b] + Vector2(min_sep * 0.5, 0.0)
			elif l < min_sep:
				var push: Vector2 = d / l * (min_sep - l) * 0.5
				spread[a] = spread[a] - push
				spread[b] = spread[b] + push
	for i: int in range(spread.size()):
		var off: Vector2 = spread[i] - base[i]
		if off.length() > min_sep:
			spread[i] = base[i] + off / off.length() * min_sep
	# d'abord les PNJ ordinaires, puis les mis en avant (dessinés par-dessus)
	for pass_hi: bool in [false, true]:
		for ni: int in range(_npcs.size()):
			var n: Dictionary = _npcs[ni]
			var role: String = String(n.get("role", ""))
			if (role != "") != pass_hi:
				continue
			var b: Vector2 = base[ni]
			if area_rect.size != Vector2.ZERO and not area_rect.grow(sz * 0.8).has_point(b):
				continue
			var c: Vector2 = spread[ni]
			_icon_npc(c, sz * (1.35 if pass_hi else 1.0), String(n.get("mark", "")), NPC_COL.get(role, NPC_COL[""]), pass_hi)
			if pass_hi and full:
				var txt: String = String(n.get("name", ""))
				var fs: int = 20
				var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var r: float = sz * 0.8
				var box := Rect2(c + Vector2(-tw * 0.5 - 8.0, -r - 36.0), Vector2(tw + 16.0, 28.0))
				box.position.x = clampf(box.position.x, 4.0, size.x - box.size.x - 4.0)
				box.position.y = maxf(4.0, box.position.y)
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(0.05, 0.07, 0.12, 0.88)
				sb.border_color = NPC_COL.get(role, NPC_COL[""])
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(7)
				draw_style_box(sb, box)
				draw_string(f, box.position + Vector2(8.0, 21.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.96, 0.92))


func _icon_npc(c: Vector2, sz: float, mark: String, col: Color, hi: bool) -> void:
	var r: float = maxf(7.0, sz * 0.55)
	if hi:
		draw_circle(c, r + 5.0, Color(col, 0.30))
	draw_circle(c, r + 2.0, OUTLINE)
	draw_circle(c, r, col)
	var f: Font = ThemeDB.fallback_font
	var t: String = mark if mark != "" else "•"
	var fs: int = int(clampf(r * 1.5, 11.0, 30.0))
	var tw: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, c + Vector2(-tw * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.08, 0.07, 0.10))


## V563 : hauteur de la légende selon la largeur disponible (elle passe à la ligne comme dans _draw_legend).
func _legend_height() -> float:
	var f: Font = ThemeDB.fallback_font
	var x: float = 18.0
	var lines: int = 1
	for it: Array in _legend_items():
		var w: float = f.get_string_size(String(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		if x + 40.0 + w > size.x - 20.0:
			x = 18.0
			lines += 1
		x += 38.0 + w + 26.0
	return 20.0 + 34.0 * float(lines)


func _legend_items() -> Array:
	var items: Array = LEGEND_ITEMS.duplicate()
	if not _npcs.is_empty():
		items.insert(items.size() - 1, ["npc", "PNJ"])
	# Passe 03 (01) : pas de ligne « Monstres » quand la carte n'en montre aucun (carte plein écran).
	if _mobs.is_empty():
		for i: int in range(items.size() - 1, -1, -1):
			if String((items[i] as Array)[0]) == "mob":
				items.remove_at(i)
	if not _has_player:
		items.pop_back()          # « Vous » : seulement sur la carte où se trouve le héros
	return items


## Légende (plein écran) : un pictogramme par type d'élément.
func _draw_legend(top_left: Vector2) -> void:
	var f: Font = ThemeDB.fallback_font
	var items: Array = _legend_items()
	var x: float = top_left.x
	var y: float = top_left.y + 20.0
	for it: Array in items:
		var label: String = it[1]
		var w: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		if x + 40.0 + w > size.x - 20.0:
			x = top_left.x
			y += 34.0
		var c := Vector2(x + 16.0, y)
		match String(it[0]):
			"gate":
				_icon_gate(c, 22.0, Vector2(1, 0), true)
			"mob":
				_icon_mob(c, 22.0)
			"player":
				_draw_player_pin(c + Vector2(0, 12), 12.0)
			"npc":
				_icon_npc(c, 22.0, "!", NPC_COL[""], false)
			_:
				if String(it[0]) == "dungeon_locked":
					_icon_poi("dungeon", c, 22.0, false, true)
				else:
					_icon_poi(String(it[0]), c, 22.0, false)
		draw_string(f, Vector2(x + 38.0, y + 7.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.92, 0.92, 0.92))
		x += 38.0 + w + 26.0


# ── Pictogrammes : chaque type a sa forme ET sa couleur ──────────────

const OUTLINE := Color(0.05, 0.05, 0.08, 0.95)


func _poly(pts: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(pts, fill)
	var o: PackedVector2Array = pts.duplicate()
	o.append(pts[0])
	draw_polyline(o, OUTLINE, 2.0)


## Direction (vers le bord de la carte) d'une porte : N, S, E ou O d'après sa case.
func _gate_dir(c: Vector2i) -> Vector2:
	var d_l: int = c.x
	var d_r: int = _size.x - 1 - c.x
	var d_t: int = c.y
	var d_b: int = _size.y - 1 - c.y
	var m: int = mini(mini(d_l, d_r), mini(d_t, d_b))
	if m == d_l:
		return Vector2(-1, 0)
	if m == d_r:
		return Vector2(1, 0)
	if m == d_t:
		return Vector2(0, -1)
	return Vector2(0, 1)


## Accès à une autre carte : grande flèche pointant vers le bord (verte = ouvert, rouge = fermé).
func _icon_gate(c: Vector2, sz: float, dir: Vector2, open: bool) -> void:
	var col: Color = Color(0.25, 0.95, 0.70) if open else Color(0.95, 0.35, 0.30)
	var side := Vector2(-dir.y, dir.x)
	var r: float = sz * 0.85
	var pts: PackedVector2Array = [c + dir * r, c + side * r * 0.85 - dir * r * 0.2, c + side * r * 0.35 - dir * r * 0.2, c + side * r * 0.35 - dir * r * 0.95,
		c - side * r * 0.35 - dir * r * 0.95, c - side * r * 0.35 - dir * r * 0.2, c - side * r * 0.85 - dir * r * 0.2]
	_poly(pts, col)


## V456 : donjon verrouillé = tour grise barrée + cadenas rouge (forme et couleur distinctes du donjon ouvert).
func _icon_locked_dungeon(c: Vector2, r: float) -> void:
	var w: float = r * 1.25
	var grey := Color(0.50, 0.52, 0.58, 0.9)
	var pts: PackedVector2Array = [c + Vector2(-w, w), c + Vector2(-w, -w * 0.55), c + Vector2(-w, -w), c + Vector2(-w * 0.45, -w), c + Vector2(-w * 0.45, -w * 0.6),
		c + Vector2(w * 0.45, -w * 0.6), c + Vector2(w * 0.45, -w), c + Vector2(w, -w), c + Vector2(w, w)]
	_poly(pts, grey)
	var rr: float = w * 0.62
	draw_circle(c + Vector2(0, w * 0.1), rr * 1.25, OUTLINE)
	draw_arc(c + Vector2(0, -rr * 0.35), rr * 0.55, PI, TAU, 12, Color(0.95, 0.35, 0.30), 3.0)
	draw_rect(Rect2(c + Vector2(-rr * 0.8, -rr * 0.2), Vector2(rr * 1.6, rr * 1.25)), Color(0.95, 0.35, 0.30))
	draw_circle(c + Vector2(0, rr * 0.35), rr * 0.17, Color(0.2, 0.05, 0.05))


func _icon_poi(kind: String, c: Vector2, sz: float, done: bool, locked: bool = false) -> void:
	var r: float = sz * 0.62
	var a: float = 0.55 if done else 1.0
	if locked and kind == "dungeon":
		_icon_locked_dungeon(c, r)
		return
	match kind:
		"interior":
			# Passe 02 (07) : bâtisse visitable — maison dorée au toit pointu, porte sombre.
			var col_i: Color = Color(0.95, 0.78, 0.40, a)
			var half: float = r * 0.8
			_poly([c + Vector2(-half, half), c + Vector2(-half, 0.0), c + Vector2(0, -half),
				c + Vector2(half, 0.0), c + Vector2(half, half)], col_i)
			draw_rect(Rect2(c + Vector2(-half * 0.22, half * 0.1), Vector2(half * 0.44, half * 0.9)), OUTLINE)
		"dungeon":
			# donjon : tour crénelée violette, plus grande que le reste
			var w: float = r * 1.25
			var col := Color(0.78, 0.38, 0.95, a)
			var pts: PackedVector2Array = [c + Vector2(-w, w), c + Vector2(-w, -w * 0.55), c + Vector2(-w, -w), c + Vector2(-w * 0.45, -w), c + Vector2(-w * 0.45, -w * 0.6),
				c + Vector2(w * 0.45, -w * 0.6), c + Vector2(w * 0.45, -w), c + Vector2(w, -w), c + Vector2(w, w)]
			_poly(pts, col)
			draw_rect(Rect2(c + Vector2(-w * 0.25, w * 0.1), Vector2(w * 0.5, w * 0.9)), Color(0.15, 0.05, 0.2, a))
		"combat":
			# épreuve de combat : épées croisées sur disque rouge
			draw_circle(c, r, OUTLINE)
			draw_circle(c, r * 0.82, Color(0.92, 0.25, 0.20, a))
			draw_line(c + Vector2(-r, -r) * 0.55, c + Vector2(r, r) * 0.55, Color(1, 1, 1, a), 2.5)
			draw_line(c + Vector2(r, -r) * 0.55, c + Vector2(-r, r) * 0.55, Color(1, 1, 1, a), 2.5)
		"puzzle":
			# énigme : « ? » sur disque violet
			draw_circle(c, r, OUTLINE)
			draw_circle(c, r * 0.82, Color(0.58, 0.40, 0.95, a))
			var f: Font = ThemeDB.fallback_font
			var fs: int = int(r * 1.6)
			var w2: float = f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, c + Vector2(-w2 * 0.5, r * 0.55), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
		"chest":
			# coffre : petit coffre doré
			draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), OUTLINE)
			draw_rect(Rect2(c - Vector2(r * 0.82, r * 0.55), Vector2(r * 1.64, r * 1.1)), Color(0.98, 0.78, 0.22, a))
			draw_rect(Rect2(c - Vector2(r * 0.82, r * 0.05), Vector2(r * 1.64, r * 0.14)), Color(0.45, 0.28, 0.1, a))
		"camp":
			# camp / source : tente verte
			_poly([c + Vector2(0, -r), c + Vector2(r * 1.05, r * 0.85), c + Vector2(-r * 1.05, r * 0.85)], Color(0.30, 0.85, 0.40, a))
		"reveal":
			# belvédère : losange bleu avec point central
			_poly([c + Vector2(0, -r * 1.15), c + Vector2(r * 1.15, 0), c + Vector2(0, r * 1.15), c + Vector2(-r * 1.15, 0)], Color(0.35, 0.75, 1.0, a))
			draw_circle(c, r * 0.3, Color(1, 1, 1, a))
		"exit":
			# sentier : fanion turquoise
			draw_line(c + Vector2(-r * 0.5, r), c + Vector2(-r * 0.5, -r), OUTLINE, 3.0)
			_poly([c + Vector2(-r * 0.5, -r), c + Vector2(r, -r * 0.4), c + Vector2(-r * 0.5, r * 0.2)], Color(0.25, 0.90, 0.85, a))
		_:
			draw_circle(c, r * 0.8, OUTLINE)
			draw_circle(c, r * 0.6, Color(0.9, 0.9, 0.9, a))


## Monstres : tête rouge vif à deux yeux noirs et petites cornes, très visible sur le terrain.
func _icon_mob(c: Vector2, sz: float) -> void:
	var r: float = sz * 0.55
	draw_circle(c, r + 2.5, Color(1, 1, 1, 0.9))
	draw_circle(c, r, Color(0.95, 0.12, 0.12))
	_poly([c + Vector2(-r * 0.9, -r * 0.35), c + Vector2(-r * 0.55, -r * 1.35), c + Vector2(-r * 0.2, -r * 0.7)], Color(0.95, 0.12, 0.12))
	_poly([c + Vector2(r * 0.9, -r * 0.35), c + Vector2(r * 0.55, -r * 1.35), c + Vector2(r * 0.2, -r * 0.7)], Color(0.95, 0.12, 0.12))
	draw_circle(c + Vector2(-r * 0.35, -r * 0.05), r * 0.2, Color(0.05, 0.02, 0.02))
	draw_circle(c + Vector2(r * 0.35, -r * 0.05), r * 0.2, Color(0.05, 0.02, 0.02))

## Repère du joueur : épingle (pointe sur sa case) coiffée d'un médaillon avec le visage du héros.
func _draw_player_pin(pl: Vector2, r: float) -> void:
	var c: Vector2 = pl - Vector2(0.0, r * 1.25)
	draw_circle(pl, r * 0.42, Color(0.0, 0.0, 0.0, 0.28))                       # ombre au sol
	draw_colored_polygon(PackedVector2Array([pl, c + Vector2(-r * 0.62, r * 0.55), c + Vector2(r * 0.62, r * 0.55)]), Color(0.98, 0.96, 0.90))
	draw_circle(c, r * 1.05, Color(0.98, 0.96, 0.90))                            # anneau clair
	draw_circle(c, r * 0.88, Color(0.20, 0.45, 0.85))                            # fond bleu de l'équipe
	if player_portrait != null:
		var reg: Rect2 = Portraits.head_region(player_portrait)
		var side: float = r * 1.24
		draw_texture_rect_region(player_portrait, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), reg)
	else:
		draw_circle(c, r * 0.36, Color(0.98, 0.96, 0.90))
	draw_arc(c, r * 1.05, 0.0, TAU, 32, Color(0.10, 0.10, 0.12), 2.0)
