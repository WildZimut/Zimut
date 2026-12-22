extends SceneTree
## trace_transitions.gd — Phase 5.8.6 : cas de transition du combat, en Tactique
## 2D et en vue ISO, à vitesse normale, sur un plateau réel sans jeu automatique.
## Les événements sont injectés directement dans la file du lecteur (même chemin
## que les émissions de GameManager), tracés par --trace-combat puis vérifiés par
## tests/chronologie_verifie.py.
## Usage :
##   godot --headless -s tests/trace_transitions.gd --path . -- --trace-combat -- 2d
##   godot --headless -s tests/trace_transitions.gd --path . -- --trace-combat -- iso
##   (+ « sans-camera » après le mode : GameSettings.spell_camera = false)
##   Sans argument de mode : enchaîne 2d puis iso (smoke test CI, sans trace).

const SEED := 20261222

var modes: Array = ["2d", "iso"]
var sans_camera: bool = false

func _init() -> void:
	_boot.call_deferred()

func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sep: int = args.find("--")
	var tail: PackedStringArray = args.slice(sep + 1) if sep >= 0 else args
	if tail.size() > 0 and tail[0] in ["2d", "iso"]:
		modes = [tail[0]]
	sans_camera = tail.has("sans-camera")

func _boot() -> void:
	_parse_args()
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	if sans_camera:
		root.get_node("GameSettings").set("spell_camera", false)
	var echecs: int = 0
	for mode: String in modes:
		print("MODE_TRANSITIONS ", mode, " camera=", "off" if sans_camera else "on")
		echecs += 0 if await _run_mode(mode, pm, gm) else 1
	print("TRANSITIONS_FIN echecs=%d" % echecs)
	quit(1 if echecs > 0 else 0)

func _run_mode(mode: String, pm: Node, gm: Node) -> bool:
	await process_frame
	var data: Dictionary = pm.new_game(4, "Transitions")
	var team: Array = ["Tank", "Chasseur", "Mage", "Heal"] if mode == "2d" else ["Tank", "Chasseur", "Sylvain", "Heal"]
	pm.rebuild_team(data, team)
	for c: String in team:
		var e: Dictionary = pm._new_entry(20)
		e["unspent"] = ClassRules.auto_allocate(c, e["invested"], int(e["unspent"]))
		data["roster"][c] = e
	pm.ensure_roster(data)
	data["victories"] = 20
	data["gold"] = 5000
	gm.active_save = data
	gm.active_slot = 4
	var ct: Array = []
	for c2: String in team:
		ct.append({"classe": c2})
	gm.set_custom_team(ct)
	gm.set_combat_seed(SEED)
	var board: Node
	if mode == "2d":
		board = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	else:
		gm.fight_biome = "Forêt"
		var ISC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
		ISC.set("pending", {"zone_id": "foret_sylve", "center": Vector3.ZERO,
			"player": Vector3.ZERO, "mob": Vector3(0, 0, -14.0)})
		board = (load("res://scenes/IsoCombat.tscn") as PackedScene).instantiate()
	root.add_child(board)
	var lecteur: Node = board.get("grid_manager") if mode == "2d" else board.get("grid_view")
	var t0: int = Time.get_ticks_msec()
	while (lecteur == null or lecteur.views.size() < 6) and Time.get_ticks_msec() - t0 < 60000:
		await create_timer(0.2).timeout
		lecteur = board.get("grid_manager") if mode == "2d" else board.get("grid_view")
	if lecteur == null or lecteur.views.size() < 6:
		print("TRANSITIONS_ERREUR plateau sans unités")
		board.queue_free()
		pm.delete_save(4)
		return false
	await create_timer(1.0).timeout
	var ok: bool = await _run_scenarios(lecteur, gm)
	print("TRANSITIONS_MODE_FIN mode=%s cas=%s" % [mode, "ok" if ok else "échec"])
	board.queue_free()
	await create_timer(0.3).timeout
	pm.delete_save(4)
	return ok

func _attendre(lecteur: Node) -> void:
	var t0: int = Time.get_ticks_msec()
	while lecteur.is_busy() and Time.get_ticks_msec() - t0 < 30000:
		await create_timer(0.05).timeout

func _cast(caster: Dictionary, cible: Dictionary, gm: Node) -> Dictionary:
	return {"caster": caster, "from": gm.pos_of(caster), "to": gm.pos_of(cible),
		"kind": "attack", "spell": "Tir précis", "dtype": "phys", "ranged": true,
		"cells": [gm.pos_of(cible)] as Array[Vector2i]}

func _degat(cible: Dictionary, attaquant: Dictionary, montant: int) -> Dictionary:
	return {"target": cible, "attacker": attaquant, "amount": montant, "crit": false,
		"dtype": "phys", "pv_after": int(cible.get("current_pv", 0)) - montant}

func _run_scenarios(lecteur: Node, gm: Node) -> bool:
	var joueurs: Array = gm.players.duplicate()
	var ennemis: Array = gm.enemies.duplicate()
	if joueurs.size() < 2 or ennemis.size() < 3:
		print("TRANSITIONS_ERREUR entités insuffisantes")
		return false
	var tireur: Dictionary = joueurs[0]
	var soigneur: Dictionary = joueurs[3] if joueurs.size() > 3 else joueurs[1]

	# S1 — salve multi-cible : un cast puis deux dégâts du même attaquant.
	lecteur._trace_step("cas", "S1_salve")
	lecteur._on_fx("cast", _cast(tireur, ennemis[0], gm))
	lecteur._on_fx("damage", _degat(ennemis[0], tireur, 8))
	lecteur._on_fx("damage", _degat(ennemis[1], tireur, 8))
	await _attendre(lecteur)

	# S2 — interruption : mort du lanceur puis cast d'un lanceur sans vue ;
	# puis cast suivi immédiatement de la mort du lanceur puis d'un second cast.
	var cible_mort: Dictionary = ennemis[2]
	lecteur._trace_step("cas", "S2_interruption")
	lecteur._on_fx("death", {"entity": cible_mort})
	await _attendre(lecteur)
	lecteur._on_fx("cast", _cast(cible_mort, tireur, gm))
	await _attendre(lecteur)
	var cand: Dictionary = ennemis[1]
	lecteur._trace_step("cas", "S2b_cast_puis_mort")
	lecteur._on_fx("cast", _cast(cand, tireur, gm))
	lecteur._on_fx("death", {"entity": cand})
	lecteur._on_fx("cast", _cast(cand, tireur, gm))
	await _attendre(lecteur)

	# S3 — K.O. : dégât fatal suivi de la mort, puis un soin pour prouver
	# que la file continue de se lire sans blocage ni animation orpheline.
	var cible_ko: Dictionary = ennemis[0]
	lecteur._trace_step("cas", "S3_ko")
	lecteur._on_fx("damage", _degat(cible_ko, tireur, 9999))
	lecteur._on_fx("death", {"entity": cible_ko})
	lecteur._on_fx("heal", {"target": soigneur, "amount": 12, "pv_after": int(soigneur.get("current_pv", 0)) + 12})
	await _attendre(lecteur)
	return true
