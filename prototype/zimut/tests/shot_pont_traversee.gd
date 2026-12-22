extends SceneTree
## Diagnostic occlusion/disparition — traversée de pont en vue ISO (deux sens, captures rapprochées).
## Reproduit les signalements de disparition aux entrées/sorties des ponts (mistral/PHASE_03.md) et
## vérifie le compagnon Gligli sur le tablier. Voir mistral/DIAGNOSTIC_OCCLUSION_PHASE3.md.
## Nécessite un écran virtuel (le headless ne produit pas de pixels) :
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --path . \
##     -s tests/shot_pont_traversee.gd -- <dossier>
## Produit : aller_00..20.png et retour_00..20.png (captures toutes les 0,25 s) + positions loggées.
func _init() -> void:
	_boot.call_deferred()

func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("capture : ", path)

func _boot() -> void:
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out)
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "DiagPontTraversee")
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
	var brs: Array = t.get("bridges", [])
	if brs.is_empty():
		print("aucun pont dans la zone")
		quit(1)
		return
	var b: Dictionary = brs[0]
	var cells: Array = b["cells"]
	var step: Vector2i = Vector2i(1, 0) if String(b["dir"]) == "x" else Vector2i(0, 1)
	var a_shore: Vector2i = (cells[0] as Vector2i) - step * 2
	var b_shore: Vector2i = (cells[cells.size() - 1] as Vector2i) + step * 2
	for sens: int in range(2):
		var from: Vector2i = a_shore if sens == 0 else b_shore
		var to: Vector2i = b_shore if sens == 0 else a_shore
		var tag: String = "aller" if sens == 0 else "retour"
		sc.explorer.place_at(AW.cell_center(from))
		await create_timer(1.0).timeout
		_shot("%s/%s_00.png" % [out, tag])
		print("%s : %s -> %s go_to=%s" % [tag, from, to, sc.go_to_world(AW.cell_center(to))])
		for k: int in range(20):
			await create_timer(0.25).timeout
			_shot("%s/%s_%02d.png" % [out, tag, k + 1])
			if sc._companion != null and is_instance_valid(sc._companion):
				var g: Vector3 = (sc._companion as Node3D).position
				var h: Vector3 = sc.explorer.position
				print("  %s t=%.2f héros=%s gligli=%s" % [tag, 0.25 * (k + 1),
					str(AW.world_to_cell(h)), str(AW.world_to_cell(g))])
	pm.delete_save(4)
	quit(0)
