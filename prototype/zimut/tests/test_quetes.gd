extends SceneTree
## PNJ des villages et quêtes (vue Iso) : PNJ placés et atteignables sur chaque carte, chaîne de quêtes
## (chasse comptée à la victoire, message remis à un autre PNJ, récompense versée), marques ? / ! / …
## (convention de Charlie, toutes Nations : ? à proposer, ! remise attendue).
##   godot --headless --path . -s tests/test_quetes.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var Q: GDScript = load("res://scripts/Quests.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")

	# ── Logique pure ──
	var npcs: Array = Q.npcs_of("foret_sylve", "Forêt", [Vector2i(32, 20), Vector2i(4, 13), Vector2i(48, 6)], Vector2i(3, 6))
	ck(npcs.size() == 4 and String(npcs[0]["id"]) == "aldric", "Sylve : Aldric + 3 villageois (%d)" % npcs.size())
	var models: Dictionary = {}
	for n: Dictionary in npcs:
		models[String(n["model"])] = true
	ck(models.size() >= 3, "modèles variés (%s)" % str(models.keys()))
	var adv: Dictionary = {}
	var q0: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, 1)
	ck(String(q0["st"]) == "offer" and String(q0["kind"]) == "chasse", "1re quête du premier village : chasse proposée")
	ck(Q.mark_for(adv, "foret_sylve", "Forêt", npcs, 1) == "?", "quête à proposer : « ? »")
	Q.accept(adv, q0, {})
	ck(Q.mark_for(adv, "foret_sylve", "Forêt", npcs, 1) == "…", "quête en cours : « … »")
	Q.on_mob_defeated(adv, "brasier_cendres")
	ck(int(Q.current(adv, "foret_sylve", "Forêt", npcs, 1)["have"]) == 0, "victoire sur une autre carte : ne compte pas")
	Q.on_mob_defeated(adv, "foret_sylve")
	Q.on_mob_defeated(adv, "foret_sylve")
	ck(String(Q.current(adv, "foret_sylve", "Forêt", npcs, 1)["st"]) == "ready", "2 victoires : quête prête")
	ck(Q.mark_for(adv, "foret_sylve", "Forêt", npcs, 1) == "!", "quête prête, remise attendue : « ! »")
	ck(Q.take_news(adv).size() == 1 and Q.take_news(adv).is_empty(), "message de quête accomplie (une fois)")
	var r: Dictionary = Q.complete(adv, Q.current(adv, "foret_sylve", "Forêt", npcs, 1), 5)
	ck(int(r["gold"]) > 0 and int(r["xp"]) > 0, "récompense : %d or, %d XP" % [int(r["gold"]), int(r["xp"])])
	var q1: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, 1)
	ck(int(q1["step"]) == 1 and String(q1["kind"]) == "message", "étape suivante : message")
	Q.accept(adv, q1, {})
	ck(Q.mark_for(adv, "foret_sylve", "Forêt", npcs, 1) == "…", "pli à porter : « … » chez le donneur")
	var tgt: int = -1
	for i: int in range(npcs.size()):
		if String(npcs[i]["id"]) == String(q1["target"]):
			tgt = i
	ck(tgt >= 0 and tgt != 1, "destinataire : un autre PNJ (%s)" % String(q1.get("target", "?")))
	ck(String(Q.current(adv, "foret_sylve", "Forêt", npcs, tgt)["st"]) == "offer", "le destinataire a aussi une quête à proposer")
	ck(Q.mark_for(adv, "foret_sylve", "Forêt", npcs, tgt) == "!", "message entrant prioritaire sur sa quête à proposer : « ! »")
	var dl: Dictionary = Q.delivery_for(adv, "foret_sylve", "Forêt", npcs, String(q1["target"]))
	ck(String(dl.get("id", "")) == String(q1["id"]), "message à remettre chez le destinataire")
	# Exploration : base au moment de l'acceptation
	var qx: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, 2)
	ck(String(qx["kind"]) == "lieux", "deuxième village : quête d'exploration")
	Q.accept(adv, qx, {"pois": 3, "pois_total": 10})
	Q.refresh(adv, "foret_sylve", {"pois": 4, "pois_total": 10})
	ck(int(Q.current(adv, "foret_sylve", "Forêt", npcs, 2)["have"]) == 1, "1 lieu de plus : 1/2")
	Q.refresh(adv, "foret_sylve", {"pois": 5, "pois_total": 10})
	ck(String(Q.current(adv, "foret_sylve", "Forêt", npcs, 2)["st"]) == "ready", "2 lieux de plus : prête")
	var qf: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, 3)
	var sf: Dictionary = Q.accept(adv, qf, {"finds": 6, "finds_total": 6})
	ck(String(sf["st"]) == "ready", "plus rien à ramasser : quête offerte")

	# ── Convention des marqueurs sur une autre Nation (accord Charlie) ──
	var npcs_b: Array = Q.npcs_of("brasier_cendres", "Brasier", [Vector2i(32, 20), Vector2i(4, 13), Vector2i(48, 6)], Vector2i(3, 6))
	var advb: Dictionary = {}
	ck(Q.mark_for(advb, "brasier_cendres", "Brasier", npcs_b, 0) == "?", "Brasier : quête à proposer « ? »")
	Q.accept(advb, Q.current(advb, "brasier_cendres", "Brasier", npcs_b, 0), {})
	Q.on_mob_defeated(advb, "brasier_cendres")
	Q.on_mob_defeated(advb, "brasier_cendres")
	ck(Q.mark_for(advb, "brasier_cendres", "Brasier", npcs_b, 0) == "!", "Brasier : remise attendue « ! »")

	# ── Partie réelle : victoire Aventure → quête de chasse ──
	var d: Dictionary = pm.new_game(4, "QuetesT")
	d["campaign_mode"] = "adventure"
	var adv2: Dictionary = pm.adventure_state(d)
	adv2["zone"] = "foret_sylve"
	adv2["quests"] = {"foret_sylve:v0:0": {"st": "active", "have": 0, "need": 2, "base": 0, "kind": "chasse", "title": "Chasse : 2 groupes"}}
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await process_frame
	sc = current_scene
	ck(is_instance_valid(sc) and sc.explorer != null, "scène Iso ouverte")
	if is_instance_valid(sc) and sc.explorer != null:
		# Passe 02 (07) : Aldric + un habitant par village + un artisan de quête par intérieur visitable.
		ck(sc._npcs.size() >= 6, "PNJ placés dans la Sylve : Aldric + villages + artisans d'intérieur (%d)" % sc._npcs.size())
		var base_npcs: int = 0
		var artisans: int = 0
		for e2: Dictionary in sc._npcs:
			if String((sc._npc_defs[int(e2["index"])] as Dictionary).get("id", "")).begins_with("int_"):
				artisans += 1
			else:
				base_npcs += 1
		# Quêtes principales : 5 PNJ de plus (Orlane, Lisia, Tudan, Iarn, Colporteur).
		ck(base_npcs == 6 + 5, "PNJ de base : Aldric + 5 villages + 5 PNJ des quêtes principales (%d)" % base_npcs)
		ck(artisans >= 1, "chaque intérieur visitable a son artisan de quête (%d)" % artisans)
		ck(sc._npc != null and String(sc._npc.model_key) == "Druide", "Aldric en premier")
		ck(String((sc._npcs[1]["node"]).model_key) == "sprite", "habitants : PNJ dessinés (planche Mistral)")
		ck(sc._villagers.size() >= 6, "figurants dans les villages (%d)" % sc._villagers.size())
		var ex: Node3D = sc.explorer
		var start: Vector3 = ex.position
		for e: Dictionary in sc._npcs:
			var nn: Node3D = e["node"]
			var tgt3: Vector3 = nn.position + (start - nn.position).normalized() * 1.4
			ck(ex.go_to(tgt3), "PNJ %s atteignable" % String(nn.name))
			ex.stop()
			ex.position = start
		var marks: int = 0
		for e2: Dictionary in sc._npcs:
			var mk: Label3D = (e2["node"] as Node3D).get_node("Mark")
			if mk.visible and mk.text == "?":
				marks += 1
		ck(marks >= 2, "PNJ avec une quête à proposer (« ? ») : %d" % marks)
		ck(sc._quest_box != null and sc._quest_box.get_child_count() >= 2, "suivi des quêtes affiché")
		var link := sc._quest_box.find_child("OpenQuest_v0", true, false) as Button
		link.pressed.emit()
		ck(sc._atlas._quest_sel == "foret_sylve:v0", "le résumé secondaire ouvre la fiche du bon donneur")
		sc._close_modal()
		await process_frame
		var gold0: int = int(gm.active_save.get("gold", 0))
		# dialogue : quête de chasse en cours → bouton EN ROUTE ; on la termine et on la rend
		var st: Dictionary = gm.active_save["adventure"]
		var qs: Dictionary = st["quests"]["foret_sylve:v0:0"]
		qs["have"] = 2
		qs["st"] = "ready"
		var vi: int = 1
		sc._talk_npc(vi)
		ck(sc._modal_root != null, "dialogue ouvert")
		var q_ready: Dictionary = load("res://scripts/Quests.gd").current(st, "foret_sylve", "Forêt", sc._npc_defs, vi)
		sc._turn_in(q_ready)
		ck(int(gm.active_save.get("gold", 0)) > gold0, "or versé (%d → %d)" % [gold0, int(gm.active_save.get("gold", 0))])
		ck(String(st["quests"]["foret_sylve:v0:0"]["st"]) == "done", "quête rendue")
		sc._talk_npc(vi)
		ck(sc._modal_root != null, "nouvelle quête proposée")
		sc._close_modal()
	# victoire contre un groupe via ProgressionManager
	var st2: Dictionary = gm.active_save["adventure"]
	st2["quests"]["foret_sylve:v1:0"] = {"st": "active", "have": 0, "need": 1, "base": 0, "kind": "chasse", "title": "T"}
	var mobs: Array = AdventureMobs.groups(st2, "foret_sylve")
	ck(not mobs.is_empty(), "groupes de monstres présents")
	if not mobs.is_empty():
		st2["pending_challenge"] = AdventureMobs.challenge_key("foret_sylve", int(mobs[0]["id"]))
		gm.active_save["campaign_mode"] = "adventure"
		pm._apply_campaign_victory(gm.active_save)
		var after: Dictionary = gm.active_save["adventure"]["quests"]["foret_sylve:v1:0"]
		ck(String(after["st"]) == "ready" and int(after["have"]) == 1, "victoire Aventure : quête de chasse prête")
	sc.queue_free()
	# Libérer les deux boucles d’ambiance avant la fermeture du serveur audio.
	for player: Node in root.get_node("Music").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	await process_frame
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
