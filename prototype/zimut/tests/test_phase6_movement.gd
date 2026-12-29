extends "res://tests/test_phase6_sylve.gd"
## Déplacements des héros en mode Auto dans les trois rencontres pilotes.

func evade_and_cast() -> void:
	setup(0, true, "Heal")
	arrange([Vector2i(5, 6), Vector2i(8, 6)])
	var hero: Dictionary = gm.players[0]
	var boar: Dictionary = gm.enemies[0]
	check(gm.cast_spell(boar, boar.spells[0], gm.pos_of(hero)), "annonce de la charge")
	gm.active_entity = hero
	var previous := Vector2i(-1, -1)
	for step in range(5):
		var action: Dictionary = ai.plan(hero, false, previous)
		if action.get("type") == "cast":
			check(step > 0 and action.cell == gm.pos_of(boar), "visée après esquive")
			check(gm.cast_spell(hero, action.spell, action.cell), "tir valide hors de la charge")
			var next: Dictionary = ai.plan(hero, true)
			if next.get("type") == "move":
				check(not gm.danger_at(next.cell, hero.team), "repli hors de la charge")
			return
		if action.get("type") != "move":
			break
		previous = gm.pos_of(hero)
		check(gm.try_move(hero, action.cell), "déplacement valide")
		check(not gm.danger_at(gm.pos_of(hero), hero.team), "pas de retour dans la charge")
	check(false, "le Heal doit pouvoir riposter dans le tour")

func keep_cover(iso: bool) -> void:
	setup(1, iso, "Mage")
	var origin := Vector2i(4, 7)
	arrange([origin, Vector2i(9, 7), Vector2i(9, 9)])
	var hero: Dictionary = gm.players[0]
	gm.active_entity = hero
	hero.current_pa = 0
	var retreat: Dictionary = ai.plan(hero, true)
	if retreat.get("type") != "move" or not gm.try_move(hero, retreat.cell):
		check(false, "repli après le dernier tir")
		return
	check(hero.current_pm > 0 and ai.plan(hero, true, origin).is_empty(), "pas de retour à vide")
	check(ai.plan(hero, true).get("cell") == origin, "retour permis après un sort")
	for enemy: Dictionary in gm.enemies:
		enemy.erase("sylve_role")
	check(ai.plan(hero, true, origin).get("cell") == origin, "hors pilote, IA inchangée")
	check(gm.try_move(hero, origin), "le joueur reste libre de revenir")

func take_orb() -> void:
	setup(1, false, "Tank")
	var origin := Vector2i(6, 3)
	var orb := Vector2i(7, 3)
	arrange([origin, Vector2i(6, 6), Vector2i(6, 8)])
	var hero: Dictionary = gm.players[0]
	gm.active_entity = hero
	hero.current_pa = 1
	hero.current_pm = 2
	# Avec le dernier PM, seule la case de départ permet le lancer en croix.
	hero.spells = hero.spells.filter(func(s: Dictionary) -> bool: return s.name == "Lancer de bouclier")
	gm.orbs.append({"pos": orb, "kind": "pa"})
	check(gm.try_move(hero, orb) and hero.current_pa == 3, "ramassage de PA")
	var back: Dictionary = ai.plan(hero, true, origin)
	if back.get("type") != "move" or back.cell != origin:
		check(false, "retour utile pour tirer")
		return
	check(gm.try_move(hero, back.cell), "retour autorisé")
	var shot: Dictionary = ai.plan(hero, true, orb)
	check(shot.get("type") == "cast" and gm.cast_spell(hero, shot.spell, shot.cell), "tir avec les PA récoltés")

func avoid_glyph(iso: bool) -> void:
	setup(1, iso)
	arrange([Vector2i(3, 5), Vector2i(8, 8), Vector2i(9, 5)])
	var archer: Dictionary = gm.enemies[1]
	gm.active_entity = archer
	var first: Dictionary = ai.plan(archer)
	check(first.get("type") == "move", "tir après approche")
	if first.get("type") != "move":
		return
	var danger := {"team":"player", "cells":[first.cell], "last":{}, "foes":{"dmg":8}}
	gm.glyphs.append(danger)
	var safer: Dictionary = ai.plan(archer)
	check(safer.get("type") == "move" and safer.cell != first.cell, "l'archer évite le glyphe")
	danger.last[archer.uid] = gm.turn_count
	check(ai.plan(archer).get("cell") == first.cell, "glyphe déjà déclenché")
	gm.glyphs.clear()

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	ai = (load("res://scripts/TurnManager.gd") as GDScript).new()
	ai.game_manager = gm
	avoid_glyph(false)
	avoid_glyph(true)
	evade_and_cast()
	keep_cover(false)
	keep_cover(true)
	take_orb()
	ai.free()
	print("Phase 6.1 — déplacements Auto, erreurs ", failures)
	quit(1 if failures else 0)
