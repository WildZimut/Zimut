class_name Styles
extends RefCounted
## Styles.gd — Styles de jeu par classe (déc. 2026).
##
## Une classe peut se jouer de plusieurs façons. Chaque classe a 3 styles (data/styles.txt), par ex.
## Tank Protecteur / Colosse / Provocateur. Un style n'est PAS une voie : il se joue avec l'une ou
## l'autre voie (colonne Voies = celles qui lui conviennent le mieux) et c'est le choix des 10 sorts
## actifs du build qui le définit.
##
## Chaque sort reçoit des ÉTIQUETTES calculées par le vrai parseur de combat (Combat.parse) :
## frappe, zone, controle, alteration, soutien, renfort, protection, puissance, invocation, mobilite.
## Un style pondère ces étiquettes (ex. controle:3|frappe:1) ; suggest() en déduit un build.

const TAGS: Array[String] = ["frappe", "zone", "controle", "alteration", "soutien", "renfort", "protection", "puissance", "invocation", "mobilite"]
const TAG_LABEL := {
	"frappe": "Frappe", "zone": "Zone", "controle": "Contrôle", "alteration": "Altérations",
	"soutien": "Soins", "renfort": "Renforts", "protection": "Protection", "puissance": "Puissance",
	"invocation": "Invocations", "mobilite": "Mobilité",
}
const TAG_ICON := {
	"frappe": "⚔", "zone": "✸", "controle": "⛓", "alteration": "☠", "soutien": "❤",
	"renfort": "✶", "protection": "⛨", "puissance": "▲", "invocation": "♣", "mobilite": "➤",
}
const TAG_COLOR := {
	"frappe": Color(0.95, 0.45, 0.35), "zone": Color(1.0, 0.65, 0.25), "controle": Color(0.55, 0.75, 1.0),
	"alteration": Color(0.55, 0.85, 0.40), "soutien": Color(0.55, 0.95, 0.60), "renfort": Color(1.0, 0.85, 0.40),
	"protection": Color(0.45, 0.70, 0.95), "puissance": Color(1.0, 0.55, 0.65), "invocation": Color(0.75, 0.60, 1.0),
	"mobilite": Color(0.45, 0.95, 0.90),
}
const SUMMON_KINDS: Array[String] = ["summon", "trigger", "recall_mech", "transpose", "recall_summon", "recall_build",
	"link", "reinforce", "trigger_all", "recall", "trap", "glyph"]

## BONUS DE STYLE (déc. 2026) : un build qui emporte au moins COHERENCE_MIN sorts « du style » choisi
## (étiquette de poids ≥ 2) gagne le bonus de l'étiquette principale du style (la plus lourde).
const COHERENCE_MIN := 5
const TAG_BONUS := {
	"frappe": {"crit_pct": 6}, "zone": {"dmg_pct": 6}, "controle": {"def_pct": 6, "mres": 6},
	"alteration": {"poison_pct": 15}, "soutien": {"heal_pct": 8}, "renfort": {"bless_def": 8},
	"protection": {"def_pct": 8}, "puissance": {"dmg_pct": 5}, "invocation": {"summon_pct": 12},
	"mobilite": {"pm": 1},
}

static var _defs: Dictionary = {}
static var _tag_cache: Dictionary = {}   # "classe/sort/effet" -> étiquettes
static var _overrides: Dictionary = {}   # "classe/nom" -> {"add": [], "remove": []} (data/sorts_styles.txt)
static var _loaded: bool = false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_defs = {}
	var f := FileAccess.open("res://data/styles.txt", FileAccess.READ)
	if f == null:
		push_error("Styles : data/styles.txt introuvable")
		return
	var lines: PackedStringArray = f.get_as_text().replace("\r", "").split("\n")
	f.close()
	for i: int in range(1, lines.size()):
		if lines[i].strip_edges() == "":
			continue
		var c: PackedStringArray = Voies._csv(lines[i])
		if c.size() < 7:
			continue
		var w: Dictionary = {}
		for part: String in c[5].split("|", false):
			var kv: PackedStringArray = part.split(":")
			if kv.size() == 2:
				w[kv[0].strip_edges()] = int(kv[1])
		var classe: String = c[0].strip_edges()
		if not _defs.has(classe):
			_defs[classe] = []
		(_defs[classe] as Array).append({"id": c[1].strip_edges(), "name": c[2].strip_edges(), "icon": c[3].strip_edges(),
			"desc": c[4].strip_edges(), "weights": w, "voies": c[6].strip_edges().split("|", false)})
	# Corrections manuelles d'étiquettes (ex. une bombe compte comme un sort de zone, pas une invocation)
	var fo := FileAccess.open("res://data/sorts_styles.txt", FileAccess.READ)
	if fo != null:
		var ol: PackedStringArray = fo.get_as_text().replace("\r", "").split("\n")
		fo.close()
		for j: int in range(1, ol.size()):
			var oc: PackedStringArray = Voies._csv(ol[j])
			if oc.size() < 3:
				continue
			var ov: Dictionary = {"add": [], "remove": []}
			for part2: String in oc[2].split("|", false):
				var tg: String = part2.strip_edges()
				if tg.begins_with("+"):
					(ov["add"] as Array).append(tg.substr(1))
				elif tg.begins_with("-"):
					(ov["remove"] as Array).append(tg.substr(1))
			_overrides["%s/%s" % [oc[0].strip_edges(), oc[1].strip_edges()]] = ov


static func list(classe: String) -> Array:
	_ensure()
	return _defs.get(classe, [])


static func def(classe: String, style_id: String) -> Dictionary:
	for d: Dictionary in list(classe):
		if String(d["id"]) == style_id:
			return d
	return {}


static func _has_buff(p: Dictionary, ids: Array) -> bool:
	for b: Dictionary in p["buffs"]:
		if ids.has(String(b["id"])):
			return true
	return false


## Étiquettes d'un sort déjà analysé par Combat.parse.
static func tags_of_parsed(p: Dictionary) -> Array[String]:
	var t: Array[String] = []
	var k: String = String(p["kind"])
	if SUMMON_KINDS.has(k) or bool(p["needs_summon"]) or bool(p["buff_summons"]):
		t.append("invocation")
	var dmg: bool = int(p["dmg"]) > 0 or int(p["adj_dmg"]) > 0 or int(p["trap"]) > 0 or bool(p["needs_summon"]) \
		or int((p.get("glyph_foes", {}) as Dictionary).get("dmg", 0)) > 0
	if dmg:
		if String(p["aoe"]) in ["zone", "enemies_in_range", "adjacent_enemies"] or int(p["chain"]) > 0 or int(p["adj_dmg"]) > 0:
			t.append("zone")
		elif k != "heal":
			t.append("frappe")
	var ctrl: bool = int(p["push"]) > 0 or int(p["pull"]) > 0 or int(p["stun_turns"]) > 0
	for d: Dictionary in p["debuffs"]:
		if String(d["id"]) in ["root", "slow", "curse", "taunted", "weaken"]:
			ctrl = true
	var gf: Dictionary = p.get("glyph_foes", {})
	if not gf.is_empty() and not (gf.get("debuffs", []) as Array).is_empty():
		ctrl = true
	if ctrl:
		t.append("controle")
	if (p["dots"] as Array).size() > 0 or String(p.get("combo_status", "")) != "" or (not gf.is_empty() and not (gf.get("dots", []) as Array).is_empty()):
		t.append("alteration")
	if k in ["heal", "revive"] or (bool(p["cure"]) and k != "attack"):
		t.append("soutien")
	var ga: Dictionary = p.get("glyph_allies", {})
	var ally_buff: bool = (k in ["buff", "heal"] and (String(p["target"]) == "ally" or String(p["aoe"]) == "team") and (p["buffs"] as Array).size() > 0) \
		or (not ga.is_empty() and not (ga.get("buffs", []) as Array).is_empty())
	if bool(p["buff_summons"]):
		ally_buff = false
	if ally_buff:
		t.append("renfort")
	if k == "buff" and String(p["target"]) == "self" and String(p["aoe"]) != "team" and not bool(p["buff_summons"]):
		if _has_buff(p, ["def_up", "mres_up", "immune", "immune_phys", "immune_mag", "immune_neg", "dodge", "regen"]):
			t.append("protection")
		if _has_buff(p, ["dmg_up", "pa_up", "mark"]):
			t.append("puissance")
	if k == "teleport" or (_has_buff(p, ["pm_up", "invisible"]) and String(p["target"]) == "self"):
		t.append("mobilite")
	return t


## Étiquettes d'un sort (ligne de ProgressionManager.spells_of).
static func tags_of_row(classe: String, row: Dictionary) -> Array[String]:
	var ck: String = "%s/%s/%s" % [classe, String(row["name"]), String(row["effect"])]
	if _tag_cache.has(ck):
		return (_tag_cache[ck] as Array[String]).duplicate()
	var spell: Dictionary = {"name": String(row["name"]), "classe": classe, "cost_pa": int(row["pa"]),
		"range": int(row["range"]), "effect": String(row["effect"]), "spell_type": String(row["type"]),
		"Degats_physiques": int(row["phys"]), "Degats_magiques": int(row["mag"]), "Soins": int(row["heal"])}
	var t: Array[String] = tags_of_parsed(Combat.parse(spell))
	_ensure()
	var ov: Dictionary = _overrides.get("%s/%s" % [classe, String(row["name"])], {})
	for a: String in ov.get("add", []):
		if not t.has(a):
			t.append(a)
	for r: String in ov.get("remove", []):
		t.erase(r)
	_tag_cache[ck] = t.duplicate()
	return t


## Score d'un sort pour un style (somme des poids de ses étiquettes).
static func score(tags: Array, style: Dictionary) -> int:
	var w: Dictionary = style.get("weights", {})
	var s: int = 0
	for tg: String in tags:
		s += int(w.get(tg, 0))
	return s


## Sorts « du style » : ceux qui portent au moins une étiquette de poids ≥ 2.
static func is_core(tags: Array, style: Dictionary) -> bool:
	var w: Dictionary = style.get("weights", {})
	for tg: String in tags:
		if int(w.get(tg, 0)) >= 2:
			return true
	return false


## Build proposé pour un style : jusqu'à `max_n` sorts parmi `unlocked` (noms), les plus utiles au
## style d'abord (score, puis sorts les plus récents), en gardant 1 sort de survie (soin ou
## protection) si le style n'en a pas, puis complété par les sorts les plus récents.
static func suggest(classe: String, style_id: String, unlocked: Array, rows: Array, max_n: int = 10) -> Array[String]:
	var st: Dictionary = def(classe, style_id)
	var cand: Array = []
	for row: Dictionary in rows:
		if not unlocked.has(String(row["name"])):
			continue
		var tg: Array[String] = tags_of_row(classe, row)
		cand.append({"name": String(row["name"]), "lvl": int(row["level"]), "tags": tg, "score": score(tg, st)})
	cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		return int(a["lvl"]) > int(b["lvl"]))
	var out: Array[String] = []
	var survival: bool = false
	for c: Dictionary in cand:
		if int(c["score"]) <= 0 or out.size() >= max_n:
			break
		if out.size() == max_n - 1 and not survival:
			break
		out.append(String(c["name"]))
		if (c["tags"] as Array).has("soutien") or (c["tags"] as Array).has("protection"):
			survival = true
	if not survival:
		for c2: Dictionary in cand:
			if out.size() >= max_n:
				break
			if not out.has(String(c2["name"])) and ((c2["tags"] as Array).has("soutien") or (c2["tags"] as Array).has("protection")):
				out.append(String(c2["name"]))
				break
	for c3: Dictionary in cand:
		if out.size() >= max_n:
			break
		if not out.has(String(c3["name"])):
			out.append(String(c3["name"]))
	return out


## Profil d'une liste de sorts : {étiquette: nombre de sorts}.
static func profile(classe: String, names: Array, rows: Array) -> Dictionary:
	var out: Dictionary = {}
	for row: Dictionary in rows:
		if names.has(String(row["name"])):
			for tg: String in tags_of_row(classe, row):
				out[tg] = int(out.get(tg, 0)) + 1
	return out


## Style le plus proche d'une liste de sorts (id, ou "" si aucun sort).
static func closest(classe: String, names: Array, rows: Array) -> String:
	var best: String = ""
	var best_s: int = 0
	for st: Dictionary in list(classe):
		var s: int = 0
		for row: Dictionary in rows:
			if names.has(String(row["name"])):
				s += score(tags_of_row(classe, row), st)
		if s > best_s:
			best_s = s
			best = String(st["id"])
	return best


## Étiquette principale d'un style (poids le plus fort ; à égalité, la première du fichier).
static func primary_tag(style: Dictionary) -> String:
	var best: String = ""
	var bw: int = -1
	for tg: String in (style.get("weights", {}) as Dictionary).keys():
		if int(style["weights"][tg]) > bw:
			bw = int(style["weights"][tg])
			best = tg
	return best


## Cohérence du build actif d'un héros avec son style (choisi, sinon le plus proche) :
## {"style": id, "name", "icon", "core": nb de sorts du style, "needed", "active": bool, "tag", "bonus": {clé: valeur}}.
static func coherence(data: Dictionary, classe: String) -> Dictionary:
	if MasteryCombat.enabled(data, classe):
		return {}
	var pm: Node = Engine.get_main_loop().root.get_node_or_null("ProgressionManager") if Engine.get_main_loop() is SceneTree else null
	if pm == null:
		return {}
	var rows: Array = pm.spells_of(classe)
	var active: Array = Builds.active_spells(data, classe)
	var sid: String = String(pm.roster_entry(data, classe).get("play_style", "")) if (data.get("roster", {}) as Dictionary).has(classe) else ""
	if def(classe, sid).is_empty():
		sid = closest(classe, active, rows)
	var st: Dictionary = def(classe, sid)
	if st.is_empty():
		return {}
	var core: int = 0
	for row: Dictionary in rows:
		if active.has(String(row["name"])) and is_core(tags_of_row(classe, row), st):
			core += 1
	var tag: String = primary_tag(st)
	return {"style": sid, "name": String(st["name"]), "icon": String(st["icon"]), "core": core, "needed": COHERENCE_MIN,
		"active": core >= COHERENCE_MIN, "tag": tag, "bonus": (TAG_BONUS.get(tag, {}) as Dictionary).duplicate()}


## Texte du bonus de style (« +6 % de critique »…).
static func bonus_text(bonus: Dictionary) -> String:
	return " · ".join(Voies.describe({"bonus": bonus, "spell": {}}))
