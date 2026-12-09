extends SceneTree
## test_equipes_styles.gd — Équipes enregistrées + bonus de style (déc. 2026).
##  • une équipe enregistrée retient le build de chaque héros ; la recharger restaure sorts et style ;
##  • deux équipes des mêmes héros peuvent avoir des builds différents ;
##  • un build cohérent (≥ COHERENCE_MIN sorts du style) reçoit le bonus, visible dans member_stats ;
##  • l'écran d'équipe propose le bouton ÉQUIPES.
## Lancement : godot --headless --path . -s tests/test_equipes_styles.gd

const CR = preload("res://scripts/ClassRules.gd")

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _save(pm: Node, level: int) -> Dictionary:
	var d: Dictionary = pm.new_game(5, "Equipes")
	pm.rebuild_team(d, ["Tank", "Heal", "Mage"])
	d["heroes_unlocked"] = pm.class_names()
	for c: String in ["Tank", "Heal", "Mage"]:
		var e: Dictionary = pm.roster_entry(d, c)
		e["level"] = level
		e["xp"] = pm.xp_for_level(level)
		e["auto"] = false
	return d


func _style_build(pm: Node, d: Dictionary, classe: String, sid: String) -> void:
	var rows: Array = pm.spells_of(classe)
	Builds.set_active_spells(d, classe, Styles.suggest(classe, sid, Builds.unlocked_spell_names(d, classe), rows, Builds.MAX_ACTIVE_SPELLS))
	pm.roster_entry(d, classe)["play_style"] = sid


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = _save(pm, 50)
	var heroes: Array = ["Tank", "Heal", "Mage"]
	var styles_t: Array = Styles.list("Tank")
	var styles_m: Array = Styles.list("Mage")
	var sA: String = String(styles_t[0]["id"])
	var sB: String = String(styles_t[1]["id"])

	print("=== Équipes enregistrées")
	check(TeamPresets.list(d).size() == TeamPresets.MAX_PRESETS, "%d emplacements" % TeamPresets.MAX_PRESETS)
	check(TeamPresets.is_empty_slot(d, 0), "emplacement vide au départ")
	_style_build(pm, d, "Tank", sA)
	_style_build(pm, d, "Mage", String(styles_m[0]["id"]))
	check(TeamPresets.save_slot(d, 0, heroes, "Équipe A"), "enregistre l'équipe A")
	var spells_a: Array = Builds.active_spells(d, "Tank").duplicate()
	var idx_a: int = Builds.active_index(d, "Tank")
	check(idx_a >= 0, "le Tank a un build actif après l'enregistrement")
	# Équipe B : mêmes héros, autre build du Tank
	var idx_b: int = Builds.create_build(d, "Tank", "B")
	Builds.activate(d, "Tank", idx_b, idx_a)
	_style_build(pm, d, "Tank", sB)
	check(TeamPresets.save_slot(d, 1, heroes, "Équipe B"), "enregistre l'équipe B")
	var spells_b: Array = Builds.active_spells(d, "Tank").duplicate()
	var common: int = 0
	for n: Variant in spells_b:
		if spells_a.has(n):
			common += 1
	check(common < spells_a.size(), "les deux équipes ont des sorts différents pour le Tank (%d communs)" % common)
	var back: Array = TeamPresets.load_slot(d, 0)
	check(back == heroes, "recharger A rend ses héros")
	check(Builds.active_index(d, "Tank") == idx_a, "recharger A réactive le build A du Tank")
	check(Builds.active_spells(d, "Tank") == spells_a, "recharger A restaure ses sorts")
	check(String(pm.roster_entry(d, "Tank").get("play_style", "")) == sA, "recharger A restaure son style")
	TeamPresets.load_slot(d, 1)
	check(Builds.active_spells(d, "Tank") == spells_b, "recharger B restaure ses sorts")
	check(String(pm.roster_entry(d, "Tank").get("play_style", "")) == sB, "recharger B restaure son style")
	check(TeamPresets.summary(d, 0).contains("Équipe A") or TeamPresets.summary(d, 0) != "", "résumé lisible : %s" % TeamPresets.summary(d, 0))
	TeamPresets.rename(d, 0, "Défense")
	check(String(TeamPresets.get_preset(d, 0)["name"]) == "Défense", "renommer")
	TeamPresets.clear(d, 1)
	check(TeamPresets.is_empty_slot(d, 1), "effacer un emplacement")
	check(Builds.build_count(d, "Tank") >= 2, "effacer ne supprime pas les builds du héros")

	print("=== Bonus de style")
	for classe: String in pm.class_names():
		var dd: Dictionary = _save(pm, 60)
		if not pm.roster_entry(dd, classe).has("level"):
			pm.rebuild_team(dd, [classe])
		pm.roster_entry(dd, classe)["level"] = 60
		pm.roster_entry(dd, classe)["xp"] = pm.xp_for_level(60)
		for st: Dictionary in Styles.list(classe):
			_style_build(pm, dd, classe, String(st["id"]))
			var coh: Dictionary = Styles.coherence(dd, classe)
			check(bool(coh.get("active", false)), "%s / %s : build proposé cohérent (%d/%d)" % [classe, st["name"], int(coh.get("core", 0)), Styles.COHERENCE_MIN])
			check(not (coh.get("bonus", {}) as Dictionary).is_empty(), "%s / %s : bonus défini (%s)" % [classe, st["name"], Styles.bonus_text(coh.get("bonus", {}))])
	# Effet dans member_stats : build cohérent vs build mélangé
	var d3: Dictionary = _save(pm, 60)
	var prot: String = ""
	for st2: Dictionary in styles_t:
		if Styles.primary_tag(st2) in ["protection", "controle"]:
			prot = String(st2["id"])
			break
	if prot != "":
		_style_build(pm, d3, "Tank", prot)
		var on: Dictionary = pm.member_stats(d3, {"classe": "Tank", "equipment": {}})
		var keep: Array = Builds.active_spells(d3, "Tank").duplicate()
		Builds.set_active_spells(d3, "Tank", keep.slice(0, 2))
		var off: Dictionary = pm.member_stats(d3, {"classe": "Tank", "equipment": {}})
		check(not bool(Styles.coherence(d3, "Tank")["active"]), "2 sorts seulement : pas de bonus")
		check(float(on.get("talent_def_pct", 0)) > float(off.get("talent_def_pct", 0)), "build cohérent : défense plus haute (%.2f > %.2f)" % [float(on.get("talent_def_pct", 0)), float(off.get("talent_def_pct", 0))])

	print("=== Écran d'équipe")
	root.size = Vector2i(1920, 1080)   # écran de téléphone (bandes noires comprises)
	await process_frame
	var gm: Node = root.get_node("GameManager")
	gm.set("active_save", d)
	gm.set("active_slot", 0)
	var ui: Node = load("res://scripts/TeamSelectionUI.gd").new()
	root.add_child(ui)
	await process_frame
	var btn: Node = ui.find_child("PresetsButton", true, false)
	check(btn != null, "bouton ÉQUIPES présent")
	if btn != null:
		ui.call("_open_presets")
		await process_frame
		check(ui.find_child("PresetsDialog", true, false) != null, "la fenêtre des équipes s'ouvre")
		check(ui.find_child("PresetLoad_0", true, false) != null, "ligne de chargement de l'emplacement 1")
		await process_frame
		var vp := Rect2(Vector2.ZERO, Vector2(root.size))
		var pan: Control = ui.find_child("PresetsPanel", true, false)
		check(pan != null, "panneau des équipes")
		if pan != null:
			var r: Rect2 = pan.get_global_rect()
			check(vp.encloses(r.grow(-1.0)), "la fenêtre tient dans l'écran (%s dans %s)" % [r, vp])
		for i: int in TeamPresets.MAX_PRESETS:
			var lb: Control = ui.find_child("PresetLoad_%d" % i, true, false)
			check(lb != null and vp.encloses(lb.get_global_rect()), "bouton CHARGER %d visible à l'écran" % (i + 1))
	ui.queue_free()
	gm.set("active_save", {})
	gm.set("active_slot", -1)

	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
