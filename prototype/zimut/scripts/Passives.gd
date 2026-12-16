class_name Passives
extends RefCounted
## Passives.gd — Sorts passifs communs à tous les héros (déc. 2026).
##
## Règle de conception : un passif n'est JAMAIS un bonus de stat permanent (voies, talents communs,
## bonus de style et équipement s'en chargent). Chaque passif se déclenche dans une situation de
## combat, ou demande un choix de jeu : il change la façon de jouer, pas seulement les chiffres.
##
## 3 emplacements, ouverts aux niveaux 10, 15 et 20 du héros. Les 20 passifs sont disponibles dès
## qu'un emplacement est ouvert ; on les change librement hors combat. Ils sont enregistrés dans
## chaque build (Builds._store_voie / _apply_voie) : deux équipes des mêmes héros peuvent donc
## avoir des passifs différents.
##
## Stockage : data["roster"][classe]["passives"] = ["id", "id", ""]
## En combat : entité["passives"] = {id: true} (GameManager.init_entities), lu par Combat.calc_damage
## et les crochets de GameManager (soins, altérations, début / fin de tour, K.O.…).

const SLOT_LEVELS: Array[int] = [10, 15, 20]
const MAX_SLOTS := 3

## Valeurs (réglables après les simulations)
const OUVERTURE_PCT := 25          # cible à PV pleins
const ACHEVEMENT_PCT := 20         # cible sous ACHEVEMENT_HP
const ACHEVEMENT_HP := 0.30
const OPPORTUNISTE_PCT := 15       # cible ralentie, immobilisée ou étourdie
const SNIPER_PCT_PER_CELL := 4     # par case au-delà de SNIPER_FROM
const SNIPER_FROM := 3
const SNIPER_MAX := 16
const BAGARREUR_PCT := 15          # cible au contact
const REMPART_HP := 0.35           # sous ce seuil : dégâts subis −REMPART_PCT
const REMPART_PCT := 20
const SECONDE_PEAU_PCT := 30       # premier coup reçu à chaque tour de jeu
const EPINES_PCT := 15
const GARDE_PCT := 15              # immobile pendant son tour : dégâts subis −15 % jusqu'à son prochain tour
const SECOURS_HP := 0.40
const SECOURS_PCT := 20
const VAMPIRISME_PCT := 8
const PROTECTEUR_PCT := 10
const CONCENTRATION_PA := 2        # PA non dépensés en fin de tour
const CONCENTRATION_PCT := 10
const LYNX_MAX := 2                # portée +1 par PM restant, au plus +2

## id, nom, icône, catégorie, description
const LIST: Array = [
	["ouverture", "Ouverture", "🎯", "attaque", "+25 % de dégâts sur une cible qui a tous ses PV."],
	["achevement", "Achèvement", "💀", "attaque", "+20 % de dégâts sur une cible sous 30 % de ses PV."],
	["opportuniste", "Opportuniste", "🕸", "attaque", "+15 % de dégâts sur une cible ralentie, immobilisée ou étourdie."],
	["ferveur", "Ferveur", "🔥", "attaque", "Vaincre un ennemi rend 1 PA (une fois par tour)."],
	["sniper", "Sniper", "🏹", "attaque", "+4 % de dégâts par case au-delà de 3 (maximum +16 %)."],
	["bagarreur", "Bagarreur", "👊", "attaque", "+15 % de dégâts sur une cible au contact."],
	["venin_tenace", "Venin tenace", "☠", "attaque", "Poison, brûlure et saignement infligés durent 1 tour de plus."],
	["dernier_rempart", "Dernier rempart", "🛡", "defense", "Sous 35 % de ses PV : −20 % de dégâts subis."],
	["seconde_peau", "Seconde peau", "🪨", "defense", "Le premier coup reçu à chaque tour de jeu est réduit de 30 %."],
	["epines", "Épines", "🌵", "defense", "Renvoie 15 % des dégâts reçus au corps à corps."],
	["garde", "Garde", "⛨", "defense", "Finir son tour sans s'être déplacé : −15 % de dégâts subis jusqu'à son prochain tour."],
	["esprit_clair", "Esprit clair", "🧠", "defense", "Les altérations subies durent 1 tour de moins (au moins 1)."],
	["sang_froid", "Sang-froid", "❄", "defense", "Les coups critiques reçus n'infligent pas de dégâts en plus."],
	["main_secourable", "Main secourable", "🤲", "soutien", "+20 % de soins sur un allié sous 40 % de ses PV."],
	["vampirisme", "Vampirisme", "🩸", "soutien", "Récupère 8 % des dégâts infligés par ses sorts."],
	["benediction_durable", "Bénédiction durable", "✨", "soutien", "Les bonus lancés sur un allié durent 1 tour de plus."],
	["protecteur", "Protecteur", "🤝", "soutien", "Les alliés au contact subissent 10 % de dégâts en moins."],
	["pas_cadence", "Pas cadencé", "👣", "tempo", "+1 PM à chaque tour impair (1er, 3e, 5e…)."],
	["oeil_de_lynx", "Œil de lynx", "👁", "tempo", "Chaque PM encore disponible donne +1 de portée aux sorts (maximum +2)."],
	["concentration", "Concentration", "🧘", "tempo", "Finir son tour avec au moins 2 PA non dépensés : +10 % de dégâts et de soins au tour suivant."],
]

const CATEGORIES := {
	"attaque": {"label": "Attaque", "color": Color(0.95, 0.50, 0.40)},
	"defense": {"label": "Défense", "color": Color(0.50, 0.70, 0.98)},
	"soutien": {"label": "Soutien", "color": Color(0.50, 0.92, 0.60)},
	"tempo": {"label": "Tempo", "color": Color(0.98, 0.82, 0.40)},
}

## Passifs conseillés selon le tag principal du style de jeu (bouton CONSEILLÉS).
const ADVICE := {
	"frappe": ["achevement", "bagarreur", "ferveur"],
	"zone": ["ouverture", "concentration", "venin_tenace"],
	"controle": ["opportuniste", "garde", "esprit_clair"],
	"alteration": ["venin_tenace", "opportuniste", "oeil_de_lynx"],
	"soutien": ["main_secourable", "concentration", "dernier_rempart"],
	"renfort": ["benediction_durable", "protecteur", "concentration"],
	"protection": ["garde", "protecteur", "epines"],
	"puissance": ["ouverture", "achevement", "sniper"],
	"invocation": ["concentration", "oeil_de_lynx", "dernier_rempart"],
	"mobilite": ["pas_cadence", "sniper", "achevement"],
}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for row: Array in LIST:
		out.append(String(row[0]))
	return out


static func info(id: String) -> Dictionary:
	for row: Array in LIST:
		if String(row[0]) == id:
			return {"id": id, "name": String(row[1]), "icon": String(row[2]), "cat": String(row[3]), "desc": String(row[4])}
	return {}


## Nombre d'emplacements ouverts à ce niveau de héros.
static func slots_for_level(level: int) -> int:
	var n: int = 0
	for l: int in SLOT_LEVELS:
		if level >= l:
			n += 1
	return n


static func _entry(data: Dictionary, classe: String) -> Dictionary:
	return (data.get("roster", {}) as Dictionary).get(classe, {})


## Les 3 emplacements du héros ("" = vide). Un passif dans un emplacement fermé est ignoré.
static func slots(data: Dictionary, classe: String) -> Array[String]:
	var raw: Array = _entry(data, classe).get("passives", [])
	var out: Array[String] = []
	for i: int in MAX_SLOTS:
		var id: String = String(raw[i]) if i < raw.size() else ""
		out.append(id if info(id).size() > 0 else "")
	return out


## Passifs actifs (emplacements ouverts, sans doublon).
static func equipped(data: Dictionary, classe: String) -> Array[String]:
	var lvl: int = int(_entry(data, classe).get("level", 1))
	var open: int = slots_for_level(lvl)
	var out: Array[String] = []
	var s: Array[String] = slots(data, classe)
	for i: int in open:
		if s[i] != "" and not out.has(s[i]):
			out.append(s[i])
	return out


## "" si possible, sinon la raison.
static func set_slot(data: Dictionary, classe: String, slot: int, id: String) -> String:
	var ent: Dictionary = _entry(data, classe)
	if ent.is_empty():
		return "Héros inconnu."
	if slot < 0 or slot >= MAX_SLOTS:
		return "Emplacement inconnu."
	if slot >= slots_for_level(int(ent.get("level", 1))):
		return "Emplacement débloqué au niveau %d." % SLOT_LEVELS[slot]
	if id != "" and info(id).is_empty():
		return "Passif inconnu."
	var s: Array[String] = slots(data, classe)
	if id != "":
		for i: int in MAX_SLOTS:
			if i != slot and s[i] == id:
				s[i] = ""   # déplacé d'un emplacement à l'autre
	s[slot] = id
	ent["passives"] = Array(s)
	return ""


## Remplit les emplacements ouverts avec les passifs conseillés pour le style du build actif.
static func suggest(data: Dictionary, classe: String) -> Array[String]:
	var coh: Dictionary = Styles.coherence(data, classe)
	var tag: String = String(coh.get("tag", ""))
	var out: Array[String] = []
	for id: Variant in ADVICE.get(tag, ADVICE["puissance"]):
		out.append(String(id))
	return out


static func apply_suggestion(data: Dictionary, classe: String) -> void:
	var sug: Array[String] = suggest(data, classe)
	var open: int = slots_for_level(int(_entry(data, classe).get("level", 1)))
	for i: int in open:
		set_slot(data, classe, i, sug[i] if i < sug.size() else "")


## Pour l'entité de combat : {id: true}.
static func combat_set(data: Dictionary, classe: String) -> Dictionary:
	var out: Dictionary = {}
	for id: String in equipped(data, classe):
		out[id] = true
	return out


static func has(e: Dictionary, id: String) -> bool:
	return bool((e.get("passives", {}) as Dictionary).get(id, false))


# ── Règles de combat (sans état de partie : utilisables par Combat.calc_damage et l'IA) ──

## Multiplicateur de dégâts infligés par `att` à `tgt` (passifs de l'attaquant).
static func dealt_mult(att: Dictionary, tgt: Dictionary, dtype: String) -> float:
	if (att.get("passives", {}) as Dictionary).is_empty() or dtype == "dot":
		return 1.0
	var m: float = 1.0
	var pv: int = int(tgt.get("current_pv", 0))
	var mx: int = maxi(1, int(tgt.get("max_pv", 1)))
	if has(att, "ouverture") and pv >= mx:
		m *= 1.0 + OUVERTURE_PCT / 100.0
	if has(att, "achevement") and float(pv) < float(mx) * ACHEVEMENT_HP:
		m *= 1.0 + ACHEVEMENT_PCT / 100.0
	if has(att, "opportuniste") and (Combat.has_status(tgt, "slow") or Combat.has_status(tgt, "root") or Combat.has_status(tgt, "stun")):
		m *= 1.0 + OPPORTUNISTE_PCT / 100.0
	var d: int = Combat.manhattan(Vector2i(int(att.get("x", 0)), int(att.get("y", 0))), Vector2i(int(tgt.get("x", 0)), int(tgt.get("y", 0))))
	if has(att, "sniper") and d > SNIPER_FROM:
		m *= 1.0 + minf(SNIPER_MAX, float((d - SNIPER_FROM) * SNIPER_PCT_PER_CELL)) / 100.0
	if has(att, "bagarreur") and d == 1:
		m *= 1.0 + BAGARREUR_PCT / 100.0
	if has(att, "concentration") and bool(att.get("_concentre", false)):
		m *= 1.0 + CONCENTRATION_PCT / 100.0
	return m


## Multiplicateur de dégâts subis par `tgt` (passifs de la cible et de ses voisins), hors Seconde peau
## (qui se consomme : voir GameManager).
static func taken_mult(tgt: Dictionary) -> float:
	var m: float = 1.0
	if has(tgt, "dernier_rempart") and float(tgt.get("current_pv", 0)) < float(tgt.get("max_pv", 1)) * REMPART_HP:
		m *= 1.0 - REMPART_PCT / 100.0
	if has(tgt, "garde") and bool(tgt.get("_garde", false)):
		m *= 1.0 - GARDE_PCT / 100.0
	if bool(tgt.get("_protege", false)):
		m *= 1.0 - PROTECTEUR_PCT / 100.0
	return m


## Portée en plus pour Œil de lynx (PM encore disponibles).
static func range_bonus(e: Dictionary, spell_range: int) -> int:
	if not has(e, "oeil_de_lynx") or spell_range < 2 or spell_range >= 99:
		return 0
	return mini(LYNX_MAX, maxi(0, int(e.get("current_pm", 0))))
