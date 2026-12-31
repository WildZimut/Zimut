class_name Adv3DAtlas
extends Control
## Adv3DAtlas.gd — « Carte des nations » (V504) : la fenêtre plein écran ouverte en touchant la
## mini-carte de l'Aventure.
##
## Trois familles d'onglets :
##   • 🌍 Monde       — la carte du monde total (toutes les nations, portails ouverts ou scellés) ;
##   • une Nation    — sa carte détaillée (lieux, donjons, portails, quêtes) et sa progression ;
##   • 🏆 Progression — la partie entière : héros, Aventure, Conquête, succès, bestiaire, Pierres.
##
## Tous les compteurs viennent de ProgressionManager / Dungeons / Quests, jamais d'un état local :
## la fenêtre est donc juste après un combat, une quête rendue ou un donjon terminé, et reste
## testable hors rendu (voir nation_summary / global_summary).
##
## Utilisation :
##   var atlas := Adv3DAtlas.new()
##   parent.add_child(atlas)
##   atlas.setup(GameManager.active_save, manager.state, zone_id, {"cell": Vector2(...), "yaw": 0.0})
##   atlas.closed.connect(_close_modal)

const U = preload("res://scripts/UiKit.gd")

signal closed
signal pins_changed

const MAX_PINS := 6

const TAB_WORLD := "world"
const TAB_GLOBAL := "global"
const TAB_QUESTS := "quests"   # V565 : journal des quêtes
## Icône et libellé de chaque famille de lieu de l'Aventure.
const POI_ICONS := {
	"combat": "⚔", "chest": "🎁", "camp": "🔥", "puzzle": "🧩", "reveal": "🔭",
	"exit": "🚪", "shop": "🛒", "guardian": "👑",
}
const POI_LABELS := {
	"combat": "Combat", "chest": "Coffre", "camp": "Camp", "puzzle": "Énigme", "reveal": "Belvédère",
	"exit": "Sortie", "shop": "Boutique", "guardian": "Donjon",
}
const QUEST_LABELS := {
	"chasse": "Chasse", "lieux": "Exploration", "trouvailles": "Trouvailles", "message": "Message",
}

## PNJ d'une nation : la génération est déterministe, on la garde une fois par nation.
static var _npcs_cache: Dictionary = {}

var _save: Dictionary = {}
var _adv: Dictionary = {}
var _zone: String = ""
var _player: Dictionary = {}
var _portrait: Texture2D = null

var _ids: Array[String] = []
var _chain: Array[String] = []
var _buttons: Array[Button] = []
var _panels: Array[Control] = []
var _content: Control = null
var _title: Label = null
var _subtitle: Label = null
var _world_holder: Control = null
var _global_holder: ScrollContainer = null
var _nation_panels: Dictionary = {}
## V565 : journal des quêtes (liste, fiche détaillée, carte avec les PNJ concernés).
var _quests_holder: Control = null
var _quest_rows: Array = []            # [{entry, button}]
var _quest_detail: VBoxContainer = null
var _quest_sel: String = ""            # "<zone>:<pnj>" choisi
var _quest_sel_explicit: bool = false  # vrai si le joueur ou un guidage a choisi cette clé
var _quest_guide_zone: String = ""      # nation visée par « Me guider », même si elle n'est pas courante
var _quest_list_scroll: ScrollContainer = null
var _pin_pages: Dictionary = {}  # Partagé par les cartes de la nation et des quêtes.
var _nation_maps: Dictionary = {}          # zone -> Adv3DMinimap plein écran de l'onglet nation
var _quest_press_y: int = 0
## V563 : bande d'onglets défilante (flèches, glisser au doigt, molette, onglet actif toujours visible).
var _tabs_scroll: ScrollContainer = null
var _tab_prev: Button = null
var _tab_next: Button = null
var _fade_l: TextureRect = null
var _fade_r: TextureRect = null
var _tabs_press_x: int = 0
var _tabs_tween: Tween = null
var _current: int = 0


# ══════════════════════════════════════════════════════════════════════════
#  Mise en place
# ══════════════════════════════════════════════════════════════════════════

## `save` = sauvegarde entière, `adv` = état d'Aventure, `zone` = nation courante,
## `player` = {"cell": Vector2 en cases, "yaw": float} (facultatif), `portrait` = visage du héros.
func setup(save: Dictionary, adv: Dictionary, zone: String, player: Dictionary = {},
		portrait: Texture2D = null) -> void:
	_save = save
	_pin_pages.clear()
	_adv = adv
	_zone = zone
	_player = player
	_portrait = portrait
	_chain = ProgressionManager.adventure_chain()
	_ids = [TAB_WORLD]
	for z: String in _chain:
		_ids.append(z)
	_ids.append(TAB_QUESTS)
	_ids.append(TAB_GLOBAL)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	var start: int = _ids.find(_zone)
	select_tab(start if start > 0 else 0)


## V565 : ouvre le journal des quêtes (sur la quête `key` = "<zone>:<pnj>" si donnée).
func open_quests(key: String = "") -> void:
	var reselect: bool = key != "" and _quests_holder != null and is_instance_valid(_quests_holder)
	if key != "":
		_quest_sel = key
		_quest_sel_explicit = true
	select_tab(_ids.find(TAB_QUESTS))
	if reselect:
		for r: Dictionary in _quest_rows:
			if String(r["entry"]["key"]) == key:
				_select_quest(r["entry"] as Dictionary)
				break


## Passe 04 : « Me guider » ouvre la quête principale de `zone`, change si besoin l'onglet
## de nation et centre les deux cartes (nation et fiche) sur le donneur de la première quête.
func open_main_quest(zone: String = "foret_sylve") -> void:
	var key: String = "%s:main" % zone
	var rebuild: bool = _quest_guide_zone != zone
	_quest_guide_zone = zone
	if not rebuild and _quests_holder != null and is_instance_valid(_quests_holder):
		# Une cible absente de la liste déjà construite impose elle aussi une reconstruction.
		rebuild = true
		for r: Dictionary in _quest_rows:
			if String(r["entry"]["key"]) == key:
				rebuild = false
				break
	if rebuild and _quests_holder != null and is_instance_valid(_quests_holder):
		_panels.erase(_quests_holder)
		_content.remove_child(_quests_holder)
		_quests_holder.queue_free()
		_quests_holder = null
		_quest_detail = null
		_quest_list_scroll = null
		_quest_rows.clear()
	var nation_index: int = _ids.find(zone)
	if nation_index > 0 and zone != _zone:
		select_tab(nation_index)
		var nation_cell: Vector2i = main_giver_cell(zone)
		if nation_cell.x >= 0:
			_locate(zone, nation_cell)
	open_quests(key)
	var qmap: Adv3DMinimap = null
	if _quest_detail != null:
		qmap = _quest_detail.find_child("QuestMap", true, false) as Adv3DMinimap
	var cell: Vector2i = main_giver_cell(zone)
	if qmap != null and cell.x >= 0:
		qmap.locate(cell)


## Nombre d'onglets (Monde + une Nation chacun + Quêtes + Progression).
func tab_count() -> int:
	return _ids.size()


## Onglet affiché (index).
func current_tab() -> int:
	return _current


## Titre d'un onglet (« Monde », nom de Nation, « Progression »).
func tab_title(i: int) -> String:
	if i < 0 or i >= _ids.size():
		return ""
	var id: String = _ids[i]
	if id == TAB_WORLD:
		return "Monde"
	if id == TAB_GLOBAL:
		return "Progression"
	if id == TAB_QUESTS:
		return "Quêtes"
	return ProgressionManager.adventure_zone_name(id)


## Onglet suivant (outils de capture, tests).
func next_tab() -> void:
	select_tab((_current + 1) % maxi(1, _ids.size()))


func select_tab(i: int) -> void:
	if _ids.is_empty():
		return
	_current = clampi(i, 0, _ids.size() - 1)
	for k: int in range(_buttons.size()):
		var on: bool = k == _current
		_buttons[k].modulate = Color(1.0, 1.0, 1.0) if on else Color(0.78, 0.80, 0.86)
		_buttons[k].add_theme_color_override("font_color", U.C_GOLD if on else U.C_DIM)
	var id: String = _ids[_current]
	for p: Control in _panels:
		if is_instance_valid(p):
			p.visible = false
	if id == TAB_WORLD:
		_ensure_world()
		_world_holder.visible = true
	elif id == TAB_GLOBAL:
		_ensure_global()
		_global_holder.visible = true
	elif id == TAB_QUESTS:
		_ensure_quests()
		_quests_holder.visible = true
	else:
		var np: Control = _ensure_nation(id)
		np.visible = true
	_update_subtitle(id)
	_reveal_tab.call_deferred(_current)


# ══════════════════════════════════════════════════════════════════════════
#  Ossature de la fenêtre
# ══════════════════════════════════════════════════════════════════════════

func _build() -> void:
	# Taille du texte (Options) : la fenêtre entière suit le réglage, comme les autres écrans.
	UiFit.apply(self, 1.0, Vector2(1250, 720))
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	# ── En-tête compact : titre et sous-titre sur une ligne, fermeture (V563 : plus de hauteur pour le contenu)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	_title = U.lbl("🗺  Carte des nations", 30, U.C_GOLD, true)
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
	_subtitle = U.lbl("", 19, U.C_DIM)
	_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle.clip_text = true
	head.add_child(_subtitle)
	var close: Button = U.btn("✕  Fermer", U.C_BORDER, 22, Vector2(176, 56))
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_on_close)
	head.add_child(close)

	# ── Onglets : bande défilante encadrée de flèches (onze nations + Monde + Progression).
	# Se fait défiler au doigt (même en partant d'un onglet), à la molette ou avec les flèches ;
	# des dégradés signalent les onglets masqués de chaque côté.
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	vb.add_child(strip)
	_tab_prev = _arrow_btn("◀")
	_tab_prev.name = "TabsPrev"
	_tab_prev.pressed.connect(func() -> void: _scroll_tabs(-1))
	strip.add_child(_tab_prev)
	var view := Control.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(0, 62)
	view.clip_contents = true
	strip.add_child(view)
	_tabs_scroll = ScrollContainer.new()
	_tabs_scroll.name = "TabsScroll"
	_tabs_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs_scroll.scroll_deadzone = 12
	_tabs_scroll.gui_input.connect(_on_tabs_input)
	_tabs_scroll.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _update_tab_arrows())
	_tabs_scroll.resized.connect(_update_tab_arrows)
	view.add_child(_tabs_scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_tabs_scroll.add_child(row)
	for i: int in range(_ids.size()):
		var b: Button = U.btn(_tab_label(i), U.C_BORDER, 20, Vector2(0, 60))
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # le glisser remonte jusqu'à la bande
		b.button_down.connect(func() -> void: _tabs_press_x = _tabs_scroll.scroll_horizontal)
		b.pressed.connect(func() -> void: _on_tab_pressed(i))
		row.add_child(b)
		_buttons.append(b)
	_fade_l = _edge_fade(true)
	view.add_child(_fade_l)
	_fade_r = _edge_fade(false)
	view.add_child(_fade_r)
	_tab_next = _arrow_btn("▶")
	_tab_next.name = "TabsNext"
	_tab_next.pressed.connect(func() -> void: _scroll_tabs(1))
	strip.add_child(_tab_next)

	# ── Contenu (un panneau par onglet, construit à la première ouverture)
	_content = Control.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_content)

	var foot: Label = U.lbl("Touchez une nation pour voir ses lieux, ses donjons et ses quêtes · les donjons se débloquent dans l'ordre · un portail scellé indique ce qu'il reste à terminer.", 17, U.C_DIM)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(foot)


func _arrow_btn(t: String) -> Button:
	var b: Button = U.btn(t, U.C_BORDER, 22, Vector2(54, 60))
	return b


## Dégradé sombre posé sur un bord de la bande d'onglets : indique qu'il reste des onglets de ce côté.
func _edge_fade(left: bool) -> TextureRect:
	var g := Gradient.new()
	var dark := Color(0.02, 0.03, 0.06, 0.95)
	g.set_color(0, dark if left else Color(dark, 0.0))
	g.set_color(1, Color(dark, 0.0) if left else dark)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(56, 0)
	if left:
		tr.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		tr.offset_right = 56
	else:
		tr.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		tr.offset_left = -56
	return tr


## Un onglet relâché après un glisser ne s'ouvre pas : le doigt faisait défiler la bande.
func _on_tab_pressed(i: int) -> void:
	if absi(_tabs_scroll.scroll_horizontal - _tabs_press_x) > 16:
		return
	select_tab(i)


## Molette (souris, pavé tactile) : fait défiler la bande horizontalement.
func _on_tabs_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			_tabs_scroll.scroll_horizontal += 90
			_tabs_scroll.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			_tabs_scroll.scroll_horizontal -= 90
			_tabs_scroll.accept_event()


func _tabs_max() -> int:
	var bar: HScrollBar = _tabs_scroll.get_h_scroll_bar()
	return maxi(0, int(bar.max_value - bar.page))


## Flèches : avance d'environ deux tiers de la bande, en douceur.
func _scroll_tabs(dir: int) -> void:
	var step: int = int(maxf(200.0, _tabs_scroll.size.x * 0.66))
	_animate_tabs_to(clampi(_tabs_scroll.scroll_horizontal + dir * step, 0, _tabs_max()))


func _animate_tabs_to(x: int) -> void:
	if _tabs_tween != null and _tabs_tween.is_valid():
		_tabs_tween.kill()
	if not is_inside_tree():
		_tabs_scroll.scroll_horizontal = x
		return
	_tabs_tween = create_tween()
	_tabs_tween.tween_property(_tabs_scroll, "scroll_horizontal", x, 0.22) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Garde l'onglet actif entièrement visible (avec un peu de marge pour voir ses voisins).
func _reveal_tab(i: int) -> void:
	if _tabs_scroll == null or i < 0 or i >= _buttons.size():
		return
	var b: Button = _buttons[i]
	var left: float = b.position.x
	var right: float = left + b.size.x
	var x: int = _tabs_scroll.scroll_horizontal
	var w: float = _tabs_scroll.size.x
	var margin: float = 70.0
	if left - margin < x:
		_animate_tabs_to(clampi(int(left - margin), 0, _tabs_max()))
	elif right + margin > x + w:
		_animate_tabs_to(clampi(int(right + margin - w), 0, _tabs_max()))
	_update_tab_arrows()


func _update_tab_arrows() -> void:
	if _tabs_scroll == null or _tab_next == null or _fade_r == null:
		return
	var x: int = _tabs_scroll.scroll_horizontal
	var top: int = _tabs_max()
	_tab_prev.disabled = x <= 0
	_tab_next.disabled = x >= top
	_fade_l.visible = x > 0
	_fade_r.visible = x < top
	var fits: bool = top <= 0
	_tab_prev.visible = not fits
	_tab_next.visible = not fits


## Barre de défilement verticale plus large et visible, facile à saisir au doigt.
static func style_vscroll(sc: ScrollContainer) -> void:
	var bar: VScrollBar = sc.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.06)
	track.set_corner_radius_all(6)
	track.content_margin_left = 7
	track.content_margin_right = 7
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(U.C_GOLD, 0.55)
	grab.set_corner_radius_all(6)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(U.C_GOLD, 0.85)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
	sc.scroll_deadzone = 12


func _tab_label(i: int) -> String:
	var id: String = _ids[i]
	if id == TAB_WORLD:
		return "🌍  Monde"
	if id == TAB_GLOBAL:
		return "🏆  Progression"
	if id == TAB_QUESTS:
		var n: int = 0
		for e: Dictionary in quest_entries(_adv, _zone, _save):
			if String(e["st"]) == "ready":
				n += 1
		return "📜  Quêtes" + (" (%d ✓)" % n if n > 0 else "")
	var unlocked: bool = (_adv.get("zones_unlocked", ["foret_sylve"]) as Array).has(id)
	var pre: String = "📍 " if id == _zone else ("" if unlocked else "🔒 ")
	return pre + ProgressionManager.adventure_zone_name(id)


func _on_close() -> void:
	closed.emit()


func _update_subtitle(id: String) -> void:
	if _subtitle == null:
		return
	if id == TAB_WORLD:
		var g: Dictionary = global_summary(_save, _adv)
		_subtitle.text = "Toutes les nations reliées par leurs portails — %d/%d découvertes, %d/%d lieux accomplis." % [
			g["nations_unlocked"], g["nations_total"], g["pois_done"], g["pois_total"]]
	elif id == TAB_GLOBAL:
		_subtitle.text = "Progression d'ensemble de la partie : héros, Aventure, Conquête, succès, bestiaire."
	elif id == TAB_QUESTS:
		_subtitle.text = "Journal des quêtes des nations découvertes : touchez une quête pour voir ses détails et ses PNJ sur la carte."
	else:
		var s: Dictionary = nation_summary(_adv, id)
		var etat: String = "nation courante" if id == _zone else ("découverte" if not bool(s["locked"]) else "verrouillée")
		_subtitle.text = "%s · %s · %s" % [String(s["biome"]), etat, String(s["layer"])]


## Carte du monde total (onglet Monde).
func _ensure_world() -> void:
	if _world_holder != null and is_instance_valid(_world_holder):
		return
	_world_holder = Control.new()
	_world_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(_world_holder)
	_panels.append(_world_holder)
	var map := Adv3DWorldMap.new()
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_holder.add_child(map)
	map.setup(_save, _adv, _zone)
	map.nation_picked.connect(_open_nation_tab)


## Toucher une nation sur la carte du monde bascule sur son onglet.
func _open_nation_tab(zone: String) -> void:
	var i: int = _ids.find(zone)
	if i > 0:
		select_tab(i)


# ══════════════════════════════════════════════════════════════════════════
#  Onglet d'une nation
# ══════════════════════════════════════════════════════════════════════════

func _ensure_nation(zone: String) -> Control:
	if _nation_panels.has(zone) and is_instance_valid(_nation_panels[zone]):
		return _nation_panels[zone]
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(holder)
	_nation_panels[zone] = holder
	_panels.append(holder)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 16)
	holder.add_child(row)

	# ── Colonne carte
	var map_col := VBoxContainer.new()
	map_col.custom_minimum_size = Vector2(520, 0)
	map_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_col.add_theme_constant_override("separation", 8)
	row.add_child(map_col)
	var mm := Adv3DMinimap.new()
	mm.full = true
	mm.player_portrait = _portrait
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_col.add_child(mm)
	_nation_maps[zone] = mm
	_setup_nation_map(mm, zone)
	var zrow := HBoxContainer.new()
	zrow.name = "ZoomRow_" + zone
	zrow.add_theme_constant_override("separation", 8)
	map_col.add_child(zrow)
	var zin := U.btn("＋ Zoom", U.C_BORDER, 17, Vector2(0, 40))
	zin.pressed.connect(func() -> void: mm.zoom_step(1.3))
	zrow.add_child(zin)
	var zout := U.btn("－ Réduire", U.C_BORDER, 17, Vector2(0, 40))
	zout.pressed.connect(func() -> void: mm.zoom_step(1.0 / 1.3))
	zrow.add_child(zout)
	var zre := U.btn("⟲ Vue d'ensemble", U.C_BORDER, 17, Vector2(0, 40))
	zre.pressed.connect(func() -> void: mm.reset_view())
	zrow.add_child(zre)
	_pin_controls(mm, map_col, zone)
	var s: Dictionary = nation_summary(_adv, zone)
	map_col.add_child(_bar(float(s["done"]), float(maxi(1, int(s["total"]))), Color(0.30, 0.90, 0.55)))
	var line: Label = U.lbl("🧭 %d/%d lieux · 🏰 %d/%d donjons · 🧾 %d/%d quêtes" % [
		s["done"], s["total"], s["dungeons_done"], s["dungeons_total"], s["quests_done"], s["quests_total"]],
		20, Color(0.75, 0.95, 0.80), true)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_col.add_child(line)

	# ── Colonne détails
	var scroll := ScrollContainer.new()
	scroll.name = "DetailsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(430, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	style_vscroll(scroll)
	TouchScroll.install(scroll)   # le doigt glisse sur toute la colonne, pas seulement la barre
	row.add_child(scroll)
	var det := VBoxContainer.new()
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.add_theme_constant_override("separation", 10)
	scroll.add_child(det)
	_fill_nation_details(det, zone)
	return holder


## Repères propres à la nation affichée, même si le héros est ailleurs. Le zoom et le glisser restent disponibles.
func _pin_controls(mm: Adv3DMinimap, column: VBoxContainer, zone: String, goal := Vector2i(-9999, -9999)) -> void:
	var row := HBoxContainer.new()
	row.name = "WaypointTools"
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var add := U.btn("+ Repère", Color("27746d"), 16, Vector2(0, 50))
	add.toggle_mode = true
	var next := U.btn("", U.C_BORDER, 16, Vector2(0, 50))
	var guide := U.btn("", U.C_BORDER, 16, Vector2(0, 50))
	var remove := U.btn("Retirer", Color("934456"), 16, Vector2(0, 50))
	var mark := U.btn("Marquer la cible", Color("27746d"), 16, Vector2(0, 50))
	for b: Button in [add, mark, next, guide, remove]:
		row.add_child(b)
	if not _pin_pages.has(zone):
		var saved: Dictionary = _adv.get("waypoints", {})
		_pin_pages[zone] = saved.get(zone, {"cells": [], "index": -1, "guide": false})
	var page: Dictionary = _pin_pages[zone]
	var cells: Array = page["cells"]
	var refresh := func() -> void:
		var idx := clampi(int(page["index"]), 0, cells.size() - 1) if not cells.is_empty() else -1
		page["index"] = idx
		mm.pins = cells
		mm.selected_pin = idx
		mm.queue_redraw()
		add.disabled = cells.size() >= MAX_PINS
		add.text = "Annuler" if add.button_pressed else "+ Repère"
		mark.visible = goal.x >= 0 and not add.button_pressed
		mark.disabled = add.disabled and not cells.has("%d,%d" % [goal.x, goal.y])
		next.visible = idx >= 0 and not add.button_pressed
		next.text = "N° %d/%d  ›" % [idx + 1, cells.size()]
		guide.visible = next.visible
		guide.text = "Arrêter" if page["guide"] else "Guider"
		remove.visible = next.visible
	var hint := U.lbl("Touchez une case de la carte", 17, U.C_GOLD)
	row.add_child(hint)
	hint.visible = false
	var save := func() -> void:
		var book: Dictionary = _adv.get("waypoints", {})
		book[zone] = page
		_adv["waypoints"] = book
		pins_changed.emit()
	add.toggled.connect(func(on: bool) -> void:
		hint.visible = on
		refresh.call())
	var place := func(cell: Vector2i) -> void:
		var key := "%d,%d" % [cell.x, cell.y]
		if not cells.has(key):
			if cells.size() >= MAX_PINS:
				return
			cells.append(key)
		page["index"] = cells.find(key)
		page["guide"] = true
		add.button_pressed = false
		save.call()
	mm.cell_tapped.connect(func(cell: Vector2i) -> void:
		if add.button_pressed:
			place.call(cell))
	mark.pressed.connect(func() -> void:
		mm.locate(goal)
		place.call(goal))
	next.pressed.connect(func() -> void:
		if cells.is_empty():
			return
		page["index"] = (int(page["index"]) + 1) % cells.size()
		mm.locate(AdventureTerrain.parse(cells[page["index"]]))
		save.call())
	guide.pressed.connect(func() -> void:
		page["guide"] = not page["guide"]
		save.call())
	remove.pressed.connect(func() -> void:
		if cells.is_empty():
			return
		cells.remove_at(int(page["index"]))
		page["guide"] = false
		mm.highlight = goal
		save.call())
	# Les fiches sont remplacées, les cartes de nation restent en cache.
	pins_changed.connect(refresh)
	row.tree_exiting.connect(func() -> void: pins_changed.disconnect(refresh))
	row.visibility_changed.connect(func() -> void:
		if not row.is_visible_in_tree():
			add.button_pressed = false)
	refresh.call()


func _setup_nation_map(mm: Adv3DMinimap, zone: String) -> void:
	var meta: Dictionary = ProgressionManager.ADVENTURE_ZONES.get(zone, {})
	var terrain: Dictionary = AdventureTerrain.zone_terrain(zone)
	mm.setup(terrain, Adv3DWorld.palette(String(meta.get("biome", "Forêt"))))
	var defs: Dictionary = ProgressionManager.pois_of(zone)
	var pois: Array = []
	for key: String in defs.keys():
		var poi: Dictionary = defs[key]
		var is_d: bool = Dungeons.is_dungeon(poi)
		var guardian: String = String(poi.get("guardian", ""))
		var cleared: bool = is_d and Dungeons.clears(_adv, guardian) > 0
		var locked: bool = is_d and not cleared and not Dungeons.locked_by(_adv, defs, guardian).is_empty()
		var done: bool = _poi_done(zone, key) or cleared
		pois.append({"cell": AdventureTerrain.parse(key), "kind": String(poi.get("kind", "")), "dungeon": is_d,
			"locked": locked, "done": done})
	var gates: Array = []
	var gd: Dictionary = ProgressionManager.adventure_gates(zone)
	for c: Vector2i in gd.keys():
		var to: String = String((gd[c] as Dictionary).get("to", ""))
		gates.append({"cell": c, "open": ProgressionManager.adventure_gate_open(_adv, zone, to), "to": to,
			"name": ProgressionManager.adventure_zone_name(to), "level": 0,
			"visited": (_adv.get("zones_unlocked", []) as Array).has(to)})
	# Carte dessinée (vue Iso) : les sentiers vers une autre nation tiennent lieu de portes.
	if BoardArt.is_painted(zone):
		var unlocked: Array = _adv.get("zones_unlocked", [])
		for key2: String in defs.keys():
			var ex: Dictionary = defs[key2]
			var to2: String = String(ex.get("to", ""))
			if String(ex.get("kind", "")) == "exit" and to2 != "":
				gates.append({"cell": AdventureTerrain.parse(key2), "open": bool(ex.get("back", false)) or unlocked.has(to2),
					"to": to2, "name": ProgressionManager.adventure_zone_name(to2),
					"level": int(ex.get("level", 0)), "visited": unlocked.has(to2)})
	mm.set_markers(pois, gates, [])
	mm.set_npcs(npc_pins(_adv, zone))
	# Bâtisses visitables des villages (forge, échoppe…) : Passe 03 (03) — une seule liste
	# partagée : les seuils réellement posés par AdventureIso (registre), sinon la détection
	# statique ; le seuil refusé n'apparaît ni en jeu ni sur la carte.
	var inters: Array = []
	for d: Dictionary in AdvIsoInterior.map_doors(zone, terrain):
		# Le registre vivant d'AdventureIso stocke déjà le libellé (`name`) ; la détection
		# statique stocke l'identifiant (`interior`). Accepter les deux évite une erreur
		# lorsqu'on ouvre l'atlas après être entré dans une scène ISO.
		var iid: String = String(d.get("interior", ""))
		var display_name: String = AdvIsoInterior.short_name(iid) if iid != "" else String(d.get("name", "Bâtisse"))
		inters.append({"cell": d["cell"], "name": display_name})
	mm.set_interiors(inters)
	if zone == _zone and not _player.is_empty():
		mm.set_player(Vector2(_player.get("cell", Vector2.ZERO)), float(_player.get("yaw", 0.0)))


func _fill_nation_details(det: VBoxContainer, zone: String) -> void:
	var s: Dictionary = nation_summary(_adv, zone)
	# Fiche d'identité : pastille du biome, nom, état.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	det.add_child(head)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(22, 44)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pal: Dictionary = Adv3DWorld.palette(String(s["biome"]))
	var ground: Array = pal.get("ground", [Color(0.4, 0.6, 0.4)])
	swatch.color = (ground[0] as Color) if ground.size() > 0 else Color(0.4, 0.6, 0.4)
	head.add_child(swatch)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	head.add_child(names)
	var nm: Label = U.lbl(String(s["name"]), 26, U.C_GOLD, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(nm)
	var etat: String = "📍 nation courante" if zone == _zone else ("✅ découverte" if not bool(s["locked"]) else "🔒 verrouillée")
	names.add_child(U.lbl("%s · %s · niveaux %d et plus" % [String(s["biome"]), etat, int(s["level"])], 18, U.C_DIM))

	# Chiffres clés.
	var stats := _card(det, "Chiffres de la nation")
	_line(stats, "🧭 Lieux accomplis : %d/%d (%d %%)" % [s["done"], s["total"], s["pct"]], U.C_TXT)
	_line(stats, "🏰 Donjons terminés : %d/%d" % [s["dungeons_done"], s["dungeons_total"]], U.C_TXT)
	_line(stats, "🧾 Quêtes rendues : %d/%d · en cours : %d" % [s["quests_done"], s["quests_total"], s["quests_active"]], U.C_TXT)
	_line(stats, "🚪 Portails ouverts : %d/%d" % [s["gates_open"], s["gates_total"]], U.C_TXT)
	stats.add_child(_bar(float(s["done"]), float(maxi(1, int(s["total"]))), Color(0.30, 0.90, 0.55)))
	if bool(s["locked"]):
		var why: Label = U.lbl("🔒 %s" % String(s["reason"]), 18, U.C_BAD)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det.add_child(why)

	# Lieux : accomplis d'abord, puis par niveau.
	var defs: Dictionary = ProgressionManager.pois_of(zone)
	var keys: Array[String] = []
	for k: String in defs.keys():
		keys.append(k)
	keys.sort_custom(func(a: String, b: String) -> bool:
		var da: bool = _poi_done(zone, a)
		var db: bool = _poi_done(zone, b)
		if da != db:
			return db
		return int((defs[a] as Dictionary).get("level", 0)) < int((defs[b] as Dictionary).get("level", 0)))
	var box := _card(det, "🧭 Lieux (%d)" % keys.size())
	for k2: String in keys:
		box.add_child(_poi_row(zone, k2, defs[k2]))

	# Donjons.
	var dkeys: Array[String] = []
	for k3: String in defs.keys():
		if Dungeons.is_dungeon(defs[k3]):
			dkeys.append(k3)
	if not dkeys.is_empty():
		var dbox := _card(det, "🏰 Donjons (%d)" % dkeys.size())
		for k4: String in dkeys:
			dbox.add_child(_dungeon_row(defs, k4, zone))

	# Bâtisses visitables (forge, échoppe…) : leur seuil est localisé sur la carte.
	var inters: Array = AdvIsoInterior.interior_doors(AdventureTerrain.zone_terrain(zone))
	if not inters.is_empty():
		var ibox := _card(det, "🏠 Bâtisses (%d)" % inters.size())
		for d2: Dictionary in inters:
			var irow := HBoxContainer.new()
			irow.mouse_filter = Control.MOUSE_FILTER_STOP
			irow.tooltip_text = "Toucher pour localiser sur la carte"
			var door: Vector2i = d2["door"] as Vector2i
			var lbl2: Label = U.lbl("%s — %s" % [AdvIsoInterior.title(String(d2["interior"])),
				"sur le seuil de la bâtisse"], 18, U.C_TXT)
			lbl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			irow.add_child(lbl2)
			var ipin: Label = U.lbl("📍", 16, U.C_DIM)
			ipin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			irow.add_child(ipin)
			var iz: String = zone
			irow.gui_input.connect(func(ev: InputEvent) -> void:
				if _is_press(ev):
					_locate(iz, door))
			ibox.add_child(irow)
		var hint: Label = U.lbl("Entrez : touchez la bâtisse en jeu — le héros rejoint le seuil et la pièce s'ouvre.", 15, U.C_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ibox.add_child(hint)

	# Portails.
	var gates: Dictionary = ProgressionManager.adventure_gates(zone)
	if not gates.is_empty():
		var gbox := _card(det, "🚪 Portails (%d)" % gates.size())
		for c: Vector2i in gates.keys():
			var gi: Dictionary = gates[c]
			var to: String = String(gi.get("to", ""))
			var open: bool = ProgressionManager.adventure_gate_open(_adv, zone, to)
			var dir: String = String(ProgressionManager.ADVENTURE_DIR_LABEL.get(String(gi.get("dir", "")), "?"))
			var grow := HBoxContainer.new()
			grow.mouse_filter = Control.MOUSE_FILTER_STOP
			grow.tooltip_text = "Toucher pour localiser sur la carte"
			var gl: Label = U.lbl("→ %s (au %s) : %s" % [ProgressionManager.adventure_zone_name(to), dir,
				"ouvert" if open else "scellé"], 18, U.C_GOOD if open else U.C_BAD)
			gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grow.add_child(gl)
			var gpin: Label = U.lbl("📍", 16, U.C_DIM)
			gpin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grow.add_child(gpin)
			var gz: String = zone
			var gc := c
			grow.gui_input.connect(func(ev: InputEvent) -> void:
				if _is_press(ev):
					_locate(gz, gc))
			gbox.add_child(grow)
			if not open:
				var reason: String = ProgressionManager.adventure_gate_lock_reason(_adv, zone, to)
				if reason != "":
					var rl: Label = U.lbl(reason, 16, U.C_DIM)
					rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					gbox.add_child(rl)

	# Quêtes.
	var npcs: Array = _npcs_of(zone)
	var qbox := _card(det, "🧾 Quêtes (%d PNJ)" % npcs.size())
	var tracked: Array = Quests.tracked(_adv, zone, String(s["biome"]), npcs)
	if tracked.is_empty():
		_line(qbox, "Aucune quête en cours ici : parlez aux habitants des villages.", U.C_DIM)
	for q: Dictionary in tracked:
		var kind: String = String(QUEST_LABELS.get(String(q.get("kind", "")), String(q.get("kind", ""))))
		var stt: String = String(q.get("st", ""))
		var etat_q: String = "à rendre" if stt == "ready" else ("en cours" if stt == "active" else stt)
		_line(qbox, "%s — %s (%s) · %d/%d · %s" % [String(q.get("npc_name", "")), String(q.get("title", "")), kind,
			int(q.get("have", 0)), int(q.get("need", 1)), etat_q], QCOL_SEC)


func _poi_row(zone: String, key: String, poi: Dictionary) -> Control:
	var is_d: bool = Dungeons.is_dungeon(poi)
	var guardian: String = String(poi.get("guardian", ""))
	var kind: String = "guardian" if is_d else String(poi.get("kind", ""))
	var done: bool = _poi_done(zone, key) or (is_d and Dungeons.clears(_adv, guardian) > 0)
	var locked: bool = is_d and not done and not Dungeons.locked_by(_adv, ProgressionManager.pois_of(zone), guardian).is_empty()
	var etat: String = "✅ accompli" if done else ("🔒 à débloquer" if locked else "○ à découvrir")
	var col: Color = U.C_GOOD if done else (U.C_BAD if locked else U.C_TXT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.tooltip_text = "Toucher pour localiser sur la carte"
	var ic: Label = U.lbl(String(POI_ICONS.get(kind, "•")), 20, col)
	ic.custom_minimum_size = Vector2(30, 0)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var txt: Label = U.lbl("%s — %s · niv %d · %s" % [String(poi.get("name", key)), String(POI_LABELS.get(kind, kind)),
		int(poi.get("level", 1)), etat], 18, col)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(txt)
	var pin: Label = U.lbl("📍", 16, U.C_DIM)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pin)
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if _is_press(ev):
			_locate(zone, AdventureTerrain.parse(key)))
	return row


func _dungeon_row(defs: Dictionary, key: String, zone: String = "") -> Control:
	var poi: Dictionary = defs[key]
	var guardian: String = String(poi.get("guardian", ""))
	var clears: int = Dungeons.clears(_adv, guardian)
	var room: int = Dungeons.current_room(_adv, guardian)
	var blocker: Dictionary = Dungeons.locked_by(_adv, defs, guardian)
	var etat: String = "○ ouvert — salle 1/%d" % Dungeons.ROOMS
	var col: Color = U.C_TXT
	if clears > 0:
		etat = "✅ terminé %d fois" % clears
		col = U.C_GOOD
	elif room > 1:
		etat = "⏳ en cours — salle %d/%d (%s)" % [room, Dungeons.ROOMS, Dungeons.room_name(room)]
		col = U.C_GOLD
	elif not blocker.is_empty():
		etat = "🔒 à terminer d'abord : %s" % String(blocker.get("name", "?"))
		col = U.C_BAD
	var txt: Label = U.lbl("%s · palier %d/5 · niv %d-%d · %s" % [String(poi.get("name", key)), Dungeons.tier(guardian),
		Dungeons.room_level(guardian, 1), Dungeons.tier_top(guardian), etat], 18, col)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if zone == "":
		return txt
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.tooltip_text = "Toucher pour localiser sur la carte"
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(txt)
	var pin: Label = U.lbl("📍", 16, U.C_DIM)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pin)
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if _is_press(ev):
			_locate(zone, AdventureTerrain.parse(key)))
	return row


# ══════════════════════════════════════════════════════════════════════════
#  Onglet de progression globale
# ══════════════════════════════════════════════════════════════════════════

func _ensure_global() -> void:
	if _global_holder != null and is_instance_valid(_global_holder):
		return
	_global_holder = ScrollContainer.new()
	_global_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_global_holder.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	style_vscroll(_global_holder)
	_content.add_child(_global_holder)
	_panels.append(_global_holder)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	_global_holder.add_child(box)
	var g: Dictionary = global_summary(_save, _adv)

	var partie := _card(box, "👤 Partie — %s" % String(_save.get("name", "Partie")))
	_line(partie, "Niveau du joueur : %d · héros le plus haut : %d · or : %d" % [g["player_level"], g["hero_level"], g["gold"]], U.C_TXT)
	_line(partie, "Victoires : %d · temps de jeu : %s" % [g["victories"], _fmt_time(int(g["playtime"]))], U.C_TXT)
	_line(partie, "Compagnie : %d héros débloqués" % int(g["heroes"]), U.C_TXT)

	var step := _card(box, "🎯 Prochaine étape")
	var goal: Dictionary = next_nation_goal(_adv)
	if goal.is_empty():
		_line(step, "Toutes les nations sont découvertes : terminez les donjons et rendez les quêtes en cours.", U.C_GOOD)
	else:
		_line(step, "Ouvrir %s — %s" % [String(goal["name"]), String(goal["reason"])], U.C_GOLD)
	var cur: Dictionary = nation_summary(_adv, _zone)
	if int(cur["quests_active"]) > 0:
		_line(step, "Ici, %d quête(s) en cours sur %s." % [int(cur["quests_active"]), String(cur["name"])], U.C_TXT)

	var adv := _card(box, "🧭 Aventure")
	_line(adv, "Nations découvertes : %d/%d" % [g["nations_unlocked"], g["nations_total"]], U.C_TXT)
	_line(adv, "Lieux accomplis : %d/%d (%d %%)" % [g["pois_done"], g["pois_total"], g["pois_pct"]], U.C_TXT)
	_line(adv, "Donjons terminés : %d/%d · donjons distincts au tableau des succès : %d" % [g["dungeons_done"], g["dungeons_total"], g["dungeons_cleared"]], U.C_TXT)
	_line(adv, "Quêtes rendues : %d/%d" % [g["quests_done"], g["quests_total"]], U.C_TXT)
	_line(adv, "Pierres élémentaires : %d/10" % int(g["stones"]), U.C_GOLD if int(g["stones"]) >= 10 else U.C_TXT)
	adv.add_child(_bar(float(g["pois_done"]), float(maxi(1, int(g["pois_total"]))), Color(0.30, 0.90, 0.55)))

	var cq := _card(box, "🏰 Conquête")
	_line(cq, "Villes contrôlées : %d · nations unies : %d" % [g["cities"], g["united"]], U.C_TXT)
	_line(cq, "Chapitres de campagne : %d · villes défendues en personne : %d" % [g["chapters"], g["defended"]], U.C_TXT)

	var ac := _card(box, "🏆 Succès — %d/%d" % [g["achievements_done"], g["achievements_total"]])
	ac.add_child(_bar(float(g["achievements_done"]), float(maxi(1, int(g["achievements_total"]))), U.C_GOLD))
	var next: Array = next_achievements(_save, 4)
	if next.is_empty():
		_line(ac, "Aucun succès en cours : tout est débloqué ou pas encore commencé.", U.C_DIM)
	for a: Dictionary in next:
		_line(ac, "%s — %s (%d/%d)" % [String(a["name"]), String(a["desc"]), int(a["have"]), int(a["need"])], U.C_DIM)

	var be := _card(box, "📖 Bestiaire")
	_line(be, "Ennemis rencontrés : %d · ennemis vaincus : %d" % [g["bestiary"], g["kills"]], U.C_TXT)


# ══════════════════════════════════════════════════════════════════════════
#  Données (testables sans rendu)
# ══════════════════════════════════════════════════════════════════════════

## Autoload ProgressionManager : un accès direct est refusé depuis une fonction statique.
static func _pm() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("ProgressionManager")

## Résumé d'une nation : lieux, donjons, quêtes, portails, état et niveau d'entrée.
static func nation_summary(adv: Dictionary, zone: String) -> Dictionary:
	var pm: Node = _pm()
	var meta: Dictionary = pm.ADVENTURE_ZONES.get(zone, {})
	var prog: Dictionary = pm.adventure_zone_progress(adv, zone)
	var unlocked: Array = adv.get("zones_unlocked", ["foret_sylve"])
	var locked: bool = not unlocked.has(zone)
	var reason: String = ""
	if locked:
		var from_zone: String = String(meta.get("unlock", ""))
		var left: Array = pm.adventure_dungeons_left(adv, from_zone) if from_zone != "" else []
		if from_zone == "":
			reason = "Nation non découverte."
		elif left.is_empty():
			reason = "Nation non découverte : franchissez le portail depuis %s." % pm.adventure_zone_name(from_zone)
		else:
			reason = "Terminez les donjons de %s pour ouvrir ce chemin : il reste %s." % [
				pm.adventure_zone_name(from_zone), ", ".join(PackedStringArray(left))]
	var npcs: Array = _npcs_of(zone)
	var quests: Dictionary = adv.get("quests", {})
	var q_done: int = 0
	var q_total: int = 0
	var q_active: int = 0
	for npc: Dictionary in npcs:
		var chain: Array = npc.get("chain", [])
		q_total += chain.size()
		for step: int in range(chain.size()):
			var st: String = String((quests.get(Quests.qid(zone, String(npc["id"]), step), {}) as Dictionary).get("st", ""))
			if st == "done":
				q_done += 1
			elif st == "active" or st == "ready":
				q_active += 1
	var gates: Dictionary = pm.adventure_gates(zone)
	var g_open: int = 0
	for c: Vector2i in gates.keys():
		var to: String = String((gates[c] as Dictionary).get("to", ""))
		if to != "" and pm.adventure_gate_open(adv, zone, to):
			g_open += 1
	var biome: String = String(meta.get("biome", "Forêt"))
	var layer: int = int(pm.ADVENTURE_LAYER.get(biome, 0))
	return {
		"name": pm.adventure_zone_name(zone), "biome": biome,
		"layer": String(pm.ADVENTURE_LAYER_NAME.get(layer, "Surface")),
		"level": pm.adventure_zone_level(zone),
		"locked": locked, "reason": reason,
		"done": int(prog["done"]), "total": int(prog["total"]), "pct": int(prog["pct"]),
		"dungeons_done": int(prog["dungeons_done"]), "dungeons_total": int(prog["dungeons_total"]),
		"quests_done": q_done, "quests_total": q_total, "quests_active": q_active,
		"gates_open": g_open, "gates_total": gates.size(),
	}


## Première nation encore verrouillée : la prochaine étape de la partie ({} si tout est découvert).
static func next_nation_goal(adv: Dictionary) -> Dictionary:
	var pm: Node = _pm()
	var unlocked: Array = adv.get("zones_unlocked", ["foret_sylve"])
	for z: String in pm.adventure_chain():
		if not unlocked.has(z):
			return nation_summary(adv, z)
	return {}


## Résumé de la partie entière (onglet Progression).
static func global_summary(save: Dictionary, adv: Dictionary) -> Dictionary:
	var zones: Array = _pm().ADVENTURE_ZONES.keys()
	var unlocked: Array = adv.get("zones_unlocked", ["foret_sylve"])
	var p_done: int = 0
	var p_total: int = 0
	var d_done: int = 0
	var d_total: int = 0
	var q_done: int = 0
	var q_total: int = 0
	for z: String in zones:
		var s: Dictionary = nation_summary(adv, z)
		p_done += int(s["done"])
		p_total += int(s["total"])
		d_done += int(s["dungeons_done"])
		d_total += int(s["dungeons_total"])
		q_done += int(s["quests_done"])
		q_total += int(s["quests_total"])
	var ach_done: int = 0
	for e: Array in Achievements.LIST:
		if Achievements.is_unlocked(save, String(e[0])):
			ach_done += 1
	return {
		"name": String(save.get("name", "")), "player_level": int((save.get("player", {}) as Dictionary).get("level", 1)),
		"hero_level": Achievements.stat(save, "max_level"), "gold": int(save.get("gold", 0)),
		"victories": int(save.get("victories", 0)), "playtime": int(save.get("playtime", 0)),
		"heroes": (save.get("heroes_unlocked", []) as Array).size(),
		"nations_unlocked": unlocked.size(), "nations_total": zones.size(),
		"pois_done": p_done, "pois_total": p_total,
		"pois_pct": int(round(100.0 * float(p_done) / float(maxi(1, p_total)))),
		"dungeons_done": d_done, "dungeons_total": d_total,
		"dungeons_cleared": Achievements.stat(save, "dungeons"),
		"quests_done": q_done, "quests_total": q_total,
		"stones": Achievements.stat(save, "stones"),
		"cities": Achievements.stat(save, "cities"), "united": Achievements.stat(save, "united"),
		"chapters": Achievements.stat(save, "chapters"), "defended": Achievements.stat(save, "defended"),
		"achievements_done": ach_done, "achievements_total": Achievements.LIST.size(),
		"bestiary": Achievements.stat(save, "bestiary"), "kills": Achievements.stat(save, "kills"),
	}


## Succès les plus proches d'aboutir : [{id, name, desc, have, need}] (déjà débloqués exclus).
static func next_achievements(save: Dictionary, n: int = 3) -> Array:
	var rows: Array = []
	for e: Array in Achievements.LIST:
		if e.size() < 5 or Achievements.is_unlocked(save, String(e[0])):
			continue
		var have: int = Achievements.stat(save, String(e[3]))
		var need: int = maxi(1, int(e[4]))
		if have <= 0 or have >= need:
			continue
		rows.append({"id": String(e[0]), "name": String(e[1]), "desc": String(e[2]), "have": have, "need": need,
			"ratio": float(have) / float(need)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ratio"]) > float(b["ratio"]))
	return rows.slice(0, mini(n, rows.size()))


## Un lieu est accompli : la sauvegarde porte la clé brute (« 10,3 ») ou préfixée par la nation.
func _poi_done(zone: String, key: String) -> bool:
	return ProgressionManager.adventure_location_completed(_adv, zone, key)


## PNJ d'une nation, exactement comme AdventureManager : mêmes villages, mêmes identifiants.
static func _npcs_of(zone: String) -> Array:
	if _npcs_cache.has(zone):
		return _npcs_cache[zone]
	var pm: Node = _pm()
	var meta: Dictionary = pm.ADVENTURE_ZONES.get(zone, {})
	var st: Array = meta.get("start", [1, 3])
	var start := Vector2i(int(st[0]), int(st[1]))
	var villages: Array = []
	# Une planche dessinée n'a pas de villages générés (AdventureTerrain._board_terrain) : rien à recalculer.
	if BoardArt.def(zone).is_empty():
		var sz: Array = meta.get("size", [14, 10])
		var size := Vector2i(int(sz[0]), int(sz[1]))
		if size.x >= AdventureTerrain.VILLAGE_MIN_W:
			var pois: Array[Vector2i] = []
			for k: String in pm.pois_of(zone).keys():
				pois.append(AdventureTerrain.parse(k))
			villages = AdventureTerrain._village_centers(size, pois, start, AdventureTerrain.voids_of(zone))
	else:
		start = BoardArt.start(zone)
	# Passe 02 (07) : avec le terrain (hors planches dessinées), les artisans des intérieurs
	# visitables portent aussi une chaîne de quêtes — mêmes cases que la vue ISO.
	var terrain: Dictionary = AdventureTerrain.zone_terrain(zone) if BoardArt.def(zone).is_empty() else {}
	var out: Array = Quests.npcs_of(zone, String(meta.get("biome", "Forêt")), villages, start, terrain)
	_npcs_cache[zone] = out
	return out


# ══════════════════════════════════════════════════════════════════════════
#  V565 : journal des quêtes
# ══════════════════════════════════════════════════════════════════════════

const QUEST_ST := {
	"ready": ["?", "À rendre", Color(0.55, 1.0, 0.60)],
	"active": ["…", "En cours", Color(1.0, 0.84, 0.40)],
	"offer": ["!", "À prendre", Color(0.95, 0.92, 0.82)],
	"done_all": ["✓", "Terminée", Color(0.55, 0.60, 0.70)],
}
const QUEST_ORDER := {"ready": 0, "active": 1, "offer": 2, "done_all": 3}
## Code couleur des lignes (retour en jeu) : rouge = principales, jaune = secondaires.
const QCOL_MAIN := Color(1.0, 0.40, 0.35)
const QCOL_SEC := Color(1.0, 0.85, 0.30)
## Le nouveau cadre principal se distingue par son doré, sans changer le code couleur historique.
const QCOL_MAIN_GOLD := Color(1.0, 0.82, 0.35)


## Une entrée par PNJ de quête des nations découvertes (la nation courante d'abord) :
## {key, zone, zone_name, biome, index, npc, q (étape courante ou {}), st, step, steps, target (PNJ ou {})}.
static func quest_entries(adv: Dictionary, current_zone: String, save: Dictionary = {}, guide_zone: String = "") -> Array:
	var pm: Node = _pm()
	var zones: Array = []
	var unlocked: Array = adv.get("zones_unlocked", ["foret_sylve"])
	if current_zone != "" and pm.ADVENTURE_ZONES.has(current_zone):
		zones.append(current_zone)
	for z: String in pm.adventure_chain():
		if unlocked.has(z) and not zones.has(z):
			zones.append(z)
	# Le guidage peut montrer la première quête d'une nation autre que celle du héros,
	# sans modifier les nations débloquées dans la sauvegarde.
	if guide_zone != "" and pm.ADVENTURE_ZONES.has(guide_zone) and not zones.has(guide_zone):
		zones.append(guide_zone)
	var out: Array = []
	for zi: int in range(zones.size()):
		var zone: String = zones[zi]
		var biome: String = String((pm.ADVENTURE_ZONES.get(zone, {}) as Dictionary).get("biome", "Forêt"))
		var npcs: Array = _npcs_of(zone)
		# Quêtes principales d'abord (rubrique séparée) : une seule entrée par nation.
		var mq: Dictionary = QuestsMain.current(adv, zone, save)
		if not mq.is_empty():
			out.append({"key": "%s:main" % zone, "zone": zone, "zone_rank": zi,
				"zone_name": pm.adventure_zone_name(zone), "biome": biome, "index": -1,
				"npc": (mq["giver_def"] as Dictionary), "q": mq, "st": String(mq["st"]),
				"step": 0, "steps": 1, "target": {}, "main": true})
		for i: int in range(npcs.size()):
			var npc: Dictionary = npcs[i]
			var q: Dictionary = Quests.current(adv, zone, biome, npcs, i)
			var steps: int = (npc["chain"] as Array).size()
			var st: String = "done_all" if q.is_empty() else String(q["st"])
			var target: Dictionary = {}
			if not q.is_empty() and String(q.get("target", "")) != "":
				for n2: Dictionary in npcs:
					if String(n2["id"]) == String(q["target"]):
						target = n2
			out.append({"key": "%s:%s" % [zone, String(npc["id"])], "zone": zone, "zone_rank": zi,
				"zone_name": pm.adventure_zone_name(zone), "biome": biome, "index": i, "npc": npc, "q": q, "st": st,
				"step": steps if q.is_empty() else int(q["step"]), "steps": steps, "target": target})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		# Toutes les principales forment le bloc supérieur, avant toute nation/secondaire.
		var am: bool = bool(a.get("main", false))
		var bm: bool = bool(b.get("main", false))
		if am != bm:
			return am
		if int(a["zone_rank"]) != int(b["zone_rank"]):
			return int(a["zone_rank"]) < int(b["zone_rank"])
		if int(QUEST_ORDER[a["st"]]) != int(QUEST_ORDER[b["st"]]):
			return int(QUEST_ORDER[a["st"]]) < int(QUEST_ORDER[b["st"]])
		return int(a["index"]) < int(b["index"]))
	return out


## Passe 03 (02) : définitions des PNJ d'une nation dans l'ordre de la scène ISO
## (Quests.npcs_of puis quêtes principales, chaîne vide), pour la source unique des cases.
static func _npc_defs_of(zone: String) -> Array:
	var defs: Array = _npcs_of(zone).duplicate()
	for n2: Dictionary in QuestsMain.npcs_of(zone, _villages_of(zone)):
		var d2: Dictionary = n2.duplicate()
		d2["chain"] = []
		d2["main"] = true
		defs.append(d2)
	return defs


## Passe 03 (02) : source unique des cases de PNJ (NpcPlacement) — la carte montre chaque PNJ
## exactement là où la scène ISO le pose. Les PNJ que la scène n'a pas pu placer n'apparaissent
## pas sur la carte. En session, on lit les cases posées par la scène (son terrain a été enrichi
## de solids depuis le calcul) ; hors session, on recalcule sur le terrain vierge.
static func npc_spots(zone: String) -> Dictionary:
	var placed: Dictionary = NpcPlacement.live(zone)
	if not placed.is_empty():
		return placed
	var pm: Node = _pm()
	return NpcPlacement.spots(zone, AdventureTerrain.zone_terrain(zone), _npc_defs_of(zone), pm.adventure_gates(zone))


## Case du donneur de la première quête principale (Orlane pour la Sylve), ou sentinelle
## (-9999, -9999) si la nation n'a pas de chaîne. Utilisé par « Me guider » sans créer d'état.
static func main_giver_cell(zone: String) -> Vector2i:
	var nat: Dictionary = QuestsMain.nation_def(zone)
	var quests: Array = nat.get("quetes", []) as Array
	if quests.is_empty():
		return Vector2i(-9999, -9999)
	var giver: String = String((quests[0] as Dictionary).get("donneur", ""))
	for npc: Dictionary in QuestsMain.npcs_of(zone, _villages_of(zone)):
		if String(npc.get("id", "")) != giver:
			continue
		var spots: Dictionary = npc_spots(zone)
		if spots.has(giver):
			return spots[giver] as Vector2i
		return npc.get("village", Vector2i(-9999, -9999)) as Vector2i
	return Vector2i(-9999, -9999)


## PNJ d'une nation pour la carte : marque de quête (! ? …) sur leur vraie case de jeu.
## `giver` / `target` : ids des PNJ à mettre en avant.
static func npc_pins(adv: Dictionary, zone: String, giver: String = "", target: String = "", save: Dictionary = {}) -> Array:
	var pm: Node = _pm()
	var biome: String = String((pm.ADVENTURE_ZONES.get(zone, {}) as Dictionary).get("biome", "Forêt"))
	var npcs: Array = _npcs_of(zone)
	var spots: Dictionary = npc_spots(zone)
	var out: Array = []
	for i: int in range(npcs.size()):
		var n: Dictionary = npcs[i]
		var id: String = String(n["id"])
		if not spots.has(id):
			continue
		out.append({"cell": spots[id], "name": Quests._short(String(n["name"])),
			"mark": Quests.mark_for(adv, zone, biome, npcs, i),
			"role": "giver" if id == giver else ("target" if id == target else "")})
	# Quêtes principales : leurs PNJ portent la marque dorée (QuestsMain).
	for n2: Dictionary in QuestsMain.npcs_of(zone, _villages_of(zone)):
		var id2: String = String(n2["id"])
		if not spots.has(id2):
			continue
		out.append({"cell": spots[id2], "name": Quests._short(String(n2["name"])),
			"mark": QuestsMain.mark_for(adv, zone, id2, save),
			"role": "giver" if id2 == giver else ("target" if id2 == target else "")})
	return out


## Villages d'une nation (même calcul que _npcs_of), pour les PNJ des quêtes principales.
static func _villages_of(zone: String) -> Array:
	var pm: Node = _pm()
	var meta: Dictionary = pm.ADVENTURE_ZONES.get(zone, {})
	var st: Array = meta.get("start", [1, 3])
	var start := Vector2i(int(st[0]), int(st[1]))
	var villages: Array = []
	if BoardArt.def(zone).is_empty():
		var sz: Array = meta.get("size", [14, 10])
		var size := Vector2i(int(sz[0]), int(sz[1]))
		if size.x >= AdventureTerrain.VILLAGE_MIN_W:
			var pois: Array[Vector2i] = []
			for k: String in pm.pois_of(zone).keys():
				pois.append(AdventureTerrain.parse(k))
			villages = AdventureTerrain._village_centers(size, pois, start, AdventureTerrain.voids_of(zone))
	return villages


func _ensure_quests() -> void:
	if _quests_holder != null and is_instance_valid(_quests_holder):
		return
	_quests_holder = Control.new()
	_quests_holder.name = "QuestLog"
	_quests_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(_quests_holder)
	_panels.append(_quests_holder)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 16)
	_quests_holder.add_child(row)
	# ── Liste (à gauche)
	_quest_list_scroll = ScrollContainer.new()
	_quest_list_scroll.custom_minimum_size = Vector2(560, 0)
	_quest_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quest_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	style_vscroll(_quest_list_scroll)
	TouchScroll.install(_quest_list_scroll)   # défilement au doigt sur toute la liste
	row.add_child(_quest_list_scroll)
	var list := VBoxContainer.new()
	list.name = "QuestList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	_quest_list_scroll.add_child(list)
	# ── Fiche (à droite)
	_quest_detail = VBoxContainer.new()
	_quest_detail.name = "QuestDetail"
	_quest_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quest_detail.add_theme_constant_override("separation", 8)
	row.add_child(_quest_detail)

	var entries: Array = quest_entries(_adv, _zone, _save, _quest_guide_zone)
	_quest_rows.clear()
	var main_entries: Array = []
	var secondary_entries: Array = []
	for e: Dictionary in entries:
		if bool(e.get("main", false)):
			main_entries.append(e)
		else:
			secondary_entries.append(e)

	# ── Bloc principal unique, tout en haut, avant tous les repères de nation ──
	var main_panel := PanelContainer.new()
	main_panel.name = "MainQuestSection"
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.add_theme_stylebox_override("panel", U.box(Color(0.10, 0.08, 0.05, 0.96), QCOL_MAIN_GOLD.darkened(0.20), 12, 2, 10))
	list.add_child(main_panel)
	var main_list := VBoxContainer.new()
	main_list.name = "MainQuestList"
	main_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_list.add_theme_constant_override("separation", 8)
	main_panel.add_child(main_list)
	var main_header: Label = U.lbl("✦ QUÊTES PRINCIPALES", 19, QCOL_MAIN_GOLD, true)
	main_header.name = "MainQuestHeader"
	main_list.add_child(main_header)
	var player_level: int = int((_save.get("player", {}) as Dictionary).get("level", 0))
	if player_level <= 0:
		player_level = int(_save.get("level", 1))
	if player_level < QuestsMain.unlock_level():
		var locked: Label = U.lbl("Débloquées au niveau %d — niveau actuel : %d" % [QuestsMain.unlock_level(), player_level], 19, U.C_DIM)
		locked.name = "MainQuestLocked"
		locked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		main_list.add_child(locked)
	else:
		for e: Dictionary in main_entries:
			var mb: Button = _quest_row(e)
			main_list.add_child(mb)
			_quest_rows.append({"entry": e, "button": mb})
		if main_entries.is_empty():
			main_list.add_child(U.lbl("Aucune quête principale disponible dans les nations affichées.", 18, U.C_DIM))

	# ── Secondaires ensuite, groupées par nation comme auparavant ──
	var secondary_header: Label = U.lbl("📜 QUÊTES SECONDAIRES", 19, QCOL_SEC, true)
	secondary_header.name = "SecondaryQuestHeader"
	list.add_child(secondary_header)
	var last_zone: String = ""
	for e: Dictionary in secondary_entries:
		if String(e["zone"]) != last_zone:
			last_zone = String(e["zone"])
			var zl: Label = U.lbl(("📍 " if last_zone == _zone else "🗺 ") + String(e["zone_name"]), 22, U.C_GOLD, true)
			list.add_child(zl)
		var b: Button = _quest_row(e)
		list.add_child(b)
		_quest_rows.append({"entry": e, "button": b})
	if secondary_entries.is_empty():
		list.add_child(U.lbl("Aucune quête secondaire pour l'instant : parlez aux habitants des villages (marque « ! »).", 20, U.C_DIM))

	# Sélection explicite d'abord ; sinon priorité absolue à une quête à rendre, puis en cours.
	# Une sélection automatique antérieure n'est pas explicite : après reconstruction, une ancienne
	# offre ne peut donc pas masquer une quête devenue prête.
	var sel: Dictionary = {}
	if _quest_sel_explicit:
		for r: Dictionary in _quest_rows:
			if String(r["entry"]["key"]) == _quest_sel:
				sel = r["entry"]
				break
	if sel.is_empty():
		_quest_sel_explicit = false
		for status: String in ["ready", "active"]:
			for r2: Dictionary in _quest_rows:
				if String(r2["entry"]["st"]) == status:
					sel = r2["entry"]
					break
			if not sel.is_empty():
				break
	if sel.is_empty() and not _quest_rows.is_empty():
		sel = _quest_rows[0]["entry"]
	_select_quest(sel, false)


func _quest_row(e: Dictionary) -> Button:
	var st: Array = QUEST_ST[String(e["st"])]
	var q: Dictionary = e["q"]
	var is_main: bool = bool(e.get("main", false))
	var title: String = String(q.get("title", "Toutes ses quêtes sont rendues"))
	var prog: String = ""
	var status: String = String(st[1])
	if is_main:
		title = "✦ " + String(q.get("titre", title))
		prog = "  " + QuestsMain.progress_text(q)
		if String(e["st"]) == "offer":
			status = "À démarrer"
	elif String(e["st"]) == "active" and String(q.get("kind", "")) != Quests.MESSAGE:
		prog = "  %d/%d" % [int(q.get("have", 0)), int(q.get("need", 1))]
	var origin: String = Quests._short(String(e["npc"]["name"]))
	if is_main:
		origin = "%s · %s" % [String(e["zone_name"]), origin]
	var b: Button = U.btn("%s  %s%s\n     %s · %s" % [String(st[0]), title, prog, origin, status], U.C_BORDER, 19, Vector2(0, 74))
	b.name = "Quest_" + String(e["key"]).replace(":", "_")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var base_col: Color = QCOL_MAIN if is_main else QCOL_SEC
	b.add_theme_color_override("font_color", base_col.darkened(0.35) if String(e["st"]) == "done_all" else base_col)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.button_down.connect(func() -> void: _quest_press_y = _quest_list_scroll.scroll_vertical)
	b.pressed.connect(func() -> void:
		if absi(_quest_list_scroll.scroll_vertical - _quest_press_y) <= 16:
			_select_quest(e))
	return b


func _select_quest(e: Dictionary, explicit: bool = true) -> void:
	for c: Node in _quest_detail.get_children():
		_quest_detail.remove_child(c)
		c.queue_free()
	if e.is_empty():
		_quest_detail.add_child(U.lbl("Les habitants des villages vous confieront des quêtes.", 21, U.C_DIM))
		return
	if explicit:
		_quest_sel_explicit = true
	_quest_sel = String(e["key"])
	if bool(e.get("main", false)):
		_select_main_quest(e)
		return
	for r: Dictionary in _quest_rows:
		var on: bool = String(r["entry"]["key"]) == _quest_sel
		(r["button"] as Button).add_theme_stylebox_override("normal",
			U.box(U.C_BORDER.darkened(0.15) if on else U.C_BORDER.darkened(0.35), U.C_GOLD if on else U.C_BORDER, 12, 3 if on else 2, 12))
	var st: Array = QUEST_ST[String(e["st"])]
	var q: Dictionary = e["q"]
	var npc: Dictionary = e["npc"]
	var zone: String = String(e["zone"])
	var card := _card(_quest_detail, "%s  %s" % [String(st[0]), String(q.get("title", "Chaîne de quêtes terminée"))])
	card.get_parent().name = "QuestCard"
	var status: String = String(st[1])
	match String(e["st"]):
		"offer":
			status = "À prendre auprès de %s" % Quests._short(String(npc["name"]))
		"active":
			status = "En cours" + ("" if String(q.get("kind", "")) == Quests.MESSAGE else " · %d/%d" % [int(q.get("have", 0)), int(q.get("need", 1))])
		"ready":
			status = "Objectif atteint · à rendre à %s" % Quests._short(String(npc["name"]))
	_line(card, "%s · étape %d/%d · %s" % [status, mini(int(e["step"]) + 1, int(e["steps"])), int(e["steps"]), String(e["zone_name"])], st[2])
	if q.has("text"):
		var t: Label = _line(card, "« %s »" % String(q["text"]), U.C_TXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var village: String = String(npc.get("village_name", ""))
	_line(card, "👤 Donneur : %s%s" % [String(npc["name"]), (" — " + village) if village != "" else " — près de l'arrivée"], NPC_GOLD)
	var tg: Dictionary = e["target"]
	if not tg.is_empty():
		var tv: String = String(tg.get("village_name", ""))
		_line(card, "✉ Destinataire : %s%s" % [String(tg["name"]), (" — " + tv) if tv != "" else ""], NPC_BLUE)
	if String(e["st"]) == "active" and String(q.get("kind", "")) != Quests.MESSAGE:
		card.add_child(_bar(float(q.get("have", 0)), float(maxi(1, int(q.get("need", 1)))), Color(1.0, 0.80, 0.30)))
	if not q.is_empty():
		var rw: Dictionary = Quests.reward(q, ProgressionManager.adventure_zone_level(zone))
		_line(card, "🎁 Récompense : +%d or · +%d XP" % [int(rw["gold"]), int(rw["xp"])], Color(0.75, 0.95, 0.80))
	# Carte de la nation : PNJ donneur (or) et destinataire (bleu) mis en avant
	var mm := Adv3DMinimap.new()
	mm.name = "QuestMap"
	mm.full = true
	mm.player_portrait = _portrait
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mm.custom_minimum_size = Vector2(0, 242)
	_quest_detail.add_child(mm)
	_setup_nation_map(mm, zone)
	mm.set_npcs(npc_pins(_adv, zone, String(npc["id"]), String(tg.get("id", ""))))
	# Passe 03 (02) : on centre sur la vraie case du PNJ (NpcPlacement), pas le centre du village.
	var go_to: Dictionary = tg if (String(e["st"]) != "offer" and not tg.is_empty()) else npc
	var spots: Dictionary = npc_spots(zone)
	if spots.has(String(go_to.get("id", ""))):
		mm.locate(spots[String(go_to.get("id", ""))] as Vector2i)
	elif go_to.has("village"):
		mm.locate(go_to["village"] as Vector2i)
	_pin_controls(mm, _quest_detail, zone, mm.highlight)


const NPC_GOLD := Color(1.0, 0.82, 0.40)
const NPC_BLUE := Color(0.55, 0.84, 1.0)


## Fiche d'une quête principale (dorée) : état, texte de l'offre, récompense, carte avec le PNJ.
func _select_main_quest(e: Dictionary) -> void:
	var q: Dictionary = e["q"]
	var npc: Dictionary = e["npc"]
	var st: Array = QUEST_ST[String(e["st"])]
	var card := _card(_quest_detail, "✦  %s" % String(q.get("titre", "Quête principale")))
	card.get_parent().name = "QuestCard"
	var status: String = String(st[1])
	match String(e["st"]):
		"offer":
			status = "À prendre auprès de %s" % Quests._short(String(npc.get("name", "?")))
		"active":
			status = "En cours · %s" % QuestsMain.progress_text(q)
		"ready":
			status = "Objectif atteint · à rendre à %s" % Quests._short(String(npc.get("name", "?")))
	_line(card, "%s · %s" % [status, String(e["zone_name"])], Color(1.0, 0.82, 0.35))
	var offer: Array = q.get("offre", []) as Array
	if not offer.is_empty():
		var t: Label = _line(card, "« %s »" % String(offer[0]), U.C_TXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line(card, "👤 Donneur : %s" % String(npc.get("name", "?")), NPC_GOLD)
	_line(card, "🎁 Récompense : +%d or · +%d XP" % [int(q.get("or", 0)), int(q.get("xp", 0))], Color(0.75, 0.95, 0.80))
	if String(e["st"]) in ["active", "ready"] and String(q.get("kind", "")) in ["hunt", "fetch"]:
		card.add_child(_bar(float(q.get("have", 0)), float(maxi(1, int(q.get("n", 1)))), Color(1.0, 0.82, 0.25)))
	var mm := Adv3DMinimap.new()
	mm.name = "QuestMap"
	mm.full = true
	mm.player_portrait = _portrait
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mm.custom_minimum_size = Vector2(0, 242)
	_quest_detail.add_child(mm)
	_setup_nation_map(mm, String(e["zone"]))
	mm.set_npcs(npc_pins(_adv, String(e["zone"]), String(npc.get("id", "")), String(q.get("cible", "")), _save))
	var goal := Vector2i(-9999, -9999)
	var spots2: Dictionary = npc_spots(String(e["zone"]))
	if String(e["st"]) == "active":
		match String(q.get("kind", "")):
			"explore":
				goal = AdventureTerrain.parse(String(q.get("lieu_cle", "")))
			"elite":
				var qc: Array = q.get("cell", []) as Array
				if qc.size() == 2:
					goal = Vector2i(int(qc[0]), int(qc[1]))
			"talk", "choice":
				var target: String = String(q.get("cible", ""))
				if spots2.has(target):
					goal = spots2[target] as Vector2i
				else:
					for n3: Dictionary in QuestsMain.npcs_of(String(e["zone"]), _villages_of(String(e["zone"]))):
						if String(n3["id"]) == target:
							goal = n3["village"] as Vector2i
	# Une offre se prend et une remise se fait chez le donneur (Orlane pour s1),
	# jamais chez la cible de l'objectif. C'est aussi le centre voulu par « Me guider ».
	if String(e["st"]) != "active" or goal.x < 0:
		if spots2.has(String(npc.get("id", ""))):
			goal = spots2[String(npc.get("id", ""))] as Vector2i
		elif npc.has("village"):
			goal = npc["village"] as Vector2i
	if goal.x >= 0:
		mm.locate(goal)
	_pin_controls(mm, _quest_detail, String(e["zone"]), goal)


# ══════════════════════════════════════════════════════════════════════════
#  Petits éléments d'interface
# ══════════════════════════════════════════════════════════════════════════

## Pression valide (souris relâchée hors glisser, ou doigt levé) — même convention que les onglets.
func _is_press(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		return not (ev as InputEventScreenTouch).pressed and not (ev as InputEventScreenTouch).canceled
	var mb := ev as InputEventMouseButton
	return mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT


## Localise une case sur la carte de la nation (zoom + anneau pulsant).
func _locate(zone: String, cell: Vector2i) -> void:
	var mm: Adv3DMinimap = _nation_maps.get(zone)
	if mm != null and is_instance_valid(mm):
		mm.locate(cell)


func _card(parent: VBoxContainer, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", U.box(Color(0.08, 0.10, 0.16, 0.96), U.C_BORDER, 14, 2, 12))
	parent.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)
	panel.add_child(inner)
	inner.add_child(U.lbl(title, 22, U.C_GOLD, true))
	return inner


func _line(parent: VBoxContainer, text: String, col: Color) -> Label:
	var l: Label = U.lbl(text, 18, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _bar(value: float, top: float, col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, top)
	bar.value = clampf(value, 0.0, bar.max_value)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.10, 0.13, 0.18)
	bgs.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bgs)
	var fgs := StyleBoxFlat.new()
	fgs.bg_color = col
	fgs.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("fill", fgs)
	return bar


static func _fmt_time(seconds: int) -> String:
	if seconds <= 0:
		return "0 min"
	var h: int = seconds / 3600
	var m: int = (seconds % 3600) / 60
	if h <= 0:
		return "%d min" % m
	return "%d h %02d min" % [h, m]
