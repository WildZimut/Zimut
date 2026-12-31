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
	await create_timer(0.39).timeout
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
	var rock: ArrayMesh = accents.pose(accents.Motif.EARTH, 6)
	var shards: ArrayMesh = accents.pose(accents.Motif.EARTH, 15)
	check(rock.surface_get_array_len(0) > shards.surface_get_array_len(0) and rock.get_aabb().end.y > 1.0, "la roche émerge puis se résorbe")
	var sweep: ArrayMesh = accents.pose(accents.Motif.SHADOW, 5)
	var close: ArrayMesh = accents.pose(accents.Motif.SHADOW, 10)
	check(close.get_aabb().size.x < sweep.get_aabb().size.x, "les lames d'ombre se rapprochent")
	var clear_axis := true
	for frame in range(accents.FRAMES):
		var blades: PackedVector3Array = accents.pose(accents.Motif.SHADOW, frame).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vtx: Vector3 in blades:
			clear_axis = clear_axis and absf(vtx.x) > 0.35
	check(clear_axis, "les lames d'ombre encadrent la cible")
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
	var flame: ArrayMesh = accents.pose(accents.Motif.FIRE, 5)
	var embers: ArrayMesh = accents.pose(accents.Motif.FIRE, 9)
	var discharge: ArrayMesh = accents.pose(accents.Motif.STORM, 5)
	check(embers.get_aabb().position.y > flame.get_aabb().position.y + 0.4, "les flammes quittent le sol")
	check(discharge.get_aabb().position.y < -0.5 and discharge.get_aabb().size.x > flame.get_aabb().size.x, "fourches de foudre au sol")
	var torso_clear := true
	for element: int in [accents.Motif.FIRE, accents.Motif.STORM]:
		for frame in range(accents.FRAMES):
			var vertices: PackedVector3Array = accents.pose(element, frame).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				if vertex.y > 0.55 and absf(vertex.x) < 0.25:
					torso_clear = false
	check(torso_clear, "le feu et la foudre dégagent le buste")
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
	await _check_impacts(v, world)
	var target := Vector2(150, 40)
	var ground := Vector3(3, 0, 5)
	var mage := {"team":"player", "entity_type":"Player", "classe":"Mage"}
	for spell: String in ["Trait de glace", "Foudre", "Explosion"]:
		var profile := SpellFx.cast_profile(mage, spell, "attack", "mag")
		var mote := SpellFx.CastMote.new()
		mote.sample(profile, 0, 0.4)
		check(mote.offset.is_finite() and mote.tint.a > 0.1 and mote.size > 0.0, "préparation " + spell)
	var valid := true
	for element: int in accents.ELEMENTS:
		for frame in range(accents.TOTAL):
			var mesh: ArrayMesh = accents.sequence(element, frame)
			valid = valid and mesh == accents.sequence(element, frame) and mesh.get_surface_count() == 1
			valid = valid and mesh.surface_get_array_len(0) <= 750 and mesh.get_aabb().is_finite()
			if frame >= accents.FRAMES:
				for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					valid = valid and (point.y < 0.55 or absf(point.x) > 0.25)
	check(valid, "six fins d'effets réutilisées, axe du buste dégagé")
	var speed := Engine.time_scale
	Engine.time_scale = 3.0
	accents.play_2d(v, target, accents.Motif.STORM, 60.0)
	accents.play_iso(world, ground, accents.Motif.STORM)
	await create_timer(0.39, true, false, true).timeout
	check(v.has_node("SpellAccent") and world.has_node("SpellAccent"), "foudre encore visible à vitesse triple")
	await create_timer(0.37, true, false, true).timeout
	Engine.time_scale = speed
	check(not v.has_node("SpellAccent") and not world.has_node("SpellAccent"), "extinction de la foudre")
	check(SpellFx.is_fighter({"team":"player"}) and SpellFx.is_fighter({"team":"enemy","boss":true}), "K.O. des combattants")
	for excluded: Dictionary in [{}, {"mech":"trap"}, {"terrain":true}, {"beacon":true}, {"entity_type":"Summon"}]:
		check(not SpellFx.is_fighter(excluded), "pas de K.O. des mécanismes ou invocations")
	var ko_flat := SpellFx.knockout_2d(v, target, "ice")
	var ko_iso := SpellFx.knockout_iso(world, ground, "ice")
	check(ko_flat.position + ko_flat.pivot_offset == target and ko_flat.mouse_filter == Control.MOUSE_FILTER_IGNORE, "K.O. centré sans interception tactile")
	check(ko_iso.position == ground and ko_iso.fixed_size and ko_iso.text == ko_flat.text, "K.O. ISO au même point de chute")
	await create_timer(0.35, true, false, true).timeout
	check(ko_flat.modulate.is_equal_approx(ko_iso.modulate) and ko_iso.modulate.is_equal_approx(SpellFx.impact_accent("ice", false)), "teinte du coup décisif partagée")
	await create_timer(0.95, true, false, true).timeout
	check(not is_instance_valid(ko_flat) and not is_instance_valid(ko_iso), "fin des deux K.O.")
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
	# Caméra inclinée pour contrôler la projection réelle, y compris les tirs
	# venant de la droite. On teste les nœuds créés par les lecteurs du jeu.
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.0
	root.add_child(cam)
	cam.position = Vector3(6, 8, 10)
	cam.look_at(Vector3.ZERO)
	cam.make_current()
	await process_frame
	for side: int in [-1, 1]:
		var aim := Vector2(192, 180)
		var hit := aim + Vector2.UP * 31.0
		var point := Vector3.UP
		var origin := point - cam.global_basis.x * (2.0 * side)
		v.play("slash", hit - Vector2.RIGHT * (120 * side), aim, [aim], Color.WHITE, Color.WHITE)
		world.play("slash", origin, Vector3.ZERO, [Vector3.ZERO], Color.WHITE, Color.WHITE)
		for frame in range(90):
			await process_frame
			if v.has_node("SpellAccent") and world.has_node("SpellAccent"):
				break
		var cut2 := v.get_node_or_null("SpellAccent") as MeshInstance2D
		var cut3 := world.get_node_or_null("SpellAccent") as MeshInstance3D
		check(cut2 != null and cut2.position == hit and cut2.transform.x.normalized().dot(Vector2.RIGHT * side) > 0.99, "tranchant tactique orienté %d" % side)
		check(cut3 != null and cut3.position == point and cut3.global_basis.x.dot(cam.global_basis.x * side) > 0.99, "tranchant ISO orienté %d" % side)
		await create_timer(0.52).timeout
		check(not is_instance_valid(cut2) and not is_instance_valid(cut3), "fin du tranchant")
	var start2 := Vector2(320, 100)
	var end2 := Vector2(80, 100)
	var start3 := cam.global_basis.x * 4.0
	var end3 := Vector3.ZERO
	v._arrow_flight(start2, end2, true)
	world._arrow(start3, end3, 0.0, true)
	for frame in range(90):
		await process_frame
		if v.has_node("SpellAccent") and world.has_node("SpellAccent"):
			break
	var shaft2 := v.get_node_or_null("SpellAccent") as MeshInstance2D
	var shaft3 := world.get_node_or_null("SpellAccent") as MeshInstance3D
	var lift: float = iso.arrow_flight_lift(4.0)
	var slope := (Vector2.LEFT * 4.0 + Vector2.DOWN * PI * lift).normalized()
	var tip := cam.unproject_position(end3) - cam.unproject_position(start3 + Vector3.UP * PI * lift)
	var axis := (cam.global_basis.x * tip.x - cam.global_basis.y * tip.y).normalized()
	check(shaft2 != null and shaft2.position == end2 and shaft2.transform.x.normalized().dot(slope) > 0.99, "flèche tactique dans le sens de la descente")
	check(shaft3 != null and shaft3.position == end3 and shaft3.global_basis.x.dot(axis) > 0.99, "flèche ISO dans le sens de la descente")
	await create_timer(0.36, true, false, true).timeout
	check(is_instance_valid(shaft2) and is_instance_valid(shaft3), "rémanence de la décoche sur les deux plateaux")
	await create_timer(0.24, true, false, true).timeout
	check(not is_instance_valid(shaft2) and not is_instance_valid(shaft3), "fin des éclats de flèche")
	cam.queue_free()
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

func _check_impacts(flat: Node, iso_view: Node) -> void:
	var previous_speed := Engine.time_scale
	Engine.time_scale = 3.0
	for crit in [false, true]:
		var start2 := flat.get_child_count()
		var start3 := iso_view.get_child_count()
		flat.impact_mark(Vector2.ZERO, "fire", crit)
		iso_view.impact_elem(Vector3.ZERO, "fire", crit)
		if flat.get_child_count() < start2 + 2 or iso_view.get_child_count() < start3 + 3:
			check(false, "marque et anneau présents sur les deux plateaux")
			continue
		var mark := flat.get_child(start2) as Sprite2D
		var depth := iso_view.get_child(start3) as MeshInstance3D
		var ring := flat.get_child(start2 + 1)
		var wave := iso_view.get_child(start3 + 2)
		await create_timer(0.26 if not crit else 0.34, true, false, true).timeout
		var alive := is_instance_valid(mark) and is_instance_valid(depth)
		check(alive and is_instance_valid(ring) and is_instance_valid(wave), "onde et marque encore visibles à vitesse triple")
		if alive:
			var tint: Color = (depth.material_override as ShaderMaterial).get_shader_parameter("tint")
			check(mark.modulate.a > 0.2 and absf(mark.modulate.a - tint.a) < 0.08, "fondu synchronisé des deux vues")
		await create_timer(0.35, true, false, true).timeout
		check(not is_instance_valid(mark) and not is_instance_valid(depth) and not is_instance_valid(ring) and not is_instance_valid(wave), "fin des impacts sans résidu")
	Engine.time_scale = previous_speed
