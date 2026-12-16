extends SceneTree
## test_interface_bois_v575.gd — V575 : interface de combat en bois sombre cerclé de bronze.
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
	var SK: GDScript = load("res://scripts/UiSkin.gd")
	check(bool(SK.get("on")), "interface bois active")
	var navy := StyleBoxFlat.new()
	navy.bg_color = Color(0.05, 0.07, 0.12, 0.93)
	navy.border_color = Color(0.35, 0.40, 0.55, 0.8)
	navy.set_border_width_all(1)
	var w: StyleBoxFlat = SK.remap_box(navy)
	check(w.bg_color.r > w.bg_color.b and is_equal_approx(w.bg_color.a, 0.93), "fond bleu nuit -> bois (transparence gardée)")
	check(w.border_color.r > w.border_color.b, "liseré gris-bleu -> bronze")
	var team := StyleBoxFlat.new()
	team.bg_color = Color(0.9, 0.8, 0.3)
	team.border_color = Color(0.36, 0.52, 0.95)
	var t: StyleBoxFlat = SK.remap_box(team)
	check(t.border_color.is_equal_approx(team.border_color) and t.bg_color.is_equal_approx(team.bg_color), "couleurs d'équipe et boutons colorés inchangés")
	check(SK.remap_box(w) == w, "pas de double conversion")
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", navy)
	var b := Button.new()
	b.add_theme_stylebox_override("normal", navy)
	p.add_child(b)
	SK.reskin(p)
	check((p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.r > 0.1 and (b.get_theme_stylebox("normal") as StyleBoxFlat).has_meta("ui_skin"), "panneaux et boutons repeints en profondeur")
	p.free()
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
