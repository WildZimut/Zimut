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

func check_hand(h: Adv3DHeroRig, cls: String) -> void:
	for i in range(2):
		var sk := h.wrists[i]
		var hand := h.fores[i].get_node("Fore") as MeshInstance3D
		var arrays := hand.mesh.surface_get_arrays(0)
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var used := {}
		for j in range(joints.size()):
			if weights[j]>0.01: used[joints[j]]=true
		check(used.size()==13,cls+" poids actifs de la main "+str(i))
		check(sk.get_bone_parent(2)==1,cls+" prise")
		for j in range(5):
			check(sk.get_bone_parent(j+3)==2 and sk.get_bone_parent(j+8)==j+3,cls+" phalanges "+str(j))
	var side := 0 if cls=="Chasseur" else 1
	var sk := h.wrists[side]
	var previous := Quaternion.IDENTITY
	for tick in range(61):
		h.combat_pose("attack",tick/60.0)
		var grip := sk.get_bone_global_pose(2)
		var rotation := grip.basis.get_rotation_quaternion()
		if tick>0: check(rotation.angle_to(previous)<0.48,cls+" continuité de la prise "+str(tick))
		previous = rotation
		check(grip.origin.distance_to(h.held[side].position)<0.001,cls+" centre de paume")
		check(grip.basis.y.dot(h.held[side].basis.y.normalized())>0.999,cls+" axe de prise")
	if cls in ["Heal","Mage"]:
		h.combat_pose("idle",0.0)
		var relaxed := h.wrists[0].get_bone_pose_rotation(8)
		h.combat_pose("cast",0.54)
		check(relaxed.angle_to(h.wrists[0].get_bone_pose_rotation(8))>0.3,cls+" main ouverte au lancer")
	if cls=="Chasseur":
		h.combat_pose("attack",0.34)
		var index := h.wrists[1].get_bone_pose_rotation(8)
		h.combat_pose("attack",0.55)
		check(index.angle_to(h.wrists[1].get_bone_pose_rotation(8))>0.61,"index ouvert à la décoche")

# Le volume du marteau doit rester du côté extérieur de l'épaulière.
func check_hammer(h: Adv3DHeroRig) -> void:
	var hammer := h.held[1].get_node("Arme") as MeshInstance3D
	for role in ["idle","walk","run","attack","dodge","hit","cast"]:
		for tick in range(61):
			h.combat_pose(role,tick/60.0)
			var steel := hammer.to_global(Vector3(0,-0.413,0))
			var shoulder := h.arms[1].global_position
			check(steel.distance_to(shoulder)>0.42, "marteau et épaule "+role+" "+str(tick))
			check(steel.distance_to(h.head.to_global(Vector3(0,0.22,0)))>0.54,"marteau et tête "+role+" "+str(tick))

func _check_stance(h: Adv3DHeroRig, cls: String) -> void:
	for role: String in ["attack", "cast", "volley", "ranged"]:
		h.combat_pose(role, 0.0)
		var home := h.hips.transform
		var anchors: Array[Vector3] = []
		var back := 0.0
		for t: float in [0.31, 0.42, 0.49, 0.58, 0.67]:
			h.combat_pose(role, t)
			if t == 0.31:
				back = h.hips.position.z
			if t == 0.58:
				check(h.hips.position.z > back, cls + " transfert de poids " + role)
			for side in range(2):
				var sk := h.ankles[side]
				var pos := h.shins[side].to_global(sk.get_bone_rest(1).origin)
				if anchors.size() < 2:
					anchors.append(pos)
				check(pos.distance_to(anchors[side]) < 0.002, cls + " appui stable " + role)
				var up := h.shins[side].global_basis * Basis(sk.get_bone_pose_rotation(1)).y
				check(up.dot(Vector3.UP) > 0.999, cls + " semelle à plat " + role)
		var span := anchors[1] - anchors[0]
		check(span.x > 0.49 and span.z < -0.21, cls + " jambes décalées " + role)
		if cls == "Chasseur":
			check(span.x > 0.62 and span.z < -0.36, "appuis de tir ouverts " + role)
		h.combat_pose(role, 1.0)
		check(h.hips.transform.is_equal_approx(home), cls + " retour de frappe " + role)


func _check_spell(h: Adv3DHeroRig, cls: String) -> void:
	var spell: String = {"Chasseur": "Tir précis", "Tank": "Charge", "Assassin": "Fente",
		"Heal": "Prière", "Mage": "Boule de feu", "Sylvain": "Ronce"}[cls]
	var role := "attack" if cls in ["Chasseur", "Tank", "Assassin"] else "cast"
	h.combat_pose(role, 0.49)
	var ordinary := h.chest.global_transform
	h.combat_pose(role, 0.49, 1.0, spell)
	check(not ordinary.is_equal_approx(h.chest.global_transform), cls + " geste propre au sort")
	for frame in range(41):
		h.combat_pose(role, frame / 40.0, 1.0, spell)
		check(h.head.global_transform.is_finite(), cls + " squelette fini")
		if cls == "Chasseur" and frame >= 12 and frame <= 26:
			check(h.shins[1].global_position.y < 0.16, "genou arrière abaissé")
			for i in range(2):
				var sk := h.ankles[i]
				var pivot := sk.get_bone_rest(1).origin
				var rot := Basis(sk.get_bone_pose_rotation(1))
				var low := INF
				for point in h._soles[i]:
					low = minf(low, h.shins[i].to_global(pivot + rot * (point - pivot)).y)
				check(absf(low) < 0.002, "pointe et pied avant au sol")
	h.combat_pose("idle", 0.3)
	var back := h.torso.rotation.x
	h.combat_pose("idle", 0.3, 1.0, "", 0.07)
	check(h.torso.rotation.x > back + 0.1, cls + " garde fatiguée")
	h.combat_pose("idle", 0.3)
	check(is_equal_approx(h.torso.rotation.x, back), cls + " garde restaurée après soin")


func check_portrait(h: Adv3DHeroRig, cls: String) -> void:
	var face := h.head.get_node("HeadMesh") as MeshInstance3D
	var gaze := h.eyes.get_node("EyesMesh") as MeshInstance3D
	check(face.mesh.get_surface_count() == 1 and gaze.mesh == HeroGlb.parts(cls).Regard, cls+" surfaces de portrait")
	var twin := HeroGearRig.build(cls, {}, false)
	check(twin.head.get_node("HeadMesh").mesh == face.mesh, cls+" portrait partagé")
	h.combat_pose("attack", 0.31)
	check(h.eyes.scale.y < 0.96 and twin.eyes.scale == Vector3.ONE, cls+" concentration individuelle")
	h.combat_pose("idle", 0.12, 1.0, "", 0.08)
	check(h.eyes.scale.y < 0.9, cls+" fatigue")
	h.combat_pose("dead", 0.8)
	check(h.eyes.scale.y < 0.10, cls+" paupières closes")
	h.combat_pose("idle", 0.0)
	check(h.eyes.scale == Vector3.ONE, cls+" retour du regard")
	twin.free()
	for node: MeshInstance3D in h.find_children("*","MeshInstance3D",true,false):
		var mat := node.material_override as ShaderMaterial
		check(bool(mat.get_shader_parameter("atelier")),cls+" rendu "+node.name)
	var hunter := cls=="Chasseur"
	var weapon: String = {"Tank":"Marteau","Chasseur":"Arc","Heal":"Bâton","Mage":"Bâton","Sylvain":"Hache","Assassin":"Double épée"}[cls]
	var kit := {"armure":{"name":"cuir" if hunter else "fer"},"arme":{"name":weapon}}
	if cls in ["Tank","Sylvain"]: kit.bouclier = {"name":"fer"}
	HeroGearRig.apply(h,kit)
	_check_stance(h,cls)
	_check_spell(h,cls)
	check_hand(h,cls)
	if cls=="Tank": check_hammer(h)
	var source := HeroGlb.parts(cls)
	for pad in h.find_children("Spalliere","MeshInstance3D",true,false):
		if source.has("Spalliere"): check(pad.mesh==source.Spalliere,cls+" épaulière de classe")
	check(h.find_children("Spalliere","MeshInstance3D",true,false).size()==2,cls+" épaules")
	if hunter:
		check(h.find_child("Arc",true,false).mesh==source.Arc,"arc sculpté")
		var last := Quaternion.IDENTITY
		var worst := 0.0
		for i in range(121):
			var t := i/120.0
			h.combat_pose("attack",t)
			var q := h.fores[1].global_basis.orthonormalized().get_rotation_quaternion()
			if i>0: worst = maxf(worst,last.angle_to(q))
			last = q
			check(h.nocked_arrow.visible==(t>=0.205 and t<0.49),"flèche sur la corde "+str(i))
			for j in range(2):
				var end := HeroMetalwork.NOCK
				if j==1: end.y *= -1.0
				check(h.strings[j].to_global(Vector3.UP).distance_to(h.held[0].to_global(end))<0.001,"encoche "+str(j))
		check(worst<0.25,"continuité du tir "+str(worst))
		h.combat_pose("attack",0.31)
		h.animate(1.0/60,1.0,0.0)
		check(not h.nocked_arrow.visible,"flèche rangée en aventure")
	elif cls=="Assassin":
		check(h.find_children("Lame","MeshInstance3D",true,false).size()==2,"deux lames")
	elif cls in ["Mage","Heal"]:
		check(h.find_child("Baton",true,false)!=null,cls+" bâton équipé")
	elif cls=="Sylvain":
		check(h.find_child("Arme",true,false)!=null and h.held[0]!=null,"hache et bouclier")
	else:
		check(h.find_child("Arme",true,false).mesh==source.Marteau,"marteau sculpté")
		check(h.find_child("Bouclier",true,false).mesh==source.Bouclier,"bouclier sculpté")
	HeroGearRig.apply(h,{})
	check(not h.nocked_arrow and not h.find_child("Spalliere",true,false),cls+" retrait de la tenue")

func run() -> void:
	for cls: String in HeroGlb.FILES:
		var h := HeroGearRig.build(cls,{},false)
		root.add_child(h)
		var base := count_triangles(h)
		check_signature(h,cls)
		check_portrait(h,cls)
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
				var count := 13 if sk in h.wrists else 2
				check(sk.get_bone_count()==count and sk.get_bone_parent(1)==0,cls+" liaison os")
			for part in ["Gant","Botte"]:
				for mesh: MeshInstance3D in h.find_children(part,"MeshInstance3D",true,false):
					var weights: PackedFloat32Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
					var mixed := false
					for i in range(0,weights.size(),4):
						if weights[i]>0.05 and weights[i]<0.95: mixed = true
					check(mixed and mesh.skin!=null,cls+" pondération "+part)
			if h.nocked_arrow: h.combat_pose("attack",0.33)
			peak = maxi(peak,count_triangles(h))
			# Certaines coiffures ont plus de triangles que leur casque.
			var light := eq.duplicate(true)
			light.erase("casque")
			var outfits := ["armure","départ"]
			outfits.insert(1,"cuir")
			for outfit: String in outfits:
				if outfit=="cuir": light.armure = {"name":"cuir","material":"cuir"}
				if outfit=="départ": light.erase("armure")
				HeroGearRig.apply(h,light)
				if h.nocked_arrow: h.combat_pose("attack",0.33)
				peak = maxi(peak,count_triangles(h))
			HeroGearRig.apply(h,eq)
			var prev := Vector3.ZERO
			var hammer: MeshInstance3D
			if cls=="Tank" and h.weapon_kind=="mace":
				hammer = h.held[1].get_node("Arme") as MeshInstance3D
				check(hammer.position.is_zero_approx(), "Tank marteau centré sur la prise")
			for i in range(61):
				h.combat_pose("attack",i/60.0)
				if hammer:
					# La tête du marteau occupe l'extrémité -Y du maillage.
					var steel := -hammer.global_basis.y.normalized()
					var wrist := h.wrists[1]
					var thumb := wrist.get_bone_global_pose(wrist.find_bone("thumb")).origin
					var little := wrist.get_bone_global_pose(wrist.find_bone("little")).origin
					check(steel.dot(wrist.global_basis*(thumb-little))>0.0,"Tank acier côté pouce")
				check(h.ring.transform.is_equal_approx(h.wrists[1].get_bone_global_pose(5)),cls+" bague sur l'annulaire")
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
