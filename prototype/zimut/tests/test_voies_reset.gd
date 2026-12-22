extends SceneTree
## test_voies_reset.gd — Invariant du reset des voies (audit S15/A06) : avec une classe
## avancée active, le reset conserve la voie principale à son rang (>= Maîtrise) ainsi que
## la vocation et ses rangs ; sans classe avancée, tout est rendu.
## Lancement : godot --headless --path . -s tests/test_voies_reset.gd

var fails: int = 0
var V = load("res://scripts/Voies.gd")
var CR = load("res://scripts/ClassRules.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _save(pm: Node, classe: String, level: int) -> Dictionary:
	var d: Dictionary = pm.new_game(5, "VoiesReset")
	pm.rebuild_team(d, [classe, "Heal", "Mage"] if classe != "Heal" else [classe, "Tank", "Mage"])
	d["heroes_unlocked"] = pm.class_names()
	var e: Dictionary = pm.roster_entry(d, classe)
	e["level"] = level
	e["xp"] = pm.xp_for_level(level)
	e["invested"] = {}
	e["unspent"] = CR.total_points_for_level(level)
	e["auto"] = false
	d["gold"] = 100000
	return d


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	await process_frame

	print("Avec une classe avancée :")
	var d: Dictionary = _save(pm, "Tank", 60)
	pm.choose_voie(d, "Tank", "rempart")
	for i: int in range(4):
		check(Voies.raise(d, "Tank", "rempart"), "rang %d de Rempart acheté" % (i + 1))
	check(Voies.rank(d, "Tank", "rempart") == Voies.MASTERY_RANK, "Rempart au rang 4 (Maîtrise)")
	check(pm.choose_adv(d, "Tank", "paladin") == "", "devient Paladin")
	check(Voies.adv_raise(d, "Tank") and Voies.adv_rank(d, "Tank") == 1, "rang 1 de vocation acheté")
	check(Voies.spell_allowed(d, "Tank", "Bouclier béni"), "sort exclusif accessible avant reset")
	var rang: int = Voies.rank(d, "Tank", "rempart")
	var adv_r: int = Voies.adv_rank(d, "Tank")
	Voies.reset(d, "Tank")
	check(Voies.adv(d, "Tank") == "paladin", "vocation conservée après reset")
	check(Voies.rank(d, "Tank", "rempart") == rang, "voie principale gardée au rang %d" % rang)
	check(Voies.adv_rank(d, "Tank") == adv_r, "rangs de vocation conservés")
	check(Voies.rank(d, "Tank", "rempart") >= Voies.MASTERY_RANK, "invariant : voie principale >= Maîtrise")
	check(Voies.spell_allowed(d, "Tank", "Bouclier béni"), "sort exclusif toujours autorisé")
	check(Voies.efficiency_for(d, "Tank", "wisdom") > 1.0, "renfort de vocation toujours actif")
	check(Voies.points_free(d, "Tank") == Voies.points_for_level(60) - Voies.points_spent(d, "Tank"),
			"points recalculés exactement (%d libres)" % Voies.points_free(d, "Tank"))
	var secondaire: String = ""
	for v: Dictionary in Voies.list("Tank"):
		if String(v["id"]) != "rempart":
			secondaire = String(v["id"])
	if Voies.raise(d, "Tank", secondaire):
		var libre: int = Voies.points_free(d, "Tank")
		Voies.reset(d, "Tank")
		check(Voies.rank(d, "Tank", secondaire) == 0, "voie secondaire remise à zéro")
		check(Voies.rank(d, "Tank", "rempart") == rang, "voie principale toujours gardée")
		check(Voies.points_free(d, "Tank") == libre + Voies.cost_up_to(1), "points de la voie secondaire rendus")

	print("Sans classe avancée :")
	var d2: Dictionary = _save(pm, "Tank", 60)
	pm.choose_voie(d2, "Tank", "rempart")
	for i: int in range(4):
		Voies.raise(d2, "Tank", "rempart")
	var avant: int = Voies.points_free(d2, "Tank")
	var depense: int = Voies.points_spent(d2, "Tank")
	Voies.reset(d2, "Tank")
	check(Voies.rank(d2, "Tank", "rempart") == 0, "tous les rangs rendus")
	check(Voies.adv(d2, "Tank") == "", "pas de vocation")
	check(Voies.points_free(d2, "Tank") == avant + depense, "points intégralement rendus (+%d)" % depense)

	print("RÉSULTAT : %d échecs" % fails)
	quit(1 if fails > 0 else 0)
