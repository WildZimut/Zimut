class_name IsoSpellVfx
extends Node3D
## IsoSpellVfx.gd — Effets de sorts « qui claquent » du combat iso (mode Aventure) : sprites dessinés
## (assets/vfx_combat, issus de prompts_sprites/effets_combat via tools/vfx_combat.py) animés par code :
## rocher qui tombe, météore, explosion, éclairs, plante carnivore qui croque, ronces, cristaux, glace,
## bouclier lancé, flèches, coup de lame, poison, feuilles, ombre, rayon sacré, vague, bulle, glyphe.
## Chaque style est une famille ; un sort y est rangé par mots-clés de son nom (style_for).

const Accents := preload("res://scripts/SpellAccents.gd")
const DIR := "res://assets/vfx_combat/"
## Même garde-fou que le lecteur tactique : ces familles sont remplacées par le repli générique en Économie.
const ECONOMY_DISABLED_STYLES := ["meteor", "quake", "hammer", "tornado", "explosion"]
## Sorts « spectaculaires » : la scène s'assombrit un instant pour que les effets lumineux ressortent.
const BIG_STYLES := ["meteor", "quake", "hammer", "holy", "angel", "plant", "explosion", "lightning", "rock"]
## Son de chaque famille (synthétisés dans Sfx), joué au lancement de l'effet (l'impact a son propre son).
const STYLE_SFX := {
	"fireball": "whoosh", "magnet": "magic", "rock": "rumble", "meteor": "whoosh", "explosion": "boom", "quake": "rumble", "lightning": "zap", "plant": "crunch",
	"roots": "crunch", "crystal": "ice", "ice": "ice", "shield": "whoosh", "arrow": "whoosh", "volley": "whoosh", "slash": "slash",
	"poison": "splash", "leaves": "whoosh", "shadow": "magic", "holy": "chime", "wave": "splash", "heal": "chime",
	"bubble": "buff", "glyph": "magic", "hammer": "whoosh", "tornado": "whoosh", "dagger": "whoosh", "orb": "magic",
	"angel": "chime", "bullet": "slash", "shock": "boom", "trap": "crunch", "banner": "buff",
}
const FX_SCALE := 1.25         # tous les sprites d'effet un peu plus grands (lisibles au zoom de combat)
const MAX_CELLS := 9           # au-delà, on n'anime qu'une partie des cases d'une zone (lisibilité, perf)


## Passe 02 (02) : télégraphe pré-impact généralisé, partagé par les deux vues (Tactique et ISO).
## Toute zone d'attaque ENNEMIE est marquée avant l'impact (boss compris, même mono-case) ;
## pour les alliés, on garde le marquage des zones multi-cases et des familles spectaculaires.
## Aucune règle de jeu : le marquage reste visuel (l'annonce complète [annonce] est inchangée).
static func telegraph_wanted(kind: String, caster_team: String, boss: bool, cell_count: int, style: String) -> bool:
	if String(kind) != "attack":
		return false
	if boss or cell_count > 1 or String(caster_team) == "enemy":
		return true
	return style in BIG_STYLES

## [style, mots-clés (sans accents)] — l'ordre compte : premier trouvé.
const STYLES: Array = [
	["hammer", ["marteau", "colosse", "ecrasant", "sentence"]],
	["tornado", ["tornade", "tourbillon", "cyclone", "tempete de sable", "bourrasque"]],
	["plant", ["etreinte vegetale", "ronces mortelles", "racines etrangleuses", "rage de la foret", "eveil de la foret",
		"fureur de la nature", "plante"]],
	["leaves", ["feuille", "petale", "graine"]],
	["holy", ["sacre", "rayon", "jugement", "divin", "celeste", "lumiere", "solaire", "aube", "aurore"]],
	["fireball", ["boule de feu"]],
	["meteor", ["meteor", "tempete de feu", "apocalypse", "colere des elements"]],
	["shock", ["onde de choc"]],
	["trap", ["piege a loup", "machoire"]],
	["quake", ["seisme", "sismique", "tremblement", "fracture", "grondement", "tellurique", "eruption", "cataclysme"]],
	["rock", ["avalanche", "eboulement", "fracas", "rocher", "caillou", "marteau", "ecrasement", "pierre"]],
	["crystal", ["pointe de roc", "cristal", "ambre", "gres"]],
	["ice", ["glace", "gel", "givre", "blizzard", "nova"]],
	["lightning", ["eclair", "foudre", "foudroi", "tonnerre", "chaine", "orage", "barriere", "couplage", "etincelle"]],
	["explosion", ["explosion", "explosif", "bombe", "mine", "fragmentation", "charge a", "grenade", "artifice", "roquette",
		"artillerie", "canon", "obus", "flamme", "feu"]],
	["poison", ["poison", "venin", "spore", "nuee", "toxique"]],
	["roots", ["ronce", "racine", "lierre", "epine", "fouet", "entrave", "liane"]],
	["shield", ["lancer de bouclier"]],
	["shadow", ["ombre", "d'ame", "mortel", "voile", "fatale", "malediction", "spectral"]],
	["bullet", ["pistolet", "fusil", "mitraill", "plomb", "balle", "grappin mecanique", "ressort"]],
	["wave", ["vague", "eau", "maree", "tsunami", "sirene"]],
]
const BUBBLE_WORDS := ["protection", "rempart", "egide", "garde", "mur de", "barriere", "ecorce", "armure",
	"bouclier", "bastion", "immun", "volonte", "bulle"]
const BANNER_WORDS := ["cri de guerre", "soif de sang", "appel de la meute", "moral", "fureur", "colere", "rage", "inspiration"]
const SHELL_WORDS := ["roquette", "canon", "artillerie", "obus", "mortier"]
const ANGEL_WORDS := ["resurrection", "renaissance", "intervention divine", "ange", "grace supreme"]
const ARROW_WORDS := ["tir", "fleche", "volee", "javelot", "carreau", "salve", "pluie", "averse", "trait"]
const SHOOTERS := ["Chasseur", "Artificier"]
const CASTERS := ["Mage", "Invocateur", "Druide", "Heal", "Sylvain", "Géomancien", "Magnétiseur"]

static var _tex: Dictionary = {}
static var _shaders: Dictionary = {}

var view: Node = null               # IsoGridView (cell_world, _cam, _shake, _glow_quad, _burst)
var _stopping: bool = false


# ═══════════════════════════════════════════════════════════════════════
#  Choix du style
# ═══════════════════════════════════════════════════════════════════════

static func norm(s: String) -> String:
	var out: String = s.to_lower()
	for pair: Array in [["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["à", "a"], ["â", "a"], ["î", "i"], ["ï", "i"],
			["ô", "o"], ["û", "u"], ["ù", "u"], ["ç", "c"], ["œ", "oe"], ["’", "'"]]:
		out = out.replace(pair[0], pair[1])
	return out


## Famille d'effet d'un sort. kind : attack / heal / buff / debuff / summon / glyph / trap…
static func style_for(spell_name: String, kind: String, dtype: String, ranged: bool, classe: String = "") -> String:
	if classe == "Chasseur" and kind == "attack" and norm(spell_name) in [
			"volee de fleches", "pluie de fleches", "averse ardente",
			"deluge de plomb", "fleches incendiaires", "deluge"]:
		return "volley"
	if classe == "Magnétiseur" and kind in ["attack", "debuff"]:
		return "magnet"
	var st: String = _style(spell_name, kind, dtype, ranged)
	if st == "arrow" and not SHOOTERS.has(classe) and classe != "":
		var n: String = norm(spell_name)
		var named: bool = false
		for w: String in ARROW_WORDS:
			named = named or n.contains(w)
		if classe == "Assassin":
			return "slash" if n.contains("danse") else "dagger"
		if CASTERS.has(classe):
			return "orb"
		if not named:
			return "slash"     # Tank : Charge, Ruée, Balayage… (coups au corps à corps de zone ou en élan)
	return st


## Une seule recette pour les événements émis par GameManager, quel que soit
## le plateau : même préparation, classification, palette et repli Économie.
static func cast_recipe(event: Dictionary) -> Dictionary:
	var caster: Dictionary = event.get("caster", {})
	var spell := String(event.get("spell", ""))
	var kind := String(event.get("kind", "attack"))
	var dtype := String(event.get("dtype", "phys"))
	var profile := SpellFx.cast_profile(caster, spell, kind, dtype)
	var ranged := bool(event.get("ranged", false)) or profile in ["flames", "levitate"]
	var style := style_for(spell, kind, dtype, ranged, String(caster.get("classe", "")))
	ranged = ranged or style == "volley"
	var element := SpellFx.element_for(spell, dtype, kind)
	return {"profile": profile, "ranged": ranged, "style": style if can_play_style(style) else "", "raw_style": style, "element": element}


## Priorité à la vraie case visée, pas à l'ordre de parcours de la zone.
static func ordered_cells(cells: Array, target: Variant = null) -> Array:
	var result: Array = []
	if target != null:
		result.append(target)
	for cell: Variant in cells:
		if not result.has(cell):
			result.append(cell)
	return result


## Paramètres communs des projectiles (en mètres de jeu). Le plateau 2D
## convertit les distances/hauteurs projetées en pixels.
const ARROW_LAUNCH_TIME := 0.14
const ARROW_RAIN_DELAY := 0.03
const ARROW_RAIN_TIME := 0.30

static func arrow_flight_duration(distance_m: float) -> float:
	return clampf(distance_m / 20.0, 0.16, 0.32)

static func arrow_flight_lift(distance_m: float) -> float:
	return minf(1.2, distance_m * 0.12)

static func orb_flight_duration(distance_m: float) -> float:
	return clampf(distance_m / 14.0, 0.15, 0.45)

static func orb_flight_lift(distance_m: float, fire: bool) -> float:
	return minf(0.65 if fire else 1.4, distance_m * 0.15)


static func _style(spell_name: String, kind: String, dtype: String, ranged: bool) -> String:
	var n: String = norm(spell_name)
	for w: String in ANGEL_WORDS:
		if n.contains(w):
			return "angel"
	if n.contains("glyphe"):
		return "glyph"
	if kind == "heal":
		return "heal"
	if kind == "buff":
		for w2: String in BANNER_WORDS:
			if n.contains(w2):
				return "banner"
		for w: String in BUBBLE_WORDS:
			if n.contains(w):
				return "bubble"
		return ""
	if kind == "summon":
		return ""
	for entry: Array in STYLES:
		for kw: String in entry[1]:
			if n.contains(kw):
				# un affaiblissement « de pierre » (Regard, Gangue) ne fait pas tomber de rocher
				if kind == "debuff" and String(entry[0]) in ["rock", "hammer", "meteor", "explosion"]:
					return ""
				return String(entry[0])
	if kind != "attack" and kind != "debuff":
		return ""
	if dtype == "phys":
		if ranged:
			for w: String in ARROW_WORDS:
				if n.contains(w):
					return "arrow"
			return "arrow" if kind == "attack" else ""
		return "slash"
	return "orb" if ranged and kind == "attack" else ""


# ═══════════════════════════════════════════════════════════════════════
#  Sprites : quad texturé, face caméra (ou debout / à plat), rotation et flash par shader
# ═══════════════════════════════════════════════════════════════════════

const SHADER_SRC := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, %s;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float spin = 0.0;
uniform float flash = 0.0;
uniform float flip = 1.0;
uniform int mode = 0;      // 0 : face caméra · 1 : debout (axe Y fixe) · 2 : à plat (sol)
void vertex() {
	vec2 v = VERTEX.xy;
	v.x *= flip;
	float c = cos(spin);
	float s = sin(spin);
	v = vec2(c * v.x - s * v.y, s * v.x + c * v.y);
	VERTEX = vec3(v, 0.0);
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat4 scm = mat4(vec4(sc.x, 0.0, 0.0, 0.0), vec4(0.0, sc.y, 0.0, 0.0), vec4(0.0, 0.0, sc.z, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	if (mode == 0) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * scm;
	} else if (mode == 1) {
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
		vec3 z = normalize(cross(x, vec3(0.0, 1.0, 0.0)));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]) * scm;
	} else {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 0.0, -1.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), MODEL_MATRIX[3]) * scm;
	}
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec4 t = texture(tex, UV) * tint;
	ALBEDO = mix(t.rgb, vec3(1.0), flash);
	ALPHA = t.a;
}
"""


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var path: String = DIR + name + ".png"
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]


static func _shader(add: bool) -> Shader:
	var k: String = "add" if add else "mix"
	if not _shaders.has(k):
		var sh := Shader.new()
		sh.code = SHADER_SRC % ("blend_add" if add else "blend_mix")
		_shaders[k] = sh
	return _shaders[k]


## Crée un sprite de hauteur h (m). mode 0 face caméra, 1 debout, 2 à plat ; bottom : posé par le bas.
func spr(name: String, h: float, add: bool = false, mode: int = 0, bottom: bool = false, col: Color = Color.WHITE) -> MeshInstance3D:
	var t: Texture2D = tex(name)
	h *= FX_SCALE
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var asp: float = float(t.get_width()) / float(t.get_height()) if t != null else 1.0
	qm.size = Vector2(h * asp, h)
	if bottom:
		qm.center_offset = Vector3(0.0, h * 0.5, 0.0)   # posé par le bas : pivot (rotation, échelle) au sol
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = _shader(add)
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("mode", mode)
	m.render_priority = 7 if add else 6
	mi.material_override = m
	mi.extra_cull_margin = 4.0
	add_child(mi)
	return mi


static func _p(mi: MeshInstance3D, key: String, val: Variant) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(key, val)


## Tween d'un paramètre du shader d'un sprite.
func _tp(tw: Tween, mi: MeshInstance3D, key: String, from: Variant, to: Variant, dur: float) -> MethodTweener:
	var wr: WeakRef = weakref(mi)      # le sprite peut disparaître avant la fin du tween
	return tw.tween_method(func(x: Variant) -> void:
		var o: Object = wr.get_ref()
		if o != null:
			_p(o as MeshInstance3D, key, x), from, to, dur)


func _fade_free(mi: MeshInstance3D, dur: float, delay: float = 0.0, col: Color = Color.WHITE) -> void:
	var wr: WeakRef = weakref(mi)
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_method(func(a: float) -> void:
		var o: Object = wr.get_ref()
		if o != null:
			_p(o as MeshInstance3D, "tint", Color(col.r, col.g, col.b, col.a * a)), 1.0, 0.0, dur)
	tw.tween_callback(func() -> void:
		var o: Object = wr.get_ref()
		if o != null:
			(o as Node).queue_free())


func _wait(sec: float) -> void:
	if is_inside_tree() and sec > 0.0:
		await get_tree().create_timer(sec).timeout


# ═══════════════════════════════════════════════════════════════════════
#  « Punch » : arrêt sur image, secousse
# ═══════════════════════════════════════════════════════════════════════

## Arrêt sur image très bref (le temps du jeu ralentit à ~5 %, la minuterie, elle, est en temps réel).
func hit_stop(sec: float) -> void:
	if _stopping or not is_inside_tree():
		return
	_stopping = true
	SlowMo.pulse(0.05, sec)
	await get_tree().create_timer(sec, true, false, true).timeout
	_stopping = false


func shake(amount: float, dur: float) -> void:
	if view != null and view.has_method("_shake"):
		view._shake(amount, dur)


## Un seul ruban réutilisé pendant le geste. Il suit les repères de l’arme
## dans chaque pose et accompagne aussi la fente ou la lévitation du lanceur.
func weapon_ribbon(sheet: Sprite3D, unit: Node3D, col: Color, release: float, melee: bool) -> void:
	var trail := _trail(col)
	if trail == null:
		return
	trail.name = "SillageArme"
	trail.visible = false
	var fallback := Vector3.UP * float(unit.get_meta("height", 2.0)) * 0.58
	var start: Vector3 = unit.position + sheet.weapon_tip(fallback)
	var prev := [start]
	var span := release + (0.11 if melee else 0.025)
	var tw := trail.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(unit) or not is_instance_valid(sheet):
			trail.visible = false
			return
		var tip: Vector3 = unit.position + sheet.weapon_tip(fallback, true)
		var gap := tip.distance_to(prev[0])
		trail.visible = gap > 0.025
		if trail.visible:
			_trail_follow(weakref(trail), prev[0], tip)
			var k := clampf(gap * 1.2, 0.14, 0.75) * sin(t * PI)
			trail.scale = Vector3.ONE * k
			trail.position = tip.lerp(prev[0], 0.43)
		prev[0] = (prev[0] as Vector3).lerp(tip, 0.52), 0.0, 1.0, span)
	tw.tween_callback(trail.queue_free)


func glow(p: Vector3, col: Color, size: float, life: float) -> void:
	if view == null:
		return
	var g: MeshInstance3D = view._glow_quad(col, size)
	g.position = p
	add_child(g)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(g, "scale", Vector3.ONE * 1.5, life)
	tw.tween_property(g.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(g.queue_free)


func sparks(p: Vector3, col: Color, col2: Color, n: int, up: bool = false) -> void:
	if view != null:
		view._burst(p, col, col2, n, up)


# ═══════════════════════════════════════════════════════════════════════
#  Lecture d'un sort : attend jusqu'à l'impact (les dégâts s'affichent ensuite)
# ═══════════════════════════════════════════════════════════════════════

## from : point de départ (main du lanceur) ; to : centre de la case visée (au sol) ; cells : cases touchées (sol).
## Renvoie true si le style a été joué (sinon l'effet générique prend le relais).
var _spell_name: String = ""     # nom du sort en cours (variantes : obus pour roquettes et canons)


static func can_play_style(style: String) -> bool:
	if style == "" or (style in ECONOMY_DISABLED_STYLES and GfxQuality.low()):
		return false
	return tex(_probe(style)) != null


func play(style: String, from: Vector3, to: Vector3, cells: Array, col: Color, col2: Color, spell_name: String = "") -> bool:
	_spell_name = norm(spell_name)
	if not can_play_style(style):
		return false
	if cells.is_empty():
		cells = [to]
	if cells.size() > MAX_CELLS:
		cells = _pick(cells, to)
	var big: bool = style in BIG_STYLES or cells.size() >= 5
	if big:
		dim(0.42, 0.9)
	sfx(String(STYLE_SFX.get(style, "")), -2.0)
	if Accents.IMMEDIATE.has(style):
		Accents.play_iso(self, to, Accents.IMMEDIATE[style])
	match style:
		"rock": await _rock(cells)
		"fireball": await _orb(from, to, cells, col, true)
		"magnet": await _magnet(from, to)
		"meteor": await _meteor(to, cells)
		"explosion": await _explosion_at(cells, from)
		"quake": await _quake(to, cells)
		"lightning": await _lightning(cells)
		"plant": await _plant(to, cells)
		"roots": await _rise(cells, "ronces_racines", 1.9, Color(0.5, 0.9, 0.35))
		"crystal": await _rise(cells, "pique_cristal", 2.0, Color(1.0, 0.8, 0.35), true)
		"ice": await _rise(cells, "pique_glace", 2.1, Color(0.6, 0.9, 1.0), true)
		"shield": await _shield(from, to)
		"arrow", "volley": await _arrows(from, to, cells, style == "volley")
		"slash": await _slash(to, from)
		"poison": await _cloud(cells)
		"leaves": await _leaves(cells)
		"shadow": await _shadow(cells)
		"holy": await _holy(cells)
		"wave": await _wave(from, to, cells)
		"heal": await _heal(cells)
		"bubble": await _bubble(cells)
		"glyph": await _glyph(cells, col)
		"hammer": await _hammer(to, cells)
		"tornado": await _tornado(cells)
		"dagger": await _dagger(from, to)
		"orb": await _orb(from, to, cells, col)
		"angel": await _angel(cells)
		"bullet": await _bullets(from, to, cells)
		"shock": await _shock(cells)
		"trap": await _trap_snap(cells)
		"banner": await _banner(to)
		_: return false
	return true


static func _probe(style: String) -> String:
	match style:
		"rock": return "rocher"
		"fireball": return "explosion_feu"
		"magnet": return "impact_anneau"
		"meteor": return "meteore"
		"explosion", "quake": return "explosion_feu"
		"lightning": return "eclair_1"
		"plant": return "plante_carnivore_ouverte"
		"roots": return "ronces_racines"
		"crystal": return "pique_cristal"
		"ice": return "pique_glace"
		"shield": return "bouclier_lance"
		"arrow", "volley": return "fleche"
		"slash": return "arc_tranchant"
		"poison": return "nuage_poison"
		"leaves": return "feuille_1"
		"shadow": return "lame_ombre"
		"holy": return "rayon_sacre"
		"wave": return "vague_eau"
		"heal": return "eclat_soin"
		"bubble": return "bulle_protection"
		"glyph": return "glyphe_magique"
		"hammer": return "marteau_geant"
		"tornado": return "tornade"
		"dagger": return "dague"
		"orb": return "orbe_arcane"
		"angel": return "plume_ange"
		"bullet": return "impact_coup"
		"shock": return "impact_anneau"
		"trap": return "piege_loup"
		"banner": return "banniere"
	return ""


## Garde le centre et une sélection répartie des cases d'une grande zone.
func _pick(cells: Array, center: Vector3) -> Array:
	var s: Array = cells.duplicate()
	s.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(center) < b.distance_squared_to(center))
	var out: Array = [s[0]]
	var step: float = float(s.size() - 1) / float(MAX_CELLS - 1)
	for i: int in range(1, MAX_CELLS):
		out.append(s[mini(s.size() - 1, int(round(i * step)))])
	return out


# ── rocher qui tombe ───────────────────────────────────────────────────

func _rock(cells: Array) -> void:
	var n: int = mini(cells.size(), 5)
	for i: int in range(n):
		var p: Vector3 = cells[i]
		_drop_rock(p, 1.9 if i == 0 else 1.3, 0.09 * i)
	await _wait(0.34 + 0.09 * (n - 1))


func _drop_rock(p: Vector3, size: float, delay: float) -> void:
	var r: MeshInstance3D = spr("rocher", size)
	var start: Vector3 = p + Vector3(0.6, 9.0, -0.6)
	var land: Vector3 = p + Vector3(0.0, size * 0.45, 0.0)
	r.position = start
	r.visible = delay <= 0.0
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: r.visible = true)
	tw.tween_property(r, "position", land, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tp(tw.parallel(), r, "spin", 0.0, randf_range(1.5, 3.0) * (1.0 if randf() > 0.5 else -1.0), 0.32)
	tw.tween_callback(func() -> void:
		sfx("thud", -2.0)
		shake(0.32 * size / 1.9, 0.28)
		hit_stop(0.07)
		_debris(p, size)
		_smoke(p + Vector3(0, 0.3, 0), size * 1.1, Color(0.75, 0.68, 0.6, 0.85)))
	tw.tween_property(r, "scale", Vector3(1.15, 0.8, 1.0), 0.06)
	tw.tween_property(r, "scale", Vector3.ONE, 0.1)
	tw.tween_interval(0.15)
	tw.tween_callback(func() -> void: _fade_free(r, 0.25))


## Éclats de roche projetés en cloche.
func _debris(p: Vector3, size: float) -> void:
	for i: int in range(6):
		var e: MeshInstance3D = spr("eclat_%d" % (i % 6 + 1), randf_range(0.28, 0.45) * size)
		e.position = p + Vector3(0, 0.3, 0)
		var a: float = TAU * float(i) / 6.0 + randf_range(-0.3, 0.3)
		var d: float = randf_range(1.0, 1.9) * size / 1.9
		var to: Vector3 = p + Vector3(cos(a) * d, 0.1, sin(a) * d)
		var hgt: float = randf_range(1.0, 2.0)
		var from: Vector3 = e.position
		var tw: Tween = create_tween()
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(e):
				e.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * hgt, 0)
				_p(e, "spin", t * 6.0), 0.0, 1.0, randf_range(0.45, 0.6))
		tw.tween_callback(func() -> void: _fade_free(e, 0.2))


func _smoke(p: Vector3, size: float, col: Color = Color.WHITE) -> void:
	var s: MeshInstance3D = spr("explosion_fumee", size, false, 0, false, col)
	s.position = p
	s.scale = Vector3.ONE * 0.5
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * 1.3, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(s, "position:y", p.y + 0.8, 0.8)
	_fade_free(s, 0.55, 0.25, col)


# ── météore + explosion ───────────────────────────────────────────────

func _meteor(to: Vector3, cells: Array) -> void:
	var m: MeshInstance3D = spr("meteore", 2.4, true)
	var start: Vector3 = to + Vector3(5.0, 10.0, -5.0)
	m.position = start
	var tw: Tween = create_tween()
	tw.tween_property(m, "position", to + Vector3(0, 0.5, 0), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	m.queue_free()
	Accents.play_iso(self, to, Accents.Motif.FIRE)
	_fissure(to, 2.4)
	sfx("boom", 0.0)
	_boom(to, 1.6 if cells.size() > 1 else 1.2)
	shake(0.45, 0.4)
	hit_stop(0.1)
	for i: int in range(1, cells.size()):
		_boom(cells[i], 0.7, 0.04 * i)
	await _wait(0.08)


## Flash + boule de feu + fumée + étincelles.
func _boom(p: Vector3, s: float, delay: float = 0.0) -> void:
	if delay > 0.0:
		await _wait(delay)
	var fl: MeshInstance3D = spr("explosion_flash", 2.8 * s, true)
	fl.position = p + Vector3(0, 0.9 * s, 0)
	fl.scale = Vector3.ONE * 0.3
	var tw: Tween = create_tween()
	tw.tween_property(fl, "scale", Vector3.ONE * 1.1, 0.08)
	tw.tween_callback(func() -> void: _fade_free(fl, 0.14))
	var fi: MeshInstance3D = spr("explosion_feu", 2.6 * s, true)
	fi.position = p + Vector3(0, 0.9 * s, 0)
	fi.scale = Vector3.ONE * 0.4
	var t2: Tween = create_tween()
	t2.tween_property(fi, "scale", Vector3.ONE * 1.25, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tp(t2.parallel(), fi, "spin", 0.0, randf_range(-0.6, 0.6), 0.5)
	_fade_free(fi, 0.3, 0.18)
	_smoke(p + Vector3(0, 0.9 * s, 0), 2.6 * s, Color(1, 1, 1, 0.9))
	sparks(p + Vector3(0, 0.7, 0), Color(1.0, 0.55, 0.15), Color(1.0, 0.95, 0.6), int(14 * s))
	glow(p + Vector3(0, 0.6, 0), Color(1.0, 0.6, 0.2), 4.0 * s, 0.35)


func _explosion_at(cells: Array, from: Vector3) -> void:
	var to: Vector3 = cells[0]
	# petite bombe lancée en cloche si le lanceur est loin
	if from.distance_to(to) > 2.5:
		var shell: bool = false
		for w: String in SHELL_WORDS:
			shell = shell or _spell_name.contains(w)
		shell = shell and tex("obus") != null
		var b: MeshInstance3D = spr("obus" if shell else "bombe", 0.55 if shell else 0.8)
		var tw: Tween = create_tween()
		var dist: float = from.distance_to(to)
		var arc: float = minf(3.0, dist * 0.35) if not shell else minf(1.2, dist * 0.12)
		var prev: Array = [from]
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(b):
				var p: Vector3 = from.lerp(to + Vector3(0, 0.4, 0), t) + Vector3(0, sin(t * PI) * arc, 0)
				b.position = p
				# l'obus pointe dans sa direction de vol (dessiné pointe à droite) ; la bombe tourne sur elle-même
				_p(b, "spin", _screen_angle(prev[0], p) if shell and t > 0.0 else t * 8.0)
				prev[0] = p, 0.0, 1.0, clampf(dist / (18.0 if shell else 12.0), 0.2, 0.5))
		await tw.finished
		b.queue_free()
	Accents.play_iso(self, to, Accents.Motif.FIRE)
	_boom(to, 1.25 if cells.size() > 1 else 1.0)
	shake(0.32, 0.3)
	hit_stop(0.08)
	for i: int in range(1, cells.size()):
		_boom(cells[i], 0.7, 0.05 * i)
	await _wait(0.1)


func _fissure(p: Vector3, size: float) -> void:
	var f: MeshInstance3D = spr("fissure_sol", size, false, 2)
	f.position = p + Vector3(0, 0.04, 0)
	_p(f, "spin", randf() * TAU)
	f.scale = Vector3.ONE * 0.3
	var tw: Tween = create_tween()
	tw.tween_property(f, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade_free(f, 0.6, 0.7)


# ── séisme ─────────────────────────────────────────────────────────────

func _quake(to: Vector3, cells: Array) -> void:
	shake(0.5, 0.5)
	for i: int in range(cells.size()):
		var p: Vector3 = cells[i]
		_fissure(p, 1.8 if i == 0 else 1.3)
		_debris(p, 1.0)
		_smoke(p + Vector3(0, 0.3, 0), 1.6, Color(0.8, 0.7, 0.55, 0.8))
	hit_stop(0.09)
	glow(to + Vector3(0, 0.3, 0), Color(1.0, 0.55, 0.2), 3.5, 0.4)
	await _wait(0.22)


# ── éclairs ────────────────────────────────────────────────────────────

func _lightning(cells: Array) -> void:
	for i: int in range(cells.size()):
		_bolt(cells[i])
		if i == 0:
			shake(0.22, 0.2)
			hit_stop(0.06)
		await _wait(0.06)
	await _wait(0.08)


func _bolt(p: Vector3) -> void:
	var b: MeshInstance3D = spr("eclair_%d" % (randi() % 3 + 1), 7.5, true, 0, true)
	b.position = p
	_p(b, "flip", -1.0 if randf() > 0.5 else 1.0)
	var tw: Tween = create_tween()
	for k: int in range(3):        # scintillement
		_tp(tw, b, "tint", Color(1, 1, 1, 1), Color(1, 1, 1, 0.25), 0.05)
		_tp(tw, b, "tint", Color(1, 1, 1, 0.25), Color(1.4, 1.4, 1.6, 1), 0.04)
	tw.tween_callback(func() -> void: _fade_free(b, 0.12))
	glow(p + Vector3(0, 0.8, 0), Color(0.6, 0.75, 1.0), 3.2, 0.3)
	glow(p + Vector3(0, 0.8, 0), Color(1, 1, 1), 1.4, 0.15)
	sparks(p + Vector3(0, 0.5, 0), Color(0.6, 0.8, 1.0), Color(1, 1, 1), 12)


# ── plante carnivore qui croque ───────────────────────────────────────

func _plant(to: Vector3, cells: Array) -> void:
	for i: int in range(1, mini(cells.size(), 5)):
		_rise_one(cells[i], "ronces_racines", 1.5, Color(0.5, 0.9, 0.35), false, 0.04 * i)
	var h: float = 2.8
	var pos: Vector3 = to + Vector3(0.0, 0.0, 0.0)
	var pl: MeshInstance3D = spr("plante_carnivore_bouton", h, false, 1, true)
	pl.position = pos
	pl.scale = Vector3(0.6, 0.05, 1.0)
	_smoke(pos + Vector3(0, 0.2, 0), 1.3, Color(0.65, 0.55, 0.4, 0.8))
	var tw: Tween = create_tween()
	tw.tween_property(pl, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_p(pl, "tex", tex("plante_carnivore_ouverte"))
	var t2: Tween = create_tween()
	t2.tween_property(pl, "scale", Vector3(1.25, 1.15, 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(pl, "scale", Vector3(1.15, 1.1, 1.0), 0.1)
	await t2.finished
	Accents.play_iso(self, to, Accents.Motif.LEAVES)
	_p(pl, "tex", tex("plante_carnivore_fermee"))
	pl.scale = Vector3(1.3, 0.85, 1.0)
	_p(pl, "flash", 0.6)
	shake(0.25, 0.2)
	hit_stop(0.09)
	glow(pos + Vector3(0, h * 0.75, 0), Color(0.7, 1.0, 0.5), 2.4, 0.25)
	sparks(pos + Vector3(0, h * 0.7, 0), Color(0.5, 0.95, 0.3), Color(1.0, 1.0, 0.7), 14)
	_leaf_burst(pos + Vector3(0, h * 0.6, 0), 5)
	var t3: Tween = create_tween()
	t3.tween_property(pl, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tp(t3.parallel(), pl, "flash", 0.6, 0.0, 0.15)
	t3.tween_interval(0.25)
	t3.tween_property(pl, "scale", Vector3(0.7, 0.0, 1.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t3.tween_callback(pl.queue_free)
	await _wait(0.06)


# ── ronces, cristaux, glace : jaillissent du sol ──────────────────────

func _rise(cells: Array, name: String, h: float, col: Color, shatter: bool = false) -> void:
	for i: int in range(cells.size()):
		_rise_one(cells[i], name, h if i == 0 else h * 0.75, col, shatter, 0.04 * i)
	shake(0.2, 0.2)
	await _wait(0.14)
	hit_stop(0.06)


func _rise_one(p: Vector3, name: String, h: float, col: Color, shatter: bool, delay: float) -> void:
	var s: MeshInstance3D = spr(name, h, false, 1, true)
	s.position = p + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
	_p(s, "flip", -1.0 if randf() > 0.5 else 1.0)
	s.scale = Vector3(0.8, 0.0, 1.0)
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_property(s, "scale", Vector3(1.0, 1.15, 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		glow(p + Vector3(0, h * 0.4, 0), col, h * 1.4, 0.25)
		sparks(p + Vector3(0, 0.3, 0), col, Color(1, 1, 1), 8))
	tw.tween_property(s, "scale", Vector3.ONE, 0.08)
	tw.tween_interval(0.35)
	if shatter:
		tw.tween_callback(func() -> void:
			sparks(p + Vector3(0, h * 0.5, 0), col, Color(1, 1, 1), 12)
			_fade_free(s, 0.15))
	else:
		tw.tween_property(s, "scale", Vector3(0.8, 0.0, 1.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)


# ── projectiles : bouclier, flèches ────────────────────────────────────

func _shield(from: Vector3, to: Vector3) -> void:
	var s: MeshInstance3D = spr("bouclier_lance", 1.15)
	var hit: Vector3 = to + Vector3(0, 1.1, 0)
	var dist: float = from.distance_to(hit)
	var dur: float = clampf(dist / 13.0, 0.18, 0.4)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(s):
			s.position = from.lerp(hit, t) + Vector3(0, sin(t * PI) * 0.6, 0)
			_p(s, "spin", -t * 14.0), 0.0, 1.0, dur)
	await tw.finished
	_impact(hit, 1.6, Color(1.0, 0.9, 0.5))
	shake(0.22, 0.2)
	hit_stop(0.07)
	# retour au lanceur (boomerang), sans bloquer la suite
	var back: Tween = create_tween()
	back.tween_method(func(t: float) -> void:
		if is_instance_valid(s):
			s.position = hit.lerp(from, t) + Vector3(0, sin(t * PI) * 1.0, 0)
			_p(s, "spin", -14.0 - t * 14.0), 0.0, 1.0, dur * 1.2)
	back.tween_callback(s.queue_free)


## Angle à l'écran de la direction from -> to (pour orienter une flèche face caméra).
func _screen_angle(from: Vector3, to: Vector3) -> float:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var a: Vector2 = cam.unproject_position(from)
	var b: Vector2 = cam.unproject_position(to)
	var d: Vector2 = b - a
	return atan2(-d.y, d.x)


func _arrows(from: Vector3, to: Vector3, cells: Array, volley: bool) -> void:
	if volley or cells.size() > 1:     # volée : armer puis suivre la première flèche avant la pluie
		var horizontal := Vector3(to.x - from.x, 0.0, to.z - from.z)
		var sky := from + (horizontal * 0.30).limit_length(2.2) + Vector3.UP * 3.2
		var lead := spr("fleche", 0.52)
		lead.position = from
		_p(lead, "spin", _screen_angle(from, sky))
		var launch := lead.create_tween()
		launch.tween_property(lead, "position", sky, ARROW_LAUNCH_TIME)
		if not GfxQuality.low():
			var tail := _trail(Color(1.0, 0.74, 0.29))
			if tail != null:
				_trail_follow(weakref(tail), from, sky)
				var offset := tail.position - sky
				tail.position = from + offset
				launch.parallel().tween_property(tail, "position", sky + offset, ARROW_LAUNCH_TIME)
				_fade_free(tail, 0.09, 0.10, Color(1.0, 0.90, 0.72))
		await launch.finished
		lead.queue_free()
		for i: int in range(cells.size()):
			var p: Vector3 = cells[i] + Vector3(randf_range(-0.3, 0.3), 0.6, randf_range(-0.3, 0.3))
			_arrow(p + Vector3(0.8, 6.0, -0.8), p, ARROW_RAIN_DELAY * i, false)
		await _wait(ARROW_RAIN_TIME + ARROW_RAIN_DELAY * cells.size())
		shake(0.15, 0.15)
		return
	var hit: Vector3 = to + Vector3(0, 1.1, 0)
	await _arrow(from, hit, 0.0, true)


func _arrow(from: Vector3, hit: Vector3, delay: float, arc: bool) -> void:
	var a: MeshInstance3D = spr("fleche", 0.42)
	a.position = from
	a.visible = delay <= 0.0
	var dist: float = from.distance_to(hit)
	var dur: float = arrow_flight_duration(dist)
	var lift: float = arrow_flight_lift(dist) if arc else 0.0
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: a.visible = true)
	var prev: Array = [from]
	var tail := _trail(Color(1.0, 0.79, 0.36)) if arc and not GfxQuality.low() else null
	if tail != null:
		tail.position = from
		tail.visible = false
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(a):
			var p: Vector3 = from.lerp(hit, t) + Vector3(0, sin(t * PI) * lift, 0)
			_p(a, "spin", _screen_angle(prev[0], p) if t > 0.0 else _screen_angle(from, hit))
			if tail != null:
				tail.visible = t > 0.03
				_trail_follow(weakref(tail), prev[0], p)
			prev[0] = p
			a.position = p, 0.0, 1.0, dur)
	await tw.finished
	if tail != null:
		_fade_free(tail, 0.10)
	if delay == 0.0:
		var tangent := hit - from + Vector3.DOWN * (PI * lift)
		Accents.play_iso(self, hit, Accents.Motif.ARROW, _screen_angle(hit - tangent * 0.01, hit))
	_impact(hit, 1.0, Color(1.0, 0.95, 0.7))
	_fade_free(a, 0.1)


## Animation et disparition partagent la même horloge. La forme reste
## nette après le bref noyau blanc, tandis que l’onde continue de grandir.
func _hit_layer(mi: MeshInstance3D, col: Color, crit: bool, scale_to: float, ring: bool = false) -> void:
	var duration := SpellFx.impact_duration(crit)
	var fade := SpellFx.impact_fade_start(crit)
	var tw := mi.create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * scale_to, duration if ring else SpellFx.IMPACT_RISE).set_trans(
		Tween.TRANS_CUBIC if ring else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tp(tw, mi, "tint", col, Color(col, 0.0), duration - fade).set_delay(fade)
	tw.chain().tween_callback(mi.queue_free)


func _impact(p: Vector3, s: float, col: Color) -> void:
	var im: MeshInstance3D = spr("impact_coup", 1.6 * s, true, 0, false, col)
	im.position = p
	_p(im, "spin", randf() * TAU)
	im.scale = Vector3.ONE * 0.4
	_hit_layer(im, col, false, 1.1)


# ── coup de lame ───────────────────────────────────────────────────────

func _slash(to: Vector3, from: Vector3) -> void:
	var p: Vector3 = to + Vector3(0, 1.0, 0)
	var tint := Color(1.0, 1.0, 1.0, 0.84 if GfxQuality.low() else 0.56)
	var sl: MeshInstance3D = spr("arc_tranchant", 0.88, true, 0, false, tint)
	sl.position = p
	var heading := _screen_angle(from, p)
	var sp := heading + PI * 0.5 + 0.25
	_p(sl, "spin", sp)
	sl.scale = Vector3.ONE * 0.6
	var tw: Tween = create_tween()
	tw.tween_property(sl, "scale", Vector3.ONE * 1.10, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tp(tw.parallel(), sl, "spin", sp, sp - 0.5, 0.14)
	tw.tween_callback(func() -> void: _fade_free(sl, 0.1, 0.0, tint))
	await _wait(0.06)
	Accents.play_iso(self, p, Accents.Motif.STEEL, heading)
	_impact(p, 0.9, Color(1, 1, 1))


# ── poison, feuilles, ombre ────────────────────────────────────────────

func _cloud(cells: Array) -> void:
	for i: int in range(cells.size()):
		var p: Vector3 = cells[i] + Vector3(0, 0.8, 0)
		var c: MeshInstance3D = spr("nuage_poison", 1.5 if i == 0 else 1.05, false, 0, false, Color(1, 1, 1, 0.6))
		c.position = p
		c.scale = Vector3.ONE * 0.3
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(c, "scale", Vector3.ONE * 1.2, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "position:y", p.y + 0.5, 0.9)
		_tp(tw, c, "spin", 0.0, randf_range(-0.4, 0.4), 0.9)
		_fade_free(c, 0.45, 0.45, Color(1, 1, 1, 0.6))
		sparks(p, Color(0.55, 0.95, 0.25), Color(0.8, 1.0, 0.4), 6, true)
	await _wait(0.25)


## Réaction du sol sous les appuis. Aucun éclair supplémentaire sur la cible.
func ground_kick(p: Vector3, biome: String) -> void:
	if GfxQuality.low():
		return
	if biome == "Forêt" and tex("feuille_1") != null:
		_leaf_burst(p + Vector3.UP * 0.35, 3)
	elif biome == "Brasier" and tex("impact_flamme") != null:
		for i in 4:
			var ember := spr("impact_flamme", 0.27, true)
			var a := i * PI * 0.5 + 0.45
			var start := p + Vector3(cos(a) * 0.38, 0.12, sin(a) * 0.38)
			ember.position = start
			var end := start + Vector3(cos(a) * 0.48, 0.62 + 0.32 * (i % 2), sin(a) * 0.48)
			ember.create_tween().tween_property(ember, "position", end, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_fade_free(ember, 0.23, 0.15)


func _leaf_burst(p: Vector3, n: int) -> void:
	for i: int in range(n):
		var l: MeshInstance3D = spr("feuille_%d" % (randi() % 5 + 1), randf_range(0.3, 0.45))
		l.position = p
		var a: float = randf() * TAU
		var to: Vector3 = p + Vector3(cos(a) * randf_range(0.8, 1.6), randf_range(-0.4, 0.8), sin(a) * randf_range(0.8, 1.6))
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(l, "position", to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tp(tw, l, "spin", 0.0, randf_range(-6.0, 6.0), 0.6)
		_fade_free(l, 0.3, 0.35)


func _leaves(cells: Array) -> void:
	for c: Vector3 in cells:
		var p: Vector3 = c
		for i: int in range(7):
			var l: MeshInstance3D = spr("feuille_%d" % (i % 5 + 1), randf_range(0.32, 0.5))
			var a0: float = TAU * float(i) / 7.0
			var r: float = randf_range(0.7, 1.1)
			var tw: Tween = create_tween()
			tw.tween_method(func(t: float) -> void:
				if is_instance_valid(l):
					var a: float = a0 + t * 7.0
					l.position = p + Vector3(cos(a) * r * (1.0 - t * 0.5), 0.3 + t * 1.8, sin(a) * r * (1.0 - t * 0.5))
					_p(l, "spin", a * 1.5), 0.0, 1.0, 0.6)
			tw.tween_callback(func() -> void: _fade_free(l, 0.15))
	await _wait(0.4)
	hit_stop(0.05)


func _shadow(cells: Array) -> void:
	for i: int in range(cells.size()):
		var p: Vector3 = cells[i]
		var s: MeshInstance3D = spr("lame_ombre", 2.2 if i == 0 else 1.6, true, 0, true)
		s.position = p + Vector3(0, 0.1, 0)
		s.scale = Vector3(0.4, 0.2, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(s, "scale", Vector3(1.1, 1.15, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "position:y", p.y + 0.5, 0.4)
		_fade_free(s, 0.3, 0.15)
		glow(p + Vector3(0, 1.0, 0), Color(0.55, 0.25, 0.85), 3.0, 0.4)
	await _wait(0.16)
	shake(0.18, 0.18)
	hit_stop(0.07)


# ── lumière, vague, soins, protection, glyphe ─────────────────────────

func _holy(cells: Array) -> void:
	for i: int in range(cells.size()):
		var p: Vector3 = cells[i]
		var r: MeshInstance3D = spr("rayon_sacre", 8.0, true, 0, true)
		r.position = p
		r.scale = Vector3(0.05, 1.0, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(r, "scale", Vector3(1.0, 1.0, 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.18)
		tw.tween_property(r, "scale", Vector3(0.05, 1.0, 1.0), 0.25)
		tw.tween_callback(r.queue_free)
		var g: MeshInstance3D = spr("glyphe_magique", 1.9, true, 2, false, Color(1.0, 0.85, 0.4))
		g.position = p + Vector3(0, 0.05, 0)
		var t2: Tween = create_tween()
		_tp(t2, g, "spin", 0.0, 1.2, 0.6)
		_fade_free(g, 0.3, 0.3, Color(1.0, 0.85, 0.4))
		glow(p + Vector3(0, 1.0, 0), Color(1.0, 0.95, 0.6), 3.0, 0.4)
	await _wait(0.12)
	hit_stop(0.06)
	shake(0.15, 0.15)


func _wave(from: Vector3, to: Vector3, cells: Array) -> void:
	var dir: Vector3 = (to - from)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
	var start: Vector3 = to - dir * 3.0
	var w: MeshInstance3D = spr("vague_eau", 2.6, false, 1, true)
	w.position = start
	# la vague déferle vers la droite dans l'image : on la retourne si elle va vers la gauche à l'écran
	if absf(_screen_angle(start, to)) > PI * 0.5:
		_p(w, "flip", -1.0)
	w.scale = Vector3(0.6, 0.4, 1.0)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(w, "position", to + dir * 0.6, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(w, "scale", Vector3(1.15, 1.15, 1.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	Accents.play_iso(self, to, Accents.Motif.WATER)
	for c: Vector3 in cells:
		sparks(c + Vector3(0, 0.8, 0), Color(0.4, 0.8, 1.0), Color(1, 1, 1), 12, true)
	shake(0.22, 0.2)
	hit_stop(0.06)
	var t2: Tween = create_tween()
	t2.tween_property(w, "scale", Vector3(1.4, 0.0, 1.0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t2.tween_callback(w.queue_free)


func _heal(cells: Array) -> void:
	for c: Vector3 in cells:
		if not GfxQuality.low():
			glow(c + Vector3.UP * 0.65, Color(0.30, 1.0, 0.58), 2.3, 0.40)
		var h: MeshInstance3D = spr("eclat_soin", 1.8, true)
		h.position = c + Vector3(0, 1.0, 0)
		h.scale = Vector3.ONE * 0.4
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(h, "scale", Vector3.ONE * 1.15, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(h, "position:y", c.y + 2.2, 0.8)
		_fade_free(h, 0.35, 0.4)
	await _wait(0.15)


func _bubble(cells: Array) -> void:
	for c: Vector3 in cells:
		var b: MeshInstance3D = spr("bulle_protection", 2.7, true, 1, true, Color(1, 1, 1, 0.55))
		b.position = c
		b.scale = Vector3(0.2, 0.2, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(b, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fade_free(b, 0.4, 0.5, Color(1, 1, 1, 0.55))
		glow(c + Vector3(0, 1.0, 0), Color(0.43, 0.86, 1.0), 2.6, 0.4)
	await _wait(0.2)


func _glyph(cells: Array, col: Color) -> void:
	for c: Vector3 in cells:
		var g: MeshInstance3D = spr("glyphe_magique", 1.6, true, 2, false, col)
		g.position = c + Vector3(0, 0.05, 0)
		g.scale = Vector3.ONE * 0.2
		var tw: Tween = create_tween()
		tw.tween_property(g, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tp(tw.parallel(), g, "spin", 0.0, 1.5, 0.8)
		_fade_free(g, 0.35, 0.45, col)
	await _wait(0.18)


# ═══════════════════════════════════════════════════════════════════════
#  Vague 3 : marteau, tornade, dagues, orbe, plumes ; flashs d'impact par élément ; statuts
# ═══════════════════════════════════════════════════════════════════════

const DAGGER_TILT := 0.646        # la dague est dessinée pointe en haut à droite (≈ 37°)

## Flash d'impact par élément : [forme, couleur]. Les formes sont blanches (recolorées ici).
const ELEM_IMPACT := {
	"fire": ["impact_flamme", Color(1.0, 0.55, 0.15)],
	"ice": ["impact_givre", Color(0.75, 0.92, 1.0)],
	"lightning": ["impact_foudre", Color(0.65, 0.8, 1.0)],
	"poison": ["impact_eclaboussure", Color(0.55, 0.95, 0.25)],
	"shadow": ["impact_griffe", Color(0.7, 0.35, 1.0)],
	"holy": ["impact_croix", Color(1.0, 0.88, 0.4)],
	"nature": ["impact_anneau", Color(0.5, 1.0, 0.4)],
	"earth": ["impact_anneau", Color(1.0, 0.7, 0.35)],
	"water": ["impact_eclaboussure", Color(0.4, 0.75, 1.0)],
	"arcane": ["impact_runes", Color(0.75, 0.55, 1.0)],
	"physical": ["impact_coup", Color(1.0, 0.95, 0.8)],
}


## Flash à l'impact d'un coup : forme et couleur de l'élément ; un critique ajoute une onde de choc.
func impact_elem(p: Vector3, elem: String, crit: bool) -> void:
	sfx("crit" if crit else ("thud" if elem in ["physical", "earth"] else ""), -3.0)
	var e: Array = ELEM_IMPACT.get(elem, ELEM_IMPACT["physical"])
	if tex(String(e[0])) == null:
		return
	var col: Color = e[1]
	var sz: float = 2.15 if crit else 1.53
	var im: MeshInstance3D = spr(String(e[0]), sz, true, 0, false, col)
	im.position = p
	_p(im, "spin", randf_range(-0.5, 0.5) if elem in ["holy", "ice"] else randf() * TAU)
	im.scale = Vector3.ONE * 0.35
	_hit_layer(im, col, crit, 1.1)
	var core: MeshInstance3D = spr(String(e[0]), sz * 0.55, true, 0, false, Color(1, 1, 1, 0.9))
	core.position = p
	_p(core, "spin", randf() * TAU)
	var flash := core.create_tween().set_ignore_time_scale(true)
	_tp(flash, core, "tint", Color(1, 1, 1, 0.9), Color(1, 1, 1, 0), 0.11).set_delay(0.025)
	flash.tween_callback(core.queue_free)
	if (crit or not GfxQuality.low()) and tex("impact_anneau") != null:
		var accent := SpellFx.impact_accent(elem, crit)
		var ring: MeshInstance3D = spr("impact_anneau", 1.2 if crit else 0.8, true, 0, false, accent)
		ring.position = p
		_hit_layer(ring, accent, crit, 2.6 if crit else 1.7, true)
	# aura résiduelle : anneau lumineux qui s'élargit autour du point d'impact
	if not GfxQuality.low() and tex("aura_impact") != null:
		var au: MeshInstance3D = spr("aura_impact", 0.9, true, 0, false, col)
		au.position = p
		var t3: Tween = create_tween()
		t3.tween_property(au, "scale", Vector3.ONE * (2.2 if crit else 1.6), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_free(au, 0.18, 0.07, col)
	# coups physiques / terre : poussière soulevée aux pieds
	if elem in ["physical", "earth"] and tex("poussiere_impact") != null:
		var du: MeshInstance3D = spr("poussiere_impact", 1.0, false, 1, true, Color(1, 1, 1, 0.85))
		du.position = Vector3(p.x, 0.02, p.z)
		du.scale = Vector3(0.6, 0.4, 1.0)
		var t4: Tween = create_tween()
		t4.tween_property(du, "scale", Vector3(1.3, 1.0, 1.0), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_free(du, 0.25, 0.1, Color(1, 1, 1, 0.85))
	# critique : grand flash étoilé + éclair blanc bref sur tout l'écran
	if crit:
		if tex("flash_plein_ecran") != null:
			var fl: MeshInstance3D = spr("flash_plein_ecran", 3.4, true, 0, false, Color(1, 1, 1).lerp(col, 0.3))
			fl.position = p
			fl.scale = Vector3.ONE * 0.4
			var t5: Tween = create_tween()
			t5.tween_property(fl, "scale", Vector3.ONE * 1.15, 0.07)
			t5.tween_callback(func() -> void: _fade_free(fl, 0.14))
		screen_flash(Color(1, 1, 1, 0.28), 0.14)


## Retour visuel d'un statut posé (étourdi, immobilisé, renforcé, affaibli, invisible…). h : hauteur de l'unité.
func status_fx(p: Vector3, id: String, good: bool, h: float) -> void:
	match id:
		"stun":
			if tex("etoiles_etourdi") == null:
				return
			var st: MeshInstance3D = spr("etoiles_etourdi", 1.3, true, 2)
			st.position = p + Vector3(0, h + 0.25, 0)
			var tw: Tween = create_tween()
			_tp(tw, st, "spin", 0.0, TAU * 1.5, 1.2)
			_fade_free(st, 0.3, 0.9)
		"root":
			if tex("chaines") == null:
				return
			var ch: MeshInstance3D = spr("chaines", 1.4, false, 2)
			ch.position = p + Vector3(0, 0.25, 0)
			ch.scale = Vector3.ONE * 1.8
			var t2: Tween = create_tween()
			t2.tween_property(ch, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_fade_free(ch, 0.3, 0.8)
		"invisible", "dodge":
			if tex("fumee_ninja") != null:
				var f: MeshInstance3D = spr("fumee_ninja", 1.8)
				f.position = p + Vector3(0, h * 0.5, 0)
				f.scale = Vector3.ONE * 0.4
				var t3: Tween = create_tween()
				t3.tween_property(f, "scale", Vector3.ONE * 1.2, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_fade_free(f, 0.35, 0.2)
		_:
			var nm: String = "fleche_buff" if good else "fleche_debuff"
			if tex(nm) == null or id in ["poison", "bleed", "burn", "regen", "mark", "chief", "taunted"]:
				return
			var a: MeshInstance3D = spr(nm, 1.2, true)
			var y0: float = h * (0.4 if good else 1.1)
			a.position = p + Vector3(0, y0, 0)
			var t4: Tween = create_tween()
			t4.tween_property(a, "position:y", p.y + y0 + (0.9 if good else -0.7), 0.7).set_ease(Tween.EASE_OUT)
			_fade_free(a, 0.3, 0.4)


## Portail d'invocation sous une créature qui apparaît.
func summon_fx(p: Vector3) -> void:
	if tex("portail_invocation") == null:
		return
	var g: MeshInstance3D = spr("portail_invocation", 2.6, true, 1, true)
	g.position = p
	g.scale = Vector3(0.05, 0.6, 1.0)
	var tw: Tween = create_tween()
	tw.tween_property(g, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(g, "scale", Vector3(0.05, 0.8, 1.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)
	glow(p + Vector3(0, 1.2, 0), Color(0.6, 0.45, 1.0), 3.0, 0.5)


## Piège posé : la mâchoire claque au sol.
func trap_fx(p: Vector3) -> void:
	if tex("piege_loup") == null:
		return
	var t: MeshInstance3D = spr("piege_loup", 0.9, false, 1, true)
	t.position = p
	t.scale = Vector3(1.3, 0.3, 1.0)
	var tw: Tween = create_tween()
	tw.tween_property(t, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade_free(t, 0.3, 0.6)


func _hammer(to: Vector3, cells: Array) -> void:
	var h: MeshInstance3D = spr("marteau_geant", 3.0)
	_p(h, "spin", PI)                       # tête en bas : il s'abat
	var land: Vector3 = to + Vector3(0, 1.4, 0)
	h.position = land + Vector3(0, 7.0, 0)
	var tw: Tween = create_tween()
	tw.tween_property(h, "position", land, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	shake(0.45, 0.35)
	sfx("thud", 0.0)
	hit_stop(0.1)
	Accents.play_iso(self, to, Accents.Motif.EARTH)
	_fissure(to, 2.0)
	_debris(to, 1.2)
	_smoke(to + Vector3(0, 0.3, 0), 2.0, Color(0.8, 0.72, 0.6, 0.85))
	for i: int in range(1, cells.size()):
		_debris(cells[i], 0.7)
	var t2: Tween = create_tween()
	t2.tween_property(h, "scale", Vector3(1.12, 0.85, 1.0), 0.06)
	t2.tween_property(h, "scale", Vector3.ONE, 0.1)
	t2.tween_interval(0.15)
	t2.tween_callback(func() -> void: _fade_free(h, 0.2))
	await _wait(0.05)


func _tornado(cells: Array) -> void:
	for i: int in range(cells.size()):
		var p: Vector3 = cells[i]
		var t: MeshInstance3D = spr("tornade", 2.6 if i == 0 else 1.8, false, 1, true, Color(1, 1, 1, 0.85))
		t.position = p
		t.scale = Vector3(0.3, 0.2, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(t, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var wr: WeakRef = weakref(t)
		tw.tween_method(func(k: float) -> void:
			var o: Object = wr.get_ref()
			if o != null:
				_p(o as MeshInstance3D, "flip", 1.0 if int(k * 14.0) % 2 == 0 else -1.0), 0.0, 1.0, 0.5)
		tw.tween_property(t, "scale", Vector3(0.2, 1.2, 1.0), 0.2)
		tw.tween_callback(t.queue_free)
		_smoke(p + Vector3(0, 0.4, 0), 1.6, Color(0.95, 0.82, 0.6, 0.7))
	await _wait(0.3)
	shake(0.2, 0.2)
	hit_stop(0.05)


func _dagger(from: Vector3, to: Vector3) -> void:
	var hit: Vector3 = to + Vector3(0, 1.1, 0)
	for k: int in range(2):             # deux dagues lancées coup sur coup
		var d: MeshInstance3D = spr("dague", 0.6)
		var off: Vector3 = Vector3(0, 0.15 * k, 0)
		d.position = from + off
		_p(d, "spin", _screen_angle(from, hit) - DAGGER_TILT)
		var tw: Tween = create_tween()
		tw.tween_interval(0.07 * k)
		tw.tween_property(d, "position", hit + off, clampf(from.distance_to(hit) / 22.0, 0.1, 0.25))
		tw.tween_callback(func() -> void: _fade_free(d, 0.08))
	await _wait(clampf(from.distance_to(hit) / 22.0, 0.1, 0.25) + 0.07)
	Accents.play_iso(self, to, Accents.Motif.SHADOW)
	_impact(hit, 0.9, Color(0.85, 0.7, 1.0))


func _magnet(from: Vector3, to: Vector3) -> void:
	var poles := [Color(0.20, 0.84, 1.0), Color(1.0, 0.26, 0.55)]
	for i in range(2):
		var color: Color = poles[i]
		var ring := spr("impact_anneau", 1.1, true, 2, false, color)
		ring.position = from
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "position", to + Vector3.UP * 0.18, 0.18 + i * 0.06)
		tw.tween_property(ring, "scale", Vector3.ONE * (2.4 - i), 0.32)
		_fade_free(ring, 0.16, 0.24, color)
	await _wait(0.20)
	sparks(to + Vector3.UP * 0.6, poles[0], poles[1], 10, true)


func cast_fx(profile: String, caster: Node3D, height: float, release: float) -> void:
	var motif: Dictionary = SpellFx.CAST_MOTIFS[profile]
	if tex(motif.tex) == null:
		return
	var right := Vector3.RIGHT.rotated(Vector3.UP, AdvIsoWorld.CAM_YAW)
	var sprites: Array[MeshInstance3D] = []
	for i in range(2 if GfxQuality.low() else 4):
		var s := spr(motif.tex, height / FX_SCALE, motif.get("add", true))
		s.visible = false
		sprites.append(s)
	SpellFx.animate_cast(self, profile, release, sprites, func(s: MeshInstance3D, mote: SpellFx.CastMote) -> void:
		s.visible = is_instance_valid(caster) and mote.tint.a > 0.01
		if not s.visible:
			return
		s.position = caster.position + (right * mote.offset.x + Vector3.UP * mote.offset.y) * height
		s.scale = Vector3.ONE * mote.size
		_p(s, "spin", -mote.spin)
		_p(s, "tint", mote.tint))


## Libérer le centre dès le flash pour laisser voir la réaction de la cible.
func _fire_burst(hit: Vector3) -> void:
	var low := GfxQuality.low()
	var flash := spr("explosion_flash", 1.85, true)
	flash.position = hit
	flash.scale = Vector3.ONE * 0.3
	create_tween().tween_property(flash, "scale", Vector3.ONE, 0.10)
	_fade_free(flash, 0.12)
	if not low:
		var ring := spr("impact_anneau", 1.0, true)
		ring.position = hit
		create_tween().tween_property(ring, "scale", Vector3.ONE * 3.25, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fade_free(ring, 0.26, 0.0, Color(1.0, 0.62, 0.22))
		var wave := spr("onde_sol", 3.8, true, 2)
		wave.position = hit - Vector3.UP * 0.94
		wave.scale = Vector3.ONE * 0.18
		create_tween().tween_property(wave, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fade_free(wave, 0.30, 0.05, Color(1.0, 0.54, 0.18, 0.85))
		sparks(hit, Color.ORANGE, Color.YELLOW, 7, true)
	var right := Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Vector3.RIGHT
	var jets: Array[MeshInstance3D] = []
	for i in range(2 if low else SpellFx.FIRE_JETS.size()):
		var jet := spr("impact_flamme", 1.26, true)
		jet.position = hit
		jet.visible = false
		jets.append(jet)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		for i in jets.size():
			var u := SpellFx.fire_progress(i, t)
			var d := SpellFx.fire_offset(i, u)
			var jet := jets[i]
			jet.visible = u > 0.0 and u < 1.0
			jet.position = hit + (right * d.x + Vector3.UP * d.y) * 1.68
			jet.scale = Vector3.ONE * SpellFx.fire_scale(u)
			_p(jet, "spin", -atan2(d.x, d.y))
			_p(jet, "tint", Color(1.0, 1.0 - 0.55 * u, 0.65, 1.0 - u * u)),
		0.0, 1.0, SpellFx.FIRE_LIFE)
	tw.tween_callback(func() -> void:
		for jet in jets:
			jet.queue_free())


func _orb(from: Vector3, to: Vector3, cells: Array, col: Color, fire: bool = false) -> void:
	var o := spr("explosion_feu" if fire else "orbe_arcane", 1.15 if fire else 0.9, true, 0, false, Color.WHITE.lerp(col, 0.35))
	o.position = from
	var hit: Vector3 = to + Vector3(0, 1.0, 0)
	var dist: float = from.distance_to(hit)
	var dur: float = orb_flight_duration(dist)
	var wr: WeakRef = weakref(o)
	var trail: MeshInstance3D = null if GfxQuality.low() else _trail(col)
	if trail != null:
		trail.position = from
	var wt: WeakRef = weakref(trail) if trail != null else null
	var prev: Array = [from]
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var ob: Object = wr.get_ref()
		if ob != null:
			var p: Vector3 = from.lerp(hit, t) + Vector3(0, sin(t * PI) * orb_flight_lift(dist, fire), 0)
			(ob as Node3D).position = p
			_p(ob as MeshInstance3D, "spin", t * 9.0)
			_trail_follow(wt, prev[0], p)
			prev[0] = p, 0.0, 1.0, dur)
	await tw.finished
	o.queue_free()
	if trail != null:
		_fade_free(trail, 0.12, 0.0, Color(1, 1, 1).lerp(col, 0.4))
	if fire:
		Accents.play_iso(self, to, Accents.Motif.FIRE)
		_fire_burst(hit)
		return
	for c: Vector3 in cells:
		var r: MeshInstance3D = spr("impact_runes", 1.6, true, 0, false, col.lightened(0.3))
		r.position = c + Vector3(0, 1.0, 0)
		r.scale = Vector3.ONE * 0.3
		var t2: Tween = create_tween()
		t2.tween_property(r, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tp(t2.parallel(), r, "spin", 0.0, 1.0, 0.35)
		_fade_free(r, 0.2, 0.15, col.lightened(0.3))
	glow(hit, col, 2.6, 0.3)
	hit_stop(0.05)


func _angel(cells: Array) -> void:
	await _holy(cells)
	for c: Vector3 in cells:
		for k: int in range(4):
			var f: MeshInstance3D = spr("plume_ange", 0.7, true)
			var start: Vector3 = c + Vector3(randf_range(-0.8, 0.8), 3.2 + k * 0.3, randf_range(-0.8, 0.8))
			f.position = start
			var wr: WeakRef = weakref(f)
			var ph: float = randf() * TAU
			var tw: Tween = create_tween()
			tw.tween_method(func(t: float) -> void:
				var ob: Object = wr.get_ref()
				if ob != null:
					(ob as Node3D).position = start + Vector3(sin(ph + t * 6.0) * 0.4, -t * 2.6, 0)
					_p(ob as MeshInstance3D, "spin", sin(ph + t * 6.0) * 0.5), 0.0, 1.0, 1.1)
			tw.tween_callback(func() -> void: _fade_free(f, 0.2))


## Balles (pistolets, fusils de l'Artificier) : traçantes lumineuses très rapides.
func _bullets(from: Vector3, to: Vector3, cells: Array) -> void:
	var n: int = 3 if cells.size() == 1 else mini(cells.size(), 6)
	for k: int in range(n):
		var hit: Vector3 = (cells[k % cells.size()] as Vector3) + Vector3(randf_range(-0.2, 0.2), 1.0 + randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
		var g: MeshInstance3D = view._glow_quad(Color(1.0, 0.85, 0.45), 0.45) if view != null else null
		if g == null:
			break
		g.position = from
		add_child(g)
		var tw: Tween = create_tween()
		tw.tween_interval(0.06 * k)
		tw.tween_property(g, "position", hit, 0.08)
		tw.tween_callback(func() -> void:
			g.queue_free()
			_impact(hit, 0.6, Color(1.0, 0.85, 0.5)))
	glow(from, Color(1.0, 0.8, 0.4), 1.4, 0.15)
	await _wait(0.06 * n + 0.08)
	shake(0.12, 0.12)


## Onde de choc : anneaux qui s'élargissent au sol sur la zone.
func _shock(cells: Array) -> void:
	for c: Vector3 in cells:
		var r: MeshInstance3D = spr("impact_anneau", 1.0, true, 2, false, Color(1.0, 0.9, 0.7))
		r.position = c + Vector3(0, 0.1, 0)
		var tw: Tween = create_tween()
		tw.tween_property(r, "scale", Vector3.ONE * 2.4, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_free(r, 0.2, 0.1, Color(1.0, 0.9, 0.7))
	shake(0.28, 0.25)
	hit_stop(0.06)
	await _wait(0.15)


## Piège à loup : la mâchoire surgit sous la cible et claque.
func _trap_snap(cells: Array) -> void:
	for c: Vector3 in cells:
		trap_fx(c)
	await _wait(0.15)
	for c: Vector3 in cells:
		_impact(c + Vector3(0, 0.5, 0), 0.9, Color(1, 1, 1))
	shake(0.18, 0.15)
	hit_stop(0.06)


# ═══════════════════════════════════════════════════════════════════════
#  Vague 4 : charge au lancer, zone annoncée, traînée des projectiles, flash d'écran
# ═══════════════════════════════════════════════════════════════════════

## Énergie qui se concentre dans la main du lanceur pendant l'incantation, puis éclate au lancer.
func charge_fx(p: Vector3, col: Color, dur: float) -> void:
	if tex("charge") == null:
		return
	var c: MeshInstance3D = spr("charge", 1.1, true, 0, false, Color(1, 1, 1).lerp(col, 0.55))
	c.position = p
	c.scale = Vector3.ONE * 0.2
	var tw: Tween = create_tween()
	tw.tween_property(c, "scale", Vector3.ONE, maxf(0.12, dur)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tp(tw.parallel(), c, "spin", 0.0, -9.0, maxf(0.12, dur))
	tw.tween_callback(func() -> void:
		glow(p, col, 2.0, 0.2)
		if tex("etincelle") != null:
			for k: int in range(5):
				var e: MeshInstance3D = spr("etincelle", 0.35, true, 0, false, col.lightened(0.4))
				e.position = p
				var a: float = TAU * float(k) / 5.0
				var t2: Tween = create_tween()
				t2.tween_property(e, "position", p + Vector3(cos(a), sin(a) * 0.6 + 0.3, sin(a)) * 0.8, 0.25).set_ease(Tween.EASE_OUT)
				_fade_free(e, 0.15, 0.1, col.lightened(0.4))
		_fade_free(c, 0.1))


## Zone visée annoncée au sol (losanges qui palpitent) jusqu'à l'impact.
func telegraph(cells: Array, col: Color) -> void:
	if tex("zone_menace") == null:
		return
	for c: Vector3 in cells.slice(0, MAX_CELLS):
		var z: MeshInstance3D = spr("zone_menace", 1.25 / FX_SCALE, true, 2, false, Color(col.r, col.g, col.b, 0.0))
		z.position = c + Vector3(0, 0.06, 0)
		_p(z, "spin", PI * 0.25)          # le losange suit la case iso
		var tw: Tween = create_tween()
		for k: int in range(2):
			_tp(tw, z, "tint", Color(col.r, col.g, col.b, 0.15), Color(col.r, col.g, col.b, 0.9), 0.14)
			_tp(tw, z, "tint", Color(col.r, col.g, col.b, 0.9), Color(col.r, col.g, col.b, 0.3), 0.14)
		tw.tween_callback(func() -> void: _fade_free(z, 0.15, 0.0, Color(col.r, col.g, col.b, 0.3)))


## Traînée de comète qui suit un projectile (voir _trail_follow).
func _trail(col: Color) -> MeshInstance3D:
	if tex("trainee") == null:
		return null
	return spr("trainee", 1.3, true, 0, false, Color(1, 1, 1).lerp(col, 0.4))


## La traînée est dessinée tête en bas à gauche, queue en haut à droite (≈ 45°) : on l'oriente
## à l'écran à l'opposé du déplacement, la tête sur le projectile.
func _trail_follow(wt: WeakRef, prev: Vector3, p: Vector3) -> void:
	var o: Object = wt.get_ref() if wt != null else null
	if o == null or prev.distance_to(p) < 0.001:
		return
	var tr: MeshInstance3D = o as MeshInstance3D
	var ang: float = _screen_angle(prev, p)
	_p(tr, "spin", ang + PI - PI * 0.25)
	var back: Vector3 = (prev - p).normalized()
	tr.position = p + back * 0.45 * FX_SCALE


## Éclair blanc très bref sur tout l'écran (coups critiques).
func screen_flash(col: Color, dur: float) -> void:
	if not is_inside_tree():
		return
	var lay := CanvasLayer.new()
	lay.layer = 50
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	lay.add_child(r)
	add_child(lay)
	var tw: Tween = create_tween()
	tw.tween_property(r, "color:a", 0.0, dur)
	tw.tween_callback(lay.queue_free)


## Étendard planté près du lanceur (cris de guerre, renforcements d'équipe).
func _banner(to: Vector3) -> void:
	var b: MeshInstance3D = spr("banniere", 2.2, false, 1, true)
	b.position = to + Vector3(0.45, 0, -0.45)
	b.position.y = 3.0
	var tw: Tween = create_tween()
	tw.tween_property(b, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		shake(0.15, 0.12)
		glow(to + Vector3(0, 1.0, 0), Color(1.0, 0.75, 0.3), 3.2, 0.4)
		_smoke(to + Vector3(0.45, 0.2, -0.45), 1.0, Color(0.85, 0.75, 0.6, 0.7)))
	var wr: WeakRef = weakref(b)
	tw.tween_method(func(k: float) -> void:
		var o: Object = wr.get_ref()
		if o != null:
			_p(o as MeshInstance3D, "spin", sin(k * TAU * 2.0) * 0.05), 0.0, 1.0, 0.6)
	tw.tween_callback(func() -> void: _fade_free(b, 0.25))
	await _wait(0.25)


# ═══════════════════════════════════════════════════════════════════════
#  Assombrissement de la scène, sons
# ═══════════════════════════════════════════════════════════════════════

var _dim: MeshInstance3D = null
var _dim_tw: Tween = null


## Voile sombre devant la scène (sous les effets et le bandeau, au-dessus des décors et des unités) :
## les flashs et les traînées lumineuses ressortent pendant les gros sorts.
func dim(alpha: float, hold: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	if _dim == null or not is_instance_valid(_dim):
		_dim = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(400, 400)
		_dim.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.albedo_color = Color(0.02, 0.02, 0.06, 0.0)
		m.render_priority = 4
		_dim.material_override = m
		_dim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(_dim)
		_dim.position = Vector3(0, 0, -(cam.near + 0.5))
	var mat: StandardMaterial3D = _dim.material_override
	if _dim_tw != null and _dim_tw.is_valid():
		_dim_tw.kill()
	_dim_tw = create_tween()
	_dim_tw.tween_property(mat, "albedo_color:a", alpha, 0.12)
	_dim_tw.tween_interval(hold)
	_dim_tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)


func sfx(name: String, db: float = 0.0) -> void:
	if name == "" or not is_inside_tree():
		return
	var s: Node = get_node_or_null("/root/Sfx")
	if s != null:
		s.call("play", name, db)
