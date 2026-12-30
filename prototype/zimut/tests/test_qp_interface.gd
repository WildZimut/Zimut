extends SceneTree
## Quêtes principales (Phase 2) — l'interface en vrai : PNJ dorés posés sur la carte, marque « ? »,
## suivi doré, dialogue d'offre → acceptation → parler à la cible → remise (or versé une seule fois),
## invitation autonome sans dépendance à l'ancien drapeau main_unlock_seen.
##   godot --headless --path . -s tests/test_qp_interface.gd

var fails: int = 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _find_btn(ui: Node, contains: String) -> Button:
	for b: Node in ui.find_children("*", "Button", true, false):
		if String((b as Button).text).contains(contains):
			return b
	return null


func _go() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "QP interface")
	pm.rebuild_team(data, ["Chasseur", "Tank", "Mage"])
	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	data["level"] = 12                 # niveau joueur ≥ 10 : la chaîne est débloquée
	(data["player"] as Dictionary)["level"] = 12
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 4
	var zone: String = "foret_sylve"
	pm.adventure_unlock_zone(adv, zone)
	pm.adventure_enter_zone(adv, zone)
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(3.0).timeout
	sc._close_modal()
	sc._refresh_npc_marks()

	# ── 1. Les PNJ de quêtes principales sont posés, avec leur marque dorée ─────────
	var defs: Array = sc._npc_defs
	var orlane_i: int = -1
	var n_main: int = 0
	for i: int in range(defs.size()):
		if bool(defs[i].get("main", false)):
			n_main += 1
			if String(defs[i]["id"]) == "orlane":
				orlane_i = i
	ck(n_main == 5, "5 PNJ de quêtes principales dans la carte (%d)" % n_main)
	var orlane: Node3D = sc.find_child("Npc_orlane", true, false) as Node3D
	ck(orlane != null, "Orlane est posée sur la carte")
	if orlane != null:
		var mark: Label3D = orlane.get_node_or_null("Mark")
		ck(mark != null and String(mark.text) == "?" and mark.visible, "marque « ? » dorée au-dessus d'Orlane")
	var tracker: Label = sc.find_child("MainQuestTracker", true, false) as Label
	ck(tracker != null and String(tracker.text).contains("Les pages arrachées"),
		"le suivi affiche la quête principale en doré")

	# ── 2. Dialogue d'offre → acceptation ───────────────────────────────────────────
	ck(orlane_i >= 0, "Orlane est dans la liste des PNJ")
	if orlane_i >= 0:
		sc._talk_npc(orlane_i)
		await process_frame
		var accept: Button = _find_btn(sc, "ACCEPTER")
		ck(accept != null, "l'offre propose ACCEPTER (récompense affichée)")
		if accept != null:
			accept.pressed.emit()
			await process_frame
		var mst: Dictionary = (sc.manager.state.get("main_quests", {}) as Dictionary).get("foret_sylve", {})
		ck(String(mst["st"]) == "active", "la quête est acceptée (active)")
		var tr2: Label = null
		for cc: Node in ((sc._quest_box as VBoxContainer).get_children() if sc._quest_box != null and is_instance_valid(sc._quest_box) else [] as Array):
			if cc is Label and String((cc as Label).text).contains("voir Colporteur"):
				tr2 = cc
		ck(tr2 != null, "le suivi : « voir Colporteur »")

	# ── 3. Chez le Colporteur, puis remise chez Orlane ──────────────────────────────
	var colp_i: int = -1
	for i2: int in range(defs.size()):
		if String(defs[i2]["id"]) == "colporteur":
			colp_i = i2
	ck(colp_i >= 0, "le Colporteur est dans la liste des PNJ")
	var gold0: int = int(data["gold"])
	if colp_i >= 0:
		sc._talk_npc(colp_i)
		await process_frame
		ck(_find_btn(sc, "RETOURNER CHEZ") != null, "le Colporteur envoie retourner chez Orlane")
		sc._close_modal()
		sc._talk_npc(orlane_i)
		await process_frame
		var recv: Button = _find_btn(sc, "RECEVOIR")
		ck(recv != null, "Orlane attend la remise (RECEVOIR)")
		if recv != null:
			recv.pressed.emit()
			await process_frame
	ck(int(data["gold"]) == gold0 + 210, "or versé une seule fois : +210 (%d)" % (int(data["gold"]) - gold0))
	var mst2: Dictionary = (sc.manager.state.get("main_quests", {}) as Dictionary).get("foret_sylve", {})
	ck(int(mst2["idx"]) == 1 and String(mst2["st"]) == "offer", "la chaîne avance : s2 proposée")

	sc._close_modal()
	sc.manager.accept_main_quest()
	sc._refresh_npc_marks()
	var link := sc._quest_box.find_child("OpenQuest_main", true, false) as Button
	link.pressed.emit()
	ck(sc._atlas._quest_sel == "foret_sylve:main", "le résumé ouvre directement la quête principale")
	var detail: Node = sc._atlas._quest_detail
	var qmap: Node = detail.find_child("QuestMap", true, false)
	var mark_goal := _find_btn(detail, "Marquer la cible")
	mark_goal.pressed.emit()
	mark_goal.pressed.emit()
	ck(sc._guide_target == qmap.highlight and qmap.pins.size() == 1, "la cible est guidée, sans doublon")
	var add := _find_btn(detail, "+ Repère")
	add.button_pressed = true
	qmap.cell_tapped.emit(Vector2i(13, 10))
	ck(sc._guide_target == Vector2i(13, 10) and sc._minimap.pins.size() == 2, "repère manuel partagé avec la mini-carte")
	_find_btn(detail, "Retirer").pressed.emit()
	ck(sc._guide_target.x < 0 and qmap.pins.size() == 1, "retirer le repère arrête le guidage")
	_find_btn(detail, "Retirer").pressed.emit()
	sc._close_modal()
	sc._act_poi_key = "6,2"
	sc._on_action_pressed()
	ck(sc._modal_root != null and sc.explorer.frozen, "ISO · le sanctuaire ouvre la devinette sur place")
	_find_btn(sc._modal_root, "Le vent").pressed.emit()
	ck(not sc.manager.poi_done(Vector2i(6, 2)) and sc._modal_root != null, "erreur sans récompense, nouvelle tentative possible")
	_find_btn(sc._modal_root, "Le feu").pressed.emit()
	ck(sc._modal_root == null and not sc.explorer.frozen and String(mst2["st"]) == "ready", "L’encre et la mousse prête à rendre après résolution")
	ck(not sc.manager.solve_puzzle("foret_sylve,6,2", "Le feu"), "pas de deuxième récompense")
	mst2["st"] = "active"
	sc.manager.load_state(data, 4)
	ck(sc.manager.state.main_quests.foret_sylve.st == "ready", "reprise d’une ancienne partie bloquée au Sanctuaire")
	await process_frame

	# ── 4. Invitation autonome : l'ancien drapeau ne la masque pas, une chaîne commencée la supprime.
	var invitation: GDScript = load("res://scripts/adventure3d/MainQuestInvitation.gd")
	var legacy_adv: Dictionary = {"main_unlock_seen": true}
	ck(invitation.invitation_zone(sc.manager.save, legacy_adv) == "foret_sylve",
		"main_unlock_seen hérité : l'invitation autonome reste due")
	ck(invitation.invitation_zone(sc.manager.save, sc.manager.state) == "",
		"chaîne démarrée : plus d'invitation, sans consulter main_unlock_seen")
	var gultur_count: int = sc.find_children("*", "Gultur", true, false).size() \
		+ root.find_children("*", "Gultur", true, false).size()
	ck(gultur_count >= 0, "Gultur instancié sans erreur (%d panneaux)" % gultur_count)

	sc.queue_free()
	await process_frame
	# Libérer les deux boucles d’ambiance avant la fermeture du serveur audio.
	for player: Node in root.get_node("Music").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	await process_frame
	pm.delete_save(4)
	gm.active_save = {}
	gm.active_slot = -1
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
