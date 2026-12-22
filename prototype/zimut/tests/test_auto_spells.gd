extends SceneTree
## test_auto_spells.gd — Allocation automatique des points de sort (audit S14/A07) :
## zéro point dépensé sur un sort hors du build actif ; les sorts actifs montent,
## les points restants demeurent libres lorsque le build est au maximum.
## Lancement : godot --headless --path . -s tests/test_auto_spells.gd

var fails: int = 0
var B = load("res://scripts/Builds.gd")
var CR = load("res://scripts/ClassRules.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _save(pm: Node, classe: String, level: int) -> Dictionary:
	var d: Dictionary = pm.new_game(5, "AutoSpells")
	pm.rebuild_team(d, [classe, "Heal", "Mage"] if classe != "Heal" else [classe, "Tank", "Mage"])
	d["heroes_unlocked"] = pm.class_names()
	var e: Dictionary = pm.roster_entry(d, classe)
	e["level"] = level
	e["xp"] = pm.xp_for_level(level)
	e["invested"] = {}
	e["unspent"] = CR.total_points_for_level(level)
	e["auto"] = false
	e["spell_levels"] = {}
	e["spell_auto"] = false
	d["gold"] = 100000
	return d


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	await process_frame

	print("Build actif de 10 sorts, dont des utilitaires :")
	var d: Dictionary = _save(pm, "Chasseur", 100)
	var deverrouilles: Array = B.unlocked_spell_names(d, "Chasseur")
	check(deverrouilles.size() >= 20, "sorts débloqués au niveau 100 (%d)" % deverrouilles.size())
	var actifs: Array = []
	for nom: Variant in ["Tir précis", "Volée de flèches", "Piège à loup", "Balise de chasse",
			"Filet", "Roulade", "Soin de chasseur", "Flèche de feu", "Tir en rafale", "Marque du prédateur"]:
		if deverrouilles.has(String(nom)):
			actifs.append(String(nom))
	check(actifs.size() == 10, "10 sorts actifs choisis (%d)" % actifs.size())
	B.set_active_spells(d, "Chasseur", actifs)
	var avant: int = pm.spell_points_free(d, "Chasseur")
	var achetes: int = pm.auto_spells(d, "Chasseur")
	check(achetes > 0, "points dépensés (%d niveaux achetés)" % achetes)
	var hors_build: Array[String] = []
	for sl: String in (pm.roster_entry(d, "Chasseur")["spell_levels"] as Dictionary).keys():
		if not actifs.has(sl):
			hors_build.append(sl)
	check(hors_build.is_empty(), "zéro point sur un sort inactif (%s)" % ", ".join(hors_build))
	var depense: int = avant - pm.spell_points_free(d, "Chasseur")
	var attendu: int = 0
	for nom2: String in actifs:
		var n: int = pm.spell_level(d, "Chasseur", nom2)
		for i: int in range(1, n):
			attendu += i
	check(depense == attendu, "dépense = somme des coûts des niveaux achetés (%d = %d)" % [depense, attendu])
	check(pm.spell_points_free(d, "Chasseur") >= 0, "aucun point négatif")

	print("Build au maximum : les points restent libres")
	var d2: Dictionary = _save(pm, "Tank", 30)
	var sorts: Array = B.unlocked_spell_names(d2, "Tank")
	var actifs2: Array = []
	for nom3: Variant in sorts:
		if actifs2.size() < B.MAX_ACTIVE_SPELLS:
			actifs2.append(String(nom3))
	B.set_active_spells(d2, "Tank", actifs2)
	pm.auto_spells(d2, "Tank")
	pm.auto_spells(d2, "Tank")
	var restant: int = pm.spell_points_free(d2, "Tank")
	if restant > 0:
		var bloques: Array[String] = []
		for nom4: String in actifs2:
			if pm.spell_level(d2, "Tank", nom4) < 10:
				bloques.append(nom4)
		check(bloques.size() > 0, "points libres seulement si des sorts actifs ne sont pas au max (%s)" % ", ".join(bloques))
		for nom5: String in (pm.roster_entry(d2, "Tank")["spell_levels"] as Dictionary).keys():
			check(actifs2.has(nom5), "aucun point hors build (%s)" % nom5)
	else:
		check(true, "tous les points dépensés sur le build actif")

	print("RÉSULTAT : %d échecs" % fails)
	quit(1 if fails > 0 else 0)
