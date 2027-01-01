extends SceneTree
## Même espèce en 3D directe, en combat ISO, sur la carte et sur les planches mobiles.
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("ÉCHEC ", label)

func _init() -> void:
	_run.call_deferred()

func _check_motion() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for key: String in ["LoupSylve", "SanglierMoussu", "Mouton"]:
		var animal := SylveFauna.add_model(stage, key, 1.0)
		var sk := animal.bones
		check(animal.get_node(animal.skeleton) == sk, key + " liaison au squelette")
		for p: float in [0.25, 0.75]:
			animal.pose("walk", p)
			for i in 4:
				var id := sk.find_bone("Pied%d" % i)
				var dy := sk.get_bone_global_pose(id).origin.y - sk.get_bone_global_rest(id).origin.y
				var raised := (i == 0 or i == 3) == (p < 0.5)
				check(dy > 0.09 if raised else absf(dy) < 0.001, key + " appuis diagonaux")
		animal.pose("dead", 1.0)
		var box := animal.transform * sk.get_bone_global_pose(0) * animal.mesh.get_aabb()
		check(absf(box.position.y) < 0.001, key + " chute au sol")
	var archer := SylveFauna.add_model(stage, "ArcherPins", 1.0)
	var bones := archer.bones
	var cord := bones.find_bone("Corde")
	archer.pose("attack", 0.44)
	var fingers := bones.get_bone_global_pose(bones.find_bone("Main")).origin
	check(fingers.distance_to(bones.get_bone_global_pose(cord).origin) < 0.001, "prise de corde")
	archer.pose("attack", 0.6)
	check(bones.get_bone_pose_position(cord).is_equal_approx(bones.get_bone_rest(cord).origin), "lâcher")
	var jay := SylveFauna.add_model(stage, "Geai", 1.0)
	var feather := jay.bones.find_bone("Plumes1")
	jay.flap(PI * 0.5, true)
	var high := jay.bones.get_bone_global_pose(feather).origin.y
	jay.flap(PI * 1.5, true)
	check(high - jay.bones.get_bone_global_pose(feather).origin.y > 0.2, "battement du geai")
	stage.free()

func _run() -> void:
	_check_motion()
	var settings := root.get_node("GameSettings")
	var grid = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	root.add_child(grid)
	grid.biome = "Forêt"
	var samples := [
		["Gobelin", "", "Araknea", "araknea"],
		["Loup", "", "LoupSylve", "loup_forestier"],
		["Squelette", "", "Dryade", "dryade"],
		["Troll", "", "Treant", "treant"],
		["Loup", "boar", "SanglierMoussu", "sanglier_moussu"],
		["Gobelin", "guard", "BrigandPins", "brigand_pins"],
		["Gobelin", "archer", "ArcherPins", "archer_pins"],
		["Loup", "wolf", "LoupSylve", "loup_forestier"],
	]
	for sample: Array in samples:
		var e := {"team":"enemy", "classe":sample[0], "sylve_role":sample[1]}
		var key := String(sample[2])
		check(Hero3D.model_key(e,"Forêt") == key, key + " en combat")
		settings.set("graphics_quality", 1)
		settings.set("hero_3d_direct", false)
		var sheet: Node3D = grid._make_body(e, 1.5)
		check(sheet.get("species") == sample[3], key + " sur planche")
		sheet.free()
		settings.set("graphics_quality", 2)
		settings.set("adventure_models_3d", true)
		var mob: Node3D = grid._make_body(e, 1.5)
		check(mob.get("model_key") == key, key + " en ISO")
		settings.set("hero_3d_direct", true)
		var h := Hero3D.new()
		root.add_child(h)
		check(h.setup(key, 1.0), key + " en 3D directe")
		await process_frame
		check(h.ready_ok, key + " prêt")
		var mi := h._mi
		if mi != null:
			var box := mi.transform * mi.get_aabb()
			check(absf(box.position.y) < 0.001 and box.size.y > 0.8, key + " au sol")
			check(mi.mesh.get_surface_count() == 1, key + " une surface")
			var copy := mob.find_children("*","MeshInstance3D",true,false)
			check(copy.size() == 1 and copy[0].mesh == mi.mesh, key + " maillage partagé")
			h._set_pose("attack", 0.5, false)
			var rig := mi as SylveRig
			check(rig != null and rig.bones.get_bone_count() >= 10, key + " articulé")
			check(rig.bones.get_bone_pose_position(0).z > 0.1, key + " frappe")
			check(rig.bones != copy[0].bones and rig.skin == copy[0].skin, key + " poses indépendantes")
			var duration: float = mob.play_role("attack")
			mob._process(duration * 0.55)
			check(copy[0].bones.get_bone_pose_position(0).z > 0.1, key + " impact ISO")
			mob._process(duration)
			check(copy[0].bones.get_bone_pose_position(0).is_zero_approx(), key + " reprise ISO")
			h._set_pose("walk", 0.25, true)
			check(absf(h._holder.rotation_degrees.y) > 160.0, key + " dos")
		else:
			check(false, key + " sans géométrie")
		mob.free()
		h.free()
	check(Hero3D.model_key({"team":"enemy","classe":"Loup","roaming_skin":"Troll"},"Forêt") == "Treant", "compagnon errant")
	check(Hero3D.model_key({"team":"enemy","classe":"Gobelin","entity_type":"Summon"},"Forêt") == "", "invocation")
	var actors: GDScript = load("res://scripts/adventure3d/Adv3DActors.gd")
	var group: Node3D = actors.make_mob_group({"id":1,"count":3},"Groupe","Forêt")
	check(group.has_node("Mob0/Araknea") and group.has_node("Mob1/Dryade") and group.has_node("Mob2/Treant"), "groupe sur la carte")
	group.free()
	var boss: Node3D = actors.make_mob_group({"boss":true,"count":1},"Tharok","Forêt")
	var tharok := boss.get_node("Mob0").get_child(0)
	check(tharok.get("model_key") == "Tharok", "gardien sur la carte")
	check(tharok.get("_mat").get_shader_parameter("sylve_guardian") == true, "palette de Tharok")
	check(tharok.find_child("CouronneSylve", true, false) is BoneAttachment3D, "diadème lié au squelette")
	boss.free()
	grid.free()
	print("Sylve — %d apparences vérifiées, %d erreur(s)" % [samples.size(), errors])
	quit(1 if errors else 0)
