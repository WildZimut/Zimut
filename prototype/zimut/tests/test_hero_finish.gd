extends SceneTree
## Contrat visuel des six héros 2.0. Exécuter avec --headless après import.
const WEAPONS := [
	["Dague","1"],["Épée","1"],["Double épée","1"],["Arc","2"],
	["Marteau","1"],["Hache","1"],["Bâton","1"],["Espadon","2"],
	["Lance","2"],["Marteau","2"],["Hache","2"],["Bâton","2"]
]
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("ÉCHEC ",label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func count_triangles(rig: Node) -> int:
	var total := 0
	for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if not m.is_visible_in_tree(): continue
		var arrays := m.mesh.surface_get_arrays(0)
		var indexes: Variant = arrays[Mesh.ARRAY_INDEX]
		total += (indexes.size() if indexes != null else arrays[Mesh.ARRAY_VERTEX].size())/3
	return total

func check_signature(h: Adv3DHeroRig, cls: String) -> void:
	if cls in ["Chasseur","Heal","Sylvain"]:
		check(h.locks!=null and h.locks.get_bone_count()==2,cls+" mèche articulée")
		h.combat_pose("idle",0.0)
		var rot := h.locks.get_bone_pose_rotation(1)
		h.combat_pose("run",0.25)
		check(rot.angle_to(h.locks.get_bone_pose_rotation(1))>0.02,cls+" mouvement de coiffure")
	if cls in ["Mage","Heal"]:
		var kit := {"arme":{"name":"Bâton"}}
		HeroGearRig.apply(h,kit)
		check(h.find_child("MainLibre",true,false)!=null,cls+" geste du sort")
		for i in range(31):
			h.combat_pose("idle",i/30.0)
			var tip := h.held[1].to_global(Vector3.DOWN*HeroMetalwork.FERRULE)
			check(absf(tip.y-0.004)<0.001,cls+" contact du bâton "+str(tip.y))
		kit.bouclier = {"name":"Bois"}
		HeroGearRig.apply(h,kit)
		check(not h.find_child("MainLibre",true,false) and h.fores[0].get_node("Fore").visible,cls+" reprise du bouclier")
	HeroGearRig.apply(h,{"arme":{"name":"Hache"}})
	for role in ["cast","attack"]:
		h.combat_pose(role,0)
		var prev := h.held[1].global_basis.get_rotation_quaternion()
		for i in range(1,91):
			h.combat_pose(role,i/90.0)
			var now := h.held[1].global_basis.get_rotation_quaternion()
			check(prev.angle_to(now)<0.40,cls+" continuité de la hache "+role)
			prev = now
	HeroGearRig.apply(h,{})

func run() -> void:
	for cls: String in HeroGlb.FILES:
		var h := HeroGearRig.build(cls,{},false)
		root.add_child(h)
		var base := count_triangles(h)
		check_signature(h,cls)
		var hair: Mesh = h.head.get_node("Meches").mesh
		var peak := base
		var worst_grip := 0.0
		var largest_step := 0.0
		var eq := {}
		for key in ["casque","armure","bottes","cape","gants","collier","bague","boucle_oreille","bouclier"]:
			eq[key] = {"name":key,"material":"fer"}
		for weapon: Array in WEAPONS:
			eq.arme = {"name":weapon[0],"type":"Arme ("+weapon[1]+" mains)"}
			var before := eq.duplicate(true)
			HeroGearRig.apply(h,eq)
			check(before==eq,cls+" inventaire")
			check(h.wrists.size()==2 and h.ankles.size()==2,cls+" articulations")
			for part in ["Bague","Boucle","Collier","Casque","Armure","Cape"]:
				check(h.find_children(part,"MeshInstance3D",true,false).size()==1,cls+" exemplaire unique "+part)
			check(h.find_child("Casque",true,false).mesh != h.head.get_node("Hair").mesh,cls+" casque distinct")
			for sk in h.wrists+h.ankles:
				check(sk.get_bone_count()==2 and sk.get_bone_parent(1)==0,cls+" liaison os")
			for part in ["Gant","Botte"]:
				for mesh: MeshInstance3D in h.find_children(part,"MeshInstance3D",true,false):
					var weights: PackedFloat32Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
					var mixed := false
					for i in range(0,weights.size(),4):
						if weights[i]>0.05 and weights[i]<0.95: mixed = true
					check(mixed and mesh.skin!=null,cls+" pondération "+part)
			peak = maxi(peak,count_triangles(h))
			# Certaines coiffures ont plus de triangles que leur casque.
			var light := eq.duplicate(true)
			light.erase("casque")
			for outfit: String in ["armure","départ"]:
				if outfit=="départ": light.erase("armure")
				HeroGearRig.apply(h,light)
				peak = maxi(peak,count_triangles(h))
			HeroGearRig.apply(h,eq)
			var prev := Vector3.ZERO
			for i in range(61):
				h.combat_pose("attack",i/60.0)
				var hand := h.fores[1].to_global(h.palm(1))
				if i>0: largest_step=maxf(largest_step,prev.distance_to(hand))
				prev = hand
				if h.two_handed:
					var other := h.fores[0].to_global(h.palm(0))
					for p: Vector3 in [hand,other]:
						var local := h.held[1].to_local(p)
						worst_grip = maxf(worst_grip,Vector2(local.x,local.z).length())
				elif h.weapon_kind=="bow":
					if i==20:
						var string := h.strings[0].global_position
						check(string.distance_to(hand)<0.012,cls+" contact corde "+str(string.distance_to(hand)))
				else:
					check(h.held[1].global_position.distance_to(hand)<0.001,cls+" poignée")
			var start := h.held[1] if h.held[1] else h.held[0]
			h.combat_pose("walk",0)
			var pos := start.global_position
			h.combat_pose("walk",1)
			check(pos.distance_to(start.global_position)<0.001,cls+" boucle")
			for i in range(30):
				h.animate(1.0/60.0,4.0,0.5)
			check(start.global_transform.is_finite(),cls+" course")
		check(worst_grip<0.015,cls+" deux mains "+str(worst_grip))
		check(largest_step<0.22,cls+" saut de main "+str(largest_step))
		check(peak<=45000,cls+" plafond")
		HeroGearRig.apply(h,{})
		check(count_triangles(h)==base and h.head.get_node("Meches").mesh==hair,cls+" retour intégral")
		check(h.strings.is_empty() and not h.ring and not h.mantle and not h.held[1],cls+" retrait")
		print(cls," base=",base," pic=",peak," écart prise=",snappedf(worst_grip,0.0001)," pas max=",snappedf(largest_step,0.001))
		h.free()
		await process_frame
	print("ÉCHECS : ",failures)
	quit(1 if failures else 0)
