extends SceneTree
## Android landscape: all 10 gear buttons and 2 gems accessible without scrolling.
var fails := 0

func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ") + message)
	if not ok:
		fails += 1

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var pm := root.get_node("ProgressionManager")
	var save: Dictionary = pm.new_game(4, "Compact equipment")
	pm.rebuild_team(save, ["Chasseur"])
	save["heroes_unlocked"] = ["Chasseur"]
	pm.ensure_roster(save)
	var ui: CanvasLayer = load("res://scripts/CharacterSheetUI.gd").new()
	root.add_child(ui)
	ui.open(save, 4, "Chasseur")
	check(ui._classe == "Chasseur", "chosen class is hunter")
	ui._tab = "gear"
	ui.refresh()
	for i in range(5):
		await process_frame
	verify(ui, "empty")
	var equipment: Dictionary = pm.hero_equipment(save, "Chasseur")
	for slot in ["arme", "bouclier", "casque", "armure", "bottes", "bague", "collier", "gants", "boucle_oreille", "cape"]:
		equipment[slot] = {"name": "Équipement de test très long", "type": "Casque", "rarity": "rare", "force": 3, "intelligence": 3, "agility": 3, "defense": 3, "vita": 3, "sagesse": 3}
	equipment["arme"]["name"] = "Double épée"
	Stones.grant(save, "Forêt")
	Stones.grant(save, "Brasier")
	Stones.assign(save, "Forêt", "Chasseur", 0)
	Stones.assign(save, "Brasier", "Chasseur", 1)
	ui._gear_msg = "Équipements mis à jour."
	ui.refresh()
	for i in range(5):
		await process_frame
	verify(ui, "full")
	var preview: HeroEquipmentPreview = ui.find_child("EquipmentPreview", true, false)
	check(preview != null and preview._camera.size >= 2.45, "preview camera fitted")
	if preview != null:
		check(preview._figure.get_meta("glb_source","") == "res://assets/heroes/Chasseur.glb", "actual hunter GLB")
		check(preview._figure.head.get_node("Queue").is_visible_in_tree() and preview._figure.head.get_node("Meches").is_visible_in_tree(), "helmet preserves hunter locks")
		var inv := preview._camera.global_transform.affine_inverse()
		var aspect := preview.size.x / preview.size.y
		var fitted := true
		for node in preview._figure.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh == null or not mesh.is_visible_in_tree():
				continue
			for i in range(8):
				var point := inv * (mesh.global_transform * mesh.get_aabb().get_endpoint(i))
				if absf(point.x) > preview._camera.size * aspect * 0.5 or absf(point.y) > preview._camera.size * 0.5:
					fitted = false
		check(fitted, "visible model and gear inside the preview")
	var all: Button = ui.find_child("GearAllBonuses", true, false)
	check(all != null, "full effects accessible")
	if all != null:
		all.pressed.emit()
		await process_frame
		# Passe UX : la pop-up de bonus est une modale du jeu (BonusOverlay), plus un AcceptDialog.
		var overlay: Control = ui.find_child("BonusOverlay", true, false) as Control
		check(overlay != null and overlay.visible, "detail dialog opens")
		if overlay != null:
			overlay.queue_free()
			await process_frame
	var pick: Button = ui.find_child("GearPick_arme", true, false)
	check(pick != null, "weapon cell is present")
	if pick == null:
		ui.queue_free()
		await process_frame
		pm.delete_save(4)
		quit(1)
		return
	pick.pressed.emit()
	await process_frame
	check(ui.find_child("GearDetail", true, false) != null, "equipped slot still opens detail")
	ui._gear_detail = ""
	ui.refresh()
	await process_frame
	(ui.find_child("StonePick_1", true, false) as Button).pressed.emit()
	await process_frame
	check(ui._stone_pick == 1, "stone selector still accessible")
	ui._stone_pick = -1
	ui._gear_preview_enabled = false
	var settings := root.get_node("GameSettings")
	var original: int = settings.text_size
	settings.text_size = 2
	settings.settings_changed.emit()
	ui.refresh()
	for i in range(5):
		await process_frame
	verify(ui, "large text portrait")
	settings.text_size = original
	settings.settings_changed.emit()
	ui.queue_free()
	await process_frame
	pm.delete_save(4)
	print("FAILURES: ", fails)
	quit(1 if fails else 0)

func verify(ui: CanvasLayer, tag: String) -> void:
	var scroll: ScrollContainer = ui.find_child("SheetContentScroll", true, false)
	var rect := scroll.get_global_rect()
	print(tag, " scroll=", rect, " bar=", scroll.get_v_scroll_bar().max_value, " page=", scroll.get_v_scroll_bar().page)
	var prior: Array[Rect2] = []
	var avatar: Control = ui.find_child("EquipmentPreview", true, false)
	if avatar == null:
		avatar = ui.find_child("DollHero", true, false)
	for slot in ["arme", "bouclier", "casque", "armure", "bottes", "bague", "collier", "gants", "boucle_oreille", "cape"]:
		var button: Button = ui.find_child("GearPick_" + slot, true, false)
		check(button != null, tag + " " + slot)
		if button == null:
			continue
		var b := button.get_global_rect()
		var cap := ui.find_child("GearCaption_" + slot, true, false) as Label
		check(cap != null and cap.clip_text and b.grow(1).encloses(cap.get_global_rect()), tag + " bounded caption " + slot)
		if cap != null:
			check(cap.text == ("Boucle" if slot=="boucle_oreille" else GearUi.slot_label(slot)), tag + " stable slot label " + slot)
		check(rect.grow(1).encloses(b), tag + " visible " + slot)
		for p in prior:
			check(not b.intersects(p), tag + " no overlap " + slot)
		check(avatar == null or not b.intersects(avatar.get_global_rect()), tag + " clear of hero " + slot)
		prior.append(b)
	for i in range(2):
		var stone: Button = ui.find_child("StonePick_%d" % i, true, false)
		check(stone != null and rect.grow(1).encloses(stone.get_global_rect()), tag + " gem " + str(i))
	check(not scroll.get_v_scroll_bar().visible, tag + " no scroll")
