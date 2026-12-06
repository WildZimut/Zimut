class_name IsoCombat
extends Node3D
## IsoCombat.gd — Combat « façon Wakfu » : le combat se joue SUR la carte isométrique, à l'endroit de la rencontre.
##
## Mêmes règles, même IA, même HUD et mêmes récompenses que le combat Tactique : GameManager (règles),
## TurnManager (IA) et UIManager (HUD, sorts, timeline, fenêtre de résultat) sont repris tels quels ; seule la
## vue change (IsoGridView à la place de GridManager). La scène s'appelle « Main » à l'exécution, comme la
## scène de combat Tactique : GameManager, UIManager et TurnManager y retrouvent /root/Main/GridManager.
##
## Le plateau est découpé dans la carte autour du point de rencontre (une case = une tuile de sol), en forme
## libre : une tache arrondie et irrégulière (rayon ≈ 6,5 cases) dans un cadre de ISO_N × ISO_N cases, rognée par
## la carte. Arbres, rochers et bâtiments de la carte restent des obstacles (inaccessibles), les vides, le hors-zone
## et le dehors de la tache des cases « void » ; seule la plus grande région d'un seul tenant est jouable.
## Les héros se placent du côté du joueur, les monstres du côté du groupe rencontré.
## En fin de combat, la fenêtre de résultat ramène à la carte (GameSettings.adventure_scene() → vue iso).

## Rencontre à jouer, posée par AdventureIso avant le changement de scène :
## {zone_id, center: Vector3, player: Vector3, mob: Vector3}
static var pending: Dictionary = {}

const MIN_FREE := 40                 # cases libres minimales, sinon plateau dégagé
const ISO_N := 16                    # cadre du plateau (cases) ; la forme jouable est découpée dedans
const SHAPE_R := 6.6                 # rayon moyen de la tache jouable (cases)
const MAX_FREE := 150                # au-delà, la tache rétrécit (combats trop étirés)
const START_GAP := 5.0               # demi-écart (m) entre les deux camps au départ
const SCATTER_FRONT := 1.5           # placement : à au moins 1,5 case du milieu, côté de son camp
const CAM_SIZE := 20.0               # hauteur visible (m) : toute la tache jouable tient à l'écran

var gm: Node = null
var grid_view: IsoGridView = null
var ui: CanvasLayer = null
var turns: Node = null
var camera: Camera3D = null
var zone_id: String = ""
var terrain: Dictionary = {}
var world_root: Node3D = null
var _info: Dictionary = {}
var _layout: Dictionary = {}
static var _rules_shown: bool = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AdvIsoWorld.set_arena_strength(0.0)
	if gm != null:
		gm.grid_size = gm.GRID_SIZE
		gm.dynamic_rules = false
		gm.dangers = []


func _ready() -> void:
	name = "Main"
	gm = GameManager
	_info = pending.duplicate()
	if _info.is_empty() or gm.active_save.is_empty():
		get_tree().change_scene_to_file.call_deferred("res://scenes/Main.tscn")
		return
	zone_id = String(_info["zone_id"])
	terrain = AdventureTerrain.zone_terrain(zone_id)
	gm.grid_size = ISO_N
	AdvIsoWorld.make_environment(self, AdvIsoWorld.background_for(zone_id))
	world_root = AdvIsoWorld.build(zone_id)
	add_child(world_root)

	grid_view = IsoGridView.new()
	grid_view.name = "GridManager"
	var center: Vector3 = _info["center"]      # déjà choisi par AdventureIso (best_center)
	_layout = layout(terrain, center)
	grid_view.origin = _layout["origin"]
	grid_view.apply_biome(String(gm.fight_biome))
	add_child(grid_view)
	# Contraste façon Wakfu : le plateau ressort, le décor autour s'efface.
	show_arena(_layout)
	AdvIsoWorld.set_arena_strength(0.0)
	create_tween().tween_method(AdvIsoWorld.set_arena_strength, 0.0, 1.0, 0.45)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(CAM_SIZE, AdvIsoWorld.zoom_for(zone_id, CAM_SIZE))
	camera.near = 1.0
	camera.far = 200.0
	add_child(camera)
	var look: Vector3 = arena_centroid() + Vector3(0.0, 0.6, 0.0)
	var offset: Vector3 = Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Basis(Vector3.RIGHT, AdvIsoWorld.pitch_for(zone_id)) * Vector3(0.0, 0.0, AdvIsoExplorer.CAM_BACK)
	camera.global_position = look + offset
	camera.look_at(look, Vector3.UP)
	camera.current = true
	grid_view.set_camera(camera)

	ui = CanvasLayer.new()
	ui.set_script(load("res://scripts/UIManager.gd"))
	ui.name = "UIManager"
	add_child(ui)
	turns = Node.new()
	turns.set_script(load("res://scripts/TurnManager.gd"))
	turns.name = "TurnManager"
	add_child(turns)

	grid_view.init(gm)
	Music.play_combat(String(gm.fight_biome))
	ui.init(gm)
	turns.init(gm)
	_start_on_map()
	_connect_signals()


## Centre du plateau : autour du point de rencontre, l'endroit qui laisse le plus de cases jouables
## (une île peinte est encombrée de bâtiments ; à égalité, le plus proche de la rencontre).
static func best_center(t: Dictionary, around: Vector3) -> Vector3:
	var half: float = IsoGridView.STEP
	var best: Vector3 = around
	var best_score: float = -1.0
	for dz: int in range(-4, 5, 2):
		for dx: int in range(-4, 5, 2):
			var c: Vector3 = around + Vector3(float(dx) * half, 0.0, float(dz) * half)
			var lay: Dictionary = layout(t, c)
			var free: int = int(lay["free"])
			var score: float = float(mini(free, 110)) - Vector2(dx, dz).length() * 2.0
			if score > best_score:
				best_score = score
				best = c
	return best


## Plateau de forme libre autour de [center] : {origin, n, obs (case -> tree/rock/void), free (cases jouables)}.
## Les cases sont celles d'IsoGridView (côté STEP, repère origin + (x + ½, z + ½) · STEP).
static func layout(t: Dictionary, center: Vector3) -> Dictionary:
	var n: int = ISO_N
	var half: float = IsoGridView.STEP
	var c0 := Vector2i(roundi(center.x / half), roundi(center.z / half))
	var origin := Vector3(float(c0.x - n / 2) * half, 0.0, float(c0.y - n / 2) * half)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(c0)) + 4242
	var ph1: float = rng.randf() * TAU
	var ph2: float = rng.randf() * TAU
	var a1: float = rng.randf_range(0.10, 0.20)
	var a2: float = rng.randf_range(0.05, 0.12)
	var t_obs: Dictionary = t["obstacles"]
	var radius: float = SHAPE_R
	var obs: Dictionary = {}
	var best: Array = []
	for attempt: int in range(5):
		obs = {}
		var ctr := Vector2(float(n) * 0.5 - 0.5, float(n) * 0.5 - 0.5)
		for y: int in range(n):
			for x: int in range(n):
				var c := Vector2i(x, y)
				var d := Vector2(c) - ctr
				var ang: float = atan2(d.y, d.x)
				var r: float = radius * (1.0 + a1 * sin(3.0 * ang + ph1) + a2 * sin(5.0 * ang + ph2))
				var p: Vector3 = origin + Vector3((float(x) + 0.5) * half, 0.0, (float(y) + 0.5) * half)
				var mc: Vector2i = Adv3DWorld.world_to_cell(p)
				if d.length() > r or not AdvIsoWorld.in_zone(t, mc):
					obs[c] = "void"
				elif not Adv3DWorld.point_walkable(t, p):
					var kind: String = String(t_obs.get(mc, "rock"))
					obs[c] = "rock" if kind.begins_with("rock") or kind in ["ruin", "crystal", "stump", "log"] else "tree"
		best = _largest_region(obs, n)
		if best.size() > MAX_FREE:
			radius -= 0.7
		elif best.size() < MIN_FREE * 2 and radius < float(n) * 0.5:
			radius += 0.9
		else:
			break
	if best.size() < MIN_FREE:
		return {"origin": origin, "n": n, "obs": {}, "free": n * n}
	var keep: Dictionary = {}
	for b: Vector2i in best:
		keep[b] = true
	for y3: int in range(n):
		for x3: int in range(n):
			var c3 := Vector2i(x3, y3)
			if keep.has(c3):
				continue
			# obstacle collé à la région jouable : on le garde (bâtiment, arbre visibles et infranchissables)
			var touches: bool = false
			if obs.has(c3) and String(obs[c3]) != "void":
				for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					touches = touches or keep.has(c3 + d2)
			if not touches:
				obs[c3] = "void"
	return {"origin": origin, "n": n, "obs": obs, "free": best.size()}


static func _largest_region(obs: Dictionary, n: int) -> Array:
	var seen: Dictionary = {}
	var best: Array = []
	for y2: int in range(n):
		for x2: int in range(n):
			var s := Vector2i(x2, y2)
			if obs.has(s) or seen.has(s):
				continue
			var comp: Array = []
			var stack: Array = [s]
			seen[s] = true
			while not stack.is_empty():
				var cur: Vector2i = stack.pop_back()
				comp.append(cur)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = cur + d
					if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or obs.has(nb) or seen.has(nb):
						continue
					seen[nb] = true
					stack.append(nb)
			if comp.size() > best.size():
				best = comp
	return best


## Contraste du plateau : cadre + masque des cases du plateau (jouables et obstacles) pour les shaders.
static func show_arena(lay: Dictionary) -> void:
	var n: int = int(lay["n"])
	var half: float = IsoGridView.STEP
	var o: Vector3 = lay["origin"]
	var img := Image.create(n + 2, n + 2, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	var obs: Dictionary = lay["obs"]
	for y: int in range(n):
		for x: int in range(n):
			if String(obs.get(Vector2i(x, y), "")) != "void":
				img.set_pixel(x + 1, y + 1, Color(1, 1, 1))
	AdvIsoWorld.set_arena(o.x - half, o.z - half, o.x + float(n + 1) * half, o.z + float(n + 1) * half, ImageTexture.create_from_image(img))


## Équivalent de GameManager.reset_game(), avec le plateau tiré de la carte au lieu d'une forme aléatoire.
func _start_on_map() -> void:
	gm._epoch += 1
	gm._stop_turn_timer()
	gm.turn_timer_duration = 0.0
	gm.game_over = false
	gm.victory = false
	gm.selected_spell = null
	gm.selected_entity = null
	gm.current_turn = 0
	gm.current_player_index = 0
	gm.turn_count = 1
	gm.active_entity = {}
	if ui.has_method("hide_game_over_panel"):
		ui.hide_game_over_panel()
	gm.init_grid()
	gm.obstacles = arena_obstacles()
	gm.board_shape = "square"
	gm.init_entities()
	gm.dynamic_rules = true
	gm.dangers = []
	_place_teams()
	gm._refresh_grid()
	gm.start_battle()
	if not _rules_shown:
		_rules_shown = true
		gm.message_requested.emit("Combat sur la carte : quitter le contact d'un ennemi coûte des PM (tacle), frapper de dos fait plus mal, et les zones rouges préparées par les monstres frappent à leur prochain tour.")


func _connect_signals() -> void:
	grid_view.cell_clicked.connect(gm.handle_cell_selected)
	ui.end_turn_requested.connect(gm.next_player)
	ui.restart_requested.connect(func() -> void: get_tree().reload_current_scene())
	ui.spell_selected.connect(gm.handle_spell_selected)
	var refresh: Callable = func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
		grid_view.update_entity_display()
	gm.entity_moved.connect(refresh)
	gm.entity_attacked.connect(refresh)
	gm.spell_casted.connect(refresh)


## Centre (monde) des cases jouables : la caméra vise la tache, pas le cadre.
func arena_centroid() -> Vector3:
	var sum := Vector3.ZERO
	var k: int = 0
	var obs: Dictionary = _layout.get("obs", {})
	var n: int = int(_layout.get("n", ISO_N))
	for y: int in range(n):
		for x: int in range(n):
			if not obs.has(Vector2i(x, y)):
				sum += grid_view.cell_world(Vector2i(x, y))
				k += 1
	return sum / float(k) if k > 0 else grid_view.center_world()


## Obstacles du plateau d'après la carte (voir layout) : bâtiments, arbres, rochers → obstacles ; le reste → « void ».
func arena_obstacles() -> Dictionary:
	if _layout.is_empty():
		_layout = layout(terrain, grid_view.center_world())
	return (_layout["obs"] as Dictionary).duplicate()


## Héros près de la position du joueur sur la carte, monstres près du groupe rencontré.
func _place_teams() -> void:
	var n: int = int(gm.grid_size)
	# chaque camp du côté où il était sur la carte, mais pas à plus de START_GAP mètres du centre du plateau
	var mid: Vector3 = arena_centroid()
	var pw: Vector3 = _info.get("player", mid)
	var mw: Vector3 = _info.get("mob", mid)
	var axis: Vector3 = (mw - pw)
	axis.y = 0.0
	axis = axis.normalized() if axis.length() > 0.1 else Vector3(1, 0, 0)
	var p_side: Vector2i = _nearest_cell(mid - axis * START_GAP)
	var m_side: Vector2i = _nearest_cell(mid + axis * START_GAP)
	if p_side == m_side:
		m_side = Vector2i(n - 1 - p_side.x, n - 1 - p_side.y)
	var taken: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var allies: Array = gm.players.duplicate()
	for s: Dictionary in gm.summons:
		if String(s.get("team", "")) == "player":
			allies.append(s)
	_scatter_group(allies, mid, -axis, taken, rng)
	var foes: Array = gm.enemies.duplicate()
	for s2: Dictionary in gm.summons:
		if String(s2.get("team", "")) == "enemy":
			foes.append(s2)
	_scatter_group(foes, mid, axis, taken, rng)


## Répartit un camp au hasard dans sa moitié du plateau (côté [side] du centre) : pas deux voisins collés, et
## au moins SCATTER_FRONT cases d'écart avec le milieu (l'autre camp est de l'autre côté).
func _scatter_group(list: Array, mid: Vector3, side: Vector3, taken: Dictionary, rng: RandomNumberGenerator) -> void:
	var n: int = int(gm.grid_size)
	var cand: Array[Vector2i] = []
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if gm.obstacles.has(c):
				continue
			var off: Vector3 = grid_view.cell_world(c) - mid
			var along: float = off.x * side.x + off.z * side.z
			if along >= SCATTER_FRONT * IsoGridView.STEP and off.length() <= START_GAP * 2.2:
				cand.append(c)
	if cand.size() < list.size() * 2:
		# plateau étroit : placement groupé d'origine
		_place_group(list, _nearest_cell(mid + side * START_GAP), taken)
		return
	for e: Dictionary in list:
		var p: Vector2i = gm.pos_of(e)
		if gm._in_bounds(p) and gm.grid[p.y][p.x] == e:
			gm.grid[p.y][p.x] = null
	for e2: Dictionary in list:
		var placed: bool = false
		for attempt: int in range(60):
			var c2: Vector2i = cand[rng.randi_range(0, cand.size() - 1)]
			if taken.has(c2) or gm.grid[c2.y][c2.x] != null:
				continue
			var lonely: bool = true
			for q: Vector2i in taken.keys():
				lonely = lonely and maxi(absi(q.x - c2.x), absi(q.y - c2.y)) >= 2
			if not lonely and attempt < 45:
				continue
			taken[c2] = true
			gm.grid[c2.y][c2.x] = e2
			e2["x"] = c2.x
			e2["y"] = c2.y
			# face à l'autre camp
			var to_mid: Vector3 = mid - grid_view.cell_world(c2)
			e2["facing"] = Vector2i(signi(roundi(to_mid.x)), 0) if absf(to_mid.x) >= absf(to_mid.z) else Vector2i(0, signi(roundi(to_mid.z)))
			placed = true
			break
		if not placed:
			_place_group([e2], _nearest_cell(mid + side * START_GAP), taken)


func _place_group(list: Array, around: Vector2i, taken: Dictionary) -> void:
	var n: int = int(gm.grid_size)
	var free: Array[Vector2i] = []
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if not gm.obstacles.has(c):
				free.append(c)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(Vector2(around)) < Vector2(b).distance_squared_to(Vector2(around)))
	# libérer les positions tirées par init_entities
	for e: Dictionary in list:
		var p: Vector2i = gm.pos_of(e)
		if gm._in_bounds(p) and gm.grid[p.y][p.x] == e:
			gm.grid[p.y][p.x] = null
	for e2: Dictionary in list:
		for c2: Vector2i in free:
			if taken.has(c2) or gm.grid[c2.y][c2.x] != null:
				continue
			taken[c2] = true
			gm.grid[c2.y][c2.x] = e2
			e2["x"] = c2.x
			e2["y"] = c2.y
			break


## Case libre la plus proche d'un point du monde.
func _nearest_cell(p: Vector3) -> Vector2i:
	var n: int = int(gm.grid_size)
	var best := Vector2i(n / 2, n / 2)
	var bd: float = 1e9
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if gm.obstacles.has(c):
				continue
			var d: float = grid_view.cell_world(c).distance_squared_to(Vector3(p.x, 0.0, p.z))
			if d < bd:
				bd = d
				best = c
	return best


func _process(_delta: float) -> void:
	if grid_view != null and grid_view.game_manager != null:
		AdvIsoWorld.set_foci(grid_view.focus_points())
