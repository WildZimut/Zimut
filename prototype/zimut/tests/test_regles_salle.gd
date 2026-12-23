extends SceneTree
## Passe 02 (04) : règles de salle de donjon + numéro de salle permanent.
## Vérifie : une règle par rang (s1/s4 neutres, s2 brume −1 portée, s3 sol glissant 2 PM),
## application au démarrage de la salle (portées réduites, PM plafonnés), reprise d'expédition
## = la règle suit le numéro de salle, annonce « salle n/4 · nom · règle ».
## Lancement : godot --headless --path . -s tests/test_regles_salle.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame

	# ── 1) table des règles : une par rang, s1/s4 neutres
	check((Dungeons.ROOM_RULES as Array).size() == Dungeons.ROOMS, "une entrée de règle par salle")
	check(Dungeons.room_rule(1).is_empty() and Dungeons.room_rule(4).is_empty(), "s1 Vestibule et s4 Gardien : neutres")
	check(String(Dungeons.room_rule(2).get("key", "")) == "brume", "s2 Galerie : brume")
	check(String(Dungeons.room_rule(3).get("key", "")) == "glisse", "s3 Sanctuaire : sol glissant")
	check(Dungeons.room_rule(0).is_empty() and Dungeons.room_rule(9).is_empty(), "hors donjon / rang invalide : aucune règle")

	# ── 2) brume (s2) : toutes les portées baissent d'1 (plancher 1), héros ET ennemis
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Mage"}, {"classe": "Heal"}])
	gm.set_combat_seed(41)
	gm.fight_dungeon_room = 0          # référence hors règle (même tirage ensuite, seule la règle change)
	gm.init_entities()
	var before: Dictionary = {}
	for p: Dictionary in gm.players:
		for s: Dictionary in (p["spells"] as Array):
			before[String(s["name"])] = int(s["range"])
	var e_before: Dictionary = {}
	for s0: Dictionary in ((gm.enemies[0] as Dictionary)["spells"] as Array):
		e_before[String(s0["name"])] = int(s0["range"])
	check(not before.is_empty(), "spells construits")
	gm.fight_dungeon_room = 2          # la salle est posée après init_entities (qui recalcule la salle depuis la sauvegarde)
	gm._apply_room_rules()
	var ok_all: bool = true
	var touched: int = 0
	for p2: Dictionary in gm.players:
		for s2: Dictionary in (p2["spells"] as Array):
			var b: int = int(before[String(s2["name"])])
			if b < 99:
				touched += 1
				if int(s2["range"]) != (1 if b == 1 else b - 1):
					ok_all = false
	check(ok_all, "brume : chaque sort borné perd 1 de portée (plancher 1)")
	check(touched > 0, "des sorts à portée finie sont bien affectés (%d)" % touched)
	var e_ok: bool = true
	for s4: Dictionary in ((gm.enemies[0] as Dictionary)["spells"] as Array):
		var b2: int = int(e_before[String(s4["name"])])
		if b2 < 99 and int(s4["range"]) != (1 if b2 == 1 else b2 - 1):
			e_ok = false
	check(e_ok, "brume : les ennemis subissent la même règle")

	# ── 3) glisse (s3) : PM plafonnés à ROOM_GLIDE_PM au début de chaque tour (PA inchangés)
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}])
	gm.set_combat_seed(42)
	gm.game_over = false
	gm.victory = false
	gm.combat_stats = {}
	gm.turn_count = 1
	gm.current_turn = 0
	gm.active_entity = {}
	gm._turn_index = -1
	gm.turn_order = []
	gm.graveyard = []
	gm.init_grid()
	gm.init_entities()
	gm.fight_dungeon_room = 3
	gm._apply_room_rules()
	gm.start_battle()
	var capped: bool = true
	for e2: Dictionary in gm.all_entities():
		var saved_pm: int = int(e2["current_pm"])
		var saved_pa: int = int(e2["current_pa"])
		gm._begin_turn(e2)
		if int(e2["current_pm"]) > Dungeons.ROOM_GLIDE_PM or int(e2["current_pa"]) != saved_pa:
			capped = false
	check(capped, "sol glissant : au début de son tour, personne n'a plus de %d PM (PA inchangés)" % Dungeons.ROOM_GLIDE_PM)
	var hero: Dictionary = gm.players[0]
	hero["current_pm"] = 99
	gm._begin_turn(hero)
	check(int(hero["current_pm"]) <= Dungeons.ROOM_GLIDE_PM, "sol glissant : le plafond tient même après un bonus externe")

	# ── 4) reprise d'expédition : la règle suit le numéro de salle (aucun état caché)
	var adv: Dictionary = {"dungeon_rooms": {}}
	check(Dungeons.room_rule(Dungeons.current_room(adv, "Forêt")).is_empty(), "expédition non commencée : salle 1 neutre")
	Dungeons.win_room(adv, "Forêt", 0.99, true)
	check(int(Dungeons.current_room(adv, "Forêt")) == 2 and String(Dungeons.room_rule(Dungeons.current_room(adv, "Forêt")).get("key", "")) == "brume",
		"reprise en salle 2 : règle de brume appliquée")
	Dungeons.win_room(adv, "Forêt", 0.99, true)
	check(int(Dungeons.current_room(adv, "Forêt")) == 3 and String(Dungeons.room_rule(Dungeons.current_room(adv, "Forêt")).get("key", "")) == "glisse",
		"reprise en salle 3 : règle de sol glissant appliquée")

	# ── 5) annonces : toast / HUD / préparation affichent salle + règle
	check(String(Dungeons.room_announce(1)) == "salle 1/4 · Vestibule", "annonce s1 : salle + nom, sans règle")
	check(Dungeons.room_announce(2).contains("salle 2/4") and Dungeons.room_announce(2).contains("Galerie")
		and Dungeons.room_announce(2).contains("Brume"), "annonce s2 : salle + nom + règle")
	check(Dungeons.room_announce(3).contains("2 PM"), "annonce s3 : la valeur chiffrée est affichée")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
