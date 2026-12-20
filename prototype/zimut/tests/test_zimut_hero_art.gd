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
	var eq := {"arme":{"name":"Double épée"},"casque":{"name":"Casque en cuir"},"cape":{"name":"Cape de tissu"},"armure":{"name":"Armure en cuir"}}
	var save := {"zimut2_roster":true,"team":[]}
	gm.active_save = save
	for c in classes:
		var bare := HeroGearRig.build(c,{},false)
		root.add_child(bare)
		check(bare.get_meta("art_generation",0)==2 and bare.get_meta("hero_class","")==c,c+" generation")
		check(bare.find_children("Lame","MeshInstance3D",true,false).is_empty() and bare.find_child("Casque",true,false)==null,c+" starts without gear")
		var hair := bare.head.get_node("Hair") as MeshInstance3D
		hairs[hair.mesh.get_instance_id()] = true
		check((bare.eyes.get_child(0) as MeshInstance3D).mesh != null, c+" eyes mesh")
		var budget := _triangles(bare)
		check(budget <= 18000 and budget > 2500,c+" triangle budget: "+str(budget))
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
		HeroGearRig.apply(world,eq)
		check(world.find_children("Lame","MeshInstance3D",true,false).size()==2,c+" no duplicate gear")
		HeroGearRig.apply(world,{})
		check(world.find_children("Lame","MeshInstance3D",true,false).is_empty() and world.head.get_node("Hair").visible,c+" reversible gear")
		check(world.chest.get_node("Chest").visible,c+" tunic restored")
		check(save.team[0].equipment==eq,c+" equipment unchanged")
		bare.queue_free()
		world.queue_free()
		preview.queue_free()
	check(hairs.size()==6,"six distinct class hair meshes")
	# Instantiate the actual entry points used by gameplay, not just another rig.
	save.team = [{"classe":"Chasseur","equipment":eq}]
	var explore := Adv3DExplorer.new()
	explore.hero_class = "Chasseur"
	root.add_child(explore)
	check(explore._rig != null and explore._rig.get_meta("art_generation",0)==2,"actual Aventure 3D explorer")
	var combat := Hero3D.new()
	root.add_child(combat)
	check(combat.setup("Chasseur",0.0,true),"actual tactical viewport setup")
	await process_frame
	check(combat.ready_ok and combat._model.get_meta("art_generation",0)==2,"actual tactical shared model")
	explore.queue_free()
	combat.queue_free()
	await process_frame
	print("Failures: ",fails)
	quit(1 if fails else 0)
