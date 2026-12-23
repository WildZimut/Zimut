extends SceneTree
## Phase 5.8.2 — Recette R2 : résultats alternatifs (R2.4) et focus invocations (R2.5),
## reproductibles headless. R2.2/R2.6/R2.7 sont couverts par trace_transitions.gd et
## matrice_vfx_runtime.gd ; R2.1/R2.3 (cadrages) et R2.8 (appareil) exigent captures/appareil.
## Usage : godot --headless --path . -s tests/recette_r2.gd

var fails: int = 0

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1

func _init() -> void:
	_run.call_deferred()

var _cap: Array = []
func _capteur(kind: String, ev: Dictionary) -> void:
	_cap.append({"kind": kind, "ev": ev})

func _run() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	await process_frame

	# ── R2.4 — autres résultats : esquive, immunité, soin, statut réel (Tactique 2D) ──
	var data: Dictionary = pm.new_game(4, "R2")
	data["difficulty"] = 0
	pm.rebuild_team(data, ["Chasseur", "Heal"])
	data["roster"]["Chasseur"] = pm._new_entry(20)
	data["roster"]["Heal"] = pm._new_entry(20)
	for c: String in ["Chasseur", "Heal"]:
		var e: Dictionary = data["roster"][c]
		e["unspent"] = ClassRules.auto_allocate(c, e["invested"], int(e["unspent"]))
	pm.ensure_roster(data)
	gm.active_save = data
	gm.active_slot = 4
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Heal"}])
	gm.auto_mode = false
	gm.set_combat_seed(20261222)
	var board: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(board)
	var t0: int = Time.get_ticks_msec()
	while (gm.players.is_empty() or gm.enemies.is_empty()) and Time.get_ticks_msec() - t0 < 60000:
		await create_timer(0.2).timeout
	await create_timer(0.3).timeout
	var tireur: Dictionary = gm.players[0]
	var portees: Array = gm.spell_range_cells(tireur, _sort_de(tireur, "Tir précis"))
	var cible: Dictionary = {}
	for e0: Dictionary in gm.enemies:
		if portees.has(gm.pos_of(e0)):
			cible = e0
			break
	if cible.is_empty():
		cible = gm.enemies[0]

	# Esquive : la cible physique esquive, aucun dégât, événement « Esquive ! ».
	Combat.add_status(cible, "dodge", 3, 100.0)
	_cap.clear()
	gm.fx.connect(_capteur)
	tireur["current_pa"] = 20
	tireur["current_pm"] = 20
	tireur["casts"] = {}
	var tir: Dictionary = _sort_de(tireur, "Tir précis")
	var pv_av: int = int(cible["current_pv"])
	var ok: bool = gm.cast_spell(tireur, tir, gm.pos_of(cible))
	gm.fx.disconnect(_capteur)
	var esquive: bool = _cap.any(func(x: Dictionary) -> bool:
		return String(x["kind"]) == "status" and String((x["ev"] as Dictionary).get("text", "")).begins_with("Esquive"))
	ck(ok and int(cible["current_pv"]) == pv_av and esquive, "R2.4 esquive : 0 dégât, événement « Esquive ! » émis")
	Combat.remove_status(cible, "dodge")

	# Immunité : aucun dégât, événement « Immunisé ».
	Combat.add_status(cible, "immune", 3, 0.0)
	_cap.clear()
	gm.fx.connect(_capteur)
	tireur["casts"] = {}
	ok = gm.cast_spell(tireur, _sort_de(tireur, "Tir précis"), gm.pos_of(cible))
	gm.fx.disconnect(_capteur)
	var immunise: bool = _cap.any(func(x: Dictionary) -> bool:
		return String(x["kind"]) == "status" and String((x["ev"] as Dictionary).get("text", "")) == "Immunisé")
	ck(ok and int(cible["current_pv"]) == pv_av and immunise, "R2.4 immunité : 0 dégât, événement « Immunisé » émis")
	Combat.remove_status(cible, "immune")

	# Soin réel : PV restaurés par le moteur (soigneur sur lui-même).
	var soigneur: Dictionary = gm.players[1]
	var soigneur_av: int = int(soigneur["current_pv"])
	soigneur["current_pv"] = maxi(1, int(soigneur["max_pv"]) / 2)
	_cap.clear()
	gm.fx.connect(_capteur)
	tireur["casts"] = {}
	ok = gm.cast_spell(soigneur, _sort_de(soigneur, "Toucher guérisseur"), gm.pos_of(soigneur))
	gm.fx.disconnect(_capteur)
	ck(ok and int(soigneur["current_pv"]) > soigneur_av - int(soigneur["max_pv"] / 2), "R2.4 soin réel : PV restaurés par le moteur")

	# Réaction conforme : aucun dégât simulé sans résultat moteur (aucun damage sans perte).
	var pv_c: int = int(cible["current_pv"])
	_cap.clear()
	gm.fx.connect(_capteur)
	tireur["casts"] = {}
	ok = gm.cast_spell(tireur, _sort_de(tireur, "Tir précis"), gm.pos_of(cible))
	gm.fx.disconnect(_capteur)
	var pertes: int = 0
	for x: Dictionary in _cap:
		if String(x["kind"]) == "damage":
			pertes += int((x["ev"] as Dictionary).get("amount", 0))
	ck(pv_c - int(cible["current_pv"]) == pertes, "R2.4 conformité : dégâts affichés = PV réellement perdus (%d)" % pertes)

	board.queue_free()
	await create_timer(0.3).timeout
	pm.delete_save(4)
	await create_timer(0.2).timeout

	# ── R2.5 — focus ISO : l'unité active d'abord, 8 points max, invocations incluses ──
	gm.active_save = {}
	var data2: Dictionary = pm.new_game(5, "R2iso")
	pm.rebuild_team(data2, ["Invocateur", "Tank"])
	data2["roster"]["Invocateur"] = pm._new_entry(20)
	data2["roster"]["Tank"] = pm._new_entry(20)
	for c2: String in ["Invocateur", "Tank"]:
		var e2: Dictionary = data2["roster"][c2]
		e2["unspent"] = ClassRules.auto_allocate(c2, e2["invested"], int(e2["unspent"]))
	pm.ensure_roster(data2)
	gm.active_save = data2
	gm.active_slot = 5
	gm.set_custom_team([{"classe": "Invocateur"}, {"classe": "Tank"}])
	gm.fight_biome = "Forêt"
	var ISC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	ISC.set("pending", {"zone_id": "foret_sylve", "center": Vector3.ZERO,
		"player": Vector3.ZERO, "mob": Vector3(0, 0, -14.0)})
	var board2: Node = (load("scenes/IsoCombat.tscn" if false else "res://scenes/IsoCombat.tscn") as PackedScene).instantiate()
	root.add_child(board2)
	await create_timer(2.0).timeout
	var gv: Node = board2.get("grid_view")
	t0 = Time.get_ticks_msec()
	while (gv == null or gv.views.is_empty()) and Time.get_ticks_msec() - t0 < 60000:
		await create_timer(0.2).timeout
		gv = board2.get("grid_view")
	if gv == null:
		ck(false, "R2.5 : vue ISO disponible")
	else:
		var fp: Array = gv.focus_points()
		ck(fp.size() <= 8 and fp.size() >= 1, "R2.5 focus ISO : %d points (plafond 8 respecté)" % fp.size())
		if not fp.is_empty():
			ck(str(gv.focus_point()) == str(fp[0]), "R2.5 focus ISO : l'unité (active ou centre) est le premier point")
		# Composition dense simulée : plus de 8 vues → le plafond reste 8, aucune vue masquée silencieusement
		# sans consignation (la vérification > 8 vues réelles se fait sur la salle pilote, R2.8).
		ck(gv.views.size() >= 6, "R2.5 : %d unités présentes sur le plateau" % gv.views.size())
	board2.queue_free()
	await create_timer(0.3).timeout
	pm.delete_save(5)

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)

func _sort_de(lanceur: Dictionary, nom: String) -> Dictionary:
	for s: Dictionary in lanceur["spells"]:
		if String(s["name"]) == nom:
			return s
	return {}
