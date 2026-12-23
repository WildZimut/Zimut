extends SceneTree
## Passe 02 (14) — « Équiper le meilleur » : n'utilise que le stuff LIBRE au début de l'action ;
## le stuff déjà porté ne circule jamais d'un personnage à l'autre (aucune cascade).
##   godot --headless --path . -s tests/test_meilleur_libre.gd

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

	_test_pas_de_cascade(pm)
	_test_deux_mains(pm)
	_test_stuff_insuffisant(pm)

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _item(t: String, force: int, name: String) -> Dictionary:
	return {"type": t, "name": name, "level": 1, "rarity": "commun", "force": force}


func _arme(force: int, name: String) -> Dictionary:
	return _item("Épée (1 main)", force, name)


func _equipe(pm: Node, save: Dictionary, classe: String, eq: Dictionary) -> void:
	pm.set_hero_equipment(save, classe, eq)


func _new_save(pm: Node) -> Dictionary:
	var save: Dictionary = pm.new_game(4, "TestMeilleurLibre")
	pm.rebuild_team(save, ["Tank", "Mage"])
	save["heroes_unlocked"] = ["Tank", "Mage"]
	pm.ensure_roster(save)
	save["inventory"] = []
	return save


func _test_pas_de_cascade(pm: Node) -> void:
	print("le stuff porté ne circule pas :")
	var save: Dictionary = _new_save(pm)
	_equipe(pm, save, "Tank", {"arme": _arme(60, "Lame du Tank")})
	_equipe(pm, save, "Mage", {"arme": _arme(50, "Bâton du Mage")})
	save["inventory"] = [_arme(70, "Épée libre supérieure")]
	var n: int = pm.auto_equip(save)
	check(n == 1, "un seul objet posé (%d)" % n)
	var tank: Dictionary = pm.hero_equipment(save, "Tank")
	var mage: Dictionary = pm.hero_equipment(save, "Mage")
	check(String(mage.get("arme", {}).get("name", "")) == "Épée libre supérieure", "l'épée libre va au meilleur gain (Mage)")
	check(String(tank.get("arme", {}).get("name", "")) == "Lame du Tank", "le Tank garde son stuff")
	check(String((save["inventory"][0] as Dictionary).get("name", "")) == "Bâton du Mage",
		"l'objet déséquipé retourne dans l'inventaire et n'est PAS rééquipé sur le Tank")
	# La cascade d'avant : le bâton fraîchement déséquipé aurait re-équipé le Tank (50 < 60 ? non),
	# puis circulé. Ici, une épée libre INTERMÉDIAIRE entre les deux porteurs le prouve :
	var save2: Dictionary = _new_save(pm)
	_equipe(pm, save2, "Tank", {"arme": _arme(40, "Lame faible du Tank")})
	_equipe(pm, save2, "Mage", {"arme": _arme(20, "Bâton faible du Mage")})
	save2["inventory"] = [_arme(50, "Épée intermédiaire")]
	n = pm.auto_equip(save2)
	check(n == 1, "candidats = libres au début seulement : 1 pose, pas 3 (%d)" % n)
	check(String((pm.hero_equipment(save2, "Mage") as Dictionary).get("arme", {}).get("name", "")) == "Épée intermédiaire",
		"le Mage reçoit l'épée intermédiaire (gain 30 > 10)")
	check(String((pm.hero_equipment(save2, "Tank") as Dictionary).get("arme", {}).get("name", "")) == "Lame faible du Tank",
		"le bâton (20) retiré n'est pas passé au Tank (gain −20)")


func _test_deux_mains(pm: Node) -> void:
	print("arme à deux mains : le bouclier retiré ne part pas sur un autre :")
	var save: Dictionary = _new_save(pm)
	_equipe(pm, save, "Tank", {"arme": _item("Hache (1 main)", 40, "Hache courte"), "bouclier": _item("Bouclier", 20, "Rondache")})
	_equipe(pm, save, "Mage", {"arme": _arme(80, "Bâton du Mage"), "bouclier": _item("Bouclier", 15, "Écu usé")})
	save["inventory"] = [_item("Hache (2 mains)", 70, "Grand borde")]
	var n: int = pm.auto_equip(save)
	check(n == 1, "la 2 mains est posée sur le Tank (gain = 70 − 40 − 20 > 0 ; le Mage perdrait) (%d)" % n)
	var tank: Dictionary = pm.hero_equipment(save, "Tank")
	check(String(tank.get("arme", {}).get("type", "")) == "Hache (2 mains)", "le Tank porte la 2 mains")
	check(not tank.has("bouclier"), "son bouclier est retiré (règle 2 mains)")
	var mage: Dictionary = pm.hero_equipment(save, "Mage")
	check(String(mage.get("bouclier", {}).get("name", "")) == "Écu usé",
		"la rondache retirée n'est PAS passée au Mage (écart 20 vs 15 exclu)")
	check(String(mage.get("arme", {}).get("name", "")) == "Bâton du Mage", "l'arme du Mage ne change pas")
	var inv: Array = save["inventory"]
	var inv_names: PackedStringArray = []
	for it: Dictionary in inv:
		inv_names.append(String(it.get("name", "")))
	check(inv_names.size() == 2 and "Rondache" in inv_names and "Hache courte" in inv_names,
		"la rondache ET l'ancienne hache (remplacée) attendent dans l'inventaire — aucun passage au Mage")


func _test_stuff_insuffisant(pm: Node) -> void:
	print("stuff libre insuffisant : rien ne bouge :")
	var save: Dictionary = _new_save(pm)
	_equipe(pm, save, "Tank", {"arme": _arme(80, "Lame maîtresse")})
	_equipe(pm, save, "Mage", {"arme": _arme(50, "Bâton du Mage")})
	save["inventory"] = [_arme(10, "Gourdin"), _arme(30, "Dague ébréchée")]
	var n: int = pm.auto_equip(save)
	check(n == 0, "aucun objet posé (%d)" % n)
	check(String((pm.hero_equipment(save, "Tank") as Dictionary).get("arme", {}).get("name", "")) == "Lame maîtresse",
		"le Tank garde sa lame")
	check((save["inventory"] as Array).size() == 2, "inventaire inchangé (aucune perte)")


func _test_equipes_incompletes(pm: Node) -> void:
	print("équipes incomplètes :")
	var save: Dictionary = _new_save(pm)
	pm.rebuild_team(save, ["Tank"])
	save["heroes_unlocked"] = ["Tank"]
	pm.ensure_roster(save)
	save["inventory"] = []
	_equipe(pm, save, "Tank", {"arme": _arme(60, "Lame du Tank"), "bouclier": _item("Bouclier", 10, "Rondache")})
	save["inventory"] = [_item("Bouclier", 30, "Grand écu libre")]
	var n: int = pm.auto_equip(save)
	check(n == 1, "le héros seul de l'équipe est servi (%d)" % n)
	check(String((pm.hero_equipment(save, "Tank") as Dictionary).get("bouclier", {}).get("name", "")) == "Grand écu libre",
		"son bouclier amélioré est posé")
	var inv: Array = save["inventory"]
	check(inv.size() == 1 and String(inv[0].get("name", "")) == "Rondache", "l'ancien bouclier est dans l'inventaire")
