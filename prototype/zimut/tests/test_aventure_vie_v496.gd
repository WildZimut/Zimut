extends SceneTree
## V496-V497 : vie et lecture du mode Aventure.
##   • oiseaux qui tournoient au-dessus de l'île (Adv3DBirds) dans le monde 3D et son ouverture ;
##   • empreintes de pas qui s'effacent derrière l'explorateur (Adv3DExplorer) ;
##   • segment des altérations sur la barre de vie des combats d'Aventure (IsoGridView), comme en Tactique.
##
## Les scripts du monde 3D sont chargés dynamiquement : ils dépendent des autoloads (ProgressionManager),
## que le compilateur ne connaît pas encore quand il compile un script lancé par `-s`.
##
## Lancement : godot --headless --path . -s tests/test_aventure_vie_v496.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame

	# 1. Oiseaux : une volée construite en code, animée, sans dépendre d'un asset.
	var birds: GDScript = load("res://scripts/adventure3d/Adv3DBirds.gd")
	check(birds != null, "le constructeur de volée se charge")
	var vol: Node3D = null
	if birds != null:
		vol = birds.call("build", Vector2i(18, 18), 4242, "Forêt") as Node3D
	check(vol != null, "la volée est construite")
	if vol != null:
		root.add_child(vol)
		await process_frame
		await process_frame
		await create_timer(0.2).timeout
		var n: int = int(vol.call("count"))
		check(n >= 4, "la volée compte plusieurs oiseaux (%d)" % n)
		check(vol.get_child_count() == n, "chaque oiseau est un nœud de la volée")
		var first: Node3D = vol.get_child(0)
		check(is_finite(first.position.x) and is_finite(first.position.y) and is_finite(first.position.z),
			"la position de vol reste finie")
		check(first.position.y > 1.0, "l'oiseau vole au-dessus du sol (y = %.1f)" % first.position.y)
		var jay := first.get_child(0) as SylveRig
		check(jay != null and jay.species == "Geai", "geai de la Sylve")
		var bone := jay.bones.find_bone("Aile1")
		var other := jay.bones.find_bone("Aile-1")
		jay.flap(PI*0.5, true)
		var rot := jay.bones.get_bone_pose_rotation(bone)
		check(rot.get_euler().z * jay.bones.get_bone_pose_rotation(other).get_euler().z < 0, "ailes miroir")
		jay.flap(PI*1.5, true)
		check(rot.angle_to(jay.bones.get_bone_pose_rotation(bone)) > 1.0, "battement articulé")
		var sea := Adv3DBirds.build(Vector2i(18,18), 4242, "Marées")
		var seabird := sea.get_child(0)
		check(seabird.get_child_count() == 2 and seabird.get_child(0).get_child(0) is MeshInstance3D, "ailes des autres biomes")
		sea.free()
		vol.queue_free()

	# 2. Empreintes : le porteur est créé au premier pas, l'empreinte apparaît puis s'efface.
	var explorer: GDScript = load("res://scripts/adventure3d/Adv3DExplorer.gd")
	check(explorer != null, "l'explorateur se charge")
	if explorer != null:
		var ex: Node3D = explorer.new() as Node3D
		ex.set("terrain", {"biome": "Forêt"})
		ex.position = Vector3(6.0, 0.0, 6.0)
		root.add_child(ex)
		ex.call("_drop_track")
		check(ex.get_node_or_null("Empreintes") != null, "le porteur d'empreintes est créé au premier pas")
		var porteuse: Node3D = ex.get_node_or_null("Empreintes")
		var track: MeshInstance3D = null
		if porteuse != null and porteuse.get_child_count() > 0:
			track = porteuse.get_child(0) as MeshInstance3D
		check(track != null, "une empreinte est posée")
		if track != null:
			check(track.visible, "l'empreinte est visible")
			var mat: StandardMaterial3D = track.material_override as StandardMaterial3D
			check(mat != null, "l'empreinte a son propre matériau")
			if mat != null:
				check(mat.albedo_color.a > 0.05, "l'empreinte est teintée (alpha %.2f)" % mat.albedo_color.a)
				check(mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
					"l'empreinte ne dépend pas de la lumière du biome")
				var a0: float = mat.albedo_color.a
				ex.call("_process", 3.0)
				check(mat.albedo_color.a < a0, "l'empreinte s'efface avec le temps")
				ex.call("_process", 10.0)
				check(not track.visible, "l'empreinte finit par disparaître")
		var forest_tint: Color = ex.call("_track_tint") as Color
		var desert = explorer.new()
		desert.set("terrain", {"biome": "Désert"})
		var desert_tint: Color = desert.call("_track_tint") as Color
		check(desert_tint != forest_tint, "une empreinte de désert n'a pas la couleur d'une empreinte de forêt")
		if desert is Node:
			(desert as Node).free()
		ex.free()

	# 3. Les deux vues 3D d'Aventure posent la volée.
	for path: String in ["res://scripts/adventure3d/Adventure3D.gd", "res://scripts/adventure3d/AdventureOpen3D.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		check(src.contains("Adv3DBirds.build("), "%s : oiseaux ajoutés au monde" % path.get_file())

	# 4. Combat d'Aventure : segment des altérations sur la barre de vie.
	var iso: String = FileAccess.get_file_as_string("res://scripts/adventure_iso/IsoGridView.gd")
	check(iso.contains("\"BarDot\""), "combat d'Aventure : la barre de vie a un segment pour les altérations")
	check(iso.contains("func _bar_span("), "combat d'Aventure : le segment sait s'ancrer au milieu de la barre")
	check(iso.contains("[\"poison\", \"bleed\", \"burn\"]"), "combat d'Aventure : poison, saignement et brûlure comptent")
	check(iso.contains("Color(1.0, 0.32, 0.22, 0.98)"), "combat d'Aventure : alerte rouge quand le prochain tour est fatal")
	var gm: Node = root.get_node("GameManager")
	var cible: Dictionary = {"current_pv": 30, "max_pv": 60, "statuses": [{"id": "burn", "turns": 2, "value": 9.0}]}
	check(int(gm.call("dot_damage_preview", cible)) == 9, "la même prévision de dégâts sert aux deux modes")
	check(not bool(gm.call("dot_will_kill", cible)), "9 dégâts sur 30 PV : pas encore fatal")
	cible["current_pv"] = 9
	check(bool(gm.call("dot_will_kill", cible)), "9 dégâts sur 9 PV : la barre signale le coup fatal")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
