class_name PerfCounter
extends Label
## PerfCounter.gd — V135 : compteur de fluidité autonome (vues 3D de l'Aventure).
##
## Même lecture que celui de la carte 2D (V121) : images par seconde, durée moyenne et pire image, saccades
## (images de plus de 25 ms), puis durée max de la scène et du rendu sur ~4 s, dessins, objets, triangles,
## mémoire vidéo et nombre de nœuds. S'ajoute à n'importe quel calque d'interface ; ne fait rien d'autre.

var _acc: Array[float] = []
var _clock: float = 0.0
var _win: float = 0.0
var _last_frame: int = 0
var _t0: int = 0
var _t1: int = 0
var _scene_max: float = 0.0
var _draw_max: float = 0.0
# Option de diagnostic de la Sylve. Les autres vues gardent le compteur court.
var track_minute := false
var _samples: Array[float] = []
var _elapsed_us := 0
var _last_minute := ""
var _minute_detail := ""
var _paused := false
var _focus_lost := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_theme_constant_override("outline_size", 6)
	text = "…"
	get_tree().process_frame.connect(_on_process_frame)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)


func _exit_tree() -> void:
	if get_tree().process_frame.is_connected(_on_process_frame):
		get_tree().process_frame.disconnect(_on_process_frame)
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	if RenderingServer.frame_post_draw.is_connected(_on_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_post_draw)


func _on_process_frame() -> void:
	if track_minute and (_paused or _focus_lost):
		return
	_t0 = Time.get_ticks_usec()
	if _last_frame > 0:
		var dt := _t0 - _last_frame
		_acc.append(float(dt) / 1000000.0)
		if track_minute:
			_record_frame(dt)
		if _acc.size() > 240:
			_acc.pop_front()
	_last_frame = _t0


func _notification(what: int) -> void:
	if not track_minute:
		return
	# Une notification Android peut masquer la vue sans mettre le jeu en veille.
	# La reprise et le retour au premier plan arrivent dans les deux ordres.
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_paused = true
		NOTIFICATION_APPLICATION_RESUMED:
			_paused = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_focus_lost = true
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_focus_lost = false
		_:
			return
	_samples.clear()
	_elapsed_us = 0
	_last_minute = ""
	_minute_detail = ""
	_last_frame = 0
	_acc.clear()
	_scene_max = 0.0
	_draw_max = 0.0
	_t0 = 0
	_t1 = 0
	if is_inside_tree():
		text = _minute_text()


func _minute_text() -> String:
	if _paused or _focus_lost:
		return "Mesure suspendue"
	if _last_minute.is_empty():
		return "Mesure %d / 60 s" % floori(_elapsed_us / 1000000.0)
	return _last_minute + "\n" + _minute_detail


## Durées réelles entre deux images. Un blocage du jeu reste compté,
## même s’il dure plusieurs secondes. Une mise en veille interrompt la série.
func _record_frame(dt_us: int) -> void:
	if dt_us <= 0 or _paused or _focus_lost:
		return
	_elapsed_us += dt_us
	_samples.append(dt_us / 1000.0)
	if _elapsed_us < 60000000:
		return
	_samples.sort()
	var count := _samples.size()
	var median := (_samples[(count - 1) >> 1] + _samples[count >> 1]) * 0.5
	var p95 := _samples[ceili(count * 0.95) - 1]
	var fps := count * 1000000.0 / _elapsed_us
	var slow := count - _samples.bsearch(25.0, false)
	_last_minute = "%.1f s · %.1f i/s · médiane %.1f ms · p95 %.1f ms · %d >25 ms" % [_elapsed_us / 1000000.0, fps, median, p95, slow]
	var p99 := _samples[ceili(count * 0.99) - 1]
	_minute_detail = "p99 %.1f ms · max %.1f ms · %d images" % [p99, _samples.back(), count]
	if is_inside_tree():
		var settings := get_node_or_null("/root/GameSettings")
		if settings != null:
			var quality := clampi(int(settings.graphics_quality), 0, GfxQuality.LABELS.size() - 1)
			var profile: String = GfxQuality.LABELS[quality]
			if quality == 0:
				profile += " (" + GfxQuality.LABELS[1 if GfxQuality.low() else 2] + ")"
			_minute_detail += " · " + profile
		var view := get_viewport().get_visible_rect().size
		_minute_detail += " · vue %d × %d" % [roundi(view.x), roundi(view.y)]
	print("Sylve ISO · ", _last_minute, " · ", _minute_detail)
	_samples.clear()
	_elapsed_us = 0


func _on_pre_draw() -> void:
	_t1 = Time.get_ticks_usec()
	if _t0 > 0:
		_scene_max = maxf(_scene_max, float(_t1 - _t0) / 1000.0)


func _on_post_draw() -> void:
	if _t1 > 0:
		_draw_max = maxf(_draw_max, float(Time.get_ticks_usec() - _t1) / 1000.0)


func _process(delta: float) -> void:
	# V460 : le compteur disparaît dès que le mode Debug est désactivé (même sans quitter l'écran).
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and not bool(gs.get("show_perf")):
		queue_free()
		return
	# Durée réelle de l'image (delta est ralenti par Engine.time_scale pendant les arrêts sur image)
	_clock += delta / maxf(0.01, Engine.time_scale)
	if _clock < 0.5:
		return
	_clock = 0.0
	while _acc.size() > 240:
		_acc.remove_at(0)
	text = summary(_acc, _scene_max, _draw_max) if not _acc.is_empty() else "…"
	if track_minute:
		text += "\n" + _minute_text()
	var cache := get_node_or_null("/root/AssetCache")
	if cache != null:
		text += "\ncache %s" % str(cache.call("diagnostics"))
	# Déc. 2026 : vitesse du jeu (un ralenti resté bloqué se voit tout de suite)
	text += "\nvitesse ×%.2f (fond ×%.2f · ralentis %d)" % [Engine.time_scale, SlowMo.base(), SlowMo.active_count()]
	for k: String in Hero3D.diag.keys():      # V164 : cadrage des personnages 3D (aide au diagnostic sur téléphone)
		text += "\n3D %s : %s" % [k, Hero3D.diag[k]]
	_win += 0.5
	if _win >= 4.0:
		_win = 0.0
		_scene_max = 0.0
		_draw_max = 0.0


static func percentile(frames: Array[float], q: float) -> float:
	if frames.is_empty():
		return 0.0
	var ordered := frames.duplicate()
	ordered.sort()
	return ordered[clampi(ceili(q * ordered.size()) - 1, 0, ordered.size() - 1)]


## Texte du compteur pour une série de durées d'image (s) — séparé pour être testable.
static func summary(frames: Array[float], scene_ms: float, draw_ms: float) -> String:
	var tot: float = 0.0
	var worst: float = 0.0
	var slow: int = 0
	for v: float in frames:
		tot += v
		worst = maxf(worst, v)
		if v > 1.0 / 40.0:
			slow += 1
	var avg: float = tot / maxf(1.0, float(frames.size()))
	return "%d i/s · %.0f ms · p95 %.0f · p99 %.0f · pire %.0f ms · saccades %d\nscène %.0f · rendu %.0f ms (max)\ndessins %d · objets %d · triangles %d k · vram %d Mo · nœuds %d" % [
		roundi(1.0 / maxf(avg, 0.0001)), avg * 1000.0, percentile(frames, 0.95) * 1000.0, percentile(frames, 0.99) * 1000.0, worst * 1000.0, slow, scene_ms, draw_ms,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))]
