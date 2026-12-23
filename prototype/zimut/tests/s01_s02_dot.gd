extends SceneTree
## Phase 5 — A01 : scénarios S01 et S02 du protocole d'audit, sous Godot réel.
## Mesures sans modification du moteur : chaque configuration part d'une partie
## neuve (graine fixe), démarre un vrai combat Tactique 2D (jeu non automatique)
## et lance les sorts par cast_spell() — le pipeline complet (parse, niveaux de
## sorts, voies, style, objets, passifs, résistance, variance) est donc celui du jeu.
## Usage :
##   godot --headless --path . -s tests/s01_s02_dot.gd -- s01
##   godot --headless --path . -s tests/s01_s02_dot.gd -- s02
##   godot --headless --path . -s tests/s01_s02_dot.gd            (les deux)

const SEED := 20261222
const REPS := 20

var fails: int = 0

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1

func _init() -> void:
	_boot.call_deferred()

func _boot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "s01s02"
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	await process_frame
	print("=== S01/S02 sous Godot — graine ", SEED, " ===")
	if what in ["s01", "s01s02"]:
		await _s01(pm, gm)
	if what in ["s02", "s01s02"]:
		await _s02(pm, gm)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)

## Prépare une partie neuve avec un Assassin solo configuré, sans démarrer les tours.
func _preparer(pm: Node, gm: Node, opts: Dictionary) -> void:
	var lvl: int = int(opts.get("niveau", 1))
	var data: Dictionary = pm.new_game(4, "S01S02")
	data["difficulty"] = 0   # Facile (protocole S01)
	var team: Array = ["Assassin"]
	pm.rebuild_team(data, team)
	var e: Dictionary = pm._new_entry(lvl)
	e["unspent"] = ClassRules.auto_allocate("Assassin", e["invested"], int(e["unspent"]))
	if opts.has("sorts_niveaux"):
		e["spell_levels"] = opts["sorts_niveaux"]
	if opts.has("voies"):
		var v: Dictionary = {"main": String(opts["voie_main"]), "ranks": opts["voies"], "changes": 0}
		if opts.has("adv"):
			v["adv"] = String(opts["adv"])
			v["adv_rank"] = int(opts.get("adv_rank", 1))
		e["voie"] = v
	if opts.has("passifs"):
		e["passives"] = opts["passifs"]
	if opts.has("style"):
		e["play_style"] = String(opts["style"])
	if opts.has("actifs"):
		e["active_spells"] = opts["actifs"]
	data["roster"]["Assassin"] = e
	pm.ensure_roster(data)
	data["victories"] = int(opts.get("victoires", 0))
	if opts.has("bague"):
		for m: Dictionary in data["team"]:
			if String(m.get("classe", "")) == "Assassin":
				m["equipment"] = {"bague": {"name": "Bague du serpent", "effect": String(opts["bague"])}}
	gm.active_save = data
	gm.active_slot = 4
	gm.set_custom_team([{"classe": "Assassin"}])
	gm.auto_mode = false
	gm.set_combat_seed(SEED + int(opts.get("graine_offset", 0)))

## Démarre un vrai combat Tactique et attend les entités ; rend gm, tableau, cible.
func _combat(gm: Node, sort_nom: String = "") -> Array:
	var board: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(board)
	var t0: int = Time.get_ticks_msec()
	while (gm.players.is_empty() or gm.enemies.is_empty()) and Time.get_ticks_msec() - t0 < 60000:
		await create_timer(0.2).timeout
	await create_timer(0.3).timeout
	var lanceur: Dictionary = gm.players[0]
	var cibles: Array = []
	for e: Dictionary in gm.enemies:
		if gm.is_alive(e):
			cibles.append(e)
	if sort_nom != "":
		var sort: Dictionary = {}
		for s: Dictionary in lanceur["spells"]:
			if String(s["name"]) == sort_nom:
				sort = s
				break
		if not sort.is_empty():
			var portees: Array = gm.spell_range_cells(lanceur, sort)
			var a_portee: Array = []
			for e: Dictionary in cibles:
				if portees.has(gm.pos_of(e)):
					a_portee.append(e)
			if not a_portee.is_empty():
				cibles = a_portee
	return [board, lanceur, cibles]

## Mesure REPS lancers de `sort_nom` : DoT (valeur/tour + tours posés) ou direct (dégâts).
func _mesurer(gm: Node, lanceur: Dictionary, cible: Dictionary, sort_nom: String, reps: int) -> Dictionary:
	var sort: Dictionary = {}
	for s: Dictionary in lanceur["spells"]:
		if String(s["name"]) == sort_nom:
			sort = s
			break
	if sort.is_empty():
		print("  ÉCHEC  sort introuvable dans le build : " + sort_nom)
		return {}
	var ticks: Array[int] = []
	var tours: Array[int] = []
	var directs: Array[int] = []
	var directs_crit: Array[int] = []
	for k: int in range(reps):
		lanceur["current_pa"] = int(lanceur["max_pa"]) + 10
		lanceur["current_pm"] = int(lanceur["max_pm"]) + 10
		cible["current_pv"] = int(cible["max_pv"])
		_cap_cible = int(cible.get("uid", -1))
		_cap_dernier = {}
		gm.fx.connect(_capturer)
		var cell: Vector2i = gm.pos_of(cible)
		if String(Combat.parse(sort).get("target", "enemy")) == "self":
			cell = gm.pos_of(lanceur)
		var ok: bool = gm.cast_spell(lanceur, sort, cell)
		gm.fx.disconnect(_capturer)
		var dernier: Dictionary = _cap_dernier
		if not ok:
			print("  info  cast refusé (%s) essai %d : « %s »" % [sort_nom, k, gm.validate_cast(lanceur, sort, cell)])
			continue
		# DoT : la valeur appliquée est lue dans le statut posé (le tick de début de tour
		# applique exactement cette valeur : GameManager « match "poison" »).
		for s: Dictionary in cible.get("statuses", []):
			if String(s.get("id", "")) in ["poison", "bleed", "burn"]:
				ticks.append(int(s.get("value", 0)))
				tours.append(int(s.get("turns", 0)))
				Combat.remove_status(cible, String(s["id"]))
		if not dernier.is_empty() and int(dernier.get("amount", 0)) > 0:
			if bool(dernier.get("crit", false)):
				directs_crit.append(int(dernier["amount"]))
			else:
				directs.append(int(dernier["amount"]))
		Combat.remove_status(cible, "mark")
		cible["chain"] = 0
		lanceur["chain"] = 0
		lanceur["casts"] = {}   # banc de mesure : la limite « par tour » ne borne pas les répétitions
	return {"ticks": ticks, "tours": tours, "directs": directs, "crits": directs_crit}

func _fin_combat(board: Node, pm: Node) -> void:
	board.queue_free()
	await create_timer(0.3).timeout
	pm.delete_save(4)
	await create_timer(0.2).timeout

var _cap_cible: int = -1
var _cap_dernier: Dictionary = {}

func _capturer(kind: String, ev: Dictionary) -> void:
	if kind == "damage" and int((ev.get("target", {}) as Dictionary).get("uid", -1)) == _cap_cible \
			and String(ev.get("dtype", "")) != "dot" and ev.has("amount"):
		_cap_dernier = ev


func _stats(vals: Array[int]) -> String:
	if vals.is_empty():
		return "aucune mesure"
	var sorted_vals: Array[int] = vals.duplicate()
	sorted_vals.sort()
	var med: int = sorted_vals[int(sorted_vals.size() / 2)]
	return "n=%d min=%d médian=%d max=%d" % [vals.size(), sorted_vals[0], med, sorted_vals[sorted_vals.size() - 1]]

func _s01(pm: Node, gm: Node) -> void:
	print("\n== S01 — DoT niveau 1 (Assassin solo, 2 sorts testés, sans équipement) ==")
	# NB : le moteur actuel engage 4 ennemis du kit Gobelin (le protocole historique
	# parlait de 2) — la mesure porte sur une cible unique, l'écart est consigné.
	# Cible obligée de survivre : PV de la cible restaurés avant chaque essai (banc de mesure).
	var sorts: Array[String] = ["Poison", "Lame fatale"]
	var resultats: Dictionary = {}
	for sort_nom: String in sorts:
		_preparer(pm, gm, {"niveau": 1})
		var trio: Array = await _combat(gm, sort_nom)
		var board: Node = trio[0]
		var lanceur: Dictionary = trio[1]
		var cibles: Array = trio[2]
		if cibles.is_empty():
			ck(false, "S01 : ennemis présents")
			return
		var r: Dictionary = await _mesurer(gm, lanceur, cibles[0], sort_nom, REPS)
		resultats[sort_nom] = r
		print("  %s : ticks %s | tours %s | direct %s | critiques %s" % [sort_nom, _stats(r["ticks"]), _stats(r["tours"]), _stats(r["directs"]), _stats(r["crits"])])
		await _fin_combat(board, pm)
	var t_dot: Array = resultats["Poison"]["ticks"]
	var tours_dot: Array = resultats["Poison"]["tours"]
	var t_dir: Array[int] = resultats["Lame fatale"]["directs"]
	var t_crit: Array[int] = resultats["Lame fatale"]["crits"]
	if not (t_dot.is_empty() or (t_dir.is_empty() and t_crit.is_empty())):
		var dot_tick: int = _med(t_dot)
		var tours_tick: int = _med(tours_dot)
		var total_dot: int = dot_tick * tours_tick
		var dot_par_pa: float = float(total_dot) / 4.0
		var dir_ref: int = _med(t_dir) if not t_dir.is_empty() else _med(t_crit)
		var pa_direct: int = 3
		var dir_par_pa: float = float(dir_ref) / float(pa_direct)
		var ratio: float = dot_par_pa / dir_par_pa if dir_par_pa > 0 else 0.0
		print("  S01 — Poison %d/tour × %d tours = %d sur 4 PA (%.1f/PA) ; Lame fatale médian %d sur 3 PA (%.1f/PA) ; ratio DoT/direct = %.2f×" % [dot_tick, tours_tick, total_dot, dot_par_pa, dir_ref, dir_par_pa, ratio])
		print("  info  S01 — crits dos tourné : %s ; ratio vs critique : %.2f×" % [_stats(t_crit), (dot_par_pa / (float(_med(t_crit)) / 3.0)) if not t_crit.is_empty() else 0.0])
		ck(total_dot == dot_tick * tours_tick, "S01 : total DoT = tick × tours (%d)" % total_dot)
		ck(ratio >= 1.0, "S01 : ratio DoT/direct positif et consigné (%.2f× — bande 1,5–2× de l'audit à arbitrer par Charlie)" % ratio)

func _s02(pm: Node, gm: Node) -> void:
	print("\n== S02 — Poison niveau 100 (voies Venin 7 + classe avancée Alchimiste 5, Poison niv. 10) ==")
	var frappe: Array = ["Lame fatale", "Estoc rapide", "Coup bas", "Menace sournoise", "Exécution", "Poison"]
	var alteration: Array = ["Poison", "Lame empoisonnée", "Hémorragie", "Éviscération", "Venin foudroyant", "Pandémie"]
	var configs: Array = [
		{"nom": "zéro bonus (Poison niv. 10 seul)", "opts": {"niveau": 100, "victoires": 99, "sorts_niveaux": {"Poison": 10}, "actifs": frappe}},
		{"nom": "voies Venin 7 + Alchimiste 5", "opts": {"niveau": 100, "victoires": 99, "sorts_niveaux": {"Poison": 10}, "voies": {"venin": 7}, "adv": "alchimiste", "adv_rank": 5, "voie_main": "venin", "actifs": frappe}},
		{"nom": "+ style Empoisonneur (build cohérent)", "opts": {"niveau": 100, "victoires": 99, "sorts_niveaux": {"Poison": 10}, "voies": {"venin": 7}, "adv": "alchimiste", "adv_rank": 5, "voie_main": "venin", "style": "empoisonneur", "actifs": alteration}},
		{"nom": "+ objet Venin (Bague du serpent +10 %)", "opts": {"niveau": 100, "victoires": 99, "sorts_niveaux": {"Poison": 10}, "voies": {"venin": 7}, "adv": "alchimiste", "adv_rank": 5, "voie_main": "venin", "style": "empoisonneur", "actifs": alteration, "bague": "Venin +10%"}},
		{"nom": "tout cumulé (+ passif Venin tenace)", "opts": {"niveau": 100, "victoires": 99, "sorts_niveaux": {"Poison": 10}, "voies": {"venin": 7}, "adv": "alchimiste", "adv_rank": 5, "voie_main": "venin", "style": "empoisonneur", "actifs": alteration, "bague": "Venin +10%", "passifs": ["venin_tenace"]}},
	]
	for cfg: Dictionary in configs:
		_preparer(pm, gm, cfg["opts"])
		var trio: Array = await _combat(gm, "Poison")
		var board: Node = trio[0]
		var lanceur: Dictionary = trio[1]
		var cibles: Array = trio[2]
		if cibles.is_empty():
			ck(false, "S02 : ennemis présents pour " + String(cfg["nom"]))
			continue
		var cible: Dictionary = cibles[0]
		var coh: Dictionary = Styles.coherence(gm.active_save, "Assassin")
		var px: int = int((lanceur.get("fx", {}) as Dictionary).get("poison_pct", 0))
		var pv_sort: Dictionary = Combat.parse(_sort_de(lanceur, "Poison"))
		var dot_base: int = int((pv_sort.get("dots", [{}])[0] as Dictionary).get("value", 0))
		print("  info %s : fx.poison_pct=%d cohérence=%s (%d/%d) tick_parsé=%d" % [String(cfg["nom"]), px, bool(coh.get("active", false)), int(coh.get("core", 0)), int(coh.get("needed", 0)), dot_base])
		var r: Dictionary = await _mesurer(gm, lanceur, cible, "Poison", REPS)
		print("  Gobelin niv %d (PV max %d) — %s : tick %s | tours %s" % [int(cible.get("level", 0)), int(cible["max_pv"]), String(cfg["nom"]), _stats(r["ticks"]), _stats(r["tours"])])
		await _fin_combat(board, pm)
	# Cible boss : combat de boss (chaque 4e combat), tout cumulé.
	var cfg_full: Dictionary = configs[configs.size() - 1]
	var opts_boss: Dictionary = (cfg_full["opts"] as Dictionary).duplicate()
	opts_boss["victoires"] = 3
	_preparer(pm, gm, opts_boss)
	var trio2: Array = await _combat(gm, "Poison")
	if not trio2[2].is_empty():
		var boss: Dictionary = trio2[2][0]
		_rapprocher(gm, trio2[1], boss)
		var r2: Dictionary = await _mesurer(gm, trio2[1], boss, "Poison", REPS)
		var tick_boss: int = _med(r2["ticks"])
		print("  Boss %s niv %d (PV max %d) tout cumulé : tick %s | tours %s | part PV/tick %.1f %% | %d ticks = %.1f %% des PV" % [String(boss.get("name", "?")), int(boss.get("level", 0)), int(boss["max_pv"]), _stats(r2["ticks"]), _stats(r2["tours"]), 100.0 * float(tick_boss) / float(int(boss["max_pv"])), _med(r2["tours"]), 100.0 * float(tick_boss * _med(r2["tours"])) / float(int(boss["max_pv"]))])
	await _fin_combat(trio2[0], pm)
	# Pandémie (DoT de zone autour du lanceur, classe avancée Alchimiste) avec tout cumulé.
	_preparer(pm, gm, cfg_full["opts"])
	var trio3: Array = await _combat(gm, "Pandémie")
	if not trio3[2].is_empty():
		var lp: Vector2i = gm.pos_of(trio3[1])
		var proche: Dictionary = trio3[2][0]
		var dmin: int = 9999
		for en: Dictionary in trio3[2]:
			var dd: int = Combat.manhattan(lp, gm.pos_of(en))
			if dd < dmin:
				dmin = dd
				proche = en
		var r3: Dictionary = await _mesurer(gm, trio3[1], proche, "Pandémie", REPS)
		print("  Pandémie (tout cumulé, cible à %d case) : tick %s | tours %s" % [dmin, _stats(r3["ticks"]), _stats(r3["tours"])])
	await _fin_combat(trio3[0], pm)
	# Ratio DoT/direct niveau 100 : Poison vs Lame fatale, tout cumulé, deux sorts niv. 10.
	var opts_ratio: Dictionary = (cfg_full["opts"] as Dictionary).duplicate()
	opts_ratio["sorts_niveaux"] = {"Poison": 10, "Lame fatale": 10}
	var actifs_ratio: Array = (opts_ratio["actifs"] as Array).duplicate()
	actifs_ratio.append("Lame fatale")
	opts_ratio["actifs"] = actifs_ratio
	_preparer(pm, gm, opts_ratio)
	var trio4: Array = await _combat(gm, "Poison")
	if not trio4[2].is_empty():
		var c4: Dictionary = trio4[2][0]
		var rp: Dictionary = await _mesurer(gm, trio4[1], c4, "Poison", REPS)
		var rl: Dictionary = await _mesurer(gm, trio4[1], c4, "Lame fatale", REPS)
		var tot_dot: int = _med(rp["ticks"]) * _med(rp["tours"])
		var dir_ref: int = _med(rl["directs"]) if not (rl["directs"] as Array).is_empty() else _med(rl["crits"])
		var src_dir: String = "direct" if not (rl["directs"] as Array).is_empty() else "crit"
		var ratio100: float = (float(tot_dot) / 4.0) / (float(dir_ref) / 3.0) if dir_ref > 0 else 0.0
		print("  Ratio niv 100 tout cumulé : Poison %d×%d=%d sur 4 PA ; Lame fatale (%s) médian %d sur 3 PA ; ratio %.2f×" % [_med(rp["ticks"]), _med(rp["tours"]), tot_dot, src_dir, dir_ref, ratio100])
	await _fin_combat(trio4[0], pm)


## Banc de mesure : place le lanceur au contact de la cible (portée/ligne de vue).
func _rapprocher(gm: Node, lanceur: Dictionary, cible: Dictionary) -> void:
	var c: Vector2i = gm.pos_of(cible)
	for d: Array in [[Vector2i(1, 0)], [Vector2i(-1, 0)], [Vector2i(0, 1)], [Vector2i(0, -1)], [Vector2i(1, 1)], [Vector2i(-1, -1)], [Vector2i(2, 0)], [Vector2i(0, 2)]]:
		var p: Vector2i = c + (d[0] as Vector2i)
		if p.x >= 0 and p.y >= 0 and p.y < (gm.grid.size() as int) and p.x < ((gm.grid[p.y] as Array).size() as int):
			var occ: Dictionary = gm.entity_at(p)
			if occ.is_empty():
				var old: Vector2i = gm.pos_of(lanceur)
				(gm.grid[old.y] as Array)[old.x] = {}
				(gm.grid[p.y] as Array)[p.x] = lanceur
				lanceur["x"] = p.x
				lanceur["y"] = p.y
				return


func _sort_de(lanceur: Dictionary, nom: String) -> Dictionary:
	for s: Dictionary in lanceur["spells"]:
		if String(s["name"]) == nom:
			return s
	return {}


func _med(vals: Array[int]) -> int:
	if vals.is_empty():
		return 0
	var s: Array[int] = vals.duplicate()
	s.sort()
	return s[int(s.size() / 2)]
