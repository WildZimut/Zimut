extends SceneTree
## test_voies.gd — Voies de spécialisation (déc. 2026) : données, points, choix de la voie principale,
## rendements des caractéristiques, conversions, Apogée réservée, variantes de sorts, fiche Personnages.
## Lancement : godot --headless --path . -s tests/test_voies.gd

var fails: int = 0
var V = load("res://scripts/Voies.gd")
var CR = load("res://scripts/ClassRules.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _save(pm: Node, classe: String, level: int) -> Dictionary:
	var d: Dictionary = pm.new_game(5, "Voies")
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


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	print("Données :")
	for classe: String in pm.class_names():
		var vl: Array = V.list(classe)
		check(vl.size() == 2, "%s : 2 voies" % classe)
		for dv: Dictionary in vl:
			var ns: Array = V.nodes(classe, String(dv["id"]))
			check(ns.size() == 7, "%s/%s : 7 rangs" % [classe, dv["id"]])
			var total: int = 0
			for n: Dictionary in ns:
				total += int(n["cost"])
				check(not V.describe(n).is_empty(), "%s : description non vide" % n["id"])
			check(total == 30, "%s/%s : 30 points pour la voie complète" % [classe, dv["id"]])

	print("Points de voie :")
	check(V.points_for_level(3) == 0, "niveau 3 : 0")
	check(V.points_for_level(4) == 1, "niveau 4 : 1")
	check(V.points_for_level(20) == 9, "niveau 20 (démo) : 9 → Maîtrise atteignable (8)")
	check(V.points_for_level(100) == 49, "niveau 100 : 49 = une voie complète + 6 rangs de l'autre (sans Apogée)")
	check(V.cost_up_to(V.MASTERY_RANK) <= V.points_for_level(20), "Maîtrise accessible avant la fin de la démo")

	print("Choix de la voie principale :")
	var d: Dictionary = _save(pm, "Tank", 3)
	check(V.choose_block(d, "Tank", "rempart") != "", "verrouillé avant le niveau 4")
	check(V.raise_block(d, "Tank", "rempart") != "", "pas de rang avant le niveau 4")
	pm.roster_entry(d, "Tank")["level"] = 30
	check(V.pending(d, "Tank") > 0, "pastille « à faire » tant que la voie n'est pas choisie")
	check(V.raise_block(d, "Tank", "rempart") != "", "pas de rang sans voie principale")
	var st0: Dictionary = pm.member_stats(d, {"classe": "Tank", "equipment": {}})
	check(pm.choose_voie(d, "Tank", "rempart") == "", "choix de Rempart (gratuit)")
	check(V.main(d, "Tank") == "rempart", "Rempart est la voie principale")
	check(CR.affinity("Tank", "wisdom", "rempart") == "B" and CR.affinity("Tank", "wisdom") == "C", "Rempart : la Sagesse passe en affinité B")
	check(CR.point_cost("Tank", "force", 0, "briseur") == 1 and CR.point_cost("Tank", "force", 0, "rempart") == 3, "coût de la Force selon la voie")

	print("Rendements des caractéristiques :")
	var e: Dictionary = pm.roster_entry(d, "Tank")
	e["invested"] = {"defense": 20, "force": 20}
	var s_rem: Dictionary = pm.member_stats(d, {"classe": "Tank", "equipment": {}})
	var row: Dictionary = pm.class_row("Tank", 30)
	check(int(s_rem["defense"]) == int(row["defense"]) + 25, "Rempart : 20 points de Défense valent 25")
	check(int(s_rem["force"]) == int(row["force"]) + 15, "Rempart : 20 points de Force n'en valent que 15")
	check(int(st0["force"]) == int(row["force"]), "sans voie, rendement ×1")

	print("Rangs et conversions :")
	check(V.hero_mastery_label(d, "Tank") == "Vagabond", "rang initial Vagabond")
	var free0: int = V.points_free(d, "Tank")
	check(free0 == V.points_for_level(30), "aucun point dépensé au départ")
	for i: int in range(4):
		check(V.raise(d, "Tank", "rempart"), "Rempart rang %d acheté" % (i + 1))
		if i == 0:
			check(V.hero_mastery_label(d, "Tank") == "Adepte", "premier rang : Adepte")
	check(V.hero_mastery_label(d, "Tank") == "Maître", "Maîtrise acquise au rang 4")
	check(V.points_free(d, "Tank") == free0 - 8, "8 points pour atteindre la Maîtrise")
	var s_m: Dictionary = pm.member_stats(d, {"classe": "Tank", "equipment": {}})
	var def_m: int = int(s_m["defense"])
	check(int(s_m["force"]) >= int(s_rem["force"]) + roundi(float(def_m) * 0.15) - 1, "Maîtrise : 15 % de la Défense s'ajoute à la Force")
	check(int((s_m.get("voie_conv", {}) as Dictionary).get("force", 0)) > 0, "conversion exposée pour la fiche")

	print("Voie secondaire et Apogée :")
	var d2: Dictionary = _save(pm, "Mage", 100)
	pm.choose_voie(d2, "Mage", "pyro")
	var guard: int = 0
	while V.raise(d2, "Mage", "givre") and guard < 20:
		guard += 1
	check(V.rank(d2, "Mage", "givre") == V.SECONDARY_MAX_RANK, "voie secondaire plafonnée au rang 6")
	check(V.raise_block(d2, "Mage", "givre").contains("Apogée"), "Apogée refusée hors voie principale")
	while V.raise(d2, "Mage", "pyro") and guard < 40:
		guard += 1
	check(V.rank(d2, "Mage", "pyro") == 7, "Apogée de la voie principale")
	check(V.points_free(d2, "Mage") == 49 - 30 - 18, "il reste 1 point au niveau 100 (49 − 30 − 18)")
	var s_pa: Dictionary = pm.member_stats(d2, {"classe": "Mage", "equipment": {}})
	var s_nopa: Dictionary = pm.member_stats(_save(pm, "Mage", 100), {"classe": "Mage", "equipment": {}})
	check(int(s_pa["pa"]) == int(s_nopa["pa"]) + 1, "Apogée du Pyromancien : +1 PA")

	print("Changement de voie :")
	check(V.change_cost(d2, "Mage") == 0, "premier changement gratuit")
	var g0: int = int(d2["gold"])
	check(pm.choose_voie(d2, "Mage", "givre") == "", "passage en Cryomancien")
	check(int(d2["gold"]) == g0, "aucun or dépensé")
	check(V.rank(d2, "Mage", "pyro") == V.SECONDARY_MAX_RANK, "l'ancienne Apogée est rendue")
	check(V.change_cost(d2, "Mage") == V.CHANGE_GOLD_PER_LEVEL * 100, "changements suivants payants")
	d2["gold"] = 10
	check(V.choose_block(d2, "Mage", "pyro") != "", "refusé sans assez d'or")
	V.reset(d2, "Mage")
	check(V.hero_mastery_label(d2, "Mage") == "Maître", "titre acquis conservé après reset")
	check(V.points_spent(d2, "Mage") == 0 and V.main(d2, "Mage") == "givre", "remise à zéro gratuite, voie gardée")

	print("Répartition automatique :")
	var d3: Dictionary = _save(pm, "Tank", 40)
	var e3: Dictionary = pm.roster_entry(d3, "Tank")
	e3["auto"] = true
	pm.choose_voie(d3, "Tank", "briseur")
	check(int(e3["invested"].get("force", 0)) > int(e3["invested"].get("defense", 0)), "Briseur en auto : la Force passe devant la Défense")
	check(V.auto_spend(d3, "Tank") > 0 and V.rank(d3, "Tank", "briseur") > 0, "rangs dépensés automatiquement")

	print("Variantes de sorts :")
	var d4: Dictionary = _save(pm, "Tank", 30)
	pm.choose_voie(d4, "Tank", "rempart")
	V.raise(d4, "Tank", "rempart")
	V.raise(d4, "Tank", "rempart")
	var spells: Array = [{"name": "Coup de bouclier", "range": 1, "cost_pa": 1}, {"name": "Charge", "range": 3, "cost_pa": 2}]
	V.apply_spell_mods(d4, "Tank", spells)
	check(is_equal_approx(float(spells[0].get("mult", 1.0)), 1.25) and int(spells[0]["range"]) == 2, "Coup de bouclier : +25 % et +1 portée")
	check(not spells[1].has("mult"), "les autres sorts ne bougent pas")

	print("XP et rapport :")
	var d5: Dictionary = _save(pm, "Tank", 3)
	var rep: Dictionary = pm.award_xp(d5, 999999, 1.0, 0)
	var rt: Dictionary = rep.get("Tank", {})
	check(rt.has("voie_points"), "le rapport d'XP compte les points de voie")

	print("Fiche Personnages :")
	var d6: Dictionary = _save(pm, "Tank", 30)
	pm.write_save(5, d6)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(d6, 5, "Tank")
	ui._tab = "talents"
	ui._talent_view = "voies"
	ui.refresh()
	await process_frame
	await process_frame
	check(ui.find_child("VoiesColumns", true, false) != null, "deux colonnes de voies")
	var choose: Button = ui.find_child("VoieChoose_briseur", true, false)
	check(choose != null and not choose.disabled, "bouton CHOISIR actif")
	choose.pressed.emit()
	await process_frame
	await process_frame
	check(V.main(d6, "Tank") == "briseur", "voie choisie depuis la fiche")
	var up: Button = ui.find_child("VoieRaise_briseur", true, false)
	check(up != null and not up.disabled, "bouton + du rang suivant")
	up.pressed.emit()
	await process_frame
	await process_frame
	check(V.rank(d6, "Tank", "briseur") == 1, "rang acheté depuis la fiche")
	var cols: Control = ui.find_child("VoiesColumns", true, false)
	var content_h: float = cols.get_global_rect().end.y
	check(content_h <= ui.get_viewport().get_visible_rect().size.y + 1.0, "les voies tiennent à l'écran sans défiler (bas %.0f)" % content_h)
	ui._tab = "stats"
	ui.refresh()
	await process_frame
	check(ui.find_child("VoieStatLine", true, false) != null, "ligne de voie dans CARACTÉRISTIQUES")
	ui._tab = "talents"
	ui._talent_view = "tronc"
	ui.refresh()
	await process_frame
	check(ui.find_child("TalentTreeView", true, false) != null, "arbre de talents communs toujours là")
	pm.delete_save(5)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
