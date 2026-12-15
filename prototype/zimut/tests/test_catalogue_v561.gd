extends SceneTree
## V561 — Catalogue étoffé : casque, armure, gants, bottes en Fer / Cuir / Tissu à chaque tranche,
## plusieurs accessoires par tranche, une recette par objet, toutes les raretés à la forge.
var _fails: int = 0
func ck(c: bool, m: String) -> void:
	if c:
		print("  ok  ", m)
	else:
		print("  ÉCHEC  ", m)
		_fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var cat: Array = pm._items_catalog
	var tranches: Array[int] = [1, 12, 23, 34, 45, 56, 67, 78, 89, 100]
	# Armures : 3 matières par tranche
	var holes: PackedStringArray = []
	for typ: String in ["Casque", "Armure", "Gants", "Bottes"]:
		for lv: int in tranches:
			for mat: String in ["fer", "cuir", "tissu"]:
				var ok: bool = cat.any(func(it: Dictionary) -> bool:
					return String(it["type"]) == typ and int(it["level"]) == lv and String(it.get("material", "")) == mat)
				if not ok:
					holes.append("%s %d %s" % [typ, lv, mat])
	ck(holes.is_empty(), "casque, armure, gants, bottes : Fer, Cuir et Tissu à chaque tranche (%s)" % ", ".join(holes))
	# Cohérence des matières
	var bad: PackedStringArray = []
	for it: Dictionary in cat:
		var m: String = String(it.get("material", ""))
		var best: float = -1.0
		for k: String in ["force", "intelligence", "agility", "wisdom", "defense"]:
			best = maxf(best, float(it[k]))
		var allowed: Array = {"fer": ["defense", "force"], "cuir": ["agility", "force"], "tissu": ["intelligence", "wisdom", "defense"]}.get(m, [])
		if not allowed.is_empty() and not allowed.any(func(k: String) -> bool: return float(it[k]) >= best):
			bad.append(String(it["name"]))
	ck(bad.is_empty(), "matière cohérente avec les caractéristiques (%d écart(s) : %s)" % [bad.size(), ", ".join(bad)])
	# Cuir sylvestre (Agilité + Intelligence) à chaque tranche, pour le Sylvain et l'Invocateur
	var sylv_holes: PackedStringArray = []
	for typ: String in ["Casque", "Armure", "Gants", "Bottes"]:
		for lv: int in tranches:
			var ok2: bool = cat.any(func(it: Dictionary) -> bool:
				return String(it["type"]) == typ and int(it["level"]) == lv and String(it.get("material", "")) == "cuir" and int(it["intelligence"]) > 0 and int(it["agility"]) > 0)
			if not ok2:
				sylv_holes.append("%s %d" % [typ, lv])
	ck(sylv_holes.is_empty(), "cuir sylvestre (Agilité + Intelligence) à chaque tranche (%s)" % ", ".join(sylv_holes))
	var FA: GDScript = load("res://scripts/ForgeAdvisor.gd")
	var d0: Dictionary = pm.new_game(4, "Prio")
	ck((FA.default_priorities(d0, "Sylvain") as Array).has("agility") and (FA.default_priorities(d0, "Invocateur") as Array).has("agility"), "Sylvain et Invocateur : priorité Agilité (cuir)")
	ck((FA.default_priorities(d0, "Géomancien") as Array).has("wisdom") and not (FA.default_priorities(d0, "Géomancien") as Array).has("defense"), "Géomancien : priorité Intelligence/Sagesse (tissu)")
	ck((FA.default_priorities(d0, "Champion") as Array).has("force") and (FA.default_priorities(d0, "Magnétiseur") as Array).has("defense"), "Champion et Magnétiseur : priorités de Fer")
	pm.delete_save(4)
	# Accessoires : au moins 2 par tranche et par emplacement
	var thin: PackedStringArray = []
	for slot: String in ["bague", "collier", "boucle_oreille", "cape", "bouclier"]:
		for lv: int in tranches:
			var n: int = cat.filter(func(it: Dictionary) -> bool:
				return pm.slot_for_type(String(it["type"])) == slot and int(it["level"]) == lv).size()
			if n < 2:
				thin.append("%s %d (%d)" % [slot, lv, n])
	ck(thin.is_empty(), "au moins 2 accessoires par tranche (%s)" % ", ".join(thin))
	# Recettes
	var no_recipe: PackedStringArray = []
	for it: Dictionary in cat:
		if pm.craft_recipe(String(it["name"])).is_empty():
			no_recipe.append(String(it["name"]))
	ck(no_recipe.is_empty(), "une recette par objet du catalogue (%s)" % ", ".join(no_recipe))
	# Raretés à la forge
	var data: Dictionary = pm.new_game(4, "CatV561")
	data["resources"] = {"Fer": 900, "Bois": 900, "Cuir": 900, "Magie": 900, "Venin": 900}
	data["gold"] = 100000
	var r: Dictionary = pm.craft_recipe("Heaume du gardien")
	var p_prev: int = -1
	var g_prev: int = -1
	var ok_r: bool = true
	for rk: String in ["commun", "rare", "epique", "legendaire"]:
		var it2: Dictionary = pm.forged_item_ranked(r, 1, rk)
		var p: int = ItemRules.power(it2)
		var g: int = pm.craft_gold(r, 1, rk)
		if String(it2["rarity"]) != rk or p <= p_prev or g < g_prev:
			ok_r = false
		p_prev = p
		g_prev = g
	ck(ok_r, "4 raretés forgeables : plus rare = plus fort et plus cher")
	ck((pm.craft_cost(r, 1, "legendaire") as Dictionary).has("Venin") and (pm.craft_cost(r, 1, "epique") as Dictionary).has("Magie"), "Épique : + Magie ; Légendaire : + Magie + Venin")
	ck(pm.craft_item(data, "Robe de l'enchanteur", 1, "epique") == "" and String((data["inventory"] as Array).back()["rarity"]) == "epique"
		and String((data["inventory"] as Array).back()["material"]) == "tissu", "Robe de l'enchanteur forgée en Épique, matière Tissu")
	ck(pm.upgrade_cost((data["inventory"] as Array).back())["res_name"] == "Bois", "une pièce de Tissu s'améliore avec du Bois")
	ck(pm.craft_cost(r).size() == pm.craft_cost(r, 1, pm.recipe_rarity(r)).size() and pm.craft_gold(r) == pm.craft_gold(r, 1, pm.recipe_rarity(r)), "rareté naturelle : coût inchangé")
	pm.delete_save(4)
	print("ÉCHECS : %d" % _fails)
	quit(1 if _fails > 0 else 0)
