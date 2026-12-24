extends SceneTree
## Pop-up « Bonus et effets de l'équipement » (fenêtre Personnage) : lisible et facile à fermer.
##   godot --headless --path . -s tests/test_popup_bonus.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name, true, false)


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var save: Dictionary = pm.new_game(4, "TestBonus")
	pm.rebuild_team(save, ["Chasseur"])
	save["heroes_unlocked"] = ["Chasseur"]
	pm.ensure_roster(save)

	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(save, 4, "Chasseur")
	pm.set_hero_equipment(save, "Chasseur", {"arme": {"type": "Épée (1 main)", "name": "Épée de test",
		"level": 1, "rarity": "commun", "force": 10, "vita": 5},
		"armure": {"type": "Armure", "name": "Tunique de test", "level": 1, "rarity": "rare",
		"defense": 8, "vita": 12}})
	ui._tab = "gear"
	ui.refresh()
	await process_frame
	await process_frame

	# Le bouton « Tous les bonus et effets » existe et ouvre le pop-up.
	var btn: Button = ui.find_child("GearAllBonuses", true, false) as Button
	check(btn != null, "bouton « Tous les bonus et effets » présent")
	if btn == null:
		quit(1)
		return
	btn.pressed.emit()
	await process_frame

	var overlay: Control = ui.find_child("BonusOverlay", true, false) as Control
	check(overlay != null, "le pop-up s'ouvre (fond assombri)")
	if overlay == null:
		quit(1)
		return
	var close: Button = ui.find_child("BonusClose", true, false) as Button
	check(close != null, "un grand bouton FERMER est présent")
	check(close.custom_minimum_size.y >= 56.0, "le bouton FERMER est grand (%d px)" % int(close.custom_minimum_size.y))

	# Lisible : une ligne par bonus (pas un bloc unique), texte ≥ 15 px.
	var n_rows: int = 0
	var min_size: int = 99
	for l: Label in overlay.find_children("*", "Label", true, false):
		var fs: int = int(l.get_theme_font_size("font_size"))
		if fs > 0 and fs < min_size:
			min_size = fs
	var boxes: Array = overlay.find_children("*", "VBoxContainer", true, false)
	for b: VBoxContainer in boxes:
		var all_labels: bool = b.get_child_count() >= 3
		for c: Node in b.get_children():
			if not (c is Label):
				all_labels = false
		if all_labels:
			n_rows = b.get_child_count()
	check(n_rows >= 3, "les bonus sont posés ligne par ligne (%d lignes)" % n_rows)
	check(min_size >= 15, "aucun texte trop petit (min %d px)" % min_size)

	# Fermeture : clic n'importe où sur le fond assombri.
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	overlay.gui_input.emit(ev)
	await process_frame
	check(ui.find_child("BonusOverlay", true, false) == null, "un clic sur le fond ferme le pop-up")

	# Réouverture puis fermeture par le bouton FERMER, puis par Échap.
	btn.pressed.emit()
	await process_frame
	var ov2: Control = ui.find_child("BonusOverlay", true, false) as Control
	check(ov2 != null, "le pop-up se rouvre")
	(ov2.find_child("BonusClose", true, false) as Button).pressed.emit()
	await process_frame
	check(ui.find_child("BonusOverlay", true, false) == null, "FERMER ferme le pop-up")
	btn.pressed.emit()
	await process_frame
	var ov3: Control = ui.find_child("BonusOverlay", true, false) as Control
	var kev := InputEventKey.new()
	kev.keycode = KEY_ESCAPE
	kev.pressed = true
	ov3.gui_input.emit(kev)
	await process_frame
	check(ui.find_child("BonusOverlay", true, false) == null, "Échap ferme le pop-up")

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
