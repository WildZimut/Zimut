class_name IsoGridView
extends Node3D
## IsoGridView.gd — Plateau du combat « sur la carte » (mode Iso, façon Wakfu).
##
## Remplace GridManager (vue 2D du combat Tactique) dans la scène IsoCombat, avec la même interface :
## GameManager (règles), UIManager (HUD, sorts, timeline, résultat) et TurnManager (IA) fonctionnent sans
## modification. La grille 10 × 10 de GameManager est posée sur la carte isométrique (une case de combat =
## une tuile de sol, 1,5 m), les combattants sont les modèles 3D (AdvIsoActor), les cases à portée
## s'allument au sol comme dans Wakfu.
##
## Interface reprise de GridManager : signal cell_clicked(x, y), init(), update_entity_display(),
## refresh_highlights(), is_busy(), apply_biome(), show_start_zones(), show_threat(), grid_center(),
## select_entity_from_timeline(). Les événements fx (move, cast, damage…) sont joués dans l'ordre et
## is_busy() reste vrai pendant ce temps (l'IA et le HUD attendent la fin des animations).

signal cell_clicked(x: int, y: int)
signal hover_changed(pos: Vector2i)

const ChargeCue := preload("res://scripts/ChargeCue.gd")
const CombatSprite := preload("res://scripts/adventure_iso/CombatSprite.gd")
const STEP := 1.5                    # côté d'une case de combat (m) = une tuile de sol
const UNIT_H := 1.85                 # hauteur des héros (m) : proportions plus justes face aux bâtiments
const HERO_SCALE := 1.43              # combat : héros agrandis (retour de Charlie, déc. 2026)
const MOVE_STEP := 0.21              # durée d'un pas d'une case (s)
const GRID_2D := preload("res://scripts/GridManager.gd")   # texte d'aperçu des dégâts (fonction statique)

var game_manager: Node = null
var origin: Vector3 = Vector3.ZERO   # coin du plateau (case 0,0 côté x/z min avant retournement)
var flip_x: bool = false
var flip_z: bool = false
var biome: String = "Forêt"
var hover_cell: Vector2i = Vector2i(-1, -1)
## Non vide quand le plateau est construit (GameManager et UIManager testent cell_nodes.is_empty()).
var cell_nodes: Array = []

var _cells: Dictionary = {}          # Vector2i -> MeshInstance3D
var _mats: Dictionary = {}           # Vector2i -> StandardMaterial3D
var views: Dictionary = {}           # uid -> Node3D (unité)
var _queue: Array = []
var _pumping: bool = false
var _dirty: bool = false
var _gen: int = 0
var _threat_of: Dictionary = {}
var _confirm_tap: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _cam: Camera3D = null
var _pulse_t: float = 0.0

static var _frame_tex: Texture2D = null
static var _ring_tex: Texture2D = null
var vfx: IsoSpellVfx = null          # effets de sorts dessinés (rocher, éclairs, plante…)
## Passe 02 (12) : racine du décor destructible (salle de donjon uniquement, posée par IsoCombat) —
## null partout ailleurs : les sorts de zone n'y cassent rien.
var decor_root: Node3D = null
var _last_elem: Dictionary = {}      # uid du lanceur -> élément de son dernier sort (couleur du flash d'impact)


func init(manager: Node) -> void:
	game_manager = manager
	_confirm_tap = DisplayServer.is_touchscreen_available()
	game_manager.fx.connect(_on_fx)
	if manager.has_signal("game_ended"):
		manager.connect("game_ended", _celebrate_heroes)
	vfx = IsoSpellVfx.new()
	vfx.name = "SpellVfx"
	vfx.view = self
	add_child(vfx)
	game_manager.spell_selected.connect(func(_s: Variant) -> void: refresh_highlights())
	game_manager.turn_changed.connect(func(_t: int) -> void: refresh_highlights())
	game_manager.state_changed.connect(func() -> void: refresh_highlights())
	_build_cells()


func _celebrate_heroes(won: bool) -> void:
	if won:
		# La victoire peut être signalée pendant la dernière frappe.
		_on_fx("victory", {})


func _play_victory() -> void:
	var played := false
	for v: Node3D in views.values():
		if not is_instance_valid(v):
			continue
		var e: Dictionary = v.get_meta("entity", {})
		var body := _body(v)
		if not (body is CombatSprite or (body is AdvIsoActor and body.uses_modular_renderer())):
			continue
		if e.get("team") == "player" and game_manager.is_alive(e):
			if _role(v, "victory") > 0.0:
				played = true
	if played:
		await _wait(0.60)


func _on_camera_setting() -> void:
	if GfxQuality.spell_camera() or not is_instance_valid(_cam):
		return
	var moving := _cam_away or (_cam_tw != null and _cam_tw.is_valid())
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	if moving or (_punch != null and _punch.is_valid()):
		_stop_punch()
		_cam.position = _cam_home_pos
		_cam.size = _cam_home_size
		_cam_away = false
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0


func set_camera(cam: Camera3D) -> void:
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and not settings.is_connected("settings_changed", _on_camera_setting):
		settings.connect("settings_changed", _on_camera_setting)
	_cam = cam
	_cam_home_pos = cam.position
	_cam_home_size = cam.size


# ═══════════════════════════════════════════════════════════════════════
#  Repère : case de combat <-> monde
# ═══════════════════════════════════════════════════════════════════════

func size_n() -> int:
	return int(game_manager.grid_size) if game_manager != null else 10


func cell_world(c: Vector2i) -> Vector3:
	var n: int = size_n()
	var gx: int = n - 1 - c.x if flip_x else c.x
	var gz: int = n - 1 - c.y if flip_z else c.y
	return origin + Vector3((float(gx) + 0.5) * STEP, 0.0, (float(gz) + 0.5) * STEP)


func world_cell(p: Vector3) -> Vector2i:
	var n: int = size_n()
	var gx: int = floori((p.x - origin.x) / STEP)
	var gz: int = floori((p.z - origin.z) / STEP)
	var c := Vector2i(n - 1 - gx if flip_x else gx, n - 1 - gz if flip_z else gz)
	return c if _valid(c) else Vector2i(-1, -1)


func grid_center() -> Vector2:
	var w: Vector3 = origin + Vector3(float(size_n()) * STEP * 0.5, 0.0, float(size_n()) * STEP * 0.5)
	return Vector2(w.x, w.z)


func center_world() -> Vector3:
	var g: Vector2 = grid_center()
	return Vector3(g.x, 0.0, g.y)


func _valid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size_n() and c.y < size_n()


# ═══════════════════════════════════════════════════════════════════════
#  Cases au sol
# ═══════════════════════════════════════════════════════════════════════

func _build_cells() -> void:
	for c: Node in _cells.values():
		c.queue_free()
	_cells.clear()
	for sl: Node in _slabs.values():
		sl.queue_free()
	_slabs.clear()
	_mats.clear()
	cell_nodes = []
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 0.94, STEP * 0.94)
	for y: int in range(size_n()):
		var row: Array = []
		for x: int in range(size_n()):
			var c := Vector2i(x, y)
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _frame_texture()
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.render_priority = 1
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = cell_world(c) + Vector3(0.0, 0.03, 0.0)
			add_child(mi)
			_cells[c] = mi
			_mats[c] = mat
			row.append(mi)
		cell_nodes.append(row)


# ── Obstacles du plateau : le décor posé dans l'aire de combat est retiré (plateau dégagé) ; ses cases
#    deviennent des dalles de pierre surélevées, bien lisibles comme bloquées. ──

var _slabs: Dictionary = {}
static var _slab_mesh: Mesh = null
const SLAB_H := 0.42


static func _slab_mesh_get() -> Mesh:
	if _slab_mesh != null:
		return _slab_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = STEP * 0.46
	var wt: float = STEP * 0.40        # dessus légèrement rétréci : bloc biseauté
	var h: float = SLAB_H
	var top := Color(0.62, 0.58, 0.52)
	var side_l := Color(0.44, 0.40, 0.36)
	var side_d := Color(0.32, 0.29, 0.27)
	var t: Array = [Vector3(-wt, h, -wt), Vector3(wt, h, -wt), Vector3(wt, h, wt), Vector3(-wt, h, wt)]
	var b: Array = [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	var quads: Array = [[t[0], t[1], t[2], t[3], top]]
	for i: int in range(4):
		var j: int = (i + 1) % 4
		quads.append([b[i], b[j], t[j], t[i], side_l if i % 2 == 0 else side_d])
	for q: Array in quads:
		st.set_color(q[4])
		for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			st.add_vertex(v)
	_slab_mesh = st.commit()
	return _slab_mesh


func _slab(c: Vector2i, on: bool, kind: String = "rock") -> void:
	if not on:
		if _slabs.has(c):
			(_slabs[c] as Node3D).visible = false
		return
	if _slabs.has(c) and _slabs[c].has_node("BreakHint") != (kind == SylveEncounter.BARRELS):
		_slabs[c].queue_free()
		_slabs.erase(c)
	if kind == SylveEncounter.BARRELS:
		if not _slabs.has(c):
			var barrels := Sprite3D.new()
			barrels.texture = load(SylveEncounter.BARREL_TEXTURE)
			barrels.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			barrels.shaded = false
			barrels.pixel_size = 1.33 / float(barrels.texture.get_width())
			barrels.position = cell_world(c) + Vector3.UP * 0.55
			add_child(barrels)
			_slabs[c] = barrels
			var hint := Label3D.new()
			hint.name = "BreakHint"
			hint.text = "Briser"
			hint.font_size = 34
			hint.outline_size = 8
			hint.modulate = Color("#ffda67")
			hint.no_depth_test = true
			hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			hint.pixel_size = 0.011
			hint.position.y = 0.90
			barrels.add_child(hint)
		var obj: Node3D = _slabs[c]
		obj.visible = true
		obj.get_node("BreakHint").visible = not is_busy() and SylveEncounter.break_preview(game_manager, hover_cell, c)
		return
	if AdvIsoWorld.DA:
		_prop(c, kind)
		return
	if not _slabs.has(c):
		var mi := MeshInstance3D.new()
		mi.mesh = _slab_mesh_get()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# ancien arbre / bâtiment : pierre moussue ; ancien rocher : pierre nue
		m.albedo_color = Color(0.86, 1.0, 0.78) if kind == "tree" else Color(1, 1, 1)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = cell_world(c) + Vector3(0.0, 0.01, 0.0)
		# petite variation : les dalles ne forment pas un mur uniforme
		var hv: float = 0.75 + float(absi(hash(c)) % 50) / 100.0
		mi.scale = Vector3(1.0, hv, 1.0)
		add_child(mi)
		_slabs[c] = mi
	(_slabs[c] as Node3D).visible = true


## DA V571 : la case bloquée garde un vrai objet du décor de la Nation (souche, rocher, caisses…)
## au lieu d'une dalle grise ; même encombrement, mêmes règles.
const DA_PROPS := {"tree": ["souche", "souche_champignons", "buisson", "buisson_2", "fougeres"],
	"rock": ["rocher", "rocher_2", "rocher_mousse", "eboulis", "acc_caisses", "acc_tonneaux"]}
const DA_PROP_H := {"souche": 0.95, "souche_champignons": 1.0, "buisson": 1.15, "buisson_2": 1.1, "fougeres": 0.9,
	"rocher": 1.0, "rocher_2": 0.9, "rocher_mousse": 1.05, "eboulis": 0.75, "acc_caisses": 1.15, "acc_tonneaux": 1.2}


func _prop(c: Vector2i, kind: String) -> void:
	if _slabs.has(c):
		(_slabs[c] as Node3D).visible = true
		return
	var dir: String = AdvIsoWorld.nation_dir(biome)
	var pool: Array = DA_PROPS["tree" if kind == "tree" else "rock"]
	var h: int = absi(hash(c * 7 + Vector2i(3, 1)))
	var tex: Texture2D = null
	var name_: String = ""
	for i: int in range(pool.size()):
		name_ = String(pool[(h + i) % pool.size()])
		tex = AdvIsoWorld.decor_texture(dir + "/" + name_) if dir != "" else null
		if tex == null:
			tex = AdvIsoWorld.decor_texture("sylve_wk/" + name_)
		if tex != null:
			break
	var root := Node3D.new()
	root.position = cell_world(c)
	add_child(root)
	_slabs[c] = root
	# ombre de contact
	var sh := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(STEP * 0.95, STEP * 0.95)
	sh.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _ring_texture_soft()
	sm.albedo_color = Color(0.02, 0.03, 0.02, 0.55)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sh.material_override = sm
	sh.position.y = 0.02
	root.add_child(sh)
	if tex == null:
		return
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var hm: float = float(DA_PROP_H.get(name_, 1.0)) * (0.9 + float(h % 20) / 100.0)
	spr.pixel_size = hm / float(tex.get_height())
	spr.centered = true
	spr.offset = Vector2(0.0, float(tex.get_height()) * 0.5 - float(tex.get_height()) * 0.06)
	spr.flip_h = h % 2 == 0
	spr.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(spr)


static var _soft_tex: Texture2D = null
static func _ring_texture_soft() -> Texture2D:
	if _soft_tex != null:
		return _soft_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_soft_tex = gt
	return _soft_tex


## V572 : pendant la visée d'un sort, chaque objet qui bloque la case affiche un œil barré :
## il coupe la ligne de vue (tous les obstacles du plateau la coupent).
static var _eye_tex: Texture2D = null
static func _eye_texture() -> Texture2D:
	if _eye_tex != null:
		return _eye_tex
	var n: int = 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(23.5, 23.5)
	for y: int in n:
		for x: int in n:
			var p := Vector2(x, y) - c
			var d: float = p.length()
			var col := Color(0, 0, 0, 0)
			if d < 23.0:
				col = Color(0.06, 0.07, 0.10, 0.88)
			# œil : amande + pupille
			var ex: float = p.x / 16.0
			var ey: float = p.y / 9.0
			var almond: float = ex * ex + ey * ey
			if almond < 1.0 and almond > 0.62:
				col = Color(0.92, 0.94, 1.0)
			if p.length() < 4.5:
				col = Color(0.92, 0.94, 1.0)
			# barre rouge en diagonale
			if absf(p.x + p.y) < 3.2 and d < 19.0:
				col = Color(1.0, 0.30, 0.25)
			if d >= 21.0 and d < 23.0:
				col = Color(1.0, 0.30, 0.25, 0.95)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_eye_tex = ImageTexture.create_from_image(img)
	return _eye_tex


func _show_los_marks(on: bool) -> void:
	# seuls les obstacles au contact de la portée du sort (ceux qui peuvent couper une visée)
	var near: Dictionary = {}
	if on:
		var cells: Array = game_manager.spell_range_cells(game_manager.active_entity, game_manager.selected_spell)
		for rc: Vector2i in cells:
			for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				near[rc + d] = true
		on = not cells.is_empty()
	for c: Vector2i in _slabs.keys():
		var root: Node3D = _slabs[c]
		if not is_instance_valid(root) or root.has_node("BreakHint"):
			continue
		var mk: Sprite3D = root.get_node_or_null("LosMark")
		if mk == null:
			if not on:
				continue
			mk = Sprite3D.new()
			mk.name = "LosMark"
			mk.texture = _eye_texture()
			mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mk.no_depth_test = true
			mk.fixed_size = true
			mk.shaded = false
			mk.pixel_size = OVER_PX * 0.55
			mk.render_priority = 8
			mk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			mk.position = Vector3(0.0, 0.9, 0.0)
			root.add_child(mk)
		mk.visible = on and root.visible and near.has(c)


func apply_biome(b: String) -> void:
	biome = b


func show_start_zones() -> void:
	# Les cercles d'équipe sous les unités suffisent : rien de plus au démarrage.
	refresh_highlights()


## Cadre de case : bord net, intérieur léger (la couleur de la case module l'ensemble).
static func _frame_texture() -> Texture2D:
	if _frame_tex != null:
		return _frame_tex
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var a: float = 1.0 if d < 4 else (0.55 if d < 6 else 0.32)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_frame_tex = ImageTexture.create_from_image(img)
	return _frame_tex


## Case en surbrillance : bien remplie, avec un liseré sombre fin pour distinguer chaque case.
static var _fill_tex: Texture2D = null
## Cases de déplacement et de sort : couleur pleine et opaque, joint sombre entre cases pour que chaque
## case reste distincte même dans une grande zone foncée. Opaque car le mélange se fait en espace
## linéaire : 10 % d'herbe claire suffisaient à éclaircir le bleu foncé en gris-bleu (78,113,147).
const STRONG_STATES := ["move", "range", "target", "ally", "aoe_range"]


static func _is_range_state(st: String) -> bool:
	return st == "range" or st == "target" or st == "ally"


## Case de portée couverte par la zone d'effet : le bleu de la portée reste lisible, la zone se lit
## par un contour orange épais et des hachures orange (avant, l'orange recouvrait le bleu).
static var _aoe_range_texs: Dictionary = {}
static func _aoe_range_texture(fill: Color, aoe: Color) -> Texture2D:
	var key: String = fill.to_html(false)
	if _aoe_range_texs.has(key):
		return _aoe_range_texs[key]
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c: Color
			if d < 2:
				c = Color(0.0, 0.0, 0.0, 0.9)
			elif d < 9:
				c = Color(aoe.r, aoe.g, aoe.b, 1.0)          # contour orange de la zone
			elif (x + y) % 14 < 4:
				c = Color(aoe.r, aoe.g, aoe.b, 1.0)          # hachures orange
			else:
				c = Color(fill.r, fill.g, fill.b, 1.0)       # bleu de portée
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_aoe_range_texs[key] = t
	return t
static var _strong_tex: Texture2D = null
static func _strong_fill_texture() -> Texture2D:
	if _strong_tex != null:
		return _strong_tex
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c: Color
			if d < 2:
				c = Color(0.0, 0.0, 0.0, 0.9)               # joint sombre entre deux cases
			else:
				c = Color(1, 1, 1, 1.0)                     # remplissage opaque
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_strong_tex = ImageTexture.create_from_image(img)
	return _strong_tex


static var _lit_texs: Dictionary = {}
static func _lit_texture(fill: Color, rim: Color) -> Texture2D:
	var key: String = fill.to_html(false) + rim.to_html(false)
	if _lit_texs.has(key):
		return _lit_texs[key]
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c: Color
			if d < 2:
				c = Color(0.0, 0.0, 0.0, 0.9)
			elif d < 8:
				c = Color(rim.r, rim.g, rim.b, 1.0)       # contour allumé
			else:
				c = Color(fill.r, fill.g, fill.b, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_lit_texs[key] = t
	return t


static func _fill_texture() -> Texture2D:
	if _fill_tex != null:
		return _fill_tex
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c: Color
			if d < 2:
				c = Color(0.25, 0.25, 0.25, 1.0)            # séparation entre cases
			elif d < 6:
				c = Color(1, 1, 1, 1.0)                     # bord lumineux
			else:
				c = Color(1, 1, 1, 0.70)                    # remplissage
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_fill_tex = ImageTexture.create_from_image(img)
	return _fill_tex


## Case au repos : liseré net et intérieur presque transparent (quadrillage lisible façon Dofus / Wakfu).
static var _grid_tex: Texture2D = null
static func _grid_texture() -> Texture2D:
	if _grid_tex != null:
		return _grid_tex
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var a: float = 1.0 if d < 3 else (0.45 if d < 5 else 0.10)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_grid_tex = ImageTexture.create_from_image(img)
	return _grid_tex


## DA V571 : simple trait fin, intérieur vide (le sol peint reste lisible, comme chez Dofus).
static var _grid_tex_da: Texture2D = null
static func _grid_texture_da() -> Texture2D:
	if _grid_tex_da != null:
		return _grid_tex_da
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if d < 2 else (0.45 if d < 3 else 0.0)))
	img.generate_mipmaps()
	_grid_tex_da = ImageTexture.create_from_image(img)
	return _grid_tex_da


static func _ring_texture() -> Texture2D:
	if _ring_tex != null:
		return _ring_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	# V572 : disque teinté bien visible et anneau plein (camps repérables d'un coup d'œil, façon Dofus)
	g.add_point(0.50, Color(1, 1, 1, 0.34))
	g.add_point(0.66, Color(1, 1, 1, 0.40))
	g.add_point(0.72, Color(1, 1, 1, 1.0))
	g.add_point(0.84, Color(1, 1, 1, 1.0))
	g.add_point(0.90, Color(1, 1, 1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_ring_tex = gt
	return gt


func _clear_cells() -> Dictionary:
	var st: Dictionary = {}
	for c: Vector2i in _cells.keys():
		st[c] = ""
	return st


## Phase de placement (IsoCombat) : case -> "start" | "hero" | "hero_sel" ; vide hors placement.
var placement: Dictionary = {}
## V557 : salle gagnée — promenade jusqu'au portail : un toucher déplace directement, aucune surbrillance.
var explore: bool = false


func set_explore_mode(on: bool) -> void:
	explore = on
	if not on or _cells.is_empty():
		return
	_update_danger_marks({})
	for v: Node3D in views.values():
		_set_preview(v, "")
	var st: Dictionary = _clear_cells()
	for c: Vector2i in _cells.keys():
		_paint(c, String(st[c]))


func refresh_highlights() -> void:
	if game_manager == null or _cells.is_empty() or explore:
		return
	_sync_traps()
	_sync_board_fx()
	var state: Dictionary = _clear_cells()
	if not placement.is_empty():
		_update_danger_marks({})
		for v0: Node3D in views.values():
			_set_preview(v0, "")
		for pc: Vector2i in placement.keys():
			state[pc] = String(placement[pc])
		for c0: Vector2i in _cells.keys():
			_paint(c0, String(state[c0]))
		return
	for v: Node3D in views.values():
		_set_preview(v, "")
	_show_los_marks(game_manager.selected_spell is Dictionary and not is_busy() and game_manager.can_player_act())
	if not is_busy() and game_manager.can_player_act():
		var e: Dictionary = game_manager.active_entity
		var spell: Variant = game_manager.selected_spell
		var key: String = "%d|%s" % [int(e.get("uid", -1)), str((spell as Dictionary).get("name", "")) if spell is Dictionary else "-"]
		if key != _deploy_key:
			_deploy_key = key
			_deploy_t0 = Time.get_ticks_msec() / 1000.0
			_deploy_from = game_manager.pos_of(e)
		if spell == null:
			var reach: Dictionary = game_manager.compute_reach(e)
			for c: Vector2i in (reach["cost"] as Dictionary).keys():
				if c != game_manager.pos_of(e):
					state[c] = "move"
			if _valid(hover_cell) and (reach["cost"] as Dictionary).has(hover_cell) and hover_cell != game_manager.pos_of(e):
				for p: Vector2i in game_manager.reach_path(reach, game_manager.pos_of(e), hover_cell):
					state[p] = "path"
		else:
			var p2: Dictionary = Combat.parse(spell)
			var ep: Vector2i = game_manager.pos_of(e)
			var rr: int = int((spell as Dictionary).get("range", 0))
			if bool(p2.get("needs_los", false)) and p2["target"] != "self":
				for c4: Vector2i in _cells.keys():
					var dd: int = absi(c4.x - ep.x) + absi(c4.y - ep.y)
					if dd <= rr and dd >= int(p2.get("min_range", 0)) and dd > 1 and not game_manager.obstacles.has(c4) \
							and Combat.align_ok(ep, c4, String(p2.get("cast_shape", ""))):
						state[c4] = "nolos"
			for c2: Vector2i in game_manager.spell_range_cells(e, spell):
				state[c2] = "range"
				if game_manager.validate_cast(e, spell, c2, true) == "":
					var ally: bool = p2["target"] == "ally" or p2["target"] == "self" or p2["kind"] == "heal" or p2["kind"] == "buff"
					state[c2] = "ally" if ally else "target"
			if _valid(hover_cell) and game_manager.validate_cast(e, spell, hover_cell) == "":
				var push_n: int = int(p2.get("push", 0)) if int(p2.get("push", 0)) > 0 else int(p2.get("pull", 0))
				var pushes: Array = []
				for c3: Vector2i in game_manager.get_aoe_cells(e, spell, hover_cell):
					state[c3] = "aoe_range" if _is_range_state(String(state.get(c3, ""))) else "aoe"
					var t: Dictionary = game_manager.entity_at(c3)
					var tv: Node3D = _view(t) if not t.is_empty() else null
					if tv == null:
						continue
					if p2["kind"] == "attack" and t["team"] != e["team"]:
						var ptxt: String = GRID_2D.damage_preview_text(game_manager.estimate_damage_range(e, spell, t), int(t["current_pv"]))
						if ptxt != "" and Combat.is_behind(ep, game_manager.pos_of(t), t.get("facing", Vector2i.ZERO)):
							ptxt += "  DOS"
						# poussée / attirance : trajet, choc et combo annoncés
						if push_n > 0 and not bool(t.get("terrain", false)):
							var dd: Dictionary = game_manager.preview_displacement(e, t, push_n, int(p2.get("push", 0)) <= 0)
							if not dd.is_empty():
								pushes.append(dd)
								if bool(dd["collided"]) and int(p2.get("push", 0)) > 0:
									ptxt += "  CHOC"
								if not game_manager.push_combos(e, t, dd["path"]).is_empty():
									ptxt += "  COMBO"
						_set_preview(tv, GRID_2D.with_synergy(game_manager, e, spell, t, ptxt))
					elif p2["kind"] == "attack" and bool(p2.get("friendly_fire", false)) and int(t["uid"]) != int(e["uid"]):
						_set_preview(tv, "ALLIÉ " + GRID_2D.damage_preview_text(game_manager.estimate_damage_range(e, spell, t), int(t["current_pv"])))
					elif p2["kind"] == "heal" and t["team"] == e["team"] and int(p2["heal"]) > 0:
						_set_preview(tv, "+%d" % roundi(float(p2["heal"]) * (1.0 + float(e.get("intelligence", 0)) / 300.0)))
				for dd2: Dictionary in pushes:
					var pth: Array = dd2["path"]
					for i: int in range(pth.size()):
						state[pth[i]] = "push"
					if not pth.is_empty() and bool(dd2["collided"]):
						state[pth[pth.size() - 1]] = "push_hit"
				_preview_beacons(e, spell, hover_cell, state)
	if not _threat_of.is_empty():
		for c4: Vector2i in _threat_cells(_threat_of):
			if String(state.get(c4, "")) == "":
				state[c4] = "threat"
	# zones préparées par les monstres (règles dynamiques) : toujours visibles
	var dangers: Variant = game_manager.get("dangers")
	_update_danger_marks(_merge_dangers(state, dangers if dangers is Array else []))
	for c5: Vector2i in _cells.keys():
		_paint(c5, String(state[c5]))
	_sync_nolos_marks(state)
	_declutter_previews()


## V572 : chaque case dans la portée mais hors de vue porte aussi l'œil barré (posé à plat, au sol).
var _nolos_marks: Dictionary = {}     # Vector2i -> Sprite3D
func _sync_nolos_marks(state: Dictionary) -> void:
	for c: Vector2i in _nolos_marks.keys():
		var keep: bool = String(state.get(c, "")).begins_with("nolos")
		(_nolos_marks[c] as Sprite3D).visible = keep
	for c: Vector2i in state.keys():
		if not String(state[c]).begins_with("nolos") or _nolos_marks.has(c):
			continue
		var mk := Sprite3D.new()
		mk.texture = _eye_texture()
		mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mk.no_depth_test = true
		mk.fixed_size = true
		mk.shaded = false
		mk.pixel_size = OVER_PX * 0.38
		mk.render_priority = 7
		mk.modulate = Color(1, 1, 1, 0.75)
		mk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mk.position = cell_world(c) + Vector3(0.0, 0.12, 0.0)
		add_child(mk)
		_nolos_marks[c] = mk


## V558 : barres de vie, pastilles d'ordre et icônes d'état de créatures voisines qui se chevauchent à
## l'écran : on remonte celle de la créature la plus éloignée (plus haute à l'écran) d'une barre complète.
func _declutter_bars() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var items: Array = []
	for v: Node3D in views.values():
		if not is_instance_valid(v) or not v.visible:
			continue
		var over: Node3D = v.get_node_or_null("Over")
		if over == null:
			continue
		var base_y: float = float(v.get_meta("over_base", over.position.y))
		v.set_meta("over_base", base_y)
		var body := _body(v)
		if body != null and body.has_meta("cast_motion"):
			base_y += body.position.y
		var p0: Vector3 = v.global_position + Vector3(0.0, base_y, 0.0)
		var sp: Vector2 = cam.unproject_position(p0)
		var px_per_m: float = absf(cam.unproject_position(p0 + Vector3.UP).y - sp.y)
		items.append({"v": v, "over": over, "base": base_y, "sp": sp, "ppm": maxf(px_per_m, 1.0)})
	# du bas de l'écran (le plus proche) vers le haut : les plus proches gardent leur place
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["sp"] as Vector2).y > (b["sp"] as Vector2).y)
	var placed: Array = []
	var bar_px: float = 48.0                    # hauteur d'un bloc barre + pastilles d'état (pixels écran)
	for it: Dictionary in items:
		var sp2: Vector2 = it["sp"]
		var guard: int = 0
		var moved: bool = true
		while moved and guard < 4:
			moved = false
			guard += 1
			for q: Vector2 in placed:
				if absf(q.x - sp2.x) < OVER_W + 30.0 and absf(q.y - sp2.y) < bar_px:
					sp2.y = q.y - bar_px
					moved = true
		placed.append(sp2)
		var lift_m: float = ((it["sp"] as Vector2).y - sp2.y) / float(it["ppm"])
		var over2: Node3D = it["over"]
		var target: float = float(it["base"]) + lift_m
		over2.position.y = lerpf(over2.position.y, target, 0.5)
		var hp: Node3D = (it["v"] as Node3D).get_node_or_null("HP")
		if hp != null:
			hp.position.y = over2.position.y


## Aperçus de dégâts de deux créatures voisines qui se chevauchent à l'écran : on décale vers le haut
## celui qui est le plus haut (le plus loin), d'une ligne de texte à chaque collision.
func _declutter_previews() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var items: Array = []
	for v: Node3D in views.values():
		var pv: Label3D = v.get_node_or_null("Preview")
		if pv == null:
			continue
		var ov: Node3D = v.get_node_or_null("Over")
		var lift: float = (ov.position.y - float(v.get_meta("over_base", ov.position.y))) if ov != null else 0.0
		pv.position.y = float(v.get_meta("height", 2.0)) + (1.15 if pv.text.contains("\n") else 0.85) + lift
		if pv.text == "":
			continue
		items.append({"lbl": pv, "sp": cam.unproject_position(pv.global_position)})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["sp"] as Vector2).y > (b["sp"] as Vector2).y)
	var placed: Array = []
	for it: Dictionary in items:
		var pv2: Label3D = it["lbl"]
		var sp: Vector2 = it["sp"]
		var lines := pv2.text.split("\n")
		var w: float = float(maxi(lines[0].length(), lines[-1].length())) * float(pv2.font_size) * 0.55 * 0.5
		var h := float(pv2.font_size) * 0.55 * lines.size()
		var guard: int = 0
		var moved: bool = true
		while moved and guard < 4:
			moved = false
			for q: Dictionary in placed:
				var qs: Vector2 = q["sp"]
				if absf(qs.x - sp.x) < w + float(q["w"]) and absf(qs.y - sp.y) < h + float(q["h"]):
					sp.y = qs.y - h - float(q["h"])
					moved = true
			guard += 1
		var dy: float = (it["sp"] as Vector2).y - sp.y
		if dy > 0.5:
			# décalage d'écran converti en hauteur monde
			var d: float = cam.global_position.distance_to(pv2.global_position)
			var world_per_px: float = (cam.size / float(get_viewport().get_visible_rect().size.y)) if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else (2.0 * d * tan(deg_to_rad(cam.fov * 0.5)) / float(get_viewport().get_visible_rect().size.y))
			pv2.position.y += dy * world_per_px / maxf(0.3, cam.global_transform.basis.y.y)   # caméra inclinée
		placed.append({"sp": sp, "w": w, "h": h})


## Une seule surimpression par case, même si plusieurs ennemis y préparent une attaque.
static func _merge_dangers(state: Dictionary, zones: Array) -> Dictionary:
	var marked := ChargeCue.marks(zones)
	for c: Vector2i in marked.keys():
		if not state.has(c):
			marked.erase(c)
			continue
		var previous := String(state[c])
		state[c] = "danger" if previous in ["", "threat"] else previous + "_danger"
	return marked


var _charge_plane: PlaneMesh
func _charge_marker(c: Vector2i, step: Vector2i) -> MeshInstance3D:
	if _charge_plane == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = ChargeCue.texture()
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.render_priority = 7
		_charge_plane = PlaneMesh.new()
		_charge_plane.size = Vector2.ONE * STEP * 0.48
		_charge_plane.material = mat
	var mark := MeshInstance3D.new()
	mark.mesh = _charge_plane
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Le passage en coordonnées monde applique les retournements du plateau.
	var direction := (cell_world(c + step) - cell_world(c)).normalized()
	mark.position = cell_world(c) + direction * STEP * 0.20 + Vector3.UP * 0.075
	mark.rotation.y = atan2(direction.x, direction.z)
	mark.set_meta("charge_step", step)
	return mark


## Conserver le marqueur tant que l'annonce et sa direction restent les mêmes.
var _danger_marks: Dictionary = {}
func _update_danger_marks(cells: Dictionary) -> void:
	for c: Vector2i in _danger_marks.keys():
		var old: Node3D = _danger_marks[c]
		if not cells.has(c) or old.get_meta("charge_step", Vector2i.ZERO) != cells[c]:
			old.hide()
			old.queue_free()
			_danger_marks.erase(c)
	for c2: Vector2i in cells:
		if _danger_marks.has(c2):
			continue
		if cells[c2] != Vector2i.ZERO:
			var mark := _charge_marker(c2, cells[c2])
			add_child(mark)
			_danger_marks[c2] = mark
			continue
		var l := Label3D.new()
		l.text = "!"
		l.font_size = 64
		l.outline_size = 14
		l.modulate = Color(1.0, 0.32, 0.22)
		l.outline_modulate = Color(0.2, 0.02, 0.0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.011
		l.position = cell_world(c2) + Vector3(0.0, 0.25, 0.0)
		add_child(l)
		var tw := l.create_tween().set_loops()
		tw.tween_property(l, "position:y", l.position.y + 0.30, 0.45)
		tw.tween_property(l, "position:y", l.position.y, 0.45)
		_danger_marks[c2] = l


func _paint(c: Vector2i, st: String) -> void:
	var mi: MeshInstance3D = _cells[c]
	var mat: StandardMaterial3D = _mats[c]
	var obs: String = String(game_manager.obstacles.get(c, ""))
	mi.visible = obs == ""
	_slab(c, obs != "" and obs != "void" and obs != "decor", obs)    # « decor » : meuble de salle, dessiné par la salle
	# Zone préparée par un monstre sous une case de sort / déplacement : la couleur du sort reste
	# lisible, le danger passe en liseré rouge hachuré (il ne masque plus la portée).
	var danger: bool = st.ends_with("_danger")
	if danger:
		st = st.trim_suffix("_danger")
	# La lumière et le sol 3D ternissent les aplats translucides. Garder les couleurs
	# du Tactique en limitant le mélange avec le décor, y compris pour les cibles.
	var fill_alpha := 1.0 if BoardColors.readable() else 0.92
	var col: Color
	match st:
		"move": col = BoardColors.with_alpha(BoardColors.MOVE, fill_alpha)   # déplacement
		"path": col = BoardColors.with_alpha(BoardColors.PATH, 1.0)
		# Toute la portée en bleu foncé plein ; la case où le sort peut effectivement partir allume son
		# contour en bleu clair (cible alliée : contour cyan) — V494, le remplissage reste le bleu imposé.
		"range": col = BoardColors.with_alpha(BoardColors.RANGE, fill_alpha)
		"target": col = BoardColors.with_alpha(BoardColors.RANGE, fill_alpha)
		"nolos": col = BoardColors.with_alpha(BoardColors.NOLOS, 0.45)     # dans la portée mais sans ligne de vue : gris-bleu
		"ally": col = BoardColors.with_alpha(BoardColors.RANGE, fill_alpha)
		"aoe": col = BoardColors.with_alpha(BoardColors.AOE, 0.95)
		"aoe_echo": col = BoardColors.with_alpha(BoardColors.AOE, 0.95)
		"aoe_range": col = BoardColors.with_alpha(BoardColors.RANGE, fill_alpha)  # zone sur la portée : bleu + contour et trame orange    # zone répliquée par une balise : même orange que la zone visée
		"push": col = Color(0.85, 0.45, 1.0, 0.9)           # trajet de la cible poussée / attirée
		"push_hit": col = Color(1.0, 0.25, 0.75, 1.0)       # arrivée avec choc
		"threat": col = Color(1.0, 0.30, 0.25, 0.50)
		"danger": col = Color(1.0, 0.16, 0.10, 0.80)
		"start": col = Color(0.30, 0.62, 1.0, 0.85)
		"hero": col = Color(0.30, 0.62, 1.0, 0.40)
		"hero_sel": col = Color(1.0, 0.85, 0.25, 0.95)
		_:
			col = Color(0.10, 0.16, 0.05, 0.62) if biome == "Forêt" else Color(1.0, 0.98, 0.88, 0.50)
			if AdvIsoWorld.DA:
				col = Color(0.05, 0.07, 0.03, 0.52) if biome == "Forêt" else Color(1.0, 0.98, 0.90, 0.46)
	# V477 : terrain jouable visible même sans surbrillance (mare bleue, hautes herbes vertes).
	if st == "" and game_manager != null:
		var tkind: String = String(game_manager.terrain.get(c, ""))
		if tkind != "":
			var ti: Dictionary = Combat.terrain_info(tkind)
			if not ti.is_empty():
				var tc: Color = ti["color"]
				col = Color(tc.r, tc.g, tc.b, 0.55)
	if c == hover_cell and st != "":
		col = col.lightened(0.25)
		col.a = minf(1.0, col.a + 0.1)
	elif c == hover_cell:
		col = Color(1.0, 0.92, 0.55, 0.55)
	# portée / déplacement qui se déploient en vague depuis le personnage actif
	var k: float = 1.0
	if _deploy_t0 >= 0.0 and st in ["move", "range", "target", "ally", "nolos"]:
		var dist: float = float(absi(c.x - _deploy_from.x) + absi(c.y - _deploy_from.y))
		k = clampf((Time.get_ticks_msec() / 1000.0 - _deploy_t0 - dist * DEPLOY_STEP) / 0.12, 0.0, 1.0)
		col.a *= k
	mi.scale = Vector3.ONE * lerpf(0.55, 1.0, k) if k < 1.0 else Vector3.ONE
	if danger:
		mat.albedo_color = Color(1, 1, 1, col.a)
		var rim := Color.TRANSPARENT
		match st:
			"target": rim = BoardColors.TARGET
			"ally": rim = BoardColors.ALLY
			"aoe_range": rim = BoardColors.AOE
		mat.albedo_texture = _danger_texture(Color(col.r, col.g, col.b), rim)
		return
	mat.albedo_color = col
	if st in STRONG_STATES:
		if st == "aoe_range":
			mat.albedo_color = Color(1, 1, 1, 1)
			mat.albedo_texture = _aoe_range_texture(Color(col.r, col.g, col.b).lightened(0.15 if c == hover_cell else 0.0), BoardColors.AOE)
		elif st == "target" or st == "ally":
			# contour allumé, cuit dans la texture (la couleur du matériau ne multiplie plus rien)
			var lit: Color = col.lightened(0.25) if c == hover_cell else col
			mat.albedo_color = Color(1, 1, 1, col.a)
			mat.albedo_texture = _lit_texture(Color(lit.r, lit.g, lit.b), BoardColors.TARGET if st == "target" else BoardColors.ALLY)
		else:
			mat.albedo_texture = _strong_fill_texture()
	else:
		mat.albedo_texture = (_grid_texture_da() if AdvIsoWorld.DA else _grid_texture()) if (st == "" and c != hover_cell) else _fill_texture()


## Case de sort / déplacement qui chevauche une zone préparée : remplissage à la couleur du sort,
## bord rouge épais et fines hachures rouges.
static var _danger_texs: Dictionary = {}
static func _danger_texture(base: Color, rim := Color.TRANSPARENT) -> Texture2D:
	var key: String = base.to_html(false) + rim.to_html()
	if _danger_texs.has(key):
		return _danger_texs[key]
	var n: int = 64
	var red := Color(1.0, 0.18, 0.12, 1.0)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c: Color
			if d < 2:
				c = Color(0.25, 0.25, 0.25, 1.0)
			elif d < 7:
				c = red
			elif d < 11 and rim.a > 0.0:
				c = rim
			elif (x + y) % 16 < 3:
				c = Color(red.r, red.g, red.b, 0.85)
			else:
				c = Color(base.r, base.g, base.b, 0.85)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_danger_texs[key] = t
	return t


func _threat_cells(e: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if e.is_empty() or not game_manager.is_alive(e):
		return out
	var reach: Dictionary = game_manager.compute_reach(e, int(e.get("pm", e.get("current_pm", 3))))
	for c: Vector2i in (reach["cost"] as Dictionary).keys():
		out.append(c)
	return out


func show_threat(e: Dictionary) -> void:
	_threat_of = e
	refresh_highlights()


func select_entity_from_timeline(cell: Vector2i) -> void:
	if game_manager == null or not _valid(cell):
		return
	if _confirm_tap and cell != hover_cell:
		_set_hover(cell)
		return
	_set_hover(cell)
	cell_clicked.emit(cell.x, cell.y)


func _set_hover(c: Vector2i) -> void:
	if not _valid(c):
		c = Vector2i(-1, -1)
	if c == hover_cell:
		return
	hover_cell = c
	hover_changed.emit(c)
	refresh_highlights()


# ═══════════════════════════════════════════════════════════════════════
#  Entrées : toucher le sol = choisir une case
# ═══════════════════════════════════════════════════════════════════════

func screen_cell(pos: Vector2) -> Vector2i:
	if _cam == null:
		return Vector2i(-1, -1)
	var o: Vector3 = _cam.project_ray_origin(pos)
	var n: Vector3 = _cam.project_ray_normal(pos)
	if absf(n.y) < 0.0001:
		return Vector2i(-1, -1)
	var p: Vector3 = o + n * (-o.y / n.y)
	return world_cell(p)


func _unhandled_input(event: InputEvent) -> void:
	if game_manager == null or _cells.is_empty():
		return
	if event is InputEventMouseMotion and not _confirm_tap:
		_set_hover(screen_cell((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if game_manager.selected_spell != null and game_manager.can_player_act():
				game_manager.selected_spell = null
				game_manager.spell_selected.emit(null)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press_pos = mb.position
			var e0: Dictionary = game_manager.entity_at(screen_cell(mb.position))
			if not e0.is_empty() and String(e0.get("team", "")) != "player":
				show_threat(e0)
			return
		if not _threat_of.is_empty():
			show_threat({})
		if mb.position.distance_to(_press_pos) > 30.0:
			return
		var c: Vector2i = screen_cell(mb.position)
		if not _valid(c):
			return
		if _confirm_tap and c != hover_cell and placement.is_empty() and not explore:
			_set_hover(c)      # 1er toucher : aperçu (chemin, zone du sort), 2e : confirmation
			return
		_set_hover(c)
		cell_clicked.emit(c.x, c.y)


# ═══════════════════════════════════════════════════════════════════════
#  Unités : modèles 3D posés sur les cases
# ═══════════════════════════════════════════════════════════════════════

func is_busy() -> bool:
	return _pumping or not _queue.is_empty()


func update_entity_display() -> void:
	if game_manager == null or _cells.is_empty():
		return
	if is_busy():
		_dirty = true
		return
	_sync_now()


func _sync_now() -> void:
	_dirty = false
	var alive: Dictionary = {}
	var units: Array = game_manager.all_entities()
	for e: Dictionary in units:
		var uid: int = int(e["uid"])
		alive[uid] = true
		var v: Node3D = _ensure_view(e)
		v.set_meta("entity", e)
		var actor := _body(v) as AdvIsoActor
		if actor != null and actor.uses_modular_renderer():
			actor.watch_yaw = CombatFacing.watch(e, units)
			actor.combat_vitality = float(e.get("current_pv", 1)) / maxf(1.0, float(e.get("max_pv", 1)))
		v.position = cell_world(game_manager.pos_of(e))
		_update_label(v, e)
	for uid2: int in views.keys():
		if not alive.has(uid2) and not bool((views[uid2] as Node3D).get_meta("dying", false)):
			(views[uid2] as Node3D).queue_free()
			views.erase(uid2)
	refresh_highlights()


func _view(e: Dictionary) -> Node3D:
	var uid: int = int(e.get("uid", -1))
	if views.has(uid) and is_instance_valid(views[uid]):
		return views[uid]
	return null


func _ensure_view(e: Dictionary) -> Node3D:
	var v: Node3D = _view(e)
	if v != null:
		return v
	v = Node3D.new()
	v.name = "U%d" % int(e["uid"])
	var small: bool = String(e.get("entity_type", "")) == "Summon" or String(e.get("mech", "")) != ""
	var h: float = UNIT_H * (0.7 if small else (1.25 if bool(e.get("boss", false)) else 1.0))
	if String(e.get("team", "")) == "enemy" and not bool(e.get("boss", false)) and not small:
		h = UNIT_H * 1.0
	elif String(e.get("team", "")) == "player" and not small:
		h = UNIT_H * HERO_SCALE        # héros un peu plus grands que sur la carte : lisibles au zoom de combat
	var body: Node3D = _make_body(e, h)
	if body is CombatSprite:
		h *= body.scale.y
	if body is AdvIsoActor or body is AdvIsoProcActor:
		body.freeze_combat_idle()
	body.name = "Body"
	v.add_child(body)
	# Cercle d'équipe au sol
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 0.95, STEP * 0.95)
	ring.mesh = pm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = _ring_texture()
	rm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rm.render_priority = 2
	rm.albedo_color = _team_color(e)
	ring.material_override = rm
	ring.position.y = 0.05
	ring.name = "Ring"
	v.add_child(ring)
	v.add_child(AdvIsoWorld.make_shadows([Vector3(0.0, 0.0, 0.5)]))
	# PV et aperçu de dégâts au-dessus de la tête
	var lbl := Label3D.new()
	lbl.name = "HP"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0014
	lbl.font_size = 40
	lbl.outline_size = 12
	lbl.outline_modulate = Color(0, 0, 0, 0.9)
	lbl.position = Vector3(0.0, h * 0.85 + 0.12, 0.0)
	lbl.render_priority = 9
	lbl.pixel_size = OVER_PX
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.offset = Vector2(-OVER_W * 0.5 - 13.0, 0.0)
	lbl.font_size = 20
	v.add_child(lbl)
	v.add_child(_make_overhead(h))
	v.set_meta("pv_shown", int(e.get("current_pv", 0)))
	var pv := Label3D.new()
	pv.name = "Preview"
	pv.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pv.no_depth_test = true
	pv.fixed_size = true
	pv.pixel_size = 0.0016
	pv.font_size = 34
	pv.outline_size = 12
	pv.modulate = Color(1.0, 0.45, 0.35)
	pv.outline_modulate = Color(0.2, 0.0, 0.0, 0.95)
	pv.position = Vector3(0.0, h + 0.85, 0.0)
	pv.render_priority = 6
	v.add_child(pv)
	v.set_meta("height", h)
	v.position = cell_world(game_manager.pos_of(e))
	_face_cell(v, e, Vector2i(int(e["x"]), int(e["y"])) + (CombatFacing.direction(e) if e.has("facing") or e.has("aim_dir") else Vector2i.RIGHT))
	add_child(v)
	views[int(e["uid"])] = v
	return v


## Modèle 3D si l'entité en a un (héros, boss, monstres de biome) ; sinon son sprite de combat en carte verticale.
func _make_body(e: Dictionary, h: float) -> Node3D:
	# V556 : monstre procédural du Bestiaire (dessiné par le code)
	if Bestiaire.is_proc(String(e.get("proc", ""))):
		return AdvIsoProcActor.monster(String(e["proc"]), h)
	var enemy: bool = String(e.get("team", "")) == "enemy"
	if String(e.get("team", "")) == "player" and HeroGearRig.active() and HeroUnlock.ACTIVE_CLASSES.has(String(e.get("classe", ""))):
		return AdvIsoActor.player(String(e["classe"]), h)
	var key: String = Hero3D.model_key(e, biome)
	var settings := get_node_or_null("/root/GameSettings")
	# Même silhouette articulée entre la rencontre et l'entrée sur la grille.
	# La qualité Économie conserve les planches et le réglage 3D explicite.
	if enemy and biome == "Forêt" and Adv3DHeroModel.enabled() and not GfxQuality.low():
		if SylveFauna.has(key):
			return AdvIsoActor.monster_model(key, h)
		if key == "Tharok":
			return AdvIsoActor.hero(key, h)
	if settings == null or not bool(settings.get("hero_3d_direct")):
		var base := EntityView.combat_sheet_base(e, biome)
		if base != "":
			var sheet := CombatSprite.new()
			if sheet.setup(h * AdvIsoActor.ISO_ACTOR_SCALE, AdvIsoWorld.CAM_YAW, MOVE_STEP, base):
				sheet.scale.y = EntityView.sheet_height_ratio(e)
				return sheet
			sheet.free()
	# Ennemis ordinaires : leur vrai visuel de combat (le monstre de la Nation), pas un modèle de remplacement.
	if enemy and not bool(e.get("boss", false)):
		if SylveFauna.has(key) and settings != null and bool(settings.get("hero_3d_direct")):
			return AdvIsoActor.monster_model(key, h)
		var etex: Texture2D = _sprite_texture(e)
		if etex != null:
			return AdvIsoActor.from_sprite(etex, h)
		if AdvIsoActor.MOB_PATHS.has(key):
			return AdvIsoActor.monster_model(key, h)
	if key != "" and Hero3D.MODELS.has(key):
		return AdvIsoActor.hero(key, h)
	if AdvIsoActor.MOB_PATHS.has(key):
		return AdvIsoActor.monster_model(key, h)
	var tex: Texture2D = _sprite_texture(e)
	if tex == null:
		return AdvIsoActor.monster(biome, h)
	var holder := Node3D.new()
	var spr := Sprite3D.new()
	spr.texture = tex
	# Hauteur visée, mais largeur bornée à une case : muraille, faille, racines restent dans leur case
	spr.pixel_size = minf(h / float(tex.get_height()), STEP * 1.05 / float(tex.get_width()))
	spr.centered = true
	spr.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	holder.add_child(spr)
	return holder


# ── Marques persistantes du plateau : glyphes, barrières électriques, orbes, orientation ──────────────

const ORB_COLORS := {"pa": Color(0.35, 0.7, 1.0), "soin": Color(0.45, 1.0, 0.5)}
var _board_fx: Dictionary = {}       # clé ("g<id>", "b<a>-<b>", "o<x>,<y>") -> Node3D


func _sync_board_fx() -> void:
	if game_manager == null:
		return
	var want: Dictionary = {}
	for g: Dictionary in game_manager.glyphs:
		want["g%d" % int(g.get("id", 0))] = g
	if game_manager.has_method("barriers"):
		for b: Dictionary in game_manager.barriers():
			want["b%d-%d-%s" % [int((b["a"] as Dictionary)["uid"]), int((b["b"] as Dictionary)["uid"]), str(b["cells"].size())]] = b
	for o: Dictionary in game_manager.get("orbs") if game_manager.get("orbs") != null else []:
		var oc: Vector2i = o["pos"]
		want["o%d,%d" % [oc.x, oc.y]] = o
	# V558 : rune de l'objectif « tenir la rune » : glyphe doré qui pulse sur sa case (vert quand un héros la tient)
	var rc: Variant = game_manager.get("objective_cell")
	if rc is Vector2i and (rc as Vector2i).x >= 0:
		var held: bool = game_manager.has_method("_rune_held") and bool(game_manager.call("_rune_held"))
		want["r%d,%d,%s" % [(rc as Vector2i).x, (rc as Vector2i).y, "t" if held else "l"]] = {"pos": rc, "held": held}
	for k: String in _board_fx.keys():
		if not want.has(k) or not is_instance_valid(_board_fx[k]):
			if is_instance_valid(_board_fx[k]):
				(_board_fx[k] as Node).queue_free()
			_board_fx.erase(k)
	for k2: String in want.keys():
		if _board_fx.has(k2):
			continue
		var n: Node3D
		match k2.substr(0, 1):
			"g": n = _make_glyph_mark(want[k2])
			"b": n = _make_barrier(want[k2])
			"r": n = _make_rune(want[k2])
			_: n = _make_orb(want[k2])
		if n != null:
			add_child(n)
			_board_fx[k2] = n
	_sync_facing()


## Rune de l'objectif : grand glyphe doré au sol qui pulse et tourne lentement, colonne de lumière ; vert
## quand un héros la tient.
func _make_rune(r: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RuneObjectif"
	root.position = cell_world(r["pos"]) + Vector3(0.0, 0.04, 0.0)
	var col: Color = Color(0.45, 1.0, 0.55) if bool(r.get("held", false)) else Color(1.0, 0.82, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = AdvIsoDecor.rune_tex()
	m.albedo_color = col
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 2
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 1.15, STEP * 1.15)
	var glyph := MeshInstance3D.new()
	glyph.mesh = pm
	glyph.material_override = m
	root.add_child(glyph)
	var gm2 := StandardMaterial3D.new()
	gm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm2.albedo_texture = AdvIsoRoom._glow_tex()
	gm2.albedo_color = Color(col.r, col.g, col.b, 0.5)
	gm2.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var halo := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(STEP * 2.2, STEP * 2.2)
	halo.mesh = pm2
	halo.material_override = gm2
	root.add_child(halo)
	# colonne de lumière (deux plans croisés)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_texture = AdvIsoPiece._shaft_tex()
	bm.albedo_color = Color(col.r, col.g, col.b, 0.35)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for k: int in range(2):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(STEP * 0.7, 3.2)
		q.mesh = qm
		q.material_override = bm
		q.position.y = 1.6
		q.rotation.y = AdvIsoWorld.CAM_YAW + float(k) * PI * 0.5
		q.rotation.z = PI          # le dégradé du rai : intense au sol
		root.add_child(q)
	var tw: Tween = root.create_tween().set_loops()
	tw.tween_property(m, "albedo_color:a", 0.55, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "albedo_color:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	var tw2: Tween = glyph.create_tween().set_loops()
	tw2.tween_property(glyph, "rotation:y", TAU, 24.0).as_relative()
	return root


## Glyphe : cases teintées de l'élément, liseré lumineux qui respire.
func _make_glyph_mark(g: Dictionary) -> Node3D:
	var root := Node3D.new()
	var el: Dictionary = SpellFx.ELEMENTS.get(String(g.get("element", "arcane")), SpellFx.ELEMENTS["arcane"])
	var col: Color = el["col"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _glyph_texture()
	m.albedo_color = Color(col.r, col.g, col.b, 0.75)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 1
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 0.96, STEP * 0.96)
	for c: Vector2i in g.get("cells", []):
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = m
		mi.position = cell_world(c) + Vector3(0.0, 0.035, 0.0)
		root.add_child(mi)
	var tw: Tween = root.create_tween().set_loops()
	tw.tween_property(m, "albedo_color:a", 0.45, 0.9)
	tw.tween_property(m, "albedo_color:a", 0.8, 0.9)
	return root


static var _glyph_tex: Texture2D = null
static func _glyph_texture() -> Texture2D:
	if _glyph_tex != null:
		return _glyph_tex
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var d: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var r: float = Vector2(x - 31.5, y - 31.5).length()
			var a: float = 0.22
			if d >= 3 and d < 7:
				a = 1.0                                   # liseré
			elif absf(r - 17.0) < 2.2 or absf(r - 9.0) < 1.6:
				a = 0.95                                  # cercles de rune
			img.set_pixel(x, y, Color(1, 1, 1, a if d >= 2 else 0.0))
	img.generate_mipmaps()
	_glyph_tex = ImageTexture.create_from_image(img)
	return _glyph_tex


## Barrière électrique entre deux mécanismes couplés : arc qui crépite + cases marquées.
func _make_barrier(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	var a: Vector3 = cell_world(game_manager.pos_of(b["a"])) + Vector3(0.0, 0.55, 0.0)
	var z: Vector3 = cell_world(game_manager.pos_of(b["b"])) + Vector3(0.0, 0.55, 0.0)
	var col := Color(0.55, 0.85, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r, col.g, col.b, 1.0)
	m.no_depth_test = false
	m.render_priority = 6
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_texture = _ring_texture()
	cm.albedo_color = Color(col.r, col.g, col.b, 0.55)
	cm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cm.render_priority = 1
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 0.8, STEP * 0.8)
	for c: Vector2i in b.get("cells", []):
		var ci := MeshInstance3D.new()
		ci.mesh = pm
		ci.material_override = cm
		ci.position = cell_world(c) + Vector3(0.0, 0.04, 0.0)
		root.add_child(ci)
	# zigzag redessiné ~12 fois par seconde : l'arc crépite
	_redraw_barrier(mi, a, z)
	var timer := Timer.new()
	timer.wait_time = 0.08
	timer.autostart = true
	timer.timeout.connect(_redraw_barrier.bind(mi, a, z))
	root.add_child(timer)
	return root


func _redraw_barrier(mi: MeshInstance3D, a: Vector3, z: Vector3) -> void:
	if not is_instance_valid(mi) or not mi.is_inside_tree():
		return
	var im: ImmediateMesh = mi.mesh
	im.clear_surfaces()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var side: Vector3 = (z - a).cross(Vector3.UP).normalized() * 0.05
	if cam != null:
		side = (z - a).cross(cam.global_transform.basis.z).normalized() * 0.07
	for strand: int in range(2):
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var segs: int = 10
		for i: int in range(segs + 1):
			var t: float = float(i) / float(segs)
			var p: Vector3 = a.lerp(z, t)
			if i > 0 and i < segs:
				p += Vector3(randf_range(-0.12, 0.12), randf_range(-0.16, 0.16), randf_range(-0.12, 0.12))
			var w: Vector3 = side * (1.0 if strand == 0 else 0.5)
			im.surface_add_vertex(p - w)
			im.surface_add_vertex(p + w)
		im.surface_end()


## Orbe bonus : sphère lumineuse qui flotte au-dessus de sa case.
func _make_orb(o: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col: Color = ORB_COLORS.get(String(o.get("kind", "pa")), Color.WHITE)
	root.position = cell_world(o["pos"])
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.3)
	m.emission_enabled = true
	m.emission = col
	var orb := MeshInstance3D.new()
	orb.mesh = sm
	orb.material_override = m
	orb.position.y = 0.7
	root.add_child(orb)
	var halo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP * 0.9, STEP * 0.9)
	halo.mesh = pm
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.albedo_texture = _ring_texture()
	hm.albedo_color = Color(col.r, col.g, col.b, 0.8)
	hm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hm.render_priority = 2
	halo.material_override = hm
	halo.position.y = 0.05
	root.add_child(halo)
	# V558 : l'étiquette est couchée au sol, au pied de l'orbe (elle ne flotte plus à hauteur des barres de vie
	# des unités voisines) ; les personnages passent devant.
	var lbl := Label3D.new()
	lbl.name = "OrbeTexte"
	lbl.text = "+2 PA" if String(o.get("kind", "")) == "pa" else "SOIN"
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.rotation = Vector3(-PI * 0.5, AdvIsoWorld.CAM_YAW, 0.0)
	lbl.pixel_size = 0.0125
	lbl.font_size = 40
	lbl.outline_size = 12
	lbl.modulate = col.lightened(0.45)
	lbl.position = Vector3(0.0, 0.07, 0.0) + Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Vector3(0.0, 0.0, STEP * 0.4)
	lbl.render_priority = 3
	root.add_child(lbl)
	var tw: Tween = orb.create_tween().set_loops()
	tw.tween_property(orb, "position:y", 0.9, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(orb, "position:y", 0.7, 0.7).set_trans(Tween.TRANS_SINE)
	return root


## Petite flèche au sol devant chaque combattant : on voit de quel côté est son dos.
func _sync_facing() -> void:
	for v: Node3D in views.values():
		var e: Dictionary = v.get_meta("entity", {})
		if e.is_empty() or not _is_fighter(e) or v.has_meta("dying"):
			continue
		var f: Vector2i = e.get("facing", Vector2i.ZERO)
		# La pose au repos suit la visée, même après une resynchronisation du plateau.
		# Ne pas anticiper une action suivante pendant la lecture de la file.
		if not _pumping and f != Vector2i.ZERO:
			_face_cell(v, e, game_manager.pos_of(e) + CombatFacing.direction(e))
		var arrow: MeshInstance3D = v.get_node_or_null("Facing")
		if f == Vector2i.ZERO:
			if arrow != null:
				arrow.visible = false
			continue
		if arrow == null:
			arrow = MeshInstance3D.new()
			arrow.name = "Facing"
			var pm := PlaneMesh.new()
			pm.size = Vector2(STEP * 0.36, STEP * 0.36)
			arrow.mesh = pm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = _arrow_texture()
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			m.render_priority = 7          # au-dessus des cases colorées et des herbes au sol
			arrow.material_override = m
			v.add_child(arrow)
		(arrow.material_override as StandardMaterial3D).albedo_color = _team_color(e).lightened(0.4)
		arrow.visible = true
		var p: Vector2i = game_manager.pos_of(e)
		var dw: Vector3 = cell_world(p + f) - cell_world(p)
		dw.y = 0.0
		dw = dw.normalized()
		arrow.position = dw * STEP * 0.44 + Vector3(0.0, 0.07, 0.0)
		arrow.rotation = Vector3(0.0, atan2(dw.x, dw.z), 0.0)


static var _arrow_tex: Texture2D = null
static func _arrow_texture() -> Texture2D:
	if _arrow_tex != null:
		return _arrow_tex
	var n: int = 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			# triangle pointant vers +V (vers l'avant du plan, +Z local)
			var t: float = float(y) / float(n - 1)
			var half: float = (1.0 - t) * 0.5
			var inside: bool = absf(float(x) / float(n - 1) - 0.5) <= half * 0.9 and y < n - 4
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	_arrow_tex = ImageTexture.create_from_image(img)
	return _arrow_tex


## Pièges posés : petit sprite debout au centre de leur case (mine, ressort, mâchoires).
var _trap_nodes: Dictionary = {}    # Vector2i -> Sprite3D


func _sync_traps() -> void:
	var wanted: Dictionary = {}
	for t: Dictionary in game_manager.traps:
		wanted[t["pos"] as Vector2i] = t
	for c: Vector2i in _trap_nodes.keys():
		if not wanted.has(c) or not is_instance_valid(_trap_nodes[c]):
			if is_instance_valid(_trap_nodes[c]):
				(_trap_nodes[c] as Node).queue_free()
			_trap_nodes.erase(c)
	for c: Vector2i in wanted.keys():
		if _trap_nodes.has(c):
			continue
		var path: String = "res://assets/sprites/summons/%s.png" % String((wanted[c] as Dictionary).get("sprite", "piege_loup"))
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.pixel_size = minf(STEP * 0.42 / float(tex.get_height()), STEP * 0.62 / float(tex.get_width()))
		spr.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.shaded = false
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.position = cell_world(c) + Vector3(0.0, 0.02, 0.0)
		add_child(spr)
		_trap_nodes[c] = spr


func _sprite_texture(e: Dictionary) -> Texture2D:
	var ev := EntityView.new()
	ev.entity = e
	var tex: Texture2D = null
	if ev.has_method("_find_texture"):
		tex = ev.call("_find_texture")
	ev.free()
	return tex


func _team_color(e: Dictionary) -> Color:
	match String(e.get("team", "")):
		"player":
			return Color(0.22, 0.56, 1.0, 1.0) if String(e.get("entity_type", "")) != "Summon" else Color(0.30, 0.90, 0.55, 1.0)
		"enemy":
			return Color(1.0, 0.22, 0.18, 1.0)
	return Color(0.9, 0.9, 0.9, 0.9)


func _update_label(v: Node3D, e: Dictionary) -> void:
	var lbl: Label3D = v.get_node_or_null("HP")
	if lbl == null:
		return
	# numéro d'ordre de jeu (celui de la timeline) au-dessus du personnage ; les PV restent dans la timeline
	lbl.text = _order_text(e)
	lbl.modulate = Color.WHITE
	if not _pumping:      # hors animation : les PV affichés rattrapent l'état réel
		v.set_meta("pv_shown", int(e.get("current_pv", 0)))
	_refresh_overhead(v, e)
	var ring: MeshInstance3D = v.get_node_or_null("Ring")
	if ring != null:
		var active: bool = not game_manager.active_entity.is_empty() and int(game_manager.active_entity.get("uid", -1)) == int(e["uid"])
		ring.scale = Vector3.ONE * (1.18 if active else 1.0)
		var rm: StandardMaterial3D = ring.material_override
		var col: Color = _team_color(e)
		rm.albedo_color = col.lightened(0.35) if active else col
		_set_active_mark(v, active)


# ── V572 : personnage qui joue — halo doré qui pulse au sol et chevron qui flotte au-dessus de la tête ──
static var _chev_tex: Texture2D = null
static func _chevron_texture() -> Texture2D:
	if _chev_tex != null:
		return _chev_tex
	var w: int = 40
	var h: int = 30
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var half: float = (1.0 - float(y) / float(h - 1)) * float(w) * 0.5
			var dx: float = absf(float(x) - float(w - 1) * 0.5)
			if dx <= half:
				var edge: bool = dx > half - 3.0 or y < 3
				img.set_pixel(x, y, Color(0.25, 0.14, 0.02, 1.0) if edge else Color(1.0, 0.82, 0.25, 1.0))
	img.generate_mipmaps()
	_chev_tex = ImageTexture.create_from_image(img)
	return _chev_tex


func _set_active_mark(v: Node3D, on: bool) -> void:
	var glow: MeshInstance3D = v.get_node_or_null("ActiveGlow")
	var chev: Sprite3D = v.get_node_or_null("ActiveChevron")
	if not on:
		if glow != null:
			glow.visible = false
		if chev != null:
			chev.visible = false
		return
	if glow == null:
		glow = MeshInstance3D.new()
		glow.name = "ActiveGlow"
		var pm := PlaneMesh.new()
		pm.size = Vector2(STEP * 1.25, STEP * 1.25)
		glow.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = _ring_texture_soft()
		m.albedo_color = Color(1.0, 0.80, 0.30, 0.55)
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.render_priority = 1
		glow.material_override = m
		glow.position.y = 0.045
		v.add_child(glow)
	if chev == null:
		chev = Sprite3D.new()
		chev.name = "ActiveChevron"
		chev.texture = _chevron_texture()
		chev.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		chev.no_depth_test = true
		chev.fixed_size = true
		chev.shaded = false
		chev.pixel_size = OVER_PX * 0.8
		chev.render_priority = 9
		chev.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		chev.position = Vector3(0.0, float(v.get_meta("height", UNIT_H)) * 0.85 + 0.12, 0.0)
		chev.offset = Vector2(0.0, 44.0)
		v.add_child(chev)
	glow.visible = true
	chev.visible = true


func _pulse_active(t: float) -> void:
	for v: Node3D in views.values():
		if not is_instance_valid(v):
			continue
		var glow: MeshInstance3D = v.get_node_or_null("ActiveGlow")
		if glow != null and glow.visible:
			var k: float = 0.5 + 0.5 * sin(t * 4.0)
			glow.scale = Vector3.ONE * (0.92 + 0.16 * k)
			(glow.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.35 * k
		var chev: Sprite3D = v.get_node_or_null("ActiveChevron")
		if chev != null and chev.visible:
			chev.offset = Vector2(0.0, 44.0 + 6.0 * sin(t * 3.0))


# ── Au-dessus de chaque personnage : numéro d'ordre, barre de vie, buffs / debuffs (comme en Tactique) ──

const OVER_W := 66.0          # largeur de la barre de vie (pixels écran) — V572 : plus fine (84 → 66)
const OVER_H := 6.0
const OVER_PX := 0.0024       # taille d'un pixel écran (Label3D / Sprite3D en taille fixe)
const OVER_MAX_ST := 5
## Statut -> icône dessinée (assets/vfx_combat) ; sinon pastille colorée + code court.
const STATUS_ICON := {
	"regen": "coeur", "poison": "poison_icone", "bleed": "saignement", "burn": "etincelle_rage",
	"def_up": "bouclier_icone", "mres_up": "bouclier_icone", "immune": "bouclier_icone", "immune_phys": "bouclier_icone",
	"immune_mag": "bouclier_icone", "immune_neg": "bouclier_icone", "dmg_up": "etincelle_rage",
	"root": "chaine_icone", "weaken": "fleche_cassee", "slow": "fleche_cassee", "curse": "fleche_cassee",
	"stun": "etoiles_etourdi",
}
const STATUS_ICON_KEEP := {"regen": true, "poison": true, "bleed": true, "def_up": true, "dmg_up": true, "root": true, "stun": true}
static var _white_tex: Texture2D = null
static var _disc_tex: Texture2D = null


static func _tex_white() -> Texture2D:
	if _white_tex == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


static func _tex_disc() -> Texture2D:
	if _disc_tex == null:
		var n: int = 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y: int in range(n):
			for x: int in range(n):
				var r: float = Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
				var a: float = clampf((1.0 - r) * n * 0.5, 0.0, 1.0)
				var c: Color = Color(0.08, 0.06, 0.04) if r > 0.8 else Color.WHITE   # liseré sombre
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex


func _over_sprite(tex: Texture2D, size_px: Vector2, offset_px: Vector2, prio: int, col: Color, centered: bool = true) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.fixed_size = true
	sp.shaded = false
	sp.centered = centered
	sp.render_priority = prio
	sp.modulate = col
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var tw: float = float(tex.get_width())
	sp.pixel_size = OVER_PX * size_px.y / float(tex.get_height())
	sp.scale = Vector3(size_px.x / size_px.y * float(tex.get_height()) / tw, 1.0, 1.0)
	sp.offset = offset_px / (sp.pixel_size / OVER_PX) / Vector2(sp.scale.x, 1.0)
	return sp


func _make_overhead(h: float) -> Node3D:
	var o := Node3D.new()
	o.name = "Over"
	o.position = Vector3(0.0, h * 0.85 + 0.12, 0.0)
	var disc: Sprite3D = _over_sprite(_tex_disc(), Vector2(28, 28), Vector2(-OVER_W * 0.5 - 13.0, 0.0), 8, Color.WHITE)
	disc.name = "Disc"
	o.add_child(disc)
	var bg: Sprite3D = _over_sprite(_tex_white(), Vector2(OVER_W + 4.0, OVER_H + 4.0), Vector2.ZERO, 6, Color(0.05, 0.04, 0.03, 0.9))
	bg.name = "BarBg"
	o.add_child(bg)
	var fill: Sprite3D = _over_sprite(_tex_white(), Vector2(OVER_W, OVER_H), Vector2.ZERO, 7, Color(0.35, 0.9, 0.4))
	fill.name = "BarFill"
	o.add_child(fill)
	var lost: Sprite3D = _over_sprite(_tex_white(), Vector2(OVER_W, OVER_H), Vector2.ZERO, 6, Color(1.0, 0.9, 0.6, 0.85))
	lost.name = "BarLost"      # traînée claire des PV perdus, qui rattrape la barre
	o.add_child(lost)
	# V496 : part de vie déjà condamnée par le poison, le saignement ou la brûlure (comme en Tactique).
	var dot_sp: Sprite3D = _over_sprite(_tex_white(), Vector2(OVER_W, OVER_H), Vector2.ZERO, 7, Color(0.66, 0.36, 0.86, 0.95))
	dot_sp.name = "BarDot"
	dot_sp.visible = false
	o.add_child(dot_sp)
	for i: int in range(OVER_MAX_ST):
		var x: float = -OVER_W * 0.5 + 13.0 + i * 28.0
		var b: Sprite3D = _over_sprite(_tex_white(), Vector2(22, 18), Vector2(x, 22.0), 7, Color.WHITE)
		b.name = "St%d" % i
		b.visible = false
		o.add_child(b)
		var l := Label3D.new()
		l.name = "StL%d" % i
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = OVER_PX
		l.font_size = 14
		l.outline_size = 4
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.offset = Vector2(x, 22.0)
		l.render_priority = 9
		l.visible = false
		o.add_child(l)
		var ic := Sprite3D.new()
		ic.name = "StI%d" % i
		ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		ic.no_depth_test = true
		ic.fixed_size = true
		ic.shaded = false
		ic.render_priority = 9
		ic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.visible = false
		o.add_child(ic)
		o.set_meta("st_x%d" % i, x)
	return o


## Largeur de remplissage (0..1) d'une barre : la barre reste ancrée à gauche.
func _bar_set(sp: Sprite3D, ratio: float) -> void:
	ratio = clampf(ratio, 0.0, 1.0)
	var sx0: float = float(sp.get_meta("sx0", sp.scale.x))
	if not sp.has_meta("sx0"):
		sp.set_meta("sx0", sx0)
		sp.set_meta("ox0", sp.offset.x)
	sp.visible = ratio > 0.001
	sp.scale.x = maxf(0.0001, sx0 * ratio)
	# décalage pour garder le bord gauche fixe (offset exprimé dans l'espace mis à l'échelle)
	var left_px: float = -OVER_W * 0.5
	var w_tex: float = float(sp.texture.get_width())
	sp.offset.x = (left_px / (sp.pixel_size / OVER_PX)) / sp.scale.x + w_tex * 0.5


## V496 : segment de barre entre deux fractions (pour la part rongée par les altérations).
func _bar_span(sp: Sprite3D, from_r: float, to_r: float) -> void:
	var a: float = clampf(from_r, 0.0, 1.0)
	var b: float = clampf(to_r, 0.0, 1.0)
	var w: float = b - a
	if w <= 0.001:
		sp.visible = false
		return
	if not sp.has_meta("sx0"):
		sp.set_meta("sx0", sp.scale.x)
	sp.visible = true
	sp.scale.x = maxf(0.0001, float(sp.get_meta("sx0")) * w)
	var left_px: float = -OVER_W * 0.5 + OVER_W * a
	sp.offset.x = (left_px / (sp.pixel_size / OVER_PX)) / sp.scale.x + float(sp.texture.get_width()) * 0.5


func _refresh_overhead(v: Node3D, e: Dictionary) -> void:
	var o: Node3D = v.get_node_or_null("Over")
	if o == null:
		return
	var player: bool = String(e.get("team", "")) == "player"
	var disc: Sprite3D = o.get_node("Disc")
	disc.modulate = EntityView.ord_color(e)
	# invocations et mécanismes : pas de numéro d'ordre (pas de pastille vide), bandeau réduit
	var small: bool = String(e.get("entity_type", "")) == "Summon" or String(e.get("mech", "")) != ""
	disc.visible = int(e.get("ord", 0)) > 0
	o.scale = Vector3.ONE * (0.65 if small else 1.0)
	var mx: float = maxf(1.0, float(e.get("max_pv", 1)))
	var pv: float = float(v.get_meta("pv_shown", e.get("current_pv", 0)))
	var r: float = pv / mx
	var fill: Sprite3D = o.get_node("BarFill")
	fill.modulate = (Color(0.35, 0.9, 0.4) if r > 0.5 else (Color(1.0, 0.8, 0.25) if r > 0.25 else Color(1.0, 0.3, 0.25))) if player \
		else (Color(0.95, 0.25, 0.22) if r > 0.25 else Color(1.0, 0.5, 0.2))
	_bar_set(fill, r)
	var lost: Sprite3D = o.get_node("BarLost")
	var lr: float = float(lost.get_meta("ratio", r))
	if lr < r:
		lr = r
	lost.set_meta("ratio", lr)
	_bar_set(lost, lr)
	if lr > r:
		# La barre peut disparaître avec la cible avant la fin de la retombée.
		var tw: Tween = lost.create_tween()
		tw.tween_interval(0.35)
		tw.tween_method(func(x: float) -> void:
			if is_instance_valid(lost):
				lost.set_meta("ratio", x)
				_bar_set(lost, x), lr, r, 0.35)
	# V496 : le segment des altérations montre la vie qui va partir au prochain tour ; il passe au
	# rouge vif si ce total suffit à tuer. Même lecture que la barre du mode Tactique.
	var dot_sp: Sprite3D = o.get_node_or_null("BarDot")
	if dot_sp != null:
		var dot: int = 0
		var dot_id: String = ""
		for st1: Dictionary in e.get("statuses", []):
			var sid1: String = String(st1.get("id", ""))
			if sid1 in ["poison", "bleed", "burn"] and int(st1.get("value", 0)) > dot:
				dot = int(st1.get("value", 0))
				dot_id = sid1
		if dot <= 0:
			dot_sp.visible = false
		else:
			var fatal: bool = float(dot) >= pv
			_bar_span(dot_sp, maxf(0.0, r - float(dot) / mx), r)
			if fatal:
				dot_sp.modulate = Color(1.0, 0.32, 0.22, 0.98)
			else:
				var dc: Color = Combat.status_info(dot_id)["color"]
				dot_sp.modulate = Color(dc.r, dc.g, dc.b, 0.95)
	# statuts : pastille colorée + code court (Po, Dg, Ét…)
	# les bonus permanents (synergies, salles de donjon : 50 tours et plus) ne sont pas affichés : ils encombrent
	var sts: Array = (e.get("statuses", []) as Array).filter(func(st0: Dictionary) -> bool: return int(st0.get("turns", 0)) < 50)
	for i: int in range(OVER_MAX_ST):
		var b: Sprite3D = o.get_node("St%d" % i)
		var l: Label3D = o.get_node("StL%d" % i)
		var ic: Sprite3D = o.get_node("StI%d" % i)
		if i < sts.size():
			var sid: String = String((sts[i] as Dictionary).get("id", ""))
			var inf: Dictionary = Combat.status_info(sid)
			var itex: Texture2D = IsoSpellVfx.tex(String(STATUS_ICON.get(sid, ""))) if STATUS_ICON.has(sid) else null
			if itex != null:        # icône dessinée (cœur, bouclier, chaîne, goutte…), teintée selon le statut
				ic.texture = itex
				ic.pixel_size = OVER_PX * 28.0 / float(itex.get_height())
				ic.offset = Vector2(float(o.get_meta("st_x%d" % i, 0.0)), 25.0) * OVER_PX / ic.pixel_size
				ic.modulate = Color.WHITE if bool(STATUS_ICON_KEEP.has(sid)) else (inf["color"] as Color).lightened(0.25)
				ic.visible = true
				b.visible = false
				l.visible = false
			else:
				ic.visible = false
				b.modulate = (inf["color"] as Color).darkened(0.15)
				l.text = String(inf.get("icon", "?"))
				b.visible = true
				l.visible = true
		else:
			b.visible = false
			l.visible = false
			ic.visible = false


# ── Caméra dynamique : rapprochement sur l'action, retour au plan large ensuite ──

var _deploy_key: String = ""
var _deploy_t0: float = -1.0
var _deploy_from: Vector2i = Vector2i.ZERO
const DEPLOY_STEP := 0.035          # délai par case de distance (vague de déploiement)
const DEPLOY_MAX := 0.6


## Fait vivre la vague de déploiement (repeint les cases quelques dixièmes de seconde).
func _deploy_tick() -> void:
	if _deploy_t0 < 0.0:
		return
	if Time.get_ticks_msec() / 1000.0 - _deploy_t0 > DEPLOY_MAX:
		_deploy_t0 = -1.0
	refresh_highlights()


## Bannière de tour (façon Dofus) : bandeau qui traverse l'écran, texte en grand.
func banner(txt: String, col: Color, big: bool) -> void:
	if not is_inside_tree():
		return
	var lay := CanvasLayer.new()
	lay.layer = 40
	add_child(lay)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var band := ColorRect.new()
	band.color = Color(0.03, 0.03, 0.06, 0.72 if big else 0.55)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hgt: float = vp.y * (0.13 if big else 0.08)
	band.size = Vector2(vp.x, hgt)
	band.position = Vector2(0, vp.y * 0.30)
	lay.add_child(band)
	var line := ColorRect.new()
	line.color = col
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size = Vector2(vp.x, 4)
	line.position = Vector2(0, hgt - 4)
	band.add_child(line)
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(vp.x, hgt)
	l.add_theme_font_size_override("font_size", int(hgt * (0.55 if big else 0.5)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	band.add_child(l)
	band.modulate.a = 0.0
	l.position.x = -vp.x * 0.25
	var tw: Tween = create_tween()
	tw.tween_property(band, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(l, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75 if big else 0.5)
	tw.tween_property(l, "position:x", vp.x * 0.25, 0.18).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(band, "modulate:a", 0.0, 0.18)
	tw.tween_callback(lay.queue_free)


var _cam_home_pos: Vector3 = Vector3.ZERO
var _cam_home_size: float = 0.0
var _cam_tw: Tween = null
var _cam_away: bool = false
const CAM_ACTION_T := 0.4


## Déplace la caméra pour que `center` (au sol) passe au centre de l'écran, avec un cadrage `k` × plan large.
var _punch: Tween


func _stop_punch() -> void:
	if _punch != null and _punch.is_valid():
		_punch.kill()


func cam_action(center: Vector3, k: float) -> void:
	if not GfxQuality.spell_camera() or _cam == null or _cam_home_size <= 0.0 or not is_inside_tree() or GfxQuality.low():
		return
	_stop_punch()
	var vp: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var ro: Vector3 = _cam.project_ray_origin(vp)
	var rn: Vector3 = _cam.project_ray_normal(vp)
	if absf(rn.y) < 0.01:
		return
	var ground: Vector3 = ro + rn * (-ro.y / rn.y)
	var target: Vector3 = _cam.position + (Vector3(center.x, 0.0, center.z) - Vector3(ground.x, 0.0, ground.z))
	# ne pas trop s'éloigner du plan large (le plateau reste en vue)
	var off: Vector3 = target - _cam_home_pos
	var lim: float = _cam_home_size * 0.045
	if off.length() > lim:
		target = _cam_home_pos + off.normalized() * lim
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	_cam_tw = create_tween().set_parallel(true)
	_cam_tw.tween_property(_cam, "position", target, CAM_ACTION_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cam_tw.tween_property(_cam, "size", _cam_home_size * k, CAM_ACTION_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cam_away = true


## Coup de zoom bref à l'impact (la caméra « encaisse »).
func cam_punch(strength: float = 0.05) -> void:
	if not GfxQuality.spell_camera() or _cam == null or _cam_home_size <= 0.0 or GfxQuality.low():
		return
	if (_cam_tw != null and _cam_tw.is_running()) or (_punch != null and _punch.is_running()):
		return
	var cur: float = _cam.size
	_punch = create_tween()
	var tw := _punch
	tw.tween_property(_cam, "size", cur * (1.0 - strength), 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cam, "size", cur, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func cam_home() -> void:
	if _cam == null or not _cam_away or not is_inside_tree():
		return
	_cam_away = false
	_stop_punch()
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	_cam_tw = create_tween().set_parallel(true)
	_cam_tw.tween_property(_cam, "position", _cam_home_pos, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	_cam_tw.tween_property(_cam, "size", _cam_home_size, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)


## Corps à corps : le personnage bondit vers sa cible puis revient à sa case.
func _lunge(v: Node3D, to_w: Vector3) -> void:
	var base: Vector3 = v.position
	var dir: Vector3 = to_w - base
	dir.y = 0.0
	var reach: Vector3 = dir * 0.42
	var tw: Tween = create_tween()
	tw.tween_property(v, "position", base - dir.normalized() * 0.12, 0.08).set_ease(Tween.EASE_OUT)   # élan
	tw.tween_property(v, "position", base + reach + Vector3(0.0, 0.18, 0.0), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "position", base + reach, 0.05)
	tw.tween_interval(0.22)
	tw.tween_property(v, "position", base, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Lancer de sort : petit saut d'élan sur place.
func _hop(v: Node3D) -> void:
	var b: Node3D = _body(v)
	if b == null or b.has_meta("cast_motion"):
		return
	var y0: float = b.position.y
	var tw: Tween = create_tween()
	tw.tween_property(b, "position:y", y0 + 0.28, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position:y", y0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Balises du Chasseur : la zone visée touche une balise → les zones répliquées autour des autres
## balises s'affichent aussi, et l'aperçu des dégâts compte chaque zone qui couvre un ennemi (×2, ×3…).
func _preview_beacons(e: Dictionary, spell: Dictionary, cell: Vector2i, state: Dictionary) -> void:
	var zones: Array = game_manager.beacon_zones(e, spell, cell)
	if zones.is_empty():
		return
	var cover: Dictionary = {}      # uid -> nombre de zones qui le couvrent
	for c: Vector2i in game_manager.get_aoe_cells(e, spell, cell):
		var t0: Dictionary = game_manager.entity_at(c)
		if not t0.is_empty():
			cover[int(t0["uid"])] = 1
	for z: Dictionary in zones:
		for c2: Vector2i in z["cells"]:
			var st0: String = String(state.get(c2, ""))
			if _is_range_state(st0):
				state[c2] = "aoe_range"
			elif st0 != "aoe" and st0 != "aoe_range":
				state[c2] = "aoe_echo"
			var t: Dictionary = game_manager.entity_at(c2)
			if not t.is_empty():
				cover[int(t["uid"])] = int(cover.get(int(t["uid"]), 0)) + 1
		var bv: Node3D = _view(game_manager.entity_at(z["from"]))
		if bv != null:
			_set_preview(bv, "ÉCHO")
	for uid: int in cover.keys():
		var t2: Dictionary = game_manager.call("_entity_by_uid", uid)
		if t2.is_empty() or String(t2.get("team", "")) == String(e.get("team", "")) or bool(t2.get("beacon", false)):
			continue
		var tv: Node3D = _view(t2)
		if tv == null:
			continue
		var n: int = int(cover[uid])
		var r: Vector2i = game_manager.estimate_damage_range(e, spell, t2) * n
		var txt: String = GRID_2D.damage_preview_text(r, int(t2["current_pv"]))
		if n > 1 and txt != "":
			txt += "  ×%d" % n
		_set_preview(tv, GRID_2D.with_synergy(game_manager, e, spell, t2, txt))


func _set_preview(v: Node3D, txt: String) -> void:
	var pv: Label3D = v.get_node_or_null("Preview")
	if pv != null:
		pv.text = txt
		var extra := txt.contains("\n")
		pv.font_size = 30 if extra else 34
		pv.outline_modulate = Color(0, 0, 0, 0.9)
		if txt.begins_with("+"):
			pv.modulate = Color(0.55, 1.0, 0.55)
		elif txt.contains("KO ?"):
			pv.modulate = Color(1.0, 0.7, 0.2)              # peut tuer
		elif txt.contains("KO"):
			pv.modulate = Color(1.0, 0.95, 0.35)            # coup mortel : gros, doré sur liseré rouge
			pv.outline_modulate = Color(0.6, 0.0, 0.0, 1.0)
			pv.font_size = 34 if extra else 44
		else:
			pv.modulate = Color(1.0, 0.45, 0.35)


func _body(v: Node3D) -> Node3D:
	return v.get_node_or_null("Body")


func _face_cell(v: Node3D, e: Dictionary, target: Vector2i) -> void:
	var from: Vector3 = cell_world(game_manager.pos_of(e)) if game_manager != null else v.position
	var to: Vector3 = cell_world(target)
	var d: Vector3 = to - from
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var b: Node3D = _body(v)
	if b != null:
		_orient(b, d)


func _orient(body: Node3D, d: Vector3) -> void:
	body.rotation.y = atan2(d.x, d.z)
	if body is CombatSprite:
		body._draw_frame()
	elif body is AdvIsoActor and body.model_key == "sprite":
		var card := body._inst.get_child(0) as Sprite3D
		card.flip_h = d.x > d.z


func _face_point(v: Node3D, p: Vector3) -> void:
	var d: Vector3 = p - v.position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var b: Node3D = _body(v)
	if b != null:
		_orient(b, d)


func _role(v: Node3D, role: String, hit_strength: float = 1.0, spell := "") -> float:
	var b: Node3D = _body(v)
	if b is CombatSprite:
		return (b as CombatSprite).play_role(role)
	if b is AdvIsoActor:
		return (b as AdvIsoActor).play_role(role, hit_strength, spell)
	if b is AdvIsoProcActor:
		return (b as AdvIsoProcActor).play_role(role)
	return 0.0


func _set_moving(v: Node3D, amt: float, steps: int = 0) -> void:
	var b: Node3D = _body(v)
	if b is CombatSprite:
		(b as CombatSprite).move_path(steps)
	elif b is AdvIsoActor:
		(b as AdvIsoActor).set_moving(amt)
	elif b is AdvIsoProcActor:
		(b as AdvIsoProcActor).set_moving(amt)


## Unités à dégager du décor (l'unité active d'abord), 8 au plus.
func focus_points() -> Array:
	var out: Array = [focus_point()]
	for v: Node3D in views.values():
		if is_instance_valid(v) and out.size() < 8 and v.position.distance_to(out[0]) > 0.1:
			out.append(v.position)
	return out


## Point d'attention (pour l'ajourage du décor) : l'unité dont c'est le tour.
func focus_point() -> Vector3:
	var e: Dictionary = game_manager.active_entity if game_manager != null else {}
	var v: Node3D = _view(e) if not e.is_empty() else null
	return v.position if v != null else center_world()


# ═══════════════════════════════════════════════════════════════════════
#  File d'événements animés
# ═══════════════════════════════════════════════════════════════════════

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
		print("COMBAT_TRACE ", JSON.stringify([Time.get_ticks_usec(), Engine.get_process_frames(), "iso", get_instance_id(), _trace_event, step, detail]))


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
	cam_home()
	_sync_now()
	game_manager.state_changed.emit()


func _wait(sec: float) -> void:
	if not is_inside_tree() or sec <= 0.0:
		return
	await get_tree().create_timer(sec).timeout


func _play(kind: String, d: Dictionary) -> void:
	match kind:
		"victory":
			await _play_victory()
		"turn":
			cam_home()
			Sfx.play("turn")
			var te: Dictionary = d.get("entity", {})
			# UIManager affiche déjà l'annonce du tour, y compris en jeu automatique.
			_sync_labels()
			if not te.is_empty() and _view(te) != null:
				_pulse(_view(te).position, _team_color(te), 0.5)
			await _wait(0.2)
		"move":
			await _play_move(d)
		"teleport", "push":
			await _play_slide(d)
		"cast":
			await _play_cast(d)
		"damage":
			await _play_damage(d)
		"heal":
			var t: Dictionary = d.get("target", {})
			var v: Node3D = _view(t)
			if v != null:
				_float(v, String(d.get("text", "+%d" % int(d.get("amount", 0)))), Color(0.5, 1.0, 0.5), 38)
				_pulse(v.position, Color(0.5, 1.0, 0.55), 0.5)
				_pillar(v.position, Color(0.6, 1.0, 0.6), 0.8)
				_burst(v.position + Vector3(0.0, 1.0, 0.0), Color(0.45, 1.0, 0.5), Color(1.0, 1.0, 0.8), 14, true)
				_update_hp(v, t, int(d.get("pv_after", t.get("current_pv", 0))))
			Sfx.play("heal", -4.0)
			await _wait(0.3)
		"status":
			var st: Dictionary = d.get("target", {})
			var sv: Node3D = _view(st)
			if sv != null:
				if bool(d.get("evaded", false)):
					var body := _body(sv)
					if body is CombatSprite or (body is AdvIsoActor and body.uses_modular_renderer()):
						_role(sv, "dodge")
				_float(sv, String(d.get("text", "")), d.get("color", Color(1, 1, 0.6)) as Color, 26)
				if vfx != null and d.has("id"):
					vfx.status_fx(sv.position, String(d["id"]), bool(d.get("good", false)), float(sv.get_meta("height", 2.0)))
			await _wait(0.1)
		"death":
			await _play_death(d)
		"summon":
			var se: Dictionary = d.get("entity", {})
			var nv: Node3D = _ensure_view(se)
			nv.scale = Vector3.ONE * 0.05
			var tw: Tween = create_tween()
			tw.tween_property(nv, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_pulse(nv.position, Color(0.6, 1.0, 0.7), 0.6)
			if vfx != null:
				vfx.summon_fx(nv.position)
			Sfx.play("summon", -3.0)
			await _wait(0.35)
		"beacon":
			if d.has("spell"):
				await _play_beacon(d)
			else:
				Sfx.play("trap", -4.0)
				await _wait(0.15)
		"trap_trigger", "glyph_set", "trap_set":
			if kind == "trap_set" and vfx != null and d.has("cell"):
				vfx.trap_fx(cell_world(d["cell"]))
			Sfx.play("trap", -4.0)
			_sync_board_fx()
			await _wait(0.15)
		"combo":
			var ce: Dictionary = d.get("entity", {})
			var kinds: Array = d.get("kinds", [])
			banner("COMBO !  " + " + ".join(PackedStringArray(kinds)).to_upper(), Color(1.0, 0.85, 0.25), true)
			Sfx.play("chime", -2.0)
			if _view(ce) != null:
				_pulse(_view(ce).position, Color(1.0, 0.85, 0.3), 0.6)
			await _wait(0.35)
		"boss_phase":
			var be: Dictionary = d.get("entity", {})
			var bv: Node3D = _view(be)
			if vfx != null:
				vfx.dim(0.5, 0.6)
			var phase := int(d.get("phase",0))
			var title := "FURIE ! %s" % String(be.get("name","")).replace("☠ BOSS ","")
			if phase >= 2:
				title = "II · La colère de la forêt" if phase == 2 else "III · Dernier souffle"
				if bv:
					_bloom(bv,phase)
				Sfx.play("tharok",-2)
			banner(title, Color(1.0, 0.75, 0.25) if phase >= 2 else Color(1.0,0.25,0.2), true)
			Sfx.play("rumble", 0.0)
			_shake(0.3, 0.5)
			if bv != null:
				_pulse(bv.position, Color(1.0, 0.2, 0.15), 0.9)
				_pillar(bv.position, Color(1.0, 0.3, 0.2), 1.0)
				_float(bv, "RACINES" if phase >= 2 else "FURIE", Color(1.0, 0.3, 0.2), 44, true)
				_set_fury_aura(bv)
			await _wait(0.8)
		"orb_spawn", "orb_take":
			_sync_board_fx()
			var oc: Vector2i = (d.get("orb", {}) as Dictionary).get("pos", Vector2i(-1, -1))
			if _valid(oc):
				var ocol: Color = ORB_COLORS.get(String((d["orb"] as Dictionary).get("kind", "pa")), Color.WHITE)
				_pulse(cell_world(oc), ocol, 0.6)
				_burst(cell_world(oc) + Vector3(0.0, 0.6, 0.0), ocol, Color(1, 1, 1), 16, kind == "orb_take")
			Sfx.play("chime" if kind == "orb_take" else "whoosh", -4.0)
			await _wait(0.25)
		_:
			await _wait(0.05)


func _sync_labels() -> void:
	for v: Node3D in views.values():
		var e: Dictionary = v.get_meta("entity", {})
		if not e.is_empty():
			_update_label(v, e)


func _play_move(d: Dictionary) -> void:
	var e: Dictionary = d.get("entity", {})
	var v: Node3D = _view(e)
	if v == null:
		return
	var path: Array = d.get("path", [])
	if path.is_empty():
		return
	_set_moving(v, 1.0, path.size())
	# Une séquence continue conserve le temps résiduel aux changements de case.
	var tw := v.create_tween()
	for c: Vector2i in path:
		var to := cell_world(c)
		tw.tween_callback(_face_point.bind(v, to))
		tw.tween_property(v, "position", to, MOVE_STEP)
		tw.tween_callback(_footfall.bind(to))
	await tw.finished
	if is_instance_valid(v):
		_set_moving(v, 0.0)


func _footfall(at: Vector3) -> void:
	Sfx.step(-8.0)
	if GfxQuality.low() or vfx == null:
		return
	var dust := vfx.spr("poussiere_impact", 0.60, false, 0, true,
		Color(0.89, 0.75, 0.50, 0.50) if biome == "Désert" else Color(0.67, 0.73, 0.48, 0.42))
	if dust != null:
		dust.position = at
		var fade := dust.create_tween().set_parallel(true)
		fade.tween_property(dust, "position:y", at.y + 0.25, 0.21)
		fade.tween_property(dust, "scale", Vector3.ONE * 0.05, 0.21)
		fade.chain().tween_callback(dust.queue_free)


func _play_slide(d: Dictionary) -> void:
	var e: Dictionary = d.get("entity", {})
	var v: Node3D = _view(e)
	if v == null:
		return
	var to_c: Vector2i
	if d.has("to"):
		to_c = d["to"]
	else:
		var path: Array = d.get("path", [])
		to_c = path[path.size() - 1] if not path.is_empty() else game_manager.pos_of(e)
	var tw: Tween = create_tween()
	tw.tween_property(v, "position", cell_world(to_c), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	if bool(d.get("collided", false)):
		_role(v, "hit")
		Sfx.play("hit", -3.0)


func _play_cast(d: Dictionary) -> void:
	var caster: Dictionary = d.get("caster", {})
	var v: Node3D = _view(caster)
	if _trace_combat:
		_trace_step("cast" if v != null else "missing_caster_view", String(d.get("spell", "")))
	var to_c: Vector2i = d.get("to", Vector2i(-1, -1))
	var to_w: Vector3 = cell_world(to_c) if _valid(to_c) else (v.position if v != null else center_world())
	var col: Color = _kind_color(String(d.get("kind", "attack")), String(d.get("dtype", "phys")))
	var recipe := IsoSpellVfx.cast_recipe(d)
	var elem: String = recipe.element
	var palette := SpellFx.colors(elem)
	col = palette[0]
	var col2: Color = palette[1]
	var profile: String = recipe.profile
	var ranged: bool = recipe.ranged
	var floating: Node3D = null
	var style: String = recipe.style
	_last_elem[int(caster.get("uid", -1))] = elem
	var from_w: Vector3 = to_w + Vector3(0.0, 1.0, 0.0)
	if v != null:
		from_w = v.position + Vector3(0.0, float(v.get_meta("height", 2.0)) * 0.6, 0.0)
		_aura(v.position, col, 0.55)          # cercle lumineux sous le lanceur
		_face_point(v, to_w)
		var boss := bool(caster.get("boss", false)) and String(d.get("kind", "attack")) == "attack"
		if boss or style in IsoSpellVfx.BIG_STYLES or d.get("cells", []).size() >= 5:
			cam_action((v.position + to_w) * 0.5, 0.93 if boss else 0.95)
		if boss and vfx != null:
			vfx.telegraph([to_w], Color(1.0, 0.35, 0.08))
			vfx.glow(v.position + Vector3.UP, col, 3.8, 0.45)
			_pulse(v.position, Color.GOLD, 0.48)
		var melee: bool = not ranged and String(d.get("kind", "attack")) == "attack" and to_w.distance_to(v.position) > 0.5
		if melee:
			if vfx != null:
				vfx.ground_kick(v.position, biome)
			_lunge(v, to_w)
		elif profile == "levitate":
			floating = _body(v)
		elif profile != "flames" and style != "volley":
			_hop(v)
		var sheet := _body(v) as CombatSprite
		var gesture := "cast" if ranged or String(d.get("kind", "")) != "attack" else "attack"
		if sheet != null and d.get("kind") == "attack" and d.get("dtype") == "phys":
			gesture = "attack"
		if sheet != null and sheet.has_volley() and (style == "volley" or (style == "arrow" and d.get("cells", []).size() > 1)):
			gesture = "volley"
		var modular := _body(v) as AdvIsoActor
		if modular != null and modular.uses_modular_renderer() and d.get("kind") == "attack" and d.get("dtype") == "phys":
			gesture = "ranged" if ranged else "attack"
		var dur: float = _role(v, gesture, 1.0, String(d.get("spell", "")))
		var release := minf(0.38, dur * 0.55) if dur > 0.0 else 0.20
		if modular != null and modular.uses_modular_renderer():
			release = dur * 0.49
		if sheet != null:
			release = sheet.release_delay()
			from_w = v.position + sheet.weapon_tip(from_w - v.position)
			if not GfxQuality.low() and vfx != null:
				vfx.weapon_ribbon(sheet, v, col.lerp(col2, 0.3), release, melee)
		var height := float(v.get_meta("height", UNIT_H)) * AdvIsoActor.ISO_ACTOR_SCALE
		if floating != null:
			SpellFx.float_cast(floating, "position:y", height * SpellFx.LIFT_RATIO, release * 0.84)
		_trace_step("sound_request")
		Sfx.play("cast" if ranged else "swing", -3.0)
		if vfx != null:
			if profile != "":
				vfx.cast_fx(profile, v, height, release)
			elif ranged or String(d.get("kind", "attack")) != "attack":
				vfx.charge_fx(from_w, col, release)
			var tcells: Array = []
			for tc: Vector2i in d.get("cells", []):
				tcells.append(cell_world(tc))
			# Passe 02 (02) : télégraphe généralisé (IsoSpellVfx.telegraph_wanted) — toute zone
			# d'attaque ennemie (boss compris) et les grosses attaques de zone alliées.
			# Passe 02 (05) : anticipation mono-cible — la cible d'une attaque simple est marquée pendant le cast.
			if IsoSpellVfx.telegraph_wanted(String(d.get("kind", "attack")), String(caster.get("team", "")), boss, tcells.size(), style) \
					or (String(d.get("kind", "attack")) == "attack" and tcells.size() <= 1):
				vfx.telegraph(tcells if not tcells.is_empty() else [to_w], col)
		await _wait(release)
		if is_instance_valid(sheet) and is_instance_valid(v):
			from_w = v.position + sheet.weapon_tip(from_w - v.position)
		elif is_instance_valid(floating):
			from_w.y += floating.position.y
		if ranged and vfx != null:
			vfx.glow(from_w, col, 1.45, 0.18)
		if ranged and style == "lightning" and vfx != null:
			await _projectile(from_w, to_w + Vector3.UP, col)
		if ranged and style == "":
			_trace_step("projectile")
			await _projectile(from_w, to_w + Vector3(0.0, 1.0, 0.0), col)
	var cells: Array = d.get("cells", [])
	for c: Vector2i in cells:
		_pulse(cell_world(c), col, 0.55)
		_pulse(cell_world(c), col2, 0.35)
	# Passe 02 (12) : décor destructible (salles de donjon) — un sort de zone brise les accessoires proches.
	if cells.size() > 1 and decor_root != null:
		var pts: Array = []
		for c3: Vector2i in cells:
			pts.append(cell_world(c3))
		AdvIsoPiece.shatter_decor(decor_root, pts, col)
	var played := false
	if style != "" and vfx != null:
		var cw: Array = []
		for c: Vector2i in cells:
			cw.append(cell_world(c))
		cw = IsoSpellVfx.ordered_cells(cw, to_w if _valid(to_c) else null)
		_trace_step("vfx_attempt", style)
		played = await vfx.play(style, from_w, to_w, cw, col, col2, String(d.get("spell", "")))
	if is_instance_valid(floating):
		SpellFx.float_cast(floating, "position:y", 0.0, 0.19)
	if played:
		if String(d.get("kind", "")) in ["heal", "buff"]:
			_pillar(to_w, col2, 0.5)
		return
	# éclat à l'impact : gerbe d'étincelles de l'élément, colonne de lumière, petite secousse
	_burst(to_w + Vector3(0.0, 0.6, 0.0), col, col2, 26 if cells.size() > 1 else 18)
	if String(d.get("kind", "attack")) == "heal" or String(d.get("kind", "")) == "buff":
		_pillar(to_w, col2, 0.7)
	elif cells.size() > 1:
		_shake(0.12, 0.18)
	await _wait(0.12)


## Écho d'un sort de zone sur une balise du Chasseur : la zone s'allume puis l'effet du sort se rejoue
## dessus (Volée de flèches : les flèches tombent du ciel sur la zone répliquée).
func _play_beacon(d: Dictionary) -> void:
	var from_c: Vector2i = d.get("from", Vector2i(-1, -1))
	if not _valid(from_c):
		return
	var to_w: Vector3 = cell_world(from_c)
	var caster: Dictionary = d.get("caster", {})
	var sname: String = String(d.get("spell", ""))
	var elem: String = SpellFx.element_for(sname, String(d.get("dtype", "phys")), String(d.get("kind", "attack")))
	var col: Color = Color(1.0, 0.75, 0.3)
	var col2: Color = Color.WHITE
	if SpellFx.ELEMENTS.has(elem):
		col = SpellFx.ELEMENTS[elem]["col"]
		col2 = SpellFx.ELEMENTS[elem]["col2"]
	var cw: Array = [to_w]
	for c: Vector2i in d.get("cells", []):
		if c != from_c:
			cw.append(cell_world(c))
	# la balise s'illumine, la zone répliquée est annoncée au sol
	_pillar(to_w, Color(1.0, 0.8, 0.3), 0.6)
	_pulse(to_w, Color(1.0, 0.8, 0.3), 0.7)
	if vfx != null:
		vfx.telegraph(cw, col)
	Sfx.play("chime", -6.0)
	await _wait(0.22)
	var style: String = IsoSpellVfx.style_for(sname, String(d.get("kind", "attack")), String(d.get("dtype", "phys")), true, String(caster.get("classe", "")))
	if not IsoSpellVfx.can_play_style(style):
		style = ""
	if style != "" and vfx != null:
		var sky: Vector3 = to_w + Vector3(0.8, 6.0, -0.8)
		await vfx.play(style, sky, to_w, cw, col, col2, sname)
	else:
		for p: Vector3 in cw:
			_burst(p + Vector3(0.0, 0.6, 0.0), col, col2, 10)
		await _wait(0.15)


func _play_damage(d: Dictionary) -> void:
	var t: Dictionary = d.get("target", {})
	var v: Node3D = _view(t)
	if v == null:
		_trace_step("missing_target_view")
		return
	var crit: bool = bool(d.get("crit", false))
	var dtype: String = String(d.get("dtype", "phys"))
	var dot: bool = dtype == "dot"
	var at: Dictionary = d.get("attacker", {})
	var el: String = String(_last_elem.get(int(at["uid"]), "physical")) if at.has("uid") else "physical"
	if dot:
		el = "poison"
	elif dtype == "fall":
		el = "earth"
	var amount: int = int(d.get("amount", 0))
	var weight: float = SpellFx.hit_weight(amount, int(t.get("max_pv", 0)))
	# Garder un plancher lisible sur mobile et limiter les grands nombres en vue iso.
	var size: int = clampi(SpellFx.dmg_size(weight, false) + 6, 36, 46) + (10 if crit else 0)
	var palette: Array = SpellFx.colors(el)
	if not dot and not GfxQuality.low() and (crit or weight >= SpellFx.HEAVY_HIT or el in ["fire", "lightning", "ice"]):
		_impact_light(v.position, palette[0], crit)
	var fatal: bool = int(d.get("pv_after", 1)) <= 0 and _is_fighter(t)
	_trace_step("damage_text")
	_float(v, ("-%d !" if crit else "-%d") % amount, SpellFx.dmg_color(el, dtype), size, not dot, crit)
	if bool(d.get("back", false)) and not dot:
		_float(v, "Dans le dos !", Color(1.0, 0.7, 0.3), 28)   # Passe 02 (05) : même libellé et même teinte qu'en 2D
	if bool(d.get("combo", false)):
		_float(v, "COMBO", Color(1.0, 0.85, 0.25), 30)
	if dot:
		# Passe 02 (05) : compteur lisible des sources actives (« poison ×2 ») au-dessus de la cible.
		var dots: int = Combat.dot_sources(t)
		if dots > 1:
			_float(v, "☠ ×%d" % dots, Color(0.85, 0.5, 1.0), 24)
	if fatal:
		_trace_step("fatal")
		_trace_step("sound_request")
		Sfx.play("crit" if crit else "hit", -2.0 if crit else -4.0)
		Sfx.impact(el)   # Passe 02 (05) : texture sonore de l'impact par élément
		await _fatal_blow(v, t, el)
		return
	_role(v, "hit", SpellFx.hit_strength(weight, crit, dot))
	_flash(v)
	if not dot:
		_knockback(v, d.get("attacker", {}), 0.49 if crit else 0.24 + weight * 0.18)
		if crit or weight >= SpellFx.HEAVY_HIT:
			cam_punch(0.02 if crit else 0.012)
		if vfx != null:
			if crit or weight >= SpellFx.HEAVY_HIT:
				vfx.ground_kick(v.position, biome)
				vfx.hit_stop(0.07 if crit else 0.05)
			vfx.impact_elem(v.position + Vector3(0.0, float(v.get_meta("height", 2.0)) * 0.55, 0.0), el, crit)
			if bool(at.get("boss", false)):
				_pulse(v.position, Color.ORANGE, 0.45)
				_shake(0.15, 0.20)
	_burst(v.position + Vector3(0.0, float(v.get_meta("height", 2.0)) * 0.55, 0.0), palette[0], Color(1.0, 0.84, 0.32) if crit else palette[1], 6 if dot else (22 if crit else 12), dot)
	if crit:
		_shake(0.22, 0.25)
	_update_hp(v, t, int(d.get("pv_after", t.get("current_pv", 0))))
	_trace_step("sound_request")
	Sfx.play("hit", -2.0 if crit else -4.0)
	Sfx.impact(el)   # Passe 02 (05) : texture sonore de l'impact par élément
	await _wait(0.28 if crit else 0.18)


## Créature qui compte (héros, monstre) : pas les mécanismes, invocations de terrain, balises.
func _is_fighter(e: Dictionary) -> bool:
	return SpellFx.is_fighter(e)


## Coup fatal : arrêt sur image, ralenti, écran assombri et « K.O. » qui claque au-dessus de la victime.
## Aucun mouvement de caméra (coûteux sur mobile).
func _fatal_blow(v: Node3D, e: Dictionary, element: String = "physical") -> void:
	_role(v, "hit")
	_flash(v)
	var h: float = float(v.get_meta("height", 2.0))
	_update_hp(v, e, 0)
	var palette := SpellFx.colors(element)
	var at := v.position + Vector3.UP * h * 0.55
	if vfx != null:
		vfx.dim(0.55, 0.45)
		vfx.impact_elem(at, element, true)
	_burst(at, palette[0], palette[1], 16 if GfxQuality.low() else 34)
	_pulse(v.position, palette[0], 0.7)
	Sfx.play("boom", -3.0)
	SpellFx.knockout_iso(self, v.position + Vector3.UP * h * 0.66, element)
	# Déc. 2026 : SlowMo (plusieurs K.O. à la fois ne laissent plus le combat au ralenti)
	SlowMo.pulse(0.06, 0.14)                            # arrêt sur image
	SlowMo.pulse(0.3, 0.59)                             # puis ralenti
	await get_tree().create_timer(0.14, true, false, true).timeout
	if not is_inside_tree():
		return
	_shake(0.25, 0.3)


## Un seul maillage par stade, partagé entre combats. La ramure s'ouvre
## autour des épaules du boss et laisse le centre et la jauge dégagés.
func _bloom(v: Node3D, phase: int) -> void:
	var old := v.get_node_or_null("SylveHalo")
	if old:
		v.remove_child(old)
		old.queue_free()
	var art := SylveSculpture.new()
	var count := 12 if phase == 2 else 18
	var hue := art.SAP if phase == 2 else art.HEART
	var halo := art._part(v,"Bourgeons%d" % phase,func():
		for i in count:
			var a := TAU*i/count
			var axis := Vector3(cos(a),0,sin(a))
			var side := Vector3(-axis.z,0,axis.x)
			var stem := axis*0.55
			var reach := axis*(0.29 if phase == 2 else 0.39)+Vector3.UP*(0.14 if i%2 else 0.33)
			var leaf := art.JADE if i%2 else hue
			art._leaf(stem,reach,0.095,leaf)
			art.rod(stem,stem+reach,0.019,art.GOLD,0.008,5)
			if phase == 3:
				art._leaf(stem+reach*0.40,side*0.134+reach*0.33,0.056,art.HONEY_GOLD)
			art.jewel(stem+reach,Vector3(0.036,0.072,0.036),hue))
	halo.name = "SylveHalo"
	halo.position.y = UNIT_H*0.49
	halo.scale = Vector3.ONE*0.24
	halo.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(halo,"scale",Vector3.ONE,0.53)
	halo.create_tween().set_loops().tween_property(halo,"rotation:y",TAU,8.0).from(0.0)


## Boss en furie : halo rouge permanent sous ses pieds.
func _set_fury_aura(v: Node3D) -> void:
	var ring: MeshInstance3D = v.get_node_or_null("Ring")
	if ring == null or v.has_meta("fury"):
		return
	v.set_meta("fury", true)
	var aura := MeshInstance3D.new()
	aura.mesh = ring.mesh
	var m := (ring.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.18, 0.1, 0.9)
	aura.material_override = m
	aura.position.y = 0.055
	aura.name = "Fury"
	v.add_child(aura)
	var tw: Tween = aura.create_tween().set_loops()
	tw.tween_property(aura, "scale", Vector3.ONE * 1.5, 0.6)
	tw.tween_property(aura, "scale", Vector3.ONE * 1.05, 0.6)


func _play_death(d: Dictionary) -> void:
	var e: Dictionary = d.get("entity", {})
	var v: Node3D = _view(e)
	if v == null:
		return
	v.set_meta("dying", true)
	if e.has("tharok_phase"):
		var halo := v.get_node_or_null("SylveHalo") as Node3D
		if halo:
			var fall := halo.create_tween().set_parallel()
			fall.tween_property(halo,"position:y",0.0,0.55)
			fall.tween_property(halo,"scale",Vector3(1.36,0.02,1.36),0.55)
		_pulse(v.position,Color("7dffba"),1.1)
		Sfx.play("chime",-1.0)
	var dur: float = _role(v, "dead")
	Sfx.play("death", -3.0)
	var lbl: Label3D = v.get_node_or_null("HP")
	if lbl != null:
		lbl.visible = false
	var over: Node3D = v.get_node_or_null("Over")
	if over != null:
		over.visible = false
	for nm: String in ["Ring", "Facing", "Fury"]:
		var gn: Node3D = v.get_node_or_null(nm)
		if gn != null:
			gn.visible = false
	await _wait(maxf(0.5, minf(dur, 1.0)))
	var tw: Tween = create_tween()
	tw.tween_property(v, "position:y", -0.6, 0.6)
	tw.tween_callback(func() -> void:
		views.erase(int(e.get("uid", -1)))
		v.queue_free())


func _update_hp(v: Node3D, e: Dictionary, pv: int) -> void:
	var lbl: Label3D = v.get_node_or_null("HP")
	if lbl != null:
		lbl.text = _order_text(e)
	v.set_meta("pv_shown", pv)
	_refresh_overhead(v, e)


func _kind_color(kind: String, dtype: String) -> Color:
	if kind == "heal":
		return Color(0.5, 1.0, 0.55)
	if kind == "buff":
		return Color(1.0, 0.9, 0.45)
	if kind == "summon":
		return Color(0.6, 1.0, 0.75)
	return Color(0.65, 0.75, 1.0) if dtype == "mag" else Color(1.0, 0.75, 0.45)


# ── petits effets ─────────────────────────────────────────────────────

func _float(v: Node3D, txt: String, col: Color, size: int, pop: bool = false, crit: bool = false) -> void:
	if txt == "":
		return
	var l := Label3D.new()
	l.text = txt
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0016
	l.font_size = roundi(size * (1.44 if pop else 1.0))
	l.outline_size = 21 if pop else 12
	l.modulate = col
	l.outline_modulate = Color(0.45, 0.25, 0.0, 0.98) if crit else Color(0.1, 0.02, 0.0, 0.95)
	l.render_priority = 10
	add_child(l)
	var h: float = float(v.get_meta("height", 2.0))
	# plusieurs nombres sur la même unité : ils s'empilent au lieu de se chevaucher
	var lane := SpellFx.float_lane(SpellFx.float_slot(v, l))
	var right := _cam.basis.x if _cam != null else Vector3.RIGHT.rotated(Vector3.UP, AdvIsoWorld.CAM_YAW)
	var up := _cam.basis.y if _cam != null else Vector3.UP
	var unit := _cam.size / 20.0 if _cam != null else 1.0
	l.position = v.position + Vector3.UP * h + (right * lane.x * 1.45 + up * (1.10 - lane.y * 1.65)) * unit
	var life: float = 1.0
	if pop:     # façon Dofus : le nombre jaillit en blanc, grossit, puis prend sa couleur et reste lisible
		l.pixel_size = 0.00235
		l.modulate = Color(1, 1, 1)
		var tp: Tween = create_tween()
		tp.tween_property(l, "pixel_size", 0.0019, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tp.parallel().tween_property(l, "modulate", col, 0.18).set_delay(0.06)
		life = 1.35
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.55, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(life - 0.35)
	tw.chain().tween_callback(l.queue_free)


## Recul de la cible à l'impact, à l'opposé de l'attaquant, puis retour.
func _knockback(v: Node3D, attacker: Dictionary, dist: float) -> void:
	var b: Node3D = _body(v)
	if b == null:
		return
	var av: Node3D = _view(attacker) if not attacker.is_empty() else null
	var dir: Vector3 = (v.position - av.position) if av != null else Vector3.ZERO
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var entity: Dictionary = v.get_meta("entity", {})
	var heavy: bool = bool(entity.get("boss", false)) or entity.get("classe") in ["Tank", "Troll", "Golem"]
	var light: bool = entity.get("classe") in ["Chasseur", "Assassin", "Loup"]
	dir = dir.normalized() * dist * (0.56 if heavy else (1.14 if light else 1.0))
	if not b.has_meta("kb_base"):
		b.set_meta("kb_base", b.position)
	var base: Vector3 = b.get_meta("kb_base")
	var prior := b.get_meta("recoil", null) as Tween if b.has_meta("recoil") else null
	if prior != null and prior.is_valid():
		prior.kill()
	var tw := b.create_tween()
	b.set_meta("recoil", tw)
	tw.tween_property(b, "position", base + dir + Vector3.UP * (0.12 if light else 0.0), 0.09 if heavy else 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position", base, 0.25 if heavy else 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: b.remove_meta("recoil"))


## Les sols peints ne reçoivent pas les lumières 3D. Un disque additif limité
## au sol éclaire l’impact sans recouvrir les silhouettes ni la barre de vie.
func _impact_light(p: Vector3, col: Color, crit: bool) -> void:
	var pool := _glow_quad(Color(col, 0.62), 4.7 if crit else 3.2)
	var mat := pool.material_override as StandardMaterial3D
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.no_depth_test = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 1
	pool.rotation.x = -PI * 0.5
	pool.position = p + Vector3.UP * 0.074
	pool.scale = Vector3.ONE * 0.3
	add_child(pool)
	var tw := pool.create_tween().set_parallel(true)
	tw.tween_property(pool, "scale", Vector3.ONE, 0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(pool.queue_free)


func _pulse(p: Vector3, col: Color, life: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(STEP, STEP)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _ring_texture()
	m.albedo_color = col
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 3
	mi.material_override = m
	mi.position = p + Vector3(0.0, 0.06, 0.0)
	add_child(mi)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 2.2, life)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)


func _projectile(from: Vector3, to: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.3)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.5
	mi.material_override = m
	mi.position = from
	add_child(mi)
	var halo: MeshInstance3D = _glow_quad(col, 1.3)
	mi.add_child(halo)
	var dist: float = from.distance_to(to)
	var dur: float = clampf(dist / 14.0, 0.15, 0.5)
	var last: Array = [0.0]
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var p: Vector3 = from.lerp(to, t)
		p.y += sin(t * PI) * minf(1.6, dist * 0.18)
		mi.position = p
		# traînée : petits halos qui s'éteignent derrière le projectile
		if t - float(last[0]) > 0.06:
			last[0] = t
			var tr: MeshInstance3D = _glow_quad(col, 0.75)
			tr.position = p
			add_child(tr)
			var tt: Tween = create_tween().set_parallel(true)
			tt.tween_property(tr, "scale", Vector3.ONE * 0.2, 0.3)
			tt.tween_property(tr.material_override, "albedo_color:a", 0.0, 0.3)
			tt.chain().tween_callback(tr.queue_free), 0.0, 1.0, dur)
	await tw.finished
	mi.queue_free()


func _flash(v: Node3D) -> void:
	var b: Node3D = _body(v)
	if b == null:
		return
	if vfx != null and not GfxQuality.low():
		vfx.glow(v.position + Vector3.UP * float(v.get_meta("height", 2.0)) * 0.54, Color.WHITE, 1.85, 0.095)
	if b.has_meta("flash"):
		var prior: Tween = b.get_meta("flash")
		if prior.is_valid():
			prior.kill()
	else:
		b.set_meta("rest_scale", b.scale)
	var rest: Vector3 = b.get_meta("rest_scale")
	var tw := b.create_tween()
	b.set_meta("flash", tw)
	tw.tween_property(b, "scale", rest * Vector3(1.05, 0.95, 1.05), 0.06)
	tw.tween_property(b, "scale", rest, 0.12)
	tw.tween_callback(func() -> void: b.remove_meta("flash"))


# ── effets « flashy » : halos, gerbes, colonnes de lumière, secousse, barrières ──

static var _glow_tex: Texture2D = null


## Halo rond et doux (texture radiale générée une fois), toujours face à la caméra, additif.
func _glow_quad(col: Color, size: float) -> MeshInstance3D:
	if _glow_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in range(64):
			for x: int in range(64):
				var r: float = Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a: float = clampf(1.0 - r, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		_glow_tex = ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _glow_tex
	m.albedo_color = col
	m.no_depth_test = true
	m.render_priority = 6
	mi.material_override = m
	return mi


## Cercle lumineux qui s'élargit sous un personnage (lancement d'un sort).
func _aura(p: Vector3, col: Color, life: float) -> void:
	_pulse(p, col.lightened(0.2), life)
	var g: MeshInstance3D = _glow_quad(col, 2.2)
	g.position = p + Vector3(0.0, 0.9, 0.0)
	add_child(g)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(g.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(g.queue_free)


## Gerbe d'étincelles (halos qui jaillissent puis retombent). up : elles montent (soins).
func _burst(p: Vector3, col: Color, col2: Color, n: int, up: bool = false) -> void:
	var flash: MeshInstance3D = _glow_quad(col2, 2.6)
	flash.position = p
	add_child(flash)
	var tf: Tween = create_tween().set_parallel(true)
	tf.tween_property(flash, "scale", Vector3.ONE * 1.6, 0.25)
	tf.tween_property(flash.material_override, "albedo_color:a", 0.0, 0.25)
	tf.chain().tween_callback(flash.queue_free)
	for i: int in range(clampi(roundi(n * GfxQuality.density()), 1, 36)):
		var sp: MeshInstance3D = _glow_quad(col if i % 3 else col2, randf_range(0.22, 0.42))
		sp.position = p
		add_child(sp)
		var a: float = randf() * TAU
		var dir := Vector3(cos(a), randf_range(0.6, 1.6) if up else randf_range(-0.2, 1.2), sin(a)).normalized()
		var dist: float = randf_range(0.8, 1.9)
		var life: float = randf_range(0.35, 0.65)
		var to: Vector3 = p + dir * dist + (Vector3(0.0, 1.2, 0.0) if up else Vector3(0.0, -0.4, 0.0))
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(sp, "position", to, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp.material_override, "albedo_color:a", 0.0, life).set_delay(life * 0.35)
		tw.chain().tween_callback(sp.queue_free)


## Colonne de lumière (soins, renforcements).
func _pillar(p: Vector3, col: Color, life: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.6
	cm.height = 3.2
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, 0.55)
	m.render_priority = 5
	mi.material_override = m
	mi.position = p + Vector3(0.0, 1.6, 0.0)
	mi.scale = Vector3(0.3, 1.0, 0.3)
	add_child(mi)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 1.0, 1.0), life * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_delay(life * 0.3)
	tw.chain().tween_callback(mi.queue_free)


var _shake_tw: Tween = null
var _shake_base: Vector3 = Vector3.ZERO
var _shake_amt: float = 0.0


## Petite secousse de la caméra (coups critiques, sorts de zone).
func _shake(amount: float, dur: float) -> void:
	if not GfxQuality.spell_camera() or _cam == null:
		return
	# une secousse en cours est remplacée : on repart toujours de la position de repos (pas de dérive)
	# secousse sur le décalage d'objectif (h/v_offset) : n'interfère pas avec les travellings de la caméra
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
		amount = maxf(amount, _shake_amt)
	_shake_amt = amount
	var tw: Tween = create_tween()
	_shake_tw = tw
	var n: int = 6
	for i: int in range(n):
		var k: float = amount * (1.0 - float(i) / float(n))
		tw.tween_property(_cam, "h_offset", randf_range(-k, k), dur / float(n))
		tw.parallel().tween_property(_cam, "v_offset", randf_range(-k, k), dur / float(n))
	tw.tween_property(_cam, "h_offset", 0.0, dur / float(n))
	tw.parallel().tween_property(_cam, "v_offset", 0.0, dur / float(n))


## Barrières électriques du Couplage (Artificier) : arcs crépitants d'un mécanisme à l'autre et cases de la
## barrière qui palpitent (même règle que GameManager.barriers()). Redessinées à chaque image.
var _bar_root: Node3D = null
var _bar_t: float = 0.0


var _ord_t: float = 0.0


var _decl_t: float = 0.0


func _process(delta: float) -> void:
	_bar_t += delta
	_pulse_t += delta
	_pulse_active(_pulse_t)
	_ord_t += delta
	_decl_t += delta
	_deploy_tick()
	if _ord_t > 0.4:          # numéros d'ordre : attribués par la timeline, mis à jour régulièrement
		_ord_t = 0.0
		_sync_labels()
	if _decl_t > 0.12:
		_decl_t = 0.0
		_declutter_bars()
	if game_manager == null or not game_manager.has_method("barriers"):
		return
	var bars: Array = game_manager.barriers()
	if bars.is_empty():
		if _bar_root != null:
			_bar_root.queue_free()
			_bar_root = null
		return
	if _bar_root == null:
		_bar_root = Node3D.new()
		_bar_root.name = "Barrieres"
		add_child(_bar_root)
	# on ne recrée les nœuds que toutes les ~0,06 s (crépitement)
	if fmod(_bar_t, 0.06) > delta:
		return
	for c: Node in _bar_root.get_children():
		c.queue_free()
	for b: Dictionary in bars:
		var ally: bool = String(b["team"]) == "player"
		var col: Color = Color(0.45, 0.85, 1.0) if ally else Color(1.0, 0.45, 0.35)
		for c: Vector2i in b["cells"]:
			var pulse: float = 0.5 + 0.5 * sin(_bar_t * 6.0 + float(c.x + c.y))
			var g: MeshInstance3D = _glow_quad(Color(col.r, col.g, col.b, 0.35 + 0.25 * pulse), 1.6)
			g.position = cell_world(c) + Vector3(0.0, 0.7, 0.0)
			_bar_root.add_child(g)
		var a: Vector3 = cell_world(Vector2i(int(b["a"]["x"]), int(b["a"]["y"]))) + Vector3(0.0, 1.0, 0.0)
		var z: Vector3 = cell_world(Vector2i(int(b["b"]["x"]), int(b["b"]["y"]))) + Vector3(0.0, 1.0, 0.0)
		var side: Vector3 = (z - a).cross(Vector3.UP).normalized()
		for k: int in range(3):
			var n: int = maxi(6, int(a.distance_to(z) / 0.45))
			for i: int in range(n + 1):
				var f: float = float(i) / float(n)
				var j: float = 0.0 if i == 0 or i == n else randf_range(-0.28, 0.28)
				var p: Vector3 = a.lerp(z, f) + side * j + Vector3(0.0, randf_range(-0.2, 0.2) + 0.25 * float(k) - 0.25, 0.0)
				var dot: MeshInstance3D = _glow_quad(Color(1, 1, 1, 0.95) if k == 1 else col, 0.32 if k == 1 else 0.5)
				dot.position = p
				_bar_root.add_child(dot)
		for end: Vector3 in [a, z]:
			var e: MeshInstance3D = _glow_quad(col.lightened(0.3), 1.1)
			e.position = end
			_bar_root.add_child(e)


## Numéro d'ordre de jeu d'un combattant (attribué par la timeline) ; « · » tant qu'il n'est pas connu.
func _order_text(e: Dictionary) -> String:
	var o: int = int(e.get("ord", 0))
	return str(o) if o > 0 else ""
