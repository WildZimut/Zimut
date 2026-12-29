extends SceneTree
## Combat « sur la carte » (mode Iso, façon Wakfu) : lancement depuis la carte sans écran d'équipe, plateau tiré
## de la carte (obstacles, région connexe), placement des équipes, vue 3D branchée sur GameManager / UIManager /
## TurnManager, combat complet en mode auto jusqu'à la victoire ou la défaite, résultat enregistré.
##   godot --headless --path . -s tests/test_iso_combat.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(420.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var AM: GDScript = load("res://scripts/AdventureMobs.gd")
	var IC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	var AI: GDScript = load("res://scripts/adventure_iso/AdventureIso.gd")
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")

	root.get_node("GameSettings").set("hero_3d_direct", false)
	var d: Dictionary = pm.new_game(4, "IsoCombatTest")
	# Le jeu démarre en solo. Pour tester la répartition des trois héros,
	# recruter les compagnons après le déblocage du troisième emplacement.
	var unlock: GDScript = load("res://scripts/HeroUnlock.gd")
	ck(unlock.pick_initial(d, ["Sylvain"]), "choix du héros initial")
	ck(unlock.team_capacity(d) == 1 and d.team.size() == 1, "départ avec un seul héros")
	d.player.level = unlock.THIRD_SLOT_LEVEL
	d.player.xp = pm.xp_for_level(d.player.level)
	for role in ["Chasseur", "Tank"]:
		ck(unlock.unlock(d, role), "recrutement " + role)
	pm.rebuild_team(d, ["Sylvain", "Chasseur", "Tank"])
	d["campaign_mode"] = "adventure"
	pm.adventure_state(d)
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4

	# Équipe préparée sans l'écran d'équipe.
	var team: Array = AI.combat_team()
	ck(team.size() == 3, "équipe de combat préparée depuis la partie (%d héros)" % team.size())
	ck(team.size() > 0 and String(team[0].get("classe", "")) == "Sylvain" and int(team[0].get("max_pv", 0)) > 0, "fiche de héros complète (classe, PV)")

	# Lancement depuis la carte : la scène iso prépare la rencontre puis passe à IsoCombat.
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await process_frame
	var mobs: Array = sc.manager.mobs()
	ck(not mobs.is_empty(), "groupes de monstres sur la carte")
	var g: Dictionary = mobs[0]
	sc._go_combat(g)
	ck(not IC.pending.is_empty() and String(IC.pending.get("zone_id", "")) == "foret_sylve", "rencontre transmise au combat (zone, positions)")
	ck(gm.custom_team.size() == 3, "équipe transmise à GameManager")
	var sv: Dictionary = pm.load_save(4)
	ck(String((sv.get("adventure", {}) as Dictionary).get("pending_challenge", "")).begins_with("mob:"), "défi enregistré (mob:…)")
	await process_frame
	await process_frame
	var cs: Node = current_scene
	ck(cs != null and String(cs.scene_file_path) == "res://scenes/IsoCombat.tscn", "scène de combat sur la carte chargée")
	ck(cs != null and String(cs.name) == "Main" and root.get_node_or_null("Main/GridManager") != null, "/root/Main/GridManager présent (règles, HUD et IA le retrouvent)")
	if cs == null or String(cs.scene_file_path) != "res://scenes/IsoCombat.tscn":
		_end(pm)
		return
	await create_timer(0.5).timeout

	# Comparer les réglages sur la même arène, sans réécrire les préférences.
	var cam: Camera3D = cs.camera
	var original_view := cam.transform
	var original_size := cam.size
	cs._frame_combat_camera(0, 0)
	var base_pitch := cam.rotation.x
	cs._frame_combat_camera(5, 0)
	ck(is_equal_approx(rad_to_deg(cam.rotation.x - base_pitch), 5.0), "caméra abaissée de 5°")
	var lower_size := cam.size
	cs._frame_combat_camera(5, 4)
	ck(is_equal_approx(cam.size, lower_size * 1.20), "recul de 20 % après cadrage")
	ck(is_equal_approx(cs.grid_view._cam_home_size, cam.size), "retour de caméra au recul choisi")
	var gs := root.get_node("GameSettings")
	cs._frame_combat_camera(gs.iso_lower_deg, gs.iso_back_step)
	ck(cam.transform.is_equal_approx(original_view) and is_equal_approx(cam.size, original_size), "cadrage initial retrouvé")

	# Plateau tiré de la carte.
	var n: int = int(gm.grid_size)
	ck(n == int(IC.ISO_N) and n > int(gm.GRID_SIZE), "plateau élargi : cadre %d × %d (Tactique : %d)" % [n, n, int(gm.GRID_SIZE)])
	var free_cells: int = 0
	var voids: int = 0
	var blockers: int = 0
	for y: int in range(n):
		for x: int in range(n):
			var oc: String = String(gm.obstacles.get(Vector2i(x, y), ""))
			if oc == "":
				free_cells += 1
			elif oc == "void":
				voids += 1
			else:
				blockers += 1
	ck(free_cells >= 40 and free_cells <= int(IC.MAX_FREE), "plateau : %d cases libres sur %d" % [free_cells, n * n])
	ck(voids > 0, "forme libre (pas un carré) : %d cases hors plateau dans le cadre" % voids)
	print("  info  obstacles inaccessibles sur le plateau : %d" % blockers)
	ck(gm._all_free_connected(), "cases libres toutes reliées")
	var gv: Node = cs.get_node("GridManager")
	ck(gv.get_script() == load("res://scripts/adventure_iso/IsoGridView.gd"), "vue isométrique à la place de GridManager")
	var c55: Vector2i = Vector2i(5, 5)
	ck(gv.world_cell(gv.cell_world(c55)) == c55, "repère case ↔ monde cohérent")
	var tile: Vector3 = gv.cell_world(Vector2i(0, 0))
	var tiled: bool = absf(fposmod(tile.x, 1.5) - 0.75) < 0.01 and absf(fposmod(tile.z, 1.5) - 0.75) < 0.01
	ck(tiled, "cases de combat alignées sur les tuiles du sol")
	# Les obstacles du plateau correspondent à la carte.
	var t: Dictionary = cs.terrain
	var consistent: bool = true
	for y2: int in range(n):
		for x2: int in range(n):
			var c := Vector2i(x2, y2)
			if not gm.obstacles.has(c) and not AW.point_walkable(t, gv.cell_world(c)):
				consistent = false
	ck(consistent, "aucune case jouable sur un arbre, un rocher ou un vide de la carte")

	# Équipes et unités 3D.
	ck(gm.players.size() == 3 and gm.enemies.size() >= 1, "équipes en place (%d héros, %d ennemis)" % [gm.players.size(), gm.enemies.size()])
	var pc := Vector2.ZERO
	var ec := Vector2.ZERO
	for p: Dictionary in gm.players:
		pc += Vector2(gm.pos_of(p))
	for e: Dictionary in gm.enemies:
		ec += Vector2(gm.pos_of(e))
	pc /= float(maxi(1, gm.players.size()))
	ec /= float(maxi(1, gm.enemies.size()))
	print("  info  centres des camps à %.1f cases (placement aléatoire partout)" % pc.distance_to(ec))
	var models := 0
	for p2: Dictionary in gm.players:
		var v: Node3D = gv._view(p2)
		var body := v.get_node_or_null("Body") as AdvIsoActor if v != null else null
		if body != null and body.model_key == p2.classe and is_instance_valid(body._inst) and body.has_method("play_role"):
			models += 1
	ck(models == 3, "modèles ISO des trois classes jouées (%d/3)" % models)
	var zimut: int = 0
	for e2: Dictionary in gm.enemies:
		var ev: Node3D = gv._view(e2)
		var body: Node = ev.get_node_or_null("Body") if ev != null else null
		if body is AdvIsoActor and String((body as AdvIsoActor).model_key) == "Zimut":
			zimut += 1
	ck(zimut == 0, "monstres : leur vrai visuel, jamais Zimut (%d Zimut)" % zimut)
	ck(root.get_node_or_null("Main/UIManager") != null and root.get_node_or_null("Main/TurnManager") != null, "HUD et IA du combat Tactique repris")

	# Règles dynamiques : placement réparti, tacle, zones préparées.
	ck(bool(gm.dynamic_rules), "règles dynamiques actives sur la carte")
	var spread: bool = true
	for i: int in range(gm.players.size()):
		for j: int in range(i + 1, gm.players.size()):
			var a: Vector2i = gm.pos_of(gm.players[i])
			var b: Vector2i = gm.pos_of(gm.players[j])
			spread = spread and maxi(absi(a.x - b.x), absi(a.y - b.y)) >= 2
	ck(spread, "héros répartis sur le plateau (jamais collés)")
	ck(gm.enemies.size() >= 2, "monstres : au moins 2 (un de plus dans les petits groupes) — %d" % gm.enemies.size())
	var hero: Dictionary = gm.players[0]
	var foe: Dictionary = gm.enemies[0]
	gm.prepare_danger(foe, gm.pos_of(hero))
	ck(gm.danger_at(gm.pos_of(hero), "player") and not gm.danger_at(gm.pos_of(hero), "enemy"), "zone préparée : dangereuse pour les héros seulement")
	var pv0: int = int(hero["current_pv"])
	gm._resolve_dangers(foe)
	ck(int(hero["current_pv"]) < pv0 and gm.dangers.is_empty(), "la zone frappe au tour du monstre puis disparaît (%d → %d PV)" % [pv0, int(hero["current_pv"])])
	hero["current_pv"] = pv0

	# Combat complet en mode auto.
	gm.set_auto(true)
	var t0: int = Time.get_ticks_msec()
	while not gm.game_over and Time.get_ticks_msec() - t0 < 330000:
		await create_timer(0.25).timeout
	ck(gm.game_over, "combat terminé (%s, %d tours)" % ["victoire" if gm.victory else "défaite", int(gm.turn_count)])
	var after: Dictionary = pm.load_save(4)
	ck(not (after.get("last_result", {}) as Dictionary).is_empty(), "résultat enregistré dans la partie")
	if gm.victory:
		var left: Array = []
		for gg: Dictionary in AM.groups(after.get("adventure", {}), "foret_sylve"):
			left.append(int(gg.get("id", -1)))
		ck(not left.has(int(g["id"])), "groupe vaincu retiré de la carte")
	ck(String(root.get_node("GameSettings").call("adventure_scene")) == "res://scenes/AdventureIso.tscn", "retour prévu sur la carte iso")
	_end(pm)


func _end(pm: Node) -> void:
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
