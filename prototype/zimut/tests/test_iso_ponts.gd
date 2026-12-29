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
	var mobs: GDScript = load("res://scripts/AdventureMobs.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	# Les deux appuis doivent coïncider avec les centres des berges, y compris en miroir.
	for key: String in IW.DECK_ANCHORS:
		var texture: Texture2D = IW.decor_texture(key)
		ck(texture != null, "dessin du pont " + key)
		if texture == null:
			continue
		for dir: String in ["x", "y"]:
			var center := Vector3(15, 0, 27)
			var tr: Transform3D = IW._deck_transform(key, dir, center, float(texture.get_height()) / texture.get_width())
			var axis := Vector3.RIGHT if dir == "x" else Vector3.BACK
			for i: int in range(2):
				var uv: Vector2 = IW.DECK_ANCHORS[key][i]
				var projected: Vector3 = IW.ground_shift(tr * Vector3(uv.x - 0.5, 1.0 - uv.y, 0))
				var bank: Vector3 = center + axis * (float(i) - 0.5) * 3.0 * AW.CELL
				ck(projected.distance_to(bank) < 0.01, "%s %s appui %d" % [key, dir, i])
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
		var wet: Dictionary = IW._surface_water(t)
		var clear: Dictionary = t["bridge_clear"]
		var unobstructed := true
		for c: Vector2i in clear:
			unobstructed = unobstructed and not t.obstacles.has(c)
		ck(unobstructed, z + " : aucun bâtiment sur les accès et leurs côtés")
		# Une sauvegarde antérieure au déplacement des ponts garde ses groupes.
		var groups: Array = mobs.groups(sc.manager.state, z)
		if not groups.is_empty() and not brs.is_empty():
			var first: Vector2i = brs[0].cells[0]
			var group: Dictionary = groups[0]
			group.x = first.x
			group.y = first.y
			sc._fit_mobs_to_board()
			ck(sc._mob_spot_clear(mobs.pos_of(group)), z + " : ancien groupe replacé")
			ck(not sc._villager_free(AW.cell_center(first)), z + " : pas de figurant sur le pont")
		var ex: Node3D = sc.explorer
		ex.pan_camera(Vector3(9.0, 3.0, -6.0))
		ck((ex.cam_offset as Vector3).distance_to(Vector3(9.0, 0.0, -6.0)) < 0.01, "%s : la vue se déplace sans le héros" % z)
		ex.cam_offset = Vector3.ZERO
		# le shader des personnages doit écrire POSITION dans tous les cas (sinon héros invisible hors des ponts)
		var act: Node = ex.actor
		var mat: ShaderMaterial = act.get("_mat")
		ck(mat != null and not mat.shader.code.contains("if (front_bias"), "%s : shader du héros sans branche sur POSITION" % z)
		# loin de tout pont : aucun décalage de profondeur
		ck(is_zero_approx(IW.deck_cam_shift(t, ex.position)), "%s : aucun décalage hors pont" % z)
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
			# plan du tablier mémorisé et déficit de profondeur couvert sur toute la traversée
			# (sinon le héros disparaît derrière l'image du pont à l'entrée et à la sortie)
			var pn: Vector3 = b.get("plane_n", Vector3.ZERO)
			ck(pn != Vector3.ZERO and b.get("plane_o", Vector3.ZERO) != Vector3.ZERO,
				"%s pont %s : plan du tablier mémorisé" % [z, str(c0)])
			if pn != Vector3.ZERO:
				var ctr: Vector2 = b["ctr"]
				var baxis := Vector2(1.0, 0.0) if String(b["dir"]) == "x" else Vector2(0.0, 1.0)
				var tc: Vector3 = IW.TOWARD_CAM
				var deck: Transform3D = Transform3D()
				for key: String in IW.DECK_ANCHORS:
					var tex0: Texture2D = IW.decor_texture(key)
					if tex0 == null:
						continue
					var tr: Transform3D = IW._deck_transform(key, String(b["dir"]), Vector3(ctr.x, 0.0, ctr.y),
						float(tex0.get_height()) / float(tex0.get_width()))
					if tr.origin.distance_to(b["plane_o"]) < 0.01:
						deck = tr
						break
				ck(deck != Transform3D(), "%s pont %s : image du tablier retrouvée" % [z, str(c0)])
				var covered := true
				if deck != Transform3D():
					# ombre au sol de l'image (parallélogramme) : c'est la zone d'écran où
					# l'image cache ce qui est derrière son plan — le biais doit la couvrir
					# en entier autour du tablier (entrées et sorties comprises)
					var sh_of := func(q: Vector3) -> Vector2:
						return Vector2(q.x, q.z) - Vector2(tc.x, tc.z) * (q.y / tc.y)
					var sa: Vector2 = sh_of.call(deck * Vector3(-0.5, 0.0, 0.0))
					var bu: Vector2 = sh_of.call(deck * Vector3(0.5, 0.0, 0.0)) - sa
					var bv: Vector2 = sh_of.call(deck * Vector3(-0.5, 1.0, 0.0)) - sa
					var det: float = bu.x * bv.y - bu.y * bv.x
					for perp: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
						var along: float = -IW.BRIDGE_LEN * AW.CELL * 0.5 - 3.0
						while along <= IW.BRIDGE_LEN * AW.CELL * 0.5 + 3.0:
							var lp := Vector3(ctr.x + baxis.x * along - baxis.y * perp, 0.0,
								ctr.y + baxis.y * along + baxis.x * perp)
							var rel: Vector2 = sh_of.call(lp) - sa
							var u: float = (rel.x * bv.y - rel.y * bv.x) / det
							var v: float = (bu.x * rel.y - bu.y * rel.x) / det
							var before: float = pn.dot(lp - (b["plane_o"] as Vector3))
							if before < 0.0 and u >= 0.0 and u <= 1.0 and v >= 0.0 and v <= 1.0:
								var sh: float = IW.deck_cam_shift(t, lp)
								var after: float = pn.dot(lp + tc * sh - (b["plane_o"] as Vector3))
								if after < IW.DECK_FRONT_MARGIN - 0.01:
									covered = false
							along += 0.5
				ck(covered, "%s pont %s : héros devant l'image du tablier sur toute la traversée" % [z, str(c0)])
			# traversée d'une berge à l'autre
			var a: Vector2i = c0 - axis
			var bb: Vector2i = (cells[cells.size() - 1] as Vector2i) + axis
			var water_ok := true
			for c: Vector2i in cells:
				water_ok = water_ok and wet.has(c) and wet.has(c + side) and wet.has(c - side) and not t.water.has(c)
			ck(water_ok, "%s pont %s : eau sous le tablier et des deux côtés" % [z, str(c0)])
			for c: Vector2i in [a, c0, cells[-1], bb]:
				ck(clear.has(c) and c not in t.pois and c not in t.gates and c != t.start,
					"%s pont %s : case réservée %s" % [z, str(c0), str(c)])
			var banks_ok: bool = AW.point_walkable(t, AW.cell_center(a)) and AW.point_walkable(t, AW.cell_center(bb))
			ck(banks_ok and not wet.has(a) and not wet.has(bb), "%s pont %s : accès praticables à sec" % [z, str(c0)])
			if banks_ok:
				ex.stop()
				ex.position = AW.cell_center(a)
				ck(ex.go_to(p0 + off * 0.55) and ex.destination().is_equal_approx(p0), z + " : toucher près de la rambarde")
				ex.stop()
				ex.position += off * 0.55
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
