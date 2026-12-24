extends SceneTree
## Capture : onglet INVENTAIRE de la fiche Personnage (vignettes + détail).
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . -s tests/shot_inv_tab.gd -- <dossier>
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "Inv tab")
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	var inv: Array = []
	for lv in [1, 5, 10, 20, 30]:
		inv.append_array(pm._roll_loots(lv, lv >= 20))
		inv.append_array(pm._roll_loots(lv, false))
	data["inventory"] = inv
	data["heroes_unlocked"] = ["Tank", "Mage", "Heal"]
	data["consumables"] = {"tonique_vita": 3, "elixir_force": 1}
	data["resources"] = {"Fer": 12, "Bois@2": 4, "Cuir": 2, "Magie": 7}
	print("objets : ", data["inventory"].size())
	var sheet: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(sheet)
	sheet.open(data, 4, "Tank")
	print("classe: ", sheet._classe, " / unlocked: ", pm.unlocked_class_names(data))
	sheet._tab = "inventaire"
	sheet.refresh()
	await create_timer(0.8).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/inv_tab.png")
	# sélection d'une vignette d'équipement : détail à droite
	var sheet2: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(sheet2)
	sheet2.open(data, 4, "Tank")
	sheet2._tab = "inventaire"
	sheet2._inv_filter = "stuff"
	sheet2.refresh()
	await create_timer(0.5).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/inv_tab_stuff.png")
	pm.delete_save(4)
	quit()
