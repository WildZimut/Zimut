extends RefCounted
## MainQuestInvitation.gd — invitation autonome aux quêtes principales (passe 04, 02).
##
## Logique partagée par AdventureOpen3D (dont hérite AdventureIso) et Adventure3D, qui ne
## partagent pas la même classe de base. Les dictionnaires de sauvegarde ne sont jamais modifiés
## par la détection ; seule la présence de la modale est mémorisée pour la session en cours.

const U = preload("res://scripts/UiKit.gd")
const INVITATION_ZONE := "foret_sylve"
const ACCENT := Color(1.0, 0.82, 0.35)

## Clés de slots déjà invités depuis le lancement du jeu. Une static persiste aux changements
## de scène (retour de combat), mais pas à un redémarrage : « Plus tard » est donc reproposé à
## la session suivante, sans écrire de drapeau dans la sauvegarde.
static var _offered_sessions: Dictionary = {}


static func reset_sessions() -> void:
	_offered_sessions.clear()


## Première chaîne à proposer : la Sylve et Orlane. Les autres nations restent visibles dans
## le journal, mais une seule invitation globale est due tant qu'aucune chaîne n'a commencé.
static func invitation_zone(save: Dictionary, adv: Dictionary) -> String:
	if QuestsMain.started(adv) or not QuestsMain.unlocked(save, INVITATION_ZONE):
		return ""
	return INVITATION_ZONE


## À appeler à l'entrée en Aventure, au retour de combat, après une remise ou un gain de niveau,
## et à la fermeture d'une fenêtre. Si une fenêtre ou un combat est actif, ne rien ouvrir : le
## prochain appel après fermeture/retake fera office de reprise en attente.
static func check(scene: Node) -> bool:
	if not is_instance_valid(scene):
		return false
	# Comparaison plutôt que bool(null) : _entering_combat n'existe que dans la vue ISO.
	# Object.get() renvoie null pour une propriété absente et bool(null) est invalide en GDScript.
	if scene.get("_left") == true or scene.get("_entering_combat") == true:
		return false
	if scene.get("_modal_root") != null or scene.get("_overlay") != null:
		return false
	var manager: Node = scene.get("manager") as Node
	if manager == null:
		return false
	var save: Dictionary = manager.get("save") as Dictionary
	var adv: Dictionary = manager.get("state") as Dictionary
	var zone: String = invitation_zone(save, adv)
	if zone == "":
		return false
	var session_key: String = str(GameManager.active_slot)
	if _offered_sessions.has(session_key):
		return false
	var debut: Array = QuestsMain.nation_def(zone).get("debut", []) as Array
	if debut.is_empty():
		return false
	if not _show(scene, save, zone, debut):
		return false
	_offered_sessions[session_key] = true
	return true


static func _formatted_text(save: Dictionary, lines: Array) -> String:
	var fem: String = "e" if String(save.get("gender", "m")) == "f" else ""
	var pseudo: String = String(save.get("name", ""))
	if pseudo == "":
		pseudo = "voyageuse" if fem == "e" else "voyageur"
	var formatted := PackedStringArray()
	for line: Variant in lines:
		formatted.append(String(line).replace("{pseudo}", pseudo).replace("{e}", fem))
	return "\n\n".join(formatted)


static func _show(scene: Node, save: Dictionary, zone: String, debut: Array) -> bool:
	var box: VBoxContainer = scene.call("_modal", "✦ Quêtes principales", ACCENT) as VBoxContainer
	if box == null:
		return false
	var modal: Control = scene.get("_modal_root") as Control
	if modal == null:
		return false
	modal.name = "MainQuestInvitation"
	var vp: Vector2 = scene.get_viewport().get_visible_rect().size
	var panel: PanelContainer = box.get_parent() as PanelContainer
	if panel != null:
		panel.custom_minimum_size = Vector2(minf(680.0, maxf(280.0, vp.x - 32.0)), 0)
	# Le texte défile si l'écran est petit ; les deux actions restent hors de la zone défilante.
	var scroll := ScrollContainer.new()
	scroll.name = "MainQuestScroll"
	scroll.custom_minimum_size = Vector2(0, clampf(vp.y * 0.30, 80.0, 220.0))
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(scroll)
	box.add_child(scroll)
	var text: Label = U.lbl(_formatted_text(save, debut), 21, U.C_TXT)
	text.name = "MainQuestText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var guide: Button = scene.call("_btn", "Me guider", ACCENT, 22, Vector2(0, 64)) as Button
	guide.name = "MainQuestGuide"
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide.pressed.connect(func() -> void: _guide(scene, zone))
	row.add_child(guide)
	var later: Button = scene.call("_btn", "Plus tard", U.C_BORDER, 22, Vector2(0, 64)) as Button
	later.name = "MainQuestLater"
	later.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	later.pressed.connect(func() -> void: scene.call("_close_modal"))
	row.add_child(later)
	return true


static func _guide(scene: Node, zone: String) -> void:
	scene.call("_close_modal")
	scene.call("_open_full_map")
	var atlas: Node = scene.get("_atlas") as Node
	if atlas == null:
		return
	if atlas.has_method("open_main_quest"):
		atlas.call("open_main_quest", zone)
	else:
		atlas.call("open_quests", "%s:main" % zone)
