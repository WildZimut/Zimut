extends SceneTree
## Recette Sylve S5b — inventaire dynamique des unités instanciées de la Sylve (vue ISO) et
## vérification de leur visibilité : PNJ de quête, habitants (et mouton), groupes de mobs.
## Consigne silhouette / pieds / nom / marqueur et marge au grand feuillage côté caméra.
## Captures (écran virtuel requis) :
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --display-driver x11 --rendering-method \
##     gl_compatibility --resolution 1920x864 --path . -s tests/diag_sylve_unites.gd -- <dossier>
## Voir mistral/DIAGNOSTIC_OCCLUSION_PHASE3.md (section recette du 23/12).
func _init() -> void:
	_boot.call_deferred()

func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("capture : ", path)

func _boot() -> void:
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out)
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "DiagSylveUnites")
	pm.rebuild_team(data, ["Chasseur", "Tank", "Mage"])
	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 4
	var zone: String = "foret_sylve"
	pm.adventure_unlock_zone(adv, zone)
	pm.adventure_enter_zone(adv, zone)
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(2.5).timeout
	sc._close_modal()
	var t: Dictionary = AT.zone_terrain(zone)
	var cs: float = AW.CELL
	# 1) inventaire
	print("== Inventaire des unités instanciées de la Sylve ==")
	var units: Array = []
	for i: int in sc._npcs.size():
		var n: Node3D = sc._npcs[i]["node"]
		var c: Vector2i = AW.world_to_cell(n.position)
		units.append({"cat": "pnj", "id": i, "cell": c, "node": n})
		print("pnj[%d] cell=%s modèle=%s y=%.3f" % [i, str(c), n.model_key, n.position.y])
	for v: Dictionary in sc._villagers:
		var nn: Node3D = v["node"]
		var c2: Vector2i = AW.world_to_cell(nn.position)
		units.append({"cat": "villageois", "id": -1, "cell": c2, "node": nn, "sheep": v.get("sheep")})
		print("villageois cell=%s mouton=%s y=%.3f" % [str(c2), v.get("sheep"), nn.position.y])
	for g: Dictionary in sc.manager.mobs():
		var c3: Vector2i = Vector2i(int(g["x"]), int(g["y"]))
		units.append({"cat": "mob", "id": g.get("id"), "cell": c3, "node": sc._mob_nodes.get(int(g["id"]))})
		print("mob id=%s cell=%s effectif=%s" % [g.get("id"), str(c3), g.get("count")])
	print("total unités : ", units.size())
	# 2) marge au grand feuillage (saules et arbres construits) côté caméra
	var foliage: Array = []
	for mm: Node in sc.find_children("D_*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = mm as MultiMeshInstance3D
		var key: String = String(mmi.name).trim_prefix("D_")
		if key.contains("saule") or key.contains("arbre") or key.contains("sapin"):
			for i3: int in mmi.multimesh.instance_count:
				var tr: Transform3D = mmi.multimesh.get_instance_transform(i3)
				foliage.append(Vector2(tr.origin.x, tr.origin.z))
	print("feuillage suivi (saules/arbres/sapins) : %d instances" % foliage.size())
	var front_min: float = 999.0
	var front_info: String = ""
	for u: Dictionary in units:
		var ctr := Vector2((float(u["cell"].x) + 0.5) * cs, (float(u["cell"].y) + 0.5) * cs)
		for f: Vector2 in foliage:
			var d: Vector2 = f - ctr
			if d.x + d.y > 0.0 and d.length() < front_min:
				front_min = d.length()
				front_info = "%s %s" % [u["cat"], str(u["cell"])]
	print("plus proche grand feuillage côté caméra : %.2f m — %s" % [front_min, front_info])
	# 3) captures de chaque unité depuis la caméra standard (silhouette, pieds, nom, marqueur)
	for u2: Dictionary in units:
		var node: Node3D = u2["node"]
		if node == null or not is_instance_valid(node):
			continue
		var c4: Vector2i = u2["cell"]
		var spot: Vector2i = c4 + Vector2i(1, 1)
		if not AT.walkable(zone, spot):
			spot = c4 + Vector2i(2, 0)
		if not AT.walkable(zone, spot):
			continue
		sc.explorer.place_at(AW.cell_center(spot))
		if String(u2["cat"]) == "mob":
			sc._declined_mobs[int(u2["id"])] = true
		await create_timer(0.6).timeout
		_shot("%s/unite_%s_%s_%s.png" % [out, u2["cat"], str(u2["id"]), str(c4)])
	pm.delete_save(4)
	print("fin inventaire Sylve")
	quit(0)
