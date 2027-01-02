class_name HeroGlb
extends RefCounted
## Corps en coordonnées du personnage (+Z avant). Les nouvelles armes et
## épaulières du duo sont modélisées dans le repère local de leur point de prise.
## Keep the existing action rig and equipment sockets, including two-bone fabric.
const FILES := {
	"Chasseur": "res://assets/heroes/Chasseur.glb",
	"Tank": "res://assets/heroes/Tank.glb",
	"Assassin": "res://assets/heroes/Assassin.glb",
	"Heal": "res://assets/heroes/Heal.glb",
	"Mage": "res://assets/heroes/Mage.glb",
	"Sylvain": "res://assets/heroes/Sylvain.glb",
}
## Separate optional items, loaded only when dressing a hero.
const GEAR_FILES := {
	"Assassin": "res://assets/heroes/AssassinGear.glb",
	"Heal": "res://assets/heroes/HealGear.glb",
	"Mage": "res://assets/heroes/MageGear.glb",
	"Sylvain": "res://assets/heroes/SylvainGear.glb",
}
## Widths of the meshes at the shared shoulder and hip joint heights.
## Keep in sync with docs/zimut2/generate_heroes_v4.py and docs/zimut2/generate_heroes_duo_v4.py.
const WIDTHS := {
	"Chasseur": Vector2(0.233, 0.113),
	"Tank": Vector2(0.402, 0.166),
	"Assassin": Vector2(0.252, 0.114),
	"Heal": Vector2(0.237, 0.126),
	"Mage": Vector2(0.294, 0.136),
	"Sylvain": Vector2(0.282, 0.128),
}
static var _parts: Dictionary = {}
static var _skins: Dictionary = {}
static var _tucked: Dictionary = {}
static var _ink_materials: Dictionary = {}
const INK_SHADER := preload("res://scripts/adventure3d/hero_ink.gdshader")

## Cache one shared material per palette/ink variant. Geometry and skin stay
## shared; equipment variants only select a different tint.
static func cel(pigment_srgb: bool = false, tint: Color = Color.WHITE, use_pigment: bool = true, ink: float = 0.55, atelier: bool = false) -> ShaderMaterial:
	var key := [pigment_srgb, tint, use_pigment, ink, atelier]
	if not _ink_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = INK_SHADER
		mat.set_shader_parameter("pigment_is_srgb", pigment_srgb)
		mat.set_shader_parameter("tint_srgb", Vector3(tint.r, tint.g, tint.b))
		mat.set_shader_parameter("use_pigment", use_pigment)
		mat.set_shader_parameter("ink_strength", ink)
		mat.set_shader_parameter("atelier", atelier)
		mat.set_shader_parameter("front_bias", 0.0)
		_ink_materials[key] = mat
	return _ink_materials[key]


static func parts(classe: String) -> Dictionary:
	return _meshes(FILES[classe])

static func _meshes(path: String) -> Dictionary:
	if not _parts.has(path):
		var scene := load(path) as PackedScene
		var model := scene.instantiate()
		var meshes := {}
		for child in model.get_children():
			if child is MeshInstance3D:
				meshes[String(child.name)] = _paint(child.mesh, String(child.name), path.get_file().get_basename())
		model.free()
		_parts[path] = meshes
	return _parts[path]

static func attach(parent: Node3D, source: Mesh, pivot: Vector3, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = source
	node.material_override = cel(false,Color.WHITE,true,0.0 if label == "EyesMesh" else 0.55,true)
	node.position = -pivot
	parent.add_child(node)
	return node

static func cloth(parent: Node3D, source: Mesh, pivot: Vector3, joint_y: float, sleeve: bool, fabric: MeshInstance3D = null) -> Skeleton3D:
	var key := source.get_instance_id()
	if not _skins.has(key):
		var a := source.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in range(vertices.size()):
			vertices[i] -= pivot
			var radius := 0.28 if fabric else 0.095
			var w := 1.0 - smoothstep(joint_y - radius, joint_y + radius, vertices[i].y)
			bones.append_array(PackedInt32Array([0,1,0,0]))
			weights.append_array(PackedFloat32Array([1.0-w,w,0.0,0.0]))
		a[Mesh.ARRAY_VERTEX] = vertices
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0,source.surface_get_material(0))
		_skins[key] = mesh
	var sk := Skeleton3D.new()
	sk.name = "FabricSkeleton"
	parent.add_child(sk)
	sk.add_bone("upper")
	sk.add_bone("lower")
	sk.set_bone_parent(1,0)
	sk.set_bone_rest(0,Transform3D.IDENTITY)
	sk.set_bone_rest(1,Transform3D(Basis.IDENTITY,Vector3(0,joint_y,0)))
	sk.reset_bone_poses()
	var m := fabric
	if m:
		m.mesh = _skins[key]
	else:
		m = attach(parent,_skins[key],Vector3.ZERO,"ContinuousSleeve" if sleeve else "ContinuousTrousers")
	m.skin = sk.create_skin_from_rest_transforms()
	m.skeleton = m.get_path_to(sk)
	return sk

static func populate(rig: Adv3DHeroRig, classe: String) -> void:
	var p := parts(classe)
	rig.set_meta("glb_source",FILES[classe])
	var hips := Adv3DHeroModel.H_HIPS
	var chest := Adv3DHeroModel.H_CHEST
	var neck := Adv3DHeroModel.H_NECK
	var eyes := Vector3(0,1.60+0.23*(0.94 if classe=="Chasseur" else 0.93),0.24*(0.90 if classe=="Chasseur" else 0.89))
	var h := Adv3DHeroModel._joint(rig,"Hips",hips,Vector3.ZERO)
	var t := Adv3DHeroModel._joint(h,"Torso",hips,hips)
	var c := Adv3DHeroModel._joint(t,"Chest",chest,hips)
	var head := Adv3DHeroModel._joint(c,"Head",neck,chest)
	var e := Adv3DHeroModel._joint(head,"Eyes",eyes,neck)
	Adv3DHeroModel._joint(h,"Cape",Adv3DHeroModel.H_CAPE,hips)
	Adv3DHeroModel._joint(c,"Pack",Adv3DHeroModel.H_PACK,chest)
	attach(h,p.Bassin,hips,"Pelvis")
	var art := HeroMetalwork.new(classe)
	art.piece(c,"Chest","base/coat",func():
		art.include_mesh(p.Pourpoint,chest,"")
		art.tunic(false))
	attach(c,p.Col,chest,"Col")
	attach(c,p.Ceinture,chest,"Ceinture")
	art.piece(head,"HeadMesh","base/portrait",func():
		art.include_mesh(p.Visage,Vector3.ZERO,"")
		HeroCrests.features(art)).position = -neck
	art.piece(head,"Hair","base/hair",func():
		art.include_mesh(p.Chevelure,Vector3.ZERO,"")
		HeroCrests.draw(art)).position = -neck
	attach(head,p.Meches,neck,"Meches")
	attach(e,p.Regard,eyes,"EyesMesh")
	if p.has("Queue"):
		var tail := attach(head,p.Queue,neck,"Queue")
		var pivot_y: float = {"Chasseur":0.55,"Heal":0.026,"Sylvain":0.63}[classe]
		tail.position = Vector3.ZERO
		rig.locks = cloth(head,p.Queue,neck,pivot_y,false,tail)
	for sign_x: float in [-1.0,1.0]:
		var suffix := "L" if sign_x < 0 else "R"
		var widths: Vector2 = WIDTHS[classe]
		var shoulder := Vector3(sign_x*widths.x,1.49,0)
		var elbow := shoulder + Vector3(0,-0.30,0)
		var hip := Vector3(sign_x*widths.y,0.95,0)
		var knee := Vector3(hip.x,0.52,0)
		var arm := Adv3DHeroModel._joint(c,"Arm"+suffix,shoulder,chest)
		var fore := Adv3DHeroModel._joint(arm,"Forearm"+suffix,elbow,shoulder)
		var leg := Adv3DHeroModel._joint(h,"Leg"+suffix,hip,hips)
		var shin := Adv3DHeroModel._joint(leg,"Shin"+suffix,knee,hip)
		rig.sleeve_skeletons.append(cloth(arm,p["Manche"+suffix],shoulder,-0.30,true))
		rig.trouser_skeletons.append(cloth(leg,p["Jambe"+suffix],hip,-0.43,false))
		rig.wrists.append(_limb(art,fore,p["Poignet"+suffix],elbow,sign_x,true))
		rig.ankles.append(_limb(art,shin,p["Botte"+suffix],knee,sign_x,false))
	rig.setup()

## Une fois par ressource. Conserver les pigments de l'artiste et dessiner des
## ombres de contact (racines, menton, sous la ceinture et revers de manche).
static func _paint(source: Mesh, label: String, hero: String) -> Mesh:
	var a := source.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var eye_height := 1.0
	if label == "Regard":
		# Ouverture propre à chaque expression. Le pivot du clignement reste inchangé.
		eye_height = {"Tank":1.17, "Chasseur":1.11, "Assassin":1.14,
			"Heal":1.065, "Mage":1.18, "Sylvain":1.09}.get(hero, 1.0)
	for i in range(pos.size()):
		var p := pos[i]
		var shadow := 0.0
		var c := colors[i]
		match label:
			"Regard":
				# Courber ensemble le blanc, les cils et les différentes couches de l’iris.
				# Garder la commissure près du nez et le bout du trait à la tempe.
				var u := clampf((absf(p.x)-0.036)/0.17, 0.0, 1.0)
				var curve := 1.99 if hero == "Chasseur" else (1.75 if hero == "Tank" else 1.79)
				var dx := 0.007 * sin(PI*u) * (2.0*u-0.8) * signf(p.x)
				var dy := (p.y-1.813)*(eye_height-1.0)*sin(PI*u)
				p.z += 0.002 - curve*dx*(2.0*p.x+dx) - 0.06*dy
				p.x += dx
				p.y += dy
				# Bord supérieur ombré, anneau inférieur lumineux, reflets blancs préservés.
				if c.g < 0.78:
					var light := 1.0-smoothstep(1.778,1.83,p.y)
					var tint := c.s*minf(1.0,c.v*4.0)
					c *= Color(1.0,1.02,1.08).lerp(Color(1.34,1.41,1.32),light*tint)
					shadow = 0.29*smoothstep(1.809,1.84,p.y)
			"Visage":
				var front := smoothstep(0.10,0.18,p.z)
				var cheek := (1.0-smoothstep(0.0,0.068,absf(p.y-1.746))) * front
				var skin := smoothstep(0.12,0.41,c.r)*(1.0-smoothstep(0.55,0.87,c.b))
				cheek *= skin*smoothstep(0.035,0.132,absf(p.x))
				c = c.lerp(Color(0.89,0.135,0.103),0.29*cheek)
				var socket := Vector2((absf(p.x)-0.12)*7.5,(p.y-1.832)*14.0)
				shadow = 0.28*smoothstep(1.841,1.98,p.y)+0.23*(1.0-smoothstep(1.606,1.729,p.y))
				shadow += 0.23*front*skin*(1.0-smoothstep(0.4,1.0,socket.length()))
				# La pointe se détache par un petit plan clair, sans rougir tout le nez.
				var tip := front*(1.0-smoothstep(0.009,0.034,Vector2(p.x+0.006,p.y-1.756).length()))
				c = c.lerp(Color(1.0,0.705,0.407),tip*skin*0.52)
				# Adoucir l'arête du nez sans déplacer les yeux ou la barbe.
				var nose := smoothstep(0.24,0.28,p.z)*(1.0-smoothstep(0.024,0.062,absf(p.x)))
				p.z -= 0.013*nose*(1.0-smoothstep(0.032,0.073,absf(p.y-1.776)))
			"Chevelure","Meches","Queue":
				# Les mèches basses prennent la couleur froide des ombres. Les arêtes
				# supérieures attrapent un reflet plus chaud, également visible de dos.
				var ridge := smoothstep(-0.15,0.81,ns[i].y)
				shadow = 0.38*(1.0-smoothstep(1.727,2.165,p.y)) + 0.26*(1.0-ridge)
				var sheen := 1.0-smoothstep(0.012,0.085,absf(p.y-2.058+0.063*sin(12.0*p.x+1.5*p.z)))
				var pearl := Color(0.69,0.44,0.93) if hero == "Assassin" else Color(1.0,0.77,0.405)
				c = c.lerp(pearl, (0.03+0.17*ridge)*sheen)
				c.b += 0.026*(1.0-ridge)
			"Pourpoint","Col","ArmureOption":
				shadow = 0.55*smoothstep(1.385,1.59,p.y)+0.40*(1.0-smoothstep(0.957,1.228,p.y))
				# Deux plis convergent au-dessus de la ceinture. Ombre
				# intégrée au vêtement, y compris au dos.
				var fold := smoothstep(0.1,0.18,absf(p.z))*(1.0-smoothstep(1.18,1.36,p.y))
				shadow += 0.14*fold*(1.0+sin(54.0*p.y-22.0*absf(p.x)))
			"JambeL","JambeR":
				shadow = 0.37*smoothstep(0.646,0.89,p.y)+0.28*(1.0-smoothstep(0.43,0.55,p.y))
			"MancheL","MancheR":
				shadow = 0.37*(1.0-smoothstep(1.208,1.365,p.y))
				shadow += 0.21*(1.0-smoothstep(0.016,0.068,absf(p.y-1.42+0.19*p.z)))
			"Spalliere","Cuirasse","Arc","Marteau","Bouclier":
				if c.r>0.48 or c.b>c.r*1.35:
					c.a = 0.08 if c.r>0.48 else 0.53
				if label=="Cuirasse": shadow = 0.52*smoothstep(1.29,1.62,p.y)
				if label=="Spalliere": shadow = 0.37*(1.0-smoothstep(-0.11,0.13,p.y))
			"Ceinture":
				if c.r>0.42: c.a = 0.0
			_: return source
		colors[i] = c*Color(1.0-shadow,1.0-shadow*1.07,1.0-shadow*0.68,1.0)
		pos[i] = p
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	result.surface_set_material(0,source.surface_get_material(0))
	return result

## La paume et les doigts partagent une seule surface avec le poignet.
## Chaque doigt possède une base et une articulation de flexion distale.
## Pivots en coordonnées de la prise définie dans duo_hands.py.
static func _hand_joints(sk: Skeleton3D, side: float, wrist: Vector3, size: float) -> void:
	var center := Vector3(side*0.058,-0.281,0.076)
	sk.add_bone("grip")
	sk.set_bone_parent(2,1)
	sk.set_bone_rest(2,Transform3D(Basis.IDENTITY,center-wrist))
	var names := ["index","middle","ring","little","thumb"]
	for j in range(10):
		var finger := j%5
		var height: float = [0.054,0.016,-0.022,-0.057,0.051][finger]
		var base := Vector3(side*0.061,height,0.005)
		var end := Vector3(side*0.009,height,0.06)
		if finger==4:
			base = Vector3(-side*0.059,height,-0.01)
			end = Vector3(-side*0.062,height,0.064)
		var joint := sk.add_bone(names[finger]+("_tip" if j>=5 else ""))
		sk.set_bone_parent(joint,3+finger if j>=5 else 2)
		sk.set_bone_rest(joint,Transform3D(Basis.IDENTITY,(end-base if j>=5 else base)*size))

## Main nue et gantée ou pied chaussé et nu partagent le même squelette
## et le même pivot après un échange d’équipement.
static func _limb(art: HeroMetalwork, joint: Node3D, source: Mesh, pivot: Vector3, side: float, hand: bool) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Wrist" if hand else "Ankle"
	joint.add_child(sk)
	var axis := Vector3(side*0.054,-0.218,0.032) if hand else Vector3(side*0.066,-0.342,0.0)
	sk.add_bone("root")
	sk.add_bone("hand" if hand else "foot")
	sk.set_bone_parent(1,0)
	sk.set_bone_rest(1,Transform3D(Basis.IDENTITY,axis))
	if hand:
		_hand_joints(sk,side,axis,HeroMetalwork.HAND_SCALE[art.hero])
	sk.reset_bone_poses()
	_limb_mesh(art,joint,source,pivot,side,hand,sk,"")
	return sk

static func _limb_mesh(art: HeroMetalwork, parent: Node3D, source: Mesh, pivot: Vector3, side: float, hand: bool, sk: Skeleton3D, kind: String, casting: bool = false) -> void:
	var dressed := not kind.is_empty()
	var label := ("Gant" if hand else "Botte") if dressed else ("Fore" if hand else "Shin")
	var style := label+kind+str(side)
	if casting:
		style += "/casting"
		label = "MainLibre" if not dressed else "Gant"
	var m := art.piece(parent,label,style,func():
		art.include_mesh(source,pivot,("gants" if hand else "bottes") if dressed else "")
		if hand: art.bracer(side,pivot,dressed)
		else: art.boot(side,pivot,dressed))
	var key := m.mesh.get_instance_id()
	if not _skins.has(key):
		var a := m.mesh.surface_get_arrays(0)
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var y := sk.get_bone_rest(1).origin.y
		var radius := 0.039 if hand else 0.056
		# L'import glTF inverse V. Lire le masque avant les vertex du
		# brassard ajouté par include_mesh. Le maillage final ne garde pas les UV.
		var tags := PackedVector2Array()
		if hand and sk.get_bone_count()>2:
			tags = source.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for idx in range(vertices.size()):
			if idx<tags.size() and tags[idx].x>=1.9:
				var joint := floori(tags[idx].x+0.01)
				var influence := clampf(tags[idx].y,0,1)
				bones.append_array([sk.get_bone_parent(joint),joint,0,0])
				weights.append_array([1.0-influence,influence,0.0,0.0])
				continue
			var w := smoothstep(y-radius,y+radius,vertices[idx].y)
			bones.append_array([0,1,0,0])
			weights.append_array([w,1.0-w,0.0,0.0])
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		_skins[key] = mesh
	m.mesh = _skins[key]
	m.skin = sk.create_skin_from_rest_transforms()
	m.skeleton = m.get_path_to(sk)

static func dress(rig: Adv3DHeroRig, slot: String, kind: String, gesture: bool = false) -> bool:
	var classe := String(rig.get_meta("hero_class"))
	var art := HeroMetalwork.new(classe,kind)
	var label := slot.capitalize()
	var id := slot+"/"+kind
	match slot:
		"casque":
			rig.head.get_node("Hair").hide()
			# Les mèches basses et la barbe restent en place sous la coiffe.
			if not _tucked.has(classe):
				var hair := (parts(classe).Meches as Mesh).surface_get_arrays(0)
				var locks: PackedVector3Array = hair[Mesh.ARRAY_VERTEX]
				for i in range(locks.size()):
					var f := 1.0-0.56*smoothstep(1.845,1.97,locks[i].y)
					locks[i] *= Vector3(f,1.0,f)
					locks[i].y = minf(locks[i].y,2.185)
				hair[Mesh.ARRAY_VERTEX] = locks
				var tucked := ArrayMesh.new()
				tucked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,hair)
				_tucked[classe] = tucked
			rig.head.get_node("Meches").mesh = _tucked[classe]
			var n := HeroGearRig._slot(rig.head,label)
			art.piece(n,label,id,art.helmet).position = -Adv3DHeroModel.H_NECK
		"armure":
			rig.chest.get_node("Chest").hide()
			var n := HeroGearRig._slot(rig.chest,label)
			var tailored := (classe=="Tank" and kind=="fer") or (classe=="Chasseur" and kind=="cuir")
			var body: Mesh = _meshes(GEAR_FILES[classe]).ArmureOption if GEAR_FILES.has(classe) else parts(classe).Pourpoint
			art.piece(n,label,id,func():
				art.include_mesh(body,Adv3DHeroModel.H_CHEST,slot)
				if tailored:
					art.include_mesh(parts(classe).Cuirasse,Adv3DHeroModel.H_CHEST,"")
				else:
					art.tunic(true))
			for arm in rig.arms:
				var socket := HeroGearRig._slot(arm,"Shoulder")
				if tailored:
					attach(socket,parts(classe).Spalliere,Vector3.ZERO,"Spalliere")
				else:
					var side := signf(arm.position.x)
					art.piece(socket,"Spalliere","shoulder/"+kind+str(side),art.shoulder.bind(side))
		"gants","bottes":
			var hand := slot=="gants"
			for i in range(2):
				var side := -1.0 if i==0 else 1.0
				var joint := rig.fores[i] if hand else rig.shins[i]
				var sk := rig.wrists[i] if hand else rig.ankles[i]
				var width: Vector2 = WIDTHS[classe]
				var pivot := Vector3(side*width.x,1.19,0) if hand else Vector3(side*width.y,0.52,0)
				var casting := gesture and hand and i == 0
				var source: Mesh = parts(classe)[("Poignet" if hand else "Botte")+("L" if i==0 else "R")]
				if casting:
					source = _meshes(GEAR_FILES[classe]).PoignetOption
				joint.get_node("Fore" if hand else "Shin").hide()
				_limb_mesh(art,HeroGearRig._slot(joint,label),source,pivot,side,hand,sk,kind,casting)
		"cape":
			# Suspension aux épaules plutôt qu'au bassin.
			rig.mantle = HeroGearRig._slot(rig.chest,label)
			rig.mantle.position = Vector3(0,0.315,-HeroMetalwork.FIT[classe].y)
			var cape := art.piece(rig.mantle,label,id,art.mantle)
			rig.hem = cloth(rig.mantle,cape.mesh,rig.mantle.position,-0.46,false,cape)
		_: return false
	return true

static func has_gesture(classe: String, look: Dictionary, eq: Dictionary) -> bool:
	return classe in ["Heal","Mage"] and look.weapon=="staff" and not look.shield and not ItemRules.is_two_handed(eq.arme)

static func equip(rig: Adv3DHeroRig, eq: Dictionary, look: Dictionary) -> void:
	var classe := String(rig.get_meta("hero_class"))
	var art := HeroMetalwork.new(classe)
	if not (eq.get("collier",{}) as Dictionary).is_empty():
		art.piece(HeroGearRig._slot(rig.chest,"Pendant"),"Collier","collar",art.necklace)
	if not (eq.get("boucle_oreille",{}) as Dictionary).is_empty():
		art.piece(HeroGearRig._slot(rig.head,"Earring"),"Boucle","ear",art.earring)
	if not (eq.get("bague",{}) as Dictionary).is_empty():
		rig.ring = HeroGearRig._slot(rig.fores[1],"Ring")
		art.piece(rig.ring,"Bague","ring",art.ring)
	if look.shield:
		var material := EquipmentLook.material_kind(eq.bouclier)
		var shield := HeroMetalwork.new(classe,material)
		var socket := HeroGearRig._slot(rig.fores[0],"Shield")
		if classe=="Tank" and material=="fer":
			attach(socket,parts(classe).Bouclier,Vector3.ZERO,"Bouclier")
		else:
			shield.piece(socket,"Bouclier","shield/"+material,shield.shield)
		rig.held[0] = socket
	var kind: String = look.weapon
	var weapon: Dictionary = eq.get("arme",{})
	if look.gants=="" and has_gesture(classe,look,eq):
		rig.fores[0].get_node("Fore").hide()
		var pivot := Vector3(-WIDTHS[classe].x,1.19,0)
		var source: Mesh = _meshes(GEAR_FILES[classe]).PoignetOption
		_limb_mesh(art,HeroGearRig._slot(rig.fores[0],"Gesture"),source,pivot,-1,true,rig.wrists[0],"",true)
	var spear := kind=="staff" and String(weapon.get("name","")).to_lower().contains("lance")
	rig.has_ferrule = kind=="staff" and not spear
	rig.two_handed = kind=="greatsword" or (kind in ["staff","axe","mace"] and ItemRules.is_two_handed(weapon))
	for i in range(2):
		if kind.is_empty(): break
		if kind!="dual" and i!=(0 if kind=="bow" else 1): continue
		var label: String = {"staff":"Staff","bow":"Bow","axe":"Heavy","mace":"Heavy"}.get(kind,"Weapon")
		var n := HeroGearRig._slot(rig.fores[i],label)
		rig.held[i] = n
		match kind:
			"bow":
				var back := HeroGearRig._slot(rig.chest,"Quiver")
				if classe=="Chasseur":
					attach(n,parts(classe).Arc,Vector3.ZERO,"Arc")
					attach(back,parts(classe).Carquois,Adv3DHeroModel.H_CHEST,"Carquois")
				else:
					art.piece(n,"Arc",kind,art.bow)
					art.piece(back,"Carquois","quiver",art.quiver)
				rig.nocked_arrow = art.piece(n,"Fleche","arrow",art.arrow)
				rig.nocked_arrow.hide()
				for s in range(2):
					var cord := art.piece(n,"Corde" if s==0 else "CordeBasse","string",func():
						art.rod(Vector3.ZERO,Vector3.UP,0.0045,Color("ffe7bb"),-1.0,6))
					rig.strings.append(cord)
			"staff": art.piece(n,"Baton","spear" if spear else kind,art.spear if spear else art.staff)
			"axe","mace":
				var heavy: MeshInstance3D
				if classe=="Tank" and kind=="mace":
					heavy = attach(n,parts(classe).Marteau,Vector3.ZERO,"Arme")
				else:
					heavy = art.piece(n,"Arme",kind,art.heavy.bind(kind))
				# Le fer est en -Y dans les deux familles de maillages.
				# À deux mains, le solveur a déjà inversé le manche.
				if not rig.two_handed:
					heavy.rotation.z = PI
			_:
				var knife := art.piece(n,"Lame",kind,art.blade.bind(kind))
				if kind=="dual" and classe=="Assassin" and i==0:
					knife.rotation.z = PI
	rig.sync_grips()
