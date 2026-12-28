class_name Prop
extends Node2D
## Prop.gd — Obstacles et végétation de l'aire de combat (arbres, rochers...).
##
## Depuis la V6, les obstacles sont dessinés par BattleScenery.draw_prop, exactement comme le
## décor du rebord : même palette, mêmes ombres douces, même langage graphique pour tous les
## biomes (arbres feuillus / pins enneigés / cactus et palmiers / piliers de donjon...).
## L'origine est au pied de l'objet.

var kind: String = "tree"
var barrel_cell := Vector2i(-1, -1)
var break_hint := false
var _barrel_tex: Texture2D
var seed_value: int = 0
var biome: String = "Forêt"
var _sway: float = 0.0
var _draw_kind: String = "tree"
var _scale: float = 1.0
var _t: float = 0.0
var _redraw_acc: float = 0.0


func setup(k: String, cell: Vector2i, b: String = "Forêt") -> void:
	kind = k
	if kind == SylveEncounter.BARRELS:
		barrel_cell = cell
		_barrel_tex = load(SylveEncounter.BARREL_TEXTURE)
		set_process(false)
		return
	biome = b
	seed_value = cell.x * 31 + cell.y * 57
	_sway = float(seed_value % 10) * 0.6
	var v: int = absi(seed_value) % 3
	if Nations.is_new(biome):
		var inf: Dictionary = Nations.info(biome)
		_draw_kind = String(inf["obs_tree"]) if kind == "tree" else String(inf["obs_rock"])
		_scale = [1.15, 1.25, 1.2][v] if kind == "tree" else [1.35, 1.5, 1.4][v]
		set_process(true)
		return
	if kind == "tree":
		match biome:
			"Montagne":
				_draw_kind = "pine"
				_scale = [1.15, 1.3, 1.22][v]
			"Désert":
				_draw_kind = "cactus" if v != 1 else "palm"
				_scale = [1.3, 1.25, 1.3][v]
			"Donjon":
				_draw_kind = "stone_pillar" if v != 2 else "torch"
				_scale = 1.2
			_:
				_draw_kind = "big_tree" if v == 1 else "tree"
				_scale = [1.18, 0.9, 1.3][v]
	else:
		match biome:
			"Montagne":
				_draw_kind = "rock_snow"
			"Désert":
				_draw_kind = "sand_pillar" if v == 0 else "rock"
			"Donjon":
				_draw_kind = "rubble" if v != 1 else "crate"
			_:
				_draw_kind = "rock"
		_scale = [1.35, 1.5, 1.4][v]
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if kind == "tree" or _draw_kind == "torch":
		rotation = sin(_t * 1.25 + _sway) * 0.014
	# V58 : le décor n'a pas besoin d'être redessiné à chaque image (flammes/lueurs à ~15 i/s)
	_redraw_acc += delta
	if _redraw_acc >= 0.066:
		_redraw_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if kind == SylveEncounter.BARRELS:
		draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 44.0, Color(0.08, 0.05, 0.02, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(_barrel_tex, Rect2(-44, -68, 88, 79), false)
		if break_hint:
			var font := ThemeDB.fallback_font
			draw_string_outline(font, Vector2(-60, -74), "Briser", HORIZONTAL_ALIGNMENT_CENTER, 120, 21, 6, Color.BLACK)
			draw_string(font, Vector2(-60, -74), "Briser", HORIZONTAL_ALIGNMENT_CENTER, 120, 21, Color("#ffda67"))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 3
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_scale, _scale))
	BattleScenery.draw_prop(self, _draw_kind, BattleScenery.pal(biome), biome, rng, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
