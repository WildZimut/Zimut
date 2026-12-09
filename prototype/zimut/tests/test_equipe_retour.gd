extends SceneTree
## Écran d'équipe : une composition changée puis « Retour » (sans lancer de combat) est enregistrée.
##   godot --headless --path . -s tests/test_equipe_retour.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "TestEquipe")
	pm.rebuild_team(data, ["Sylvain", "Chasseur", "Tank"])
	pm.write_save(4, data)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var ts: Node = (load("res://scripts/TeamSelectionUI.gd") as GDScript).new()
	root.add_child(ts)
	await process_frame
	var t: Array[String] = ["Chasseur", "Sylvain"]
	ts.team = t
	ts.call("_save_team_if_changed")
	pm.write_save(4, gm.active_save)
	var classes: Array = []
	for m: Dictionary in pm.load_save(4).get("team", []):
		classes.append(String(m["classe"]))
	ck(classes == ["Chasseur", "Sylvain"], "nouvelle équipe enregistrée sans combat (%s)" % str(classes))
	var empty: Array[String] = []
	ts.team = empty
	ts.call("_save_team_if_changed")
	ck((gm.active_save["team"] as Array).size() == 2, "une sélection vide n'efface pas l'équipe")
	ts.free()
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
