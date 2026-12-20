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


static func player(classe: String, shadow: bool = true) -> Adv3DHeroRig:
	var rig := Adv3DHeroModel.make_hero(classe, true, shadow) as Adv3DHeroRig
	apply(rig, equipment(active_save(), classe))
	return rig

static func _piece(parent: Node3D, size: Vector3, pos: Vector3, color: Color, tilt: float = 0.0, part_name: String = "") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	if part_name != "":
		part.name = part_name
	part.position = pos
	part.rotation.z = tilt
	parent.add_child(part)
	return part

static func _color(item: Dictionary) -> Color:
	var n := (String(item.get("material", "")) + " " + String(item.get("name", ""))).to_lower()
	if "cuir" in n:
		return Color(0.42, 0.24, 0.12)
	if "tissu" in n or "toile" in n:
		return Color(0.62, 0.52, 0.35)
	return Color(0.55, 0.60, 0.65)

static func _blade(hand: Node3D, short: bool = false) -> void:
	_piece(hand, Vector3(0.07, 0.17, 0.07), Vector3(0, -0.29, 0.12), Color(0.30, 0.17, 0.08))
	_piece(hand, Vector3(0.25, 0.06, 0.10), Vector3(0, -0.37, 0.12), Color(0.78, 0.59, 0.23))
	_piece(hand, Vector3(0.12, 0.42 if short else 0.70, 0.055), Vector3(0, -0.60 if short else -0.75, 0.12), Color(0.78, 0.83, 0.88), 0.0, "Lame")

static func apply(rig: Adv3DHeroRig, eq: Dictionary) -> void:
	for slot: String in ["casque", "armure", "gants", "bottes", "cape"]:
		var item: Dictionary = eq.get(slot, {})
		if item.is_empty():
			continue
		var col := _color(item)
		match slot:
			"casque":
				_piece(rig.head, Vector3(0.46, 0.19, 0.43), Vector3(0, 0.40, 0), col, 0.0, "Casque")
				_piece(rig.head, Vector3(0.50, 0.06, 0.48), Vector3(0, 0.31, 0), col.darkened(0.2))
			"armure":
				_piece(rig.chest, Vector3(0.49, 0.30, 0.12), Vector3(0, 0.12, 0.16), col)
			"gants":
				for h in rig.fores:
					_piece(h, Vector3(0.18, 0.20, 0.19), Vector3(0, -0.20, 0), col)
			"bottes":
				for h in rig.shins:
					_piece(h, Vector3(0.24, 0.23, 0.29), Vector3(0, -0.40, 0.05), col)
			"cape":
				_piece(rig.cape, Vector3(0.55, 0.65, 0.05), Vector3(0, 0.25, -0.04), col)
				rig.cape.show()
	var weapon: Dictionary = eq.get("arme", {})
	var name := String(weapon.get("name", "")).to_lower()
	var kind := name + " " + String(weapon.get("type", "")).to_lower()
	var r := rig.fores[1]
	var l := rig.fores[0]
	var two_hands := "2 mains" in kind or "deux mains" in kind
	if not weapon.is_empty():
		if "double" in kind or "deux épées" in kind:
			_blade(r)
			_blade(l)
			two_hands = true
		elif name.begins_with("arc") or String(weapon.get("type", "")).to_lower() == "arc":
			for i in [-1, 1]:
				_piece(l, Vector3(0.065, 0.45, 0.08), Vector3(0.13, -0.24 + i * 0.20, 0.18), Color(0.56, 0.32, 0.14), i * 0.45)
			_piece(l, Vector3(0.018, 0.72, 0.018), Vector3(-0.02, -0.24, 0.18), Color(0.90, 0.82, 0.62), 0.0, "Corde")
			two_hands = true
		elif "bâton" in kind or "lance" in kind:
			_piece(r, Vector3(0.08, 1.15, 0.08), Vector3(0, -0.16, 0.14), Color(0.48, 0.31, 0.14))
			_piece(r, Vector3(0.19, 0.20, 0.19), Vector3(0, 0.42, 0.14), Color(0.42, 0.74, 0.90))
		elif "hache" in kind or "masse" in kind or "marteau" in kind:
			_piece(r, Vector3(0.08, 0.7, 0.08), Vector3(0, -0.30, 0.14), Color(0.48, 0.31, 0.14))
			_piece(r, Vector3(0.34, 0.21, 0.15), Vector3(0, -0.62, 0.14), Color(0.68, 0.74, 0.78))
		else:
			_blade(r, "dague" in kind)
	var shield: Dictionary = eq.get("bouclier", {})
	if not shield.is_empty() and not two_hands:
		_piece(l, Vector3(0.40, 0.52, 0.09), Vector3(0, -0.20, 0.16), _color(shield))
