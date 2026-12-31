extends CanvasLayer
## Fiche Zimut 2.0 : bandeau Héros persistant (y compris les héros verrouillés)
## et cinq onglets, indépendants de la version des règles de progression.
## Héros est la vue d'ensemble et Équipements contient la poupée 3D et les builds.
## Les talents communs et les anciennes voies sont accessibles dans Maîtrise.

signal closed

const StonesScript = preload("res://scripts/StonesUI.gd")
const CONSO_ART := {
	"corne_rituelle": preload("res://assets/ui/consumables/corne_rituelle.svg"),
	"elixir_force": preload("res://assets/ui/consumables/elixir_force.svg"),
	"gris_gris": preload("res://assets/ui/consumables/gris_gris.svg"),
	"philtre_intelligence": preload("res://assets/ui/consumables/philtre_intelligence.svg"),
	"tonique_vita": preload("res://assets/ui/consumables/tonique_vita.svg"),
}
const C_BG := Color(0.05, 0.07, 0.12, 1.0)
const C_PANEL := Color(0.09, 0.11, 0.17, 0.98)
const C_CARD := Color(0.12, 0.15, 0.23, 1.0)
const C_CARD_HI := Color(0.17, 0.21, 0.31, 1.0)
const C_BORDER := Color(0.30, 0.36, 0.50, 1.0)
const C_GOLD := Color(1.00, 0.82, 0.35)
const C_TXT := Color(0.95, 0.94, 0.90)
const C_DIM := Color(0.62, 0.66, 0.76)
const C_GOOD := Color(0.45, 0.88, 0.50)
const C_BAD := Color(1.00, 0.45, 0.40)
const TIER_COLOR := {"A": Color(0.45, 0.88, 0.50), "B": Color(0.98, 0.78, 0.30), "C": Color(1.00, 0.50, 0.42)}
const STAT_COLOR := {
	"vita": Color(0.35, 0.85, 0.45), "force": Color(0.95, 0.50, 0.35), "intelligence": Color(0.45, 0.65, 1.00),
	"agility": Color(0.95, 0.85, 0.35), "wisdom": Color(0.75, 0.55, 0.95), "defense": Color(0.60, 0.75, 0.85),
}
const STAT_ICON := {"vita": "❤", "force": "⚔", "intelligence": "✦", "agility": "➶", "wisdom": "☯", "defense": "⛨"}
const KIND_COLOR := {"attack": Color(0.95, 0.42, 0.38), "heal": Color(0.40, 0.82, 0.48), "buff": Color(0.42, 0.62, 0.98),
	"debuff": Color(0.98, 0.82, 0.30), "summon": Color(0.78, 0.55, 0.95), "trap": Color(0.9, 0.6, 0.3)}

var _root: Control
var _save: Dictionary = {}
var _slot: int = -1
var _classe: String = "Tank"
var _tab: String = "hero"
var _list_box: HBoxContainer
var _head_box: HBoxContainer
var _tabs_row: HBoxContainer
var _gear_nav: HBoxContainer
var _content: VBoxContainer
var _res_label: Label
var _gear_pick: String = ""     # emplacement dont on choisit l'objet ("" = vue d'ensemble)
var _gear_msg: String = ""
var _gear_msg_good: bool = false  # message de succès (vert) plutôt que d'erreur (rouge)
var _gear_detail: String = ""    # emplacement dont on consulte l'objet porté ("" = aucun)
var _ov_side: String = "stats"     # vue HÉROS : panneau de droite (stats / spells / talents)
var _talent_sel: String = ""       # talent sélectionné dans l'arbre
var _talent_view: String = "voies"  # onglet VOIES / TALENTS : "voies" ou "tronc" (arbre commun)
var _voie_msg: String = ""
var _mastery_msg := ""
var _mastery_msg_good := false
var _mastery_read_only := false
var _spell_filter := "all"
var _stone_pick: int = -1       # emplacement Pierre (0 ou 1) dont on choisit la Pierre (-1 = aucun)


## Barre de composition d'une caractéristique : base | points investis | objets.
## Picto dessiné (pas d'emoji : la police du jeu ne les affiche pas en couleur) pour les onglets de la vue HÉROS.
class SideIcon extends Control:
	var kind: String = "stats"
	var col: Color = Color.WHITE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.42
		match kind:
			"stats":   # cœur
				var pts := PackedVector2Array()
				for i: int in range(48):
					var t: float = TAU * float(i) / 48.0
					var x: float = 16.0 * pow(sin(t), 3)
					var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
					pts.append(c + Vector2(x, -y - 2.0) * (r / 17.0))
				draw_colored_polygon(pts, col)
			"spells":  # gerbe d'étincelles
				for st: Array in [[Vector2(0.05, 0.08), 1.0], [Vector2(-0.55, -0.5), 0.5], [Vector2(0.6, -0.55), 0.42], [Vector2(0.55, 0.62), 0.36]]:
					var o: Vector2 = c + (st[0] as Vector2) * r
					var rr: float = r * float(st[1])
					var star := PackedVector2Array()
					for i: int in range(8):
						var a: float = TAU * float(i) / 8.0 - PI * 0.5
						star.append(o + Vector2(cos(a), sin(a)) * (rr if i % 2 == 0 else rr * 0.28))
					draw_colored_polygon(star, col)
			"talents": # arbre
				draw_rect(Rect2(c + Vector2(-r * 0.14, r * 0.15), Vector2(r * 0.28, r * 0.85)), col.darkened(0.45))
				draw_circle(c + Vector2(0, -r * 0.35), r * 0.55, col)
				draw_circle(c + Vector2(-r * 0.45, r * 0.0), r * 0.42, col)
				draw_circle(c + Vector2(r * 0.45, r * 0.0), r * 0.42, col)


class StatBar extends Control:
	var base: float = 0.0
	var pts: float = 0.0
	var eq: float = 0.0
	var cap: float = 100.0
	var col: Color = Color.WHITE
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.08, 1.0))
		var x: float = 0.0
		for seg in [[base, col.darkened(0.45)], [pts, col], [eq, Color(0.55, 0.95, 0.60)]]:
			var sw: float = clampf(float(seg[0]) / cap, 0.0, 1.0) * w
			sw = minf(sw, w - x)
			if sw > 0.5:
				draw_rect(Rect2(x, 0, sw, h), seg[1])
				draw_rect(Rect2(x, 0, sw, h * 0.4), Color(1, 1, 1, 0.12))
			x += sw
		draw_rect(Rect2(0, 0, w, h), C_BORDER, false, 2.0)


var _gultur_gear_shown: bool = false
var _gultur_stats_shown: bool = false
var _gultur_voies_shown: bool = false
var _gultur_adv_shown: bool = false


func open(save_data: Dictionary, slot: int, start_class: String = "", in_combat: bool = false) -> void:
	_save = save_data
	_slot = slot
	var names: Array[String] = ProgressionManager.unlocked_class_names(_save)
	if start_class != "" and names.has(start_class):
		_classe = start_class
	elif not names.is_empty():
		_classe = names[0]
	else:
		_classe = ""
	_mastery_read_only = in_combat
	_tab = "hero"
	_ov_side = "stats"
	_spell_filter = "all"
	_gear_pick = ""
	_gear_detail = ""
	_stone_pick = -1
	_build()
	refresh()


# ═══════════════════════════════════════════════════════════════════════════
#  Helpers de construction
# ═══════════════════════════════════════════════════════════════════════════

static func _box(bg: Color, border: Color, radius: int = 14, bw: int = 2, margin: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.7
	s.content_margin_bottom = margin * 0.7
	return s


## 16.8 → « +17 » (arrondi, sans décimale inutile).
static func _fmt_pct(x: float, sign: String = "+") -> String:
	return "%s%d" % [sign, roundi(x)]


func _lbl(text: String, size: int = 20, col: Color = C_TXT, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


## Libellé multi-lignes : ne force jamais la largeur du panneau.
func _note(text: String, size: int = 16, col: Color = C_DIM) -> Label:
	var l := _lbl(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(60, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Rank has its own visual identity, independent of the class accent.
static func _mastery_color(rank: int) -> Color:
	return [Color("#aa8760"), Color("#58a68b"), Color("#d7ad50"), Color("#aca9fa")][clampi(rank, 0, 3)]


func _modern_mastery() -> bool:
	return MasteryCombat.enabled(_save, _classe)


func _can_activate_mastery() -> bool:
	return not _mastery_read_only and ProgressionManager.can_activate_modern_mastery(_save)


func _mastery_pending(classe: String, ent: Dictionary) -> int:
	if not MasteryCombat.enabled(_save, classe):
		return 0
	var choices := MasteryProgression.choices(classe, ent)
	return maxi(0, MasteryProgression.unlocked_stage(classe, ent) + 1 - choices.size())


func _chip(text: String, col: Color, size: int = 17) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(col.darkened(0.55), col, 10, 2, 8))
	var l := _lbl(text, size, col.lightened(0.45))
	p.add_child(l)
	return p


## Pastille « à faire » : nombre de points disponibles, couleur vive, légère pulsation.
func _badge(text: String, col: Color, size: int = 20, pulse: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Badge"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _box(col.darkened(0.15), Color(1, 1, 1, 0.9), 20, 2, 7)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.shadow_color = Color(col.r, col.g, col.b, 0.7)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)
	var l := _lbl(text, size, Color(0.08, 0.08, 0.1))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	if pulse:
		var tw: Tween = p.create_tween().set_loops()
		tw.tween_property(p, "modulate:a", 0.6, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	return p


## Couleurs des trois types de points à dépenser.
const C_PT_STAT := Color(0.45, 0.90, 0.50)
const C_PT_SPELL := Color(1.00, 0.62, 0.35)
const C_PT_TALENT := Color(0.85, 0.50, 1.00)


## Points à dépenser d'un héros : { stats, spells, talents }.
func _pending_points(classe: String) -> Dictionary:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, classe)
	return {
		"stats": int(ent.get("unspent", 0)),
		"spells": ProgressionManager.spell_points_free(_save, classe),
		"talents": TalentTree.points(_save, classe) + (_mastery_pending(classe, ent) if MasteryCombat.enabled(_save, classe) else Voies.pending(_save, classe)),
	}


## Pastille ronde (PA / PM / Portée) : valeur en gros + légende dessous.
func _orb(val: String, caption: String, col: Color, d: float = 46.0) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var c := PanelContainer.new()
	c.custom_minimum_size = Vector2(d, d)
	var sb := _box(col, col.lightened(0.45), int(d * 0.5), 3, 0)
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	c.add_theme_stylebox_override("panel", sb)
	var l := _lbl(val, int(d * (0.36 if val.length() > 2 else 0.5)), Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	box.add_child(c)
	var cap := _lbl(caption, 12, col.lightened(0.5))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)
	return box


func _btn(text: String, col: Color, size: int = 22, min_size: Vector2 = Vector2(0, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C_TXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.56))
	b.add_theme_stylebox_override("normal", _box(col.darkened(0.35), col, 12, 2, 12))
	b.add_theme_stylebox_override("hover", _box(col.darkened(0.15), col.lightened(0.3), 12, 3, 12))
	b.add_theme_stylebox_override("pressed", _box(col.darkened(0.5), col.lightened(0.3), 12, 3, 12))
	b.add_theme_stylebox_override("disabled", _box(Color(0.13, 0.15, 0.2), Color(0.25, 0.28, 0.36), 12, 2, 12))
	b.focus_mode = Control.FOCUS_NONE
	return b


func _portrait(classe: String, px: float) -> Control:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex: Texture2D = Portraits.hero(classe, false, _save)
	if tex != null:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Portraits.head_region(tex)
		tr.texture = at
	return tr


static func _style_bar(bar: ProgressBar, fill: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.08)
	bg.set_corner_radius_all(6)
	bg.border_color = C_BORDER
	bg.set_border_width_all(1)
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill
	fl.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fl)


func _persist() -> void:
	if _slot >= 0:
		ProgressionManager.write_save(_slot, _save)


func _team_classes() -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in _save.get("team", []):
		out.append(String(m.get("classe", "")))
	return out


func _member_for(classe: String) -> Dictionary:
	for m: Dictionary in _save.get("team", []):
		if String(m.get("classe", "")) == classe:
			return m
	return {"classe": classe, "equipment": {}}


# ═══════════════════════════════════════════════════════════════════════════
#  Structure
# ═══════════════════════════════════════════════════════════════════════════

func _build() -> void:
	if _root != null and is_instance_valid(_root):
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	add_child(_root)
	UiFit.apply(_root, 1.2, Vector2(1600, 900))   # lisible sur smartphone
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var glow := ColorRect.new()
	glow.color = Color(0.20, 0.28, 0.48, 0.18)
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 120
	_root.add_child(glow)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	_root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	# Barre du haut : titre, ressources, fermer
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	page.add_child(top)
	top.add_child(_lbl("PERSONNAGES", 38, C_GOLD, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_res_label = _lbl("", 24, C_TXT)
	top.add_child(_res_label)
	var forge := _btn("⚒  FORGE", Color(0.95, 0.75, 0.30), 24, Vector2(150, 56))
	forge.name = "ForgeButton"
	forge.pressed.connect(func() -> void: _open_forge())
	top.add_child(forge)
	var close := _btn("✕  FERMER", Color(0.95, 0.75, 0.30), 24, Vector2(200, 56))
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)

	# Bandeau unique et stable sur tous les onglets. Six héros tient dans la
	# largeur de référence ; une ancienne partie à 12 classes peut défiler.
	var roster_scroll := ScrollContainer.new()
	roster_scroll.name = "HeroRosterScroll"
	roster_scroll.custom_minimum_size = Vector2(0, 80)
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(roster_scroll)
	page.add_child(roster_scroll)
	_list_box = HBoxContainer.new()
	_list_box.name = "HeroStrip"
	_list_box.add_theme_constant_override("separation", 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(_list_box)

	# Panneau principal, toute la largeur sur les cinq onglets.
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(0, 0)
	right.clip_contents = true
	right.add_theme_stylebox_override("panel", _box(C_PANEL, C_BORDER, 18, 2, 18))
	page.add_child(right)
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 8)
	right.add_child(rbox)
	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 10)
	rbox.add_child(_tabs_row)
	_head_box = HBoxContainer.new()
	_head_box.add_theme_constant_override("separation", 14)
	rbox.add_child(_head_box)
	_gear_nav = HBoxContainer.new()
	_gear_nav.name = "EquipmentViews"
	_gear_nav.add_theme_constant_override("separation", 8)
	rbox.add_child(_gear_nav)
	var cscroll := ScrollContainer.new()
	cscroll.name = "SheetContentScroll"
	TouchScroll.install(cscroll)
	cscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rbox.add_child(cscroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cscroll.add_child(_content)


func refresh() -> void:
	var unlocked := ProgressionManager.unlocked_class_names(_save)
	if not unlocked.has(_classe):
		_classe = unlocked[0] if not unlocked.is_empty() else ""
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL if _tab == "gear" and _gear_detail == "" and _gear_pick == "" and _stone_pick < 0 else Control.SIZE_FILL
	_refresh_resources()
	_refresh_list()
	_refresh_head()
	_refresh_tabs()
	_refresh_gear_nav()
	for c in _content.get_children():
		_content.remove_child(c)   # retrait immédiat : les nouveaux nœuds gardent leurs noms (tests, tutoriel)
		c.queue_free()
	if _classe.is_empty():
		_content.add_child(_note("Choisis d'abord ton premier héros dans la gestion de l'équipe.", 24, C_DIM))
		return
	if _tab == "hero":
		_build_overview()
	elif _tab == "stats":
		_build_stats()
	elif _tab == "gear":
		_build_gear()
	elif _tab == "inventaire":
		_build_inventory()
	elif _tab == "mastery":
		_build_mastery()
	elif _tab == "talents":
		if _modern_mastery():
			_build_mastery_return()
			_build_talents_tree()
		else:
			_build_talents()
	elif _tab == "builds":
		_build_builds()
	else:
		_build_spells()


func _refresh_resources() -> void:
	var res: Dictionary = ProgressionManager.resources(_save)
	_res_label.text = "🪙 %d    ✦ Magie %d" % [ProgressionManager.gold(_save), int(res.get("Magie", 0))]


## Ne jamais sélectionner un héros verrouillé, même via un signal émis par code.
func _select_hero(classe: String) -> void:
	if not HeroUnlock.is_unlocked(_save, classe) or not ProgressionManager.class_names().has(classe):
		return
	if classe == _classe:
		return
	_classe = classe
	_mastery_msg = ""
	_talent_sel = ""
	_stone_pick = -1
	_gear_pick = ""
	_gear_detail = ""
	_gear_msg = ""
	_spell_filter = "all"
	if _tab == "talents":
		_tab = "mastery"
	refresh()


func _refresh_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	var team := _team_classes()
	var pending_recruits := HeroUnlock.pending_unlocks(_save)
	for classe: String in ProgressionManager.class_names():
		if not HeroUnlock.eligible(_save, classe):
			continue
		var unlocked := HeroUnlock.is_unlocked(_save, classe)
		var selected := unlocked and classe == _classe
		var accent: Color = GameManager.COLORS.get(classe, C_GOLD)
		var btn := Button.new()
		btn.name = "HeroSelect_" + classe
		btn.custom_minimum_size = Vector2(188, 74)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not unlocked
		btn.add_theme_stylebox_override("normal", _box(C_CARD_HI if selected else C_CARD, C_GOLD if selected else C_BORDER, 12, 3 if selected else 2, 4))
		btn.add_theme_stylebox_override("hover", _box(C_CARD_HI, accent.lightened(0.2), 12, 3, 4))
		btn.add_theme_stylebox_override("pressed", _box(C_CARD_HI, accent, 12, 3, 4))
		btn.add_theme_stylebox_override("disabled", _box(Color(0.09, 0.11, 0.15), C_BORDER.darkened(0.32), 12, 1, 4))
		btn.pressed.connect(_select_hero.bind(classe))
		_list_box.add_child(btn)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		btn.add_child(row)
		var pic := _portrait(classe, 56.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not unlocked:
			pic.modulate = Color(0.45, 0.49, 0.57)
		row.add_child(pic)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var name_l := _lbl(("★ " if team.has(classe) and unlocked else "") + classe, 19, C_GOLD if selected else (C_TXT if unlocked else C_DIM))
		name_l.clip_text = true
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(name_l)
		if not unlocked:
			var need := HeroUnlock.unlock_level_for(_save, classe)
			var can_pick := HeroUnlock.gated_level(classe) <= 0 and (pending_recruits > 0 or HeroUnlock.needs_initial_picks(_save))
			var hint := "À recruter" if can_pick else "Joueur niv. %d" % need
			if HeroUnlock.needs_initial_picks(_save) and can_pick:
				hint = "Choix initial"
			var lock := _lbl("Verrouillé", 14, C_DIM)
			lock.name = "HeroLocked_" + classe
			lock.clip_text = true
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(lock)
			var requirement := _lbl(hint, 13, C_DIM)
			requirement.clip_text = true
			requirement.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(requirement)
			btn.tooltip_text = classe + " — " + lock.text + " · " + hint + ". À débloquer dans la gestion de l'équipe."
			continue
		var ent := ProgressionManager.roster_entry(_save, classe)
		var level := int(ent.get("level", 1))
		var pend := _pending_points(classe)
		var lv := _lbl("Niv. %d" % level + ("  ·  ✦" if int(pend["stats"]) + int(pend["spells"]) + int(pend["talents"]) > 0 else ""), 15, C_TXT)
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(lv)
		var cur := ProgressionManager.xp_for_level(level)
		var nxt := ProgressionManager.xp_for_level(mini(Edition.max_level(), level + 1))
		var xb := ProgressBar.new()
		xb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		xb.custom_minimum_size = Vector2(0, 7)
		xb.show_percentage = false
		xb.max_value = float(maxi(1, nxt - cur))
		xb.value = float(int(ent.get("xp", 0)) - cur) if level < Edition.max_level() else xb.max_value
		_style_bar(xb, accent)
		col.add_child(xb)
		btn.tooltip_text = "%s — niveau %d%s" % [classe, level, " · dans l'équipe" if team.has(classe) else ""]


## Les builds restent rattachés au seul onglet Équipements.
func _refresh_gear_nav() -> void:
	for child in _gear_nav.get_children():
		_gear_nav.remove_child(child)
		child.queue_free()
	_gear_nav.visible = _tab in ["gear", "builds"] and not _classe.is_empty()
	if not _gear_nav.visible:
		return
	for entry: Array in [["gear", "ÉQUIPEMENT / 3D", "GearDetailButton"], ["builds", "BUILDS", "ModernBuilds"]]:
		var target := String(entry[0])
		var b := _btn(String(entry[1]), C_GOLD if _tab == target else C_BORDER, 17, Vector2(0, 38))
		b.name = String(entry[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = target == "builds" and _mastery_read_only
		b.pressed.connect(func() -> void:
			_tab = target
			_gear_pick = ""
			_gear_detail = ""
			_stone_pick = -1
			_gear_msg = ""
			refresh())
		_gear_nav.add_child(b)


func _refresh_head() -> void:
	for c in _head_box.get_children():
		_head_box.remove_child(c)
		c.queue_free()
	_head_box.visible = _tab not in ["hero", "gear"] and not _classe.is_empty()
	if not _head_box.visible:
		return
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	if ent.is_empty():
		return
	var level: int = int(ent["level"])
	var accent: Color = GameManager.COLORS.get(_classe, C_GOLD)
	var member: Dictionary = _member_for(_classe)
	var st: Dictionary = ProgressionManager.member_stats(_save, member)
	var pic_panel := PanelContainer.new()
	pic_panel.add_theme_stylebox_override("panel", _box(accent.darkened(0.6), accent, 16, 3, 6))
	pic_panel.add_child(_portrait(_classe, 68.0))
	_head_box.add_child(pic_panel)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 4)
	_head_box.add_child(mid)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 14)
	mid.add_child(title)
	title.add_child(_lbl(_classe, 30, C_TXT, true))
	title.add_child(_chip("NIV. %d" % level, accent, 18))
	var rank := MasteryProgression.unlocked_stage(_classe, ent) if _modern_mastery() else Voies.hero_mastery(_save, _classe)
	var mastery := _chip(Voies.hero_mastery_label(_save, _classe), _mastery_color(rank), 18)
	mastery.name = "HeroMastery"
	mastery.tooltip_text = "Rang de maîtrise du héros — distinct du niveau et de l'équipement."
	title.add_child(mastery)
	if _team_classes().has(_classe):
		title.add_child(_chip("★ DANS L'ÉQUIPE", C_GOLD, 16))
	var cur: int = ProgressionManager.xp_for_level(level)
	var nxt: int = ProgressionManager.xp_for_level(mini(Edition.max_level(), level + 1))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 12)
	bar.show_percentage = false
	bar.max_value = float(maxi(1, nxt - cur))
	bar.value = float(int(ent["xp"]) - cur) if level < Edition.max_level() else bar.max_value
	_style_bar(bar, accent.lightened(0.15))
	mid.add_child(bar)
	var xp_txt: String = "XP %d / %d" % [int(ent["xp"]), nxt] if level < Edition.max_level() else ("Niveau maximum de la démo" if Edition.is_demo() else "Niveau maximum")
	var ns: Dictionary = ProgressionManager.next_spell(_classe, level, _save)
	if not ns.is_empty():
		xp_txt += "   ·   prochain sort : %s (niv. %d)" % [ns["name"], int(ns["level"])]
	var xp_label := _lbl(xp_txt, 15, C_DIM)
	xp_label.clip_text = true
	xp_label.tooltip_text = xp_txt
	mid.add_child(xp_label)
	# Pastilles PV / PA / PM
	var orbs := HBoxContainer.new()
	orbs.add_theme_constant_override("separation", 12)
	_head_box.add_child(orbs)
	if not st.is_empty():
		orbs.add_child(_orb(str(int(st["max_pv"])), "PV", Color(0.30, 0.72, 0.38), 48.0))
		orbs.add_child(_orb(str(int(st["pa"])), "PA", Color(0.16, 0.50, 0.95), 48.0))
		orbs.add_child(_orb(str(int(st["pm"])), "PM", Color(0.14, 0.64, 0.32), 48.0))


func _refresh_tabs() -> void:
	for c in _tabs_row.get_children():
		_tabs_row.remove_child(c)
		c.queue_free()
	var pend: Dictionary = {"stats": 0, "spells": 0, "talents": 0} if _classe.is_empty() else _pending_points(_classe)
	var pts: int = int(pend["stats"])
	var spts: int = int(pend["spells"])
	var rec_n: int = 0 if _classe.is_empty() else _gear_total_rec()
	var tpts: int = int(pend["talents"])
	# id, libellé, nom du nœud (tests / tutoriel), poids de largeur
	var defs: Array = [
		["hero", "HÉROS", "HeroTab", 0.8],
		["gear", "ÉQUIPEMENTS" + ("  ▲%d" % rec_n if rec_n > 0 else ""), "GearTab", 1.1],
		["inventaire", "INVENTAIRE", "InventoryTab", 1.0],
		["stats", "CARACTÉRISTIQUES", "StatsTab", 1.3],
		["mastery", "MAÎTRISE", "MasteryTab", 1.0],
		["spells", "SORTS", "SpellsTab", 1.0]
	]
	for d: Array in defs:
		var tab_id: String = String(d[0])
		var selected_tab := _tab == tab_id or (_tab == "talents" and tab_id == "mastery") or (_tab == "builds" and tab_id == "gear")
		var b := _btn(String(d[1]), C_GOLD if selected_tab else C_BORDER, 20, Vector2(0, 54))
		b.name = String(d[2])
		b.disabled = _classe.is_empty()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = float(d[3])
		b.clip_text = true
		b.pressed.connect(func() -> void:
			_tab = tab_id
			if tab_id in ["hero", "gear"]:
				_gear_pick = ""
				_gear_detail = ""
				_stone_pick = -1
				_gear_msg = ""
			refresh())
		_tabs_row.add_child(b)
		var todo: int = 0
		var todo_col: Color = C_PT_STAT
		var todo_txt: String = ""
		match tab_id:
			"stats", "hero":
				todo = pts
				todo_col = C_PT_STAT
				todo_txt = "✦%d" % pts
			"spells":
				todo = spts
				todo_col = C_PT_SPELL
				todo_txt = "⚔%d" % spts
			"talents", "mastery":
				todo = tpts
				todo_col = C_PT_TALENT
				todo_txt = "★%d" % tpts
		if todo > 0:
			# Bordure vive + pastille pulsante en haut à droite de l'onglet.
			if _tab != tab_id:
				for st: String in ["normal", "hover", "pressed"]:
					var base: StyleBox = b.get_theme_stylebox(st)
					if base is StyleBoxFlat:
						var sbf: StyleBoxFlat = (base as StyleBoxFlat).duplicate()
						sbf.border_color = todo_col
						sbf.set_border_width_all(4)
						b.add_theme_stylebox_override(st, sbf)
			var bd: PanelContainer = _badge(todo_txt, todo_col, 20)
			bd.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			bd.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			bd.offset_top = -8.0
			bd.offset_right = -6.0
			b.add_child(bd)


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet HÉROS (vue d'ensemble façon « fiche personnage ») : le héros en grand, son équipement et ses
#  sorts équipés au centre, ses caractéristiques à droite avec les boutons +. Chaque bloc mène à l'onglet
#  détaillé (toucher un objet -> Équipement, un sort -> Sorts, « Détails » -> Caractéristiques).
# ═══════════════════════════════════════════════════════════════════════════

const OVERVIEW_SLOTS := ["arme", "casque", "cape", "armure", "bouclier", "bague", "bottes", "gants", "collier", "boucle_oreille"]


func _ov_panel(title: String, accent: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.07, 0.10, 0.12, 0.96), accent.darkened(0.15), 16, 2, 14))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	if title != "":
		v.add_child(_lbl(title, 24, C_GOLD, true))
	v.set_meta("panel", p)
	return v


func _build_overview() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	if ent.is_empty():
		return
	var level: int = int(ent["level"])
	var accent: Color = GameManager.COLORS.get(_classe, C_GOLD)
	var member: Dictionary = _member_for(_classe)
	var st: Dictionary = ProgressionManager.member_stats(_save, member)
	var unspent: int = int(ent["unspent"])
	var row := HBoxContainer.new()
	row.name = "HeroOverview"
	row.add_theme_constant_override("separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	# ── 1. le héros ──
	var c1: VBoxContainer = _ov_panel("", accent)
	(c1.get_meta("panel") as Control).custom_minimum_size = Vector2(320, 0)
	row.add_child(c1.get_meta("panel"))
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", _box(accent.darkened(0.78), accent.darkened(0.35), 14, 2, 6))
	c1.add_child(stage)
	var pic := TextureRect.new()
	pic.name = "OverviewPortrait"
	pic.texture = Portraits.hero(_classe, false, _save)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(290, 250)
	stage.add_child(pic)
	var nm := _lbl(_classe.to_upper(), 34, C_GOLD, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c1.add_child(nm)
	var role := _lbl("%s · Niv. %d" % [String(ClassRules.rules(_classe).get("role", "")).get_slice(".", 0), level], 17, C_GOOD)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c1.add_child(role)
	var rank := MasteryProgression.unlocked_stage(_classe, ent) if _modern_mastery() else Voies.hero_mastery(_save, _classe)
	var mastery := _lbl(Voies.hero_mastery_label(_save, _classe), 20, _mastery_color(rank).lightened(0.35), true)
	mastery.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mastery.tooltip_text = "Maîtrise individuelle : consulter les paliers dans l’onglet MAÎTRISE."
	c1.add_child(mastery)
	var cur: int = ProgressionManager.xp_for_level(level)
	var nxt: int = ProgressionManager.xp_for_level(mini(Edition.max_level(), level + 1))
	var xb := ProgressBar.new()
	xb.custom_minimum_size = Vector2(0, 16)
	xb.show_percentage = false
	xb.max_value = float(maxi(1, nxt - cur))
	xb.value = float(int(ent["xp"]) - cur) if level < Edition.max_level() else xb.max_value
	_style_bar(xb, C_GOLD)
	c1.add_child(xb)
	var xl := _lbl("XP %d / %d" % [int(ent["xp"]), nxt] if level < Edition.max_level() else "Niveau maximum", 16, C_DIM)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c1.add_child(xl)
	if not st.is_empty():
		var orbs := HBoxContainer.new()
		orbs.alignment = BoxContainer.ALIGNMENT_CENTER
		orbs.add_theme_constant_override("separation", 10)
		orbs.add_child(_orb(str(int(st["max_pv"])), "PV", Color(0.30, 0.72, 0.38), 54.0))
		orbs.add_child(_orb(str(int(st["pa"])), "PA", Color(0.16, 0.50, 0.95), 54.0))
		orbs.add_child(_orb(str(int(st["pm"])), "PM", Color(0.14, 0.64, 0.32), 54.0))
		c1.add_child(orbs)
	if _team_classes().has(_classe):
		var tc := _chip("★ DANS L'ÉQUIPE", C_GOLD, 16)
		tc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c1.add_child(tc)

	# ── 2. équipement + sorts équipés ──
	var c2: VBoxContainer = _ov_panel("ÉQUIPEMENT", accent)
	var p2: Control = c2.get_meta("panel")
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(p2)
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, _classe)
	var grid := GridContainer.new()
	grid.name = "OverviewGear"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	c2.add_child(grid)
	for slot: String in OVERVIEW_SLOTS:
		var t: Control = _gear_tile(slot, eq)
		grid.add_child(t)
	var agg: Dictionary = ItemRules.aggregate(eq)
	for line: String in agg["sets"]:
		var sl := _lbl("◈ " + line, 16, Color(0.55, 0.88, 0.55))
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c2.add_child(sl)
	c2.add_child(_lbl("SORTS ÉQUIPÉS", 24, C_GOLD, true))
	var srow := HFlowContainer.new()
	srow.name = "OverviewSpells"
	srow.add_theme_constant_override("h_separation", 6)
	srow.add_theme_constant_override("v_separation", 8)
	c2.add_child(srow)
	for sn: Variant in Builds.active_spells(_save, _classe):
		var sname: String = String(sn)
		var sb := Button.new()
		sb.focus_mode = Control.FOCUS_NONE
		sb.custom_minimum_size = Vector2(56, 56)
		sb.tooltip_text = sname
		sb.add_theme_stylebox_override("normal", _box(Color(0.12, 0.20, 0.14), Color(0.55, 0.75, 0.45), 12, 2, 4))
		sb.add_theme_stylebox_override("hover", _box(Color(0.18, 0.28, 0.20), C_GOLD, 12, 2, 4))
		sb.add_theme_stylebox_override("pressed", _box(Color(0.18, 0.28, 0.20), C_GOLD, 12, 2, 4))
		var tex: Texture2D = SpellIcons.texture_for(sname)
		if tex != null:
			sb.icon = tex
			sb.expand_icon = true
		else:
			sb.text = sname.left(2)
		sb.pressed.connect(func() -> void:
			_tab = "spells"
			refresh())
		srow.add_child(sb)
	var pick := _btn("⚔ CHOISIR", Color(0.95, 0.50, 0.40), 17, Vector2(124, 56))
	pick.pressed.connect(func() -> void: _open_spell_picker())
	srow.add_child(pick)
	_ov_builds(c2, level)

	# ── 3. caractéristiques / sorts / talents (sous-onglets du bandeau) ──
	var c3: VBoxContainer = _ov_panel("", accent)
	var p3: Control = c3.get_meta("panel")
	p3.custom_minimum_size = Vector2(440, 0)
	row.add_child(p3)
	if _ov_side == "spells":
		_ov_spells(c3, level)
		return
	if _ov_side == "talents":
		_ov_talents(c3, level)
		return
	_ov_head(c3, "CARACTÉRISTIQUES", "%d point%s à répartir" % [unspent, "s" if unspent > 1 else ""] if unspent > 0 else "", C_PT_STAT)
	var sgrid := VBoxContainer.new()
	sgrid.name = "HeroStatList"
	sgrid.add_theme_constant_override("separation", 6)
	c3.add_child(sgrid)
	var ov_voie: String = Voies.main(_save, _classe)
	for stat: String in ClassRules.STATS:
		var inv_pts: int = int(ent["invested"].get(stat, 0))
		var cost: int = ClassRules.point_cost(_classe, stat, inv_pts, ov_voie)
		var total: int = int(st.get("max_pv", 0)) if stat == "vita" else int(st.get(stat, 0))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.tooltip_text = String(ClassRules.STAT_HELP[stat])
		var dot := ColorRect.new()
		dot.color = STAT_COLOR[stat]
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dot)
		var name_l := _lbl("%s %s" % [STAT_ICON[stat], ClassRules.STAT_LABEL[stat]], 21, C_TXT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		var ov_eff: float = Voies.efficiency_for(_save, _classe, stat)
		if not is_equal_approx(ov_eff, 1.0):
			var el := _lbl(_eff_txt(ov_eff), 16, C_GOOD if ov_eff > 1.0 else C_BAD)
			el.tooltip_text = "Rendement d'un point investi (voie %s)" % Voies.voie_name(_classe, ov_voie)
			line.add_child(el)
		line.add_child(_lbl(str(total), 24, C_GOLD, true))
		var minus := _btn("\u2212", Color(0.85, 0.5, 0.4), 24, Vector2(46, 42))
		minus.name = "HeroStatMinus_" + stat
		minus.disabled = inv_pts <= 0
		minus.tooltip_text = "Retirer un point investi"
		minus.pressed.connect(func() -> void:
			ProgressionManager.refund_point(_save, _classe, stat)
			_persist()
			refresh())
		line.add_child(minus)
		var plus := _btn("+", Color(0.85, 0.70, 0.30), 24, Vector2(46, 42))
		plus.name = "HeroStatPlus_" + stat
		plus.disabled = unspent < cost
		plus.tooltip_text = "Coût : %d point%s" % [cost, "s" if cost > 1 else ""]
		plus.pressed.connect(func() -> void:
			ProgressionManager.invest_point(_save, _classe, stat)
			_persist()
			refresh())
		line.add_child(plus)
		sgrid.add_child(line)
	if not st.is_empty():
		var extra := HBoxContainer.new()
		extra.add_theme_constant_override("separation", 14)
		extra.add_child(_lbl("⚡ PA %d" % int(st["pa"]), 18, Color(0.55, 0.75, 1.0)))
		extra.add_child(_lbl("➶ PM %d" % int(st["pm"]), 18, Color(0.55, 0.95, 0.6)))
		extra.add_child(_lbl("➔ PO %d" % int(st.get("po", 0)), 18, Color(0.95, 0.85, 0.5)))
		c3.add_child(extra)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	c3.add_child(acts)
	var auto_b := _btn("AUTO", Color(0.45, 0.80, 0.50), 18, Vector2(0, 46))
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_b.tooltip_text = "Répartit les points selon la recette de la classe."
	auto_b.pressed.connect(func() -> void:
		ProgressionManager.auto_points(_save, _classe)
		_persist()
		refresh())
	acts.add_child(auto_b)
	var rst := _btn("RÉINITIALISER", Color(0.95, 0.60, 0.40), 18, Vector2(0, 46))
	rst.name = "HeroStatReset"
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst.tooltip_text = "Rend tous les points investis (gratuit)."
	var any_inv: bool = false
	for stx: String in ClassRules.STATS:
		any_inv = any_inv or int(ent["invested"].get(stx, 0)) > 0
	rst.disabled = not any_inv
	rst.pressed.connect(func() -> void:
		ProgressionManager.reset_points(_save, _classe)
		_persist()
		refresh())
	acts.add_child(rst)
	var det := _btn("DÉTAILS", C_BORDER, 18, Vector2(0, 46))
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.pressed.connect(func() -> void:
		_tab = "stats"
		refresh())
	acts.add_child(det)



## Bas de la colonne centrale : tous les builds du héros, celui touché devient actif.
func _ov_builds(parent: VBoxContainer, level: int) -> void:
	parent.add_child(_lbl("BUILDS", 24, C_GOLD, true))
	var ai: int = Builds.active_index(_save, _classe)
	var n: int = Builds.build_count(_save, _classe)
	var flow := HFlowContainer.new()
	flow.name = "OverviewBuilds"
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	parent.add_child(flow)
	for i: int in range(-1, n):
		var on: bool = i == ai
		var label: String = "Libre" if i < 0 else Builds.display_name(_save, _classe, i)
		var b := _btn(("⭐ " if on else "") + label, C_GOLD if on else Color(0.55, 0.75, 0.95), 17, Vector2(140, 50))
		b.name = "OvBuild_%d" % i
		b.disabled = _mastery_read_only
		b.tooltip_text = "Build actif" if on else "Activer ce build"
		if on:
			b.add_theme_stylebox_override("normal", _box(C_CARD_HI, C_GOLD, 12, 4, 8))
		var idx: int = i
		b.pressed.connect(func() -> void:
			if idx == Builds.active_index(_save, _classe):
				return
			if idx < 0:
				Builds.deactivate(_save, _classe)
			else:
				Builds.activate(_save, _classe, idx, Builds.active_index(_save, _classe))
			_persist()
			refresh())
		flow.add_child(b)
	if n < Builds.MAX_BUILDS:
		var mk := _btn("+ NOUVEAU", Color(0.45, 0.80, 0.50), 17, Vector2(130, 50))
		mk.name = "OvBuildNew"
		mk.disabled = _mastery_read_only
		mk.pressed.connect(func() -> void:
			if Builds.create_build(_save, _classe) >= 0:
				_persist()
			refresh())
		flow.add_child(mk)


func _ov_head(parent: VBoxContainer, title: String, badge: String, col: Color) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	parent.add_child(head)
	var tl := _lbl(title, 24, C_GOLD, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	head.add_child(tl)
	# Onglets discrets intégrés au cadre : un picto par vue, point coloré s'il reste des points.
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var lvl: int = int(ent.get("level", 1))
	var pend: Dictionary = {
		"stats": int(ent.get("unspent", 0)),
		"spells": ProgressionManager.spell_points_free(_save, _classe),
		"talents": TalentTree.points(_save, _classe) if lvl >= TalentTree.UNLOCK_LEVEL else 0}
	var tips: Dictionary = {"stats": "Caractéristiques", "spells": "Sorts", "talents": "Arbre de talents"}
	var tint: Dictionary = {"stats": Color(0.95, 0.38, 0.42), "spells": Color(0.62, 0.72, 1.0), "talents": Color(0.45, 0.85, 0.45)}
	for sid: String in ["stats", "spells", "talents"]:
		var on: bool = _ov_side == sid
		var b := Button.new()
		b.name = "HeroSide_" + sid
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = tips[sid]
		b.custom_minimum_size = Vector2(54, 44)
		var bg: Color = C_CARD_HI if on else Color(0, 0, 0, 0)
		var bd: Color = (tint[sid] as Color) if on else C_BORDER.darkened(0.25)
		b.add_theme_stylebox_override("normal", _box(bg, bd, 10, 2 if on else 1, 4))
		b.add_theme_stylebox_override("hover", _box(C_CARD, tint[sid], 10, 2, 4))
		b.add_theme_stylebox_override("pressed", _box(C_CARD_HI, tint[sid], 10, 2, 4))
		var ic := SideIcon.new()
		ic.kind = sid
		ic.col = (tint[sid] as Color) if on else (tint[sid] as Color).lerp(C_DIM, 0.55)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 8
		ic.offset_right = -8
		ic.offset_top = 6
		ic.offset_bottom = -6
		b.add_child(ic)
		if int(pend[sid]) > 0 and not on:
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", _box(C_GOLD, C_BG, 6, 2, 0))
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.position = Vector2(40, 2)
			dot.size = Vector2(12, 12)
			b.add_child(dot)
		b.pressed.connect(func() -> void:
			_ov_side = sid
			refresh())
		head.add_child(b)
	if badge != "":
		parent.add_child(_lbl(badge, 16, col))


func _ov_actions(parent: VBoxContainer, reset_name: String, can_reset: bool, reset_fn: Callable, detail_tab: String) -> void:
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	parent.add_child(acts)
	var rst := _btn("RÉINITIALISER", Color(0.95, 0.60, 0.40), 18, Vector2(0, 46))
	rst.name = reset_name
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst.tooltip_text = "Rend tous les points (gratuit)."
	rst.disabled = not can_reset
	rst.pressed.connect(func() -> void:
		reset_fn.call()
		_persist()
		refresh())
	acts.add_child(rst)
	var det := _btn("DÉTAILS", C_BORDER, 18, Vector2(0, 46))
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.pressed.connect(func() -> void:
		_tab = detail_tab
		refresh())
	acts.add_child(det)


## Ligne compacte « nom · valeur · − · + » partagée par les sorts et les talents.
func _ov_line(parent: Control, icon: Variant, text: String, value: String, value_col: Color, minus_name: String, minus_ok: bool, minus_fn: Callable, plus_name: String, plus_ok: bool, plus_fn: Callable, tip: String) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.tooltip_text = tip
	parent.add_child(line)
	if icon is Texture2D:
		var ic := TextureRect.new()
		ic.texture = icon
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(38, 38)
		line.add_child(ic)
	elif icon is Color:
		var dot := ColorRect.new()
		dot.color = icon
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dot)
	var nl := _lbl(text, 19, C_TXT)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	line.add_child(nl)
	line.add_child(_lbl(value, 20, value_col, true))
	var minus := _btn("\u2212", Color(0.85, 0.5, 0.4), 24, Vector2(46, 42))
	minus.name = minus_name
	minus.disabled = not minus_ok
	minus.pressed.connect(func() -> void:
		minus_fn.call()
		_persist()
		refresh())
	line.add_child(minus)
	var plus := _btn("+", Color(0.85, 0.70, 0.30), 24, Vector2(46, 42))
	plus.name = plus_name
	plus.disabled = not plus_ok
	plus.pressed.connect(func() -> void:
		plus_fn.call()
		_persist()
		refresh())
	line.add_child(plus)


## Sous-onglet SORTS : points libres, niveaux des sorts débloqués avec −/+, réinitialiser.
func _ov_spells(c3: VBoxContainer, level: int) -> void:
	var free_pts: int = ProgressionManager.spell_points_free(_save, _classe)
	var total: int = ProgressionManager.spell_points_total(level)
	_ov_head(c3, "SORTS", "%d / %d points de sort libres" % [free_pts, total], Color(0.55, 0.80, 1.0) if free_pts > 0 else C_DIM)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c3.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "HeroSpellList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for sname: String in Builds.unlocked_spell_names(_save, _classe):
		var lv: int = ProgressionManager.spell_level(_save, _classe, sname)
		var cost: Dictionary = ProgressionManager.spell_upgrade_cost(_save, _classe, sname)
		var nm: String = sname
		_ov_line(list, SpellIcons.texture_for(sname), sname, "Niv. %d" % lv, C_GOLD,
			"HeroSpellMinus_" + sname, lv > 1, func() -> void: ProgressionManager.downgrade_spell(_save, _classe, nm),
			"HeroSpellPlus_" + sname, not cost.is_empty() and free_pts >= int(cost.get("points", 99)), func() -> void: ProgressionManager.upgrade_spell(_save, _classe, nm),
			"Prochain niveau : %d point%s" % [int(cost.get("points", 0)), "s" if int(cost.get("points", 0)) > 1 else ""] if not cost.is_empty() else "Niveau maximum")
	_ov_actions(c3, "HeroSpellReset", ProgressionManager.spell_points_spent(_save, _classe) > 0,
		func() -> void: ProgressionManager.reset_spells(_save, _classe), "spells")


## Sous-onglet TALENTS : points de pouvoir, talents par branche avec −/+, réinitialiser.
func _ov_talents(c3: VBoxContainer, level: int) -> void:
	_ov_voie_line(c3)
	if level < TalentTree.UNLOCK_LEVEL:
		_ov_head(c3, "TALENTS", "", C_DIM)
		var lk := _lbl("🔒 L'arbre de talents se débloque au niveau %d." % TalentTree.UNLOCK_LEVEL, 19, C_DIM)
		lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c3.add_child(lk)
		return
	var pts: int = TalentTree.points(_save, _classe)
	_ov_head(c3, "TALENTS", "★ %d point%s de pouvoir" % [pts, "s" if pts > 1 else ""], C_GOOD if pts > 0 else C_DIM)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c3.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "HeroTalentList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for row: Array in TalentTree.LIST:
		var id: String = row[0]
		var col: Color = TalentTree.BRANCHES[String(row[4])]["color"]
		var on: bool = TalentTree.is_unlocked(_save, _classe, id)
		var why: String = TalentTree.unlock_block(_save, _classe, id)
		var tid: String = id
		var can_back: bool = on
		for ch: String in TalentTree.PARENT.keys():
			if String(TalentTree.PARENT[ch]) == id and TalentTree.is_unlocked(_save, _classe, ch):
				can_back = false
		_ov_line(list, col, String(row[1]), "✓" if on else "★%d" % int(row[3]), C_GOOD if on else C_DIM,
			"HeroTalentMinus_" + id, can_back, func() -> void: TalentTree.refund(_save, _classe, tid),
			"HeroTalentPlus_" + id, not on and why == "", func() -> void: TalentTree.spend_point(_save, _classe, tid),
			"%s — %s" % [String(row[2]), "débloqué" if on else (why if why != "" else "prêt")])
	_ov_actions(c3, "HeroTalentReset", TalentTree.unlocked_count(_save, _classe) > 0,
		func() -> void: TalentTree.reset(_save, _classe), "talents")


## Vue HÉROS, panneau talents : résumé de la voie (nom, rangs) avec accès à l'onglet VOIES.
func _ov_voie_line(c3: VBoxContainer) -> void:
	if _modern_mastery():
		var mastery := _btn("MAÎTRISE · " + Voies.hero_mastery_label(_save, _classe), C_BORDER, 18, Vector2(0, 50))
		mastery.name = "HeroVoieLine"
		mastery.pressed.connect(func() -> void:
			_tab = "mastery"
			refresh())
		c3.add_child(mastery)
		return
	var b := _btn("", C_BORDER, 18, Vector2(0, 50))
	b.name = "HeroVoieLine"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m: String = Voies.main(_save, _classe)
	var pend: int = Voies.pending(_save, _classe)
	if not Voies.is_unlocked(_save, _classe):
		b.text = "🔒 Voies dès le niveau %d" % Voies.UNLOCK_LEVEL
	elif m == "":
		b.text = "✦ CHOISIR UNE VOIE"
		b.add_theme_color_override("font_color", C_GOLD)
	else:
		var parts := PackedStringArray()
		for d: Dictionary in Voies.list(_classe):
			var r: int = Voies.rank(_save, _classe, String(d["id"]))
			if r > 0 or String(d["id"]) == m:
				parts.append("%s %d/7" % [String(d["name"]), r])
		var at: String = Voies.adv_title(_save, _classe)
		if at != "":
			parts.append("%s %d/%d" % [at, Voies.adv_rank(_save, _classe), Voies.ADV_MAX_RANK])
		b.text = "Voie : " + "  ·  ".join(parts) + ("   ✦%d" % pend if pend > 0 else "")
	b.pressed.connect(func() -> void:
		_tab = "talents"
		_talent_view = "voies"
		refresh())
	c3.add_child(b)


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet CARACTÉRISTIQUES
# ═══════════════════════════════════════════════════════════════════════════

func _build_stats() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var level: int = int(ent["level"])
	var member: Dictionary = _member_for(_classe)
	var st: Dictionary = ProgressionManager.member_stats(_save, member)
	var base: Dictionary = ProgressionManager.class_row(_classe, level)
	var eq: Dictionary = ItemRules.aggregate(member.get("equipment", {}))["stats"]

	# Bandeau capital + actions
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	_content.add_child(bar)
	var unspent: int = int(ent["unspent"])
	bar.add_child(_chip("✦ %d point(s) à répartir" % unspent if unspent > 0 else "Aucun point à répartir",
		C_GOOD if unspent > 0 else C_DIM, 24))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var auto_b := _btn("RÉPARTITION AUTO", Color(0.45, 0.80, 0.50), 20, Vector2(270, 46))
	auto_b.tooltip_text = "Dépense le capital selon la recette de la classe, y compris aux prochains niveaux."
	auto_b.pressed.connect(func() -> void:
		ProgressionManager.auto_points(_save, _classe)
		_persist()
		refresh())
	bar.add_child(auto_b)
	var reset_b := _btn("RÉINITIALISER", Color(0.95, 0.60, 0.40), 20, Vector2(230, 46))
	reset_b.tooltip_text = "Rend tous les points investis (gratuit). Les prochains points seront à répartir à la main."
	reset_b.pressed.connect(func() -> void:
		ProgressionManager.reset_points(_save, _classe)
		_persist()
		refresh())
	bar.add_child(reset_b)
	# Cartes de caractéristiques : 3 colonnes × 3 lignes, tout tient à l'écran
	var grid := GridContainer.new()
	grid.name = "StatGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)
	var voie: String = Voies.main(_save, _classe)
	var conv: Dictionary = st.get("voie_conv", {})
	for stat: String in ClassRules.STATS:
		var inv_pts: int = int(ent["invested"].get(stat, 0))
		var gain: int = int(ClassRules.STAT_GAIN[stat])
		var tier: String = ClassRules.affinity(_classe, stat, voie)
		var cost: int = ClassRules.point_cost(_classe, stat, inv_pts, voie)
		var eff: float = Voies.efficiency_for(_save, _classe, stat)
		var total: int = int(st.get("max_pv", 0)) if stat == "vita" else int(st.get(stat, 0))
		var chip_txt: String = "Affinité %s" % tier
		if not is_equal_approx(eff, 1.0):
			chip_txt += "  ·  " + _eff_txt(eff)
		grid.add_child(_stat_card(stat, "%s %s" % [STAT_ICON[stat], ClassRules.STAT_LABEL[stat]], STAT_COLOR[stat],
			chip_txt, TIER_COLOR[tier],
			"A : 1 point de capital par point (jusqu'à 40), puis 2, puis 3.\nB : 2 puis 3.   C : 3.\nRendement : ce que vaut un point investi selon la voie principale.",
			str(total), 320.0 if stat == "vita" else 140.0,
			int(base.get("vita" if stat == "vita" else stat, 0)), roundi(float(inv_pts) * eff) * gain + int(conv.get(stat, 0)), int(eq.get(stat, 0)),
			cost, unspent >= cost, inv_pts > 0, unspent >= cost, String(ClassRules.STAT_HELP[stat])))
	# Bonus PA / PM / Portée : 3 niveaux max, 4 points par niveau
	var fx_all: Dictionary = ItemRules.aggregate(member.get("equipment", {}))["fx"]
	for stat: String in ClassRules.BONUS_STATS:
		var inv_pts: int = int(ent["invested"].get(stat, 0))
		var cost: int = ClassRules.BONUS_POINT_COST
		var eq_val: int = int(fx_all.get(stat, 0))
		var base_val: int = 0 if stat == "po" else int(base.get(stat, 0))
		var total: int = base_val + inv_pts + eq_val
		if stat == "pa" or stat == "pm" or stat == "po":
			total = int(st.get(stat, 0))
		var cap: int = ClassRules.PA_CAP if stat == "pa" else (ClassRules.PM_CAP if stat == "pm" else ClassRules.PO_CAP)
		var can_plus: bool = not (unspent < cost or inv_pts >= ClassRules.BONUS_MAX_LEVELS or (stat != "po" and total >= cap))
		grid.add_child(_stat_card(stat, "%s %s" % ["\u2794" if stat == "po" else ("\u26a1" if stat == "pa" else "\u27b6"), ClassRules.BONUS_STAT_LABEL[stat]],
			Color(0.45, 0.80, 0.92), "Max %d niv." % ClassRules.BONUS_MAX_LEVELS, Color(0.55, 0.75, 0.95),
			"Chaque niveau coûte %d points de capital." % ClassRules.BONUS_POINT_COST,
			"%d / %d" % [total, cap], float(cap), base_val, inv_pts, eq_val, cost, unspent >= cost, inv_pts > 0, can_plus,
			String(ClassRules.BONUS_STAT_HELP[stat])))

	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 18)
	legend.add_child(_lbl("■ base de classe", 15, STAT_COLOR["vita"].darkened(0.45).lightened(0.2)))
	legend.add_child(_lbl("■ points investis", 15, STAT_COLOR["vita"]))
	legend.add_child(_lbl("■ objets et panoplies", 15, Color(0.55, 0.95, 0.60)))
	var mode: String = "automatique" if bool(ent.get("auto", true)) else "manuelle"
	var mode_l := _lbl("·  répartition %s : points futurs %s" % [mode, "dépensés pour vous" if bool(ent.get("auto", true)) else "à répartir par vous"], 15, C_DIM)
	legend.add_child(mode_l)
	_content.add_child(legend)
	var extras: Array[String] = []
	for sline in st.get("sets", []):
		extras.append("◈ " + String(sline))
	for l: String in ItemRules.fx_lines(st.get("fx", {})):
		extras.append("✦ " + l)
	if not extras.is_empty():
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 8)
		fl.add_theme_constant_override("v_separation", 8)
		for e in extras:
			fl.add_child(_chip(e, Color(0.65, 0.55, 0.95), 16))
		_content.add_child(fl)
	_content.add_child(_voie_stat_line(voie, conv))
	_build_stat_results(st)
	_build_stat_rules()
	if not _gultur_stats_shown:
		_gultur_stats_shown = true
		Gultur.say.call_deferred(self, "stats_resultats", Gultur.STATS_RESULTATS, null)


## Ce que valent concrètement les caractéristiques (dégâts, résistances, critique, soins…).
func _build_stat_results(st: Dictionary) -> void:
	_content.add_child(_lbl("RÉSULTATS EN COMBAT", 15, C_DIM))
	var grid := GridContainer.new()
	grid.name = "StatResults"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)
	var cols: Dictionary = {"pv": STAT_COLOR["vita"], "phys": STAT_COLOR["force"], "mag": STAT_COLOR["intelligence"],
		"crit": STAT_COLOR["agility"], "phys_res": STAT_COLOR["defense"], "mag_res": STAT_COLOR["defense"],
		"heal": STAT_COLOR["wisdom"], "init": STAT_COLOR["agility"], "anti_dodge": STAT_COLOR["wisdom"],
		"alter": STAT_COLOR["wisdom"]}
	for r: Dictionary in StatEffects.results(st):
		var col: Color = cols.get(String(r["id"]), Color(0.65, 0.55, 0.95))
		var card := PanelContainer.new()
		card.name = "Result_" + String(r["id"])
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = String(r["detail"])
		card.add_theme_stylebox_override("panel", _box(C_CARD, col.darkened(0.35), 12, 2, 8))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		card.add_child(v)
		var h := HBoxContainer.new()
		v.add_child(h)
		var t := _lbl(String(r["title"]), 17, col.lightened(0.2))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		h.add_child(t)
		var val := _lbl(String(r["value"]), 24, C_GOLD, true)
		val.name = "ResultValue"
		h.add_child(val)
		var d := _lbl(String(r["detail"]), 13, C_DIM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(60, 0)
		v.add_child(d)
		grid.add_child(card)


## Règles de calcul, tout en bas de l'onglet.
func _build_stat_rules() -> void:
	_content.add_child(_lbl("RÈGLES DE CALCUL", 15, C_DIM))
	var card := PanelContainer.new()
	card.name = "StatRules"
	card.add_theme_stylebox_override("panel", _box(C_CARD, C_BORDER, 12, 2, 12))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.add_theme_font_size_override("normal_font_size", 16)
	rt.add_theme_font_size_override("bold_font_size", 16)
	rt.add_theme_color_override("default_color", C_TXT)
	rt.text = StatEffects.rules_bbcode()
	card.add_child(rt)
	_content.add_child(card)


## Carte compacte d'une caractéristique : titre + total, jauge, détail coloré, boutons − / +.
func _stat_card(stat: String, title: String, col: Color, chip_txt: String, chip_col: Color, chip_tip: String,
		total_txt: String, cap: float, base_val: int, pts_val: int, eq_val: int, cost: int, afford: bool,
		can_minus: bool, can_plus: bool, help: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "StatCard_" + stat
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = help
	card.add_theme_stylebox_override("panel", _box(C_CARD, col.darkened(0.3), 14, 2, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var h1 := HBoxContainer.new()
	h1.add_theme_constant_override("separation", 8)
	v.add_child(h1)
	h1.add_child(_lbl(title, 22, col, true))
	var chip := _chip(chip_txt, chip_col, 13)
	chip.tooltip_text = chip_tip
	h1.add_child(chip)
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h1.add_child(sp1)
	h1.add_child(_lbl(total_txt, 30, C_GOLD, true))
	var sbar := StatBar.new()
	sbar.custom_minimum_size = Vector2(0, 13)
	sbar.col = col
	sbar.cap = cap
	sbar.base = float(base_val)
	sbar.pts = float(pts_val)
	sbar.eq = float(eq_val)
	v.add_child(sbar)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 6)
	v.add_child(h2)
	var det := RichTextLabel.new()
	det.bbcode_enabled = true
	det.fit_content = true
	det.scroll_active = false
	det.mouse_filter = Control.MOUSE_FILTER_IGNORE
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	det.add_theme_font_size_override("normal_font_size", 17)
	det.text = "[color=#%s]%d[/color] + [color=#%s]%d[/color] + [color=#8cf29a]%d[/color]" % [
		col.darkened(0.45).lightened(0.25).to_html(false), base_val, col.to_html(false), pts_val, eq_val]
	h2.add_child(det)
	var minus := _btn("\u2212", Color(0.85, 0.5, 0.4), 26, Vector2(46, 38))
	minus.name = "StatMinus_" + stat
	minus.disabled = not can_minus
	minus.pressed.connect(func() -> void:
		ProgressionManager.refund_point(_save, _classe, stat)
		_persist()
		refresh())
	h2.add_child(minus)
	var plus := _btn("+", Color(0.45, 0.80, 0.50), 26, Vector2(46, 38))
	plus.name = "StatPlus_" + stat
	plus.disabled = not can_plus
	plus.pressed.connect(func() -> void:
		ProgressionManager.invest_point(_save, _classe, stat)
		_persist()
		refresh())
	h2.add_child(plus)
	var cost_l := _lbl("×%d" % cost, 17, C_GOOD if afford else C_BAD)
	cost_l.tooltip_text = "Coût en points de capital"
	cost_l.custom_minimum_size = Vector2(30, 0)
	h2.add_child(cost_l)
	return card


# ══════════════════════════════════════════════════════════════════════════
#  Onglet TALENTS (V42 : arbre propre au héros, débloqué au niveau 15)
# ══════════════════════════════════════════════════════════════════════════

## Onglet VOIES / TALENTS : deux vues, les voies de spécialisation (par défaut) et l'arbre commun.
## Parcours moderne : quatre paliers individuels, deux choix par palier.
## Une voie différente libère les choix dépendants ; aucun point ni or dépensé.
func _choose_mastery(stage: int, choice: String) -> void:
	_mastery_msg = ProgressionManager.choose_mastery(_save, _classe, stage, choice, _mastery_read_only)
	_mastery_msg_good = _mastery_msg.is_empty()
	if _mastery_msg_good:
		_mastery_msg = "Choix enregistré pour " + Builds.display_name(_save, _classe, Builds.active_index(_save, _classe)) + "."
		_persist()
	refresh()


func _confirm_mastery_activation() -> void:
	if not _can_activate_mastery():
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "ConfirmModernMastery"
	dialog.title = "Activer les maîtrises Zimut 2.0"
	dialog.dialog_autowrap = true
	dialog.dialog_text = "Cette partie utilisera les quatre nouveaux paliers pour les six héros. Les anciennes voies, styles et bonus de classe avancée ne seront plus appliqués ; les sorts exclusifs suivent les nouvelles vocations. Les niveaux, objets, sorts appris, talents et builds restent enregistrés. Le capital est recalculé (rendu si une répartition n'est plus payable). Cette activation est définitive pour cette partie."
	dialog.ok_button_text = "Activer"
	dialog.cancel_button_text = "Conserver mes règles"
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		_activate_mastery()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(700, 330))


func _activate_mastery() -> void:
	if not _can_activate_mastery():
		return
	var before := _save.duplicate(true)
	if not ProgressionManager.activate_modern_mastery(_save, _mastery_read_only):
		return
	if _slot >= 0 and not ProgressionManager.write_save(_slot, _save):
		_save.clear()
		_save.merge(before, true)
		_mastery_msg = "Impossible d'enregistrer : les anciennes règles sont conservées."
		_mastery_msg_good = false
	else:
		_mastery_msg = "Maîtrises 2.0 activées pour cette partie. Choisis la spécialisation de chaque héros."
		_mastery_msg_good = true
		ProgressionManager.progression_changed.emit()
	_tab = "mastery"
	refresh()


func _build_mastery_return() -> void:
	var back := _btn("←  MAÎTRISE", C_BORDER, 18, Vector2(0, 42))
	back.name = "BackToMastery"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void:
		_tab = "mastery"
		refresh())
	_content.add_child(back)


func _build_mastery() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var modern := _modern_mastery()
	var supported := MasteryProgression.supports(_classe)
	var current := MasteryProgression.choices(_classe, ent)
	var unlocked := MasteryProgression.unlocked_stage(_classe, ent)
	var intro := HBoxContainer.new()
	intro.add_theme_constant_override("separation", 10)
	_content.add_child(intro)
	var info := _note("Maîtrise individuelle · choix du build actif, gratuits hors combat." if modern else "Progression 2.0 — aperçu. Cette partie utilise encore ses règles historiques.", 18)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_child(info)
	var common := _btn("TALENTS COMMUNS", C_BORDER, 17, Vector2(0, 48))
	common.name = "ModernCommonTalents"
	common.pressed.connect(func() -> void:
		_tab = "talents"
		_talent_view = "tronc"
		refresh())
	intro.add_child(common)
	var reset := _btn("RÉINITIALISER", C_BORDER, 17, Vector2(0, 48))
	reset.name = "MasteryReset"
	reset.disabled = not modern or current.is_empty() or _mastery_read_only
	reset.pressed.connect(func() -> void:
		if ProgressionManager.reset_mastery(_save, _classe, _mastery_read_only):
			_mastery_msg = "Choix réinitialisés. Équipement, sorts et talents conservés."
			_mastery_msg_good = true
			_persist()
		refresh())
	if modern:
		intro.add_child(reset)
	else:
		reset.queue_free()
		var legacy := _btn("VOIES ACTUELLES", C_BORDER, 17, Vector2(0, 48))
		legacy.name = "MasteryLegacyRules"
		legacy.pressed.connect(func() -> void:
			_tab = "talents"
			_talent_view = "voies"
			refresh())
		intro.add_child(legacy)
		if ProgressionManager.can_activate_modern_mastery(_save):
			var activate := _btn("ACTIVER LES MAÎTRISES 2.0", C_GOLD, 18, Vector2(0, 48))
			activate.name = "ActivateModernMastery"
			activate.disabled = _mastery_read_only
			activate.pressed.connect(_confirm_mastery_activation)
			_content.add_child(activate)
		else:
			_content.add_child(_note("Les règles actuelles sont conservées pour cette sauvegarde.", 16))
	if not _mastery_msg.is_empty():
		_content.add_child(_note(_mastery_msg, 17, C_GOOD if _mastery_msg_good else C_BAD))
	if _mastery_read_only:
		_content.add_child(_note("Consultation uniquement pendant le combat.", 18, C_BAD))
	if not supported:
		_content.add_child(_note("Ce héros historique ne possède pas de parcours 2.0. Ses voies et talents restent accessibles ci-dessus.", 19))
		return
	var way := String(current.get("voie", ""))
	for stage in range(MasteryProgression.LEVELS.size()):
		var panel := PanelContainer.new()
		panel.name = "MasteryStage_%d" % stage
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent := _mastery_color(stage) if stage <= unlocked else C_BORDER
		panel.add_theme_stylebox_override("panel", _box(C_CARD, accent, 12, 2, 12))
		_content.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		panel.add_child(v)
		var header := HBoxContainer.new()
		v.add_child(header)
		var stage_title := _lbl("%s · Niv. %d" % [MasteryProgression.LABELS[stage], MasteryProgression.LEVELS[stage]], 23, accent.lightened(0.3), true)
		stage_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(stage_title)
		if stage > unlocked:
			header.add_child(_chip("VERROUILLÉ", C_DIM, 15))
			continue
		var options := MasteryProgression.options(_classe, stage, way)
		if options.is_empty():
			v.add_child(_note("Choisis d'abord la voie d'Adepte.", 17))
			continue
		var choices := HBoxContainer.new()
		choices.add_theme_constant_override("separation", 12)
		v.add_child(choices)
		for option: Dictionary in options:
			var id := String(option["id"])
			var selected := String(current.get(MasteryProgression.KEYS[stage], "")) == id
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			choices.add_child(col)
			var b := _btn(("✔ " if selected else "") + String(option["label"]), accent if selected else C_BORDER, 19, Vector2(0, 52))
			b.name = "MasteryChoice_%d_%s" % [stage, id]
			b.disabled = not modern or _mastery_read_only or selected
			if selected:
				b.add_theme_stylebox_override("disabled", _box(accent.darkened(0.2), accent, 12, 3, 12))
				b.add_theme_color_override("font_disabled_color", C_TXT)
			b.clip_text = true
			b.pressed.connect(func() -> void: _choose_mastery(stage, id))
			col.add_child(b)
			col.add_child(_note(MasteryCombat.description(_classe, id), 17, C_TXT if selected else C_DIM))
			if stage == 3:
				var spells: Array = Voies.adv_def(_classe, id).get("spells", [])
				if not spells.is_empty():
					col.add_child(_note("Sorts réservés (niveau individuel requis) : " + " · ".join(spells), 15))


func _build_talents() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var level: int = int(ent.get("level", 1))
	var sw := HBoxContainer.new()
	sw.name = "TalentViewSwitch"
	sw.add_theme_constant_override("separation", 10)
	_content.add_child(sw)
	var vp: int = Voies.pending(_save, _classe)
	var tp: int = TalentTree.points(_save, _classe)
	for d: Array in [["voies", "VOIES" + ("  ✦%d" % vp if vp > 0 else ""), "VoiesView"],
			["avancee", ("🔒 " if level < Voies.ADV_LEVEL else "") + "CLASSE AVANCÉE", "AdvView"],
			["tronc", "TALENTS COMMUNS" + ("  ★%d" % tp if tp > 0 and level >= TalentTree.UNLOCK_LEVEL else ""), "TroncView"]]:
		var vid: String = String(d[0])
		var b := _btn(String(d[1]), C_GOLD if _talent_view == vid else C_BORDER, 18, Vector2(0, 44))
		b.name = String(d[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _talent_view == "tronc" else Control.SIZE_FILL
		b.custom_minimum_size.x = 150 if vid == "voies" else 230
		b.pressed.connect(func() -> void:
			_talent_view = vid
			refresh())
		sw.add_child(b)
	if _talent_view == "voies":
		_build_voies(level, sw)
	elif _talent_view == "avancee":
		_build_adv(level, sw)
	else:
		_build_talents_tree()


## Texte d'un rendement : « ×1,25 ».
func _eff_txt(eff: float) -> String:
	var t: String = ("%.2f" % eff).rstrip("0").rstrip(".").replace(".", ",")
	return "×" + t


## Ligne « Voie … : rendements et conversions » de l'onglet CARACTÉRISTIQUES.
func _voie_stat_line(voie: String, conv: Dictionary) -> Control:
	var fl := HFlowContainer.new()
	fl.name = "VoieStatLine"
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 6)
	if _modern_mastery():
		var rank := Voies.hero_mastery_label(_save, _classe)
		var b := _btn("MAÎTRISE · " + rank, C_BORDER, 16, Vector2(0, 40))
		b.pressed.connect(func() -> void:
			_tab = "mastery"
			refresh())
		fl.add_child(b)
		fl.add_child(_note("Les effets tactiques des maîtrises ne modifient pas le coût du capital.", 15))
		return fl
	if voie == "":
		var msg: String = "Règles historiques : voies dès le niveau %d." % Voies.UNLOCK_LEVEL
		if Voies.is_unlocked(_save, _classe):
			msg = "Règles historiques : choisis ta voie dans MAÎTRISE."
		var legacy := _btn(msg, C_BORDER, 15, Vector2(0, 40))
		legacy.pressed.connect(func() -> void:
			_tab = "mastery"
			refresh())
		fl.add_child(legacy)
		return fl
	var d: Dictionary = Voies.def(_classe, voie)
	var col: Color = d.get("color", C_GOLD)
	fl.add_child(_chip("%s Voie %s" % [String(d.get("icon", "")), String(d.get("name", ""))], col, 17))
	var effs: Dictionary = d.get("eff", {})
	for stx: String in ClassRules.STATS:
		if effs.has(stx):
			var e: float = float(effs[stx])
			fl.add_child(_chip("%s %s" % [ClassRules.STAT_LABEL[stx], _eff_txt(e)], C_GOOD if e > 1.0 else C_BAD, 15))
	for k: String in conv.keys():
		if int(conv[k]) != 0:
			fl.add_child(_chip("+%d %s (conversion de voie)" % [int(conv[k]), ClassRules.STAT_LABEL.get(k, k)], Color(0.85, 0.65, 1.0), 15))
	return fl


## Vue VOIES : les deux voies côte à côte, 7 rangs chacune, tout tient à l'écran.
func _build_voies(level: int, bar: HBoxContainer) -> void:
	var voies: Array = Voies.list(_classe)
	if voies.is_empty():
		_content.add_child(_lbl("Pas de voie pour cette classe.", 19, C_DIM))
		return
	var unlocked: bool = Voies.is_unlocked(_save, _classe)
	var main_v: String = Voies.main(_save, _classe)
	var free: int = Voies.points_free(_save, _classe)
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	# Bandeau (même ligne que le sélecteur VOIES / TALENTS) : points, actions
	if not unlocked:
		bar.add_child(_chip("🔒 Voies dès le niveau %d" % Voies.UNLOCK_LEVEL, C_DIM, 20))
	elif main_v == "":
		bar.add_child(_chip("Choisissez la voie principale de %s" % Loc.class_name_of(_classe), C_GOLD, 20))
	else:
		bar.add_child(_chip("✦ %d point%s de voie" % [free, "s" if free > 1 else ""], C_GOOD if free > 0 else C_DIM, 20))
	var chip_p: Control = bar.get_child(bar.get_child_count() - 1)
	chip_p.tooltip_text = "1 point de voie tous les %d niveaux dès le niveau %d. L'Apogée est réservée à la voie principale." % [Voies.POINTS_EVERY, Voies.UNLOCK_LEVEL]
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	if unlocked and main_v != "":
		var auto_on: bool = bool(ent.get("voie_auto", false))
		var ab := _btn("AUTO ✓" if auto_on else "AUTO", Color(0.45, 0.80, 0.50), 18, Vector2(120, 44))
		ab.name = "VoieAuto"
		ab.tooltip_text = "Dépense les points de voie (voie principale d'abord), aussi aux prochains niveaux. Toucher à nouveau pour arrêter."
		ab.pressed.connect(func() -> void:
			ent["voie_auto"] = not bool(ent.get("voie_auto", false))
			if bool(ent["voie_auto"]):
				Voies.auto_spend(_save, _classe)
			_persist()
			refresh())
		bar.add_child(ab)
		var rb := _btn("RÉINITIALISER", Color(0.95, 0.60, 0.40), 18, Vector2(180, 44))
		rb.name = "VoieReset"
		rb.tooltip_text = "Rend les points des voies secondaires (gratuit). La voie principale et la classe avancée sont conservées."
		rb.disabled = Voies.points_spent(_save, _classe) <= 0
		rb.pressed.connect(func() -> void:
			Voies.reset(_save, _classe)
			ent["voie_auto"] = false
			_persist()
			refresh())
		bar.add_child(rb)
	if _voie_msg != "":
		_content.add_child(_lbl(_voie_msg, 16, C_BAD))
		_voie_msg = ""
	var cols := HBoxContainer.new()
	cols.name = "VoiesColumns"
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(cols)
	for d: Dictionary in voies:
		cols.add_child(_voie_column(d, unlocked, main_v))
	if unlocked and not _gultur_voies_shown:
		_gultur_voies_shown = true
		Gultur.say.call_deferred(self, "voies", Gultur.VOIES, null)


## Vue CLASSE AVANCÉE (déc. 2026) : les deux classes avancées de la voie principale, côte à côte.
func _build_adv(level: int, bar: HBoxContainer) -> void:
	var main_v: String = Voies.main(_save, _classe)
	var free: int = Voies.points_free(_save, _classe)
	bar.add_child(_chip("✦ %d point%s de voie" % [free, "s" if free > 1 else ""], C_GOOD if free > 0 and Voies.adv(_save, _classe) != "" else C_DIM, 20))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	var shown_voie: String = main_v
	if shown_voie == "":
		var vl: Array = Voies.list(_classe)
		shown_voie = String(vl[0]["id"]) if not vl.is_empty() else ""
	var need: String = ""
	if level < Voies.ADV_LEVEL:
		need = "Classes avancées au niveau %d (encore %d niveaux), avec la Maîtrise de la voie principale (rang %d)." % [Voies.ADV_LEVEL, Voies.ADV_LEVEL - level, Voies.MASTERY_RANK]
	elif main_v == "":
		need = "Choisissez d'abord une voie principale (vue VOIES)."
	elif Voies.rank(_save, _classe, main_v) < Voies.MASTERY_RANK:
		need = "Atteignez la Maîtrise (rang %d) de la voie %s pour devenir l'une de ces classes." % [Voies.MASTERY_RANK, Voies.voie_name(_classe, main_v)]
	var info := _lbl(need if need != "" else "Chaque voie mène à deux classes avancées : 3 sorts exclusifs, 5 rangs (mêmes points de voie) et des caractéristiques encore plus marquées.", 15, C_BAD if need != "" else C_DIM)
	info.clip_text = true
	_content.add_child(info)
	if _voie_msg != "":
		_content.add_child(_lbl(_voie_msg, 16, C_BAD))
		_voie_msg = ""
	var cols := HBoxContainer.new()
	cols.name = "AdvColumns"
	cols.add_theme_constant_override("separation", 14)
	_content.add_child(cols)
	for ad: Dictionary in Voies.adv_list(_classe, shown_voie):
		cols.add_child(_adv_column(ad, level))
	if level >= Voies.ADV_LEVEL and not _gultur_adv_shown:
		_gultur_adv_shown = true
		Gultur.say.call_deferred(self, "avancee", Gultur.AVANCEE, null)


func _adv_column(ad: Dictionary, level: int) -> PanelContainer:
	var aid: String = String(ad["id"])
	var col: Color = ad.get("color", C_GOLD)
	var mine: bool = Voies.adv(_save, _classe) == aid
	var rank: int = Voies.adv_rank(_save, _classe) if mine else 0
	var card := PanelContainer.new()
	card.name = "Adv_" + aid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(C_CARD_HI if mine else C_CARD, col if mine else col.darkened(0.45), 16, 3 if mine else 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_lbl("%s %s" % [String(ad["icon"]), String(ad["name"])], 24, col.lightened(0.15), true))
	h.add_child(_lbl("%d/%d" % [rank, Voies.ADV_MAX_RANK], 17, col.lightened(0.25)))
	var sd: Dictionary = Styles.def(_classe, String(ad["style"]))
	if not sd.is_empty():
		h.add_child(_chip("%s %s" % [String(sd["icon"]), String(sd["name"])], C_GOLD.darkened(0.1), 13))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	if mine:
		h.add_child(_chip("★ CLASSE AVANCÉE", C_GOLD, 15))
	else:
		var why: String = Voies.adv_block(_save, _classe, aid)
		var cost: int = Voies.adv_change_cost(_save, _classe)
		var cb := _btn("DEVENIR " + String(ad["name"]).to_upper() + (" (%d or)" % cost if cost > 0 else ""), C_GOLD if why == "" else C_BORDER, 15, Vector2(0, 38))
		cb.name = "AdvChoose_" + aid
		cb.disabled = why != ""
		cb.tooltip_text = why if why != "" else "Devenir %s : ses 3 sorts exclusifs et ses rangs. Le premier changement est gratuit." % String(ad["name"])
		cb.pressed.connect(func() -> void:
			var err: String = ProgressionManager.choose_adv(_save, _classe, aid)
			if err != "":
				_voie_msg = err
			_persist()
			refresh())
		h.add_child(cb)
	var desc := _lbl(String(ad["desc"]), 15, C_DIM)
	desc.clip_text = true
	desc.tooltip_text = String(ad["desc"])
	v.add_child(desc)
	var effs := HFlowContainer.new()
	effs.add_theme_constant_override("h_separation", 6)
	effs.add_theme_constant_override("v_separation", 4)
	v.add_child(effs)
	var e_map: Dictionary = ad.get("eff", {})
	for stx: String in ClassRules.STATS:
		if e_map.has(stx):
			effs.add_child(_chip("%s %s +%s" % [STAT_ICON[stx], ClassRules.STAT_LABEL[stx], ("%.2f" % float(e_map[stx])).rstrip("0").replace(".", ",")], C_GOOD, 13))
	# Sorts exclusifs
	for sn: String in ad.get("spells", []):
		var row: Dictionary = {}
		for r0: Dictionary in ProgressionManager.spells_of(_classe):
			if String(r0["name"]) == sn:
				row = r0
				break
		var sl := _lbl("✦ Niv %d · %s — %s" % [int(row.get("level", 0)), sn, String(row.get("effect", ""))], 14, col.lightened(0.3) if mine else C_TXT)
		sl.clip_text = true
		sl.tooltip_text = "%s (niveau %d, %d PA)\n%s" % [sn, int(row.get("level", 0)), int(row.get("pa", 0)), String(row.get("effect", ""))]
		v.add_child(sl)
	for n: Dictionary in Voies.adv_nodes(_classe, aid):
		v.add_child(_adv_rank_row(aid, n, rank, col, mine))
	return card


func _adv_rank_row(aid: String, n: Dictionary, rank: int, col: Color, mine: bool) -> PanelContainer:
	var r: int = int(n["rank"])
	var owned: bool = mine and r <= rank
	var row := PanelContainer.new()
	row.name = "AdvRank_%s_%d" % [aid, r]
	var key: bool = r == Voies.ADV_MAX_RANK
	row.add_theme_stylebox_override("panel", _box(col.darkened(0.62) if owned else Color(0.08, 0.10, 0.16, 1.0), col if (owned or key) else C_BORDER.darkened(0.2), 10, 2 if key else 1, 4))
	row.tooltip_text = "%s\n%s" % [String(n["name"]), "\n".join(Voies.describe(n))]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	row.add_child(h)
	var badge := _lbl("Rang %d" % r, 13, C_GOLD if key else C_DIM)
	badge.custom_minimum_size = Vector2(62, 0)
	h.add_child(badge)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", -4)
	h.add_child(txt)
	txt.add_child(_lbl(String(n["name"]), 16, C_TXT if owned or (mine and r == rank + 1) else C_DIM, owned))
	var dl := _lbl(" · ".join(Voies.describe(n)), 13, col.lightened(0.35) if owned else C_DIM)
	dl.clip_text = true
	txt.add_child(dl)
	if owned:
		if r == rank:
			var lb := _btn("\u2212", Color(0.85, 0.5, 0.4), 18, Vector2(40, 34))
			lb.name = "AdvLower"
			lb.tooltip_text = "Retirer ce rang (gratuit)"
			lb.pressed.connect(func() -> void:
				Voies.adv_lower(_save, _classe)
				_persist()
				refresh())
			h.add_child(lb)
		h.add_child(_lbl("✓", 20, C_GOOD, true))
	elif mine and r == rank + 1:
		var why: String = Voies.adv_raise_block(_save, _classe)
		var b := _btn("+ %d ✦" % int(n["cost"]), C_GOLD if why == "" else C_BORDER, 15, Vector2(82, 34))
		b.name = "AdvRaise"
		b.disabled = why != ""
		b.tooltip_text = why if why != "" else "Acheter ce rang"
		b.pressed.connect(func() -> void:
			if Voies.adv_raise(_save, _classe):
				_persist()
			refresh())
		h.add_child(b)
	else:
		h.add_child(_lbl("%d ✦" % int(n["cost"]), 14, C_DIM))
	return row


func _voie_column(d: Dictionary, unlocked: bool, main_v: String) -> PanelContainer:
	var vid: String = String(d["id"])
	var col: Color = d.get("color", C_GOLD)
	var is_main: bool = main_v == vid
	var rank: int = Voies.rank(_save, _classe, vid)
	var card := PanelContainer.new()
	card.name = "Voie_" + vid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(C_CARD_HI if is_main else C_CARD, col if is_main else col.darkened(0.45), 16, 3 if is_main else 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	# En-tête : nom, rang, statut / bouton de choix
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_lbl("%s %s" % [String(d.get("icon", "")), String(d["name"])], 24, col.lightened(0.15), true))
	var max_r: int = Voies.max_rank_for(_save, _classe, vid)
	h.add_child(_lbl("%d/%d" % [rank, max_r if main_v != "" else Voies.MAX_RANK], 17, col.lightened(0.25)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	if is_main:
		h.add_child(_chip("★ PRINCIPALE", C_GOLD, 15))
	elif unlocked:
		var cost: int = Voies.change_cost(_save, _classe)
		var why: String = Voies.choose_block(_save, _classe, vid)
		var label: String = "CHOISIR" if main_v == "" else ("PRINCIPALE" + (" (%d or)" % cost if cost > 0 else " (gratuit)"))
		var cb := _btn(label, C_GOLD if why == "" else C_BORDER, 16, Vector2(0, 38))
		cb.name = "VoieChoose_" + vid
		cb.disabled = why != ""
		cb.tooltip_text = why if why != "" else "En faire la voie principale : change les affinités et rendements des caractéristiques. Le premier changement est gratuit."
		cb.pressed.connect(func() -> void:
			var err: String = ProgressionManager.choose_voie(_save, _classe, vid)
			if err != "":
				_voie_msg = err
			_persist()
			refresh())
		h.add_child(cb)
	var st_names := PackedStringArray()
	for st: Dictionary in Styles.list(_classe):
		if (st["voies"] as Array).has(vid):
			st_names.append(String(st["name"]))
	var desc := _lbl(("Styles : " + " · ".join(st_names) + "  —  " if not st_names.is_empty() else "") + String(d.get("desc", "")), 15, C_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # déc. 2026 : texte entier (pas d'infobulle au doigt)
	desc.tooltip_text = String(d.get("desc", "")) + ("\nStyles conseillés : " + ", ".join(st_names) if not st_names.is_empty() else "")
	v.add_child(desc)
	# Rendements des caractéristiques de la voie
	var effs := HFlowContainer.new()
	effs.add_theme_constant_override("h_separation", 6)
	effs.add_theme_constant_override("v_separation", 4)
	v.add_child(effs)
	var e_map: Dictionary = d.get("eff", {})
	for stx: String in ClassRules.STATS:
		if e_map.has(stx):
			var e: float = float(e_map[stx])
			effs.add_child(_chip("%s %s %s" % [STAT_ICON[stx], ClassRules.STAT_LABEL[stx], _eff_txt(e)], C_GOOD if e > 1.0 else C_BAD, 13))
	# Les 7 rangs
	for n: Dictionary in Voies.nodes(_classe, vid):
		v.add_child(_voie_rank_row(vid, n, rank, max_r, col, unlocked and main_v != ""))
	return card


func _voie_rank_row(vid: String, n: Dictionary, rank: int, max_r: int, col: Color, can_buy: bool) -> PanelContainer:
	var r: int = int(n["rank"])
	var owned: bool = r <= rank
	var is_next: bool = r == rank + 1
	var locked_apex: bool = r > max_r
	var row := PanelContainer.new()
	row.name = "VoieRank_%s_%d" % [vid, r]
	var key: bool = r == Voies.MASTERY_RANK or r == Voies.MAX_RANK
	var bg: Color = col.darkened(0.62) if owned else Color(0.08, 0.10, 0.16, 1.0)
	row.add_theme_stylebox_override("panel", _box(bg, col if (owned or key) else C_BORDER.darkened(0.2), 10, 2 if key else 1, 4))
	row.tooltip_text = "%s — %s\n%s" % [Voies.rank_title(r), String(n["name"]), "\n".join(Voies.describe(n))]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	row.add_child(h)
	var badge := _lbl(Voies.rank_title(r), 13, C_GOLD if key else C_DIM)
	badge.custom_minimum_size = Vector2(70, 0)
	h.add_child(badge)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", -4)
	h.add_child(txt)
	var nm := _lbl(String(n["name"]), 16, C_TXT if (owned or is_next) else C_DIM, owned)
	nm.clip_text = true
	txt.add_child(nm)
	var dl := _lbl(" · ".join(Voies.describe(n)), 13, col.lightened(0.35) if owned else C_DIM)
	dl.clip_text = true
	txt.add_child(dl)
	if owned:
		if r == rank:
			var lb := _btn("\u2212", Color(0.85, 0.5, 0.4), 18, Vector2(40, 34))
			lb.name = "VoieLower_" + vid
			lb.tooltip_text = "Retirer ce rang (gratuit)"
			lb.pressed.connect(func() -> void:
				Voies.lower(_save, _classe, vid)
				_persist()
				refresh())
			h.add_child(lb)
		h.add_child(_lbl("✓", 20, C_GOOD, true))
	elif locked_apex:
		var ll := _lbl("🔒", 16, C_DIM)
		ll.tooltip_text = "L'Apogée est réservée à la voie principale."
		h.add_child(ll)
	elif is_next and can_buy:
		var why: String = Voies.raise_block(_save, _classe, vid)
		var b := _btn("+ %d ✦" % int(n["cost"]), C_GOLD if why == "" else C_BORDER, 15, Vector2(82, 34))
		b.name = "VoieRaise_" + vid
		b.disabled = why != ""
		b.tooltip_text = why if why != "" else "Acheter ce rang"
		b.pressed.connect(func() -> void:
			if Voies.raise(_save, _classe, vid):
				_persist()
			refresh())
		h.add_child(b)
	else:
		h.add_child(_lbl("%d ✦" % int(n["cost"]), 14, C_DIM))
	return row


func _build_talents_tree() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var level: int = int(ent.get("level", 1))
	# Verrouillé avant le niveau 15
	if level < TalentTree.UNLOCK_LEVEL:
		var lock := PanelContainer.new()
		lock.add_theme_stylebox_override("panel", _box(C_CARD, C_BORDER, 14, 2, 20))
		_content.add_child(lock)
		var lb := VBoxContainer.new()
		lb.add_theme_constant_override("separation", 10)
		lock.add_child(lb)
		lb.add_child(_lbl("🔒  ARBRE DE TALENTS VERROUILLÉ", 26, C_DIM, true))
		lb.add_child(_lbl("L'arbre de talents de %s se débloque au niveau %d.\nContinuez à faire progresser ce héros !" % [_classe, TalentTree.UNLOCK_LEVEL], 19, C_DIM))
		return
	var pts: int = TalentTree.points(_save, _classe)
	var unlocked_n: int = TalentTree.unlocked_count(_save, _classe)
	# Bandeau points de pouvoir
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	_content.add_child(bar)
	bar.add_child(_chip("★ %d point%s de pouvoir" % [pts, "s" if pts > 1 else ""], C_GOOD if pts > 0 else C_DIM, 22))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(_lbl("%d / %d talents  ·  1 point tous les %d niveaux dès le niveau %d" % [unlocked_n, TalentTree.LIST.size(), TalentTree.POWER_PER_LEVEL, TalentTree.UNLOCK_LEVEL], 16, C_DIM))
	var tree := TalentTreeView.new()
	tree.name = "TalentTreeView"
	tree.custom_minimum_size = Vector2(0, 330)
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.clip_contents = true
	tree.setup(_save, _classe, _talent_sel)
	tree.node_selected.connect(func(id: String) -> void:
		_talent_sel = id
		refresh())
	_content.add_child(tree)
	_content.add_child(_talent_detail(pts))


## Bandeau de détail du talent sélectionné + bouton « Débloquer ».
func _talent_detail(pts: int) -> Control:
	var card := PanelContainer.new()
	card.name = "TalentDetail"
	card.custom_minimum_size = Vector2(0, 76)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	if _talent_sel == "" or TalentTree.talent_info(_talent_sel).is_empty():
		card.add_theme_stylebox_override("panel", _box(C_CARD, C_BORDER, 14, 2, 12))
		var hint := _lbl("Touchez un fruit de l'arbre pour voir son effet. Un talent se débloque une fois celui qui le précède acquis.", 18, C_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hint)
		return card
	var info: Dictionary = TalentTree.talent_info(_talent_sel)
	var col: Color = TalentTree.BRANCHES[String(info["branch"])]["color"]
	card.add_theme_stylebox_override("panel", _box(C_CARD, col, 14, 3, 12))
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 2)
	row.add_child(txt)
	txt.add_child(_lbl("%s   ★ %d" % [String(info["name"]), int(info["cost"])], 22, col.lightened(0.3), true))
	var dl := _lbl(String(info["desc"]), 18, C_TXT)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.add_child(dl)
	var why: String = TalentTree.unlock_block(_save, _classe, _talent_sel)
	var unlocked: bool = TalentTree.is_unlocked(_save, _classe, _talent_sel)
	var status := _lbl("✓ Débloqué" if unlocked else ("Prêt à débloquer" if why == "" else why), 16, C_GOOD if (unlocked or why == "") else C_DIM)
	txt.add_child(status)
	if not unlocked:
		var b := _btn("DÉBLOQUER", C_GOLD if why == "" else C_BORDER, 22, Vector2(220, 60))
		b.name = "TalentUnlock"
		b.disabled = why != ""
		b.pressed.connect(func() -> void:
			if TalentTree.spend_point(_save, _classe, _talent_sel):
				_persist()
				refresh())
		row.add_child(b)
	return card


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet SORTS
# ═══════════════════════════════════════════════════════════════════════════

func _build_spells() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var char_level: int = int(ent["level"])
	var free_pts: int = ProgressionManager.spell_points_free(_save, _classe)
	var total_pts: int = ProgressionManager.spell_points_total(char_level)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	_content.add_child(info)
	var points := _chip("✦ Points de sort %d / %d" % [free_pts, total_pts], Color(0.65, 0.55, 0.95) if free_pts > 0 else C_DIM, 22)
	points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points.tooltip_text = "%d points par niveau ; +%d %% par rang, maximum %d. Le rang n → n+1 coûte n points." % [ClassRules.SPELL_POINTS_PER_LEVEL, roundi(ProgressionManager.SPELL_LEVEL_BONUS_PCT), ProgressionManager.SPELL_LEVEL_MAX]
	info.add_child(points)
	var auto_b := _btn("RÉPARTITION AUTO", Color(0.40, 0.75, 0.45), 18, Vector2(210, 48))
	auto_b.tooltip_text = "Monte automatiquement les sorts de dégâts et de soin du build actif ; les points gagnés plus tard seront aussi répartis."
	auto_b.pressed.connect(func() -> void:
		ProgressionManager.auto_spells(_save, _classe)
		_persist()
		refresh())
	info.add_child(auto_b)
	var rst := _btn("RÉINITIALISER", Color(0.85, 0.55, 0.35), 18, Vector2(190, 48))
	rst.disabled = ProgressionManager.spell_points_spent(_save, _classe) == 0
	rst.pressed.connect(func() -> void:
		ProgressionManager.reset_spells(_save, _classe)
		_persist()
		refresh())
	info.add_child(rst)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 12)
	_content.add_child(act_row)
	var act_b := _btn("⚔ CHOISIR LES SORTS ACTIFS  %d/%d" % [Builds.active_spell_count(_save, _classe), Builds.MAX_ACTIVE_SPELLS], Color(0.95, 0.50, 0.40), 18, Vector2(0, 48))
	act_b.tooltip_text = "Choisis les %d sorts emportés en combat (un jeu de sorts par build)." % Builds.MAX_ACTIVE_SPELLS
	act_b.pressed.connect(func() -> void: _open_spell_picker())
	act_row.add_child(act_b)
	var n_unl: int = Builds.unlocked_spell_names(_save, _classe).size()
	var act_hint := _lbl(("Tu as %d sorts mais seulement %d places : les ✔ ACTIF partent au combat." % [n_unl, Builds.MAX_ACTIVE_SPELLS]) if n_unl > Builds.MAX_ACTIVE_SPELLS
		else ("Tu as %d sorts pour %d places : les ✔ ACTIF partent au combat." % [n_unl, Builds.MAX_ACTIVE_SPELLS]), 16, C_DIM)
	act_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(act_hint)
	var filters := HBoxContainer.new()
	filters.name = "SpellFilters"
	filters.add_theme_constant_override("separation", 8)
	_content.add_child(filters)
	for pair: Array in [["all", "TOUS"], ["unlocked", "DÉBLOQUÉS"], ["active", "ÉQUIPÉS"]]:
		var key := String(pair[0])
		var filter := _btn(String(pair[1]), C_GOLD if _spell_filter == key else C_BORDER, 17, Vector2(0, 40))
		filter.name = "SpellFilter_" + key
		filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filter.pressed.connect(func() -> void:
			_spell_filter = key
			refresh())
		filters.add_child(filter)
	if not _modern_mastery():
		_content.add_child(_playstyle_bar(func() -> void: refresh()))
	_content.add_child(_passives_bar())
	var rep_l := _lbl("Répartition %s — %s" % [
		"automatique" if bool(ent.get("spell_auto", false)) else "manuelle",
		"les points de sort gagnés plus tard sont dépensés pour vous" if bool(ent.get("spell_auto", false)) else "améliorez vous-même vos sorts (ou RÉPARTITION AUTO)"], 16, C_DIM)
	rep_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(rep_l)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)
	var spells: Array = ProgressionManager.spells_of(_classe).duplicate()
	spells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) < int(b["level"]))
	var active_names := Builds.active_spells(_save, _classe)
	var visible_count := 0
	for s: Dictionary in spells:
		var sn := String(s["name"])
		if _spell_filter == "unlocked" and (int(s["level"]) > char_level or not Voies.spell_allowed(_save, _classe, sn)):
			continue
		if _spell_filter == "active" and not active_names.has(sn):
			continue
		_spell_card(grid, s, char_level, free_pts)
		visible_count += 1
	if visible_count == 0:
		_content.add_child(_note("Aucun sort dans cette sélection.", 19))


## Barre des styles de jeu (déc. 2026) : profil du jeu de sorts actif et un bouton par style de la
## classe, qui remplit les sorts actifs du build avec un jeu adapté à ce style (Styles.suggest).
func _playstyle_bar(on_apply: Callable, compact: bool = false) -> Control:
	var box := VBoxContainer.new()
	box.name = "StyleBar"
	box.add_theme_constant_override("separation", 6)
	var rows: Array = ProgressionManager.spells_of(_classe)
	var active: Array = Builds.active_spells(_save, _classe)
	var ent_s: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var cur: String = String(ent_s.get("play_style", ""))
	if Styles.def(_classe, cur).is_empty():
		cur = Styles.closest(_classe, active, rows)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	h.add_child(_lbl("Styles de jeu :", 18, C_GOLD, true))
	for st: Dictionary in Styles.list(_classe):
		var sid: String = String(st["id"])
		var b := _btn("%s %s" % [String(st["icon"]), String(st["name"])], C_GOLD if sid == cur else C_BORDER, 17, Vector2(0, 44))
		b.name = "Style_" + sid
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vnames := PackedStringArray()
		for vid: String in st["voies"]:
			vnames.append(Voies.voie_name(_classe, vid))
		b.tooltip_text = "%s\nVoies conseillées : %s\nToucher : choisit pour ce build 10 sorts adaptés à ce style (modifiable ensuite)." % [String(st["desc"]), " ou ".join(vnames)]
		b.pressed.connect(func() -> void:
			Builds.set_active_spells(_save, _classe, Styles.suggest(_classe, sid, Builds.unlocked_spell_names(_save, _classe), rows, Builds.MAX_ACTIVE_SPELLS))
			ProgressionManager.roster_entry(_save, _classe)["play_style"] = sid
			_persist()
			on_apply.call())
		h.add_child(b)
	if not compact:
		var prof: Dictionary = Styles.profile(_classe, active, rows)
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 6)
		fl.add_theme_constant_override("v_separation", 4)
		box.add_child(fl)
		var cur_def: Dictionary = Styles.def(_classe, cur)
		fl.add_child(_lbl("Ce build : %s" % (String(cur_def.get("name", "—")) if not cur_def.is_empty() else "—"), 15, C_DIM))
		for tg: String in Styles.TAGS:
			if int(prof.get(tg, 0)) > 0:
				fl.add_child(_chip("%s %s %d" % [Styles.TAG_ICON[tg], Styles.TAG_LABEL[tg], int(prof[tg])], Styles.TAG_COLOR[tg], 13))
	# Déc. 2026 : bonus de style (build cohérent = assez de sorts du style choisi)
	var coh: Dictionary = Styles.coherence(_save, _classe)
	if not coh.is_empty():
		var txt: String
		if bool(coh["active"]):
			txt = "Build cohérent ★ : %s — %s" % [String(coh["name"]), Styles.bonus_text(coh["bonus"])]
		else:
			txt = "Bonus de style : %d/%d sorts « %s » (%s)" % [int(coh["core"]), int(coh["needed"]), String(coh["name"]), Styles.bonus_text(coh["bonus"])]
		var cl := _lbl(txt, 15, C_GOOD if bool(coh["active"]) else C_DIM)
		cl.name = "StyleBonus"
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(cl)
	return box


func _spell_card(parent: Control, s: Dictionary, char_level: int, free_pts: int) -> void:
	var sname: String = String(s["name"])
	var slvl: int = ProgressionManager.spell_level(_save, _classe, sname)
	var adv_owner: String = Voies.spell_owner(_classe, sname)
	var locked: bool = int(s["level"]) > char_level or not Voies.spell_allowed(_save, _classe, sname)
	var pv: Dictionary = ProgressionManager.spell_preview(_classe, sname, slvl)
	var nxt: Dictionary = ProgressionManager.spell_preview(_classe, sname, mini(slvl + 1, ProgressionManager.SPELL_LEVEL_MAX))
	var kind: String = String(pv.get("kind", "attack"))
	if String(pv.get("type", "")) == "Debuff":
		kind = "debuff"
	var col: Color = KIND_COLOR.get(kind, KIND_COLOR["attack"])
	if locked:
		col = Color(0.4, 0.43, 0.5)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(C_CARD if not locked else Color(0.09, 0.10, 0.14), col.darkened(0.2), 14, 2, 14))
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	# Ligne 1 : nom + pastilles PA / PM / Portée
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var ico_tex: Texture2D = SpellIcons.texture_for(sname)
	if ico_tex != null:
		var ico := TextureRect.new()
		ico.texture = ico_tex
		ico.custom_minimum_size = Vector2(60, 60)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.tooltip_text = sname
		if locked:
			ico.modulate = Color(0.5, 0.5, 0.56)
		h.add_child(ico)
	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name_box)
	# Déc. 2026 : textes qui passent à la ligne → une carte ne force plus la largeur de la grille
	var name_l := _lbl(sname, 24, C_TXT if not locked else C_DIM, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.add_child(name_l)
	var sub: String = String(pv.get("type", ""))
	if String(pv.get("aoe", "")) == "zone":
		sub += "  ·  zone %d" % int(pv["zone"])
	elif String(pv.get("aoe", "")) == "team":
		sub += "  ·  toute l'équipe"
	elif String(pv.get("aoe", "")) == "adjacent_enemies":
		sub += "  ·  ennemis adjacents"
	if bool(pv.get("los", false)):
		sub += "  ·  ligne de vue"
	if not locked and Builds.active_spells(_save, _classe).has(sname):
		sub = "✔ ACTIF  ·  " + sub
	var sub_l := _lbl(sub, 15, col.lightened(0.35))
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.add_child(sub_l)
	var tg_row := HFlowContainer.new()
	tg_row.add_theme_constant_override("h_separation", 6)
	tg_row.add_theme_constant_override("v_separation", 4)
	if adv_owner != "":
		tg_row.add_child(_chip("★ %s" % Voies.adv_def(_classe, adv_owner).get("name", ""), C_GOLD if not locked else C_DIM, 13))
	for tg: String in Styles.tags_of_row(_classe, s):
		tg_row.add_child(_chip("%s %s" % [Styles.TAG_ICON[tg], Styles.TAG_LABEL[tg]], Styles.TAG_COLOR[tg] if not locked else C_DIM, 13))
	name_box.add_child(tg_row)
	h.add_child(_orb(str(int(pv.get("pa", 1))), "PA", Color(0.16, 0.50, 0.95), 44.0))
	if int(pv.get("pm", 0)) > 0:
		h.add_child(_orb(str(int(pv["pm"])), "PM", Color(0.14, 0.64, 0.32), 44.0))
	# Déc. 2026 : portée AU NIVEAU du sort (paliers de portée inclus)
	var rng_v: int = int(pv.get("range_level", pv.get("range", 1)))
	var rng_txt: String = "Soi" if String(pv.get("target", "")) == "self" else (str(rng_v) if rng_v < 99 else "∞")
	# Portée minimale (zone morte) : la pastille affiche « 2-8 » plutôt que la seule portée maximale.
	if int(pv.get("min_range", 1)) > 1 and String(pv.get("target", "")) != "self":
		rng_txt = "%d-%s" % [int(pv["min_range"]), rng_txt]
	h.add_child(_orb(rng_txt, "Portée", Color(0.86, 0.66, 0.16), 44.0))

	# Description
	var desc := _lbl(String(pv.get("desc", "")), 17, C_TXT if not locked else C_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 44)
	v.add_child(desc)

	if locked:
		v.add_child(_chip("🔒 Débloqué au niveau %d" % int(s["level"]), Color(0.6, 0.62, 0.7), 18))
		return

	# Valeur actuelle -> prochain niveau
	if int(pv.get("base_value", 0)) > 0:
		var txt: String = "%s : %d" % [pv["label"], int(pv["value"])]
		var maxed: bool = slvl >= ProgressionManager.SPELL_LEVEL_MAX
		if not maxed:
			txt += "   →   %d au niveau %d" % [int(nxt["value"]), slvl + 1]
		var vl: Label = _lbl(txt, 19, C_GOOD)
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(vl)
	elif not (pv.get("pct_effect", {}) as Dictionary).is_empty():
		# Effet en % : valeur réelle à ce niveau → au suivant (la description ci-dessus donne la valeur de base)
		var pe: Dictionary = pv["pct_effect"]
		var sgn: String = "-" if String(pe["label"]).begins_with("Affaiblissement") else "+"
		var etxt: String = "%s : %s %%" % [pe["label"], _fmt_pct(float(pe["value"]), sgn)]
		if slvl < ProgressionManager.SPELL_LEVEL_MAX:
			etxt += "   →   %s %% au niveau %d" % [_fmt_pct(float(pe["next"]), sgn), slvl + 1]
		var el: Label = _lbl(etxt, 19, C_GOOD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(el)
	elif slvl > 1:
		var pl: Label = _lbl("Puissance : +%d %% par rapport au niveau 1" % roundi((float(pv["mult"]) - 1.0) * 100.0), 19, C_GOOD)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(pl)

	# Paliers (déc. 2026) : seulement ce que le niveau apporte VRAIMENT à ce sort (durée, portée, zone,
	# critique, lancers), puis le prochain palier utile.
	var gains: Array = pv.get("gains", [])
	var ntxt: String = String(pv.get("next_gain", ""))
	if not gains.is_empty() or ntxt != "":
		var gtxt: String = ("Bonus de niveau : " + ", ".join(gains)) if not gains.is_empty() else ""
		if ntxt != "":
			gtxt += ("  ·  " if gtxt != "" else "") + "Prochain palier — " + ntxt
		# autowrap : sans lui cette ligne élargissait toute la grille et la fiche débordait de l'écran
		var bl: Label = _lbl(gtxt, 17, C_GOOD)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(bl)

	# 10 crans de niveau
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	v.add_child(pips)
	for i: int in range(ProgressionManager.SPELL_LEVEL_MAX):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(26, 12)
		pip.color = col if i < slvl else Color(0.18, 0.2, 0.28)
		pips.add_child(pip)
	var lvl_l := _lbl("  Niv %d / %d" % [slvl, ProgressionManager.SPELL_LEVEL_MAX], 18, C_GOLD if slvl > 1 else C_TXT)
	pips.add_child(lvl_l)

	# Coût + bouton
	var cost: Dictionary = ProgressionManager.spell_upgrade_cost(_save, _classe, sname)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	if cost.is_empty():
		var mx := _chip("★ NIVEAU MAXIMUM", C_GOLD, 18)
		foot.add_child(mx)
		return
	var need: int = int(cost["points"])
	var ok_pts: bool = free_pts >= need
	foot.add_child(_chip("✦ %d point%s" % [need, "s" if need > 1 else ""], C_GOOD if ok_pts else C_BAD, 18))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	if slvl > 1:
		var dn := _btn("−", Color(0.85, 0.55, 0.35), 22, Vector2(56, 48))
		dn.tooltip_text = "Retirer un niveau (points rendus)"
		dn.pressed.connect(func() -> void:
			ProgressionManager.downgrade_spell(_save, _classe, sname)
			_persist()
			refresh())
		foot.add_child(dn)
	var up := _btn("AMÉLIORER", Color(0.45, 0.80, 0.50), 20, Vector2(190, 48))
	up.disabled = not ok_pts
	if not ok_pts:
		up.tooltip_text = "Il manque des points de sort"
	up.pressed.connect(func() -> void:
		var err: String = ProgressionManager.upgrade_spell(_save, _classe, sname)
		if err == "":
			_persist()
		refresh())
	foot.add_child(up)


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet ÉQUIPEMENT
# ═══════════════════════════════════════════════════════════════════════════

func _gear_governor_line() -> String:
	var conq: Dictionary = _save.get("conquest", {})
	var id: String = ConquestSystem.hero_city(conq, _classe)
	if id != "" and (conq.get("owned", []) as Array).has(id):
		return "♞ Gouverneur de %s : son équipement donne +%d défense et +%d or par victoire à la ville." % [
			ProgressionManager.conquest_city_name(id),
			ConquestSystem.governor_gear_defense(_save, _classe), ConquestSystem.governor_gear_gold(_save, _classe)]
	return ""


## Three compact rows flank the preview. All ten slots are reachable without
## a vertical swipe at the reference Android landscape layout.
const RING_LAYOUT := {
	"arme": Vector2(0,0), "bouclier": Vector2(1,0),
	"casque": Vector2(0,1), "armure": Vector2(1,1), "gants": Vector2(0.5,2),
	"cape": Vector2(2,0), "bottes": Vector2(3,0),
	"collier": Vector2(2,1), "bague": Vector2(3,1), "boucle_oreille": Vector2(2.5,2)
}
const RING_TILE := 74.0
const GEAR_STAGE_SIZE := Vector2(568, 324)


## Emplacement « Pierre » vide : cercle pointillé et « + ».
class EmptySocket extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.40
		for i: int in range(16):
			var a0: float = float(i) * TAU / 16.0
			draw_arc(c, r, a0, a0 + TAU / 32.0, 4, Color(0.50, 0.56, 0.70), 3.0, true)
		draw_line(c + Vector2(-r * 0.38, 0), c + Vector2(r * 0.38, 0), Color(0.50, 0.56, 0.70), 3.0, true)
		draw_line(c + Vector2(0, -r * 0.38), c + Vector2(0, r * 0.38), Color(0.50, 0.56, 0.70), 3.0, true)


const EQUIPMENT_LOOK = preload("res://scripts/EquipmentLook.gd")
const EQUIPMENT_PREVIEW = preload("res://scripts/HeroEquipmentPreview.gd")
var _gear_preview_enabled := true


func _build_gear() -> void:
	if _stone_pick >= 0:
		_build_stone_picker(_stone_pick)
		return
	if _gear_pick != "":
		_build_gear_picker(_gear_pick)
		return
	if _gear_detail != "":
		_build_gear_detail(_gear_detail)
		return
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, _classe)
	var agg: Dictionary = ItemRules.aggregate(eq)
	var notes: PackedStringArray = []
	for line: String in agg["sets"]:
		notes.append("◈ " + line)
	var gov: String = _gear_governor_line()
	if gov != "":
		notes.append(gov)
	elif not _team_classes().has(_classe):
		notes.append("Ce héros n'est pas dans l'équipe : son équipement est conservé et compte s'il devient gouverneur.")
	# les deux boutons côte à côte : plus de hauteur pour l'équipement
	var brow := HBoxContainer.new()
	brow.name = "GearButtons"
	brow.add_theme_constant_override("separation", 10)
	_content.add_child(brow)
	var bb: Button = _gear_best_button()
	bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(bb)
	var sb: Button = _gear_shards_button()
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.custom_minimum_size.y = 50
	bb.custom_minimum_size.y = 50
	brow.add_child(sb)
	if HeroUnlock.ACTIVE_CLASSES.has(_classe):
		var preview_btn := Button.new()
		preview_btn.text = "Portrait" if _gear_preview_enabled else "Aperçu 3D"
		preview_btn.custom_minimum_size = Vector2(136, 50)
		preview_btn.add_theme_font_size_override("font_size", 18)
		preview_btn.pressed.connect(func() -> void:
			_gear_preview_enabled = not _gear_preview_enabled
			refresh())
		brow.add_child(preview_btn)
	if _gear_msg != "":
		var ml := _lbl(_gear_msg, 18, C_GOOD if _gear_msg_good else C_BAD)
		ml.name = "GearMsg"
		ml.clip_text = true
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.tooltip_text = _gear_msg
		_content.add_child(ml)
	if not _gultur_gear_shown:
		_gultur_gear_shown = true
		Gultur.say.call_deferred(self, "equip_detail", Gultur.EQUIP_DETAIL, null)
	var doll := HBoxContainer.new()
	doll.name = "Paperdoll"
	doll.add_theme_constant_override("separation", 18)
	doll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(doll)
	doll.add_child(_gear_ring(eq))
	doll.add_child(_gear_info(agg, notes))


## Le héros au centre, entouré des 10 tuiles d'équipement (bordure = rareté).
func _gear_ring(eq: Dictionary) -> Control:
	var accent: Color = GameManager.COLORS.get(_classe, C_GOLD)
	var ring := Control.new()
	ring.name = "GearRing"
	ring.custom_minimum_size = GEAR_STAGE_SIZE
	ring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ring.size_flags_stretch_ratio = 1.94
	var stage := Panel.new()
	stage.add_theme_stylebox_override("panel", _box(Color("#242d39"), accent.darkened(0.15), 24, 2, 0))
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(stage)
	var hero := TextureRect.new()
	hero.name = "DollHero"
	hero.texture = Portraits.hero(_classe, false, _save)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.clip_contents = true
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(hero)
	if _gear_preview_enabled and HeroUnlock.ACTIVE_CLASSES.has(_classe):
		hero.hide()
		var preview := EQUIPMENT_PREVIEW.new()
		preview.name = "EquipmentPreview"
		preview.clip_contents = true
		ring.add_child(preview)
		preview.setup(_classe, eq)

	for slot: String in RING_LAYOUT:
		var t: Control = _gear_tile(slot, eq)
		t.name = "GearCell_" + slot
		ring.add_child(t)
	ring.resized.connect(_layout_gear.bind(ring))
	_layout_gear(ring)
	return ring


func _layout_gear(ring: Control) -> void:
	var area := ring.size.max(GEAR_STAGE_SIZE)
	var inset := 8.0
	var pitch := clampf(floorf(area.x * 0.14), 90.0, 112.0)
	var row := (area.y - 2.0 * inset) / 3.0
	var edge := inset + 2.0 * pitch
	for child_name in ["DollHero", "EquipmentPreview"]:
		var model := ring.get_node_or_null(child_name) as Control
		if model != null:
			model.position = Vector2(edge, inset)
			model.size = Vector2(area.x - 2.0 * edge, area.y - 2.0 * inset)
	for slot: String in RING_LAYOUT:
		var cell := ring.get_node("GearCell_" + slot) as Control
		var grid: Vector2 = RING_LAYOUT[slot]
		var start := inset if grid.x < 2.0 else area.x - edge
		cell.position = Vector2(start + (fmod(grid.x,2.0)+0.5)*pitch, inset+(grid.y+0.5)*row).floor() - cell.size * 0.5


## Tuile d'un emplacement : icône de la catégorie, bordure de rareté, badge ▲ si mieux dispo, nom dessous.
func _gear_tile(slot: String, eq: Dictionary) -> Control:
	var it: Dictionary = eq.get(slot, {})
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(RING_TILE + 12.0, RING_TILE + 26.0)
	holder.clip_contents = true
	holder.size = holder.custom_minimum_size
	var edge: Color = ItemRules.rarity_color(it) if not it.is_empty() else C_BORDER
	var frame := Panel.new()
	frame.position = Vector2(6, 0)
	frame.size = Vector2(RING_TILE, RING_TILE)
	frame.add_theme_stylebox_override("panel", _box(Color(0.24, 0.36, 0.20) if not it.is_empty() else Color(0.10, 0.13, 0.20), edge, 14, 5 if not it.is_empty() else 2, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	var tile: TextureRect = GearUi.tile(slot, RING_TILE - 16.0)
	tile.position = Vector2(14, 8)
	tile.size = Vector2(RING_TILE - 16.0, RING_TILE - 16.0)
	if it.is_empty():
		tile.modulate = Color(1, 1, 1, 0.4)
	holder.add_child(tile)
	var opt: Dictionary = _gear_options(slot)
	var badge_txt: String = ""
	var badge_col: Color = C_GOOD
	if int(opt["rec"]) > 0:
		badge_txt = "▲%d" % int(opt["rec"])
	elif int(opt["other"]) > 0:
		badge_txt = "+%d" % int(opt["other"])
		badge_col = C_DIM
	if badge_txt != "":
		var bl := _lbl(badge_txt, 15, badge_col, true)
		bl.name = "GearAvail_" + slot
		bl.position = Vector2(RING_TILE - 22.0, 2)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bl)
	var caption := "Boucle" if slot == "boucle_oreille" else GearUi.slot_label(slot)
	var cap := _lbl(caption, 15, edge.lightened(0.38) if not it.is_empty() else C_DIM)
	cap.name = "GearCaption_" + slot
	cap.clip_text = true
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.position = Vector2(0, RING_TILE + 2)
	cap.size = Vector2(holder.size.x, 23)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cap)
	var b := Button.new()
	b.name = "GearPick_" + slot
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2.ZERO
	b.size = holder.size
	b.tooltip_text = ItemRules.describe(it) if not it.is_empty() else "%s (vide)" % GearUi.slot_label(slot)
	b.pressed.connect(func() -> void:
		# Objet porté : on consulte d'abord ses caractéristiques ; emplacement vide : on choisit directement.
		_tab = "gear"
		if it.is_empty():
			_gear_pick = slot
		else:
			_gear_detail = slot
		_gear_msg = ""
		_gear_msg_good = false
		refresh())
	holder.add_child(b)
	return holder


## Keep the stone controls and summary visible even when a late-game loadout
## has many effects. All details remain available through an explicit button.
func _gear_info(agg: Dictionary, notes: PackedStringArray) -> Control:
	var box := VBoxContainer.new()
	box.name = "GearInfo"
	box.custom_minimum_size.x = 280.0
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_lbl("BONUS DE L'ÉQUIPEMENT", 14, C_DIM))
	var lines: PackedStringArray = []
	for k: String in ItemRules.STAT_KEYS:
		var v: int = int(agg["stats"].get(k, 0))
		if v != 0:
			lines.append("%s %+d" % [String(ClassRules.STAT_LABEL.get(k, k)), v])
	var all_lines: PackedStringArray = lines.duplicate()
	for f: String in ItemRules.fx_lines(agg["fx"]):
		all_lines.append("✦ " + f)
	all_lines.append_array(notes)
	# Two lines maximum in the overview, not an unbounded column.
	var summary: PackedStringArray = lines.slice(0, 3)
	var bonus := _lbl(" · ".join(summary) if not summary.is_empty() else "Aucun bonus", 18, C_GOOD if not lines.is_empty() else C_DIM)
	bonus.name = "DollBonus"
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bonus.max_lines_visible = 2
	bonus.custom_minimum_size = Vector2(0, 42)
	bonus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(bonus)
	if not all_lines.is_empty():
		var detail := _btn("Tous les bonus et effets", C_BORDER, 16, Vector2(0, 38))
		detail.name = "GearAllBonuses"
		detail.pressed.connect(func() -> void: _show_gear_bonuses(all_lines))
		box.add_child(detail)
	box.add_child(_lbl("PIERRES ÉLÉMENTAIRES", 14, C_DIM))
	var stones := VBoxContainer.new()
	stones.name = "StoneSockets"
	stones.add_theme_constant_override("separation", 6)
	box.add_child(stones)
	var slots: Array[String] = Stones.slots_of(_save, _classe)
	for i: int in range(slots.size()):
		stones.add_child(_stone_socket(i, slots[i]))
	box.add_child(_lbl("CONSOMMABLE", 14, C_DIM))
	box.add_child(_consumable_socket())
	return box


## Pop-up « Tous les bonus et effets » — lisible et facile à fermer : fond assombri cliquable,
## grand titre, une ligne par bonus (vert = caractéristiques, or = effets, gris = notes) et un
## grand bouton FERMER. Échap ferme aussi.
func _show_gear_bonuses(lines: PackedStringArray) -> void:
	var overlay := ColorRect.new()
	overlay.name = "BonusOverlay"
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(func(ev: InputEvent) -> void:
		var click: bool = ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed
		var esc: bool = ev is InputEventKey and (ev as InputEventKey).pressed \
			and (ev as InputEventKey).keycode == KEY_ESCAPE
		if click or esc:
			overlay.queue_free())
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _box(C_CARD, C_GOLD, 18, 3, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := _lbl("Bonus et effets de l'équipement", 26, C_GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := _lbl("%s — %d ligne(s)" % [_classe if _classe != "" else "—", lines.size()], 16, C_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var list := ScrollContainer.new()
	list.custom_minimum_size = Vector2(580, clampf(52.0 * float(lines.size()) + 16.0, 160.0, 430.0))
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(list)
	box.add_child(list)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(rows)
	for l: String in lines:
		var col: Color = C_GOLD if l.begins_with("✦") else (C_TXT if l.begins_with("◈") else C_GOOD)
		var row := _lbl(l, 22, col)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(row)
	var close := _btn("FERMER", C_BORDER, 24, Vector2(0, 64))
	close.name = "BonusClose"
	close.pressed.connect(func() -> void: overlay.queue_free())
	box.add_child(close)


func _stone_socket(index: int, biome: String) -> Control:
	var card := PanelContainer.new()
	card.name = "StoneSocket_%d" % index
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: Color = Stones.info(biome).get("color", C_BORDER) if biome != "" else C_BORDER
	card.add_theme_stylebox_override("panel", _box(C_CARD, col, 14, 3 if biome != "" else 2, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var icon: Control
	if biome != "":
		var g := StonesScript.GemIcon.new()
		g.col = col
		g.found = true
		g.lv = Stones.level(_save, biome)
		icon = g
	else:
		icon = EmptySocket.new()
	icon.custom_minimum_size = Vector2(46, 46)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	mid.add_child(_lbl("PIERRE %d" % (index + 1), 12, C_DIM))
	if biome == "":
		mid.add_child(_lbl("— vide —", 16, C_DIM))
	else:
		var lv: int = Stones.level(_save, biome)
		var nm := _lbl(Stones.stone_name(biome), 15, col.lightened(0.25))
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(nm)
		mid.add_child(_lbl("★".repeat(lv) + "☆".repeat(Stones.MAX_LEVEL - lv), 13, C_GOLD))
	var btn := Button.new()
	btn.name = "StonePick_%d" % index
	btn.tooltip_text = ", ".join(Stones.bonus_lines(biome, Stones.level(_save, biome))) if biome != "" else "Choisir une pierre"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(func() -> void:
		_stone_pick = index
		_gear_msg = ""
		refresh())
	card.add_child(btn)
	return card


func _conso_icon(cid: String, px: float) -> Control:
	if not CONSO_ART.has(cid):
		var empty := _lbl("＋" if cid.is_empty() else "?", 24, C_DIM)
		empty.custom_minimum_size = Vector2(px, px)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return empty
	var art := TextureRect.new()
	art.name = "ConsumableArt"
	art.texture = CONSO_ART[cid]
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(px, px)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


## Emplacement partagé avec la fenêtre Équipe. Toute la case ouvre le sélecteur.
func _consumable_socket() -> Control:
	var card := PanelContainer.new()
	card.name = "ConsoSocket"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cid: String = ProgressionManager.hero_consumable(_save, _classe)
	var cdef: Dictionary = ProgressionManager.CONSUMABLES.get(cid, {}) if cid != "" else {}
	var col: Color = Color(0.85, 0.62, 0.25) if not cdef.is_empty() else C_BORDER
	card.add_theme_stylebox_override("panel", _box(C_CARD, col, 14, 3 if not cdef.is_empty() else 2, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	row.add_child(_conso_icon(cid, 46))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	mid.add_child(_lbl("CHOISIR" if cdef.is_empty() else "OBJET ÉQUIPÉ", 12, C_DIM))
	if cdef.is_empty():
		mid.add_child(_lbl("— vide —", 16, C_DIM))
	else:
		var nm := _lbl("%s ×%d" % [String(cdef["label"]), ProgressionManager.consumable_qty(_save, cid)],
			15, col.lightened(0.25))
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(nm)
	var btn := Button.new()
	btn.name = "ConsoPick"
	btn.tooltip_text = "%s — l'effet se lance et se débite à chaque combat" % String(cdef.get("desc", "Choisir un consommable"))
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(func() -> void: _show_conso_picker())
	card.add_child(btn)
	return card


## Choix du consommable (même liste que la fenêtre Équipe) : modale maison, fond assombri
## cliquable, un bouton par flacon possédé plus « Retirer » et un grand FERMER.
func _show_conso_picker() -> void:
	if _classe == "":
		return
	var old: Control = find_child("ConsoOverlay", true, false) as Control
	if old != null:
		old.queue_free()
	var overlay := ColorRect.new()
	overlay.name = "ConsoOverlay"
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(func(ev: InputEvent) -> void:
		var click: bool = ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed
		var esc: bool = ev is InputEventKey and (ev as InputEventKey).pressed \
			and (ev as InputEventKey).keycode == KEY_ESCAPE
		if click or esc:
			overlay.queue_free())
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _box(C_CARD, Color(0.85, 0.62, 0.25), 18, 3, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := _lbl("Consommables — %s" % _classe, 26, C_GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := _lbl("L'effet se lance et se débite automatiquement à chaque combat (×1).", 16, C_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var list := ScrollContainer.new()
	list.custom_minimum_size = Vector2(580, 300)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(list)
	box.add_child(list)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(rows)
	for id: String in ProgressionManager.CONSUMABLES:
		var qty: int = ProgressionManager.consumable_qty(_save, id)
		if qty <= 0:
			continue
		var def: Dictionary = ProgressionManager.CONSUMABLES[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		row.add_child(_conso_icon(id, 46))
		var lbl := _lbl("%s ×%d\n%s" % [String(def["label"]), qty, String(def["desc"])], 19, C_TXT)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var take := _btn("Équiper", C_GOLD, 16, Vector2(150, 48))
		take.pressed.connect(func() -> void:
			ProgressionManager.equip_consumable(_save, _classe, id)
			_persist()
			overlay.queue_free()
			refresh())
		row.add_child(take)
	if ProgressionManager.consumables(_save).is_empty():
		var none := _lbl("Réserve vide — les monstres en laissent parfois tomber (6 % par combat).", 18, C_DIM)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(none)
	if ProgressionManager.hero_consumable(_save, _classe) != "":
		var off := _btn("Retirer le flacon de %s" % _classe, C_BORDER, 17, Vector2(0, 52))
		off.pressed.connect(func() -> void:
			ProgressionManager.equip_consumable(_save, _classe, "")
			_persist()
			overlay.queue_free()
			refresh())
		box.add_child(off)
	var close := _btn("FERMER", C_BORDER, 24, Vector2(0, 64))
	close.name = "ConsoClose"
	close.pressed.connect(func() -> void: overlay.queue_free())
	box.add_child(close)


## Ouvre la Forge (par-dessus la fiche) : sur l'Atelier d'éclats, ou sur l'objet porté `slot` pour le fortifier.
func _open_forge(slot: String = "") -> void:
	var ui: CanvasLayer = (load("res://scripts/ForgeUI.gd") as GDScript).new()
	ui.layer = 20
	add_child(ui)
	ui.closed.connect(func() -> void:
		ui.queue_free()
		refresh())
	ui.open(_save, _slot, 0)
	if slot != "":
		ui.call("show_item", _classe, slot)
	else:
		ui.call("show_atelier")


## Stock d'éclats de caractéristique + raccourci vers l'Atelier d'éclats.
func _gear_shards_button() -> Button:
	var n: int = Shards.stat_total(_save)
	var b := _btn("❖  ÉCLATS : %d  ·  ATELIER" % n, Color(0.72, 0.60, 1.0), 19, Vector2(0, 50))
	b.name = "GearShards"
	b.tooltip_text = "Éclats de caractéristique pour fortifier l'équipement. Touche pour ouvrir l'Atelier d'éclats (fabriquer, fusionner, briser)."
	b.pressed.connect(func() -> void: _open_forge())
	return b


## Bouton « ÉQUIPER LE MEILLEUR » : équipe ce héros avec les meilleurs objets libres de l'inventaire
## (niveau requis et règle arme 2 mains / bouclier respectés).
func _gear_best_button() -> Button:
	var n: int = _gear_total_rec()
	var b := _btn("★  ÉQUIPER LE MEILLEUR" + ("  (%d)" % n if n > 0 else ""), C_GOOD if n > 0 else C_BORDER, 21, Vector2(0, 56))
	b.name = "GearBest"
	b.tooltip_text = "Équipe %s avec les meilleurs objets de l'inventaire (niveau requis respecté)." % _classe
	b.pressed.connect(func() -> void:
		var changes: int = ProgressionManager.auto_equip_hero(_save, _classe)
		if changes > 0:
			_persist()
			_gear_msg = "%d objet%s équipé%s." % [changes, "s" if changes > 1 else "", "s" if changes > 1 else ""]
			_gear_msg_good = true
		else:
			_gear_msg = "Rien de mieux à équiper pour %s." % _classe
			_gear_msg_good = false
		refresh())
	return b


## Fiche détaillée de l'objet porté dans un emplacement : caractéristiques, effets, fortification, panoplie.
func _build_gear_detail(slot: String) -> void:
	var cur: Dictionary = ProgressionManager.hero_equipment(_save, _classe).get(slot, {})
	if cur.is_empty():
		_gear_detail = ""
		_build_gear_picker(slot)
		return
	var back := _btn("←  RETOUR À L'ÉQUIPEMENT", C_BORDER, 19, Vector2(0, 48))
	back.name = "GearDetailBack"
	back.pressed.connect(func() -> void:
		_gear_detail = ""
		refresh())
	_content.add_child(back)
	var edge: Color = ItemRules.rarity_color(cur)
	var card := PanelContainer.new()
	card.name = "GearDetail"
	card.add_theme_stylebox_override("panel", _box(C_CARD, edge, 16, 4, 16))
	_content.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var icon: TextureRect = GearUi.tile(slot, 84.0)
	icon.custom_minimum_size = Vector2(84, 84)
	head.add_child(icon)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var nm := _lbl(ItemRules.display_name(cur), 28, edge.lightened(0.3), true)
	nm.name = "GearDetailName"
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(nm)
	titles.add_child(_lbl("%s · %s · niveau %d" % [GearUi.slot_label(slot), ItemRules.rarity_label(cur), int(cur.get("level", 1))], 18, C_DIM))
	var type_txt: String = String(cur.get("type", ""))
	if type_txt != "":
		titles.add_child(_lbl(type_txt, 16, C_DIM))
	v.add_child(HSeparator.new())
	var stat_rows := VBoxContainer.new()
	stat_rows.name = "GearDetailStats"
	stat_rows.add_theme_constant_override("separation", 4)
	v.add_child(stat_rows)
	var any: bool = false
	for k: String in ItemRules.STAT_KEYS:
		var val: int = int(cur.get(k, 0))
		if val == 0:
			continue
		any = true
		var row := HBoxContainer.new()
		var l := _lbl(String(ClassRules.STAT_LABEL.get(k, k)), 22, C_TXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_lbl("%+d" % val, 24, C_GOOD if val > 0 else C_BAD, true))
		stat_rows.add_child(row)
	if not any:
		stat_rows.add_child(_lbl("Aucune caractéristique de base.", 18, C_DIM))
	var fort_lines: Array[String] = Shards.fort_lines(cur)
	if not fort_lines.is_empty():
		v.add_child(_lbl("FORTIFICATIONS", 14, C_DIM))
		var fbox := VBoxContainer.new()
		fbox.name = "GearDetailFort"
		fbox.add_theme_constant_override("separation", 2)
		v.add_child(fbox)
		for fl_txt: String in fort_lines:
			var fl := _lbl("❖ " + fl_txt, 19, Color(0.78, 0.68, 1.0))
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fbox.add_child(fl)
	for f: String in ItemRules.fx_lines(ItemRules.parse_effect(String(cur.get("effect", "")))):
		var el := _lbl("✦ " + f, 19, C_TXT)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(el)
	GearUi.set_details(v, cur, ProgressionManager.hero_equipment(_save, _classe))
	if _gear_msg != "":
		_content.add_child(_lbl(_gear_msg, 18, C_BAD))
	var fortify := _btn("❖  FORTIFIER  (éclats : %d)" % Shards.stat_total(_save), Color(0.72, 0.60, 1.0), 20, Vector2(0, 52))
	fortify.name = "GearDetailFortify"
	fortify.pressed.connect(func() -> void: _open_forge(slot))
	_content.add_child(fortify)
	var change := _btn("CHANGER  (%d disponible%s)" % [_slot_free_count(slot), "s" if _slot_free_count(slot) > 1 else ""], C_GOLD, 20, Vector2(0, 56))
	change.name = "GearDetailChange"
	change.pressed.connect(func() -> void:
		_gear_detail = ""
		_gear_pick = slot
		_gear_msg = ""
		refresh())
	_content.add_child(change)
	var rm := _btn("RETIRER", C_BAD, 19, Vector2(0, 48))
	rm.name = "GearDetailRemove"
	rm.pressed.connect(func() -> void:
		_gear_msg = ProgressionManager.unequip_hero_item(_save, _classe, slot)
		_gear_msg_good = false
		_persist()
		_gear_detail = ""
		refresh())
	_content.add_child(rm)


func _slot_free_count(slot: String) -> int:
	var n: int = 0
	for it: Variant in _save.get("inventory", []):
		if it is Dictionary and GearUi.slot_of(it) == slot:
			n += 1
	return n


## Objets libres de l'inventaire pour un emplacement : "rec" = conseillés (niveau
## suffisant et plus puissants que le porté), "other" = les autres.
func _gear_options(slot: String) -> Dictionary:
	var level: int = ProgressionManager.member_level(_save, _classe)
	var cur: Dictionary = ProgressionManager.hero_equipment(_save, _classe).get(slot, {})
	var cur_power: int = ItemRules.power(cur) if not cur.is_empty() else 0
	var rec: int = 0
	var other: int = 0
	for it: Variant in _save.get("inventory", []):
		if it is Dictionary and GearUi.slot_of(it) == slot:
			if int(it.get("level", 1)) <= level and ItemRules.power(it) > cur_power:
				rec += 1
			else:
				other += 1
	return {"rec": rec, "other": other}


func _gear_total_rec() -> int:
	var n: int = 0
	for slot: String in GearUi.SLOT_ORDER:
		n += int(_gear_options(slot)["rec"])
	return n


## Choix d'une Pierre pour un emplacement : toutes les Pierres retrouvées, avec leur porteur actuel.
func _build_stone_picker(socket: int) -> void:
	var back := _btn("←  RETOUR À L'ÉQUIPEMENT", C_BORDER, 19, Vector2(0, 48))
	back.pressed.connect(func() -> void:
		_stone_pick = -1
		refresh())
	_content.add_child(back)
	_content.add_child(_lbl("Pierre %d de %s" % [socket + 1, _classe], 24, C_GOLD, true))
	if _gear_msg != "":
		_content.add_child(_lbl(_gear_msg, 18, C_BAD))
	var cur: String = Stones.slots_of(_save, _classe)[socket]
	if cur != "":
		var r := _btn("RETIRER  %s" % Stones.stone_name(cur), C_BAD, 17, Vector2(0, 44))
		r.name = "StoneRemove"
		r.pressed.connect(func() -> void:
			Stones.unequip(_save, cur)
			_persist()
			_stone_pick = -1
			refresh())
		_content.add_child(r)
	var any: bool = false
	for biome: String in Stones.ORDER:
		if not Stones.has(_save, biome):
			continue
		any = true
		var lv: int = Stones.level(_save, biome)
		var col: Color = Stones.info(biome).get("color", C_GOLD)
		var owner: String = Stones.owner_of(_save, biome)
		var b := Button.new()
		b.name = "StoneChoice_" + biome
		b.custom_minimum_size = Vector2(0, 84)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tag: String = ""
		if owner == _classe:
			tag = "   (déjà portée)"
		elif owner != "":
			tag = "   (portée par %s : sera reprise)" % owner
		b.text = "%s   %s%s\n%s" % [Stones.stone_name(biome), "★".repeat(lv) + "☆".repeat(Stones.MAX_LEVEL - lv), tag,
			", ".join(Stones.bonus_lines(biome, lv))]
		b.add_theme_font_size_override("font_size", 19)
		for st_name in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st_name, col.lightened(0.3))
		var sbx: StyleBoxFlat = _box(C_CARD, col.darkened(0.2), 12, 2, 12)
		sbx.content_margin_left = 84
		b.add_theme_stylebox_override("normal", sbx)
		b.add_theme_stylebox_override("hover", _box(C_CARD_HI, col, 12, 3, 12))
		b.add_theme_stylebox_override("pressed", sbx)
		var gem := StonesScript.GemIcon.new()
		gem.col = col
		gem.found = true
		gem.lv = lv
		gem.custom_minimum_size = Vector2(60, 60)
		gem.position = Vector2(12, 12)
		gem.size = Vector2(60, 60)
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(gem)
		b.pressed.connect(func() -> void:
			var err: String = Stones.assign(_save, biome, _classe, socket)
			if err != "":
				_gear_msg = err
			else:
				_gear_msg = ""
				_stone_pick = -1
				_persist()
			refresh())
		_content.add_child(b)
	if not any:
		var e := _lbl("Aucune Pierre retrouvée pour l'instant : vaincre le boss d'une Nation (Tactique, sanctuaire en Aventure ou siège en Conquête).", 19, C_DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(e)


## Liste des objets libres de l'inventaire compatibles avec un emplacement.
func _build_gear_picker(slot: String) -> void:
	var back := _btn("←  RETOUR À L'ÉQUIPEMENT", C_BORDER, 19, Vector2(0, 48))
	back.pressed.connect(func() -> void:
		_gear_pick = ""
		refresh())
	_content.add_child(back)
	_content.add_child(_lbl("Choisir : %s" % GearUi.slot_label(slot), 24, C_GOLD, true))
	if _gear_msg != "":
		_content.add_child(_lbl(_gear_msg, 18, C_BAD))
	var level: int = ProgressionManager.member_level(_save, _classe)
	var cur: Dictionary = ProgressionManager.hero_equipment(_save, _classe).get(slot, {})
	if not cur.is_empty():
		var rm := _btn("RETIRER  %s" % ItemRules.display_name(cur), C_BAD, 17, Vector2(0, 44))
		rm.name = "GearRemove_" + slot
		rm.pressed.connect(func() -> void:
			_gear_msg = ProgressionManager.unequip_hero_item(_save, _classe, slot)
			_persist()
			_gear_pick = ""
			refresh())
		_content.add_child(rm)
	var cur_power: int = ItemRules.power(cur) if not cur.is_empty() else 0
	var rows: Array = []
	var inv: Array = _save.get("inventory", [])
	for i: int in range(inv.size()):
		if GearUi.slot_of(inv[i]) == slot:
			rows.append({"i": i, "it": inv[i]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: bool = int(a["it"].get("level", 1)) <= level and ItemRules.power(a["it"]) > cur_power
		var rb: bool = int(b["it"].get("level", 1)) <= level and ItemRules.power(b["it"]) > cur_power
		if ra != rb:
			return ra
		return ItemRules.power(a["it"]) > ItemRules.power(b["it"]))
	if rows.is_empty():
		var e := _lbl("Aucun objet libre de ce type dans l'inventaire.", 19, C_DIM)
		_content.add_child(e)
		return
	var last_sec: String = ""
	for row: Dictionary in rows:
		var it: Dictionary = row["it"]
		var too_low: bool = int(it.get("level", 1)) > level
		var delta: int = ItemRules.power(it) - cur_power
		var sec: String = "rec" if (not too_low and delta > 0) else "other"
		if sec != last_sec:
			last_sec = sec
			_content.add_child(_lbl("▲ CONSEILLÉS" if sec == "rec" else "AUTRES OBJETS", 17, C_GOOD if sec == "rec" else C_DIM, true))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 84)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n%s" % [GearUi.item_text(it).split("\n")[0], ("Niveau %d requis" % int(it.get("level", 1))) if too_low else GearUi.item_text(it).split("\n")[1]]
		b.add_theme_font_size_override("font_size", 19)
		var col: Color = ItemRules.rarity_color(it).lightened(0.3)
		for st_name in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st_name, C_BAD if too_low else col)
		var sbx: StyleBoxFlat = _box(C_CARD, ItemRules.rarity_color(it).darkened(0.2), 12, 2, 10)
		sbx.content_margin_right = 130
		b.add_theme_stylebox_override("normal", sbx)
		b.add_theme_stylebox_override("hover", _box(C_CARD_HI, ItemRules.rarity_color(it), 12, 3, 10))
		b.add_theme_stylebox_override("pressed", sbx)
		var dl := _lbl(("%+d" % delta) if not too_low else "—", 24, C_GOOD if delta > 0 else (C_BAD if delta < 0 else C_DIM), true)
		dl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		dl.offset_left = -100
		dl.offset_right = -14
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_child(dl)
		var idx: int = int(row["i"])
		b.pressed.connect(func() -> void:
			var err: String = ProgressionManager.equip_hero_item(_save, _classe, idx)
			if err != "":
				_gear_msg = err
			else:
				_gear_msg = ""
				_gear_pick = ""
				_persist()
			refresh())
		var choice := HBoxContainer.new()
		choice.add_theme_constant_override("separation", 10)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(b)
		var compare := _btn("COMPARER", Color("#50749b"), 17, Vector2(148, 54))
		compare.name = "CompareGear_" + str(idx)
		compare.pressed.connect(GearUi.inspect.bind(_root, _save, it, slot, _classe))
		choice.add_child(compare)
		_content.add_child(choice)


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet BUILDS (V42) — 3 builds par personnage : équipement + sorts + talents
# ═══════════════════════════════════════════════════════════════════════════

func _build_builds() -> void:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var level: int = int(ent.get("level", 1))
	var ai: int = Builds.active_index(_save, _classe)
	# Bandeau : build actif + bouton créer
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	_content.add_child(bar)
	var active_txt: String = "Équipement libre"
	if ai >= 0:
		active_txt = "⭐ %s" % Builds.display_name(_save, _classe, ai)
	bar.add_child(_chip("Build actif : %s" % active_txt, C_GOLD if ai >= 0 else C_DIM, 20))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var n_builds: int = Builds.build_count(_save, _classe)
	if n_builds < Builds.MAX_BUILDS:
		var mk := _btn("+ NOUVEAU BUILD", Color(0.45, 0.80, 0.50), 19, Vector2(210, 48))
		mk.tooltip_text = "Crée un build vide (équipement, sorts et talents à définir)"
		mk.pressed.connect(func() -> void:
			var idx: int = Builds.create_build(_save, _classe)
			if idx >= 0:
				_persist()
			refresh())
		bar.add_child(mk)
	_content.add_child(_note("%d build%s — chaque build regroupe un équipement complet, %d sorts actifs maximum et son propre arbre de talents. Les niveaux de sorts restent ceux du héros." % [
		n_builds, "s" if n_builds > 1 else "", Builds.MAX_ACTIVE_SPELLS]))
	# Liste des builds + état libre
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_content.add_child(list)
	# Carte « équipement libre » (index -1)
	list.add_child(_build_slot_card(-1, ai == -1, level))
	for i: int in range(n_builds):
		list.add_child(_build_slot_card(i, ai == i, level))


func _build_slot_card(index: int, is_active: bool, level: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edge: Color = C_GOLD if is_active else C_BORDER
	card.add_theme_stylebox_override("panel", _box(C_CARD_HI if is_active else C_CARD, edge, 14, 3 if is_active else 2, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	# Ligne 1 : nom + badge actif + boutons
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var name: String = Builds.display_name(_save, _classe, index)
	if index >= 0:
		h.add_child(_lbl(name, 22, C_GOLD if is_active else C_TXT, true))
	else:
		h.add_child(_lbl("✦ %s" % name, 22, C_TXT, true))
	if is_active:
		h.add_child(_chip("ACTIF", C_GOOD, 16))
	# Déc. 2026 : style de jeu et voie du build (le build actif suit l'état du héros)
	var ent_b: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	var bd: Dictionary = Builds.build_at(_save, _classe, index) if index >= 0 else {}
	var b_style: String = String(ent_b.get("play_style", "")) if (is_active or index < 0) else String(bd.get("play_style", ""))
	var b_voie: String = Voies.main(_save, _classe) if (is_active or index < 0) else String((bd.get("voie", {}) as Dictionary).get("main", ""))
	var sdef: Dictionary = Styles.def(_classe, b_style)
	if not _modern_mastery() and not sdef.is_empty():
		h.add_child(_chip("%s %s" % [String(sdef["icon"]), String(sdef["name"])], C_GOLD, 15))
	if _modern_mastery():
		var model := ent_b.duplicate(true)
		model["build_index"] = index
		b_voie = String(MasteryProgression.choices(_classe, model).get("voie", ""))
	if b_voie != "":
		var vdef: Dictionary = Voies.def(_classe, b_voie)
		h.add_child(_chip("%s Voie %s" % [String(vdef.get("icon", "")), String(vdef.get("name", ""))], vdef.get("color", C_DIM), 15))
	var b_adv: String = Voies.adv(_save, _classe) if (is_active or index < 0) else String((bd.get("voie", {}) as Dictionary).get("adv", ""))
	if _modern_mastery():
		var model := ent_b.duplicate(true)
		model["build_index"] = index
		b_adv = String(MasteryProgression.choices(_classe, model).get("vocation", ""))
	if b_adv != "":
		var adef: Dictionary = Voies.adv_def(_classe, b_adv)
		h.add_child(_chip("%s %s" % [String(adef.get("icon", "")), String(adef.get("name", ""))], adef.get("color", C_GOLD), 15))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	# Boutons d'action
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	h.add_child(btns)
	if index >= 0:
		var ren := _btn("✎", C_BORDER, 18, Vector2(48, 44))
		ren.tooltip_text = "Renommer ce build"
		ren.pressed.connect(func() -> void: _prompt_rename(index))
		btns.add_child(ren)
	if not is_active:
		var act := _btn("ACTIVER", Color(0.45, 0.80, 0.50), 17, Vector2(140, 44))
		act.pressed.connect(func() -> void:
			Builds.activate(_save, _classe, index, Builds.active_index(_save, _classe))
			_persist()
			refresh())
		btns.add_child(act)
	else:
		var des := _btn("DÉSACTIVER", Color(0.85, 0.55, 0.35), 17, Vector2(150, 44))
		des.tooltip_text = "Quitte le build actif (l'équipement reste en place)"
		des.pressed.connect(func() -> void:
			Builds.deactivate(_save, _classe)
			_persist()
			refresh())
		btns.add_child(des)
	if index >= 0:
		var del := _btn("✕", C_BAD, 18, Vector2(48, 44))
		del.tooltip_text = "Supprimer ce build"
		del.pressed.connect(func() -> void:
			Builds.delete_build(_save, _classe, index)
			_persist()
			refresh())
		btns.add_child(del)
	# Ligne 2 : résumé du contenu
	if index < 0:
		var eq: Dictionary = ProgressionManager.hero_equipment(_save, _classe)
		var spells: Array = Builds.active_spells(_save, _classe)
		var tpts: int = TalentTree.points(_save, _classe)
		var tn: int = TalentTree.unlocked_count(_save, _classe)
		v.add_child(_note("%d objet%s · %d/%d sorts · %d talent%s (%d pts)" % [
			Builds.build_gear_count(eq), "s" if Builds.build_gear_count(eq) > 1 else "",
			spells.size(), Builds.MAX_ACTIVE_SPELLS,
			tn, "s" if tn > 1 else "", tpts]))
		var free_b := _btn("⚔ SORTS ACTIFS", Color(0.95, 0.50, 0.40), 16, Vector2(190, 42))
		free_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		free_b.pressed.connect(func() -> void: _open_spell_picker())
		v.add_child(free_b)
		return card
	var b: Dictionary = Builds.build_at(_save, _classe, index)
	var eq2: Dictionary = b.get("equipment", {})
	var spells2: Array = b.get("spells", [])
	var tal2: Dictionary = b.get("talents", {"unlocked": {}, "points": 0})
	v.add_child(_note("%d objet%s · %d/%d sorts · %d talent%s (%d pts)" % [
		Builds.build_gear_count(eq2), "s" if Builds.build_gear_count(eq2) > 1 else "",
		spells2.size(), Builds.MAX_ACTIVE_SPELLS,
		Builds.build_talent_count(tal2), "s" if Builds.build_talent_count(tal2) > 1 else "", int(tal2.get("points", 0))]))
	# Ligne 3 : édition (équipement / sorts / talents) — uniquement build actif
	if is_active:
		var edit := HBoxContainer.new()
		edit.add_theme_constant_override("separation", 8)
		v.add_child(edit)
		var e1 := _btn("🛡 ÉQUIPEMENT", Color(0.55, 0.65, 0.95), 16, Vector2(190, 42))
		e1.pressed.connect(func() -> void:
			_tab = "gear"
			_gear_pick = ""
			_gear_msg = ""
			refresh())
		edit.add_child(e1)
		var e2 := _btn("⚔ SORTS ACTIFS", Color(0.95, 0.50, 0.40), 16, Vector2(190, 42))
		e2.pressed.connect(func() -> void: _open_spell_picker())
		edit.add_child(e2)
		var e3 := _btn("★ TALENTS", Color(0.85, 0.45, 0.95), 16, Vector2(170, 42))
		e3.pressed.connect(func() -> void:
			_tab = "mastery" if _modern_mastery() else "talents"
			refresh())
		edit.add_child(e3)
		if level >= TalentTree.UNLOCK_LEVEL:
			var save := _btn("💾 ENREGISTRER DANS CE BUILD", Color(0.45, 0.80, 0.50), 16, Vector2(300, 42))
			save.tooltip_text = "Copie l'équipement, les sorts actifs et les talents actuels DANS ce build"
			save.pressed.connect(func() -> void:
				Builds.set_build_equipment(_save, _classe, index, ProgressionManager.hero_equipment(_save, _classe))
				Builds.set_active_spells_in_build(_save, _classe, index, Builds.active_spells(_save, _classe))
				Builds.set_build_talents(_save, _classe, index, _roster_talents())
				_persist()
				refresh())
			edit.add_child(save)
	return card


## Boîte de dialogue de renommage (simple : ligne éditable + OK).
func _prompt_rename(index: int) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Renommer le build"
	dlg.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
	var le := LineEdit.new()
	le.text = Builds.display_name(_save, _classe, index)
	le.custom_minimum_size = Vector2(420, 0)
	le.select_all()
	dlg.add_child(le)
	dlg.confirmed.connect(func() -> void:
		Builds.rename_build(_save, _classe, index, le.text)
		_persist()
		refresh())
	add_child(dlg)
	dlg.popup_centered()
	le.grab_focus()


## Talents actuels du roster (référence persistée).
func _roster_talents() -> Dictionary:
	var ent: Dictionary = ProgressionManager.roster_entry(_save, _classe)
	if not ent.has("talents"):
		ent["talents"] = {"unlocked": {}, "points": TalentTree.power_for_level(int(ent.get("level", 1)))}
	return ent["talents"]


## ── Sélecteur de sorts actifs (popup) ──

# ═══════════════════════════════════════════════════════════════════════════
#  Passifs (déc. 2026) : 3 emplacements ouverts aux niveaux 10, 15 et 20
# ═══════════════════════════════════════════════════════════════════════════

func _passives_bar() -> Control:
	var box := VBoxContainer.new()
	box.name = "PassivesBar"
	box.add_theme_constant_override("separation", 6)
	var lvl: int = ProgressionManager.member_level(_save, _classe)
	var open: int = Passives.slots_for_level(lvl)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	var t := _lbl("Passifs :", 19, C_GOLD)
	head.add_child(t)
	var hint := _lbl("se déclenchent tout seuls en combat selon la situation." if open > 0
		else "1er emplacement au niveau %d du héros." % Passives.SLOT_LEVELS[0], 15, C_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hint)
	if open > 0:
		var adv := _btn("CONSEILLÉS", Color(0.70, 0.55, 0.95), 16, Vector2(150, 40))
		adv.name = "PassivesAdvice"
		adv.tooltip_text = "Remplit les emplacements avec les passifs conseillés pour le style du build."
		adv.pressed.connect(func() -> void:
			Passives.apply_suggestion(_save, _classe)
			_persist()
			refresh())
		head.add_child(adv)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var cur: Array[String] = Passives.slots(_save, _classe)
	for i: int in Passives.MAX_SLOTS:
		var b: Button
		if i >= open:
			b = _btn("🔒  niveau %d" % Passives.SLOT_LEVELS[i], Color(0.40, 0.40, 0.48), 16, Vector2(0, 52))
			b.disabled = true
		elif cur[i] == "":
			b = _btn("＋  choisir un passif", Color(0.55, 0.60, 0.70), 16, Vector2(0, 52))
		else:
			var inf: Dictionary = Passives.info(cur[i])
			var cat: Dictionary = Passives.CATEGORIES.get(String(inf["cat"]), {})
			b = _btn("%s  %s" % [String(inf["icon"]), String(inf["name"])], cat.get("color", C_GOLD), 17, Vector2(0, 52))
			b.tooltip_text = String(inf["desc"])
		b.name = "PassiveSlot_%d" % i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		var slot: int = i
		b.pressed.connect(func() -> void: _open_passive_picker(slot))
		row.add_child(b)
	# Rappel de l'effet des passifs choisis (le doigt n'ouvre pas les infobulles)
	for id: String in Passives.equipped(_save, _classe):
		var inf2: Dictionary = Passives.info(id)
		var dl := _lbl("%s %s : %s" % [String(inf2["icon"]), String(inf2["name"]), String(inf2["desc"])], 15, C_TXT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(dl)
	return box


func _open_passive_picker(slot: int) -> void:
	var dlg := Window.new()
	dlg.name = "PassivePicker"
	dlg.title = "Passif — %s" % _classe
	dlg.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
	dlg.size = Vector2i(980, 720)
	dlg.borderless = true
	var close_fn := func() -> void:
		dlg.queue_free()
		refresh()
	dlg.close_requested.connect(close_fn)
	add_child(dlg)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	dlg.add_child(pad)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", _box(Color(0.10, 0.12, 0.16), C_GOLD.darkened(0.2), 14, 3, 0))
	dlg.add_child(bg)
	dlg.move_child(bg, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var ttl := _lbl("Passif — emplacement %d" % (slot + 1), 26, C_GOLD, true)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	var clear := _btn("RETIRER", Color(0.85, 0.55, 0.40), 18, Vector2(140, 56))
	clear.disabled = Passives.slots(_save, _classe)[slot] == ""
	clear.pressed.connect(func() -> void:
		Passives.set_slot(_save, _classe, slot, "")
		_persist()
		close_fn.call())
	head.add_child(clear)
	var xb := _btn("✕", Color(0.85, 0.45, 0.40), 30, Vector2(64, 56))
	xb.pressed.connect(close_fn)
	head.add_child(xb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	TouchScroll.install(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var cur: Array[String] = Passives.slots(_save, _classe)
	var sug: Array[String] = Passives.suggest(_save, _classe)
	for row: Array in Passives.LIST:
		var id: String = String(row[0])
		var inf: Dictionary = Passives.info(id)
		var cat: Dictionary = Passives.CATEGORIES.get(String(inf["cat"]), {})
		var col: Color = cat.get("color", C_GOLD)
		var where: int = cur.find(id)
		var b := Button.new()
		b.name = "Pick_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 96)
		b.add_theme_stylebox_override("normal", _box(Color(0.13, 0.15, 0.21) if where != slot else col.darkened(0.55), col.darkened(0.15), 12, 2, 8))
		b.add_theme_stylebox_override("hover", _box(col.darkened(0.6), col, 12, 2, 8))
		b.add_theme_stylebox_override("pressed", _box(col.darkened(0.5), col, 12, 2, 8))
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 12
		inner.offset_right = -12
		inner.offset_top = 8
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var tag: String = String(cat.get("label", ""))
		if where >= 0:
			tag += "  ·  emplacement %d" % (where + 1)
		elif sug.has(id):
			tag += "  ·  conseillé"
		var nl := _lbl("%s  %s" % [String(inf["icon"]), String(inf["name"])], 20, col, true)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(nl)
		var dl := _lbl(String(inf["desc"]), 15, C_TXT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(dl)
		var tl := _lbl(tag, 13, C_DIM)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(tl)
		b.pressed.connect(func() -> void:
			Passives.set_slot(_save, _classe, slot, id)
			_persist()
			close_fn.call())
		grid.add_child(b)


func _open_spell_picker() -> void:
	var dlg := Window.new()
	dlg.title = "Sorts actifs — %s" % _classe
	dlg.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
	dlg.size = Vector2i(900, 720)
	dlg.borderless = true            # en-tête maison : grande croix de fermeture (la barre de titre est minuscule sur tablette)
	var close_fn := func() -> void:
		dlg.queue_free()
		refresh()
	dlg.close_requested.connect(close_fn)
	add_child(dlg)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	dlg.add_child(pad)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", _box(Color(0.10, 0.12, 0.16), C_GOLD.darkened(0.2), 14, 3, 0))
	dlg.add_child(bg)
	dlg.move_child(bg, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var ttl := _lbl("Sorts actifs — %s" % _classe, 26, C_GOLD, true)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	var xb := _btn("✕", Color(0.85, 0.45, 0.40), 30, Vector2(64, 64))
	xb.name = "PickClose"
	xb.pressed.connect(close_fn)
	head.add_child(xb)
	v.add_child(_lbl("Choisis jusqu'à %d sorts actifs. Les niveaux de sort sont ceux du héros (onglet SORTS)." % Builds.MAX_ACTIVE_SPELLS, 17, C_DIM))
	var counter := _lbl("", 20, C_GOLD)
	v.add_child(counter)
	if not _modern_mastery():
		v.add_child(_playstyle_bar(func() -> void: _picker_rebuild(), true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	TouchScroll.install(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	v.add_child(tools)
	var reset := _btn("↺ LES %d PREMIERS" % Builds.MAX_ACTIVE_SPELLS, C_BORDER, 16, Vector2(220, 44))
	reset.name = "PickDefaults"
	reset.tooltip_text = "Sélectionne les sorts débloqués dans l'ordre (jusqu'à 10)"
	reset.pressed.connect(func() -> void:
		Builds.set_active_spells(_save, _classe, Builds.unlocked_spell_names(_save, _classe))
		_persist()
		_picker_rebuild())
	tools.add_child(reset)
	var hint := _lbl("Touchez un sort pour l'ajouter ou le retirer (au moins un sort reste actif).", 15, C_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(hint)
	var ok := _btn("✓ VALIDER ET QUITTER", C_GOOD, 18, Vector2(250, 52))
	ok.name = "PickValidate"
	ok.pressed.connect(close_fn)
	tools.add_child(ok)
	_picker_counter = counter
	_picker_grid = grid
	_picker_rebuild()
	dlg.popup_centered()


## V63 : reconstruction du sélecteur par une méthode (et non une lambda qui s'appelait elle-même :
## la variable capturée valait null, si bien qu'après un toucher la liste ne se rafraîchissait pas
## — l'affichage ne correspondait plus à la sélection, et un second toucher la défaisait).
var _picker_grid: GridContainer = null
var _picker_counter: Label = null

func _picker_rebuild() -> void:
	if _picker_grid == null or not is_instance_valid(_picker_grid):
		return
	var n_act: int = Builds.active_spell_count(_save, _classe)
	_picker_counter.text = "%d / %d sorts actifs%s" % [n_act, Builds.MAX_ACTIVE_SPELLS, "  —  complet" if n_act >= Builds.MAX_ACTIVE_SPELLS else ""]
	for c in _picker_grid.get_children():
		_picker_grid.remove_child(c)
		c.queue_free()
	var cur: Array = Builds.active_spells(_save, _classe)
	for sname: String in Builds.unlocked_spell_names(_save, _classe):
		_picker_grid.add_child(_spell_pick_card(sname, cur.has(sname), Callable()))


## Carte d'un sort dans le sélecteur de sorts actifs (clic = toggle).
func _spell_pick_card(sname: String, on: bool, rebuild: Callable) -> PanelContainer:
	var pv: Dictionary = ProgressionManager.spell_preview(_classe, sname, ProgressionManager.spell_level(_save, _classe, sname))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kcol: Color = KIND_COLOR.get(String(pv.get("kind", "attack")), KIND_COLOR["attack"])
	card.add_theme_stylebox_override("panel", _box(C_CARD_HI if on else C_CARD, C_GOOD if on else kcol.darkened(0.2), 12, 2, 10))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	card.add_child(cv)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	cv.add_child(ch)
	# V64 : vraie case à cocher, grande cible visuelle (48 px) pour le téléphone
	var cbox := PanelContainer.new()
	cbox.name = "CheckBox"
	cbox.custom_minimum_size = Vector2(48, 48)
	cbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cbox.add_theme_stylebox_override("panel", _box(C_GOOD.darkened(0.35) if on else C_CARD.darkened(0.25), C_GOOD if on else C_DIM, 10, 3, 0))
	var ccenter := CenterContainer.new()
	ccenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cbox.add_child(ccenter)
	var tick := _lbl("✓" if on else "", 34, Color(1, 1, 1))
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ccenter.add_child(tick)
	ch.add_child(cbox)
	var pname := _lbl(sname, 19, C_TXT)
	pname.clip_text = true
	pname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(pname)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(sp2)
	ch.add_child(_lbl("PA %d" % int(pv.get("pa", 1)), 15, C_DIM))
	if int(pv.get("pm", 0)) > 0:
		ch.add_child(_lbl("PM %d" % int(pv["pm"]), 15, C_DIM))
	var pdesc := _lbl(String(pv.get("desc", "")), 14, C_DIM)
	pdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pdesc.custom_minimum_size = Vector2(0, 0)
	pdesc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(pdesc)
	var btn := Button.new()
	btn.name = "Pick_" + sname
	btn.flat = true
	# V63 : bouton transparent (il recouvrait la carte d'un voile gris qui masquait l'état coché)
	for stn: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		btn.add_theme_stylebox_override(stn, StyleBoxEmpty.new())
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.pressed.connect(func() -> void:
		Builds.toggle_spell(_save, _classe, sname)
		_persist()
		_picker_rebuild.call_deferred())
	card.add_child(btn)
	return card


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet INVENTAIRE (Passe 02 - 13) : tout ce qui n'est pas du stuff —
#  consommables d'abord ; même structure de données que le chantier 08
#  (piles data["consumables"], équipement par héros data["hero_consumables"]).
#  Passe 03 : TOUT l'inventaire — consommables, objets libres, pierres et
#  éclats, ressources de craft — avec filtres et tri (état conservé entre
#  les rafraîchissements).
# ═══════════════════════════════════════════════════════════════════════════

var _inv_filter: String = "tout"      # tout | conso | stuff | pierres | res
var _inv_sort: String = "categorie"   # categorie | nom | quantite

const INV_FILTERS: Array = [["tout", "Tout"], ["conso", "Consommables"], ["stuff", "Équipement"],
	["pierres", "Pierres & éclats"], ["res", "Ressources"]]
const INV_SORTS: Array = [["categorie", "Catégorie"], ["nom", "Nom"], ["quantite", "Quantité"]]


# ═══════════════════════════════════════════════════════════════════════════
#  Onglet INVENTAIRE — deux zones : les items en vignettes à gauche (~3/4 de
#  la largeur), le détail de l'item sélectionné à droite (~1/4). Sections :
#  consommables, équipement libre, pierres et éclats, ressources de craft.
# ═══════════════════════════════════════════════════════════════════════════

var _inv_detail_key: String = ""      # clé de la vignette sélectionnée (détail à droite)
var _inv_detail_box: VBoxContainer = null
var _inv_vg: Dictionary = {}          # clé -> bouton vignette de la vue courante
var _inv_entries: Dictionary = {}     # clé -> {kind, ...} des vignettes visibles

## Réglage « Taille du texte » appliqué à l'onglet INVENTAIRE (polices et vignettes uniquement :
## le gabarit général de la fiche est fixe).
func _inv_fs() -> float:
	return UiFit.user_mult()


func _build_inventory() -> void:
	var fs: float = _inv_fs()
	_content.add_child(_note("Tout ce qui n'est pas du stuff. Le consommable équipé se lance et se débite automatiquement à chaque combat — l'emplacement ⚗️ de l'onglet ÉQUIPEMENTS règle la même chose.", int(17 * fs), C_DIM))
	var cs: Dictionary = ProgressionManager.consumables(_save)
	var total: int = 0
	for id: String in cs:
		total += int(cs[id])
	var inv: Array = _save.get("inventory", []) as Array
	var res: Dictionary = ProgressionManager.resources(_save)
	var summary := _note("%d flacon(s) en réserve — sélection : %s   ·   %d objet(s) libre(s)   ·   %d ressource(s)" %
		[total, _classe if _classe != "" else "aucun héros", inv.size(), res.size()], int(19 * fs), C_GOLD)
	summary.name = "InventorySummary"
	_content.add_child(summary)

	# Deux zones : vignettes à gauche (3/4), détail de l'objet à droite (1/4).
	# La page remplit toute la hauteur disponible : seule la colonne de gauche
	# défile (à l'intérieur), le panneau de détail reste en place.
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_entries.clear()
	_inv_vg.clear()
	var cols := HBoxContainer.new()
	cols.name = "InvColumns"
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(cols)
	var left := VBoxContainer.new()
	left.name = "InvLeft"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 3.0
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "InvListScroll"
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(list_scroll)
	left.add_child(list_scroll)
	left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	list_scroll.add_child(left)

	# ── Filtres et tri (gauche) ────────────────────────────────────────────────
	var filters := HFlowContainer.new()
	filters.name = "InvFilters"
	filters.add_theme_constant_override("separation", 8)
	left.add_child(filters)
	for f: Array in INV_FILTERS:
		var on: bool = _inv_filter == f[0]
		var b := _btn(String(f[1]), C_GOLD if on else C_BORDER, int(16 * fs), Vector2(0, int(44 * fs)))
		b.name = "InvFilter_" + String(f[0])
		b.pressed.connect(func() -> void:
			_inv_filter = String(f[0])
			refresh())
		filters.add_child(b)
	var sorts := HFlowContainer.new()
	sorts.name = "InvSorts"
	sorts.add_theme_constant_override("separation", 8)
	left.add_child(sorts)
	sorts.add_child(_lbl("Tri :", int(15 * fs), C_DIM))
	for s: Array in INV_SORTS:
		var on2: bool = _inv_sort == s[0]
		var b2 := _btn(String(s[1]), C_GOLD if on2 else C_BORDER, int(16 * fs), Vector2(0, int(44 * fs)))
		b2.name = "InvSort_" + String(s[0])
		b2.pressed.connect(func() -> void:
			_inv_sort = String(s[0])
			refresh())
		sorts.add_child(b2)

	# ── Sections (gauche) ──────────────────────────────────────────────────────
	if _inv_filter == "tout" or _inv_filter == "conso":
		_inv_section_conso(left)
	if _inv_filter == "tout" or _inv_filter == "stuff":
		_inv_section_stuff(left, inv)
	if _inv_filter == "tout" or _inv_filter == "pierres":
		_inv_section_stones(left)
	if _inv_filter == "tout" or _inv_filter == "res":
		_inv_section_resources(left, res)

	# ── Détail (droite) ────────────────────────────────────────────────────────
	var right := PanelContainer.new()
	right.name = "InvDetail"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_stylebox_override("panel", _box(C_PANEL, C_BORDER, 14, 2, 14))
	cols.add_child(right)
	_inv_detail_box = VBoxContainer.new()
	_inv_detail_box.add_theme_constant_override("separation", 8)
	right.add_child(_inv_detail_box)
	if not _inv_entries.has(_inv_detail_key):
		_inv_detail_key = String(_inv_entries.keys().front()) if not _inv_entries.is_empty() else ""
	_inv_refresh_detail()


## Vignette de la grille de gauche : icône, nom, sous-titre, badge de quantité,
## bord coloré (rareté) et surbrillance dorée quand elle est sélectionnée.
func _inv_vignette(key: String, icon_node: Control, name_txt: String, sub_txt: String,
		qty: int, edge: Color) -> Button:
	var fs: float = _inv_fs()
	var b := Button.new()
	b.name = "InvVg_" + key.replace("|", "_").replace("@", "_").replace(":", "_").replace(",", "_")
	b.custom_minimum_size = Vector2(132 * fs, 124 * fs)
	b.focus_mode = Control.FOCUS_NONE
	var sel: bool = _inv_detail_key == key
	b.add_theme_stylebox_override("normal", _box(C_CARD, C_GOLD if sel else edge.darkened(0.15), 12, 3 if sel else 2, 8))
	b.add_theme_stylebox_override("hover", _box(C_CARD_HI, C_GOLD if sel else edge.lightened(0.2), 12, 3 if sel else 2, 8))
	b.add_theme_stylebox_override("pressed", _box(C_CARD_HI, C_GOLD, 12, 3, 8))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 8
	v.offset_bottom = -8
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon_node)
	var nm := _lbl(name_txt, int(15 * fs), C_TXT)
	nm.custom_minimum_size = Vector2(118 * fs, 0)
	nm.clip_text = true
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	if sub_txt != "":
		var sb := _lbl(sub_txt, int(13 * fs), C_DIM)
		sb.custom_minimum_size = Vector2(118 * fs, 0)
		sb.clip_text = true
		sb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sb)
	if qty > 1:
		var q := _lbl("×%d" % qty, int(16 * fs), C_GOLD, true)
		q.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		q.offset_left = int(-52 * fs)
		q.offset_right = int(-6 * fs)
		q.offset_top = int(2 * fs)
		q.offset_bottom = int(24 * fs)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	b.pressed.connect(func() -> void:
		_inv_detail_key = key
		_inv_restyle_vignettes()
		_inv_refresh_detail())
	_inv_vg[key] = b
	_inv_entries[key] = {"kind": "", "payload": {}}
	return b


func _inv_restyle_vignettes() -> void:
	for k: String in _inv_vg.keys():
		var b: Button = _inv_vg[k]
		if not is_instance_valid(b):
			continue
		var e: Dictionary = _inv_entries.get(k, {}) as Dictionary
		var it: Dictionary = e.get("it", {}) as Dictionary
		var edge: Color = ItemRules.rarity_color(it) if not it.is_empty() else C_BORDER
		var sel: bool = k == _inv_detail_key
		b.add_theme_stylebox_override("normal", _box(C_CARD, C_GOLD if sel else edge.darkened(0.15), 12, 3 if sel else 2, 8))
		b.add_theme_stylebox_override("hover", _box(C_CARD_HI, C_GOLD if sel else edge.lightened(0.2), 12, 3 if sel else 2, 8))


func _inv_section_conso(left: VBoxContainer) -> void:
	var fs: float = _inv_fs()
	var shown: bool = false
	var grid: GridContainer = null
	for id: String in ProgressionManager.CONSUMABLES:
		var qty: int = ProgressionManager.consumable_qty(_save, id)
		if qty <= 0:
			continue
		if not shown:
			var head := _lbl("⚗️ CONSOMMABLES — l'effet se débite à chaque combat", int(15 * _inv_fs()), C_DIM)
			head.name = "InvSectionConso"
			left.add_child(head)
			grid = _inv_grid(left)
		shown = true
		var def: Dictionary = ProgressionManager.CONSUMABLES[id]
		var key: String = "conso:" + id
		var vg := _inv_vignette(key, _conso_icon(id, 44 * fs), String(def["label"]), "", qty, C_GOOD)
		_inv_entries[key] = {"kind": "conso", "id": id, "qty": qty}
		grid.add_child(vg)
	if not shown:
		var none := _note("Réserve vide — les monstres en laissent parfois tomber (6 % par combat).", 18, C_DIM)
		none.name = "InventoryEmpty"
		left.add_child(none)


## Objets libres de l'inventaire : pièces identiques regroupées (×N) en vignettes,
## bord à la couleur de rareté. Les actions restent dans ÉQUIPEMENTS et la Forge.
func _inv_section_stuff(left: VBoxContainer, inv: Array) -> void:
	var fs: float = _inv_fs()
	var head := _lbl("🎒 ÉQUIPEMENT — objets libres de l'inventaire (équiper : onglet ÉQUIPEMENTS · vendre, broyer : Forge)", int(15 * _inv_fs()), C_DIM)
	head.name = "InvSectionStuff"
	left.add_child(head)
	if inv.is_empty():
		left.add_child(_note("Aucun objet libre — gagnez des combats pour looter du stuff.", 18, C_DIM))
		return
	var groups: Dictionary = {}
	for it: Variant in inv:
		var item: Dictionary = it
		var key: String = "%s|%s|%s|%d" % [String(item.get("name", "?")), GearUi.slot_of(item),
			String(item.get("rarity", "commun")), int(item.get("level", 1))]
		if not groups.has(key):
			groups[key] = {"it": item, "n": 0}
		groups[key]["n"] = int(groups[key]["n"]) + 1
	var entries: Array = []
	for k: String in groups.keys():
		entries.append(groups[k])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia: Dictionary = a["it"]
		var ib: Dictionary = b["it"]
		match _inv_sort:
			"nom":
				if String(ia.get("name", "")).to_lower() != String(ib.get("name", "")).to_lower():
					return String(ia.get("name", "")).to_lower() < String(ib.get("name", "")).to_lower()
			"quantite":
				if int(a["n"]) != int(b["n"]):
					return int(a["n"]) > int(b["n"])
			_:
				var sa: String = GearUi.slot_of(ia)
				var sb: String = GearUi.slot_of(ib)
				if sa != sb:
					return GearUi.SLOT_ORDER.find(sa) < GearUi.SLOT_ORDER.find(sb)
		return String(ia.get("name", "")).to_lower() < String(ib.get("name", "")).to_lower())
	var grid := _inv_grid(left)
	for e: Dictionary in entries:
		var it: Dictionary = e["it"]
		var key: String = "%s|%s|%s|%d" % [String(it.get("name", "?")), GearUi.slot_of(it),
			String(it.get("rarity", "commun")), int(it.get("level", 1))]
		var vg := _inv_vignette("stuff:" + key, GearUi.tile(GearUi.slot_of(it), 52.0 * _inv_fs()),
			ItemRules.display_name(it), String(GearUi.RARITY_LABEL.get(String(it.get("rarity", "commun")), "")),
			int(e["n"]), ItemRules.rarity_color(it))
		_inv_entries["stuff:" + key] = {"kind": "stuff", "it": it, "n": int(e["n"])}
		grid.add_child(vg)


## Pierres de la Nation possédées (avec leur porteuse et leur niveau) et éclats en réserve.
func _inv_section_stones(left: VBoxContainer) -> void:
	var fs: float = _inv_fs()
	var head := _lbl("💎 PIERRES & ÉCLATS", int(15 * _inv_fs()), C_DIM)
	head.name = "InvSectionPierres"
	left.add_child(head)
	var owned: Dictionary = Stones.owned(_save)
	if owned.is_empty():
		left.add_child(_note("Aucune Pierre de la Nation — elles se gagnent en finissant les donjons.", 18, C_DIM))
	var grid: GridContainer = null
	for biome: String in owned.keys():
		if grid == null:
			grid = _inv_grid(left)
		var lv: int = Stones.level(_save, biome)
		var owner: String = Stones.owner_of(_save, biome)
		var key: String = "stone:" + biome
		var vg := _inv_vignette(key, _lbl("💎", int(34 * fs), C_TXT), Stones.stone_name(biome),
			"★%d%s" % [lv, "☆".repeat(Stones.MAX_LEVEL - lv)], 1,
			C_GOLD if owner != "" else C_BORDER)
		_inv_entries[key] = {"kind": "stone", "biome": biome, "lv": lv, "owner": owner}
		grid.add_child(vg)
	var shards: Dictionary = Shards.owned(_save)
	var grid2: GridContainer = null
	for biome2: String in shards.keys():
		var n: int = int(shards[biome2])
		if n <= 0:
			continue
		if grid2 == null:
			grid2 = _inv_grid(left)
		var key2: String = "shard:" + biome2
		var vg2 := _inv_vignette(key2, _lbl("✦", int(34 * fs), C_TXT), Shards.shard_name(biome2), "Éclats", n, Color(0.55, 0.78, 1.0))
		_inv_entries[key2] = {"kind": "shard", "biome": biome2, "n": n}
		grid2.add_child(vg2)


## Ressources de craft (Fer, Bois, Cuir, Magie, Venin — et leurs rangs supérieurs « R2 », « R3 »…).
func _inv_section_resources(left: VBoxContainer, res: Dictionary) -> void:
	var fs: float = _inv_fs()
	var head := _lbl("🧱 RESSOURCES — servent à forger et améliorer (Forge)", int(15 * _inv_fs()), C_DIM)
	head.name = "InvSectionRes"
	left.add_child(head)
	if res.is_empty():
		left.add_child(_note("Aucune ressource — le butin de craft tombe après chaque combat.", 18, C_DIM))
		return
	var entries: Array = []
	for k: String in res.keys():
		if int(res[k]) <= 0:
			continue
		entries.append({"k": k, "n": int(res[k])})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match _inv_sort:
			"quantite":
				if a["n"] != b["n"]:
					return a["n"] > b["n"]
			"nom":
				if _res_label_of(a["k"]).to_lower() != _res_label_of(b["k"]).to_lower():
					return _res_label_of(a["k"]).to_lower() < _res_label_of(b["k"]).to_lower()
			_:
				if a["k"] != b["k"]:
					return a["k"] < b["k"]
		return a["n"] > b["n"])
	var grid := _inv_grid(left)
	for e: Dictionary in entries:
		var key: String = "res:" + String(e["k"])
		var vg := _inv_vignette(key, _lbl("🧱", int(34 * fs), C_TXT), _res_label_of(String(e["k"])), "", int(e["n"]), C_BORDER)
		_inv_entries[key] = {"kind": "res", "k": String(e["k"]), "n": int(e["n"])}
		grid.add_child(vg)


## Grille de vignettes (5 colonnes) ajoutée à la colonne de gauche.
func _inv_grid(left: VBoxContainer) -> GridContainer:
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.columns = clampi(int((_root.size.x * 0.70) / (150.0 * _inv_fs())), 3, 8)
	left.add_child(g)
	return g


func _inv_refresh_detail() -> void:
	for c in _inv_detail_box.get_children():
		_inv_detail_box.remove_child(c)
		c.queue_free()
	var fs: float = _inv_fs()
	_inv_detail_box.add_child(_lbl("✦  DÉTAIL", int(16 * fs), C_GOLD, true))
	if not _inv_entries.has(_inv_detail_key):
		_inv_detail_box.add_child(_note("Sélectionnez un objet à gauche pour voir son détail ici.", int(17 * fs), C_DIM))
		return
	var e: Dictionary = _inv_entries[_inv_detail_key]
	match String(e["kind"]):
		"conso":
			var def: Dictionary = ProgressionManager.CONSUMABLES[String(e["id"])]
			_inv_detail_box.add_child(_conso_icon(String(e["id"]), 60 * fs))
			_inv_detail_box.add_child(_lbl("%s ×%d" % [String(def["label"]), int(e["qty"])], int(22 * fs), C_TXT, true))
			var d := _note(String(def["desc"]), int(17 * fs), C_TXT)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_inv_detail_box.add_child(d)
			var porteurs: PackedStringArray = []
			for m: Dictionary in _save.get("team", []) as Array:
				var classe: String = String(m.get("classe", ""))
				if ProgressionManager.hero_consumable(_save, classe) == String(e["id"]):
					porteurs.append(classe)
			if not porteurs.is_empty():
				_inv_detail_box.add_child(_note("Équipé sur : %s" % ", ".join(porteurs), int(17 * fs), C_GOOD))
			var has: String = ProgressionManager.hero_consumable(_save, _classe)
			if has == String(e["id"]):
				var off := _btn("Retirer de %s" % _classe, C_BORDER, int(17 * fs), Vector2(0, 48 * fs))
				off.pressed.connect(func() -> void:
					ProgressionManager.equip_consumable(_save, _classe, "")
					_save_inventory())
				_inv_detail_box.add_child(off)
			else:
				var on := _btn("Équiper sur %s" % _classe, C_GOLD, int(17 * fs), Vector2(0, 48 * fs))
				on.disabled = _classe == "" or int(e["qty"]) <= 0
				on.pressed.connect(func() -> void:
					ProgressionManager.equip_consumable(_save, _classe, String(e["id"]))
					_save_inventory())
				_inv_detail_box.add_child(on)
		"stuff":
			var it: Dictionary = e["it"]
			var tile := GearUi.tile(GearUi.slot_of(it), 72.0 * fs)
			tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_inv_detail_box.add_child(tile)
			var t := _lbl(ItemRules.display_name(it), int(21 * fs), ItemRules.rarity_color(it).lightened(0.3), true)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_inv_detail_box.add_child(t)
			var mat: String = ItemRules.material_label(it)
			_inv_detail_box.add_child(_lbl("%s · niv. %d%s" % [String(GearUi.RARITY_LABEL.get(String(it.get("rarity", "commun")), "")),
				int(it.get("level", 0)), (" · " + mat) if mat != "" else ""], int(16 * fs), C_DIM))
			var st := _note(ItemRules.stat_line(it), int(17 * fs), C_TXT)
			st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_inv_detail_box.add_child(st)
			var fx: Array[String] = ItemRules.fx_lines(ItemRules.parse_effect(String(it.get("effect", ""))))
			for line: String in fx:
				var fl := _note("✦ " + line, int(16 * fs), C_GOLD)
				fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_inv_detail_box.add_child(fl)
			_inv_detail_box.add_child(_lbl("×%d en réserve" % int(e["n"]), int(17 * fs), C_GOLD))
			_inv_detail_box.add_child(_note("Équiper : onglet ÉQUIPEMENTS · Vendre ou broyer : Forge.", int(15 * fs), C_DIM))
		"stone":
			var lv: int = int(e["lv"])
			var ic2 := _lbl("💎", int(52 * fs), C_TXT)
			ic2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_inv_detail_box.add_child(ic2)
			_inv_detail_box.add_child(_lbl(Stones.stone_name(String(e["biome"])), int(21 * fs), C_TXT, true))
			_inv_detail_box.add_child(_lbl("★%d%s" % [lv, "☆".repeat(Stones.MAX_LEVEL - lv)], int(18 * fs), C_GOLD))
			_inv_detail_box.add_child(_note("Équipée par %s" % String(e["owner"]) if String(e["owner"]) != "" else "Non équipée", int(17 * fs),
				C_GOOD if String(e["owner"]) != "" else C_DIM))
			_inv_detail_box.add_child(_note("Améliorer : Forge (donjons de la Nation pour monter les étoiles).", int(15 * fs), C_DIM))
		"shard":
			var ic3 := _lbl("✦", int(52 * fs), Color(0.55, 0.78, 1.0))
			ic3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_inv_detail_box.add_child(ic3)
			_inv_detail_box.add_child(_lbl("%s ×%d" % [Shards.shard_name(String(e["biome"])), int(e["n"])], int(21 * fs), C_TXT, true))
			_inv_detail_box.add_child(_note("Sert à éveiller la pierre (Forge, Atelier d'éclats).", int(17 * fs), C_TXT))
		"res":
			var ic4 := _lbl("🧱", int(52 * fs), C_TXT)
			ic4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_inv_detail_box.add_child(ic4)
			_inv_detail_box.add_child(_lbl("%s ×%d" % [_res_label_of(String(e["k"])), int(e["n"])], int(21 * fs), C_TXT, true))
			_inv_detail_box.add_child(_note("Ressource de craft — sert à forger et améliorer à la Forge.", int(17 * fs), C_TXT))
		_:
			_inv_detail_box.add_child(_note("Sélectionnez un objet à gauche pour voir son détail ici.", int(17 * fs), C_DIM))


func _res_label_of(k: String) -> String:
	var tier: int = 1
	var name: String = k
	if k.contains("@"):
		var parts: PackedStringArray = k.split("@")
		name = parts[0]
		tier = int(parts[1])
	return name if tier <= 1 else "%s R%d" % [name, tier]


func _save_inventory() -> void:
	if _slot >= 0:
		ProgressionManager.write_save(_slot, _save)
	ProgressionManager.progression_changed.emit()
	refresh()
