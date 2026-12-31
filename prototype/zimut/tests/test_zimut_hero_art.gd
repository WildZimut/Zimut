extends SceneTree
## Original shared visual rig, six classes, mesh budgets, and reversible equipment.
var fails := 0
func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ") + message)
	if not ok: fails += 1
func _initialize() -> void:
	_run.call_deferred()

func _triangles(rig: Node) -> int:
	var total := 0
	for n in rig.find_children("*","MeshInstance3D",true,false):
		if not n.is_visible_in_tree(): continue
		var m := (n as MeshInstance3D).mesh
		if m == null: continue
		for i in range(m.get_surface_count()):
			var arrays := m.surface_get_arrays(i)
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += (indices.size() if indices != null and indices.size()>0 else vertices.size()) / 3
	return total

func _run() -> void:
	var classes := ["Tank","Assassin","Chasseur","Mage","Heal","Sylvain"]
	var hairs := {}
	var gm := root.get_node("GameManager")
	var eq := {"gants":{"name":"Gants en cuir"},"bottes":{"name":"Bottes en cuir"},"arme":{"name":"Double épée"},"casque":{"name":"Casque en cuir"},"cape":{"name":"Cape de tissu"},"armure":{"name":"Armure en cuir"}}
	var save := {"zimut2_roster":true,"team":[]}
	gm.active_save = save
	for c in classes:
		var portraits: GDScript = load("res://scripts/Portraits.gd")
		var raised := eq.duplicate(true)
		raised.arme.rank = 4
		var signature: String = portraits.appearance_key(c, eq)
		check(signature == portraits.appearance_key(c, raised), c+" same appearance after upgrade")
		raised.erase("casque")
		check(signature != portraits.appearance_key(c, raised), c+" new portrait without helmet")
		var body: Texture2D = portraits.hero(c)
		var face := portraits.hero(c, true) as AtlasTexture
		check(body.resource_path.ends_with("/heroes/"+c+".png"), c+" GLB portrait")
		check(face.atlas == body and face.region.size.x == face.region.size.y and Rect2(Vector2.ZERO,body.get_size()).encloses(face.region), c+" thumbnail")
		var bare := HeroGearRig.build(c,{},false)
		root.add_child(bare)
		check(bare.get_meta("art_generation",0)==2 and bare.get_meta("hero_class","")==c,c+" generation")
		check(bare.get_meta("glb_source","")==HeroGlb.FILES.get(c),c+" imported V3 geometry (no procedural fallback)")
		check(bare.sleeve_skeletons.size()==2 and bare.trouser_skeletons.size()==2,c+" four fabric skeletons")
		for sk: Skeleton3D in bare.sleeve_skeletons+bare.trouser_skeletons:
			check(sk.get_bone_count()==2 and sk.get_bone_name(0)=="upper" and sk.get_bone_name(1)=="lower",c+" fabric bone contract")
		check(bare.find_children("Lame","MeshInstance3D",true,false).is_empty() and bare.find_child("Casque",true,false)==null,c+" starts without gear")
		var hair := bare.head.get_node("Hair") as MeshInstance3D
		hairs[hair.mesh.get_instance_id()] = true
		check((bare.eyes.get_child(0) as MeshInstance3D).mesh != null, c+" eyes mesh")
		var budget := _triangles(bare)
		var limit := 45000
		check(budget <= limit and budget > 2500,c+" triangle budget: "+str(budget))
		if c not in ["Tank","Chasseur"]:
			var parts := HeroGlb.parts(c)
			check(not parts.has("ArmureOption") and not parts.has("CasqueOption"),c+" base file excludes optional gear")
			check(parts.size() == (17 if parts.has("Queue") else 16),c+" only body and basic clothes in GLB")
		for i in range(2):
			check(absf(absf(bare.arms[i].position.x)-HeroGlb.WIDTHS[c].x)<0.001,c+" shoulder pivot")
			check(absf(absf(bare.legs[i].position.x)-HeroGlb.WIDTHS[c].y)<0.001,c+" hip pivot")
		for action in ["idle","walk","run","attack","cast","hit","dead"]:
			bare.combat_pose(action,0.5)
		bare.animate(0.016,2.0,0.0)
		# Explicit preview and the actual save-based renderer use the same cached geometry.
		save.team = [{"classe":c,"equipment":eq}]
		var world := HeroGearRig.player(c,false)
		root.add_child(world)
		var preview := HeroEquipmentPreview.new()
		root.add_child(preview)
		preview.setup(c,eq)
		check(preview._figure.head.get_node("Hair").mesh == world.head.get_node("Hair").mesh,c+" identical geometry")
		check(world.find_children("Lame","MeshInstance3D",true,false).size()==2 and not world.head.get_node("Hair").visible,c+" dual blades + helmet")
		check(not world.chest.get_node("Chest").visible,c+" armour replaces tunic surface")
		if c not in ["Tank","Chasseur"]:
			for i in range(2):
				var hand := world.fores[i] as Node3D
				var grip := hand.get_node("Gear_Weapon") as Node3D
				var palm := (hand.get_node("Fore") as MeshInstance3D)
				var palm_x := palm.position.x + palm.get_aabb().get_center().x
				check(absf(grip.position.x - palm_x) < 0.02,c+" grip aligned with hand")
			var armour := world.find_child("Armure",true,false) as MeshInstance3D
			var helmet := world.find_child("Casque",true,false) as MeshInstance3D
			check(armour != null and helmet != null,c+" armour and helmet attached")
			if armour != null and helmet != null:
				check(armour.mesh != world.chest.get_node("Chest").mesh,c+" distinct armour geometry")
				check(helmet.mesh != hair.mesh,c+" distinct helmet geometry")
		var equipped := _triangles(world)
		check(equipped > 0 and equipped <= 45000,c+" equipped triangle budget: "+str(equipped))
		HeroGearRig.apply(world,eq)
		check(world.find_children("Lame","MeshInstance3D",true,false).size()==2,c+" no duplicate gear")
		HeroGearRig.apply(world,{})
		check(world.find_children("Lame","MeshInstance3D",true,false).is_empty() and world.head.get_node("Hair").visible,c+" reversible gear")
		check(world.chest.get_node("Chest").visible,c+" tunic restored")
		check(save.team[0].equipment==eq,c+" equipment unchanged")
		HeroGearRig.apply(world,{"arme":{"name":"Bâton de bois"},"gants":{"name":"Gants en cuir"},"bottes":{"name":"Bottes en cuir"}})
		check(world.find_child("Baton",true,false)!=null,c+" staff is visible")
		check(not world.fores[0].get_node("Fore").visible and not world.shins[0].get_node("Shin").visible,c+" glove and boot replacement")
		HeroGearRig.apply(world,{})
		check(world.find_child("Baton",true,false)==null and world.fores[0].get_node("Fore").visible and world.shins[0].get_node("Shin").visible,c+" staff, gloves and boots reversible")
		bare.queue_free()
		world.queue_free()
		preview.queue_free()
	check(hairs.size()==6,"six distinct class hair meshes")
	# Instantiate the actual entry points used by gameplay, not just another rig.
	for c in classes:
		save.team = [{"classe":c,"equipment":eq}]
		# Charger après les autoloads, dont Sfx requis par les scènes ISO.
		var explore = load("res://scripts/adventure3d/Adv3DExplorer.gd").new()
		explore.hero_class = c
		root.add_child(explore)
		check(explore._rig != null and explore._rig.get_meta("glb_source","")==HeroGlb.FILES.get(c),c+" actual Aventure 3D explorer")
		var combat := Hero3D.new()
		root.add_child(combat)
		check(combat.setup(c,0.0,true),c+" actual tactical viewport setup")
		await process_frame
		check(combat.ready_ok and combat._model.get_meta("glb_source","")==HeroGlb.FILES.get(c),c+" actual tactical shared model")
		var iso := AdvIsoActor.player(c)
		root.add_child(iso)
		check(iso._inst != null and iso._inst.get_meta("glb_source","")==HeroGlb.FILES.get(c),c+" actual Aventure ISO shared model")
		check(iso._inst.find_children("Lame","MeshInstance3D",true,false).size()==2,c+" ISO equipment preserved")
		iso.play_role("attack")
		iso.queue_free()
		explore.queue_free()
		combat.queue_free()
		await process_frame
	print("Failures: ",fails)
	quit(1 if fails else 0)
