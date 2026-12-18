extends SceneTree
## Tests sans sauvegarde. La précision de la visée reste indépendante du bonus de dos.
var errors := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("ÉCHEC ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("GameSettings")
	var saved: bool = settings.spell_camera
	var quality: int = settings.graphics_quality
	settings.graphics_quality = 2
	var gm := root.get_node("GameManager")
	var grid = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	root.add_child(grid)
	grid.game_manager = gm
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(14, 14, 14)
	cam.size = 21.0
	grid.add_child(cam)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	grid.set_camera(cam)
	var original := cam.transform
	settings.spell_camera = false
	grid.cam_action(Vector3(5, 0, 4), 0.9)
	grid.cam_punch()
	grid._shake(0.25, 0.3)
	check(grid._cam_tw == null and grid._punch == null and grid._shake_tw == null, "ISO fixe")
	var tactical = load("res://scripts/GridManager.gd").new()
	root.add_child(tactical)
	var cam2 := Camera2D.new()
	tactical.add_child(cam2)
	cam2.make_current()
	tactical._shake(9.0)
	tactical._frame_spell(Vector2(15, 30), true)
	check(tactical._cinema == null and tactical._shake_amp == 0.0, "Tactique fixe")
	settings.spell_camera = true
	tactical._frame_spell(Vector2(15, 30), true)
	tactical._shake(9.0)
	check(tactical._cinema != null and tactical._shake_amp > 0.0, "Tactique animée")
	grid.cam_action(Vector3(5, 0, 4), 0.9)
	grid._shake(0.25, 0.3)
	check(grid._cam_away and grid._shake_tw != null, "ISO animée")
	await create_timer(0.09).timeout
	settings.spell_camera = false
	settings.settings_changed.emit()
	tactical._on_settings_changed()
	check(cam.transform == original and cam.size == 21.0 and cam.h_offset == 0 and cam.v_offset == 0, "arrêt en plein sort")
	check(cam2.zoom == Vector2.ONE and cam2.position == Vector2.ZERO and cam2.offset == Vector2.ZERO, "retour Tactique")
	tactical.free()

	var unit := {"uid": 12, "team": "player", "entity_type": "Player", "classe": "Mage", "x": 4, "y": 4, "facing": Vector2i.LEFT}
	var actor := Node3D.new()
	actor.set_meta("entity", unit)
	grid.add_child(actor)
	var sheet = load("res://scripts/adventure_iso/CombatSprite.gd").new()
	sheet.name = "Body"
	actor.add_child(sheet)
	check(sheet.setup(2.0, PI * 0.25, 0.21, "res://assets/sprites/players/mage"), "planche du Mage")
	sheet.scale.y = 1.10
	grid.views[12] = actor
	for flip in [false, true]:
		grid.flip_x = flip
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i(1, -3), Vector2i(2, 1)]:
			var start := Vector2i(4, 4)
			var to := start + dir
			gm._aim_at(unit, to)
			grid._sync_facing()
			sheet.play_role("cast")
			sheet._process(0.8)
			gm._aim_at(unit, start)
			grid._sync_facing()
			var expected: Vector3 = (grid.cell_world(to) - grid.cell_world(start)).normalized()
			check(sheet._role == "idle" and sheet.basis.z.normalized().is_equal_approx(expected), "visée au repos " + str(dir))
			check(unit.facing == (Vector2i.UP if dir.y == -3 else Vector2i(signi(dir.x), 0)), "règle du dos")
	unit.erase("aim_dir")
	unit.facing = Vector2i.DOWN
	grid._sync_facing()
	check(sheet.basis.z.normalized().is_equal_approx(Vector3.BACK), "pivot prioritaire")
	# Le sort complet en restant sur le même cadre, y compris les FX de l'arme.
	var effects = load("res://scripts/adventure_iso/IsoSpellVfx.gd").new()
	effects.view = grid
	grid.vfx = effects
	grid.add_child(effects)
	grid.flip_x = false
	actor.position = grid.cell_world(Vector2i(4, 4))
	var target := Vector2i(2, 3)
	gm._aim_at(unit, target)
	await grid._play_cast({"caster":unit, "spell":"Boule de feu", "kind":"attack",
		"dtype":"mag", "to":target, "ranged":true, "cells":[target]})
	grid._sync_facing()
	await create_timer(0.7).timeout
	var final_dir: Vector3 = (grid.cell_world(target) - actor.position).normalized()
	check(sheet._role == "idle" and sheet.basis.z.normalized().is_equal_approx(final_dir), "de dos après Boule de feu")
	check(cam.transform == original and cam.size == 21.0 and cam.h_offset == 0 and cam.v_offset == 0, "caméra fixe après sort")
	check(not effects.has_node("SillageArme"), "fin des traînées")
	grid._flash(actor)
	await create_timer(0.28).timeout
	check(is_equal_approx(sheet.scale.y, 1.10), "hauteur après impact")
	grid.free()

	var explorer = load("res://scripts/adventure_iso/AdvIsoExplorer.gd").new()
	explorer.zone_id = "foret_sylve"
	explorer.terrain = {"obstacles":{}, "bridge_clear":{}}
	explorer._build_weather()
	check(explorer.get_node("Meteo").multimesh.instance_count == 128, "météo groupée")
	explorer.position = Vector3.ZERO
	for i in 12:
		explorer._remember_step()
		explorer.position.x += 0.2
	check(absf(explorer.companion_point().x - 0.85) < 0.01, "compagnon derrière le héros")
	explorer.stop()
	check(explorer._drive == Vector2.ZERO and explorer._lead == Vector3.ZERO, "arrêt du héros et de la caméra")
	explorer.free()
	settings.spell_camera = saved
	settings.graphics_quality = quality
	print("Gestes et caméras — %d erreur(s)" % errors)
	quit(1 if errors else 0)
