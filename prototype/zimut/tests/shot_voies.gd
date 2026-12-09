extends SceneTree
## Captures de la fiche Personnages : vue VOIES (avant choix, puis Tank Rempart en Maîtrise) et onglet
## CARACTÉRISTIQUES avec les rendements de voie.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --path . -s tests/shot_voies.gd -- <dossier>
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.size = Vector2i(2340, 1080)    # format paysage d'un Galaxy S23+
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "Voies")
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	data.erase("heroes_unlocked")
	var e: Dictionary = pm.roster_entry(data, "Tank")
	e["level"] = 20
	e["xp"] = pm.xp_for_level(20)
	pm.write_save(4, data)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	ui.layer = 10
	root.add_child(ui)
	ui.open(data, 4, "Tank")
	ui._tab = "talents"
	ui._talent_view = "voies"
	ui.refresh()
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/voies_choix.png")
	pm.choose_voie(data, "Tank", "rempart")
	for i: int in range(4):
		Voies.raise(data, "Tank", "rempart")
	Voies.raise(data, "Tank", "briseur")
	ui.refresh()
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/voies_rempart.png")
	ui._tab = "stats"
	ui.refresh()
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/voies_caracs.png")
	pm.delete_save(4)
	quit(0)
