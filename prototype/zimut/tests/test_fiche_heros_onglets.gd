extends SceneTree
## Vue HÉROS : sous-onglets Caractéristiques / Sorts / Talents (−, +, réinitialiser) et liste des builds.
## Lancement : godot --headless --path . -s tests/test_fiche_heros_onglets.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _frames() -> void:
	await process_frame
	await process_frame
func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Onglets")
	pm.rebuild_team(d, ["Tank", "Mage", "Heal"])
	var e: Dictionary = pm.roster_entry(d, "Tank")
	e["level"] = 30
	e["talents"] = {"unlocked": {}, "points": 4}
	Builds.on_level_up(d, "Tank", 1, 30)
	Builds.create_build(d, "Tank")
	pm.write_save(4, d)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(d, 4, "Tank")
	await _frames()
	check(ui._tab == "hero", "vue HÉROS par défaut")
	for sid: String in ["stats", "spells", "talents"]:
		check(ui.find_child("HeroSide_" + sid, true, false) != null, "sous-onglet " + sid)
	check(ui.find_child("HeroStatList", true, false) != null, "caractéristiques affichées par défaut")
	# Builds
	check(ui.find_child("OvBuild_-1", true, false) != null and ui.find_child("OvBuild_0", true, false) != null, "builds listés (libre + build 1)")
	(ui.find_child("OvBuild_0", true, false) as Button).pressed.emit()
	await _frames()
	check(Builds.active_index(d, "Tank") == 0, "build 1 activé depuis la vue HÉROS")
	# Sorts
	(ui.find_child("HeroSide_spells", true, false) as Button).pressed.emit()
	await _frames()
	check(ui.find_child("HeroSpellList", true, false) != null, "liste des sorts")
	pm.reset_spells(d, "Tank")
	ui.refresh()
	await _frames()
	var sname: String = Builds.unlocked_spell_names(d, "Tank")[0]
	var plus: Button = ui.find_child("HeroSpellPlus_" + sname, true, false)
	check(plus != null and not plus.disabled, "+ du sort actif")
	plus.pressed.emit()
	await _frames()
	check(pm.spell_level(d, "Tank", sname) == 2, "sort monté au niveau 2")
	(ui.find_child("HeroSpellMinus_" + sname, true, false) as Button).pressed.emit()
	await _frames()
	check(pm.spell_level(d, "Tank", sname) == 1, "sort redescendu")
	plus = ui.find_child("HeroSpellPlus_" + sname, true, false)
	plus.pressed.emit()
	await _frames()
	(ui.find_child("HeroSpellReset", true, false) as Button).pressed.emit()
	await _frames()
	check(pm.spell_points_spent(d, "Tank") == 0, "sorts réinitialisés")
	# Talents
	(ui.find_child("HeroSide_talents", true, false) as Button).pressed.emit()
	await _frames()
	e["talents"] = {"unlocked": {}, "points": 4}   # le build activé a son propre arbre (vide)
	ui.refresh()
	await _frames()
	var p0: int = TalentTree.points(d, "Tank")
	(ui.find_child("HeroTalentPlus_off_veteran", true, false) as Button).pressed.emit()
	await _frames()
	check(TalentTree.is_unlocked(d, "Tank", "off_veteran"), "talent débloqué")
	(ui.find_child("HeroTalentPlus_off_critique", true, false) as Button).pressed.emit()
	await _frames()
	var mv: Button = ui.find_child("HeroTalentMinus_off_veteran", true, false)
	check(mv.disabled, "parent non retirable tant qu'un enfant est acquis")
	(ui.find_child("HeroTalentMinus_off_critique", true, false) as Button).pressed.emit()
	await _frames()
	check(not TalentTree.is_unlocked(d, "Tank", "off_critique"), "talent rendu")
	(ui.find_child("HeroTalentReset", true, false) as Button).pressed.emit()
	await _frames()
	check(TalentTree.unlocked_count(d, "Tank") == 0 and TalentTree.points(d, "Tank") == p0, "talents réinitialisés, points rendus")
	# Fenêtre de choix des sorts
	ui._open_spell_picker()
	await _frames()
	check(ui.find_child("PickClose", true, false) != null or root.find_child("PickClose", true, false) != null, "grande croix du choix des sorts")
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
