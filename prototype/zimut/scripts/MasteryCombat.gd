class_name MasteryCombat
extends RefCounted
## Phase 5 : choix tactiques versionnés, calculs purs partagés par le combat et ses aperçus.
## Le marqueur de partie est absent des sauvegardes historiques. Aucun choix n'est appliqué
## tant que l'activation n'est pas livrée. Aucun état de combat n'est remis en sauvegarde.
const SAVE_KEY := "mastery_rules_version"
const VERSION := 1
const SNAP := "mastery_rules_choices"
const RULES := {
	"Tank": {
		"garde_proximite": ["cover", "always", 8, "Protège les alliés au contact : −8 % de dégâts directs."],
		"percee": ["attack", "moved_melee", 10, "Après avoir avancé, frappe au contact : +10 %."],
		"rempart": ["taken", "bonded", -8, "Au contact d'un allié, subit 8 % de dégâts en moins."],
		"briseur": ["attack", "melee", 8, "Coups au contact : +8 %."],
		"interception": ["cover", "always", 10, "Couvre les alliés adjacents : −10 % de dégâts directs."],
		"ancrage": ["taken", "stationary", -14, "Sans déplacement depuis le début de son tour, subit 14 % de dégâts en moins."],
		"percussion": ["attack", "melee_controlled", 12, "Au contact d'une cible entravée : +12 %."],
		"elan": ["attack", "moved_two", 12, "Après au moins deux cases parcourues : +12 %."],
		"paladin": ["heal", "critical_hp", 15, "Soigne une cible sous 40 % de PV : +15 %."],
		"sentinelle": ["cover", "always", 12, "Les alliés adjacents subissent 12 % de dégâts directs en moins."],
		"berserker": ["attack", "low_self", 15, "Sous 40 % de PV : +15 % de dégâts directs."],
		"fracasseur": ["attack", "controlled", 15, "Sur une cible entravée : +15 %."]
	},
	"Chasseur": {
		"tir_pose": ["attack", "stationary_ranged", 10, "Sans déplacement, à trois cases ou plus : +10 %."],
		"tir_mobile": ["attack", "moved_ranged", 10, "Après déplacement, à distance : +10 %."],
		"faucon": ["attack", "long_range", 8, "À quatre cases ou plus : +8 %."],
		"trappeur": ["field", "always", 10, "Pièges et glyphes offensifs : +10 %."],
		"visee": ["attack", "stationary_ranged", 12, "Sans déplacement, à trois cases ou plus : +12 %."],
		"tir_couverture": ["attack", "bonded_target", 12, "Sur une cible au contact d'un de ses alliés : +12 %."],
		"piege_reactif": ["trap_slow", "always", 1, "Un piège inflige aussi −1 PM pendant un tour."],
		"reseau_balises": ["attack", "near_beacon", 12, "Sur une cible à deux cases ou moins de sa balise : +12 %."],
		"sniper": ["attack", "long_range", 15, "À quatre cases ou plus : +15 %."],
		"rodeur": ["attack", "bonded_target", 15, "Sur une cible au contact d'un de ses alliés : +15 %."],
		"piegeur": ["field", "always", 15, "Pièges et glyphes offensifs : +15 %."],
		"traqueur": ["attack", "controlled", 15, "Sur une cible entravée : +15 %."]
	}
}
const MAX_BOOST := 30.0
const MAX_COVER := 25.0

static func enabled(data: Dictionary, classe: String) -> bool:
	return int(data.get(SAVE_KEY, 0)) == VERSION and RULES.has(classe)

static func snapshot(data: Dictionary, classe: String, entry: Dictionary) -> Dictionary:
	return MasteryProgression.choices(classe, entry) if enabled(data, classe) else {}

static func description(classe: String, id: String) -> String:
	var rule: Array = RULES.get(classe, {}).get(id, [])
	return String(rule[3]) if rule.size() == 4 else ""

static func _pos(e: Dictionary) -> Vector2i:
	return Vector2i(int(e.get("x", 0)), int(e.get("y", 0)))

static func _distance(a: Dictionary, b: Dictionary) -> int:
	var delta := _pos(a) - _pos(b)
	return absi(delta.x) + absi(delta.y)

static func _moved(e: Dictionary) -> bool:
	return int(e.get("elan", 0)) > 0 or (e.has("_start_pos") and _pos(e) != e["_start_pos"])

static func _stationary(e: Dictionary) -> bool:
	return e.has("_start_pos") and not _moved(e)

static func _hp(e: Dictionary) -> float:
	return float(e.get("current_pv", 0)) / maxf(1.0, float(e.get("max_pv", 1)))

static func _status(e: Dictionary, ids: Array) -> bool:
	for status: Dictionary in e.get("statuses", []):
		if ids.has(String(status.get("id", ""))) and int(status.get("turns", 0)) > 0:
			return true
	return false

static func _condition(id: String, source: Dictionary, target: Dictionary, _dtype: String) -> bool:
	var distance := _distance(source, target)
	var controlled := _status(target, ["slow", "root", "stun", "taunted", "curse"])
	match id:
		"always": return true
		"melee": return distance == 1
		"moved_melee": return _moved(source) and distance == 1
		"moved_two": return maxi(int(source.get("elan", 0)), _distance_from_start(source)) >= 2
		"bonded": return bool(source.get("bond", false))
		"bonded_target": return bool(target.get("bond", false))
		"stationary": return _stationary(source)
		"melee_controlled": return distance == 1 and controlled
		"controlled": return controlled
		"marked": return controlled or _status(target, ["poison", "burn", "bleed", "weaken", "def_down"])
		"near_beacon": return (target.get("_mastery_beacon_owners", []) as Array).has(int(source.get("uid", -1)))
		"long_range": return distance >= 4
		"stationary_ranged": return _stationary(source) and distance >= 3
		"moved_ranged": return _moved(source) and distance >= 2
		"critical_hp": return _hp(target) < 0.4
		"low_self": return _hp(source) < 0.4
	return false

static func _distance_from_start(e: Dictionary) -> int:
	if not e.has("_start_pos"):
		return 0
	var delta: Vector2i = _pos(e) - (e["_start_pos"] as Vector2i)
	return absi(delta.x) + absi(delta.y)

static func _pct(event: String, source: Dictionary, target: Dictionary, dtype: String = "") -> float:
	var selection: Variant = source.get(SNAP, {})
	if not selection is Dictionary or selection.is_empty():
		return 0.0
	var definitions: Dictionary = RULES.get(String(source.get("classe", "")), {})
	var result := 0.0
	# Une même option ne peut produire son effet qu'une fois, même dans un snapshot malformé.
	var seen := {}
	for key: String in MasteryProgression.KEYS:
		var id := String(selection.get(key, ""))
		if seen.has(id):
			continue
		seen[id] = true
		var rule: Array = definitions.get(id, [])
		if rule.size() == 4 and rule[0] == event and _condition(String(rule[1]), source, target, dtype):
			result += float(rule[2])
	return result

static func cover_pct(source: Dictionary) -> float:
	return clampf(_pct("cover", source, {}), 0.0, MAX_COVER)

static func damage_multiplier(att: Dictionary, tgt: Dictionary, dtype: String, kind: String = "direct") -> float:
	# Ni tirs amis ni constructions ne reçoivent ces nouveaux effets offensifs.
	if att.get("team", "") == tgt.get("team", "") or bool(tgt.get("terrain", false)) or bool(tgt.get("beacon", false)):
		return 1.0
	var pct := _pct("attack" if kind == "direct" else "field", att, tgt, dtype)
	var defense := _pct("taken", tgt, att, dtype)
	if kind == "direct":
		defense -= clampf(float(tgt.get("_mastery_cover", 0.0)), 0.0, MAX_COVER)
	return (1.0 + clampf(pct, -MAX_BOOST, MAX_BOOST) / 100.0) * (1.0 + clampf(defense, -MAX_BOOST, 0.0) / 100.0)

static func heal_multiplier(source: Dictionary, target: Dictionary) -> float:
	return 1.0 + clampf(_pct("heal", source, target), 0.0, MAX_BOOST) / 100.0

static func trap_damage(source: Dictionary, amount: int) -> int:
	return roundi(float(amount) * (1.0 + clampf(_pct("field", source, {}), 0.0, MAX_BOOST) / 100.0))

static func trap_slow(source: Dictionary) -> int:
	return clampi(int(_pct("trap_slow", source, {})), 0, 1)
