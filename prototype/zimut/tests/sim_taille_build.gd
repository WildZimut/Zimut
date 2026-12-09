extends SceneTree
## sim_taille_build.gd — Faut-il réduire le nombre de sorts actifs d'un build (10 aujourd'hui) ?
## Combats automatiques (nouvelle IA des deux côtés, comme le mode Auto), héros équipés au hasard,
## chaque héros joue un STYLE (rotation sur les combats) avec la voie conseillée, et emporte les
## N meilleurs sorts de ce style (Styles.suggest).
## Usage : godot --headless --path . -s tests/sim_taille_build.gd -- <N sorts> <niveau> <n combats> [Classe,Classe,Classe] [difficulté] [graine]
## Sortie : une ligne par combat puis « JSON {…} » (victoires, tours, PV, sorts utilisés…).
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var n_sp: int = int(args[0]) if args.size() > 0 else 10
	var lvl: int = int(args[1]) if args.size() > 1 else 30
	var n: int = int(args[2]) if args.size() > 2 else 3
	var team: Array = ["Tank", "Mage", "Heal"]
	if args.size() > 3 and args[3] != "":
		team = Array(args[3].split(","))
	var diff: int = int(args[4]) if args.size() > 4 else 1
	var seed0: int = int(args[5]) if args.size() > 5 else 1000
	var TM: GDScript = load("res://scripts/TurnManager.gd")
	TM.legacy_teams = []
	Engine.time_scale = 16.0
	root.get_node("GameSettings").speed_override = 16.0
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var casts: Dictionary = {}   # uid -> {nom: nombre}
	gm.spell_casted.connect(func(caster: Variant, spell: Variant, _t: Variant, _r: Variant) -> void:
		if typeof(caster) != TYPE_DICTIONARY or typeof(spell) != TYPE_DICTIONARY:
			return
		if String(caster.get("team", "")) != "player" or String(caster.get("entity_type", "")) == "Summon":
			return
		var key: String = String(caster.get("classe", "?"))
		if not casts.has(key):
			casts[key] = {}
		var sn: String = String(spell.get("name", "?"))
		casts[key][sn] = int(casts[key].get(sn, 0)) + 1)
	var res: Dictionary = {"n_sorts": n_sp, "niveau": lvl, "equipe": ",".join(team), "diff": diff, "combats": 0,
		"victoires": 0, "tours": 0, "pv": 0.0, "tombes": 0, "equipes": 0, "utilises": 0, "lancers": 0, "timeouts": 0}
	for k in range(n):
		seed(seed0 + k)
		casts.clear()
		var data: Dictionary = pm.new_game(4, "Sim")
		pm.rebuild_team(data, team)
		for c in team:
			var e: Dictionary = pm._new_entry(lvl)
			data["roster"][c] = e
		pm.ensure_roster(data)
		data["heroes_unlocked"] = pm.class_names()
		data["victories"] = 3 * k
		data["difficulty"] = diff
		data["diff_v"] = root.get_node("GameSettings").DIFFICULTY_VERSION
		data["gold"] = 1000000
		var styles_used: Array[String] = []
		for c in team:
			var e2: Dictionary = pm.roster_entry(data, c)
			e2["auto"] = true
			e2["voie_auto"] = true
			pm.refit_capital(data, c)
			var sts: Array = Styles.list(c)
			var st: Dictionary = sts[(k + team.find(c)) % sts.size()]
			styles_used.append(String(st["id"]))
			var voies: Array = st["voies"]
			if lvl >= Voies.UNLOCK_LEVEL and not voies.is_empty():
				pm.choose_voie(data, c, String(voies[0]))
				Voies.auto_spend(data, c)
				if lvl >= Voies.ADV_LEVEL:
					var best: String = ""
					for ad: Dictionary in Voies.adv_list(c, String(voies[0])):
						if best == "" or String(ad["style"]) == String(st["id"]):
							best = String(ad["id"])
					if best != "":
						pm.choose_adv(data, c, best)
						Voies.auto_spend(data, c)
			var rows: Array = pm.spells_of(c)
			var pick: Array[String] = Styles.suggest(c, String(st["id"]), Builds.unlocked_spell_names(data, c), rows, n_sp)
			Builds.set_active_spells(data, c, pick)
		for _i in range(4):
			for it in pm._roll_loots(lvl, false):
				data["inventory"].append(it)
		pm.auto_equip(data)
		gm.active_save = data
		gm.active_slot = 4
		var ct: Array = []
		for c2 in team:
			ct.append({"classe": c2})
		gm.set_custom_team(ct)
		gm.auto_mode = true
		var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		var t0: int = Time.get_ticks_msec()
		while not gm.game_over and Time.get_ticks_msec() - t0 < 240000:
			await create_timer(0.5).timeout
		var hp_now: float = 0.0
		var hp_max: float = 0.0
		var fallen: int = 0
		for e0 in gm.players:
			if e0.get("team", "") == "player" and e0.get("entity_type", "") != "Summon":
				hp_now += maxf(0.0, float(e0.get("current_pv", 0)))
				hp_max += float(e0.get("max_pv", 1))
				if int(e0.get("current_pv", 0)) <= 0:
					fallen += 1
		fallen += maxi(0, team.size() - gm.players.filter(func(x: Dictionary) -> bool: return x.get("team", "") == "player" and x.get("entity_type", "") != "Summon").size())
		var pct: float = 100.0 * hp_now / maxf(1.0, hp_max) if gm.victory else 0.0
		var used_txt := PackedStringArray()
		for c3 in team:
			var eq_n: int = Builds.active_spells(data, c3).size()
			var cs: Dictionary = casts.get(c3, {})
			var tot: int = 0
			for v in cs.values():
				tot += int(v)
			res["equipes"] += eq_n
			res["utilises"] += cs.size()
			res["lancers"] += tot
			used_txt.append("%s %d/%d (%d lancers)" % [c3, cs.size(), eq_n, tot])
		res["combats"] += 1
		if gm.victory:
			res["victoires"] += 1
		if not gm.game_over:
			res["timeouts"] += 1
		res["tours"] += int(gm.turn_count)
		res["pv"] += pct
		res["tombes"] += fallen
		print("combat %d [%s] : %s en %d tours, PV %d %%, tombés %d · sorts utilisés : %s" % [k, ",".join(styles_used),
			"VICTOIRE" if gm.victory else ("DÉFAITE" if gm.game_over else "TIMEOUT"), gm.turn_count, int(pct), fallen, ", ".join(used_txt)])
		main.queue_free()
		await create_timer(0.3).timeout
		gm.game_over = false
	print("JSON " + JSON.stringify(res))
	pm.delete_save(4)
	quit(0)
