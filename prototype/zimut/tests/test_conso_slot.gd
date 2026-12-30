extends SceneTree
## Emplacement Consommable de l'onglet ÉQUIPEMENTS (sous les pierres).
##
## Vérifications : l'emplacement existe (vide puis rempli), le sélecteur liste les flacons
## possédés, équiper/retirer met à jour la même donnée que la fenêtre Équipe
## (ProgressionManager.hero_consumable) et persiste.
##
## Lancement : godot --headless --path . -s tests/test_conso_slot.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var save: Dictionary = pm.new_game(4, "Test conso slot")
	pm.rebuild_team(save, ["Chasseur"])
	save["heroes_unlocked"] = ["Chasseur"]
	pm.ensure_roster(save)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(save, 4, "Chasseur")
	ui._tab = "gear"
	ui.refresh()
	for i: int in range(3):
		await process_frame

	# ── 1. L'emplacement existe, vide au départ ─────────────────────────────────────
	var socket: Control = ui.find_child("ConsoSocket", true, false)
	check(socket != null, "l'emplacement Consommable existe sous les pierres")
	var pick: Button = ui.find_child("ConsoPick", true, false) as Button
	check(pick != null, "l'emplacement est cliquable (ConsoPick)")
	check(pm.hero_consumable(save, "Chasseur") == "", "aucun flacon équipé au départ")

	# ── 2. Le sélecteur s'ouvre ; réserve vide → message, rien à lister ─────────────
	if pick != null:
		pick.pressed.emit()
		await process_frame
	var overlay: Control = ui.find_child("ConsoOverlay", true, false)
	check(overlay != null and overlay.visible, "le sélecteur de consommables s'ouvre")
	check(ui.find_child("ConsoClose", true, false) != null, "le sélecteur se ferme avec FERMER")
	if overlay != null:
		overlay.queue_free()
		await process_frame

	# ── 3. Avec un flacon en réserve : le sélecteur le liste et l'équipe ────────────
	pm.add_consumable(save, "tonique_vita", 3)
	ui.refresh()
	for i: int in range(2):
		await process_frame
	if pick == null:
		pick = ui.find_child("ConsoPick", true, false) as Button
	if pick != null:
		pick.pressed.emit()
		await process_frame
	overlay = ui.find_child("ConsoOverlay", true, false)
	check(overlay != null, "le sélecteur s'ouvre avec une réserve non vide")
	var rows: VBoxContainer = null
	if overlay != null:
		for c: Node in overlay.find_children("*", "VBoxContainer", true, false):
			var has_take: bool = false
			for d: Node in (c as VBoxContainer).get_children():
				if d is HBoxContainer and (d as HBoxContainer).find_children("*", "Button", true, false).size() > 0:
					has_take = true
					break
			if has_take:
				rows = c
				break
	check(rows != null, "le flacon possédé est listé dans le sélecteur")
	var take: Button = null
	if rows != null:
		for d2: Node in rows.get_children():
			if d2 is HBoxContainer:
				take = (d2 as HBoxContainer).find_children("*", "Button", true, false)[0] as Button
				if take != null:
					break
	if take != null:
		take.pressed.emit()
		await process_frame
	check(pm.hero_consumable(save, "Chasseur") == "tonique_vita", "équiper depuis le sélecteur met à jour la donnée commune")
	var written: Dictionary = pm.load_save(4)
	check(pm.hero_consumable(written, "Chasseur") == "tonique_vita", "le choix est persisté dans la sauvegarde")

	# ── 4. L'emplacement affiche le flacon et sa pile ───────────────────────────────
	ui.refresh()
	for i: int in range(2):
		await process_frame
	var texts: PackedStringArray = []
	for l: Object in ui.find_children("*", "Label", true, false):
		texts.append(str(l.get("text")))
	var shown: bool = false
	for t: String in texts:
		if t.contains("Tonique de vie") and t.contains("×3"):
			shown = true
	check(shown, "l'emplacement affiche le flacon équipé et la pile restante (×3)")
	var equipped := ui.find_child("ConsoSocket", true, false).find_child("ConsumableArt", true, false) as TextureRect
	check(equipped != null and equipped.texture.resource_path.ends_with("/tonique_vita.svg"), "le tonique équipé a son illustration")
	var seen := {}
	for cid: String in pm.CONSUMABLES:
		var art := ui._conso_icon(cid, 46.0) as TextureRect
		check(art != null and art.texture != null and not seen.has(art.texture), "illustration propre à " + cid)
		if art != null:
			seen[art.texture] = true
			art.free()

	# ── 5. Retirer depuis le sélecteur ──────────────────────────────────────────────
	if pick == null:
		pick = ui.find_child("ConsoPick", true, false) as Button
	if pick != null:
		pick.pressed.emit()
		await process_frame
	overlay = ui.find_child("ConsoOverlay", true, false)
	var off: Button = null
	if overlay != null:
		for b: Node in overlay.find_children("*", "Button", true, false):
			if str((b as Button).text).begins_with("Retirer"):
				off = b
				break
	if off != null:
		off.pressed.emit()
		await process_frame
	check(pm.hero_consumable(save, "Chasseur") == "", "retirer depuis le sélecteur vide l'emplacement")

	ui.queue_free()
	await process_frame
	pm.delete_save(4)
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
