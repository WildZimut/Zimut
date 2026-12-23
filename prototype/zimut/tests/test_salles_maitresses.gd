extends SceneTree
## Passe 02 (11) — Pièces maîtresses des salles Sylve (Forêt) et Brasier : socle + halo sous
## l'emblème, fronton émaillé, rosace ornée dans les salles hautes du château, accessoires
## nobles en château, lave moins éclatante (vigilance de l'audit des salles).
##   godot --headless --path . -s tests/test_salles_maitresses.gd

var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var AR: GDScript = load("res://scripts/adventure_iso/AdvIsoRoom.gd")
	var AP: GDScript = load("res://scripts/adventure_iso/AdvIsoPiece.gd")
	var AD: GDScript = load("res://scripts/adventure_iso/AdvIsoDecor.gd")
	var gs: Node = root.get_node("GameSettings")

	for biome: String in ["Forêt", "Brasier"]:
		for room: int in range(1, 5):
			var theme: String = AP.theme_for(biome, room)
			var art: Array = (AP.ROOM_ART.get(biome, {}) as Dictionary).get(theme, []) as Array
			ck(not art.is_empty(), "%s salle %d (%s) : pièce maîtresse définie" % [biome, room, theme])
			if art.is_empty():
				continue
			var don: Dictionary = AR.build(biome, "donjon", room)
			var cha: Dictionary = AR.build(biome, "chateau", room)
			ck(not don.is_empty() and not cha.is_empty(), "%s %s : salles basse et haute construites" % [biome, theme])
			_test_piece(don, art, false, "%s %s donjon" % [biome, theme])
			_test_piece(cha, art, true, "%s %s château" % [biome, theme])
			(don["root"] as Node3D).free()
			(cha["root"] as Node3D).free()

	# Économie : la rosace et les animations sont figées (motion = 0) mais tout est posé.
	var avant: int = int(gs.get("graphics_quality"))
	gs.set("graphics_quality", 1)
	var eco: Dictionary = AR.build("Forêt", "chateau", 1)
	var board: Node = (eco["root"] as Node3D).get_node_or_null("SolPlateau")
	var mat: ShaderMaterial = (board as MeshInstance3D).material_override as ShaderMaterial
	ck(mat != null and is_equal_approx(float(mat.get_shader_parameter("motion")), 0.0),
		"Économie : rosace statique (motion = 0)")
	ck((eco["root"] as Node3D).find_child("Fronton", true, false) != null, "Économie : fronton posé")
	(eco["root"] as Node3D).free()
	gs.set("graphics_quality", avant)

	# Vigilance de l'audit (Brasier s4) : la lave ne déclenche plus un éclat fort.
	var lava: StandardMaterial3D = AD._lava_mat()
	ck(float(lava.albedo_color.r) <= 1.06 and float(lava.albedo_color.g) <= 1.0,
		"lave : éclat contenu (albedo %s)" % str(lava.albedo_color))

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _test_piece(built: Dictionary, art: Array, chateau: bool, label: String) -> void:
	var root: Node3D = built["root"] as Node3D
	var board: Node = root.get_node_or_null("SolPlateau")
	ck(board != null, "%s : plateau de combat présent" % label)
	if board != null:
		var mat: ShaderMaterial = (board as MeshInstance3D).material_override as ShaderMaterial
		ck(mat != null, "%s : rosace IsoInlay appliquée au plateau" % label)
		if mat != null:
			var petals: float = float(mat.get_shader_parameter("petals"))
			var attendu: float = float(art[2]) + (2.0 if chateau else 0.0)
			ck(is_equal_approx(petals, attendu), "%s : rosace %d pétales (%d attendu)" % [label, int(petals), int(attendu)])
	var fronton: Node = root.find_child("Fronton", true, false)
	ck(fronton != null, "%s : fronton au-dessus de la porte" % label)
	if fronton != null:
		var mod: Color = (fronton as Sprite3D).modulate
		var pierre := Color("cfc6bc")
		ck(not mod.is_equal_approx(pierre), "%s : fronton émaillé (%s)" % [label, str(mod)])
		var embl: Node = root.find_child("Embleme", true, false)
		ck(embl != null, "%s : emblème de la pièce maîtresse posé" % label)
		if embl != null:
			# Passe 02 (11) : l'emblème est surélevé (socle) et son support porte le halo d'émail.
			ck((embl as Node3D).position.y > 0.2, "%s : emblème dressé sur son socle (y = %.2f)" % [label, (embl as Node3D).position.y])
			var holder: Node3D = (embl as Node3D).get_parent() as Node3D
			var socle_ok: bool = false
			var halo_ok: bool = false
			for ch: Node in holder.get_children():
				var mi := ch as MeshInstance3D
				if mi != null and mi.mesh is QuadMesh and (mi.mesh as QuadMesh).size.x >= 1.2:
					halo_ok = true
				if mi == null and (ch as Node3D).get_child_count() > 0:
					var has_faces: bool = false
					for f: Node in (ch as Node3D).get_children():
						if f is MeshInstance3D:
							has_faces = true
					if has_faces:
						socle_ok = true
			ck(socle_ok, "%s : socle de pierre sous l'emblème" % label)
			ck(halo_ok, "%s : halo d'émail autour du socle" % label)
	var door: Node3D = built.get("door") as Node3D
	ck(door != null and door.visible, "%s : porte intacte" % label)
	var portal: Node3D = built.get("portal_node") as Node3D
	ck(portal != null, "%s : portail présent" % label)
