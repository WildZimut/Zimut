class_name HeroGlb
extends RefCounted
## Blender exports separate meshes at the origin, in character space (+Z forward).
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
static var _ink_materials: Dictionary = {}
const INK_SHADER := preload("res://scripts/adventure3d/hero_ink.gdshader")

## Cache one shared material per palette/ink variant. Geometry and skin stay
## shared; equipment variants only select a different tint.
static func cel(pigment_srgb: bool = false, tint: Color = Color.WHITE, use_pigment: bool = true, ink: float = 0.55) -> ShaderMaterial:
	var key := [pigment_srgb, tint, use_pigment, ink]
	if not _ink_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = INK_SHADER
		mat.set_shader_parameter("pigment_is_srgb", pigment_srgb)
		mat.set_shader_parameter("tint_srgb", Vector3(tint.r, tint.g, tint.b))
		mat.set_shader_parameter("use_pigment", use_pigment)
		mat.set_shader_parameter("ink_strength", ink)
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
				meshes[String(child.name)] = child.mesh
		model.free()
		_parts[path] = meshes
	return _parts[path]

static func attach(parent: Node3D, source: Mesh, pivot: Vector3, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = source
	node.material_override = cel(false,Color.WHITE,true,0.0 if label == "EyesMesh" else 0.55)
	node.position = -pivot
	parent.add_child(node)
	return node

static func cloth(parent: Node3D, source: Mesh, pivot: Vector3, joint_y: float, sleeve: bool) -> Skeleton3D:
	var key := source.get_instance_id()
	if not _skins.has(key):
		var a := source.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in range(vertices.size()):
			vertices[i] -= pivot
			var w := 1.0 - smoothstep(joint_y - 0.095, joint_y + 0.095, vertices[i].y)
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
	var m := attach(parent,_skins[key],Vector3.ZERO,"ContinuousSleeve" if sleeve else "ContinuousTrousers")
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
	attach(c,p.Pourpoint,chest,"Chest")
	attach(c,p.Col,chest,"Col")
	attach(c,p.Ceinture,chest,"Ceinture")
	attach(head,p.Visage,neck,"HeadMesh")
	attach(head,p.Chevelure,neck,"Hair")
	attach(head,p.Meches,neck,"Meches")
	attach(e,p.Regard,eyes,"EyesMesh")
	if p.has("Queue"):
		attach(head,p.Queue,neck,"Queue")
	for sign_x: float in [-1.0,1.0]:
		var suffix := "L" if sign_x < 0 else "R"
		var widths: Vector2 = WIDTHS[classe]
		var shoulder := Vector3(sign_x*widths.x,1.49,0)
		var elbow := shoulder + Vector3(0,-0.30,0)
		var hip := Vector3(sign_x*widths.y,0.95,0)
		var knee := Vector3(hip.x,0.52,0)
		var arm := Adv3DHeroModel._joint(c,"Arm"+suffix,shoulder,chest)
		var fore := Adv3DHeroModel._joint(arm,"Forearm"+suffix,elbow,shoulder)
		# The resting forearm flares outwards by 0.06 at the palm.
		# The two reference heroes already bake this into their GLB weapons.
		if GEAR_FILES.has(classe):
			fore.set_meta("grip_offset", Vector3(sign_x * 0.06, 0, 0))
		var leg := Adv3DHeroModel._joint(h,"Leg"+suffix,hip,hips)
		var shin := Adv3DHeroModel._joint(leg,"Shin"+suffix,knee,hip)
		rig.sleeve_skeletons.append(cloth(arm,p["Manche"+suffix],shoulder,-0.30,true))
		rig.trouser_skeletons.append(cloth(leg,p["Jambe"+suffix],hip,-0.43,false))
		attach(fore,p["Poignet"+suffix],elbow,"Fore")
		attach(shin,p["Botte"+suffix],knee,"Shin")
	rig.setup()

## Use the tailored garment as the equipped silhouette. Preserve the nape,
## ponytail, beard or scarf. A removed item restores the unmodified base mesh.
static func dress(rig: Adv3DHeroRig, slot: String, kind: String) -> bool:
	var nodes: Array[Node] = []
	var label := ""
	match slot:
		"casque":
			nodes = [rig.head.get_node("Hair")]
			label = "Casque"
		"armure":
			nodes = [rig.chest.get_node("Chest")]
			label = "Armure"
		"gants", "bottes":
			for joint in (rig.fores if slot=="gants" else rig.shins):
				nodes.append(joint.get_node("Fore" if slot=="gants" else "Shin"))
			label = "Gant" if slot=="gants" else "Botte"
		_: return false
	var classe := String(rig.get_meta("hero_class"))
	var class_parts := {}
	if slot in ["casque", "armure"] and GEAR_FILES.has(classe):
		class_parts = _meshes(GEAR_FILES[classe])
	for node in nodes:
		var base := node as MeshInstance3D
		base.hide()
		var item := HeroGearRig._slot(base.get_parent(),label)
		var replacement: Mesh = base.mesh
		if slot == "casque" and class_parts.has("CasqueOption"):
			replacement = class_parts["CasqueOption"]
		elif slot == "armure" and class_parts.has("ArmureOption"):
			replacement = class_parts["ArmureOption"]
		var copy := attach(item,replacement,-base.position,label)
		var tint: Color = {"fer": Color("#bdcafa"),"cuir": Color("#ffcdab"),"tissu": Color("#d3f0d7")}.get(kind,Color.WHITE)
		if slot=="casque":
			copy.material_override = cel(false, HeroGearRig._color(kind), false)
		else:
			copy.material_override = cel(false, tint)
	return true

static func weapon(rig: Adv3DHeroRig, kind: String, shield: bool) -> bool:
	var classe := String(rig.get_meta("hero_class"))
	var p := parts(classe)
	if classe=="Chasseur" and kind=="bow":
		var bow := HeroGearRig._slot(rig.fores[0],"Bow")
		attach(bow,p.Arc,Vector3(-0.237,1.19,0),"Arc")
		attach(bow,p.Corde,Vector3(-0.237,1.19,0),"Corde")
		attach(HeroGearRig._slot(rig.chest,"Quiver"),p.Carquois,Adv3DHeroModel.H_CHEST,"Carquois")
		return true
	if classe=="Tank":
		if shield:
			attach(HeroGearRig._slot(rig.fores[0],"Shield"),p.Bouclier,Vector3(-0.377,1.19,0),"Bouclier")
		if kind=="mace":
			attach(HeroGearRig._slot(rig.fores[1],"Heavy"),p.Marteau,Vector3(0.377,1.19,0),"Arme")
			return true
	return false
