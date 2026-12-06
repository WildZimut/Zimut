extends SceneTree
## Captures du combat « sur la carte » (mode Iso) :
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --resolution 1920x864 --path . -s tests/shot_iso_combat.gd -- <dossier>
## Produit : carte (sol peint), plateau au début du combat, sort visé sur un ennemi, combat en cours (mode auto), fin.
func _init() -> void:
	_boot.call_deferred()


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("capture : ", path)


func _boot() -> void:
	create_timer(480.0).timeout.connect(func() -> void: print("délai dépassé"); quit(2))
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "CaptureIsoCombat")
	pm.rebuild_team(data, ["Sylvain", "Chasseur", "Tank"])
	data["campaign_mode"] = "adventure"
	pm.adventure_state(data)
	pm.write_save(4, data)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await create_timer(2.0).timeout
	sc._close_modal()
	await create_timer(0.4).timeout
	_shot(out + "/combat_0_carte.png")
	# Le groupe le plus proche du départ.
	var mobs: Array = sc.manager.mobs()
	var best: Dictionary = {}
	var bd: float = 1e9
	for g: Dictionary in mobs:
		var d: float = (sc._mob_nodes[int(g["id"])] as Node3D).position.distance_to(sc.explorer.position)
		if d < bd:
			bd = d
			best = g
	sc._start_mob_combat(best)
	await create_timer(0.6).timeout
	_shot(out + "/combat_1_grille.png")
	await create_timer(3.0).timeout
	var cs: Node = current_scene
	print("scène : ", cs.name, " ", cs.scene_file_path)
	_shot(out + "/combat_2_debut.png")
	if cs.has_method("placement_ready"):
		# phase de placement : on déplace le premier héros sur une case proposée, capture, puis « Prêt »
		if not (cs._starts as Dictionary).is_empty():
			var sc0: Vector2i = (cs._starts as Dictionary).keys()[0]
			cs._on_cell(sc0.x, sc0.y)
			await create_timer(0.6).timeout
			_shot(out + "/combat_2a_placement.png")
		cs.placement_ready()
		await create_timer(1.0).timeout
	# zone préparée par un monstre (règles dynamiques) sur un héros
	if not gm.enemies.is_empty() and not gm.players.is_empty():
		gm.prepare_danger(gm.enemies[0], gm.pos_of(gm.players[0]))
		await create_timer(0.8).timeout
		_shot(out + "/combat_2b_zone.png")
		gm.dangers = []
		gm.state_changed.emit()
	# Tour du joueur : sort visé sur l'ennemi le plus proche.
	var t0: int = Time.get_ticks_msec()
	while not gm.can_player_act() and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	if gm.can_player_act():
		var e: Dictionary = gm.active_entity
		for sp: Dictionary in e.get("spells", []):
			if gm.can_afford(e, sp):
				gm.handle_spell_selected(sp)
				break
		var foe: Dictionary = {}
		var fd: int = 999
		for en: Dictionary in gm.enemies:
			if gm.is_alive(en):
				var dd: int = Combat.manhattan(gm.pos_of(e), gm.pos_of(en))
				if dd < fd:
					fd = dd
					foe = en
		var gv: Node = cs.get_node("GridManager")
		if not foe.is_empty():
			gv._set_hover(gm.pos_of(foe))
		await create_timer(0.6).timeout
		_shot(out + "/combat_3_vise.png")
		if not foe.is_empty():
			gm.handle_cell_selected(int(foe["x"]), int(foe["y"]))
		await create_timer(1.2).timeout
		_shot(out + "/combat_4_impact.png")
	gm.set_auto(true)
	await create_timer(14.0).timeout
	_shot(out + "/combat_5_milieu.png")
	t0 = Time.get_ticks_msec()
	while not gm.game_over and Time.get_ticks_msec() - t0 < 360000:
		await create_timer(0.5).timeout
	await create_timer(3.0).timeout
	_shot(out + "/combat_6_fin.png")
	print("fin : game_over=", gm.game_over, " victoire=", gm.victory)
	pm.delete_save(4)
	quit(0)
