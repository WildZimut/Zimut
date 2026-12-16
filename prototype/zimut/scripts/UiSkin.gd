class_name UiSkin
## UiSkin.gd — V575 : interface de combat aux couleurs du monde.
## Les panneaux bleu nuit « appli » deviennent du bois sombre cerclé de bronze, façon Dofus.
## Les boutons colorés (FIN DU TOUR, PIVOTER…) et les couleurs de jeu (PV, PA, PM, cases) ne changent pas.

static var on: bool = true

const WOOD := Color(0.17, 0.11, 0.07)
const WOOD_DEEP := Color(0.11, 0.07, 0.045)
const BRONZE := Color(0.78, 0.58, 0.30)
const BRONZE_DARK := Color(0.42, 0.29, 0.14)
const STYLE_NAMES := ["panel", "normal", "hover", "pressed", "focus", "disabled"]


static func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


## Fond sombre et froid (bleu nuit, gris-bleu) -> bois ; bordure froide -> bronze.
static func remap_bg(c: Color) -> Color:
	if not on or _lum(c) > 0.24 or c.b < c.r:
		return c
	var k: float = clampf(_lum(c) / 0.12, 0.0, 1.6)
	var w: Color = WOOD_DEEP.lerp(WOOD, clampf(k, 0.0, 1.0))
	if k > 1.0:
		w = w.lightened((k - 1.0) * 0.25)
	return Color(w, c.a)


static func remap_border(c: Color) -> Color:
	if not on or c.a < 0.05:
		return c
	# bordures froides (bleu, cyan, gris-bleu) : bronze, plus ou moins clair selon la bordure d'origine
	# les couleurs d'équipe franches (bleu héros, rouge monstre) restent : on ne touche qu'aux gris-bleus
	if c.b > c.r + 0.05 and c.s < 0.5:
		return Color(BRONZE_DARK.lerp(BRONZE, clampf(_lum(c) * 1.4, 0.0, 1.0)), maxf(c.a, 0.85))
	return c


static func remap_box(sb: StyleBox) -> StyleBox:
	if not on or not (sb is StyleBoxFlat) or sb.has_meta("ui_skin"):
		return sb
	var f := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
	var bg0: Color = f.bg_color
	f.bg_color = remap_bg(bg0)
	var b0: Color = f.border_color
	f.border_color = remap_border(b0)
	if f.bg_color != bg0:
		# bois : coins moins ronds, liseré plus marqué
		f.set_corner_radius_all(mini(f.corner_radius_top_left, 10))
		if f.border_width_top > 0:
			f.set_border_width_all(maxi(f.border_width_top, 2))
	f.set_meta("ui_skin", true)
	return f


## Applique le thème à un contrôle et à tous ses enfants (styles remplacés par le code).
static func reskin(n: Node) -> void:
	if not on:
		return
	if n is Control:
		var c := n as Control
		for nm: String in STYLE_NAMES:
			if c.has_theme_stylebox_override(nm):
				var sb: StyleBox = c.get_theme_stylebox(nm)
				var nb: StyleBox = remap_box(sb)
				if nb != sb:
					c.add_theme_stylebox_override(nm, nb)
	for k: Node in n.get_children():
		reskin(k)
