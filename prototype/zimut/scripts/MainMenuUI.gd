extends CanvasLayer

## MainMenuUI.gd — Écran d'accueil illustré de Zimut (artwork assets/accueil.jpg).
## Le panneau recouvre les anciennes plaques peintes ; les trois boutons sont des contrôles Godot.

const BG_TEXTURE: Texture2D = preload("res://assets/accueil_1920.jpg")

func _ready() -> void:
	# V46 : écran d'accueil — le temps de jeu de la partie active est en pause.
	PlayTimer.flush()
	layer = 10
	Music.play("menu")
	var root := Control.new()
	root.name = "MainMenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := TextureRect.new()
	bg.name = "MainMenuArtwork"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	## accueil_1920.jpg est déjà au ratio de l'écran (extension des bords par
	## miroir flouté) : aucun recadrage ni déformation à l'affichage.
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = BG_TEXTURE
	root.add_child(bg)

	_build_actions(root)
	if Edition.is_demo():
		_add_demo_banner(root)
	var news: Dictionary = Changelog.pending()
	if not news.is_empty():
		root.add_child(Changelog.build_popup(news))
	_cloud_startup_check(root)
	# V455 : popup de mise à jour si le contrôle GitHub (lancé au démarrage par
	# l'autoload UpdateChecker) a déjà trouvé une version plus récente.
	if not UpdateChecker.latest_update.is_empty():
		root.add_child(UpdateChecker.build_popup())
	UpdateChecker.checked.connect(func(res: Dictionary) -> void:
		if bool(res.get("update", false)) and not UpdateChecker.latest_update.is_empty():
			root.add_child(UpdateChecker.build_popup()))


## V460 : bandeau « VERSION DÉMO » en haut de l'accueil + bouton vers la version complète.
func _add_demo_banner(root: Control) -> void:
	var btn := Button.new()
	btn.name = "DemoBanner"
	btn.text = "%s   ·   ⭐ Version complète" % Edition.demo_banner_text()
	btn.anchor_left = 0.5
	btn.anchor_right = 0.5
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -330.0
	btn.offset_right = 330.0
	btn.offset_top = 18.0
	btn.offset_bottom = 78.0
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color(0.20, 0.12, 0.02))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.80, 0.30, 0.94)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.45, 0.28, 0.05)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.pressed.connect(Edition.open_full_version)
	root.add_child(btn)


## V460 : au démarrage, signale une sauvegarde Google Drive plus récente que celle de l'appareil.
func _cloud_startup_check(root: Control) -> void:
	var info: Dictionary = await CloudSave.startup_check(get_tree())
	if info.is_empty() or not is_instance_valid(root) or not root.is_inside_tree():
		return
	root.add_child(CloudSave.startup_popup(get_tree(), info))


## Une seule entrée vers les sauvegardes. Aucun lancement de combat ni création implicite.
func _enter_game() -> void:
	PlayTimer.flush()
	GameManager.active_save = {}
	GameManager.active_slot = -1
	GameManager.clear_custom_team()
	GameManager.clear_combat_goal()
	GameManager.menu_intent = ""
	get_tree().change_scene_to_file("res://scenes/SaveSlots.tscn")


func _build_actions(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "MenuActions"
	panel.anchor_left = 0.620
	panel.anchor_right = 0.853
	panel.anchor_top = 0.555
	panel.anchor_bottom = 0.936
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#192732")
	frame.border_color = Color("#bda36d")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(23)
	frame.content_margin_left = 16
	frame.content_margin_right = 16
	frame.content_margin_top = 16
	frame.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", frame)
	parent.add_child(panel)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	panel.add_child(actions)
	_menu_button(actions, "Entrer", "Entrer", true, _enter_game)
	_menu_button(actions, "Options", "Options", false, func() -> void:
		get_tree().change_scene_to_file("res://scenes/Settings.tscn"))
	_menu_button(actions, "Quitter", "Quitter", false, func() -> void:
		get_tree().quit())


func _menu_button(parent: VBoxContainer, node_name: String, caption: String, primary: bool, action: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 32 if primary else 27)
	button.add_theme_color_override("font_color", Color("#fff1d2"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#31593a") if primary else Color("#263745")
	normal.border_color = Color("#c3a76a")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(15)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.13)
	hover.border_color = Color("#ffe4a3")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.18)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.pressed.connect(action)
	parent.add_child(button)
