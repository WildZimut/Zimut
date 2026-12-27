extends SceneTree
## Passe 03 (03) — Bâtisses visitables : repérables et ouvrables en jeu, cohérentes avec la carte.
##   • panneau « icône + nom » et halo au seuil présents au-dessus de chaque bâtisse visitable ;
##   • toucher la façade/le toit (espace écran) amène au seuil et ouvre la pièce à l'arrivée ;
##   • bouton HUD « Entrer — … » à moins de DOOR_REACH du seuil, et sortie au seuil ;
##   • sprite de la bâtisse cohérent avec son intérieur ;
##   • une seule liste partagée : la carte affiche exactement les seuils posés en jeu.
##   godot --headless --path . -s tests/test_passe03_batisses.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var IT: GDScript = load("res://scripts/adventure_iso/AdvIsoInterior.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var zone: String = "foret_sylve"
	var data: Dictionary = pm.new_game(4, "Passe03Batisses")
	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 4
	pm.adventure_unlock_zone(adv, zone)
	pm.adventure_enter_zone(adv, zone)
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(2.5).timeout
	sc._close_modal()

	var inters: Array = sc._interiors
	check(inters.size() >= 1, "la Sylve a des bâtisses visitables posées (%d)" % inters.size())
	if inters.is_empty():
		print("ÉCHECS : %d" % fails)
		quit(1)
		return

	# ── 1. Panneau + halo au-dessus de chaque bâtisse visitable ────────────────────
	var panels: int = 0
	var halos: int = 0
	for b: Dictionary in inters:
		var cell: Vector3 = b["cell"] as Vector3
		var door: Vector3 = b["door"] as Vector3
		var found_p: bool = false
		var found_h: bool = false
		for ch: Node in (sc.world_root as Node).get_children():
			if ch is Label3D \
					and Vector2((ch as Label3D).position.x, (ch as Label3D).position.z).distance_to(Vector2(cell.x, cell.z)) < 2.0 \
					and (ch as Label3D).position.y > 2.5:
				var lbl := ch as Label3D
				if String(lbl.text).contains(AdvIsoInterior.short_name(String(b["interior"]))) \
						and String(lbl.text).contains(AdvIsoInterior.icone(String(b["interior"]))):
					found_p = true
			if ch is MeshInstance3D \
					and Vector2((ch as MeshInstance3D).position.x, (ch as MeshInstance3D).position.z).distance_to(Vector2(door.x, door.z)) < 0.5:
				found_h = true
		if found_p:
			panels += 1
		if found_h:
			halos += 1
	check(panels == inters.size(), "chaque bâtisse visitable porte son panneau icône + nom (%d/%d)" % [panels, inters.size()])
	check(halos == inters.size(), "chaque seuil porte son halo au sol (%d/%d)" % [halos, inters.size()])

	# ── 2. Toucher la façade / le toit (espace écran) amène au seuil ───────────────
	var touched: int = 0
	var walked: int = 0
	for i: int in range(inters.size()):
		var b: Dictionary = inters[i]
		var cam: Camera3D = sc.get_viewport().get_camera_3d()
		if cam == null:
			break
		var cell: Vector3 = b["cell"] as Vector3
		var door: Vector3 = b["door"] as Vector3
		var roof: Vector3 = Vector3(cell.x, 2.2, cell.z)       # le toit, au-dessus du mur visé
		if cam.is_position_behind(roof):
			continue
		# a) le rectangle écran de la bâtisse (façade, toit, panneau, seuil) vise la bonne bâtisse
		if int(sc._interior_hit(cam.unproject_position(roof))) == i:
			touched += 1
		# b) toucher le seuil (au sol, devant la façade) déclenche le trajet vers lui :
		#    l'ancien test au sol (rayon 2,4 m autour de la case) le ratait — le seuil est à 3 m.
		var door_sp: Vector2 = cam.unproject_position(Vector3(door.x, 0.15, door.z))
		sc._tap_at(door_sp)
		if int(sc._interior_target) == i:
			var dest: Vector3 = (sc.explorer as Node3D).call("destination") as Vector3
			if Vector2(dest.x - door.x, dest.z - door.z).length() < float(AW.CELL) + 0.5:
				walked += 1
			(sc.explorer as Node3D).call("stop")
			sc._interior_target = -1
	check(touched >= 1, "le rectangle écran de la façade vise la bâtisse (%d/%d visibles)" % [touched, inters.size()])
	check(walked >= 1, "façade / seuil touché : le héros marche vers le seuil (%d trajets)" % walked)

	# ── 3. Bouton « Entrer » à portée du seuil, pièce ouverte, sortie au seuil ─────
	var b0: Dictionary = inters[0]
	var door0: Vector3 = b0["door"] as Vector3
	var ex: Node3D = sc.explorer
	ex.position = door0 + Vector3(1.2, 0.0, 0.0)
	sc._update_action_button(Vector2(ex.position.x, ex.position.z))
	var btn: Button = sc._act_btn
	check(btn.visible, "à portée du seuil : le bouton d'action est visible")
	check(String(btn.text).begins_with("🚪  Entrer"), "le bouton dit « Entrer — %s » (%s)" % [AdvIsoInterior.short_name(String(b0["interior"])), String(btn.text)])
	check(not btn.disabled, "le bouton « Entrer » est actif")
	check(btn.size.x >= 48.0 and btn.size.y >= 48.0, "zone de toucher du bouton ≥ 48 px (%s)" % str(btn.size))
	sc._on_action_pressed()
	check(sc._modal_root != null, "« Entrer » ouvre la pièce (%s)" % AdvIsoInterior.title(String(b0["interior"])))
	var pos_before: Vector3 = ex.position
	sc._close_modal()
	check(sc._modal_root == null, "QUITTER referme la pièce")
	check(ex.position.distance_to(pos_before) < 0.5 and Vector2(ex.position.x - door0.x, ex.position.z - door0.z).length() < AdvIsoInterior.DOOR_REACH + 0.1,
		"la sortie ramène au seuil (le héros n'a pas bougé)")

	# ── 4. Le sprite correspond à l'intérieur (pas de « Forge » sur le moulin) ─────
	var biome: String = sc.manager.zone_biome()
	var choices: Array = IW.decor_choices(biome, "building")
	var ok_kind: bool = true
	for b: Dictionary in inters:
		var claim: String = String(IW.hamlet_cells(AT.zone_terrain(zone)).get(b["map_cell"] as Vector2i, ""))
		if claim.get_slice("#", 0) != "building":
			ok_kind = false
			continue
		var rank: int = int(claim.get_slice("#", 1))
		var sprite: String = String((choices[rank % choices.size()] as Array)[0]).get_file()
		if not (AdvIsoInterior.INTERIORS[String(b["interior"])]["kinds"] as Array).has(String(b["kind"])) \
				or not sprite.begins_with(String(b["kind"])):
			ok_kind = false
			print("    écart : %s kind=%s sprite=%s" % [str(b["map_cell"]), String(b["kind"]), sprite])
	check(ok_kind, "le sprite de chaque bâtisse correspond à son intérieur (kinds)")

	# ── 5. Une seule liste partagée : carte == seuils posés en jeu ─────────────────
	var doors: Array = AdvIsoInterior.map_doors(zone, AT.zone_terrain(zone))
	check(doors.size() == inters.size(), "la carte affiche autant de bâtisses que la scène en pose (%d vs %d)" % [doors.size(), inters.size()])
	var same: bool = doors.size() == inters.size()
	if same:
		for i: int in range(doors.size()):
			if (doors[i]["cell"] as Vector2i) != (inters[i]["map_cell"] as Vector2i) \
					or String(doors[i]["name"]) != AdvIsoInterior.short_name(String(inters[i]["interior"])):
				same = false
	check(same, "cases et noms identiques sur la carte et en jeu (registre partagé)")
	var all_free: bool = true
	for d: Dictionary in doors:
		if not AT.walkable(zone, d["door"] as Vector2i):
			all_free = false
			print("    seuil non praticable : %s" % str(d["cell"]))
	check(all_free, "tous les seuils affichés sont praticables (aucun refusé)")

	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
