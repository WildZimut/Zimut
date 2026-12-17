extends SceneTree
## Combats plus spectaculaires (Vibe) : réactions élémentaires entre altérations
## (poison + brûlure → combustion…) et enchaînement de sorts (combo de tour).
##   godot --headless --path . -s tests/test_spectacle_vibe.gd
var fails: int = 0
var events: Array = []
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _kinds() -> Array:
	var out: Array = []
	for ev: Array in events:
		out.append(ev[0])
	return out
func _place(gm: Node, e: Dictionary, c: Vector2i) -> void:
	if gm.grid[e["y"]][e["x"]] == e:
		gm.grid[e["y"]][e["x"]] = null
	e["x"] = c.x
	e["y"] = c.y
	gm.grid[c.y][c.x] = e

func _boot() -> void:
	# En mode -s, attendre les autoloads requis par les vues du bestiaire.
	var combat: GDScript = load("res://scripts/Combat.gd")
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.fx.connect(func(k: String, d: Dictionary) -> void: events.append([k, d]))
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.init_grid()
	gm.init_entities()
	var hero: Dictionary = gm.players[0]
	var foe: Dictionary = gm.enemies[0]
	foe["max_pv"] = 10000
	foe["current_pv"] = 10000
	foe["statuses"] = []
	hero["fx"] = {}
	hero["spells"] = gm._build_spells(String(hero["classe"]), 20)
	# un ennemi à portée de tir du héros
	var hp: Vector2i = gm.pos_of(hero)
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var c := Vector2i(hp.x + dx, hp.y + dy)
			if combat.manhattan(hp, c) == 2 and gm.is_free(c):
				_place(gm, foe, c)
				dy = 99
				break

	# ── Réactions élémentaires (logique pure, déterministe) ──
	var e: Dictionary = {"statuses": []}
	check(combat.elemental_reaction(e).is_empty(), "aucune altération : pas de réaction")
	combat.add_status(e, "poison", 3, 10.0)
	check(combat.elemental_reaction(e).is_empty(), "poison seul : pas de réaction")
	combat.add_status(e, "burn", 2, 20.0)
	var rx: Dictionary = combat.elemental_reaction(e)
	check(String(rx.get("id", "")) == "combustion", "poison + brûlure → combustion")
	check(int(rx.get("dmg", 0)) == 60, "combustion : (10 + 20) × 2 = 60 (%d)" % int(rx.get("dmg", 0)))
	check((rx.get("consume", []) as Array).has("burn") and (rx.get("consume", []) as Array).has("poison"), "combustion consomme poison et brûlure")
	# En jeu, la combustion consomme poison et brûlure : on repart d'une cible brûlée qui saigne.
	var eb: Dictionary = {"statuses": []}
	combat.add_status(eb, "burn", 2, 20.0)
	combat.add_status(eb, "bleed", 2, 8.0)
	check(String(combat.elemental_reaction(eb).get("id", "")) == "hemorragie", "brûlure + saignement → hémorragie ardente")
	combat.add_status(e, "bleed", 2, 8.0)
	check(String(combat.elemental_reaction(e).get("id", "")) == "combustion", "poison + brûlure + saignement : la combustion passe en premier (ordre de priorité)")
	var e2: Dictionary = {"statuses": []}
	combat.add_status(e2, "slow", 2, 2.0)
	combat.add_status(e2, "burn", 2, 15.0)
	rx = combat.elemental_reaction(e2)
	check(String(rx.get("id", "")) == "choc_thermique" and int(rx.get("dmg", 0)) == 30, "ralentissement + brûlure → choc thermique (15 × 2 = 30)")

	# ── Réactions via _apply_status (dégâts immédiats, statuts consommés, fx) ──
	events.clear()
	gm._apply_status(hero, foe, "poison", 3, 10.0)
	check(not _kinds().has("reaction"), "poison appliqué seul : pas de réaction")
	check(combat.has_status(foe, "poison"), "poison bien appliqué")
	var pv0: int = int(foe["current_pv"])
	gm._apply_status(hero, foe, "burn", 2, 20.0)
	check(_kinds().has("reaction"), "poison + brûlure → événement « reaction » émis")
	check(pv0 - int(foe["current_pv"]) == 60, "combustion : 60 dégâts immédiats (%d)" % (pv0 - int(foe["current_pv"])))
	check(not combat.has_status(foe, "poison") and not combat.has_status(foe, "burn"), "combustion a consommé les deux statuts")
	gm._apply_status(hero, foe, "bleed", 2, 8.0)
	gm._apply_status(hero, foe, "burn", 2, 20.0)
	check(combat.has_status(foe, "burn") and not combat.has_status(foe, "bleed"), "hémorragie ardente : saignement consommé, brûlure conservée")

	# ── Enchaînement : bonus de dégâts (simulation déterministe) ──
	var att: Dictionary = {"force": 100, "intelligence": 0, "agility": 0, "x": 0, "y": 0, "fx": {}, "statuses": [], "chain": 1}
	var tgt: Dictionary = {"defense": 0, "x": 2, "y": 0, "facing": Vector2i(0, 0), "fx": {}, "statuses": [], "current_pv": 1000, "max_pv": 1000}
	var d1: int = int(combat.calc_damage(att, tgt, 100.0, "phys", 0.0, false, true)["dmg"])
	att["chain"] = 4
	var d4: int = int(combat.calc_damage(att, tgt, 100.0, "phys", 0.0, false, true)["dmg"])
	check(absi(d4 - roundi(float(d1) * 1.15)) <= 1, "enchaînement x4 : +15 %% de dégâts (%d → %d)" % [d1, d4])
	att["chain"] = 99
	var d99: int = int(combat.calc_damage(att, tgt, 100.0, "phys", 0.0, false, true)["dmg"])
	check(absi(d99 - roundi(float(d1) * 1.25)) <= 1, "enchaînement plafonné à +25 %% (%d)" % d99)

	# ── Enchaînement en combat : cast_spell incrémente « chain » ──
	hero["current_pa"] = 20
	hero["current_pm"] = 6
	hero["casts"] = {}
	hero["chain"] = 0
	gm.active_entity = hero
	var cast: Dictionary = {}
	for s: Dictionary in hero["spells"]:
		for dy2: int in range(-4, 5):
			for dx2: int in range(-4, 5):
				var c2 := Vector2i(hp.x + dx2, hp.y + dy2)
				if gm._in_bounds(c2) and gm.validate_cast(hero, s, c2) == "":
					cast = {"spell": s, "cell": c2}
	if not cast.is_empty():
		check(gm.cast_spell(hero, cast["spell"], cast["cell"]), "premier sort lancé (%s)" % String((cast["spell"] as Dictionary)["name"]))
		check(int(hero.get("chain", -1)) == 1, "chain = 1 après le premier sort")
		hero["current_pa"] = 20
		hero["current_pm"] = 6
		hero["casts"] = {}
		if gm.cast_spell(hero, cast["spell"], cast["cell"]):
			check(int(hero["chain"]) == 2, "chain = 2 après le deuxième sort")
		else:
			check(false, "le même sort peut être relancé (casts remis à zéro)")
	else:
		check(false, "aucun sort lançable trouvé pour le test")

	# ── Bonus de fin de tour : chaîne ≥ 3 → +1 PM au tour suivant ──
	hero["chain"] = 3
	hero["statuses"] = []
	gm.active_entity = hero
	gm.end_current_turn()
	await create_timer(0.5).timeout
	check(combat.has_status(hero, "pm_up") and combat.status_value(hero, "pm_up") == 1.0, "fin de tour avec enchaînement x3 : statut pm_up +1")
	# _begin_turn remet la chaîne à zéro
	gm._begin_turn(hero)
	check(int(hero.get("chain", -1)) == 0, "_begin_turn remet chain à 0")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
