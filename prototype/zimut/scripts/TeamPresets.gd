class_name TeamPresets
extends RefCounted
## TeamPresets.gd — Équipes enregistrées (déc. 2026).
##
## Le joueur garde jusqu'à MAX_PRESETS équipes : chacune retient ses héros ET le build de chaque héros
## (donc sa voie, sa classe avancée, ses sorts, son équipement et son style, cf. Builds.gd). Recharger
## une équipe réactive ces builds : deux équipes faites des mêmes héros peuvent se jouer de deux façons
## différentes, en un seul geste avant le combat.
##
## Sauvegarde : data["team_presets"] = [ {"name": String, "heroes": [classe…], "builds": {classe: index}} ]
## (index -1 : le héros n'avait pas de build libre ; on garde alors son état du moment).

const MAX_PRESETS := 3


static func _pm() -> Node:
	return Engine.get_main_loop().root.get_node("ProgressionManager")


static func list(data: Dictionary) -> Array:
	if not data.has("team_presets") or typeof(data["team_presets"]) != TYPE_ARRAY:
		data["team_presets"] = []
	var arr: Array = data["team_presets"]
	while arr.size() < MAX_PRESETS:
		arr.append({})
	if arr.size() > MAX_PRESETS:
		arr.resize(MAX_PRESETS)
	return arr


static func get_preset(data: Dictionary, slot: int) -> Dictionary:
	var arr: Array = list(data)
	if slot < 0 or slot >= arr.size():
		return {}
	return arr[slot]


static func is_empty_slot(data: Dictionary, slot: int) -> bool:
	return (get_preset(data, slot).get("heroes", []) as Array).is_empty()


## Enregistre l'équipe `heroes` dans l'emplacement `slot`. L'état actuel de chaque héros est rangé
## dans son build actif (un build est créé s'il n'en a pas encore). Retourne true si réussi.
static func save_slot(data: Dictionary, slot: int, heroes: Array, name: String = "") -> bool:
	if slot < 0 or slot >= MAX_PRESETS or heroes.is_empty():
		return false
	var label: String = name.strip_edges()
	if label == "":
		label = String(get_preset(data, slot).get("name", "")).strip_edges()
	if label == "":
		label = "Équipe %d" % (slot + 1)
	var builds: Dictionary = {}
	for c: Variant in heroes:
		var classe: String = String(c)
		var idx: int = Builds.active_index(data, classe)
		if idx < 0:
			idx = Builds.create_build(data, classe, label)
			if idx >= 0:
				Builds.activate(data, classe, idx, -1)
		else:
			Builds.store_current(data, classe, idx)   # range l'état actuel dans le build actif
		builds[classe] = idx
	list(data)[slot] = {"name": label, "heroes": heroes.duplicate(), "builds": builds}
	return true


static func rename(data: Dictionary, slot: int, name: String) -> void:
	var p: Dictionary = get_preset(data, slot)
	if not p.is_empty() and name.strip_edges() != "":
		p["name"] = name.strip_edges()


static func clear(data: Dictionary, slot: int) -> void:
	if slot >= 0 and slot < MAX_PRESETS:
		list(data)[slot] = {}


## Réactive les builds de l'équipe (sans changer la composition, que l'écran d'équipe applique).
## Retourne les héros de l'équipe (vide si l'emplacement est vide).
static func load_slot(data: Dictionary, slot: int) -> Array:
	var p: Dictionary = get_preset(data, slot)
	var heroes: Array = p.get("heroes", [])
	if heroes.is_empty():
		return []
	var builds: Dictionary = p.get("builds", {})
	for c: Variant in heroes:
		var classe: String = String(c)
		var idx: int = int(builds.get(classe, -1))
		var cur: int = Builds.active_index(data, classe)
		if idx >= 0 and idx < Builds.build_count(data, classe) and idx != cur:
			Builds.activate(data, classe, idx, cur)
	return heroes.duplicate()


## Résumé lisible : « Tank (Mur · Provocateur ★) · Mage (…) ».
static func summary(data: Dictionary, slot: int) -> String:
	var p: Dictionary = get_preset(data, slot)
	var parts := PackedStringArray()
	var builds: Dictionary = p.get("builds", {})
	for c: Variant in p.get("heroes", []):
		var classe: String = String(c)
		var b: Dictionary = Builds.build_at(data, classe, int(builds.get(classe, -1)))
		var bits := PackedStringArray()
		if not b.is_empty():
			bits.append(String(b.get("name", "")))
			var sd: Dictionary = Styles.def(classe, String(b.get("play_style", "")))
			if not sd.is_empty():
				bits.append(String(sd["name"]))
		var loc: Node = Engine.get_main_loop().root.get_node_or_null("Loc")
		var cname: String = String(loc.call("class_name_of", classe)) if loc != null else classe
		parts.append("%s%s" % [cname, (" (" + " · ".join(bits) + ")") if not bits.is_empty() else ""])
	return " · ".join(parts)
