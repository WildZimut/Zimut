class_name Combat
extends RefCounted
## Combat.gd — Règles pures (sans état) du combat tactique.
## - Analyse du texte des sorts (colonne "Effet" des CSV) en un "profil" exploitable
## - Statuts avec durée (poison, étourdissement, buffs...)
## - Formule de dégâts façon Dofus (stats, résistances %, critiques, dos)
## - Ligne de vue, directions

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Sorts qui repoussent la cible (nombre de cases) — signature Dofus
const PUSH := {
	"Coup d'épaule": 2,
	"Coup de bouclier": 1,
	"Coup écrasant": 2,
	"Tremblement de terre": 1,
	"Poing de pierre": 2,
	"Tir de recul": 2,
	"Éboulement": 1,
	"Séisme ambré": 1,
	"Fusil à pompe": 2,
	"Roquette": 1,
	"Tir de dispersion": 1,
	"Onde de choc": 2,
}

## V108 : sorts qui attirent la cible vers le lanceur (nombre de cases ; s'arrête au contact d'un obstacle ou d'une entité).
const PULL := {
	"Lasso": 2,
	"Flèche-grappin": 2,
	"Grappin mécanique": 3,
}

## V43 : états que les sorts « Combo » reconnaissent chez la cible (mot du texte -> statut).
const COMBO_STATES := {
	"poison": "poison", "saignement": "bleed", "brûlure": "burn", "étourdissement": "stun",
	"immobilisation": "root", "ralentissement": "slow", "malédiction": "curse",
	"affaiblissement": "weaken", "provocation": "taunted",
}
const COMBO_LABELS := {
	"poison": "empoisonnée", "bleed": "qui saigne", "burn": "en feu", "stun": "étourdie",
	"root": "immobilisée", "slow": "ralentie", "curse": "maudite", "weaken": "affaiblie", "taunted": "provoquée",
}

## V43 : bonus de dégâts/soins (en %) d'un sort grâce à ses synergies.
## `target` = cible du sort ({} pour un sort sans cible) ; `casts` = sorts déjà lancés par le lanceur ce tour.
static func synergy_pct(p: Dictionary, target: Dictionary, casts: Dictionary) -> int:
	var pct: int = 0
	var cs: String = String(p.get("combo_status", ""))
	if cs != "" and not target.is_empty() and has_status(target, cs):
		pct += int(p.get("combo_pct", 0))
	var ch: String = String(p.get("chain_spell", ""))
	if ch != "":
		for k: Variant in casts.keys():
			if String(k).to_lower() == ch and int(casts[k]) > 0:
				pct += int(p.get("chain_pct", 0))
				break
	return pct

const NEGATIVE: Array = ["poison", "bleed", "burn", "stun", "root", "slow", "curse", "weaken", "taunted", "demoralise", "def_down"]

const STATUS_INFO := {
	"poison":      {"label": "Poison",         "color": Color(0.66, 0.36, 0.86), "icon": "Po"},
	"bleed":       {"label": "Saignement",     "color": Color(0.86, 0.15, 0.20), "icon": "Sa"},
	"burn":        {"label": "Brûlure",        "color": Color(1.00, 0.50, 0.10), "icon": "Br"},
	"stun":        {"label": "Étourdi",        "color": Color(1.00, 0.90, 0.20), "icon": "Ét"},
	"root":        {"label": "Immobilisé",     "color": Color(0.60, 0.42, 0.22), "icon": "Im"},
	"slow":        {"label": "Ralenti",        "color": Color(0.35, 0.80, 0.95), "icon": "Ra"},
	"curse":       {"label": "Maudit (-PA)",   "color": Color(0.45, 0.20, 0.60), "icon": "Ma"},
	"weaken":      {"label": "Affaibli",       "color": Color(0.60, 0.60, 0.60), "icon": "Af"},
	"taunted":     {"label": "Provoqué",       "color": Color(0.95, 0.30, 0.30), "icon": "Pr"},
	"def_up":      {"label": "Défense +",      "color": Color(0.30, 0.55, 1.00), "icon": "Df"},
	"def_down":     {"label": "Défense −",      "color": Color(0.95, 0.45, 0.25), "icon": "Df−"},
	"mres_up":     {"label": "Rés. magie +",   "color": Color(0.55, 0.45, 1.00), "icon": "Rm"},
	"dmg_up":      {"label": "Dégâts +",       "color": Color(1.00, 0.60, 0.15), "icon": "Dg"},
	"pa_up":       {"label": "PA +",           "color": Color(0.30, 0.75, 1.00), "icon": "PA"},
	"pm_up":       {"label": "PM +",           "color": Color(0.35, 0.90, 0.45), "icon": "PM"},
	"dodge":       {"label": "Esquive +",      "color": Color(0.70, 0.90, 0.40), "icon": "Es"},
	"immune":      {"label": "Invulnérable",   "color": Color(1.00, 1.00, 0.70), "icon": "In"},
	"immune_phys": {"label": "Immunité phys.", "color": Color(0.90, 0.90, 0.60), "icon": "Ip"},
	"immune_mag":  {"label": "Immunité magie", "color": Color(0.70, 0.80, 1.00), "icon": "Im"},
	"immune_neg":  {"label": "Anti-altération", "color": Color(0.80, 1.00, 0.80), "icon": "An"},
	"invisible":   {"label": "Invisible",      "color": Color(0.80, 0.80, 0.90), "icon": "Iv"},
	"regen":       {"label": "Régénération",   "color": Color(0.40, 0.95, 0.50), "icon": "Rg"},
	"mark":        {"label": "Critique garanti", "color": Color(1.00, 0.85, 0.20), "icon": "Cr"},
	"guet":        {"label": "En garde",       "color": Color(0.40, 0.90, 1.00), "icon": "Gt"},
	"demoralise":  {"label": "Démoralisé",     "color": Color(0.62, 0.60, 0.70), "icon": "Dé"},
	"chief":       {"label": "Chef",            "color": Color(1.00, 0.80, 0.30), "icon": "★"},
}


# ═══════════════════════════════════════════════════════════════════════════
#  Terrain de combat (V477)
# ═══════════════════════════════════════════════════════════════════════════
## Terrain jouable posé sur le plateau (GameManager.terrain). Le terrain de la case de la cible est
## recopié dans `tgt["tile"]` (GameManager._refresh_board_markers) : calc_damage le lit sans avoir
## besoin de la grille.
##   move_cost : PM pour entrer sur la case (1 = normal)
##   mag       : multiplicateur des dégâts MAGIQUES subis (eau conductrice)
##   phys_ranged : multiplicateur des dégâts PHYSIQUES subis à distance (couvert des herbes)
const TERRAIN_TILES := {
	"eau":   {"label": "Eau",           "icon": "≈", "color": Color(0.24, 0.55, 0.88), "move_cost": 2,
		"mag": 1.25, "phys_ranged": 1.0},
	"herbe": {"label": "Hautes herbes", "icon": "♣", "color": Color(0.32, 0.62, 0.26), "move_cost": 1,
		"mag": 1.0, "phys_ranged": 0.80},
	# V481 : terrains obtenus en transformant les précédents ([terrain glace] / [terrain brule]).
	"glace": {"label": "Eau gelée",     "icon": "❄", "color": Color(0.66, 0.86, 0.98), "move_cost": 1,
		"mag": 1.0, "phys_ranged": 1.0, "from": "eau"},
	"brule": {"label": "Herbes brûlées", "icon": "⁂", "color": Color(0.28, 0.22, 0.18), "move_cost": 1,
		"mag": 1.0, "phys_ranged": 1.0, "from": "herbe"},
}


static func terrain_info(kind: String) -> Dictionary:
	return TERRAIN_TILES.get(kind, {})


## Initiative d'un combattant (V478) : la Sagesse donne le tempo, l'Agilité compte à moitié.
## Le tirage de début de combat ajoute ± StatEffects.INIT_RANDOM (GameManager.start_battle).
static func initiative(e: Dictionary) -> float:
	return float(e.get("wisdom", 0)) + float(e.get("agility", 0)) * 0.5


# ═══════════════════════════════════════════════════════════════════════════
#  Statuts
# ═══════════════════════════════════════════════════════════════════════════

static func status_info(id: String) -> Dictionary:
	if STATUS_INFO.has(id):
		return STATUS_INFO[id]
	return {"label": id, "color": Color.WHITE, "icon": "?"}


static func add_status(e: Dictionary, id: String, turns: int, value: float = 0.0) -> void:
	if not e.has("statuses"):
		e["statuses"] = []
	for s: Dictionary in e["statuses"]:
		if s["id"] == id:
			s["turns"] = maxi(int(s["turns"]), turns)
			s["value"] = maxf(float(s["value"]), value)
			return
	e["statuses"].append({"id": id, "turns": turns, "value": value})


static func has_status(e: Dictionary, id: String) -> bool:
	for s: Dictionary in e.get("statuses", []):
		if s["id"] == id:
			return true
	return false


static func status_value(e: Dictionary, id: String) -> float:
	for s: Dictionary in e.get("statuses", []):
		if s["id"] == id:
			return float(s["value"])
	return 0.0


static func remove_status(e: Dictionary, id: String) -> void:
	var kept: Array = []
	for s: Dictionary in e.get("statuses", []):
		if s["id"] != id:
			kept.append(s)
	e["statuses"] = kept


static func cure_negative(e: Dictionary) -> int:
	var kept: Array = []
	var removed: int = 0
	for s: Dictionary in e.get("statuses", []):
		if NEGATIVE.has(s["id"]):
			removed += 1
		else:
			kept.append(s)
	e["statuses"] = kept
	return removed



## Paires d'altérations qui réagissent entre elles, par ordre de priorité.
## « mult » s'applique à la somme des valeurs/tour des deux statuts (sauf base = "a" : valeur de « a » seule).
const REACTIONS: Array = [
	{"a": "burn", "b": "poison", "id": "combustion", "label": "Combustion", "mult": 2.0, "base": "sum", "consume": ["burn", "poison"], "color": Color(1.0, 0.55, 0.10)},
	{"a": "burn", "b": "bleed", "id": "hemorragie", "label": "Hémorragie ardente", "mult": 1.5, "base": "sum", "consume": ["bleed"], "color": Color(1.0, 0.30, 0.20)},
	{"a": "poison", "b": "bleed", "id": "sang_vicie", "label": "Sang vicié", "mult": 1.5, "base": "sum", "consume": ["bleed"], "color": Color(0.60, 0.30, 0.80)},
	{"a": "burn", "b": "slow", "id": "choc_thermique", "label": "Choc thermique", "mult": 2.0, "base": "a", "consume": ["slow"], "color": Color(0.90, 0.70, 1.0)},
]


## Réaction élémentaire déclenchée par les altérations actuelles de « e » ({} si aucune).
static func elemental_reaction(e: Dictionary) -> Dictionary:
	for r in REACTIONS:
		var rd: Dictionary = r
		if has_status(e, String(rd["a"])) and has_status(e, String(rd["b"])):
			var va: float = status_value(e, String(rd["a"]))
			var vb: float = status_value(e, String(rd["b"]))
			var base: float = va if String(rd.get("base", "sum")) == "a" else va + vb
			return {"id": String(rd["id"]), "label": String(rd["label"]),
				"dmg": maxi(1, roundi(base * float(rd["mult"]))),
				"consume": rd["consume"], "color": rd["color"]}
	return {}


# ═══════════════════════════════════════════════════════════════════════════
#  Géométrie
# ═══════════════════════════════════════════════════════════════════════════

static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func dir_to(a: Vector2i, b: Vector2i) -> Vector2i:
	var d: Vector2i = b - a
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


static func is_behind(att_pos: Vector2i, tgt_pos: Vector2i, tgt_facing: Vector2i) -> bool:
	if att_pos == tgt_pos or tgt_facing == Vector2i.ZERO:
		return false
	return dir_to(att_pos, tgt_pos) == tgt_facing


## Bresenham sur la grille : les obstacles (arbres/rochers) bloquent la vue.
static func has_los(a: Vector2i, b: Vector2i, obstacles: Dictionary) -> bool:
	var dx: int = absi(b.x - a.x)
	var dy: int = absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx - dy
	var x: int = a.x
	var y: int = a.y
	var guard: int = 0
	while guard < 64:
		guard += 1
		if x == b.x and y == b.y:
			break
		var e2: int = 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		if x == b.x and y == b.y:
			break
		if obstacles.has(Vector2i(x, y)):
			return false
	return true


## Cases touchées par une zone centrée sur `center`.
## Formes : `diamond` (losange, le « rond » du plateau), `square` (carré plein, côté 2r+1),
## `square_side` (carré de côté r), `cross` (croix de bras r), `ring` (couronne à distance r),
## `line` (segment de r cases partant de `center` à l'opposé de `origin`) et `cone` (éventail
## plein ouvert depuis le lanceur : 7 cases à r = 3, 12 à r = 4).
## `origin` = case du lanceur : elle oriente les formes directionnelles (ligne, cône).
static func zone_cells(center: Vector2i, r: int, shape: String, grid_size: int,
		origin: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	# Cône : éventail plein depuis le lanceur — 1 case, puis 3, 5, … ; 7 cases à r = 3,
	# 12 à r = 4, 17 à r = 5.
	if shape == "cone":
		var cdir: Vector2i = Vector2i(1, 0)
		if origin.x >= 0 and origin.y >= 0 and origin != center:
			cdir = dir_to(origin, center)
		var perp: Vector2i = Vector2i(cdir.y, cdir.x)
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var fwd: int = dx * cdir.x + dy * cdir.y
				var lat: int = absi(dx * perp.x + dy * perp.y)
				if fwd < 1 or lat > fwd or fwd + lat > r:
					continue
				var cc: Vector2i = Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cc, grid_size):
					out.append(cc)
		return out
	if shape == "square_side":
		var k: int = (r - 1) / 2
		for dy: int in range(-k, r - k):
			for dx: int in range(-k, r - k):
				var cs := Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cs, grid_size):
					out.append(cs)
		return out
	if shape == "cross" or shape == "ring" or shape == "line":
		if shape != "ring" and _in_grid(center, grid_size):
			out.append(center)
		if shape == "line":
			var dir: Vector2i = Vector2i(1, 0)
			if origin.x >= 0 and origin.y >= 0 and origin != center:
				dir = dir_to(origin, center)
			for i: int in range(1, maxi(1, r)):
				var cl := center + dir * i
				if _in_grid(cl, grid_size):
					out.append(cl)
				else:
					break
			return out
		if shape == "cross":
			for d: Vector2i in DIRS:
				for i: int in range(1, maxi(1, r) + 1):
					var cc := center + d * i
					if _in_grid(cc, grid_size):
						out.append(cc)
			return out
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if absi(dx) + absi(dy) != r:
					continue
				var cr := Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cr, grid_size):
					out.append(cr)
		return out
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			if shape == "diamond" and absi(dx) + absi(dy) > r:
				continue
			var c := Vector2i(center.x + dx, center.y + dy)
			if _in_grid(c, grid_size):
				out.append(c)
	return out


static func _in_grid(c: Vector2i, grid_size: int) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < grid_size and c.y < grid_size


## Contrainte d'incantation d'un sort : "" (aucune), "line" (même ligne ou colonne),
## "diag" (même diagonale) ou "cross" (les deux). Le placement devient une condition de tir.
static func align_ok(from: Vector2i, to: Vector2i, cast_shape: String) -> bool:
	if cast_shape == "" or from == to:
		return true
	var dx: int = absi(to.x - from.x)
	var dy: int = absi(to.y - from.y)
	match cast_shape:
		"line":
			return dx == 0 or dy == 0
		"diag":
			return dx == dy
		"cross":
			return dx == 0 or dy == 0 or dx == dy
	return true


# ═══════════════════════════════════════════════════════════════════════════
#  Dégâts
# ═══════════════════════════════════════════════════════════════════════════

## V561 : élan du Champion — +ELAN_PCT % de dégâts par case parcourue pendant son tour (max ELAN_MAX %).
const ELAN_PCT := 5.0
const ELAN_MAX := 30.0

static func elan_bonus(att: Dictionary) -> float:
	if String(att.get("classe", "")) != "Champion":
		return 0.0
	return minf(ELAN_MAX, ELAN_PCT * float(att.get("elan", 0))) / 100.0


static func calc_damage(att: Dictionary, tgt: Dictionary, base: float, dtype: String,
		ignore_def: float, force_crit: bool, simulate: bool, crit_bonus: float = 0.0) -> Dictionary:
	var stat: float = float(att.get("force", 0)) if dtype == "phys" else float(att.get("intelligence", 0))
	var mult: float = StatEffects.damage_stat_mult(stat)
	mult *= 1.0 + status_value(att, "dmg_up") / 100.0
	mult *= maxf(0.1, 1.0 - status_value(att, "weaken") / 100.0)
	mult *= 1.0 + elan_bonus(att)

	# Enchaînement : chaque sort lancé ce tour au-delà du premier augmente les dégâts (max +25 %)
	mult *= 1.0 + minf(5.0, maxf(0.0, float(att.get("chain", 0)) - 1.0)) * 0.05

	var back: bool = is_behind(Vector2i(int(att["x"]), int(att["y"])),
		Vector2i(int(tgt["x"]), int(tgt["y"])), tgt.get("facing", Vector2i.ZERO))
	if back:
		mult *= StatEffects.BACK_MULT
	elif int(tgt.get("flanked", 0)) >= 2:
		# Encerclement : la cible est déjà au contact de deux adversaires sur deux côtés.
		mult *= StatEffects.FLANK_MULT

	# Troupe démoralisée (V482) : son chef est tombé.
	if has_status(att, "demoralise"):
		mult *= StatEffects.DEMORALIZED_MULT

	# V484 : ligne de front. Deux alliés au contact se couvrent (dégâts subis −8 %) ;
	# un combattant isolé frappe plus fort (+8 %) mais n'a personne pour le couvrir.
	if bool(tgt.get("bond", false)):
		mult *= StatEffects.BOND_DEF
	if bool(att.get("lonely", false)):
		mult *= StatEffects.LONELY_DMG

	# Aura de chef (V479) : le chef galvanise ses troupes proches (et les protège un peu).
	if bool(att.get("aura", false)):
		mult *= StatEffects.CHIEF_AURA_DMG
	if bool(tgt.get("aura", false)):
		mult *= StatEffects.CHIEF_AURA_DEF

	# Terrain : l'eau amplifie la magie, les hautes herbes couvrent les tirs.
	var tile: String = String(tgt.get("tile", ""))
	if tile != "":
		var tf: Dictionary = TERRAIN_TILES.get(tile, {})
		if dtype == "mag":
			mult *= float(tf.get("mag", 1.0))
		elif manhattan(Vector2i(int(att["x"]), int(att["y"])), Vector2i(int(tgt["x"]), int(tgt["y"]))) > 1:
			mult *= float(tf.get("phys_ranged", 1.0))

	# Effets d'objets : dégâts magiques +%, critique +%
	var afx: Dictionary = att.get("fx", {})
	if dtype != "phys":
		mult *= 1.0 + float(afx.get("mag_pct", 0)) / 100.0
	else:
		mult *= 1.0 + float(afx.get("phys_pct", 0)) / 100.0
	# V42 : bonus de l'arbre de talents du héros (via fx)
	mult *= float(afx.get("talent_dmg_pct", 1.0))
	# Déc. 2026 : passifs (conditionnels) de l'attaquant et de la cible
	mult *= Passives.dealt_mult(att, tgt, dtype)
	mult *= Passives.taken_mult(tgt)
	var crit_chance: float = StatEffects.crit_chance(float(att.get("agility", 0)), float(afx.get("crit", 0)), float(afx.get("talent_crit_pct", 0.0)))
	# V503 : « [crit +8%] » — le sort lui-même ajoute des chances de coup critique, plafonnées comme le reste.
	if crit_bonus > 0.0:
		crit_chance = minf(StatEffects.CRIT_MAX, crit_chance + crit_bonus)
	var crit: bool = force_crit or has_status(att, "mark")
	if simulate:
		if not crit:
			mult *= 1.0 + crit_chance * 0.5
	elif not crit:
		crit = randf() < crit_chance
	if crit and not Passives.has(tgt, "sang_froid"):   # Sang-froid : pas de dégâts critiques en plus
		mult *= StatEffects.CRIT_MULT

	# V488 : « Défense − » (glyphe sismique, cercle de mort) entame la défense avant résistance.
	var def_part: float = float(tgt.get("defense", 0)) * (1.0 - clampf(status_value(tgt, "def_down") / 100.0, 0.0, 0.6))
	var res: float
	if dtype == "phys":
		var d: float = def_part * (1.0 - ignore_def / 100.0)
		res = StatEffects.phys_resistance(d, status_value(tgt, "def_up"))
	else:
		res = StatEffects.mag_resistance(def_part, float(tgt.get("fx", {}).get("mres", 0)), status_value(tgt, "mres_up"))
	res = clampf(res, 0.0, 0.85)

	var dmg: float = base * mult * (1.0 - res)
	if not simulate:
		dmg *= randf_range(1.0 - StatEffects.DMG_VARIANCE, 1.0 + StatEffects.DMG_VARIANCE)
	return {"dmg": maxi(1, roundi(dmg)), "crit": crit, "back": back}


# ═══════════════════════════════════════════════════════════════════════════
#  Analyse des sorts
# ═══════════════════════════════════════════════════════════════════════════

static func _num(t: String, pattern: String, group: int = 1, default: int = 0) -> int:
	var rx := RegEx.new()
	rx.compile(pattern)
	var m: RegExMatch = rx.search(t)
	if m == null:
		return default
	return int(m.get_string(group))


static func _has(t: String, pattern: String) -> bool:
	var rx := RegEx.new()
	rx.compile(pattern)
	return rx.search(t) != null


static func _turns(t: String, default: int) -> int:
	return _num(t, "(\\d+) tours?", 1, default)


## Durée propre à un effet (déc. 2026) : la durée « (N tours) » écrite dans le même morceau du texte que
## l'effet (`anchor`, jusqu'au « + » suivant). Avant, la première durée du texte servait à tous les effets :
## « -1 PA (1 tour) + -20% dégâts (2 tours) » donnait 1 tour à l'affaiblissement au lieu de 2.
## Sans durée dans ce morceau : même règle qu'avant (première durée du texte, sinon `default`).
static func _turns_near(t: String, anchor: String, default: int) -> int:
	var rx := RegEx.new()
	rx.compile(anchor)
	var m: RegExMatch = rx.search(t)
	if m != null:
		var rest: String = t.substr(m.get_start())
		var cut: int = rest.find(" + ")
		var clause: String = rest if cut < 0 else rest.substr(0, cut)
		var n: int = _num(clause, "(\\d+) tours?", 1, -1)
		if n > 0:
			return n
	return _turns(t, default)


## Effets d'un glyphe pour un camp : {dmg, dtype, dots, debuffs, buffs, heal, cure} (valeurs x niveau de sort).
## Vocabulaire (V488) : « N dégâts », « N dégâts/tour » (poison / brûlure / saignement), « ralentis N pm »,
## « immobilisés », « -N% dégâts », « -N% défense », « +N% défense », « +N% résistance », « +N% dégâts »,
## « +N PM », « +N PA », « régénération N », « soigne N », « critique garanti », « purifie », « invisible ».
static func _glyph_effects(txt: String, default_dtype: String, mult: float, glvl: int = 0) -> Dictionary:
	var out: Dictionary = {"dmg": 0, "dtype": "mag" if (txt.contains("magique") or default_dtype == "mag") else "phys",
		"dots": [], "debuffs": [], "buffs": [], "heal": 0, "cure": false}
	out["dmg"] = scale_value(_num(txt, "(\\d+) dégâts(?!/)", 1, 0), mult, glvl)
	var dv: int = _num(txt, "(\\d+) dégâts/tour", 1, 0)
	if dv > 0:
		var did: String = "poison"
		if txt.contains("brûle"):
			did = "burn"
		elif txt.contains("saign"):
			did = "bleed"
		var after: String = txt.substr(txt.find("dégâts/tour"))
		out["dots"].append({"id": did, "value": float(scale_value(dv, mult, glvl)), "turns": _turns(after, 2)})
	if txt.contains("ralenti"):
		out["debuffs"].append({"id": "slow", "value": float(_num(txt, "(\\d+) pm", 1, 1)) * mult, "turns": _turns(txt, 1)})
	if txt.contains("immobilis"):
		out["debuffs"].append({"id": "root", "value": 1.0, "turns": 1})
	if _has(txt, "-\\d+% dégâts"):
		out["debuffs"].append({"id": "weaken", "value": float(_num(txt, "-(\\d+)% dégâts", 1, 20)) * mult, "turns": 1})
	if _has(txt, "\\+\\d+% défense"):
		out["buffs"].append({"id": "def_up", "value": float(_num(txt, "\\+(\\d+)% défense", 1, 20)) * mult, "turns": 2})
	if _has(txt, "\\+\\d+% dégâts"):
		out["buffs"].append({"id": "dmg_up", "value": float(_num(txt, "\\+(\\d+)% dégâts", 1, 20)) * mult, "turns": 2})
	if txt.contains("invisible"):
		out["buffs"].append({"id": "invisible", "value": 1.0, "turns": _turns(txt, 2)})
	# V488 : buffs de soutien qui manquaient aux glyphes (régénération, PM/PA, résistance, critique).
	if _has(txt, "régénération \\d+"):
		out["buffs"].append({"id": "regen", "value": float(_num(txt, "régénération (\\d+)", 1, 10)) * mult, "turns": _turns(txt, 2)})
	if _has(txt, "\\+\\d+ pm"):
		out["buffs"].append({"id": "pm_up", "value": float(_num(txt, "\\+(\\d+) pm", 1, 1)), "turns": _turns(txt, 1)})
	if _has(txt, "\\+\\d+ pa"):
		out["buffs"].append({"id": "pa_up", "value": float(_num(txt, "\\+(\\d+) pa", 1, 1)), "turns": _turns(txt, 1)})
	if _has(txt, "\\+\\d+% résistance"):
		out["buffs"].append({"id": "mres_up", "value": float(_num(txt, "\\+(\\d+)% résistance", 1, 20)), "turns": _turns(txt, 2)})
	if txt.contains("critique garanti"):
		out["buffs"].append({"id": "mark", "value": 1.0, "turns": 1})
	# V488 : debuff de défense (les autres glyphes ne touchaient que les dégâts ou les PM).
	if _has(txt, "-\\d+% défense"):
		out["debuffs"].append({"id": "def_down", "value": float(_num(txt, "-(\\d+)% défense", 1, 20)), "turns": _turns(txt, 2)})
	if txt.contains("purifie"):
		out["cure"] = true
	if _has(txt, "soigne \\d+"):
		out["heal"] = roundi(float(_num(txt, "soigne (\\d+)", 1, 0)) * mult)
	return out


## Transforme un sort (dictionnaire issu du CSV) en profil de règles. Mis en cache.
## V503 : le cache retient la clé du profil (niveau de sort, multiplicateur, coût, portée, effet). Un sort
## analysé avant que son niveau ne soit posé est donc réanalysé ensuite, au lieu de figer un profil faux.
static func parse(spell: Dictionary) -> Dictionary:
	var key: String = profile_key(spell)
	if spell.has("_p") and String(spell.get("_p_key", "")) == key:
		return spell["_p"]
	var parsed: Dictionary = _parse_base(spell)
	_apply_placement_tags(spell, parsed)   # contraintes de placement (portée mini, ligne/croix, forme de zone)
	_apply_spell_level(spell, parsed)      # après TOUS les chemins de parse (certains sorts sortent tôt)
	spell["_p_key"] = key
	return parsed


## Signature des données qui changent le profil d'un sort : c'est la clé du cache de parse().
static func profile_key(spell: Dictionary) -> String:
	return "%d|%.3f|%d|%d|%s" % [int(spell.get("spell_level", 1)), float(spell.get("mult", 1.0)),
		int(spell.get("cost_pa", 1)), int(spell.get("range", 1)), String(spell.get("effect", ""))]


## Contraintes de placement écrites à la fin de l'effet du sort (voir docs/SORTS_PLACEMENT.md) :
##   [min 3]          portée minimale : les 2 cases les plus proches ne sont plus visables (zone morte)
##   [ligne]          tir seulement sur la même ligne ou la même colonne
##   [croix]          tir sur la même ligne, colonne ou diagonale
##   [diagonale]      tir seulement sur une diagonale
##   [zone ligne 5]   zone en ligne de 5 cases, orientée du lanceur vers la cible
##   [zone croix 2]   zone en croix (bras de 2 cases, 9 cases au total)
##   [zone anneau 2]  couronne à 2 cases du centre
##   [zone losange 2] losange (le « rond » du plateau)
##   [zone carre 4]   carré de 4 × 4
##   [zone cone 4]    éventail de 12 cases ouvert depuis le lanceur (7 à r = 3, 17 à r = 5)
##   [tir ami]        la zone touche aussi les alliés
##   [guet]           le lanceur se met en garde : riposte sur le premier ennemi qui vient au contact
##   [terrain glace]  transforme l'eau de la zone en glace (praticable, non conductrice)
##   [terrain brule]  brûle les hautes herbes de la zone (le couvert disparaît)
##   [annonce]        le sort est annoncé : la zone s'affiche en rouge et frappe au tour suivant du lanceur
##   [2/tour]         nombre de lancers autorisés par tour (remplace la règle dérivée du coût en PA)
##   [po evolutive]   la portée du sort monte avec son niveau (+1 au niv. 4, +1 au niv. 8)
##   [soi]            sort lancé sur soi sans cible : aucune sélection de cible, pas de ligne de vue
##   [ruée]           V561 : le lanceur fonce en ligne droite jusqu'au contact de la cible avant de frapper
##                    (sans dépenser de PM ; les cases parcourues comptent pour l'élan du Champion)
##   [échange]        V561 : après le coup, le lanceur échange sa place avec la cible
static func _apply_placement_tags(spell: Dictionary, p: Dictionary) -> void:
	var t: String = String(spell.get("effect", "")).to_lower()
	if not t.contains("["):
		return
	var rx := RegEx.new()
	rx.compile("\\[min (\\d+)\\]")
	var m: RegExMatch = rx.search(t)
	if m != null:
		# Une portée minimale laisse toujours au moins une case visable.
		p["min_range"] = clampi(int(m.get_string(1)), 0, maxi(0, int(spell.get("range", 1)) - 1))
	if t.contains("[po evolutive]"):
		p["range_scales"] = true
	if t.contains("[crit "):
		var rx_k: RegExMatch = RegEx.create_from_string("\\[crit \\+(\\d+)%\\]").search(t)
		if rx_k != null:
			p["crit_bonus"] = float(clampi(int(rx_k.get_string(1)), 1, 40)) / 100.0
	if t.contains("["):
		var rx_c: RegExMatch = RegEx.create_from_string("\\[(\\d+)/tour\\]").search(t)
		if rx_c != null:
			p["cast_limit"] = clampi(int(rx_c.get_string(1)), 1, 3)
	if t.contains("[tir ami]"):
		p["friendly_fire"] = true
	if t.contains("[terrain "):
		var mt: RegExMatch = RegEx.create_from_string("\\[terrain ([a-zé]+)\\]").search(t)
		if mt != null:
			var tk: String = String(mt.get_string(1))
			if TERRAIN_TILES.has(tk) and String(terrain_info(tk).get("from", "")) != "":
				p["terrain"] = tk
	if t.contains("[guet"):
		p["guet"] = maxi(1, _num(t, "\\[guet (\\d+)\\]", 1, 1))
	if t.contains("[annonce]"):
		p["annonce"] = true
	if t.contains("[ligne]"):
		p["cast_shape"] = "line"
	elif t.contains("[croix]"):
		p["cast_shape"] = "cross"
	elif t.contains("[diagonale]"):
		p["cast_shape"] = "diag"
	rx.compile("\\[zone ([a-zé]+)(?: (\\d+))?\\]")
	m = rx.search(t)
	if m != null:
		var shapes := {"ligne": "line", "croix": "cross", "anneau": "ring",
			"losange": "diamond", "carre": "square_side", "carré": "square_side",
			"cone": "cone", "cône": "cone"}
		var sh: String = String(shapes.get(m.get_string(1), ""))
		if sh != "":
			p["aoe"] = "zone"
			p["target"] = "cell"
			p["zone_shape"] = sh
			p["zone_r"] = int(m.get_string(2)) if m.get_string(2) != "" else 1
	if t.contains("[ruée]"):
		p["dash"] = true
		if String(p.get("cast_shape", "")) == "":
			p["cast_shape"] = "line"
		p["needs_los"] = true
	if t.contains("[échange]"):
		p["swap"] = true
	if t.contains("[soi]"):
		p["target"] = "self"
		p["min_range"] = 0
		p["needs_los"] = false


static func _parse_base(spell: Dictionary) -> Dictionary:
	var sname: String = String(spell.get("name", ""))
	var t: String = String(spell.get("effect", "")).to_lower()
	# V43 : clauses de synergie « [Combo poison : bonus 40%] » / « [Enchaînement après X : bonus 30%] »
	var combo_status: String = ""
	var combo_pct: int = 0
	var chain_spell: String = ""
	var chain_pct: int = 0
	if t.contains("["):
		var rx_c := RegEx.new()
		rx_c.compile("\\[combo ([^ :\\]]+) : bonus (\\d+)%\\]")
		var mc: RegExMatch = rx_c.search(t)
		if mc != null:
			combo_status = String(COMBO_STATES.get(mc.get_string(1), ""))
			combo_pct = int(mc.get_string(2))
		var rx_e := RegEx.new()
		rx_e.compile("\\[enchaînement après ([^:\\]]+?) : bonus (\\d+)%\\]")
		var me: RegExMatch = rx_e.search(t)
		if me != null:
			chain_spell = me.get_string(1).strip_edges()
			chain_pct = int(me.get_string(2))
		var rx_s := RegEx.new()
		rx_s.compile("\\s*\\[(?:combo|enchaînement)[^\\]]*\\]")
		t = rx_s.sub(t, "", true)
	var stype: String = String(spell.get("spell_type", "Attaque"))
	var classe: String = String(spell.get("classe", ""))
	var rng: int = int(spell.get("range", 1))
	var magic_class: bool = classe in ["Mage", "Druide", "Invocateur", "Heal", "Géomancien", "Magnétiseur"]

	var p: Dictionary = {
		"kind": "attack",       # attack | heal | buff | summon | teleport | trap | revive
		"target": "enemy",      # enemy | ally | self | cell | free_cell | any_entity
		"aoe": "single",        # single | zone | enemies_in_range | adjacent_enemies | team
		"zone_r": 0, "zone_shape": "diamond",
		"dmg": 0, "dtype": "mag" if (magic_class or t.contains("magique")) else "phys",
		"heal": 0, "heal_pct": 0, "regen": 0, "regen_turns": 0,
		"dots": [], "buffs": [], "debuffs": [], "self_buffs": [],
		"ignore_def": 0, "cond": "", "push": 0, "pull": 0,
		"summon": "", "summon_turns": -1,
		"adj_dmg": 0, "chain": 0, "cure": false, "tele": "", "trap": 0,
		"stun_chance": 0, "stun_turns": 0,
		"needs_los": rng > 1, "min_range": 1,
		"cast_shape": "", "friendly_fire": false,
		"summon_dmg_base": 0, "summon_dmg_lvl": 0.0, "needs_summon": false,
		"buff_summons": false,
		"glyph_turns": 0, "glyph_allies": {}, "glyph_foes": {},
		"guet": 0, "terrain": "", "annonce": false,
		"mine": false,
		"combo_status": combo_status, "combo_pct": combo_pct,
		"chain_spell": chain_spell, "chain_pct": chain_pct,
	}
	if PUSH.has(sname):
		p["push"] = int(PUSH[sname])
	if PULL.has(sname):
		p["pull"] = int(PULL[sname])
	# Déc. 2026 : le texte fait foi si le sort n'est pas dans les tables (ex. « Tir d'estoc » : repousse de 1 case)
	if int(p["push"]) == 0 and t.contains("repousse de"):
		p["push"] = _num(t, "repousse de (\\d+) case", 1, 0)
	if int(p["pull"]) == 0 and t.contains("attire de"):
		p["pull"] = _num(t, "attire de (\\d+) case", 1, 0)

	# ── Artificier (V26) : mécanismes posés sur le terrain et Déclencheur ───────────────
	if sname.begins_with("Poser ") and stype == "Invocation":
		p["kind"] = "summon"
		p["target"] = "free_cell"
		p["summon"] = sname.substr(6)
		p["needs_los"] = false
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if sname == "Déclencheur":
		p["kind"] = "trigger"
		p["target"] = "cell"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	# V68 : Rappel (désinvoque un mécanisme) et Renforcement (soigne les mécanismes, relève leur niveau max)
	if sname == "Rappel":
		p["kind"] = "recall_mech"
		p["target"] = "cell"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	# V74 : Transposition (Artificier) — échange sa place avec un de ses mécanismes
	if sname == "Transposition":
		p["kind"] = "transpose"
		p["target"] = "cell"
		p["needs_los"] = false
		p["min_range"] = 1
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	# V74 : Rappel d'invocation (Invocateur) — une de ses invocations disparaît (libère une place)
	if sname == "Rappel d'invocation":
		p["kind"] = "recall_summon"
		p["target"] = "any_entity"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	# V73 : Rappel de pierre (Géomancien) — une construction (pilier ou muraille entière) rentre sous terre
	if sname == "Rappel de pierre":
		p["kind"] = "recall_build"
		p["target"] = "cell"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	# V63 : Couplage (deux mécanismes couplés et alignés tendent une barrière)
	if sname == "Couplage":
		p["kind"] = "link"
		p["target"] = "cell"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if sname == "Renforcement":
		p["kind"] = "reinforce"
		p["target"] = "self"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if sname == "Arsenal total":
		p["kind"] = "trigger_all"
		p["target"] = "self"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Invocations ────────────────────────────────────────────────────────
	if stype == "Invocation" and sname.begins_with("Invoquer "):
		p["kind"] = "summon"
		p["target"] = "free_cell"
		p["summon"] = sname.substr(9)
		p["needs_los"] = false
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if sname == "Balise de chasse":
		p["kind"] = "summon"
		p["target"] = "free_cell"
		p["summon"] = "Balise"
		p["needs_los"] = false
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if sname == "Rappel de balise":
		p["kind"] = "recall"
		p["target"] = "any_entity"
		p["needs_los"] = false
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p
	if t.begins_with("invoque 1 loup"):
		p["kind"] = "summon"
		p["target"] = "free_cell"
		p["summon"] = "Loup Spectral"
		p["summon_turns"] = 3
		p["needs_los"] = false
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Glyphes (V19) : zone posée au sol, effet au début du tour de ceux qui s'y trouvent ──
	#   « Trace un glyphe (3x3|croix; N tours) : alliés <effets> | ennemis <effets> »
	if t.begins_with("trace un glyphe"):
		p["kind"] = "glyph"
		p["target"] = "cell"
		p["aoe"] = "zone"
		p["needs_los"] = false
		p["min_range"] = 0
		var gz: int = _num(t, "glyphe \\((\\d)x\\d", 1, 0)
		if gz > 0:
			p["zone_shape"] = "square_side"
			p["zone_r"] = gz
		else:
			p["zone_shape"] = "diamond"
			p["zone_r"] = 1
		p["glyph_turns"] = _num(t, "; (\\d+) tours?\\)", 1, 3)
		var gmul: float = float(spell.get("mult", 1.0))
		var body: String = t.substr(t.find(":") + 1) if t.contains(":") else ""
		for seg: String in body.split("|"):
			var sg: String = seg.strip_edges()
			if sg.begins_with("alliés"):
				p["glyph_allies"] = _glyph_effects(sg.substr("alliés".length()), p["dtype"], gmul, int(spell.get("spell_level", 1)))
			elif sg.begins_with("ennemis"):
				p["glyph_foes"] = _glyph_effects(sg.substr("ennemis".length()), p["dtype"], gmul, int(spell.get("spell_level", 1)))
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Téléportations ─────────────────────────────────────────────────────
	if t.contains("téléport"):
		p["kind"] = "teleport"
		p["needs_los"] = false
		if t.contains("derrière"):
			p["tele"] = "behind"
			p["target"] = "enemy"
		elif t.contains("tous les alliés"):
			p["tele"] = "group"
			p["target"] = "free_cell"
		else:
			p["tele"] = "near"
			p["target"] = "any_entity"
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Piège ──────────────────────────────────────────────────────────────
	if t.contains("pose un piège"):
		p["kind"] = "trap"
		p["target"] = "free_cell"
		p["mine"] = t.contains("(mine)")
		p["trap"] = _num(t, "(\\d+) dégâts", 1, 50)
		# Déc. 2026 : effets du piège sur celui qui le déclenche (saignement, brûlure, poison, immobilisation)
		var trap_dot: int = _num(t, "(\\d+) dégâts/tour", 1, 0)
		if trap_dot > 0:
			var tdid: String = "burn" if t.contains("brûl") else ("bleed" if t.contains("saign") else "poison")
			p["dots"].append({"id": tdid, "value": trap_dot, "turns": _turns(t.substr(t.find("dégâts/tour")), 2)})
		if t.contains("immobilise"):
			p["debuffs"].append({"id": "root", "value": 1, "turns": 1})
		p["needs_los"] = false
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Résurrection ───────────────────────────────────────────────────────
	if t.contains("allié ko"):
		p["kind"] = "revive"
		p["target"] = "self"
		p["heal"] = _num(t, "(\\d+) pv", 1, 100)
		p["min_range"] = 0
		spell["_p"] = p
		spell["_p_key"] = profile_key(spell)
		return p

	# ── Conditions et modificateurs ────────────────────────────────────────
	if t.contains("dos tourné"):
		p["cond"] = "back_crit"
	if t.contains("<30% pv"):
		p["cond"] = "exec_30"
	if t.contains("tue si <20%"):
		p["cond"] = "kill_20"
	if t.contains("ignore"):
		p["ignore_def"] = _num(t, "ignore (\\d+)%", 1, 0)
	if t.contains("(2 cibles)"):
		p["chain"] = 2
	var chain_n: int = _num(t, "saute sur (\\d+) ennemis", 1, 0)
	if chain_n > 0:
		p["chain"] = chain_n

	# ── Zone ───────────────────────────────────────────────────────────────
	var zn: int = _num(t, "en zone \\((\\d)x\\d\\)", 1, 0)
	if zn > 0:
		p["aoe"] = "zone"
		p["target"] = "cell"
		p["zone_shape"] = "square_side"
		p["zone_r"] = zn

	# ── Soins ──────────────────────────────────────────────────────────────
	var is_heal: bool = t.contains("restaure") or t.contains("soigne")
	if is_heal:
		var col_heal: int = int(spell.get("Soins", 0))
		var txt_heal: int = _num(t, "restaure (\\d+) pv(?!/)", 1, 0)
		p["heal"] = col_heal if col_heal > 0 else txt_heal
		p["heal_pct"] = _num(t, "restaure (\\d+)% pv", 1, 0)
		if p["heal_pct"] > 0:
			p["heal"] = 0
		var regen_v: int = _num(t, "(?:restaure|soigne) (\\d+) pv/tour", 1, 0)
		if regen_v > 0:
			p["regen"] = regen_v
			p["regen_turns"] = _turns(t, 3)
			if t.begins_with("restaure"):
				p["heal"] = 0
		if t.contains("tous les alliés"):
			p["aoe"] = "team"
			p["target"] = "self"
			p["min_range"] = 0
		else:
			p["target"] = "ally"
			p["min_range"] = 0
		p["kind"] = "heal"
		if t.contains("supprime les effets négatifs"):
			p["cure"] = true
		p["needs_los"] = false
		if t.contains("aux ennemis adjacents"):
			p["adj_dmg"] = _num(t, "(\\d+) dégâts", 1, 0)
	elif t.contains("supprime les effets négatifs"):
		p["kind"] = "buff"
		p["target"] = "ally"
		p["min_range"] = 0
		p["cure"] = true
		p["needs_los"] = false

	# ── Dégâts directs ─────────────────────────────────────────────────────
	if not is_heal:
		var direct: int = _num(t, "(\\d+) dégâts(?!/)", 1, 0)
		if direct == 0 and stype == "Attaque":
			direct = maxi(int(spell.get("Degats_physiques", 0)), int(spell.get("Degats_magiques", 0)))
		p["dmg"] = direct
		if t.contains("l'invocation attaque"):
			p["needs_summon"] = true
			p["summon_dmg_base"] = _num(t, "dégâts = (\\d+)", 1, 20)
			p["summon_dmg_lvl"] = 0.5 if t.contains("niveau/2") else 1.0
			p["dmg"] = 0
		if t.contains("à tous les ennemis adjacents") and rng <= 2 and direct > 0 and zn == 0:
			p["aoe"] = "adjacent_enemies"
			p["target"] = "self"
			p["min_range"] = 0
			p["needs_los"] = false
		elif t.contains("tous les ennemis adjacents") and zn == 0:
			p["aoe"] = "zone"
			p["zone_r"] = 1
			p["zone_shape"] = "diamond"
			p["target"] = "cell"
		elif t.contains("à tous les ennemis") or t.contains("aux ennemis (") or t.contains("aux ennemis"):
			if zn == 0:
				p["aoe"] = "enemies_in_range"
				p["target"] = "self"
				p["min_range"] = 0
				p["needs_los"] = false

	# ── Dégâts sur la durée ────────────────────────────────────────────────
	var dot_v: int = _num(t, "(\\d+) dégâts/tour", 1, 0)
	if dot_v > 0:
		var dot_id: String = "poison"
		if t.contains("brûle"):
			dot_id = "burn"
		elif t.contains("saign"):
			dot_id = "bleed"
		var after: String = t.substr(t.find("dégâts/tour"))
		p["dots"].append({"id": dot_id, "value": dot_v, "turns": _turns(after, 2)})

	# ── Altérations négatives ──────────────────────────────────────────────
	if t.contains("étourdit"):
		p["stun_turns"] = _num(t, "étourdit (\\d+) tour", 1, 1)
		p["stun_chance"] = _num(t, "\\((\\d+)%\\)", 1, 100)
	if t.contains("immobilise"):
		p["debuffs"].append({"id": "root", "value": 1, "turns": _turns_near(t, "immobilise", 1)})
	if t.contains("ralentit") or t.contains("réduit 1 pm"):
		p["debuffs"].append({"id": "slow", "value": float(_num(t, "(\\d+) pm", 1, 1)), "turns": _turns_near(t, "ralentit|réduit 1 pm", 2)})
	if _has(t, "-\\d+ pa"):
		p["debuffs"].append({"id": "curse", "value": float(_num(t, "-(\\d+) pa", 1, 1)), "turns": _turns_near(t, "-\\d+ pa", 1)})
	if _has(t, "-\\d+% dégâts"):
		p["debuffs"].append({"id": "weaken", "value": float(_num(t, "-(\\d+)% dégâts", 1, 20)), "turns": _turns_near(t, "-\\d+% dégâts", 2)})
	if t.contains("précision"):
		p["debuffs"].append({"id": "weaken", "value": float(_num(t, "(\\d+)% précision", 1, 30)), "turns": _turns(t, 2)})
	if t.contains("force l'ennemi à attaquer"):
		p["debuffs"].append({"id": "taunted", "value": 1, "turns": _turns(t, 1)})
	# V561 : armure arrachée (Magnétiseur) — « -N% défense » réduit la défense de la cible
	if _has(t, "-\\d+% défense"):
		p["debuffs"].append({"id": "def_down", "value": float(_num(t, "-(\\d+)% défense", 1, 20)), "turns": _turns_near(t, "-\\d+% défense", 2)})

	# ── Bonus positifs ─────────────────────────────────────────────────────
	var buffs: Array = []
	var bt: int = _turns(t, 2)
	if _has(t, "\\+\\d+% défense"):
		buffs.append({"id": "def_up", "value": float(_num(t, "\\+(\\d+)% défense", 1, 20)), "turns": _turns_near(t, "\\+\\d+% défense", 2)})
	if _has(t, "\\+\\d+% résistance magie"):
		buffs.append({"id": "mres_up", "value": float(_num(t, "\\+(\\d+)% résistance magie", 1, 20)), "turns": _turns_near(t, "\\+\\d+% résistance magie", 2)})
	elif _has(t, "\\+\\d+% résistance"):
		var rv: float = float(_num(t, "\\+(\\d+)% résistance", 1, 20))
		buffs.append({"id": "def_up", "value": rv, "turns": bt})
		buffs.append({"id": "mres_up", "value": rv, "turns": bt})
	if _has(t, "\\+\\d+% dégâts"):
		buffs.append({"id": "dmg_up", "value": float(_num(t, "\\+(\\d+)% dégâts", 1, 20)), "turns": _turns_near(t, "\\+\\d+% dégâts", 2)})
	if _has(t, "\\+\\d+ pa"):
		buffs.append({"id": "pa_up", "value": float(_num(t, "\\+(\\d+) pa", 1, 1)), "turns": _turns_near(t, "\\+\\d+ pa", 2)})
	if _has(t, "\\+\\d+ pm"):
		buffs.append({"id": "pm_up", "value": float(_num(t, "\\+(\\d+) pm", 1, 1)), "turns": _turns_near(t, "\\+\\d+ pm", 2)})
	if _has(t, "\\+\\d+% esquive"):
		buffs.append({"id": "dodge", "value": float(_num(t, "\\+(\\d+)% esquive", 1, 30)), "turns": _turns_near(t, "\\+\\d+% esquive", 2)})
	if t.contains("+3 à toutes les stats"):
		buffs.append({"id": "dmg_up", "value": 20.0, "turns": bt})
		buffs.append({"id": "def_up", "value": 20.0, "turns": bt})
	if t.contains("immunité aux dégâts physiques"):
		buffs.append({"id": "immune_phys", "value": 1, "turns": _turns(t, 1)})
	elif t.contains("immunité aux effets négatifs"):
		buffs.append({"id": "immune_neg", "value": 1, "turns": _turns(t, 1)})
	elif t.contains("immunité") and t.contains("magie"):
		buffs.append({"id": "immune_mag", "value": 1, "turns": bt})
	elif t.contains("immunité"):
		buffs.append({"id": "immune", "value": 1, "turns": _turns(t, 1)})
	if t.contains("bloquant les attaques"):
		buffs.append({"id": "immune", "value": 1, "turns": _turns(t, 1)})
	if t.contains("invisible"):
		buffs.append({"id": "invisible", "value": 1, "turns": bt})
	if t.contains("critique garanti"):
		buffs.append({"id": "mark", "value": 1, "turns": 3})
	if p["regen"] > 0:
		buffs.append({"id": "regen", "value": float(p["regen"]), "turns": p["regen_turns"]})

	var bless: bool = t.contains("bénit")
	if bless:
		p["self_buffs"].append({"id": "dmg_up", "value": 10.0, "turns": 2})

	# Un sort "d'attaque" n'utilise pas ses bonus comme buffs de cible
	var offensive: bool = (p["dmg"] > 0 or p["dots"].size() > 0 or p["debuffs"].size() > 0 or p["needs_summon"])
	if offensive and p["kind"] != "heal":
		p["kind"] = "attack"
		if p["aoe"] == "single" and p["target"] == "enemy":
			pass
		if p["aoe"] == "single" and p["target"] != "enemy" and p["target"] != "cell":
			p["target"] = "enemy"
	elif p["kind"] != "heal" and (buffs.size() > 0):
		p["kind"] = "buff"
		p["needs_los"] = false
		p["min_range"] = 0
		if t.contains("équipe") or t.contains("tous les alliés"):
			p["aoe"] = "team"
			p["target"] = "self"
		elif t.contains("allié"):
			p["target"] = "ally"
		else:
			p["target"] = "self"
		if t.begins_with("l'invocation gagne"):
			p["buff_summons"] = true
			p["target"] = "self"
		p["buffs"] = buffs
	elif p["kind"] == "heal":
		# Buffs accompagnant un soin (ex. Barrière de vie : +30 % défense + soin par tour)
		p["buffs"] = buffs
	elif p["cure"]:
		pass
	else:
		# Sort sans effet reconnu → petit buff neutre pour rester jouable
		p["kind"] = "buff"
		p["target"] = "self"
		p["min_range"] = 0
		p["needs_los"] = false
		p["buffs"] = [{"id": "dmg_up", "value": 10.0, "turns": 2}]

	if p["kind"] == "attack" and bless:
		p["buffs"] = []

	spell["_p"] = p
	return p


## Applique le niveau du sort (« mult » / « spell_level ») au résultat de parse, en place.
static func _apply_spell_level(spell: Dictionary, p: Dictionary) -> void:
	# ── Niveau de sort (amélioration 1..10) ──
	#  • valeurs (dégâts, soins, pièges, effets, PV/force des invocations et mécanismes) :
	#    +SPELL_LEVEL_BONUS_PCT % par niveau ;
	#  • sorts d'effet « tout ou rien » (PA/PM, immunités, invisibilité…) : la valeur ne bouge pas, mais
	#    la DURÉE monte (+1 tour au niv. 5, +2 au niv. 10) et la PORTÉE des sorts utilitaires aussi
	#    (+1 au niv. 4, +2 au niv. 8) — voir level_perks().
	var smult: float = float(spell.get("mult", 1.0))
	var slvl: int = int(spell.get("spell_level", 1))
	if smult != 1.0 and smult > 0.0:
		for key: String in ["dmg", "heal", "heal_pct", "regen", "adj_dmg", "summon_dmg_base", "trap"]:
			p[key] = scale_value(int(p[key]), smult, slvl)
		for d: Dictionary in p["dots"]:
			d["value"] = float(scale_value(roundi(float(d["value"])), smult, slvl))
		for b: Dictionary in p["buffs"]:
			if String(b.get("id", "")) == "regen" and int(p["regen"]) > 0:
				# la régénération posée en combat = la valeur du sort (même arrondi, +1 par niveau minimum)
				b["value"] = float(p["regen"])
			elif not FLAT_EFFECTS.has(String(b.get("id", ""))):
				b["value"] = float(b["value"]) * smult
		for db: Dictionary in p["debuffs"]:
			if not FLAT_EFFECTS.has(String(db.get("id", ""))):
				db["value"] = float(db["value"]) * smult
		p["summon_mult"] = smult
	if slvl > 1:
		var perks: Dictionary = level_perks(slvl)
		var tb: int = int(perks["turns"])
		if tb > 0:
			for b2: Dictionary in p["buffs"]:
				b2["turns"] = int(b2["turns"]) + tb
			for sb: Dictionary in p["self_buffs"]:
				sb["turns"] = int(sb["turns"]) + tb
			for db2: Dictionary in p["debuffs"]:
				if not (String(db2.get("id", "")) in ["stun", "root"]):
					db2["turns"] = int(db2["turns"]) + tb
			if int(p["glyph_turns"]) > 0:
				p["glyph_turns"] = int(p["glyph_turns"]) + tb
			if int(p["regen_turns"]) > 0:
				p["regen_turns"] = int(p["regen_turns"]) + tb
		p["range_bonus"] = int(perks["range"])
		# Sort à bonus de critique : +2 points de chances au niveau de sort 8.
		if float(p.get("crit_bonus", 0.0)) > 0.0 and slvl >= 8:
			p["crit_bonus"] = minf(0.40, float(p["crit_bonus"]) + 0.02)
		# Sort à nombre de lancers limité : il en gagne un au niveau de sort 8.
		if int(p.get("cast_limit", 0)) > 0 and slvl >= 8:
			p["cast_limit"] = mini(3, int(p["cast_limit"]) + 1)
		# La zone d'attaque grandit aussi avec le sort : un sort de zone de haut niveau couvre plus de cases.
		var zb: int = int(perks["zone"])
		if zb > 0 and String(p["kind"]) == "attack" and String(p["aoe"]) == "zone" and int(p["zone_r"]) > 0:
			p["zone_r"] = mini(int(ZONE_CAP.get(String(p["zone_shape"]), 3)), int(p["zone_r"]) + zb)


## Valeur de sort mise à l'échelle du niveau (arrondie). Déc. 2026 : au moins +1 PAR NIVEAU de sort
## (`slvl`) — une petite valeur (régénération 7, soin 12…) ne reste plus figée deux ou trois niveaux de suite
## à cause de l'arrondi. Sans `slvl` : au moins +1 dès que le multiplicateur dépasse 1. Sur les grandes
## valeurs, rien ne change (6 % par niveau rapporte déjà plus d'un point).
static func scale_value(base: int, smult: float, slvl: int = 0) -> int:
	var r: int = int(roundf(float(base) * smult))
	if base <= 0 or smult <= 1.0:
		return r
	if slvl > 1:
		# part du multiplicateur qui ne vient pas du niveau (variantes de voie) : gardée telle quelle
		var lvl_mult: float = 1.0 + float(slvl - 1) * SPELL_LEVEL_STEP
		var other: int = int(roundf(float(base) * smult / lvl_mult))
		return maxi(r, other + (slvl - 1))
	if r <= base:
		return base + 1
	return r


## +6 % d'efficacité par niveau de sort (= ProgressionManager.SPELL_LEVEL_BONUS_PCT / 100).
const SPELL_LEVEL_STEP := 0.06


## Effets en pourcentage affichables « +15 % → +17 % » dans la fiche (libellé court).
const PCT_EFFECT_LABELS := {
	"dmg_up": "Bonus de dégâts", "def_up": "Bonus de défense", "mres_up": "Résistance magique",
	"dodge": "Esquive", "weaken": "Affaiblissement de la cible",
}


## Premier effet en % d'un sort parsé (buffs, buffs sur soi, débuffs) : {"label", "value"} ou {} s'il n'y en a pas.
static func pct_effect(p: Dictionary) -> Dictionary:
	for key: String in ["buffs", "self_buffs", "debuffs"]:
		for b: Dictionary in p.get(key, []):
			var id: String = String(b.get("id", ""))
			if PCT_EFFECT_LABELS.has(id) and not FLAT_EFFECTS.has(id):
				return {"label": PCT_EFFECT_LABELS[id], "value": float(b["value"])}
	return {}


## Effets dont la valeur ne monte pas avec le niveau du sort (PA/PM, immunités…) : c'est la durée qui monte.
const FLAT_EFFECTS: Array[String] = ["pa_up", "pm_up", "immune_phys", "immune", "immune_neg", "invisible", "stun", "root", "slow", "curse"]


## Paliers de niveau de sort : { "turns": durée en plus, "range": portée en plus (sorts utilitaires),
## "zone": cases de zone en plus (sorts de zone) }.
static func level_perks(spell_level: int) -> Dictionary:
	return {
		"turns": (1 if spell_level >= 5 else 0) + (1 if spell_level >= 10 else 0),
		"range": (1 if spell_level >= 4 else 0) + (1 if spell_level >= 8 else 0),
		"zone": (1 if spell_level >= 4 else 0) + (1 if spell_level >= 8 else 0),
	}


## Taille maximale d'une zone selon sa forme (la croissance de niveau ne dépasse pas ce plafond).
const ZONE_CAP := {
	"diamond": 3, "square": 3, "square_side": 5, "cross": 3, "ring": 3, "line": 7, "cone": 5,
}


## Le sort gagne-t-il de la portée avec son niveau ? (sorts utilitaires ciblés à distance, pas les attaques/soins
## qui montent déjà en puissance)
static func range_scales(p: Dictionary, rng: int) -> bool:
	if rng < 2 or String(p["target"]) == "self":
		return false
	# « [po evolutive] » : le sort gagne de la portée à ses paliers de niveau, même une attaque ou un soin.
	if bool(p.get("range_scales", false)):
		return true
	return not (String(p["kind"]) in ["attack", "heal"])


## Texte « Niv. 3 → 4 : 24 → 25 · durée +1 · portée +1 » pour l'infobulle de combat ("" si rien à dire).
static func level_hint(spell: Dictionary) -> String:
	var lvl: int = int(spell.get("spell_level", 1))
	var p: Dictionary = parse(spell)
	var parts: Array[String] = []
	var val: int = 0
	var lbl: String = ""
	for pair: Array in [["dmg", "dégâts"], ["heal", "soin"], ["trap", "piège"], ["regen", "régén."]]:
		if int(p[pair[0]]) > 0:
			val = int(p[pair[0]])
			lbl = String(pair[1])
			break
	if lvl < 10:
		var nxt: Dictionary = spell.duplicate(true)
		nxt.erase("_p")
		nxt["spell_level"] = lvl + 1
		nxt["mult"] = 1.0 + float(lvl) * 0.06
		var pn: Dictionary = parse(nxt)
		if val > 0 and lbl != "":
			var key: String = "dmg" if lbl == "dégâts" else ("heal" if lbl == "soin" else ("trap" if lbl == "piège" else "regen"))
			parts.append("%s %d → %d au niv. %d" % [lbl, val, int(pn[key]), lvl + 1])
		# Déc. 2026 : seulement les gains réels de ce sort (pas de « durée » sur un sort sans effet qui dure)
		var g_now: Array[String] = level_gains(spell, lvl, int(spell.get("range", 0)))
		for gt: String in level_gains(spell, lvl + 1, int(spell.get("range", 0))):
			if not g_now.has(gt):
				parts.append("%s au niv. %d" % [gt, lvl + 1])
	elif val > 0:
		parts.append("niveau max")
	return "  ·  ".join(parts)


## Texte d'effet du sort avec les valeurs de SON niveau (déc. 2026) : « 26 dégâts » devient « 32 dégâts »
## au niveau 5, « (2 tours) » devient « (3 tours) » quand la durée a monté. Un nombre n'est remplacé que
## s'il désigne sans ambiguïté une seule valeur du sort (sinon il reste tel quel). Les [balises] ne bougent pas
## (la zone et le critique réels sont donnés par les lignes « Zone : … » et « Chance de critique : … »).
static func leveled_effect_text(spell: Dictionary) -> String:
	var txt: String = String(spell.get("effect", ""))
	if int(spell.get("spell_level", 1)) <= 1 and float(spell.get("mult", 1.0)) == 1.0:
		return txt
	var base: Dictionary = spell.duplicate(true)
	for k: String in ["_p", "_p_key", "spell_level", "mult"]:
		base.erase(k)
	var p0: Dictionary = parse(base)
	var p1: Dictionary = parse(spell)
	var pairs: Array = []   # [ancienne valeur, nouvelle valeur, est une durée]
	for k2: String in ["dmg", "heal", "heal_pct", "regen", "adj_dmg", "trap", "summon_dmg_base"]:
		pairs.append([float(p0.get(k2, 0)), float(p1.get(k2, 0)), false])
	for k3: String in ["regen_turns", "glyph_turns"]:
		pairs.append([float(p0.get(k3, 0)), float(p1.get(k3, 0)), true])
	for key: String in ["dots", "buffs", "debuffs", "self_buffs"]:
		_effect_pairs(p0.get(key, []), p1.get(key, []), pairs)
	for gk: String in ["glyph_foes", "glyph_allies"]:
		var g0: Dictionary = p0.get(gk, {})
		var g1: Dictionary = p1.get(gk, {})
		if g0.is_empty() or g1.is_empty():
			continue
		pairs.append([float(g0.get("dmg", 0)), float(g1.get("dmg", 0)), false])
		pairs.append([float(g0.get("heal", 0)), float(g1.get("heal", 0)), false])
		for key2: String in ["dots", "buffs", "debuffs"]:
			_effect_pairs(g0.get(key2, []), g1.get(key2, []), pairs)
	# Remplacement des nombres hors [balises], un par un, de gauche à droite
	var rx := RegEx.create_from_string("\\[[^\\]]*\\]|(\\d+(?:[.,]\\d+)?)(\\s*tours?\\b)?")
	var out: String = ""
	var last: int = 0
	for m: RegExMatch in rx.search_all(txt):
		if m.get_string(1) == "":
			continue   # balise
		var old: float = float(m.get_string(1).replace(",", "."))
		var is_turn: bool = m.get_string(2) != ""
		# Format selon ce qui suit le nombre : « % » → une décimale ; PA/PM → entier tronqué (comme en
		# combat) ; le reste → entier arrondi.
		var after: String = txt.substr(m.get_end(), 4).to_lower().strip_edges(true, false)
		var mode: int = 1 if after.begins_with("%") else (2 if (after.begins_with("pm") or after.begins_with("pa")) else 0)
		var news: Dictionary = {}
		for pr: Array in pairs:
			if bool(pr[2]) == is_turn and absf(float(pr[0]) - old) < 0.001 and float(pr[0]) > 0.0:
				news[_fmt_num(float(pr[1]), mode)] = true
		if news.size() != 1:
			continue
		var nv: String = String(news.keys()[0])
		if nv == m.get_string(1):
			continue
		out += txt.substr(last, m.get_start() - last)
		out += nv + ((" tour" if nv == "1" else " tours") if is_turn else "")
		last = m.get_end()
	return out + txt.substr(last)


static func _effect_pairs(a0: Array, a1: Array, pairs: Array) -> void:
	for i: int in range(mini(a0.size(), a1.size())):
		var e0: Dictionary = a0[i]
		var e1: Dictionary = a1[i]
		pairs.append([float(e0.get("value", 0)), float(e1.get("value", 0)), false])
		pairs.append([float(e0.get("turns", 0)), float(e1.get("turns", 0)), true])


## mode 0 : entier arrondi ; 1 (pourcentage) : 23.6 → « 23,6 », 24.0 → « 24 » ; 2 (PA/PM) : entier tronqué.
static func _fmt_num(v: float, mode: int = 0) -> String:
	if mode == 2:
		return str(int(floorf(v + 0.001)))
	if mode == 1 and absf(v - roundf(v)) >= 0.05:
		return ("%.1f" % v).replace(".", ",")
	return str(int(roundf(v)))


## Ce que le niveau `level` du sort apporte en plus du niveau 1, hors puissance (« zone +1 », « durée +1 tour »…).
## `base_range` : portée écrite du sort. Seuls les gains RÉELS sont listés (pas de « zone +2 » au plafond,
## pas de « durée » sur un sort sans effet qui dure).
static func level_gains(spell: Dictionary, level: int, base_range: int) -> Array[String]:
	var out: Array[String] = []
	if level <= 1:
		return out
	var s0: Dictionary = spell.duplicate(true)
	for k: String in ["_p", "_p_key", "spell_level", "mult"]:
		s0.erase(k)
	var s1: Dictionary = s0.duplicate(true)
	s1["spell_level"] = level
	s1["mult"] = 1.0 + (float(level) - 1.0) * SPELL_LEVEL_STEP
	var p0: Dictionary = parse(s0)
	var p1: Dictionary = parse(s1)
	var dt: int = 0
	for key: String in ["buffs", "debuffs", "self_buffs"]:
		var a0: Array = p0.get(key, [])
		var a1: Array = p1.get(key, [])
		for i: int in range(mini(a0.size(), a1.size())):
			dt = maxi(dt, int(a1[i].get("turns", 0)) - int(a0[i].get("turns", 0)))
	for k2: String in ["glyph_turns", "regen_turns"]:
		dt = maxi(dt, int(p1.get(k2, 0)) - int(p0.get(k2, 0)))
	if dt > 0:
		out.append("durée +%d tour%s" % [dt, "s" if dt > 1 else ""])
	if range_scales(p1, base_range) and int(p1.get("range_bonus", 0)) > 0:
		out.append("portée +%d" % int(p1["range_bonus"]))
	if int(p1["zone_r"]) > int(p0["zone_r"]):
		out.append("zone +%d" % (int(p1["zone_r"]) - int(p0["zone_r"])))
	if float(p1.get("crit_bonus", 0.0)) > float(p0.get("crit_bonus", 0.0)) + 0.001:
		out.append("critique +%d %%" % roundi((float(p1["crit_bonus"]) - float(p0["crit_bonus"])) * 100.0))
	if int(p1.get("cast_limit", 0)) > int(p0.get("cast_limit", 0)):
		out.append("+%d lancer par tour" % (int(p1["cast_limit"]) - int(p0["cast_limit"])))
	return out


## Nombre de lancers autorisés par tour (évite le spam du meilleur sort).
static func max_casts(spell: Dictionary) -> int:
	# Une seule invocation de créature par tour : on bâtit son armée au fil des tours
	var nm: String = String(spell.get("name", ""))
	if nm.begins_with("Invoquer "):
		var info: Dictionary = SUMMONS.get(nm.substr(9), {})
		if not bool(info.get("terrain", false)):
			return 1
	# Limite écrite dans les données « [2/tour] » : elle prime sur la règle dérivée du coût en PA.
	var lim: int = cast_limit_of(spell)
	if lim > 0:
		return lim
	var pa: int = int(spell.get("cost_pa", 1))
	if pa >= 4:
		return 1
	if pa == 3:
		return 2
	return 3


## Nombre de lancers par tour écrit dans les données (« [2/tour] »), 0 si le sort n'en porte pas.
## Lu sans analyser le sort : max_casts est appelé avant que le niveau de sort ne soit posé (parse gèle le
## profil). Le palier de niveau de sort 8 ajoute un lancer, sans dépasser trois.
static func cast_limit_of(spell: Dictionary) -> int:
	var m: RegExMatch = RegEx.create_from_string("\\[(\\d+)/tour\\]").search(String(spell.get("effect", "")).to_lower())
	if m == null:
		return 0
	var lim: int = clampi(int(m.get_string(1)), 1, 3)
	if int(spell.get("spell_level", 1)) >= 8:
		lim = mini(3, lim + 1)
	return lim


## Libellé court d'une zone d'effet : « croix 2 », « ligne 5 », « carré 4x4 »…
static func zone_label(p: Dictionary) -> String:
	var r: int = int(p.get("zone_r", 1))
	match String(p.get("zone_shape", "diamond")):
		"line":
			return "ligne %d" % r
		"cross":
			return "croix %d" % r
		"ring":
			return "anneau %d" % r
		"square_side":
			return "carré %dx%d" % [r, r]
		"cone":
			return "cône %d" % r
	return "losange %d" % r


## Courte description lisible (pour l'infobulle).
static func describe(spell: Dictionary) -> String:
	var p: Dictionary = parse(spell)
	var parts: Array[String] = []
	var rx_b := RegEx.new()
	rx_b.compile("\\s*\\[(?:Combo|Enchaînement)[^\\]]*\\]")
	var rx_tag := RegEx.new()
	rx_tag.compile("\\s*\\[(?:min \\d+|guet(?: \\d+)?|terrain [a-zé]+|annonce|ligne|croix|diagonale|tir ami|zone [a-zé]+(?: \\d+)?|\\d+/tour|po evolutive|soi|ruée|échange|crit \\+\\d+%)\\]")
	parts.append(rx_tag.sub(rx_b.sub(leveled_effect_text(spell), "", true), "", true))
	match String(p.get("cast_shape", "")):
		"line":
			parts.append("Ne se lance que sur la même ligne ou la même colonne")
		"cross":
			parts.append("Ne se lance que sur la même ligne, colonne ou diagonale")
		"diag":
			parts.append("Ne se lance que sur une diagonale")
	if int(p["min_range"]) > 1:
		parts.append("Portée minimale : %d cases (inutilisable au contact)" % int(p["min_range"]))
	if float(p.get("crit_bonus", 0.0)) > 0.0:
		parts.append("Chance de critique : +%d %%" % roundi(float(p["crit_bonus"]) * 100.0))
	if String(p["aoe"]) == "zone" and int(p["zone_r"]) > 0 and String(p["zone_shape"]) != "square_side":
		parts.append("Zone : %s" % zone_label(p))
	if bool(p.get("friendly_fire", false)):
		parts.append("Touche aussi les alliés")
	if int(p.get("guet", 0)) > 0:
		parts.append("Riposte sur le premier ennemi qui vient au contact")
	if bool(p.get("annonce", false)):
		parts.append("Annoncé : la zone s'affiche en rouge et frappe au tour suivant")
	if String(p.get("terrain", "")) != "":
		var tinfo: Dictionary = terrain_info(String(p["terrain"]))
		if String(p["terrain"]) == "glace":
			parts.append("Gèle l'eau de la zone (plus conductrice, praticable)")
		else:
			parts.append("Brûle les hautes herbes de la zone (le couvert disparaît)")
	if bool(p.get("dash", false)):
		parts.append("Ruée : fonce au contact de la cible (sans PM)")
	if bool(p.get("swap", false)):
		parts.append("Échange de place avec la cible")
	if int(p["push"]) > 0:
		parts.append("Repousse de %d case(s)" % int(p["push"]))
	if int(p["pull"]) > 0:
		parts.append("Attire de %d case(s)" % int(p["pull"]))
	if String(p.get("combo_status", "")) != "":
		parts.append("Combo : +%d %% si la cible est %s" % [int(p["combo_pct"]), String(COMBO_LABELS.get(p["combo_status"], ""))])
	if String(p.get("chain_spell", "")) != "":
		parts.append("Enchaînement : +%d %% après %s lancé ce tour" % [int(p["chain_pct"]), String(p["chain_spell"]).capitalize()])
	if p["cond"] == "back_crit":
		parts.append("Dans le dos : coup critique")
	return "\n".join(parts)


# ═══════════════════════════════════════════════════════════════════════════
#  Contenu : kits ennemis et invocations
# ═══════════════════════════════════════════════════════════════════════════

static func _mk(sname: String, pa: int, rng: int, effect: String, stype: String = "Attaque") -> Dictionary:
	return {
		"name": sname, "classe": "Ennemi", "cost_pa": pa, "cost_pm": 0, "range": rng,
		"effect": effect, "level_required": 1, "spell_type": stype,
		"Degats_physiques": 0, "Degats_magiques": 0, "Soins": 0,
	}


static func enemy_spells(etype: String, force: int) -> Array:
	var s: Array = []
	match etype:
		"Gobelin":
			# chapardeur : attire les héros isolés au lasso, se soigne entre gobelins
			s.append(_mk("Coup de massue", 2, 1, "%d dégâts + étourdit 1 tour (15%%)" % int(force * 1.2)))
			s.append(_mk("Jet de dague", 2, 3, "%d dégâts [ligne]" % int(force * 0.85)))
			s.append(_mk("Lasso", 2, 4, "%d dégâts" % int(force * 0.5)))
			s.append(_mk("Potion de gobelin", 3, 3, "Restaure %d PV" % int(force * 1.6), "Soin"))
			# V489 : les monstres tracent aussi des glyphes — ici un totem de venin qui pourrit le sol.
			s.append(_mk("Totem de venin", 2, 3, "Trace un glyphe (croix; 3 tours) : ennemis %d dégâts/tour (2 tours)" % int(force * 0.75), "Debuff"))
		"Squelette":
			# tireur : repousse ceux qui l'approchent puis tire de loin
			s.append(_mk("Tir d'os", 2, 4, "%d dégâts [min 2]" % int(force * 1.1)))
			s.append(_mk("Coup d'os", 2, 1, "%d dégâts" % int(force * 1.15)))
			s.append(_mk("Coup d'épaule", 2, 1, "%d dégâts" % int(force * 0.6)))
			s.append(_mk("Cercle de mort", 3, 4, "Trace un glyphe (3x3; 3 tours) : ennemis %d dégâts magiques + -25%% défense" % int(force * 0.55), "Debuff"))
		"Loup":
			s.append(_mk("Morsure", 2, 1, "%d dégâts + saignement (%d dégâts/tour; 2 tours)" % [int(force * 1.0), int(force * 0.3)]))
			s.append(_mk("Hurlement", 2, 4, "%d dégâts magiques + ralentit 1 pm (2 tours)" % int(force * 0.5)))
		"Troll":
			# brute : repousse et frappe autour de lui
			s.append(_mk("Poing de pierre", 3, 1, "%d dégâts" % int(force * 1.5)))
			s.append(_mk("Onde de choc", 3, 2, "%d dégâts en croix + étourdit 1 tour (25%%) [zone croix 2] [tir ami] [annonce]" % int(force * 1.0)))
		"Dragonnet":
			s.append(_mk("Souffle de feu", 3, 3, "%d dégâts en ligne + brûle (%d dégâts/tour; 2 tours) [zone ligne 4]" % [int(force * 1.05), int(force * 0.25)]))
			s.append(_mk("Morsure", 2, 1, "%d dégâts" % int(force * 1.1)))
		_:
			if Bestiaire.is_proc(etype):
				return Bestiaire.spells(etype, force)     # V556 : monstres procéduraux
			s.append(_mk("Attaque", 2, 1, "%d dégâts" % force))
	return s

## Sorts des boss : le kit du type de base (CaC inclus) + une attaque puissante
## à distance pour menacer l'équipe de loin.
static func boss_spells(base_type: String, force: int) -> Array:
	var s: Array = enemy_spells(base_type, force)
	match base_type:
		"Gobelin":
			s.append(_mk("Pluie de dagues", 3, 6, "%d dégâts en croix [zone croix 2]" % int(force * 0.8)))
		"Squelette":
			s.append(_mk("Trait spectral", 3, 6, "%d dégâts magiques + affaiblit (-%d dégâts; 2 tours) [min 2]" % [int(force * 0.7), int(force * 0.15)]))
		"Loup":
			s.append(_mk("Rugissement terrifiant", 3, 6, "%d dégâts magiques + étourdit 1 tour (35%%)" % int(force * 0.6)))
		"Troll":
			s.append(_mk("Jet de rocher", 3, 6, "%d dégâts [min 2]" % int(force * 0.9)))
		"Dragonnet":
			s.append(_mk("Boule de feu", 3, 7, "%d dégâts en losange + brûle (%d dégâts/tour; 2 tours) [zone losange 2] [annonce]" % [int(force * 0.95), int(force * 0.25)]))
			s.append(_mk("Glyphe de cendres", 3, 5, "Trace un glyphe (3x3; 3 tours) : ennemis %d dégâts + brûle %d dégâts/tour (2 tours)" % [int(force * 0.5), int(force * 0.3)]))
		_:
			s.append(_mk("Frappe à distance", 3, 6, "%d dégâts [min 2]" % int(force * 0.85)))
	return s


## Sorts signature des boss de nation (en plus du kit du type de base).
static func nation_boss_spells(boss_name: String, force: int) -> Array:
	var s: Array = []
	match boss_name:
		"Golem Prismatique":
			s.append(_mk("Éclat prismatique", 3, 5, "%d dégâts en croix + affaiblit (-%d dégâts; 2 tours) [zone croix 2]" % [int(force * 0.7), int(force * 0.15)]))
		"Crabe Titan":
			s.append(_mk("Pince océane", 2, 1, "%d dégâts + étourdit 1 tour (40%%)" % int(force * 1.0)))
		"Seigneur des Tempêtes":
			s.append(_mk("Foudre céleste", 3, 7, "%d dégâts magiques en croix + étourdit 1 tour (30%%) [zone croix 2]" % int(force * 0.75)))
		"Seigneur de Lave":
			s.append(_mk("Coulée de lave", 3, 6, "%d dégâts en ligne + brûle (%d dégâts/tour; 3 tours) [zone ligne 5] [annonce]" % [int(force * 1.1), int(force * 0.3)]))
		"Liche des Brumes":
			s.append(_mk("Brume d'affaiblissement", 3, 6, "%d dégâts magiques + affaiblit (-%d dégâts; 3 tours) [min 2]" % [int(force * 0.6), int(force * 0.2)]))
			s.append(_mk("Glyphe de brume", 3, 5, "Trace un glyphe (croix; 3 tours) : ennemis ralentis 2 pm (2 tours) + -20% dégâts", "Debuff"))
		"Colosse d'Engrenages":
			s.append(_mk("Salve de pistons", 3, 5, "%d dégâts en croix + étourdit 1 tour (30%%) [zone croix 2]" % int(force * 0.7)))
		"Liche Éternelle":
			s.append(_mk("Mot de l'éternité", 3, 7, "%d dégâts magiques + affaiblit (-%d dégâts; 2 tours) [min 3]" % [int(force * 0.8), int(force * 0.2)]))
	return s


const SUMMONS := {
	"Golem de Pierre": {"pv": 300, "force": 25, "defense": 70, "agility": 10, "pa": 3, "pm": 2, "color": Color(0.35, 0.65, 0.35), "spell": ["Poing de roche", 2, 1, 45]},
	"Loup Spectral": {"pv": 170, "force": 50, "defense": 28, "agility": 40, "pa": 4, "pm": 4, "color": Color(0.55, 0.55, 0.60), "spell": ["Morsure spectrale", 2, 1, 60]},
	"Requin des Marées": {"pv": 150, "force": 55, "defense": 24, "agility": 30, "pa": 4, "pm": 3, "color": Color(0.30, 0.75, 0.90), "spell": ["Vague tranchante", 2, 4, 55]},
	"Élémentaire de Cristal": {"pv": 170, "force": 60, "defense": 30, "agility": 34, "pa": 4, "pm": 3, "color": Color(1.00, 0.95, 0.60), "spell": ["Éclat de cristal", 2, 3, 65]},
	"Ombre": {"pv": 160, "force": 65, "defense": 30, "agility": 55, "pa": 4, "pm": 4, "color": Color(0.80, 0.55, 0.25), "spell": ["Lame d'ombre", 2, 3, 70]},
	"Esprit de la Forêt": {"pv": 260, "force": 70, "defense": 40, "agility": 45, "pa": 5, "pm": 4, "color": Color(0.65, 0.40, 0.25), "spell": ["Vrilles sylvestres", 2, 5, 80]},
	"Archer Sylvestre": {"pv": 150, "force": 45, "defense": 24, "agility": 35, "pa": 3, "pm": 3, "color": Color(0.30, 0.55, 0.25), "spell": ["Flèche de sève", 2, 5, "40 dégâts + ralentit 1 pm (1 tour)"]},
	"Ent de Combat": {"pv": 240, "force": 45, "defense": 42, "agility": 12, "pa": 3, "pm": 2, "color": Color(0.85, 0.55, 0.40), "spell": ["Coup de branche", 2, 1, "55 dégâts + étourdit 1 tour (25%)"]},
	"Tronc":        {"pv": 320, "force": 45, "defense": 65, "agility": 10, "pa": 4, "pm": 2, "color": Color(0.45, 0.32, 0.18), "spell": ["Bras de bois", 2, 1, 60]},
	"Sarriette":    {"pv": 200, "force": 60, "defense": 32, "agility": 40, "pa": 4, "pm": 3, "color": Color(0.55, 0.80, 0.35), "spell": ["Fouet de sarriette", 2, 4, 75]},
	"Ronce agressive": {"pv": 140, "force": 55, "defense": 25, "agility": 30, "pa": 3, "pm": 3, "color": Color(0.40, 0.55, 0.25), "spell": ["Fouet de ronce", 2, 2, 45]},	# Arbre du Sylvain : immobile, ne joue pas, bloque la vue, relaie les soins du Sylvain
	"Arbre":        {"pv": 260, "force": 0, "defense": 30, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.30, 0.65, 0.30), "spell": [], "static": true, "blocks_los": true, "relay": true, "unique": true},
	# Racines du Sylvain : bloquent la ligne de vue, sans relais de soins
	"Racines":      {"pv": 200, "force": 0, "defense": 50, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.45, 0.38, 0.22), "spell": [], "static": true, "blocks_los": true, "unique": true},
	# Balise du Chasseur : immobile, réplique les dégâts de zone autour d'elle
	# Terrain du Géomancien : des cases de la grille deviennent des obstacles (« terrain »).
	# Elles ne comptent pas comme familiers, disparaissent après `turns` tours du Géomancien
	# et peuvent être détruites. `span` = nombre de cases posées d'un coup (ligne perpendiculaire).
	# V73 : constructions limitées à 4 par Géomancien, plus solides (+35 % PV). V74 : permanentes ("turns": -1) :
	# elles ne disparaissent que détruites par un ennemi ou rappelées (Rappel de pierre).
	"Pilier":       {"pv": 95, "force": 0, "defense": 35, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.80, 0.62, 0.35), "spell": [], "static": true, "blocks_los": true, "terrain": true, "turns": -1, "span": 1, "tower": true},
	"Muraille":     {"pv": 95, "force": 0, "defense": 35, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.72, 0.55, 0.30), "spell": [], "static": true, "blocks_los": true, "terrain": true, "turns": -1, "span": 3},
	"Faille":       {"pv": 999, "force": 0, "defense": 0, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.35, 0.22, 0.12), "spell": [], "static": true, "terrain": true, "turns": 3, "span": 3, "indestructible": true},
	"Cristal ambré": {"pv": 90, "force": 0, "defense": 40, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.95, 0.65, 0.15), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1},
	# Mécanismes de l'Artificier (V26) : posés comme du terrain (ne comptent pas comme familiers).
	# V74 : permanents ("turns": -1) ; ils montent de niveau à chaque tour de leur poseur (plafond 5, relevé par Renforcement).
	"Bombe":        {"pv": 36, "force": 0, "defense": 10, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.85, 0.25, 0.20), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "bomb"},
	# V68 : variantes (bomb_* / turret_* sont recopiés sur le mécanisme posé)
	"Bombe incendiaire": {"pv": 36, "force": 0, "defense": 10, "agility": 0, "pa": 0, "pm": 0, "color": Color(1.0, 0.45, 0.10), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "bomb", "bomb_mult": 0.9, "bomb_status": "burn", "bomb_status_turns": 2},
	"Bombe assourdissante": {"pv": 36, "force": 0, "defense": 10, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.95, 0.85, 0.25), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "bomb", "bomb_mult": 0.7, "bomb_status": "stun", "bomb_status_turns": 1},
	"Charge à fragmentation": {"pv": 44, "force": 0, "defense": 12, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.55, 0.30, 0.20), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "bomb", "bomb_mult": 1.6, "bomb_radius": 3},
	"Tourelle lourde": {"pv": 80, "force": 0, "defense": 25, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.40, 0.45, 0.55), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "turret", "turret_mult": 1.8, "turret_range": 6},
	"Tourelle":     {"pv": 60, "force": 0, "defense": 20, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.55, 0.62, 0.72), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "turret"},
	"Balise de transposition": {"pv": 15, "force": 0, "defense": 10, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.30, 0.85, 0.90), "spell": [], "static": true, "terrain": true, "turns": -1, "span": 1, "mech": "swap"},
	"Balise":       {"pv": 90, "force": 0, "defense": 30, "agility": 0, "pa": 0, "pm": 0, "color": Color(0.90, 0.60, 0.20), "spell": [], "static": true, "beacon": true},
}


## V16 : comme les sorts des héros, les attaques des invocations sont divisées par 2 (V19).
const SUMMON_SPELL_DIV := 2.0


## Divise les montants « N dégâts » et « N PV » d'un texte d'effet.
static func _scale_effect(t: String, div: float) -> String:
	var rx := RegEx.new()
	rx.compile("(\\d+)(?= dégâts| PV| pv)")
	var out: String = ""
	var last: int = 0
	for m: RegExMatch in rx.search_all(t):
		out += t.substr(last, m.get_start() - last) + str(maxi(1, roundi(float(m.get_string(1)) / div)))
		last = m.get_end()
	return out + t.substr(last)


static func summon_spells(sname: String) -> Array:
	var info: Dictionary = SUMMONS.get(sname, SUMMONS["Loup Spectral"])
	var sp: Array = info["spell"]
	if sp.is_empty():
		return []
	var eff: String = ("%d dégâts" % maxi(1, roundi(float(sp[3]) / SUMMON_SPELL_DIV))) if typeof(sp[3]) == TYPE_INT else _scale_effect(str(sp[3]), SUMMON_SPELL_DIV)
	var stype: String = "Attaque"
	if eff.contains("restaure"):
		stype = "Soin"
	elif eff.begins_with("+"):
		stype = "Buff"
	return [_mk(str(sp[0]), int(sp[1]), int(sp[2]), eff, stype)]
