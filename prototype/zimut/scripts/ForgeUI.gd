extends CanvasLayer
## ForgeUI.gd — La Forge (refonte V5, V559) : quatre onglets, dans cet ordre et sans recouvrement.
##
##  • FORGER : on part du HÉROS. Sa silhouette montre ses 10 emplacements ; un emplacement touché
##    affiche au plus 3 propositions (ForgeAdvisor) : prête à forger, prochain palier, autre voie,
##    comparées à l'objet porté selon les PRIORITÉS du héros (modifiables). « Tout le catalogue »
##    garde la liste complète avec filtres, tri et rang de fabrication.
##  • AMÉLIORER : monter le rang d'un objet (1 à 10). La FUSION de ressources (2 → 1 du rang
##    suivant) est proposée sur place quand il en manque, et reste accessible en vue dédiée.
##  • FORTIFIER : lignes d'éclats de caractéristique (verrou, retrait), éclats de Pierre,
##    Atelier d'éclats, Pierres Élémentaires, plafonds du héros porteur.
##  • BROYER (ex-Briseur) : sélection multiple dans le sac, raccourcis, objets fortifiés protégés.
##  Vignettes : ForgeIcons (un dessin par objet, cadre de rareté, éclats, Pierres, ressources).

signal closed
signal crafted

const U = preload("res://scripts/UiKit.gd")
const CATEGORIES: Array = [
	["all", "Tout", "✦"], ["arme", "Armes", "⚔"], ["bouclier", "Boucliers", "⛨"], ["casque", "Casques", "⛑"],
	["armure", "Armures", "👕"], ["bottes", "Bottes", "🥾"], ["bague", "Accessoires", "💍"],
]

const ART := "res://assets/ui/forge/"

var _root: Control
var _inspection: ColorRect
var _selected_case: Button
var _selected_caption: Label
var _save: Dictionary = {}
var _slot: int = -1
var _filter: String = "all"
var _only_craftable: bool = false
var _rar_filter: String = ""        # "" = toutes les raretés
var _stat_filter: Array = []        # bonus exigés (ex. ["force", "defense"]) : l'objet doit les avoir tous
var _sort: String = "ready"         # ready | level | rarity | power | name
var _sort_desc: bool = false
var _filters_open: bool = false     # panneau « Filtres et tri » déplié
var _mode: String = "craft"      # craft | upgrade | fortify | fusion (vue d'Améliorer) | salvage
var _hero: String = ""            # Forger : héros choisi
var _gear_slot: String = "arme"   # Forger : emplacement choisi
var _catalog: bool = false        # Forger : « Tout le catalogue » (liste complète)
var _prio_edit: bool = false      # Forger : édition des priorités
var _advisor: ForgeAdvisor
var _advisor_sig: int = 0
var _broy: Array = []             # Broyer : objets cochés (dictionnaires du sac)
var _broy_confirm: bool = false
var _tier: int = 1                # rang de fabrication (1..10)
var _up_key: String = ""
var _fuse_max: bool = false        # Fusion : ×1 ou « tout fusionner »
var _salv_sel: Dictionary = {}
var _ach_seen: Dictionary = {}      # succès déjà connus à l'ouverture (pour annoncer les nouveaux)
var _fort_biome: String = ""        # Nation de l'éclat choisi (onglet Fortifier)
var _shatter_confirm: String = ""   # Pierre en attente de confirmation de brisure
var _fort_kind: String = "stat"     # Fortifier : "stat" (éclats de caractéristique) | "pierre" (éclats de Pierre)
var _fs_stat: String = "force"      # caractéristique choisie (Fortifier et Atelier d'éclats)
var _fs_rank: int = 1               # rang d'éclat choisi
var _fs_confirm: String = ""        # pose en attente de confirmation d'écrasement ("stat|rang|objet")
var _rng := RandomNumberGenerator.new()
var _gultur_fort_shown: bool = false
var _tabs_row: HBoxContainer
var _selected: String = ""
var _member: int = 0
var _message: String = ""
var _message_ok: bool = true
var _title_lbl: Label
var _sub_lbl: Label
var _res_row: HBoxContainer
var _filters_box: VBoxContainer   # barre de filtres (au-dessus de la liste)
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _hero_box: HBoxContainer
var _hero_scroll_v: int = 0
var _rarity: String = ""           # Forger (catalogue) : rareté choisie ("" = naturelle)
var _fu_res: String = "Fer"        # Fusion : ressource choisie
var _fu_rank: int = 1              # Fusion : rang choisi
var _detail_box: VBoxContainer
var _actions: VBoxContainer       # boutons d'action, toujours visibles en bas du panneau


func open(save_data: Dictionary, slot: int, member_index: int = 0) -> void:
	_save = save_data
	_slot = slot
	_rng.randomize()
	_ach_seen = (_save.get("achievements", {}) as Dictionary).duplicate()
	_member = clampi(member_index, 0, maxi(0, _save.get("team", []).size() - 1))
	var team: Array = _save.get("team", [])
	_hero = String(team[_member].get("classe", "")) if _member < team.size() else ""
	if _hero == "" and not ProgressionManager.unlocked_class_names(_save).is_empty():
		_hero = ProgressionManager.unlocked_class_names(_save)[0]
	_build()
	refresh()


## Ouvre la Forge directement sur un onglet (craft | upgrade | fortify | salvage) ou sur la vue
## Fusion de l'onglet Améliorer (« fusion »).
func show_mode(mode: String) -> void:
	if mode == "briseur" or mode == "broyer":
		mode = "salvage"
	if not ["craft", "upgrade", "fortify", "fusion", "salvage"].has(mode):
		return
	_mode = mode
	_message = ""
	refresh()


## Ouvre la Forge sur l'Atelier d'éclats (onglet Fortifier).
func show_atelier() -> void:
	_mode = "fortify"
	_fort_kind = "stat"
	_up_key = "atelier|"
	_message = ""
	refresh()


## Ouvre la Forge sur l'onglet Fortifier avec l'objet porté par `classe` dans `slot` sélectionné.
func show_item(classe: String, slot: String) -> void:
	_mode = "fortify"
	_fort_kind = "stat"
	_message = ""
	_fs_confirm = ""
	for e: Dictionary in ProgressionManager.upgradable_items(_save):
		if String(e["slot"]) != slot:
			continue
		var owner_class: String = String(e.get("classe", ""))
		if String(e["src"]) == "team":
			owner_class = String((_save.get("team", []) as Array)[int(e["member"])].get("classe", ""))
		if owner_class == classe:
			_up_key = _entry_key(e)
			break
	refresh()


func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Vignette d'un objet (dessin propre, cadre de rareté, rang, marque de fortification).
func _vig(it: Dictionary, px: float, opts: Dictionary = {}) -> Control:
	var v: Control = ForgeIcons.item_vignette(it, px, opts)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return v


## Tuile d'icône d'une catégorie d'équipement (arme, bouclier, casque, armure, bottes, bague, all).
func _tile(cat: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(ART + "cat_%s.png" % (cat if ["arme", "bouclier", "casque", "armure", "bottes", "bague", "all"].has(cat) else "bague"))
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Icône de ressource (lingot, bûche, cuir, cristal, fiole).
func _res_icon(k: String, px: float) -> TextureRect:
	return ForgeIcons.res_icon(k, px)


## « [icône] texte » dans une ligne.
func _res_label(k: String, text: String, col: Color, size: int, icon_px: float = 26.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	h.add_child(_res_icon(_res_name(k), icon_px))
	var l := U.lbl(text, size, col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


## « Fer@3 » → « Fer » ; rang d'une clé de ressource.
func _res_name(k: String) -> String:
	return k.split("@")[0]


func _res_tier(k: String) -> int:
	var parts: PackedStringArray = k.split("@")
	return int(parts[1]) if parts.size() > 1 else 1


## Libellé d'une ressource avec son rang : « Fer R3 ».
func _res_text(k: String) -> String:
	var t: int = _res_tier(k)
	return "%s R%d" % [_res_name(k), t] if t > 1 else _res_name(k)


func _category_of(recipe: Dictionary) -> String:
	var s: String = ProgressionManager.slot_for_type(String(recipe["type"]))
	return s if s != "" else "bague"


func _team_member() -> Dictionary:
	var team: Array = _save.get("team", [])
	return team[_member] if _member < team.size() else {}


func _build() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = Control.new()
	add_child(_root)
	UiFit.apply(_root, 1.25, Vector2(1370, 770))
	var bg := TextureRect.new()
	bg.texture = _tex(ART + "bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	if bg.texture == null:
		var flat := ColorRect.new()
		flat.color = Color(0.07, 0.05, 0.05, 1.0)
		flat.set_anchors_preset(Control.PRESET_FULL_RECT)
		_root.add_child(flat)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	_root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	page.add_child(top)
	var emblem := TextureRect.new()
	emblem.texture = _tex(ART + "emblem.png")
	emblem.custom_minimum_size = Vector2(56, 56)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(emblem)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", -2)
	titles.custom_minimum_size = Vector2(250, 0)
	top.add_child(titles)
	_title_lbl = U.lbl("LA FORGE", 32, Color(1.0, 0.76, 0.38), true)
	titles.add_child(_title_lbl)
	_sub_lbl = U.lbl("", 15, Color(0.85, 0.72, 0.55))
	_sub_lbl.clip_text = true
	_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_lbl.custom_minimum_size = Vector2(250, 0)
	titles.add_child(_sub_lbl)
	# Onglets : Forger · Améliorer · Fortifier · Broyer (toujours dans cet ordre)
	_tabs_row = HBoxContainer.new()
	_tabs_row.name = "ForgeTabs"
	_tabs_row.add_theme_constant_override("separation", 8)
	_tabs_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tabs_row)
	var close := U.btn("✕  FERMER", Color(0.95, 0.75, 0.30), 20, Vector2(140, 52))
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)

	# Stock de ressources : toujours visible (toucher une ressource ouvre la Fusion)
	var stock := PanelContainer.new()
	stock.add_theme_stylebox_override("panel", U.box(Color(0.12, 0.09, 0.08, 0.90), Color(0.78, 0.55, 0.28), 14, 3, 5))
	page.add_child(stock)
	_res_row = HBoxContainer.new()
	_res_row.add_theme_constant_override("separation", 10)
	stock.add_child(_res_row)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	page.add_child(body)

	var mid := PanelContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.custom_minimum_size = Vector2(0, 0)
	mid.clip_contents = true
	mid.add_theme_stylebox_override("panel", U.box(Color(0.09, 0.07, 0.07, 0.88), Color(0.62, 0.43, 0.24), 18, 3, 10))
	body.add_child(mid)
	var midv := VBoxContainer.new()
	midv.add_theme_constant_override("separation", 8)
	mid.add_child(midv)
	_filters_box = VBoxContainer.new()
	_filters_box.add_theme_constant_override("separation", 6)
	midv.add_child(_filters_box)
	var mscroll := ScrollContainer.new()
	TouchScroll.install(mscroll)
	mscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	midv.add_child(mscroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mscroll.add_child(_list_box)
	_list_scroll = mscroll
	# Forger : héros (défilement propre) + silhouette (fixe), hors du défilement de la liste
	_hero_box = HBoxContainer.new()
	_hero_box.name = "ForgeHeroView"
	_hero_box.add_theme_constant_override("separation", 12)
	_hero_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	midv.add_child(_hero_box)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(530, 0)
	right.add_theme_stylebox_override("panel", U.box(Color(0.11, 0.08, 0.07, 0.92), Color(0.95, 0.62, 0.28), 18, 4, 12))
	body.add_child(right)
	var rightv := VBoxContainer.new()
	rightv.add_theme_constant_override("separation", 8)
	right.add_child(rightv)
	var rscroll := ScrollContainer.new()
	TouchScroll.install(rscroll)
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rightv.add_child(rscroll)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	rightv.add_child(_actions)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 10)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(_detail_box)


const MODES: Array = [
	["craft", "Forger", "arme"], ["upgrade", "Améliorer", "casque"], ["fortify", "Fortifier", "bouclier"],
	["salvage", "Broyer", "bottes"],
]
const MODE_SUB := {
	"craft": "Héros → emplacement → objet",
	"upgrade": "Monter le rang (1 à 10)",
	"fusion": "2 ressources → 1 du rang suivant",
	"fortify": "Éclats et Pierres",
	"salvage": "Objets du sac → ressources",
}
const TAB_COL := {"craft": Color(0.95, 0.65, 0.30), "upgrade": Color(0.45, 0.72, 1.0),
	"fortify": Color(0.72, 0.60, 1.0), "salvage": Color(1.0, 0.50, 0.42)}


## Onglet affiché pour un mode (la Fusion est une vue de l'onglet Améliorer).
func _tab_of(mode: String) -> String:
	return "upgrade" if mode == "fusion" else mode


func refresh() -> void:
	_close_inspection()
	# Succès débloqués par la dernière action (fabrication, fusion, amélioration)
	var ach: Dictionary = _save.get("achievements", {})
	var new_names: PackedStringArray = []
	for id: String in ach.keys():
		if not _ach_seen.has(id):
			_ach_seen[id] = true
			for a: Array in Achievements.LIST:
				if String(a[0]) == id:
					new_names.append("%s (%s)" % [a[1], Achievements.reward_text(a[5])])
	if not new_names.is_empty():
		_message = (_message + "\n" if _message != "" else "") + "🏆 Succès : " + ", ".join(new_names)
		_message_ok = true
		Sfx.play("achievement")
		Sfx.buzz(60)
	# Conseiller : recalculé seulement si les ressources, l'or ou l'équipement ont changé
	var sig: int = hash([_save.get("resources", {}), int(_save.get("gold", 0)), _save.get("forge_prio", {})])
	if _advisor == null or sig != _advisor_sig:
		_advisor = ForgeAdvisor.new(_save)
		_advisor_sig = sig
	if _sub_lbl != null:
		_sub_lbl.text = String(MODE_SUB.get(_mode, ""))
	_refresh_stock()
	_refresh_tabs()
	_refresh_filters()
	_refresh_list()
	_refresh_detail()
	if _mode == "fortify" and not _gultur_fort_shown:
		_gultur_fort_shown = true
		Gultur.say.call_deferred(self, "forge_fortifier", Gultur.FORGE_FORTIFIER, null)


func _set_mode(key: String) -> void:
	_mode = key
	_selected = ""
	_up_key = ""
	_salv_sel = {}
	_broy = []
	_broy_confirm = false
	_message = ""
	_shatter_confirm = ""
	_fs_confirm = ""
	refresh()


func _refresh_tabs() -> void:
	for c in _tabs_row.get_children():
		_tabs_row.remove_child(c)
		c.queue_free()
	var cur: String = _tab_of(_mode)
	for m: Array in MODES:
		var key: String = String(m[0])
		var col: Color = TAB_COL[key]
		var on: bool = cur == key
		var b := U.btn("  %s" % m[1], col if on else U.C_BORDER, 21, Vector2(0, 52))
		b.name = "Tab_" + key
		if on:
			b.add_theme_stylebox_override("normal", U.box(col.darkened(0.45), col, 14, 3, 6))
			b.add_theme_color_override("font_color", col.lightened(0.45))
		b.icon = _tex(ART + "cat_%s.png" % m[2])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: _set_mode(key))
		_tabs_row.add_child(b)


# ── Stock ───────────────────────────────────────────────────────────────────
func _refresh_stock() -> void:
	for c in _res_row.get_children():
		_res_row.remove_child(c)   # sinon les nouveaux nœuds de même nom sont renommés (queue_free garde l'ancien nom)
		c.queue_free()
	var res: Dictionary = ProgressionManager.resources(_save)
	for k: String in ["Fer", "Bois", "Cuir", "Magie", "Venin"]:
		var col: Color = U.RES_COLOR.get(k, U.C_TXT)
		var hi: int = 0
		for t: int in range(2, ProgressionManager.MAX_RANK + 1):
			hi += int(res.get(ProgressionManager.res_key(k, t), 0))
		var txt: String = "%d" % int(res.get(k, 0))
		if hi > 0:
			txt += "  +%d★" % hi
		var chip := Button.new()
		chip.name = "Res_" + k
		chip.focus_mode = Control.FOCUS_NONE
		chip.custom_minimum_size = Vector2(0, 46)
		var chip_on: bool = _mode == "fusion" and _fu_res == k
		chip.add_theme_stylebox_override("normal", U.box(Color(0.26, 0.19, 0.12) if chip_on else Color(0.16, 0.12, 0.10), Color(1.0, 0.80, 0.40) if chip_on else col.darkened(0.2), 12, 3 if chip_on else 2, 4))
		chip.add_theme_stylebox_override("hover", U.box(Color(0.22, 0.16, 0.12), col, 12, 3, 4))
		chip.add_theme_stylebox_override("pressed", U.box(Color(0.22, 0.16, 0.12), col, 12, 3, 4))
		chip.tooltip_text = "%s : %d (rang 1)%s\nToucher : fusion de ressources" % [k, int(res.get(k, 0)), (" + %d de rang supérieur" % hi) if hi > 0 else ""]
		var lab: HBoxContainer = _res_label(k, txt, col.lightened(0.15), 22, 36.0)
		lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lab.offset_left = 8
		lab.offset_right = -8
		lab.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.custom_minimum_size.x = 82.0 + 12.0 * txt.length()
		chip.add_child(lab)
		chip.pressed.connect(func() -> void: _open_fusion(k))
		_res_row.add_child(chip)
	_res_row.add_child(U.spacer())
	var n_sh: int = Shards.total(_save)
	if n_sh > 0:
		var sh_chip := U.chip("💠  %d" % n_sh, Color(0.72, 0.60, 1.0), 22)
		var tip: PackedStringArray = []
		for b: String in Stones.ORDER:
			if Shards.count(_save, b) > 0:
				tip.append("%s : %d" % [Shards.shard_name(b), Shards.count(_save, b)])
		sh_chip.tooltip_text = "\n".join(tip)
		_res_row.add_child(sh_chip)
	var n_st: int = Shards.stat_total(_save)
	var st_btn := U.btn("❖  %d" % n_st, Color(0.72, 0.60, 1.0), 22, Vector2(0, 44))
	st_btn.name = "StatShardStock"
	var st_tip: PackedStringArray = []
	for stn: String in Shards.STAT_SHARDS:
		var tot: int = _stat_total_of(stn)
		if tot > 0:
			st_tip.append("%s : %d" % [Shards.stat_name(stn), tot])
	st_btn.tooltip_text = "Éclats de caractéristique (touche pour ouvrir l'Atelier d'éclats)" + ("\n" + "\n".join(st_tip) if not st_tip.is_empty() else "")
	st_btn.pressed.connect(func() -> void:
		_mode = "fortify"
		_up_key = "atelier|"
		_message = ""
		refresh())
	_res_row.add_child(st_btn)
	_res_row.add_child(U.chip("🪙  %d" % ProgressionManager.gold(_save), U.C_GOLD, 22))


# ── Filtres ─────────────────────────────────────────────────────────────────
func _counts() -> Dictionary:
	var out: Dictionary = {}
	for r: Dictionary in ProgressionManager.craft_recipes():
		var cat: String = _category_of(r)
		var ok: bool = bool(ProgressionManager.craft_status(_save, r, _tier, _rar_for(r))["craftable"])
		for key: String in [cat, "all"]:
			if not out.has(key):
				out[key] = [0, 0]
			out[key][1] += 1
			if ok:
				out[key][0] += 1
	return out


func _refresh_filters() -> void:
	for c in _filters_box.get_children():
		c.queue_free()
	_filters_box.visible = _mode == "craft" and _catalog
	if not _filters_box.visible:
		return
	var back := U.btn("◀  Retour : %s" % _hero, Color(0.95, 0.65, 0.30), 18, Vector2(0, 44))
	back.name = "CatalogBack"
	back.pressed.connect(func() -> void:
		_catalog = false
		_message = ""
		refresh())
	_filters_box.add_child(back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_filters_box.add_child(row)
	var counts: Dictionary = _counts()
	for cat: Array in CATEGORIES:
		var key: String = String(cat[0])
		var cnt: Array = counts.get(key, [0, 0])
		if key != "all" and int(cnt[1]) == 0:
			continue
		var b := U.btn("%d" % int(cnt[0]), Color(0.95, 0.65, 0.30) if _filter == key else U.C_BORDER, 20, Vector2(0, 56))
		b.icon = _tex(ART + "cat_%s.png" % key)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "%s : %d fabricables sur %d" % [cat[1], int(cnt[0]), int(cnt[1])]
		b.pressed.connect(func() -> void:
			_filter = key
			refresh())
		row.add_child(b)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	_filters_box.add_child(row2)
	var cat_name: String = "Tout"
	for cat: Array in CATEGORIES:
		if String(cat[0]) == _filter:
			cat_name = String(cat[1])
	var shown: int = _visible_recipes().size()
	var cnt_all: Array = counts.get(_filter, [0, 0])
	var info := U.lbl("%s : %d affiché(s) · %d fabricable(s) · rang %d" % [cat_name, shown, int(cnt_all[0]), _tier], 18, U.C_DIM)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.clip_text = true
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row2.add_child(info)
	var active: int = _active_filter_count()
	var ft := U.btn("%s Filtres et tri%s" % ["▾" if _filters_open else "▸", " (%d)" % active if active > 0 else ""],
		Color(0.95, 0.65, 0.30) if (_filters_open or active > 0) else U.C_BORDER, 18, Vector2(260, 46))
	ft.pressed.connect(func() -> void:
		_filters_open = not _filters_open
		refresh())
	row2.add_child(ft)
	var t := U.btn("✓ Fabricables" if _only_craftable else "☐ Fabricables",
		Color(0.45, 0.80, 0.50) if _only_craftable else U.C_BORDER, 18, Vector2(190, 46))
	t.pressed.connect(func() -> void:
		_only_craftable = not _only_craftable
		refresh())
	row2.add_child(t)
	if _filters_open:
		_build_filter_panel()


## Nombre de filtres actifs (rareté, bonus, « fabricables ») — affiché sur le bouton du panneau.
func _active_filter_count() -> int:
	return (1 if _rar_filter != "" else 0) + _stat_filter.size() + (1 if _only_craftable else 0)


func _chip_btn(text: String, on: bool, col: Color, size: int = 17) -> Button:
	var c: Color = col if on else U.C_BORDER
	var b := U.btn(text, c, size, Vector2(0, 42))
	# marges internes réduites : les libellés (« Intelligence », « Légendaire 2 ») tiennent sans coupure
	b.add_theme_stylebox_override("normal", U.box(c.darkened(0.35), c, 12, 2, 3))
	b.add_theme_stylebox_override("hover", U.box(c.darkened(0.15), c.lightened(0.3), 12, 3, 3))
	b.add_theme_stylebox_override("pressed", U.box(c.darkened(0.5), c.lightened(0.3), 12, 3, 3))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	return b


func _filter_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var tl := U.lbl(title, 17, U.C_DIM)
	tl.custom_minimum_size = Vector2(70, 0)
	tl.add_theme_font_size_override("font_size", 15)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(tl)
	_filters_box.add_child(row)
	return row


## Panneau repliable : rareté, types de bonus (multi-sélection), tri et réinitialisation.
func _build_filter_panel() -> void:
	# Rareté (avec le nombre de recettes concernées par les autres filtres)
	var rr := _filter_row("Rareté")
	var rc: Dictionary = {}
	for r: Dictionary in ProgressionManager.craft_recipes():
		if _passes(r, true, false):
			var k: String = ProgressionManager.recipe_rarity(r)
			rc[k] = int(rc.get(k, 0)) + 1
	var all_n: int = 0
	for k: String in rc.keys():
		all_n += int(rc[k])
	var ball := _chip_btn("Toutes %d" % all_n, _rar_filter == "", Color(0.95, 0.65, 0.30))
	ball.pressed.connect(func() -> void:
		_rar_filter = ""
		refresh())
	rr.add_child(ball)
	for rk: String in ItemRules.RARITY_ORDER:
		var col: Color = ItemRules.RARITY[rk]["color"]
		var b := _chip_btn("%s %d" % [ItemRules.RARITY[rk]["label"], int(rc.get(rk, 0))], _rar_filter == rk, col)
		b.add_theme_color_override("font_color", col.lightened(0.25))
		b.pressed.connect(func() -> void:
			_rar_filter = "" if _rar_filter == rk else rk
			refresh())
		rr.add_child(b)
	# Types de bonus : l'objet doit porter TOUS les bonus cochés
	var sr := _filter_row("Bonus")
	for k: String in ItemRules.STAT_KEYS:
		var on: bool = _stat_filter.has(k)
		var b := _chip_btn(String(ClassRules.STAT_LABEL.get(k, k)), on, Color(0.45, 0.80, 0.50), 17)
		b.pressed.connect(func() -> void:
			if _stat_filter.has(k):
				_stat_filter.erase(k)
			else:
				_stat_filter.append(k)
			refresh())
		sr.add_child(b)
	# Tri
	var tr := _filter_row("Tri")
	for so: Array in [["ready", "Prêts"], ["level", "Niveau"], ["rarity", "Rareté"], ["power", "Puiss."], ["name", "Nom"]]:
		var key: String = String(so[0])
		var b := _chip_btn(String(so[1]), _sort == key, Color(0.95, 0.65, 0.30), 17)
		b.tooltip_text = {"ready": "Fabricables d'abord", "level": "Niveau de la recette", "rarity": "Rareté", "power": "Puissance totale des bonus", "name": "Ordre alphabétique"}[key]
		b.pressed.connect(func() -> void:
			_sort = key
			refresh())
		tr.add_child(b)
	var dir := U.btn("▼" if _sort_desc else "▲", Color(0.95, 0.65, 0.30), 18, Vector2(56, 42))
	dir.tooltip_text = "Ordre décroissant" if _sort_desc else "Ordre croissant"
	dir.pressed.connect(func() -> void:
		_sort_desc = not _sort_desc
		refresh())
	tr.add_child(dir)
	var rz := U.btn("Réinit.", U.C_BORDER, 16, Vector2(110, 42))
	rz.disabled = _active_filter_count() == 0 and _sort == "ready" and not _sort_desc
	rz.pressed.connect(func() -> void:
		_rar_filter = ""
		_stat_filter = []
		_only_craftable = false
		_sort = "ready"
		_sort_desc = false
		refresh())
	tr.add_child(rz)


# ── Liste des recettes ──────────────────────────────────────────────────────
## Une recette passe-t-elle les filtres (catégorie, rareté, bonus, fabricables) ? Les deux
## drapeaux permettent de compter les résultats d'une famille de filtres sans elle-même.
func _passes(r: Dictionary, skip_rarity: bool = false, skip_craftable: bool = false) -> bool:
	if _filter != "all" and _category_of(r) != _filter:
		return false
	if not skip_rarity and _rar_filter != "" and ProgressionManager.recipe_rarity(r) != _rar_filter:
		return false
	if not _stat_filter.is_empty():
		var item: Dictionary = ProgressionManager.forged_item(r)
		for k: String in _stat_filter:
			if int(item.get(k, 0)) <= 0:
				return false
	if not skip_craftable and _only_craftable and not bool(ProgressionManager.craft_status(_save, r, _tier, _rar_for(r))["craftable"]):
		return false
	return true


func _visible_recipes() -> Array:
	var out: Array = []
	for r: Dictionary in ProgressionManager.craft_recipes():
		if not _passes(r):
			continue
		var st: Dictionary = ProgressionManager.craft_status(_save, r, _tier, _rar_for(r))
		out.append({"r": r, "st": st, "rar": ItemRules.RARITY_ORDER.find(ProgressionManager.recipe_rarity(r)),
			"pow": ItemRules.power(ProgressionManager.forged_item_ranked(r, _tier, _rar_for(r)))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var c: int = _cmp_rows(a, b)
		return c > 0 if _sort_desc else c < 0)
	return out


## Comparaison selon le tri choisi (<0 : a avant b). Égalités départagées par niveau puis nom.
func _cmp_rows(a: Dictionary, b: Dictionary) -> int:
	var c: int = 0
	match _sort:
		"ready":
			c = int(bool(b["st"]["craftable"])) - int(bool(a["st"]["craftable"]))
		"rarity":
			c = int(a["rar"]) - int(b["rar"])
		"power":
			c = int(a["pow"]) - int(b["pow"])
		"name":
			c = String(a["r"]["name"]).naturalnocasecmp_to(String(b["r"]["name"]))
	if c != 0:
		return c
	if _sort != "name":
		var lv: int = int(a["r"]["level"]) - int(b["r"]["level"])
		if lv != 0:
			return lv
	return String(a["r"]["name"]).naturalnocasecmp_to(String(b["r"]["name"]))


func _refresh_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)   # retrait immédiat : les nouveaux nœuds gardent leurs noms
		c.queue_free()
	_list_scroll.visible = true
	_hero_box.visible = false
	var old_hs: ScrollContainer = _hero_box.get_node_or_null("ForgeHeroScroll") as ScrollContainer
	if old_hs != null:
		_hero_scroll_v = old_hs.scroll_vertical
	for c in _hero_box.get_children():
		_hero_box.remove_child(c)
		c.queue_free()
	match _mode:
		"salvage":
			_refresh_broyage_list()
			return
		"upgrade", "fortify", "fusion":
			_refresh_upgrade_list()
			return
	if not _catalog:
		_refresh_hero_view()
		return
	var rows: Array = _visible_recipes()
	if rows.is_empty():
		_list_box.add_child(U.lbl("Aucune recette ne correspond.", 22, U.C_DIM))
		return
	if _selected == "" or not rows.any(func(x: Dictionary) -> bool: return String(x["r"]["name"]) == _selected):
		_selected = String(rows[0]["r"]["name"])
	for row: Dictionary in rows:
		_list_box.add_child(_recipe_row(row["r"], row["st"]))


func _recipe_row(r: Dictionary, st: Dictionary) -> Control:
	var ok: bool = bool(st["craftable"])
	var sel: bool = String(r["name"]) == _selected
	var item: Dictionary = ProgressionManager.forged_item_ranked(r, _tier, _rar_for(r))
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 98)
	b.focus_mode = Control.FOCUS_NONE
	var edge: Color = Color(0.45, 0.88, 0.50) if ok else Color(0.40, 0.30, 0.25)
	b.add_theme_stylebox_override("normal", U.box(Color(0.17, 0.13, 0.11) if sel else Color(0.13, 0.10, 0.09), Color(1.0, 0.75, 0.35) if sel else edge, 14, 3 if sel else 2, 10))
	b.add_theme_stylebox_override("hover", U.box(Color(0.20, 0.15, 0.12), Color(1.0, 0.85, 0.5), 14, 3, 10))
	b.add_theme_stylebox_override("pressed", U.box(Color(0.20, 0.15, 0.12), Color(1.0, 0.75, 0.35), 14, 3, 10))
	b.pressed.connect(func() -> void:
		if _selected != String(r["name"]):
			_rarity = ""
		_selected = String(r["name"])
		_message = ""
		refresh())
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.offset_top = 6
	h.offset_bottom = -6
	h.add_theme_constant_override("separation", 14)
	b.add_child(h)
	h.add_child(_vig(item, 76.0, {"rank": _tier if _tier > 1 else 0}))
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 2)
	h.add_child(info)
	var nm := U.lbl(String(r["name"]), 23, ItemRules.rarity_color(item).lightened(0.25))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(nm)
	var sub := U.lbl("%s · niv. %d · %s" % [ItemRules.rarity_label(item), int(r["level"]), ItemRules.stat_line(item)], 17, U.C_DIM)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(sub)
	# Coûts
	var costs := VBoxContainer.new()
	costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	costs.alignment = BoxContainer.ALIGNMENT_CENTER
	costs.add_theme_constant_override("separation", 2)
	h.add_child(costs)
	var res: Dictionary = ProgressionManager.resources(_save)
	var line1 := HBoxContainer.new()
	line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line1.add_theme_constant_override("separation", 10)
	line1.alignment = BoxContainer.ALIGNMENT_END
	costs.add_child(line1)
	for k: String in st["cost"].keys():
		var have: int = int(res.get(k, 0))
		var need: int = int(st["cost"][k])
		var l: HBoxContainer = _res_label(k, "%d/%d" % [have, need], U.C_GOOD if have >= need else U.C_BAD, 19, 24.0)
		l.tooltip_text = _res_text(k)
		line1.add_child(l)
	if int(st["gold"]) > 0:
		var g := U.lbl("🪙 %d" % int(st["gold"]), 19, U.C_GOOD if int(st["gold_missing"]) == 0 else U.C_BAD)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line1.add_child(g)
	var state := U.lbl("✓ Fabricable" if ok else "✗ Manque des ressources", 17, U.C_GOOD if ok else U.C_BAD)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	costs.add_child(state)
	return b


# ── FORGER : héros, silhouette, propositions ────────────────────────────────
## Ordre d'affichage des héros : équipe d'abord, puis les autres héros débloqués.
func _heroes() -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in _save.get("team", []):
		var c: String = String(m.get("classe", ""))
		if c != "" and not out.has(c):
			out.append(c)
	for c: String in ProgressionManager.unlocked_class_names(_save):
		if not out.has(c):
			out.append(c)
	return out


## Disposition de la silhouette : colonne gauche, colonne droite.
const DOLL_LEFT: Array[String] = ["casque", "boucle_oreille", "arme", "gants", "bague"]
const DOLL_RIGHT: Array[String] = ["collier", "cape", "armure", "bouclier", "bottes"]


func _refresh_hero_view() -> void:
	var heroes: Array[String] = _heroes()
	if heroes.is_empty():
		_list_box.add_child(U.lbl("Aucun héros débloqué.", 22, U.C_DIM))
		return
	if not heroes.has(_hero):
		_hero = heroes[0]
	_list_scroll.visible = false
	_hero_box.visible = true
	# Héros : colonne qui défile seule
	var hs := ScrollContainer.new()
	hs.name = "ForgeHeroScroll"
	TouchScroll.install(hs)
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hs.custom_minimum_size = Vector2(132, 0)
	hs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_box.add_child(hs)
	var col := VBoxContainer.new()
	col.name = "ForgeHeroes"
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(118, 0)
	hs.add_child(col)
	col.add_child(U.lbl("HÉROS", 15, U.C_DIM))
	for cl: String in heroes:
		col.add_child(_hero_button(cl))
	var keep: int = _hero_scroll_v
	(func() -> void: hs.scroll_vertical = keep).call_deferred()
	# Silhouette : fixe
	var doll: Control = _doll()
	doll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_box.add_child(doll)


func _hero_button(cl: String) -> Control:
	var on: bool = cl == _hero
	var b := Button.new()
	b.name = "Hero_" + cl
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(118, 92)
	var edge: Color = Color(1.0, 0.75, 0.35) if on else Color(0.45, 0.33, 0.25)
	for st: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, U.box(Color(0.22, 0.16, 0.11) if on else Color(0.13, 0.10, 0.09), edge, 14, 3 if on else 2, 4))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)
	var pic: Control = U.portrait(cl, 54.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	var nl := U.lbl(cl, 15, U.C_TXT if on else U.C_DIM)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var n: int = _advisor.ready_count(cl)
	if n > 0:
		var bp: PanelContainer = ForgeIcons._badge(str(n), Color(1, 1, 1), 15, Color(0.18, 0.62, 0.36, 0.95))
		bp.name = "Ready"
		bp.tooltip_text = "%d emplacement(s) : un objet meilleur est forgeable tout de suite" % n
		ForgeIcons._place(b, bp, Control.PRESET_TOP_RIGHT, -5, 5)
	b.pressed.connect(func() -> void:
		_hero = cl
		_prio_edit = false
		_message = ""
		var ti: int = _team_index(cl)
		if ti >= 0:
			_member = ti
		refresh())
	return b


func _team_index(cl: String) -> int:
	var team: Array = _save.get("team", [])
	for i: int in range(team.size()):
		if String(team[i].get("classe", "")) == cl:
			return i
	return -1


func _doll() -> Control:
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, _hero)
	var panel := PanelContainer.new()
	panel.name = "ForgeDoll"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", U.box(Color(0.10, 0.08, 0.07, 0.85), Color(0.50, 0.36, 0.22), 16, 2, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	h.add_child(left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	h.add_child(mid)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	h.add_child(right)
	for sl: String in DOLL_LEFT:
		left.add_child(_slot_button(sl, eq))
	for sl: String in DOLL_RIGHT:
		right.add_child(_slot_button(sl, eq))
	# Centre : nom, voie, priorités, portrait
	var lvl: int = ProgressionManager.member_level(_save, _hero)
	var nm := U.lbl(_hero, 28, Color(1.0, 0.85, 0.55), true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(nm)
	var voie: String = Voies.main(_save, _hero)
	var sub := U.lbl("niveau %d%s" % [lvl, (" · voie %s" % Voies.voie_name(_hero, voie)) if voie != "" else ""], 17, U.C_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(sub)
	var prio: Array[String] = ForgeAdvisor.priorities(_save, _hero)
	var pr := HFlowContainer.new()
	pr.name = "ForgePrio"
	pr.alignment = FlowContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("h_separation", 6)
	pr.add_theme_constant_override("v_separation", 6)
	mid.add_child(pr)
	if _prio_edit:
		for k: String in ItemRules.STAT_KEYS:
			var on: bool = prio.has(k)
			var pb := _chip_btn(String(ItemRules.STAT_NAME[k]), on, Color(0.45, 0.80, 1.0), 16)
			pb.name = "Prio_" + k
			pb.size_flags_horizontal = Control.SIZE_FILL
			pb.custom_minimum_size = Vector2(118, 40)
			pb.pressed.connect(func() -> void:
				ForgeAdvisor.toggle_priority(_save, _hero, k)
				ProgressionManager.write_save(_slot, _save)
				refresh())
			pr.add_child(pb)
		var ok := U.btn("OK", Color(0.45, 0.88, 0.50), 16, Vector2(70, 40))
		ok.name = "PrioDone"
		ok.pressed.connect(func() -> void:
			_prio_edit = false
			refresh())
		pr.add_child(ok)
		var help := U.lbl("Jusqu'à %d caractéristiques : elles comptent triple pour classer et comparer les objets." % ForgeAdvisor.MAX_PRIO, 15, U.C_DIM)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(help)
	else:
		pr.add_child(U.lbl("Priorités :", 16, U.C_DIM))
		for k: String in prio:
			pr.add_child(U.chip(String(ItemRules.STAT_NAME[k]), Color(0.45, 0.80, 1.0), 16))
		var eb := U.btn("Modifier", U.C_BORDER, 15, Vector2(96, 36))
		eb.name = "PrioEdit"
		eb.pressed.connect(func() -> void:
			_prio_edit = true
			refresh())
		pr.add_child(eb)
	# Le héros en entier, debout sur un socle lumineux
	var stage := Control.new()
	stage.name = "HeroStage"
	stage.custom_minimum_size = Vector2(0, 170.0 if _prio_edit else 300.0)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(stage)
	var halo := TextureRect.new()
	halo.texture = _halo_tex()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	halo.anchor_top = 0.78
	halo.offset_left = 40
	halo.offset_right = -40
	stage.add_child(halo)
	if Portraits.HERO_ART.has(_hero):
		var preview := HeroEquipmentPreview.new()
		preview.name = "HeroBody"
		stage.add_child(preview)
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.setup(_hero, eq)
	else:
		var body := TextureRect.new()
		body.name = "HeroBody"
		body.texture = Portraits.get_texture({"classe": _hero, "team": "player", "entity_type": "Player"})
		body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(body)
	var leg := HBoxContainer.new()
	leg.alignment = BoxContainer.ALIGNMENT_CENTER
	leg.add_theme_constant_override("separation", 10)
	mid.add_child(leg)
	for rk: String in ItemRules.RARITY_ORDER:
		leg.add_child(U.lbl("● " + String(ItemRules.RARITY[rk]["label"]), 14, (ItemRules.RARITY[rk]["color"] as Color).lightened(0.2)))
	return panel


## Ellipse dorée floue posée sous les pieds du héros.
static var _halo: Texture2D
static func _halo_tex() -> Texture2D:
	if _halo == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.72, 0.32, 0.55))
		g.set_color(1, Color(1.0, 0.55, 0.20, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 128
		gt.height = 128
		_halo = gt
	return _halo


func _slot_style(b: Button, caption: Label, on: bool) -> void:
	var edge: Color = Color(1.0, 0.78, 0.35) if on else Color(0, 0, 0, 0)
	for st: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, U.box(Color(0.30, 0.22, 0.12, 0.65) if on else Color(0, 0, 0, 0), edge, 14, 3, 2))
	caption.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45) if on else U.C_DIM)
	if on:
		_selected_case = b
		_selected_caption = caption


func _slot_button(sl: String, eq: Dictionary) -> Control:
	var on: bool = sl == _gear_slot
	var it: Dictionary = eq.get(sl, {})
	var b := Button.new()
	b.name = "Slot_" + sl
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(108, 104)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)
	var ready: bool = _advisor.slot_ready(_hero, sl)
	var vg: Control = ForgeIcons.item_vignette(it, 78.0, {"corner": "▲" if ready else ""}) if not it.is_empty() \
		else ForgeIcons.empty_vignette(sl, 78.0, {"corner": "▲" if ready else ""})
	vg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(vg)
	var l := U.lbl(GearUi.slot_label(sl).to_upper() if sl != "boucle_oreille" else "BOUCLE", 13)
	_slot_style(b, l, on)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.tooltip_text = "%s : %s%s" % [GearUi.slot_label(sl), String(it.get("name", "vide")), "\n▲ un objet meilleur est forgeable" if ready else ""]
	if not it.is_empty():
		b.tooltip_text += "\nAppui long pour voir l’objet et sa panoplie"
		var timer := Timer.new()
		timer.name = "InspectTimer"
		timer.one_shot = true
		timer.wait_time = 0.48
		timer.ignore_time_scale = true
		b.add_child(timer)
		b.button_down.connect(func() -> void:
			b.set_meta("inspected", false)
			timer.start())
		b.button_up.connect(timer.stop)
		b.mouse_exited.connect(timer.stop)
		timer.timeout.connect(func() -> void:
			if b.is_visible_in_tree() and not b.is_queued_for_deletion():
				b.set_meta("inspected", true)
				_inspect_worn(sl))
	b.pressed.connect(func() -> void:
		if b.get_meta("inspected", false) or _gear_slot == sl:
			return
		# Changer de case ne doit pas reconstruire le modèle équipé.
		if is_instance_valid(_selected_case):
			_slot_style(_selected_case, _selected_caption, false)
		_slot_style(b, l, true)
		_gear_slot = sl
		_message = ""
		_refresh_detail())
	return b


func _input(event: InputEvent) -> void:
	if is_instance_valid(_inspection) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_inspection()


func _close_inspection() -> void:
	if is_instance_valid(_inspection):
		_inspection.hide()
		_inspection.queue_free()
		_inspection = null


func _info_line(parent: Control, text: String, color: Color = U.C_TXT, px: int = 20) -> void:
	if text.is_empty():
		return
	var line := U.lbl(text, px, color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)


func _bonus_text(stats: Dictionary, fx: Dictionary) -> String:
	var parts := ItemRules.fx_lines(fx)
	var stats_text := ItemRules.stat_line(stats)
	if not stats_text.is_empty():
		parts.push_front(stats_text)
	return "  ·  ".join(parts)


func _inspect_worn(sl: String) -> void:
	if is_instance_valid(_inspection):
		return
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, _hero)
	var it: Dictionary = eq.get(sl, {})
	if it.is_empty():
		return
	var accent := ItemRules.rarity_color(it).lightened(0.25)
	var green := Color("#91e4aa")
	var gold := Color("#f6cb80")
	_inspection = ColorRect.new()
	_inspection.name = "WornInspect"
	_inspection.color = Color(0.02, 0.015, 0.02, 0.78)
	_inspection.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_inspection)
	_inspection.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Recentrer la fiche après le calcul des tailles minimales et à chaque redimensionnement.
	var center := CenterContainer.new()
	_inspection.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "WornPanel"
	panel.add_theme_stylebox_override("panel", U.box(Color("#1e191a"), accent, 18, 2, 22))
	panel.custom_minimum_size = Vector2(760, 550)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	content.add_child(top)
	top.add_child(_vig(it, 84))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_info_line(title, ItemRules.display_name(it), accent, 25)
	_info_line(title, "%s  ·  %s  ·  %s  ·  Niv. %d" % [_hero, GearUi.slot_label(sl),
		ItemRules.rarity_label(it), int(it.get("level", 0))], U.C_DIM, 17)
	var done := U.btn("FERMER", Color("#916337"), 18, Vector2(138, 56))
	done.name = "CloseInspect"
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(_close_inspection)
	top.add_child(done)
	content.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	TouchScroll.install(scroll)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 13)
	scroll.add_child(lines)
	_info_line(lines, ItemRules.stat_line(it))
	var effect := String(it.get("effect", ""))
	var effects := ItemRules.fx_lines(ItemRules.parse_effect(effect))
	_info_line(lines, "  ·  ".join(effects) if not effects.is_empty() else effect, accent)
	var progress := ItemRules.set_progress(it, eq)
	if progress.is_empty():
		_info_line(lines, "Cet objet ne fait partie d’aucune panoplie.", U.C_DIM)
		return
	lines.add_child(HSeparator.new())
	var count: int = progress.pieces.size()
	_info_line(lines, "%s  ·  %d %s" % [progress.label, count, "pièce portée" if count == 1 else "pièces portées"], gold, 23)
	_info_line(lines, "  ·  ".join(progress.pieces), U.C_DIM, 17)
	var active := _bonus_text(progress.active.stats, progress.active.fx)
	if active.is_empty():
		_info_line(lines, "Aucun bonus de panoplie actif", U.C_DIM)
	else:
		_info_line(lines, "Cumul actif   " + active, green)
	var tiers: Array = progress.bonus.keys()
	tiers.sort()
	for need: int in tiers:
		var tier: Dictionary = progress.bonus[need]
		var missing := need - count
		var state := "Actif" if missing <= 0 else ("Encore 1 pièce" if missing == 1 else "Encore %d pièces" % missing)
		_info_line(lines, "%d pièces  ·  %s  —  %s" % [need, state, _bonus_text(tier, tier.get("fx", {}))],
			green if missing <= 0 else gold, 18)


## Lignes « Force 24 → 31 ▲ +7 » : les caractéristiques qui bougent, priorités d'abord.
func _delta_grid(item: Dictionary, cur: Dictionary, prio: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var keys: Array[String] = []
	for k: String in prio:
		keys.append(k)
	for k: String in ItemRules.STAT_KEYS:
		if not keys.has(k):
			keys.append(k)
	for k: String in keys:
		var nv: int = int(item.get(k, 0))
		var cv: int = int(cur.get(k, 0))
		if nv == 0 and cv == 0:
			continue
		var d: int = nv - cv
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", U.box(Color(0.16, 0.12, 0.10), Color(0.45, 0.80, 1.0) if prio.has(k) else Color(0.30, 0.24, 0.20), 10, 2 if prio.has(k) else 1, 4))
		var cv_box := VBoxContainer.new()
		cv_box.add_theme_constant_override("separation", -2)
		cell.add_child(cv_box)
		cv_box.add_child(U.lbl(String(ItemRules.STAT_NAME[k]) + ("  ★" if prio.has(k) else ""), 14, U.C_DIM))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		cv_box.add_child(line)
		line.add_child(U.lbl("%d → %d" % [cv, nv], 17, U.C_TXT))
		line.add_child(U.lbl(("▲ +%d" % d) if d > 0 else (("▼ %d" % d) if d < 0 else "="), 16, U.C_GOOD if d > 0 else (U.C_BAD if d < 0 else U.C_DIM)))
		g.add_child(cell)
	return g


func _verdict(sug: Dictionary, cur: Dictionary, prio: Array) -> String:
	var ups: PackedStringArray = []
	var downs: PackedStringArray = []
	var item: Dictionary = sug["item"]
	for k: String in ItemRules.STAT_KEYS:
		var d: int = int(item.get(k, 0)) - int(cur.get(k, 0))
		if d > 0 and prio.has(k):
			ups.append("%s +%d" % [ItemRules.STAT_NAME[k], d])
		elif d < 0:
			downs.append("%s %d" % [ItemRules.STAT_NAME[k], d])
	var w: Dictionary = ForgeAdvisor.weights_for(prio)
	var cs: float = ForgeAdvisor.score(cur, w)
	var gain_txt: String = "nouvel objet" if cur.is_empty() else ("+%d %% selon vos priorités" % int(round(float(sug["gain"]) / maxf(cs, 1.0) * 100.0)) if float(sug["gain"]) > 0 else "pas mieux selon vos priorités")
	var t: String = gain_txt
	if not ups.is_empty():
		t += " · " + ", ".join(ups)
	if not downs.is_empty():
		t += " · en baisse : " + ", ".join(downs)
	return t


const SUG_LABEL := {"now": ["PRÊT À FORGER", Color(0.45, 0.88, 0.50)], "next": ["PROCHAIN PALIER", Color(0.78, 0.55, 1.0)],
	"voie": ["AUTRE VOIE", Color(0.40, 0.80, 0.95)]}


func _refresh_suggestions() -> void:
	var prio: Array[String] = ForgeAdvisor.priorities(_save, _hero)
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, _hero)
	var cur: Dictionary = eq.get(_gear_slot, {})
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_detail_box.add_child(head)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", -2)
	head.add_child(tv)
	tv.add_child(U.lbl(GearUi.slot_label(_gear_slot).to_upper(), 24, Color(1.0, 0.82, 0.45), true))
	if cur.is_empty():
		tv.add_child(U.lbl("Porté : rien", 16, U.C_DIM))
	else:
		var inspect := U.btn("Voir  ·  " + ItemRules.display_name(cur), Color("#50749b"), 16, Vector2(0, 48))
		inspect.name = "InspectWorn"
		inspect.clip_text = true
		inspect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		inspect.pressed.connect(_inspect_worn.bind(_gear_slot))
		tv.add_child(inspect)
	var n_cat: int = ForgeAdvisor.recipes_for_slot(_gear_slot).size()
	var cat := U.btn("Tout le catalogue (%d)" % n_cat, Color(0.95, 0.65, 0.30), 16, Vector2(0, 46))
	cat.name = "OpenCatalog"
	cat.pressed.connect(_open_catalog)
	head.add_child(cat)
	var sugs: Array = _advisor.suggestions(_hero, _gear_slot)
	if sugs.is_empty():
		var e := U.lbl("Rien de mieux à forger pour cet emplacement selon les priorités de %s. Le catalogue complet reste disponible." % _hero, 18, U.C_DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(460, 0)
		_detail_box.add_child(e)
	for sug: Dictionary in sugs:
		_detail_box.add_child(_suggestion_card(sug, cur, prio))
	_add_message()


func _suggestion_card(sug: Dictionary, cur: Dictionary, prio: Array) -> Control:
	var kind: String = String(sug["kind"])
	var r: Dictionary = sug["recipe"]
	var tier: int = int(sug["tier"])
	var item: Dictionary = sug["item"]
	var st: Dictionary = sug["st"]
	var lab: Array = SUG_LABEL[kind]
	var kc: Color = lab[1]
	var card := PanelContainer.new()
	card.name = "Sug_" + kind
	card.add_theme_stylebox_override("panel", U.box(Color(0.13, 0.10, 0.09, 0.95), kc if kind == "now" else kc.darkened(0.35), 16, 3 if kind == "now" else 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(_vig(item, 76.0, {"rank": tier}))
	var iv := VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.add_theme_constant_override("separation", -2)
	h.add_child(iv)
	var title: String = String(lab[0])
	if kind == "voie":
		title = ("POUR LA VOIE %s" % _advisor.alt_label(_hero).to_upper()) if _advisor.other_voie(_hero) != "" else "OPTION POLYVALENTE"
	iv.add_child(U.lbl(title, 14, kc, true))
	var nm := U.lbl(String(r["name"]), 22, ItemRules.rarity_color(item).lightened(0.25), true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	iv.add_child(nm)
	var matl: String = ItemRules.material_label(item)
	iv.add_child(U.lbl("%s%s · rang %d · niveau %d" % [ItemRules.rarity_label(item), (" · " + matl) if matl != "" else "", tier, int(item.get("level", 1))], 15, U.C_DIM))
	v.add_child(_delta_grid(item, cur, prio))
	var fx: Array[String] = ItemRules.fx_lines(ItemRules.parse_effect(String(item.get("effect", ""))))
	for l: String in fx:
		v.add_child(U.lbl("✦ " + l, 15, Color(0.78, 0.68, 1.0)))
	var vd := U.lbl("Verdict : " + _verdict(sug, cur, prio), 16, U.C_TXT)
	vd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(vd)
	# Coût
	var costs := HFlowContainer.new()
	costs.add_theme_constant_override("h_separation", 6)
	costs.add_theme_constant_override("v_separation", 4)
	v.add_child(costs)
	var res: Dictionary = ProgressionManager.resources(_save)
	for k: String in (st["cost"] as Dictionary).keys():
		var have: int = int(res.get(k, 0))
		var need: int = int(st["cost"][k])
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", U.box(Color(0.10, 0.22, 0.14) if have >= need else Color(0.25, 0.10, 0.10), U.C_GOOD.darkened(0.3) if have >= need else U.C_BAD.darkened(0.3), 10, 1, 3))
		chip.add_child(_res_label(k, "%s %d/%d" % [_res_text(k), have, need], U.C_GOOD if have >= need else U.C_BAD, 15, 24.0))
		costs.add_child(chip)
	if int(st["gold"]) > 0:
		costs.add_child(U.chip("🪙 %d" % int(st["gold"]), U.C_GOOD if int(st["gold_missing"]) == 0 else U.C_BAD, 15))
	var craftable: bool = bool(st["craftable"])
	var lvl: int = ProgressionManager.member_level(_save, _hero)
	if not craftable:
		var parts: PackedStringArray = []
		for k: String in (st["missing"] as Dictionary).keys():
			parts.append("%d %s (%s)" % [int(st["missing"][k]), _res_text(k), ForgeAdvisor.where_to_find(k)])
		if int(st["gold_missing"]) > 0:
			parts.append("%d or" % int(st["gold_missing"]))
		var ml := U.lbl("Il manque : " + " · ".join(parts), 15, Color(1.0, 0.70, 0.62))
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ml)
	if int(item.get("level", 1)) > lvl:
		v.add_child(U.lbl("%s doit atteindre le niveau %d pour le porter." % [_hero, int(item.get("level", 1))], 15, Color(1.0, 0.8, 0.4)))
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 8)
	v.add_child(br)
	if craftable:
		var b1 := U.btn("⚒  FORGER", Color(0.95, 0.65, 0.30), 18, Vector2(0, 50))
		b1.name = "SugForge_" + kind
		b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b1.pressed.connect(func() -> void: _forge_for_hero(String(r["name"]), tier, false, String(sug.get("rarity", ""))))
		br.add_child(b1)
		var b2 := U.btn("⚒  FORGER ET ÉQUIPER", Color(0.45, 0.80, 0.50), 18, Vector2(0, 50))
		b2.name = "SugEquip_" + kind
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.disabled = int(item.get("level", 1)) > lvl
		b2.pressed.connect(func() -> void: _forge_for_hero(String(r["name"]), tier, true, String(sug.get("rarity", ""))))
		br.add_child(b2)
	else:
		var fusable: Dictionary = _fusion_fix(st)
		if not fusable.is_empty():
			var fb := U.btn("Fondre %d × %s R%d → R%d" % [ProgressionManager.FUSE_RATIO * int(fusable["n"]), String(fusable["res"]), int(fusable["tier"]) - 1, int(fusable["tier"])], Color(0.95, 0.82, 0.35), 16, Vector2(0, 46))
			fb.name = "SugFuse_" + kind
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fb.pressed.connect(func() -> void: _do_fuse(String(fusable["res"]), int(fusable["tier"]) - 1, int(fusable["n"])))
			br.add_child(fb)
		var see := U.btn("Voir dans le catalogue", U.C_BORDER, 16, Vector2(0, 46))
		see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		see.pressed.connect(func() -> void:
			_open_catalog()
			_selected = String(r["name"])
			_tier = tier
			_rarity = String(sug.get("rarity", ""))
			refresh())
		br.add_child(see)
	return card


## Une ressource manquante qu'une fusion suffirait à fournir : {res, tier (visé), n (fusions)} ou {}.
func _fusion_fix(st: Dictionary) -> Dictionary:
	if int(st["gold_missing"]) > 0 or (st["missing"] as Dictionary).size() != 1:
		return {}
	var k: String = (st["missing"] as Dictionary).keys()[0]
	if not k.contains("@"):
		return {}
	var name: String = k.split("@")[0]
	var tier: int = int(k.split("@")[1])
	var n: int = int(st["missing"][k])
	var below: int = int(ProgressionManager.resources(_save).get(ProgressionManager.res_key(name, tier - 1), 0))
	var gold_need: int = ProgressionManager.fuse_gold(tier) * n + int(st["gold"])
	if below >= ProgressionManager.FUSE_RATIO * n and ProgressionManager.gold(_save) >= gold_need:
		return {"res": name, "tier": tier, "n": n}
	return {}


func _do_fuse(res_name: String, from_tier: int, times: int) -> void:
	var made: int = 0
	var err: String = ""
	for _i: int in range(times):
		err = ProgressionManager.fuse_resource(_save, res_name, from_tier)
		if err != "":
			break
		made += 1
	_message_ok = made > 0
	_message = ("Fusion : %d × %s R%d obtenu(s)." % [made, res_name, from_tier + 1]) if made > 0 else err
	if made > 0:
		Sfx.play("fuse")
		ProgressionManager.write_save(_slot, _save)
		crafted.emit()
	refresh()


## Rareté utilisée pour une recette dans la liste : la rareté choisie pour la recette ouverte,
## la rareté naturelle pour les autres.
func _rar_for(r: Dictionary) -> String:
	return _rarity if String(r["name"]) == _selected else ""


func _open_catalog() -> void:
	_catalog = true
	_message = ""
	_filter = _gear_slot if CATEGORIES.any(func(c: Array) -> bool: return String(c[0]) == _gear_slot) else "all"
	var ti: int = _team_index(_hero)
	if ti >= 0:
		_member = ti
	refresh()


## Forge `recipe_name` au rang `tier` ; `equip` : l'équipe aussitôt sur le héros choisi.
func _forge_for_hero(recipe_name: String, tier: int, equip: bool, rarity: String = "") -> void:
	var err: String = ProgressionManager.craft_item(_save, recipe_name, tier, rarity)
	if err == "" and equip:
		var idx: int = (_save.get("inventory", []) as Array).size() - 1
		var eq_err: String = ProgressionManager.equip_hero_item(_save, _hero, idx)
		if eq_err != "":
			err = "Objet forgé (dans le sac) mais non équipé : %s" % eq_err
	var ok_msg: String = ("%s forgé et équipé sur %s !" % [recipe_name, _hero]) if equip else ("%s forgé (dans le sac)." % recipe_name)
	_after_craft(err, ok_msg)


# ── BROYER ──────────────────────────────────────────────────────────────────
## Un objet du sac est-il protégé des sélections rapides (fortifié) ?
func _protected(it: Dictionary) -> bool:
	return not Shards.lines_of(it).is_empty() or not Shards.pierre_of(it).is_empty()


func _broy_has(it: Dictionary) -> bool:
	for x: Dictionary in _broy:
		if is_same(x, it):
			return true
	return false


func _broy_toggle(it: Dictionary) -> void:
	for i: int in range(_broy.size()):
		if is_same(_broy[i], it):
			_broy.remove_at(i)
			return
	_broy.append(it)


## L'objet est-il moins bon que ce que portent TOUS les héros qui ont cet emplacement équipé ?
func _worse_than_worn(it: Dictionary) -> bool:
	var sl: String = ProgressionManager.slot_for_type(String(it.get("type", "")))
	var p: int = ItemRules.power(it)
	var seen: bool = false
	for cl: String in ProgressionManager.unlocked_class_names(_save):
		var w: Dictionary = ProgressionManager.hero_equipment(_save, cl).get(sl, {})
		if w.is_empty():
			return false
		seen = true
		if ItemRules.power(w) <= p:
			return false
	return seen


func _broy_select(rule: String) -> void:
	_broy = []
	_broy_confirm = false
	if rule != "none":
		for it: Dictionary in _save.get("inventory", []):
			if _protected(it):
				continue
			var r: String = String(it.get("rarity", "commun"))
			if (rule == "commun" and r == "commun") or (rule == "rare" and r == "rare") or (rule == "worse" and _worse_than_worn(it)):
				_broy.append(it)
	_message = ""
	refresh()


func _refresh_broyage_list() -> void:
	var inv: Array = _save.get("inventory", [])
	# objets disparus du sac
	_broy = _broy.filter(func(x: Dictionary) -> bool: return inv.any(func(y: Dictionary) -> bool: return is_same(x, y)))
	var bar := HFlowContainer.new()
	bar.name = "BroyQuick"
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 6)
	_list_box.add_child(bar)
	bar.add_child(U.lbl("SÉLECTIONNER", 15, U.C_DIM))
	for q: Array in [["commun", "Tout le Commun", ItemRules.RARITY["commun"]["color"]], ["rare", "Tout le Rare", ItemRules.RARITY["rare"]["color"]],
			["worse", "Moins bons que l'équipé", Color(0.95, 0.65, 0.30)], ["none", "Aucun", U.C_BORDER]]:
		var rule: String = String(q[0])
		var b := U.btn(String(q[1]), q[2], 16, Vector2(0, 42))
		b.name = "BroySel_" + rule
		b.pressed.connect(func() -> void: _broy_select(rule))
		bar.add_child(b)
	if inv.is_empty():
		var e := U.lbl("Le sac est vide : gagnez des combats pour récupérer de l'équipement.", 19, U.C_DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list_box.add_child(e)
		return
	var rows: Array = inv.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = ItemRules.RARITY_ORDER.find(String(a.get("rarity", "commun")))
		var rb: int = ItemRules.RARITY_ORDER.find(String(b.get("rarity", "commun")))
		if ra != rb:
			return ra < rb
		return int(a.get("level", 0)) < int(b.get("level", 0)))
	var grid := GridContainer.new()
	grid.name = "BroyGrid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_list_box.add_child(grid)
	for it: Dictionary in rows:
		grid.add_child(_broy_cell(it))
	var foot := U.lbl("Toucher un objet pour le cocher. Les objets fortifiés (❖) ne sont jamais pris par les sélections rapides.", 15, U.C_DIM)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_box.add_child(foot)


func _broy_cell(it: Dictionary) -> Control:
	var on: bool = _broy_has(it)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(118, 140)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edge: Color = Color(1.0, 0.50, 0.42) if on else Color(0.30, 0.24, 0.20)
	for st: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, U.box(Color(0.30, 0.10, 0.09, 0.95) if on else Color(0.12, 0.09, 0.08, 0.9), edge, 12, 3 if on else 1, 4))
	b.tooltip_text = GearUi.item_text(it)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)
	var vg: Control = ForgeIcons.item_vignette(it, 84.0, {"corner": "✓" if on else ""})
	vg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(vg)
	var nl := U.lbl(String(it.get("name", "?")), 13, ItemRules.rarity_color(it).lightened(0.3))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.max_lines_visible = 2
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	b.pressed.connect(func() -> void:
		_broy_toggle(it)
		_broy_confirm = false
		_message = ""
		refresh())
	return b


func _refresh_broyage_detail() -> void:
	_detail_box.add_child(U.lbl("BROYAGE · %d OBJET%s" % [_broy.size(), "S" if _broy.size() > 1 else ""], 24, Color(1.0, 0.62, 0.52), true))
	if _broy.is_empty():
		var e := U.lbl("Cochez des objets du sac (ou utilisez une sélection rapide) pour voir ce qu'ils rapportent.", 18, U.C_DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(460, 0)
		_detail_box.add_child(e)
		_add_message()
		return
	var total: int = 0
	var pool: Array[String] = []
	var bonus: Dictionary = {}
	var prot: int = 0
	for it: Dictionary in _broy:
		var pv: Dictionary = ProgressionManager.salvage_preview(it)
		total += int(pv["total"])
		for r: Variant in pv["pool"]:
			if not pool.has(String(r)):
				pool.append(String(r))
		if String(pv["bonus"]) != "":
			bonus[String(pv["bonus"])] = int(bonus.get(String(pv["bonus"]), 0)) + 1
		if _protected(it):
			prot += 1
	_detail_box.add_child(U.lbl("Vous récupérez environ :", 17, U.C_DIM))
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 10)
	_detail_box.add_child(g)
	g.add_child(U.lbl("≈ %d ressources parmi" % total, 20, U.C_TXT))
	for r: String in pool:
		var ic: TextureRect = _res_icon(r, 40.0)
		ic.tooltip_text = r
		g.add_child(ic)
	for k: String in bonus.keys():
		_detail_box.add_child(_res_label(k, "+%d %s (rang des objets améliorés)" % [int(bonus[k]), _res_text(k)], U.C_GOOD, 18, 32.0))
	var lst := U.lbl(", ".join(PackedStringArray(_broy.map(func(x: Dictionary) -> String: return String(x.get("name", "?"))))), 15, U.C_DIM)
	lst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lst.custom_minimum_size = Vector2(460, 0)
	_detail_box.add_child(lst)
	if prot > 0:
		_detail_box.add_child(U.lbl("⚠ %d objet(s) fortifié(s) : leurs éclats seront perdus." % prot, 16, Color(1.0, 0.75, 0.45)))
	_actions.add_child(U.lbl("Les objets broyés sont détruits.", 16, Color(1.0, 0.65, 0.55)))
	var bb := U.btn(("⚠  CONFIRMER : BROYER %d OBJET%s" if _broy_confirm else "⚒  BROYER %d OBJET%s") % [_broy.size(), "S" if _broy.size() > 1 else ""],
		Color(1.0, 0.50, 0.42), 22, Vector2(0, 60))
	bb.name = "BroyGo"
	bb.pressed.connect(func() -> void:
		if not _broy_confirm:
			_broy_confirm = true
			refresh()
			return
		var r: Dictionary = ProgressionManager.salvage_many(_save, _broy.duplicate())
		_broy = []
		_broy_confirm = false
		var parts: PackedStringArray = []
		for k: String in (r["gains"] as Dictionary).keys():
			parts.append("%s +%d" % [_res_text(k), int(r["gains"][k])])
		_message_ok = int(r["count"]) > 0
		_message = ("⚒ %d objet(s) broyé(s) : %s" % [int(r["count"]), " · ".join(parts)]) if int(r["count"]) > 0 else "Rien n'a été broyé."
		if int(r["count"]) > 0:
			Sfx.play("forge")
			ProgressionManager.write_save(_slot, _save)
			crafted.emit()
		refresh())
	_actions.add_child(bb)
	_add_message()


func _refresh_detail() -> void:
	for c in _detail_box.get_children():
		_detail_box.remove_child(c)   # retrait immédiat : les nouveaux nœuds gardent leurs noms
		c.queue_free()
	for c in _actions.get_children():
		_actions.remove_child(c)   # retrait immédiat : les nouveaux nœuds gardent leurs noms
		c.queue_free()
	match _mode:
		"salvage":
			_refresh_broyage_detail()
			return
		"upgrade":
			_refresh_upgrade_detail()
			return
		"fortify":
			_refresh_fortify_detail()
			return
		"fusion":
			_refresh_fusion_detail()
			return
	if not _catalog:
		_refresh_suggestions()
		return
	var r: Dictionary = ProgressionManager.craft_recipe(_selected)
	if r.is_empty():
		_detail_box.add_child(U.lbl("Sélectionnez une recette.", 22, U.C_DIM))
		return
	var st: Dictionary = ProgressionManager.craft_status(_save, r, _tier, _rarity)
	var item: Dictionary = ProgressionManager.forged_item_ranked(r, _tier, _rarity)
	var rc: Color = ItemRules.rarity_color(item)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_detail_box.add_child(head)
	head.add_child(_vig(item, 96.0, {"rank": _tier}))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var nm := U.lbl(String(r["name"]), 30, rc.lightened(0.2), true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(nm)
	var matl: String = ItemRules.material_label(item)
	hv.add_child(U.lbl("%s%s · niveau %d · %s · rang %d" % [r["type"], (" · " + matl) if matl != "" else "", int(r["level"]), ItemRules.rarity_label(item), _tier], 17, U.C_DIM))

	# Rang de fabrication : 1..10 (ressources de ce rang)
	_detail_box.add_child(U.lbl("RANG DE FABRICATION", 17, U.C_DIM))
	var tiers := HBoxContainer.new()
	tiers.add_theme_constant_override("separation", 4)
	_detail_box.add_child(tiers)
	for t: int in range(1, ProgressionManager.MAX_RANK + 1):
		var ok_t: bool = bool(ProgressionManager.craft_status(_save, r, t, _rarity)["craftable"])
		var tb := U.btn(str(t), Color(0.95, 0.65, 0.30) if t == _tier else (Color(0.45, 0.80, 0.50) if ok_t else U.C_BORDER), 18, Vector2(0, 44))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.tooltip_text = "Rang %d : stats x%.2f" % [t, ProgressionManager.rank_mult(t)]
		tb.pressed.connect(func() -> void:
			_tier = t
			_message = ""
			refresh())
		tiers.add_child(tb)

	# Rareté : celle du niveau de la recette par défaut ; plus haute = plus forte et plus chère
	var nat: String = ProgressionManager.recipe_rarity(r)
	_detail_box.add_child(U.lbl("RARETÉ  (naturelle : %s)" % String(ItemRules.RARITY[nat]["label"]), 17, U.C_DIM))
	var rars := HBoxContainer.new()
	rars.name = "RarityPicker"
	rars.add_theme_constant_override("separation", 4)
	_detail_box.add_child(rars)
	var cur_r: String = _rarity if _rarity != "" else nat
	for rk: String in ItemRules.RARITY_ORDER:
		var rcol: Color = ItemRules.RARITY[rk]["color"]
		var ok_r: bool = bool(ProgressionManager.craft_status(_save, r, _tier, rk)["craftable"])
		var rb := U.btn(String(ItemRules.RARITY[rk]["label"]), rcol if rk == cur_r else (rcol.darkened(0.35) if ok_r else U.C_BORDER), 16, Vector2(0, 44))
		rb.name = "Rar_" + rk
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if rk == cur_r:
			rb.add_theme_stylebox_override("normal", U.box(rcol.darkened(0.55), rcol, 12, 3, 4))
		rb.tooltip_text = "%s : stats ×%.2f%s" % [ItemRules.RARITY[rk]["label"], float(ItemRules.RARITY[rk]["mult"]), (" + %d bonus" % int(ItemRules.RARITY[rk]["bonus"])) if int(ItemRules.RARITY[rk]["bonus"]) > 0 else ""]
		rb.pressed.connect(func() -> void:
			_rarity = "" if rk == nat else rk
			_message = ""
			refresh())
		rars.add_child(rb)

	var tier_end: int = _detail_box.get_child_count()
	# Choix du personnage : comparaison + équipement direct
	_detail_box.add_child(U.lbl("POUR QUI ?", 17, U.C_DIM))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	_detail_box.add_child(who)
	var team: Array = _save.get("team", [])
	for i: int in range(team.size()):
		var classe: String = String(team[i].get("classe", ""))
		var lvl: int = ProgressionManager.member_level(_save, classe)
		var b := U.btn("", Color(0.95, 0.65, 0.30) if i == _member else U.C_BORDER, 18, Vector2(0, 74))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(v)
		var pic := U.portrait(classe, 38.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(pic)
		var cl := U.lbl("%s niv %d" % [classe, lvl], 17, U.C_TXT)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cl)
		b.pressed.connect(func() -> void:
			_member = i
			_message = ""
			refresh())
		who.add_child(b)

	var member: Dictionary = _team_member()
	var slot: String = ProgressionManager.slot_for_type(String(r["type"]))
	var cur: Dictionary = member.get("equipment", {}).get(slot, {})
	var mlevel: int = ProgressionManager.member_level(_save, String(member.get("classe", "")))
	var can_wear: bool = int(item.get("level", 1)) <= mlevel
	_detail_box.add_child(U.lbl("Porte actuellement : %s" % (String(cur.get("name", "")) if not cur.is_empty() else "rien"), 17, U.C_DIM))

	# Stats avec écarts
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 12)
	stats.add_theme_constant_override("v_separation", 6)
	_detail_box.add_child(stats)
	for k: String in ItemRules.STAT_KEYS:
		var nv: int = int(item.get(k, 0))
		var cv: int = int(cur.get(k, 0))
		if nv == 0 and cv == 0:
			continue
		var d: int = nv - cv
		var txt: String = "%s  %d" % [ItemRules.STAT_NAME[k], nv]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		line.add_child(U.lbl(txt, 20, U.C_TXT))
		if not cur.is_empty() or d != 0:
			var dl := U.lbl("(%+d)" % d if d != 0 else "(=)", 18, U.C_GOOD if d > 0 else (U.C_BAD if d < 0 else U.C_DIM))
			line.add_child(dl)
		stats.add_child(line)
	for l: String in ItemRules.fx_lines(ItemRules.parse_effect(String(item.get("effect", "")))):
		_detail_box.add_child(U.lbl("✦ " + l, 18, Color(0.75, 0.65, 1.0)))
	var sk: String = ItemRules.set_key(String(item.get("name", "")))
	if sk != "":
		_detail_box.add_child(U.lbl("◈ " + String(ItemRules.SETS[sk]["label"]), 17, Color(0.75, 0.65, 1.0)))

	var res_start: int = _detail_box.get_child_count()
	# Ressources nécessaires
	_detail_box.add_child(U.lbl("RESSOURCES", 17, U.C_DIM))
	var res: Dictionary = ProgressionManager.resources(_save)
	for k: String in st["cost"].keys():
		var have: int = int(res.get(k, 0))
		var need: int = int(st["cost"][k])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_detail_box.add_child(row)
		var name_l: HBoxContainer = _res_label(k, _res_text(k), U.RES_COLOR.get(_res_name(k), U.C_TXT), 20, 30.0)
		name_l.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(190, 18)
		pb.show_percentage = false
		pb.max_value = float(need)
		pb.value = float(mini(have, need))
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		U.style_bar(pb, U.C_GOOD if have >= need else U.C_BAD)
		row.add_child(pb)
		row.add_child(U.lbl("%d / %d" % [have, need], 20, U.C_GOOD if have >= need else U.C_BAD))
	if int(st["gold"]) > 0:
		var gr := HBoxContainer.new()
		gr.add_theme_constant_override("separation", 10)
		_detail_box.add_child(gr)
		var gl := U.lbl("🪙 Or", 20, U.C_GOLD)
		gl.custom_minimum_size = Vector2(120, 0)
		gr.add_child(gl)
		var have_g: int = ProgressionManager.gold(_save)
		gr.add_child(U.lbl("%d / %d" % [have_g, int(st["gold"])], 20, U.C_GOOD if have_g >= int(st["gold"]) else U.C_BAD))

	# Message d'état
	var craftable: bool = bool(st["craftable"])
	var status_txt: String = ""
	var status_col: Color = U.C_GOOD
	if not craftable:
		var parts: Array[String] = []
		for k: String in st["missing"].keys():
			parts.append("%d %s" % [int(st["missing"][k]), _res_text(k)])
		if int(st["gold_missing"]) > 0:
			parts.append("%d or" % int(st["gold_missing"]))
		status_txt = "Il manque : " + ", ".join(PackedStringArray(parts))
		status_col = U.C_BAD
	elif not can_wear:
		status_txt = "%s est niveau %d : niveau %d requis pour porter cet objet." % [member.get("classe", "?"), mlevel, int(item.get("level", 1))]
		status_col = Color(1.0, 0.8, 0.4)
	else:
		status_txt = "Prêt à forger !"
	var sl := U.lbl(status_txt, 19, status_col)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size = Vector2(460, 0)
	_detail_box.add_child(sl)
	# Sur téléphone : coût et état juste sous le rang, visibles sans défiler
	var moved: Array = []
	for i: int in range(res_start, _detail_box.get_child_count()):
		moved.append(_detail_box.get_child(i))
	for k: int in range(moved.size()):
		_detail_box.move_child(moved[k], tier_end + k)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	_actions.add_child(brow)
	var b1 := U.btn("⚒  FORGER", Color(0.95, 0.65, 0.30), 22, Vector2(0, 62))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.disabled = not craftable
	b1.pressed.connect(func() -> void:
		var err: String = ProgressionManager.craft_item(_save, _selected, _tier, _rarity)
		_after_craft(err, "%s fabriqué (dans l'inventaire)." % _selected))
	brow.add_child(b1)
	var cname: String = String(member.get("classe", "?"))
	var b2 := U.btn("⚒ ET ÉQUIPER (%s)" % cname, Color(0.45, 0.80, 0.50), 22, Vector2(0, 62))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.disabled = not craftable or not can_wear
	b2.pressed.connect(func() -> void:
		var err: String = ProgressionManager.craft_and_equip(_save, _selected, _member, _tier, _rarity)
		_after_craft(err, "%s fabriqué et équipé sur %s !" % [_selected, cname]))
	brow.add_child(b2)
	if _message != "":
		var ml := U.lbl(_message, 20, U.C_GOOD if _message_ok else U.C_BAD)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.custom_minimum_size = Vector2(500, 0)
		_actions.add_child(ml)
		_actions.move_child(ml, 0)


# ── Mode AMÉLIORER ───────────────────────────────────────────────────────────
func _entry_key(e: Dictionary) -> String:
	return "%s|%d|%s|%d|%s" % [e["src"], int(e["member"]), String(e["slot"]), int(e["index"]), String(e.get("classe", ""))]


func _find_entry(key: String) -> Dictionary:
	for e: Dictionary in ProgressionManager.upgradable_items(_save):
		if _entry_key(e) == key:
			return e
	return {}


## V126 : classe du héros qui porte l'équipement de cette entrée ("" si l'objet est dans le sac).
func _owner_class(e: Dictionary) -> String:
	var team: Array = _save.get("team", [])
	if String(e.get("src", "")) == "team" and int(e.get("member", -1)) >= 0 and int(e["member"]) < team.size():
		return String(team[int(e["member"])].get("classe", ""))
	if String(e.get("src", "")) == "hero":
		return String(e.get("classe", ""))
	return ""


func _refresh_upgrade_list() -> void:
	var entries: Array = ProgressionManager.upgradable_items(_save)
	if entries.is_empty() and _mode != "fortify":
		_list_box.add_child(U.lbl("Aucun équipement : fabriquez-en ou looter-en en combat.", 20, U.C_DIM))
		return
	if _mode == "fortify":
		_append_atelier_row()
	else:
		_append_fusion_row()
	if not (_mode == "fortify" and (_up_key == "atelier|" or (_up_key.begins_with("stone|") and Stones.has(_save, _up_key.substr(6))))):
		if (_up_key == "" or _find_entry(_up_key).is_empty()) and not entries.is_empty():
			_up_key = _entry_key(entries[0])
		elif _find_entry(_up_key).is_empty():
			_up_key = ""
	var team: Array = _save.get("team", [])
	for e: Dictionary in entries:
		var it: Dictionary = e["item"]
		var key: String = _entry_key(e)
		var sel: bool = key == _up_key and _mode != "fusion"
		var rank: int = int(it.get("rank", 1))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 84)
		b.focus_mode = Control.FOCUS_NONE
		var edge: Color = ItemRules.rarity_color(it)
		var st_n: StyleBoxFlat = U.box(Color(0.17, 0.13, 0.11, 0.95) if sel else Color(0.13, 0.10, 0.09, 0.92), Color(1.0, 0.75, 0.35) if sel else edge.darkened(0.3), 14, 3 if sel else 2, 10)
		st_n.content_margin_left = 84
		var owner_cls: String = _owner_class(e)
		if owner_cls != "":
			st_n.content_margin_right = 78       # place pour le portrait du porteur
		b.add_theme_stylebox_override("normal", st_n)
		b.add_theme_stylebox_override("hover", st_n)
		b.add_theme_stylebox_override("pressed", st_n)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var who: String = ""
		if String(e["src"]) == "team":
			who = "  · porté par %s" % String(team[int(e["member"])].get("classe", "?"))
		elif String(e["src"]) == "hero":
			who = "  · porté par %s" % String(e.get("classe", "?"))
		b.text = "%s%s\n%s · rang %d/%d%s" % [ItemRules.display_name(it), "", ItemRules.stat_line(it), rank, ProgressionManager.MAX_RANK, who]
		b.add_theme_font_size_override("font_size", 19)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_color_override("font_color", ItemRules.rarity_color(it).lightened(0.3))
		b.add_theme_color_override("font_hover_color", ItemRules.rarity_color(it).lightened(0.45))
		b.add_theme_color_override("font_pressed_color", ItemRules.rarity_color(it).lightened(0.45))
		b.pressed.connect(func() -> void:
			_up_key = key
			_message = ""
			_fs_confirm = ""
			if _mode == "fusion":
				_mode = "upgrade"
			refresh())
		var tile: Control = ForgeIcons.item_vignette(it, 70.0)
		tile.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		tile.offset_left = 8
		tile.offset_right = 78
		tile.offset_top = -35
		tile.offset_bottom = 35
		b.add_child(tile)
		if owner_cls != "":                      # V126 : le héros qui porte l'objet
			var face: Control = U.portrait(owner_cls, 60.0)
			face.name = "Porteur"
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			face.offset_left = -70
			face.offset_right = -10
			face.offset_top = -30
			face.offset_bottom = 30
			b.add_child(face)
		_list_box.add_child(b)
	if _mode == "fortify":
		_append_stone_rows()


func _refresh_upgrade_detail() -> void:
	var e: Dictionary = _find_entry(_up_key)
	if e.is_empty():
		_detail_box.add_child(U.lbl("Sélectionnez un équipement.", 22, U.C_DIM))
		return
	var it: Dictionary = e["item"]
	var c: Dictionary = ProgressionManager.upgrade_cost(it)
	var rank: int = int(c["rank"])
	var sl: String = ProgressionManager.slot_for_type(String(it.get("type", "")))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_detail_box.add_child(head)
	head.add_child(_vig(it, 96.0))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var nm := U.lbl(String(it.get("name", "?")), 28, ItemRules.rarity_color(it).lightened(0.2), true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(nm)
	hv.add_child(U.lbl("%s · %s · rang %d / %d" % [it.get("type", ""), ItemRules.rarity_label(it), rank, ProgressionManager.MAX_RANK], 17, U.C_DIM))
	var owner_cls: String = _owner_class(e)
	if owner_cls != "":                          # V126 : héros porteur, visible dans le détail
		var orow := HBoxContainer.new()
		orow.name = "PorteurDetail"
		orow.add_theme_constant_override("separation", 8)
		orow.add_child(U.portrait(owner_cls, 44.0))
		orow.add_child(U.lbl("Porté par %s" % owner_cls, 19, U.C_TXT))
		hv.add_child(orow)
	# Liens : même objet, autres onglets
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 8)
	_detail_box.add_child(links)
	var lf := U.btn("❖ Fortifier", Color(0.72, 0.60, 1.0), 16, Vector2(0, 42))
	lf.name = "GoFortify"
	lf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lf.pressed.connect(func() -> void:
		var k: String = _up_key
		_set_mode("fortify")
		_up_key = k
		refresh())
	links.add_child(lf)
	if String(e["src"]) == "inv":
		var lb := U.btn("⚒ Broyer…", Color(1.0, 0.50, 0.42), 16, Vector2(0, 42))
		lb.name = "GoBroyer"
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func() -> void:
			_set_mode("salvage")
			_broy = [it]
			refresh())
		links.add_child(lb)
	# Piste de rang
	_detail_box.add_child(U.lbl("RANG  ·  +%d %% de caractéristiques par rang" % int(round(ProgressionManager.RANK_BONUS * 100.0)), 16, U.C_DIM))
	var track := HBoxContainer.new()
	track.name = "RankTrack"
	track.add_theme_constant_override("separation", 4)
	_detail_box.add_child(track)
	for t: int in range(1, ProgressionManager.MAX_RANK + 1):
		var col: Color = Color(0.45, 0.72, 1.0)
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(0, 36)
		var bg: Color = col.darkened(0.25) if t <= rank else Color(0.16, 0.13, 0.12)
		var edge: Color = Color(1.0, 0.82, 0.35) if t == rank else (col if t == rank + 1 else Color(0.32, 0.26, 0.22))
		cell.add_theme_stylebox_override("panel", U.box(bg, edge, 8, 3 if t == rank or t == rank + 1 else 1, 2))
		var tl := U.lbl(str(t), 17, Color(0.05, 0.08, 0.15) if t <= rank else (col.lightened(0.3) if t == rank + 1 else U.C_DIM), true)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(tl)
		track.add_child(cell)
	if rank >= ProgressionManager.MAX_RANK:
		_detail_box.add_child(U.lbl("Rang maximum atteint !", 22, U.C_GOOD))
		_add_message()
		return
	# Aperçu des stats
	var preview: Dictionary = it.duplicate(true)
	ProgressionManager.apply_rank(preview, int(c["next"]))
	_detail_box.add_child(U.lbl("APRÈS AMÉLIORATION (rang %d)" % int(c["next"]), 17, U.C_DIM))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", 6)
	_detail_box.add_child(stats)
	for k: String in ItemRules.STAT_KEYS:
		var ov: int = int(it.get(k, 0))
		var nv: int = int(preview.get(k, 0))
		if ov == 0 and nv == 0:
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		line.add_child(U.lbl("%s  %d → %d" % [ItemRules.STAT_NAME[k], ov, nv], 20, U.C_TXT))
		line.add_child(U.lbl("(%+d)" % (nv - ov), 18, U.C_GOOD))
		stats.add_child(line)
	# Coût
	_detail_box.add_child(U.lbl("COÛT", 17, U.C_DIM))
	var res: Dictionary = ProgressionManager.resources(_save)
	var have: int = int(res.get(String(c["res"]), 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_detail_box.add_child(row)
	var name_l: HBoxContainer = _res_label(String(c["res"]), _res_text(String(c["res"])), U.RES_COLOR.get(String(c["res_name"]), U.C_TXT), 20, 30.0)
	name_l.custom_minimum_size = Vector2(170, 0)
	row.add_child(name_l)
	row.add_child(U.lbl("%d / %d" % [have, int(c["qty"])], 20, U.C_GOOD if have >= int(c["qty"]) else U.C_BAD))
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 10)
	_detail_box.add_child(gr)
	var gl := U.lbl("🪙 Or", 20, U.C_GOLD)
	gl.custom_minimum_size = Vector2(170, 0)
	gr.add_child(gl)
	var have_g: int = ProgressionManager.gold(_save)
	gr.add_child(U.lbl("%d / %d" % [have_g, int(c["gold"])], 20, U.C_GOOD if have_g >= int(c["gold"]) else U.C_BAD))
	var can: bool = have >= int(c["qty"]) and have_g >= int(c["gold"])
	var fuse_btn: Button = null
	if have < int(c["qty"]):
		fuse_btn = _fusion_inline(String(c["res_name"]), int(c["next"]), int(c["qty"]) - have, int(c["gold"]))
	var tip := U.lbl("Chaque rang ajoute +12 %% de stats. Coût : 1 ressource de rang %d + or." % int(c["next"]), 17, U.C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(460, 0)
	_detail_box.add_child(tip)
	if fuse_btn != null:
		_actions.add_child(fuse_btn)
	else:
		var ub := U.btn("⚒  AMÉLIORER  (rang %d → %d)" % [rank, int(c["next"])], Color(0.95, 0.65, 0.30), 24, Vector2(0, 60))
		ub.disabled = not can
		ub.pressed.connect(func() -> void:
			var err: String = ProgressionManager.upgrade_item(_save, e)
			if err == "":
				Sfx.play("forge")
			_message_ok = err == ""
			_message = ("%s amélioré au rang %d !" % [String(it.get("name", "?")), int(c["next"])]) if err == "" else err
			if err == "":
				ProgressionManager.write_save(_slot, _save)
				crafted.emit()
			refresh())
		_actions.add_child(ub)
	if _message != "":
		var ml := U.lbl(_message, 20, U.C_GOOD if _message_ok else U.C_BAD)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.custom_minimum_size = Vector2(500, 0)
		_actions.add_child(ml)
		_actions.move_child(ml, 0)


## Il manque `n` × `res_name` de rang `tier` : la fusion de rang inférieur, sur place.
func _fusion_inline(res_name: String, tier: int, n: int, upgrade_gold: int) -> Button:
	var card := PanelContainer.new()
	card.name = "FusionInline"
	card.add_theme_stylebox_override("panel", U.box(Color(0.18, 0.14, 0.08, 0.95), Color(0.95, 0.80, 0.35), 14, 2, 10))
	_detail_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.add_child(U.lbl("IL MANQUE %d × %s R%d" % [n, res_name.to_upper(), tier], 16, Color(1.0, 0.82, 0.40), true))
	if tier <= 1:
		var w := U.lbl("Où en trouver : " + ForgeAdvisor.where_to_find(res_name), 16, U.C_TXT)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
		return null
	var res: Dictionary = ProgressionManager.resources(_save)
	var below_key: String = ProgressionManager.res_key(res_name, tier - 1)
	var below: int = int(res.get(below_key, 0))
	var need: int = ProgressionManager.FUSE_RATIO * n
	var fgold: int = ProgressionManager.fuse_gold(tier) * n
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(ForgeIcons.vignette(ForgeIcons.res_tex(res_name), "commun" if tier - 1 < 3 else "rare", 62.0, {"rank": tier - 1, "count": need}))
	h.add_child(U.lbl("➜", 30, Color(1.0, 0.82, 0.40), true))
	h.add_child(ForgeIcons.vignette(ForgeIcons.res_tex(res_name), "rare" if tier < 4 else "epique", 62.0, {"rank": tier, "count": n}))
	var t := U.lbl("Vous avez %d × %s R%d.\nFusion : %d or." % [below, res_name, tier - 1, fgold], 16, U.C_TXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(t)
	var gold: int = ProgressionManager.gold(_save)
	if below < need:
		var w2 := U.lbl("Pas assez de %s R%d (%d / %d) : %s." % [res_name, tier - 1, below, need, ForgeAdvisor.where_to_find(below_key)], 15, U.C_BAD)
		w2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w2)
		return null
	var both: bool = gold >= fgold + upgrade_gold
	v.add_child(U.lbl("Le bouton du bas fond d'abord, puis améliore." if both else "Assez pour fondre, pas encore pour améliorer ensuite.", 15, U.C_DIM))
	var fb := U.btn(("⚗  FONDRE PUIS AMÉLIORER (rang %d)" % tier) if both else ("⚗  FONDRE  (%d or)" % fgold), Color(0.95, 0.82, 0.35), 22, Vector2(0, 60))
	fb.name = "FuseThenUpgrade" if both else "FuseInline"
	fb.disabled = gold < fgold
	fb.pressed.connect(func() -> void:
		for _i: int in range(n):
			var err: String = ProgressionManager.fuse_resource(_save, res_name, tier - 1)
			if err != "":
				_message_ok = false
				_message = err
				refresh()
				return
		Sfx.play("fuse")
		if both:
			var e: Dictionary = _find_entry(_up_key)
			var err2: String = ProgressionManager.upgrade_item(_save, e)
			_message_ok = err2 == ""
			_message = ("%s fondu, puis %s amélioré au rang %d !" % [res_name, String(e["item"].get("name", "?")), tier]) if err2 == "" else err2
		else:
			_message_ok = true
			_message = "%d × %s R%d obtenu(s)." % [n, res_name, tier]
		ProgressionManager.write_save(_slot, _save)
		crafted.emit()
		refresh())
	return fb


# ── Mode FUSION ─────────────────────────────────────────────────────────────
## Ouvre la Fusion de ressources sur `res_name`, à la case la plus utile (plus bas rang fusionnable).
func _open_fusion(res_name: String) -> void:
	var keep_up: String = _up_key
	_set_mode("fusion")
	_up_key = keep_up
	_fu_res = res_name
	_fu_rank = 1
	var res: Dictionary = ProgressionManager.resources(_save)
	for t: int in range(1, ProgressionManager.MAX_RANK):
		if int(res.get(ProgressionManager.res_key(res_name, t), 0)) >= ProgressionManager.FUSE_RATIO:
			_fu_rank = t
			break
	refresh()


## Première ligne de la liste d'Améliorer : la Fusion de ressources (comme l'Atelier d'éclats dans Fortifier).
func _append_fusion_row() -> void:
	var sel: bool = _mode == "fusion"
	var b := Button.new()
	b.name = "FusionRow"
	b.custom_minimum_size = Vector2(0, 70)
	b.focus_mode = Control.FOCUS_NONE
	var col := Color(0.95, 0.80, 0.35)
	var stn: StyleBoxFlat = U.box(Color(0.20, 0.16, 0.09, 0.95) if sel else Color(0.15, 0.12, 0.08, 0.92), Color(1.0, 0.75, 0.35) if sel else col.darkened(0.35), 14, 3 if sel else 2, 10)
	b.add_theme_stylebox_override("normal", stn)
	b.add_theme_stylebox_override("hover", stn)
	b.add_theme_stylebox_override("pressed", stn)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = ForgeIcons.res_tex("Fer")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 52)
	b.text = "FUSION DE RESSOURCES\n%d ressources d'un rang → 1 du rang suivant" % ProgressionManager.FUSE_RATIO
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", col.lightened(0.2))
	b.add_theme_color_override("font_hover_color", col.lightened(0.35))
	b.add_theme_color_override("font_pressed_color", col.lightened(0.35))
	b.pressed.connect(func() -> void: _open_fusion(_fu_res))
	_list_box.add_child(b)


## Fusion : grille ressource × rang (comme la grille des éclats), case choisie, action en bas.
func _refresh_fusion_detail() -> void:
	var res: Dictionary = ProgressionManager.resources(_save)
	var gold: int = ProgressionManager.gold(_save)
	_detail_box.add_child(U.lbl("⚗ FUSION DE RESSOURCES", 24, Color(1.0, 0.80, 0.40), true))
	_detail_box.add_child(U.lbl("RESSOURCES POSSÉDÉES  (toucher une case pour la choisir)", 16, U.C_DIM))
	var grid := GridContainer.new()
	grid.name = "ResGrid"
	grid.columns = ProgressionManager.MAX_RANK + 1
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 4)
	_detail_box.add_child(grid)
	grid.add_child(Control.new())
	for t: int in range(1, ProgressionManager.MAX_RANK + 1):
		var hl := U.lbl("R%d" % t, 14, U.C_DIM)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(hl)
	for name_r: String in ProgressionManager.RES_TYPES:
		var col: Color = U.RES_COLOR.get(name_r, U.C_TXT)
		var lab: HBoxContainer = _res_label(name_r, name_r, col.lightened(0.15) if name_r != _fu_res else col.lightened(0.45), 16, 30.0)
		lab.custom_minimum_size = Vector2(98, 0)
		grid.add_child(lab)
		for t: int in range(1, ProgressionManager.MAX_RANK + 1):
			var have: int = int(res.get(ProgressionManager.res_key(name_r, t), 0))
			var on: bool = name_r == _fu_res and t == _fu_rank
			var b := Button.new()
			b.name = "ResCell_%s_%d" % [name_r, t]
			b.focus_mode = Control.FOCUS_NONE
			b.text = (str(have) if have < 1000 else "%dk" % int(have / 1000)) if have > 0 else "·"
			b.custom_minimum_size = Vector2(36, 40)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 15 if have < 100 else 13)
			var bg: Color = col.darkened(0.55) if have > 0 else Color(0.12, 0.10, 0.09)
			for st: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, U.box(col.darkened(0.25) if on else bg, Color(1.0, 0.85, 0.45) if on else (col.darkened(0.3) if have > 0 else Color(0.25, 0.20, 0.18)), 7, 3 if on else 1, 1))
			b.add_theme_color_override("font_color", Color(1, 1, 1) if have > 0 else Color(0.45, 0.42, 0.42))
			b.tooltip_text = "%s R%d : %d" % [name_r, t, have]
			b.pressed.connect(func() -> void:
				_fu_res = name_r
				_fu_rank = t
				_message = ""
				refresh())
			grid.add_child(b)
	# Case choisie
	var key: String = ProgressionManager.res_key(_fu_res, _fu_rank)
	var have_sel: int = int(res.get(key, 0))
	var sel := HBoxContainer.new()
	sel.name = "ResChoice"
	sel.add_theme_constant_override("separation", 10)
	_detail_box.add_child(sel)
	sel.add_child(ForgeIcons.vignette(ForgeIcons.res_tex(_fu_res), _res_frame(_fu_rank), 70.0, {"rank": _fu_rank, "count": have_sel, "dim": have_sel == 0}))
	if _fu_rank >= ProgressionManager.MAX_RANK:
		sel.add_child(U.lbl("%s R%d : rang maximum." % [_fu_res, _fu_rank], 19, U.C_DIM))
	else:
		var nxt: int = _fu_rank + 1
		var gcost: int = ProgressionManager.fuse_gold(nxt)
		var times_max: int = mini(have_sel / ProgressionManager.FUSE_RATIO, gold / maxi(1, gcost))
		var times: int = mini(1, times_max) if not _fuse_max else times_max
		sel.add_child(U.lbl("➜", 30, Color(1.0, 0.82, 0.40), true))
		sel.add_child(ForgeIcons.vignette(ForgeIcons.res_tex(_fu_res), _res_frame(nxt), 70.0, {"rank": nxt, "count": int(res.get(ProgressionManager.res_key(_fu_res, nxt), 0))}))
		var sv := VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 0)
		sel.add_child(sv)
		sv.add_child(U.lbl("%d × %s R%d ➜ 1 × R%d" % [ProgressionManager.FUSE_RATIO, _fu_res, _fu_rank, nxt], 18, U.C_TXT, true))
		sv.add_child(U.lbl("%d or par fusion · possible : %d fois" % [gcost, times_max], 15, U.C_DIM))
		var used := U.lbl("Sert à : forger au rang %d · améliorer un objet du rang %d au rang %d" % [nxt, _fu_rank, nxt], 15, U.C_DIM)
		used.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		used.custom_minimum_size = Vector2(460, 0)
		_detail_box.add_child(used)
		# Actions : ×1 / MAX puis FONDRE
		var qrow := HBoxContainer.new()
		qrow.add_theme_constant_override("separation", 8)
		_actions.add_child(qrow)
		for opt: Array in [[false, "×1"], [true, "MAX"]]:
			var on2: bool = _fuse_max == bool(opt[0])
			var qb := U.btn(String(opt[1]), Color(0.95, 0.65, 0.30) if on2 else U.C_BORDER, 18, Vector2(90, 60))
			qb.name = "FuseQty_" + String(opt[1])
			qb.pressed.connect(func() -> void:
				_fuse_max = bool(opt[0])
				refresh())
			qrow.add_child(qb)
		var fb := U.btn("⚗  FONDRE  (%d → %d × R%d · %d or)" % [times * ProgressionManager.FUSE_RATIO, times, nxt, times * gcost], Color(0.95, 0.82, 0.35), 20, Vector2(0, 60))
		fb.name = "FuseGo"
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.disabled = times < 1
		fb.pressed.connect(func() -> void: _do_fuse(_fu_res, _fu_rank, times))
		qrow.add_child(fb)
	_add_message()


func _res_frame(t: int) -> String:
	return "commun" if t <= 2 else ("rare" if t <= 5 else ("epique" if t <= 8 else "legendaire"))


func _after_craft(err: String, ok_msg: String) -> void:
	_message_ok = err == "" or err.begins_with("Objet fabriqué") or err.begins_with("Objet forgé")
	_message = ok_msg if err == "" else err
	if _message_ok:
		Sfx.play("forge")
		ProgressionManager.write_save(_slot, _save)
		crafted.emit()
	refresh()


# ── Mode FORTIFIER ──────────────────────────────────────────────────────────
## Pierres Élémentaires possédées, en bas de la liste : on peut les briser pour des éclats.
func _append_stone_rows() -> void:
	var head := U.lbl("PIERRES ÉLÉMENTAIRES (briser = obtenir des éclats)", 17, U.C_DIM)
	head.custom_minimum_size = Vector2(0, 34)
	_list_box.add_child(head)
	var any: bool = false
	for biome: String in Stones.ORDER:
		if not Stones.has(_save, biome):
			continue
		any = true
		var key: String = "stone|%s" % biome
		var sel: bool = key == _up_key
		var col: Color = Shards.color_of(biome)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 70)
		b.focus_mode = Control.FOCUS_NONE
		var stn: StyleBoxFlat = U.box(Color(0.17, 0.13, 0.11, 0.95) if sel else Color(0.13, 0.10, 0.09, 0.92), Color(1.0, 0.75, 0.35) if sel else col.darkened(0.3), 14, 3 if sel else 2, 10)
		b.add_theme_stylebox_override("normal", stn)
		b.add_theme_stylebox_override("hover", stn)
		b.add_theme_stylebox_override("pressed", stn)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var owner: String = Stones.owner_of(_save, biome)
		b.icon = ForgeIcons.stone_tex(biome)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 56)
		b.text = "%s · éveil %d/%d\nBriser : %d éclats%s" % [Stones.stone_name(biome), Stones.level(_save, biome), Stones.MAX_LEVEL,
			Shards.shatter_yield(_save, biome), ("  · portée par %s" % owner) if owner != "" else ""]
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", col.lightened(0.3))
		b.add_theme_color_override("font_hover_color", col.lightened(0.45))
		b.add_theme_color_override("font_pressed_color", col.lightened(0.45))
		b.pressed.connect(func() -> void:
			_up_key = key
			_message = ""
			_shatter_confirm = ""
			refresh())
		_list_box.add_child(b)
	if not any:
		_list_box.add_child(U.lbl("Aucune Pierre : elles se gagnent en terminant les donjons d'Aventure.", 18, U.C_DIM))


func _save_and_notify() -> void:
	Sfx.play("forge")
	ProgressionManager.write_save(_slot, _save)
	crafted.emit()


## Ligne du haut de la liste : l'atelier où l'on fabrique, fusionne et brise des éclats de caractéristique.
func _append_atelier_row() -> void:
	var sel: bool = _up_key == "atelier|"
	var b := Button.new()
	b.name = "AtelierEclats"
	b.custom_minimum_size = Vector2(0, 70)
	b.focus_mode = Control.FOCUS_NONE
	var col := Color(0.72, 0.60, 1.0)
	var stn: StyleBoxFlat = U.box(Color(0.17, 0.13, 0.20, 0.95) if sel else Color(0.12, 0.10, 0.16, 0.92), Color(1.0, 0.75, 0.35) if sel else col.darkened(0.3), 14, 3 if sel else 2, 10)
	b.add_theme_stylebox_override("normal", stn)
	b.add_theme_stylebox_override("hover", stn)
	b.add_theme_stylebox_override("pressed", stn)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = ForgeIcons.shard_tex("intelligence")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 52)
	b.text = "ATELIER D'ÉCLATS\nFabriquer · fusionner · briser (vous : %d éclats)" % Shards.stat_total(_save)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", col.lightened(0.3))
	b.add_theme_color_override("font_hover_color", col.lightened(0.45))
	b.add_theme_color_override("font_pressed_color", col.lightened(0.45))
	b.pressed.connect(func() -> void:
		_up_key = "atelier|"
		_message = ""
		refresh())
	_list_box.add_child(b)


func _stat_total_of(stat: String) -> int:
	var n: int = 0
	for r: int in range(1, Shards.MAX_SHARD_RANK + 1):
		n += Shards.stat_count(_save, stat, r)
	return n


## Grille des éclats de caractéristique : une ligne par caractéristique, une colonne par rang (1 à 5),
## le nombre possédé dans chaque case ; la case choisie (caractéristique + rang) est mise en avant.
func _shard_grid(show_current_of: Dictionary = {}) -> void:
	var grid := GridContainer.new()
	grid.name = "ShardGrid"
	grid.columns = Shards.MAX_SHARD_RANK + 1
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_detail_box.add_child(grid)
	var prio: Array[String] = []
	if not show_current_of.is_empty():
		var e: Dictionary = _find_entry(_up_key)
		var oc: String = _owner_class(e) if not e.is_empty() else ""
		if oc != "":
			prio = ForgeAdvisor.priorities(_save, oc)
	grid.add_child(Control.new())
	for r: int in range(1, Shards.MAX_SHARD_RANK + 1):
		var hl := U.lbl("R%d" % r, 15, U.C_DIM)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(hl)
	for stat: String in Shards.STAT_SHARDS:
		var col: Color = Shards.stat_color(stat)
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 4)
		name_row.custom_minimum_size = Vector2(176, 0)
		var ic: TextureRect = ForgeIcons._rect(ForgeIcons.shard_tex(stat), 34.0)
		name_row.add_child(ic)
		var txt: String = Shards.stat_name(stat)
		if prio.has(stat):
			txt += " ★"
		if not show_current_of.is_empty() and Shards.lines_of(show_current_of).has(stat):
			txt += " ✓"
		var nl := U.lbl(txt, 16, col.lightened(0.3) if stat == _fs_stat else col.lightened(0.1))
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_row.add_child(nl)
		grid.add_child(name_row)
		for r: int in range(1, Shards.MAX_SHARD_RANK + 1):
			var have: int = Shards.stat_count(_save, stat, r)
			var on: bool = stat == _fs_stat and r == _fs_rank
			var b := Button.new()
			b.name = "FsCell_%s_%d" % [stat, r]
			b.focus_mode = Control.FOCUS_NONE
			b.text = str(have) if have > 0 else "·"
			b.custom_minimum_size = Vector2(56, 38)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 17)
			var bg: Color = col.darkened(0.55) if have > 0 else Color(0.12, 0.10, 0.09)
			for st: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, U.box(col.darkened(0.25) if on else bg, Color(1.0, 0.85, 0.45) if on else (col.darkened(0.3) if have > 0 else Color(0.25, 0.20, 0.18)), 8, 3 if on else 1, 2))
			b.add_theme_color_override("font_color", Color(1, 1, 1) if have > 0 else Color(0.45, 0.42, 0.42))
			b.tooltip_text = "%s : %d possédé(s) · %s" % [Shards.stat_shard_name(stat, r), have, Shards.range_text(stat, r)]
			b.pressed.connect(func() -> void:
				_fs_stat = stat
				_fs_rank = r
				_fs_confirm = ""
				_message = ""
				refresh())
			grid.add_child(b)
	# Éclat choisi : grande vignette + plage
	var sel := HBoxContainer.new()
	sel.name = "ShardChoice"
	sel.add_theme_constant_override("separation", 10)
	_detail_box.add_child(sel)
	sel.add_child(ForgeIcons.shard_vignette(_fs_stat, _fs_rank, 70.0, Shards.stat_count(_save, _fs_stat, _fs_rank)))
	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 0)
	sel.add_child(sv)
	sv.add_child(U.lbl(Shards.stat_shard_name(_fs_stat, _fs_rank), 20, Shards.stat_color(_fs_stat).lightened(0.3), true))
	sv.add_child(U.lbl("valeur tirée au hasard : %s" % Shards.range_text(_fs_stat, _fs_rank), 16, U.C_DIM))


## Plafonds du héros porteur (somme des fortifications de tout son équipement).
func _caps_block(owner_cls: String) -> void:
	var eq: Dictionary = ProgressionManager.hero_equipment(_save, owner_cls)
	var raw: Dictionary = {}
	for slot: String in eq.keys():
		ItemRules.merge_fx(raw, Shards.item_fort_stats(eq[slot]))
		ItemRules.merge_fx(raw, Shards.item_fort_fx(eq[slot]))
	var box := PanelContainer.new()
	box.name = "HeroCaps"
	box.add_theme_stylebox_override("panel", U.box(Color(0.11, 0.09, 0.13, 0.92), Color(0.55, 0.45, 0.80), 12, 2, 8))
	_detail_box.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	v.add_child(U.lbl("PLAFONDS DE %s (tout son équipement)" % owner_cls.to_upper(), 15, Color(0.80, 0.70, 1.0)))
	var keys: Array[String] = ["pa", "pm", "po", _fs_stat if not ["pa", "pm", "po"].has(_fs_stat) else ""]
	for k: String in raw.keys():
		if not keys.has(k) and int(raw[k]) > 0 and keys.size() < 7:
			keys.append(k)
	for k: String in keys:
		if k == "" or not Shards.HERO_CAP.has(k):
			continue
		var cap: int = int(Shards.HERO_CAP[k])
		var val: int = int(raw.get(k, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var nl := U.lbl(Shards.stat_name(k) if Shards.STAT_SHARDS.has(k) else String(ItemRules.FX_LABEL.get(k, k)), 15, U.C_TXT)
		nl.custom_minimum_size = Vector2(120, 0)
		nl.clip_text = true
		row.add_child(nl)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(180, 14)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		pb.max_value = float(cap)
		pb.value = float(mini(val, cap))
		U.style_bar(pb, U.C_BAD if val > cap else (Color(1.0, 0.70, 0.30) if val >= cap * 0.85 else Color(0.45, 0.80, 1.0)))
		row.add_child(pb)
		row.add_child(U.lbl("%d / %d%s" % [val, cap, "  (%d perdu%s)" % [val - cap, "s" if val - cap > 1 else ""] if val > cap else ""], 15, U.C_BAD if val > cap else U.C_TXT))


func _add_message() -> void:
	if _message != "":
		var ml := U.lbl(_message, 20, U.C_GOOD if _message_ok else U.C_BAD)
		ml.name = "ForgeMessage"
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_actions.add_child(ml)
		_actions.move_child(ml, 0)


func _refresh_atelier_detail() -> void:
	_detail_box.add_child(U.lbl("❖ ATELIER D'ÉCLATS", 26, Color(0.78, 0.68, 1.0), true))
	_detail_box.add_child(U.lbl("ÉCLATS POSSÉDÉS  (toucher une case pour la choisir)", 16, U.C_DIM))
	_shard_grid()
	var parts: PackedStringArray = []
	for r: int in range(1, Shards.MAX_SHARD_RANK + 1):
		var n: int = Shards.stat_count(_save, _fs_stat, r)
		if n > 0:
			parts.append("R%d ×%d" % [r, n])
	_detail_box.add_child(U.lbl("%s : %s" % [Shards.stat_name(_fs_stat), " · ".join(parts) if not parts.is_empty() else "aucun éclat"], 18, Shards.stat_color(_fs_stat).lightened(0.3)))
	var info := U.lbl("Les éclats de caractéristique (rang 1 à 5) se gagnent en butin de combat et de donjon. Ici : fabrication (rangs 1 à 3, ressources du même rang), fusion (%d → 1 de rang supérieur), brisure (1 → 2 de rang inférieur). Chaque pose sur un équipement tire une valeur au hasard dans la plage du rang." % Shards.FUSE_COUNT, 16, U.C_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(info)
	var stat: String = _fs_stat
	var rank: int = _fs_rank
	var cc: Dictionary = Shards.craft_cost(stat, rank)
	var craft_err: String = Shards.can_craft(_save, stat, rank)
	var cost_txt: String = "Fabrication : %d × %s (vous : %d) + %d or" % [int(cc["qty"]), String(cc["res_name"]) + (" rang %d" % rank if rank > 1 else ""),
		int(_save.get("resources", {}).get(String(cc["res"]), 0)), int(cc["gold"])] if not cc.is_empty() else "Fabrication impossible : butin ou fusion uniquement."
	var cl := U.lbl(cost_txt, 17, U.C_GOOD if craft_err == "" else U.C_DIM)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions.add_child(cl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_actions.add_child(row)
	var fb := U.btn("FABRIQUER", Color(0.72, 0.60, 1.0), 20, Vector2(0, 56))
	fb.name = "AtelierCraft"
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fb.disabled = craft_err != ""
	fb.tooltip_text = craft_err
	fb.pressed.connect(func() -> void:
		var err: String = Shards.craft(_save, stat, rank)
		_message_ok = err == ""
		_message = ("%s fabriqué." % Shards.stat_shard_name(stat, rank)) if err == "" else err
		if err == "":
			_save_and_notify()
		refresh())
	row.add_child(fb)
	var fuse_err: String = Shards.can_fuse(_save, stat, rank)
	var ub := U.btn("FUSIONNER %d→1\n(%d or)" % [Shards.FUSE_COUNT, Shards.fuse_gold(rank)], Color(0.55, 0.85, 0.60), 17, Vector2(0, 56))
	ub.name = "AtelierFuse"
	ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ub.disabled = fuse_err != ""
	ub.tooltip_text = fuse_err
	ub.pressed.connect(func() -> void:
		var err: String = Shards.fuse(_save, stat, rank)
		_message_ok = err == ""
		_message = ("%s obtenu." % Shards.stat_shard_name(stat, rank + 1)) if err == "" else err
		if err == "":
			_save_and_notify()
		refresh())
	row.add_child(ub)
	var split_err: String = Shards.can_split(_save, stat, rank)
	var sb := U.btn("BRISER 1→2\n(rang %d)" % maxi(1, rank - 1), Color(0.95, 0.65, 0.35), 17, Vector2(0, 56))
	sb.name = "AtelierSplit"
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.disabled = split_err != ""
	sb.tooltip_text = split_err
	sb.pressed.connect(func() -> void:
		var err: String = Shards.split(_save, stat, rank)
		_message_ok = err == ""
		_message = ("2 × %s obtenus." % Shards.stat_shard_name(stat, rank - 1)) if err == "" else err
		if err == "":
			_save_and_notify()
		refresh())
	row.add_child(sb)
	_add_message()


## Fortifications actuelles de l'objet : une ligne par caractéristique (verrou, retrait) puis les Pierres.
func _fort_lines_block(it: Dictionary) -> void:
	_detail_box.add_child(U.lbl("FORTIFICATIONS ACTUELLES", 17, U.C_DIM))
	var lines: Dictionary = Shards.lines_of(it)
	var any: bool = false
	for stat: String in Shards.STAT_SHARDS:
		if not lines.has(stat):
			continue
		any = true
		var l: Dictionary = lines[stat]
		var locked: bool = bool(l.get("lock", false))
		var row := HBoxContainer.new()
		row.name = "FortLine_" + stat
		row.add_theme_constant_override("separation", 8)
		_detail_box.add_child(row)
		var t := U.lbl("❖ %s +%d  (rang %d)" % [Shards.stat_name(stat), int(l.get("v", 0)), int(l.get("rank", 1))], 20, Shards.stat_color(stat).lightened(0.3))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		var lk := U.btn("🔒" if locked else "🔓", U.C_GOLD if locked else U.C_BORDER, 20, Vector2(64, 44))
		lk.name = "FortLock_" + stat
		lk.tooltip_text = "Ligne verrouillée : aucun éclat ne peut la remplacer. Toucher pour déverrouiller." if locked else "Verrouiller pour protéger cette ligne."
		lk.pressed.connect(func() -> void:
			Shards.set_lock(it, stat, not locked)
			_message = ""
			_fs_confirm = ""
			ProgressionManager.write_save(_slot, _save)
			refresh())
		row.add_child(lk)
		var rm := U.btn("✖", U.C_BAD, 20, Vector2(64, 44))
		rm.name = "FortRemove_" + stat
		rm.disabled = locked
		rm.tooltip_text = "Déverrouillez la ligne pour la retirer." if locked else "Retirer cette ligne (%d or, l'éclat est perdu)." % Shards.remove_gold(it)
		rm.pressed.connect(func() -> void:
			var err: String = Shards.remove_line(_save, it, stat)
			_message_ok = err == ""
			_message = ("Ligne %s retirée." % Shards.stat_name(stat)) if err == "" else err
			if err == "":
				_save_and_notify()
			refresh())
		row.add_child(rm)
	var p: Dictionary = Shards.pierre_of(it)
	for biome: String in p.keys():
		any = true
		var txt: String = Shards.fx_text(Shards.scaled(Shards.fort_fx(biome), int(p[biome])))
		var pl := U.lbl("◈ %s   (%s%s)" % [txt, Shards.shard_name(biome), " ×%d" % int(p[biome]) if int(p[biome]) > 1 else ""], 18, Shards.color_of(biome).lightened(0.3))
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(pl)
	if not any:
		_detail_box.add_child(U.lbl("Aucune : choisissez un éclat ci-dessous.", 18, U.C_DIM))


func _fort_kind_toggle() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_detail_box.add_child(row)
	for d: Array in [["stat", "CARACTÉRISTIQUE"], ["pierre", "PIERRE"]]:
		var kind: String = String(d[0])
		var b := U.btn(String(d[1]), U.C_GOLD if _fort_kind == kind else U.C_BORDER, 17, Vector2(0, 38))
		b.name = "FortKind_" + kind
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func() -> void:
			_fort_kind = kind
			_fs_confirm = ""
			_message = ""
			refresh())
		row.add_child(b)


func _fort_stat_block(it: Dictionary) -> void:
	_detail_box.add_child(U.lbl("ÉCLATS  (✓ = ligne déjà posée · ★ = priorité du porteur)", 16, U.C_DIM))
	_shard_grid(it)
	var stat: String = _fs_stat
	var rank: int = _fs_rank
	var cur: Dictionary = Shards.line_of(it, stat)
	var overwrite: bool = not cur.is_empty()
	var locked: bool = Shards.is_locked(it, stat)
	var pv: String
	if not overwrite:
		pv = "%s : aucune ligne  →  %s" % [Shards.stat_name(stat), Shards.range_text(stat, rank)]
	elif locked:
		pv = "%s +%d (rang %d) est VERROUILLÉE : elle ne sera pas remplacée." % [Shards.stat_name(stat), int(cur.get("v", 0)), int(cur.get("rank", 1))]
	else:
		pv = "⚠ %s +%d (rang %d)  →  REMPLACÉE par %s, même si c'est plus faible." % [Shards.stat_name(stat), int(cur.get("v", 0)), int(cur.get("rank", 1)), Shards.range_text(stat, rank)]
	var pl := U.lbl(pv, 19, U.C_BAD if (overwrite and not locked) else (U.C_DIM if locked else U.C_GOOD))
	pl.name = "FsPreview"
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(pl)
	var tip := U.lbl("Plafonds en valeur : par objet (Force/Défense/Agilité/Intelligence/Sagesse %d, Vitalité %d, PA/PM/Portée +%d) puis par héros (%d / %d / +%d). Éclats : butin de combat et de donjon, ou Atelier d'éclats." % [
		int(Shards.ITEM_CAP["force"]), int(Shards.ITEM_CAP["vita"]), int(Shards.ITEM_CAP["pa"]),
		int(Shards.HERO_CAP["force"]), int(Shards.HERO_CAP["vita"]), int(Shards.HERO_CAP["pa"])], 16, U.C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(tip)
	var err: String = Shards.can_fortify_stat(_save, it, stat, rank)
	var gold_n: int = Shards.stat_gold(it, rank)
	var cost := U.lbl("Coût : 1 × %s (vous : %d) · %d or (vous : %d)" % [Shards.stat_shard_name(stat, rank), Shards.stat_count(_save, stat, rank), gold_n, ProgressionManager.gold(_save)], 18,
		U.C_GOOD if err == "" else U.C_BAD)
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions.add_child(cost)
	var ckey: String = "%s|%d|%s" % [stat, rank, _up_key]
	var confirming: bool = overwrite and _fs_confirm == ckey
	var label: String = "⚠  CONFIRMER : REMPLACER %s +%d" % [Shards.stat_name(stat), int(cur.get("v", 0))] if confirming else "❖  FORTIFIER  (%s %s)" % [Shards.stat_name(stat), Shards.range_text(stat, rank)]
	var fb := U.btn(label, Color(0.90, 0.45, 0.35) if confirming else Color(0.72, 0.60, 1.0), 22, Vector2(0, 60))
	fb.name = "FortifyStat"
	fb.disabled = err != ""
	if err != "":
		fb.tooltip_text = err
	fb.pressed.connect(func() -> void:
		var res: Dictionary = Shards.fortify_stat(_save, it, stat, rank, _rng, _fs_confirm == ckey)
		if bool(res["confirm"]):
			_fs_confirm = ckey
			_message = ""
			refresh()
			return
		_fs_confirm = ""
		_message_ok = bool(res["ok"])
		_message = ("%s : %s +%d (rang %d)" % [String(it.get("name", "?")), Shards.stat_name(stat), int(res["value"]), rank]) if bool(res["ok"]) else String(res["reason"])
		if bool(res["ok"]):
			_save_and_notify()
		refresh())
	_actions.add_child(fb)
	if err != "" and _message == "":
		var hl := U.lbl(err, 18, U.C_BAD)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_actions.add_child(hl)
		_actions.move_child(hl, 0)
	_add_message()


func _fort_pierre_block(it: Dictionary) -> void:
	_detail_box.add_child(U.lbl("ÉCLAT DE PIERRE  (les bonus s'additionnent)", 17, U.C_DIM))
	var pstk: Dictionary = Shards.pierre_of(it)
	if _fort_biome == "" or not Shards.FORT.has(_fort_biome):
		_fort_biome = "Rouages"
		for b0: String in Stones.ORDER:
			if Shards.count(_save, b0) >= Shards.fort_cost(b0, int(pstk.get(b0, 0))):
				_fort_biome = b0
				break
	for biome: String in Stones.ORDER:
		var on: bool = biome == _fort_biome
		var have: int = Shards.count(_save, biome)
		var n_now: int = int(pstk.get(biome, 0))
		var need: int = Shards.fort_cost(biome, n_now)
		var col: Color = Shards.color_of(biome)
		var b := U.btn("%s  ×%d   →   %s   (coût %d%s)" % [Shards.shard_name(biome), have, Shards.fx_text(Shards.fort_fx(biome)), need,
			(", posé %d/%d" % [n_now, Shards.PIERRE_MAX_STACK]) if n_now > 0 else ""],
			col if on else U.C_BORDER, 17, Vector2(0, 38))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.icon = ForgeIcons.pshard_tex(biome)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 30)
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_color_override("font_color", (col.lightened(0.3) if have >= need else Color(0.62, 0.55, 0.55)))
		b.pressed.connect(func() -> void:
			_fort_biome = biome
			_message = ""
			refresh())
		_detail_box.add_child(b)
	var biome_sel: String = _fort_biome
	var need_n: int = Shards.fort_cost(biome_sel, int(pstk.get(biome_sel, 0)))
	var have_n: int = Shards.count(_save, biome_sel)
	var gold_n: int = Shards.gold_cost(it)
	var cost := U.lbl("Coût : %d × %s (vous : %d) · %d or (vous : %d)" % [need_n, Shards.shard_name(biome_sel), have_n, gold_n, ProgressionManager.gold(_save)], 18,
		U.C_GOOD if (have_n >= need_n and ProgressionManager.gold(_save) >= gold_n) else U.C_BAD)
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions.add_child(cost)   # toujours visible, au-dessus du bouton
	var tip := U.lbl("Les bonus de Pierre sont CUMULABLES : le même éclat peut être posé jusqu'à %d fois (coût croissant) et les Nations s'additionnent, dans la limite des plafonds par objet puis par héros. Les éclats de Pierre servent aussi à éveiller les Pierres." % Shards.PIERRE_MAX_STACK, 16, U.C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(tip)
	var err: String = Shards.can_fortify(_save, it, biome_sel)
	var fb := U.btn("◈  FORTIFIER  (%s)" % Shards.fx_text(Shards.fort_fx(biome_sel)), Color(0.72, 0.60, 1.0), 24, Vector2(0, 60))
	fb.name = "FortifyPierre"
	fb.disabled = err != ""
	if err != "":
		fb.tooltip_text = err
	fb.pressed.connect(func() -> void:
		var res_err: String = Shards.fortify(_save, it, biome_sel)
		_message_ok = res_err == ""
		_message = ("%s fortifié : %s" % [String(it.get("name", "?")), Shards.fx_text(Shards.fort_fx(biome_sel))]) if res_err == "" else res_err
		if res_err == "":
			_save_and_notify()
		refresh())
	_actions.add_child(fb)
	if err != "" and _message == "":
		var hl := U.lbl(err, 18, U.C_BAD)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_actions.add_child(hl)
		_actions.move_child(hl, 0)
	_add_message()


func _refresh_fortify_detail() -> void:
	if _up_key.begins_with("stone|"):
		_refresh_stone_detail(_up_key.substr(6))
		return
	if _up_key == "atelier|":
		_refresh_atelier_detail()
		return
	var e: Dictionary = _find_entry(_up_key)
	if e.is_empty():
		_detail_box.add_child(U.lbl("Sélectionnez un équipement.", 22, U.C_DIM))
		return
	var it: Dictionary = e["item"]
	var sl: String = ProgressionManager.slot_for_type(String(it.get("type", "")))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_detail_box.add_child(head)
	head.add_child(_vig(it, 84.0))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var nm := U.lbl(String(it.get("name", "?")), 26, ItemRules.rarity_color(it).lightened(0.2), true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(nm)
	hv.add_child(U.lbl("%s · %s · niv. %d" % [it.get("type", ""), ItemRules.rarity_label(it), int(it.get("level", 1))], 17, U.C_DIM))
	var owner_cls: String = _owner_class(e)
	if owner_cls != "":
		var orow := HBoxContainer.new()
		orow.name = "PorteurDetail"
		orow.add_theme_constant_override("separation", 8)
		orow.add_child(U.portrait(owner_cls, 44.0))
		orow.add_child(U.lbl("Porté par %s" % owner_cls, 19, U.C_TXT))
		hv.add_child(orow)
	var base_line := U.lbl(_base_stat_line(it), 19, U.C_TXT)
	base_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(base_line)
	_fort_lines_block(it)
	_fort_kind_toggle()
	if _fort_kind == "pierre":
		_fort_pierre_block(it)
	else:
		_fort_stat_block(it)
	if owner_cls != "":
		_caps_block(owner_cls)


## Statistiques de base d'un objet, sans les lignes de fortification.
func _base_stat_line(it: Dictionary) -> String:
	var d: Dictionary = it.duplicate()
	d.erase("fort")
	d.erase("forts")
	d.erase("pfort")
	return ItemRules.stat_line(d)


func _refresh_stone_detail(biome: String) -> void:
	if not Stones.has(_save, biome):
		_detail_box.add_child(U.lbl("Sélectionnez une Pierre.", 22, U.C_DIM))
		return
	var col: Color = Shards.color_of(biome)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 12)
	_detail_box.add_child(sh)
	sh.add_child(ForgeIcons._rect(ForgeIcons.stone_tex(biome), 88.0))
	var snm := U.lbl(Stones.stone_name(biome), 28, col.lightened(0.2), true)
	snm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	snm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(snm)
	_detail_box.add_child(U.lbl("Éveil %d / %d · %s" % [Stones.level(_save, biome), Stones.MAX_LEVEL, "  ".join(Stones.bonus_lines(biome, Stones.level(_save, biome)))], 18, U.C_DIM))
	var yield_n: int = Shards.shatter_yield(_save, biome)
	var info := U.lbl("Briser cette Pierre donne %d × %s. La Pierre et son éveil sont PERDUS : il faudra la regagner en terminant à nouveau le donjon de la Nation." % [yield_n, Shards.shard_name(biome)], 19, U.C_TXT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(info)
	var owner: String = Stones.owner_of(_save, biome)
	if owner != "":
		_detail_box.add_child(U.lbl("Actuellement portée par %s : elle lui sera retirée." % owner, 18, U.C_BAD))
	var confirm: bool = _shatter_confirm == biome
	var bb := U.btn("⚠  CONFIRMER : BRISER LA PIERRE" if confirm else "🔨  BRISER LA PIERRE (%d éclats)" % yield_n, Color(0.90, 0.35, 0.30), 24, Vector2(0, 60))
	bb.pressed.connect(func() -> void:
		if _shatter_confirm != biome:
			_shatter_confirm = biome
			refresh()
			return
		var r: Dictionary = Shards.shatter(_save, biome)
		_shatter_confirm = ""
		_message_ok = bool(r["ok"])
		_message = ("%s brisée : +%d × %s" % [Stones.stone_name(biome), int(r["shards"]), Shards.shard_name(biome)]) if bool(r["ok"]) else String(r["reason"])
		if bool(r["ok"]):
			Sfx.play("forge")
			ProgressionManager.write_save(_slot, _save)
			crafted.emit()
			_up_key = ""
		refresh())
	_actions.add_child(bb)
	if _message != "":
		var ml := U.lbl(_message, 20, U.C_GOOD if _message_ok else U.C_BAD)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_actions.add_child(ml)
		_actions.move_child(ml, 0)
