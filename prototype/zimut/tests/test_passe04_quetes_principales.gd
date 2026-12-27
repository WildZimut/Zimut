extends SceneTree
## Passe 04 (02) : invitation autonome aux quêtes principales et journal séparé.
## Tests par pressions de boutons sur la vraie scène ISO, journal et cartes comprises.
##   godot --headless --path . -s tests/test_passe04_quetes_principales.gd

var fails: int = 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _named(root_node: Node, node_name: String) -> Node:
	if root_node == null:
		return null
	return root_node.find_child(node_name, true, false)


func _button_text(root_node: Node, needle: String) -> Button:
	if root_node == null:
		return null
	if root_node is Button and (root_node as Button).text.contains(needle):
		return root_node as Button
	for child: Node in root_node.get_children():
		var found: Button = _button_text(child, needle)
		if found != null:
			return found
	return null


func _invitation(sc: Node) -> Control:
	if sc._modal_root == null or not is_instance_valid(sc._modal_root):
		return null
	if String(sc._modal_root.name) != "MainQuestInvitation":
		return null
	return sc._modal_root


func _test_started(QM: GDScript, Invitation: GDScript) -> void:
	var offer: Dictionary = {"main_quests": {"foret_sylve": {"idx": 0, "st": "offer"}}}
	var before: String = JSON.stringify(offer)
	ck(not QM.started(offer), "idx 0 + offer : chaîne non démarrée")
	ck(JSON.stringify(offer) == before, "started() ne crée ni ne modifie aucune entrée de sauvegarde")
	ck(not QM.started({}), "absence de main_quests : non démarré, sans création")
	ck(QM.started({"main_quests": {"foret_sylve": {"idx": 1, "st": "offer"}}}), "idx > 0 : chaîne démarrée")
	ck(QM.started({"main_quests": {"brasier_cendres": {"idx": 0, "st": "active"}}}), "état active dans une nation : chaîne démarrée")
	ck(QM.started({"main_quests": {"foret_sylve": {"idx": 0, "st": "ready"}}}), "état ready : chaîne démarrée")
	ck(Invitation.invitation_zone({"player": {"level": 9}, "level": 9}, {}) == "", "niveau 9 : aucune invitation")
	var old_save: Dictionary = {"player": {"level": 10}, "level": 10}
	var old_adv: Dictionary = {"main_unlock_seen": true}
	ck(Invitation.invitation_zone(old_save, old_adv) == "foret_sylve", "main_unlock_seen hérité ne supprime pas l'invitation")


func _test_journal(pm: Node, data: Dictionary, adv: Dictionary, Atlas: GDScript, Q: GDScript) -> void:
	# Une secondaire prête pour vérifier qu'une offre principale ne lui vole pas la sélection.
	var npcs: Array = Atlas._npcs_of("foret_sylve")
	var secondary: Dictionary = Q.describe("foret_sylve", "Forêt", npcs, 1, 0)
	Q.accept(adv, secondary, {"pois": 0, "pois_total": 9, "finds": 0, "finds_total": 9})
	adv["quests"][String(secondary["id"])]["st"] = "ready"
	var ready_key: String = ""
	for e: Dictionary in Atlas.quest_entries(adv, "foret_sylve", data):
		if not bool(e.get("main", false)) and String(e["st"]) == "ready":
			ready_key = String(e["key"])
			break
	ck(ready_key != "", "fixture : une quête secondaire est à rendre")
	var secondary_save_key: String = String(secondary["id"])

	# Niveau 9 : cadre présent tout en haut, ligne verrouillée exacte, aucune entrée principale.
	(data["player"] as Dictionary)["level"] = 9
	data["level"] = 9
	var atlas9: Control = Atlas.new()
	root.add_child(atlas9)
	atlas9.setup(data, adv, "foret_sylve", {}, null)
	atlas9.open_quests()
	await process_frame
	var list9: Node = _named(atlas9, "QuestList")
	var section9: Node = _named(atlas9, "MainQuestSection")
	var locked: Label = _named(atlas9, "MainQuestLocked") as Label
	ck(section9 != null and list9 != null and list9.get_child(0) == section9, "niveau 9 : le cadre principal est le tout premier bloc")
	ck(locked != null and locked.text == "Débloquées au niveau 10 — niveau actuel : 9", "niveau 9 : ligne verrouillée avec le niveau courant")
	ck(_named(atlas9, "Quest_foret_sylve_main") == null, "niveau 9 : aucune quête principale sélectionnable")
	ck(_named(atlas9, "SecondaryQuestHeader") != null, "la rubrique secondaire est présente")
	atlas9.queue_free()
	await process_frame

	# Niveau 10 : principales groupées avant les nations/secondaires, offre non choisie par défaut.
	(data["player"] as Dictionary)["level"] = 10
	data["level"] = 10
	var entries: Array = Atlas.quest_entries(adv, "foret_sylve", data)
	ck(not entries.is_empty() and bool(entries[0].get("main", false)), "niveau 10 : les principales précèdent toutes les secondaires")
	var atlas10: Control = Atlas.new()
	root.add_child(atlas10)
	atlas10.setup(data, adv, "foret_sylve", {}, null)
	atlas10.open_quests()
	await process_frame
	var section10: Node = _named(atlas10, "MainQuestSection")
	var list10: Node = _named(atlas10, "QuestList")
	var secondary_header: Node = _named(atlas10, "SecondaryQuestHeader")
	ck(section10 != null and list10 != null and list10.get_child(0) == section10, "niveau 10 : cadre principal unique tout en haut")
	ck(section10 != null and secondary_header != null and section10.get_index() < secondary_header.get_index(), "le cadre principal précède QUÊTES SECONDAIRES")
	var main_button: Button = _named(atlas10, "Quest_foret_sylve_main") as Button
	ck(main_button != null and main_button.text.contains("À démarrer") \
		and main_button.text.contains(String(pm.adventure_zone_name("foret_sylve"))) \
		and main_button.text.contains("Orlane"), "entrée principale : titre, nation, état à démarrer et progression")
	ck(String(atlas10._quest_sel) == ready_key, "sélection par défaut : la quête à rendre passe avant l'offre principale")
	atlas10.queue_free()
	await process_frame

	# Une sélection automatique ne devient pas explicite après reconstruction du journal.
	var adv_rebuild: Dictionary = adv.duplicate(true)
	(adv_rebuild["quests"] as Dictionary)[secondary_save_key]["st"] = "offer"
	var rebuilt: Control = Atlas.new()
	root.add_child(rebuilt)
	rebuilt.setup(data, adv_rebuild, "foret_sylve", {}, null)
	rebuilt.open_quests()
	await process_frame
	ck(String(rebuilt._quest_sel) == "foret_sylve:main" and not bool(rebuilt._quest_sel_explicit),
		"fixture : une offre est seulement sélectionnée automatiquement")
	(adv_rebuild["quests"] as Dictionary)[secondary_save_key]["st"] = "ready"
	var old_holder: Control = rebuilt._quests_holder
	rebuilt._panels.erase(old_holder)
	rebuilt._content.remove_child(old_holder)
	old_holder.queue_free()
	rebuilt._quests_holder = null
	rebuilt._quest_detail = null
	rebuilt._quest_list_scroll = null
	rebuilt._quest_rows.clear()
	rebuilt.open_quests()
	await process_frame
	ck(String(rebuilt._quest_sel) == ready_key,
		"reconstruction : l'ancienne offre automatique ne masque pas la quête devenue à rendre")
	rebuilt.queue_free()
	await process_frame

	# Guidage depuis une autre nation : onglet Sylve et deux cartes centrées sur Orlane.
	pm.adventure_unlock_zone(adv, "brasier_cendres")
	var guide: Control = Atlas.new()
	root.add_child(guide)
	guide.setup(data, adv, "brasier_cendres", {}, null)
	guide.open_main_quest("foret_sylve")
	await process_frame
	var orlane: Vector2i = Atlas.main_giver_cell("foret_sylve")
	var qmap: Adv3DMinimap = _named(guide, "QuestMap") as Adv3DMinimap
	var nation_map: Adv3DMinimap = guide._nation_maps.get("foret_sylve") as Adv3DMinimap
	ck(String(guide._quest_sel) == "foret_sylve:main" and guide.tab_title(guide.current_tab()) == "Quêtes", "Me guider : journal ouvert sur la principale Sylve")
	ck(qmap != null and qmap.highlight == orlane, "Me guider : carte de la fiche centrée sur Orlane")
	ck(nation_map != null and nation_map.highlight == orlane, "Me guider : onglet de nation Sylve changé et centré sur Orlane")
	guide.queue_free()
	await process_frame


func _boot() -> void:
	await process_frame
	root.size = Vector2i(844, 390)
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var settings: Node = root.get_node("GameSettings")
	var QM: GDScript = load("res://scripts/QuestsMain.gd")
	var Invitation: GDScript = load("res://scripts/adventure3d/MainQuestInvitation.gd")
	var Atlas: GDScript = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	var Q: GDScript = load("res://scripts/Quests.gd")
	Invitation.reset_sessions()
	_test_started(QM, Invitation)

	var data: Dictionary = pm.new_game(4, "Passe04QuetesPrincipales")
	pm.rebuild_team(data, ["Tank"])
	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	var adv: Dictionary = pm.adventure_state(data)
	data["adventure"] = adv
	gm.active_save = data
	gm.active_slot = 4
	pm.adventure_unlock_zone(adv, "foret_sylve")
	pm.adventure_enter_zone(adv, "foret_sylve")
	await _test_journal(pm, data, adv, Atlas, Q)

	# Scène réelle, tutoriel désactivé : l'invitation ne doit pourtant pas en dépendre.
	Invitation.reset_sessions()
	(data["player"] as Dictionary)["level"] = 9
	data["level"] = 9
	var old_tutorial: bool = bool(settings.tutorial_enabled)
	settings.tutorial_enabled = false
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(2.5).timeout
	ck(_invitation(sc) == null, "niveau 9 dans la scène : pas d'invitation")
	if sc._modal_root != null:
		sc._close_modal()
		await process_frame

	# Passage à 10 : jamais pendant un combat, ni par-dessus une autre fenêtre.
	(data["player"] as Dictionary)["level"] = 10
	data["level"] = 10
	Invitation.reset_sessions()
	sc._entering_combat = true
	sc._check_main_quest_invitation()
	ck(_invitation(sc) == null, "aucune invitation pendant l'entrée en combat")
	sc._entering_combat = false
	sc._modal("Autre fenêtre", Color(0.5, 0.5, 0.5))
	sc._modal_root.name = "OtherModal"
	sc._check_main_quest_invitation()
	ck(_invitation(sc) == null and String(sc._modal_root.name) == "OtherModal", "aucune invitation par-dessus une autre fenêtre")
	sc._close_modal()
	await process_frame
	await process_frame
	var modal: Control = _invitation(sc)
	ck(modal != null, "passage au niveau 10 : invitation différée puis affichée à la fermeture")
	if modal != null:
		var text: Label = _named(modal, "MainQuestText") as Label
		ck(text != null and text.text.contains("niveau 10") and text.text.contains("Orlane"), "invitation : texte debut de la Sylve, tutoriel désactivé")
		var guide_button: Button = _named(modal, "MainQuestGuide") as Button
		var later_button: Button = _named(modal, "MainQuestLater") as Button
		ck(guide_button != null and later_button != null, "les boutons Me guider et Plus tard existent")
		ck(guide_button != null and later_button != null \
			and guide_button.custom_minimum_size.y >= 48.0 and later_button.custom_minimum_size.y >= 48.0,
			"les actions de l'invitation ont une cible tactile ≥ 48 px")
		var scroll: ScrollContainer = _named(modal, "MainQuestScroll") as ScrollContainer
		ck(scroll != null and guide_button != null and later_button != null \
			and scroll.find_child("TouchScroll", true, false) != null \
			and not scroll.is_ancestor_of(guide_button) and not scroll.is_ancestor_of(later_button),
			"texte TouchScroll, actions toujours visibles hors défilement")
		await process_frame
		var vp: Rect2 = sc.get_viewport().get_visible_rect()
		ck(guide_button != null and later_button != null \
			and vp.grow(1.0).encloses(guide_button.get_global_rect()) \
			and vp.grow(1.0).encloses(later_button.get_global_rect()),
			"les deux actions tiennent dans l'écran paysage de téléphone")
		# Plus tard : aucune répétition dans la même session, même après plusieurs vérifications.
		later_button.pressed.emit()
		await process_frame
		await process_frame
		sc._check_main_quest_invitation()
		ck(_invitation(sc) == null, "Plus tard : pas de répétition dans la session")

		# Session suivante + ancien drapeau main_unlock_seen : invitation toujours due.
		Invitation.reset_sessions()
		sc.manager.state["main_unlock_seen"] = true
		sc._check_main_quest_invitation()
		modal = _invitation(sc)
		ck(modal != null, "session suivante : invitation reproposée malgré main_unlock_seen hérité")
		if modal != null:
			var guide: Button = _named(modal, "MainQuestGuide") as Button
			ck(guide != null, "Me guider est pressable depuis la vraie modale")
			if guide != null:
				guide.pressed.emit()
				await process_frame
				await process_frame
				var atlas: Node = sc._atlas
				ck(atlas != null and String(atlas._quest_sel) == "foret_sylve:main", "pression Me guider : journal sur la quête principale")
				if atlas != null:
					var qmap: Adv3DMinimap = _named(atlas, "QuestMap") as Adv3DMinimap
					ck(qmap != null and qmap.highlight == Atlas.main_giver_cell("foret_sylve"), "pression Me guider : carte centrée sur Orlane")
					# Régression Passe 04 : le registre vivant stocke `name`, pas `interior`.
					# Comparer les portes évite qu'une SCRIPT ERROR laisse quand même un test vert.
					var nation_map: Adv3DMinimap = atlas._nation_maps.get("foret_sylve") as Adv3DMinimap
					var expected_doors: Array = sc.minimap_interiors()
					var actual_doors: Array = nation_map._interiors if nation_map != null else []
					var doors_ok: bool = not expected_doors.is_empty() and actual_doors.size() == expected_doors.size()
					for expected: Dictionary in expected_doors:
						var found: bool = false
						for actual: Dictionary in actual_doors:
							if actual.get("cell") == expected.get("cell") and String(actual.get("name", "")) == String(expected.get("name", "")):
								found = true
								break
						if not found:
							doors_ok = false
							break
					ck(doors_ok, "pression Me guider : la carte reprend les portes vivantes de la scène ISO")
				sc._close_modal()
				await process_frame

		# Accepter auprès d'Orlane via le vrai bouton de dialogue : plus d'invitation, même
		# après réinitialisation de la session.
		var orlane_index: int = -1
		for i: int in range(sc._npc_defs.size()):
			if String((sc._npc_defs[i] as Dictionary).get("id", "")) == "orlane":
				orlane_index = i
				break
		ck(orlane_index >= 0, "Orlane est présente dans les PNJ de la scène")
		if orlane_index >= 0:
			sc._talk_npc(orlane_index)
			var accept: Button = _button_text(sc._modal_root, "ACCEPTER")
			ck(accept != null, "le bouton ACCEPTER d'Orlane est présent")
			if accept != null:
				accept.pressed.emit()
				await process_frame
				ck(QM.started(sc.manager.state), "pression ACCEPTER : la chaîne principale est démarrée")
				Invitation.reset_sessions()
				sc._check_main_quest_invitation()
				ck(_invitation(sc) == null, "quête acceptée : plus d'invitation à la session suivante")

	settings.tutorial_enabled = old_tutorial
	sc.queue_free()
	await process_frame

	# La vue Open3D n'a pas de propriété _entering_combat : le garde partagé doit accepter
	# cette absence sans bool(null), puis afficher la même invitation et ses vrais boutons.
	var open_data: Dictionary = pm.new_game(5, "Passe04QuetesOpen3D")
	pm.rebuild_team(open_data, ["Tank"])
	(open_data["player"] as Dictionary)["level"] = 9
	open_data["level"] = 9
	open_data["campaign_mode"] = "adventure"
	open_data["adventure_view"] = "open3d"
	var open_adv: Dictionary = pm.adventure_state(open_data)
	open_data["adventure"] = open_adv
	pm.adventure_unlock_zone(open_adv, "foret_sylve")
	pm.adventure_enter_zone(open_adv, "foret_sylve")
	gm.active_save = open_data
	gm.active_slot = 5
	Invitation.reset_sessions()
	var open_sc: Node = (load("res://scenes/AdventureOpen3D.tscn") as PackedScene).instantiate()
	root.add_child(open_sc)
	await create_timer(1.0).timeout
	ck(_invitation(open_sc) == null, "Open3D niveau 9 : pas d'invitation et propriété ISO absente tolérée")
	(open_data["player"] as Dictionary)["level"] = 10
	open_data["level"] = 10
	Invitation.reset_sessions()
	open_sc._check_main_quest_invitation()
	await process_frame
	await process_frame
	var open_modal: Control = _invitation(open_sc)
	ck(open_modal != null, "Open3D niveau 10 : invitation affichée sans erreur de garde")
	if open_modal != null:
		var open_later: Button = _named(open_modal, "MainQuestLater") as Button
		ck(open_later != null, "Open3D : le bouton Plus tard est présent")
		if open_later != null:
			open_later.pressed.emit()
			await process_frame
			open_sc._check_main_quest_invitation()
			ck(_invitation(open_sc) == null, "Open3D : Plus tard ne répète pas l'invitation dans la session")
	open_sc.queue_free()
	await process_frame
	pm.delete_save(5)
	pm.delete_save(4)
	gm.active_save = {}
	gm.active_slot = -1
	print("")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
