extends SceneTree
## Capture de la vue CLASSE AVANCÉE (Tank niveau 50, Rempart en Maîtrise, Paladin rang 2).
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --rendering-method gl_compatibility --path . -s tests/shot_avancees.gd -- <dossier>
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.size = Vector2i(2340, 1080)
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "Avancees")
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	var e: Dictionary = pm.roster_entry(data, "Tank")
	e["level"] = 50
	e["xp"] = pm.xp_for_level(50)
	pm.refit_capital(data, "Tank")
	pm.choose_voie(data, "Tank", "rempart")
	for i: int in range(4):
		Voies.raise(data, "Tank", "rempart")
	pm.choose_adv(data, "Tank", "paladin")
	Voies.adv_raise(data, "Tank")
	Voies.adv_raise(data, "Tank")
	data["gultur_seen"] = {"voies": true}
	pm.write_save(4, data)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	ui.layer = 10
	root.add_child(ui)
	ui._gultur_voies_shown = true
	ui.open(data, 4, "Tank")
	ui._tab = "talents"
	ui._talent_view = "avancee"
	ui.refresh()
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/avancees.png")
	pm.delete_save(4)
	quit(0)
