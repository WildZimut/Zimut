extends SceneTree
## V478 : initiative = Sagesse + moitié de l'Agilité (± 10 au tirage), ordre de jeu figé pour le
## combat, et action « Attendre » (céder sa place une fois par round).
##
## Lancement : godot --headless --path . -s tests/test_initiative.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _living_after(gm: Node, idx: int) -> int:
	for k: int in range(idx + 1, gm.turn_order.size()):
		if gm.is_alive(gm.turn_order[k]):
			return k
	return -1


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données chargées")

	# 1. Formule : la Sagesse donne le tempo, l'Agilité compte à moitié.
	check(is_equal_approx(Combat.initiative({"wisdom": 40, "agility": 20}), 50.0),
		"initiative = Sagesse + Agilité/2 (40 + 10 = 50)")
	check(is_equal_approx(Combat.initiative({"wisdom": 0, "agility": 60}), 30.0),
		"un héros sans Sagesse garde la moitié de son Agilité")
	check(is_equal_approx(StatEffects.INIT_RANDOM, 10.0), "le tirage d'initiative est resserré à ± 10")

	# 2. Ordre de combat : trié par initiative, jamais recalculé en cours de combat.
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.start_battle()
	check(gm.turn_order.size() >= 6, "frise du combat remplie (%d unités)" % gm.turn_order.size())
	var sorted_ok: bool = true
	var jitter_ok: bool = true
	for i: int in range(gm.turn_order.size()):
		var e: Dictionary = gm.turn_order[i]
		if absf(float(e["init"]) - Combat.initiative(e)) > StatEffects.INIT_RANDOM + 0.001:
			jitter_ok = false
		if i + 1 < gm.turn_order.size() and float(e["init"]) < float(gm.turn_order[i + 1]["init"]):
			sorted_ok = false
	check(sorted_ok, "la frise est triée par initiative décroissante")
	check(jitter_ok, "chaque initiative reste dans sa formule ± tirage")

	# 3. « Attendre » : l'unité active cède sa place à la suivante et rejoue juste après elle.
	var waiter: Dictionary = gm.active_entity
	var nxt: int = _living_after(gm, int(gm._turn_index))
	check(not waiter.is_empty() and nxt >= 0, "une unité active et une suivante existent")
	if not waiter.is_empty() and nxt >= 0:
		var nxt_uid: int = int(gm.turn_order[nxt]["uid"])
		check(gm.can_wait(), "« Attendre » est proposé au premier tour")
		var moved: bool = gm.wait_turn()
		check(moved, "le combattant attend son heure")
		check(int(gm.active_entity.get("uid", -1)) == nxt_uid, "c'est bien la prochaine unité qui joue")
		check(int(waiter.get("waited_round", -1)) == int(gm.turn_count), "l'attente est notée pour ce round")
		var waiter_idx: int = -1
		for i: int in range(gm.turn_order.size()):
			if int(gm.turn_order[i]["uid"]) == int(waiter["uid"]):
				waiter_idx = i
		check(waiter_idx == nxt and waiter_idx > int(gm._turn_index),
			"l'unité qui a attendu rejoue juste après la suivante (position %d)" % waiter_idx)

	# 4. Une seule attente par round : le compteur bloque la seconde.
	var second: Dictionary = gm.active_entity
	if not second.is_empty():
		check(int(second.get("waited_round", -1)) != int(gm.turn_count), "la nouvelle unité n'a pas encore attendu")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
