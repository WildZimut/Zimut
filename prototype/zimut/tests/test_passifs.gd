extends SceneTree
## test_passifs.gd — Sorts passifs communs (déc. 2026) : emplacements (niv. 10/15/20), builds,
## et effet en combat de chacun des 20 passifs.
## Lancement : godot --headless --path . -s tests/test_passifs.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _ent(x: int, y: int, team: String, passives: Array = []) -> Dictionary:
	var ps: Dictionary = {}
	for id: Variant in passives:
		ps[String(id)] = true
	return {"uid": randi(), "x": x, "y": y, "team": team, "force": 40, "intelligence": 40, "agility": 0, "wisdom": 0,
		"defense": 0, "current_pv": 200, "max_pv": 200, "current_pa": 6, "current_pm": 3, "max_pa": 6, "max_pm": 3,
		"statuses": [], "fx": {}, "passives": ps, "facing": Vector2i.ZERO, "name": team}


func _dmg(att: Dictionary, tgt: Dictionary, crit: bool = false) -> int:
	return int(Combat.calc_damage(att, tgt, 100.0, "phys", 0.0, crit, true)["dmg"])


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	print("=== Données et emplacements")
	check(Passives.LIST.size() == 20, "20 passifs")
	var names: Dictionary = {}
	for row: Array in Passives.LIST:
		names[String(row[0])] = true
		check(Passives.CATEGORIES.has(String(row[3])), "%s : catégorie connue" % row[1])
	check(names.size() == 20, "identifiants uniques")
	for tag: String in Passives.ADVICE.keys():
		for id: Variant in Passives.ADVICE[tag]:
			check(names.has(String(id)), "conseil %s → %s existe" % [tag, id])
	check(Passives.slots_for_level(9) == 0 and Passives.slots_for_level(10) == 1 and Passives.slots_for_level(15) == 2 and Passives.slots_for_level(20) == 3, "emplacements aux niveaux 10, 15, 20")
	var d: Dictionary = pm.new_game(5, "Passifs")
	pm.rebuild_team(d, ["Chasseur", "Tank", "Heal"])
	d["heroes_unlocked"] = pm.class_names()
	var e: Dictionary = pm.roster_entry(d, "Chasseur")
	e["level"] = 12
	check(Passives.set_slot(d, "Chasseur", 0, "sniper") == "", "niv. 12 : 1er emplacement utilisable")
	check(Passives.set_slot(d, "Chasseur", 1, "achevement") != "", "niv. 12 : 2e emplacement fermé")
	e["level"] = 20
	check(Passives.set_slot(d, "Chasseur", 1, "achevement") == "" and Passives.set_slot(d, "Chasseur", 2, "ferveur") == "", "niv. 20 : 3 emplacements")
	Passives.set_slot(d, "Chasseur", 2, "sniper")
	check(Array(Passives.slots(d, "Chasseur")) == ["", "achevement", "sniper"], "un passif ne peut être qu'une fois (déplacé)")
	e["level"] = 16
	check(Array(Passives.equipped(d, "Chasseur")) == ["achevement"], "niveau trop bas : le 3e emplacement est ignoré")
	e["level"] = 20
	# Builds : chaque build garde ses passifs
	var b0: int = Builds.create_build(d, "Chasseur", "A")
	Builds.activate(d, "Chasseur", b0, -1)
	Passives.set_slot(d, "Chasseur", 0, "ouverture")
	var b1: int = Builds.create_build(d, "Chasseur", "B")
	Builds.activate(d, "Chasseur", b1, b0)
	Passives.set_slot(d, "Chasseur", 0, "bagarreur")
	Passives.set_slot(d, "Chasseur", 1, "vampirisme")
	Passives.set_slot(d, "Chasseur", 2, "epines")
	Builds.activate(d, "Chasseur", b0, b1)
	check(Passives.slots(d, "Chasseur")[0] == "ouverture", "build A : ses passifs reviennent")
	Builds.activate(d, "Chasseur", b1, b0)
	check(Array(Passives.slots(d, "Chasseur")) == ["bagarreur", "vampirisme", "epines"], "build B : ses passifs reviennent")
	Passives.apply_suggestion(d, "Chasseur")
	check(Passives.equipped(d, "Chasseur").size() == 3, "CONSEILLÉS remplit les 3 emplacements")

	print("=== Dégâts infligés (attaquant)")
	var plain: Dictionary = _ent(0, 0, "player")
	var tgt: Dictionary = _ent(1, 0, "enemy")
	var base_d: int = _dmg(plain, tgt)
	check(_dmg(_ent(0, 0, "player", ["ouverture"]), tgt) > base_d, "Ouverture : bonus sur cible à PV pleins")
	tgt["current_pv"] = 150
	check(_dmg(_ent(0, 0, "player", ["ouverture"]), tgt) == _dmg(plain, tgt), "Ouverture : rien si la cible est entamée")
	tgt["current_pv"] = 40
	check(_dmg(_ent(0, 0, "player", ["achevement"]), tgt) > _dmg(plain, tgt), "Achèvement : bonus sous 30 % PV")
	tgt["current_pv"] = 200
	check(_dmg(_ent(0, 0, "player", ["opportuniste"]), tgt) == _dmg(plain, tgt), "Opportuniste : rien sans contrôle")
	Combat.add_status(tgt, "slow", 2, 1.0)
	check(_dmg(_ent(0, 0, "player", ["opportuniste"]), tgt) > _dmg(plain, tgt), "Opportuniste : bonus sur cible ralentie")
	tgt["statuses"] = []
	check(_dmg(_ent(0, 0, "player", ["bagarreur"]), tgt) > base_d, "Bagarreur : bonus au contact")
	var far: Dictionary = _ent(6, 0, "enemy")
	check(_dmg(_ent(0, 0, "player", ["bagarreur"]), far) == _dmg(plain, far), "Bagarreur : rien à distance")
	check(_dmg(_ent(0, 0, "player", ["sniper"]), far) > _dmg(plain, far), "Sniper : bonus à 6 cases")
	check(_dmg(_ent(0, 0, "player", ["sniper"]), _ent(3, 0, "enemy")) == _dmg(plain, _ent(3, 0, "enemy")), "Sniper : rien à 3 cases")
	var conc: Dictionary = _ent(0, 0, "player", ["concentration"])
	conc["_concentre"] = true
	check(_dmg(conc, tgt) > base_d, "Concentration : bonus quand elle est active")

	print("=== Dégâts subis (cible)")
	var t2: Dictionary = _ent(1, 0, "enemy", ["dernier_rempart"])
	check(_dmg(plain, t2) == base_d, "Dernier rempart : rien PV hauts")
	t2["current_pv"] = 50
	var low_plain: Dictionary = _ent(1, 0, "enemy")
	low_plain["current_pv"] = 50
	check(_dmg(plain, t2) < _dmg(plain, low_plain), "Dernier rempart : moins de dégâts sous 35 %")
	var t3: Dictionary = _ent(1, 0, "enemy", ["garde"])
	t3["_garde"] = true
	check(_dmg(plain, t3) < base_d, "Garde : moins de dégâts quand elle est active")
	var t4: Dictionary = _ent(1, 0, "enemy")
	t4["_protege"] = true
	check(_dmg(plain, t4) < base_d, "Protecteur (allié au contact) : moins de dégâts")
	var crit_plain: int = _dmg(plain, _ent(1, 0, "enemy"), true)
	var sf: int = _dmg(plain, _ent(1, 0, "enemy", ["sang_froid"]), true)
	check(sf < crit_plain and sf <= base_d, "Sang-froid : un critique ne fait pas plus que des dégâts normaux (%d, critique %d, normal %d)" % [sf, crit_plain, base_d])

	print("=== En combat (GameManager)")
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Tank"}, {"classe": "Heal"}])
	gm.init_grid()
	gm.init_entities()
	var h: Dictionary = gm.players[0]
	var foe: Dictionary = gm.enemies[0]
	h["passives"] = {"venin_tenace": true, "benediction_durable": true, "main_secourable": true, "ferveur": true, "vampirisme": true}
	gm._apply_status(h, foe, "poison", 2, 10.0)
	check(_turns(foe, "poison") == 3, "Venin tenace : poison 3 tours au lieu de 2")
	var ally: Dictionary = gm.players[1]
	gm._apply_status(h, ally, "def_up", 2, 20.0)
	check(_turns(ally, "def_up") == 3, "Bénédiction durable : bonus sur allié +1 tour")
	gm._apply_status(h, h, "dmg_up", 2, 20.0)
	check(_turns(h, "dmg_up") == 2, "Bénédiction durable : pas sur soi-même")
	ally["passives"] = {"esprit_clair": true}
	gm._apply_status({}, ally, "weaken", 2, 20.0)
	check(_turns(ally, "weaken") == 1, "Esprit clair : altération −1 tour")
	var p_heal: Dictionary = {"heal": 50, "heal_pct": 0}
	ally["current_pv"] = int(ally["max_pv"])
	var full: int = gm._heal_amount(h, p_heal, ally)
	ally["current_pv"] = int(float(ally["max_pv"]) * 0.2)
	check(gm._heal_amount(h, p_heal, ally) > full, "Main secourable : soin plus fort sous 40 % PV")
	# Ferveur
	gm.active_entity = h
	h["current_pa"] = 2
	h["_ferveur_used"] = false
	gm._apply_damage(h, foe, 99999, "phys", false, false, true)
	check(int(h["current_pa"]) == 3, "Ferveur : +1 PA en vainquant un ennemi")
	var foe2: Dictionary = gm.enemies[1] if gm.enemies.size() > 1 else {}
	if not foe2.is_empty():
		gm._apply_damage(h, foe2, 99999, "phys", false, false, true)
		check(int(h["current_pa"]) == 3, "Ferveur : une seule fois par tour")
	gm.active_entity = {}
	# Vampirisme / Épines
	h["current_pv"] = 50
	var alive_foe: Dictionary = {}
	for f: Dictionary in gm.enemies:
		if gm.is_alive(f):
			alive_foe = f
	if not alive_foe.is_empty():
		gm._passives_on_hit(h, alive_foe, 100)
		check(int(h["current_pv"]) == 58, "Vampirisme : 8 %% des dégâts rendus (%d PV)" % int(h["current_pv"]))
		alive_foe["passives"] = {"epines": true}
		var hp0: int = int(h["current_pv"])
		h["passives"] = {}
		gm.grid[int(h["y"])][int(h["x"])] = null
		var fp: Vector2i = gm.pos_of(alive_foe)
		var near := Vector2i(-1, -1)
		for dd: Vector2i in Combat.DIRS:
			var c: Vector2i = fp + dd
			if gm._in_bounds(c) and gm.entity_at(c).is_empty() and not gm.obstacles.has(c):
				near = c
				break
		h["x"] = near.x
		h["y"] = near.y
		gm.grid[near.y][near.x] = h
		gm._passives_on_hit(h, alive_foe, 100)
		check(int(h["current_pv"]) == hp0 - 15, "Épines : 15 %% renvoyés au corps à corps (%d → %d)" % [hp0, int(h["current_pv"])])
	# Œil de lynx
	var tir: Dictionary = {}
	for s: Dictionary in h["spells"]:
		if int(s["range"]) >= 3 and int(s["range"]) < 99 and String(Combat.parse(s)["target"]) != "self":
			tir = s
			break
	if not tir.is_empty():
		h["passives"] = {}
		h["current_pm"] = 3
		var n0: int = gm.spell_range_cells(h, tir).size()
		h["passives"] = {"oeil_de_lynx": true}
		var n1: int = gm.spell_range_cells(h, tir).size()
		h["current_pm"] = 0
		var n2: int = gm.spell_range_cells(h, tir).size()
		check(n1 > n0 and n2 == n0, "Œil de lynx : portée plus grande avec des PM (%d → %d), normale sans (%d)" % [n0, n1, n2])
	# Garde / Concentration en fin de tour
	h["passives"] = {"garde": true, "concentration": true}
	h["_start_pos"] = gm.pos_of(h)
	h["current_pa"] = 3
	gm._passives_end_turn(h)
	check(bool(h.get("_garde", false)), "Garde : activée sans déplacement")
	check(bool(h.get("_concentre_next", false)), "Concentration : préparée avec 3 PA non dépensés")
	h["current_pa"] = 1
	h["_concentre_next"] = false
	gm._passives_end_turn(h)
	check(not bool(h.get("_concentre_next", false)), "Concentration : rien avec 1 PA")
	# Pas cadencé (début de tour)
	h["passives"] = {"pas_cadence": true}
	h["statuses"] = []
	h["current_pv"] = int(h["max_pv"])
	gm.auto_mode = true
	gm.turn_count = 1
	gm._begin_turn(h)
	var pm1: int = int(h["current_pm"])
	gm.turn_count = 2
	gm._begin_turn(h)
	var pm2: int = int(h["current_pm"])
	check(pm1 == pm2 + 1, "Pas cadencé : +1 PM au tour 1, pas au tour 2 (%d / %d)" % [pm1, pm2])
	gm.active_entity = {}
	gm.auto_mode = false
	# Passifs de la sauvegarde portés par l'entité de combat
	gm.set("active_save", d)
	gm.set("active_slot", 5)
	Passives.set_slot(d, "Chasseur", 0, "sniper")
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Tank"}, {"classe": "Heal"}])
	gm.init_grid()
	gm.init_entities()
	var hc: Dictionary = {}
	for pl: Dictionary in gm.players:
		if String(pl.get("classe", "")) == "Chasseur":
			hc = pl
	check(Passives.has(hc, "sniper"), "le héros en combat porte les passifs de son build")

	print("=== Fiche du héros")
	pm.roster_entry(d, "Chasseur")["level"] = 15
	pm.roster_entry(d, "Chasseur")["xp"] = pm.xp_for_level(15)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(d, 5, "Chasseur")
	ui._tab = "spells"
	ui.refresh()
	await process_frame
	var bar: Node = ui.find_child("PassivesBar", true, false)
	check(bar != null, "bloc Passifs dans l'onglet SORTS")
	if bar != null:
		var s2: Button = ui.find_child("PassiveSlot_1", true, false)
		var s3: Button = ui.find_child("PassiveSlot_2", true, false)
		check(s2 != null and not s2.disabled, "niv. 15 : 2e emplacement ouvert")
		check(s3 != null and s3.disabled, "niv. 15 : 3e emplacement fermé")
		ui._open_passive_picker(0)
		await process_frame
		var pick: Node = ui.find_child("PassivePicker", true, false)
		check(pick != null and pick.find_child("Pick_garde", true, false) != null, "le choix des passifs s'ouvre (20 passifs)")
		(pick.find_child("Pick_garde", true, false) as Button).pressed.emit()
		check(Passives.slots(d, "Chasseur")[0] == "garde", "choisir un passif l'équipe")
	ui.queue_free()
	gm.set("active_save", {})
	gm.set("active_slot", -1)
	pm.delete_save(5)
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)


func _turns(e: Dictionary, id: String) -> int:
	for s: Dictionary in e.get("statuses", []):
		if String(s["id"]) == id:
			return int(s["turns"])
	return 0
