class_name HeroGearRig
extends RefCounted
## Physical attached gear on the articulated vagabond model. Never changes inventory.

## Resolve autoloads at runtime: this class is also compiled by headless
## tools before autoload identifiers are available.
static func active_save() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var gm := tree.root.get_node_or_null("GameManager")
	if gm == null:
		return {}
	var save: Variant = gm.get("active_save")
	return save if save is Dictionary else {}


static func active() -> bool:
	return HeroUnlock.limited_roster(active_save())


## Read only: inspecting a hero must not create or mutate save entries.
static func equipment(save: Dictionary, classe: String) -> Dictionary:
	for member: Dictionary in save.get("team", []):
		if String(member.get("classe", "")) == classe:
			return member.get("equipment", {})
	var member: Dictionary = (save.get("roster", {}) as Dictionary).get(classe, {})
	return member.get("equipment", {})



## Single explicit factory; previews receive inspected gear, world/combat receive save gear.
static func build(classe: String, eq: Dictionary, shadow: bool = true) -> Adv3DHeroRig:
	var rig := Adv3DHeroModel.make_hero(classe, true, shadow) as Adv3DHeroRig
	apply(rig, eq)
	return rig

static func player(classe: String, shadow: bool = true) -> Adv3DHeroRig:
	return build(classe, equipment(active_save(), classe), shadow)

static var _mesh_cache: Dictionary = {}
const WOOD := Color("#80502f")
const METAL := Color("#b5c3c6")
const BRASS := Color("#c7a361")

static func _slot(parent: Node3D, label: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Gear_" + label
	if label in ["Weapon", "Bow", "Staff", "Heavy", "Shield"] and parent.has_meta("grip_offset"):
		n.position = parent.get_meta("grip_offset")
	n.set_meta("hero_gear", true)
	parent.add_child(n)
	return n

static func _clear(rig: Node3D) -> void:
	for child in rig.get_children():
		if child.has_meta("hero_gear"):
			rig.remove_child(child)
			child.queue_free()
		elif child is Node3D:
			_clear(child)

static func _color(kind: String) -> Color:
	match kind:
		"cuir": return Color("#8b583a")
		"tissu": return Color("#9c8062")
		_: return Color("#9baeb7")

## Baked vertex colour geometry, cached by shape and material; no new materials per item.
static func _mesh(parent: Node3D, key: String, label: String, draw: Callable) -> MeshInstance3D:
	if not _mesh_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prev := Adv3DMeshes.smooth_mode
		Adv3DMeshes.smooth_mode = true
		draw.call(st)
		Adv3DMeshes.smooth_mode = prev
		_mesh_cache[key] = Adv3DHeroModel._fix_winding(st.commit())
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = _mesh_cache[key]
	# The custom GLB heroes use the same illustrated treatment on
	# procedural equipment; older heroes keep their existing material.
	var owner_node: Node = parent
	while owner_node != null and not owner_node is Adv3DHeroRig:
		owner_node = owner_node.get_parent()
	if owner_node != null and owner_node.has_meta("glb_source"):
		m.material_override = HeroGlb.cel(true)
	else:
		m.material_override = ZimutHeroArt.material()
	parent.add_child(m)
	return m

static func _blob(st: SurfaceTool, pos: Vector3, radii: Vector3, col: Color) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 44
	ZimutHeroArt._blob(st,pos,radii,col,r)

static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, col: Color) -> void:
	ZimutHeroArt._strand(st,[a,b],[radius,radius],col,10)

## Diamond-section blade, tapering to a real point, with contrasting bevel.
static func _blade(hand: Node3D, kind: String) -> void:
	var length: float = 0.44 if kind=="dagger" else (0.90 if kind=="greatsword" else 0.65)
	var half: float = 0.082 if kind=="greatsword" else 0.05
	var n := _slot(hand,"Weapon")
	_mesh(n,"grip/"+kind,"Poignee",func(st: SurfaceTool) -> void:
		_rod(st,Vector3(0,-0.21,0.06),Vector3(0,-0.38,0.06),0.041,WOOD)
		_blob(st,Vector3(0,-0.205,0.06),Vector3(0.055,0.035,0.047),BRASS)
		_rod(st,Vector3(-0.15,-0.365,0.06),Vector3(0.15,-0.365,0.06),0.025,BRASS))
	_mesh(n,"blade/"+kind,"Lame",func(st: SurfaceTool) -> void:
		var y := -0.385
		var rings := [[y,half],[y-length*0.68,half*0.86],[y-length*0.88,half*0.58],[y-length,0.001]]
		for j in range(rings.size()-1):
			for i in range(4):
				var a := PI*0.5*i
				var b := PI*0.5*(i+1)
				var p := Vector3(cos(a)*rings[j][1],rings[j][0],0.06+sin(a)*0.024)
				var q := Vector3(cos(b)*rings[j][1],rings[j][0],0.06+sin(b)*0.024)
				var rr := Vector3(cos(b)*rings[j+1][1],rings[j+1][0],0.06+sin(b)*0.018)
				var ss := Vector3(cos(a)*rings[j+1][1],rings[j+1][0],0.06+sin(a)*0.018)
				var c := METAL.lightened(0.20) if i%2==0 else METAL.darkened(0.18)
				var mid := Vector3(0,(p.y+rr.y)*0.5,0.06)
				Adv3DMeshes._tri(st,p,q,rr,c,c,c,mid)
				Adv3DMeshes._tri(st,p,rr,ss,c,c,c,mid))
	
static func _bow(hand: Node3D) -> void:
	var n := _slot(hand,"Bow")
	_mesh(n,"bow","Arc",func(st: SurfaceTool) -> void:
		ZimutHeroArt._strand(st,[Vector3(0.25,-0.68,0.11),Vector3(0.07,-0.52,0.11),Vector3(0.0,-0.29,0.11),Vector3(0.07,-0.04,0.11),Vector3(0.25,0.12,0.11)],[0.012,0.027,0.037,0.027,0.012],WOOD,10)
		_rod(st,Vector3(0.0,-0.37,0.11),Vector3(0.0,-0.21,0.11),0.044,Color("#4f3d32"))
		_blob(st,Vector3(0.25,-0.68,0.11),Vector3(0.022,0.028,0.019),BRASS)
		_blob(st,Vector3(0.25,0.12,0.11),Vector3(0.022,0.028,0.019),BRASS))
	_mesh(n,"bowstring","Corde",func(st: SurfaceTool) -> void:
		_rod(st,Vector3(0.25,-0.68,0.11),Vector3(0.25,0.12,0.11),0.008,Color("#e2d4b8")))

static func _staff(hand: Node3D, kind: String) -> void:
	var n := _slot(hand,"Staff")
	_mesh(n,"staff/"+kind,"Baton",func(st: SurfaceTool) -> void:
		_rod(st,Vector3(0,-0.82,0.10),Vector3(0,0.46,0.10),0.035,WOOD)
		_blob(st,Vector3(0,0.44,0.10),Vector3(0.082,0.045,0.082),BRASS)
		_blob(st,Vector3(0,0.54,0.10),Vector3(0.069,0.101,0.069),Color("#6cc3d7"))
		_blob(st,Vector3(0,-0.82,0.10),Vector3(0.04,0.035,0.04),BRASS))

static func _heavy(hand: Node3D, kind: String) -> void:
	var n := _slot(hand,"Heavy")
	_mesh(n,"heavy/"+kind,"Arme",func(st: SurfaceTool) -> void:
		_rod(st,Vector3(0,-0.15,0.10),Vector3(0,-0.60,0.10),0.043,WOOD)
		_blob(st,Vector3(0,-0.60,0.10),Vector3(0.09,0.075,0.075),METAL)
		if kind=="axe":
			# Bevelled, crescent-like edge instead of a round hammer head.
			var outline := [Vector2(0,-0.53),Vector2(0.15,-0.45),Vector2(0.24,-0.48),Vector2(0.25,-0.72),Vector2(0.17,-0.76),Vector2(0,-0.66)]
			for i in range(outline.size()):
				var a: Vector2 = outline[i]
				var b: Vector2 = outline[(i+1)%outline.size()]
				for side in [-1.0,1.0]:
					var z: float = 0.10+side*0.035
					Adv3DMeshes._tri(st,Vector3(0.11,-0.60,z),Vector3(a.x,a.y,0.10),Vector3(b.x,b.y,0.10),METAL,METAL.lightened(0.23),METAL.lightened(0.23),Vector3(0.11,-0.60,0.10))
		else:
			_blob(st,Vector3(0,-0.64,0.10),Vector3(0.13,0.12,0.12),METAL))

static func _armor(rig: Adv3DHeroRig, slot: String, kind: String) -> void:
	var col := _color(kind)
	match slot:
		"casque":
			var n := _slot(rig.head,"Helmet")
			_mesh(n,"helmet/"+kind,"Casque",func(st: SurfaceTool) -> void:
				ZimutHeroArt._loft(st,[[0.36,0.271,0.257,-0.015],[0.43,0.28,0.255,-0.02],[0.49,0.24,0.21,-0.02],[0.55,0.15,0.13,-0.02],[0.58,0.005,0.005,-0.02]],col,20)
				ZimutHeroArt._loft(st,[[0.350,0.275,0.26,-0.015],[0.38,0.28,0.262,-0.015]],col.darkened(0.21),20)
				for sx in [-1.0,1.0]:
					_blob(st,Vector3(sx*0.252,0.24,-0.075),Vector3(0.043,0.085,0.08),col)
					_blob(st,Vector3(sx*0.276,0.31,0.03),Vector3(0.02,0.02,0.014),BRASS))
			var hair := rig.head.get_node_or_null("Hair") as Node3D
			if hair != null: hair.hide()
		"armure":
			var n := _slot(rig.chest,"Armor")
			var tunic := rig.chest.get_node_or_null("Chest") as MeshInstance3D
			if tunic != null: tunic.hide()
			_mesh(n,"armor/"+kind,"Armure",func(st: SurfaceTool) -> void:
				ZimutHeroArt._loft(st,[[-0.09,0.197,0.159,0],[0.0,0.22,0.185,0],[0.16,0.277,0.195,0],[0.26,0.265,0.175,0],[0.34,0.14,0.135,0]],col,16)
				_blob(st,Vector3(0,0.35,0),Vector3(0.115,0.062,0.112),col.darkened(0.21))
				_strap(st,Vector3(-0.15,0.27,0.15),Vector3(0.12,0.02,0.18),BRASS)
				for sx in [-1.0,1.0]:
					_blob(st,Vector3(sx*0.23,0.27,-0.01),Vector3(0.085,0.066,0.118),col))
		"gants":
			for hand in rig.fores:
				var n := _slot(hand,"Glove")
				_mesh(n,"glove/"+kind,"Gant",func(st: SurfaceTool) -> void:
					ZimutHeroArt._loft(st,[[-0.36,0.06,0.058,0.02],[-0.24,0.066,0.07,0],[-0.12,0.08,0.08,0]],col)
					_blob(st,Vector3(0,-0.305,0.027),Vector3(0.063,0.082,0.061),col))
		"bottes":
			for shin in rig.shins:
				var n := _slot(shin,"Boot")
				_mesh(n,"boot/"+kind,"Botte",func(st: SurfaceTool) -> void:
					ZimutHeroArt._loft(st,[[-0.45,0.118,0.12,0.025],[-0.32,0.121,0.125,0],[-0.16,0.105,0.111,0],[-0.12,0.111,0.115,0]],col)
					_blob(st,Vector3(0,-0.43,0.075),Vector3(0.119,0.08,0.177),col)
					ZimutHeroArt._loft(st,[[-0.16,0.117,0.12,0],[-0.12,0.12,0.12,0]],col.darkened(0.2)))
		"cape":
			var n := _slot(rig.cape,"Cape")
			rig.cape.show()
			_mesh(n,"cape/"+kind,"Cape",func(st: SurfaceTool) -> void:
				# Draped back silhouette: vertical folds and asymmetric scalloped hem.
				for i in range(9):
					var a := float(i)/9.0
					var b := float(i+1)/9.0
					var p := Vector3(lerpf(-0.23,0.23,a),0.49,-0.02-0.1*sin(a*PI))
					var q := Vector3(lerpf(-0.23,0.23,b),0.49,-0.02-0.1*sin(b*PI))
					var rr := Vector3(lerpf(-0.34,0.34,b),-0.50+0.07*cos(b*TAU),-0.15-0.04*sin(b*TAU*3))
					var ss := Vector3(lerpf(-0.34,0.34,a),-0.50+0.07*cos(a*TAU),-0.15-0.04*sin(a*TAU*3))
					var c := col.darkened(0.12) if i%2==0 else col
					# Both sides are visible in exploration.
					Adv3DMeshes._tri(st,p,q,rr,c,c,c,Vector3(0,0,1))
					Adv3DMeshes._tri(st,p,rr,ss,c,c,c,Vector3(0,0,1))
					Adv3DMeshes._tri(st,p,q,rr,c,c,c,Vector3(0,0,-1))
					Adv3DMeshes._tri(st,p,rr,ss,c,c,c,Vector3(0,0,-1)))

static func _strap(st: SurfaceTool, a: Vector3, b: Vector3, col: Color) -> void:
	_rod(st,a,b,0.017,col)

static func _shield(hand: Node3D, kind: String) -> void:
	var n := _slot(hand,"Shield")
	var c := _color(kind)
	_mesh(n,"shield/"+kind,"Bouclier",func(st: SurfaceTool) -> void:
		_blob(st,Vector3(0,-0.23,0.115),Vector3(0.215,0.27,0.058),BRASS)
		_blob(st,Vector3(0,-0.23,0.156),Vector3(0.187,0.238,0.050),c)
		_blob(st,Vector3(0,-0.23,0.205),Vector3(0.052,0.052,0.027),METAL)
		for y in [-0.39,-0.07]:
			_blob(st,Vector3(0,y,0.187),Vector3(0.018,0.018,0.012),BRASS))

## Reapplying equipment replaces visuals instead of accumulating them.
static func apply(rig: Adv3DHeroRig, eq: Dictionary) -> void:
	rig.reset_gear()
	_clear(rig)
	var hair := rig.head.get_node_or_null("Hair") as Node3D
	if hair != null: hair.show()
	var tunic := rig.chest.get_node_or_null("Chest") as MeshInstance3D
	if tunic != null: tunic.show()
	var imported := rig.has_meta("glb_source")
	if imported:
		rig.head.get_node("Meches").mesh = HeroGlb.parts(rig.get_meta("hero_class")).Meches
		for i in range(2):
			rig.fores[i].get_node("Fore").show()
			rig.shins[i].get_node("Shin").show()
	var look := EquipmentLook.describe(eq)
	var gesture := imported and HeroGlb.has_gesture(rig.get_meta("hero_class"),look,eq)
	for slot in EquipmentLook.ARMOR_SLOTS:
		if not String(look[slot]).is_empty():
			if imported and HeroGlb.dress(rig,slot,String(look[slot]),gesture):
				continue
			_armor(rig,slot,String(look[slot]))
	var kind: String = look.weapon
	rig.weapon_kind = kind
	if imported:
		HeroGlb.equip(rig,eq,look)
		_finish_gear(rig,eq)
		return
	match kind:
		"dual":
			_blade(rig.fores[0],"sword")
			_blade(rig.fores[1],"sword")
		"bow": _bow(rig.fores[0])
		"staff": _staff(rig.fores[1],kind)
		"axe","mace": _heavy(rig.fores[1],kind)
		"dagger","sword","greatsword": _blade(rig.fores[1],kind)
	if look.shield and not (imported and rig.get_meta("hero_class")=="Tank"):
		_shield(rig.fores[0],EquipmentLook.material_kind(eq.get("bouclier",{})))


## Les teintes et les ailes de l'insigne restent purement visuelles.
## Les seuils de la panoplie viennent des mêmes tables que la Forge.
const HERALDRY := {
	"cuir":"d28b4d","fer":"79bfe1","chasseur":"51c690","tank":"406abf",
	"magique":"a576f1","runique":"44dbd7","lumiere":"ffe584","legendaire":"ffa64d",
	"sacre":"fff1c1","ultime":"fe698e","berserker":"ef5136",
}
const SOCKETS := {
	"Weapon":"arme","Heavy":"arme","Staff":"arme","Bow":"arme","Quiver":"arme",
	"Shield":"bouclier","Casque":"casque","Armure":"armure","Shoulder":"armure",
	"Cape":"cape","Gants":"gants","Bottes":"bottes","Ring":"bague",
	"Pendant":"collier","Earring":"boucle_oreille",
}


static func _finish_gear(rig: Adv3DHeroRig, eq: Dictionary) -> void:
	if eq.is_empty():
		return
	var counts := {}
	for item: Variant in eq.values():
		if not item is Dictionary:
			continue
		var key := ItemRules.item_set_key(item)
		if not key.is_empty():
			counts[key] = int(counts.get(key,0))+1
	var tiers := {}
	for key: String in counts:
		var tier := 0
		for need: int in ItemRules.SETS[key].bonus:
			if counts[key] >= need:
				tier += 1
		tiers[key] = tier
	for slot: Node in rig.find_children("Gear_*","Node3D",true,false):
		var key := String(SOCKETS.get(String(slot.name).trim_prefix("Gear_"),""))
		var item: Dictionary = eq.get(key,{})
		if item.is_empty():
			continue
		var rank := ItemRules.RARITY_ORDER.find(String(item.get("rarity","commun")))
		var family := ItemRules.item_set_key(item)
		var tier := int(tiers.get(family,0))
		if tier == 0 and rank <= 0:
			continue
		var enamel := ItemRules.rarity_color(item)
		var dye := Color(String(HERALDRY.get(family,"d6ab5a")))
		for mesh: MeshInstance3D in slot.find_children("*","MeshInstance3D",true,false):
			if not mesh.material_override is ShaderMaterial or mesh.name in [&"Corde",&"CordeBasse",&"Fleche"]:
				continue
			var mat := mesh.material_override.duplicate() as ShaderMaterial
			mat.set_shader_parameter("inlay",Vector4(enamel.r,enamel.g,enamel.b,maxi(0,rank)*0.27))
			mat.set_shader_parameter("heraldry",Vector4(dye.r,dye.g,dye.b,tier*0.15))
			mesh.material_override = mat
		if key == "armure" and slot.name == &"Gear_Armure":
			_brooch(rig,family,tier,maxi(rank,0),dye if tier > 0 else enamel)


static func _brooch(rig: Adv3DHeroRig, family: String, tier: int, rank: int, color: Color) -> void:
	var cls := String(rig.get_meta("hero_class"))
	var art := HeroMetalwork.new(cls)
	var fit: Vector4 = HeroMetalwork.FIT[cls]
	var n := _slot(rig.chest,"Insigne")
	art.piece(n,"Palmes","palmes/%s/%d/%d" % [family,tier,rank],func():
		var depth := fit.y+0.019
		for s in [-1,1]:
			var anchor := Vector3(s*fit.x*0.24,0.08,depth)
			var tip := Vector3(s*fit.x*0.59,0.148,depth-0.034)
			art.rod(anchor,tip,0.012,HeroMetalwork.GOLD,0.002,6)
			for i in maxi(tier,rank):
				var u := 0.21+0.24*i
				var p := anchor.lerp(tip,u)
				art.jewel(p,Vector3(0.021,0.033,0.019),HeroMetalwork.PALE)
				art.jewel(p+Vector3.BACK*0.009,Vector3(0.015,0.026,0.016),color))
