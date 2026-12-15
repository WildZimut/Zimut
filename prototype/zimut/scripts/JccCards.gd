class_name JccCards
extends RefCounted
## JccCards.gd — Catalogue des cartes du mode Cartes (JCC à voies) : data/cartes_jcc.txt.
## Colonnes (séparateur « | ») : Id|Nom|Type|Cout|Atq|PV|PA|PM|PO|Rarete|Classe|Sort|SortCout|Effet|Valeur|Duree|Cible|Sprite|MotsCles
## MotsCles (séparés par « ; ») : vol (soigne l'attaquant), perforation (excédent au héros),
## provocation (cible forcée), regeneration (+2 PV/tour), initiative (pas de riposte).
## Cout = mana ; PA = actions (attaque/sort) ; PM = déplacement ; PO = portée d'attaque.
## Types : Creature (porte UN sort distinctif), Sort (carte jouée une fois), Jeton (invocation, jamais dans un deck).

const PATH := "res://data/cartes_jcc.txt"
const RARITIES := {"C": "Commune", "R": "Rare", "E": "Épique", "L": "Légendaire"}

static var _cards: Dictionary = {}
static var _order: Array = []


static func _load() -> void:
	if not _cards.is_empty():
		return
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_warning("JccCards : %s introuvable" % PATH)
		return
	var header: PackedStringArray = PackedStringArray()
	while not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line == "":
			continue
		var cols: PackedStringArray = line.split("|")
		if header.is_empty():
			header = cols
			continue
		var row: Dictionary = {}
		for i: int in header.size():
			row[header[i]] = cols[i] if i < cols.size() else ""
		var card: Dictionary = {
			"id": String(row["Id"]), "name": String(row["Nom"]), "type": String(row["Type"]),
			"cost": int(row["Cout"]), "atk": int(row["Atq"]), "hp": int(row["PV"]),
			"pa": int(row.get("PA", "1")) if row.has("PA") else 1,
			"pm": int(row.get("PM", "2")) if row.has("PM") else 2,
			"po": int(row.get("PO", "1")) if row.has("PO") else 1,
			"rarity": String(row["Rarete"]) if String(row["Rarete"]) != "" else "C",
			"classe": String(row["Classe"]), "sort": String(row["Sort"]), "sort_cost": int(row["SortCout"]),
			"effet": String(row["Effet"]), "valeur": String(row["Valeur"]), "duree": int(row["Duree"]),
			"cible": String(row["Cible"]), "sprite": String(row["Sprite"]),
			"nation": String(row.get("Nation", "")), "name_en": String(row.get("NomEn", "")),
			"flavor_fr": String(row.get("FlavorFr", "")), "flavor_en": String(row.get("FlavorEn", "")),
		}
		var kws: Array = []
		for k in String(row.get("MotsCles", "")).split(";"):
			var kk: String = k.strip_edges()
			if kk != "":
				kws.append(kk)
		card["keywords"] = kws
		_cards[card["id"]] = card
		_order.append(card["id"])


static func get_card(id: String) -> Dictionary:
	_load()
	if id.contains("@") or id.contains("~"):
		return _leveled(id)
	var c: Dictionary = _cards.get(id, {})
	if c.is_empty():
		return c
	var out: Dictionary = c.duplicate()
	out["lvl"] = 1
	out["base_id"] = id
	return out


const MAX_LEVEL := 5


## Langue de l'interface : « en » si l'anglais est actif, sinon « fr ».
static func lang() -> String:
	return "en" if TranslationServer.get_locale().begins_with("en") else "fr"


## Nom affiché de la carte (anglais si disponible et si la langue est l'anglais).
static func display_name(card: Dictionary) -> String:
	if lang() == "en" and String(card.get("name_en", "")) != "":
		return String(card["name_en"])
	return String(card.get("name", ""))


## Petite phrase d'ambiance (punchline) dans la langue active ; "" s'il n'y en a pas.
static func flavor(card: Dictionary) -> String:
	var key: String = "flavor_en" if lang() == "en" else "flavor_fr"
	var t: String = String(card.get(key, ""))
	if t == "":
		t = String(card.get("flavor_fr", ""))
	return t


static func base_of(key: String) -> String:
	return key.get_slice("~", 0).get_slice("@", 0)


static func level_of(key: String) -> int:
	var head: String = key.get_slice("~", 0)
	if not head.contains("@"):
		return 1
	return clampi(int(head.get_slice("@", 1).get_slice(".", 0)), 1, MAX_LEVEL)


## Fortifications d'une clé (« id@3~am » -> « am »).
static func forts_of(key: String) -> String:
	return key.get_slice("~", 1) if key.contains("~") else ""


## --- Évolutions : aux niveaux 3 et 5, un chemin « a » (coût −1) ou « b » (puissance) ---

const EVO_LEVELS: Array = [3, 5]


## Chemins choisis, une lettre par palier atteint (« a » par défaut : anciennes sauvegardes).
static func paths_of(key: String) -> String:
	var head: String = key.get_slice("~", 0)
	var stored: String = head.get_slice(".", 1) if head.contains(".") else ""
	var out: String = ""
	var lvl: int = level_of(key)
	for i: int in EVO_LEVELS.size():
		if lvl >= int(EVO_LEVELS[i]):
			out += "b" if i < stored.length() and stored[i] == "b" else "a"
	return out


## Clé de collection : « id[@niveau[.chemins]][~fortifications] » (niveau 1 = id nu ; chemins omis s'ils valent tous « a »).
static func key_of(id: String, lvl: int, forts: String = "", paths: String = "") -> String:
	var k: String = id if lvl <= 1 else "%s@%d" % [id, lvl]
	var n: int = 0
	for t: Variant in EVO_LEVELS:
		if lvl >= int(t):
			n += 1
	var p: String = paths.substr(0, n)
	if p.contains("b"):
		k += "." + p + "a".repeat(n - p.length())
	return k if forts == "" else "%s~%s" % [k, forts]


## Mot-clé offert par l'Apothéose (niveau 5, chemin « b ») selon la nation.
const NATION_KEYWORD := {"Sylvestre": "regeneration", "Brasier": "perforation", "Cristaux": "initiative",
	"Marées": "provocation", "Brumes": "vol", "Cimes": "perforation", "Sables": "vol", "Vents": "initiative",
	"Ombres": "initiative", "Rouages": "perforation", "Arènes": "initiative", "Aimants": "provocation", "": "provocation"}


## Un sort dont la valeur peut grandir (sinon son évolution « b » fait piocher).
static func _scales(card: Dictionary) -> bool:
	return String(card["effet"]) not in ["invoquer", "etourdir", "etourdir_zone", ""] and String(card["valeur"]).is_valid_int()


## Nom et effet de l'évolution `path` obtenue en atteignant le niveau `lvl` (3 ou 5), pour la carte `key`.
static func evolution_info(key: String, lvl: int, path: String) -> Dictionary:
	var c: Dictionary = get_card(base_of(key))
	var en: bool = lang() == "en"
	if path == "a":
		return {"name": "Swiftness" if en else "Élan", "text": "mana cost −1" if en else "coût en mana −1"}
	if String(c["type"]) != "Creature":
		if _scales(c):
			return {"name": "Power" if en else "Puissance", "text": "effect +1 more" if en else "effet +1 de plus"}
		return {"name": "Echo" if en else "Écho", "text": "draw 1 card" if en else "pioche 1 carte"}
	if lvl < 5:
		return {"name": "Vigor" if en else "Vigueur", "text": "+1 ATK more" if en else "+1 ATQ de plus"}
	var kw: String = String(NATION_KEYWORD.get(String(c.get("nation", "")), "provocation"))
	var name: String = "Apotheosis" if en else "Apothéose"
	if (c["keywords"] as Array).has(kw):
		return {"name": name, "text": "+1 ATK, +2 HP" if en else "+1 ATQ, +2 PV"}
	return {"name": name, "text": ("%s, +1 HP" if en else "%s, +1 PV") % kw_label(kw)}


## Le chemin « a » (coût −1) n'apporte rien si le coût est déjà au plancher.
static func evolution_useful(key: String, path: String) -> bool:
	if path != "a":
		return true
	var c: Dictionary = get_card(base_of(key))
	var cur: Dictionary = get_card(key_of(base_of(key), level_of(key), "", paths_of(key)))
	return int(c["cost"]) > 0 and int(cur["cost"]) > 1


static func kw_label(kw: String) -> String:
	var fr := {"provocation": "Provocation", "initiative": "Initiative", "regeneration": "Régénération", "perforation": "Perforation", "vol": "Vol"}
	var en := {"provocation": "Taunt", "initiative": "Initiative", "regeneration": "Regeneration", "perforation": "Piercing", "vol": "Lifesteal"}
	return String((en if lang() == "en" else fr).get(kw, kw))


## --- Fortification ---
## Chaque option a un gain (plus / kw) et une contrepartie (minus / cost). Les 2 premières fortifications se
## choisissent dans la liste de la nation ; la 3e est l'apogée de la nation, plus chère et plus forte.
## Les codes majuscules sont ceux d'avant les compromis : ils restent actifs sur les cartes déjà fortifiées.
const FORTS := {
	"A": {"stat": "pa"}, "M": {"stat": "pm"}, "O": {"stat": "po"}, "P": {"kw": "provocation"},
	"I": {"kw": "initiative"}, "R": {"kw": "regeneration"}, "F": {"kw": "perforation"}, "V": {"kw": "vol"},
	"a": {"fr": "Célérité", "en": "Haste", "plus": {"pa": 1}, "minus": {"hp": 1}},
	"m": {"fr": "Foulée", "en": "Stride", "plus": {"pm": 1}, "minus": {"atk": 1}},
	"o": {"fr": "Longue-vue", "en": "Far sight", "plus": {"po": 1, "hp": 1}, "minus": {"atk": 1}},
	"s": {"fr": "Carapace", "en": "Carapace", "plus": {"hp": 2}, "minus": {"pm": 1}},
	"t": {"fr": "Tranchant", "en": "Edge", "plus": {"atk": 2}, "minus": {"pm": 1}},
	"p": {"fr": "Rempart", "en": "Bulwark", "kw": "provocation", "plus": {"hp": 1}, "minus": {"atk": 1}},
	"i": {"fr": "Réflexes", "en": "Reflexes", "kw": "initiative", "plus": {"atk": 1, "hp": 1}, "minus": {"pm": 1}},
	"r": {"fr": "Sève", "en": "Sap", "kw": "regeneration", "minus": {"atk": 1}},
	"f": {"fr": "Percée", "en": "Breach", "kw": "perforation", "plus": {"atk": 1}, "minus": {"pm": 1}},
	"v": {"fr": "Siphon", "en": "Siphon", "kw": "vol", "minus": {"hp": 1}},
	"1": {"apex": true, "fr": "Cœur de l'Ancien", "en": "Elder Heart", "kw": "regeneration", "plus": {"hp": 2}, "cost": 1},
	"2": {"apex": true, "fr": "Fureur ardente", "en": "Blazing Fury", "plus": {"atk": 3, "hp": 2}, "minus": {"pm": 1}},
	"3": {"apex": true, "fr": "Facette parfaite", "en": "Perfect Facet", "plus": {"po": 1, "atk": 2, "hp": 2}, "cost": 1},
	"4": {"apex": true, "fr": "Maître des flots", "en": "Tide Master", "kw": "provocation", "plus": {"hp": 6}, "minus": {"atk": 1}},
	"5": {"apex": true, "fr": "Étreinte des brumes", "en": "Mist Embrace", "kw": "vol", "plus": {"atk": 2, "hp": 4}, "cost": 1},
	"6": {"apex": true, "fr": "Colosse", "en": "Colossus", "kw": "perforation", "plus": {"hp": 6}, "minus": {"pm": 1}},
	"7": {"apex": true, "fr": "Mirage", "en": "Mirage", "kw": "vol", "plus": {"pm": 1, "hp": 2}, "minus": {"atk": 1}},
	"8": {"apex": true, "fr": "Tempête", "en": "Tempest", "plus": {"pa": 1, "pm": 1, "atk": 2}, "minus": {"hp": 1}},
	"9": {"apex": true, "fr": "Lame noire", "en": "Black Blade", "kw": "initiative", "plus": {"atk": 3, "hp": 2}, "minus": {"pm": 1}},
	"0": {"apex": true, "fr": "Surchauffe", "en": "Overdrive", "kw": "perforation", "plus": {"pa": 1, "atk": 2, "hp": 1}, "cost": 1},
	"y": {"apex": true, "fr": "Ovation", "en": "Ovation", "kw": "initiative", "plus": {"pm": 1, "atk": 3}, "minus": {"hp": 1}},
	"z": {"apex": true, "fr": "Pôle d'acier", "en": "Steel Pole", "kw": "provocation", "plus": {"hp": 5, "atk": 1}, "minus": {"pm": 1}},
	"x": {"apex": true, "fr": "Prouesse", "en": "Prowess", "plus": {"atk": 2, "hp": 1}, "cost": 1},
}
const MAX_FORTS := 3

## Options proposées par nation : 3 options ordinaires + l'apogée.
const NATION_FORTS := {
	"Sylvestre": ["r", "p", "s", "1"], "Brasier": ["t", "f", "o", "2"], "Cristaux": ["i", "o", "a", "3"],
	"Marées": ["p", "s", "r", "4"], "Brumes": ["v", "m", "i", "5"], "Cimes": ["s", "p", "f", "6"],
	"Sables": ["v", "s", "o", "7"], "Vents": ["m", "i", "a", "8"], "Ombres": ["t", "i", "v", "9"],
	"Rouages": ["a", "f", "s", "0"], "Arènes": ["t", "m", "i", "y"], "Aimants": ["s", "p", "o", "z"], "": ["a", "s", "t", "x"],
}


static func fort_options(key: String) -> Array:
	var c: Dictionary = get_card(base_of(key))
	return NATION_FORTS.get(String(c.get("nation", "")), NATION_FORTS[""])


## Nom court d'une fortification dans la langue active.
static func fort_name(code: String) -> String:
	var f: Dictionary = FORTS.get(code, {})
	if f.has("fr"):
		return String(f["en" if lang() == "en" else "fr"])
	return fort_gain(code)


static func _stat_label(stat: String) -> String:
	var fr := {"atk": "ATQ", "hp": "PV", "pa": "PA", "pm": "PM", "po": "PO"}
	var en := {"atk": "ATK", "hp": "HP", "pa": "AP", "pm": "MP", "po": "RNG"}
	return String((en if lang() == "en" else fr)[stat])


static func fort_gain(code: String) -> String:
	var f: Dictionary = FORTS.get(code, {})
	var parts: Array = []
	if f.has("stat"):
		parts.append("+1 " + _stat_label(String(f["stat"])))
	if f.has("kw"):
		parts.append(kw_label(String(f["kw"])))
	for st: String in (f.get("plus", {}) as Dictionary):
		parts.append("+%d %s" % [int(f["plus"][st]), _stat_label(st)])
	return ", ".join(PackedStringArray(parts))


## Contrepartie réellement payée par `card` : la stat perdue, ou +1 mana si la carte ne peut pas la payer
## (aucune stat ne tombe sous 1). Retourne {"minus": {stat: n}, "cost": n}.
static func fort_penalty(card: Dictionary, code: String) -> Dictionary:
	var f: Dictionary = FORTS.get(code, {})
	var minus: Dictionary = {}
	var cost: int = int(f.get("cost", 0))
	for st: String in (f.get("minus", {}) as Dictionary):
		if int(card[st]) - int(f["minus"][st]) >= 1:
			minus[st] = int(f["minus"][st])
		else:
			cost += 1
	return {"minus": minus, "cost": cost}


## Texte de la contrepartie, pour la carte `key` si elle est donnée.
static func fort_price(code: String, key: String = "") -> String:
	var f: Dictionary = FORTS.get(code, {})
	var pen: Dictionary = {"minus": f.get("minus", {}), "cost": int(f.get("cost", 0))}
	if key != "":
		pen = fort_penalty(get_card(key), code)
	var parts: Array = []
	for st: String in (pen["minus"] as Dictionary):
		parts.append("−%d %s" % [int(pen["minus"][st]), _stat_label(st)])
	if int(pen["cost"]) > 0:
		parts.append("+%d mana" % int(pen["cost"]))
	return ", ".join(PackedStringArray(parts))


static func _apply_forts(c: Dictionary, forts: String) -> void:
	var kws: Array = (c["keywords"] as Array).duplicate()
	for ch in forts:
		var f: Dictionary = FORTS.get(String(ch), {})
		if f.has("stat"):
			c[String(f["stat"])] = int(c[String(f["stat"])]) + 1
		if f.has("kw") and not kws.has(String(f["kw"])):
			kws.append(String(f["kw"]))
		for st: String in (f.get("plus", {}) as Dictionary):
			c[st] = int(c[st]) + int(f["plus"][st])
		var pen: Dictionary = fort_penalty(c, String(ch))
		for st2: String in (pen["minus"] as Dictionary):
			c[st2] = int(c[st2]) - int(pen["minus"][st2])
		c["cost"] = int(c["cost"]) + int(pen["cost"])
	c["keywords"] = kws


## Carte « id@n.chemins~forts » : créatures +1 ATQ/+1 PV par niveau, sorts +1 à l'effet par niveau ;
## aux niveaux 3 et 5, évolution « a » (coût −1, plancher 1) ou « b » ; puis les fortifications.
static func _leveled(key: String) -> Dictionary:
	var base: String = base_of(key)
	var lvl: int = level_of(key)
	if not _cards.has(base):
		return {}
	var c: Dictionary = (_cards[base] as Dictionary).duplicate()
	c["lvl"] = lvl
	c["base_id"] = base
	c["forts"] = forts_of(key)
	c["paths"] = paths_of(key)
	c["id"] = key
	var creature: bool = String(c["type"]) == "Creature"
	var scales: bool = not creature and _scales(c)
	if creature:
		c["atk"] = int(c["atk"]) + (lvl - 1)
		c["hp"] = int(c["hp"]) + (lvl - 1)
	elif String(c["effet"]) not in ["invoquer", ""] and String(c["valeur"]).is_valid_int():
		c["valeur"] = str(int(c["valeur"]) + (lvl - 1))
	var red: int = 0
	var paths: String = String(c["paths"])
	for i: int in paths.length():
		if paths[i] == "a":
			red += 1
		elif not creature:
			if scales:
				c["valeur"] = str(int(c["valeur"]) + 1)
			else:
				c["draw"] = int(c.get("draw", 0)) + 1
		elif i == 0:
			c["atk"] = int(c["atk"]) + 1
		else:
			var kw: String = String(NATION_KEYWORD.get(String(c.get("nation", "")), "provocation"))
			var kws: Array = (c["keywords"] as Array).duplicate()
			if kws.has(kw):
				c["atk"] = int(c["atk"]) + 1
				c["hp"] = int(c["hp"]) + 2
			else:
				kws.append(kw)
				c["keywords"] = kws
				c["hp"] = int(c["hp"]) + 1
	var base_cost: int = int(c["cost"])
	if base_cost > 0:
		c["cost"] = maxi(1, base_cost - red)
	if creature:
		_apply_forts(c, String(c["forts"]))
	return c


## --- Synergies de deck : créatures fusionnées (niveau 2+) d'une même nation ---

const SYNERGY_TIERS: Array = [3, 6]
## Par nation : bonus du palier 1 puis du palier 2 (le palier 2 remplace le 1).
## atk/hp/pm/kw : sur vos créatures fusionnées de la nation ; hero : PV de votre héros ; foe : PV retirés au héros adverse ; draw : cartes en plus.
const SYNERGIES := {
	"Sylvestre": [{"hp": 1}, {"hp": 1, "hero": 3}],
	"Brasier": [{"foe": 2}, {"foe": 3, "atk": 1}],
	"Cristaux": [{"hero": 2}, {"hero": 3, "draw": 1}],
	"Marées": [{"hero": 3}, {"hero": 6}],
	"Brumes": [{"hp": 1}, {"hp": 1, "kw": "vol"}],
	"Cimes": [{"hp": 1}, {"hp": 2}],
	"Sables": [{"hero": 2}, {"hp": 1, "hero": 4}],
	"Vents": [{"pm": 1, "hero": 2}, {"pm": 1, "atk": 1, "hero": 3}],
	"Ombres": [{"foe": 2}, {"foe": 3}],
	"Rouages": [{"hero": 2}, {"hp": 1, "draw": 1}],
	"Arènes": [{"atk": 1}, {"atk": 1, "foe": 2}],
	"Aimants": [{"hp": 1}, {"hp": 2, "hero": 2}],
}


## Synergies actives d'un deck : [{nation, count, tier (1 ou 2), bonus}].
static func synergies(deck: Array) -> Array:
	var counts: Dictionary = {}
	for k: Variant in deck:
		var c: Dictionary = get_card(String(k))
		if c.is_empty() or int(c["lvl"]) < 2 or String(c["type"]) != "Creature" or not SYNERGIES.has(String(c["nation"])):
			continue
		counts[String(c["nation"])] = int(counts.get(String(c["nation"]), 0)) + 1
	var out: Array = []
	for n: String in SYNERGIES:
		var count: int = int(counts.get(n, 0))
		var tier: int = 2 if count >= int(SYNERGY_TIERS[1]) else (1 if count >= int(SYNERGY_TIERS[0]) else 0)
		if tier > 0:
			out.append({"nation": n, "count": count, "tier": tier, "bonus": SYNERGIES[n][tier - 1]})
	return out


static func synergy_text(syn: Dictionary) -> String:
	var en: bool = lang() == "en"
	var b: Dictionary = syn["bonus"]
	var units: Array = []
	for st: String in ["atk", "hp", "pm"]:
		if b.has(st):
			units.append("+%d %s" % [int(b[st]), _stat_label(st)])
	if b.has("kw"):
		units.append(kw_label(String(b["kw"])))
	var parts: Array = []
	if not units.is_empty():
		parts.append(("fused creatures: " if en else "créatures fusionnées : ") + ", ".join(PackedStringArray(units)))
	if b.has("hero"):
		parts.append(("your hero +%d HP" if en else "votre héros +%d PV") % int(b["hero"]))
	if b.has("foe"):
		parts.append(("enemy hero −%d HP" if en else "héros adverse −%d PV") % int(b["foe"]))
	if b.has("draw"):
		parts.append(("+%d starting card" if en else "+%d carte au départ") % int(b["draw"]))
	return "%s %d/%d — %s" % [String(syn["nation"]), int(syn["count"]), int(SYNERGY_TIERS[int(syn["tier"]) - 1]), " ; ".join(PackedStringArray(parts))]


static func all_ids() -> Array:
	_load()
	return _order.duplicate()


## Cartes qui peuvent figurer dans un deck (tout sauf les jetons).
static func collectible_ids() -> Array:
	_load()
	var out: Array = []
	for id: String in _order:
		if String(_cards[id]["type"]) != "Jeton":
			out.append(id)
	return out


static func rarity_label(r: String) -> String:
	return String(RARITIES.get(r, "Commune"))


## Texte d'un effet ("Inflige 4 dégâts à une créature ennemie", …).
static func effect_text(card: Dictionary, creature_sort: bool = false) -> String:
	var echo: int = int(card.get("draw", 0))
	if echo > 0:
		var plain: Dictionary = card.duplicate()
		plain.erase("draw")
		return effect_text(plain, creature_sort) + ((" · draw %d" if lang() == "en" else " · pioche %d") % echo)
	var v: String = String(card["valeur"])
	var d: int = int(card["duree"])
	var t: String = ""
	if lang() == "en":
		return _effect_text_en(card, v, d)
	match String(card["effet"]):
		"degats":
			t = "Inflige %s dégâts" % v + _target_suffix(card)
		"degats_zone":
			t = "Inflige %s dégâts à toutes les créatures ennemies" % v
		"degats_heros":
			t = "Inflige %s dégâts au héros ennemi" % v
		"soin":
			t = "Rend %s PV" % v + _target_suffix(card)
		"soin_zone":
			t = "Rend %s PV à toutes vos créatures" % v
		"atq":
			t = "+%s attaque" % v + _target_suffix(card)
		"atq_zone":
			t = "+%s attaque à toutes vos créatures" % v
		"bouclier":
			t = "+%s PV" % v + _target_suffix(card)
		"bouclier_zone":
			t = "+%s PV à toutes vos créatures" % v
		"etourdir":
			t = "Étourdit %d tour" % maxi(d, 1) + _target_suffix(card)
		"etourdir_zone":
			t = "Étourdit toutes les créatures ennemies %d tour" % maxi(d, 1)
		"poison":
			t = "Poison : %s dégâts par tour pendant %d tours" % [v, d] + _target_suffix(card)
		"invoquer":
			var tok: Dictionary = get_card(v)
			t = "Invoque %s (%d/%d) sur une case libre de votre zone de déploiement" % [tok.get("name", "une créature"), int(tok.get("atk", 0)), int(tok.get("hp", 0))]
		"pioche":
			t = "Pioche %s cartes" % v
		"mana":
			t = "+%s mana ce tour" % v
	return t


static func _effect_text_en(card: Dictionary, v: String, d: int) -> String:
	var tg: String = _target_suffix_en(card)
	match String(card["effet"]):
		"degats":
			return "Deals %s damage" % v + tg
		"degats_zone":
			return "Deals %s damage to all enemy creatures" % v
		"degats_heros":
			return "Deals %s damage to the enemy hero" % v
		"soin":
			return "Restores %s HP" % v + tg
		"soin_zone":
			return "Restores %s HP to all your creatures" % v
		"atq":
			return "+%s attack" % v + tg
		"atq_zone":
			return "+%s attack to all your creatures" % v
		"bouclier":
			return "+%s HP" % v + tg
		"bouclier_zone":
			return "+%s HP to all your creatures" % v
		"etourdir":
			return "Stuns for %d turn" % maxi(d, 1) + tg
		"etourdir_zone":
			return "Stuns all enemy creatures for %d turn" % maxi(d, 1)
		"poison":
			return "Poison: %s damage per turn for %d turns" % [v, d] + tg
		"invoquer":
			var tok: Dictionary = get_card(v)
			return "Summons %s (%d/%d) on a free tile of your deployment zone" % [display_name(tok) if not tok.is_empty() else "a creature", int(tok.get("atk", 0)), int(tok.get("hp", 0))]
		"pioche":
			return "Draw %s cards" % v
		"mana":
			return "+%s mana this turn" % v
	return ""


static func _target_suffix_en(card: Dictionary) -> String:
	match String(card["cible"]):
		"ennemi":
			return " to an enemy creature"
		"ennemi_ou_heros":
			return " to an enemy target"
		"allie":
			return " to one of your creatures"
		"allie_ou_heros":
			return " to an allied target"
	return ""


static func _target_suffix(card: Dictionary) -> String:
	match String(card["cible"]):
		"ennemi":
			return " à une créature ennemie"
		"ennemi_ou_heros":
			return " à une cible ennemie"
		"allie":
			return " à une de vos créatures"
		"allie_ou_heros":
			return " à une cible alliée"
	return ""
