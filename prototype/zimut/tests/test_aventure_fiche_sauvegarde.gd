extends SceneTree
## Carte d'Aventure : une modification faite dans la fiche des héros (build, voie…) n'est plus écrasée
## par la sauvegarde suivante de la carte (avant : copie rechargée, l'ancienne réécrite par-dessus).
##   godot --headless --path . -s tests/test_aventure_fiche_sauvegarde.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	create_timer(120.0).timeout.connect(func() -> void: print("délai dépassé"); quit(2))
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "TestFiche")
	pm.rebuild_team(data, ["Sylvain", "Chasseur", "Tank"])
	data["campaign_mode"] = "adventure"
	pm.adventure_state(data)
	pm.write_save(4, data)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await create_timer(1.5).timeout
	if sc.has_method("_close_modal"):
		sc.call("_close_modal")
	await process_frame
	sc.call("_open_heroes")
	var ui: Node = sc.get("_overlay")
	ck(ui != null, "fiche des héros ouverte")
	ck(gm.active_save == sc.get("manager").get("save") and is_same(gm.active_save, sc.get("manager").get("save")),
		"la fiche travaille sur la sauvegarde de la carte")
	# modification faite dans la fiche (écrite par la fiche elle-même)
	gm.active_save["_marqueur_test"] = 42
	pm.write_save(4, gm.active_save)
	if ui != null:
		ui.emit_signal("closed")
	await process_frame
	sc.get("manager").call("persist")      # sauvegarde suivante de la carte (déplacement…)
	ck(int(pm.load_save(4).get("_marqueur_test", 0)) == 42, "la modification survit à la sauvegarde de la carte")
	ck(int(gm.active_save.get("_marqueur_test", 0)) == 42, "le combat suivant lit la sauvegarde modifiée")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
