extends SceneTree
## Passe 02 (09) — Lieux découverts : un seul état de découverte partagé entre les vues,
## liste des lieux par zone (nom révélé seulement après découverte), rétro-compatibilité.
## Lancement : godot --headless --path . -s tests/test_lieux_decouverts.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	await process_frame

	_test_decouverte_compteur(pm)
	_test_rayon(pm)
	_test_retro_compat(pm)
	_test_nouvelle_partie(pm)

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _save_fresh() -> Dictionary:
	return {"zone": "foret_sylve", "hero_pos": [3, 6], "discovered": [], "completed": [],
		"pois_seen": {}, "zones_unlocked": []}


func _state_of(list: Array, key: String) -> String:
	for l: Dictionary in list:
		if String(l["key"]) == key:
			return String(l["state"])
	return "?"


func _test_decouverte_compteur(pm: Node) -> void:
	print("découverte d'un lieu → compteur +1 ET lieu listé :")
	var adv: Dictionary = _save_fresh()
	var before: Dictionary = pm.adventure_lieux_progress(adv, "foret_sylve")
	check(int(before["total"]) >= 5, "la zone liste ses lieux (%d)" % int(before["total"]))
	check(int(before["seen"]) == 0, "aucun lieu découvert avant le premier déplacement")
	# Le héros marche jusqu'à la case du « Camp gobelin » (10,3).
	pm.adventure_move(adv, Vector2i(10, 3))
	var after: Dictionary = pm.adventure_lieux_progress(adv, "foret_sylve")
	check(int(after["seen"]) == int(before["seen"]) + 1, "compteur de découverts +1 (%d → %d)" % [int(before["seen"]), int(after["seen"])])
	check(pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "le lieu visité est découvert")
	var list: Array = pm.adventure_lieux_list(adv, "foret_sylve")
	var entry: Dictionary = {}
	for l: Dictionary in list:
		if String(l["key"]) == "10,3":
			entry = l
	check(String(entry.get("name", "")) == "Camp gobelin", "le lieu découvert est listé avec son nom (%s)" % String(entry.get("name", "?")))
	check(String(entry.get("state", "")) == "seen", "état « vu, à explorer » après découverte")
	# Un lieu accompli passe à « done ».
	var completed: Array = adv.get("completed", [])
	completed.append("foret_sylve,10,3")
	adv["completed"] = completed
	check(_state_of(pm.adventure_lieux_list(adv, "foret_sylve"), "10,3") == "done", "lieu accompli → état « done »")
	# Un lieu jamais approché reste inconnu (nom non révélé dans le panneau).
	check(_state_of(pm.adventure_lieux_list(adv, "foret_sylve"), "3,2") == "unknown", "lieu non approché → « unknown »")


func _test_rayon(pm: Node) -> void:
	print("rayon de découverte :")
	var adv: Dictionary = _save_fresh()
	pm.adventure_move(adv, Vector2i(10, 6))
	check(not pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "3 cases plus loin → pas découvert")
	pm.adventure_move(adv, Vector2i(10, 5))
	check(pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "à portée du brouillard → découvert")


func _test_retro_compat(pm: Node) -> void:
	print("rétro-compatibilité (ancienne sauvegarde sans « pois_seen ») :")
	var adv: Dictionary = {"zone": "foret_sylve", "hero_pos": [3, 6], "discovered": [], "completed": []}
	check(pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "tout est considéré découvert (pas de rejeu de la découverte)")
	check((pm.adventure_lieux_list(adv, "foret_sylve") as Array).size() == int(pm.adventure_lieux_progress(adv, "foret_sylve")["total"]),
		"tous les lieux listés comme découverts")
	pm.adventure_move(adv, Vector2i(4, 6))
	check(adv.has("pois_seen"), "premier déplacement : l'état est créé sans erreur")
	check(pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "les lieux déjà connus restent découverts")
	# Le brouillard de cases 2D n'est pas régressé.
	var fresh: Dictionary = _save_fresh()
	var moved: Array = pm.adventure_move(fresh, Vector2i(5, 6))
	check(not (moved as Array).is_empty(), "le brouillard de guerre 2D révèle toujours des cases")


func _test_nouvelle_partie(pm: Node) -> void:
	print("nouvelle partie : découverte à faire :")
	var data: Dictionary = pm.new_game(4, "TestLieux")
	check(data.has("pois_seen") and (data["pois_seen"] as Dictionary).is_empty(),
		"une nouvelle partie démarre sans lieu découvert")
	pm.write_save(4, data)
	var back: Dictionary = pm.load_save(4)
	check(back.has("pois_seen"), "l'état de découverte survit à la sauvegarde")
	var adv: Dictionary = back
	adv["zone"] = "foret_sylve"
	adv["discovered"] = []
	adv["completed"] = []
	pm.adventure_move(adv, Vector2i(60, 40))
	var prog: Dictionary = pm.adventure_lieux_progress(adv, "foret_sylve")
	check(int(prog["seen"]) <= 2, "au coin perdu, presque rien n'est découvert (%d/%d)" % [int(prog["seen"]), int(prog["total"])])
	pm.adventure_move(adv, Vector2i(10, 3))
	check(pm.adventure_poi_seen(adv, "foret_sylve", "10,3"), "le lieu approché est découvert")
