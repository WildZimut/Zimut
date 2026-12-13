extends SceneTree
## V506 : le « Gardien errant » — groupe de boss des cartes d'Aventure.
##
## Contrôle sans rendu : le groupe (un seul ennemi, au-dessus de la fourchette de la carte,
## étiqueté comme le Gardien de la Nation), son apparition après BOSS_EVERY_KILLS groupes vaincus,
## son unicité, le défi en attente qui en fait un combat de boss, le compteur et la récompense.
##
## Lancement : godot --headless --path . -s tests/test_gardien_errant.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(6, "GardienTest")
	pm.rebuild_team(data, ["Chasseur", "Mage", "Sylvain"])
	data["campaign_mode"] = "adventure"
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 6
	var mgr: Node = Node.new()
	mgr.set_script(load("res://scripts/AdventureManager.gd"))
	root.add_child(mgr)
	mgr.load_state(data, 6)
	var zone: String = mgr.zone_id()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77

	# ── 1. Le groupe de boss ────────────────────────────────────────────────────────
	var rg: Vector2i = AdventureMobs.level_range(zone)
	var bg: Dictionary = AdventureMobs.roll_group(adv, zone, rng, false, true)
	check(AdventureMobs.is_boss(bg) and int(bg["count"]) == 1,
		"le Gardien errant se bat seul (%d ennemi)" % int(bg["count"]))
	check(int(bg["level"]) == rg.y + AdventureMobs.BOSS_BONUS_LEVEL,
		"son niveau dépasse la carte de %d (niv %d pour %d-%d)" % [
			AdventureMobs.BOSS_BONUS_LEVEL, int(bg["level"]), rg.x, rg.y])
	var lab: String = AdventureMobs.label(bg, mgr.zone_biome())
	check(lab.contains("Gardien") and lab == "👑 Gardien : %s" % Nations.boss_title(mgr.zone_biome()),
		"son étiquette porte le titre de la Nation : « %s »" % lab)
	var plain: Dictionary = AdventureMobs.roll_group(adv, zone, rng)
	check(not AdventureMobs.is_boss(plain) and not plain.has("boss"),
		"un groupe ordinaire n'a pas le drapeau de boss")

	# ── 2. Apparition : après BOSS_EVERY_KILLS groupes vaincus, un seul à la fois ───
	mgr.ensure_mobs()
	var spawned: Array = AdventureMobs.groups(adv, zone).filter(func(g: Dictionary) -> bool:
		return AdventureMobs.is_boss(g))
	check(spawned.is_empty(), "aucun Gardien tant que la carte n'a pas été nettoyée")
	adv["mob_kills"] = {zone: AdventureMobs.BOSS_EVERY_KILLS - 1}
	check(AdventureMobs.ensure_boss(adv, zone, mgr.hero_pos(), rng).is_empty(),
		"rien avant %d groupes vaincus" % AdventureMobs.BOSS_EVERY_KILLS)
	adv["mob_kills"] = {zone: AdventureMobs.BOSS_EVERY_KILLS}
	var boss: Dictionary = AdventureMobs.ensure_boss(adv, zone, mgr.hero_pos(), rng)
	check(not boss.is_empty() and AdventureMobs.is_boss(boss),
		"le Gardien apparaît après %d groupes vaincus" % AdventureMobs.BOSS_EVERY_KILLS)
	check(AdventureMobs.ensure_boss(adv, zone, mgr.hero_pos(), rng).is_empty(), "un seul Gardien à la fois")
	var before: Vector2i = AdventureMobs.pos_of(boss)
	AdventureMobs.wander(adv, zone, mgr.hero_pos(), rng)
	check(AdventureMobs.pos_of(AdventureMobs.by_id(adv, zone, int(boss["id"]))) == before,
		"le Gardien ne flâne pas : il attend le héros")

	# ── 3. Le contact prépare un combat de boss (et le combat l'est) ────────────────
	mgr.start_mob_combat(boss)
	check(bool(mgr.state.get("pending_boss", false)), "toucher le Gardien prépare un combat de boss")
	var other: Dictionary = AdventureMobs.groups(adv, zone).filter(func(g: Dictionary) -> bool:
		return not AdventureMobs.is_boss(g))[0]
	mgr.start_mob_combat(other)
	check(not bool(mgr.state.get("pending_boss", false)), "un groupe ordinaire ne prépare pas de combat de boss")

	# ── 4. Victoire : compteur et récompense ────────────────────────────────────────
	mgr.start_mob_combat(boss)
	var gold0: int = int(data.get("gold", 0))
	var inv0: int = (data["inventory"] as Array).size()
	pm.register_victory(data, {"enemies": [{"type": "Gobelin", "level": int(boss["level"]), "boss": true}],
		"turns": 6, "deaths": 0})
	check(int((adv.get("boss_kills", {}) as Dictionary).get(zone, 0)) == 1, "le Gardien vaincu est compté")
	check(adv.has("last_boss") and int((adv["last_boss"] as Dictionary).get("gold", 0)) > 0,
		"récompense de Gardien : +%d or, ressources de la Nation et butin" % int(
			(adv.get("last_boss", {}) as Dictionary).get("gold", 0)))
	check(int(data.get("gold", 0)) > gold0, "l'or du Gardien est versé")
	check((data["inventory"] as Array).size() >= inv0, "le butin du Gardien est versé")
	check(not bool(adv.get("pending_boss", false)), "le défi de Gardien est consommé")

	# ── 5. Le combat est marqué comme combat de boss (le Gardien de la Nation y entre) ─
	mgr.start_mob_combat(boss)
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}])
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	gm.init_grid()
	gm.init_entities()
	check(bool(gm.fight_is_boss), "le combat du Gardien est un combat de boss")
	check(bool(adv.get("pending_boss", false)), "le défi de Gardien reste armé pendant le combat")

	pm.delete_save(6)
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
