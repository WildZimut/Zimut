class_name SpellVfx2D
extends Node2D
## SpellVfx2D.gd — Effets de sorts « qui claquent » du combat TACTIQUE (plateau 2D).
##
## Le combat d'Aventure (IsoSpellVfx) anime des effets dessinés en 3D ; le plateau tactique n'en
## avait pas : il se contentait de projectiles et d'éclats dessinés par code (SpellFx). Ici, les
## mêmes familles d'effet — choisies par « IsoSpellVfx.style_for » sur le nom du sort — sont
## jouées avec les mêmes images de « assets/vfx_combat », en Sprite2D animés par code :
## rocher qui tombe, météore, explosion, séisme, éclairs, plante carnivore, ronces, cristaux,
## glace, bouclier lancé, flèches, coup de lame, poison, feuilles, ombre, rayon sacré, vague,
## soin, bulle, glyphe, marteau, tornade, dague, orbe, ange, obus, onde de choc, piège, bannière.
##
## L'hôte (GridManager) fournit la position écran des cases et les secousses :
##   host.grid_to_screen(x, y), host._shake(amp), host._hit_stop(sec), host._burst(...)

const Accents := preload("res://scripts/SpellAccents.gd")
const DIR := IsoSpellVfx.DIR
const MAX_CELLS := IsoSpellVfx.MAX_CELLS
const HEAVY := IsoSpellVfx.ECONOMY_DISABLED_STYLES
## Projection du plateau 128×64 : côté 1,5 m, diagonale 128 px.
const PX_PER_M := 60.0
const ISO_FX_SCALE := IsoSpellVfx.FX_SCALE

var host: Node = null          # GridManager


static func tex(name: String) -> Texture2D:
	return IsoSpellVfx.tex(name)


## Le style demandé a-t-il des images ici ? (sinon l'effet générique de GridManager reste joué)
static func supports(style: String) -> bool:
	return style != "" and tex(IsoSpellVfx._probe(style)) != null


static func can_play_style(style: String) -> bool:
	return IsoSpellVfx.can_play_style(style)


## Joue l'effet d'un sort. Renvoie true si le style a été pris en charge.
## from / to / cells sont en coordonnées écran du plateau.
func play(style: String, from: Vector2, to: Vector2, cells: Array, col: Color, col2: Color,
		spell_name: String = "") -> bool:
	if not can_play_style(style):
		return false
	if not is_inside_tree():
		return false
	cells = IsoSpellVfx.ordered_cells(cells, to)
	if cells.size() > MAX_CELLS:
		cells = _pick(cells, to)
	_sfx(String(IsoSpellVfx.STYLE_SFX.get(style, "")))
	if Accents.IMMEDIATE.has(style):
		Accents.play_2d(self, to, Accents.IMMEDIATE[style], PX_PER_M)
	match style:
		"rock": await _rock(cells)
		"fireball": await _orb(from, to, cells, col, true)
		"magnet": await _magnet(from, to)
		"meteor": await _meteor(to, cells)
		"explosion": await _explosion_at(from, cells, spell_name)
		"quake": await _quake(cells)
		"lightning": await _lightning(cells)
		"plant": await _plant(to, cells)
		"roots": await _rise(cells, "ronces_racines", 90.0, Color(0.55, 0.95, 0.40))
		"crystal": await _rise(cells, "pique_cristal", 76.0, Color(1.0, 0.86, 0.45), true)
		"ice": await _rise(cells, "pique_glace", 80.0, Color(0.70, 0.92, 1.0), true)
		"shield": await _shield(from, to)
		"arrow", "volley": await _arrows(from, to, cells, style == "volley")
		"slash": await _slash(to, col, from)
		"poison": await _cloud(cells, "nuage_poison", Color(0.55, 0.95, 0.45))
		"leaves": await _leaves(cells)
		"shadow": await _shadow(cells)
		"holy": await _holy(to, cells)
		"wave": await _wave(from, to)
		"heal": await _heal(cells)
		"bubble": await _bubble(cells)
		"glyph": await _glyph(cells, col)
		"hammer": await _hammer(to, cells)
		"tornado": await _tornado(cells)
		"dagger": await _dagger(from, to)
		"orb": await _orb(from, to, cells, col)
		"angel": await _angel(cells)
		"bullet": await _bullet(from, to, cells)
		"shock": await _shock(cells, col)
		"trap":
			for c: Vector2 in cells:
				_trap(c)
			await _wait(0.15)
		"banner": await _banner(to)
		_: return false
	return true


# ── Briques d'animation ──────────────────────────────────────────────────────────────

func _spr(name: String, px: float, add: bool = false, col: Color = Color.WHITE) -> Sprite2D:
	var t: Texture2D = tex(name)
	if t == null:
		return null
	var s := Sprite2D.new()
	s.texture = t
	var k: float = px / maxf(1.0, float(t.get_height()))
	s.scale = Vector2(k, k)
	s.modulate = col
	if add:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = mat
	add_child(s)
	return s


func _fade(s: Sprite2D, dur: float, delay: float = 0.0) -> void:
	if s == null:
		return
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(s, "modulate:a", 0.0, maxf(0.05, dur))
	tw.tween_callback(s.queue_free)


## Apparition brève : grossit de k0 à 1 puis s'efface. `flat` écrase l'image au sol.
func _pop(name: String, p: Vector2, px: float, dur: float, col: Color, add: bool = true,
		k0: float = 0.45) -> void:
	var s := _spr(name, px, add, col)
	if s == null:
		return
	s.position = p
	var full: Vector2 = s.scale
	s.scale = full * k0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", full, maxf(0.06, dur * 0.55)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, maxf(0.08, dur)).set_delay(maxf(0.04, dur * 0.5))
	tw.chain().tween_callback(s.queue_free)


## Chute du ciel vers le sol, avec ombre portée au sol.
func _drop(name: String, from: Vector2, to: Vector2, px: float, dur: float, col: Color = Color.WHITE) -> void:
	var sh := _spr("aura_impact", px * 0.42, false, Color(0.05, 0.06, 0.10, 0.55))
	if sh != null:
		sh.position = to
		sh.scale *= Vector2(1.0, 0.45)
		_fade(sh, dur * 0.5)
	var s := _spr(name, px, false, col)
	if s == null:
		return
	s.position = from
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position", to, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(s, "rotation", randf_range(-0.5, 0.5), dur)
	tw.chain().tween_callback(func() -> void:
		_impact(to, col, px * 0.7)
		_fade(s, 0.12))


## Trajet d'un projectile, orienté vers sa cible.
func _travel(name: String, from: Vector2, to: Vector2, px: float, dur: float, col: Color = Color.WHITE,
		spin: float = 0.0, add: bool = false) -> void:
	var s := _spr(name, px, add, col)
	if s == null:
		return
	s.position = from
	var dir: Vector2 = to - from
	s.rotation = dir.angle() + PI * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position", to, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if spin != 0.0:
		tw.tween_property(s, "rotation", s.rotation + spin, dur)
	tw.chain().tween_callback(s.queue_free)


## Gerbe d'étincelles + poussière au point d'impact.
func _impact(p: Vector2, col: Color, px: float = 60.0) -> void:
	if host != null and host.has_method("_burst"):
		host.call("_burst", p, col, 12 if not GfxQuality.low() else 6, 150.0, 0.4, 3.5)
	var d := _spr("poussiere_impact", px, false, Color(1, 1, 1, 0.75))
	if d != null:
		d.position = p + Vector2(0, 8)
		d.scale *= Vector2(1.0, 0.6)
		_fade(d, 0.35)


func _ring(p: Vector2, col: Color, px: float, dur: float = 0.3) -> void:
	var s := _spr("impact_anneau", px, true, col)
	if s == null:
		return
	s.position = p
	var full: Vector2 = s.scale
	s.scale = full * 0.3
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", full * 1.15, dur)
	tw.tween_property(s, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(s.queue_free)


## Son de la famille d'effet : l'autoload est relu à l'exécution (un script nommé par un test est
## compilé avant leur enregistrement).
func _sfx(name: String) -> void:
	if name == "":
		return
	var s: Node = get_node_or_null("/root/Sfx")
	if s != null and s.has_method("play"):
		s.call("play", name, -2.0)


func _shake(amount: float) -> void:
	if host != null and host.has_method("_shake"):
		host.call("_shake", amount)


func _stop(sec: float) -> void:
	if host != null and host.has_method("_hit_stop"):
		host.call("_hit_stop", sec)


func _wait(sec: float) -> void:
	if is_inside_tree() and sec > 0.0:
		await get_tree().create_timer(sec).timeout


## Même annonce de zone que dans le combat ISO, projetée sur les losanges 2D.
func telegraph(cells: Array, col: Color) -> void:
	for c: Vector2 in cells.slice(0, MAX_CELLS):
		var mark := _spr("zone_menace", 60.0, true, Color(col.r, col.g, col.b, 0.15))
		if mark == null:
			continue
		mark.position = c
		mark.z_as_relative = false
		mark.z_index = 0
		var tw := create_tween()
		for k in range(2):
			tw.tween_property(mark, "modulate:a", 0.9, 0.14)
			tw.tween_property(mark, "modulate:a", 0.3, 0.14)
		tw.tween_property(mark, "modulate:a", 0.0, 0.15)
		tw.tween_callback(mark.queue_free)


## Garde le centre de la zone et une sélection répartie de ses cases.
func _pick(cells: Array, center: Vector2) -> Array:
	var out: Array = [center]
	var rest: Array = cells.duplicate()
	rest.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(center) < b.distance_to(center))
	var idx: int = 0
	while out.size() < MAX_CELLS and idx < rest.size():
		var c: Vector2 = rest[idx]
		idx += 1
		if not out.has(c):
			out.append(c)
	return out


# ── Familles d'effets ────────────────────────────────────────────────────────────────

func _rock(cells: Array) -> void:
	var i: int = 0
	for c: Vector2 in cells:
		if i >= 4:
			break
		var delay: float = 0.06 * float(i)
		var p: Vector2 = c
		i += 1
		if delay <= 0.0:
			_drop("rocher", p + Vector2(-60, -420), p, 150.0, 0.26)
			continue
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			_drop("rocher", p + Vector2(-60, -420), p, 150.0, 0.26), CONNECT_ONE_SHOT)
	await _wait(0.30 + 0.06 * float(i))
	for c2: Vector2 in cells:
		_ring(c2, Color(0.85, 0.80, 0.70), 90.0)
	_shake(7.0)
	_stop(0.05)


func _meteor(to: Vector2, cells: Array) -> void:
	var from: Vector2 = to + Vector2(360, -460)
	var trail := _spr("trainee", 220.0, true, Color(1.0, 0.6, 0.25, 0.8))
	if trail != null:
		trail.position = from
		trail.rotation = (to - from).angle() + PI * 0.5
		var twt := create_tween()
		twt.set_parallel(true)
		twt.tween_property(trail, "position", to, 0.34)
		twt.tween_property(trail, "modulate:a", 0.0, 0.34)
		twt.chain().tween_callback(trail.queue_free)
	_drop("meteore", from, to, 170.0, 0.34, Color(1.0, 0.85, 0.55))
	await _wait(0.36)
	Accents.play_2d(self, to, Accents.Motif.FIRE, PX_PER_M)
	await _explosion(cells)


func _explosion(cells: Array) -> void:
	var i: int = 0
	for c: Vector2 in cells:
		if i >= 5:
			break
		_boom(c, 120.0, 0.04 * float(i))
		i += 1
	_shake(9.0)
	_stop(0.06)
	await _wait(0.30)


func _explosion_at(from: Vector2, cells: Array, spell_name: String) -> void:
	var to: Vector2 = cells[0]
	var dist := from.distance_to(to) / PX_PER_M
	if dist > 2.5:
		var shell := false
		var normalized := IsoSpellVfx.norm(spell_name)
		for word: String in IsoSpellVfx.SHELL_WORDS:
			shell = shell or normalized.contains(word)
		shell = shell and tex("obus") != null
		await _flight("obus" if shell else "bombe", from, to + Vector2.UP * (0.4 * PX_PER_M),
			clampf(dist / (18.0 if shell else 12.0), 0.2, 0.5),
			minf(1.2 if shell else 3.0, dist * (0.12 if shell else 0.35)) * PX_PER_M,
			(0.55 if shell else 0.8) * PX_PER_M * ISO_FX_SCALE, Color.WHITE, 0.0 if shell else -8.0)
	Accents.play_2d(self, to, Accents.Motif.FIRE, PX_PER_M)
	_boom(to, 150.0 if cells.size() > 1 else 120.0, 0.0)
	for i in range(1, cells.size()):
		_boom(cells[i], 85.0, 0.05 * i)
	_shake(9.0)
	_stop(0.08)
	await _wait(0.1)


func _boom(p: Vector2, px: float, delay: float) -> void:
	await _wait(delay)
	_pop("explosion_flash", p, px * 1.1, 0.18, Color(1, 1, 0.9))
	_pop("explosion_feu", p, px, 0.34, Color(1.0, 0.72, 0.35))
	var smoke := _spr("explosion_fumee", px * 1.1, false, Color(0.55, 0.52, 0.50, 0.8))
	if smoke != null:
		smoke.position = p + Vector2(0, -10)
		var drift := create_tween().set_parallel(true)
		drift.tween_property(smoke, "position:y", p.y - px * 0.38, 0.40)
		drift.tween_property(smoke, "scale", smoke.scale * 1.25, 0.40)
		_fade(smoke, 0.40)
	_impact(p, Color(1.0, 0.75, 0.35), px * 0.5)


func _quake(cells: Array) -> void:
	for c: Vector2 in cells:
		var f := _spr("fissure_sol", 96.0, false, Color(1, 1, 1, 0.9))
		if f != null:
			f.position = c + Vector2(0, 6)
			f.scale *= Vector2(1.0, 0.55)
			_fade(f, 0.55, 0.05)
		_ring(c, Color(0.95, 0.80, 0.55), 110.0, 0.4)
		_impact(c, Color(0.80, 0.70, 0.55), 70.0)
	_shake(12.0)
	_stop(0.08)
	await _wait(0.40)


func _lightning(cells: Array) -> void:
	var i: int = 0
	for c: Vector2 in cells:
		if i >= 4:
			break
		var bolts: int = 2 if GfxQuality.low() else 3
		for b: int in range(bolts):
			var s := _spr("eclair_%d" % (b + 1), 200.0 + 30.0 * float(b), true, Color(0.85, 0.92, 1.0))
			if s == null:
				continue
			s.position = c + Vector2(randf_range(-16.0, 16.0), -110.0 + 10.0 * float(b))
			_fade(s, 0.12 + 0.03 * float(b), 0.03 * float(b))
		_pop("impact_foudre", c, 100.0, 0.2, Color(0.9, 0.95, 1.0))
		_ring(c, Color(0.80, 0.90, 1.0), 90.0, 0.28)
		i += 1
	_shake(6.0)
	await _wait(0.26)


func _plant(to: Vector2, cells: Array) -> void:
	var open := _spr("plante_carnivore_ouverte", 150.0, false, Color(0.85, 1.0, 0.70))
	if open != null:
		open.position = to + Vector2(0, 10)
		var t1 := create_tween()
		t1.tween_property(open, "position", to, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fade(open, 0.22, 0.2)
	await _wait(0.18)
	Accents.play_2d(self, to, Accents.Motif.LEAVES, PX_PER_M)
	_pop("plante_carnivore_bouton", to + Vector2(0, 6), 140.0, 0.26, Color(1.0, 1.0, 0.85))
	_impact(to, Color(0.55, 0.95, 0.40), 90.0)
	_shake(6.0)
	for c: Vector2 in cells:
		if c != to:
			_pop("ronces_racines", c, 80.0, 0.3, Color(0.55, 0.90, 0.40))
	await _wait(0.30)


func _rise(cells: Array, name: String, px: float, col: Color, shatter: bool = false) -> void:
	for c: Vector2 in cells:
		var s := _spr(name, px, false, col)
		if s == null:
			continue
		s.position = c + Vector2(0, 34)
		var full: Vector2 = s.scale
		s.scale = Vector2(full.x * 0.7, 0.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", c, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "scale", full, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if shatter:
			tw.chain().tween_property(s, "scale", Vector2(full.x * 1.1, full.y * 0.2), 0.12)
			tw.chain().tween_callback(s.queue_free)
			tw.chain().tween_callback(_impact.bind(c, col, 70.0))
		else:
			tw.chain().tween_interval(0.15)
			tw.chain().tween_property(s, "modulate:a", 0.0, 0.2)
			tw.chain().tween_callback(s.queue_free)
	await _wait(0.34)


func _shield(from: Vector2, to: Vector2) -> void:
	_travel("bouclier_lance", from, to, 70.0, 0.3, Color.WHITE, TAU * 1.5)
	await _wait(0.3)
	_ring(to, Color(0.75, 0.85, 1.0), 100.0)
	_pop("impact_coup", to, 70.0, 0.2, Color(0.9, 0.95, 1.0))
	await _wait(0.14)


## Les textures de flèche et d'obus pointent vers la droite. L'ancien +PI/2
## rendait les flèches perpendiculaires au trajet dans la vue tactique.
static func projectile_angle(from: Vector2, to: Vector2) -> float:
	return (to - from).angle()

static func arrow_duration(from: Vector2, to: Vector2) -> float:
	return IsoSpellVfx.arrow_flight_duration(from.distance_to(to) / PX_PER_M)


## Projection en 2D de la même trajectoire en cloche et de la même traînée
## dessinée que dans IsoSpellVfx. Pas de viewport supplémentaire sur Android.
func _flight(name: String, from: Vector2, to: Vector2, dur: float, lift: float,
		px: float, col: Color, spin: float = 0.0, trail_col: Color = Color.TRANSPARENT,
		add: bool = false, angle_offset: float = 0.0, delay: float = 0.0) -> void:
	if delay > 0.0:
		await _wait(delay)
	if not is_inside_tree():
		return
	var shot := _spr(name, px, add, col)
	if shot == null:
		await _wait(dur)
		return
	shot.position = from
	shot.rotation = projectile_angle(from, to) + angle_offset if spin == 0.0 else 0.0
	shot.z_index = 1
	var tail: Sprite2D = null
	if trail_col.a > 0.0 and not GfxQuality.low():
		tail = _spr("trainee", 1.3 * PX_PER_M * ISO_FX_SCALE, true, trail_col)
		if tail != null:
			tail.position = from
			tail.visible = false
	var previous := [from]
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var point := from.lerp(to, t) + Vector2.UP * sin(t * PI) * lift
		var direction: Vector2 = point - previous[0]
		if direction.length_squared() > 0.0001:
			var angle := direction.angle()
			if spin == 0.0:
				shot.rotation = angle + angle_offset
			if is_instance_valid(tail):
				tail.visible = t > 0.03
				tail.rotation = angle + PI + PI * 0.25
				tail.position = point - direction.normalized() * 0.45 * PX_PER_M * ISO_FX_SCALE
		if spin != 0.0:
			shot.rotation = spin * t
		shot.position = point
		previous[0] = point, 0.0, 1.0, dur)
	await tw.finished
	shot.queue_free()
	if is_instance_valid(tail):
		_fade(tail, 0.10)


func _arrow_flight(from: Vector2, hit: Vector2, arc: bool, delay: float = 0.0) -> void:
	var lift := IsoSpellVfx.arrow_flight_lift(from.distance_to(hit) / PX_PER_M) * PX_PER_M if arc else 0.0
	await _flight("fleche", from, hit, arrow_duration(from, hit), lift,
		0.42 * PX_PER_M * ISO_FX_SCALE, Color.WHITE, 0.0,
		Color(1.0, 0.79, 0.36, 0.85) if arc else Color.TRANSPARENT, false, 0.0, delay)
	if is_inside_tree():
		if delay == 0.0:
			# Dérivée de la trajectoire en cloche au contact, indépendante du débit.
			var tangent := hit - from + Vector2.DOWN * (PI * lift)
			Accents.play_2d(self, hit, Accents.Motif.ARROW, PX_PER_M, -tangent.angle())
		_impact(hit, Color(1.0, 0.95, 0.7), 45.0)
		_pop("impact_coup", hit, 1.6 * PX_PER_M, 0.19, Color(1.0, 0.95, 0.7))


func _arrows(from: Vector2, to: Vector2, cells: Array, volley: bool) -> void:
	if not volley and cells.size() <= 1:
		await _arrow_flight(from, to + Vector2.UP * (1.1 * PX_PER_M), true)
		return
	var sky := from + Vector2(clampf((to.x-from.x)*0.30,-132.0,132.0), -3.2 * PX_PER_M)
	await _flight("fleche", from, sky, IsoSpellVfx.ARROW_LAUNCH_TIME, 0.0,
		0.52 * PX_PER_M * ISO_FX_SCALE, Color.WHITE, 0.0, Color(1.0, 0.74, 0.29, 0.85))
	var count := mini(cells.size(), MAX_CELLS)
	for i in range(count):
		var c: Vector2 = cells[i]
		var hit := c + Vector2(randf_range(-10, 10), -0.6 * PX_PER_M)
		_arrow_flight(hit + Vector2(0.8, -6.0) * PX_PER_M, hit, false, IsoSpellVfx.ARROW_RAIN_DELAY * i)
	await _wait(IsoSpellVfx.ARROW_RAIN_TIME + IsoSpellVfx.ARROW_RAIN_DELAY * count)
	_shake(4.0)


func _slash(to: Vector2, col: Color, from: Vector2 = Vector2.ZERO) -> void:
	var hit := to + Vector2.UP * 31.0
	var dir := (hit - from).normalized()
	var s := _spr("arc_tranchant", 66.0, true, Color.WHITE)
	if s != null:
		s.position = hit
		s.rotation = dir.angle() - PI * 0.5 - 0.25
		s.modulate.a = 0.84 if GfxQuality.low() else 0.56
		var full := s.scale
		s.scale = full*0.55
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s,"scale",full*1.10,0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(s,"position",hit+dir*12.0,0.16)
		tw.tween_property(s,"rotation",dir.angle() - PI * 0.5 + 0.25,0.14)
		tw.tween_property(s,"modulate:a",0.0,0.23)
		tw.chain().tween_callback(s.queue_free)
	await _wait(0.06)
	Accents.play_2d(self, hit, Accents.Motif.STEEL, PX_PER_M, -dir.angle())
	_pop("impact_coup",hit,59.0,0.17,col.lightened(0.25))
	_impact(hit,col,45.0)
	await _wait(0.10)


func _cloud(cells: Array, name: String, col: Color) -> void:
	for c: Vector2 in cells:
		var s := _spr(name, 120.0, false, col)
		if s == null:
			continue
		s.position = c + Vector2(0, -10)
		s.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(s, "modulate:a", 0.9, 0.18)
		tw.tween_interval(0.35)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)
	await _wait(0.5)


func _leaves(cells: Array) -> void:
	var i: int = 0
	for c: Vector2 in cells:
		var n: int = 2 if GfxQuality.low() else 4
		for k: int in range(n):
			var s := _spr("feuille_%d" % ((k % 5) + 1), 34.0, false, Color(0.75, 1.0, 0.6))
			if s == null:
				continue
			var start: Vector2 = c + Vector2(randf_range(-70.0, 70.0), -160.0)
			s.position = start
			s.rotation = randf_range(-TAU, TAU)
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(s, "position", c + Vector2(randf_range(-16.0, 16.0), 0), 0.42) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tw.tween_property(s, "rotation", s.rotation + TAU * 1.5, 0.42)
			tw.chain().tween_property(s, "modulate:a", 0.0, 0.18)
			tw.chain().tween_callback(s.queue_free)
		i += 1
	await _wait(0.5)
	await _wait(0.1)


func _shadow(cells: Array) -> void:
	for c: Vector2 in cells:
		var s := _spr("lame_ombre", 150.0, true, Color(0.75, 0.55, 1.0, 0.95))
		if s == null:
			continue
		s.position = c
		s.rotation = randf_range(-0.8, 0.2)
		_fade(s, 0.28)
		_impact(c, Color(0.45, 0.20, 0.65), 70.0)
	_shake(4.0)
	await _wait(0.28)


func _holy(_to: Vector2, cells: Array) -> void:
	for c: Vector2 in cells:
		var beam := _spr("rayon_sacre", 8.0 * PX_PER_M * ISO_FX_SCALE, true, Color.WHITE)
		if beam != null:
			beam.position = c - Vector2(0, 4.0 * PX_PER_M * ISO_FX_SCALE)
			var full := beam.scale
			beam.scale = full * Vector2(0.05, 1.0)
			var tw := create_tween()
			tw.tween_property(beam, "scale", full, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.18)
			tw.tween_property(beam, "scale", full * Vector2(0.05, 1.0), 0.25)
			tw.tween_callback(beam.queue_free)
		_pop("glyphe_magique", c, 1.9 * PX_PER_M, 0.6, Color(1.0, 0.85, 0.4))
		_ring(c, Color(1.0, 0.92, 0.60), 110.0, 0.34)
		_pop("etincelle", c + Vector2(randf_range(-24.0, 24.0), 0), 40.0, 0.3, Color(1.0, 0.95, 0.75))
	await _wait(0.12)
	_stop(0.06)
	_shake(4.0)


func _wave(from: Vector2, to: Vector2) -> void:
	var s := _spr("vague_eau", 140.0, true, Color(0.70, 0.90, 1.0, 0.9))
	if s != null:
		s.position = from
		s.rotation = (to - from).angle() + PI * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", to, 0.26)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(s.queue_free)
	await _wait(0.26)
	Accents.play_2d(self, to, Accents.Motif.WATER, PX_PER_M)
	_ring(to, Color(0.60, 0.85, 1.0), 120.0)
	_impact(to, Color(0.70, 0.90, 1.0), 80.0)


func _heal(cells: Array) -> void:
	for c: Vector2 in cells:
		if not GfxQuality.low():
			_ring(c, Color(0.35, 1.0, 0.62), 98.0, 0.38)
		var s := _spr("eclat_soin", 70.0, true, Color(0.70, 1.0, 0.75))
		if s == null:
			continue
		s.position = c + Vector2(0, 10)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", c + Vector2(0, -44), 0.42).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "modulate:a", 0.0, 0.42)
		tw.chain().tween_callback(s.queue_free)
		_pop("etincelle", c + Vector2(randf_range(-18.0, 18.0), 0), 34.0, 0.34, Color(0.75, 1.0, 0.80))
	await _wait(0.44)


func _bubble(cells: Array) -> void:
	for to: Vector2 in cells:
		_ring(to, Color(0.47, 0.86, 1.0), 122.0, 0.32)
		var b := _spr("bulle_protection", 2.7 * PX_PER_M * ISO_FX_SCALE, true, Color(1, 1, 1, 0.55))
		if b != null:
			b.position = to + Vector2.UP * 65.0
			var full := b.scale
			b.scale = full * 0.2
			var tw := create_tween()
			tw.tween_property(b, "scale", full, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_fade(b, 0.4, 0.5)
	await _wait(0.2)


func _glyph(cells: Array, col: Color) -> void:
	for c: Vector2 in cells:
		var s := _spr("glyphe_magique", 100.0, true, col.lightened(0.25))
		if s == null:
			continue
		s.position = c
		s.scale *= Vector2(1.0, 0.55)
		var full: Vector2 = s.scale
		s.scale = full * 0.3
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "scale", full, 0.18)
		tw.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.12)
		tw.chain().tween_callback(s.queue_free)
	await _wait(0.3)


func _hammer(to: Vector2, cells: Array) -> void:
	_drop("marteau_geant", to + Vector2(-40, -520), to, 220.0, 0.3, Color(1.0, 0.95, 0.85))
	await _wait(0.3)
	Accents.play_2d(self, to, Accents.Motif.EARTH, PX_PER_M)
	_ring(to, Color(1.0, 0.9, 0.6), 160.0, 0.36)
	var s := _spr("onde_sol", 150.0, true, Color(1.0, 0.9, 0.65, 0.85))
	if s != null:
		s.position = to + Vector2(0, 10)
		s.scale *= Vector2(1.0, 0.4)
		_fade(s, 0.4)
	for c: Vector2 in cells:
		if c != to:
			_impact(c, Color(0.95, 0.85, 0.65), 60.0)
	_shake(14.0)
	_stop(0.07)
	await _wait(0.24)


func _tornado(cells: Array) -> void:
	for i in range(cells.size()):
		var to: Vector2 = cells[i]
		var t := _spr("tornade", (2.6 if i == 0 else 1.8) * PX_PER_M * ISO_FX_SCALE, false, Color(1, 1, 1, 0.85))
		if t == null:
			continue
		t.position = to + Vector2.UP * 50.0
		var full := t.scale
		t.scale = full * Vector2(0.3, 0.2)
		var tw := create_tween()
		tw.tween_property(t, "scale", full, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(k: float) -> void:
			t.flip_h = int(k * 14.0) % 2 != 0, 0.0, 1.0, 0.5)
		tw.tween_property(t, "scale", full * Vector2(0.2, 1.2), 0.2)
		tw.tween_callback(t.queue_free)
	_shake(5.0)
	await _wait(0.3)


func _dagger(from: Vector2, to: Vector2) -> void:
	var hit := to + Vector2.UP * (1.1 * PX_PER_M)
	var dur := clampf(from.distance_to(hit) / PX_PER_M / 22.0, 0.1, 0.25)
	for k in range(2):
		var off := Vector2.UP * (0.15 * PX_PER_M * k)
		_flight("dague", from + off, hit + off, dur, 0.0, 0.6 * PX_PER_M * ISO_FX_SCALE,
			Color.WHITE, 0.0, Color.TRANSPARENT, false, IsoSpellVfx.DAGGER_TILT, 0.07 * k)
	await _wait(dur + 0.07)
	Accents.play_2d(self, to, Accents.Motif.SHADOW, PX_PER_M)
	_pop("impact_coup", hit, 80.0, 0.22, Color(0.85, 0.7, 1.0))
	_impact(hit, Color(0.85, 0.7, 1.0), 60.0)


func _hit_layer(key: String, pos: Vector2, px: float, col: Color, crit: bool, ring: bool) -> void:
	var s := _spr(key, px, true, col)
	if s == null:
		return
	s.position = pos
	var full := s.scale
	s.scale *= 0.35
	var duration := SpellFx.impact_duration(crit)
	var fade := SpellFx.impact_fade_start(crit)
	var tw := s.create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_property(s, "scale", full, duration if ring else SpellFx.IMPACT_RISE).set_trans(
		Tween.TRANS_CUBIC if ring else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, duration - fade).set_delay(fade)
	tw.chain().tween_callback(s.queue_free)


func impact_mark(pos: Vector2, element: String, crit: bool) -> void:
	var mark: Array = IsoSpellVfx.ELEM_IMPACT.get(element, IsoSpellVfx.ELEM_IMPACT["physical"])
	_hit_layer(mark[0], pos, 96.0 if crit else 59.0, mark[1], crit, false)
	if crit or not GfxQuality.low():
		_hit_layer("impact_anneau", pos, 130.0 if crit else 77.0, SpellFx.impact_accent(element, crit), crit, true)


func cast_fx(profile: String, caster: Node2D, height: float, release: float) -> void:
	var motif: Dictionary = SpellFx.CAST_MOTIFS[profile]
	if tex(motif.tex) == null:
		return
	var sprites: Array[Sprite2D] = []
	for i in range(2 if GfxQuality.low() else 4):
		var s := _spr(motif.tex, height, motif.get("add", true))
		s.z_index = 2
		s.visible = false
		sprites.append(s)
	var base := sprites[0].scale
	SpellFx.animate_cast(self, profile, release, sprites, func(s: Sprite2D, mote: SpellFx.CastMote) -> void:
		s.visible = is_instance_valid(caster) and mote.tint.a > 0.01
		if not s.visible:
			return
		s.position = caster.position + Vector2(mote.offset.x, -mote.offset.y) * height
		s.rotation = mote.spin
		s.scale = base * mote.size
		s.modulate = mote.tint)


func _fire_burst(hit: Vector2) -> void:
	var low := GfxQuality.low()
	_pop("explosion_flash", hit, 85.0, 0.12, Color(1.0, 0.92, 0.6))
	if not low:
		_ring(hit, Color(1.0, 0.62, 0.22), 135.0, 0.26)
		var wave := _spr("onde_sol", 165.0, true, Color(1.0, 0.54, 0.18, 0.85))
		if wave != null:
			wave.position = hit + Vector2.DOWN * 44.0
			var full := wave.scale * Vector2(1.0, 0.5)
			wave.scale = full * 0.18
			create_tween().tween_property(wave, "scale", full, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_fade(wave, 0.30, 0.05)
	var jets: Array[Sprite2D] = []
	for i in range(2 if low else SpellFx.FIRE_JETS.size()):
		var jet := _spr("impact_flamme", 58.0, true)
		if jet == null:
			return
		jet.position = hit
		jet.visible = false
		jets.append(jet)
	var size := jets[0].scale
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		for i in jets.size():
			var u := SpellFx.fire_progress(i, t)
			var d := SpellFx.fire_offset(i, u)
			var jet := jets[i]
			jet.visible = u > 0.0 and u < 1.0
			jet.position = hit + Vector2(d.x, -d.y) * 64.0
			jet.rotation = atan2(d.x, d.y)
			jet.scale = size * SpellFx.fire_scale(u)
			jet.modulate = Color(1.0, 1.0 - 0.55 * u, 0.65, 1.0 - u * u),
		0.0, 1.0, SpellFx.FIRE_LIFE)
	tw.tween_callback(func() -> void:
		for jet in jets:
			jet.queue_free())


func _magnet(from: Vector2, to: Vector2) -> void:
	var north := Color(0.20, 0.84, 1.0)
	var south := Color(1.0, 0.26, 0.55)
	_travel("impact_anneau", from, to, 65.0, 0.18, north, PI, true)
	_travel("impact_anneau", from, to, 40.0, 0.24, south, -PI, true)
	await _wait(0.20)
	_ring(to, north, 124.0, 0.36)
	_ring(to, south, 82.0, 0.26)


func _orb(from: Vector2, to: Vector2, cells: Array, col: Color, fire: bool = false) -> void:
	var hit := to + Vector2.UP * PX_PER_M
	var dist := from.distance_to(hit) / PX_PER_M
	await _flight("explosion_feu" if fire else "orbe_arcane", from, hit,
		IsoSpellVfx.orb_flight_duration(dist), IsoSpellVfx.orb_flight_lift(dist, fire) * PX_PER_M,
		(1.15 if fire else 0.9) * PX_PER_M * ISO_FX_SCALE, Color.WHITE.lerp(col, 0.35),
		-9.0, Color.WHITE.lerp(col, 0.4), true)
	if fire:
		Accents.play_2d(self, to, Accents.Motif.FIRE, PX_PER_M)
		_fire_burst(hit)
		return
	for c: Vector2 in cells:
		var impact := c + Vector2.UP * PX_PER_M
		_pop("impact_runes", impact, 1.6 * PX_PER_M * ISO_FX_SCALE, 0.35, col.lightened(0.3))
		_ring(impact, col, 100.0)
	await _wait(0.12)


func _angel(cells: Array) -> void:
	for c: Vector2 in cells:
		var n: int = 2 if GfxQuality.low() else 4
		for k: int in range(n):
			var s := _spr("plume_ange", 34.0, true, Color(1.0, 1.0, 0.9, 0.9))
			if s == null:
				continue
			s.position = c + Vector2(randf_range(-60.0, 60.0), -170.0)
			s.rotation = randf_range(-0.6, 0.6)
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(s, "position", c + Vector2(randf_range(-14.0, 14.0), 0), 0.6).set_trans(Tween.TRANS_SINE)
			tw.tween_property(s, "modulate:a", 0.0, 0.6).set_delay(0.2)
			tw.chain().tween_callback(s.queue_free)
		_ring(c, Color(1.0, 0.95, 0.75), 100.0, 0.4)
	await _wait(0.6)


func _bullet(from: Vector2, to: Vector2, cells: Array) -> void:
	_travel("obus", from, to, 52.0, 0.18, Color(1.0, 0.90, 0.65))
	await _wait(0.18)
	_boom(to, 90.0, 0.0)
	_shake(6.0)
	await _wait(0.2)


func _shock(cells: Array, col: Color) -> void:
	for c: Vector2 in cells:
		_ring(c, col.lightened(0.2), 140.0, 0.32)
		var s := _spr("onde_sol", 120.0, true, col.lightened(0.1))
		if s != null:
			s.position = c + Vector2(0, 8)
			s.scale *= Vector2(1.0, 0.35)
			_fade(s, 0.32)
	_shake(8.0)
	await _wait(0.32)


func _trap(to: Vector2) -> void:
	_pop("piege_loup", to, 100.0, 0.26, Color(1.0, 0.95, 0.85))
	_impact(to, Color(0.85, 0.80, 0.70), 60.0)
	_shake(3.0)
	await _wait(0.24)


func _banner(to: Vector2) -> void:
	var s := _spr("banniere", 170.0, false, Color(1.0, 0.92, 0.60))
	if s == null:
		return
	s.position = to + Vector2(0, 40)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position", to + Vector2(0, -50), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.34).set_delay(0.24)
	tw.chain().tween_callback(s.queue_free)
	await _wait(0.55)
