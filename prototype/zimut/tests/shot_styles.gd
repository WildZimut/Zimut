extends SceneTree
## Captures : onglet SORTS avec la barre des styles (Tank niveau 30, style Provocateur appliqué) et
## onglet VOIES (styles conseillés par voie).
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --rendering-method gl_compatibility --path . -s tests/shot_styles.gd -- <dossier>
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.size = Vector2i(2340, 1080)
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "Styles")
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	var e: Dictionary = pm.roster_entry(data, "Tank")
	e["level"] = 30
	e["xp"] = pm.xp_for_level(30)
	data["tutorial_done"] = true
	data["gultur_seen"] = {"stats": true, "voies": true, "sorts": true}
	pm.write_save(4, data)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	ui.layer = 10
	root.add_child(ui)
	ui.open(data, 4, "Tank")
	print("A")
	ui._tab = "spells"
	ui.refresh()
	print("B")
	await create_timer(0.5).timeout
	var b: Button = ui.find_child("Style_provocateur", true, false)
	if b != null:
		b.pressed.emit()
	print("C")
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/styles_sorts.png")
	print("D")
	pm.choose_voie(data, "Tank", "rempart")
	ui._tab = "talents"
	ui._talent_view = "voies"
	ui.refresh()
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/styles_voies.png")
	pm.delete_save(4)
	quit(0)
