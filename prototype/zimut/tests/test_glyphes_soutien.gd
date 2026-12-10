extends SceneTree
## V488-V490 : glyphes de soutien (régénération, purge, PM, résistance), glyphes de dégâts et de
## debuff de défense, sorts revus pour supprimer les doublons, et glyphes chez les monstres.
##
## Lancement : godot --headless --path . -s tests/test_glyphes_soutien.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell(list: Array, wanted: String) -> Dictionary:
	for s: Dictionary in list:
		if String(s.get("name", "")) == wanted:
			return s
	return {}


func _park(gm: Node, keep: Array) -> void:
	var spots: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(0, 3), Vector2i(0, 6), Vector2i(0, 9),
		Vector2i(9, 0), Vector2i(9, 3), Vector2i(9, 6), Vector2i(9, 9),
	]
	var i: int = 0
	for e: Dictionary in gm.all_entities():
		if keep.has(e) or not gm.is_alive(e):
			continue
		gm._teleport_entity(e, spots[i % spots.size()])
		i += 1


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données chargées")

	# 1. Données : les trois glyphes de soutien existent, avec leur icône.
	var sorts: String = FileAccess.get_file_as_string("res://data/sorts.txt")
	for nm: String in ["Cercle de sève", "Cercle d'élan", "Glyphe de ralliement"]:
		check(sorts.contains("," + nm + ","), "sort déclaré : " + nm)
		check(FileAccess.file_exists("res://assets/icons/spells/%s.svg" % SpellIcons.icon_id(nm)), "icône présente : " + nm)

	# 2. Analyse par le vrai parseur.
	var seve: Dictionary = Combat.parse(_spell(gm._build_spells("Heal", 100), "Cercle de sève"))
	check(String(seve["kind"]) == "glyph", "Cercle de sève : glyphe de zone")
	check(bool((seve["glyph_allies"] as Dictionary)["cure"]), "Cercle de sève : purifie les alliés")
	var seve_buffs: Array = (seve["glyph_allies"] as Dictionary)["buffs"]
	check(seve_buffs.size() == 1 and String(seve_buffs[0]["id"]) == "regen", "Cercle de sève : régénération")
	check(int(seve_buffs[0]["value"]) == 14 and int(seve_buffs[0]["turns"]) == 2, "… 14 PV par tour sur 2 tours")
	var elan: Dictionary = Combat.parse(_spell(gm._build_spells("Invocateur", 100), "Cercle d'élan"))
	var elan_buffs: Array = (elan["glyph_allies"] as Dictionary)["buffs"]
	check(elan_buffs.size() == 1 and String(elan_buffs[0]["id"]) == "pm_up" and int(elan_buffs[0]["value"]) == 2,
		"Cercle d'élan : +2 PM aux alliés")
	var ral: Dictionary = Combat.parse(_spell(gm._build_spells("Tank", 100), "Glyphe de ralliement"))
	var ral_buffs: Array = (ral["glyph_allies"] as Dictionary)["buffs"]
	check(ral_buffs.size() == 2, "Glyphe de ralliement : deux bonus alliés")
	var ral_ids: Array[String] = []
	for b: Dictionary in ral_buffs:
		ral_ids.append(String(b["id"]))
	check(ral_ids.has("def_up") and ral_ids.has("mres_up"), "Glyphe de ralliement : défense et résistance")
	var gres: Dictionary = Combat.parse(_spell(gm._build_spells("Géomancien", 100), "Glyphe de grès"))
	check(String((gres["glyph_allies"] as Dictionary)["buffs"][0]["id"]) == "mres_up",
		"Glyphe de grès : résistance (plus de doublon avec Rune de pierre)")
	var sis: Dictionary = Combat.parse(_spell(gm._build_spells("Géomancien", 100), "Glyphe sismique"))
	check(String((sis["glyph_foes"] as Dictionary)["debuffs"][0]["id"]) == "def_down",
		"Glyphe sismique : Défense − sur les ennemis")

	# 3. Terrain de test.
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Heal"}, {"classe": "Mage"}, {"classe": "Tank"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	gm.terrain = {}
	gm.glyphs.clear()
	gm._refresh_board_markers()
	var by_class: Dictionary = {}
	for h: Dictionary in gm.entities_of_team("player"):
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var heal: Dictionary = by_class.get("Heal", {})
	var tank: Dictionary = by_class.get("Tank", {})
	var mage: Dictionary = by_class.get("Mage", {})
	check(not heal.is_empty() and not tank.is_empty(), "équipe de test prête (Heal, Tank, Mage)")
	if heal.is_empty() or tank.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return

	# 4. Glyphe de soutien joué : purge + régénération sur l'allié présent dans la zone.
	var foe: Dictionary = gm.enemies[0]
	_park(gm, [heal, mage, foe])
	gm._teleport_entity(heal, Vector2i(4, 5))
	gm._teleport_entity(mage, Vector2i(5, 5))
	gm._teleport_entity(foe, Vector2i(9, 9))
	Combat.add_status(mage, "poison", 3, 12.0)
	mage["current_pv"] = int(mage["max_pv"]) - 60
	heal["current_pa"] = 9
	heal["casts"] = {}
	gm.active_entity = heal
	check(gm.cast_spell(heal, _spell(gm._build_spells("Heal", 100), "Cercle de sève"), Vector2i(5, 5)),
		"le soigneur trace le cercle de sève")
	check(not Combat.has_status(mage, "poison"), "l'allié dans le cercle est purifié")
	check(Combat.has_status(mage, "regen"), "l'allié dans le cercle régénère")
	var pv_regen: int = int(mage["current_pv"])
	gm.turn_count += 1
	gm._glyph_tick(mage)
	check(Combat.has_status(mage, "regen") and int(mage["current_pv"]) >= pv_regen,
		"la régénération est entretenue tant qu'on reste dans le cercle")

	# 5. « Défense − » entame bien la défense dans le calcul des dégâts.
	tank["statuses"] = []
	tank["facing"] = Vector2i.ZERO
	var avant: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	Combat.add_status(tank, "def_down", 2, 40.0)
	var apres: int = int(Combat.calc_damage(foe, tank, 100.0, "phys", 0.0, false, true)["dmg"])
	check(apres > avant, "Défense − : la cible encaisse plus (%d > %d)" % [apres, avant])
	tank["statuses"] = []

	# 6. Les monstres tracent aussi des glyphes.
	var mort: Dictionary = _spell(Combat.enemy_spells("Squelette", 40), "Cercle de mort")
	check(not mort.is_empty(), "un squelette connaît le cercle de mort")
	check(String(Combat.parse(mort)["kind"]) == "glyph", "… qui est bien un glyphe")
	check((Combat.parse(mort)["glyph_foes"] as Dictionary)["debuffs"].size() == 1,
		"… et fragilise les héros (Défense −)")
	var venin: Dictionary = _spell(Combat.enemy_spells("Gobelin", 40), "Totem de venin")
	check(not venin.is_empty() and (Combat.parse(venin)["glyph_foes"] as Dictionary)["dots"].size() == 1,
		"les gobelins empoisonnent le sol (Totem de venin)")
	gm.glyphs.clear()
	_park(gm, [tank, foe])
	gm._teleport_entity(foe, Vector2i(6, 5))
	gm._teleport_entity(tank, Vector2i(5, 6))
	tank["current_pv"] = int(tank["max_pv"])
	foe["current_pa"] = 9
	foe["casts"] = {}
	var pv_avant: int = int(tank["current_pv"])
	check(gm.cast_spell(foe, mort, Vector2i(5, 6)), "le squelette trace son cercle de mort sur le héros")
	check(gm.glyphs.size() == 1, "le glyphe ennemi est posé")
	check(int(tank["current_pv"]) < pv_avant, "le héros dans le cercle encaisse les dégâts")
	check(Combat.has_status(tank, "def_down"), "… et sa défense est entamée")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
