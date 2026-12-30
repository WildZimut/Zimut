extends "res://tests/test_phase6_sylve.gd"
## godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20
## Ajouter le mode puis la taille (ex. -- 5 auto 3). Chaque classe mène une
## équipe avec ses voisines dans ACTIVE_CLASSES. Mesures par équipe entière.
## Quatrième argument « palier » : groupe errant de référence sur les mêmes
## reliefs, niveau 10 en solo/duo et 20 en trio, même tirage de butin par niveau.
## « palier_carte » reprend en plus les PV renforcés en ISO. « palier » reste
## disponible pour comparer les relevés historiques sans ce multiplicateur.
## Moteur sans animation. Départs tirés par init_entities sur les obstacles du lieu,
## sans le second tirage de placement ni le choix manuel de départ ISO.
## Témoin facultatif « mono » : l'IA conserve ses déplacements mais ne dispose
## que de l'attaque la plus employée de sa classe sur la série du 29 décembre.
const SINGLE := {
	"Assassin":"Lame fatale", "Chasseur":"Tir précis", "Heal":"Éclair sacré",
	"Mage":"Boule de feu", "Sylvain":"Ronce", "Tank":"Coup de bouclier",
}

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	var args := OS.get_cmdline_user_args()
	var mode := args[1] if args.size() > 1 and args[1] != "" else "auto"
	if mode not in ["auto", "mono", "sans_annonce"]:
		printerr("Modes acceptés : auto, mono, sans_annonce")
		quit(2)
		return
	var mono := mode == "mono"
	var size := clampi(int(args[2]), 1, 3) if args.size() > 2 else 1
	var roaming_level := 0
	var map_hp := args.size() > 3 and args[3] == "palier_carte"
	if args.size() > 3 and args[3] in ["palier", "palier_carte"]:
		roaming_level = HeroUnlock.THIRD_SLOT_LEVEL if size == 3 else HeroUnlock.SECOND_SLOT_LEVEL
	var count := clampi(int(args[0]), 1, 100) if not args.is_empty() else 1
	ai = (load("res://scripts/TurnManager.gd") as GDScript).new()
	ai.game_manager = gm
	gm.auto_mode = true
	var ic: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	var aw: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var terrain: GDScript = load("res://scripts/AdventureTerrain.gd")
	var world: Dictionary = terrain.zone_terrain("foret_sylve")
	var groups := {}
	for i in range(1 if mode == "sans_annonce" else 3):
		var spot: Vector3 = aw.cell_center(terrain.parse(SITES[i].trim_prefix("foret_sylve,")))
		var arena: Dictionary = ic.layout(world, ic.best_center(world, spot))
		for iso in [false, true]:
			for hero: String in HeroUnlock.ACTIVE_CLASSES:
				var classes := HeroUnlock.ACTIVE_CLASSES
				var allies := []
				for offset in range(1, size):
					allies.append(classes[(classes.find(hero) + offset) % classes.size()])
				var label := "+".join([hero] + allies)
				for sample in range(1, count + 1):
					gm._uid_counter = 0
					setup(i, iso, hero, sample, arena if iso else {}, allies, roaming_level)
					# Le groupe est déjà au plafond héros + 1. Comme dans
					# IsoCombat._start_on_map, seuls les ennemis ordinaires sont renforcés.
					if map_hp and iso:
						for enemy: Dictionary in gm.enemies:
							if not enemy.has("sylve_role"):
								enemy.max_pv = roundi(float(enemy.max_pv) * float(ic.ENEMY_HP_ISO))
								enemy.current_pv = enemy.max_pv
					ai._focus.clear()
					var max_hp := 0
					for player: Dictionary in gm.players:
						check(player.level == (roaming_level if roaming_level > 0 else (3 if i == 2 else 2)), "niveau du héros")
						max_hp += int(player.max_pv)
						if mono:
							for j in range(player.spells.size() - 1, -1, -1):
								if player.spells[j].name != SINGLE[player.classe]:
									player.spells.remove_at(j)
							check(player.spells.size() == 1, "témoin introuvable " + player.classe)
					var enemy_count: int = gm.enemies.size()
					var log_spells := {}
					var charges := 0
					var start_us := Time.get_ticks_usec()
					var idle := 0
					var decisions := 0
					var combos := 0
					var combo_choices := 0
					var terrain_choices := 0
					var reactions := 0
					var invalid := 0
					gm.start_battle()
					var turns := 0
					var returns := 0
					while not gm.game_over and gm.turn_count <= 40 and turns < 300:
						turns += 1
						var unit: Dictionary = gm.active_entity
						var actions := 0
						var acted := false
						var last_cell := Vector2i(-1, -1)
						for step in range(14):
							if unit.is_empty() or gm.game_over or not gm.is_alive(unit) or Combat.has_status(unit, "stun"):
								break
							# Masquer l’information pendant la décision seulement. La charge
							# garde sa trajectoire et sa résolution réelles dans les trois modes.
							var saved_dangers: Array = gm.dangers
							if mode == "sans_annonce" and unit.entity_type == "Player":
								gm.dangers = saved_dangers.filter(func(d: Dictionary) -> bool: return not d.has("charge"))
							var action: Dictionary = ai.plan(unit, acted, last_cell)
							gm.dangers = saved_dangers
							if action.is_empty():
								break
							if action.type == "move":
								var start: Vector2i = gm.pos_of(unit)
								if not gm.try_move(unit, action.cell):
									invalid += 1
									break
								if last_cell == action.cell and unit.entity_type == "Player":
									returns += 1
								last_cell = start
							else:
								last_cell = Vector2i(-1, -1)
								var target: Dictionary = gm.entity_at(action.cell)
								var combo := false
								if unit.entity_type == "Player":
									var parsed := Combat.parse(action.spell)
									if parsed.kind == "attack":
										for hit: Dictionary in gm._attack_targets(unit, parsed, action.cell, action.spell):
											if not gm.synergy_hint(unit, action.spell, hit).is_empty():
												combo = true
												break
								var reaction: bool = not gm.terrain_hint(unit, action.cell, action.spell).is_empty()
								if unit.entity_type == "Player":
									combo_choices += int(combo or could_combo(unit))
									terrain_choices += int(reaction or could_react(unit))
								if not gm.cast_spell(unit, action.spell, action.cell):
									invalid += 1
									break
								if unit.entity_type == "Player":
									combos += int(combo)
									reactions += int(reaction)
								if not target.is_empty() and target.team != unit.team:
									ai._focus[unit.team] = target.uid
								if unit.entity_type == "Player":
									log_spells[action.spell.name] = int(log_spells.get(action.spell.name, 0)) + 1
								if action.spell.get("boar_charge", false):
									charges += 1
								acted = true
							actions += 1
							check(unit.current_pm >= 0 and unit.current_pa >= 0, "budget négatif")
						if unit.get("entity_type") == "Player":
							decisions += actions
							idle += int(actions == 0)
						if not gm.game_over and not gm.active_entity.is_empty():
							if not gm.pending_danger_of(unit):
								ai._pivot_toward_foe(unit)
							ai._maybe_prepare(unit)
							gm.end_current_turn()
						# Rendre les minuteries d'animation caduques avant d'avancer à la main.
						gm._epoch += 1
						gm.advance_turn()
					var elapsed := Time.get_ticks_usec() - start_us
					var key := "%d/%s/%s" % [i, "iso" if iso else "classique", label]
					var hp := 0
					for player: Dictionary in gm.players:
						hp += maxi(0, player.current_pv)
					if not groups.has(key):
						groups[key] = []
					check(invalid == 0, "action refusée " + key)
					var row := {"mode": mode, "map_hp": map_hp and iso, "site": i, "iso": iso, "class": label, "heroes": size, "foes": enemy_count, "roaming_level": roaming_level, "seed": 610 + i + 10 * sample,
						"elapsed_us": elapsed, "idle": idle, "actions": decisions, "invalid": invalid, "combos": combos, "terrain": reactions,
						"combo_choices": combo_choices, "terrain_choices": terrain_choices,
						"rounds": gm.turn_count, "win": gm.victory and gm.game_over, "timeout": not gm.game_over,
						"hp": hp, "max_hp": max_hp, "returns": returns, "charges": charges, "spells": log_spells}
					groups[key].append(row)
					print("P6 ", JSON.stringify(row))
					if not gm.game_over:
						failures += 1
					await process_frame
	var ranges := {}
	for key: String in groups:
		var stats := summarize(key, groups[key])
		print("BILAN ", JSON.stringify(stats))
		var group := key.get_slice("/", 0) + "/" + key.get_slice("/", 1)
		var rates: Array = ranges.get(group, [])
		rates.append(stats.win_pct)
		ranges[group] = rates
	for group: String in ranges:
		var rates: Array = ranges[group]
		var gap := float(rates.max()) - float(rates.min())
		print("ÉCART ", group, " · ", gap, " points", " · à examiner" if gap > 15.0 else "")
	ai.free()
	quit(1 if failures else 0)

# Durées murales du moteur sans rendu, distinctes du temps d'image et du temps de jeu.
func summarize(key: String, rows: Array) -> Dictionary:
	var rounds := []
	var us := []
	var casts := {}
	var totals := {"wins": 0, "hp": 0, "idle": 0, "actions": 0, "combos": 0, "terrain": 0, "combo_choices": 0, "terrain_choices": 0, "invalid": 0, "timeouts": 0}
	var n := rows.size()
	var count := 0
	var dominant := ""
	for row: Dictionary in rows:
		rounds.append(row.rounds)
		us.append(row.elapsed_us)
		for title: String in row.spells:
			casts[title] = int(casts.get(title, 0)) + int(row.spells[title])
			count += int(row.spells[title])
			if int(casts[title]) > int(casts.get(dominant, 0)):
				dominant = title
		totals.wins += int(row.win)
		totals.timeouts += int(row.timeout)
		for field: String in ["hp", "idle", "actions", "combos", "terrain", "combo_choices", "terrain_choices", "invalid"]:
			totals[field] += row[field]
	rounds.sort()
	us.sort()
	var k := ceili(n * 0.95) - 1
	var ratio := float(casts.get(dominant, 0)) / maxf(count, 1)
	totals.merge({"group": key, "runs": n, "win_pct": 100.0 * totals.wins / n,
		"rounds_median": (rounds[(n - 1) >> 1] + rounds[n >> 1]) * 0.5, "rounds_p95": rounds[k],
		"ms_median": (us[(n - 1) >> 1] + us[n >> 1]) / 2000.0, "ms_p95": us[k] / 1000.0,
		"spells": casts.size(), "dominant": dominant, "share": ratio, "over_70": ratio > 0.70})
	return totals

# Une occasion = un lancement pour lequel au moins une option était jouable
# depuis cette case, avant consommation des PA. Pas de déplacement hypothétique.
func could_combo(unit: Dictionary) -> bool:
	for spell: Dictionary in unit.spells:
		if gm.has_synergy_target(unit, spell):
			return true
	return false


func could_react(unit: Dictionary) -> bool:
	if gm.terrain.is_empty():
		return false
	for spell: Dictionary in unit.spells:
		var p := Combat.parse(spell)
		if Combat.terrain_element(spell, p).is_empty() or spell.cost_pa > unit.current_pa:
			continue
		for cell: Vector2i in gm.spell_range_cells(unit, spell):
			if gm.validate_cast(unit, spell, cell, true) == "" and not gm.terrain_hint(unit, cell, spell).is_empty():
				return true
	return false
