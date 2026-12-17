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
	var iso = load("res://scripts/adventure_iso/CombatSprite.gd").new()
	root.add_child(iso)
	if not actor.uses_combat_sheet() or not iso.setup(2.0, PI / 4.0, 0.26, "res://assets/sprites/players/mage"):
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
	await _casts(actor, iso)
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
				var origin: Vector3 = iso.weapon_tip(Vector3.INF)
				var right := Vector3.RIGHT.rotated(Vector3.UP, PI / 4.0)
				var px: Vector2 = Vector2(origin.dot(right) * (-1 if iso.flip_h else 1), -origin.y) / iso.pixel_size
				px += iso.region_rect.size * 0.5 + Vector2(0, iso.offset.y)
				check(px.distance_to(tip) < 0.1, "départ au cristal " + role + " " + side)
	check(covered.size() == 64, "64 dessins")
	actor._walk_t0 = actor._t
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


## Rejoue l'événement de GameManager, y compris au contact (ranged = false).
func _casts(actor: Node, iso: Node) -> void:
	var tactical = load("res://scripts/GridManager.gd").new()
	root.add_child(tactical)
	tactical.game_manager = root.get_node("GameManager")
	tactical._fx_layer = Node2D.new()
	tactical.add_child(tactical._fx_layer)
	tactical._make_glow_texture()
	tactical.vfx = load("res://scripts/SpellVfx2D.gd").new()
	tactical.add_child(tactical.vfx)
	tactical.views[7] = actor
	var grid = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	root.add_child(grid)
	grid.set_process(false)
	grid.vfx = load("res://scripts/adventure_iso/IsoSpellVfx.gd").new()
	grid.add_child(grid.vfx)
	var unit := Node3D.new()
	grid.add_child(unit)
	grid.views[7] = unit
	iso.name = "Body"
	iso.reparent(unit)
	var caster := {"uid":7, "team":"player", "entity_type":"Player", "classe":"Mage"}
	tactical.cell_nodes = [[null, null, null, null, null, null]]
	for spell in ["Éclair", "Étincelle", "Boule de feu"]:
		var near: bool = spell == "Étincelle"
		var cell := Vector2i(1 if near else 5, 0)
		var event := {"caster":caster, "kind":"attack", "dtype":"mag", "from":Vector2i.ZERO,
			"to":cell, "cells":[cell], "ranged":not near, "spell":spell}
		tactical._play_cast(event)
		grid._play_cast(event)
		await create_timer(0.18).timeout
		check(tactical.vfx.get_child_count() >= 2 and grid.vfx.get_child_count() >= 2, spell + " préparation")
		var lift: bool = spell != "Boule de feu"
		check((actor.cast_lift > 0) == lift and (iso.position.y > 0) == lift, spell + " élévation")
		check(unit.position == Vector3.ZERO and actor.position == Vector2.ZERO, spell + " ancrage")
		if lift:
			await create_timer(0.32).timeout
			check(actor.cast_lift > 0 and iso.position.y > 0, spell + " maintien pendant le tir")
		await create_timer(1.55).timeout
		check(is_zero_approx(actor.cast_lift) and is_zero_approx(iso.position.y), spell + " retour au sol")
		check(iso._role == "idle" and actor._sq_act == "", spell + " retour au repos")
		check(grid.vfx.get_child_count() == 0 and tactical.vfx.get_child_count() == 0, spell + " nettoyage")
	iso.reparent(root)
	grid.free()
	tactical.free()
