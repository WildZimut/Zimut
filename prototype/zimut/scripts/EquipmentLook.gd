class_name EquipmentLook
extends RefCounted
## Pure visual description, never changes equipment or stats. Shared by preview and future rig adapters.
const HERO_CLASSES: Array[String] = ["Tank", "Chasseur", "Assassin", "Heal", "Mage", "Sylvain"]
const ARMOR_SLOTS: Array[String] = ["casque", "armure", "gants", "bottes", "cape"]

static func supports(classe: String) -> bool:
	return HERO_CLASSES.has(classe)

static func weapon_kind(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	var name := String(item.get("name", "")).to_lower()
	var type := String(item.get("type", "")).to_lower()
	var desc := name + " " + type
	if desc.contains("double") or desc.contains("deux épées") or desc.contains("doubles dagues"):
		return "dual"
	if name.begins_with("arc") or type == "arc":
		return "bow"
	if desc.contains("bâton") or desc.contains("lance"):
		return "staff"
	if desc.contains("hache"):
		return "axe"
	if desc.contains("masse") or desc.contains("massue") or desc.contains("marteau"):
		return "mace"
	if desc.contains("dague"):
		return "dagger"
	return "greatsword" if desc.contains("2 mains") or desc.contains("deux mains") else "sword"


static func material_kind(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	var mat := String(item.get("material", "")).to_lower()
	if mat in ["cuir", "fer", "tissu"]:
		return mat
	var name := String(item.get("name", "")).to_lower()
	if name.contains("cuir"):
		return "cuir"
	if name.contains("tissu") or name.contains("toile"):
		return "tissu"
	return "fer"


static func describe(equipment: Dictionary) -> Dictionary:
	var weapon: Dictionary = equipment.get("arme", {})
	var kind := weapon_kind(weapon)
	var look := {"weapon": kind, "shield": not (equipment.get("bouclier", {}) as Dictionary).is_empty() and kind not in ["dual", "bow", "greatsword"] and not ItemRules.is_two_handed(weapon)}
	for slot in ARMOR_SLOTS:
		look[slot] = material_kind(equipment.get(slot, {}))
	return look
