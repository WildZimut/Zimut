extends SceneTree
## Même espèce en 3D directe, en combat ISO, sur la carte et sur les planches mobiles.
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("ÉCHEC ", label)

func _init() -> void:
	_run.call_deferred()

func _check_eyes() -> void:
	for openness: float in [-0.41, 0.0, 1.0]:
		var art := SylveSculpture.new()
		art._eyes(Vector3.ZERO,0.13,0.09,art.JADE,0.37,openness)
		var highlights := [0,0]
		var shades := {}
		var bounds := [AABB(art.v[0],Vector3.ZERO), AABB(art.v[art.v.size()/2],Vector3.ZERO)]
		for i in art.v.size():
			var side := int(art.v[i].x > 0)
			bounds[side] = bounds[side].expand(art.v[i])
			shades[art.colors[i]] = true
			if art.colors[i] == Color.WHITE:
				highlights[side] += 1
		check(bounds[0].end.x < 0 and bounds[1].position.x > 0, "orbites séparées")
		check(highlights[0] > 0 and highlights[0] == highlights[1] and shades.size() > 8, "reflets et dégradé d'iris")
		var valid := true
		for i in range(0,art.indices.size(),3):
			var a := art.v[art.indices[i]]
			var b := art.v[art.indices[i+1]]
			var c := art.v[art.indices[i+2]]
			valid = valid and a.x*b.x > 0 and a.x*c.x > 0
		check(valid and not art.indices.is_empty(), "aucune facette entre les yeux")

func _check_motion() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for key: String in ["LoupSylve", "LoupAlpha", "SanglierMoussu", "Mouton"]:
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

func _check_alpha(grid: Node, settings: Node) -> void:
	var e := {"team":"enemy", "classe":"Loup Alpha", "entity_type":"Enemy", "boss":true}
	check(Hero3D.model_key(e,"Forêt") == "LoupAlpha", "forme du Loup Alpha")
	settings.set("adventure_models_3d", true)
	settings.set("hero_3d_direct", false)
	for quality in [1,2]:
		settings.set("graphics_quality", quality)
		var actor: Node3D = grid._make_body(e, 1.8)
		var rig := actor.get("_fauna") as SylveRig
		check((rig != null) == (quality == 2), "qualité ISO du Loup Alpha")
		if rig != null:
			var head := rig.bones.find_bone("Tete")
			rig.pose("attack", 0.5)
			var bite := rig.bones.get_bone_pose_rotation(head)
			rig.pose("cast", 0.5)
			check(bite.angle_to(rig.bones.get_bone_pose_rotation(head)) > 0.5, "hurlement de l'Alpha")
		actor.free()

func _check_bindings(mi: MeshInstance3D, sk: Skeleton3D) -> void:
	var arrays := mi.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var links: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var expected := {"hand_R":0, "spine_005":0}
	var errors_found := 0
	var sockets := 0
	for i in points.size():
		var p := points[i]
		var bone := ""
		if p.x < -0.60 and p.y < 0.56:
			bone = "hand_R"
		elif absf(p.x) < 0.13 and p.y > 1.15 and p.y < 1.25 and p.z > 0.15:
			bone = "spine_005"
			sockets += 1
		elif p.x > 0.42 and p.y > 1.5:
			bone = "spine_005"
		else:
			continue
		var bind := links[i*4]
		var name := mi.skin.get_bind_name(bind)
		if name.is_empty():
			name = sk.get_bone_name(mi.skin.get_bind_bone(bind))
		if name != bone or weights[i*4] < 0.999:
			errors_found += 1
		expected[bone] += 1
	check(sockets > 0 and expected.spine_005 > sockets, "orbites et bois présents")
	check(expected.hand_R > 0 and expected.spine_005 > 0 and errors_found == 0, "pommeau, bois et orbites rigides")

func _check_guardians() -> void:
	var builder: GDScript = load("res://scripts/adventure_iso/AdvIsoProcActor.gd")
	for entry in [["Golem de mousse","sabot1"], ["Limon sylvestre","pousse"], ["Sentinelle d'écorce","ronce1"]]:
		var model: Node3D = builder.monster(entry[0], 1.8)
		var joint: Node3D = model.get("_parts")[entry[1]]
		model.set_moving(1.0)
		model._pose(0.0)
		var start := joint.transform
		model._pose(0.19)
		check(not start.is_equal_approx(joint.transform), entry[0] + " articulation")
		model.free()
	for key: String in ["Tharok", "LoupAlpha"]:
		var direct := Hero3D.new()
		root.add_child(direct)
		check(direct.setup(key, 1.0), key + " en combat direct")
		if key == "Tharok":
			check(direct.vp.size.x >= 1.2 * direct.vp.size.y and direct._cam.keep_aspect == Camera3D.KEEP_HEIGHT, "marge latérale du sceptre")
			direct._set_pose("idle", 0.25, false)
			check(direct._ap.assigned_animation == SylveGuardian.WATCH, "veille en combat direct")
			check(Hero3D.MODELS.Tharok.clips.idle.clip == "Walking", "profil source intact")
		else:
			check(direct._mi is SylveRig and direct.vp.size.x == direct.vp.size.y, "Alpha articulé, cadrage carré")
		direct.free()
	for reverse in [false,true]:
		HeroMetalwork.cache.clear()
		var boss: AdvIsoActor
		var tree: Node3D
		if reverse:
			tree = builder.monster("Sentinelle d'écorce",1.5)
			boss = AdvIsoActor.hero("Tharok",1.8)
		else:
			boss = AdvIsoActor.hero("Tharok",1.8)
			tree = builder.monster("Sentinelle d'écorce",1.5)
		root.add_child(boss)
		var crown := boss.find_child("TharokDiademe",true,false) as MeshInstance3D
		var bud := tree.find_child("Diademe",true,false) as MeshInstance3D
		check(crown != null and bud != null and crown.mesh != bud.mesh and crown.get_aabb().size.x > bud.get_aabb().size.x, "diadèmes indépendants")
		check(boss.find_child("ManteauSylve",true,false) is BoneAttachment3D and boss.find_child("SceptreSylve",true,false) is BoneAttachment3D, "cape et sceptre")
		var sk := boss.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var mi := boss.find_child("output_unwrapped",true,false) as MeshInstance3D
		_check_bindings(mi,sk)
		boss.freeze_combat_idle()
		var player := boss._ap
		check(player.current_animation == SylveGuardian.WATCH and player.is_playing(), "veille de combat")
		var head := sk.find_bone("spine_005")
		player.seek(0.0,true)
		var q := sk.get_bone_pose_rotation(head)
		player.seek(0.75,true)
		check(q.angle_to(sk.get_bone_pose_rotation(head)) > 0.12, "regard pendant la veille")
		var other := AdvIsoActor.hero("Tharok",1.8)
		var copy := other.find_child("output_unwrapped",true,false) as MeshInstance3D
		boss.set_front_bias(0.095)
		check(copy.mesh == mi.mesh and boss._gear_materials.size() == 3, "géométrie de Tharok partagée")
		for i in boss._gear_materials.size():
			check(other._gear_materials[i] != boss._gear_materials[i], "matériau de parure indépendant")
		other.free()
		boss.free()
		tree.free()

func _run() -> void:
	_check_eyes()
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
	_check_alpha(grid, settings)
	_check_guardians()
	grid.free()
	print("Sylve — %d variantes, Alpha et gardiens vérifiés, %d erreur(s)" % [samples.size(), errors])
	quit(1 if errors else 0)
