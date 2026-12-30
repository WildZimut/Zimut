class_name Cell
extends Node2D
## Cell.gd — Une case isométrique 2:1 (128×64) dessinée entièrement par code.
## L'origine du nœud est le centre du losange supérieur.

static var EDGE_PTS := PackedVector2Array([Vector2(-64, 0), Vector2(0, -32), Vector2(0, -32), Vector2(64, 0),
	Vector2(64, 0), Vector2(0, 32), Vector2(0, 32), Vector2(-64, 0)])
static var EDGE_COLS := PackedColorArray([Color(0.93, 1.0, 0.82, 0.32), Color(0.93, 1.0, 0.82, 0.24),
	Color(0.13, 0.24, 0.12, 0.28), Color(0.13, 0.24, 0.12, 0.28)])
const ChargeCue := preload("res://scripts/ChargeCue.gd")
const HW := 64.0
const HH := 32.0
const DEPTH := 68.0

var grid_position: Vector2i = Vector2i.ZERO
var edge_left: bool = false     # dernière rangée (bas-gauche) : falaise visible
var edge_right: bool = false    # dernière colonne (bas-droite) : falaise visible
## V49 : la face donne sur un gouffre (case voisine hors plateau) : paroi intérieure décorée.
var pit_left: bool = false
var pit_right: bool = false

# États de surbrillance (pilotés par GridManager)
var hover: bool = false
var in_move_range: bool = false
var in_spell_range: bool = false
var no_los: bool = false          # dans la portée mais sans ligne de vue (gris, comme en Aventure)
var spell_target_ok: bool = false
var aoe_hl: bool = false
var ally_target: bool = false
var path_hl: bool = false
var path_cost: int = 0
## V109 : aperçu du déplacement d'une cible poussée / attirée (1 = trajet, 2 = arrivée, 3 = arrivée bloquée → choc)
var disp: int = 0
var disp_pull: bool = false
## Menace d'un ennemi (appui long) : 1 = il peut y aller, 2 = il peut y frapper
var threat: int = 0
var flash: float = 0.0
## V479 : halo discret de l'aura de chef (2 cases autour du chef ennemi).
var aura_hl: bool = false
## V480 : rune d'objectif à tenir (losange violet au centre du plateau).
var rune_hl: bool = false
## V484 : case d'une zone annoncée (sort [annonce] ou attaque préparée) — frappe au tour suivant.
var blast_hl: bool = false
var charge_dir := Vector2.ZERO
## V65 : case de départ d'une équipe (1 = alliés, 2 = ennemis), affichée au début du combat puis estompée.
var team_mark: int = 0
var mark_a: float = 0.0
## Passe 02 (01) : case de départ proposée par la phase de placement (vert #126b14, comme les déplacements).
var start_mark: bool = false

## V360 : la partie statique est figée dans la texture du plateau (BoardBake) ; la case ne dessine plus que ses surbrillances.
var baked: bool = false

## V477 : terrain jouable de la case (« eau » / « herbe »), peint avec le sol (Combat.TERRAIN_TILES).
var terrain_kind: String = ""
## V491 : terrains des 4 voisins, dans l'ordre haut-droite, bas-droite, bas-gauche, haut-gauche.
## Rempli par GridManager : deux cases de même matière se rejoignent sans couture, les autres se fondent.
var terrain_neighbors: Array = []

var _base: Color = Color(0.43, 0.68, 0.27)
var _forest_tile_texture: Texture2D = null
var _tufts: Array = []
var _flowers: Array = []
var _pulse_phase: float = 0.0
var _frame: int = 0


## Palettes par biome : damier clair / foncé, couleurs de touffes et fleurs.
const BIOME_PALETTES := {
	"Forêt":    {"a": Color(0.56, 0.70, 0.34), "b": Color(0.49, 0.63, 0.29),
		"tuft": Color(0.32, 0.60, 0.22), "flowers": [Color(1, 1, 1), Color(1, 0.9, 0.35), Color(1, 0.6, 0.75)]},
	"Montagne": {"a": Color(0.55, 0.62, 0.52), "b": Color(0.48, 0.56, 0.47),
		"tuft": Color(0.38, 0.48, 0.30), "flowers": [Color(0.85, 0.85, 0.9), Color(0.7, 0.8, 0.95), Color(0.95, 0.95, 1)]},
	"Désert":   {"a": Color(0.85, 0.76, 0.48), "b": Color(0.78, 0.69, 0.42),
		"tuft": Color(0.60, 0.55, 0.25), "flowers": [Color(1, 0.95, 0.6), Color(0.95, 0.75, 0.35), Color(0.9, 0.6, 0.3)]},
	"Donjon":   {"a": Color(0.42, 0.40, 0.48), "b": Color(0.36, 0.34, 0.42),
		"tuft": Color(0.30, 0.30, 0.38), "flowers": [Color(0.6, 0.55, 0.8), Color(0.5, 0.6, 0.7)]},
}

## Biome affiché par cette case (défini avant setup()).
var biome: String = "Forêt"

func setup(gp: Vector2i) -> void:
	grid_position = gp
	_tufts.clear()
	_flowers.clear()
	_forest_tile_texture = null
	# Tuiles de sol par biome (6 variantes déterministes par biome : le décor
	# reste stable entre les combats et les sessions).
	var tile_prefix: String = Nations.tile_prefix(biome) if Nations.is_new(biome) else ""
	if biome == "Donjon":
		# Passe 02 (12) : dalles de pierre du donjon dessinées par code (les salles ISO),
		# même texture au sol des cases qu'au rebord (BattleScenery.tile_tex).
		_forest_tile_texture = BattleScenery.tile_tex("Donjon", BattleScenery.tile_variant(gp.x, gp.y))
	match biome:
		"Forêt":
			tile_prefix = "forest_ground"
		"Montagne":
			tile_prefix = "mountain_ground"
		"Désert":
			tile_prefix = "desert_ground"
	if tile_prefix != "":
		var tile_index: int = BattleScenery.tile_variant(gp.x, gp.y) + 1
		var tile_path: String = BattleScenery.tile_path(tile_prefix, tile_index - 1)
		_forest_tile_texture = load(tile_path) as Texture2D
		if _forest_tile_texture == null:
			push_warning("Texture de sol %s introuvable : %s" % [biome, tile_path])
	var rng := RandomNumberGenerator.new()
	rng.seed = gp.x * 7919 + gp.y * 104729 + 17
	var pal: Dictionary = Nations.cell_palette(biome) if Nations.is_new(biome) else BIOME_PALETTES.get(biome, BIOME_PALETTES["Forêt"])
	var checker: bool = (gp.x + gp.y) % 2 == 0
	var tint: float = rng.randf_range(-0.025, 0.025)
	_base = (pal["a"] if checker else pal["b"])
	_base = Color(_base.r + tint, _base.g + tint, _base.b + tint)
	var tuft_col: Color = pal["tuft"]
	for i: int in range(rng.randi_range(3, 6)):
		var p := Vector2(rng.randf_range(-0.8, 0.8) * HW, rng.randf_range(-0.8, 0.8) * HH)
		if absf(p.x) / HW + absf(p.y) / HH < 0.8:
			_tufts.append([p, rng.randf_range(3.0, 6.0), rng.randf_range(-3.0, 3.0), tuft_col])
	var flower_chance: float = 0.16 if biome != "Désert" else 0.08
	if rng.randf() < flower_chance:
		for i: int in range(rng.randi_range(1, 2)):
			var fp := Vector2(rng.randf_range(-0.55, 0.55) * HW, rng.randf_range(-0.55, 0.55) * HH)
			var palette: Array = pal["flowers"]
			_flowers.append([fp, palette[rng.randi() % palette.size()]])
	_pulse_phase = rng.randf() * TAU
	set_process(false)


func refresh() -> void:
	set_process(blast_hl or spell_target_ok or aoe_hl or flash > 0.0 or hover)
	queue_redraw()


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 2.2)
	# V491 : en qualité Économie, la case ne se redessine qu'une image sur trois (pulsations lentes).
	_frame += 1
	if flash > 0.0 or _frame % GfxQuality.redraw_stride() == 0:
		queue_redraw()
	if not (blast_hl or spell_target_ok or aoe_hl or flash > 0.0 or hover):
		set_process(false)


func _diamond(s: float = 1.0, y_off: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0, -HH * s + y_off), Vector2(HW * s, y_off), Vector2(0, HH * s + y_off), Vector2(-HW * s, y_off)
	])


func _outline(pts: PackedVector2Array, col: Color, width: float, ci: CanvasItem = null) -> void:
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	if ci == null:
		draw_polyline(closed, col, width, true)
	else:
		ci.draw_polyline(closed, col, width, true)


## V49 : décor d'une paroi de gouffre (de a vers b = arête haute de la face) selon le biome :
## ombre qui s'épaissit vers le bas, strates, et racines / glaçons / coulées de sable.
func _pit_wall_decor(ci: CanvasItem, a: Vector2, b: Vector2) -> void:
	# fondu vers le noir en bas de paroi
	ci.draw_polygon(PackedVector2Array([a + Vector2(0, DEPTH * 0.45), b + Vector2(0, DEPTH * 0.45), b + Vector2(0, DEPTH), a + Vector2(0, DEPTH)]),
		PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55)]))
	for k: int in range(2):
		var d: float = 18.0 + 20.0 * float(k)
		ci.draw_line(a + Vector2(0, d), b + Vector2(0, d), Color(0, 0, 0, 0.16), 2.0)
	var seedv: int = grid_position.x * 13 + grid_position.y * 7
	for i: int in range(5):
		var f: float = (float(i) + 0.5) / 5.0 + sin(float(seedv + i)) * 0.06
		var p: Vector2 = a.lerp(b, clampf(f, 0.05, 0.95))
		var h: float = 10.0 + fmod(float(seedv * (i + 3)), 18.0)
		match biome:
			"Forêt":   # racines et lianes qui pendent dans le vide
				var root_col := Color(0.30, 0.21, 0.12, 0.9) if i % 2 == 0 else Color(0.22, 0.42, 0.18, 0.9)
				ci.draw_polyline(PackedVector2Array([p, p + Vector2(2.0, h * 0.5), p + Vector2(-1.5, h)]), root_col, 1.8, true)
				if i % 2 == 1:
					ci.draw_circle(p + Vector2(-1.5, h), 2.2, Color(0.35, 0.62, 0.25))
			"Montagne":   # glaçons
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 0), p + Vector2(3, 0), p + Vector2(0, h)]), Color(0.86, 0.94, 1.0, 0.9))
				ci.draw_line(p + Vector2(-1, 1), p + Vector2(0, h * 0.7), Color(1, 1, 1, 0.8), 1.0)
			"Désert":   # coulées de sable
				ci.draw_line(p, p + Vector2(0, h + 8.0), Color(0.93, 0.80, 0.52, 0.75), 2.2)
			_:
				ci.draw_polyline(PackedVector2Array([p, p + Vector2(1.5, h * 0.6), p + Vector2(-1.0, h)]), Color(0, 0, 0, 0.35), 1.6, true)


var _veil_cache: Color = Color(0, 0, 0, 0)

func _veil_col() -> Color:
	if _veil_cache.a == 0.0:
		var pal: Dictionary = BattleScenery.pal(biome)
		var c: Color = pal.get("top_b", Color(0.47, 0.62, 0.28))
		_veil_cache = Color(c.r * 0.34, c.g * 0.40, c.b * 0.34, 1.0)
	return _veil_cache


## V491 : remplissage du terrain — un halo de deux losanges laisse le bord se fondre dans le sol,
## et les côtés qui touchent la MÊME matière sont rejoints (une mare ne montre plus ses coutures).
func _terrain_fill(ci: CanvasItem, col: Color, alpha: float) -> void:
	ci.draw_colored_polygon(_diamond(1.06), Color(col.r, col.g, col.b, alpha * 0.10))
	ci.draw_colored_polygon(_diamond(1.02), Color(col.r, col.g, col.b, alpha * 0.24))
	ci.draw_colored_polygon(_terrain_shape(0.95), Color(col.r, col.g, col.b, alpha))


## Losange du terrain (V491) : le calcul vit dans TerrainShape, utilisable hors de Cell.
func _terrain_shape(base: float) -> PackedVector2Array:
	return TerrainShape.diamond(terrain_kind, terrain_neighbors, base, HW, HH)


## V477 : terrain jouable — eau (mare bleue avec reflets) et hautes herbes (touffes drues).
## Déterministe par case (aucun aléa par image) : le plateau reste identique d'une session à l'autre.
func _paint_terrain(ci: CanvasItem) -> void:
	if terrain_kind == "":
		return
	var info: Dictionary = Combat.terrain_info(terrain_kind)
	if info.is_empty():
		return
	var col: Color = info["color"]
	var seedv: int = grid_position.x * 37 + grid_position.y * 91
	if terrain_kind == "eau":
		_terrain_fill(ci, col, 0.66)
		ci.draw_colored_polygon(_diamond(0.74), Color(0.58, 0.82, 1.0, 0.16))
		for i: int in range(3):
			var y: float = -HH * 0.30 + float(i) * HH * 0.32 + float((seedv + i * 7) % 5) * 0.6
			var w: float = HW * (0.34 + 0.10 * float((seedv + i) % 3))
			ci.draw_arc(Vector2(0, y), w, PI * 1.12, PI * 1.88, 12, Color(0.78, 0.94, 1.0, 0.55), 1.6)
		ci.draw_line(Vector2(-HW * 0.52, HH * 0.36), Vector2(-HW * 0.26, HH * 0.27), Color(0.88, 0.96, 1.0, 0.35), 1.4)
		return
	if terrain_kind == "vapeur":
		_terrain_fill(ci, col, 0.54)
		for i: int in range(3):
			var center := Vector2((i - 1) * HW * 0.31, HH * (0.18 if i != 1 else -0.07))
			ci.draw_circle(center, HW * 0.25, Color(0.95, 0.99, 1.0, 0.42))
			ci.draw_arc(center, HW * 0.25, PI, TAU, 12, Color(1, 1, 1, 0.85), 1.8)
		return
	if terrain_kind == "glace":
		_terrain_fill(ci, col, 0.70)
		ci.draw_colored_polygon(_diamond(0.66), Color(1, 1, 1, 0.18))
		for i: int in range(3):
			var x0: float = -HW * 0.42 + float((seedv + i * 31) % 9) * HW * 0.10
			var y0: float = -HH * 0.22 + float((seedv + i * 17) % 7) * HH * 0.09
			ci.draw_line(Vector2(x0, y0), Vector2(x0 + 14.0, y0 + 6.0), Color(0.85, 0.95, 1.0, 0.75), 1.4)
		return
	if terrain_kind == "brule":
		_terrain_fill(ci, col, 0.58)
		for i: int in range(5):
			var bx: float = -HW * 0.5 + float((seedv + i * 43) % 101) / 100.0 * HW
			var by: float = -HH * 0.3 + float((seedv + i * 23) % 61) / 60.0 * HH * 0.6
			ci.draw_circle(Vector2(bx, by), 2.2, Color(0.95, 0.45, 0.10, 0.55))
			ci.draw_circle(Vector2(bx + 3.0, by + 1.5), 1.4, Color(0.18, 0.14, 0.12, 0.85))
		return
	_terrain_fill(ci, col, 0.50)
	for i: int in range(7):
		var px: float = -HW * 0.62 + float((seedv + i * 53) % 121) / 120.0 * HW * 1.24
		var py: float = -HH * 0.32 + float((seedv + i * 29) % 67) / 66.0 * HH * 0.64
		if absf(px) / HW + absf(py) / HH > 0.84:
			continue
		var h: float = 9.0 + float((seedv + i * 17) % 7)
		var sway: float = -3.0 + float((seedv + i * 11) % 7)
		ci.draw_line(Vector2(px, py), Vector2(px + sway, py - h), Color(0.24, 0.54, 0.20, 0.95), 1.8)
		ci.draw_line(Vector2(px + 2.0, py), Vector2(px + 2.0 + sway * 0.6, py - h * 0.7), Color(0.40, 0.70, 0.30, 0.9), 1.4)


## V360 : partie STATIQUE de la case (falaises, sol, voile, contour) — dessinée sur le CanvasItem `ci`,
## décalée de `off`. Le plateau la fige en une seule texture (BoardBake) : 100 cases ≈ 750 appels de dessin
## par image en moins. Tant que `baked` est faux, la case se dessine elle-même (même rendu).
func paint_static(ci: CanvasItem, off: Vector2) -> void:
	ci.draw_set_transform(off, 0.0, Vector2.ONE)
	# ── Falaises latérales (bord de l'île) ────────────────────────────────
	var face_pal: Dictionary = BattleScenery.pal(biome)
	if edge_left or pit_left:
		var lt: Color = face_pal["l_t"]
		var lb: Color = (face_pal["l_b"] as Color).darkened(0.35) if pit_left and not edge_left else face_pal["l_b"]
		ci.draw_polygon(PackedVector2Array([Vector2(-HW, 0), Vector2(0, HH), Vector2(0, HH + DEPTH), Vector2(-HW, DEPTH)]),
			PackedColorArray([lt, lt, lb, lb]))
		ci.draw_polygon(PackedVector2Array([Vector2(-HW, 0), Vector2(0, HH), Vector2(0, HH + 7), Vector2(-HW, 7)]),
			PackedColorArray([_base.darkened(0.15), _base.darkened(0.15), _base.darkened(0.3), _base.darkened(0.3)]))
		ci.draw_line(Vector2(-HW * 0.5, HH * 0.5 + 16), Vector2(-HW * 0.2, HH * 0.8 + 14), Color(0, 0, 0, 0.18), 2.0)
		ci.draw_line(Vector2(-HW * 0.9, 24), Vector2(-HW * 0.65, 30), Color(0, 0, 0, 0.15), 2.0)
	if edge_right or pit_right:
		var rt: Color = face_pal["r_t"]
		var rb: Color = (face_pal["r_b"] as Color).darkened(0.35) if pit_right and not edge_right else face_pal["r_b"]
		ci.draw_polygon(PackedVector2Array([Vector2(0, HH), Vector2(HW, 0), Vector2(HW, DEPTH), Vector2(0, HH + DEPTH)]),
			PackedColorArray([rt, rt, rb, rb]))
		ci.draw_polygon(PackedVector2Array([Vector2(0, HH), Vector2(HW, 0), Vector2(HW, 7), Vector2(0, HH + 7)]),
			PackedColorArray([_base.darkened(0.3), _base.darkened(0.3), _base.darkened(0.42), _base.darkened(0.42)]))
		ci.draw_line(Vector2(HW * 0.3, HH * 0.7 + 18), Vector2(HW * 0.6, HH * 0.4 + 18), Color(0, 0, 0, 0.2), 2.0)

	if pit_left and not edge_left:
		_pit_wall_decor(ci, Vector2(-HW, 0), Vector2(0, HH))
	if pit_right and not edge_right:
		_pit_wall_decor(ci, Vector2(0, HH), Vector2(HW, 0))

	# ── Dessus de la case ─────────────────────────────────────────────────
	var top: PackedVector2Array = _diamond()
	if _forest_tile_texture != null:
		# La texture est un losange transparent 128×64, aligné sur la géométrie de Cell.
		ci.draw_texture_rect(_forest_tile_texture, Rect2(-HW, -HH, HW * 2.0, HH * 2.0), false)
	else:
		ci.draw_colored_polygon(top, _base)
		ci.draw_colored_polygon(_diamond(0.62), Color(1, 0.96, 0.78, 0.025))
		# Fond de case plus clair au centre (bump lumineux)
		ci.draw_colored_polygon(_diamond(0.80), Color(1, 0.96, 0.78, 0.035))
		ci.draw_colored_polygon(_diamond(0.45), Color(1, 0.96, 0.78, 0.025))
	# Les motifs du sol forestier intègrent déjà mousse et brins d’herbe :
	# ne pas les doubler par les détails procéduraux, afin de garder les unités lisibles.
	if biome != "Forêt" or _forest_tile_texture == null:
		for t: Array in _tufts:
			var p: Vector2 = t[0]
			var h: float = t[1]
			var sway: float = t[2]
			var tc: Color = t[3] if t.size() > 3 else _base.darkened(0.22)
			ci.draw_line(p, p + Vector2(sway, -h), tc, 1.6)
			ci.draw_line(p + Vector2(2, 0), p + Vector2(2 + sway * 0.6, -h * 0.7), tc.lightened(0.25), 1.4)
	if biome != "Forêt" or _forest_tile_texture == null:
		for f: Array in _flowers:
			var fp: Vector2 = f[0]
			ci.draw_circle(fp, 2.6, f[1])
			ci.draw_circle(fp, 1.0, Color(0.95, 0.7, 0.1))
	# Reflets/ombres sur les arêtes pour donner du volume
	# V58 : les 4 arêtes en une seule commande de dessin (64 cases × 4 appels économisés par image)
	# V491 : en affichage lisible, la grille s'épaissit pour rester nette sur petit écran.
	ci.draw_multiline_colors(EDGE_PTS, EDGE_COLS, BoardColors.edge_width(2.0))
	# V61 lisibilité : le sol est calmé (texture moins contrastée) et la grille bien visible,
	# pour que unités et cases colorées ressortent (comme Dofus / Waven).
	# V63 : la teinte du voile suit le biome (vert forêt, sable, pierre, cristal…).
	var veil: Color = _veil_col()
	# V144 : voile allégé sur la neige des Cimes (à 0,26 il la rendait grise)
	ci.draw_colored_polygon(_diamond(0.99), Color(veil.r, veil.g, veil.b, 0.13 if biome == "Montagne" else 0.26))
	# V477 : terrain jouable (mare, hautes herbes) — posé sous le contour, au-dessus du voile.
	_paint_terrain(ci)
	# V386 : grille plus fine et plus claire (façon Dofus), pour que les personnages dominent le plateau
	_outline(top, Color(veil.r * 0.55, veil.g * 0.55, veil.b * 0.55, 0.42), BoardColors.edge_width(1.5), ci)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## V491 : portée du sort en hachures animées (affichage lisible) — un aplat se confond avec le décor,
## une trame qui défile se repère d'un coup d'œil, même sur un téléphone en plein soleil.
func _hatch(col: Color, phase: float) -> void:
	var row_h := 6.5
	var dash := 11.0
	var period := 18.0
	var shift: float = fmod(phase * 16.0, period)
	var row: int = 0
	var y: float = -HH * 0.94 + row_h
	while y < HH * 0.94:
		var half: float = HW * 0.94 * (1.0 - absf(y) / (HH * 0.94))
		var x: float = -half + fmod(shift + float(row % 2) * period * 0.5, period)
		while x < half:
			var x0: float = maxf(x, -half)
			var x1: float = minf(x + dash, half)
			if x1 - x0 > 0.6:
				draw_line(Vector2(x0, y), Vector2(x1, y), col, 1.3)
			x += period
		y += row_h
		row += 1


func _draw() -> void:
	if not baked:
		paint_static(self, Vector2.ZERO)
	# ── Surbrillances ─────────────────────────────────────────────────────
	var t_ms: float = float(Time.get_ticks_msec()) / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t_ms * 5.0 + _pulse_phase)

	# Rune d'objectif : losange violet, sous les surbrillances de jeu.
	if rune_hl:
		draw_colored_polygon(_diamond(0.86), Color(0.72, 0.36, 0.95, 0.22))
		_outline(_diamond(0.86), Color(0.85, 0.55, 1.0, 0.55), 2.0)
		var font_r: Font = ThemeDB.fallback_font
		draw_string_outline(font_r, Vector2(-20, 6), "◆", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, 4, Color(0, 0, 0, 0.7))
		draw_string(font_r, Vector2(-20, 6), "◆", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color(0.92, 0.78, 1.0))
	# Zone annoncée (V484) : rouge pulsant, lisible sous les surbrillances de jeu.
	if blast_hl:
		draw_colored_polygon(_diamond(0.9), Color(0.95, 0.16, 0.12, 0.26 + 0.16 * pulse))
	# Aura de chef : halo doré très discret, sous toutes les autres surbrillances.
	if aura_hl:
		draw_colored_polygon(_diamond(0.92), Color(1.0, 0.84, 0.30, 0.10))
		_outline(_diamond(0.92), Color(1.0, 0.86, 0.40, 0.28), 1.5)
	if team_mark > 0 and mark_a > 0.01:
		var mc: Color = Color(0.22, 0.52, 1.0) if team_mark == 1 else Color(0.95, 0.20, 0.16)
		draw_colored_polygon(_diamond(0.94), Color(mc.r, mc.g, mc.b, 0.50 * mark_a))
		_outline(_diamond(0.94), Color(minf(mc.r + 0.4, 1.0), minf(mc.g + 0.4, 1.0), minf(mc.b + 0.4, 1.0), mark_a), 3.0)
	# Passe 02 (01) : cases de départ du placement — vert #126b14 imposé, même rendu que les déplacements.
	if start_mark:
		draw_colored_polygon(_diamond(0.96), BoardColors.with_alpha(BoardColors.MOVE, BoardColors.overlay_alpha()))
		_outline(_diamond(0.96), Color(0.94, 1.0, 0.88, 0.58), BoardColors.edge_width(1.8))
	if threat == 2:
		draw_colored_polygon(_diamond(0.94), Color(0.95, 0.12, 0.12, 0.46))
		_outline(_diamond(0.94), Color(1.0, 0.35, 0.30, 1.0), 3.0)
	elif threat == 1:
		draw_colored_polygon(_diamond(0.94), Color(1.0, 0.62, 0.10, 0.46))
		_outline(_diamond(0.94), Color(1.0, 0.78, 0.30, 0.85), 2.0)
	# Couleurs communes avec les combats d'Aventure (BoardColors, déc. 2026) :
	# vert = déplacement, bleu = portée du sort, bleu clair = cible valable, turquoise = allié, orange = zone.
	if in_move_range:
		# Vert foncé imposé #126b14, plein (même rendu qu'en Aventure) ; joint sombre pour distinguer les cases.
		draw_colored_polygon(_diamond(0.96), BoardColors.with_alpha(BoardColors.MOVE, BoardColors.overlay_alpha()))
		_outline(_diamond(0.96), Color(0.94, 1.0, 0.88, 0.58), BoardColors.edge_width(1.8))
	if no_los and not in_spell_range:
		draw_colored_polygon(_diamond(0.94), BoardColors.with_alpha(BoardColors.NOLOS, 0.30))
		_outline(_diamond(0.94), BoardColors.with_alpha(BoardColors.NOLOS, 0.6), BoardColors.edge_width(1.5))
	if in_spell_range:
		# V494 : bleu imposé #080f70 pour TOUS les sorts. La cible valable et la cible alliée ne
		# repeignent plus la case (elles l'auraient éclaircie) : elles allument le contour.
		# Déc. 2026 : bleu plein, comme en Aventure (à 70 % il virait au gris-bleu sur le décor).
		draw_colored_polygon(_diamond(0.96), BoardColors.with_alpha(BoardColors.RANGE, BoardColors.overlay_alpha()))
		_outline(_diamond(0.96), Color(0.94, 1.0, 0.88, 0.58), BoardColors.edge_width(1.8))
		# V491 : en affichage lisible, la portée gagne une trame qui défile.
		if BoardColors.readable():
			_hatch(BoardColors.with_alpha(BoardColors.TARGET, 0.45 + 0.25 * pulse), t_ms)
		var rim: Color = BoardColors.with_alpha(BoardColors.edge(BoardColors.RANGE), 0.0)
		if ally_target:
			rim = BoardColors.with_alpha(BoardColors.edge(BoardColors.ALLY), 0.95)
		elif spell_target_ok:
			rim = BoardColors.with_alpha(BoardColors.edge(BoardColors.TARGET), 0.85 + 0.15 * pulse)
		if rim.a > 0.0:
			_outline(_diamond(0.84), rim, BoardColors.edge_width(3.5))    # contour allumé : le sort peut partir ici
	if aoe_hl:
		if in_spell_range:
			# Zone d'effet sur une case de portée : le bleu reste visible (on voit toujours où le sort peut
			# partir), la zone se lit par un contour orange épais et une trame orange.
			_hatch(BoardColors.with_alpha(BoardColors.AOE, 0.75 + 0.2 * pulse), 0.0)
			_outline(_diamond(0.86), BoardColors.with_alpha(BoardColors.AOE, 0.95), BoardColors.edge_width(4.0))
		else:
			draw_colored_polygon(_diamond(0.9), BoardColors.with_alpha(BoardColors.AOE, 0.40 + 0.15 * pulse))
			_outline(_diamond(0.9), BoardColors.with_alpha(BoardColors.edge(BoardColors.AOE), 0.95), BoardColors.edge_width(2.5))
	if path_hl:
		draw_colored_polygon(_diamond(0.38), BoardColors.with_alpha(BoardColors.PATH, 0.9))
		_outline(_diamond(0.38), Color(0.15, 0.35, 0.0, 0.6), 1.5)
	if disp > 0:
		var dc := Color(0.45, 0.85, 1.0) if disp_pull else Color(0.85, 0.45, 1.0)
		if disp == 1:
			draw_colored_polygon(_diamond(0.30), Color(dc.r, dc.g, dc.b, 0.85))
			_outline(_diamond(0.30), Color(0.1, 0.05, 0.2, 0.7), 1.5)
		else:
			var col2: Color = Color(1.0, 0.35, 0.25) if disp == 3 else dc
			draw_colored_polygon(_diamond(0.72), Color(col2.r, col2.g, col2.b, 0.38))
			_outline(_diamond(0.72), Color(col2.r, col2.g, col2.b, 1.0), 3.5)
			if disp == 3:
				draw_line(Vector2(-12, -7), Vector2(12, 7), Color(1, 0.3, 0.2), 4.0)
				draw_line(Vector2(-12, 7), Vector2(12, -7), Color(1, 0.3, 0.2), 4.0)
	if hover:
		draw_colored_polygon(_diamond(0.98), Color(1, 1, 1, 0.14))
		_outline(_diamond(0.98), Color(1, 1, 1, 0.95), 2.5)
		if path_cost > 0:
			var font: Font = ThemeDB.fallback_font
			draw_string_outline(font, Vector2(-30, 8), Loc.t("%d PM" % path_cost), HORIZONTAL_ALIGNMENT_CENTER, 60, 20, 6, Color(0, 0, 0, 0.9))
			draw_string(font, Vector2(-30, 8), Loc.t("%d PM" % path_cost), HORIZONTAL_ALIGNMENT_CENTER, 60, 20, Color(1, 1, 0.8))
	# Garder le danger au-dessus des aplats de portée, sans recouvrir le
	# contour de ciblage, le coût en PM ou le centre du trajet.
	if blast_hl:
		_outline(_diamond(0.96), Color(1.0, 0.25, 0.14, 0.8 + 0.2 * pulse), 3.0)
		if charge_dir != Vector2.ZERO:
			# Décaler vers le bord libre en cas de coût de déplacement.
			var offset := charge_dir * 25.0
			if hover and path_cost > 0:
				offset = Vector2(signf(charge_dir.x) * 40.0, 0)
			draw_set_transform(offset, charge_dir.angle() - PI * 0.5)
			draw_texture_rect(ChargeCue.texture(), Rect2(-11, -11, 22, 22), false)
			draw_set_transform(Vector2.ZERO, 0.0)
		else:
			var font_b: Font = ThemeDB.fallback_font
			var point := Vector2(18, 5)
			draw_string_outline(font_b, point, "!", HORIZONTAL_ALIGNMENT_CENTER, 32, 18, 4, Color(0.26, 0.02, 0.0, 0.95))
			draw_string(font_b, point, "!", HORIZONTAL_ALIGNMENT_CENTER, 32, 18, Color(1.0, 0.85, 0.70))
	if flash > 0.0:
		draw_colored_polygon(_diamond(1.0), Color(1, 0.95, 0.7, flash * 0.6))
