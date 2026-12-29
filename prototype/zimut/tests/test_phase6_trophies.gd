extends "res://tests/test_phase6_sylve.gd"

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	var equipped := {}
	for site in [1, 2]:
		setup(site)
		var data: Dictionary = gm.active_save
		var copy := data.duplicate(true)
		copy.campaign_mode = "conquest"
		check(pm._sylve_trophy(copy).is_empty(), "pas de récompense en conquête")
		pm.register_victory(data, {"enemies":gm.fight_enemies, "boss":false})
		var item: Dictionary = data.last_loots.back()
		var slot: String = pm.slot_for_type(item.type)
		check(item.name == ("Bottes de la meute" if site == 2 else "Cape des pins"), "récompense du lieu")
		check(pm.equip_hero_item(data, "Tank", data.inventory.find(item)) == "", "équipable")
		equipped[slot] = item
		data.adventure.pending_challenge = SITES[site]
		data.adventure.completed = []
		check(pm._sylve_trophy(data).is_empty(), "pas de doublon après équipement")
	var effects: Dictionary = ItemRules.aggregate(equipped).fx
	check(effects == {"pine_heal":3, "pack_pm":1} and ItemRules.fx_lines(effects).size() == 2, "effets et description")
	setup(2)
	arrange([Vector2i(2, 2), Vector2i(2, 3), Vector2i(4, 2)])
	var hero: Dictionary = gm.players[0]
	hero.fx = effects
	var hp := int(hero.current_pv)
	var mp := int(hero.current_pm)
	gm._apply_damage(gm.enemies[1], hero, 5, "phys", false, false, true)
	check(hero.current_pv == hp - 5, "tir à distance")
	for i in range(2):
		gm._apply_damage(gm.enemies[0], hero, 5, "phys", false, false, true)
	check(hero.current_pv == hp - 12, "soin de proximité unique")
	gm.active_entity = hero
	for enemy: Dictionary in gm.enemies:
		gm._apply_damage(hero, enemy, 9999, "phys", false, false, true)
	check(hero.current_pm == mp + 1, "deux éliminations, un seul PM")
	pm._rng.seed = 61234
	var before := []
	var eligible := 0
	var duplicates := 0
	var total := 0
	for i in range(1000):
		var items: Array = pm._roll_loots(3)
		before.append(items)
		var names := {}
		for it: Dictionary in items:
			total += 1
			eligible += int(it.level <= 3 and pm.slot_for_type(it.type) != "")
			duplicates += int(names.has(it.name))
			names[it.name] = true
	pm._rng.seed = 61234
	for i in range(1000):
		var sample := {"campaign_mode":"adventure","adventure":{"pending_challenge":SITES[2]}}
		check(not pm._sylve_trophy(sample).is_empty() and pm._sylve_trophy(sample).is_empty(), "objet garanti une fois")
		check(pm._roll_loots(3) == before[i], "tirage générique indépendant")
	print("1000 tirages · objets ", total, " équipables ", eligible, " doublons ", duplicates, " erreurs ", failures)
	quit(int(failures > 0))
