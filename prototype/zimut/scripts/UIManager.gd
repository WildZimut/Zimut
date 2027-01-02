extends CanvasLayer
## UIManager.gd — Interface de combat façon Waven / Dofus.
##   • Timeline d'initiative en portraits (haut)
##   • Panneau du personnage actif : PV, orbes PA / PM (bas-gauche)
##   • Colonne de sorts compacte à gauche, avec coûts, raccourcis et infobulle
##   • Commandes compactes : fin de tour au-dessus de la timeline, quitter sous le portrait actif
##   • Journal de combat, bannières de tour, fiche de survol, écran de fin
## Toute l'interface est construite par code (les anciens nœuds de la scène sont masqués).

signal end_turn_requested
signal wait_requested          # V478 : « Attendre » (céder sa place une fois par round)
signal pivot_requested         # V484 : « Pivoter » (quart de tour, 1 PM)
signal restart_requested
signal result_closed(victory: bool)
## V557 : HUD de combat rangé (salle gagnée : promenade jusqu'au portail) ; les rafraîchissements le respectent.
var suppressed: bool = false  # V555 : fenêtre de résultat fermée sans quitter la scène (salle de donjon)
signal spell_selected(spell)

const COL_PANEL := Color(0.94, 0.89, 0.78, 0.94)
const COL_BORDER := Color(0.72, 0.58, 0.28, 1.0)
const COL_PLAYER := Color(0.22, 0.45, 0.85)
const COL_ENEMY := Color(0.80, 0.22, 0.20)
const COL_SUMMON := Color(0.25, 0.70, 0.45)

## Échelle des cartes de sorts sur téléphones : le HUD est rendu en 1920×1080
## (stretch « viewport »), donc les cartes de 166 px paraissent minuscules sur
## un écran de type S23+ / A55. On grossit toute la colonne sur mobile.
const MOBILE_SPELL_SCALE := 1.25

var game_manager: Node
var _grid: Node

var _root: Control
var _timeline: Control
var _timeline_scroll: ScrollContainer
var _stats: Control
var _spell_scroll: ScrollContainer
var _spell_box: Container
var _tip_panel: PanelContainer
var _tip_label: Label
var _terrain_tip := false
var _end_btn: Button
## Passe UX : FIN DU TOUR discret (ardoise) tant qu'il reste des PA/PM, or quand tout est dépensé.
var _end_lit: bool = false
var _pivot_btn: Button
var _quit_btn: Button
var _log_box: VBoxContainer
var _log_panel: PanelContainer
# Aide du premier combat (V17) : 0 = inactif, 1 = déplacer, 2 = sort, 3 = fin du tour
var _tuto_step: int = 0
var _tuto_panel: PanelContainer
var _tuto_label: Label
const LOG_WIDTH := 660.0
var _banner: Label
var _banner_band: TextureRect = null
var _info_panel: PanelContainer
var _info_label: Label
var _over: ColorRect
var _over_title: Label
var _over_sub: Label
var _cards: Array = []
var _cards_owner: int = -1
var _initialized: bool = false
## V53 : mise en page « de référence » des blocs fixes du HUD (barre de sorts, timeline, portrait),
## réappliquée si le conteneur du HUD se retrouve avec une taille aberrante (Android : reprise
## d'appli, barre système, rotation) — cause de la disparition aléatoire de la barre et de la timeline.
var _hud_layout: Dictionary = {}
var _hud_guard: Timer
var _spell_scale: float = 1.0


func _is_mobile() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or has_meta("force_mobile")


func _ready() -> void:
	# Sécurité : si cette scène est lancée sans passer par Main.gd, le HUD doit
	# quand même remplacer l'ancienne interface statique au lieu de la laisser visible.
	call_deferred("_ensure_initialized")


func _ensure_initialized() -> void:
	if _initialized:
		return
	var manager: Node = get_node_or_null("/root/GameManager")
	if manager != null:
		init(manager)


# ═══════════════════════════════════════════════════════════════════════════
#  Cartes de sorts
# ═══════════════════════════════════════════════════════════════════════════

class SpellCard extends Button:
	## Carte de sort (refonte V5), dessinée dans un repère logique 188×88 (agrandi sur mobile) :
	##   • médaillon d'élément à gauche (flamme, glace, éclair, feuille, soleil...) ;
	##   • gemme hexagonale PA (bleue) en haut à gauche, PM (verte) en haut à droite si le sort en coûte ;
	##   • pastille PORTÉE (or) en bas à droite avec sa légende ;
	##   • nom lisible sur deux lignes max, puces ★ niveau / zone / lancers restants / touche.
	const LW := 188.0
	const LH := 88.0
	var spell: Dictionary = {}
	var gm: Node = null
	var hotkey: int = 0
	var base_col: Color = Color(0.5, 0.2, 0.2)
	var selected: bool = false
	var usable: bool = true
	var card_scale: float = 1.0
	var badge_mode: bool = false
	var synergy_ready := false
	var _elem: String = ""
	## V70 : défilement tactile de la colonne de sorts. Un Button consomme le geste : le doigt posé
	## sur une carte ne faisait pas défiler. On fait défiler nous-mêmes le ScrollContainer parent dès
	## que le doigt a bougé de plus de 10 px, et on neutralise alors le clic de la carte.
	var dragged: bool = false
	var _touch_on: bool = false
	var _touch_from: Vector2 = Vector2.ZERO
	## Appui long : affiche la description du sort (sans le sélectionner).
	signal long_pressed
	signal long_released
	var long_fired: bool = false
	var _press_id: int = 0

	func _ready() -> void:
		button_down.connect(func() -> void:
			long_fired = false
			_press_id += 1
			var id: int = _press_id
			get_tree().create_timer(0.45).timeout.connect(func() -> void:
				if id == _press_id and is_pressed() and not dragged:
					long_fired = true
					long_pressed.emit()))
		button_up.connect(func() -> void:
			_press_id += 1
			if long_fired:
				long_released.emit())

	func _gui_input(event: InputEvent) -> void:
		var sc: ScrollContainer = _scroll_parent()
		if sc == null:
			return
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			_touch_on = t.pressed
			if t.pressed:
				_touch_from = t.position
				dragged = false
		elif event is InputEventScreenDrag and _touch_on:
			var d := event as InputEventScreenDrag
			if not dragged and d.position.distance_to(_touch_from) >= 10.0:
				dragged = true
			if dragged:
				sc.scroll_vertical = maxi(0, sc.scroll_vertical - int(roundf(d.relative.y)))
				accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				sc.scroll_vertical = maxi(0, sc.scroll_vertical - 90)
				accept_event()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				sc.scroll_vertical += 90
				accept_event()

	func _scroll_parent() -> ScrollContainer:
		var n: Node = get_parent()
		while n != null and not (n is ScrollContainer):
			n = n.get_parent()
		return n as ScrollContainer

	static func hexagon(c: Vector2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i: int in range(6):
			var a: float = PI / 6.0 + float(i) * TAU / 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		return pts

	## Gemme hexagonale (style Waven) avec valeur et reflet.
	func _gem(c: Vector2, r: float, val: String, col: Color) -> void:
		var font: Font = ThemeDB.fallback_font
		var base: Color = col if usable else Color(0.36, 0.38, 0.45)
		var outer: PackedVector2Array = hexagon(c, r + 2.5)
		draw_colored_polygon(hexagon(c + Vector2(0, 2.5), r + 2.5), Color(0, 0, 0, 0.5))
		draw_colored_polygon(outer, Color(0.02, 0.03, 0.07))
		draw_colored_polygon(hexagon(c, r), base.darkened(0.35))
		draw_colored_polygon(hexagon(c + Vector2(0, -1.5), r * 0.84), base)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.2), c + Vector2(-r * 0.2, -r * 0.82), c + Vector2(r * 0.3, -r * 0.82), c + Vector2(-r * 0.1, -r * 0.25)]), Color(1, 1, 1, 0.22))
		draw_polyline(outer + PackedVector2Array([outer[0]]), base.lightened(0.45), 1.6, true)
		var fs: int = 22 if val.length() <= 1 else (19 if val.length() == 2 else 13)
		var pos := Vector2(c.x - r, c.y + float(fs) * 0.36)
		draw_string_outline(font, pos, val, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, 6, Color(0, 0, 0, 0.92))
		draw_string(font, pos, val, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color.WHITE)

	## Étiquette arrondie ; retourne l'abscisse de fin.
	func _chip(x: float, y: float, txt: String, col: Color) -> float:
		var font: Font = ThemeDB.fallback_font
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		var rc := Rect2(x, y - 13.0, w, 17.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.03, 0.08, 0.9)
		sb.border_color = col if usable else Color(0.4, 0.42, 0.48)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		draw_style_box(UiSkin.remap_box(sb), rc)
		draw_string(font, rc.position + Vector2(6, 13), txt, HORIZONTAL_ALIGNMENT_LEFT, w, 12, col.lightened(0.5) if usable else Color(0.62, 0.64, 0.7))
		return x + w + 4.0

	## Icône de l'élément dans le médaillon.
	func _icon(c: Vector2, elem: String, kind: String) -> void:
		var ink := Color(1.0, 0.97, 0.88) if usable else Color(0.7, 0.72, 0.78)
		match elem:
			"fire":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(9, -2), c + Vector2(10, 7), c + Vector2(0, 14), c + Vector2(-10, 7), c + Vector2(-8, -3), c + Vector2(-2, -6)]), Color(1.0, 0.62, 0.18) if usable else ink)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(5, 4), c + Vector2(0, 11), c + Vector2(-5, 5)]), Color(1.0, 0.95, 0.5) if usable else ink.lightened(0.1))
			"ice":
				for i: int in range(3):
					var a: float = float(i) * PI / 3.0
					draw_line(c - Vector2(cos(a), sin(a)) * 13.0, c + Vector2(cos(a), sin(a)) * 13.0, Color(0.85, 0.97, 1.0) if usable else ink, 2.6, true)
				draw_circle(c, 3.2, Color.WHITE)
			"lightning":
				draw_colored_polygon(PackedVector2Array([c + Vector2(3, -15), c + Vector2(-8, 2), c + Vector2(-1, 2), c + Vector2(-4, 15), c + Vector2(9, -3), c + Vector2(2, -3)]), Color(1.0, 0.95, 0.45) if usable else ink)
			"poison":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(9, 3), c + Vector2(0, 14), c + Vector2(-9, 3)]), Color(0.62, 0.92, 0.34) if usable else ink)
				draw_circle(c + Vector2(-2, 3), 2.6, Color(0.18, 0.3, 0.1))
				draw_circle(c + Vector2(3, 5), 1.8, Color(0.18, 0.3, 0.1))
			"shadow":
				draw_circle(c, 12.0, Color(0.82, 0.7, 1.0) if usable else ink)
				draw_circle(c + Vector2(6, -3), 10.0, base_col.darkened(0.55))
			"holy":
				if kind == "heal":
					draw_rect(Rect2(c.x - 3.5, c.y - 13, 7, 26), Color(0.92, 1.0, 0.86))
					draw_rect(Rect2(c.x - 13, c.y - 3.5, 26, 7), Color(0.92, 1.0, 0.86))
				else:
					draw_circle(c, 7.0, Color(1.0, 0.95, 0.55) if usable else ink)
					for i: int in range(8):
						var a2: float = float(i) * TAU / 8.0
						draw_line(c + Vector2(cos(a2), sin(a2)) * 10.0, c + Vector2(cos(a2), sin(a2)) * 15.0, Color(1.0, 0.95, 0.55) if usable else ink, 2.2, true)
			"nature":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 10), c + Vector2(-8, -6), c + Vector2(4, -14), c + Vector2(12, -12), c + Vector2(10, 2), c + Vector2(0, 11)]), Color(0.6, 0.92, 0.4) if usable else ink)
				draw_line(c + Vector2(-11, 11), c + Vector2(8, -9), Color(0.16, 0.38, 0.14), 1.8, true)
			"earth":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 11), c + Vector2(-9, -3), c + Vector2(-2, -12), c + Vector2(8, -8), c + Vector2(13, 11)]), Color(0.78, 0.6, 0.38) if usable else ink)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -3), c + Vector2(-2, -12), c + Vector2(1, 11), c + Vector2(-13, 11)]), Color(0.92, 0.76, 0.52) if usable else ink.lightened(0.1))
			"water":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(9, 2), c + Vector2(6, 11), c + Vector2(-6, 11), c + Vector2(-9, 2)]), Color(0.45, 0.8, 1.0) if usable else ink)
				draw_circle(c + Vector2(-3, 2), 2.4, Color(1, 1, 1, 0.8))
			"arcane":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(4, -4), c + Vector2(15, 0), c + Vector2(4, 4), c + Vector2(0, 15), c + Vector2(-4, 4), c + Vector2(-15, 0), c + Vector2(-4, -4)]), Color(0.78, 0.7, 1.0) if usable else ink)
			_:
				draw_line(c + Vector2(-10, 10), c + Vector2(8, -12), Color(0.92, 0.94, 1.0) if usable else ink, 3.4, true)
				draw_line(c + Vector2(-6, 2), c + Vector2(-13, -3), Color(0.78, 0.6, 0.35) if usable else ink, 3.0, true)
				draw_line(c + Vector2(10, 10), c + Vector2(-8, -12), Color(0.82, 0.86, 0.95) if usable else ink, 2.4, true)

	func _draw_medallion(mc: Vector2, ecol: Color, kind: String) -> void:
		draw_circle(mc + Vector2(0, 2.5), 28.0, Color(0, 0, 0, 0.5))
		draw_circle(mc, 27.0, Color(0.02, 0.03, 0.07))
		draw_circle(mc, 24.5, ecol.darkened(0.55))
		draw_circle(mc + Vector2(0, -2), 21.0, ecol.darkened(0.32))
		draw_arc(mc, 25.5, 0.0, TAU, 40, ecol.lightened(0.15) if usable else ecol, 2.0, true)
		draw_circle(mc + Vector2(-8, -10), 7.0, Color(1, 1, 1, 0.14))
		_icon(mc, _elem, kind)

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var p: Dictionary = Combat.parse(spell)
		var kind: String = String(p["kind"])
		if _elem == "":
			_elem = SpellFx.element_for(String(spell.get("name", "")), String(p.get("dtype", "phys")), kind)
		var s: float = card_scale
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		var lw: float = size.x / s
		var lh: float = size.y / s
		if badge_mode:
			_draw_badge(font, p, lw, lh)
			if synergy_ready:
				# Liseré et losange gravé à gauche, loin des gemmes de PA et PM.
				var gold := Color("#ffda67")
				var mark := Vector2(6.0, lh * 0.5)
				var diamond := PackedVector2Array([mark + Vector2.UP * 9, mark + Vector2.RIGHT * 6,
					mark + Vector2.DOWN * 9, mark + Vector2.LEFT * 6])
				draw_rect(Rect2(1, 2, lw - 2, lh - 4), gold, false, 2)
				draw_colored_polygon(diamond, gold)
				draw_circle(mark, 2.4, Color("#503422"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var accent: Color = base_col if usable else Color(0.40, 0.43, 0.50)
		var ecol: Color = SpellFx.colors(_elem)[0] if usable else Color(0.4, 0.43, 0.5)
		# Reflet haut + liseré de couleur à gauche
		draw_rect(Rect2(8, 3, lw - 16, 4), Color(1, 1, 1, 0.07 if usable else 0.03))
		draw_rect(Rect2(3, 14, 3, lh - 28), accent)
		# Icône propre au sort (SpellIcons) ; à défaut, médaillon d'élément
		var mc := Vector2(36, 50)
		var ico: Texture2D = SpellIcons.texture_for(String(spell.get("name", "")))
		if ico != null:
			var ir := Rect2(mc.x - 29.0, mc.y - 27.0, 58.0, 58.0)
			draw_rect(Rect2(ir.position + Vector2(0, 3), ir.size), Color(0, 0, 0, 0.45))
			draw_texture_rect(ico, ir, false, Color(1, 1, 1, 1.0) if usable else Color(0.55, 0.55, 0.62, 1.0))
		else:
			_draw_medallion(mc, ecol, kind)
		# Nom (jusqu'à 2 lignes)
		var nm: String = Loc.t(String(spell.get("name", "Sort")))
		var lines: PackedStringArray = _wrap(nm, 13)
		var fs: int = 15 if nm.length() <= 18 else 13
		var ny: float = 48.0 if lines.size() == 1 else 40.0
		var tx: float = 64.0
		var tw: float = lw - tx - 8.0
		for i: int in range(lines.size()):
			var pos := Vector2(tx, ny + float(i) * 17.0)
			draw_string_outline(font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, tw, fs, 5, Color(0, 0, 0, 0.92))
			draw_string(font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, tw, fs, Color.WHITE if usable else Color(0.62, 0.64, 0.7))
		# Rangée du bas : puces
		var x: float = tx
		var yb: float = lh - 10.0
		var slvl: int = int(spell.get("spell_level", 1))
		if slvl > 1:
			x = _chip(x, yb, "★%d" % slvl, Color(1.0, 0.76, 0.2))
		var zone_txt: String = ""
		match String(p["aoe"]):
			"zone":
				zone_txt = "Zone %d" % int(p["zone_r"])
			"adjacent_enemies":
				zone_txt = "Autour"
			"team":
				zone_txt = "Équipe"
		if zone_txt != "" and x < lw - 100.0:
			x = _chip(x, yb, zone_txt, Color(1.0, 0.62, 0.3))
		if gm != null and not gm.active_entity.is_empty():
			var left: int = gm.casts_left(gm.active_entity, spell)
			if left >= 0 and left < Combat.max_casts(spell) and x < lw - 90.0:
				x = _chip(x, yb, "×%d" % left, Color(0.9, 0.9, 0.5))
		# Gemmes PA / PM (coins hauts) — la gemme passe en rouge quand le sort n'est pas payable
		var pa_col: Color = Color(0.16, 0.5, 0.95)
		if not usable and gm != null and not gm.active_entity.is_empty() and not gm.can_afford(gm.active_entity, spell):
			pa_col = Color(0.85, 0.25, 0.22)
		_gem(Vector2(17, 17), 14.0, str(int(spell.get("cost_pa", 0))), pa_col)
		if int(spell.get("cost_pm", 0)) > 0:
			_gem(Vector2(lw - 17, 17), 14.0, str(int(spell["cost_pm"])), Color(0.14, 0.64, 0.32))
		# Portée (bas droite) : pastille dorée + légende
		var rng: int = int(spell.get("range", 1))
		var rtxt: String = str(rng) if rng < 99 else "∞"
		var cap: String = Loc.t("Portée")
		if String(p["target"]) == "self":
			rtxt = "0"
			cap = "Sur soi"
		var rc := Vector2(lw - 19, lh - 20)
		draw_circle(rc + Vector2(0, 2), 15.0, Color(0, 0, 0, 0.5))
		draw_circle(rc, 15.0, Color(0.02, 0.03, 0.07))
		draw_circle(rc, 13.0, (Color(0.62, 0.46, 0.08) if usable else Color(0.3, 0.32, 0.38)))
		draw_circle(rc + Vector2(0, -1.5), 11.2, (Color(0.92, 0.7, 0.18) if usable else Color(0.42, 0.44, 0.5)))
		draw_circle(rc + Vector2(-4, -6), 3.6, Color(1, 1, 1, 0.3))
		draw_string_outline(font, Vector2(rc.x - 13, rc.y + 7), rtxt, HORIZONTAL_ALIGNMENT_CENTER, 26.0, 19, 5, Color(0, 0, 0, 0.92))
		draw_string(font, Vector2(rc.x - 13, rc.y + 7), rtxt, HORIZONTAL_ALIGNMENT_CENTER, 26.0, 19, Color.WHITE)
		draw_string_outline(font, Vector2(lw - 76, lh - 8), cap, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 10, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(lw - 76, lh - 8), cap, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 10, Color(1.0, 0.86, 0.4) if usable else Color(0.6, 0.62, 0.68))
		# Touche
		if hotkey > 0:
			var hb := Rect2(6, lh - 22, 17, 17)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.02, 0.03, 0.08, 0.92)
			sb.set_corner_radius_all(4)
			sb.border_color = Color(1.0, 0.9, 0.45, 0.8)
			sb.set_border_width_all(1)
			draw_style_box(UiSkin.remap_box(sb), hb)
			draw_string(font, hb.position + Vector2(0, 13), str(hotkey % 10), HORIZONTAL_ALIGNMENT_CENTER, 17.0, 12, Color(1.0, 0.92, 0.55))
		# Sélection : halo doré + coins
		if selected:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(1.0, 0.85, 0.3, 0.10)
			glow.border_color = Color(1.0, 0.86, 0.3, 0.95)
			glow.set_border_width_all(2)
			glow.set_corner_radius_all(14)
			draw_style_box(UiSkin.remap_box(glow), Rect2(1, 1, lw - 2, lh - 2))
		# Indisponible : voile sombre
		if not usable:
			var veil := StyleBoxFlat.new()
			veil.bg_color = Color(0.02, 0.03, 0.06, 0.34)
			veil.set_corner_radius_all(14)
			draw_style_box(UiSkin.remap_box(veil), Rect2(0, 0, lw, lh))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## Badge minimaliste : icône propre au sort et coûts visibles uniquement.
	## Le nom, la portée et les effets restent dans la description au survol.
	func _draw_badge(font: Font, p: Dictionary, lw: float, lh: float) -> void:
		var accent: Color = base_col if usable else Color(0.40, 0.43, 0.50)
		var ecol: Color = SpellFx.colors(_elem)[0] if usable else Color(0.4, 0.43, 0.5)
		draw_rect(Rect2(4, 3, lw - 8, 3), Color(1, 1, 1, 0.07 if usable else 0.03))
		draw_rect(Rect2(2, 8, 3, lh - 16), accent)
		var mc := Vector2(24.0, lh * 0.5)
		var ico: Texture2D = SpellIcons.texture_for(String(spell.get("name", "")))
		if ico != null:
			# Icône propre au sort (data/spell_icons.txt) : même icône pour un même sort d'une classe à l'autre
			var ir := Rect2(mc.x - 21.0, mc.y - 22.0, 44.0, 44.0)
			draw_rect(Rect2(ir.position + Vector2(0, 3), ir.size), Color(0, 0, 0, 0.45))
			draw_texture_rect(ico, ir, false, Color(1, 1, 1, 1.0) if usable else Color(0.55, 0.55, 0.62, 1.0))
		else:
			draw_circle(mc + Vector2(0, 2), 20.0, Color(0, 0, 0, 0.5))
			draw_circle(mc, 19.0, Color(0.02, 0.03, 0.07))
			draw_circle(mc, 16.8, ecol.darkened(0.55))
			draw_circle(mc + Vector2(0, -1.5), 14.4, ecol.darkened(0.32))
			draw_arc(mc, 17.5, 0.0, TAU, 36, ecol.lightened(0.15) if usable else ecol, 1.5, true)
			_spell_badge_icon(mc, spell, p)
		# PA bleu et PM vert : les gemmes numériques suffisent, les libellés sont retirés.
		var pa_col: Color = Color(0.16, 0.5, 0.95)
		if not usable and gm != null and not gm.active_entity.is_empty() and not gm.can_afford(gm.active_entity, spell):
			pa_col = Color(0.85, 0.25, 0.22)
		_gem(Vector2(lw - 15.0, 18.0), 11.0, str(int(spell.get("cost_pa", 0))), pa_col)
		if int(spell.get("cost_pm", 0)) > 0:
			_gem(Vector2(lw - 15.0, lh - 18.0), 11.0, str(int(spell.get("cost_pm", 0))), Color(0.25, 0.72, 0.4))
		if selected:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(1.0, 0.85, 0.3, 0.10)
			glow.border_color = Color(1.0, 0.86, 0.3, 0.95)
			glow.set_border_width_all(2)
			glow.set_corner_radius_all(12)
			draw_style_box(UiSkin.remap_box(glow), Rect2(1, 1, lw - 2, lh - 2))
		if not usable:
			var veil := StyleBoxFlat.new()
			veil.bg_color = Color(0.02, 0.03, 0.06, 0.34)
			veil.set_corner_radius_all(12)
			draw_style_box(UiSkin.remap_box(veil), Rect2(0, 0, lw, lh))

	## Icônes vectorielles distinctes, sélectionnées selon le nom du sort.
	func _spell_badge_icon(c: Vector2, s: Dictionary, p: Dictionary) -> void:
		var nm: String = String(s.get("name", "")).to_lower()
		var ink: Color = Color(1.0, 0.97, 0.88) if usable else Color(0.65, 0.67, 0.72)
		var green := Color(0.65, 0.95, 0.48) if usable else ink
		var red := Color(1.0, 0.48, 0.28) if usable else ink
		var blue := Color(0.55, 0.82, 1.0) if usable else ink
		if nm.contains("soin") or nm.contains("guérison") or nm.contains("restaure"):
			draw_circle(c, 10.0, Color(0.2, 0.55, 0.28) if usable else Color(0.35, 0.38, 0.42))
			draw_rect(Rect2(c.x - 3.0, c.y - 10.0, 6.0, 20.0), ink)
			draw_rect(Rect2(c.x - 10.0, c.y - 3.0, 20.0, 6.0), ink)
		elif nm.contains("piège") or nm.contains("piege") or nm.contains("entrave"):
			draw_line(c + Vector2(-11, -9), c + Vector2(11, 9), red, 3.0, true)
			draw_line(c + Vector2(-11, 9), c + Vector2(11, -9), red, 3.0, true)
			draw_circle(c, 4.0, Color(0.98, 0.78, 0.35) if usable else ink)
			draw_circle(c, 1.5, Color(0.08, 0.08, 0.1))
		elif nm.contains("flèche") or nm.contains("fleche") or nm.contains("tir") or nm.contains("projectile"):
			draw_line(c + Vector2(-11, 9), c + Vector2(9, -9), Color(0.8, 0.62, 0.35) if usable else ink, 3.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(12, -12), c + Vector2(5, -10), c + Vector2(10, -5)]), ink)
			if nm.contains("enflamm") or nm.contains("feu") or nm.contains("explos"):
				draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 8), c + Vector2(-8, 0), c + Vector2(-2, 3), c + Vector2(1, -3), c + Vector2(3, 6)]), red)
			elif nm.contains("perçant") or nm.contains("percant"):
				draw_line(c + Vector2(-8, 11), c + Vector2(7, -4), blue, 2.0, true)
		elif nm.contains("lame") or nm.contains("épée") or nm.contains("epee") or nm.contains("coup") or nm.contains("assassin"):
			draw_line(c + Vector2(-9, 10), c + Vector2(8, -10), ink, 4.0, true)
			draw_line(c + Vector2(-12, 2), c + Vector2(-4, 10), Color(0.85, 0.65, 0.3) if usable else ink, 3.0, true)
			draw_line(c + Vector2(4, -5), c + Vector2(11, 2), blue, 2.0, true)
		elif nm.contains("appel") or nm.contains("meute") or nm.contains("invoc") or nm.contains("familier"):
			draw_circle(c + Vector2(-5, -4), 4.0, green)
			draw_circle(c + Vector2(5, -4), 4.0, green)
			draw_circle(c + Vector2(-8, -9), 2.8, green)
			draw_circle(c + Vector2(8, -9), 2.8, green)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 1), c + Vector2(-5, -2), c + Vector2(0, 1), c + Vector2(5, -2), c + Vector2(10, 1), c + Vector2(7, 10), c + Vector2(-7, 10)]), green)
		elif nm.contains("ombre") or nm.contains("invisib") or nm.contains("ténèbre") or nm.contains("tenebre"):
			draw_circle(c + Vector2(1, 1), 10.0, Color(0.72, 0.55, 1.0) if usable else ink)
			draw_circle(c + Vector2(6, -3), 8.0, Color(0.12, 0.12, 0.22))
			draw_circle(c + Vector2(-7, -8), 2.0, ink)
		elif nm.contains("bouclier") or nm.contains("protection") or nm.contains("armure"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(10, -7), c + Vector2(8, 4), c + Vector2(0, 12), c + Vector2(-8, 4), c + Vector2(-10, -7)]), blue)
			draw_line(c + Vector2(-5, -1), c + Vector2(-1, 4), ink, 2.0, true)
			draw_line(c + Vector2(-1, 4), c + Vector2(6, -5), ink, 2.0, true)
		elif nm.contains("feu") or nm.contains("flamme") or nm.contains("brûl") or nm.contains("brul") or nm.contains("boule"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(8, -2), c + Vector2(8, 5), c + Vector2(0, 12), c + Vector2(-8, 5), c + Vector2(-7, -3), c + Vector2(-2, -7)]), red)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(4, 4), c + Vector2(0, 9), c + Vector2(-3, 4)]), Color(1.0, 0.92, 0.5) if usable else ink)
		elif nm.contains("nature") or nm.contains("feuille") or nm.contains("racine") or nm.contains("arbre"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 8), c + Vector2(-7, -5), c + Vector2(1, -12), c + Vector2(10, -8), c + Vector2(8, 2), c + Vector2(0, 9)]), green)
			draw_line(c + Vector2(-9, 10), c + Vector2(8, -9), Color(0.2, 0.45, 0.18) if usable else ink, 2.0, true)
		elif nm.contains("poison") or nm.contains("venin") or nm.contains("toxique"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(8, 2), c + Vector2(5, 10), c + Vector2(-5, 10), c + Vector2(-8, 2)]), green)
			draw_circle(c + Vector2(-2, 2), 2.0, Color(0.15, 0.28, 0.12))
			draw_circle(c + Vector2(3, 5), 1.7, Color(0.15, 0.28, 0.12))
		elif nm.contains("téléport") or nm.contains("teleport") or nm.contains("transfert"):
			draw_arc(c, 10.0, 0.2, TAU - 0.2, 28, blue, 2.5, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(10, -8), c + Vector2(12, 0), c + Vector2(5, -2)]), blue)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -7), c + Vector2(1, -10), c + Vector2(0, -3)]), ink)
		elif nm.contains("terre") or nm.contains("pierre") or nm.contains("rocher") or nm.contains("tremblement"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 9), c + Vector2(-8, -3), c + Vector2(-2, -11), c + Vector2(7, -8), c + Vector2(11, 9)]), Color(0.75, 0.57, 0.36) if usable else ink)
			draw_line(c + Vector2(-6, 1), c + Vector2(0, 5), Color(0.35, 0.25, 0.18) if usable else ink, 2.0, true)
		elif nm.contains("glace") or nm.contains("givre") or nm.contains("gel"):
			for i: int in range(3):
				var a: float = float(i) * PI / 3.0
				draw_line(c - Vector2(cos(a), sin(a)) * 11.0, c + Vector2(cos(a), sin(a)) * 11.0, blue, 2.2, true)
			draw_circle(c, 2.5, ink)
		elif nm.contains("foudre") or nm.contains("éclair") or nm.contains("eclair") or nm.contains("élect") or nm.contains("elect"):
			draw_colored_polygon(PackedVector2Array([c + Vector2(3, -13), c + Vector2(-7, 1), c + Vector2(-1, 1), c + Vector2(-4, 12), c + Vector2(9, -3), c + Vector2(2, -3)]), Color(1.0, 0.9, 0.35) if usable else ink)
		else:
			_icon(c, _elem, String(p.get("kind", "attack")))

	## Coupe un nom en 2 lignes max (au plus proche du milieu).
	func _wrap(t: String, max_chars: int) -> PackedStringArray:
		if t.length() <= max_chars or not t.contains(" "):
			return PackedStringArray([t])
		var words: PackedStringArray = t.split(" ")
		var best_i: int = 1
		var best_diff: int = 999
		for i: int in range(1, words.size()):
			var l1: int = " ".join(words.slice(0, i)).length()
			var l2: int = " ".join(words.slice(i)).length()
			if absi(l1 - l2) < best_diff:
				best_diff = absi(l1 - l2)
				best_i = i
		return PackedStringArray([" ".join(words.slice(0, best_i)), " ".join(words.slice(best_i))])


func _flat(bg: Color, border: Color, radius: int = 14, bw: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s


func _kind_color(spell: Dictionary) -> Color:
	## Code couleur uniforme :
	##   rouge = attaque, bleu = buff, vert = soin, jaune = debuff
	var p: Dictionary = Combat.parse(spell)
	var kind: String = String(p["kind"])
	if p["debuffs"].size() > 0 or spell.get("spell_type", "") == "Debuff":
		return Color(0.98, 0.82, 0.25)
	match kind:
		"heal":
			return Color(0.36, 0.78, 0.42)
		"buff":
			return Color(0.40, 0.60, 0.95)
		"summon", "teleport", "revive", "trap":
			return Color(0.40, 0.60, 0.95)
		"glyph":
			return Color(0.92, 0.30, 0.25) if (p["glyph_foes"] as Dictionary).size() > 0 else Color(0.40, 0.60, 0.95)
	return Color(0.92, 0.30, 0.25)


# ═══════════════════════════════════════════════════════════════════════════
#  Vues dessinées (timeline, panneau de personnage)
# ═══════════════════════════════════════════════════════════════════════════

class TimelineView extends Control:
	signal inspect_requested(entity: Dictionary, show: bool)
	signal target_requested(entity: Dictionary)
	var gm: Node = null
	var grid: Node = null
	var _initial_order_uids: Array[int] = []
	var _numbered_uids: Dictionary = {}
	var _epoch_seen: int = -1          # nouveau combat (start_battle) : l'ordre est recalculé
	var _entity_rects: Dictionary = {}
	var _pressed_entity: Dictionary = {}
	var _long_press_fired: bool = false
	var _touch_active: bool = false
	var _dragging: bool = false
	var _press_origin: Vector2 = Vector2.ZERO
	var _last_touch_position: Vector2 = Vector2.ZERO
	var _scroll_container: ScrollContainer
	var _press_timer: Timer

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_press_timer = Timer.new()
		_press_timer.one_shot = true
		_press_timer.wait_time = 0.42
		_press_timer.timeout.connect(_on_long_press_timeout)
		add_child(_press_timer)

	func _entity_at_point(point: Vector2) -> Dictionary:
		for uid in _entity_rects.keys():
			var hit_rect: Rect2 = _entity_rects[uid]
			if hit_rect.has_point(point):
				for entity: Dictionary in gm.turn_order:
					if int(entity.get("uid", -1)) == int(uid) and gm.is_alive(entity):
						return entity
				for entity: Dictionary in gm.summons:
					if int(entity.get("uid", -1)) == int(uid) and gm.is_alive(entity):
						return entity
		return {}

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_scroll_by(-96)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_scroll_by(96)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_begin_press(mb.position)
				else:
					_end_press()
				accept_event()
		elif event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed:
				_touch_active = true
				_last_touch_position = touch.position
				_begin_press(touch.position)
			else:
				_touch_active = false
				_end_press()
			accept_event()
		elif event is InputEventScreenDrag and _touch_active:
			var drag := event as InputEventScreenDrag
			if not _dragging and drag.position.distance_to(_press_origin) >= 12.0:
				_dragging = true
				_press_timer.stop()
				_pressed_entity = {}
			if _dragging:
				_scroll_by(int(roundf(_last_touch_position.y - drag.position.y)))
			_last_touch_position = drag.position
			accept_event()

	func _begin_press(point: Vector2) -> void:
		if gm == null:
			return
		# Le glissement vertical doit défiler, jamais sélectionner un portrait.
		_press_origin = point
		_last_touch_position = point
		_dragging = false
		_pressed_entity = _entity_at_point(point)
		_long_press_fired = false
		_press_timer.stop()
		if not _pressed_entity.is_empty():
			_press_timer.start()

	func _end_press() -> void:
		_press_timer.stop()
		if _dragging:
			_dragging = false
			_pressed_entity = {}
			return
		if _pressed_entity.is_empty():
			return
		if _long_press_fired:
			inspect_requested.emit(_pressed_entity, false)
		else:
			target_requested.emit(_pressed_entity)
		_pressed_entity = {}

	func _scroll_by(amount: int) -> void:
		if _scroll_container != null:
			_scroll_container.scroll_vertical = clampi(
				_scroll_container.scroll_vertical + amount,
				0,
				maxi(0, int(_scroll_container.get_v_scroll_bar().max_value - _scroll_container.size.y))
			)

	func _on_long_press_timeout() -> void:
		if _pressed_entity.is_empty() or _dragging:
			return
		_long_press_fired = true
		inspect_requested.emit(_pressed_entity, true)

	func _process(_d: float) -> void:
		if gm != null:
			var seen: Dictionary = {}
			var item_count: int = 0
			for entity: Dictionary in gm.turn_order:
				var uid: int = int(entity.get("uid", -1))
				if gm.is_alive(entity) and not seen.has(uid):
					seen[uid] = true
					item_count += 1
			for summon: Dictionary in gm.summons:
				var uid: int = int(summon.get("uid", -1))
				if gm.is_alive(summon) and not seen.has(uid):
					seen[uid] = true
					item_count += 1
			var needed_height: float = 8.0 + float(item_count) * 106.0 + 46.0
			if not gm.active_entity.is_empty():
				needed_height += 28.0
			custom_minimum_size = Vector2(154.0, maxf(needed_height, 300.0))
		queue_redraw()

	func _append_timeline_branch(uid: int, current_by_uid: Dictionary, summons_by_owner: Dictionary, order: Array, seen: Dictionary) -> void:
		if seen.has(uid):
			return
		seen[uid] = true
		if current_by_uid.has(uid):
			order.append(current_by_uid[uid])
		# Chaque invocation est placée juste après son invocateur, avant les combattants suivants.
		for child_uid: int in summons_by_owner.get(uid, []):
			_append_timeline_branch(child_uid, current_by_uid, summons_by_owner, order, seen)

	func _draw() -> void:
		if gm == null:
			return
		_entity_rects.clear()
		var font: Font = ThemeDB.fallback_font
		if int(gm.get("_epoch")) != _epoch_seen:
			_epoch_seen = int(gm.get("_epoch"))
			_initial_order_uids.clear()
			_numbered_uids.clear()
		# Préparation (placement) : l'ordre n'est pas encore tiré ; on montre les vraies équipes en aperçu.
		var tord: Array = gm.turn_order
		if tord.is_empty() and not gm.players.is_empty():
			tord = gm.all_entities()
			tord.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("agility", 0)) > float(b.get("agility", 0)))
			if _epoch_seen != -2:
				_initial_order_uids.clear()
				_numbered_uids.clear()
			_epoch_seen = -2       # l'ordre réel remplacera l'aperçu au lancement
		if tord.is_empty():
			# Un repère discret évite une timeline totalement vide pendant les transitions.
			var empty_bg := StyleBoxFlat.new()
			empty_bg.bg_color = Color(0.03, 0.05, 0.09, 0.45)
			empty_bg.border_color = Color(0.4, 0.5, 0.7, 0.35)
			empty_bg.set_border_width_all(1)
			empty_bg.set_corner_radius_all(12)
			draw_style_box(UiSkin.remap_box(empty_bg), Rect2(8.0, 8.0, maxf(0.0, size.x - 16.0), 48.0))
			return
		# Mémoriser l'ordre d'initiative initial : il ne tourne plus autour du personnage actif.
		# Les personnages morts disparaissent, mais les survivants gardent leur position relative.
		if _initial_order_uids.is_empty():
			for initial_entity: Dictionary in tord:
				if String(initial_entity.get("entity_type", "")) != "Summon":
					_initial_order_uids.append(int(initial_entity.get("uid", -1)))
		var current_by_uid: Dictionary = {}
		for current_entity: Dictionary in tord:
			if gm.is_alive(current_entity):
				current_by_uid[int(current_entity.get("uid", -1))] = current_entity
		# Index des invocations par propriétaire : fonctionne quel que soit le métier
		# du lanceur, et permet aussi de rattacher une invocation à une autre invocation.
		var summons_by_owner: Dictionary = {}
		for summon: Dictionary in gm.summons:
			if not gm.is_alive(summon):
				continue
			var owner_uid: int = int(summon.get("owner", -1))
			if not summons_by_owner.has(owner_uid):
				summons_by_owner[owner_uid] = []
			summons_by_owner[owner_uid].append(int(summon.get("uid", -1)))
		var order: Array = []
		var seen: Dictionary = {}
		for initial_uid: int in _initial_order_uids:
			_append_timeline_branch(initial_uid, current_by_uid, summons_by_owner, order, seen)
		# Filet de sécurité pour toute entité créée dynamiquement sans parent connu.
		for current_entity: Dictionary in tord:
			var current_uid: int = int(current_entity.get("uid", -1))
			if gm.is_alive(current_entity) and not seen.has(current_uid):
				_append_timeline_branch(current_uid, current_by_uid, summons_by_owner, order, seen)
		# Numéros d'ordre (timeline + zone de combat), pour repérer des unités de même skin.
		# Recalculés quand une nouvelle unité (invocation, résurrection) entre dans la
		# timeline ; une mort ne décale pas les numéros des autres.
		var must_renumber: bool = false
		for oe: Dictionary in order:
			if not _numbered_uids.has(int(oe.get("uid", -1))):
				must_renumber = true
				break
		if must_renumber:
			for oi: int in range(order.size()):
				var ou: int = int(order[oi].get("uid", -1))
				order[oi]["ord"] = oi + 1
				_numbered_uids[ou] = true
		# Colonne verticale : l'ordre reste fixe ; seule la vignette active est agrandie.
		var active_uid: int = int(gm.active_entity.get("uid", -1))
		var total_h: float = 0.0
		for e_for_height: Dictionary in order:
			var active_for_height: bool = int(e_for_height.get("uid", -1)) == active_uid
			total_h += (124.0 if active_for_height else 96.0) + 10.0
		# Le contenu est plus haut que la fenêtre lorsque la timeline déborde ;
		# le ScrollContainer expose alors les portraits suivants au défilement.
		var y: float = 4.0
		for k: int in range(order.size()):
			var e2: Dictionary = order[k]
			var big: bool = int(e2.get("uid", -1)) == active_uid
			var w: float = 124.0 if big else 96.0
			var x: float = (size.x - w) * 0.5
			var team_col: Color = Color(0.22, 0.45, 0.85)
			if e2["entity_type"] == "Summon":
				team_col = Color(0.25, 0.70, 0.45)
			elif e2["team"] == "enemy":
				team_col = Color(0.80, 0.22, 0.20)
			var bg := StyleBoxFlat.new()
			bg.bg_color = team_col.darkened(0.55)
			bg.border_color = Color(1.0, 0.85, 0.25) if big else team_col.lightened(0.15)
			bg.set_border_width_all(4 if big else 3)
			bg.set_corner_radius_all(14)
			bg.shadow_color = Color(0, 0, 0, 0.5)
			bg.shadow_size = 5
			var rect := Rect2(x, y, w, w)
			# Zone de sélection légèrement élargie pour faciliter les taps.
			_entity_rects[int(e2.get("uid", -1))] = rect.grow(3.0)
			draw_style_box(UiSkin.remap_box(bg), rect)
			var tex: Texture2D = Portraits.get_texture(e2)
			if tex != null:
				draw_texture_rect_region(tex, rect.grow(-6.0), Portraits.head_region(tex))
			else:
				var col: Color = e2.get("color", Color(0.6, 0.6, 0.6))
				draw_circle(rect.get_center(), w * 0.32, col)
				draw_string(font, rect.position + Vector2(0, w * 0.6), String(e2["classe"]).substr(0, 3), HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color.WHITE)
			var ord_no: int = int(e2.get("ord", 0))
			if ord_no > 0:
				var bc := Vector2(x + 17.0, y + 17.0)
				draw_circle(bc, 15.0, Color(0, 0, 0, 0.85))
				draw_circle(bc, 13.0, EntityView.ord_color(e2))
				draw_string(font, bc + Vector2(-13.0, 7.0), str(ord_no), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 20, EntityView.ord_text_color(e2))
			# Barre de vie
			var ratio: float = clampf(float(e2["current_pv"]) / maxf(1.0, float(e2["max_pv"])), 0.0, 1.0)
			var hb := Rect2(x + 4.0, y + w - 12.0, w - 8.0, 8.0)
			draw_rect(hb, Color(0, 0, 0, 0.8))
			draw_rect(Rect2(hb.position, Vector2(hb.size.x * ratio, hb.size.y)), Color(0.35, 0.9, 0.4) if e2["team"] == "player" else Color(0.95, 0.3, 0.25))
			if big:
				# Nom entier : police réduite si besoin (« Archer Sylvestre » n'est plus coupé)
				var nm_t: String = Loc.t(String(e2["classe"]))
				var room: float = w + 34.0
				var nfs: int = 18
				while nfs > 12 and font.get_string_size(nm_t, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
					nfs -= 1
				if font.get_string_size(nm_t, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room and nm_t.contains(" "):
					nm_t = nm_t.split(" ")[0]
				draw_string_outline(font, Vector2(x - 17.0, y + w + 22.0), nm_t, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, 5, Color(0, 0, 0, 0.9))
				draw_string(font, Vector2(x - 17.0, y + w + 22.0), nm_t, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, Color(1, 0.95, 0.75))
			y += w + (28.0 if big else 10.0)


class StatsView extends Control:
	## Vignette du personnage actif (refonte V5) : grand portrait encadré, nom + classe,
	## barre de PV épaisse (graduations, couleur selon l'état), effets en cours avec durée,
	## gemmes hexagonales PA / PM et bandeau de tour.
	var gm: Node = null

	func _process(_d: float) -> void:
		queue_redraw()

	static func _hex(c: Vector2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i: int in range(6):
			var a: float = PI / 6.0 + float(i) * TAU / 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		return pts

	## V42 : points du périmètre arrondi d'un rectangle, dans le sens horaire
	## en partant du haut du coin haut-gauche (haut → droite → bas → gauche).
	func _timer_rect_points(rect: Rect2, radius: float, seg: float = 6.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
		var x0: float = rect.position.x
		var y0: float = rect.position.y
		var x1: float = rect.end.x
		var y1: float = rect.end.y
		var c_tl := Vector2(x0 + r, y0 + r)
		var c_tr := Vector2(x1 - r, y0 + r)
		var c_br := Vector2(x1 - r, y1 - r)
		var c_bl := Vector2(x0 + r, y1 - r)
		# 1. Côté haut : (x0+r, y0) → (x1-r, y0)
		pts.append(Vector2(x0 + r, y0))
		var n: int = maxi(2, int((x1 - r - (x0 + r)) / seg))
		for i: int in range(1, n + 1):
			pts.append(Vector2(x0 + r + (x1 - r - (x0 + r)) * float(i) / float(n), y0))
		# 2. Arc haut-droite : angles 3PI/2 → TAU
		n = maxi(2, int(r * (TAU - PI * 1.5) / seg))
		for i: int in range(1, n + 1):
			var a: float = PI * 1.5 + (TAU - PI * 1.5) * float(i) / float(n)
			pts.append(c_tr + Vector2(cos(a), sin(a)) * r)
		# 3. Côté droit : (x1, y0+r) → (x1, y1-r)
		n = maxi(2, int((y1 - r - (y0 + r)) / seg))
		for i: int in range(1, n + 1):
			pts.append(Vector2(x1, y0 + r + (y1 - r - (y0 + r)) * float(i) / float(n)))
		# 4. Arc bas-droite : angles 0 → PI/2
		n = maxi(2, int(r * (PI * 0.5) / seg))
		for i: int in range(1, n + 1):
			var a2: float = 0.0 + (PI * 0.5) * float(i) / float(n)
			pts.append(c_br + Vector2(cos(a2), sin(a2)) * r)
		# 5. Côté bas : (x1-r, y1) → (x0+r, y1)
		n = maxi(2, int((x1 - r - (x0 + r)) / seg))
		for i: int in range(1, n + 1):
			pts.append(Vector2(x1 - r - (x1 - r - (x0 + r)) * float(i) / float(n), y1))
		# 6. Arc bas-gauche : angles PI/2 → PI
		n = maxi(2, int(r * (PI * 0.5) / seg))
		for i: int in range(1, n + 1):
			var a3: float = PI * 0.5 + (PI * 0.5) * float(i) / float(n)
			pts.append(c_bl + Vector2(cos(a3), sin(a3)) * r)
		# 7. Côté gauche : (x0, y1-r) → (x0, y0+r)
		n = maxi(2, int((y1 - r - (y0 + r)) / seg))
		for i: int in range(1, n + 1):
			pts.append(Vector2(x0, y1 - r - (y1 - r - (y0 + r)) * float(i) / float(n)))
		# 8. Arc haut-gauche : angles PI → 3PI/2 (referme sur le premier point)
		n = maxi(2, int(r * (PI * 0.5) / seg))
		for i: int in range(1, n + 1):
			var a4: float = PI + (PI * 0.5) * float(i) / float(n)
			pts.append(c_tl + Vector2(cos(a4), sin(a4)) * r)
		return pts

	## V42 : halo atténué du périmètre complet (fond de la jauge de timer).
	func _draw_timer_track(rect: Rect2, col: Color, alpha: float) -> void:
		var pts: PackedVector2Array = _timer_rect_points(rect, 22.0)
		draw_polyline(pts, Color(col.r, col.g, col.b, alpha), 3.0, true)

	## V42 : jauge du timer — dessine `ratio` (0..1) du périmètre rectangulaire
	## en partant du coin haut-gauche, dans le sens horaire. Fluide (polyline).
	func _draw_timer_gauge(rect: Rect2, ratio: float, col: Color, pulse: float) -> void:
		if ratio <= 0.0:
			return
		var pts: PackedVector2Array = _timer_rect_points(rect, 22.0)
		var total: int = pts.size()
		# Longueur cumulée le long du périmètre
		var cum := PackedFloat32Array()
		cum.resize(total)
		cum[0] = 0.0
		for i: int in range(1, total):
			cum[i] = cum[i - 1] + pts[i].distance_to(pts[i - 1])
		var perim: float = cum[total - 1]
		if perim <= 0.0:
			return
		var target: float = perim * clampf(ratio, 0.0, 1.0)
		# Points à dessiner jusqu'à la longueur cible
		var out := PackedVector2Array()
		out.append(pts[0])
		for i: int in range(1, total):
			if cum[i] >= target:
				# Interpolation pour finir exactement à la bonne longueur
				var seg_len: float = cum[i] - cum[i - 1]
				var t: float = 0.0 if seg_len <= 0.0 else (target - cum[i - 1]) / seg_len
				out.append(pts[i - 1].lerp(pts[i], clampf(t, 0.0, 1.0)))
				break
			out.append(pts[i])
		if out.size() < 2:
			return
		# Trait principal
		draw_polyline(out, col, 4.0, true)
		# Extrémité lumineuse (pastille) à la position courante + lueur
		var tip: Vector2 = out[out.size() - 1]
		draw_circle(tip, 6.0 + pulse * 1.5, Color(col.r, col.g, col.b, 0.35 * (0.5 + 0.5 * pulse)))
		draw_circle(tip, 3.5, Color(0.9, 0.98, 1.0))

	func _gem(c: Vector2, r: float, dark: Color, light: Color, text: String) -> void:
		var font: Font = ThemeDB.fallback_font
		draw_colored_polygon(_hex(c + Vector2(0, 3), r + 3.0), Color(0, 0, 0, 0.5))
		draw_colored_polygon(_hex(c, r + 3.0), Color(0.02, 0.03, 0.07))
		draw_colored_polygon(_hex(c, r), dark)
		draw_colored_polygon(_hex(c + Vector2(0, -2), r * 0.82), light)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.2), c + Vector2(-r * 0.2, -r * 0.8), c + Vector2(r * 0.3, -r * 0.8), c + Vector2(-r * 0.1, -r * 0.25)]), Color(1, 1, 1, 0.22))
		var fs: int = 28 if text.length() <= 1 else 23
		draw_string_outline(font, c + Vector2(-r, float(fs) * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, 6, Color(0, 0, 0, 0.92))
		draw_string(font, c + Vector2(-r, float(fs) * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color.WHITE)

	func _draw() -> void:
		if gm == null or gm.active_entity.is_empty():
			return
		var e: Dictionary = gm.active_entity
		var font: Font = ThemeDB.fallback_font
		var is_player: bool = e["team"] == "player"
		var team_col: Color = Color(0.36, 0.52, 0.85) if is_player else Color(0.85, 0.3, 0.28)
		# Cadre
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.07, 0.12, 0.93)
		bg.border_color = team_col.lightened(0.1)
		bg.set_border_width_all(2)
		bg.set_corner_radius_all(20)
		bg.shadow_color = Color(0, 0, 0, 0.55)
		bg.shadow_size = 8
		draw_style_box(UiSkin.remap_box(bg), Rect2(Vector2.ZERO, size))
		# V42 : jauge jaune-or du timer de tour autour de TOUTE la vignette
		# rectangulaire (tête + PV + PA/PM). Le périmètre restant est proportionnel
		# au temps restant : 100 % au début du tour, 0 % à l'expiration.
		var tt_dur: float = 0.0
		var tt_rem: float = 0.0
		if gm is GameManager:
			tt_dur = (gm as GameManager).turn_timer_duration
			tt_rem = (gm as GameManager).turn_timer_remaining
		if tt_dur > 0.0:
			var ratio_t: float = clampf(tt_rem / tt_dur, 0.0, 1.0)
			# Cyan clair : se distingue du bouton FIN DU TOUR (jaune) et de la barre de PV (verte)
			var gold: Color = Color(0.35, 0.85, 1.0)
			# Pulsation de l'extrémité (plus rapide quand il reste peu de temps)
			var pulse_t: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / (260.0 - 160.0 * ratio_t))
			# Halo de fond (périmètre complet, atténué)
			_draw_timer_track(Rect2(Vector2.ZERO, size).grow(5.0), gold, 0.18)
			# Jauge : périmètre parcouru proportionnellement au temps restant
			_draw_timer_gauge(Rect2(Vector2.ZERO, size).grow(5.0), ratio_t, gold, pulse_t)
			# Compte à rebours dans le coin haut-droit de la vignette
			var secs: int = ceili(tt_rem)
			var tcol: Color = gold if ratio_t > 0.3 else Color(1.0, 0.45, 0.3)
			var tfs: int = 22 if secs >= 10 else 26
			draw_string_outline(font, Vector2(size.x - 96, 30), "⏱ %d" % secs, HORIZONTAL_ALIGNMENT_CENTER, 90.0, tfs, 5, Color(0, 0, 0, 0.92))
			draw_string(font, Vector2(size.x - 96, 30), "⏱ %d" % secs, HORIZONTAL_ALIGNMENT_CENTER, 90.0, tfs, tcol)
		var tint := StyleBoxFlat.new()
		tint.bg_color = Color(team_col.r, team_col.g, team_col.b, 0.13)
		tint.set_corner_radius_all(18)
		draw_style_box(UiSkin.remap_box(tint), Rect2(3, 3, size.x - 6, 46))
		# Portrait
		var pr := Rect2(12, 14, 100, 100)
		var halo := StyleBoxFlat.new()
		halo.bg_color = Color(team_col.r, team_col.g, team_col.b, 0.35)
		halo.set_corner_radius_all(20)
		halo.shadow_color = Color(team_col.r, team_col.g, team_col.b, 0.45)
		halo.shadow_size = 10
		draw_style_box(UiSkin.remap_box(halo), pr.grow(2.0))
		var pbg := StyleBoxFlat.new()
		pbg.bg_color = team_col.darkened(0.6)
		pbg.border_color = Color(1, 0.84, 0.3)
		pbg.set_border_width_all(3)
		pbg.set_corner_radius_all(16)
		draw_style_box(UiSkin.remap_box(pbg), pr)
		var tex: Texture2D = Portraits.get_texture(e)
		if tex != null:
			draw_texture_rect_region(tex, pr.grow(-5.0), Portraits.head_region(tex))
		else:
			draw_circle(pr.get_center(), 32.0, e.get("color", Color(0.6, 0.6, 0.6)))
		# Badge de niveau (coin bas-droit du portrait)
		var lvl: int = int(e.get("level", 1))
		var bc := Vector2(pr.end.x - 6.0, pr.end.y - 6.0)
		draw_circle(bc + Vector2(0, 2), 17.0, Color(0, 0, 0, 0.5))
		draw_circle(bc, 17.0, Color(0.02, 0.03, 0.07))
		draw_circle(bc, 14.5, Color(0.95, 0.72, 0.18))
		draw_circle(bc + Vector2(0, -1.5), 12.0, Color(1.0, 0.86, 0.38))
		draw_string(font, bc + Vector2(-15, 6), str(lvl), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 17, Color(0.25, 0.14, 0.02))
		# Nom et classe
		var full: String = String(e["name"])
		var short: String = Loc.t(full.split(" Lv")[0])
		var sub: String = Loc.t("Familier" if e.get("entity_type", "") == "Summon" else String(e.get("classe", "")))
		draw_string_outline(font, Vector2(128, 36), short, HORIZONTAL_ALIGNMENT_LEFT, size.x - 140.0, 24, 5, Color(0, 0, 0, 0.92))
		draw_string(font, Vector2(128, 36), short, HORIZONTAL_ALIGNMENT_LEFT, size.x - 140.0, 24, Color(1, 0.95, 0.8))
		draw_string(font, Vector2(128, 56), Loc.t("%s · niveau %d" % [sub, lvl]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 140.0, 14, Color(0.7, 0.78, 0.92))
		# Barre de PV
		var hb := Rect2(128, 66, size.x - 144.0, 24)
		var hpf: StyleBoxFlat = StyleBoxFlat.new()
		hpf.bg_color = Color(0.02, 0.03, 0.06, 0.95)
		hpf.border_color = Color(0.5, 0.6, 0.78, 0.9)
		hpf.set_border_width_all(2)
		hpf.set_corner_radius_all(9)
		draw_style_box(UiSkin.remap_box(hpf), hb.grow(2.0))
		var ratio: float = clampf(float(e["current_pv"]) / maxf(1.0, float(e["max_pv"])), 0.0, 1.0)
		var fill_col: Color
		if not is_player:
			fill_col = Color(0.9, 0.28, 0.25)
		elif ratio > 0.5:
			fill_col = Color(0.30, 0.86, 0.36)
		elif ratio > 0.25:
			fill_col = Color(0.95, 0.74, 0.2)
		else:
			fill_col = Color(0.92, 0.28, 0.24)
		var fw: float = hb.size.x * ratio
		if fw > 1.0:
			var fl := StyleBoxFlat.new()
			fl.bg_color = fill_col.darkened(0.2)
			fl.set_corner_radius_all(7)
			draw_style_box(UiSkin.remap_box(fl), Rect2(hb.position, Vector2(fw, hb.size.y)))
			var hi := StyleBoxFlat.new()
			hi.bg_color = fill_col.lightened(0.25)
			hi.set_corner_radius_all(6)
			draw_style_box(UiSkin.remap_box(hi), Rect2(hb.position + Vector2(2, 2), Vector2(maxf(0.0, fw - 4.0), hb.size.y * 0.42)))
		for q: int in range(1, 4):
			var qx: float = hb.position.x + hb.size.x * float(q) * 0.25
			draw_line(Vector2(qx, hb.position.y + 3), Vector2(qx, hb.end.y - 3), Color(0, 0, 0, 0.35), 1.5)
		var hp_txt: String = "%d / %d" % [int(e["current_pv"]), int(e["max_pv"])]
		draw_string_outline(font, hb.position + Vector2(0, 19), hp_txt, HORIZONTAL_ALIGNMENT_CENTER, hb.size.x, 16, 4, Color(0, 0, 0, 0.92))
		draw_string(font, hb.position + Vector2(0, 19), hp_txt, HORIZONTAL_ALIGNMENT_CENTER, hb.size.x, 16, Color.WHITE)
		# Effets en cours
		var cx: float = 128.0
		var shown: int = 0
		for st: Dictionary in e.get("statuses", []):
			if shown >= 5:
				break
			var info: Dictionary = Combat.status_info(String(st["id"]))
			var label: String = "%s %d" % [Loc.t(String(info["label"])), int(st["turns"])]
			var cw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
			var ccol: Color = info["color"]
			var chip := StyleBoxFlat.new()
			chip.bg_color = Color(ccol.r * 0.3, ccol.g * 0.3, ccol.b * 0.3, 0.95)
			chip.border_color = ccol
			chip.set_border_width_all(1)
			chip.set_corner_radius_all(9)
			draw_style_box(UiSkin.remap_box(chip), Rect2(cx, 99, cw, 19))
			draw_string(font, Vector2(cx + 7, 113), label, HORIZONTAL_ALIGNMENT_LEFT, cw, 12, ccol.lightened(0.5))
			cx += cw + 4.0
			shown += 1
		# Gemmes PA / PM + bandeau de tour
		# déc. 2026 : rangée PA / PM / tour sous le portrait et les effets, bien au-dessus des boutons
		var gy: float = 150.0
		_gem(Vector2(40, gy), 21.0, Color(0.05, 0.25, 0.65), Color(0.2, 0.62, 1.0), "%d" % int(e["current_pa"]))
		draw_string_outline(font, Vector2(66, gy + 5), Loc.t("PA"), HORIZONTAL_ALIGNMENT_LEFT, 30.0, 15, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(66, gy + 5), Loc.t("PA"), HORIZONTAL_ALIGNMENT_LEFT, 30.0, 15, Color(0.6, 0.8, 1.0))
		_gem(Vector2(130, gy), 21.0, Color(0.05, 0.4, 0.15), Color(0.25, 0.8, 0.35), "%d" % int(e["current_pm"]))
		draw_string_outline(font, Vector2(156, gy + 5), Loc.t("PM"), HORIZONTAL_ALIGNMENT_LEFT, 30.0, 15, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(156, gy + 5), Loc.t("PM"), HORIZONTAL_ALIGNMENT_LEFT, 30.0, 15, Color(0.6, 1.0, 0.7))
		var mine: bool = gm.current_turn == 0
		var rest: String = Loc.t("À vous" if mine else ("Auto…" if gm.auto_mode else "Adverse"))
		var turn_box := StyleBoxFlat.new()
		turn_box.bg_color = Color(1, 0.8, 0.2, 0.16) if mine else Color(0.9, 0.3, 0.25, 0.16)
		turn_box.border_color = Color(1, 0.85, 0.4) if mine else Color(1, 0.55, 0.5)
		turn_box.set_border_width_all(1)
		turn_box.set_corner_radius_all(12)
		draw_style_box(UiSkin.remap_box(turn_box), Rect2(size.x - 140, gy - 18, 124, 36))
		draw_string(font, Vector2(size.x - 140, gy - 3), Loc.t("TOUR %d" % int(gm.turn_count)), HORIZONTAL_ALIGNMENT_CENTER, 124.0, 13, Color(0.85, 0.9, 1.0))
		draw_string(font, Vector2(size.x - 140, gy + 12), rest, HORIZONTAL_ALIGNMENT_CENTER, 124.0, 13, Color(1, 0.88, 0.45) if mine else Color(1, 0.6, 0.55))
		# Aide : pour les effets, un nom de classe sur la ligne du bas si l'entité n'a rien
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ═══════════════════════════════════════════════════════════════════════════
#  Construction
# ═══════════════════════════════════════════════════════════════════════════

func init(manager: Node) -> void:
	if _initialized or manager == null:
		return
	_initialized = true
	game_manager = manager
	_spell_scale = MOBILE_SPELL_SCALE if _is_mobile() else 1.0
	# Le HUD doit toujours passer au-dessus des Node2D du plateau, y compris
	# après les changements de scène et sur les exports Android.
	layer = 20
	visible = true
	_grid = get_node_or_null("../GridManager")

	# Supprime les anciens contrôles statiques (Tour des joueurs, Joueur : -,
	# panneau de sorts vide, etc.). Les masquer ne suffisait pas dans toutes
	# les scènes héritées et pouvait laisser apparaître un HUD fantôme.
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()

	_build_ui()
	if UiSkin.on:
		UiSkin.reskin(_root)
		if not get_tree().node_added.is_connected(_on_node_added_skin):
			get_tree().node_added.connect(_on_node_added_skin)
	_connect_signals()
	_refresh()
	# Réaffirme la visibilité après la première passe de layout du CanvasLayer.
	call_deferred("_restore_hud_visibility")


func set_suppressed(on: bool) -> void:
	suppressed = on
	visible = not on


func _restore_hud_visibility() -> void:
	if not is_instance_valid(_root):
		return
	layer = 20
	visible = not suppressed
	_root.visible = true
	for control: Control in [_timeline, _stats, _spell_scroll, _end_btn, _pivot_btn, _quit_btn]:
		if is_instance_valid(control):
			control.visible = true
	_root.queue_redraw()


func _connect_signals() -> void:
	if _grid != null and _grid.has_signal("hover_changed") and not _grid.is_connected("hover_changed", _on_terrain_hover):
		_grid.connect("hover_changed", _on_terrain_hover)
	if not game_manager.turn_started.is_connected(_on_turn_started):
		game_manager.turn_started.connect(_on_turn_started)
	if not game_manager.state_changed.is_connected(_refresh):
		game_manager.state_changed.connect(_refresh)
	if not game_manager.turn_timer_ticked.is_connected(_on_timer_tick):
		game_manager.turn_timer_ticked.connect(_on_timer_tick)
	if not game_manager.spell_selected.is_connected(_on_spell_state):
		game_manager.spell_selected.connect(_on_spell_state)
	if not game_manager.message_requested.is_connected(_on_message):
		game_manager.message_requested.connect(_on_message)
	if not game_manager.game_ended.is_connected(_on_game_ended):
		game_manager.game_ended.connect(_on_game_ended)
	if not game_manager.fx.is_connected(_on_fx):
		game_manager.fx.connect(_on_fx)
	if not game_manager.entity_moved.is_connected(_on_tuto_moved):
		game_manager.entity_moved.connect(_on_tuto_moved)
	if not game_manager.spell_casted.is_connected(_on_tuto_cast):
		game_manager.spell_casted.connect(_on_tuto_cast)
	# Les détails ne s’affichent plus au survol du plateau : ils sont réservés à l’appui long sur un avatar.


## V491 : retraits de la zone sûre de l'écran (encoche, coins arrondis, barre système Android),
## exprimés dans les coordonnées du HUD : gauche, haut, droite, bas. (0, 0, 0, 0) si inconnu.
func safe_insets() -> Vector4:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var win: Window = get_window()
	if win == null or vs.x < 100.0 or vs.y < 100.0:
		return Vector4.ZERO
	var ws: Vector2 = Vector2(win.size)
	if ws.x < 10.0 or ws.y < 10.0:
		return Vector4.ZERO
	var area: Rect2i = DisplayServer.get_display_safe_area()
	if area.size.x <= 0 or area.size.y <= 0:
		return Vector4.ZERO
	var k: float = vs.x / ws.x
	var l: float = clampf(float(area.position.x) * k, 0.0, vs.x * 0.15)
	var t: float = clampf(float(area.position.y) * k, 0.0, vs.y * 0.15)
	var r: float = clampf((ws.x - float(area.position.x + area.size.x)) * k, 0.0, vs.x * 0.15)
	var b: float = clampf((ws.y - float(area.position.y + area.size.y)) * k, 0.0, vs.y * 0.15)
	return Vector4(l, t, r, b)


func _start_hud_guard() -> void:
	if _hud_guard != null:
		return
	_hud_guard = Timer.new()
	_hud_guard.wait_time = 0.3
	_hud_guard.one_shot = false
	_hud_guard.autostart = true
	_hud_guard.timeout.connect(ensure_hud_layout)
	add_child(_hud_guard)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(ensure_hud_layout):
		vp.size_changed.connect(ensure_hud_layout)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN \
			or what == NOTIFICATION_WM_SIZE_CHANGED:
		if _initialized:
			ensure_hud_layout.call_deferred()


## Vérifie que le HUD occupe bien tout l'écran et que la barre de sorts / la timeline ont une taille
## valide ; sinon réapplique la mise en page de référence. Renvoie true si une correction a eu lieu.
func ensure_hud_layout() -> bool:
	if not _initialized or not is_instance_valid(_root) or _hud_layout.is_empty():
		return false
	var fixed: bool = false
	var vs: Vector2 = _root.get_viewport().get_visible_rect().size
	if vs.x < 100.0 or vs.y < 100.0:
		return false
	if _root.position.length() > 0.5 or _root.size.distance_to(vs) > 1.0:
		_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.position = Vector2.ZERO
		_root.size = vs
		fixed = true
	# V491 : le HUD se décale du retrait de zone sûre (encoche, barre de navigation Android).
	var safe: Vector4 = safe_insets()
	for ctl: Variant in _hud_layout.keys():
		var c := ctl as Control
		if not is_instance_valid(c):
			continue
		var l: Array = _hud_layout[ctl]
		var tl: float = float(l[5]) + safe.y
		var bad: bool = c.size.x < 20.0 or c.size.y < 20.0 \
				or absf(c.anchor_bottom - float(l[3])) > 0.01 or absf(c.offset_top - tl) > 0.5
		if bad or fixed:
			c.anchor_left = l[0]
			c.anchor_top = l[1]
			c.anchor_right = l[2]
			c.anchor_bottom = l[3]
			c.offset_left = float(l[4]) + safe.x
			c.offset_top = tl
			c.offset_right = float(l[6]) - safe.z
			c.offset_bottom = float(l[7]) - safe.w
			fixed = true
	# Barre de sorts vide alors qu'un héros a des sorts : on la reconstruit.
	if _spell_box != null and _spell_box.get_child_count() == 0:
		var owner_e: Dictionary = _get_spell_bar_owner(game_manager.active_entity)
		if not owner_e.is_empty():
			_rebuild_spell_bar(owner_e)
			fixed = true
	_root.visible = true
	visible = not suppressed
	for ctl2: Control in [_timeline_scroll, _timeline, _stats, _spell_scroll]:
		if is_instance_valid(ctl2):
			ctl2.visible = true
			ctl2.modulate.a = 1.0
	if fixed:
		_root.queue_redraw()
	return fixed


func _on_hud_resized() -> void:
	# Relance le layout des contrôles ancrés après un changement de viewport.
	if _root == null:
		return
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _timeline != null:
		_timeline.queue_redraw()
	if _stats != null:
		_stats.queue_redraw()


func _skin_later(ref: WeakRef) -> void:
	var n := ref.get_ref() as Node
	if is_instance_valid(_root) and is_instance_valid(n) and _root.is_ancestor_of(n):
		UiSkin.reskin(n)


func _on_node_added_skin(n: Node) -> void:
	if UiSkin.on and n is Control and is_instance_valid(_root) and _root.is_ancestor_of(n):
		_skin_later.call_deferred(weakref(n))


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "HUD"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.set_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = true
	_root.z_index = 1000
	add_child(_root)
	# Les contrôles de CanvasLayer n'héritent pas toujours de la taille attendue
	# lorsque le viewport est redimensionné par le mode stretch Android.
	_root.resized.connect(_on_hud_resized)

	# Timeline verticale défilante : les invocations ne peuvent plus pousser
	# les derniers portraits hors écran. Le geste tactile fait défiler le contenu.
	var tl_scroll := ScrollContainer.new()
	tl_scroll.name = "TimelineScroll"
	tl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tl_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tl_scroll.follow_focus = false
	tl_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	tl_scroll.anchor_left = 1.0
	tl_scroll.anchor_right = 1.0
	tl_scroll.anchor_top = 0.0
	tl_scroll.anchor_bottom = 1.0
	tl_scroll.offset_left = -168.0
	tl_scroll.offset_right = -14.0
	tl_scroll.offset_top = 76.0
	tl_scroll.offset_bottom = -208.0
	_root.add_child(tl_scroll)
	_timeline_scroll = tl_scroll
	var tl := TimelineView.new()
	tl.gm = game_manager
	tl.grid = _grid
	tl._scroll_container = tl_scroll
	tl.inspect_requested.connect(_on_timeline_inspect)
	tl.target_requested.connect(_on_timeline_target)
	tl.mouse_filter = Control.MOUSE_FILTER_STOP
	tl.custom_minimum_size = Vector2(154.0, 300.0)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_scroll.add_child(tl)
	_timeline = tl

	# Vignette du personnage actif : en haut à gauche, au-dessus du plateau.
	# Le bouton FIN DU TOUR est intégré à la vignette (zone basse réservée).
	var st := StatsView.new()
	st.gm = game_manager
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.anchor_top = 0.0
	st.anchor_bottom = 0.0
	st.offset_left = 18.0
	st.offset_right = 458.0
	st.offset_top = 14.0
	st.offset_bottom = 266.0          # déc. 2026 : vignette plus haute, rien ne se chevauche
	_root.add_child(st)
	_stats = st

	# Barre de sorts verticale sous le portrait ; le défilement est vertical.
	var badge_w: float = 90.0 * _spell_scale
	var badge_h: float = 62.0 * _spell_scale
	_spell_scroll = ScrollContainer.new()
	_spell_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_spell_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_spell_scroll.anchor_left = 0.0
	_spell_scroll.anchor_right = 0.0
	_spell_scroll.anchor_top = 0.0
	_spell_scroll.anchor_bottom = 1.0
	_spell_scroll.offset_left = 18.0
	_spell_scroll.offset_right = 18.0 + badge_w + 18.0
	_spell_scroll.offset_top = 306.0        # Passe UX : descendue, loin du bouton FIN DU TOUR
	_spell_scroll.offset_bottom = -20.0
	_spell_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	var spell_panel := PanelContainer.new()
	spell_panel.anchor_left = 0.0
	spell_panel.anchor_right = 0.0
	spell_panel.anchor_top = 0.0
	spell_panel.anchor_bottom = 1.0
	spell_panel.offset_left = 10.0
	spell_panel.offset_right = 18.0 + badge_w + 26.0
	spell_panel.offset_top = 298.0
	spell_panel.offset_bottom = -12.0
	spell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spell_panel.add_theme_stylebox_override("panel", _flat(Color(0.03, 0.05, 0.09, 0.30), Color(0.35, 0.48, 0.65, 0.35), 20, 1))
	_root.add_child(spell_panel)
	_root.add_child(_spell_scroll)
	_hud_layout = {}
	for ctl: Control in [tl_scroll, st, spell_panel, _spell_scroll]:
		_hud_layout[ctl] = [ctl.anchor_left, ctl.anchor_top, ctl.anchor_right, ctl.anchor_bottom,
			ctl.offset_left, ctl.offset_top, ctl.offset_right, ctl.offset_bottom]
	_start_hud_guard()
	# Une seule colonne de badges ; le ScrollContainer gère le débordement vertical.
	_spell_box = VBoxContainer.new()
	_spell_box.add_theme_constant_override("separation", int(6.0 * _spell_scale))
	_spell_scroll.add_child(_spell_box)

	# Infobulle de sort
	_tip_panel = PanelContainer.new()
	var tip_st: StyleBoxFlat = _flat(Color(0.06, 0.08, 0.14, 0.93), Color(1, 0.85, 0.35), 14, 2)
	tip_st.content_margin_left = 12
	tip_st.content_margin_right = 12
	tip_st.content_margin_top = 6
	tip_st.content_margin_bottom = 8
	_tip_panel.add_theme_stylebox_override("panel", tip_st)
	# V39 : en bas à gauche, à droite de la barre de sorts. Le plateau isométrique laisse ce coin libre
	# (seul le flanc de l'île y passe) : l'infobulle ne masque plus les cases ciblées.
	_tip_panel.anchor_left = 0.0
	_tip_panel.anchor_right = 0.0
	_tip_panel.anchor_top = 1.0
	_tip_panel.anchor_bottom = 1.0
	_tip_panel.offset_left = 18.0 + badge_w + 40.0
	_tip_panel.offset_right = 18.0 + badge_w + 40.0 + 372.0 * _spell_scale
	_tip_panel.offset_top = -160.0
	_tip_panel.offset_bottom = -12.0
	_tip_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.visible = false
	_tip_label = Label.new()
	_tip_label.add_theme_font_size_override("font_size", int(21.0 * _spell_scale))
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(340.0 * _spell_scale, 0)
	_tip_panel.add_child(_tip_label)
	_root.add_child(_tip_panel)

	# Bouton fin de tour
	_end_btn = Button.new()
	_end_btn.text = "FIN DU TOUR"
	_end_btn.add_theme_font_size_override("font_size", 20)
	# Passe UX : le bouton est DISCRET tant qu'il reste des PA ou des PM (il ne doit pas attirer
	# l'œil près de la barre de sorts) ; il s'allume en or quand tout est dépensé (_style_end_btn).
	_style_end_btn()
	_end_btn.add_theme_stylebox_override("disabled", _flat(Color(0.12, 0.14, 0.2), Color(0.3, 0.35, 0.45), 16, 3))
	# Intégré à la vignette du personnage actif (en haut à gauche) ;
	# _refresh() le désactive pendant le tour adverse.
	_end_btn.anchor_left = 0.0
	_end_btn.anchor_right = 0.0
	_end_btn.anchor_top = 0.0
	_end_btn.anchor_bottom = 0.0
	# Passe UX : rangée des boutons sous les gemmes (marge 9 px), barre de sorts descendue plus bas —
	# l'écart entre FIN DU TOUR et le premier sort passe de ~36 à ~60 px.
	_end_btn.offset_left = 34.0
	_end_btn.offset_right = 254.0
	_end_btn.offset_top = 194.0
	_end_btn.offset_bottom = 246.0
	_end_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		end_turn_requested.emit())
	_root.add_child(_end_btn)

	# V494 : le bouton « ATTENDRE » a été retiré (passer son tour suffit) ; PIVOTER prend sa place.
	# V484 : « PIVOTER » — un quart de tour coûte 1 PM (le dos et les flancs deviennent un choix).
	_pivot_btn = Button.new()
	_pivot_btn.text = "PIVOTER"
	_pivot_btn.add_theme_font_size_override("font_size", 20)
	_pivot_btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_pivot_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_pivot_btn.add_theme_stylebox_override("normal", _flat(Color(0.26, 0.56, 0.62), Color(0.16, 0.34, 0.40), 16, 3))
	_pivot_btn.add_theme_stylebox_override("hover", _flat(Color(0.34, 0.68, 0.74), Color(0.20, 0.42, 0.48), 16, 3))
	_pivot_btn.add_theme_stylebox_override("pressed", _flat(Color(0.20, 0.46, 0.52), Color(0.12, 0.26, 0.32), 16, 3))
	_pivot_btn.add_theme_stylebox_override("disabled", _flat(Color(0.12, 0.14, 0.2), Color(0.3, 0.35, 0.45), 16, 3))
	_pivot_btn.tooltip_text = "Pivoter d'un quart de tour (1 PM) : orienter son dos, choisir qui encaisse. La flèche au sol indique la direction."
	_pivot_btn.anchor_left = 0.0
	_pivot_btn.anchor_right = 0.0
	_pivot_btn.anchor_top = 0.0
	_pivot_btn.anchor_bottom = 0.0
	_pivot_btn.offset_left = 262.0
	_pivot_btn.offset_right = 440.0          # V557 : reste dans la vignette (18 → 458), marge de 18 px
	_pivot_btn.offset_top = 194.0            # Passe UX : même rangée que FIN DU TOUR
	_pivot_btn.offset_bottom = 246.0
	_pivot_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		pivot_requested.emit())
	_root.add_child(_pivot_btn)

	# Bouton de sortie centré horizontalement en bas de l'écran.
	_quit_btn = _small_button("Quitter le combat", false)
	_quit_btn.custom_minimum_size = Vector2(244.0, 48.0)
	_quit_btn.add_theme_font_size_override("font_size", 17)
	_quit_btn.anchor_left = 0.5
	_quit_btn.anchor_right = 0.5
	_quit_btn.anchor_top = 1.0
	_quit_btn.anchor_bottom = 1.0
	_quit_btn.offset_left = -122.0
	_quit_btn.offset_right = 122.0
	_quit_btn.offset_top = -64.0
	_quit_btn.offset_bottom = -16.0
	_quit_btn.tooltip_text = "Quitter ce combat et revenir à la sélection d'équipe."
	_quit_btn.pressed.connect(_on_quit_combat_pressed)
	_root.add_child(_quit_btn)
	# V491 : les boutons de combat suivent eux aussi la zone sûre de l'écran (trois depuis V494).
	for b: Control in [_end_btn, _pivot_btn, _quit_btn]:
		_hud_layout[b] = [b.anchor_left, b.anchor_top, b.anchor_right, b.anchor_bottom,
			b.offset_left, b.offset_top, b.offset_right, b.offset_bottom]
	_build_objectives_panel()
	_build_turn_badge()

	# Journal de combat : bas-gauche, à droite de la colonne de sorts, sur un fond
	# sombre pour rester lisible ; les lignes s'empilent vers le haut (4 au plus).
	_log_panel = PanelContainer.new()
	var lst := _flat(Color(0.03, 0.04, 0.07, 0.62), Color(0.35, 0.40, 0.55, 0.55), 12, 1)
	lst.content_margin_left = 12
	lst.content_margin_right = 12
	lst.content_margin_top = 6
	lst.content_margin_bottom = 6
	_log_panel.add_theme_stylebox_override("panel", lst)
	_log_panel.anchor_left = 0.0
	_log_panel.anchor_right = 0.0
	_log_panel.anchor_top = 1.0
	_log_panel.anchor_bottom = 1.0
	_log_panel.offset_left = 150.0
	_log_panel.offset_right = 150.0 + LOG_WIDTH
	_log_panel.offset_top = -40.0
	_log_panel.offset_bottom = -12.0
	_log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# V572 : journal replié sur le dernier message ; un toucher déplie les derniers messages
	_log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_log_panel.gui_input.connect(_on_log_input)
	_log_panel.visible = false
	_root.add_child(_log_panel)
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 2)
	_log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_panel.add_child(_log_box)

	# Bannière
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 64)
	_banner.add_theme_color_override("font_color", Color(1, 0.93, 0.6))
	_banner.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.0, 0.95))
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.offset_top = 190.0
	_banner.offset_bottom = 290.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	# V73 : bandeau coloré derrière le texte (bleu = vous, rouge = ennemi, vert = allié / familier)
	_banner_band = TextureRect.new()
	var bg := Gradient.new()
	bg.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	bg.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	var bt := GradientTexture2D.new()
	bt.gradient = bg
	bt.width = 256
	bt.height = 4
	_banner_band.texture = bt
	_banner_band.stretch_mode = TextureRect.STRETCH_SCALE
	_banner_band.anchor_left = 0.0
	_banner_band.anchor_right = 1.0
	_banner_band.offset_top = 196.0
	_banner_band.offset_bottom = 284.0
	_banner_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_band.modulate.a = 0.0
	_root.add_child(_banner_band)
	_root.add_child(_banner)

	# Fiche de survol
	_info_panel = PanelContainer.new()
	_info_panel.add_theme_stylebox_override("panel", _flat(COL_PANEL, COL_BORDER, 14, 2))
	# Fiche de survol : bas-gauche, à droite de la barre de sorts pour
	# que les informations ne masquent jamais les badges de sort.
	# Pop-up d'info des mobs : tout en bas de l'ecran, a gauche de la
	# timeline verticale (bande basse, ne couvre pas le plateau central).
	_info_panel.anchor_left = 1.0
	_info_panel.anchor_right = 1.0
	_info_panel.anchor_top = 1.0
	_info_panel.anchor_bottom = 1.0
	_info_panel.offset_left = -540.0
	_info_panel.offset_right = -180.0
	_info_panel.offset_top = -190.0
	_info_panel.offset_bottom = -14.0
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_panel.visible = false
	_info_label = Label.new()
	_info_label.add_theme_font_size_override("font_size", 18)
	_info_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.07))
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.custom_minimum_size = Vector2(280, 0)
	_info_panel.add_child(_info_label)
	_root.add_child(_info_panel)

	# Écran de fin
	_over = ColorRect.new()
	_over.color = Color(0, 0, 0, 0.7)
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.visible = false
	_root.add_child(_over)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -300.0
	box.offset_right = 300.0
	box.offset_top = -200.0
	box.offset_bottom = 200.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	_over.add_child(box)
	_over_title = Label.new()
	_over_title.add_theme_font_size_override("font_size", 96)
	_over_title.add_theme_constant_override("outline_size", 16)
	_over_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_over_title)
	_over_sub = Label.new()
	_over_sub.add_theme_font_size_override("font_size", 28)
	_over_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_over_sub)
	var cont_btn: Button = _big_button("CONTINUER")
	if game_manager.active_save.is_empty() or game_manager.active_slot < 0:
		cont_btn.disabled = true
		cont_btn.tooltip_text = "Nécessite une partie active."
	cont_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		get_tree().change_scene_to_file("res://scenes/TeamSelection.tscn"))
	box.add_child(cont_btn)
	var other: Button = _big_button("Changer d'équipe")
	other.pressed.connect(_on_team_selection_pressed)
	box.add_child(other)
	var saves_btn: Button = _big_button("Mes parties / Progression")
	saves_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		PlayTimer.flush()
		get_tree().change_scene_to_file("res://scenes/SaveSlots.tscn"))
	box.add_child(saves_btn)


# ═══════════════════════════════════════════════════════════════════════════
#  V63 : objectifs, défi et synergies du combat — toujours visibles à droite du bouton
#  « Quitter le combat », repliables d'un toucher.
# ═══════════════════════════════════════════════════════════════════════════

static var objectives_collapsed: bool = false
var _obj_panel: PanelContainer = null
var _obj_list: VBoxContainer = null
var _obj_toggle: Button = null
var _obj_sig: String = ""


func _build_objectives_panel() -> void:
	_obj_panel = PanelContainer.new()
	_obj_panel.name = "ObjectivesPanel"
	var st := _flat(Color(0.03, 0.04, 0.07, 0.78), Color(0.85, 0.70, 0.35, 0.75), 12, 2)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	_obj_panel.add_theme_stylebox_override("panel", st)
	_obj_panel.anchor_left = 0.5
	_obj_panel.anchor_right = 0.5
	_obj_panel.anchor_top = 1.0
	_obj_panel.anchor_bottom = 1.0
	_obj_panel.offset_left = 134.0
	_obj_panel.offset_right = 134.0 + 470.0
	_obj_panel.offset_top = -64.0
	_obj_panel.offset_bottom = -16.0
	_obj_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_obj_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_obj_panel.add_child(box)
	_obj_toggle = Button.new()
	_obj_toggle.name = "ObjectivesToggle"
	_obj_toggle.flat = true
	_obj_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_obj_toggle.add_theme_font_size_override("font_size", 16)
	_obj_toggle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_obj_toggle.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.7))
	_obj_toggle.custom_minimum_size = Vector2(0, 34)
	_obj_toggle.tooltip_text = "Afficher ou masquer les objectifs du combat"
	_obj_toggle.pressed.connect(func() -> void:
		objectives_collapsed = not objectives_collapsed
		_obj_sig = ""
		_refresh_objectives())
	box.add_child(_obj_toggle)
	_obj_list = VBoxContainer.new()
	_obj_list.name = "ObjectivesList"
	_obj_list.add_theme_constant_override("separation", 2)
	box.add_child(_obj_list)
	_refresh_objectives()


## Compteur de tour (haut, centre) : toujours visible, avec la limite des défis « rapides »
## (« TOUR 3 / 8 ») et une alerte quand elle approche ou que la rage ennemie commence.
var _turn_badge: PanelContainer = null
var _turn_label: Label = null
var _room_label: Label = null        # Passe 02 (04) : « Salle 2/4 — Galerie · règle » pendant un donjon


func _build_turn_badge() -> void:
	_turn_badge = PanelContainer.new()
	_turn_badge.name = "TurnBadge"
	_turn_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _flat(Color(0.03, 0.04, 0.07, 0.82), Color(0.85, 0.70, 0.35, 0.85), 14, 2)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	_turn_badge.add_theme_stylebox_override("panel", st)
	_turn_badge.anchor_left = 0.5
	_turn_badge.anchor_right = 0.5
	_turn_badge.anchor_top = 0.0
	_turn_badge.anchor_bottom = 0.0
	_turn_badge.offset_top = 12.0
	_turn_badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(_turn_badge)
	_turn_label = Label.new()
	_turn_label.name = "TurnLabel"
	_turn_label.add_theme_font_size_override("font_size", 26)
	_turn_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_turn_label.add_theme_constant_override("outline_size", 4)
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Un PanelContainer superpose ses enfants directs. Ranger les informations
	# dans une colonne pour que la règle reste lisible sous le numéro du tour.
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 0)
	_turn_badge.add_child(lines)
	lines.add_child(_turn_label)
	# Passe 02 (04) : numéro de salle PERMANENT pendant une expédition de donjon (et sa règle).
	_room_label = Label.new()
	_room_label.name = "RoomLabel"
	_room_label.add_theme_font_size_override("font_size", 19)
	_room_label.add_theme_color_override("font_color", Color(0.95, 0.75, 0.40))
	_room_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_room_label.add_theme_constant_override("outline_size", 4)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_label.visible = false
	lines.add_child(_room_label)
	_refresh_turn_badge()


func _refresh_turn_badge() -> void:
	if _turn_label == null or not is_instance_valid(_turn_label) or game_manager == null:
		return
	var t: int = int(game_manager.turn_count)
	var lim: int = int(game_manager.turn_limit())
	var txt: String = "TOUR %d" % t
	var col := Color(1.0, 0.88, 0.45)
	var tip: String = "Numéro du tour en cours."
	if lim > 0:
		txt += " / %d" % lim
		tip = "Défi : terminer le combat en %d tours maximum." % lim
		if t > lim:
			col = Color(0.62, 0.60, 0.58)
		elif t == lim:
			col = Color(1.0, 0.5, 0.25)
		elif t == lim - 1:
			col = Color(1.0, 0.72, 0.3)
	if t > int(game_manager.ENRAGE_AFTER_TURN):
		txt += "  ·  RAGE"
		col = Color(1.0, 0.4, 0.35)
		tip = "Les ennemis deviennent de plus en plus puissants après le tour %d." % int(game_manager.ENRAGE_AFTER_TURN)
	_turn_label.text = txt
	_turn_label.add_theme_color_override("font_color", col)
	_turn_badge.tooltip_text = tip
	# Passe 02 (04) : salle de donjon en cours — numéro permanent + règle de la salle.
	if _room_label != null and is_instance_valid(_room_label):
		var room: int = int(game_manager.fight_dungeon_room) if "fight_dungeon_room" in game_manager else 0
		if room > 0 and not game_manager.game_over:
			var alert := _roots_hint() if room == Dungeons.ROOMS else ""
			_room_label.text = alert if not alert.is_empty() else "🏰 " + Dungeons.room_announce(room)
			_room_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42) if not alert.is_empty() else Color(0.95, 0.75, 0.40))
			_room_label.visible = true
		else:
			_room_label.text = ""
			_room_label.visible = false


## Laisser la consigne visible entre deux actions, même après la fin du message.
## Les invocations peuvent elles aussi déclencher les racines sur une case rouge.
func _roots_hint() -> String:
	for zone: Dictionary in game_manager.dangers:
		if not zone.get("sylve_roots", false):
			continue
		for enemy: Dictionary in game_manager.enemies:
			if enemy.get("uid") != zone.get("owner") or not game_manager.is_alive(enemy):
				continue
			var left := int(enemy.get("roots_armed", 0))
			if left <= 0:
				continue
			var exposed := 0
			for c: Vector2i in zone.cells:
				var unit: Dictionary = game_manager.entity_at(c)
				if game_manager.is_alive(unit) and unit.team != zone.team:
					exposed += 1
			if zone.get("finale",false):
				return "Dernier souffle · Sortez ou frappez (%d PV)" % left if exposed > 0 else "Dernier souffle · Restez hors du rouge"
			if exposed == 0:
				return "4/4 · Racines évitées si le rouge reste libre"
			return "4/4 · Racines · %d en danger · Sortez ou infligez %d dégâts" % [exposed, left]
	return ""


func _refresh_objectives() -> void:
	if _obj_panel == null or not is_instance_valid(_obj_panel) or game_manager == null or not game_manager.has_method("objectives_status"):
		return
	var items: Array = game_manager.objectives_status()
	var sig: String = str(items) + str(objectives_collapsed)
	if sig == _obj_sig:
		return
	_obj_sig = sig
	_obj_panel.visible = not items.is_empty()
	var done: int = 0
	var goals: int = 0
	for it: Dictionary in items:
		if String(it["state"]) != "bonus":
			goals += 1
			if String(it["state"]) == "ok":
				done += 1
	var head: String = "OBJECTIFS" if goals > 0 else "BONUS"
	if goals > 0:
		head += " %d/%d" % [done, goals]
	_obj_toggle.text = ("▸ " if objectives_collapsed else "▾ ") + head + ("  (afficher)" if objectives_collapsed else "")
	for c: Node in _obj_list.get_children():
		c.queue_free()
	_obj_list.visible = not objectives_collapsed
	if objectives_collapsed:
		return
	for it2: Dictionary in items:
		var state: String = String(it2["state"])
		var mark: String = String(it2["icon"])
		var col := Color(1.0, 0.88, 0.55)
		match state:
			"ok":
				mark = "✔"
				col = Color(0.55, 0.95, 0.55)
			"ko":
				mark = "✖"
				col = Color(0.62, 0.60, 0.58)
			"bonus":
				col = Color(0.62, 0.86, 1.0)
		var txt: String = "%s %s" % [mark, String(it2["label"])]
		if String(it2.get("detail", "")) != "":
			txt += " (%s)" % String(it2["detail"])
		if String(it2.get("reward", "")) != "":
			txt += " — " + String(it2["reward"])
		var l := Label.new()
		l.text = Typo.fr(txt)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 446
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 3)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_obj_list.add_child(l)


func _small_button(text: String, toggle: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.custom_minimum_size = Vector2(86, 46)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _flat(Color(0.1, 0.13, 0.22, 0.92), Color(0.4, 0.5, 0.75), 12, 2))
	b.add_theme_stylebox_override("hover", _flat(Color(0.16, 0.2, 0.32, 0.95), Color(0.6, 0.75, 1.0), 12, 2))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.5, 0.35, 0.08, 0.95), Color(1.0, 0.85, 0.3), 12, 2))
	return b


func _big_button(text: String) -> Button:
	var b := _small_button(text, false)
	b.custom_minimum_size = Vector2(380, 80)
	b.add_theme_font_size_override("font_size", 32)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


# ═══════════════════════════════════════════════════════════════════════════
#  Mise à jour
# ═══════════════════════════════════════════════════════════════════════════

func _on_turn_started(e: Dictionary) -> void:
	var spell_owner: Dictionary = _get_spell_bar_owner(e)
	if not spell_owner.is_empty() and int(spell_owner.get("uid", -1)) != _cards_owner:
		_rebuild_spell_bar(spell_owner)
	var txt: String
	var col := Color(1, 0.93, 0.6)
	if e["entity_type"] == "Player" and not game_manager.auto_mode:
		txt = "%s — À vous de jouer !" % ProgressionManager.biome_label(game_manager.fight_biome)
		col = Color(0.65, 0.9, 1.0)
		_tuto_on_player_turn()
	else:
		txt = "Tour : %s" % e["name"]
		col = Color(1.0, 0.65, 0.55) if e["team"] == "enemy" else Color(0.7, 1.0, 0.75)
	_show_banner(txt, col)
	_refresh()


# ═══════════════════════════════════════════════════════════════════════════
#  Aide du premier combat : trois bulles, une seule fois (réglage mémorisé)
# ═══════════════════════════════════════════════════════════════════════════

const TUTO_TEXT := {
	1: "① Déplacement : touchez une case en surbrillance pour avancer votre héros.\nChaque case coûte 1 PM (pastille verte).",
	2: "② Attaque : touchez un sort dans la colonne de gauche, puis une cible en surbrillance.\nChaque sort coûte des PA (pastille bleue).",
	3: "③ Quand vous avez fini (plus de PA ni de PM), appuyez sur FIN DU TOUR.\nLe héros suivant joue ensuite.",
}


func _tuto_on_player_turn() -> void:
	if GameSettings.tutorial_done:
		return
	if _tuto_step == 0:
		_tuto_show(1)
	elif _tuto_step == 3:
		# Un nouveau tour de héros commence : le joueur a terminé le précédent
		_tuto_finish()


func _on_tuto_moved(ent: Variant, _from: Vector2i, _to: Vector2i) -> void:
	if _tuto_step == 1 and ent is Dictionary and String(ent.get("team", "")) == "player":
		_tuto_show(2)


func _on_tuto_cast(caster: Variant, _spell: Variant, _target: Variant, _result: String) -> void:
	if _tuto_step in [1, 2] and caster is Dictionary and String(caster.get("team", "")) == "player":
		_tuto_show(3)


func _tuto_show(step: int) -> void:
	_tuto_step = step
	if _tuto_panel == null:
		_tuto_panel = PanelContainer.new()
		var st := _flat(Color(0.07, 0.08, 0.13, 0.94), Color(1.0, 0.80, 0.35), 14, 3)
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		_tuto_panel.add_theme_stylebox_override("panel", st)
		_tuto_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_tuto_panel.offset_left = -420.0
		_tuto_panel.offset_right = 420.0
		_tuto_panel.offset_top = 22.0
		_tuto_panel.offset_bottom = 22.0
		_tuto_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_tuto_panel.add_child(row)
		_tuto_label = Label.new()
		_tuto_label.add_theme_font_size_override("font_size", roundi(21.0 * UiFit.user_mult()))
		_tuto_label.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
		_tuto_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tuto_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tuto_label.custom_minimum_size = Vector2(620, 0)
		row.add_child(_tuto_label)
		var skip := Button.new()
		skip.text = "Passer l'aide"
		skip.add_theme_font_size_override("font_size", 17)
		skip.add_theme_stylebox_override("normal", _flat(Color(0.20, 0.22, 0.30), Color(0.5, 0.55, 0.7), 10, 2))
		skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		skip.pressed.connect(_tuto_finish)
		row.add_child(skip)
		_root.add_child(_tuto_panel)
	_tuto_label.text = String(TUTO_TEXT.get(step, ""))
	_tuto_panel.visible = true
	_tuto_panel.modulate.a = 0.0
	create_tween().tween_property(_tuto_panel, "modulate:a", 1.0, 0.25)


func _tuto_finish() -> void:
	_tuto_step = 0
	GameSettings.set_tutorial_done(true)
	if _tuto_panel != null and is_instance_valid(_tuto_panel):
		var tw: Tween = create_tween()
		tw.tween_property(_tuto_panel, "modulate:a", 0.0, 0.3)
		tw.tween_callback(_tuto_panel.hide)


func _show_banner(text: String, col: Color) -> void:
	if _banner_band != null:
		_banner_band.self_modulate = Color(col.r * 0.35, col.g * 0.35, col.b * 0.45, 0.78)
		_banner_band.pivot_offset = Vector2(_banner_band.size.x * 0.5, 44.0)
		_banner_band.scale = Vector2(0.2, 1.0)
		_banner_band.modulate.a = 0.0
		var tb: Tween = create_tween()
		tb.tween_property(_banner_band, "modulate:a", 1.0, 0.12)
		tb.parallel().tween_property(_banner_band, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tb.tween_interval(0.68)
		tb.tween_property(_banner_band, "modulate:a", 0.0, 0.35)
	_banner.text = text
	_banner.add_theme_color_override("font_color", col)
	_banner.pivot_offset = Vector2(_banner.size.x * 0.5, 50.0)
	_banner.scale = Vector2(0.8, 0.8)
	_banner.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.35)


func _get_spell_bar_owner(active: Dictionary) -> Dictionary:
	# La barre affiche toujours les sorts du joueur, même pendant les tours ennemis.
	if not active.is_empty() and String(active.get("entity_type", "")) == "Player" and not active.get("spells", []).is_empty():
		return active
	if game_manager != null:
		# Lors d'une transition (active_entity vide), conserver le joueur déjà affiché.
		for player: Dictionary in game_manager.players:
			if int(player.get("uid", -1)) == _cards_owner and not player.get("spells", []).is_empty():
				return player
		for player: Dictionary in game_manager.players:
			if not player.get("spells", []).is_empty():
				return player
	return {}


func _rebuild_spell_bar(e: Dictionary) -> void:
	for c: Node in _spell_box.get_children():
		c.queue_free()
	_cards = []
	_cards_owner = int(e["uid"])
	var idx: int = 0
	var ordered_spells: Array = e.get("spells", []).duplicate()
	ordered_spells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var type_a: int = _spell_type_order(a)
		var type_b: int = _spell_type_order(b)
		if type_a != type_b:
			return type_a < type_b
		var req_a: int = int(a.get("level_required", a.get("required_level", 1)))
		var req_b: int = int(b.get("level_required", b.get("required_level", 1)))
		if req_a != req_b:
			return req_a < req_b
		var lvl_a: int = int(a.get("spell_level", 1))
		var lvl_b: int = int(b.get("spell_level", 1))
		if lvl_a != lvl_b:
			return lvl_a < lvl_b
		return String(a.get("name", "")) < String(b.get("name", "")))
	for spell: Dictionary in ordered_spells:
		idx += 1
		var card := SpellCard.new()
		card.spell = spell
		card.gm = game_manager
		card.hotkey = idx if idx <= 10 else 0
		card.base_col = _kind_color(spell)
		card.card_scale = _spell_scale
		card.badge_mode = true
		card.custom_minimum_size = Vector2(90.0 * _spell_scale, _badge_height(ordered_spells.size()))
		card.text = ""
		card.tooltip_text = String(spell["name"]) + " · " + str(int(spell.get("cost_pa", 0))) + " PA" + (" · " + str(int(spell.get("cost_pm", 0))) + " PM" if int(spell.get("cost_pm", 0)) > 0 else "") + " · Portée " + str(int(spell.get("range", 1)))
		var nlen: int = String(spell["name"]).length()
		card.add_theme_font_size_override("font_size", 14 if nlen <= 10 else (12 if nlen <= 15 else 11))
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_theme_constant_override("outline_size", 5)
		card.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		card.focus_mode = Control.FOCUS_NONE
		_style_card(card, false)
		card.pressed.connect(func() -> void:
			if card.dragged:   # le doigt a fait défiler la colonne : ce n'est pas un choix de sort
				card.dragged = false
				return
			if card.long_fired:   # appui long : on a seulement consulté la description
				card.long_fired = false
				return
			spell_selected.emit(spell))
		# Description : appui long (tactile) ; survol à la souris sur ordinateur.
		card.long_pressed.connect(func() -> void: _show_tip(spell))
		card.long_released.connect(func() -> void: _show_tip(null))
		if not DisplayServer.is_touchscreen_available():
			card.mouse_entered.connect(func() -> void: _show_tip(spell))
			card.mouse_exited.connect(func() -> void: _show_tip(null))
		_spell_box.add_child(card)
		_cards.append(card)
	_spell_scroll.scroll_horizontal = 0
	_spell_scroll.scroll_vertical = 0


## Hauteur d'un badge de sort : réduite au besoin pour que jusqu'à 10 sorts tiennent dans la
## colonne sans défilement (la hauteur de référence est 62 ; plancher 44 pour rester lisible).
func _badge_height(count: int) -> float:
	var full: float = 62.0 * _spell_scale
	var n: int = mini(maxi(count, 1), 10)
	var vh: float = 1080.0
	if _root != null and is_instance_valid(_root) and _root.size.y > 100.0:
		vh = _root.size.y
	var avail: float = vh - 326.0 - 20.0   # Passe UX : la barre commence à 306 (10 sorts : jamais de défilement)
	var sep: float = 6.0 * _spell_scale
	var fit: float = (avail - float(n - 1) * sep) / float(n)
	return clampf(fit, 44.0, full)


func _spell_type_order(spell: Dictionary) -> int:
	## Ordre stable par rôle tactique, puis niveau requis croissant.
	var kind: String = String(Combat.parse(spell).get("kind", "attack"))
	match kind:
		"attack": return 0
		"heal": return 1
		"buff": return 2
		"trap": return 3
		"summon": return 4
		"teleport": return 5
		"revive": return 6
		_: return 7


func _style_card(card: SpellCard, selected: bool) -> void:
	# Fond dégradé simulé (teinte du type en haut) ; la carte dessine elle-même ses détails.
	var tint: Color = card.base_col if card.usable else Color(0.45, 0.46, 0.50)
	var bg: Color = Color(0.07, 0.09, 0.15, 0.97).lerp(tint, 0.16 if card.usable else 0.05)
	var border: Color = Color(1.0, 0.88, 0.32) if selected else tint.darkened(0.15)
	card.add_theme_stylebox_override("normal", _card_box(bg, border, 3 if selected else 2))
	card.add_theme_stylebox_override("hover", _card_box(bg.lightened(0.10), Color(1, 1, 1, 0.85), 3))
	card.add_theme_stylebox_override("pressed", _card_box(bg.darkened(0.2), Color(1, 0.9, 0.3), 3))
	card.add_theme_stylebox_override("focus", _card_box(bg, border, 2))
	card.add_theme_stylebox_override("disabled", _card_box(bg.darkened(0.3), border, 2))


func _card_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _flat(bg, border, 14, bw)
	sb.shadow_size = 5
	return sb


func _refresh() -> void:
	if game_manager == null or _root == null:
		return
	var e: Dictionary = game_manager.active_entity
	if _terrain_tip and (game_manager.selected_spell == null or not game_manager.can_player_act()):
		_show_tip(null)
	var spell_owner: Dictionary = _get_spell_bar_owner(e)
	if not spell_owner.is_empty() and int(spell_owner.get("uid", -1)) != _cards_owner:
		_rebuild_spell_bar(spell_owner)
	var my_turn: bool = game_manager.current_turn == 0 and not game_manager.game_over and not e.is_empty() and String(e.get("entity_type", "")) == "Player"
	for card: SpellCard in _cards:
		var usable: bool = false
		if not e.is_empty():
			usable = game_manager.can_afford(e, card.spell) and game_manager.casts_left(e, card.spell) > 0
		var sel: bool = game_manager.selected_spell != null and game_manager.selected_spell["name"] == card.spell["name"]
		if usable != card.usable or sel != card.selected:
			card.usable = usable
			card.selected = sel
			_style_card(card, sel)
		card.synergy_ready = my_turn and usable and GameSettings.synergy_hints and game_manager.has_synergy_target(e, card.spell)
		card.modulate = Color(1, 1, 1, 1.0 if my_turn else 0.5)
		card.queue_redraw()
	_end_btn.disabled = not my_turn
	var spent: bool = my_turn and not e.is_empty() \
		and int(e.get("current_pa", 0)) <= 0 and int(e.get("current_pm", 0)) <= 0
	if spent != _end_lit:
		_end_lit = spent
		_style_end_btn()
	if is_instance_valid(_pivot_btn):
		# V494 : on ne grise plus PIVOTER faute de PM (le bouton semblait alors ne pas fonctionner) :
		# le clic pivote ou annonce le manque de PM. Hors de son tour, il reste bloqué.
		_pivot_btn.disabled = not my_turn
		var pivot_ok: bool = my_turn and game_manager != null and game_manager.has_method("can_pivot") and game_manager.can_pivot()
		_pivot_btn.modulate = Color(1, 1, 1, 1.0) if pivot_ok else Color(0.85, 0.88, 0.95, 0.75)
	_refresh_objectives()
	_refresh_turn_badge()
	# Réaffirmer la visibilité des couches de combat après chaque changement d'état.
	if is_instance_valid(_root):
		_root.visible = true
	if is_instance_valid(_timeline):
		_timeline.visible = true
		_timeline.queue_redraw()
	if is_instance_valid(_spell_scroll):
		_spell_scroll.visible = true
		_spell_scroll.queue_redraw()
	if is_instance_valid(_stats):
		_stats.visible = true
		_stats.queue_redraw()
	_spell_scroll.modulate = Color(1, 1, 1, 1.0)


## Passe UX : deux habillages pour FIN DU TOUR — ardoise discret tant qu'il reste des PA ou des
## PM (l'action en cours est de jouer, pas de finir le tour), or seulement quand tout est dépensé :
## le bouton attire l'œil au bon moment, jamais au milieu du choix d'un sort.
func _style_end_btn() -> void:
	if not is_instance_valid(_end_btn):
		return
	if _end_lit:
		_end_btn.add_theme_color_override("font_color", Color(0.25, 0.18, 0.08))
		_end_btn.add_theme_color_override("font_hover_color", Color(0.15, 0.1, 0.02))
		_end_btn.add_theme_stylebox_override("normal", _flat(Color(0.98, 0.86, 0.45), Color(0.72, 0.58, 0.28), 16, 3))
		_end_btn.add_theme_stylebox_override("hover", _flat(Color(1.0, 0.92, 0.6), Color(0.85, 0.68, 0.3), 16, 3))
		_end_btn.add_theme_stylebox_override("pressed", _flat(Color(0.9, 0.76, 0.35), Color(0.6, 0.48, 0.2), 16, 3))
	else:
		_end_btn.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
		_end_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		_end_btn.add_theme_stylebox_override("normal", _flat(Color(0.20, 0.27, 0.38), Color(0.35, 0.48, 0.65), 16, 3))
		_end_btn.add_theme_stylebox_override("hover", _flat(Color(0.26, 0.35, 0.48), Color(0.45, 0.60, 0.80), 16, 3))
		_end_btn.add_theme_stylebox_override("pressed", _flat(Color(0.16, 0.22, 0.32), Color(0.30, 0.42, 0.58), 16, 3))


## V162 : le chrono n'anime que la jauge du panneau du héros (plus de rafraîchissement complet à chaque image).
func _on_timer_tick() -> void:	if is_instance_valid(_stats):
		_stats.queue_redraw()


func _on_spell_state(_spell) -> void:
	_show_tip(null)
	_refresh()
	if _spell is Dictionary and _grid != null and _grid.has_signal("hover_changed"):
		var cell: Vector2i = game_manager.pos_of(game_manager.active_entity) if Combat.parse(_spell).target == "self" else _grid.hover_cell
		_on_terrain_hover(cell)


## Réemploie l’infobulle du sort au premier toucher sur une case légale.
## Aucune écriture dans le journal pendant le survol.
func _on_terrain_hover(cell: Vector2i) -> void:
	var spell = game_manager.selected_spell
	var hint := ""
	if spell is Dictionary and game_manager._in_bounds(cell) and game_manager.can_player_act():
		var e: Dictionary = game_manager.active_entity
		if game_manager.validate_cast(e, spell, cell) == "":
			hint = game_manager.terrain_hint(e, cell, spell)
			if hint.is_empty():
				hint = game_manager.terrain_countdown(cell)
	if hint.is_empty():
		if _terrain_tip:
			_show_tip(null)
		return
	_terrain_tip = true
	_tip_label.text = hint
	_tip_panel.visible = true
	_place_tip()


func _show_tip(spell) -> void:
	_terrain_tip = false
	if spell == null:
		_tip_panel.visible = false
		_place_log(false)
		return
	var p: Dictionary = Combat.parse(spell)
	var lines: Array[String] = []
	lines.append("%s" % spell["name"])
	var rng_txt: String = "Portée %d" % int(spell["range"]) if p["target"] != "self" else "Sur soi"
	# Portée minimale (zone morte) : « Portée 2-8 » plutôt que la seule portée maximale.
	if int(p["min_range"]) > 1 and p["target"] != "self":
		rng_txt = "Portée %d-%d" % [int(p["min_range"]), int(spell["range"])]
	var costs: String = "%d PA" % int(spell["cost_pa"])
	if int(spell.get("cost_pm", 0)) > 0:
		costs += " + %d PM" % int(spell["cost_pm"])
	lines.append("%s  ·  %s  ·  %d/tour" % [costs, rng_txt, Combat.max_casts(spell)])
	lines.append(Combat.describe(spell))
	for card: SpellCard in _cards:
		if card.spell == spell and card.synergy_ready:
			var caster: Dictionary = game_manager.active_entity
			var target: Dictionary = game_manager.synergy_target(caster, spell)
			if not target.is_empty():
				lines.append("Losange doré · combo disponible")
				lines.append("%s · %s" % [target.name, game_manager.synergy_hint(caster, spell, target)])
			break
	# V39 : niveau, zone et ligne de vue sur une seule ligne (infobulle moins haute)
	var extra: Array[String] = []
	var tip_lvl: int = int(spell.get("spell_level", 1))
	if tip_lvl > 1:
		extra.append("★ Niv. %d : +%d %%" % [tip_lvl, int(roundf((float(spell.get("mult", 1.0)) - 1.0) * 100.0))])
	if p["aoe"] == "zone":
		extra.append("Zone" if String(p["zone_shape"]) == "square_side" else "Zone en %s" % Combat.zone_label(p))
	if p["needs_los"]:
		extra.append("Ligne de vue")
	if not extra.is_empty():
		lines.append("  ·  ".join(extra))
	var hint: String = Combat.level_hint(spell)
	if hint != "":
		lines.append("▲ " + hint)
	_tip_label.text = "\n".join(lines)
	_tip_panel.visible = true
	_place_tip()


## Infobulle ancrée en bas : elle pousse vers le haut selon la longueur du texte ; le journal
## passe en bas à droite tant qu'elle est affichée.
func _place_tip() -> void:
	var h: float = _tip_panel.get_combined_minimum_size().y
	var w: float = _tip_panel.offset_right - _tip_panel.offset_left
	if _iso_combat():
		# Combat iso (mode Aventure) : le plateau occupe le bas de l'écran ; l'infobulle se range en haut, à droite
		# de la vignette du personnage, et le journal reste en bas à gauche (il ne recouvre plus les objectifs).
		_tip_panel.anchor_top = 0.0
		_tip_panel.anchor_bottom = 0.0
		_tip_panel.grow_vertical = Control.GROW_DIRECTION_END
		_tip_panel.offset_left = 474.0
		_tip_panel.offset_right = 474.0 + w
		_tip_panel.offset_top = 14.0
		_tip_panel.offset_bottom = 14.0 + h
		_place_log(false)
		return
	_tip_panel.offset_top = _tip_panel.offset_bottom - h
	_place_log(true)


func _iso_combat() -> bool:
	var cs: Node = get_tree().current_scene if is_inside_tree() else null
	var sc: Script = cs.get_script() if cs != null else null
	return sc != null and String(sc.resource_path).contains("adventure_iso")


func _place_log(right: bool) -> void:
	if not is_instance_valid(_log_panel):
		return
	if right:
		_log_panel.anchor_left = 1.0
		_log_panel.anchor_right = 1.0
		_log_panel.offset_left = -LOG_WIDTH - 180.0
		_log_panel.offset_right = -180.0
	else:
		_log_panel.anchor_left = 0.0
		_log_panel.anchor_right = 0.0
		_log_panel.offset_left = 150.0
		_log_panel.offset_right = 150.0 + LOG_WIDTH
	call_deferred("_fit_log")


var _log_history: Array[String] = []
var _log_open: bool = false
const LOG_KEEP := 8


func _on_log_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
	if not tap:
		return
	_log_open = not _log_open
	_rebuild_log()
	get_viewport().set_input_as_handled()


func _log_label(text: String, dim: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(16.0 * UiFit.user_mult()))
	l.add_theme_color_override("font_color", Color(0.80, 0.82, 0.86) if dim else Color(1, 1, 0.92))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LOG_WIDTH - 24.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Journal ouvert : les derniers messages, du plus ancien au plus récent, sans fondu.
func _rebuild_log() -> void:
	if _log_box == null:
		return
	for c: Node in _log_box.get_children():
		_log_box.remove_child(c)
		c.queue_free()
	if _log_open:
		var head := _log_label("▾ Journal (toucher pour replier)", true)
		head.add_theme_font_size_override("font_size", roundi(13.0 * UiFit.user_mult()))
		_log_box.add_child(head)
		for i: int in range(_log_history.size()):
			_log_box.add_child(_log_label(_log_history[i], i < _log_history.size() - 1))
		_log_panel.visible = not _log_history.is_empty()
	else:
		_log_panel.visible = false
	call_deferred("_fit_log")


func _on_message(text: String) -> void:
	if text == "" or _log_box == null:
		return
	_log_history.append(text)
	while _log_history.size() > LOG_KEEP:
		_log_history.pop_front()
	if _log_open:
		_rebuild_log()
		return
	# replié : une seule ligne (deux au plus), le dernier message remplace le précédent
	for c: Node in _log_box.get_children():
		_log_box.remove_child(c)
		c.queue_free()
	var l := Label.new()
	l.text = "▸ " + text
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", roundi(17.0 * UiFit.user_mult()))
	l.add_theme_color_override("font_color", Color(1, 1, 0.92))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 5)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LOG_WIDTH - 24.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_box.add_child(l)
	_log_panel.visible = true
	call_deferred("_fit_log")
	var tw: Tween = l.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(func() -> void:
		if _log_open:
			return
		if is_instance_valid(l):
			l.queue_free()
		if is_instance_valid(_log_box) and _log_box.get_child_count() <= 1:
			_log_panel.visible = false
		call_deferred("_fit_log"))


## Le journal pousse vers le haut : on recale son bord supérieur sur sa hauteur réelle.
func _fit_log() -> void:
	if not is_instance_valid(_log_panel):
		return
	var h: float = _log_panel.get_combined_minimum_size().y
	_log_panel.offset_top = _log_panel.offset_bottom - h


func _on_fx(kind: String, _d: Dictionary) -> void:
	if kind == "banner":
		_show_banner(String(_d.get("text", "")), Color(1, 0.9, 0.5))


func _show_entity_details(e: Dictionary, show: bool) -> void:
	if _info_panel == null:
		return
	if not show or e.is_empty():
		_info_panel.visible = false
		return
	var lines: Array[String] = [String(e.get("name", e.get("classe", "Combattant")))]
	lines.append("PV %d / %d" % [int(e.get("current_pv", 0)), int(e.get("max_pv", 0))])
	lines.append("PA %d · PM %d · Déf %d" % [int(e.get("max_pa", 0)), int(e.get("max_pm", 0)), int(e.get("defense", 0))])
	for status: Dictionary in e.get("statuses", []):
		var info: Dictionary = Combat.status_info(String(status.get("id", "")))
		var turns: String = "" if int(status.get("turns", 0)) > 90 else " (%d t.)" % int(status.get("turns", 0))
		lines.append("• %s%s" % [String(info.get("label", status.get("id", ""))), turns])
	_info_label.text = "\n".join(lines)
	_info_panel.reset_size()
	_info_panel.visible = true

func _on_timeline_inspect(e: Dictionary, show: bool) -> void:
	_show_entity_details(e, show)
	# Appui long sur le portrait d'un ennemi : sa zone de menace sur le plateau
	if _grid != null and _grid.has_method("show_threat"):
		_grid.call("show_threat", e if show else {})

func _on_timeline_target(e: Dictionary) -> void:
	if _grid == null or e.is_empty() or not game_manager.can_player_act():
		return
	if _grid.has_method("select_entity_from_timeline"):
		_grid.call("select_entity_from_timeline", game_manager.pos_of(e))


func _on_game_ended(victory: bool) -> void:
	await get_tree().create_timer(1.4).timeout
	# Les chutes et les coups de zone peuvent encore occuper le plateau.
	# Limiter l'attente supplémentaire si la scène ne se libère pas.
	if victory:
		var deadline := Time.get_ticks_msec() + 1800
		while is_inside_tree() and is_instance_valid(_grid) and _grid.has_method("is_busy") and Time.get_ticks_msec() < deadline:
			if not _grid.call("is_busy"):
				break
			await get_tree().process_frame
	if not is_inside_tree():
		return
	if game_manager == null or not game_manager.game_over:
		return
	if not game_manager.active_save.is_empty() and not game_manager.active_save.get("last_result", {}).is_empty():
		_show_result_window(victory)
		return
	_show_game_over(victory)

func _show_game_over(victory: bool) -> void:
	Sfx.play("win" if victory else "lose")
	_over_title.text = "VICTOIRE !" if victory else "DÉFAITE"
	_over_title.add_theme_color_override("font_color", Color(1, 0.9, 0.35) if victory else Color(1, 0.35, 0.3))
	_over_sub.text = "Combat terminé en %d tours" % int(game_manager.turn_count)
	_over.visible = true
	_over.modulate.a = 0.0
	create_tween().tween_property(_over, "modulate:a", 1.0, 0.5)

## Fenêtre de résultat (V18) : titre, héros du combat (dégâts, soins, K.O., barre d'XP
## animée, meilleur héros), butin en cartes, ressources, défis/succès, puis CONTINUER.
const UK = preload("res://scripts/UiKit.gd")

func _show_result_window(victory: bool) -> void:
	var save: Dictionary = game_manager.active_save
	var res: Dictionary = save.get("last_result", {})
	var loots: Array = save.get("last_loots", []) if victory else []
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var holder := Control.new()
	_root.add_child(holder)
	UiFit.apply(holder, 1.0, Vector2(1300, 760))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40 if side in ["left", "right"] else 26)
	holder.add_child(margin)
	var panel := PanelContainer.new()
	var gold_c: Color = Color(1.0, 0.80, 0.35) if victory else Color(0.85, 0.40, 0.35)
	panel.add_theme_stylebox_override("panel", UK.box(Color(0.07, 0.08, 0.13, 0.98), gold_c, 18, 3, 18))
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var fight_no: int = ProgressionManager.next_fight_number(save)
	var next_biome: String = ProgressionManager.biome_for_fight(fight_no)
	var campaign_mode: String = String(save.get("campaign_mode", ""))
	var head_txt: String
	var sub_txt: String = ""
	if campaign_mode == "adventure":
		head_txt = "DÉFI RÉUSSI !" if victory else "DÉFI ÉCHOUÉ"
		sub_txt = "Progression partagée avec tous les modes." if victory else "Vous pourrez réessayer."
	elif campaign_mode == "conquest":
		if victory and save.get("conquest", {}).get("owned", []).has("donjon_roi"):
			head_txt = "★ EMPIRE VICTORIEUX !"
			sub_txt = "Le Roi Squelette est tombé : Zimut vous appartient !"
		else:
			head_txt = "VILLE CONQUISE !" if victory else "ASSAUT REPOUSSÉ"
			sub_txt = "" if victory else "La ville reste à l'ennemi."
	elif not victory:
		head_txt = "DÉFAITE"
		sub_txt = "Un peu d'XP de consolation."
	elif ProgressionManager.is_boss_fight(save):
		head_txt = "VICTOIRE !"
		sub_txt = "Prochain combat (%d) : ☠ BOSS %s — %s" % [fight_no, Nations.boss_title(next_biome) if Nations.boss_title(next_biome) != "" else ProgressionManager.biome_boss(next_biome), ProgressionManager.biome_label(next_biome)]
	else:
		head_txt = "VICTOIRE (combat rejoué) !" if bool(res.get("replay", false)) else "VICTOIRE !"
		sub_txt = "Prochain combat (%d) : %s, ennemis niveau %d" % [fight_no, ProgressionManager.biome_label(next_biome), ProgressionManager.enemy_level_for(save)]
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 18)
	box.add_child(hrow)
	var ht := UK.lbl(head_txt, 46, gold_c, true)
	hrow.add_child(ht)
	var hs := UK.lbl(sub_txt + ("   ·   %d tours" % int(game_manager.turn_count)), 20, UK.C_DIM)
	hs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hrow.add_child(hs)
	# V27 : Pierre Élémentaire retrouvée
	if victory and String(res.get("stone", "")) != "":
		var sb_biome: String = String(res["stone"])
		var sc: Color = Stones.info(sb_biome).get("color", gold_c)
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", UK.box(Color(sc.r * 0.25, sc.g * 0.25, sc.b * 0.25, 0.95), sc, 14, 3, 12))
		box.add_child(sp)
		var sl := UK.lbl("💎  %s retrouvée !  (%d / %d)   ·   %s" % [Stones.stone_name(sb_biome), Stones.count(save), Stones.ORDER.size(),
			"  ".join(Stones.bonus_lines(sb_biome, 1))], 24, sc, true)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sp.add_child(sl)
	# V43 : donjon de Nation (Aventure) — progression, butin et tirage de la Pierre
	var dg: Dictionary = res.get("dungeon", {})
	if not dg.is_empty():
		var dtxt: String = ""
		var dcol: Color = Color(0.95, 0.75, 0.40)
		if bool(dg.get("lost", false)):
			dtxt = "🏰  Défaite en salle %d / %d du donjon : tu retournes à l'entrée." % [int(dg.get("room", 1)), int(dg.get("rooms", Dungeons.ROOMS))] \
				if bool(dg.get("reset", true)) else "🏰  Défaite en salle %d / %d du donjon : tu pourras la retenter, ta progression est gardée." % [int(dg.get("room", 1)), int(dg.get("rooms", Dungeons.ROOMS))]
			dcol = Color(1.0, 0.55, 0.45)
		elif bool(dg.get("cleared", false)):
			dtxt = "🏰  Donjon terminé !  +%d or" % int(dg.get("gold", 0))
			match String(dg.get("stone_roll", "")):
				"won":
					dtxt += "   ·   le Gardien laisse tomber la Pierre !"
				"missed":
					dtxt += "   ·   la Pierre n'est pas tombée (%d %%) — le donjon se refait à volonté." % roundi(float(dg.get("chance", 0.0)) * 100.0)
				"owned":
					dtxt += "   ·   Pierre déjà en ta possession."
			var dss: Dictionary = dg.get("stat_shard", {})
			if not dss.is_empty():
				dtxt += "\n❖  Éclat obtenu : %s" % Shards.stat_shard_name(String(dss["stat"]), int(dss["rank"]))
			var dsh: Dictionary = dg.get("shards", {})
			for dsb: String in dsh.keys():
				dtxt += "\n💠  Le Gardien laisse des éclats : %s +%d" % [Shards.shard_name(dsb), int(dsh[dsb])]
			if String(dg.get("unlocked_zone", "")) != "":
				dtxt += "\n🌀  Le portail s'ouvre : %s est désormais accessible ! Repère la colonne de lumière du portail sur la carte." % ProgressionManager.adventure_zone_name(String(dg["unlocked_zone"]))
			dcol = Color(0.55, 0.95, 0.60)
		else:
			dtxt = "🏰  Salle %d / %d vaincue — la suivante t'attend." % [int(dg.get("room", 1)), int(dg.get("rooms", Dungeons.ROOMS))]
		var dl := UK.lbl(dtxt, 22, dcol, true)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(dl)
	# V28 : primes du jour terminées par ce combat
	if victory and not (res.get("bounties", []) as Array).is_empty():
		var bl := UK.lbl("📜  Prime accomplie : " + "  ·  ".join(res["bounties"]) + "   (%d / %d aujourd'hui)" % [Bounties.done_count(save), Bounties.PER_DAY],
			20, Color(0.95, 0.85, 0.55), true)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(bl)
	# V146 : l'empire de Conquête vit pendant les autres modes — alerte d'offensive
	if victory and String(res.get("conquest_alert", "")) != "":
		var al := UK.lbl("🏰  Conquête — " + String(res["conquest_alert"]), 20, Color(1.0, 0.70, 0.62), true)
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(al)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.install(scroll)
	box.add_child(scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	# ── Héros du combat ─────────────────────────────────────────────────
	var xp_rep: Dictionary = res.get("xp", {})
	var stats_by_class: Dictionary = {}
	var mvp: String = ""
	var mvp_score: float = -1.0
	for st: Dictionary in game_manager.combat_stats.values():
		if String(st.get("team", "")) != "player":
			continue
		stats_by_class[String(st["classe"])] = st
		var score: float = float(st["dmg"]) + float(st["heal"]) * 0.8 + float(st["kills"]) * 40.0
		if score > mvp_score:
			mvp_score = score
			mvp = String(st["classe"])
	content.add_child(UK.lbl("HÉROS DU COMBAT", 18, UK.C_DIM))
	var heroes := HBoxContainer.new()
	heroes.add_theme_constant_override("separation", 12)
	content.add_child(heroes)
	var bench: Array[String] = []
	var total_pts: int = 0
	var voie_open: Array[String] = []
	var adv_open: Array[String] = []
	var voie_pts: int = 0
	for classe: String in ProgressionManager.class_names():
		if not xp_rep.has(classe):
			continue
		var r: Dictionary = xp_rep[classe]
		if not bool(r.get("in_team", false)):
			bench.append("%s +%d" % [classe, int(r["gain"])])
			continue
		total_pts += int(r.get("points", 0))
		voie_pts += int(r.get("voie_points", 0))
		if bool(r.get("voie_unlocked", false)):
			voie_open.append(Loc.class_name_of(classe))
		if bool(r.get("adv_unlocked", false)):
			adv_open.append(Loc.class_name_of(classe))
		heroes.add_child(_result_hero_card(classe, r, stats_by_class.get(classe, {}), classe == mvp and victory))
	if not bench.is_empty():
		content.add_child(UK.lbl("Hors équipe (XP partagée) : %s" % " · ".join(PackedStringArray(bench)), 16, UK.C_DIM))
	if total_pts > 0:
		content.add_child(UK.lbl("✦ Nouveaux points de caractéristiques — répartis automatiquement, modifiables dans « Personnages ».", 16, Color(0.55, 0.80, 1.0)))
	if not adv_open.is_empty():
		content.add_child(UK.lbl("★ Classes avancées débloquées (%s) : « Personnages » → VOIES/TALENTS → CLASSE AVANCÉE." % ", ".join(PackedStringArray(adv_open)), 16, Color(1.0, 0.82, 0.35)))
	if not voie_open.is_empty():
		content.add_child(UK.lbl("★ Voies de spécialisation débloquées (%s) : choisissez une voie dans « Personnages » → VOIES/TALENTS." % ", ".join(PackedStringArray(voie_open)), 16, Color(1.0, 0.82, 0.35)))
	elif voie_pts > 0:
		content.add_child(UK.lbl("★ Nouveaux points de voie à dépenser dans « Personnages » → VOIES/TALENTS.", 16, Color(0.85, 0.65, 1.0)))

	# ── Butin ───────────────────────────────────────────────────────────
	if victory:
		content.add_child(UK.lbl("BUTIN (%d)" % loots.size() if not loots.is_empty() else "BUTIN — rien cette fois", 18, UK.C_DIM))
		if not loots.is_empty():
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 10)
			flow.add_theme_constant_override("v_separation", 10)
			content.add_child(flow)
			var k: int = 0
			for it: Dictionary in loots:
				var card: Control = _loot_card(it)
				flow.add_child(card)
				card.modulate.a = 0.0
				var tw: Tween = card.create_tween()
				tw.tween_interval(0.25 + 0.12 * k)
				tw.tween_property(card, "modulate:a", 1.0, 0.25)
				k += 1
		var drops: Dictionary = save.get("last_resources", {})
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 10)
		chips.add_theme_constant_override("v_separation", 8)
		content.add_child(chips)
		for kk: String in drops.keys():
			chips.add_child(UK.chip("%s +%d" % [kk, int(drops[kk])], UK.RES_COLOR.get(kk.split("@")[0], UK.C_TXT), 19))
		var tb: float = float(save.get("last_team_bonus", 1.0))
		if victory and tb > 1.0:
			chips.add_child(UK.chip("🛡 Petite équipe ×%s (XP et or)" % ("%.1f" % tb).replace(".", ","), Color(0.55, 0.85, 0.65), 19))
		var shard_got: Dictionary = save.get("last_shards", {})
		for sbk: String in shard_got.keys():
			chips.add_child(UK.chip("💠 %s +%d" % [Shards.shard_name(sbk), int(shard_got[sbk])], Shards.color_of(sbk), 19))
		var stat_got: Dictionary = save.get("last_stat_shards", {})
		for stk: String in stat_got.keys():
			var sp: PackedStringArray = stk.split("|")
			if sp.size() == 2:
				chips.add_child(UK.chip("❖ %s +%d" % [Shards.stat_shard_name(sp[0], int(sp[1])), int(stat_got[stk])], Shards.stat_color(sp[0]), 19))
		var card_loot: String = String(save.get("last_card_loot", ""))
		if card_loot != "":
			var cl: Dictionary = JccCards.get_card(card_loot)
			if not cl.is_empty():
				chips.add_child(UK.chip("🃏 Carte : %s" % String(cl["name"]), Color(0.75, 0.5, 0.95), 19))
		chips.add_child(UK.chip("🪙 %d or" % ProgressionManager.gold(save), UK.C_GOLD, 19))
		if not stat_got.is_empty():
			Gultur.say.call_deferred(self, "eclats_butin", Gultur.ECLATS_BUTIN, null)
	# Conquête : production de l'empire et défi facultatif
	if victory and String(save.get("campaign_mode", "")) == "conquest":
		var cqst: Dictionary = save.get("conquest", {})
		var empire: Dictionary = cqst.get("last_yield", {})
		if not empire.is_empty():
			var emp_parts: PackedStringArray = []
			for kk: String in empire.keys():
				emp_parts.append("%s +%d" % [kk, int(empire[kk])])
			content.add_child(UK.lbl("⚑ Empire : %s" % " · ".join(emp_parts), 18, UK.C_GOOD))
		var chal: Dictionary = cqst.get("last_challenge", {})
		if not chal.is_empty():
			if bool(chal.get("success", false)):
				var bonus: PackedStringArray = ["+%d or" % int(chal.get("gold", 0))]
				var cres: Dictionary = chal.get("resources", {})
				for kk: String in cres.keys():
					bonus.append("+%d %s" % [int(cres[kk]), kk])
				content.add_child(UK.lbl("◆ Défi réussi — %s : %s" % [String(chal.get("label", "")), " · ".join(bonus)], 18, Color(0.78, 0.62, 1.0)))
			else:
				content.add_child(UK.lbl("◇ Défi manqué — %s" % String(chal.get("label", "")), 18, UK.C_DIM))
	_result_extras(content, save, victory)

	var back_mode: String = String(save.get("campaign_mode", ""))
	var cont_txt: String = "CONTINUER"
	# V555 : salle de donjon gagnée → on reste dans la salle, la suite passe par le portail
	var scene: Node = get_tree().current_scene
	var stay_in_room: bool = victory and back_mode == "adventure" and not dg.is_empty() and not bool(dg.get("lost", false)) \
		and scene != null and scene.has_method("room_mode") and bool(scene.call("room_mode"))
	if stay_in_room:
		cont_txt = "CONTINUER DANS LE DONJON"
	elif back_mode == "adventure":
		cont_txt = "RETOUR À L'AVENTURE"
	elif back_mode == "conquest":
		cont_txt = "RETOUR À LA CARTE DE CONQUÊTE"
	var cont := UK.btn(cont_txt, gold_c, 24, Vector2(420, 66))
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont.pressed.connect(func() -> void:
		dim.queue_free()
		holder.queue_free()
		PlayTimer.flush()
		if stay_in_room:
			result_closed.emit(victory)
		elif back_mode == "adventure":
			get_tree().change_scene_to_file(GameSettings.adventure_scene())
		elif back_mode == "conquest":
			get_tree().change_scene_to_file("res://scenes/ConquestMap.tscn")
		else:
			_show_game_over(victory))
	box.add_child(cont)
	holder.modulate.a = 0.0
	create_tween().tween_property(holder, "modulate:a", 1.0, 0.3)


## Sections ajoutées par les systèmes de V18 (objectif de combat, succès débloqués).
func _result_extras(content: VBoxContainer, save: Dictionary, victory: bool) -> void:
	var res: Dictionary = save.get("last_result", {})
	_result_player_card(content, save)
	_result_cloud_line(content)   # V49/V71 : sauvegarde Cloud automatique (option) + son état
	var obj: Dictionary = res.get("objective", {})
	if not obj.is_empty():
		var ok: bool = bool(obj.get("success", false))
		var txt: String = ("◆ Objectif réussi — %s : %s" % [String(obj.get("label", "")), String(obj.get("reward_text", ""))]) if ok \
			else ("◇ Objectif manqué — %s" % String(obj.get("label", "")))
		content.add_child(UK.lbl(txt, 19, Color(1.0, 0.80, 0.40) if ok else UK.C_DIM))
	# Passe 02 (03) : objectif de victoire alternatif (survivre / protéger / tenir).
	if game_manager != null and "combat_goal" in game_manager and not game_manager.combat_goal.is_empty():
		var goal: Dictionary = game_manager.combat_goal
		var gtxt: String = ""
		match String(goal.get("kind", "")):
			"survive":
				gtxt = "⚑ Objectif de victoire — survivre %d rounds" % maxi(1, int(goal.get("rounds", 5)))
			"protect":
				gtxt = "⚑ Objectif de victoire — protéger %s" % String(goal.get("name", "le protégé"))
			"hold":
				gtxt = "⚑ Objectif de victoire — tenir la rune %d rounds" % maxi(1, int(goal.get("rounds", 3)))
		if gtxt != "":
			content.add_child(UK.lbl(("%s : réussi" % gtxt) if victory else ("%s : échoué" % gtxt),
				19, Color(1.0, 0.80, 0.40) if victory else UK.C_DIM))
	if not (save.get("last_achievements", []) as Array).is_empty():
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			Sfx.play("achievement")
			Sfx.buzz(60))
	for a: Dictionary in save.get("last_achievements", []):
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UK.box(Color(0.20, 0.15, 0.05, 0.95), Color(1.0, 0.82, 0.35), 12, 2, 10))
		row.add_child(UK.lbl("🏆 Succès débloqué : %s — %s" % [String(a.get("name", "")), String(a.get("reward_text", ""))], 19, Color(1.0, 0.88, 0.5)))
		content.add_child(row)


## V71 : ligne d'état de la sauvegarde Cloud automatique (seulement si l'option est active et le compte relié).
var _cloud_lbl: Label = null
var _cloud_busy: bool = false
var _cloud_again: bool = false

func _result_cloud_line(content: VBoxContainer) -> void:
	_cloud_lbl = null
	if not CloudSave.auto_enabled(get_tree()):
		return
	_cloud_lbl = UK.lbl("", 17, UK.C_DIM)
	_cloud_lbl.name = "CloudStatus"
	_cloud_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_cloud_lbl)
	_cloud_send()


func _cloud_send() -> void:
	var lbl: Label = _cloud_lbl
	if lbl == null or not is_instance_valid(lbl):
		return
	if _cloud_busy:
		_cloud_again = true   # un envoi est déjà en cours : on renverra juste après (état à jour)
		return
	_cloud_busy = true
	lbl.text = "☁  Sauvegarde sur Google Drive…"
	lbl.add_theme_color_override("font_color", UK.C_DIM)
	var r: String = await CloudSave.auto_backup(get_tree())
	_cloud_busy = false
	if _cloud_again:
		_cloud_again = false
		_cloud_send()
		return
	if not is_instance_valid(lbl):
		return
	match r:
		"ok":
			lbl.text = "☁  ✓ Partie sauvegardée sur Google Drive"
			lbl.add_theme_color_override("font_color", UK.C_GOOD)
		"conflict":
			lbl.text = "⚠  Drive contient une sauvegarde plus récente (autre appareil) : rien n'a été envoyé. Voir Réglages → Cloud."
			lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
		"":
			lbl.text = ""
		_:
			lbl.text = "⚠  Sauvegarde Drive impossible (réseau ou connexion Google) : elle sera retentée au prochain combat."
			lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))


## V47 : niveau du joueur (barre d'XP) et déblocage de héros.
func _result_player_card(content: VBoxContainer, save: Dictionary) -> void:
	var rep: Dictionary = save.get("last_player", {})
	if rep.is_empty() or not save.has("heroes_unlocked"):
		return
	var card := PanelContainer.new()
	card.name = "PlayerCard"
	card.add_theme_stylebox_override("panel", UK.box(Color(0.10, 0.13, 0.20), Color(0.55, 0.78, 1.0), 14, 2, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var up: bool = int(rep["to"]) > int(rep["from"])
	v.add_child(UK.lbl("👤 NIVEAU DU JOUEUR %d%s   +%d XP" % [int(rep["to"]), "  ▲" if up else "", int(rep["gain"])], 21,
		UK.C_GOOD if up else Color(0.7, 0.85, 1.0), true))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.max_value = float(maxi(1, int(rep["xp_next"]) - int(rep["xp_cur"])))
	var target: float = clampf(float(int(rep["xp"]) - int(rep["xp_cur"])), 0.0, bar.max_value)
	bar.value = 0.0 if up else maxf(0.0, target - float(rep["gain"]))
	UK.style_bar(bar, Color(0.55, 0.78, 1.0))
	v.add_child(bar)
	bar.create_tween().tween_property(bar, "value", target, 1.1).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if bool(rep.get("demo_capped", false)):
		v.add_child(UK.lbl("Niveau maximum de la démo atteint. Merci d'avoir joué !", 17, Color(1.0, 0.86, 0.45), true))
		var full_btn := UK.btn("⭐  VERSION COMPLÈTE SUR GOOGLE PLAY", Color(0.95, 0.78, 0.30), 20, Vector2(0, 54))
		full_btn.name = "FullVersionBtn"
		full_btn.pressed.connect(Edition.open_full_version)
		v.add_child(full_btn)
	for c in rep.get("auto_unlocked", []):   # V561 : héros qui rejoignent l'équipe à un niveau donné
		var al := UK.lbl("🔓  NOUVEAU HÉROS : %s rejoint vos rangs !" % String(c).to_upper(), 20, Color(1.0, 0.86, 0.45), true)
		al.name = "AutoUnlock_" + String(c)
		v.add_child(al)
	var pend: int = HeroUnlock.pending_unlocks(save)
	if pend > 0:
		var b := UK.btn("🔓  CHOISIR UN NOUVEAU HÉROS  (%d)" % pend, Color(0.95, 0.78, 0.30), 22, Vector2(0, 58))
		b.name = "UnlockHeroBtn"
		b.pressed.connect(func() -> void:
			HeroPickUI.open(_root, save, false, func(picked: Array) -> void:
				if picked.is_empty():
					return   # « Plus tard » : le bouton reste disponible
				ProgressionManager.write_save(game_manager.active_slot, save)
				_cloud_send()   # V71 : le héros débloqué part aussi sur Drive
				var left: int = HeroUnlock.pending_unlocks(save)
				if left > 0:
					b.text = "🔓  CHOISIR UN NOUVEAU HÉROS  (%d)" % left
				else:
					b.queue_free()))
		v.add_child(b)
	else:
		var nxt: int = HeroUnlock.next_unlock_level(save)
		if nxt > 0:
			v.add_child(UK.lbl("Prochain héros à débloquer au niveau %d du joueur." % nxt, 16, UK.C_DIM))
	content.add_child(card)


## Carte d'un héros : portrait, niveau, barre d'XP animée, dégâts / soins / K.O.
func _result_hero_card(classe: String, r: Dictionary, st: Dictionary, is_mvp: bool) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UK.box(Color(0.11, 0.13, 0.20), Color(1.0, 0.82, 0.35) if is_mvp else UK.C_BORDER, 14, 3 if is_mvp else 2, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var pic := TextureRect.new()
	pic.texture = Portraits.hero(classe, true)
	pic.custom_minimum_size = Vector2(76, 76)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(pic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	var up: bool = int(r["to_level"]) > int(r["from_level"])
	tv.add_child(UK.lbl(("★ " if is_mvp else "") + classe, 24, Color(1.0, 0.88, 0.5) if is_mvp else UK.C_TXT, true))
	tv.add_child(UK.lbl("Niveau %d%s   +%d XP" % [int(r["to_level"]), "  ▲" if up else "", int(r["gain"])], 18, UK.C_GOOD if up else UK.C_DIM))
	if is_mvp:
		tv.add_child(UK.lbl("Meilleur héros du combat", 15, Color(1.0, 0.80, 0.35)))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.max_value = float(maxi(1, int(r["xp_next"]) - int(r["xp_cur"])))
	var target: float = clampf(float(int(r["xp"]) - int(r["xp_cur"])), 0.0, bar.max_value)
	bar.value = 0.0 if up else maxf(0.0, target - float(r["gain"]))
	UK.style_bar(bar, Color(0.45, 0.70, 1.0))
	v.add_child(bar)
	bar.create_tween().tween_property(bar, "value", target, 1.1).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not st.is_empty():
		v.add_child(UK.lbl("Dégâts %d  ·  Soins %d  ·  K.O. %d" % [int(st["dmg"]), int(st["heal"]), int(st["kills"])], 18, UK.C_TXT))
	var spells: Array = r.get("spells", [])
	if not spells.is_empty():
		var sl := UK.lbl("★ Nouveau sort : %s" % ", ".join(PackedStringArray(spells)), 16, Color(0.80, 0.62, 1.0))
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(sl)
	return card


## Carte d'objet gagné : tuile de la Forge, nom coloré par rareté, stats.
func _loot_card(it: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(250, 0)
	var rc: Color = ItemRules.rarity_color(it)
	card.add_theme_stylebox_override("panel", UK.box(Color(0.10, 0.11, 0.17), rc, 12, 3, 10))
	card.tooltip_text = ItemRules.describe(it)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var sl: String = ProgressionManager.slot_for_type(String(it.get("type", "")))
	var tp: String = "res://assets/ui/forge/cat_%s.png" % (sl if sl != "" else "bague")
	var icon := TextureRect.new()
	icon.texture = load(tp) as Texture2D if ResourceLoader.exists(tp) else null
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var v := VBoxContainer.new()
	h.add_child(v)
	v.add_child(UK.lbl(ItemRules.display_name(it), 19, rc.lightened(0.25), true))
	v.add_child(UK.lbl("%s · niv %d" % [ItemRules.rarity_label(it), int(it.get("level", 0))], 15, UK.C_DIM))
	v.add_child(UK.lbl(ItemRules.stat_line(it), 15, UK.C_TXT))
	return card


func hide_game_over_panel() -> void:
	if _over != null:
		_over.visible = false


func _on_spell_button_selected(spell: Dictionary) -> void:
	spell_selected.emit(spell)


func _on_quit_combat_pressed() -> void:
	Sfx.play("click")
	PlayTimer.flush()
	# V43 : abandonner un combat de donjon : la progression du donjon est gardée (V124)
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and not gm.game_over and gm.active_slot >= 0 and gm.active_save.get("campaign_mode", "") == "adventure":
		var adv: Dictionary = gm.active_save.get("adventure", {})
		if ProgressionManager.adventure_dungeon_biome(gm.active_save) != "":
			Dungeons.lose(adv, ProgressionManager.adventure_dungeon_biome(gm.active_save))
			adv["pending_challenge"] = ""
			gm.active_save["adventure"] = adv
			ProgressionManager.write_save(gm.active_slot, gm.active_save)
	get_tree().change_scene_to_file("res://scenes/TeamSelection.tscn")


func _on_team_selection_pressed() -> void:
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm and gm.has_method("clear_custom_team"):
		gm.clear_custom_team()
	if gm and gm.has_method("clear_combat_goal"):
		gm.clear_combat_goal()
	PlayTimer.flush()
	get_tree().change_scene_to_file("res://scenes/TeamSelection.tscn")


func _unhandled_key_input(event: InputEvent) -> void:
	if game_manager == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = (event as InputEventKey).keycode
	if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
		end_turn_requested.emit()
	elif k == KEY_A:
		wait_requested.emit()
	elif k == KEY_R:
		pivot_requested.emit()
	elif k == KEY_ESCAPE:
		if game_manager.selected_spell != null:
			game_manager.selected_spell = null
			game_manager.spell_selected.emit(null)
	elif k >= KEY_1 and k <= KEY_9 or k == KEY_0:
		var i: int = (k - KEY_1) if k != KEY_0 else 9
		if i >= 0 and i < _cards.size():
			spell_selected.emit(_cards[i].spell)
