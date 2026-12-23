extends CanvasLayer
## TeamSelectionUI.gd — Sélection d'équipe refondue façon Waven :
## une vignette de classe à la fois, navigation ‹ ›, descriptif et stats,
## bouton AJOUTER/RETIRER, aperçu de l'équipe en cours (3 emplacements).

signal combat_requested(team_data: Array)
signal back_requested

const MAX_TEAM_SIZE := 3
const MIN_TEAM_SIZE := 1   ## V453 : équipe de 1, 2 ou 3 héros
const COL_PANEL := Color(0.94, 0.89, 0.78, 0.97)
const COL_BORDER := Color(0.72, 0.58, 0.28, 1.0)
const COL_TXT := Color(0.22, 0.15, 0.05)

const CLASS_COLORS: Dictionary = {
	"Tank":       Color(0.15, 0.45, 0.85),
	"Assassin":   Color(0.85, 0.15, 0.15),
	"Chasseur":   Color(0.15, 0.62, 0.15),
	"Mage":       Color(0.60, 0.20, 0.82),
	"Druide":     Color(0.95, 0.60, 0.10),
	"Heal":       Color(0.10, 0.75, 0.75),
	"Invocateur": Color(0.55, 0.15, 0.60),
	"Sylvain":     Color(0.35, 0.65, 0.25),
	"Géomancien":  Color(0.85, 0.62, 0.25),
	"Artificier": Color(0.90, 0.45, 0.20),
	"Champion":   Color(0.78, 0.18, 0.22),
	"Magnétiseur": Color(0.45, 0.62, 0.78),
}

const CLASS_META: Dictionary = {
	"Tank":       {"icon": "🛡️", "description": "Résistant, haute défense, encaisse pour l'équipe."},
	"Assassin":   {"icon": "🗡️", "description": "Rapide, dégâts élevés, frappe les cibles fragiles."},
	"Chasseur":   {"icon": "🏹", "description": "Polyvalent à distance, bon équilibre attaque/défense."},
	"Mage":       {"icon": "🔮", "description": "Dégâts magiques élevés, faible défense."},
	"Druide":     {"icon": "🌿", "description": "Maître de la nature, soigne et renforce avec des sorts naturels."},
	"Heal":       {"icon": "❤️", "description": "Spécialiste des soins et de la survie."},
	"Invocateur": {"icon": "🎭", "description": "Invoque des créatures, contrôle le champ."},
	"Sylvain":     {"icon": "🌿", "description": "Maître des plantes : invoque la forêt, empoisonne et soigne par la sève."},
	"Géomancien":     {"icon": "🪨", "description": "Mage de pierre et de sable : érige piliers, murs et failles pour bloquer, isoler et protéger."},
	"Artificier": {"icon": "💣", "description": "Pose bombes, mines, tourelles et glyphes, les couple en barrières et les déclenche au bon moment."},
	"Champion":   {"icon": "⚔️", "description": "Guerrier mobile en armure de fer : charge, prend de l'élan et frappe en tournoyant."},
	"Magnétiseur": {"icon": "🧲", "description": "Maître du métal : attire, repousse, arrache les armures et forge des boucliers de limaille."},
}

var classes: Array[String] = []       # classes disponibles (triées)
var current: int = 0                 # index de la vignette affichée
var team: Array[String] = []         # classes sélectionnées

const U = preload("res://scripts/UiKit.gd")

var _root: Control
var _grid: GridContainer             # vignettes des 9 classes
var _class_tiles: Dictionary = {}    # classe -> Button
var _portrait: TextureRect
var _name_label: Label
var _desc_label: Label
var _stats_label: Label
var _action_btn: Button
var _team_slots: Array = []          # [Panel, ...]
var _team_title: Label
var _team_frame: Control
var _title: Label
var _fight_btn: Button
var _equip_btn: Button
var _lead_btn: Button
var _chars_btn: Button
var _fight_sel_label: Label
var _fight_prev_btn: Button
var _fight_next_btn: Button
var _goal_label: Label               # objectif du combat + synergies de l'équipe
var _player_label: Label             # V47 : niveau du joueur + prochain déblocage
var _unlock_btn: Button              # V47 : choisir un héros à débloquer
var _goal_picker: OptionButton       # Passe 02 (03) : objectif de victoire alternatif
var _info_rich: RichTextLabel        # V47 : points forts / faibles / conseil

func _ready() -> void:
	_load_classes()
	_build()
	_restore_previous_team()

## Reprise de l'équipe du combat précédent (modifiable librement ensuite).
func _restore_previous_team() -> void:
	team.clear()
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	for m: Dictionary in GameManager.active_save.get("team", []):
		var classe: String = String(m.get("classe", ""))
		if team.size() < _team_capacity() and classe != "" and classes.has(classe) and not team.has(classe) and not _is_stationed(classe) and not _is_locked(classe):
			team.append(classe)
	refresh()

## Conquête : un héros gouverneur ou en mission de lieutenance ne part plus en assaut.
func _is_locked(classe: String) -> bool:
	if GameManager.active_save.is_empty():
		return false
	return not HeroUnlock.is_unlocked(GameManager.active_save, classe)

func _is_stationed(classe: String) -> bool:
	if GameManager.active_save.is_empty():
		return false
	# V145 : en défense de sa propre ville, le gouverneur se bat avec l'équipe.
	var cq: Dictionary = GameManager.active_save.get("conquest", {})
	if ConquestSystem.is_defense_battle(cq) and ConquestSystem.hero_city(cq, classe) == String(cq.get("pending_city", "")) \
			and String(cq.get("pending_city", "")) != "":
		return false
	return ProgressionManager.conquest_busy_heroes(GameManager.active_save).has(classe)

func _load_classes() -> void:
	# Stats depuis classes.txt (meilleur niveau), fallback méta
	var file := FileAccess.open("res://data/classes.txt", FileAccess.READ)
	var stats_by_class: Dictionary = {}
	if file:
		var content := file.get_as_text()
		file.close()
		var lines := content.split("\n")
		if lines.size() > 1:
			var headers := lines[0].split(",")
			for i: int in range(headers.size()):
				headers[i] = headers[i].strip_edges()
			for i: int in range(1, lines.size()):
				var cols := lines[i].strip_edges().split(",")
				if cols.size() < 2:
					continue
				var classe: String = cols[0].strip_edges()
				if stats_by_class.has(classe):
					continue  # première ligne = niveau le plus bas, on garde la meilleure plus bas
				var d: Dictionary = {}
				for j: int in range(headers.size()):
					if j < cols.size():
						d[headers[j]] = cols[j].strip_edges()
				stats_by_class[classe] = d
	# Ordre d'affichage voulu
	var order: Array[String] = ["Tank", "Assassin", "Chasseur", "Mage", "Druide", "Heal", "Invocateur", "Sylvain", "Géomancien", "Artificier", "Champion", "Magnétiseur"]
	classes.clear()
	for c: String in order:
		if HeroUnlock.eligible(GameManager.active_save, c):
			classes.append(c)

func _refresh_player_row() -> void:
	if _player_label == null:
		return
	var save: Dictionary = GameManager.active_save
	var show: bool = not save.is_empty() and save.has("heroes_unlocked")
	_player_label.visible = show
	_unlock_btn.visible = false
	if not show:
		return
	var pend: int = HeroUnlock.pending_unlocks(save)
	var nxt: int = HeroUnlock.next_unlock_level(save)
	var txt: String = "👤 Niveau du joueur %d" % HeroUnlock.player_level(save)
	if pend == 0 and nxt > 0:
		txt += "\nprochain héros : niveau %d" % nxt
	elif pend == 0:
		txt += "\ntous les héros débloqués"
	_player_label.text = txt
	_unlock_btn.visible = pend > 0
	_unlock_btn.text = "🔓  DÉBLOQUER UN HÉROS  (%d)" % pend

func _stat_line(classe: String) -> String:
	var has_save: bool = GameManager.active_slot >= 0 and not GameManager.active_save.is_empty()
	var level: int = ProgressionManager.START_LEVEL
	var st: Dictionary = {}
	var extra: String = ""
	if has_save:
		var save: Dictionary = GameManager.active_save
		var member: Dictionary = {"classe": classe, "equipment": {}}
		for m: Dictionary in save.get("team", []):
			if String(m.get("classe", "")) == classe:
				member = m
		st = ProgressionManager.member_stats(save, member)
		var ent: Dictionary = ProgressionManager.roster_entry(save, classe)
		level = int(st.get("level", level))
		var nxt: int = ProgressionManager.xp_for_level(mini(Edition.max_level(), level + 1))
		extra = "Niv %d  ·  XP %d / %d" % [level, int(ent.get("xp", 0)), nxt]
		if int(ent.get("unspent", 0)) > 0:
			extra += "\n✦ %d points de caractéristiques à répartir" % int(ent["unspent"])
	else:
		var row: Dictionary = ProgressionManager.class_row(classe, level)
		if not row.is_empty():
			st = {"max_pv": row["vita"], "pa": row["pa"], "pm": row["pm"], "force": row["force"],
				"intelligence": row["intelligence"], "agility": row["agility"], "wisdom": row["wisdom"],
				"defense": row["defense"]}
		extra = "Niv %d (combat rapide)" % level
	if st.is_empty():
		return extra
	return "%s\nPV %d · PA %d · PM %d\nForce %d · Intel %d · Agi %d\nSagesse %d · Déf %d" % [
		extra, int(st["max_pv"]), int(st["pa"]), int(st["pm"]),
		int(st["force"]), int(st["intelligence"]), int(st["agility"]),
		int(st["wisdom"]), int(st["defense"])]

func _stats_for(classe: String) -> Dictionary:
	# Recharge rapide : classes.txt déjà parsé au _ready ; on garde un cache simple
	if _stats_cache.is_empty():
		_parse_stats()
	return _stats_cache.get(classe, {})

var _stats_cache: Dictionary = {}

func _parse_stats() -> void:
	_stats_cache = {}
	var file := FileAccess.open("res://data/classes.txt", FileAccess.READ)
	if file == null:
		return
	var content := file.get_as_text()
	file.close()
	var lines := content.split("\n")
	if lines.size() < 2:
		return
	var headers := lines[0].strip_edges().split(",")
	for i: int in range(headers.size()):
		headers[i] = headers[i].strip_edges()
	for i: int in range(1, lines.size()):
		var cols := lines[i].strip_edges().split(",")
		if cols.size() < 3:
			continue
		var classe: String = cols[0].strip_edges()
		if classe == "":
			continue
		var d: Dictionary = {}
		for j: int in range(headers.size()):
			if j < cols.size():
				d[headers[j]] = cols[j].strip_edges()
		# garder le niveau le plus proche de 10 (niveau du joueur) sans le dépasser
		var lvl_new: int = int(d.get("Niveau", "0"))
		var old: Dictionary = _stats_cache.get(classe, {})
		var lvl_old: int = int(old.get("Niveau", "-1"))
		if lvl_old < 0:
			_stats_cache[classe] = d
		else:
			var best_old: int = lvl_old if lvl_old <= 10 else 1000000
			var best_new: int = lvl_new if lvl_new <= 10 else 1000000
			if best_new < best_old or (lvl_old > 10 and lvl_new in range(10, lvl_old)):
				_stats_cache[classe] = d

# ═══════════════════════════════════════════════════════════════════════════
#  Construction de l'interface
# ═══════════════════════════════════════════════════════════════════════════

func _build() -> void:
	# Refonte V17 : style sombre et doré (comme la Forge et Mes Parties), toutes les
	# classes visibles d'un coup (un appui pour choisir), interface agrandie (UiFit).
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.10, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_root = Control.new()
	add_child(_root)
	UiFit.apply(_root, 1.0, Vector2(1300, 760))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	# ── En-tête : retour + titre du combat
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	page.add_child(top)
	var back := U.btn("←  MONDE" if _adventure_world_back() else "←  MENU", Color(0.45, 0.52, 0.70), 22, Vector2(170, 58))
	back.pressed.connect(_on_back)
	top.add_child(back)
	_title = U.lbl("", 30, Color(1.0, 0.86, 0.4), true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_title)
	# V48 : niveau du joueur + déblocage de héros (colonne de droite de l'en-tête)
	var pcol := VBoxContainer.new()
	pcol.custom_minimum_size = Vector2(250, 0)
	pcol.add_theme_constant_override("separation", 4)
	top.add_child(pcol)
	_player_label = U.lbl("", 18, Color(0.70, 0.85, 1.0))
	_player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_player_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pcol.add_child(_player_label)
	_unlock_btn = U.btn("🔓  DÉBLOQUER UN HÉROS", Color(0.95, 0.78, 0.30), 18, Vector2(250, 40))
	_unlock_btn.name = "UnlockHeroBtn"
	_unlock_btn.pressed.connect(_on_unlock_hero)
	pcol.add_child(_unlock_btn)

	# ── Sélecteur de combat (rejouer un combat déjà gagné)
	var sel_row := HBoxContainer.new()
	sel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sel_row.add_theme_constant_override("separation", 12)
	page.add_child(sel_row)
	_fight_prev_btn = U.btn("◀", Color(0.45, 0.52, 0.70), 22, Vector2(64, 48))
	_fight_prev_btn.pressed.connect(_on_fight_prev)
	sel_row.add_child(_fight_prev_btn)
	_fight_sel_label = U.lbl("", 20, U.C_DIM)
	_fight_sel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fight_sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fight_sel_label.custom_minimum_size = Vector2(700, 0)
	sel_row.add_child(_fight_sel_label)
	_fight_next_btn = U.btn("▶", Color(0.45, 0.52, 0.70), 22, Vector2(64, 48))
	_fight_next_btn.pressed.connect(_on_fight_next)
	sel_row.add_child(_fight_next_btn)

	_goal_label = U.lbl("", 19, Color(1.0, 0.80, 0.42))
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_goal_label)

	# ── Passe 02 (03) : objectif de victoire alternatif (défaut = élimination, rétro-compatible)
	var goal_row := HBoxContainer.new()
	goal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	goal_row.add_theme_constant_override("separation", 12)
	page.add_child(goal_row)
	goal_row.add_child(U.lbl("Objectif de victoire :", 19, U.C_DIM))
	_goal_picker = OptionButton.new()
	for choice: Array in [["eliminate", "Éliminer tous les ennemis"], ["survive", "Survivre 5 rounds"],
			["protect", "Protéger le chef d'équipe"], ["hold", "Tenir la rune 3 rounds de suite"]]:
		_goal_picker.add_item(String(choice[1]))
		_goal_picker.set_item_metadata(_goal_picker.item_count - 1, String(choice[0]))
	_goal_picker.custom_minimum_size = Vector2(360, 44)
	_goal_picker.add_theme_font_size_override("font_size", 19)
	goal_row.add_child(_goal_picker)

	# ── Corps : grille des classes | fiche de la classe choisie
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	page.add_child(body)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.add_theme_stylebox_override("panel", U.box(Color(0.08, 0.10, 0.16, 0.95), Color(0.62, 0.50, 0.26), 16, 3, 12))
	body.add_child(left)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	left.add_child(_grid)
	for c: String in classes:
		var tile := Button.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0, 96)
		tile.focus_mode = Control.FOCUS_NONE
		tile.icon = _class_texture(c)
		tile.expand_icon = true
		tile.add_theme_constant_override("icon_max_width", 76)
		tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tile.add_theme_font_size_override("font_size", 21)
		for st_name in ["font_color", "font_hover_color", "font_pressed_color"]:
			tile.add_theme_color_override(st_name, U.C_TXT)
		var cls: String = c
		tile.pressed.connect(func() -> void:
			current = classes.find(cls)
			refresh())
		_grid.add_child(tile)
		_class_tiles[c] = tile

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", U.box(Color(0.10, 0.11, 0.17, 0.97), Color(0.95, 0.70, 0.30), 18, 3, 16))
	body.add_child(card)
	var card_box := VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 6)
	card.add_child(card_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	card_box.add_child(head)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(130, 130)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.add_child(_portrait)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(hv)
	_name_label = U.lbl("", 34, Color(1.0, 0.90, 0.6), true)
	hv.add_child(_name_label)
	_desc_label = U.lbl("", 19, U.C_DIM)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size = Vector2(300, 0)
	hv.add_child(_desc_label)
	var info_sc := ScrollContainer.new()
	info_sc.custom_minimum_size = Vector2(0, 100)
	info_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_sc.scroll_deadzone = 8
	card_box.add_child(info_sc)
	_info_rich = RichTextLabel.new()
	_info_rich.bbcode_enabled = true
	_info_rich.fit_content = true
	_info_rich.scroll_active = false
	_info_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for fs in ["normal_font_size", "bold_font_size"]:
		_info_rich.add_theme_font_size_override(fs, 20)
	_info_rich.mouse_filter = Control.MOUSE_FILTER_PASS   # glisser n'importe où dans la fiche fait défiler
	_info_rich.add_theme_color_override("default_color", Color(0.82, 0.85, 0.92))
	info_sc.add_child(_info_rich)
	_stats_label = U.lbl("", 21, U.C_TXT)
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_box.add_child(_stats_label)
	_action_btn = U.btn("", Color(0.45, 0.80, 0.50), 24, Vector2(0, 64))
	_action_btn.pressed.connect(_on_action)
	card_box.add_child(_action_btn)

	# ── Bas : équipe (3 emplacements) + boutons
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	page.add_child(bottom)
	var tools := VBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	bottom.add_child(tools)
	var chars := U.btn("📈  PERSONNAGES", Color(0.40, 0.60, 0.90), 20, Vector2(260, 52))
	_chars_btn = chars
	chars.tooltip_text = "Niveaux, XP et répartition des points de caractéristiques."
	chars.pressed.connect(_on_characters)
	tools.add_child(chars)
	var eq := U.btn("🎒  ÉQUIPEMENT", Color(0.85, 0.62, 0.25), 20, Vector2(260, 52))
	_equip_btn = eq
	eq.tooltip_text = "Équiper vos personnages avec les objets gagnés."
	eq.pressed.connect(_on_equipment)
	tools.add_child(eq)
	var lead := U.btn("★  EXPLORATEUR", Color(0.95, 0.78, 0.30), 20, Vector2(260, 52))
	_lead_btn = lead
	lead.tooltip_text = "Héros du groupe qui incarne ton personnage sur la carte d'Aventure."
	lead.pressed.connect(_on_lead)
	tools.add_child(lead)
	# Cadre « TON ÉQUIPE » : met bien en évidence les 3 emplacements du groupe.
	var team_frame := PanelContainer.new()
	_team_frame = team_frame
	team_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_frame.add_theme_stylebox_override("panel", U.box(Color(0.20, 0.15, 0.05, 0.95), Color(1.0, 0.82, 0.30), 16, 4, 10))
	bottom.add_child(team_frame)
	var team_box := VBoxContainer.new()
	team_box.add_theme_constant_override("separation", 6)
	team_frame.add_child(team_box)
	_team_title = U.lbl("", 22, Color(1.0, 0.86, 0.4), true)
	_team_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# V454 : le titre ne doit jamais élargir l'écran (il repoussait le panneau de droite et COMBATTRE hors de vue)
	_team_title.custom_minimum_size = Vector2(0, 0)
	_team_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_team_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Déc. 2026 : équipes enregistrées (mêmes héros, builds différents) à côté du titre
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	team_box.add_child(title_row)
	title_row.add_child(_team_title)
	var presets_btn := U.btn("👥  ÉQUIPES", Color(0.70, 0.55, 0.95), 18, Vector2(170, 44))
	presets_btn.name = "PresetsButton"
	presets_btn.tooltip_text = "Équipes enregistrées : chaque équipe retient ses héros et le build de chacun (voie, sorts, équipement, style)."
	presets_btn.disabled = GameManager.active_save.is_empty()
	presets_btn.pressed.connect(_open_presets)
	title_row.add_child(presets_btn)
	var team_row := HBoxContainer.new()
	team_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_row.alignment = BoxContainer.ALIGNMENT_CENTER
	team_row.add_theme_constant_override("separation", 10)
	team_box.add_child(team_row)
	_team_slots.clear()
	for i: int in range(MAX_TEAM_SIZE):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(200, 112)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.focus_mode = Control.FOCUS_NONE
		slot.expand_icon = true
		slot.add_theme_constant_override("icon_max_width", 72)
		slot.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot.add_theme_font_size_override("font_size", 20)
		for st_name in ["font_color", "font_hover_color", "font_pressed_color"]:
			slot.add_theme_color_override(st_name, U.C_TXT)
		var idx: int = i
		slot.pressed.connect(func() -> void:
			if idx < team.size():
				current = classes.find(team[idx])
				refresh())
		team_row.add_child(slot)
		_team_slots.append(slot)
	var go := U.btn("⚔  COMBATTRE", Color(0.40, 0.80, 0.40), 24, Vector2(330, 112))
	go.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fight_btn = go
	go.pressed.connect(_on_combat)
	bottom.add_child(go)

	refresh()


## Portrait d'une classe (sprite du héros).
func _class_texture(classe: String) -> Texture2D:
	var tex_path := "res://assets/sprites/players/%s.png" % EntityView.sprite_key(classe)
	return load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null


## Retour à la fenêtre des parties : l'équipe composée ici est enregistrée (avant, elle ne l'était
## qu'au lancement d'un combat — un changement fait puis « Retour » était perdu).
func _on_back() -> void:
	back_requested.emit()
	PlayTimer.flush()
	_save_team_if_changed()
	var to_world: bool = _adventure_world_back()
	if to_world:
		var adv: Dictionary = GameManager.active_save.get("adventure", {})
		adv["pending_challenge"] = ""     # défi abandonné : le groupe / le donjon reste en place
		GameManager.active_save["adventure"] = adv
	if GameManager.active_slot >= 0 and not GameManager.active_save.is_empty():
		ProgressionManager.write_save(GameManager.active_slot, GameManager.active_save)
	get_tree().change_scene_to_file(GameSettings.adventure_scene() if to_world else "res://scenes/SaveSlots.tscn")


## V452 : défi d'Aventure 3D (monstres ou donjon) refusé à l'écran d'équipe → retour direct au monde, sans repasser par « Mes Parties ».
func _adventure_world_back() -> bool:
	var sv: Dictionary = GameManager.active_save
	if sv.is_empty() or String(sv.get("campaign_mode", "")) != "adventure":
		return false
	if String(sv.get("adventure_view", "")) not in ["open3d", "3d", "iso"]:
		return false
	return String((sv.get("adventure", {}) as Dictionary).get("pending_challenge", "")) != ""


## Sélecteur de combat : rejouer un combat déjà gagné (XP réduite si plus bas que le niveau
## du perso, mais loots et ressources) pour progresser si l'on bloque sur le dernier combat.
func _on_fight_prev() -> void:
	_shift_fight(-1)

func _on_fight_next() -> void:
	_shift_fight(1)

func _shift_fight(delta: int) -> void:
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	var save: Dictionary = GameManager.active_save
	ProgressionManager.select_fight(save, ProgressionManager.selected_fight_number(save) + delta)
	ProgressionManager.write_save(GameManager.active_slot, save)
	refresh()

func _nav_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(90, 90)
	b.add_theme_font_size_override("font_size", 48)
	b.add_theme_color_override("font_color", COL_TXT)
	b.add_theme_stylebox_override("normal", _flat(COL_PANEL, COL_BORDER, 16, 3))
	b.add_theme_stylebox_override("hover", _flat(Color(1.0, 0.92, 0.6), COL_BORDER, 16, 3))
	# la flèche ne doit pas s'étirer verticalement
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _std_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", COL_TXT)
	b.add_theme_stylebox_override("normal", _flat(col.lightened(0.35), col.darkened(0.2), 14, 3))
	b.add_theme_stylebox_override("hover", _flat(col.lightened(0.5), col.darkened(0.2), 14, 3))
	return b

# ═══════════════════════════════════════════════════════════════════════════
#  Navigation & sélection
# ═══════════════════════════════════════════════════════════════════════════

func _rotate(dir: int) -> void:
	current = (current + dir + classes.size()) % classes.size()
	refresh()

func _team_capacity() -> int:
	return HeroUnlock.team_capacity(GameManager.active_save)

func current_class() -> String:
	return classes[current]

func _on_action() -> void:
	var classe := current_class()
	if _is_stationed(classe) or _is_locked(classe):
		return
	if team.has(classe):
		team.erase(classe)
	else:
		if team.size() >= _team_capacity():
			return
		team.append(classe)
	refresh()

## Héros qui incarne l'explorateur sur la carte d'Aventure (mémorisé dans la partie).
func lead_class() -> String:
	if GameManager.active_save.is_empty():
		return ""
	var c: String = String(ProgressionManager.adventure_state(GameManager.active_save).get("hero_class", ""))
	if team.has(c):
		return c
	return team[0] if not team.is_empty() else ""

func _on_lead() -> void:
	var c: String = current_class()
	if not team.has(c) or GameManager.active_save.is_empty():
		return
	ProgressionManager.adventure_state(GameManager.active_save)["hero_class"] = c
	if GameManager.active_slot >= 0:
		ProgressionManager.write_save(GameManager.active_slot, GameManager.active_save)
	refresh()

func _on_unlock_hero() -> void:
	if GameManager.active_save.is_empty() or find_child("HeroPickUI", true, false) != null:
		return
	var root_node: Node = _root if _root != null else self
	HeroPickUI.open(root_node, GameManager.active_save, false, func(_p: Array) -> void:
		if GameManager.active_slot >= 0:
			ProgressionManager.write_save(GameManager.active_slot, GameManager.active_save)
		refresh())

func _on_combat() -> void:
	if team.size() < MIN_TEAM_SIZE or team.size() > _team_capacity():
		return
	# Construire team_data comme l'ancien format (classe + stats)
	var team_data: Array = []
	for classe: String in team:
		team_data.append({"name": classe, "data": {"name": classe}})
	combat_requested.emit(team_data)
	# Rediriger vers la logique existante du GameManager
	if GameManager.custom_team.is_empty() or true:
		var classes_arr: Array = []
		for m: Dictionary in team_data:
			classes_arr.append(m["name"])
		_sync_save_team(classes_arr)
	GameManager.set_custom_team(_build_custom_team())
	# Passe 02 (03) : objectif de victoire choisi dans la préparation (défaut = élimination).
	match String(_goal_picker.get_selected_metadata() if _goal_picker != null else "eliminate"):
		"survive":
			GameManager.set_combat_goal({"kind": "survive", "rounds": GameManager.GOAL_SURVIVE_ROUNDS})
		"protect":
			GameManager.set_combat_goal({"kind": "protect"})
		"hold":
			GameManager.set_combat_goal({"kind": "hold", "rounds": GameManager.GOAL_HOLD_ROUNDS})
		_:
			GameManager.clear_combat_goal()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _build_custom_team() -> Array:
	# Format attendu par _stats_from_custom : stats par classe
	var out: Array = []
	for classe: String in team:
		var s: Dictionary = _stats_for(classe)
		out.append({
			"classe": classe,
			"max_pv": int(s.get("Vita (PV)", 100)),
			"force": int(s.get("Force (CAC)", 10)),
			"intelligence": int(s.get("Intelligence (Magie)", 10)),
			"agilite": int(s.get("Agilité (Vit. Atk)", 10)),
			"sagesse": int(s.get("Sagesse (Précision)", 10)),
			"defense": int(s.get("Défense", 10)),
			"pa": int(s.get("PA", 6)),
			"pm": int(s.get("PM", 3)),
			"color": CLASS_COLORS.get(classe, Color(1, 1, 1)),
		})
	return out

## Écrit l'équipe sélectionnée dans la partie si elle diffère de celle enregistrée (taille valide).
## Les héros gouverneurs / retenus, absents de la sélection, ne sont pas écartés pour autant.
func _save_team_if_changed() -> void:
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	if team.size() < MIN_TEAM_SIZE or team.size() > _team_capacity():
		return
	var saved: Array[String] = []
	for m: Dictionary in GameManager.active_save.get("team", []):
		var c: String = String(m.get("classe", ""))
		if c != "" and classes.has(c) and not _is_stationed(c) and not _is_locked(c):
			saved.append(c)
	if saved == team:
		return
	var keep: Array = team.duplicate()
	for m2: Dictionary in GameManager.active_save.get("team", []):
		var c2: String = String(m2.get("classe", ""))
		if c2 != "" and not keep.has(c2) and _is_stationed(c2):
			keep.append(c2)
	ProgressionManager.rebuild_team(GameManager.active_save, keep)


func _sync_save_team(classes_arr: Array) -> void:
	# Partie active : mettre à jour l'équipe en conservant l'équipement par classe
	# (l'équipement des classes retirées retourne à l'inventaire)
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	ProgressionManager.rebuild_team(GameManager.active_save, classes_arr)
	ProgressionManager.write_save(GameManager.active_slot, GameManager.active_save)

func _on_characters() -> void:
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	for child in get_children():
		if child is CanvasLayer and child.get_script() != null:
			if String(child.get_script().resource_path).contains("CharacterSheetUI"):
				return
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	ui.layer = 10
	add_child(ui)
	ui.closed.connect(func() -> void:
		ui.queue_free()
		refresh())
	ui.open(GameManager.active_save, GameManager.active_slot, _preferred_class())

func _preferred_class() -> String:
	return current_class()

func _on_equipment() -> void:
	if GameManager.active_slot < 0 or GameManager.active_save.is_empty():
		return
	for child in get_children():
		if child is CanvasLayer and child.get_script() != null:
			if String(child.get_script().resource_path).contains("TeamEquipmentUI"):
				return
	var ui: CanvasLayer = (load("res://scripts/TeamEquipmentUI.gd") as GDScript).new()
	ui.layer = 10
	add_child(ui)
	ui.closed.connect(func() -> void:
		ui.queue_free()
		refresh())
	ui.open(GameManager.active_save, GameManager.active_slot)

# ═══════════════════════════════════════════════════════════════════════════
#  Rafraîchissement
# ═══════════════════════════════════════════════════════════════════════════

func refresh() -> void:
	var classe := current_class()
	var meta: Dictionary = ClassInfo.get_info(classe)
	var col: Color = CLASS_COLORS.get(classe, Color(0.5, 0.5, 0.5))

	# Toujours réinitialiser : sinon une image manquante garde le héros précédent.
	_portrait.texture = _class_texture(classe)
	_name_label.text = "%s  %s" % [meta["icon"], classe]
	_name_label.add_theme_color_override("font_color", col.lightened(0.45))
	var has_save0: bool = GameManager.active_slot >= 0 and not GameManager.active_save.is_empty()
	for c: String in _class_tiles.keys():
		var tile: Button = _class_tiles[c]
		var ccol: Color = CLASS_COLORS.get(c, Color(0.5, 0.5, 0.5))
		var sel: bool = c == classe
		var lvl_txt: String = ("\nNiv %d" % ProgressionManager.member_level(GameManager.active_save, c)) if has_save0 else ""
		var mark: String = "✓ " if team.has(c) else ("♞ " if _is_stationed(c) else ("🔒 " if _is_locked(c) else ""))
		tile.text = "%s%s%s" % [mark, c, lvl_txt]
		var bgc: Color = ccol.darkened(0.55) if team.has(c) else Color(0.12, 0.14, 0.21)
		var st_t: StyleBoxFlat = U.box(bgc, Color(1.0, 0.82, 0.35) if sel else ccol.darkened(0.1), 14, 4 if sel else 2, 8)
		tile.add_theme_stylebox_override("normal", st_t)
		tile.add_theme_stylebox_override("hover", st_t)
		tile.add_theme_stylebox_override("pressed", st_t)
		tile.modulate = Color(0.6, 0.6, 0.65) if _is_stationed(c) else (Color(0.45, 0.45, 0.5) if _is_locked(c) else Color.WHITE)
	_desc_label.text = "%s\ndifficulté %s" % [meta["role"], ClassInfo.stars(classe)]
	_info_rich.text = "%s\n\n%s" % [meta["description"], ClassInfo.details_text(classe)]
	_stats_label.text = _stat_line(classe)
	_refresh_player_row()

	var in_team: bool = team.has(classe)
	if _is_locked(classe):
		var need: int = HeroUnlock.unlock_level_for(GameManager.active_save, classe)
		_action_btn.text = "🔒  HÉROS VERROUILLÉ" + (("  (niv. joueur %d)" % need) if need > 0 else "")
		_action_btn.add_theme_stylebox_override("normal", U.box(Color(0.22, 0.22, 0.25), Color(0.4, 0.4, 0.45), 12, 2, 12))
	elif _is_stationed(classe):
		var home: String = ConquestSystem.hero_city(GameManager.active_save.get("conquest", {}), classe)
		_action_btn.text = "♞  GOUVERNEUR DE %s" % ProgressionManager.conquest_city_name(home).to_upper()
		_action_btn.add_theme_stylebox_override("normal", U.box(Color(0.22, 0.22, 0.25), Color(0.4, 0.4, 0.45), 12, 2, 12))
	elif in_team:
		_action_btn.text = "✕  RETIRER DE L'ÉQUIPE"
		_action_btn.add_theme_stylebox_override("normal", U.box(Color(0.55, 0.16, 0.13), Color(1.0, 0.45, 0.35), 12, 2, 12))
	else:
		var full: bool = team.size() >= _team_capacity()
		_action_btn.text = "＋  AJOUTER À L'ÉQUIPE" if not full else "ÉQUIPE PLEINE"
		_action_btn.add_theme_stylebox_override("normal", U.box(
			Color(0.18, 0.42, 0.20) if not full else Color(0.22, 0.22, 0.25),
			Color(0.45, 0.85, 0.45) if not full else Color(0.4, 0.4, 0.45), 12, 2, 12))

	var fight_no: int = 1
	var boss_fight: bool = false
	var next_lvl: int = 0
	if GameManager.active_slot >= 0 and not GameManager.active_save.is_empty():
		fight_no = ProgressionManager.next_fight_number(GameManager.active_save)
		boss_fight = ProgressionManager.is_boss_fight(GameManager.active_save)
		next_lvl = ProgressionManager.enemy_level_for(GameManager.active_save)
	var biome: String = ProgressionManager.next_biome(GameManager.active_save) if not GameManager.active_save.is_empty() else "Forêt"
	# Conquête : l'assaut se joue dans le biome de la ville ciblée,
	# avec son boss pour la dernière vague de siège.
	var city_name: String = ""
	if not GameManager.active_save.is_empty() and String(GameManager.active_save.get("campaign_mode", "")) == "conquest":
		var pending: String = String(GameManager.active_save.get("conquest", {}).get("pending_city", ""))
		if pending != "":
			biome = ProgressionManager.conquest_city_biome(pending)
			city_name = ProgressionManager.conquest_city_name(pending)
			boss_fight = ProgressionManager.conquest_siege_is_boss(GameManager.active_save.get("conquest", {}), pending) \
				and not ConquestSystem.is_defense_battle(GameManager.active_save.get("conquest", {}))
	# Aventure : le défi se joue dans le biome de la zone explorée, au niveau du POI.
	var challenge_name: String = ""
	if not GameManager.active_save.is_empty() \
			and String(GameManager.active_save.get("campaign_mode", "")) == "adventure":
		var adv: Dictionary = GameManager.active_save.get("adventure", {})
		biome = ProgressionManager.adventure_zone_biome(String(adv.get("zone", "foret_sylve")))
		var pkey: String = String(adv.get("pending_challenge", ""))
		if pkey.begins_with("mob:"):
			challenge_name = String(adv.get("pending_name", "Groupe de monstres"))
		elif pkey != "":
			var parts := pkey.split(",")
			if parts.size() >= 3:
				var poi: Dictionary = ProgressionManager.adventure_poi(String(parts[0]),
					Vector2i(int(parts[parts.size() - 2]), int(parts[parts.size() - 1])))
				challenge_name = String(poi.get("name", adv.get("pending_name", "Défi")))
	if boss_fight:
		if city_name != "":
			_title.text = "ASSAUT : %s — ☠ AFFRONTEZ %s ! (%d/%d)" % [city_name,
				(ProgressionManager.biome_boss("Roi Squelette" if biome == "Donjon" else biome)).to_upper(), team.size(), _team_capacity()]
		else:
			_title.text = "COMBAT %d — %s : ☠ AFFRONTEZ %s ! (%d/%d)" % [fight_no, ProgressionManager.biome_label(biome),
				ProgressionManager.biome_boss(biome).to_upper(), team.size(), _team_capacity()]
		_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	else:
		if challenge_name != "":
			_title.text = "DÉFI : %s · %s · CONSTITUEZ VOTRE ÉQUIPE (%d/%d)" % [challenge_name,
				ProgressionManager.biome_label(biome), team.size(), _team_capacity()]
		elif city_name != "":
			_title.text = "ASSAUT : %s · %s · CONSTITUEZ VOTRE ÉQUIPE (%d/%d)" % [city_name,
				ProgressionManager.biome_label(biome), team.size(), _team_capacity()]
		else:
			_title.text = "COMBAT %d — %s : CONSTITUEZ VOTRE ÉQUIPE (%d/%d)" % [fight_no, ProgressionManager.biome_label(biome),
				team.size(), _team_capacity()]
		_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	if _equip_btn:
		_equip_btn.disabled = GameManager.active_slot < 0 or GameManager.active_save.is_empty()
		_equip_btn.text = "🎒  ÉQUIPEMENT (%d)" % GameManager.active_save.get("inventory", []).size() if not _equip_btn.disabled else "🎒  ÉQUIPEMENT"
	if _chars_btn:
		var has_save2: bool = GameManager.active_slot >= 0 and not GameManager.active_save.is_empty()
		_chars_btn.disabled = not has_save2
		var pts: int = 0
		if has_save2:
			for m2: Dictionary in GameManager.active_save.get("team", []):
				pts += int(ProgressionManager.roster_entry(GameManager.active_save, String(m2.get("classe", ""))).get("unspent", 0))
		_chars_btn.text = "📈  PERSONNAGES (+%d)" % pts if pts > 0 else "📈  PERSONNAGES"
	if _fight_sel_label:
		var has_save3: bool = GameManager.active_slot >= 0 and not GameManager.active_save.is_empty()
		_fight_prev_btn.visible = has_save3
		_fight_next_btn.visible = has_save3
		if has_save3:
			var frontier: int = ProgressionManager.frontier_fight_number(GameManager.active_save)
			var replay: bool = fight_no < frontier
			_fight_prev_btn.disabled = fight_no <= 1
			_fight_next_btn.disabled = fight_no >= frontier
			if replay:
				_fight_sel_label.text = "↻ Combat %d rejoué (déjà gagné) · niveau %d — moins d'XP, mais loots et ressources" % [fight_no, next_lvl]
				_fight_sel_label.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
			else:
				_fight_sel_label.text = "Combat %d (progression) · niveau %d   —   ◀ pour rejouer un combat plus facile" % [fight_no, next_lvl]
				_fight_sel_label.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
		else:
			_fight_sel_label.text = ""
	if _fight_btn:
		if boss_fight:
			_fight_btn.text = "☠  COMBATTRE %s (nv%d)" % [ProgressionManager.biome_boss(biome).to_upper(), next_lvl]
		elif next_lvl > 0:
			var rp: bool = fight_no < ProgressionManager.frontier_fight_number(GameManager.active_save)
			_fight_btn.text = "%s — %s nv%d" % ["↻  REJOUER" if rp else "⚔  COMBATTRE", biome, next_lvl]
		else:
			_fight_btn.text = "⚔  COMBATTRE"

	# Aperçu de l'équipe
	for i: int in range(MAX_TEAM_SIZE):
		var slot: Button = _team_slots[i]
		slot.disabled = i >= _team_capacity()
		if i < team.size():
			var c: String = team[i]
			var ccol: Color = CLASS_COLORS.get(c, Color(0.4, 0.4, 0.4))
			slot.icon = _class_texture(c)
			slot.text = "%d · %s%s" % [i + 1, c, "  ★" if c == lead_class() else ""]
			if GameManager.active_slot >= 0 and not GameManager.active_save.is_empty():
				slot.text += "\nNiv %d" % ProgressionManager.member_level(GameManager.active_save, c)
				# Déc. 2026 : style du build actif, ★ si le build est cohérent (bonus de style)
				var coh: Dictionary = Styles.coherence(GameManager.active_save, c)
				if not coh.is_empty():
					slot.text += " · %s %s%s" % [String(coh["icon"]), String(coh["name"]), " ★" if bool(coh["active"]) else ""]
			var st_s: StyleBoxFlat = U.box(ccol.darkened(0.5), ccol.lightened(0.2), 14, 3, 8)
			slot.add_theme_stylebox_override("normal", st_s)
			slot.add_theme_stylebox_override("hover", st_s)
			slot.add_theme_stylebox_override("pressed", st_s)
		else:
			slot.icon = null
			slot.text = "  ＋ Héros %d\n  (%s)" % [i + 1, "à choisir" if i < MIN_TEAM_SIZE else "facultatif"]
			if slot.disabled:
				slot.text = "🔒  Héros %d\nNiv. joueur %d" % [i + 1, HeroUnlock.slot_level(i + 1)]
			var st_e: StyleBoxFlat = U.box(Color(0.08, 0.10, 0.15, 0.9), Color(0.28, 0.32, 0.42), 14, 2, 8)
			slot.add_theme_stylebox_override("normal", st_e)
			slot.add_theme_stylebox_override("hover", st_e)
			slot.add_theme_stylebox_override("pressed", st_e)
	if _lead_btn:
		var cc: String = current_class()
		_lead_btn.disabled = GameManager.active_save.is_empty() or not team.has(cc) or cc == lead_class()
		_lead_btn.text = "★  EXPLORATEUR : %s" % lead_class() if lead_class() != "" else "★  EXPLORATEUR"
	if _team_title:
		if team.is_empty():
			_team_title.text = "★ ÉQUIPE : 0 / %d — choisis 1 à %d héros" % [_team_capacity(), _team_capacity()]
		elif team.size() < MAX_TEAM_SIZE:
			var bonus: float = ClassRules.small_team_bonus(team.size())
			_team_title.text = "★ ÉQUIPE : %d / %d — prête ! Bonus XP et or ×%s" % [
				team.size(), _team_capacity(), ("%.1f" % bonus).replace(".", ",")]
		else:
			_team_title.text = "★ ÉQUIPE : %d / %d — prête au combat !" % [team.size(), _team_capacity()]
	if _fight_btn:
		_fight_btn.disabled = team.size() < MIN_TEAM_SIZE or team.size() > _team_capacity()
	if _goal_label:
		var parts: PackedStringArray = []
		if not GameManager.active_save.is_empty():
			var obj: Dictionary = ProgressionManager.combat_objective(GameManager.active_save)
			if not obj.is_empty():
				parts.append("◆ Objectif : %s (%s)" % [obj["label"], obj["reward_text"]])
		for sy: Dictionary in ProgressionManager.active_synergies(team):
			parts.append("✦ %s (%s) : %s" % [sy["name"], sy["pair"], sy["desc"]])
		# V42 : synergies de trio
		for sy: Dictionary in ProgressionManager.active_synergy_trios(team):
			parts.append("✦✦ %s (%s) : %s" % [sy["name"], sy["trio"], sy["desc"]])
		_goal_label.text = "\n".join(parts)
		_goal_label.visible = not parts.is_empty()
	_gultur_hint.call_deferred()

# ═══════════════════════════════════════════════════════════════════════════
#  Équipes enregistrées (déc. 2026)
# ═══════════════════════════════════════════════════════════════════════════

var _presets_layer: Control = null
var _presets_msg: String = ""


func _open_presets() -> void:
	if GameManager.active_save.is_empty():
		return
	if _presets_layer != null:
		_presets_layer.queue_free()
	_presets_layer = Control.new()
	_presets_layer.name = "PresetsDialog"
	_presets_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_presets_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_presets_layer.add_child(dim)
	# Déc. 2026 : CenterContainer plutôt qu'un calcul de position (la fenêtre sortait de l'écran, vide)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_presets_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "PresetsPanel"
	panel.custom_minimum_size = Vector2(1080, 0)
	panel.add_theme_stylebox_override("panel", U.box(Color(0.09, 0.10, 0.16, 0.98), Color(0.70, 0.55, 0.95), 18, 3, 18))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := U.lbl("👥  ÉQUIPES ENREGISTRÉES", 28, Color(0.85, 0.75, 1.0), true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := U.btn("✕  FERMER", Color(0.55, 0.55, 0.65), 18, Vector2(150, 48))
	close.pressed.connect(func() -> void:
		_presets_layer.queue_free()
		_presets_layer = null)
	head.add_child(close)
	var help := U.lbl("Chaque équipe retient ses héros et le build de chacun (voie, classe avancée, sorts, équipement, style). Les mêmes héros peuvent ainsi former deux équipes qui se jouent différemment.", 16, U.C_DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(1040, 0)   # largeur fixe : sinon le texte se calcule sur 0 px et la fenêtre devient immense
	v.add_child(help)
	if _presets_msg != "":
		v.add_child(U.lbl(_presets_msg, 17, Color(1.0, 0.55, 0.45)))
		_presets_msg = ""
	var data: Dictionary = GameManager.active_save
	for slot: int in range(TeamPresets.MAX_PRESETS):
		var p: Dictionary = TeamPresets.get_preset(data, slot)
		var empty: bool = TeamPresets.is_empty_slot(data, slot)
		var row_p := PanelContainer.new()
		row_p.name = "Preset_%d" % slot
		row_p.add_theme_stylebox_override("panel", U.box(Color(0.13, 0.14, 0.22), Color(0.45, 0.40, 0.65), 12, 2, 10))
		v.add_child(row_p)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_p.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var name_edit := LineEdit.new()
		name_edit.name = "PresetName_%d" % slot
		name_edit.text = String(p.get("name", "Équipe %d" % (slot + 1)))
		name_edit.add_theme_font_size_override("font_size", 20)
		name_edit.custom_minimum_size = Vector2(320, 40)
		name_edit.text_submitted.connect(func(txt: String) -> void:
			TeamPresets.rename(data, slot, txt)
			ProgressionManager.write_save(GameManager.active_slot, data))
		info.add_child(name_edit)
		var sumy := U.lbl("(vide)" if empty else TeamPresets.summary(data, slot), 15, U.C_DIM if empty else U.C_TXT)
		sumy.clip_text = true
		info.add_child(sumy)
		var load_b := U.btn("CHARGER", Color(0.45, 0.80, 0.50), 18, Vector2(140, 52))
		load_b.name = "PresetLoad_%d" % slot
		load_b.disabled = empty
		load_b.pressed.connect(func() -> void: _load_preset(slot))
		row.add_child(load_b)
		var save_b := U.btn("ENREGISTRER ICI", Color(0.95, 0.75, 0.35), 18, Vector2(210, 52))
		save_b.name = "PresetSave_%d" % slot
		save_b.disabled = team.is_empty()
		save_b.tooltip_text = "Enregistre l'équipe actuelle et le build actif de chaque héros dans cet emplacement."
		save_b.pressed.connect(func() -> void:
			TeamPresets.save_slot(data, slot, team.duplicate(), name_edit.text)
			ProgressionManager.write_save(GameManager.active_slot, data)
			_open_presets()
			refresh())
		row.add_child(save_b)
		var del_b := U.btn("✕", Color(0.85, 0.45, 0.40), 18, Vector2(52, 52))
		del_b.disabled = empty
		del_b.tooltip_text = "Effacer cet emplacement (les builds des héros sont conservés)."
		del_b.pressed.connect(func() -> void:
			TeamPresets.clear(data, slot)
			ProgressionManager.write_save(GameManager.active_slot, data)
			_open_presets())
		row.add_child(del_b)


func _load_preset(slot: int) -> void:
	var data: Dictionary = GameManager.active_save
	var heroes: Array = TeamPresets.get_preset(data, slot).get("heroes", [])
	if heroes.size() > _team_capacity():
		_presets_msg = "Cette équipe dépasse tes emplacements disponibles."
		_open_presets()
		return
	for c: Variant in heroes:
		if _is_locked(String(c)) or _is_stationed(String(c)):
			_presets_msg = "%s n'est pas disponible (verrouillé ou gouverneur d'une ville)." % Loc.class_name_of(String(c))
			_open_presets()
			return
	TeamPresets.load_slot(data, slot)
	team.clear()
	for c2: Variant in heroes:
		team.append(String(c2))
	if not team.is_empty():
		current = classes.find(team[0])
	_save_team_if_changed()
	ProgressionManager.write_save(GameManager.active_slot, data)
	if _presets_layer != null:
		_presets_layer.queue_free()
		_presets_layer = null
	refresh()


func _flat(bg: Color, border: Color, radius: int = 12, bw: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	return s


var _gultur_shown: bool = false

## Conseils de Gultur sur l'écran d'équipe (une seule fois chacun).
func _gultur_hint() -> void:
	if _gultur_shown or not GameSettings.tutorial_enabled or _team_frame == null:
		return
	var save: Dictionary = GameManager.active_save
	var has_player: bool = not save.is_empty() and save.has("heroes_unlocked")
	if has_player and HeroUnlock.pending_unlocks(save) > 0 and Gultur.should_show("unlock"):
		_gultur_shown = true
		Gultur.say(self, "unlock", Gultur.UNLOCK, _unlock_btn)
	elif Gultur.should_show("team"):
		_gultur_shown = true
		Gultur.say(self, "team", Gultur.TEAM, _team_frame, func() -> void:
			if has_player:
				Gultur.say(self, "player", Gultur.PLAYER, _player_label))
	elif has_player and Gultur.should_show("player"):
		_gultur_shown = true
		Gultur.say(self, "player", Gultur.PLAYER, _player_label)
	elif Gultur.should_show("equip") and not (save.get("inventory", []) as Array).is_empty():
		_gultur_shown = true
		Gultur.say(self, "equip", Gultur.EQUIP, _equip_btn)
	elif has_player and HeroUnlock.is_unlocked(save, "Artificier") and Gultur.should_show("ingenieur_v63"):
		_gultur_shown = true
		Gultur.say(self, "ingenieur_v63", Gultur.INGENIEUR_V63, null)
	elif has_player and HeroUnlock.locked(save).is_empty() and Gultur.should_show("all_unlocked"):
		_gultur_shown = true
		Gultur.say(self, "all_unlocked", Gultur.ALL_UNLOCKED, null)

