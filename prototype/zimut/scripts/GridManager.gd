extends Node2D
## GridManager.gd — Rendu isométrique 2:1 (style Dofus / Waven) et animations.
##
## - Cases dessinées par code (Cell), obstacles (Prop), entités (EntityView) triées en profondeur
## - File d'événements « fx » du GameManager jouée séquentiellement (déplacements, sorts,
##   dégâts flottants, particules, projectiles, secousses d'écran)
## - Entrées souris / tactile (double-tap pour confirmer sur mobile)

signal cell_clicked(x: int, y: int)
signal hover_changed(pos: Vector2i)

const ChargeCue := preload("res://scripts/ChargeCue.gd")
const TILE_W := 128.0
const TILE_H := 64.0

var game_manager
var cell_nodes: Array = []
var views: Dictionary = {}          # uid -> EntityView
var hover_cell: Vector2i = Vector2i(-1, -1)

var _cells_layer: Node2D
## V360 : partie statique des cases figée en une texture (voir CanvasBake / Cell.paint_static).
const BAKE_BOARD := true
## Résolution de cuisson mini / maxi (pixels de texture par unité de scène) ; la valeur réelle suit le zoom de la caméra
## et l'échelle d'affichage, pour que 1 texel = 1 pixel d'écran (pas de flou).
const BOARD_BAKE_MIN := 1.0
const BOARD_BAKE_MAX := 2.2     # V377 : 1,6 → 2,2 pour suivre le rendu à la résolution de l'écran (1440p)
var _board_bake: CanvasBake
var _board_bake_pending: bool = false
var _pit_bake: CanvasBake
var _pit_bake_pending: bool = false
var _biome: String = ""
var _entity_layer: Node2D
var _fx_layer: Node2D
var vfx: SpellVfx2D = null            # V506 : effets de sorts dessinés du combat d'Aventure
var _ground_fx: Node2D = null
var _reactions: CellReactions = null
var _hit_stopping: bool = false
var _forest_ambience: ForestAmbience
var _scenery: SceneryBake
var _scenery_over: SceneryOver
var _scenery_amb: SceneryAmbient
var _cur_element: String = "physical"   # élément du dernier sort lancé (impacts)
var _trap_nodes: Dictionary = {}    # Vector2i -> Node2D
var _glyph_nodes: Dictionary = {}   # glyphe (Dictionary, par identité) -> SpellFx.GlyphMark
var _prop_nodes: Array = []
var _obstacle_sig: int = -1
var _terrain_sig: int = -1
var _void_layer: Node2D
var _queue: Array = []
var _cinema: Tween
var _wide_position: Vector2
var _wide_zoom: Vector2


func _frame_spell(center: Vector2, boss: bool) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or GfxQuality.low() or not GfxQuality.spell_camera():
		return
	if _cinema != null and _cinema.is_valid():
		_cinema.kill()
	else:
		_wide_position = cam.position
		_wide_zoom = cam.zoom
	var target := _wide_position + (center - _wide_position).limit_length(42.0 if boss else 26.0)
	_cinema = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cinema.tween_property(cam, "zoom", _wide_zoom * (1.07 if boss else 1.05), 0.30)
	_cinema.parallel().tween_property(cam, "position", target, 0.30)
	if _cells_layer != null:
		_cinema.parallel().tween_property(_cells_layer, "modulate", Color(0.87, 0.87, 0.93), 0.24)
	_cinema.tween_interval(0.32)
	_cinema.tween_property(cam, "zoom", _wide_zoom, 0.38)
	_cinema.parallel().tween_property(cam, "position", _wide_position, 0.38)
	if _cells_layer != null:
		_cinema.parallel().tween_property(_cells_layer, "modulate", Color.WHITE, 0.38)


var _pumping: bool = false
var _dirty: bool = false
var _glow_tex: GradientTexture2D
var _shake_amp: float = 0.0
var _confirm_tap: bool = false
var _gen: int = 0


func _ready() -> void:
	_confirm_tap = OS.has_feature("mobile")
	set_process(true)


# ═══════════════════════════════════════════════════════════════════════════
#  Initialisation
# ═══════════════════════════════════════════════════════════════════════════

func init(manager) -> void:
	game_manager = manager
	_make_glow_texture()
	_build_layers()
	_build_cells()
	game_manager.fx.connect(_on_fx)
	if manager.has_signal("game_ended"):
		manager.connect("game_ended", _celebrate_heroes)
	# Passe 02 (01) : phase de placement — la vue répond au signal de GameManager.
	if manager.has_signal("placement_requested") and not manager.is_connected("placement_requested", begin_placement):
		manager.connect("placement_requested", begin_placement)
	game_manager.spell_selected.connect(func(_s) -> void: refresh_highlights())
	game_manager.turn_changed.connect(func(_t: int) -> void: refresh_highlights())
	game_manager.state_changed.connect(func() -> void: refresh_highlights())
	# V491 : changer la palette (affichage lisible) ou la qualité refait cuire le sol de la grille.
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and not gs.is_connected("settings_changed", _on_settings_changed):
		gs.connect("settings_changed", _on_settings_changed)


func _on_settings_changed() -> void:
	if not GfxQuality.spell_camera():
		var cam := get_viewport().get_camera_2d()
		if _shake_amp > 0.0 and cam != null:
			cam.offset = Vector2.ZERO
		_shake_amp = 0.0
		if _cinema != null and _cinema.is_valid():
			_cinema.kill()
			if cam != null:
				cam.position = _wide_position
				cam.zoom = _wide_zoom
			if _cells_layer != null:
				_cells_layer.modulate = Color.WHITE
	if is_inside_tree() and not cell_nodes.is_empty():
		_request_board_bake()
		for row: Array in cell_nodes:
			for c: Cell in row:
				if is_instance_valid(c):
					c.queue_redraw()


## V65 (façon Dofus) : au début du combat, les cases de départ sont teintées bleu (ton équipe) et
## rouge (ennemis), puis s'estompent après ~3 s.
func show_start_zones() -> void:
	var marked: Array = []
	for team: Array in [[game_manager.players, 1], [game_manager.enemies, 2]]:
		for e: Dictionary in (team[0] as Array):
			var p: Vector2i = game_manager.pos_of(e)
			if p.x < 0 or p.y < 0 or p.y >= cell_nodes.size() or p.x >= (cell_nodes[p.y] as Array).size():
				continue
			var c: Cell = cell_nodes[p.y][p.x]
			c.team_mark = int(team[1])
			c.mark_a = 1.0
			c.queue_redraw()
			marked.append(c)
	var tw: Tween = create_tween()
	tw.tween_interval(1.8)
	tw.tween_method(func(a: float) -> void:
		for c: Variant in marked:
			if is_instance_valid(c):
				(c as Cell).mark_a = a
				(c as Cell).queue_redraw(), 1.0, 0.0, 1.4)
	tw.tween_callback(func() -> void:
		for c: Variant in marked:
			if is_instance_valid(c):
				(c as Cell).team_mark = 0
				(c as Cell).queue_redraw())


# ═══════════════════════════════════════════════════════════════════════════
#  Passe 02 (01) — Phase de placement avant combat (façon Wakfu, comme en Aventure ISO)
# ═══════════════════════════════════════════════════════════════════════════
## Avant le tour 1, le joueur touche un héros puis une case verte du camp joueur pour le déplacer.
## Les ennemis restent posés par les règles ; l'initiative est tirée à la validation (start_battle).
## Même règle que l'ISO : cases de départ en plus par héros, état transitoire jamais sauvegardé.

## Placement : cases de départ en plus par héros (même règle que l'ISO, IsoCombat.ALT_STARTS).
const PLACEMENT_ALT_STARTS := 2
## Rayon (distance de Tchebychev) du camp joueur, autour des positions tirées au lancement.
const PLACEMENT_CAMP_R := 3

var _placing: bool = false
var _starts: Dictionary = {}          # case libre proposée -> true
var _sel: Dictionary = {}             # héros sélectionné
var _place_ui: CanvasLayer = null


func begin_placement() -> void:
	if _placing or game_manager == null or game_manager.players.is_empty():
		return
	_placing = true
	game_manager.placement_phase = true
	_roll_starts()
	_sel = game_manager.players[0]
	if DisplayServer.get_name() != "headless":
		_build_place_ui()
	_refresh_placement()


## Cases de départ en plus : libres, dans le camp joueur, espacées d'au moins une case
## (même tirage que l'ISO, IsoCombat._roll_starts).
func _roll_starts() -> void:
	_starts.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var camp: Array[Vector2i] = _camp_cells()
	var taken: Dictionary = {}
	for e: Dictionary in game_manager.all_entities():
		taken[game_manager.pos_of(e)] = true
	for i: int in range(game_manager.players.size() * PLACEMENT_ALT_STARTS):
		var c: Vector2i = _random_spot(camp, taken, rng)
		if c.x < 0:
			break
		_starts[c] = true
		taken[c] = true


## Camp joueur : cases libres autour des positions actuelles des héros
## (repli : toutes les cases libres si le camp est trop exigu).
func _camp_cells() -> Array[Vector2i]:
	var camp: Array[Vector2i] = []
	var free: Array[Vector2i] = []
	for y: int in range(game_manager.grid_size):
		for x: int in range(game_manager.grid_size):
			var c := Vector2i(x, y)
			if game_manager.obstacles.has(c) or game_manager.grid[c.y][c.x] != null:
				continue
			free.append(c)
			for p: Dictionary in game_manager.players:
				if maxi(absi(x - game_manager.pos_of(p).x), absi(y - game_manager.pos_of(p).y)) <= PLACEMENT_CAMP_R:
					camp.append(c)
					break
	return camp if camp.size() >= game_manager.players.size() else free


## Case libre la plus espacée des cases déjà prises (reprise d'IsoCombat._random_spot).
func _random_spot(free: Array[Vector2i], taken: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	for attempt: int in range(200):
		var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		if taken.has(c) or game_manager.grid[c.y][c.x] != null:
			continue
		var lonely: bool = true
		for q: Vector2i in taken.keys():
			lonely = lonely and maxi(absi(q.x - c.x), absi(q.y - c.y)) >= 2
		if lonely or attempt > 150:
			return c
	return Vector2i(-1, -1)


func _placement_click(c: Vector2i) -> void:
	if not _placing or not _valid(c):
		return
	var who: Dictionary = game_manager.entity_at(c)
	if not who.is_empty() and (game_manager.players as Array).has(who):
		_sel = who
	elif _starts.has(c) and not _sel.is_empty():
		var old: Vector2i = game_manager.pos_of(_sel)
		_put(_sel, c)
		_starts.erase(c)
		_starts[old] = true
		# héros suivant, comme en ISO
		var k: int = ((game_manager.players as Array).find(_sel) + 1) % game_manager.players.size()
		_sel = game_manager.players[k]
	_refresh_placement()


## Déplace une entité sur une case libre (même écriture grille qu'IsoCombat._put).
func _put(e: Dictionary, c: Vector2i) -> void:
	var p: Vector2i = game_manager.pos_of(e)
	if game_manager._in_bounds(p) and (game_manager.grid[p.y] as Array)[p.x] == e:
		(game_manager.grid[p.y] as Array)[p.x] = null
	(game_manager.grid[c.y] as Array)[c.x] = e
	e["x"] = c.x
	e["y"] = c.y


## Passe 02 (01) : pendant le placement, survoler un ennemi montre sa zone de menace
## (déplacements possibles en orange, cases frappables en rouge — prévisualisation existante).
func _placement_hover(c: Vector2i) -> void:
	if game_manager == null:
		return
	if not _valid(c):
		_threat_of = {}
		return
	var who: Dictionary = game_manager.entity_at(c)
	_threat_of = who if not who.is_empty() and String(who.get("team", "")) == "enemy" else {}


func _refresh_placement() -> void:
	for row: Array in cell_nodes:
		for c: Cell in row:
			c.start_mark = _starts.has(c.grid_position)
			c.queue_redraw()
	update_entity_display()
	refresh_highlights()
	game_manager.state_changed.emit()      # HUD (timeline) : l'équipe réellement présente


func _reroll() -> void:
	if not _placing:
		return
	_roll_starts()
	_sel = game_manager.players[0]
	_refresh_placement()


func placement_ready() -> void:
	if not _placing:
		return
	_end_placement()
	game_manager._refresh_grid()
	game_manager.start_battle()


## Repli : abandon du placement (redémarrage du combat, changement de scène…).
func cancel_placement() -> void:
	if not _placing:
		return
	_end_placement()


func _end_placement() -> void:
	_placing = false
	_sel = {}
	_starts.clear()
	_threat_of = {}
	if game_manager != null:
		game_manager.placement_phase = false
	for row: Array in cell_nodes:
		for c: Cell in row:
			c.start_mark = false
			c.queue_redraw()
	if _place_ui != null:
		_place_ui.queue_free()
		_place_ui = null


func _build_place_ui() -> void:
	_place_ui = CanvasLayer.new()
	_place_ui.layer = 30
	add_child(_place_ui)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_top = -230.0
	box.offset_bottom = -30.0
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.add_theme_constant_override("separation", 10)
	_place_ui.add_child(box)
	var lbl := Label.new()
	lbl.text = "Placement : touchez un héros, puis une case verte pour l'y déplacer."
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 8)
	box.add_child(lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var again := Button.new()
	again.text = "🎲 Relancer"
	again.custom_minimum_size = Vector2(240, 84)
	again.add_theme_font_size_override("font_size", 28)
	again.pressed.connect(_reroll)
	row.add_child(again)
	var go := Button.new()
	go.text = "⚔ Prêt !"
	go.custom_minimum_size = Vector2(260, 84)
	go.add_theme_font_size_override("font_size", 30)
	go.pressed.connect(placement_ready)
	row.add_child(go)


func _make_glow_texture() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	_glow_tex = GradientTexture2D.new()
	_glow_tex.gradient = g
	_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_glow_tex.fill_from = Vector2(0.5, 0.5)
	_glow_tex.fill_to = Vector2(0.5, 0.0)
	_glow_tex.width = 64
	_glow_tex.height = 64


func _build_layers() -> void:
	for c: Node in get_children():
		c.queue_free()
	# Décor d'arrière-plan : rebord surélevé, prolongement de falaise, brume (derrière les cases)
	_scenery = SceneryBake.new()
	_scenery.name = "Scenery"
	add_child(_scenery)
	# V49 : gouffres des cases hors plateau (sous les cases, dont les faces forment les parois)
	if BAKE_BOARD:
		_pit_bake = CanvasBake.new()
		_pit_bake.name = "PitBake"
		add_child(_pit_bake)
	_void_layer = Node2D.new()
	_void_layer.name = "VoidPits"
	add_child(_void_layer)
	_cells_layer = Node2D.new()
	_cells_layer.name = "Cells"
	add_child(_cells_layer)
	if BAKE_BOARD:
		_board_bake = CanvasBake.new()
		_board_bake.name = "BoardBake"
		_cells_layer.add_child(_board_bake)
	# Lèvre de l'île et lianes devant les falaises (devant les cases, derrière les unités)
	_scenery_over = SceneryOver.new()
	_scenery_over.name = "SceneryOver"
	add_child(_scenery_over)
	_forest_ambience = preload("res://scripts/ForestAmbience.gd").new()
	_forest_ambience.name = "ForestAmbience"
	_forest_ambience.z_index = 0
	_forest_ambience.configure(game_manager.grid_size, TILE_W, TILE_H, game_manager.fight_biome == "Forêt")
	add_child(_forest_ambience)
	# V73 : traces d'impact au sol (sous les personnages)
	_ground_fx = Node2D.new()
	_ground_fx.name = "GroundFX"
	add_child(_ground_fx)
	# V491 : décor réactif (éclaboussures, herbes pliées, cendres, givre) — sous les personnages.
	_reactions = CellReactions.new()
	_reactions.name = "Reactions"
	add_child(_reactions)
	# V63 : barrières tendues entre mécanismes couplés
	var bars := BarrierFx.new()
	bars.name = "Barriers"
	bars.grid_mgr = self
	add_child(bars)
	_entity_layer = Node2D.new()
	_entity_layer.name = "Entities"
	_entity_layer.y_sort_enabled = true
	add_child(_entity_layer)
	_scenery_amb = SceneryAmbient.new()
	_scenery_amb.name = "SceneryAmbient"
	_scenery_amb.z_index = 150
	add_child(_scenery_amb)
	_fx_layer = Node2D.new()
	_fx_layer.name = "FX"
	_fx_layer.z_index = 200
	add_child(_fx_layer)
	vfx = SpellVfx2D.new()
	vfx.name = "SpellVfx"
	vfx.host = self
	# Les sprites des sorts passent devant les entités et le décor, mais sous les nombres de combat.
	vfx.z_index = _fx_layer.z_index - 1
	add_child(vfx)
	# V61 : décor de contour un cran plus sombre → le plateau jouable ressort.
	if _scenery != null:
		_scenery.modulate = Color(0.80, 0.82, 0.86)
	_configure_scenery(game_manager.fight_biome)


## (Re)génère le décor de contour pour un biome : graine = combat en cours (décor stable par combat).
func _configure_scenery(biome: String) -> void:
	var fight_no: int = 1
	if game_manager != null and not game_manager.active_save.is_empty():
		fight_no = ProgressionManager.selected_fight_number(game_manager.active_save)
	var sd: int = fight_no * 37 + biome.hash() % 997
	var n: int = game_manager.grid_size
	if _scenery != null:
		_scenery.configure(n, biome, sd)
	if _scenery_over != null:
		_scenery_over.configure(n, biome, sd)
	if _scenery_amb != null:
		_scenery_amb.configure(n, biome, sd)
		_scenery_amb.visible = biome != "Forêt" or true


## Applique le biome courant aux cases existantes (palette/touffes/fleurs).
func apply_biome(biome: String) -> void:
	# V477 : le terrain jouable suit la génération du plateau (init_grid), même sans changement de biome.
	refresh_terrain()
	if biome == _biome:
		return
	_biome = biome
	_configure_scenery(biome)
	if _forest_ambience != null:
		_forest_ambience.set_forest_active(biome == "Forêt")
	for y: int in range(cell_nodes.size()):
		for x: int in range(cell_nodes[y].size()):
			var c: Cell = cell_nodes[y][x]
			c.biome = biome
			c.setup(c.grid_position)
	_obstacle_sig = -1
	_request_board_bake()

func _build_cells() -> void:
	cell_nodes = []
	var n: int = game_manager.grid_size
	# Les cases sont ajoutées dans l'ordre x+y pour un recouvrement correct des falaises
	for y: int in range(n):
		var row: Array = []
		for x: int in range(n):
			var cell := Cell.new()
			cell.biome = game_manager.fight_biome
			cell.setup(Vector2i(x, y))
			cell.terrain_kind = String(game_manager.terrain.get(Vector2i(x, y), ""))
			cell.terrain_neighbors = [
				String(game_manager.terrain.get(Vector2i(x, y - 1), "")),
				String(game_manager.terrain.get(Vector2i(x + 1, y), "")),
				String(game_manager.terrain.get(Vector2i(x, y + 1), "")),
				String(game_manager.terrain.get(Vector2i(x - 1, y), ""))]
			cell.position = grid_to_screen(x, y)
			cell.edge_left = (y == n - 1)
			cell.edge_right = (x == n - 1)
			_cells_layer.add_child(cell)
			row.append(cell)
		cell_nodes.append(row)
	_request_board_bake()


## V360 : (re)fige le sol des cases. Regroupé en fin d'image : biome, gouffres et construction peuvent se suivre.
func _request_board_bake() -> void:
	if _board_bake == null:
		return
	# Tout de suite : la texture périmée est cachée et les cases se dessinent elles-mêmes (pas d'image avec l'ancien sol).
	_board_bake.release()
	for row: Array in cell_nodes:
		for c: Cell in row:
			if c.baked:
				c.baked = false
				c.queue_redraw()
	if _board_bake_pending:
		return
	_board_bake_pending = true
	_rebake_board.call_deferred()


func _rebake_board() -> void:
	_board_bake_pending = false
	if _board_bake == null or not is_instance_valid(_board_bake) or cell_nodes.is_empty() or not _board_bake.is_inside_tree():
		return
	var n: int = cell_nodes.size()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for row: Array in cell_nodes:
		for c: Cell in row:
			lo = lo.min(c.position)
			hi = hi.max(c.position)
	# Marge : demi-losange (64×32), falaises (68) + lèvre, décor de paroi des gouffres, contour (2 px).
	var area := Rect2(lo - Vector2(Cell.HW + 6.0, Cell.HH + 6.0), (hi - lo) + Vector2(Cell.HW * 2.0 + 12.0, Cell.HH * 2.0 + Cell.DEPTH + 18.0))
	var ok: bool = await _board_bake.bake(area, _board_bake_scale(), _paint_board)
	if not ok or cell_nodes.size() != n:
		return
	for row: Array in cell_nodes:
		for c: Cell in row:
			if is_instance_valid(c):
				c.baked = true
				c.queue_redraw()


## Texels par unité de scène : zoom de la caméra × échelle d'affichage (étirement de la fenêtre).
func _board_bake_scale() -> float:
	var vp: Viewport = get_viewport()
	if vp == null:
		return BOARD_BAKE_MIN
	var z: float = vp.get_final_transform().get_scale().x
	var cam: Camera2D = vp.get_camera_2d()
	if cam != null:
		z *= cam.zoom.x
	return clampf(z, BOARD_BAKE_MIN, BOARD_BAKE_MAX)


## Dessine, dans l'ordre d'empilement des cases, la partie statique de chacune (cases de gouffre exclues).
func _paint_board(ci: CanvasItem) -> void:
	for row: Array in cell_nodes:
		for c: Cell in row:
			if is_instance_valid(c) and c.visible:
				c.paint_static(ci, c.position)


# ═══════════════════════════════════════════════════════════════════════════
#  Projection
# ═══════════════════════════════════════════════════════════════════════════

func grid_to_screen(gx: float, gy: float) -> Vector2:
	return Vector2((gx - gy) * TILE_W * 0.5, (gx + gy) * TILE_H * 0.5)


func screen_to_grid(p: Vector2) -> Vector2i:
	var gx: float = (p.y / (TILE_H * 0.5) + p.x / (TILE_W * 0.5)) * 0.5
	var gy: float = (p.y / (TILE_H * 0.5) - p.x / (TILE_W * 0.5)) * 0.5
	return Vector2i(roundi(gx), roundi(gy))


func grid_center() -> Vector2:
	var c: float = float(game_manager.grid_size - 1) * 0.5
	return grid_to_screen(c, c)


func _valid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < game_manager.grid_size and c.y < game_manager.grid_size


func _cell(c: Vector2i) -> Cell:
	if not _valid(c):
		return null
	return cell_nodes[c.y][c.x]


# ═══════════════════════════════════════════════════════════════════════════
#  Synchronisation avec l'état logique
# ═══════════════════════════════════════════════════════════════════════════

func is_busy() -> bool:
	return _pumping or not _queue.is_empty()


func update_entity_display() -> void:
	if game_manager == null or cell_nodes.is_empty():
		return
	if is_busy():
		_dirty = true
		return
	_sync_now()


func _sync_now() -> void:
	_dirty = false
	_sync_props()
	var alive_uids: Dictionary = {}
	var units: Array = game_manager.all_entities()
	for e: Dictionary in units:
		var uid: int = int(e["uid"])
		alive_uids[uid] = true
		var v: EntityView = _ensure_view(e)
		v.entity = e
		v.position = grid_to_screen(int(e["x"]), int(e["y"]))
		v.set_hp(float(e["current_pv"]))
		if v.uses_modular_renderer():
			v.watch_yaw = CombatFacing.watch(e, units)
	for uid: int in views.keys():
		if not alive_uids.has(uid) and not views[uid].dying:
			views[uid].queue_free()
			views.erase(uid)
	_sync_traps()
	_sync_glyphs()
	refresh_highlights()


func _ensure_view(e: Dictionary) -> EntityView:
	var uid: int = int(e["uid"])
	if views.has(uid) and is_instance_valid(views[uid]):
		return views[uid]
	var v := EntityView.new()
	v.setup(e)
	v.position = grid_to_screen(int(e["x"]), int(e["y"]))
	# Les unités restent lisibles même derrière le feuillage des arbres : la profondeur
	# des décors ne doit pas masquer entièrement un combattant et ne laisser que sa barre de vie.
	v.z_index = 1
	_entity_layer.add_child(v)
	views[uid] = v
	return v


func _view(e: Dictionary) -> EntityView:
	var uid: int = int(e.get("uid", -1))
	if views.has(uid) and is_instance_valid(views[uid]):
		return views[uid]
	return null


func _sync_props() -> void:
	var sig: int = game_manager.obstacles.hash()
	if sig == _obstacle_sig:
		return
	_obstacle_sig = sig
	for p: Node in _prop_nodes:
		if is_instance_valid(p):
			p.queue_free()
	_prop_nodes = []
	_sync_void_pits()
	for c: Vector2i in game_manager.obstacles.keys():
		if String(game_manager.obstacles[c]) == "void":
			continue
		var prop := Prop.new()
		prop.setup(String(game_manager.obstacles[c]), c, game_manager.fight_biome)
		prop.position = grid_to_screen(c.x, c.y) + Vector2(0, 6)
		_entity_layer.add_child(prop)
		_prop_nodes.append(prop)


## V49 : cases hors plateau rendues en gouffres ; les faces des cases voisines deviennent
## les parois (pit_left / pit_right).
func _sync_void_pits() -> void:
	var obs: Dictionary = game_manager.obstacles
	var n: int = cell_nodes.size()
	if _void_layer != null:
		for c: Node in _void_layer.get_children():
			c.queue_free()
	# Cases vides reliées au bord de l'île (replats) vs. intérieures (gouffres)
	var outer: Dictionary = {}
	var stack: Array[Vector2i] = []
	for vc in obs.keys():
		if String(obs[vc]) == "void" and (vc.x == 0 or vc.y == 0 or vc.x == n - 1 or vc.y == n - 1):
			outer[vc] = true
			stack.append(vc)
	while not stack.is_empty():
		var cur: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if not outer.has(nb) and String(obs.get(nb, "")) == "void":
				outer[nb] = true
				stack.append(nb)
	for y: int in range(n):
		for x: int in range(cell_nodes[y].size()):
			var cell: Cell = cell_nodes[y][x]
			var is_void: bool = String(obs.get(Vector2i(x, y), "")) == "void"
			cell.visible = not is_void
			# V394 : un vide relié au bord de l'île n'est plus dessiné (plus de « replat » en demi-hauteur) :
			# la case voisine montre simplement sa falaise ; seuls les gouffres intérieurs gardent leur paroi.
			var below := Vector2i(x, y + 1)
			var right := Vector2i(x + 1, y)
			var void_l: bool = not is_void and String(obs.get(below, "")) == "void"
			var void_r: bool = not is_void and String(obs.get(right, "")) == "void"
			cell.pit_left = void_l and not outer.has(below)
			cell.pit_right = void_r and not outer.has(right)
			cell.edge_left = (y == n - 1) or (void_l and outer.has(below))
			cell.edge_right = (x == n - 1) or (void_r and outer.has(right))
			cell.queue_redraw()
			if is_void and _void_layer != null and not outer.has(Vector2i(x, y)):
				var pit := VoidPit.new()
				pit.position = grid_to_screen(x, y)
				pit.setup(Vector2i(x, y), game_manager.fight_biome, n, outer.has(Vector2i(x, y)))
				_void_layer.add_child(pit)
	# V395 : décor des faces avant (falaise prolongée, touffes, lianes) seulement sous les cases qui existent
	var row_mask: Array = []
	var col_mask: Array = []
	for i: int in range(n):
		row_mask.append(String(obs.get(Vector2i(i, n - 1), "")) != "void")
		col_mask.append(String(obs.get(Vector2i(n - 1, i), "")) != "void")
	if _scenery != null:
		_scenery.set_edge_mask(row_mask, col_mask)
	if _scenery_over != null:
		_scenery_over.set_edge_mask(row_mask, col_mask)
	_request_board_bake()
	_request_pit_bake()


## V360 : même principe pour les gouffres / replats (parois, fond, anneaux) ; la brume reste animée par-dessus.
func _request_pit_bake() -> void:
	if _pit_bake == null or _void_layer == null:
		return
	_pit_bake.release()
	for pit: VoidPit in _pits():
		if pit.baked:
			pit.baked = false
			pit.queue_redraw()
	if _pit_bake_pending:
		return
	_pit_bake_pending = true
	_rebake_pits.call_deferred()


func _pits() -> Array:
	var out: Array = []
	if _void_layer != null:
		for c: Node in _void_layer.get_children():
			if c is VoidPit and not c.is_queued_for_deletion():
				out.append(c)
	return out


func _rebake_pits() -> void:
	_pit_bake_pending = false
	if _pit_bake == null or not is_instance_valid(_pit_bake) or not _pit_bake.is_inside_tree():
		return
	var pits: Array = _pits()
	if pits.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for pit: VoidPit in pits:
		lo = lo.min(pit.position)
		hi = hi.max(pit.position)
	# Marge : demi-losange, parois extérieures (68), replat décalé d'un étage (68 + 32 + 0,6 × 68) et son contour.
	var area := Rect2(lo - Vector2(VoidPit.HW + 6.0, VoidPit.HH + 6.0), (hi - lo) + Vector2(VoidPit.HW * 2.0 + 12.0, VoidPit.HH + VoidPit.DEPTH * 2.0 + VoidPit.HH + 24.0))
	var ok: bool = await _pit_bake.bake(area, _board_bake_scale(), _paint_pits)
	if not ok:
		return
	for pit: VoidPit in _pits():
		pit.baked = true
		pit.queue_redraw()


func _paint_pits(ci: CanvasItem) -> void:
	for pit: VoidPit in _pits():
		pit.paint_static(ci, pit.position)


func _sync_traps() -> void:
	var wanted: Dictionary = {}
	for t: Dictionary in game_manager.traps:
		wanted[t["pos"]] = t
	for c: Vector2i in _trap_nodes.keys():
		if not wanted.has(c):
			_trap_nodes[c].queue_free()
			_trap_nodes.erase(c)
	for c: Vector2i in wanted.keys():
		if not _trap_nodes.has(c):
			_add_trap_node(c)
	_sync_orbs()


## Orbes bonus du plateau (combats d'Aventure) : disque lumineux + libellé.
var _orb_nodes: Dictionary = {}
func _sync_orbs() -> void:
	var want: Dictionary = {}
	for o: Dictionary in game_manager.orbs:
		want[o["pos"] as Vector2i] = o
	for c: Vector2i in _orb_nodes.keys():
		if not want.has(c):
			if is_instance_valid(_orb_nodes[c]):
				(_orb_nodes[c] as Node).queue_free()
			_orb_nodes.erase(c)
	for c2: Vector2i in want.keys():
		if _orb_nodes.has(c2):
			continue
		var kind: String = String((want[c2] as Dictionary).get("kind", "pa"))
		var col: Color = Color(0.35, 0.7, 1.0) if kind == "pa" else Color(0.45, 1.0, 0.5)
		var n := Node2D.new()
		n.position = grid_to_screen(c2.x, c2.y)
		n.z_index = 1
		n.draw.connect(func() -> void:
			n.draw_circle(Vector2(0, -14), 11.0, col)
			n.draw_circle(Vector2(-3, -17), 4.0, Color(1, 1, 1, 0.8))
			n.draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.6), 2.0)
			var f: Font = ThemeDB.fallback_font
			var txt: String = "+2 PA" if kind == "pa" else "SOIN"
			n.draw_string(f, Vector2(-20, -30), txt, HORIZONTAL_ALIGNMENT_CENTER, 40, 12, col.lightened(0.4)))
		_cells_layer.add_child(n)
		_orb_nodes[c2] = n


## Runes des glyphes actifs (une marque par glyphe, retirée à l'expiration).
func _sync_glyphs() -> void:
	var alive: Dictionary = {}
	for g: Dictionary in game_manager.glyphs:
		alive[int(g["id"])] = g
	for id in _glyph_nodes.keys():
		if not alive.has(id):
			if is_instance_valid(_glyph_nodes[id]):
				_glyph_nodes[id].queue_free()
			_glyph_nodes.erase(id)
	for id in alive.keys():
		if not _glyph_nodes.has(id):
			_add_glyph_node(alive[id])


func _add_glyph_node(g: Dictionary) -> void:
	var id: int = int(g["id"])
	if _glyph_nodes.has(id):
		return
	var center: Vector2i = g["center"]
	var m := SpellFx.GlyphMark.new()
	m.position = grid_to_screen(center.x, center.y)
	m.base_col = SpellFx.colors(String(g["element"]))[0]
	m.z_index = 1
	m.col = SpellFx.colors(String(g["element"]))[0]
	for c: Vector2i in g["cells"]:
		m.offsets.append(grid_to_screen(c.x, c.y) - m.position)
	_cells_layer.add_child(m)
	_glyph_nodes[id] = m


func _add_trap_node(c: Vector2i) -> void:
	if _trap_nodes.has(c):
		return
	var n := Node2D.new()
	n.position = grid_to_screen(c.x, c.y)
	n.z_index = 1
	var tex: Texture2D = trap_texture(c)
	n.draw.connect(func() -> void:
		if tex != null:
			# Sprite du piège (mine, ressort, mâchoires), posé au centre de la case
			var sc: float = minf(58.0 / float(tex.get_width()), 46.0 / float(tex.get_height()))
			var sz := Vector2(tex.get_width(), tex.get_height()) * sc
			n.draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, 10.0 - sz.y), sz), false)
			return
		n.draw_circle(Vector2.ZERO, 3.0, Color(0.8, 0.2, 0.2))
		for i: int in range(8):
			var a: float = TAU * float(i) / 8.0
			var p0 := Vector2(cos(a) * 8.0, sin(a) * 4.0)
			var p1 := Vector2(cos(a) * 22.0, sin(a) * 11.0)
			n.draw_line(p0, p1, Color(0.9, 0.25, 0.2, 0.95), 3.0)
		n.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(1, 0.3, 0.2, 0.5), 2.0))
	_cells_layer.add_child(n)
	_trap_nodes[c] = n
	n.queue_redraw()


## Texture du piège posé sur la case `c` (null si aucun sprite : étoile dessinée à la place).
func trap_texture(c: Vector2i) -> Texture2D:
	for t: Dictionary in game_manager.traps:
		if t["pos"] == c:
			var path: String = "res://assets/sprites/summons/%s.png" % String(t.get("sprite", "piege_loup"))
			if ResourceLoader.exists(path):
				return load(path) as Texture2D
	return null


# ═══════════════════════════════════════════════════════════════════════════
#  Surbrillances
# ═══════════════════════════════════════════════════════════════════════════

func _clear_highlights() -> void:
	for row: Array in cell_nodes:
		for c: Cell in row:
			c.in_move_range = false
			c.in_spell_range = false
			c.no_los = false
			c.spell_target_ok = false
			c.aoe_hl = false
			c.ally_target = false
			c.path_hl = false
			c.path_cost = 0
			c.disp = 0
			c.threat = 0
			c.aura_hl = false
			c.rune_hl = false
			c.blast_hl = false
			c.charge_dir = Vector2.ZERO
	for v: EntityView in views.values():
		v.preview_text = ""


## V480 : rune de l'objectif « tenir le centre » (visible en permanence).
func _show_objective_rune() -> void:
	if not ("objective_cell" in game_manager):
		return
	var rc: Vector2i = game_manager.objective_cell
	if rc.x < 0 or rc.y < 0:
		return
	for row: Array in cell_nodes:
		for c: Cell in row:
			if is_instance_valid(c) and c.grid_position == rc:
				c.rune_hl = true


## V484 : zones annoncées (sorts [annonce] et attaques préparées) — un tour pour en sortir.
func _show_dangers() -> void:
	if not ("dangers" in game_manager):
		return
	var marks := ChargeCue.marks(game_manager.dangers)
	for c: Vector2i in marks:
		if c.y < 0 or c.y >= cell_nodes.size():
			continue
		var row: Array = cell_nodes[c.y]
		if c.x < 0 or c.x >= row.size():
			continue
		var cell: Cell = row[c.x]
		if is_instance_valid(cell):
			cell.blast_hl = true
			var step: Vector2i = marks[c]
			cell.charge_dir = grid_to_screen(step.x, step.y).normalized()


## V479 : halo discret autour du chef ennemi — l'aura qui renforce ses troupes proches.
func _show_chief_aura() -> void:
	var chief: Dictionary = {}
	for e: Dictionary in game_manager.enemies:
		if not game_manager.is_alive(e):
			continue
		if chief.is_empty() or int(e.get("max_pv", 0)) > int(chief.get("max_pv", 0)):
			chief = e
	if chief.is_empty():
		return
	var cp: Vector2i = game_manager.pos_of(chief)
	for y: int in range(cell_nodes.size()):
		for x: int in range((cell_nodes[y] as Array).size()):
			if absi(x - cp.x) + absi(y - cp.y) > StatEffects.CHIEF_AURA_RANGE:
				continue
			var c: Cell = cell_nodes[y][x]
			if is_instance_valid(c):
				c.aura_hl = true


## V477 : applique le terrain jouable (eau, hautes herbes) aux cases et refait le sol figé si besoin.
## Appelé au fil des rafraîchissements : le hash évite de re-cuire le plateau à chaque image.
func refresh_terrain() -> void:
	if game_manager == null or cell_nodes.is_empty():
		return
	var sig: int = game_manager.terrain.hash()
	if sig == _terrain_sig:
		return
	_terrain_sig = sig
	for y: int in range(cell_nodes.size()):
		for x: int in range((cell_nodes[y] as Array).size()):
			var c: Cell = cell_nodes[y][x]
			if not is_instance_valid(c):
				continue
			var kind: String = String(game_manager.terrain.get(Vector2i(x, y), ""))
			if c.terrain_kind != kind:
				c.terrain_kind = kind
				c.queue_redraw()
			_cell_neighbors(x, y)
	_request_board_bake()


## V491 : terrains des 4 voisins d'une case, pour que Cell fonde ses bords et rejoigne une même matière.
func _cell_neighbors(x: int, y: int) -> void:
	var c: Cell = cell_nodes[y][x]
	if not is_instance_valid(c):
		return
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var kinds: Array[String] = []
	for d: Vector2i in dirs:
		kinds.append(String(game_manager.terrain.get(Vector2i(x, y) + d, "")))
	if c.terrain_neighbors != kinds:
		c.terrain_neighbors = kinds
		c.queue_redraw()


func refresh_highlights() -> void:
	if game_manager == null or cell_nodes.is_empty():
		return
	refresh_terrain()
	_clear_highlights()
	_show_chief_aura()
	_show_objective_rune()
	_show_dangers()
	for prop: Prop in _prop_nodes:
		if prop.kind == SylveEncounter.BARRELS:
			var show_break := not is_busy() and SylveEncounter.break_preview(game_manager, hover_cell, prop.barrel_cell)
			if show_break != prop.break_hint:
				prop.break_hint = show_break
				prop.queue_redraw()
	if not is_busy() and game_manager.can_player_act():
		var e: Dictionary = game_manager.active_entity
		var spell = game_manager.selected_spell
		if spell == null:
			var reach: Dictionary = game_manager.compute_reach(e)
			for c: Vector2i in reach["cost"].keys():
				if c != game_manager.pos_of(e):
					_cell(c).in_move_range = true
			if _valid(hover_cell) and reach["cost"].has(hover_cell) and hover_cell != game_manager.pos_of(e):
				var path: Array[Vector2i] = game_manager.reach_path(reach, game_manager.pos_of(e), hover_cell)
				for p: Vector2i in path:
					_cell(p).path_hl = true
				_cell(hover_cell).path_cost = path.size()
		else:
			var p: Dictionary = Combat.parse(spell)
			# Déc. 2026 (comme en Aventure) : cases à portée mais sans ligne de vue en gris
			var ep: Vector2i = game_manager.pos_of(e)
			var rr: int = int(spell.get("range", 0))
			if bool(p.get("needs_los", false)) and p["target"] != "self":
				for row2: Array in cell_nodes:
					for cl: Cell in row2:
						var c4: Vector2i = cl.grid_position
						var dd: int = absi(c4.x - ep.x) + absi(c4.y - ep.y)
						if dd <= rr and dd >= int(p.get("min_range", 0)) and dd > 1 and not game_manager.obstacles.has(c4) \
								and Combat.align_ok(ep, c4, String(p.get("cast_shape", ""))):
							cl.no_los = true
			var cells: Array[Vector2i] = game_manager.spell_range_cells(e, spell)
			for c: Vector2i in cells:
				var cn: Cell = _cell(c)
				cn.in_spell_range = true
				if game_manager.validate_cast(e, spell, c, true) == "":
					cn.spell_target_ok = true
					if p["target"] == "ally" or p["target"] == "self" or p["kind"] == "heal" or p["kind"] == "buff":
						cn.ally_target = true
			if cells.has(hover_cell) and game_manager.validate_cast(e, spell, hover_cell) == "":
				for c: Vector2i in game_manager.get_aoe_cells(e, spell, hover_cell):
					_cell(c).aoe_hl = true
					var t: Dictionary = game_manager.entity_at(c)
					if t.is_empty() or not _view(t):
						continue
					if p["kind"] == "attack" and t["team"] != e["team"]:
						_preview_displacement(e, t, p)
						var damage := damage_preview_text(game_manager.estimate_damage_range(e, spell, t), int(t["current_pv"]))
						_view(t).preview_text = with_synergy(game_manager, e, spell, t, damage)
					elif p["kind"] == "attack" and bool(p.get("friendly_fire", false)) and int(t["uid"]) != int(e["uid"]):
						_preview_displacement(e, t, p)
						_view(t).preview_text = "ALLIÉ " + damage_preview_text(game_manager.estimate_damage_range(e, spell, t), int(t["current_pv"]))
					elif p["kind"] == "heal" and t["team"] == e["team"] and int(p["heal"]) > 0:
						_view(t).preview_text = "+%d" % roundi(float(p["heal"]) * (1.0 + float(e.get("intelligence", 0)) / 300.0))
				_preview_beacons(e, spell, hover_cell)
	if not _threat_of.is_empty():
		_paint_threat(_threat_of)
	for row: Array in cell_nodes:
		for c: Cell in row:
			c.hover = (c.grid_position == hover_cell)
			c.refresh()
	for v: EntityView in views.values():
		v.hovered = _valid(hover_cell) and game_manager.pos_of(v.entity) == hover_cell


## Balises du Chasseur : zones répliquées affichées avant de lancer, dégâts comptés par zone (×2, ×3…).
func _preview_beacons(e: Dictionary, spell: Dictionary, cell: Vector2i) -> void:
	var zones: Array = game_manager.beacon_zones(e, spell, cell)
	if zones.is_empty():
		return
	var cover: Dictionary = {}
	for c: Vector2i in game_manager.get_aoe_cells(e, spell, cell):
		var t0: Dictionary = game_manager.entity_at(c)
		if not t0.is_empty():
			cover[int(t0["uid"])] = 1
	for z: Dictionary in zones:
		for c2: Vector2i in z["cells"]:
			var cn: Cell = _cell(c2)
			if cn != null:
				cn.aoe_hl = true
			var t: Dictionary = game_manager.entity_at(c2)
			if not t.is_empty():
				cover[int(t["uid"])] = int(cover.get(int(t["uid"]), 0)) + 1
		var bv: EntityView = _view(game_manager.entity_at(z["from"]))
		if bv != null:
			bv.preview_text = "ÉCHO"
	for uid: int in cover.keys():
		var t2: Dictionary = game_manager.call("_entity_by_uid", uid)
		if t2.is_empty() or String(t2.get("team", "")) == String(e.get("team", "")) or bool(t2.get("beacon", false)):
			continue
		var tv: EntityView = _view(t2)
		if tv == null:
			continue
		var n: int = int(cover[uid])
		var txt: String = damage_preview_text(game_manager.estimate_damage_range(e, spell, t2) * n, int(t2["current_pv"]))
		if n > 1 and txt != "":
			txt += " ×%d" % n
		tv.preview_text = with_synergy(game_manager, e, spell, t2, txt)


## La seconde ligne explique le pourcentage déjà compté, sans toucher aux PV.
static func with_synergy(gm: Node, caster: Dictionary, spell: Dictionary, target: Dictionary, text: String) -> String:
	if text.is_empty() or not GameSettings.synergy_hints:
		return text
	var hint: String = gm.synergy_hint(caster, spell, target)
	return text if hint.is_empty() else text + "\n" + hint


## V152 : texte d'aperçu des dégâts « -min~max » ; « KO » si le minimum tue, « KO ? » si seul le maximum tue.
static func damage_preview_text(r: Vector2i, hp: int) -> String:
	if r.y <= 0:
		return ""
	var t: String = ("-%d" % r.x) if r.x == r.y else ("-%d~%d" % [r.x, r.y])
	if r.x >= hp:
		return t + "  KO"
	if r.y >= hp:
		return t + "  KO ?"
	return t


## V109 : trajet prévu d'une cible poussée / attirée par le sort visé (cases du trajet, arrivée, choc éventuel).
func _preview_displacement(caster: Dictionary, t: Dictionary, p: Dictionary) -> void:
	var n: int = int(p["push"]) if int(p["push"]) > 0 else int(p.get("pull", 0))
	if n <= 0:
		return
	var pull: bool = int(p["push"]) <= 0
	var d: Dictionary = game_manager.preview_displacement(caster, t, n, pull)
	if d.is_empty():
		return
	var path: Array = d["path"]
	for i: int in range(path.size()):
		var cn: Cell = _cell(path[i])
		cn.disp = 1
		cn.disp_pull = pull
	if path.is_empty():
		return
	var last: Cell = _cell(path[path.size() - 1])
	last.disp = 3 if bool(d["collided"]) else 2
	last.disp_pull = pull


# ── Menace d'un ennemi (appui long sur lui ou sur son portrait) ──────────────
var _threat_of: Dictionary = {}
var _press_cell: Vector2i = Vector2i(-1, -1)
var _press_t: float = -1.0
const THREAT_HOLD := 0.45


## Affiche (ou masque avec {}) la zone de menace d'une entité ennemie.
func show_threat(e: Dictionary) -> void:
	_threat_of = e if not e.is_empty() and String(e.get("team", "")) == "enemy" else {}
	refresh_highlights()


## Appui long sur un de ses mécanismes : portée de tir de la tourelle ou rayon d'explosion de la bombe.
func show_mech_range(m: Dictionary) -> void:
	_threat_of = {}
	refresh_highlights()
	var kind: String = String(m.get("mech", ""))
	var r: int = 0
	if kind == "turret":
		r = int(m.get("turret_range", game_manager.TURRET_RANGE))
	elif kind == "bomb":
		r = int(m.get("bomb_radius", game_manager.BOMB_RADIUS))
	if r <= 0:
		return
	var center: Vector2i = game_manager.pos_of(m)
	for c: Vector2i in Combat.zone_cells(center, r, "diamond", game_manager.grid_size):
		if c != center:
			_cell(c).threat = 2
			_cell(c).refresh()


## Orange : cases où l'ennemi peut se rendre ce tour-ci ; rouge : cases qu'il peut frapper en plus.
func _paint_threat(e: Dictionary) -> void:
	if not game_manager.is_alive(e):
		_threat_of = {}
		return
	var reach: Dictionary = game_manager.compute_reach(e, int(e.get("max_pm", e.get("current_pm", 3))))
	var hit: Dictionary = {}
	for spell: Dictionary in e.get("spells", []):
		var p: Dictionary = Combat.parse(spell)
		if String(p["kind"]) != "attack":
			continue
		var r: int = int(spell.get("range", 1))
		var rmin: int = int(p.get("min_range", 1))
		for from: Vector2i in reach["cost"].keys():
			for dy: int in range(-r, r + 1):
				for dx: int in range(-r, r + 1):
					var d: int = absi(dx) + absi(dy)
					if d < rmin or d > r:
						continue
					var c := Vector2i(from.x + dx, from.y + dy)
					if Combat.align_ok(from, c, String(p.get("cast_shape", ""))) and _valid(c):
						hit[c] = true
	for c: Vector2i in reach["cost"].keys():
		_cell(c).threat = 1
	for c: Vector2i in hit.keys():
		if _cell(c).threat == 0:
			_cell(c).threat = 2


func _set_hover(c: Vector2i) -> void:
	if not _valid(c):
		c = Vector2i(-1, -1)
	if c == hover_cell:
		return
	hover_cell = c
	hover_changed.emit(c)
	if _placing:
		_placement_hover(c)
	refresh_highlights()


# ═══════════════════════════════════════════════════════════════════════════
#  Entrées
# ═══════════════════════════════════════════════════════════════════════════

## Transmet un appui court sur la timeline comme un clic sur la cellule
## correspondante : le ciblage du sort actif reste identique à celui du plateau.
func select_entity_from_timeline(cell: Vector2i) -> void:
	if game_manager == null or not _valid(cell):
		return
	# Reproduit la règle du plateau : sur mobile, le premier tap prévisualise
	# et le second tap sur la même cellule confirme la cible.
	if _confirm_tap and cell != hover_cell:
		_set_hover(cell)
		return
	_set_hover(cell)
	cell_clicked.emit(cell.x, cell.y)


func _unhandled_input(event: InputEvent) -> void:
	if game_manager == null or cell_nodes.is_empty():
		return
	if event is InputEventMouseButton and not event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_press_t = -1.0
		if not _threat_of.is_empty():
			show_threat({})
		return
	if event is InputEventMouseMotion:
		_set_hover(screen_to_grid(to_local(get_global_mouse_position())))
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if game_manager.selected_spell != null and game_manager.can_player_act():
				game_manager.selected_spell = null
				game_manager.spell_selected.emit(null)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var c: Vector2i = screen_to_grid(to_local(get_global_mouse_position()))
		# Passe 02 (01) : pendant le placement, le clic pose le héros sélectionné (2 taps sur mobile).
		if _placing:
			if not _valid(c):
				return
			if _confirm_tap and c != hover_cell:
				_set_hover(c)     # 1er tap : prévisualisation, 2e tap : confirmation
				return
			_set_hover(c)
			_placement_click(c)
			return
		# Début d'un éventuel appui long sur un ennemi
		_press_cell = c
		_press_t = 0.0
		if not _valid(c):
			return
		if _confirm_tap and c != hover_cell:
			_set_hover(c)     # 1er tap : prévisualisation, 2e tap : confirmation
			return
		_set_hover(c)
		cell_clicked.emit(c.x, c.y)


# ═══════════════════════════════════════════════════════════════════════════
#  File d'événements animés
# ═══════════════════════════════════════════════════════════════════════════

func _celebrate_heroes(won: bool) -> void:
	if won:
		# La victoire peut être signalée pendant la dernière frappe.
		_on_fx("victory", {})


func _play_victory() -> void:
	var played := false
	for v: EntityView in views.values():
		if not is_instance_valid(v) or not (v.uses_combat_sheet() or v.uses_modular_renderer()):
			continue
		if v.entity.get("team") == "player" and game_manager.is_alive(v.entity):
			v.play_pose("victory", 0.6)
			played = true
	if played:
		await _wait(0.60)


func _on_fx(kind: String, data: Dictionary) -> void:
	if kind == "error":
		Sfx.play("error")
		return
	if kind == "click":
		Sfx.play("click")
		return
	if kind == "banner":
		return
	_queue.append([kind, data])
	if not _pumping:
		_pump()


var _trace_combat: bool = OS.is_debug_build() and "--trace-combat" in OS.get_cmdline_user_args()
var _trace_event: int = 0


func _trace_step(step: String, detail: String = "") -> void:
	if _trace_combat:
		print("COMBAT_TRACE ", JSON.stringify([Time.get_ticks_usec(), Engine.get_process_frames(), "2D", get_instance_id(), _trace_event, step, detail]))


func _pump() -> void:
	_pumping = true
	var gen: int = _gen
	while not _queue.is_empty():
		var ev: Array = _queue.pop_front()
		if _trace_combat:
			_trace_event += 1
			_trace_step("begin", String(ev[0]))
		await _play(String(ev[0]), ev[1])
		if not is_inside_tree() or gen != _gen:
			return
		_trace_step("end")
	_pumping = false
	_sync_now()
	game_manager.state_changed.emit()


func _wait(sec: float) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(sec).timeout


func _play(kind: String, d: Dictionary) -> void:
	match kind:
		"victory":
			await _play_victory()
		"turn":
			Sfx.play("turn")
			_update_outlines()
			await _wait(0.25)
		"move":
			await _play_move(d)
		"teleport":
			await _play_teleport(d)
		"push":
			await _play_push(d)
		"cast":
			await _play_cast(d)
		"damage":
			await _play_damage(d)
		"heal":
			await _play_heal(d)
		"status":
			_play_status(d)
			await _wait(0.1)
		"death":
			await _play_death(d)
		"summon":
			await _play_summon(d)
		"trap_set":
			_add_trap_node(d["cell"])
			Sfx.play("trap", -4.0)
			await _wait(0.15)
		"beacon":
			await _play_beacon(d)
		"glyph_set":
			var gg: Dictionary = d["glyph"]
			_add_glyph_node(gg)
			var gcol: Color = SpellFx.colors(String(gg["element"]))[0]
			var gcen: Vector2i = gg["center"]
			_ring(grid_to_screen(gcen.x, gcen.y), gcol, 12.0, 90.0, 0.7, 6.0)
			_burst(grid_to_screen(gcen.x, gcen.y), gcol, 22, 160.0, 0.6, 4.0)
			Sfx.play("trap", -3.0)
			await _wait(0.25)
		"glyph_end":
			var ge: Dictionary = d["glyph"]
			var gid: int = int(ge["id"])
			if _glyph_nodes.has(gid):
				if is_instance_valid(_glyph_nodes[gid]):
					_glyph_nodes[gid].queue_free()
				_glyph_nodes.erase(gid)
		"trap_trigger":
			var c: Vector2i = d["cell"]
			_burst(grid_to_screen(c.x, c.y), Color(1.0, 0.4, 0.2), 26, 220.0, 0.5, 5.0)
			if _trap_nodes.has(c):
				_trap_nodes[c].queue_free()
				_trap_nodes.erase(c)
			Sfx.play("hit")
			_shake(6.0)
			await _wait(0.2)
		"boss_phase":
			var phase := int(d.get("phase",0))
			var guardian: Dictionary = d.get("entity",{})
			if phase >= 2 and not guardian.is_empty():
				var hue := Color("63ffca") if phase == 2 else Color("ffd963")
				var text := "II · Colère de la forêt" if phase == 2 else "III · Dernier souffle"
				_play_status({"target":guardian,"text":text,"color":hue})
				var pos: Vector2i = game_manager.pos_of(guardian)
				_ring(grid_to_screen(pos.x,pos.y),hue,18.0,98.0,0.62,5.0)
				Sfx.play("tharok",-2)
				await _wait(0.36)
		"timer_expired":
			# V42 : anneau doré sur le personnage dont le timer de tour expire
			var te: Dictionary = d.get("entity", {})
			if not te.is_empty():
				var tp2: Vector2i = game_manager.pos_of(te)
				_ring(grid_to_screen(tp2.x, tp2.y), Color(1.0, 0.82, 0.25), 10.0, 64.0, 0.55, 7.0)
				_burst(grid_to_screen(tp2.x, tp2.y), Color(1.0, 0.85, 0.3), 18, 150.0, 0.45, 4.0)


func _update_outlines() -> void:
	for v: EntityView in views.values():
		v.queue_redraw()


## V156 : durée d'une case de déplacement (s). Ralentie (0,15 → 0,24 ; 0,11 → 0,19 pour les longs trajets) pour
## laisser voir les animations de marche ; un cycle de marche couvre deux cases (EntityView).
const MOVE_STEP := 0.22
const MOVE_STEP_LONG := 0.18


func _play_move(d: Dictionary) -> void:
	var v: EntityView = _view(d["entity"])
	if v == null:
		return
	var pts: Array[Vector2] = []
	for c: Vector2i in d["path"]:
		pts.append(grid_to_screen(c.x, c.y))
	var step: float = MOVE_STEP if pts.size() <= 4 else MOVE_STEP_LONG
	var tw: Tween = v.move_along(pts, step)
	for i: int in range(pts.size()):
		var idx: int = i
		get_tree().create_timer(step * float(idx) + step * 0.8).timeout.connect(func() -> void:
			Sfx.play("step", -6.0)
			_react_step(d["path"][idx], pts[maxi(0, idx - 1)]))
	await tw.finished
	_burst(v.position, Color(0.8, 0.75, 0.6, 0.8), 6, 40.0, 0.35, 3.0, 40.0, Vector2.UP)


## V491 : le pas fait réagir le décor de la case foulée (eau, herbes, cendres, glace).
## [prev] sert seulement à incliner la gerbe dans le sens de la marche.
func _react_step(cell: Vector2i, prev: Vector2) -> void:
	if _reactions == null or not is_instance_valid(_reactions):
		return
	var here: Vector2 = grid_to_screen(cell.x, cell.y)
	var dir: float = 0.0
	if prev != Vector2.INF and not is_equal_approx(here.x, prev.x):
		dir = signf(here.x - prev.x)
	match game_manager.terrain_at(cell):
		"eau":
			_reactions.react("splash", here + Vector2(0, 8), dir)
		"herbe":
			_reactions.react("grass", here + Vector2(0, 12), dir)
		"brule":
			_reactions.react("cinders", here + Vector2(0, 10), dir)
		"glace":
			_reactions.react("frost", here + Vector2(0, 8), dir)


func _play_teleport(d: Dictionary) -> void:
	var v: EntityView = _view(d["entity"])
	if v == null:
		return
	Sfx.play("teleport")
	_burst(v.position, Color(0.7, 0.5, 1.0), 20, 180.0, 0.5, 5.0)
	await v.vanish().finished
	var to: Vector2i = d["to"]
	v.position = grid_to_screen(to.x, to.y)
	_burst(v.position, Color(0.7, 0.5, 1.0), 20, 180.0, 0.5, 5.0)
	await v.appear().finished


func _play_push(d: Dictionary) -> void:
	var v: EntityView = _view(d["entity"])
	if v == null:
		return
	var pts: Array[Vector2] = []
	for c: Vector2i in d["path"]:
		pts.append(grid_to_screen(c.x, c.y))
	if not pts.is_empty():
		await v.slide_to(pts).finished
	if d["collided"]:
		v.hit_react(1.4)
		_burst(v.position + Vector2(0, -30), Color(1.0, 0.8, 0.4), 14, 200.0, 0.4, 5.0)
		_shake(8.0)
		Sfx.play("hit")
		await _wait(0.12)


func _spell_color(d: Dictionary) -> Color:
	match String(d.get("kind", "attack")):
		"heal":
			return Color(0.4, 1.0, 0.5)
		"buff":
			return Color(1.0, 0.9, 0.35)
		"summon", "teleport":
			return Color(0.7, 0.5, 1.0)
		"trap":
			return Color(1.0, 0.45, 0.25)
	return Color(0.45, 0.65, 1.0) if String(d.get("dtype", "phys")) == "mag" else Color(1.0, 0.85, 0.55)


## Écho d'un sort de zone sur une balise : la zone répliquée s'allume, puis les projectiles du sort
## tombent du ciel sur chaque case (Volée de flèches : pluie de flèches).
func _play_beacon(d: Dictionary) -> void:
	var cells: Array = d.get("cells", [])
	var elem: String = SpellFx.element_for(String(d.get("spell", "")), String(d.get("dtype", "phys")), String(d.get("kind", "attack")))
	var cols: Array = SpellFx.colors(elem)
	var from_c: Vector2i = d.get("from", Vector2i(-1, -1))
	if _valid(from_c):
		_ring(grid_to_screen(from_c.x, from_c.y), Color(1.0, 0.8, 0.3), 10.0, 70.0, 0.5, 5.0)
	for c: Vector2i in cells:
		var cn: Cell = _cell(c)
		if cn != null:
			cn.flash = 1.0
			cn.refresh()
	Sfx.play("trap", -6.0)
	await _wait(0.2)
	if not d.has("spell"):
		for c2: Vector2i in cells:
			_burst(grid_to_screen(c2.x, c2.y), Color(1.0, 0.70, 0.20), 10, 130.0, 0.4, 4.0)
		await _wait(0.18)
		return
	var caster: Dictionary = d.get("caster", {})
	var style := IsoSpellVfx.style_for(String(d.get("spell", "")), String(d.get("kind", "attack")),
		String(d.get("dtype", "phys")), true, String(caster.get("classe", "")))
	if vfx != null and IsoSpellVfx.can_play_style(style) and _valid(from_c):
		var target := grid_to_screen(from_c.x, from_c.y)
		var points := _fx_cells(cells, from_c)
		vfx.telegraph(points, cols[0])
		_trace_step("vfx_attempt", style)
		var played := await vfx.play(style, target + Vector2(60.0, -360.0), target, points, cols[0], cols[1], String(d["spell"]))
		if played:
			return
	var phys: bool = String(d.get("dtype", "phys")) == "phys"
	var i: int = 0
	for c3: Vector2i in cells:
		var end: Vector2 = grid_to_screen(c3.x, c3.y) + Vector2(randf_range(-10.0, 10.0), -14.0)
		var start: Vector2 = end + Vector2(60.0, -420.0)
		get_tree().create_timer(0.04 * i).timeout.connect(_rain_drop.bind(start, end, elem, phys, cols[1]))
		i += 1
	Sfx.play("cast", -3.0)
	await _wait(0.45 + 0.04 * i)
	_shake(4.0)


func _rain_drop(start: Vector2, end: Vector2, elem: String, phys: bool, col2: Color) -> void:
	if not is_inside_tree():
		return
	await _projectile_el(start, end, elem, phys)
	_burst(end, col2, 6, 110.0, 0.25, 3.0)


## V506 : cases d'une zone, en coordonnées écran, pour les effets dessinés (SpellVfx2D).
func _fx_cells(cells: Array, target: Variant = null) -> Array:
	var out: Array = []
	for c: Vector2i in IsoSpellVfx.ordered_cells(cells, target):
		out.append(grid_to_screen(c.x, c.y))
	return out


func _play_cast(d: Dictionary) -> void:
	var caster: Dictionary = d["caster"]
	var v: EntityView = _view(caster)
	if _trace_combat:
		_trace_step("cast" if v != null else "missing_caster_view", String(d.get("spell", "")))
	var from: Vector2i = d["from"]
	var to: Vector2i = d["to"]
	var kind: String = String(d["kind"])
	var spell := String(d.get("spell", ""))
	var recipe := IsoSpellVfx.cast_recipe(d)
	var profile: String = recipe.profile
	var ranged: bool = recipe.ranged
	var elem: String = recipe.element
	_cur_element = elem
	var cols: Array = SpellFx.colors(elem)
	var col: Color = cols[0]
	var to_pos: Vector2 = grid_to_screen(to.x, to.y) + Vector2(0, -26)
	var style: String = recipe.style if vfx != null else ""
	var fx_cells := _fx_cells(d["cells"], to)
	if v != null:
		v.face_screen_dx(to_pos.x - v.position.x)
	# Zone d'effet : flash des cases
	for c: Vector2i in d["cells"]:
		var cn: Cell = _cell(c)
		if cn != null:
			cn.flash = 1.0
			cn.refresh()
	var multi: bool = (d["cells"] as Array).size() > 1
	var boss := bool(caster.get("boss", false))
	# Passe 02 (02) : télégraphe généralisé — toute zone d'attaque ennemie (boss compris, même
	# mono-case) et les grosses attaques de zone alliées sont marquées AVANT l'impact.
	if vfx != null and IsoSpellVfx.telegraph_wanted(kind, String(caster.get("team", "")), boss, (d["cells"] as Array).size(), style):
		vfx.telegraph(fx_cells, col)
	# Passe 02 (05) : anticipation mono-cible — la cible visée d'une attaque simple est marquée
	# pendant toute l'animation de cast (les zones ont leur télégraphe ci-dessus).
	elif vfx != null and kind == "attack" and not multi:
		vfx.telegraph([to_pos + Vector2(0, 26)], col)
	if v != null and kind == "attack":
		if boss or style in IsoSpellVfx.BIG_STYLES or d["cells"].size() >= 5:
			_frame_spell(v.position.lerp(to_pos, 0.55), boss)
		if boss:
			_ring(to_pos + Vector2.DOWN * 26.0, Color.ORANGE_RED, 64.0, 24.0, 0.38, 6.0)
			_glow(v.position + Vector2.UP * v.height * 0.55, col, 26.0, 105.0, 0.42)
	if kind == "attack":
		var phys: bool = String(d["dtype"]) == "phys"
		if ranged and v != null:
			var gesture := "cast" if not phys and (v.uses_combat_sheet() or v.uses_modular_renderer()) else "attack"
			if v.uses_modular_renderer() and phys:
				gesture = "ranged"
			if (style == "volley" or (style == "arrow" and multi)) and v.has_volley():
				gesture = "volley"
			var t_hit: float = v.impact_delay(gesture)
			var release := 0.12 + t_hit
			if profile == "levitate":
				SpellFx.float_cast(v, "cast_lift", v.height * SpellFx.LIFT_RATIO, release * 0.84)
			if profile != "" and vfx != null:
				vfx.cast_fx(profile, v, v.height, release)
			else:
				_charge(v, elem, phys)
				if not phys:
					_rise(v.position, col)
			if not phys:
				_rune(v.position, col)
			v.tint_flash(col, 0.24, 0.18 if v.uses_modular_renderer() else 0.35)
			await _wait(0.12)
			v.play_pose(gesture, 0.6, spell)
			_trace_step("sound_request")
			Sfx.play("magic" if not phys else "cast")
			# V154 : avec une animation 3D, le projectile part du bout du bâton à l'image d'impact du geste
			if t_hit > 0.0:
				await _wait(t_hit)
			var start: Vector2 = v.tip_position(v.position + Vector2(0, -50))
			_glow(start, cols[1] if not phys else col, 5.0, 38.0, 0.26)   # V391 : éclat au départ du sort
			if not phys:
				_burst(start, col, 8, 90.0, 0.3, 3.0)
			var played: bool = false
			if style == "lightning" and vfx.can_play_style(style):
				await _projectile_el(start, to_pos, "lightning", false)
			if style != "":
				_trace_step("vfx_attempt", style)
				played = await vfx.play(style, start, to_pos + Vector2(0, 26), fx_cells, col, cols[1],
					String(d.get("spell", "")))
			if not played and multi and recipe.raw_style in ["arrow", "volley"]:
				# Volée / pluie de flèches : tir vers le ciel, puis les flèches retombent sur toute la zone
				_trace_step("projectile")
				await _projectile_el(start, start + Vector2(40.0, -260.0), elem, phys)
				var k: int = 0
				for zc: Vector2i in d["cells"]:
					var zend: Vector2 = grid_to_screen(zc.x, zc.y) + Vector2(randf_range(-10.0, 10.0), -14.0)
					get_tree().create_timer(0.04 * k).timeout.connect(_rain_drop.bind(zend + Vector2(60.0, -420.0), zend, elem, phys, cols[1]))
					k += 1
				await _wait(0.3 + 0.04 * k)
			elif not played:
				_trace_step("projectile")
				await _projectile_el(start, to_pos, elem, phys)
			if profile == "levitate" and is_instance_valid(v):
				SpellFx.float_cast(v, "cast_lift", 0.0, 0.19)
		elif v != null:
			if profile != "" and vfx != null:
				vfx.cast_fx(profile, v, v.height, maxf(0.14, v.impact_delay("attack")))
			elif elem != "physical":
				_charge(v, elem, false)
			_trace_step("sound_request")
			Sfx.play("slash")
			v.lunge(grid_to_screen(to.x, to.y), String(d.get("spell", "")))
			await get_tree().create_timer(maxf(0.1, v.impact_delay("attack"))).timeout
			var melee_played: bool = false
			if style != "":
				var tip: Vector2 = v.tip_position(v.position + Vector2(0, -50))
				_trace_step("vfx_attempt", style)
				melee_played = await vfx.play(style, tip, to_pos + Vector2(0, 26), fx_cells, col,
					cols[1], String(d.get("spell", "")))
			if not melee_played:
				_slash(to_pos, col)
			await get_tree().create_timer(0.08).timeout
		else:
			await _wait(0.1)
		if multi:
			_aoe_ripple(d["cells"], to, col, elem)
	else:
		_trace_step("sound_request")
		Sfx.play("heal" if kind == "heal" else ("buff" if kind == "buff" else "cast"))
		if v != null:
			if profile != "" and vfx != null:
				vfx.cast_fx(profile, v, v.height, maxf(0.12, v.impact_delay("cast")))
			else:
				_charge(v, elem, false)
				_rise(v.position, col)
			_rune(v.position, col)
			_glow(v.position + Vector2(0, -40), col, 10.0, 60.0, 0.4)
			_burst(v.position + Vector2(0, -40), col, 18, 120.0, 0.7, 5.0, 180.0, Vector2.UP, Vector2(0, -60))
			v.cast_pose(String(d.get("spell", "")))
			v.tint_flash(col, 0.35, 0.4)
			# V47 : étincelle de soutien qui rejoint un allié à distance
			if (kind == "heal" or kind == "buff") and from != to and v.position.distance_to(to_pos) > 90.0:
				await _wait(maxf(0.12, v.impact_delay("cast")))
				await _support_wisp(v.tip_position(v.position + Vector2(0, -50)), to_pos, col, cols[1])
			if style != "":
				_trace_step("vfx_attempt", style)
				await vfx.play(style, v.position + Vector2(0, -40), to_pos + Vector2(0, 26), fx_cells,
					col, cols[1], String(d.get("spell", "")))
		if multi:
			_aoe_ripple(d["cells"], to, col, elem)
		await _wait(0.2)


## V47 : nombre d'effets à l'écran borné (lisibilité + perfs mobile).
func _fx_ok(limit: int = 70) -> bool:
	if GfxQuality.low():
		limit = int(float(limit) * 0.6)     # Économie : moins d'effets simultanés
	return _fx_layer != null and _fx_layer.get_child_count() < limit


## Charge d'incantation autour du lanceur (étincelles qui convergent / traits d'élan).
func _charge(v: EntityView, elem: String, phys: bool) -> void:
	if not _fx_ok():
		return
	var cols: Array = SpellFx.colors(elem)
	var c := SpellFx.Charge.new()
	c.col = cols[0]
	c.col2 = cols[1]
	c.physical = phys
	c.position = v.position + Vector2(0, -48)
	_fx_layer.add_child(c)


## V391 : lueur additive (départ du sort, flash d'impact).
func _glow(pos: Vector2, col: Color, r0: float, r1: float, life: float) -> void:
	if not _fx_ok(90):
		return
	var g := SpellFx.Glow.new()
	g.col = col
	g.r0 = r0
	g.r1 = r1
	g.life = life
	g.position = pos
	_fx_layer.add_child(g)


## V391 : étoile de rayons à l'impact.
func _starburst(pos: Vector2, col: Color, length: float, n: int = 10) -> void:
	if not _fx_ok(90):
		return
	var sb := SpellFx.Starburst.new()
	sb.col = col
	sb.length = length
	sb.n = n
	sb.rot = randf() * TAU
	sb.position = pos
	_fx_layer.add_child(sb)


## V391 : colonne de traînées lumineuses sous le lanceur.
func _rise(pos: Vector2, col: Color) -> void:
	if not _fx_ok(90):
		return
	var r := SpellFx.Rise.new()
	r.col = col
	r.n = 6 if GfxQuality.low() else 9
	r.position = pos
	_fx_layer.add_child(r)


## V47 : onde de choc d'une zone d'effet — un anneau par case, retardé selon la distance au centre.
func _aoe_ripple(cells: Array, center: Vector2i, col: Color, elem: String) -> void:
	var shown: int = 0
	for c: Vector2i in cells:
		if shown >= 12 or not _fx_ok(90):
			return
		var dist: float = float(absi(c.x - center.x) + absi(c.y - center.y))
		var pos: Vector2 = grid_to_screen(c.x, c.y)
		var r := SpellFx.Ring.new()
		r.col = col
		r.r0 = 4.0
		r.r1 = 40.0
		r.life = 0.45
		r.thick = 4.0
		r.t = -0.07 * dist
		r.position = pos
		_fx_layer.add_child(r)
		if c != center:
			get_tree().create_timer(0.07 * dist).timeout.connect(func() -> void:
				if is_inside_tree() and _fx_ok(90):
					_burst(pos, col, 6, 80.0, 0.4, 4.0))
		shown += 1
	if elem in SpellFx.IMPACT_SPIKES:
		_spikes(grid_to_screen(center.x, center.y), elem, 1.2)


## V47 : pointes radiales à l'impact (glace, pierre, épines, rayons...).
func _spikes(pos: Vector2, elem: String, scale_: float = 1.0) -> void:
	if not SpellFx.IMPACT_SPIKES.has(elem) or not _fx_ok():
		return
	var info: Array = SpellFx.IMPACT_SPIKES[elem]
	var sp := SpellFx.Spikes.new()
	sp.col = SpellFx.colors(elem)[0]
	sp.n = int(info[0])
	sp.length = float(info[1]) * scale_
	sp.rot = float(info[2])
	sp.position = pos
	_fx_layer.add_child(sp)


## V47 : étincelle de soutien (soin, buff) du lanceur vers un allié, avec traînée.
func _support_wisp(start: Vector2, end: Vector2, col: Color, col2: Color) -> void:
	var m := SpellFx.Missile.new()
	m.kind = "wisp"
	m.col = col
	m.col2 = col2
	m.position = start
	_fx_layer.add_child(m)
	var trail: CPUParticles2D = _make_particles(col, 14, 0.4, 16.0, 0.3)
	trail.emitting = true
	trail.one_shot = false
	trail.explosiveness = 0.0
	m.add_child(trail)
	var tw: Tween = create_tween()
	tw.tween_method(func(f: float) -> void:
		m.position = start.lerp(end, f) + Vector2(0.0, -sin(f * PI) * 46.0),
		0.0, 1.0, clampf(start.distance_to(end) / 800.0, 0.2, 0.45)).set_trans(Tween.TRANS_SINE)
	await tw.finished
	m.queue_free()


## V47 : marque de statut (bouclier, chevrons, étoiles, racines, gouttes...) sur la cible.
func _status_mark(v: EntityView, id: String, col: Color, good: bool) -> void:
	if not _fx_ok(90):
		return
	var m := SpellFx.StatusMark.new()
	m.style = SpellFx.status_style(id, good)
	m.col = col
	m.h = clampf(float(v.height), 60.0, 160.0)
	m.position = v.position
	_fx_layer.add_child(m)


## Projectile propre à l'élément : flèche, éclat de glace, boule de feu, glu de poison,
## orbe d'ombre, feuille, éclair instantané...
func _projectile_el(start: Vector2, end: Vector2, elem: String, phys: bool) -> void:
	var cols: Array = SpellFx.colors(elem)
	var col: Color = cols[0]
	var col2: Color = cols[1]
	if elem == "lightning":
		var bolt := SpellFx.Bolt.new()
		bolt.setup(start, end, col)
		_fx_layer.add_child(bolt)
		_burst(end, col2, 10, 220.0, 0.3, 3.0)
		await _wait(0.14)
		return
	var m := SpellFx.Missile.new()
	m.col = col
	m.col2 = col2
	var arc_h: float = 0.0
	match elem:
		"ice":
			m.kind = "shard"
		"fire":
			m.kind = "flame"
		"poison", "water":
			m.kind = "glob"
			arc_h = 40.0
		"shadow":
			m.kind = "dark"
		"nature":
			m.kind = "leaf"
			arc_h = 24.0
		"physical":
			m.kind = "arrow" if phys else "orb"
		_:
			m.kind = "orb"
	m.position = start
	m.rotation = (end - start).angle() if m.kind in ["arrow", "flame", "leaf"] else 0.0
	_fx_layer.add_child(m)
	var trail: CPUParticles2D = _make_particles(col, 16, 0.4, 20.0, 0.35)
	trail.emitting = true
	trail.one_shot = false
	trail.explosiveness = 0.0
	m.add_child(trail)
	var dist: float = start.distance_to(end)
	var tw: Tween = create_tween()
	tw.tween_method(func(f: float) -> void:
		m.position = start.lerp(end, f) + Vector2(0.0, -sin(f * PI) * arc_h),
		0.0, 1.0, clampf(dist / 900.0, 0.15, 0.42)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	m.queue_free()


func _ring(pos: Vector2, col: Color, r0: float, r1: float, life: float = 0.5, thick: float = 6.0) -> void:
	var r := SpellFx.Ring.new()
	r.col = col
	r.r0 = r0
	r.r1 = r1
	r.life = life
	r.thick = thick
	r.position = pos
	_fx_layer.add_child(r)


func _rune(pos: Vector2, col: Color) -> void:
	var r := SpellFx.Rune.new()
	r.col = col
	r.position = pos + Vector2(0, 4)
	_fx_layer.add_child(r)


func _slash(pos: Vector2, col: Color) -> void:
	var sl := SpellFx.Slash.new()
	sl.col = col
	sl.ang = randf_range(-0.9, -0.3)
	sl.position = pos
	_fx_layer.add_child(sl)


func _pillar(pos: Vector2, col: Color) -> void:
	var p := SpellFx.Pillar.new()
	p.col = col
	p.position = pos
	_fx_layer.add_child(p)


## Impact visuel d'un sort selon son élément.
## V73 : style de trace au sol par élément : [style, couleur, couleur intérieure].
const DECALS := {
	"fire": ["scorch", Color(0.10, 0.06, 0.04), Color(1.0, 0.45, 0.10)], "ice": ["frost", Color(0.85, 0.95, 1.0), Color(0.55, 0.85, 1.0)],
	"water": ["puddle", Color(0.25, 0.55, 0.95), Color(0.65, 0.88, 1.0)], "poison": ["puddle", Color(0.40, 0.75, 0.20), Color(0.62, 0.30, 0.80)],
	"shadow": ["puddle", Color(0.18, 0.06, 0.30), Color(0.45, 0.20, 0.70)], "earth": ["crack", Color.BLACK, Color.BLACK],
	"holy": ["glow", Color(1.0, 0.95, 0.55), Color(1.0, 1.0, 1.0)], "arcane": ["glow", Color(0.62, 0.50, 1.0), Color(0.92, 0.82, 1.0)],
	"nature": ["puddle", Color(0.24, 0.50, 0.18), Color(0.50, 0.85, 0.30)], "lightning": ["scorch", Color(0.12, 0.12, 0.18), Color(0.70, 0.80, 1.0)],
}


func _decal(cell: Vector2i, elem: String) -> void:
	if not DECALS.has(elem) or _ground_fx == null or _ground_fx.get_child_count() > 16:
		return
	var info: Array = DECALS[elem]
	var dc := SpellFx.GroundMark.new()
	dc.style = String(info[0])
	dc.col = info[1]
	dc.col2 = info[2]
	dc.seed_v = cell.x * 31 + cell.y * 7 + _ground_fx.get_child_count()
	dc.position = grid_to_screen(cell.x, cell.y)
	# Passe 02 (05) : quand la trace correspond au terrain jouable posé sur la case (glace / brûlé),
	# elle dure autant que la règle (tout le combat) au lieu de s'effacer en ~1,6 s.
	if game_manager != null:
		var tk: String = game_manager.terrain_at(cell)
		if (tk == "glace" and elem == "ice") or (tk == "brule" and elem == "fire"):
			dc.life = 3600.0
	_ground_fx.add_child(dc)


## V73 : arrêt sur image très bref sur les coups critiques (sensation d'impact).
func _hit_stop(sec: float) -> void:
	if not is_inside_tree() or _hit_stopping:
		return
	_hit_stopping = true
	SlowMo.pulse(0.12, sec)
	await get_tree().create_timer(sec, true, false, true).timeout
	_hit_stopping = false


func _impact(pos: Vector2, elem: String, crit: bool) -> void:
	var cols: Array = SpellFx.colors(elem)
	var col: Color = cols[0]
	var col2: Color = cols[1]
	var n: float = 1.6 if crit else 1.0
	if vfx != null:
		vfx.impact_mark(pos, elem, crit)
	# V391 : flash lumineux + étoile de rayons communs à tous les éléments (plus marqués sur un critique)
	_glow(pos, col2, 8.0, 74.0 if crit else 52.0, 0.3)
	_starburst(pos, col, 96.0 if crit else 66.0, 12 if crit else 8)
	match elem:
		"fire":
			_burst(pos, col, int(22.0 * n), 170.0, 0.6, 5.0, 180.0, Vector2.UP, Vector2(0, -140))
			_burst(pos, col2, int(10.0 * n), 90.0, 0.4, 8.0, 180.0, Vector2.UP, Vector2(0, -80))
		"ice":
			_burst(pos, col, int(18.0 * n), 230.0, 0.55, 4.0, 180.0, Vector2.UP, Vector2(0, 420))
			_burst(pos, col2, 8, 120.0, 0.4, 3.0)
		"lightning":
			var b := SpellFx.Bolt.new()
			b.setup(pos + Vector2(randf_range(-24.0, 24.0), -140.0), pos, col)
			_fx_layer.add_child(b)
			_burst(pos, col2, int(14.0 * n), 260.0, 0.3, 3.0, 180.0, Vector2.UP, Vector2.ZERO)
		"poison":
			_burst(pos, col, int(14.0 * n), 70.0, 0.9, 6.0, 180.0, Vector2.UP, Vector2(0, -90))
			_burst(pos, col2, 6, 40.0, 0.8, 8.0, 180.0, Vector2.UP, Vector2(0, -50))
		"shadow":
			_burst(pos, col, int(20.0 * n), 90.0, 0.8, 9.0, 180.0, Vector2.UP, Vector2(0, -30))
			_burst(pos, col2, 10, 60.0, 0.7, 10.0, 180.0, Vector2.UP, Vector2(0, -20))
		"holy":
			_pillar(pos + Vector2(0, 40), col)
			_burst(pos, col, int(16.0 * n), 110.0, 0.9, 5.0, 180.0, Vector2.UP, Vector2(0, -110))
		"nature":
			_burst(pos, col, int(16.0 * n), 140.0, 0.9, 6.0, 180.0, Vector2.UP, Vector2(0, 140))
			_burst(pos, col2, 6, 100.0, 0.9, 5.0, 180.0, Vector2.UP, Vector2(0, 100))
		"earth":
			_burst(pos, col, int(14.0 * n), 230.0, 0.55, 7.0, 180.0, Vector2.UP, Vector2(0, 650))
			_burst(pos, col2, 8, 160.0, 0.5, 5.0, 180.0, Vector2.UP, Vector2(0, 650))
			_shake(5.0)
		"water":
			_burst(pos, col, int(18.0 * n), 190.0, 0.6, 5.0, 180.0, Vector2.UP, Vector2(0, 320))
			_burst(pos, col2, 8, 100.0, 0.5, 4.0)
		"arcane":
			_burst(pos, col, int(20.0 * n), 170.0, 0.6, 5.0)
			_burst(pos, col2, 8, 100.0, 0.5, 4.0)
		_:
			_slash(pos, col)
			_burst(pos, col2, int(12.0 * n), 200.0, 0.35, 3.0)
	_spikes(pos + Vector2(0, 38), elem, n)
	_ring(pos + Vector2(0, 38), col, 6.0, 52.0 * n, 0.38, 5.0)


func _play_damage(d: Dictionary) -> void:
	var t: Dictionary = d["target"]
	var v: EntityView = _view(t)
	if v == null:
		_trace_step("missing_target_view")
		return
	var amount: int = int(d["amount"])
	var crit: bool = bool(d["crit"])
	var dtype: String = String(d["dtype"])
	v.set_hp(float(d["pv_after"]))
	var src: Vector2 = Vector2.INF
	var att_v: EntityView = _view(d.get("attacker", {})) if not (d.get("attacker", {}) as Dictionary).is_empty() else null
	if att_v != null and att_v != v:
		src = att_v.position
	var elem: String = "poison" if dtype == "dot" else ("earth" if dtype == "fall" else _cur_element)
	# V374 : le nombre prend la couleur de l'élément et grossit avec le poids du coup (part des PV max retirée)
	var w: float = SpellFx.hit_weight(amount, int(t.get("max_pv", 0)))
	# Passe 02 (05) : micro-recul à poids variable (parité ISO) — l'amplitude suit le coup et le critique.
	v.hit_react(SpellFx.hit_strength(w, crit, dtype == "dot"), src)
	var kill: bool = int(d["pv_after"]) <= 0
	var combo: int = v.next_combo()
	var txt: String = "-%d" % amount
	if crit:
		txt += " !"
	if combo > 1:
		txt += "  ×%d" % combo
	_trace_step("damage_text")
	_float_text(v, txt, SpellFx.dmg_color(elem, dtype), roundi(SpellFx.dmg_size(w, crit) * (1.0 if dtype == "dot" else 1.30)), Color(0.45, 0.25, 0.0, 0.98) if crit else Color(0, 0, 0, 0.95))
	if bool(d.get("back", false)):
		_float_text(v, "Dans le dos !", Color(1.0, 0.7, 0.3), 20)
	if dtype == "dot":
		# Pulsation courte au lieu de rejouer l’explosion du sort à chaque tour.
		var tick_pos := v.position + Vector2(0, -44)
		_glow(tick_pos, SpellFx.dmg_color(elem, dtype), 5.0, 30.0, 0.24)
		_burst(tick_pos, SpellFx.colors(elem)[0], 6, 78.0, 0.38, 4.0, 65.0, Vector2.UP, Vector2(0, -75))
		# Passe 02 (05) : compteur lisible des sources actives (« poison ×2 ») au-dessus de la cible.
		var dots: int = Combat.dot_sources(t)
		if dots > 1:
			_float_text(v, "☠ ×%d" % dots, Color(0.85, 0.5, 1.0), 18)
	else:
		_impact(v.position + Vector2(0, -44), elem, crit)
	if kill and SpellFx.is_fighter(t):
		SpellFx.knockout_2d(_fx_layer, v.position + Vector2.UP * v.height * 0.60, elem)
	_decal(game_manager.pos_of(t), elem)
	_react_step(game_manager.pos_of(t), Vector2.INF)
	_ring(v.position, Color(1.0, 0.84, 0.32) if crit else SpellFx.colors(elem)[0], 6.0, 46.0 if crit else 34.0, 0.4, 4.0)   # onde au sol sous la cible
	if dtype != "dot" and src != Vector2.INF and not src.is_equal_approx(v.position):
		_burst(v.position + Vector2.UP * 44.0, SpellFx.colors(elem)[1], 9 if crit else 5,
			225.0, 0.28, 4.0, 27.0, (v.position - src).normalized())
	if crit and dtype != "dot":
		_hit_stop(0.07)
	elif dtype != "dot" and (kill or w >= SpellFx.HEAVY_HIT):
		_hit_stop(0.05)          # V374 : coup lourd ou coup fatal — bref arrêt sur image
	v.tint_flash(SpellFx.colors(elem)[0], 0.28, 0.75 if crit else 0.55)   # V47 : le sprite touché prend la teinte de l'élément
	_trace_step("sound_request")
	Sfx.play("crit" if crit else "hit")
	Sfx.impact(elem)     # Passe 02 (05) : texture sonore de l'impact par élément
	if crit:
		Sfx.buzz(25)
	if dtype != "dot":
		_shake(maxf(7.0 if crit else 2.0, minf(9.0, 2.0 + w * 14.0)))
	# V491 : les cibles d'un même sort de zone s'enchaînent en 60 ms, chacune avec son micro-tremblement ;
	# la salve se lit comme un seul impact qui balaie la zone, sans perdre le détail de chaque cible.
	if _salvo_next(t, d.get("attacker", {})):
		await _wait(0.06)
	else:
		await _wait(0.3 if combo > 1 else 0.2)      # V374 : coups en série (répliques de balises…) espacés pour se lire un à un


## V491 : la cible suivante de la file est-elle frappée par le MÊME sort (zone à plusieurs cibles) ?
func _salvo_next(t: Dictionary, att: Dictionary) -> bool:
	if _queue.is_empty():
		return false
	var nxt: Array = _queue[0]
	if String(nxt[0]) != "damage":
		return false
	var nd: Dictionary = nxt[1]
	var nt: Dictionary = nd.get("target", {})
	if nt.is_empty() or int(nt.get("uid", -1)) == int(t.get("uid", -2)):
		return false
	if att.is_empty():
		return false
	return int((nd.get("attacker", {}) as Dictionary).get("uid", -1)) == int(att.get("uid", -2))


func _play_heal(d: Dictionary) -> void:
	var v: EntityView = _view(d["target"])
	if v == null:
		return
	v.set_hp(float(d["pv_after"]))
	_float_text(v, "+%d" % int(d["amount"]), Color(0.4, 1.0, 0.5), 30)
	_pillar(v.position + Vector2(0, 6), Color(0.55, 1.0, 0.65))
	v.tint_flash(Color(0.5, 1.0, 0.6), 0.45, 0.5)
	_status_mark(v, "regen", Color(0.55, 1.0, 0.65), true)
	_ring(v.position + Vector2(0, 6), Color(0.55, 1.0, 0.65), 8.0, 46.0, 0.5, 5.0)
	_burst(v.position + Vector2(0, -30), Color(0.4, 1.0, 0.55), 16, 80.0, 0.9, 5.0, 40.0, Vector2.UP, Vector2(0, -90))
	await _wait(0.15)


func _play_status(d: Dictionary) -> void:
	var v: EntityView = _view(d["target"])
	if v == null:
		return
	if bool(d.get("evaded", false)):
		v.dodge_react()
	var col: Color = d.get("color", Color.WHITE)
	var good: bool = bool(d.get("good", false))
	_float_text(v, String(d["text"]), col, 22)
	_burst(v.position + Vector2(0, -40), col, 8, 70.0, 0.6, 4.0, 60.0, Vector2.UP, Vector2(0, -60 if good else 40))
	_status_mark(v, String(d.get("id", "")), col, good)
	v.tint_flash(col, 0.4, 0.4)
	v.queue_redraw()


func _play_death(d: Dictionary) -> void:
	var e: Dictionary = d["entity"]
	var v: EntityView = _view(e)
	if v == null:
		return
	Sfx.play("death")
	Sfx.buzz(45 if String(e.get("team", "")) == "enemy" else 90)
	v.set_hp(0.0)
	# V391 : un modèle 3D s'effondre d'abord (chute en arrière) ; le faisceau tombe ensuite sur le corps
	var fall: float = v.start_dead_anim()
	if fall > 0.0:
		await get_tree().create_timer(fall + 0.1).timeout
		if not is_instance_valid(v):
			return
	# V70 : faisceau de lumière qui tombe sur le personnage vaincu et le dissout
	var beam := SpellFx.DeathBeam.new()
	beam.position = v.position + Vector2(0, 6)
	beam.col = Color(0.78, 0.92, 1.0) if String(e.get("team", "")) == "player" else Color(1.0, 0.90, 0.68)
	_fx_layer.add_child(beam)
	var tw_die: Tween = v.die()
	var pos_die: Vector2 = v.position
	get_tree().create_timer(SpellFx.DeathBeam.HIT).timeout.connect(func() -> void:
		_shake(4.0)
		_burst(pos_die + Vector2(0, -50), Color(1.0, 1.0, 0.92, 0.95), 20, 120.0, 0.8, 4.0, 180.0, Vector2.UP, Vector2(0, -160)))
	await tw_die.finished
	views.erase(int(e["uid"]))
	v.queue_free()


func _play_summon(d: Dictionary) -> void:
	var e: Dictionary = d["entity"]
	var v: EntityView = _ensure_view(e)
	v.position = grid_to_screen(int(e["x"]), int(e["y"]))
	v.set_hp(float(e["current_pv"]))
	Sfx.play("cast")
	_rune(v.position, Color(0.8, 0.6, 1.0))
	_pillar(v.position + Vector2(0, 6), Color(0.8, 0.65, 1.0))
	_burst(v.position + Vector2(0, -20), Color(0.8, 0.6, 1.0), 22, 160.0, 0.6, 5.0)
	await v.pop_in().finished


# ═══════════════════════════════════════════════════════════════════════════
#  Effets visuels
# ═══════════════════════════════════════════════════════════════════════════

func _float_text(v: EntityView, text: String, col: Color, size: int, outline: Color = Color(0, 0, 0, 0.95), dx: float = 0.0) -> void:
	v.next_float_offset()
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", col)
	label.add_theme_color_override("font_outline_color", outline)
	label.add_theme_constant_override("outline_size", 10 if size >= 36 else 7)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(240, 0)
	label.size = Vector2(240, 0)
	label.pivot_offset = Vector2(120, 20)
	var lane := SpellFx.float_lane(SpellFx.float_slot(v, label))
	label.position = v.position + Vector2(-120 + dx, -v.height - 80.0) + lane * Vector2(85.0, 94.0)
	label.scale = Vector2(0.4, 0.4)
	_fx_layer.add_child(label)
	var tw: Tween = create_tween()
	tw.tween_property(label, "scale", Vector2(1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2.ONE, 0.08)
	tw.parallel().tween_property(label, "position:y", label.position.y - 50.0, 0.9)
	tw.tween_property(label, "modulate:a", 0.0, 0.3)
	tw.tween_callback(label.queue_free)


func _make_particles(col: Color, amount: int, life: float, speed: float, size: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _glow_tex
	p.amount = clampi(roundi(amount * GfxQuality.density()), 1, 64)
	p.lifetime = life
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.04
	p.scale_amount_max = size * 0.09
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col.r, col.g, col.b, col.a), Color(col.r, col.g, col.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	p.color_ramp = g
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	return p


func _burst(pos: Vector2, col: Color, amount: int = 14, speed: float = 140.0, life: float = 0.5,
		size: float = 4.0, spread: float = 180.0, dir: Vector2 = Vector2.UP, gravity: Vector2 = Vector2(0, 260)) -> void:
	if not _fx_ok(90):
		return
	var p: CPUParticles2D = _make_particles(col, amount, life, speed, size)
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = dir
	p.spread = spread
	p.gravity = gravity
	_fx_layer.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)


func _shake(amp: float) -> void:
	if GfxQuality.spell_camera():
		_shake_amp = maxf(_shake_amp, amp)


func _process(delta: float) -> void:
	if _press_t >= 0.0:
		_press_t += delta / maxf(0.01, Engine.time_scale)
		if _press_t >= THREAT_HOLD:
			_press_t = -1.0
			var t: Dictionary = game_manager.entity_at(_press_cell) if _valid(_press_cell) else {}
			if not t.is_empty() and String(t.get("team", "")) == "enemy":
				show_threat(t)
			elif not t.is_empty() and String(t.get("mech", "")) != "":
				show_mech_range(t)
	if _shake_amp > 0.0:
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null:
			cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_amp
		_shake_amp = maxf(0.0, _shake_amp - delta * 40.0)
		if _shake_amp == 0.0 and cam != null:
			cam.offset = Vector2.ZERO


## V63 — Barrières électriques entre deux mécanismes couplés et alignés (Artificier) :
## arc animé de mécanisme à mécanisme, cases de la barrière illuminées.
class BarrierFx:
	extends Node2D
	var grid_mgr: Node = null
	var _t: float = 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		if grid_mgr == null or grid_mgr.game_manager == null or not grid_mgr.game_manager.has_method("barriers"):
			return
		var gm: Node = grid_mgr.game_manager
		for b: Dictionary in gm.barriers():
			var ally: bool = String(b["team"]) == "player"
			var col: Color = Color(0.45, 0.85, 1.0) if ally else Color(1.0, 0.45, 0.35)
			for c: Vector2i in b["cells"]:
				var p: Vector2 = grid_mgr.grid_to_screen(c.x, c.y)
				var pulse: float = 0.5 + 0.5 * sin(_t * 6.0 + float(c.x + c.y))
				draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 30.0, Color(col.r, col.g, col.b, 0.16 + 0.12 * pulse))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var a: Vector2 = grid_mgr.grid_to_screen(int(b["a"]["x"]), int(b["a"]["y"])) + Vector2(0, -26)
			var z: Vector2 = grid_mgr.grid_to_screen(int(b["b"]["x"]), int(b["b"]["y"])) + Vector2(0, -26)
			for k: int in range(3):
				var pts := PackedVector2Array()
				var n: int = 12
				var nrm: Vector2 = (z - a).orthogonal().normalized()
				for i: int in range(n + 1):
					var f: float = float(i) / float(n)
					var jitter: float = 0.0 if i == 0 or i == n else sin(_t * 23.0 + float(i) * 2.7 + float(k) * 4.1) * 7.0
					pts.append(a.lerp(z, f) + nrm * jitter + Vector2(0, -6.0 * float(k)))
				draw_polyline(pts, Color(col.r, col.g, col.b, 0.35), 7.0, true)
				draw_polyline(pts, Color(1, 1, 1, 0.9), 2.0, true)
			draw_circle(a, 7.0, Color(1, 1, 1, 0.9))
			draw_circle(z, 7.0, Color(1, 1, 1, 0.9))
