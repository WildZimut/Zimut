extends SceneTree
## V561 — Champion et Magnétiseur (héros en armure de Fer, débloqués au niveau 25 du joueur),
## mécaniques ruée / élan / échange / armure arrachée, Géomancien de retour au Tissu.
## Lancement : godot --headless --path . -s tests/test_champion_magnetiseur.gd
var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell(caster: Dictionary, nm: String) -> Dictionary:
	for s: Dictionary in caster["spells"]:
		if String(s["name"]) == nm:
			return s
	return {}


func _place(gm: Node, e: Dictionary, c: Vector2i) -> void:
	if gm.grid[int(e["y"])][int(e["x"])] == e:
		gm.grid[int(e["y"])][int(e["x"])] = null
	e["x"] = c.x
	e["y"] = c.y
	gm.grid[c.y][c.x] = e


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	await process_frame
	var CR: GDScript = load("res://scripts/ClassRules.gd")
	var CB: GDScript = load("res://scripts/Combat.gd")
	var CI: GDScript = load("res://scripts/ClassInfo.gd")
	var EV: GDScript = load("res://scripts/EntityView.gd")
	var VO: GDScript = load("res://scripts/Voies.gd")
	var SI: GDScript = load("res://scripts/SpellIcons.gd")
	var HU: GDScript = load("res://scripts/HeroUnlock.gd")
	# ── Classes ───────────────────────────────────────────────────────────────
	for c: String in ["Champion", "Magnétiseur"]:
		check(CR.CLASSES.has(c), "classe déclarée : " + c)
		check(int(CR.CLASSES[c].get("unlock_level", 0)) == 25, c + " : déblocage au niveau 25")
		check(CI.INFO.has(c), c + " : fiche ClassInfo")
		check(pm.CLASS_ORDER.has(c), c + " : dans l'ordre des classes")
		check(ResourceLoader.exists("res://assets/sprites/players/%s.png" % EV.sprite_key(c)), c + " : sprite")
		for suf: String in ["_back", "_attack", "_attack_2", "_cast", "_cast_2", "_idle_2", "_back_attack", "_back_cast_2"]:
			check(ResourceLoader.exists("res://assets/sprites/players/%s%s.png" % [EV.sprite_key(c), suf]), c + " : pose " + suf)
		check((VO.list(c) as Array).size() == 2, c + " : deux voies")
	check(String(CR.CLASSES["Géomancien"]["aff"]["defense"]) == "B", "Géomancien : Défense repassée en B (Tissu)")
	# ── Sorts : chaque sort d'attaque a un effet reconnu ──────────────────────
	var n_sorts: Dictionary = {"Champion": 0, "Magnétiseur": 0}
	var bad: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string("res://data/sorts.txt").split("\n"):
		var cols: PackedStringArray = line.split(",")
		if cols.size() < 8 or not n_sorts.has(cols[0]):
			continue
		n_sorts[cols[0]] = int(n_sorts[cols[0]]) + 1
	for c: String in ["Champion", "Magnétiseur"]:
		check(int(n_sorts[c]) >= 40, "%s : %d sorts (base + classes avancées)" % [c, int(n_sorts[c])])
	for c: String in ["Champion", "Magnétiseur"]:
		for sp: Dictionary in gm._build_spells(c, 100):
			var p: Dictionary = CB.parse(sp)
			if String(sp.get("spell_type", "")) == "Attaque" and int(p["dmg"]) <= 0 and (p["debuffs"] as Array).is_empty():
				bad.append(String(sp["name"]))
			if SI.texture_for(String(sp["name"])) == null:
				bad.append(String(sp["name"]) + " (icône)")
	check(bad.is_empty(), "sorts reconnus et illustrés (%s)" % ", ".join(bad))
	var ruee: Dictionary = {"name": "Ruée", "classe": "Champion", "cost_pa": 2, "cost_pm": 0, "range": 4, "effect": "16 dégâts [ruée] [min 2]", "spell_type": "Attaque", "level_required": 1}
	check(bool(CB.parse(ruee).get("dash", false)) and String(CB.parse(ruee)["cast_shape"]) == "line", "[ruée] : fonce en ligne")
	var arr: Dictionary = {"name": "Arrache-armure", "classe": "Magnétiseur", "cost_pa": 3, "cost_pm": 0, "range": 3, "effect": "34 dégâts + -20% défense (2 tours)", "spell_type": "Attaque", "level_required": 8}
	var pa: Dictionary = CB.parse(arr)
	check((pa["debuffs"] as Array).any(func(dd: Dictionary) -> bool: return String(dd["id"]) == "def_down" and int(dd["value"]) == 20), "« -20% défense » : armure arrachée")
	check(String(pa["dtype"]) == "mag", "Magnétiseur : dégâts magiques")
	# ── Déblocage au niveau 25 ────────────────────────────────────────────────
	var d: Dictionary = {"heroes_unlocked": ["Tank", "Mage", "Heal"], "player": {"level": 24, "xp": 0}, "roster": {}}
	check(not HU.is_unlocked(d, "Champion"), "niveau 24 : Champion verrouillé")
	check(not HU.locked_pickable(d).has("Champion") and not HU.locked_pickable(d).has("Magnétiseur"), "héros « à niveau » absents du choix")
	check(HU.unlock_level_for(d, "Magnétiseur") == 25, "niveau requis affiché : 25")
	var pend0: int = HU.pending_unlocks(d)
	d["player"]["level"] = 25
	var got: Array[String] = HU.apply_level_unlocks(d)
	check(got.has("Champion") and got.has("Magnétiseur"), "niveau 25 : Champion et Magnétiseur rejoignent l'équipe")
	check(HU.pending_unlocks(d) >= pend0, "les déblocages au choix ne sont pas consommés")
	check(HU.apply_level_unlocks(d).is_empty(), "pas de double déblocage")
	var fresh: Dictionary = {"heroes_unlocked": [], "player": {"level": 1, "xp": 0}, "roster": {}}
	check(HU.needs_initial_picks(fresh) and not HU.pick_initial(fresh, ["Champion", "Tank", "Mage"]), "Champion non choisissable en début de partie")
	var d2: Dictionary = {"heroes_unlocked": ["Tank", "Mage", "Heal"], "player": {"level": 24, "xp": pm.xp_for_level(24)}, "roster": {}}
	var rep: Dictionary = HU.add_xp(d2, pm.xp_for_level(26) - pm.xp_for_level(24), Callable(pm, "xp_for_level"), Callable(pm, "level_for_xp"))
	check((rep.get("auto_unlocked", []) as Array).size() == 2, "passage au niveau 25 : déblocage automatique signalé (%s)" % str(rep.get("auto_unlocked", [])))
	# ── Combat : ruée, élan, échange ──────────────────────────────────────────
	gm.set_custom_team([{"classe": "Champion"}, {"classe": "Magnétiseur"}, {"classe": "Tank"}])
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	var ch: Dictionary = gm.players[0]
	var mg: Dictionary = gm.players[1]
	var foe: Dictionary = gm.enemies[0]
	for e: Dictionary in gm.players + gm.enemies:
		if gm.grid[int(e["y"])][int(e["x"])] == e:
			gm.grid[int(e["y"])][int(e["x"])] = null
		e["x"] = -10
	var o := Vector2i(2, 4)
	_place(gm, ch, o)
	_place(gm, foe, o + Vector2i(4, 0))
	_place(gm, mg, Vector2i(2, 7))
	foe["current_pv"] = 99999
	foe["max_pv"] = 99999
	gm._begin_turn(ch)
	check(int(ch.get("elan", -1)) == 0, "élan remis à zéro en début de tour")
	gm.current_turn = 0
	ch["current_pa"] = 20
	var pm_before: int = int(ch["current_pm"])
	var rs: Dictionary = _spell(ch, "Ruée")
	check(not rs.is_empty(), "le Champion connaît Ruée")
	var pv0: int = int(foe["current_pv"])
	var ok: bool = gm.cast_spell(ch, rs, gm.pos_of(foe))
	check(ok, "Ruée lancée")
	check(gm.pos_of(ch) == o + Vector2i(3, 0), "ruée : le Champion arrive au contact (%s)" % str(gm.pos_of(ch)))
	check(int(ch["current_pm"]) == pm_before, "ruée : aucun PM dépensé")
	check(int(ch["elan"]) == 3, "élan : 3 cases parcourues")
	check(int(foe["current_pv"]) < pv0, "ruée : la cible est touchée")
	check(is_equal_approx(CB.elan_bonus(ch), 0.15), "élan : +15 %% de dégâts (%.2f)" % CB.elan_bonus(ch))
	ch["elan"] = 20
	check(is_equal_approx(CB.elan_bonus(ch), 0.30), "élan plafonné à +30 %")
	check(CB.elan_bonus(mg) == 0.0, "l'élan est propre au Champion")
	# échange de place (Polarité inversée)
	_place(gm, mg, Vector2i(2, 7))
	_place(gm, foe, Vector2i(5, 7))
	gm._begin_turn(mg)
	gm.current_turn = 0
	mg["current_pa"] = 20
	var pol: Dictionary = _spell(mg, "Polarité inversée")
	check(not pol.is_empty(), "le Magnétiseur connaît Polarité inversée")
	ok = gm.cast_spell(mg, pol, gm.pos_of(foe))
	check(ok and gm.pos_of(mg) == Vector2i(5, 7) and gm.pos_of(foe) == Vector2i(2, 7), "échange : le Magnétiseur et sa cible permutent")
	# armure arrachée appliquée en combat
	var arr_s: Dictionary = _spell(mg, "Arrache-armure")
	if arr_s.is_empty():
		arr_s = arr
	_place(gm, foe, Vector2i(6, 7))
	mg["current_pa"] = 20
	mg["casts"] = {}
	gm.cast_spell(mg, arr_s, gm.pos_of(foe))
	check(CB.has_status(foe, "def_down"), "Arrache-armure : défense réduite")
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
