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
	},
	"Assassin": {
		"furtif": ["attack", "back", 10, "Attaque dans le dos : +10 %."],
		"opportuniste": ["attack", "marked", 10, "Sur une cible sous altération : +10 %."],
		"lame": ["attack", "melee", 8, "Au contact : +8 %."],
		"venin": ["attack", "poisoned", 10, "Sur une cible empoisonnée : +10 %."],
		"repli": ["taken", "moved", -12, "Après déplacement, subit 12 % de dégâts en moins."],
		"enchainement": ["hit_weaken", "back", 10, "Premier coup direct de dos par tour : affaiblit de 10 % (1 tour)."],
		"propagation": ["hit_slow", "poisoned", 1, "Premier coup direct sur cible empoisonnée par tour : −1 PM (1 tour)."],
		"catalyse": ["attack", "poisoned", 12, "Sur une cible empoisonnée : +12 %."],
		"duelliste": ["attack", "isolated_target", 15, "Au contact d'un adversaire isolé : +15 %."],
		"shinobi": ["attack", "back", 15, "Dans le dos : +15 %."],
		"alchimiste": ["field", "always", 15, "Pièges et glyphes offensifs : +15 %."],
		"faucheur": ["attack", "critical_hp", 15, "Sur une cible sous 40 % de PV : +15 %."]
	},
	"Heal": {
		"prevention": ["heal_guard", "healthy_target", 10, "Premier soin effectif sur un allié au-dessus de 60 % PV : +10 % Défense (1 tour)."],
		"secours": ["heal", "critical_hp", 15, "Sur un allié sous 40 % de PV : +15 % de soins directs."],
		"sanctuaire": ["heal", "bonded_target", 8, "Soin direct sur un allié adjacent à un autre allié : +8 %."],
		"inquisiteur": ["attack", "mag_controlled", 10, "Dégâts magiques sur cible entravée : +10 %."],
		"relais": ["heal", "bonded_target", 12, "Soin direct sur un allié adjacent à un autre allié : +12 %."],
		"preservation": ["heal_guard", "always", 15, "Premier soin effectif par tour : +15 % Défense (1 tour)."],
		"sentence": ["hit_weaken", "controlled", 12, "Premier coup direct sur cible entravée par tour : −12 % dégâts (1 tour)."],
		"ferveur": ["attack", "low_self", 12, "Sous 40 % de PV : +12 % de dégâts directs."],
		"pretre": ["heal", "critical_hp", 15, "Soin direct d'urgence sous 40 % PV : +15 %."],
		"bastion": ["heal_guard", "always", 18, "Premier soin effectif par tour : +18 % Défense (1 tour)."],
		"exorciste": ["attack", "marked", 15, "Sur une cible sous altération : +15 %."],
		"croise": ["attack", "melee", 15, "Au contact : +15 %."]
	},
	"Mage": {
		"focalisation": ["attack", "stationary_magic", 10, "Sort offensif magique sans déplacement : +10 %."],
		"diffusion": ["attack", "mag_grouped", 10, "Magie sur une cible adjacente à un autre ennemi : +10 %."],
		"pyro": ["attack", "burning", 10, "Sur une cible en feu : +10 %."],
		"givre": ["attack", "controlled", 10, "Sur une cible entravée : +10 %."],
		"propagation": ["field", "always", 12, "Glyphes offensifs : +12 %."],
		"combustion": ["attack", "burning", 12, "Sur une cible en feu : +12 %."],
		"terrain_gele": ["hit_slow", "ice_tile", 1, "Premier coup direct sur glace par tour : −1 PM (1 tour)."],
		"retardement": ["hit_slow", "mag_far", 1, "Premier coup magique direct à trois cases ou plus : −1 PM (1 tour)."],
		"archimage": ["attack", "mag_grouped", 15, "Magie sur une cible adjacente à un autre ennemi : +15 %."],
		"demoniste": ["attack", "burning", 15, "Sur une cible en feu : +15 %."],
		"seigneur_hiver": ["attack", "controlled", 15, "Sur une cible entravée : +15 %."],
		"chronomancien": ["hit_weaken", "mag_far", 15, "Premier coup magique direct à trois cases ou plus : −15 % dégâts (1 tour)."]
	},
	"Sylvain": {
		"compagnon": ["summon_health", "always", 10, "Invocations : +10 % PV à la création."],
		"enracinement": ["taken", "stationary", -10, "Sans déplacement depuis le début de son tour, subit 10 % de dégâts en moins."],
		"gardien": ["heal", "near_owned_summon", 10, "Soin direct près d'une de ses invocations : +10 %."],
		"ronces": ["attack", "marked", 10, "Sur une cible sous altération : +10 %."],
		"bosquet_protecteur": ["heal_guard", "near_owned_summon", 15, "Premier soin effectif près de sa propre invocation : +15 % Défense (1 tour)."],
		"symbiose": ["summon_health", "always", 12, "Invocations : +12 % PV à la création."],
		"propagation": ["field", "always", 12, "Glyphes offensifs : +12 %."],
		"germination": ["hit_slow", "near_owned_summon", 1, "Premier coup direct près de sa propre invocation : −1 PM (1 tour)."],
		"ancien": ["heal", "near_owned_summon", 15, "Soin direct près de sa propre invocation : +15 %."],
		"esprit_bois": ["summon_health", "always", 15, "Invocations : +15 % PV à la création."],
		"rose_noire": ["attack", "poisoned", 15, "Sur une cible empoisonnée : +15 %."],
		"mycologue": ["field", "always", 15, "Glyphes offensifs : +15 %."]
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

static func _condition(id: String, source: Dictionary, target: Dictionary, dtype: String) -> bool:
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
		"moved": return _moved(source)
		"back": return CombatGeometry.is_behind(_pos(source), _pos(target), target.get("facing", Vector2i.ZERO))
		"poisoned": return _status(target, ["poison"])
		"burning": return _status(target, ["burn"])
		"isolated_target": return distance == 1 and not bool(target.get("bond", false))
		"healthy_target": return _hp(target) > 0.6
		"stationary_magic": return dtype == "mag" and _stationary(source)
		"mag_controlled": return dtype == "mag" and controlled
		"mag_grouped": return dtype == "mag" and bool(target.get("bond", false))
		"mag_far": return dtype == "mag" and distance >= 3
		"ice_tile": return String(target.get("tile", "")) == "glace"
		"near_owned_summon": return (target.get("_mastery_summon_owners", []) as Array).has(int(source.get("uid", -1)))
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


## Contrôle additionnel : une seule application par tour du lanceur, aucune
## mutation dans l'aperçu. Le moteur consomme le droit uniquement à la résolution.
static func hit_control(source: Dictionary, target: Dictionary, dtype: String) -> Dictionary:
	if bool(source.get("_mastery_hit_used", false)) or not bool(source.get("is_active", false)):
		return {}
	if source.get("team", "") == target.get("team", "") or bool(target.get("terrain", false)) or bool(target.get("beacon", false)):
		return {}
	if _status(target, ["immune", "immune_neg"]):
		return {}
	var slow := clampi(int(_pct("hit_slow", source, target, dtype)), 0, 1)
	if slow > 0 and not _status(target, ["slow"]):
		return {"id": "slow", "turns": 1, "value": float(slow)}
	var weaken := clampf(_pct("hit_weaken", source, target, dtype), 0.0, 18.0)
	if weaken > 0.0 and not _status(target, ["weaken"]):
		return {"id": "weaken", "turns": 1, "value": weaken}
	return {}

## Soin protecteur : première guérison effective éligible par tour, pas de cumul
## avec une défense déjà active ; l'appelant vérifie les PV réellement restaurés.
static func heal_guard(source: Dictionary, target: Dictionary) -> float:
	if bool(source.get("_mastery_heal_used", false)) or not bool(source.get("is_active", false)):
		return 0.0
	if source.get("team", "") != target.get("team", "") or _hp(target) >= 1.0 or _status(target, ["def_up"]):
		return 0.0
	return clampf(_pct("heal_guard", source, target), 0.0, 20.0)

static func summon_hp(source: Dictionary, amount: int) -> int:
	return roundi(float(amount) * (1.0 + clampf(_pct("summon_health", source, {}), 0.0, MAX_BOOST) / 100.0))

## Index de proximité partagé : seules les invocations d'un héros ayant une
## règle de proximité active sont indexées. Au plus 13 cellules par invocation.
## Aucune recherche par entité × invocation pour les sauvegardes historiques.
static func proximity_index(entities: Array, summons: Array) -> Dictionary:
	var interests := {}
	for e: Dictionary in entities:
		var selection: Variant = e.get(SNAP, {})
		if not selection is Dictionary or selection.is_empty():
			continue
		var ids: Array = selection.values()
		var classe := String(e.get("classe", ""))
		if classe == "Chasseur" and ids.has("reseau_balises"):
			interests[int(e.get("uid", -1))] = "beacon"
		elif classe == "Sylvain" and (ids.has("gardien") or ids.has("bosquet_protecteur") or ids.has("germination") or ids.has("ancien")):
			interests[int(e.get("uid", -1))] = "summon"
	var index := {}
	if interests.is_empty():
		return index
	for s: Dictionary in summons:
		var owner := int(s.get("owner", -1))
		if owner < 0 or int(s.get("current_pv", 0)) <= 0 or bool(s.get("dead", false)):
			continue
		var kind := "beacon" if bool(s.get("beacon", false)) else "summon"
		if interests.get(owner, "") != kind:
			continue
		var mark := {"owner": owner, "uid": int(s.get("uid", -1)), "kind": kind}
		var pos := _pos(s)
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if absi(dx) + absi(dy) > 2:
					continue
				var cell := pos + Vector2i(dx, dy)
				if not index.has(cell):
					index[cell] = []
				index[cell].append(mark)
	return index


static func nearby_owners(index: Dictionary, target: Dictionary) -> Dictionary:
	var beacons: Array[int] = []
	var summons: Array[int] = []
	for mark: Dictionary in index.get(_pos(target), []):
		var owner := int(mark["owner"])
		if mark["kind"] == "beacon":
			if not beacons.has(owner):
				beacons.append(owner)
		elif int(mark["uid"]) != int(target.get("uid", -1)) and not summons.has(owner):
			summons.append(owner)
	return {"beacons": beacons, "summons": summons}
