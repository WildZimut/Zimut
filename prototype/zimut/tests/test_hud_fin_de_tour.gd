extends SceneTree
## Passe UX — HUD de combat : FIN DU TOUR éloigné de la barre de sorts et discret tant qu'il
## reste des PA/PM (il s'allume en or seulement quand tout est dépensé).
##   godot --headless --path . -s tests/test_hud_fin_de_tour.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "HudFinDeTour")
	pm.rebuild_team(data, ["Tank", "Mage", "Chasseur"])
	gm.active_save = data
	gm.active_slot = 4
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.auto_mode = false
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	var ui: CanvasLayer = main.get_node("UIManager")
	var end_btn: Button = ui._end_btn
	var scroll: Control = ui._spell_scroll

	# 1) Éloigné de la barre de sorts : au moins 48 px entre le bas du bouton et le haut de la barre.
	var gap: float = float(scroll.offset_top) - float(end_btn.offset_bottom)
	check(gap >= 48.0, "FIN DU TOUR loin de la barre de sorts (écart %d px)" % int(gap))
	check(int(end_btn.offset_top) == 194, "le bouton reste sous les gemmes PA / PM (y = %d)" % int(end_btn.offset_top))

	# 2) Discret tant qu'il reste des PA / PM : fond ardoise (pas d'or).
	gm.current_turn = 0
	gm.game_over = false
	var hero: Dictionary = gm.active_entity
	check(not hero.is_empty(), "un héros est actif")
	hero["current_pa"] = 3
	hero["current_pm"] = 2
	ui._refresh()
	await process_frame
	var bg: StyleBoxFlat = end_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check(bg != null and bg.bg_color.v < 0.6, "PA/PM restants : le bouton est discret (%s)" % str(bg.bg_color))
	check(not end_btn.disabled, "le bouton reste cliquable (fin de tour volontaire)")

	# 3) Tout est dépensé : le bouton s'allume en or.
	hero["current_pa"] = 0
	hero["current_pm"] = 0
	ui._refresh()
	await process_frame
	var bg2: StyleBoxFlat = end_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check(bg2 != null and bg2.bg_color.v > 0.5, "PA/PM dépensés : le bouton s'allume (or)")

	# 4) Tour adverse : grisé comme avant.
	gm.current_turn = 1
	ui._refresh()
	await process_frame
	check(end_btn.disabled, "tour adverse : le bouton est désactivé")
	gm.current_turn = 0

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
