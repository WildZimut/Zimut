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
	# Charger les lecteurs après l'initialisation des autoloads du combat (Sfx).
	var tactical: GDScript = load("res://scripts/SpellVfx2D.gd")
	var iso: GDScript = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	var v: Node2D = tactical.new()
	root.add_child(v)
	check(is_equal_approx(tactical.arrow_duration(Vector2.ZERO,Vector2(1,0)),0.16),"short shot lower bound")
	check(is_equal_approx(tactical.arrow_duration(Vector2.ZERO,Vector2(10000,0)),0.32),"long shot upper bound")
	check(tactical.arrow_duration(Vector2.ZERO,Vector2(280,0))>0.16,"travel duration follows distance")
	check(tactical.supports("arrow"),"arrow texture")
	# The shared ISO-style arrow now uses an illustrated trail, rather than a Line2D.
	check(is_equal_approx(tactical.arrow_duration(Vector2.ZERO,Vector2(180,0)),iso.arrow_flight_duration(3.0)),"shared projectile duration")
	v._arrow_flight(Vector2.ZERO,Vector2(100,0),true)
	var arrow: Sprite2D = null
	var trail: Sprite2D = null
	for child: Node in v.get_children():
		if child is Sprite2D:
			if child.texture == tactical.tex("fleche"):
				arrow = child
			elif child.texture == tactical.tex("trainee"):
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
	var accents: GDScript = load("res://scripts/SpellAccents.gd")
	var frost: ArrayMesh = accents.pose(accents.Motif.FROST, 5)
	var light: ArrayMesh = accents.pose(accents.Motif.LIGHT, 5)
	var later: ArrayMesh = accents.pose(accents.Motif.LIGHT, 11)
	check(frost.get_aabb().size.x > light.get_aabb().size.x and frost.get_aabb().position.y < -0.3, "gel étalé au sol")
	check(later.get_aabb().end.y > light.get_aabb().end.y, "la lumière remonte vers les épaules")
	var clear_center := true
	for frame in range(accents.FRAMES):
		var points: PackedVector3Array = accents.pose(accents.Motif.LIGHT, frame).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in points:
			clear_center = clear_center and absf(point.x) > 0.30
	check(clear_center, "axe du personnage dégagé pendant les soins")
	var bounded := true
	for motif: int in accents.Motif.values():
		for frame in range(accents.FRAMES):
			var mesh: ArrayMesh = accents.pose(motif, frame)
			bounded = bounded and mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) <= 750
			bounded = bounded and mesh.get_aabb().is_finite() and mesh.get_aabb().size.length() > 0
			bounded = bounded and mesh == accents.pose(motif, frame)
	check(bounded, "14 motifs animés, maillages bornés et réutilisés")
	var world: Node3D = iso.new()
	root.add_child(world)
	var target := Vector2(150, 40)
	var ground := Vector3(3, 0, 5)
	v.play("ice", Vector2.ZERO, target, [target, Vector2.ZERO], Color.WHITE, Color.WHITE)
	world.play("ice", Vector3.ZERO, ground, [ground, Vector3.ZERO], Color.WHITE, Color.WHITE)
	await process_frame
	await process_frame
	var a := v.get_node_or_null("SpellAccent") as MeshInstance2D
	var b := world.get_node_or_null("SpellAccent") as MeshInstance3D
	check(a != null and b != null and a.position == target and b.position == ground,
		"glace sur la cible principale des deux plateaux")
	check(a != null and b != null and a.mesh != null and a.mesh == b.mesh,
		"même pose sur les deux plateaux pour une zone de deux cases")
	await create_timer(0.78).timeout
	check(not is_instance_valid(a) and not is_instance_valid(b), "les deux accents se libèrent")
	for style in ["bubble", "wave", "poison", "tornado", "glyph"]:
		v.play(style, Vector2.ZERO, target, [target, Vector2.ZERO], Color.WHITE, Color.WHITE)
		world.play(style, Vector3.ZERO, ground, [ground, Vector3.ZERO], Color.WHITE, Color.WHITE)
		await process_frame
		if style == "wave":
			check(not v.has_node("SpellAccent") and not world.has_node("SpellAccent"), "pas de gerbe avant l'impact")
			await create_timer(0.46).timeout
		var flat := v.get_node_or_null("SpellAccent") as MeshInstance2D
		var depth := world.get_node_or_null("SpellAccent") as MeshInstance3D
		check(flat != null and depth != null and flat.position == target and depth.position == ground,
			"cible principale sur les deux plateaux : " + style)
		await create_timer(1.05).timeout
		check(not is_instance_valid(flat) and not is_instance_valid(depth), "fin de l'effet : " + style)
	settings.set("graphics_quality", 1)
	accents.play_2d(v, target, accents.Motif.LIGHT, 60.0)
	accents.play_iso(world, ground, accents.Motif.LIGHT)
	check(not v.has_node("SpellAccent") and not world.has_node("SpellAccent"), "pas de surcoût en Économie")
	world.queue_free()
	settings.set("graphics_quality", previous_quality)
	v.queue_free()
	await process_frame
	print("Failures: ",fails)
	quit(1 if fails else 0)
