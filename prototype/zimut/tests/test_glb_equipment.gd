extends SceneTree
## The actual imports must remain recognizable after dressing and while idling.
var fails := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("ÉCHEC ", message)
		fails += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for c: String in ["Chasseur","Tank"]:
		var eq := {"arme":{"name":"Arc de chasse" if c=="Chasseur" else "Marteau"},"casque":{"name":"Chaperon en cuir"},"armure":{"name":"Brigandine"},"bottes":{"name":"bottes"},"gants":{"name":"gants"},"cape":{"name":"cape"},"bouclier":{"name":"bouclier"}}
		var before := eq.duplicate(true)
		var view := HeroEquipmentPreview.new()
		root.add_child(view)
		view.size = Vector2(192,308)
		view.setup(c,eq)
		await process_frame
		var rig := view._figure
		check(rig.get_meta("glb_source","") == "res://assets/heroes/"+c+".glb", c+" GLB")
		if c == "Chasseur":
			check(rig.find_children("Corde","MeshInstance3D",true,false).size()==1,c+" string is a real attached mesh")
		var parts := HeroGlb.parts(c)
		var head_width := (parts.Visage as Mesh).get_aabb().size.x
		var boot_width := (parts.BotteL as Mesh).get_aabb().size.x
		check(head_width < (0.58 if c=="Chasseur" else 0.62), c+" finer head silhouette")
		check(boot_width < (0.27 if c=="Chasseur" else 0.35), c+" tapered boot")
		check(is_same(HeroGlb.cel(),HeroGlb.cel()), c+" shared cel material")
		for n in rig.find_children("*","MeshInstance3D",true,false):
			var mesh := n as MeshInstance3D
			if mesh.is_visible_in_tree():
				var paint := mesh.material_override as ShaderMaterial
				check(paint != null and paint.shader == HeroGlb.INK_SHADER, c+" cel paint on "+String(mesh.name))
		var bare_triangles := 0
		for key: String in parts:
			if key in ["Arc","Corde","Carquois","Marteau","Bouclier"]:
				continue
			var mesh: Mesh = parts[key]
			var arrays := mesh.surface_get_arrays(0)
			bare_triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
		check(bare_triangles >= 14000 and bare_triangles <= 18000,c+" smooth base triangle budget: "+str(bare_triangles))
		check(rig.head.get_node("Meches").is_visible_in_tree(), c+" locks")
		rig.combat_pose("idle", 0.0)
		var guard := rig.fores[1].quaternion
		var feet := rig.shins[0].global_position - rig.shins[1].global_position
		check(absf(feet.z) > 0.12, c+" staggered stance")
		for shin in rig.shins:
			check(shin.global_basis.y.dot(Vector3.UP) > 0.999, c+" flat sole")
		rig.combat_pose("idle", 0.5)
		check(guard.angle_to(rig.fores[1].quaternion) < 0.01, c+" repeatable elbow bend")
		rig.combat_pose("attack", 0.49)
		check(guard.angle_to(rig.fores[1].quaternion) > 0.10, c+" release")
		rig.combat_pose("attack", 1.0)
		check(guard.angle_to(rig.fores[1].quaternion) < 0.01, c+" returns to guard")
		rig.animate(0.016, 0.0, 0.0)
		check(absf(rig.hips.position.x) > 0.03, c+" exploration stance")
		var visible := true
		for i in range(60):
			view._process(0.18)
			var inv := view._camera.global_transform.affine_inverse()
			for child in rig.find_children("*","MeshInstance3D",true,false):
				var mesh := child as MeshInstance3D
				if not mesh.is_visible_in_tree():
					continue
				for corner in range(8):
					var pt := inv*(mesh.global_transform*mesh.get_aabb().get_endpoint(corner))
					if absf(pt.x)>view._camera.size*view.size.x/view.size.y/2 or absf(pt.y)>view._camera.size/2:
						visible = false
		check(visible,c+" idle fit")
		for action in ["walk","idle","hit","attack","run","dead"]:
			rig.combat_pose(action,0.5)
		HeroGearRig.apply(rig,{})
		check(rig.head.get_node("Hair").visible and rig.chest.get_node("Chest").visible,c+" undress")
		check(rig.find_child("Arc",true,false)==null and rig.find_child("Corde",true,false)==null and rig.find_child("Bouclier",true,false)==null,c+" empty hands")
		HeroGearRig.apply(rig,eq)
		check(rig.find_children("Arc" if c=="Chasseur" else "Bouclier","MeshInstance3D",true,false).size()==1,c+" unique gear")
		check(eq==before,c+" unchanged inventory")
		HeroGearRig.apply(rig,{"arme":{"name":"Double épée"},"casque":{"name":"Chaperon en cuir"}})
		var blades := rig.find_children("Lame","MeshInstance3D",true,false)
		check(blades.size()==2,c+" alternative gear remains attached")
		for blade: MeshInstance3D in blades:
			var paint := blade.material_override as ShaderMaterial
			check(paint != null and paint.shader == HeroGlb.INK_SHADER and paint.get_shader_parameter("pigment_is_srgb"),c+" alternative gear uses cel paint")
		view.free()
	print("ÉCHECS : ",fails)
	quit(1 if fails else 0)
