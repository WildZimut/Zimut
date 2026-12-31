extends SceneTree
## Phase 6.1 — vérifications du moteur, sans lecture ni écriture de slot.
var gm: Node
var pm: Node
var ai: Node
var failures := 0
const ChargeCue := preload("res://scripts/ChargeCue.gd")
const SITES := ["foret_sylve,8,15", "foret_sylve,16,10", "foret_sylve,21,16"]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func setup(index: int, iso := false, hero := "Tank", sample := 0, layout := {}, allies := [], roaming_level := 0) -> void:
	gm.active_slot = -1
	gm.game_over = false
	gm.turn_count = 1
	gm.dynamic_rules = iso
	gm.proc_monsters = iso
	gm.set_combat_seed(610 + index + 10 * sample)
	var data: Dictionary = pm._fresh_save()
	data[MasteryCombat.SAVE_KEY] = MasteryCombat.VERSION
	data.campaign_mode = "adventure"
	data.adventure_view = "iso" if iso else "open3d"
	HeroUnlock.pick_initial(data, [hero])
	var level := roaming_level if roaming_level > 0 else (3 if index == 2 else 2)
	data.roster[hero] = pm._new_entry(level)
	pm.ensure_roster(data)
	# Même niveau de héros pour comparer les formats. Seul le compte ouvre les emplacements.
	var team := [hero]
	if not allies.is_empty():
		data.player.level = HeroUnlock.slot_level(1 + allies.size())
		for ally: String in allies:
			check(HeroUnlock.unlock(data, ally), "recrutement " + ally)
			data.roster[ally] = pm._new_entry(level)
			team.append(ally)
		pm.rebuild_team(data, team)
	var adv: Dictionary = pm.adventure_state(data)
	adv.pending_challenge = SITES[index]
	adv.pending_level = level
	if roaming_level > 0:
		data.player.level = level
		adv.pending_challenge = AdventureMobs.challenge_key("foret_sylve", sample)
		adv.pending_count = team.size() + 1
		for c: String in team:
			var entry: Dictionary = data.roster[c]
			entry.unspent = ClassRules.auto_allocate(c, entry.invested, entry.unspent)
		pm._rng.seed = 61234
		for n in range(1, level + 1):
			data.inventory.append_array(pm._roll_loots(n))
		check(pm.auto_equip(data) > 0, "butin du palier")
	gm.active_save = data
	gm.set_custom_team(team.map(func(c: String) -> Dictionary: return {"classe": c}))
	gm.grid_size = layout.get("n", gm.GRID_SIZE)
	gm.init_grid()
	if not layout.is_empty():
		gm.obstacles = layout.obs.duplicate()
	gm.init_entities()
	check(gm.players.size() == team.size(), "effectif " + str(team))
	if sample == 0:
		check(gm._all_free_connected(), "arène connexe")
		check(gm.obstacles.values().count("tree") + gm.obstacles.values().count("rock") == 3, "couvert classique")
		gm.terrain.clear()
		gm.obstacles.clear()
	gm.active_entity = gm.enemies[0]

func arrange(cells: Array) -> void:
	var units: Array = gm.players + gm.enemies
	for e: Dictionary in units:
		gm.grid[e.y][e.x] = null
	for i in range(units.size()):
		var e: Dictionary = units[i]
		var c: Vector2i = cells[i]
		e.x = c.x
		e.y = c.y
		e._start_pos = c
		gm.grid[c.y][c.x] = e
	gm._refresh_board_markers()

func charge(outcome: String) -> void:
	setup(0)
	arrange([Vector2i(4, 3), Vector2i(1, 3)])
	var hero: Dictionary = gm.players[0]
	var boar: Dictionary = gm.enemies[0]
	var hp := int(hero.current_pv)
	var initial := int(boar.current_pv)
	var act: Dictionary = ai.plan(boar)
	check(act.get("type") == "cast", "annonce")
	if act.get("type") != "cast":
		return
	var pa := int(boar.current_pa)
	check(gm.cast_spell(boar, act.spell, act.cell), "lancement licite")
	check(boar.current_pa == pa - 2 and hp == hero.current_pv and gm.dangers.size() == 1, "coût et délai")
	if gm.dangers.is_empty():
		return
	check(gm.dangers[0].cells == [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)], "ligne fixe")
	var marks := ChargeCue.marks(gm.dangers)
	check(marks.size() == 4 and marks.values().count(Vector2i.RIGHT) == 4, "sens annoncé de la charge")
	var crossing := {"cells": [Vector2i(3, 3)]}
	for zones: Array in [[crossing, gm.dangers[0]], [gm.dangers[0], crossing]]:
		var mixed := ChargeCue.marks(zones)
		check(mixed[Vector2i(3, 3)] == Vector2i.ZERO and mixed[Vector2i(4, 3)] == Vector2i.RIGHT, "croisement local")
	check(ai.plan(boar, true).is_empty(), "pas de deuxième action")
	match outcome:
		"evade", "wall":
			check(gm.try_move(hero, Vector2i(4, 4)), "esquive")
			if outcome == "wall":
				gm.obstacles[Vector2i(4, 3)] = "rock"
		"root", "stun":
			Combat.add_status(boar, outcome, 1)
		"water":
			gm.terrain[Vector2i(2, 3)] = "eau"
			Combat.add_status(boar, "slow", 1, 2)
		"push":
			gm._teleport_entity(boar, Vector2i(1, 4))
		"dead":
			gm.remove_entity_from_grid(boar)
			check(gm.dangers.is_empty(), "mort du lanceur")
			return
	gm._begin_turn(boar)
	check(gm.dangers.is_empty() and ai.plan(boar).is_empty(), "résolution unique " + outcome)
	check(boar.current_pm >= 0 and boar.current_pa >= 0, "budgets " + outcome)
	check((hero.current_pv < hp) == (outcome == "hit"), "impact " + outcome)
	check((boar.current_pv < initial) == (outcome == "wall"), "choc " + outcome)
	match outcome:
		"wall", "evade", "water":
			check(Combat.has_status(boar, "stun"), "étourdi après échec " + outcome)
			# Après une esquive latérale, le tacle du héros empêche le quatrième pas.
			var stop := {"wall": 3, "evade": 4, "water": 2}
			check(boar.x == stop[outcome], "arrêt " + outcome)
		"root", "stun", "push":
			check(boar.x == 1, "charge interrompue")
		"hit":
			check(boar.x == 3 and boar.current_pm == boar.max_pm - 2, "PM payés jusqu'au contact")

func counter_charge(iso: bool) -> void:
	for case in ["escape", "prevent", "near", "water", "immune", "slowed", "root", "safe", "shoot", "choc"]:
		setup(0, iso, "Chasseur")
		var distance := 3 if case in ["near", "water"] else 4
		arrange([Vector2i(distance + 1, 3), Vector2i(1, 3)])
		var hero: Dictionary = gm.players[0]
		var boar: Dictionary = gm.enemies[0]
		var glyph := {}
		for spell: Dictionary in hero.spells:
			if spell.name == "Glyphe d'entrave":
				glyph = spell
		check(gm.cast_spell(boar, boar.spells[0], gm.pos_of(hero)), "annonce avant glyphe")
		gm.active_entity = hero
		hero.current_pa = 2
		hero.current_pm = hero.max_pm if case == "escape" else 0
		hero.current_pv = 1
		match case:
			"water": gm.terrain[Vector2i(2, 3)] = "eau"
			"immune": Combat.add_status(boar, "immune_neg", 1)
			"root": Combat.add_status(boar, "root", 1)
			"slowed": Combat.add_status(boar, "slow", 1, 2)
			"safe": gm.obstacles[Vector2i(3, 3)] = "tree"
			"shoot": hero.current_pv = hero.max_pv
			"choc": Combat.add_status(boar, "burn", 2, 5)
		var profile := Combat.parse(glyph)
		var score: float = ai._score_cast(hero, glyph, profile, gm.pos_of(boar))
		check((score > 0.0) == (case in ["escape", "prevent", "water", "shoot"]), "score " + case)
		check(ai._score_cast(hero, glyph, profile, Vector2i(3, 3)) == 0.0, "milieu seul")
		check(gm.glyphs.is_empty() and gm.dangers.size() == 1 and boar.x == 1, "lecture seule")
		var choice: Dictionary = ai.plan(hero)
		match case:
			"escape":
				check(choice.get("type") == "move" and not gm.danger_at(choice.cell, hero.team), "esquive gratuite")
			"shoot":
				check(choice.get("spell", {}).get("name") == "Tir précis", "tir plus rentable")
			"prevent", "water":
				check(choice.get("spell", {}).get("name") == glyph.name, "sauvetage " + case)
				if choice.get("spell", {}).get("name") != glyph.name:
					continue
				check(gm.cast_spell(hero, glyph, choice.cell), "pose du glyphe")
				gm._begin_turn(boar)
				check(hero.current_pv == 1 and Combat.has_status(boar, "stun"), "impact évité " + case)

func squads(iso: bool) -> void:
	var trios := [["boar", "boar", "boar"], ["guard", "archer", "archer", "guard"], ["wolf", "wolf", "wolf", "wolf"]]
	for i in range(3):
		for allies in [["Mage"], ["Mage", "Heal"]]:
			setup(i, iso, "Tank", 0, {}, allies)
			var count := 1 if i == 0 else 2
			var actual: Array = gm.enemies.map(func(e: Dictionary): return e.sylve_role)
			check(actual == trios[i].slice(0, count + allies.size()), "formation " + SITES[i])
			check(gm.fight_enemies.size() == count, "XP de base " + SITES[i])
			check(SylveEncounter.roles(SITES[i], pm.adventure_poi_by_key(SITES[i])).size() == count, "rôles immuables")
	# La cible la plus proche est à couvert. L’autre est à portée sans bouger.
	setup(1, iso, "Tank", 0, {}, ["Mage"])
	arrange([Vector2i(4, 4), Vector2i(6, 1), Vector2i(3, 7), Vector2i(6, 4), Vector2i(7, 7)])
	var archer: Dictionary = gm.enemies[1]
	gm.active_entity = archer
	archer.current_pm = 0
	gm.obstacles[Vector2i(5, 4)] = "tree"
	check(ai.plan(archer).get("cell") == Vector2i(6, 1), "changer de ligne de tir")
	Combat.add_status(archer, "taunted", 1, gm.players[0].uid)
	check(ai.plan(archer).is_empty(), "provocation prioritaire malgré le couvert")
	setup(0, iso)
	arrange([Vector2i(2, 3), Vector2i(1, 3)])
	check(ai.plan(gm.enemies[0]).get("spell", {}).get("name") == "Défenses", "défense au contact")


func openings() -> void:
	var pairs := {
		"Tank": ["Lancer de bouclier", "stun", 35], "Assassin": ["Lame fatale", "poison", 20],
		"Chasseur": ["Tir précis", "slow", 40], "Mage": ["Boule de feu", "weaken", 25],
		"Heal": ["Éclair sacré", "Bénédiction de vie", 30], "Sylvain": ["Ronce", "poison", 25],
	}
	for hero: String in pairs:
		setup(0, false, hero)
		var unit: Dictionary = gm.players[0]
		var foe: Dictionary = gm.enemies[0]
		gm.active_entity = unit
		var pair: Array = pairs[hero]
		var spell := {}
		for s: Dictionary in unit.spells:
			if s.name == pair[0]:
				spell = s
		check(not spell.is_empty(), "sort " + hero)
		if spell.is_empty():
			continue
		var profile := Combat.parse(spell)
		unit.casts[spell.name] = 1
		check(Combat.synergy_pct(profile, foe, unit.casts) == 0, "répétition seule " + hero)
		var before: int = gm.estimate_damage(unit, spell, foe)
		if hero == "Heal":
			unit.casts[pair[1]] = 1
		else:
			Combat.add_status(foe, pair[1], 1, 1)
		check(Combat.synergy_pct(profile, foe, unit.casts) == pair[2], "bonus " + hero)
		check(gm.estimate_damage(unit, spell, foe) > before and not gm.synergy_hint(unit, spell, foe).is_empty(), "aperçu " + hero)
	setup(0, false, "Chasseur")
	arrange([Vector2i(5, 3), Vector2i(1, 3)])
	var hunter: Dictionary = gm.players[0]
	var boar: Dictionary = gm.enemies[0]
	gm.active_entity = hunter
	boar.facing = Vector2i.LEFT
	check(ai.plan(hunter).get("spell", {}).get("name") == "Tir précis", "profiter du dos exposé")
	boar.facing = Vector2i.RIGHT
	var action: Dictionary = ai.plan(hunter)
	check(action.get("spell", {}).get("name") == "Glyphe d'entrave", "préparer les deux tirs")
	if action.get("spell", {}).get("name") == "Glyphe d'entrave":
		check(gm.cast_spell(hunter, action.spell, action.cell), "ouverture du Chasseur")
		var shot: Dictionary = ai.plan(hunter)
		check(shot.get("spell", {}).get("name") == "Tir précis" and Combat.has_status(boar, "slow"), "tir sur le ralentissement")
		check(ai._extra_ticks(boar, "slow", 2, 1) == 0.0, "aucun cumul fictif")


func support_and_ice() -> void:
	setup(1, true, "Heal", 0, {}, ["Tank"])
	arrange([Vector2i(1, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(7, 7), Vector2i(8, 7)])
	var healer: Dictionary = gm.players[0]
	var tank: Dictionary = gm.players[1]
	var guard: Dictionary = gm.enemies[0]
	var archer: Dictionary = gm.enemies[1]
	gm.active_entity = healer
	tank.current_pv -= 15
	var blessing := {}
	var bolt := {}
	for spell: Dictionary in healer.spells:
		if spell.name == "Bénédiction de vie":
			blessing = spell
		if spell.name == "Éclair sacré":
			bolt = spell
	check(gm.cast_spell(healer, blessing, gm.pos_of(tank)), "bénir le Tank")
	check(Combat.has_status(tank, "regen") and guard.current_pv < guard.max_pv, "soin et riposte au contact")
	check(archer.current_pv == archer.max_pv, "hors de portée de la riposte")
	check(Combat.synergy_pct(Combat.parse(bolt), guard, healer.casts) == 30, "bénédiction puis éclair")
	var light := {}
	for spell: Dictionary in gm._build_spells("Heal", 3):
		if spell.name == "Trait de lumière":
			light = spell
	check(light.get("cost_pa") == 2 and Combat.max_casts(light) == 2, "deux tirs et un soin à six PA")
	Combat.add_status(guard, "weaken", 1, 20)
	check(Combat.synergy_pct(Combat.parse(light), guard, {}) == 25, "trait sur une cible affaiblie")
	var mage_spells: Array = gm._build_spells("Mage", 10)
	var explosion := {}
	for spell: Dictionary in mage_spells:
		if spell.name == "Explosion":
			explosion = spell
	var profile := Combat.parse(explosion)
	Combat.add_status(guard, "slow", 1, 1)
	check(Combat.synergy_pct(profile, guard, {}) == 25 and Combat.synergy_pct(profile, archer, {}) == 0, "explosion par cible")


func advanced_spells() -> void:
	for case in [["Chasseur", "Tir du chasseur", 1], ["Sylvain", "Fouet épineux", -1], ["Assassin", "Frappe sournoise", 0]]:
		setup(0, false, case[0])
		var unit: Dictionary = gm.players[0]
		var foe: Dictionary = gm.enemies[0]
		var aim := Vector2i(5, 4)
		arrange([Vector2i(4 if case[2] == 0 else 2, 4), aim])
		gm.active_entity = unit
		unit.level = 44
		unit.spells = gm._build_spells(case[0], unit.level)
		foe.max_pv = 5000
		foe.current_pv = foe.max_pv
		var attack := {}
		for spell: Dictionary in unit.spells:
			if spell.name == case[1]:
				attack = spell
		check(not attack.is_empty(), case[1])
		if attack.is_empty():
			continue
		if case[2] == 0:
			var profile := Combat.parse(attack)
			check(profile.ignore_def == 15 and profile.cond == "back_crit", "percer la défense dans le dos")
		check(gm.cast_spell(unit, attack, aim), "lancement " + case[1])
		check(gm.pos_of(foe) == aim + Vector2i(int(case[2]), 0), "placement " + case[1])


func solo_care(iso: bool) -> void:
	setup(1, iso, "Heal")
	var hero: Dictionary = gm.players[0]
	gm.active_entity = hero
	var touch := {}
	for spell: Dictionary in hero.spells:
		if spell.name == "Toucher guérisseur":
			touch = spell
	hero.max_pv = 200
	hero.current_pv = 131
	check(not gm.solo_guard_available(hero, hero), "aucune protection au-dessus de 65 %")
	hero.current_pv = 130
	check(gm.solo_guard_available(hero, hero), "seuil inclus avant le soin")
	check(gm.cast_spell(hero, touch, gm.pos_of(hero)), "soin de secours")
	check(hero.current_pv > 130 and Combat.status_value(hero, "def_up") == gm.SOLO_GUARD \
			and Combat.status_value(hero, "mres_up") == gm.SOLO_GUARD, "protection physique et magique")
	hero.current_pv = 40
	check(not gm.solo_guard_available(hero, hero), "une protection par tour")
	gm.end_current_turn()
	gm._epoch += 1
	check(Combat.has_status(hero, "def_up"), "la protection survit au tour de soin")
	gm._begin_turn(hero)
	check(gm.solo_guard_available(hero, hero), "protection disponible au tour suivant")
	gm.end_current_turn()
	gm._epoch += 1
	check(not Combat.has_status(hero, "def_up") and not Combat.has_status(hero, "mres_up"), "expiration sans nouveau soin")
	for allies: Array in [["Tank"], ["Tank", "Mage"]]:
		setup(1, iso, "Heal", 0, {}, allies)
		hero = gm.players[0]
		hero.current_pv = 1
		check(not gm.solo_guard_available(hero, hero), "aucun bonus en groupe")
		gm.players.resize(1)
		check(not gm.solo_guard_available(hero, hero), "un dernier survivant reste en mode groupe")


func ordinary_fight(iso: bool) -> void:
	setup(0, iso, "Chasseur", 1, {}, [], 10)
	gm.terrain.clear()
	gm.obstacles.clear()
	gm.active_save.difficulty = 1
	check(gm.enemies.size() == 2 and gm.fight_enemies.size() == 2, "groupe errant et récompenses préservés")
	arrange([Vector2i(2, 4), Vector2i(5, 4), Vector2i(4, 5)])
	var hero: Dictionary = gm.players[0]
	var guard: Dictionary = gm.enemies[0]
	var buddy: Dictionary = gm.enemies[1]
	guard.current_pm = 0
	guard.current_pa = 3
	guard.max_pv = 600
	guard.current_pv = 600
	var kit := Combat.enemy_spells("Gobelin", 30)
	guard.spells = [kit[1], kit[2]]
	gm.active_entity = hero
	var shot := Combat._mk("Tir témoin", 1, 5, "10 dégâts")
	var aim: Vector2i = gm.pos_of(guard)
	check(gm.cast_spell(hero, shot, aim), "premier tir validé")
	check(not gm.cast_spell(hero, shot, Vector2i(-1, -1)) and not hero.has("_readable_attack"), "essai invalide ignoré")
	check(ai.plan(guard).get("spell", {}).get("name") == "Jet de dague", "tir ordinaire avant la répétition")
	check(gm.cast_spell(hero, shot, aim), "deuxième tir validé")
	check(ai.plan(guard).get("spell", {}).get("name") == "Lasso", "attirer un tireur prévisible")
	check(ai._tactic_cue(guard, hero, kit[2]) == "Embuscade", "annonce de la manœuvre")
	Combat.add_status(buddy, "stun", 1, 1)
	check(ai.plan(guard).get("spell", {}).get("name") == "Jet de dague", "éviter un lasso sans relais")
	Combat.remove_status(buddy, "stun")
	gm.active_save.difficulty = 0
	check(ai.plan(guard).get("spell", {}).get("name") == "Jet de dague", "facile conserve son comportement")
	gm.active_save.difficulty = 1
	var pull := Combat.parse(kit[2])
	Combat.add_status(hero, "invisible", 1, 1)
	check(ai._response_score(guard, hero, pull) == 0.0, "pas de lecture d’une cible invisible")
	Combat.remove_status(hero, "invisible")
	var heal := Combat._mk("Secours", 1, 1, "Restaure 5 PV", "Soin")
	hero.current_pv -= 8
	check(gm.cast_spell(hero, heal, gm.pos_of(hero)) and not hero.has("_readable_attack"), "changer de sort rompt la série")
	arrange([Vector2i(3, 4), Vector2i(4, 4), Vector2i(2, 4)])
	check(ai._response_score(guard, hero, pull) > 0.0, "pince à deux")
	check(ai._tactic_cue(guard, hero, kit[0]) == "Tenaille", "annonce de la tenaille")
	Combat.add_status(buddy, "stun", 1, 1)
	check(ai._response_score(guard, hero, pull) == 0.0, "étourdir le partenaire brise la pince")
	Combat.remove_status(buddy, "stun")
	buddy.current_pv = 1
	guard.spells = [kit[3]]
	var rescue: Dictionary = ai.plan(guard)
	check(rescue.get("cell") == gm.pos_of(buddy), "secours du partenaire en danger")
	check(ai._tactic_cue(guard, buddy, kit[3]) == "Secours", "annonce du secours")
	var shove: Dictionary = Combat.enemy_spells("Squelette", 20)[2]
	hero["_readable_attack"] = "contact"
	Combat.add_status(buddy, "stun", 1, 1)
	check(ai._response_score(guard, hero, Combat.parse(shove)) > 0, "repousser une série au contact")
	Combat.remove_status(buddy, "stun")
	hero.erase("_readable_attack")
	arrange([Vector2i(3, 4), Vector2i(4, 4), Vector2i(3, 5)])
	check(ai._protects_ally(guard, hero, Combat.parse(shove)), "la poussée dégage un blessé")
	check(ai._tactic_cue(guard, hero, shove) == "Dégagement", "annonce du dégagement")
	gm.obstacles[Vector2i(2, 4)] = "rock"
	check(not ai._protects_ally(guard, hero, Combat.parse(shove)), "un mur empêche le dégagement")
	gm.obstacles.clear()
	guard.current_pm = 3
	guard.current_pa = 0
	arrange([Vector2i(1, 4), Vector2i(7, 4), Vector2i(8, 6)])
	var start: Vector2i = gm.pos_of(guard)
	var goal := Vector2i(5, 4)
	var reach: Dictionary = gm.compute_reach(guard)
	var hazard := {"team": "player", "cells": [Vector2i(6, 4), goal], "last": {}, "foes": {"dmg": 10}}
	gm.glyphs.append(hazard)
	ai.plan(guard)
	var danger: float = ai._path_risk(reach, start, goal)
	hazard.cells = [Vector2i(6, 4)]
	check(danger > 0 and ai._path_risk(reach, start, goal) == danger, "un seul risque sur le trajet entier")
	hazard.last[guard.uid] = gm.turn_count
	ai.plan(guard)
	check(ai._path_risk(reach, start, goal) == 0, "glyphe déjà déclenché ignoré")
	gm.glyphs.clear()


## Exercices d'ouverture sur un groupe ordinaire de chaque nation. Ici on
## teste le routage et la légalité des décisions, pas l'équilibre de fin de jeu.
func nations(iso: bool) -> void:
	setup(0, iso, "Mage", 1, {}, [], 10)
	var adv: Dictionary = gm.active_save.adventure
	gm.active_save.difficulty = 1
	for zone: String in pm.ADVENTURE_ZONES:
		adv.zone = zone
		adv.pending_challenge = AdventureMobs.challenge_key(zone, 1)
		gm.proc_monsters = iso
		gm.init_grid()
		gm.init_entities()
		check(gm.fight_biome == pm.adventure_zone_biome(zone), "nation " + zone)
		check(gm.enemies.size() == 2 and gm.fight_enemies.size() == 2, "effectif et récompenses " + zone)
		for enemy: Dictionary in gm.enemies:
			gm.active_entity = enemy
			var action: Dictionary = ai.plan(enemy)
			check(ai._adaptive and not enemy.has("sylve_role"), "comportement ordinaire " + zone)
			if action.get("type") == "cast":
				check(gm.validate_cast(enemy, action.spell, action.cell) == "", "ouverture légale " + zone)
			elif action.get("type") == "move":
				check(gm.compute_reach(enemy).cost.has(action.cell), "déplacement légal " + zone)


func trio_pressure() -> void:
	setup(0, true, "Chasseur", 1, {}, ["Tank", "Mage"], 20)
	gm.terrain.clear()
	gm.obstacles.clear()
	gm.active_save.difficulty = 1
	arrange([Vector2i(3, 3), Vector2i(3, 4), Vector2i(6, 6), Vector2i(5, 6),
		Vector2i(1, 1), Vector2i(7, 1), Vector2i(1, 7)])
	var wolf: Dictionary = gm.enemies[0]
	wolf.classe = "Loup"
	wolf.spells = Combat.enemy_spells("Loup", 25)
	ai.plan(wolf)
	var bite := Combat.parse(wolf.spells[0])
	check(ai._formation_score(wolf, gm.players[2], bite, 1) == 10.0, "la meute repère le troisième héros isolé")
	check(ai._formation_score(wolf, gm.players[0], bite, 1) == 0.0, "rester proche protège de la traque")
	check(ai._enemy_family({"classe": "Golem de mousse"}) == "Troll", "famille des monstres procéduraux")
	gm.dangers.clear()
	wolf.danger_cd = 0
	ai._maybe_prepare(wolf)
	check(gm.dangers.size() == 1 and gm.danger_at(Vector2i(3, 3), "player") and gm.danger_at(Vector2i(3, 4), "player"), "alerte sur le duo groupé")
	var next: Dictionary = gm.enemies[1]
	next.danger_cd = 0
	Combat.add_status(gm.players[2], "root", 1)
	ai._maybe_prepare(next)
	check(gm.dangers.size() == 1, "sans sortie, aucune nouvelle alerte")
	Combat.remove_status(gm.players[2], "root")
	var third: Dictionary = gm.enemies[2]
	third.danger_cd = 0
	ai._maybe_prepare(third)
	check(gm.dangers.size() == 2 and gm.danger_at(Vector2i(6, 6), "player"), "les menaces se répartissent")
	gm.dangers.clear()
	gm.dynamic_rules = false
	wolf.danger_cd = 0
	ai._maybe_prepare(wolf)
	check(gm.dangers.size() == 1, "la formation serrée est aussi menacée en classique")
	third.danger_cd = 0
	ai._maybe_prepare(third)
	check(gm.dangers.size() == 1, "une seule alerte en classique")
	var hp: int = gm.players[0].current_pv
	Combat.add_status(wolf, "stun", 1)
	gm._resolve_dangers(wolf)
	check(gm.dangers.is_empty() and gm.players[0].current_pv == hp, "étourdir le lanceur interrompt la frappe")


func ember_phase(iso: bool) -> void:
	setup(0, iso, "Chasseur", 1, {}, ["Tank", "Mage"], 20)
	gm.terrain.clear()
	gm.obstacles.clear()
	gm.dangers.clear()
	gm.fight_dungeon_room = Dungeons.ROOMS
	gm.fight_biome = "Brasier"
	var cells := [Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(6, 4),
		Vector2i(1, 1), Vector2i(7, 1), Vector2i(1, 7)]
	arrange(cells)
	var boss: Dictionary = gm.enemies[0]
	boss.boss = true
	boss.nation_boss = "Brasier"
	boss.current_pv = int(boss.max_pv / 2)
	gm._check_boss_phase(boss)
	check(boss.has("fissure_due") and not boss.has("roots_due"), "phase du Brasier distincte des racines")
	for hero: Dictionary in gm.players:
		Combat.add_status(hero, "root", 1)
	ai._maybe_prepare(boss)
	check(gm.dangers.is_empty() and boss.has("fissure_due"), "aucune faille inévitable")
	for hero: Dictionary in gm.players:
		Combat.remove_status(hero, "root")
		hero.max_pm = 3
	ai._maybe_prepare(boss)
	check(gm.dangers.size() == 1 and not boss.has("fissure_due"), "une seule faille annoncée")
	if gm.dangers.is_empty():
		return
	var zone: Array = gm.dangers[0].cells
	check(zone.size() == 7 and zone.has(Vector2i(3, 3)) and zone.has(Vector2i(3, 5)), "alignement des trois héros visé")
	check(not zone.has(Vector2i(4, 4)), "sortie latérale")
	gm._check_boss_phase(boss)
	check(not boss.has("fissure_due"), "phase unique")
	for i in range(3):
		cells[i] += Vector2i.RIGHT
	arrange(cells)
	check(ai._avoid_charge(gm.players[0], cells[0]), "ne pas revenir dans la faille en Auto")
	gm._resolve_dangers(boss)
	check(gm.dangers.is_empty() and Combat.status_value(boss, "def_down") == 30.0, "esquive collective récompensée")
	Combat.remove_status(boss, "def_down")
	gm.prepare_fissure(boss, Rect2i(1, 4, 7, 1))
	var before: int = gm.players[1].current_pv
	Combat.add_status(boss, "stun", 1)
	gm._resolve_dangers(boss)
	check(gm.dangers.is_empty() and gm.players[1].current_pv == before and not Combat.has_status(boss, "def_down"), "faille interrompue")
	Combat.remove_status(boss, "stun")
	boss.force = 80
	gm.prepare_fissure(boss, Rect2i(1, 4, 7, 1))
	var safe_hp: int = gm.players[0].current_pv
	gm._resolve_dangers(boss)
	check(gm.players[1].current_pv < before and gm.players[0].current_pv == safe_hp, "seule la ligne annoncée est frappée")
	check(not Combat.has_status(boss, "def_down"), "pas de faiblesse si une cible est touchée")
	var options := {1: [Vector2i.RIGHT], 2: [Vector2i.RIGHT]}
	var taken := {}
	check(ai._reserve_exit(1, options, taken, {}) and not ai._reserve_exit(2, options, taken, {}), "une sortie ne suffit pas pour deux")
	options[1].append(Vector2i.DOWN)
	check(ai._reserve_exit(2, options, taken, {}) and taken.size() == 2, "attribuer la sortie unique au héros coincé")


func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	ai = (load("res://scripts/TurnManager.gd") as GDScript).new()
	ai.game_manager = gm
	openings()
	support_and_ice()
	advanced_spells()
	trio_pressure()
	for iso in [false, true]:
		ember_phase(iso)
		solo_care(iso)
		ordinary_fight(iso)
		nations(iso)
		squads(iso)
		counter_charge(iso)
		for hero: String in HeroUnlock.ACTIVE_CLASSES:
			for i in range(3):
				setup(i, iso, hero)
				var roles: Array = []
				for enemy: Dictionary in gm.enemies:
					roles.append(enemy.get("sylve_role", ""))
					check(enemy.level == (3 if i == 2 else 2), "niveau du lieu")
				check(roles == [["boar"], ["guard", "archer"], ["wolf", "wolf"]][i], "composition " + SITES[i])
				check(gm.players.size() == 1 and gm.players[0].classe == hero, "solo " + hero)
	check(SylveEncounter.roles("autre,8,15", pm.adventure_poi_by_key(SITES[0])).is_empty(), "nation voisine")
	check(SylveEncounter.roles("foret_sylve,10,3", pm.adventure_poi_by_key("foret_sylve,10,3")).is_empty(), "camp ordinaire")
	for outcome: String in ["hit", "evade", "wall", "root", "stun", "water", "push", "dead"]:
		charge(outcome)
	setup(1, true)
	arrange([Vector2i(2, 4), Vector2i(4, 3), Vector2i(6, 4)])
	var guard: Dictionary = gm.enemies[0]
	var archer: Dictionary = gm.enemies[1]
	var act: Dictionary = ai.plan(guard)
	check(act.get("type") == "move" and act.cell.y == 4 and act.cell.x < 6, "écran devant l'archer")
	gm.terrain[Vector2i(6, 5)] = "herbe"
	check(ai.plan(archer).get("cell") == Vector2i(6, 5), "tir depuis les herbes")
	archer.current_pm = 0
	gm.obstacles[Vector2i(5, 4)] = "tree"
	check(ai.plan(archer).is_empty(), "aucun tir à travers un arbre")
	gm.obstacles.clear()
	archer.current_pa = 0
	check(ai.plan(archer).is_empty(), "sans PA")
	archer.current_pa = archer.max_pa
	Combat.add_status(gm.players[0], "invisible", 1)
	check(ai.plan(archer).is_empty(), "pas de poursuite invisible")
	setup(2)
	arrange([Vector2i(4, 4), Vector2i(4, 2), Vector2i(3, 4)])
	var wolf: Dictionary = gm.enemies[0]
	check(ai.plan(wolf).get("cell") == Vector2i(5, 4), "tenaille")
	gm.remove_entity_from_grid(gm.enemies[1])
	var flee: Dictionary = ai.plan(wolf)
	check(flee.get("type") == "move" and Combat.manhattan(flee.cell, Vector2i(4, 4)) == 3, "repli après perte")
	gm.end_current_turn()
	check(wolf.get("regrouped", false), "reprise de chasse")
	setup(2)
	var isolated: Dictionary = gm.players[0]
	var close: Dictionary = isolated.duplicate(true)
	var support: Dictionary = isolated.duplicate(true)
	close.uid = 7001
	support.uid = 7002
	gm.players.append_array([close, support])
	arrange([Vector2i(6, 4), Vector2i(2, 4), Vector2i(2, 5), Vector2i(4, 4), Vector2i(5, 6)])
	check(SylveEncounter.prey(gm, gm.enemies[0], true).uid == isolated.uid, "préférence pour le héros isolé")
	Combat.add_status(gm.enemies[0], "taunted", 1, close.uid)
	check(SylveEncounter.prey(gm, gm.enemies[0], true).uid == close.uid, "priorité à la provocation")
	for i in range(3):
		setup(i)
		var data: Dictionary = gm.active_save
		pm._apply_campaign_victory(data)
		check(data.adventure.completed == [SITES[i]] and data.adventure.pending_challenge == "", "lieu terminé")
		setup(i)
		pm._apply_campaign_defeat(gm.active_save)
		check(gm.active_save.adventure.completed.is_empty() and gm.active_save.adventure.pending_challenge == "", "défi rejouable")
	ai.free()
	print("Phase 6.1 — formations et scénarios tactiques, erreurs ", failures)
	quit(1 if failures else 0)
