class_name ForgeAdvisor
extends RefCounted
## ForgeAdvisor.gd — conseils de la Forge (V559) : pour un héros et un emplacement, propose au plus
## trois objets à forger, notés selon les PRIORITÉS du héros (caractéristiques choisies par le joueur ;
## par défaut celles de la recette de sa voie principale, sinon de sa classe).
##
##   • « now »  : le meilleur objet forgeable tout de suite, s'il bat l'objet porté ;
##   • « next » : le prochain palier (meilleur, mais il manque des ressources ou de l'or) ;
##   • « voie » : le meilleur choix pour l'AUTRE voie du héros (build hybride), ou pour ses
##                caractéristiques secondaires s'il n'a pas encore de voie.
##
## Rien n'est imposé : la Forge garde « Tout le catalogue » avec les filtres de toujours.
## Sauvegarde : data["forge_prio"][classe] = ["agility", "force"] (1 à 3 caractéristiques).

const PRIO_WEIGHT := 3.0
const OTHER_WEIGHT := 1.0
const MAX_PRIO := 3
## Vitalité : 3 points par point de capital, comptée au tiers pour rester comparable.
const STAT_SCALE := {"vita": 1.0 / 3.0}

var data: Dictionary
var _items: Dictionary = {}        # "nom|rang" -> objet forgé
var _best_tier: Dictionary = {}    # nom -> plus haut rang forgeable (0 = aucun)


func _init(save_data: Dictionary) -> void:
	data = save_data


# ── Priorités ───────────────────────────────────────────────────────────────
## Recette de répartition (poids par caractéristique) de la voie principale, sinon de la classe.
static func recipe_of(save_data: Dictionary, classe: String, voie: String = "") -> Dictionary:
	var v: String = voie if voie != "" else Voies.main(save_data, classe)
	var r: Dictionary = Voies.auto_recipe(classe, v) if v != "" else {}
	if r.is_empty():
		r = ClassRules.CLASSES.get(classe, {}).get("auto", {})
	return r


static func default_priorities(save_data: Dictionary, classe: String) -> Array[String]:
	var r: Dictionary = recipe_of(save_data, classe)
	var keys: Array = r.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		if int(r[a]) != int(r[b]):
			return int(r[a]) > int(r[b])
		return ItemRules.STAT_KEYS.find(String(a)) < ItemRules.STAT_KEYS.find(String(b)))
	var out: Array[String] = []
	for k: Variant in keys:
		if out.size() >= 2:
			break
		out.append(String(k))
	return out


static func priorities(save_data: Dictionary, classe: String) -> Array[String]:
	var st: Array = (save_data.get("forge_prio", {}) as Dictionary).get(classe, [])
	var out: Array[String] = []
	for k: Variant in st:
		if ItemRules.STAT_KEYS.has(String(k)):
			out.append(String(k))
	return out if not out.is_empty() else default_priorities(save_data, classe)


## Coche / décoche une priorité (au moins 1, au plus MAX_PRIO).
static func toggle_priority(save_data: Dictionary, classe: String, stat: String) -> void:
	var cur: Array[String] = priorities(save_data, classe)
	if cur.has(stat):
		if cur.size() > 1:
			cur.erase(stat)
	else:
		if cur.size() >= MAX_PRIO:
			cur.remove_at(0)
		cur.append(stat)
	if not save_data.has("forge_prio"):
		save_data["forge_prio"] = {}
	save_data["forge_prio"][classe] = cur


static func weights_for(prio: Array) -> Dictionary:
	var w: Dictionary = {}
	for k: String in ItemRules.STAT_KEYS:
		w[k] = (PRIO_WEIGHT if prio.has(k) else OTHER_WEIGHT) * float(STAT_SCALE.get(k, 1.0))
	return w


static func weights_from_recipe(r: Dictionary) -> Dictionary:
	var w: Dictionary = {}
	for k: String in ItemRules.STAT_KEYS:
		w[k] = (0.5 + float(r.get(k, 0))) * float(STAT_SCALE.get(k, 1.0))
	return w


## Note d'un objet : somme pondérée des caractéristiques, plus un petit bonus par effet spécial.
static func score(item: Dictionary, w: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	var s: float = 0.0
	for k: String in ItemRules.STAT_KEYS:
		s += float(item.get(k, 0)) * float(w.get(k, 1.0))
	s += 2.0 * float(ItemRules.fx_lines(ItemRules.parse_effect(String(item.get("effect", "")))).size())
	return s


# ── Recettes ────────────────────────────────────────────────────────────────
func item_of(recipe: Dictionary, tier: int) -> Dictionary:
	var key: String = "%s|%d" % [recipe["name"], tier]
	if not _items.has(key):
		_items[key] = ProgressionManager.forged_item_ranked(recipe, tier)
	return _items[key]


## Plus haut rang auquel la recette est forgeable maintenant (0 = pas forgeable).
func best_tier(recipe: Dictionary) -> int:
	var n: String = String(recipe["name"])
	if not _best_tier.has(n):
		var bt: int = 0
		for t: int in range(ProgressionManager.MAX_RANK, 0, -1):
			if bool(ProgressionManager.craft_status(data, recipe, t)["craftable"]):
				bt = t
				break
		_best_tier[n] = bt
	return int(_best_tier[n])


static func recipes_for_slot(slot: String) -> Array:
	var out: Array = []
	for r: Dictionary in ProgressionManager.craft_recipes():
		if ProgressionManager.slot_for_type(String(r["type"])) == slot:
			out.append(r)
	return out


## Ressources (et or) qui manquent, pondérées : plus c'est petit, plus c'est proche.
static func shortfall(st: Dictionary) -> float:
	var n: float = 0.0
	for k: String in (st["missing"] as Dictionary).keys():
		var tier: int = int(k.split("@")[1]) if k.contains("@") else 1
		n += float(st["missing"][k]) * pow(2.0, tier - 1)
	return n + float(st["gold_missing"]) / 20.0


func _can_wear(classe: String, item: Dictionary, slot: String) -> bool:
	if int(item.get("level", 1)) > ProgressionManager.member_level(data, classe):
		return false
	if slot == "bouclier":
		var eq: Dictionary = ProgressionManager.hero_equipment(data, classe)
		if eq.has("arme") and ItemRules.is_two_handed(eq["arme"]):
			return false
	return true


## Jusqu'à trois suggestions pour `classe` et `slot` :
## [{kind, recipe, tier, item, st, gain}] (gain = note de l'objet − note de l'objet porté).
func suggestions(classe: String, slot: String) -> Array:
	var w: Dictionary = weights_for(priorities(data, classe))
	var cur: Dictionary = ProgressionManager.hero_equipment(data, classe).get(slot, {})
	var cur_s: float = score(cur, w)
	var lvl: int = ProgressionManager.member_level(data, classe)
	var rows: Array = recipes_for_slot(slot)
	var out: Array = []
	var used: Dictionary = {}
	# 1. Prête à forger
	var best: Dictionary = {}
	for r: Dictionary in rows:
		var bt: int = best_tier(r)
		if bt == 0:
			continue
		var it: Dictionary = item_of(r, bt)
		if not _can_wear(classe, it, slot):
			continue
		var s: float = score(it, w)
		if s > cur_s + 0.01 and (best.is_empty() or s > float(best["s"])):
			best = {"kind": "now", "recipe": r, "tier": bt, "item": it, "s": s}
	if not best.is_empty():
		best["st"] = ProgressionManager.craft_status(data, best["recipe"], int(best["tier"]))
		best["gain"] = float(best["s"]) - cur_s
		out.append(best)
		used[String(best["recipe"]["name"])] = true
	# 2. Prochain palier : mieux que tout ce qui précède, au niveau du héros (ou de peu au-dessus)
	var floor_s: float = maxf(cur_s, float(best.get("s", 0.0)))
	var nxt: Dictionary = {}
	for r: Dictionary in rows:
		if used.has(String(r["name"])) or int(r["level"]) > lvl + 5:
			continue
		var top: int = mini(ProgressionManager.MAX_RANK, best_tier(r) + 1)
		for t: int in range(1, top + 1):
			var it: Dictionary = item_of(r, t)
			var s: float = score(it, w)
			if s <= floor_s + 0.01:
				continue
			var st: Dictionary = ProgressionManager.craft_status(data, r, t)
			if bool(st["craftable"]) and int(it.get("level", 1)) <= lvl:
				continue
			var gap: float = shortfall(st) + maxf(0.0, float(int(it.get("level", 1)) - lvl)) * 6.0
			var key: float = gap - (s - floor_s) * 0.5
			if nxt.is_empty() or key < float(nxt["key"]):
				nxt = {"kind": "next", "recipe": r, "tier": t, "item": it, "s": s, "st": st, "key": key}
			break
	if not nxt.is_empty():
		nxt["gain"] = float(nxt["s"]) - cur_s
		out.append(nxt)
		used[String(nxt["recipe"]["name"])] = true
	# 3. Pour l'autre voie (ou les caractéristiques secondaires)
	var wv: Dictionary = alt_weights(classe)
	var cur_v: float = score(cur, wv)
	var alt: Dictionary = {}
	for r: Dictionary in rows:
		if used.has(String(r["name"])) or int(r["level"]) > lvl:
			continue
		var t: int = maxi(1, best_tier(r))
		var it: Dictionary = item_of(r, t)
		if not _can_wear(classe, it, slot):
			continue
		var sv: float = score(it, wv)
		if sv <= cur_v + 0.01:
			continue
		var st: Dictionary = ProgressionManager.craft_status(data, r, t)
		var key: float = sv - shortfall(st) * 0.3
		if alt.is_empty() or key > float(alt["key"]):
			alt = {"kind": "voie", "recipe": r, "tier": t, "item": it, "s": score(it, w), "st": st, "key": key}
	if not alt.is_empty():
		alt["gain"] = float(alt["s"]) - cur_s
		out.append(alt)
	return out


## Nom de la variante proposée en 3ᵉ carte : « Briseur » (autre voie) ou « Polyvalent ».
func alt_label(classe: String) -> String:
	var other: String = other_voie(classe)
	return Voies.voie_name(classe, other) if other != "" else "Polyvalent"


func other_voie(classe: String) -> String:
	var main: String = Voies.main(data, classe)
	if main == "":
		return ""
	for d: Dictionary in Voies.list(classe):
		if String(d["id"]) != main:
			return String(d["id"])
	return ""


func alt_weights(classe: String) -> Dictionary:
	var other: String = other_voie(classe)
	if other != "":
		return weights_from_recipe(Voies.auto_recipe(classe, other))
	# sans voie : on inverse l'accent (les caractéristiques non prioritaires comptent davantage)
	var prio: Array[String] = priorities(data, classe)
	var w: Dictionary = {}
	for k: String in ItemRules.STAT_KEYS:
		w[k] = (OTHER_WEIGHT if prio.has(k) else PRIO_WEIGHT) * float(STAT_SCALE.get(k, 1.0))
	return w


## Nombre d'emplacements où un objet meilleur est forgeable tout de suite.
func ready_count(classe: String) -> int:
	var w: Dictionary = weights_for(priorities(data, classe))
	var eq: Dictionary = ProgressionManager.hero_equipment(data, classe)
	var n: int = 0
	for slot: String in GearUi.SLOT_ORDER:
		if slot_ready(classe, slot, w, eq):
			n += 1
	return n


func slot_ready(classe: String, slot: String, w: Dictionary = {}, eq: Dictionary = {}) -> bool:
	if w.is_empty():
		w = weights_for(priorities(data, classe))
	if eq.is_empty():
		eq = ProgressionManager.hero_equipment(data, classe)
	var cur_s: float = score(eq.get(slot, {}), w)
	for r: Dictionary in recipes_for_slot(slot):
		var bt: int = best_tier(r)
		if bt == 0:
			continue
		var it: Dictionary = item_of(r, bt)
		if _can_wear(classe, it, slot) and score(it, w) > cur_s + 0.01:
			return true
	return false


## Où trouver une ressource (texte court).
static func where_to_find(key: String) -> String:
	var name: String = key.split("@")[0]
	var tier: int = int(key.split("@")[1]) if key.contains("@") else 1
	if tier > 1:
		return "fusion : %d × %s R%d" % [ProgressionManager.FUSE_RATIO, name, tier - 1] if tier > 2 else "fusion : %d × %s" % [ProgressionManager.FUSE_RATIO, name]
	var nations: PackedStringArray = []
	for b: String in Stones.ORDER:
		if Nations.resource_of(b) == name:
			nations.append(Nations.nation_name(b))
	if nations.is_empty():
		return "aucune source connue"
	return "combats et donjons : " + ", ".join(nations)
