extends SceneTree
## Intégrité des recettes (audit S10) : chaque recette de craft.txt a un objet source
## dans stuff.txt, avec des stats de base non vides ; les recettes autrefois sans
## source (Épée du roi, Bouclier du roi légendaire) fabriquent un objet correct.
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	await process_frame
	var recipes: Array = pm.craft_recipes()
	check(recipes.size() > 400, "recettes chargées (%d)" % recipes.size())
	var orphelines: Array[String] = []
	var vides: Array[String] = []
	for r: Dictionary in recipes:
		var src: Dictionary = pm._item_for_recipe(r)
		if src.is_empty():
			orphelines.append(String(r["name"]))
			continue
		var total: int = int(src.get("force", 0)) + int(src.get("intelligence", 0)) + int(src.get("agility", 0)) \
				+ int(src.get("wisdom", 0)) + int(src.get("vita", 0)) + int(src.get("defense", 0))
		if total <= 0:
			vides.append(String(r["name"]))
	check(orphelines.is_empty(), "aucune recette sans objet source (%s)" % ", ".join(orphelines))
	check(vides.is_empty(), "aucun objet source sans statistiques (%s)" % ", ".join(vides))
	var faux: Dictionary = {"type": "Arme (1 main)", "name": "Recette inexistante", "level": 10}
	check(pm.forged_item(faux).is_empty(), "recette sans source : forged_item ne fabrique plus d'objet vide")
	check(pm.forged_item_ranked(faux, 3).is_empty(), "recette sans source : pas d'objet au rang 3")
	check(pm.forged_item({"type": "Arme (1 main)", "name": "Épée du roi", "level": 100}).get("force", 0) > 0,
			"recette sourcée : objet forgeable avec ses statistiques")
	var d: Dictionary = pm.new_game(4, "CraftSources")
	d["resources"] = {"Or": 0, "Fer": 999, "Magie": 999}
	d["gold"] = 100000
	for nom: String in ["Épée du roi", "Bouclier du roi légendaire"]:
		var err: String = pm.craft_item(d, nom, 1)
		check(err == "", "craft %s : %s" % [nom, "accepté" if err == "" else err])
		if err == "":
			var it: Dictionary = d["inventory"][d["inventory"].size() - 1]
			var total: int = int(it.get("force", 0)) + int(it.get("intelligence", 0)) + int(it.get("agility", 0)) \
					+ int(it.get("wisdom", 0)) + int(it.get("vita", 0)) + int(it.get("defense", 0))
			check(total > 0, "%s : stats de base non vides (%d)" % [nom, total])
	print("RÉSULTAT : %d échecs" % fails)
	quit(1 if fails > 0 else 0)
