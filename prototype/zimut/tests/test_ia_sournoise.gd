extends SceneTree
## V475 : l'IA ennemie joue plus sournois — elle cherche le dos de sa cible, prend le héros en
## tenaille avec ses alliés, projette sa cible contre un obstacle (dégâts de choc), s'acharne sur
## le héros isolé de son équipe et se dégage quand un tireur se retrouve collé au contact.
##
## Lancement : godot --headless --path . -s tests/test_ia_sournoise.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell_named(list: Array, wanted: String) -> Dictionary:
	for s: Dictionary in list:
		if String(s.get("name", "")) == wanted:
			return s
	return {}


## Éloigne du centre les unités qui ne participent pas au cas testé : elles ne doivent compter ni
## comme allié proche, ni comme case occupée dans la zone étudiée.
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
	# Les données (classes, sorts) sont chargées par DataLoader de façon asynchrone.
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées")
	gm.active_save = {"difficulty": 2}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	# V504 : le terrain (hautes herbes +6, eau -4) est tiré au hasard à chaque combat ; les notes de
	# case testées ici doivent être reproductibles, sinon la marge du contournement varie au hasard.
	gm.terrain.clear()
	var tm: Node = (load("res://scripts/TurnManager.gd") as GDScript).new()
	tm.game_manager = gm
	tm.legacy_teams = []
	tm._cur_smart = false

	var heroes: Array = gm.entities_of_team("player")
	var foe: Dictionary = gm.enemies[0]
	foe["uid"] = 3001                       # 3001 % 3 == 1 → prudent : branches de personnalité neutres
	var by_class: Dictionary = {}
	for h: Dictionary in heroes:
		h["current_pv"] = int(h["max_pv"])
		by_class[String(h.get("classe", ""))] = h
	var tank: Dictionary = by_class.get("Tank", {})
	var target: Dictionary = by_class.get("Mage", {})
	check(not tank.is_empty() and not target.is_empty() and by_class.has("Chasseur"), "équipe de test : Tank, Mage, Chasseur")
	check(tm._trait(foe) == "cautious", "l'ennemi joue la personnalité prudente (neutre ici)")

	var tir_precis: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Tir précis")
	var tir_estoc: Dictionary = _spell_named(gm._build_spells("Chasseur", 100), "Tir d'estoc")
	check(not tir_precis.is_empty() and not tir_estoc.is_empty(), "sorts de test trouvés (Tir précis, Tir d'estoc)")
	if tir_precis.is_empty() or tir_estoc.is_empty():
		print("ÉCHECS : ", fails)
		quit(1)
		return
	foe["spells"] = [tir_precis]
	var p_precis: Dictionary = Combat.parse(tir_precis)
	var p_estoc: Dictionary = Combat.parse(tir_estoc)
	check(int(p_estoc["push"]) > 0, "Tir d'estoc lue comme une poussée (%d case)" % int(p_estoc["push"]))

	# 1. Contournement : frapper dans le dos (×1,25 aux dégâts) vaut plus que frapper de face.
	_park(gm, [foe, target])
	var tpos := Vector2i(5, 5)
	target["facing"] = Vector2i(1, 0)        # la cible regarde vers l'est
	gm._teleport_entity(target, tpos)
	gm._teleport_entity(foe, tpos + Vector2i(-2, 0))
	var back_hit: float = tm._score_cast(foe, tir_precis, p_precis, tpos)
	gm._teleport_entity(foe, tpos + Vector2i(2, 0))
	var front_hit: float = tm._score_cast(foe, tir_precis, p_precis, tpos)
	check(back_hit > front_hit + 1.0, "frapper dans le dos vaut plus cher que de face (%.1f > %.1f)" % [back_hit, front_hit])

	# 2. Poussée contre un obstacle : les dégâts de choc rendent le sort plus attractif.
	gm._teleport_entity(foe, tpos + Vector2i(-2, 0))
	foe["spells"] = [tir_estoc]
	var free_push: float = tm._score_cast(foe, tir_estoc, p_estoc, tpos)
	gm.obstacles[tpos + Vector2i(1, 0)] = "Rocher"
	var wall_push: float = tm._score_cast(foe, tir_estoc, p_estoc, tpos)
	gm.obstacles.erase(tpos + Vector2i(1, 0))
	check(wall_push > free_push + 8.0, "repousser la cible contre un mur vaut plus (%.1f > %.1f)" % [wall_push, free_push])

	# 3. Déplacement : la case qui prend la cible à revers est préférée à la même distance.
	foe["spells"] = [tir_precis]
	var dmap: Dictionary = {}
	dmap[tpos + Vector2i(-1, 0)] = 3
	dmap[tpos + Vector2i(1, 0)] = 3
	var cell_back: float = tm._cell_score(foe, tpos + Vector2i(-1, 0), tpos, dmap, 3, 1, 0)
	var cell_front: float = tm._cell_score(foe, tpos + Vector2i(1, 0), tpos, dmap, 3, 1, 0)
	check(cell_back > cell_front + 4.0, "à distance égale, il contourne (%.1f > %.1f)" % [cell_back, cell_front])

	# 4. Tenaille : rejoindre un allié déjà au contact de la cible est recherché.
	var mate: Dictionary = gm.enemies[1]
	_park(gm, [foe, mate, target])
	gm._teleport_entity(target, tpos)
	gm._teleport_entity(mate, tpos + Vector2i(0, -1))
	var flank: float = tm._cell_score(foe, tpos + Vector2i(-1, 0), tpos, dmap, 3, 1, 0)
	gm._teleport_entity(mate, Vector2i(0, 3))
	var alone: float = tm._cell_score(foe, tpos + Vector2i(-1, 0), tpos, dmap, 3, 1, 0)
	check(flank > alone + 1.0, "il vient prendre la cible en tenaille (%.1f > %.1f)" % [flank, alone])

	# 5. Ciblage : à portée comparable, le héros isolé de son équipe passe en premier
	#    (le Mage est accompagné du Chasseur, le Tank est seul et un peu plus loin).
	var chasseur: Dictionary = by_class["Chasseur"]
	for h: Dictionary in heroes:
		h["current_pv"] = int(h["max_pv"])
	_park(gm, [foe, tank, target, chasseur])
	gm._teleport_entity(foe, Vector2i(4, 4))
	gm._teleport_entity(tank, Vector2i(5, 0))
	gm._teleport_entity(chasseur, Vector2i(2, 6))
	gm._teleport_entity(target, Vector2i(2, 7))
	check(Combat.manhattan(gm.pos_of(chasseur), gm.pos_of(target)) <= 2, "le Mage reste accompagné")
	var picked: Dictionary = tm._pick_target(foe)
	check(int(picked.get("uid", -1)) == int(tank["uid"]), "il vise le héros isolé (%s)" % String(picked.get("classe", "?")))

	# 6. Tireur coincé au contact : sans PA, il se dégage au lieu de rester collé.
	foe["spells"] = [tir_precis]
	foe["current_pa"] = 0
	foe["current_pm"] = 3
	foe["casts"] = {}
	_park(gm, [foe, target])
	gm._teleport_entity(foe, Vector2i(4, 4))
	gm._teleport_entity(target, Vector2i(5, 4))
	check(tm._wants_distance(foe), "le tireur préfère rester à distance (portée %d)" % tm._attack_range(foe))
	check(tm._foe_adjacent(foe), "un héros est au contact")
	var escape: Dictionary = tm.plan(foe)
	check(not escape.is_empty() and String(escape["type"]) == "move", "coincé au contact, il se dégage")
	if not escape.is_empty() and String(escape["type"]) == "move":
		var gap: int = Combat.manhattan(escape["cell"], gm.pos_of(target))
		check(gap >= 2, "la case de dégagement n'est plus au contact (écart %d)" % gap)

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
