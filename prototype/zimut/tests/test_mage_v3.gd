extends SceneTree
## Vérifie les images réellement importées et les deux lecteurs du Mage V3.
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node_or_null("GameSettings")
	if settings != null:
		settings.set("hero_3d_direct", false)
	var script: GDScript = load("res://scripts/EntityView.gd")
	var actor = script.new()
	root.add_child(actor)
	actor.setup({"team":"player", "entity_type":"Player", "classe":"Mage", "uid":7,
		"current_pv":100, "max_pv":100, "facing":Vector2i.DOWN})
	var iso = load("res://scripts/adventure_iso/MageSprite.gd").new()
	root.add_child(iso)
	if not actor.uses_mage_sheet() or not iso.setup(2.0, PI / 4.0, 0.26):
		print("ÉCHEC chargement des planches du Mage")
		quit(1)
		return
	iso.move_path(3)
	check(iso._role == "run", "course dès trois cases")
	iso.move_path(0)
	check(iso._role == "idle", "retour au repos")
	var idle_frame: Rect2 = iso.region_rect
	iso._process(iso._period * 0.62)
	check(iso._elapsed == 0.0 and iso.region_rect == idle_frame, "repos ISO fixe")
	iso.play_role("hit")
	iso._process(iso._period * 0.5)
	check(iso._elapsed > 0.0, "réaction animée")
	iso._process(iso._period)
	check(iso._role == "idle" and iso.region_rect == idle_frame, "retour à la même pose")
	var covered := {}
	for role in ["idle", "walk", "run", "attack", "cast", "hit", "victory", "dead"]:
		var duration: float = iso.play_role(role)
		check(duration > 0.0, role)
		for side in ["front", "back"]:
			iso.rotation.y = 0.0 if side == "front" else PI
			var frames: Array = actor._sq[role][side]
			for i in frames.size():
				var tex: AtlasTexture = frames[i]
				iso._elapsed = (i + 0.1) / frames.size() * duration
				iso._draw_frame()
				check(iso.texture == tex.atlas and iso.region_rect == tex.region, role + " " + side)
				check(Rect2(Vector2.ZERO, tex.atlas.get_size()).encloses(tex.region), "rectangle hors planche")
				covered[[side, tex.region.position]] = true
			if role in ["attack", "cast"]:
				var key: int = actor._sq[role]["key"]
				var tip: Vector2 = actor._sq_tip_of(actor._sq[role], side, key)
				check(key < frames.size() and Rect2(Vector2.ZERO, frames[key].get_size()).has_point(tip), "cristal " + role)
				check(is_equal_approx(iso.release_delay(), key * duration / frames.size()), "départ synchronisé " + role)
				iso._elapsed = iso.release_delay() + 0.001
				iso._draw_frame()
				var origin: Vector3 = iso.crystal(Vector3.INF)
				var right := Vector3.RIGHT.rotated(Vector3.UP, PI / 4.0)
				var px: Vector2 = Vector2(origin.dot(right) * (-1 if iso.flip_h else 1), -origin.y) / iso.pixel_size
				px += iso.region_rect.size * 0.5 + Vector2(0, iso.offset.y)
				check(px.distance_to(tip) < 0.1, "départ au cristal " + role + " " + side)
	check(covered.size() == 64, "64 dessins")
	actor._moving = true
	actor._face_step(Vector2(-1, 1))
	actor._run_path = true
	check(actor._seq_tex() == actor._sq.run.front[0] and not actor.sprite.flip_h, "course de face")
	actor._face_step(Vector2(1, -1))
	actor._run_path = false
	check(actor._seq_tex() == actor._sq.walk.back[0] and not actor.sprite.flip_h, "marche de dos")
	actor._moving = false
	actor.play_pose("victory", 0.6)
	check(actor._seq_tex() == actor._sq.victory.front[0], "victoire")
	actor._dead_t = actor.start_dead_anim() + 1.0
	check(actor._seq_tex() == actor._sq.dead.front.back(), "pose finale maintenue")
	actor.free()
	iso.free()
	print("Mage V3 — %d dessins, %d erreur(s)" % [covered.size(), failures])
	quit(1 if failures else 0)
