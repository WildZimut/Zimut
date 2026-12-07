extends SceneTree
## Ponts de la vue Iso : on traverse la rivière par le tablier (d'une berge à l'autre), on ne marche pas sur
## l'eau à côté du tablier, et le héros monte sur le pont.
##   godot --headless --path . -s tests/test_iso_ponts.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	for z: String in ["foret_sylve", "brasier_cendres"]:
		var d: Dictionary = pm.new_game(4, "PontsT")
		d["campaign_mode"] = "adventure"
		pm.adventure_state(d)["zone"] = z
		pm.write_save(4, d)
		gm.active_save = pm.load_save(4)
		gm.active_slot = 4
		var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
		root.add_child(sc)
		current_scene = sc
		await process_frame
		await process_frame
		sc._close_modal()
		sc._npc_talked = true
		var t: Dictionary = sc.terrain
		var brs: Array = t.get("bridges", [])
		ck(not brs.is_empty(), "%s : %d ponts" % [z, brs.size()])
		ck((t.get("bridge_lanes", {}) as Dictionary).size() == brs.size() * 2, "%s : passage praticable sur chaque case de pont" % z)
		var ex: Node3D = sc.explorer
		ex.pan_camera(Vector3(9.0, 3.0, -6.0))
		ck((ex.cam_offset as Vector3).distance_to(Vector3(9.0, 0.0, -6.0)) < 0.01, "%s : la vue se déplace sans le héros" % z)
		ex.cam_offset = Vector3.ZERO
		# le shader des personnages doit écrire POSITION dans tous les cas (sinon héros invisible hors des ponts)
		var act: Node = ex.actor
		var mat: ShaderMaterial = act.get("_mat")
		ck(mat != null and not mat.shader.code.contains("if (front_bias"), "%s : shader du héros sans branche sur POSITION" % z)
		for b: Dictionary in brs:
			var cells: Array = b["cells"]
			var axis := Vector2i(1, 0) if String(b["dir"]) == "x" else Vector2i(0, 1)
			var side := Vector2i(axis.y, axis.x)
			var c0: Vector2i = cells[0]
			var p0: Vector3 = AW.cell_center(c0)
			ck(AW.point_walkable(t, p0), "%s pont %s : milieu du tablier praticable" % [z, str(c0)])
			var off: Vector3 = Vector3(float(side.x), 0.0, float(side.y)) * 1.2
			ck(not AW.point_walkable(t, p0 + off) and not AW.point_walkable(t, p0 - off), "%s pont %s : pas à côté du tablier" % [z, str(c0)])
			ck(float(IW.bridge_lift(t, p0)) > 0.0, "%s pont %s : le héros monte sur le tablier" % [z, str(c0)])
			# traversée d'une berge à l'autre
			var a: Vector2i = c0 - axis
			var bb: Vector2i = (cells[cells.size() - 1] as Vector2i) + axis
			if AW.point_walkable(t, AW.cell_center(a)) and AW.point_walkable(t, AW.cell_center(bb)):
				ex.stop()
				ex.position = AW.cell_center(a)
				var ok: bool = ex.go_to(AW.cell_center(bb))
				var t0: int = Time.get_ticks_msec()
				while ok and ex.has_path() and Time.get_ticks_msec() - t0 < 30000:
					await physics_frame
				print("  info  go_to=%s fin=%s cible=%s chemin=%s" % [ok, str(AW.world_to_cell(ex.position)), str(bb), ex.has_path()])
				ck(ok and AW.world_to_cell(ex.position) == bb,
					"%s pont %s : traversée d'une berge à l'autre" % [z, str(c0)])
		sc.queue_free()
		await process_frame
	# taille des héros 3D : l'Invocateur (armature à l'échelle 100) ne doit pas être géant
	var AA: GDScript = load("res://scripts/adventure_iso/AdvIsoActor.gd")
	for cls: String in ["Invocateur", "Tank"]:
		var a: Node3D = AA.hero(cls, 1.9)
		root.add_child(a)
		await process_frame
		var top: float = -1e9
		for sk: Skeleton3D in a.find_children("*", "Skeleton3D", true, false):
			for i: int in range(sk.get_bone_count()):
				top = maxf(top, (a.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_rest(i)).origin.y)
		ck(top > 0.5 and top < 2.6, "%s : taille normale (os le plus haut à %.2f m)" % [cls, top])
		a.queue_free()
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
