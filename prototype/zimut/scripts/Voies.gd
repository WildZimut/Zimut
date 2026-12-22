class_name Voies
extends RefCounted
## Voies.gd — Voies de spécialisation des héros (déc. 2026).
##
## Chaque classe a DEUX voies (data/voies.txt). Au niveau UNLOCK_LEVEL, le joueur choisit sa
## VOIE PRINCIPALE ; elle décide de la façon dont ses caractéristiques comptent :
##   • affinités (coût du capital : A = 1, B = 2, C = 3 points) propres à la voie ;
##   • rendements : chaque point investi dans une stat vaut ×1,25, ×0,8… selon la voie ;
##   • recette de la répartition automatique.
## Une même classe n'est donc plus « mono-caractéristique » : un Tank Rempart gagne à monter
## sa Défense (qui nourrit aussi sa Force au rang de Maîtrise), un Tank Briseur sa Force.
##
## Chaque voie a 7 rangs (data/voies_talents.txt) achetés avec des POINTS DE VOIE
## (1 point tous les POINTS_EVERY niveaux dès UNLOCK_LEVEL : 9 au niveau 20, 49 au niveau 100).
## Coût des rangs : RANK_COST (30 points pour une voie complète). On peut investir dans les DEUX
## voies (builds hybrides) mais l'APOGÉE (rang 7) n'est accessible que dans la voie principale.
## Au niveau 100 : une voie complète + les 6 premiers rangs de l'autre (sans son Apogée).
##
## CLASSES AVANCÉES (déc. 2026, façon seconds métiers de Rappelz) : chaque voie mène à deux classes
## avancées (data/classes_avancees.txt), choisies dès le niveau ADV_LEVEL quand la voie principale a
## atteint sa Maîtrise. Une classe avancée apporte 3 sorts exclusifs (data/sorts.txt, réservés à elle),
## un arbre de 5 rangs payés avec les mêmes points de voie (ADV_RANK_COST) et un renforcement de la
## spécialisation (rendements des caractéristiques en plus de ceux de la voie).
##
## Sauvegarde : data["roster"][classe]["voie"] = {"main": id, "ranks": {id: rang}, "changes": n,
##   "adv": id de classe avancée, "adv_rank": rang}.
## Les points dépensés se recalculent à partir des rangs (aucun compteur qui peut dériver).
## Remise à zéro des rangs : gratuite. Changer de voie principale : le premier changement est
## gratuit, ensuite il coûte de l'or (change_cost). Changer de voie rend le capital de
## caractéristiques (les coûts changent) ; s'il était en répartition auto, il est re-réparti.

const UNLOCK_LEVEL := 4
const POINTS_EVERY := 2
const RANK_COST: Array[int] = [1, 2, 2, 3, 4, 6, 12]
const MAX_RANK := 7
const MASTERY_RANK := 4
const SECONDARY_MAX_RANK := 6
const CHANGE_GOLD_PER_LEVEL := 40
const ADV_LEVEL := 40
const ADV_RANK_COST: Array[int] = [2, 2, 3, 4, 5]
const ADV_MAX_RANK := 5

const STAT_ARTICLE := {
	"vita": "la Vitalité", "force": "la Force", "intelligence": "l'Intelligence",
	"agility": "l'Agilité", "wisdom": "la Sagesse", "defense": "la Défense",
}

## Libellés des bonus (affichés dans la fiche ; traduits par data/i18n/en.txt).
const BONUS_LABEL := {
	"dmg_pct": "+%d %% de dégâts", "crit_pct": "+%d %% de critique", "pv_pct": "+%d %% de PV max",
	"def_pct": "+%d %% de défense", "heal_pct": "+%d %% de soins", "pa": "+%d PA", "pm": "+%d PM",
	"revive_pct": "Renaît une fois par combat avec %d %% PV",
	"phys_pct": "+%d %% de dégâts physiques", "mag_pct": "+%d %% de dégâts magiques",
	"mres": "+%d %% de résistance magique", "lifesteal": "%d %% de vol de vie",
	"poison_pct": "+%d %% de dégâts de poison", "po": "+%d de portée",
	"summon_pct": "Invocations : +%d %% de PV et de force",
	"mech_pct": "Mécanismes et constructions : +%d %% de dégâts",
	"start_immune_neg": "Insensible aux altérations au 1er tour",
	"bless_def": "Bénit l'équipe au départ (+%d %% de défense)",
}

## Clés de bonus qui passent par les « talents » du héros (agrégées avec TalentTree).
const TALENT_KEYS: Array[String] = ["dmg_pct", "crit_pct", "pv_pct", "def_pct", "heal_pct", "pa", "pm", "revive_pct"]

static var _defs: Dictionary = {}       # classe -> [ {id, name, icon, color, desc, aff, eff, auto} ]
static var _nodes: Dictionary = {}      # "classe/voie" -> [7 nœuds triés par rang]
static var _loaded: bool = false
static var _adv: Dictionary = {}        # classe -> [ {id, voie, name, icon, color, desc, style, eff, spells} ]
static var _adv_nodes: Dictionary = {}  # "classe/adv" -> [5 nœuds]
static var _adv_spell: Dictionary = {}  # "classe/sort" -> id de la classe avancée qui le possède


# ═══════════════════════════════════════════════════════════════════════════
#  Chargement des données
# ═══════════════════════════════════════════════════════════════════════════

## Découpe une ligne CSV (champs entre guillemets autorisés).
static func _csv(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur: String = ""
	var quoted: bool = false
	var i: int = 0
	while i < line.length():
		var ch: String = line[i]
		if quoted:
			if ch == "\"":
				if i + 1 < line.length() and line[i + 1] == "\"":
					cur += "\""
					i += 1
				else:
					quoted = false
			else:
				cur += ch
		elif ch == "\"":
			quoted = true
		elif ch == ",":
			out.append(cur)
			cur = ""
		else:
			cur += ch
		i += 1
	out.append(cur)
	return out


static func _lines(path: String) -> PackedStringArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Voies : fichier introuvable %s" % path)
		return PackedStringArray()
	var txt: String = f.get_as_text()
	f.close()
	return txt.replace("\r", "").split("\n")


## "a:1|b:2" -> {a: "1", b: "2"} (séparateur clé/valeur `sep`).
static func _pairs(s: String, sep: String) -> Dictionary:
	var out: Dictionary = {}
	for part: String in s.strip_edges().split("|", false):
		var kv: PackedStringArray = part.split(sep, false, 1)
		if kv.size() == 2:
			out[kv[0].strip_edges()] = kv[1].strip_edges()
	return out


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_defs = {}
	_nodes = {}
	var lines: PackedStringArray = _lines("res://data/voies.txt")
	for i: int in range(1, lines.size()):
		if lines[i].strip_edges() == "":
			continue
		var c: PackedStringArray = _csv(lines[i])
		if c.size() < 9:
			continue
		var classe: String = c[0].strip_edges()
		var aff: Dictionary = _pairs(c[6], ":")
		var eff: Dictionary = {}
		var e_raw: Dictionary = _pairs(c[7], ":")
		for k: String in e_raw.keys():
			eff[k] = float(e_raw[k])
		var auto: Dictionary = {}
		var a_raw: Dictionary = _pairs(c[8], ":")
		for k2: String in a_raw.keys():
			auto[k2] = int(a_raw[k2])
		if not _defs.has(classe):
			_defs[classe] = []
		(_defs[classe] as Array).append({
			"id": c[1].strip_edges(), "name": c[2].strip_edges(), "icon": c[3].strip_edges(),
			"color": Color.from_string(c[4].strip_edges(), Color(0.8, 0.8, 0.8)),
			"desc": c[5].strip_edges(), "aff": aff, "eff": eff, "auto": auto,
		})
	var tl: PackedStringArray = _lines("res://data/voies_talents.txt")
	for j: int in range(1, tl.size()):
		if tl[j].strip_edges() == "":
			continue
		var t: PackedStringArray = _csv(tl[j])
		if t.size() < 7:
			continue
		var key: String = "%s/%s" % [t[0].strip_edges(), t[1].strip_edges()]
		var bonus: Dictionary = {}
		var b_raw: Dictionary = _pairs(t[5], "=")
		for bk: String in b_raw.keys():
			bonus[bk] = int(b_raw[bk])
		var spell: Dictionary = {}
		var sparts: PackedStringArray = t[6].strip_edges().split("|", false)
		if sparts.size() > 0:
			spell["name"] = sparts[0].strip_edges()
			for sp_i: int in range(1, sparts.size()):
				var kv: PackedStringArray = sparts[sp_i].split("=", false, 1)
				if kv.size() == 2:
					spell[kv[0].strip_edges()] = int(kv[1])
		var rank: int = clampi(int(t[2]), 1, MAX_RANK)
		if not _nodes.has(key):
			_nodes[key] = []
		(_nodes[key] as Array).append({
			"rank": rank, "id": t[3].strip_edges(), "name": t[4].strip_edges(),
			"cost": RANK_COST[rank - 1], "bonus": bonus, "spell": spell,
		})
	for k3: String in _nodes.keys():
		(_nodes[k3] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))
	_load_adv()


static func _load_adv() -> void:
	_adv = {}
	_adv_nodes = {}
	_adv_spell = {}
	if not FileAccess.file_exists("res://data/classes_avancees.txt"):
		return
	var al: PackedStringArray = _lines("res://data/classes_avancees.txt")
	for i: int in range(1, al.size()):
		if al[i].strip_edges() == "":
			continue
		var c: PackedStringArray = _csv(al[i])
		if c.size() < 10:
			continue
		var classe: String = c[0].strip_edges()
		var eff: Dictionary = {}
		var e_raw: Dictionary = _pairs(c[8], ":")
		for k: String in e_raw.keys():
			eff[k] = float(e_raw[k])
		var spells: PackedStringArray = c[9].strip_edges().split("|", false)
		if not _adv.has(classe):
			_adv[classe] = []
		var aid: String = c[2].strip_edges()
		(_adv[classe] as Array).append({"id": aid, "voie": c[1].strip_edges(), "name": c[3].strip_edges(), "icon": c[4].strip_edges(),
			"color": Color.from_string(c[5].strip_edges(), Color(0.8, 0.8, 0.8)), "desc": c[6].strip_edges(),
			"style": c[7].strip_edges(), "eff": eff, "spells": spells})
		for sn: String in spells:
			_adv_spell["%s/%s" % [classe, sn.strip_edges()]] = aid
	var rl: PackedStringArray = _lines("res://data/classes_avancees_rangs.txt")
	for j: int in range(1, rl.size()):
		if rl[j].strip_edges() == "":
			continue
		var t: PackedStringArray = _csv(rl[j])
		if t.size() < 7:
			continue
		var bonus: Dictionary = {}
		var b_raw: Dictionary = _pairs(t[5], "=")
		for bk: String in b_raw.keys():
			bonus[bk] = int(b_raw[bk])
		var spell: Dictionary = {}
		var sparts: PackedStringArray = t[6].strip_edges().split("|", false)
		if sparts.size() > 0:
			spell["name"] = sparts[0].strip_edges()
			for sp_i: int in range(1, sparts.size()):
				var kv: PackedStringArray = sparts[sp_i].split("=", false, 1)
				if kv.size() == 2:
					spell[kv[0].strip_edges()] = int(kv[1])
		var r: int = clampi(int(t[2]), 1, ADV_MAX_RANK)
		var key: String = "%s/%s" % [t[0].strip_edges(), t[1].strip_edges()]
		if not _adv_nodes.has(key):
			_adv_nodes[key] = []
		(_adv_nodes[key] as Array).append({"rank": r, "id": t[3].strip_edges(), "name": t[4].strip_edges(),
			"cost": ADV_RANK_COST[r - 1], "bonus": bonus, "spell": spell})
	for k4: String in _adv_nodes.keys():
		(_adv_nodes[k4] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))


# ═══════════════════════════════════════════════════════════════════════════
#  Définitions
# ═══════════════════════════════════════════════════════════════════════════

## Les voies d'une classe (2 en principe), dans l'ordre du fichier.
static func list(classe: String) -> Array:
	_ensure()
	return _defs.get(classe, [])


static func def(classe: String, voie: String) -> Dictionary:
	for d: Dictionary in list(classe):
		if String(d["id"]) == voie:
			return d
	return {}


static func voie_name(classe: String, voie: String) -> String:
	return String(def(classe, voie).get("name", ""))


## Les 7 rangs d'une voie.
static func nodes(classe: String, voie: String) -> Array:
	_ensure()
	return _nodes.get("%s/%s" % [classe, voie], [])


static func node(classe: String, voie: String, rank: int) -> Dictionary:
	for n: Dictionary in nodes(classe, voie):
		if int(n["rank"]) == rank:
			return n
	return {}


## Affinité imposée par la voie pour une stat ("" si la voie ne la change pas).
static func affinity(classe: String, voie: String, stat: String) -> String:
	if voie == "":
		return ""
	return String(def(classe, voie).get("aff", {}).get(stat, ""))


## Rendement d'un point investi dans `stat` (1.0 sans voie).
static func efficiency(classe: String, voie: String, stat: String) -> float:
	if voie == "":
		return 1.0
	return float(def(classe, voie).get("eff", {}).get(stat, 1.0))


## Rendement d'une stat pour un héros : celui de sa voie principale, plus le renfort de sa classe avancée.
static func efficiency_for(data: Dictionary, classe: String, stat: String) -> float:
	var m: String = main(data, classe)
	var e: float = efficiency(classe, m, stat)
	var ad: Dictionary = adv_def(classe, adv(data, classe))
	if not ad.is_empty() and String(ad["voie"]) == m:
		e += float((ad["eff"] as Dictionary).get(stat, 0.0))
	return e


## Recette de répartition automatique de la voie ({} = recette de la classe).
static func auto_recipe(classe: String, voie: String) -> Dictionary:
	if voie == "":
		return {}
	return def(classe, voie).get("auto", {})


## Description lisible d'un rang (bonus + variante de sort), une ligne par effet.
static func describe(n: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var bonus: Dictionary = n.get("bonus", {})
	for k: String in bonus.keys():
		var v: int = int(bonus[k])
		if k.begins_with("conv_"):
			var parts: PackedStringArray = k.substr(5).split("_")
			if parts.size() == 2:
				out.append("%d %% de %s s'ajoute à %s" % [v, STAT_ARTICLE.get(parts[0], parts[0]), STAT_ARTICLE.get(parts[1], parts[1])])
		elif BONUS_LABEL.has(k):
			var lbl: String = String(BONUS_LABEL[k])
			out.append(lbl % v if lbl.contains("%d") else lbl)
	var sp: Dictionary = n.get("spell", {})
	if not sp.is_empty():
		var bits := PackedStringArray()
		if int(sp.get("mult", 0)) != 0:
			bits.append("+%d %% de puissance" % int(sp["mult"]))
		if int(sp.get("po", 0)) != 0:
			bits.append("+%d de portée" % int(sp["po"]))
		if int(sp.get("pa", 0)) < 0:
			bits.append("%d PA de coût" % int(sp["pa"]))
		out.append("%s : %s" % [String(sp.get("name", "")), ", ".join(bits)])
	return out


static func rank_title(rank: int) -> String:
	if rank == MAX_RANK:
		return "Apogée"
	if rank == MASTERY_RANK:
		return "Maîtrise"
	return "Rang %d" % rank


# ═══════════════════════════════════════════════════════════════════════════
#  État d'un héros
# ═══════════════════════════════════════════════════════════════════════════

static func _entry(data: Dictionary, classe: String) -> Dictionary:
	if not data.has("roster") or not (data["roster"] as Dictionary).has(classe):
		return {}
	return data["roster"][classe]


static func _state(data: Dictionary, classe: String) -> Dictionary:
	var ent: Dictionary = _entry(data, classe)
	if ent.is_empty():
		return {}
	if not ent.has("voie") or typeof(ent["voie"]) != TYPE_DICTIONARY:
		ent["voie"] = {"main": "", "ranks": {}, "changes": 0}
	var st: Dictionary = ent["voie"]
	if not st.has("ranks"):
		st["ranks"] = {}
	if not st.has("main"):
		st["main"] = ""
	return st


## Garantit l'entrée « voie » d'un héros (appelé par ensure_roster).
static func ensure(data: Dictionary, classe: String) -> void:
	var st: Dictionary = _state(data, classe)
	if st.is_empty():
		return
	# Nettoyage : voie inconnue, rangs hors bornes.
	if String(st["main"]) != "" and def(classe, String(st["main"])).is_empty():
		st["main"] = ""
	var ranks: Dictionary = st["ranks"]
	for v: String in ranks.keys():
		if def(classe, v).is_empty():
			ranks.erase(v)
		else:
			ranks[v] = clampi(int(ranks[v]), 0, max_rank_for(data, classe, v))
	st["changes"] = int(st.get("changes", 0))
	if String(st.get("adv", "")) != "" and String(adv_def(classe, String(st["adv"])).get("voie", "")) != String(st["main"]):
		st["adv"] = ""
	st["adv"] = String(st.get("adv", ""))
	st["adv_rank"] = clampi(int(st.get("adv_rank", 0)), 0, ADV_MAX_RANK if st["adv"] != "" else 0)
	record_hero_mastery(data, classe)


## Rang de compagnie du héros : distinct du build et de ses bonus.
## Le rang 4 de la voie reste la condition de Maîtrise existante. Héros est réservé.
const HERO_MASTERY_LABELS := ["Vagabond", "Adepte", "Maître"]


static func hero_mastery(data: Dictionary, classe: String) -> int:
	var ent := _entry(data, classe)
	if MasteryCombat.enabled(data, classe):
		return mini(2, MasteryProgression.unlocked_stage(classe, ent)) # rig existant à trois tenues
	var highest := clampi(int(ent.get("hero_mastery", 0)), 0, 2)
	var state: Dictionary = ent.get("voie", {})
	var ranks: Dictionary = state.get("ranks", {})
	for v in ranks:
		if def(classe, String(v)).is_empty():
			continue
		var r := int(ranks[v])
		highest = maxi(highest, 2 if r >= MASTERY_RANK else (1 if r > 0 else 0))
	return highest


static func hero_mastery_label(data: Dictionary, classe: String) -> String:
	if MasteryCombat.enabled(data, classe):
		return MasteryProgression.label(classe, _entry(data, classe))
	return HERO_MASTERY_LABELS[hero_mastery(data, classe)]


static func record_hero_mastery(data: Dictionary, classe: String) -> void:
	if MasteryCombat.enabled(data, classe):
		return
	var ent := _entry(data, classe)
	if not ent.is_empty():
		ent["hero_mastery"] = hero_mastery(data, classe)


static func level_of(data: Dictionary, classe: String) -> int:
	return int(_entry(data, classe).get("level", 1))


static func is_unlocked(data: Dictionary, classe: String) -> bool:
	return level_of(data, classe) >= UNLOCK_LEVEL and not list(classe).is_empty()


## Voie principale du héros ("" tant qu'il n'a pas choisi).
static func main(data: Dictionary, classe: String) -> String:
	# La voie moderne porte des mécaniques conditionnelles, pas les anciens
	# rendements/coûts de capital ; aucun mélange des deux systèmes.
	if MasteryCombat.enabled(data, classe):
		return ""
	var st: Dictionary = _state(data, classe)
	if st.is_empty():
		return ""
	return String(st.get("main", ""))


static func rank(data: Dictionary, classe: String, voie: String) -> int:
	var st: Dictionary = _state(data, classe)
	if st.is_empty():
		return 0
	return int((st["ranks"] as Dictionary).get(voie, 0))


## Rang maximum autorisé dans une voie (Apogée réservée à la voie principale).
static func max_rank_for(data: Dictionary, classe: String, voie: String) -> int:
	return MAX_RANK if main(data, classe) == voie else SECONDARY_MAX_RANK


## Points de voie gagnés au niveau `level`.
static func points_for_level(level: int) -> int:
	if level < UNLOCK_LEVEL:
		return 0
	return (level - UNLOCK_LEVEL) / POINTS_EVERY + 1


static func cost_up_to(r: int) -> int:
	var total: int = 0
	for i: int in range(clampi(r, 0, MAX_RANK)):
		total += RANK_COST[i]
	return total


static func points_spent(data: Dictionary, classe: String) -> int:
	var st: Dictionary = _state(data, classe)
	if st.is_empty():
		return 0
	var total: int = 0
	for v: String in (st["ranks"] as Dictionary).keys():
		total += cost_up_to(int(st["ranks"][v]))
	for i: int in range(clampi(int(st.get("adv_rank", 0)), 0, ADV_MAX_RANK)):
		total += ADV_RANK_COST[i]
	return total


static func points_free(data: Dictionary, classe: String) -> int:
	return points_for_level(level_of(data, classe)) - points_spent(data, classe)


## Points à dépenser, ou 1 si la voie principale reste à choisir (pastille « à faire » de la fiche).
static func pending(data: Dictionary, classe: String) -> int:
	if MasteryCombat.enabled(data, classe):
		return 0
	if not is_unlocked(data, classe):
		return 0
	if main(data, classe) == "":
		return maxi(1, points_free(data, classe))
	return maxi(0, points_free(data, classe))


## Or demandé pour changer de voie principale (0 pour le premier choix et le premier changement).
static func change_cost(data: Dictionary, classe: String) -> int:
	var st: Dictionary = _state(data, classe)
	if st.is_empty() or String(st["main"]) == "" or int(st.get("changes", 0)) < 1:
		return 0
	return CHANGE_GOLD_PER_LEVEL * level_of(data, classe)


## "" si `voie` peut devenir la voie principale, sinon la raison.
static func choose_block(data: Dictionary, classe: String, voie: String) -> String:
	if MasteryCombat.enabled(data, classe):
		return "Utiliser l’onglet Maîtrise."
	if def(classe, voie).is_empty():
		return "Voie inconnue."
	if not is_unlocked(data, classe):
		return "Les voies se débloquent au niveau %d." % UNLOCK_LEVEL
	if main(data, classe) == voie:
		return "C'est déjà la voie principale."
	var cost: int = change_cost(data, classe)
	if cost > int(data.get("gold", 0)):
		return "Il faut %d or pour changer de voie." % cost
	return ""


## Choisit (ou change) la voie principale. Ne touche PAS au capital : l'appelant
## (ProgressionManager.choose_voie) le recalcule. Retourne "" si réussi.
static func choose_main(data: Dictionary, classe: String, voie: String) -> String:
	var why: String = choose_block(data, classe, voie)
	if why != "":
		return why
	var st: Dictionary = _state(data, classe)
	var old: String = String(st["main"])
	if old != "":
		data["gold"] = int(data.get("gold", 0)) - change_cost(data, classe)
		st["changes"] = int(st.get("changes", 0)) + 1
	st["main"] = voie
	# La classe avancée appartient à une voie : changer de voie la rend (ses rangs aussi).
	st["adv"] = ""
	st["adv_rank"] = 0
	# L'Apogée de l'ancienne voie principale est rendue (elle devient secondaire).
	if old != "":
		var ranks: Dictionary = st["ranks"]
		ranks[old] = mini(int(ranks.get(old, 0)), SECONDARY_MAX_RANK)
	return ""


## "" si le rang suivant de `voie` peut être acheté, sinon la raison.
static func raise_block(data: Dictionary, classe: String, voie: String) -> String:
	if def(classe, voie).is_empty():
		return "Voie inconnue."
	if not is_unlocked(data, classe):
		return "Les voies se débloquent au niveau %d." % UNLOCK_LEVEL
	if main(data, classe) == "":
		return "Choisissez d'abord une voie principale."
	var r: int = rank(data, classe, voie)
	if r >= MAX_RANK:
		return "Voie complète."
	if r >= max_rank_for(data, classe, voie):
		return "L'Apogée est réservée à la voie principale."
	var cost: int = RANK_COST[r]
	if points_free(data, classe) < cost:
		return "Il faut %d point%s de voie (vous en avez %d)." % [cost, "s" if cost > 1 else "", points_free(data, classe)]
	return ""


static func raise(data: Dictionary, classe: String, voie: String) -> bool:
	if raise_block(data, classe, voie) != "":
		return false
	var st: Dictionary = _state(data, classe)
	st["ranks"][voie] = rank(data, classe, voie) + 1
	record_hero_mastery(data, classe)
	return true


## Retire le dernier rang d'une voie (gratuit).
static func lower(data: Dictionary, classe: String, voie: String) -> bool:
	var r: int = rank(data, classe, voie)
	if r <= 0:
		return false
	# Une classe avancée exige la Maîtrise de la voie principale : on ne descend pas en dessous.
	if voie == main(data, classe) and adv(data, classe) != "" and r <= MASTERY_RANK:
		return false
	record_hero_mastery(data, classe)
	_state(data, classe)["ranks"][voie] = r - 1
	return true


## Remise à zéro gratuite de tous les rangs (la voie principale est conservée).
static func reset(data: Dictionary, classe: String) -> void:
	var st: Dictionary = _state(data, classe)
	if not st.is_empty():
		record_hero_mastery(data, classe)
		if String(st.get("adv", "")) != "":
			# Une classe avancée exige la Maîtrise (rang 4) de la voie principale :
			# la voie principale garde son rang et la vocation reste cohérente.
			var m: String = String(st.get("main", ""))
			var kept: int = int((st["ranks"] as Dictionary).get(m, 0))
			st["ranks"] = {m: kept} if kept > 0 else {}
		else:
			st["ranks"] = {}
			st["adv_rank"] = 0


## Répartition automatique : remplit d'abord la voie principale, puis la secondaire.
static func auto_spend(data: Dictionary, classe: String) -> int:
	if MasteryCombat.enabled(data, classe):
		return 0
	var m: String = main(data, classe)
	if m == "":
		return 0
	var bought: int = 0
	var order: Array[String] = [m]
	for d: Dictionary in list(classe):
		if String(d["id"]) != m:
			order.append(String(d["id"]))
	while raise(data, classe, m):
		bought += 1
	while adv_raise(data, classe):
		bought += 1
	for v: String in order:
		while raise(data, classe, v):
			bought += 1
	return bought


# ═══════════════════════════════════════════════════════════════════════════
#  Effets
# ═══════════════════════════════════════════════════════════════════════════

## Bonus agrégés des rangs acquis :
##   {"talent": {dmg_pct, crit_pct, ...}, "fx": {phys_pct, mres, summon_pct, ...}, "conv": {"from>to": pct}}
static func total_bonus(data: Dictionary, classe: String) -> Dictionary:
	var out: Dictionary = {"talent": {}, "fx": {}, "conv": {}}
	for n: Dictionary in _owned_nodes(data, classe):
		var bonus: Dictionary = n["bonus"]
		for k: String in bonus.keys():
			var val: int = int(bonus[k])
			if k.begins_with("conv_"):
				var parts: PackedStringArray = k.substr(5).split("_")
				if parts.size() == 2:
					var ck: String = "%s>%s" % [parts[0], parts[1]]
					out["conv"][ck] = int(out["conv"].get(ck, 0)) + val
			elif TALENT_KEYS.has(k):
				out["talent"][k] = int(out["talent"].get(k, 0)) + val
			elif k == "start_immune_neg":
				out["fx"][k] = maxi(int(out["fx"].get(k, 0)), val)
			else:
				out["fx"][k] = int(out["fx"].get(k, 0)) + val
	return out


## Variantes de sorts acquises : {nom du sort: {"mult": %, "po": n, "pa": n}}.
static func spell_mods(data: Dictionary, classe: String) -> Dictionary:
	var out: Dictionary = {}
	for n: Dictionary in _owned_nodes(data, classe):
		var sp: Dictionary = n["spell"]
		if sp.is_empty():
			continue
		var nm: String = String(sp["name"])
		if not out.has(nm):
			out[nm] = {"mult": 0, "po": 0, "pa": 0}
		for k: String in ["mult", "po", "pa"]:
			out[nm][k] = int(out[nm][k]) + int(sp.get(k, 0))
	return out


## Tous les rangs acquis (voies + classe avancée).
static func _owned_nodes(data: Dictionary, classe: String) -> Array:
	var out: Array = []
	if MasteryCombat.enabled(data, classe):
		return out
	var st: Dictionary = _state(data, classe)
	if st.is_empty():
		return out
	for v: String in (st["ranks"] as Dictionary).keys():
		var r: int = int(st["ranks"][v])
		for n: Dictionary in nodes(classe, v):
			if int(n["rank"]) <= r:
				out.append(n)
	var a: String = String(st.get("adv", ""))
	if a != "":
		var ar: int = int(st.get("adv_rank", 0))
		for n2: Dictionary in adv_nodes(classe, a):
			if int(n2["rank"]) <= ar:
				out.append(n2)
	return out


## Applique les variantes de voie aux sorts d'un héros (avant tout Combat.parse, qui met en cache).
static func apply_spell_mods(data: Dictionary, classe: String, spells: Array) -> void:
	var mods: Dictionary = spell_mods(data, classe)
	if mods.is_empty():
		return
	for s: Dictionary in spells:
		var m: Dictionary = mods.get(String(s.get("name", "")), {})
		if m.is_empty():
			continue
		if int(m["mult"]) != 0:
			s["mult"] = float(s.get("mult", 1.0)) * (1.0 + float(m["mult"]) / 100.0)
		if int(m["po"]) != 0 and int(s.get("range", 0)) > 0 and int(s.get("range", 0)) < 99:
			s["range"] = int(s["range"]) + int(m["po"])
		if int(m["pa"]) != 0:
			s["cost_pa"] = maxi(1, int(s.get("cost_pa", 1)) + int(m["pa"]))
		s["voie_mod"] = m


## Applique conversions de stats (après rendements, objets…) : out[to] += out[from] × pct.
## Calculé à partir des valeurs AVANT conversion (pas d'enchaînement).
static func apply_conversions(stats: Dictionary, conv: Dictionary) -> Dictionary:
	var added: Dictionary = {}
	var snapshot: Dictionary = stats.duplicate()
	for ck: String in conv.keys():
		var parts: PackedStringArray = ck.split(">")
		if parts.size() != 2 or not snapshot.has(parts[0]) or not stats.has(parts[1]):
			continue
		var gain: int = roundi(float(snapshot[parts[0]]) * float(conv[ck]) / 100.0)
		stats[parts[1]] = int(stats[parts[1]]) + gain
		added[parts[1]] = int(added.get(parts[1], 0)) + gain
	return added


# ═══════════════════════════════════════════════════════════════════════════
#  Classes avancées
# ═══════════════════════════════════════════════════════════════════════════

## Les classes avancées d'une classe (toutes voies), ou celles d'une voie.
static func adv_list(classe: String, voie: String = "") -> Array:
	_ensure()
	var out: Array = []
	for d: Dictionary in _adv.get(classe, []):
		if voie == "" or String(d["voie"]) == voie:
			out.append(d)
	return out


static func adv_def(classe: String, adv_id: String) -> Dictionary:
	if adv_id == "":
		return {}
	for d: Dictionary in adv_list(classe):
		if String(d["id"]) == adv_id:
			return d
	return {}


static func adv_nodes(classe: String, adv_id: String) -> Array:
	_ensure()
	return _adv_nodes.get("%s/%s" % [classe, adv_id], [])


## Classe avancée du héros ("" si aucune).
static func adv(data: Dictionary, classe: String) -> String:
	if MasteryCombat.enabled(data, classe):
		return ""
	var st: Dictionary = _state(data, classe)
	return "" if st.is_empty() else String(st.get("adv", ""))


static func adv_rank(data: Dictionary, classe: String) -> int:
	var st: Dictionary = _state(data, classe)
	return 0 if st.is_empty() else int(st.get("adv_rank", 0))


## Titre du héros : nom de sa classe avancée, ou "".
static func adv_title(data: Dictionary, classe: String) -> String:
	return String(adv_def(classe, adv(data, classe)).get("name", ""))


## Classe avancée propriétaire d'un sort exclusif ("" pour un sort ordinaire).
static func spell_owner(classe: String, spell_name: String) -> String:
	_ensure()
	return String(_adv_spell.get("%s/%s" % [classe, spell_name], ""))


## Un sort est utilisable par le héros : sort ordinaire, ou sort exclusif de SA classe avancée.
static func spell_allowed(data: Dictionary, classe: String, spell_name: String) -> bool:
	var o: String = spell_owner(classe, spell_name)
	if MasteryCombat.enabled(data, classe):
		var ent := _entry(data, classe)
		return o == "" or (int(ent.get("level", 1)) >= MasteryProgression.LEVELS[3] and o == MasteryProgression.choices(classe, ent).get("vocation", ""))
	return o == "" or o == adv(data, classe)


## "" si `adv_id` peut devenir la classe avancée du héros, sinon la raison.
static func adv_block(data: Dictionary, classe: String, adv_id: String) -> String:
	if MasteryCombat.enabled(data, classe):
		return "Utiliser l’onglet Maîtrise."
	var d: Dictionary = adv_def(classe, adv_id)
	if d.is_empty():
		return "Classe avancée inconnue."
	if level_of(data, classe) < ADV_LEVEL:
		return "Les classes avancées se débloquent au niveau %d." % ADV_LEVEL
	if main(data, classe) != String(d["voie"]):
		return "Il faut la voie %s comme voie principale." % voie_name(classe, String(d["voie"]))
	if rank(data, classe, String(d["voie"])) < MASTERY_RANK:
		return "Il faut la Maîtrise (rang %d) de la voie %s." % [MASTERY_RANK, voie_name(classe, String(d["voie"]))]
	if adv(data, classe) == adv_id:
		return "C'est déjà la classe avancée du héros."
	var cost: int = adv_change_cost(data, classe)
	if cost > int(data.get("gold", 0)):
		return "Il faut %d or pour changer de classe avancée." % cost
	return ""


## Or demandé pour changer de classe avancée (0 la première fois et au premier changement).
static func adv_change_cost(data: Dictionary, classe: String) -> int:
	var st: Dictionary = _state(data, classe)
	if st.is_empty() or String(st.get("adv", "")) == "" or int(st.get("adv_changes", 0)) < 1:
		return 0
	return CHANGE_GOLD_PER_LEVEL * level_of(data, classe)


## Choisit la classe avancée (ses rangs repartent de 0). "" si réussi.
static func choose_adv(data: Dictionary, classe: String, adv_id: String) -> String:
	var why: String = adv_block(data, classe, adv_id)
	if why != "":
		return why
	var st: Dictionary = _state(data, classe)
	if String(st.get("adv", "")) != "":
		data["gold"] = int(data.get("gold", 0)) - adv_change_cost(data, classe)
		st["adv_changes"] = int(st.get("adv_changes", 0)) + 1
	st["adv"] = adv_id
	st["adv_rank"] = 0
	return ""


static func adv_raise_block(data: Dictionary, classe: String) -> String:
	if adv(data, classe) == "":
		return "Choisissez d'abord une classe avancée."
	var r: int = adv_rank(data, classe)
	if r >= ADV_MAX_RANK:
		return "Classe avancée complète."
	var cost: int = ADV_RANK_COST[r]
	if points_free(data, classe) < cost:
		return "Il faut %d points de voie (vous en avez %d)." % [cost, points_free(data, classe)]
	return ""


static func adv_raise(data: Dictionary, classe: String) -> bool:
	if adv_raise_block(data, classe) != "":
		return false
	_state(data, classe)["adv_rank"] = adv_rank(data, classe) + 1
	return true


static func adv_lower(data: Dictionary, classe: String) -> bool:
	var r: int = adv_rank(data, classe)
	if r <= 0:
		return false
	_state(data, classe)["adv_rank"] = r - 1
	return true

