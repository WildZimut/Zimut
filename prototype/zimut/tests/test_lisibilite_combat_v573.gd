extends SceneTree
## test_lisibilite_combat_v573.gd — V573 : combat sur la carte plus lisible.
var failures: int = 0


func _init() -> void:
	_boot.call_deferred()


func check(c: bool, l: String) -> void:
	if c:
		print("  ok  %s" % l)
	else:
		failures += 1
		print("  ÉCHEC  %s" % l)


func _boot() -> void:
	var GV: GDScript = load("res://scripts/adventure_iso/IsoGridView.gd")
	check(float(GV.get("OVER_W")) <= 70.0 and float(GV.get("OVER_H")) <= 6.0, "barres de vie plus fines")
	var ring: Image = (GV._ring_texture() as Texture2D).get_image()
	var c: int = ring.get_width() / 2
	check(ring.get_pixel(c + int(c * 0.6), c).a > 0.25, "cercle d'équipe : disque teinté visible")
	var gv: Node3D = GV.new()
	root.add_child(gv)
	var v := Node3D.new()
	v.set_meta("height", 1.0)
	gv.add_child(v)
	gv._set_active_mark(v, true)
	check(v.get_node_or_null("ActiveGlow") != null and v.get_node_or_null("ActiveChevron") != null, "héros actif : halo doré et chevron")
	gv._set_active_mark(v, false)
	check(not (v.get_node("ActiveGlow") as Node3D).visible, "halo retiré quand ce n'est plus son tour")
	var eye: Image = (GV._eye_texture() as Texture2D).get_image()
	check(eye.get_pixel(24, 24).a > 0.9, "icône œil barré")
	gv._sync_nolos_marks({Vector2i(1, 1): "nolos", Vector2i(2, 2): "range"})
	check(gv._nolos_marks.size() == 1 and (gv._nolos_marks[Vector2i(1, 1)] as Node3D).visible, "œil barré sur les cases hors de vue")
	gv._sync_nolos_marks({Vector2i(1, 1): "move"})
	check(not (gv._nolos_marks[Vector2i(1, 1)] as Node3D).visible, "œil retiré quand la case redevient visible")
	var ui_src: String = FileAccess.get_file_as_string("res://scripts/UIManager.gd")
	check(ui_src.contains("func _on_log_input") and ui_src.contains("max_lines_visible = 2"), "journal replié sur le dernier message, dépliable d'un toucher")
	var ic_src: String = FileAccess.get_file_as_string("res://scripts/adventure_iso/IsoCombat.gd")
	check(ic_src.contains("\"iso_rules\"") and ic_src.contains("seen < 3"), "rappel des règles aux trois premiers combats seulement")
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
