extends SceneTree
var fails := 0
func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ")+message)
	if not ok: fails+=1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	# Force a deterministic quality level, regardless of the host GPU / saved settings.
	var settings := root.get_node("GameSettings")
	var previous_quality: int = int(settings.get("graphics_quality"))
	settings.set("graphics_quality", 2)
	var v := SpellVfx2D.new()
	root.add_child(v)
	check(is_equal_approx(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(1,0)),0.16),"short shot lower bound")
	check(is_equal_approx(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(10000,0)),0.32),"long shot upper bound")
	check(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(280,0))>0.16,"travel duration follows distance")
	check(SpellVfx2D.supports("arrow"),"arrow texture")
	# The shared ISO-style arrow now uses an illustrated trail, rather than a Line2D.
	check(is_equal_approx(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(180,0)),IsoSpellVfx.arrow_flight_duration(3.0)),"shared projectile duration")
	v._arrow_flight(Vector2.ZERO,Vector2(100,0),true)
	var arrow: Sprite2D = null
	var trail: Sprite2D = null
	for child: Node in v.get_children():
		if child is Sprite2D:
			if child.texture == SpellVfx2D.tex("fleche"):
				arrow = child
			elif child.texture == SpellVfx2D.tex("trainee"):
				trail = child
	check(is_instance_valid(arrow) and is_instance_valid(trail),"illustrated arrow and directional trail added")
	# SceneTree timers run before tweens. Observe a processed tween frame rather
	# than assuming that a fixed timer has already moved the projectile.
	var followed := false
	for frame in range(60):
		await process_frame
		if not is_instance_valid(arrow) or not is_instance_valid(trail):
			break
		if trail.visible and trail.position.x < arrow.position.x:
			followed = true
			break
	check(followed,"trail follows behind the moving arrow")
	await create_timer(0.35).timeout
	check(not is_instance_valid(arrow) and not is_instance_valid(trail),"arrow and trail cleaned up")
	# The impact dust is deliberately longer-lived than the flight itself.
	await create_timer(0.25).timeout
	check(v.get_child_count()==0,"direct arrow impact cleaned up")
	# Economy mode still animates the projectile but avoids the additional trail sprite.
	settings.set("graphics_quality", 1)
	v._arrow_flight(Vector2.ZERO,Vector2(100,0),true)
	check(v.get_child_count()==1 and v.get_child(0) is Sprite2D,"economy mode keeps the arrow without a trail")
	await create_timer(0.6).timeout
	check(v.get_child_count()==0,"economy arrow impact cleaned up")
	settings.set("graphics_quality", 2)
	await v.play("arrow",Vector2(0,0),Vector2(150,0),[Vector2(150,0)],Color.WHITE,Color.WHITE)
	await create_timer(0.65).timeout
	check(v.get_child_count()==0,"single arrow impact cleaned up")
	await v.play("volley",Vector2.ZERO,Vector2(150,0),[Vector2(100,0),Vector2(150,0),Vector2(200,0)],Color.WHITE,Color.WHITE)
	await create_timer(0.7).timeout
	check(v.get_child_count()==0,"volley cleaned up")
	settings.set("graphics_quality", previous_quality)
	v.queue_free()
	await process_frame
	print("Failures: ",fails)
	quit(1 if fails else 0)
