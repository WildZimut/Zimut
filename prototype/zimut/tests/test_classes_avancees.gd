extends SceneTree
## test_classes_avancees.gd — Classes avancées (déc. 2026, façon seconds métiers de Rappelz) :
## données, conditions (niveau 40 + Maîtrise), sorts exclusifs, rangs, renfort des caractéristiques,
## changement de voie / de classe avancée, builds et fiche.
## Lancement : godot --headless --path . -s tests/test_classes_avancees.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _save(pm: Node, classe: String, level: int) -> Dictionary:
	var d: Dictionary = pm.new_game(5, "Avancees")
	# Une équipe de test avancée doit aussi avoir recruté ses héros.
	var team := [classe, "Heal", "Mage"] if classe != "Heal" else [classe, "Tank", "Mage"]
	d["heroes_unlocked"] = team.duplicate()
	d["player"] = {"level": level, "xp": pm.xp_for_level(level)}
	pm.rebuild_team(d, team)
	var e: Dictionary = pm.roster_entry(d, classe)
	e["level"] = level
	e["xp"] = pm.xp_for_level(level)
	e["invested"] = {}
	e["unspent"] = ClassRules.total_points_for_level(level)
	e["auto"] = true
	pm.refit_capital(d, classe)
	d["gold"] = 100000
	return d


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	print("Données :")
	var n_adv: int = 0
	for classe: String in pm.class_names():
		var names: Dictionary = {}
		for r: Dictionary in pm.spells_of(classe):
			names[String(r["name"])] = int(r["level"])
		for vd: Dictionary in Voies.list(classe):
			var advs: Array = Voies.adv_list(classe, String(vd["id"]))
			check(advs.size() == 2, "%s/%s : 2 classes avancées" % [classe, vd["name"]])
			for ad: Dictionary in advs:
				n_adv += 1
				var sps: Array = ad["spells"]
				var ok_sp: bool = sps.size() == 3
				for k: int in sps.size():
					ok_sp = ok_sp and int(names.get(String(sps[k]), -1)) == [40, 55, 75][k]
				check(ok_sp, "%s : 3 sorts exclusifs aux niveaux 40, 55, 75" % ad["name"])
				var nodes: Array = Voies.adv_nodes(classe, String(ad["id"]))
				var cost: int = 0
				var desc_ok: bool = nodes.size() == 5
				for n: Dictionary in nodes:
					cost += int(n["cost"])
					desc_ok = desc_ok and not Voies.describe(n).is_empty()
				check(desc_ok and cost == 16, "%s : 5 rangs décrits, 16 points" % ad["name"])
				check(not Styles.def(classe, String(ad["style"])).is_empty(), "%s : style « %s » de la classe" % [ad["name"], ad["style"]])
				check(not (ad["eff"] as Dictionary).is_empty(), "%s : renforce la spécialisation" % ad["name"])
	check(n_adv == 4 * ClassRules.CLASSES.size(), "4 classes avancées par héros (%d)" % n_adv)

	print("Conditions :")
	var d: Dictionary = _save(pm, "Tank", 39)
	pm.choose_voie(d, "Tank", "rempart")
	Voies.auto_spend(d, "Tank")
	check(Voies.rank(d, "Tank", "rempart") >= Voies.MASTERY_RANK, "Rempart en Maîtrise au niveau 39")
	check(Voies.adv_block(d, "Tank", "paladin").contains("niveau"), "niveau 39 : pas encore de classe avancée")
	pm.roster_entry(d, "Tank")["level"] = 40
	check(Voies.adv_block(d, "Tank", "berserker") != "", "Berserker refusé (voie Briseur)")
	Voies.reset(d, "Tank")
	check(Voies.adv_block(d, "Tank", "paladin").contains("Maîtrise"), "sans la Maîtrise : refusé")
	for i: int in range(4):
		Voies.raise(d, "Tank", "rempart")
	var before: Dictionary = pm.member_stats(d, {"classe": "Tank", "equipment": {}})
	check(pm.choose_adv(d, "Tank", "paladin") == "", "devient Paladin (gratuit)")
	check(Voies.adv_title(d, "Tank") == "Paladin", "titre : Paladin")

	print("Sorts exclusifs :")
	check(Voies.spell_allowed(d, "Tank", "Bouclier béni") and not Voies.spell_allowed(d, "Tank", "Défi collectif"), "Bouclier béni oui, Défi collectif (Sentinelle) non")
	check(Builds.active_spells(d, "Tank").has("Bouclier béni"), "Bouclier béni rejoint les sorts actifs")
	check(not Builds.unlocked_spell_names(d, "Tank").has("Défi collectif"), "les sorts de la Sentinelle ne sont pas débloqués")

	print("Renfort et rangs :")
	check(is_equal_approx(Voies.efficiency_for(d, "Tank", "wisdom"), Voies.efficiency("Tank", "rempart", "wisdom") + 0.15), "Paladin : Sagesse +0,15 de rendement")
	var free0: int = Voies.points_free(d, "Tank")
	check(Voies.adv_raise(d, "Tank") and Voies.adv_rank(d, "Tank") == 1, "rang 1 acheté")
	check(Voies.points_free(d, "Tank") == free0 - 2, "2 points de voie")
	var mods: Dictionary = Voies.spell_mods(d, "Tank")
	Voies.adv_raise(d, "Tank")
	mods = Voies.spell_mods(d, "Tank")
	check(int((mods.get("Bouclier béni", {}) as Dictionary).get("mult", 0)) == 25, "rang 2 : Bouclier béni +25 %")
	check(not Voies.lower(d, "Tank", "rempart"), "impossible de redescendre sous la Maîtrise avec une classe avancée")
	var after: Dictionary = pm.member_stats(d, {"classe": "Tank", "equipment": {}})
	check(float(after["talent_heal_pct"]) > float(before["talent_heal_pct"]), "rang 1 : soins augmentés")

	print("Changements :")
	check(Voies.adv_change_cost(d, "Tank") == 0, "premier changement de classe avancée gratuit")
	check(pm.choose_adv(d, "Tank", "sentinelle") == "" and Voies.adv_rank(d, "Tank") == 0, "devient Sentinelle, rangs remis à 0")
	check(not Builds.active_spells(d, "Tank").has("Bouclier béni"), "les sorts du Paladin quittent le build")
	check(Voies.adv_change_cost(d, "Tank") > 0, "changements suivants payants")
	pm.choose_voie(d, "Tank", "briseur")
	check(Voies.adv(d, "Tank") == "", "changer de voie principale rend la classe avancée")

	print("Builds :")
	var d2: Dictionary = _save(pm, "Mage", 60)
	pm.choose_voie(d2, "Mage", "pyro")
	Voies.auto_spend(d2, "Mage")
	pm.choose_adv(d2, "Mage", "archimage")
	var b0: int = Builds.create_build(d2, "Mage", "Zone")
	Builds.activate(d2, "Mage", b0, -1)
	var b1: int = Builds.create_build(d2, "Mage", "Brûlures")
	Builds.activate(d2, "Mage", b1, b0)
	pm.choose_adv(d2, "Mage", "demoniste")
	Builds.activate(d2, "Mage", b0, b1)
	check(Voies.adv(d2, "Mage") == "archimage", "le build 1 retrouve l'Archimage")
	Builds.activate(d2, "Mage", b1, b0)
	check(Voies.adv(d2, "Mage") == "demoniste", "le build 2 retrouve le Démoniste")

	print("Fiche :")
	var d3: Dictionary = _save(pm, "Tank", 45)
	pm.choose_voie(d3, "Tank", "rempart")
	for j: int in range(4):
		Voies.raise(d3, "Tank", "rempart")
	pm.write_save(5, d3)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(d3, 5, "Tank")
	check(ui._classe == "Tank", "Tank recruté et sélectionné")
	await _press(ui, "MasteryTab")
	await _press(ui, "MasteryLegacyRules")
	await _press(ui, "AdvView")
	check(ui.find_child("AdvColumns", true, false) != null, "deux colonnes de classes avancées")
	var cb: Button = ui.find_child("AdvChoose_sentinelle", true, false)
	check(cb != null and not cb.disabled, "bouton DEVENIR SENTINELLE actif")
	if cb != null and not cb.disabled:
		cb.pressed.emit()
	await process_frame
	await process_frame
	check(Voies.adv(d3, "Tank") == "sentinelle", "Sentinelle choisie depuis la fiche")
	var up: Button = ui.find_child("AdvRaise", true, false)
	check(up != null and not up.disabled, "bouton + du rang 1")
	var cols: Control = ui.find_child("AdvColumns", true, false)
	check(cols != null and cols.get_global_rect().end.y <= ui.get_viewport().get_visible_rect().size.y + 1.0, "la vue tient à l'écran")
	await _press(ui, "SpellsTab")
	check(ui._tab == "spells" and ui.find_child("SpellFilters", true, false) != null, "onglet SORTS affiché")
	check(Builds.unlocked_spell_names(d3, "Tank").has("Défi collectif") and not Builds.unlocked_spell_names(d3, "Tank").has("Bouclier béni"), "sorts exclusifs de la Sentinelle")
	pm.delete_save(5)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)


func _press(ui: CanvasLayer, node_name: String) -> void:
	var button: Button = ui.find_child(node_name, true, false)
	check(button != null and not button.disabled, "navigation : " + node_name)
	if button != null and not button.disabled:
		button.pressed.emit()
	await process_frame
	await process_frame
