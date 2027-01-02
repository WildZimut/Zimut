class_name EntityView
extends Node2D
## EntityView.gd — Représentation visuelle d'une entité (sprite, ombre, barre de vie,
## statuts, animations). La logique de jeu reste dans GameManager.

const FLASH_SHADER := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 sprite_tint;
void vertex() {
	sprite_tint = COLOR;
}
uniform vec4 outline_color : source_color = vec4(1.0, 0.9, 0.3, 1.0);
uniform float outline : hint_range(0.0, 6.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline;
	float a = 0.0;
	if (outline > 0.0) {
		a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	}
	vec4 base = vec4(mix(c.rgb * sprite_tint.rgb, vec3(1.0), flash), c.a * sprite_tint.a);
	COLOR = c.a > 0.1 ? base : vec4(outline_color.rgb, a * outline_color.a * sprite_tint.a);
}
"""

## V385 : ombre portée adoucie des personnages 3D (flou à 12 prises sur l'alpha de la silhouette, rayon en pixels de texture).
## Le shader remplace la couleur de modulation : l'opacité est donc passée par le paramètre « opacity ».
const SOFT_SHADOW_SHADER := """
shader_type canvas_item;
uniform float radius = 6.0;
uniform float opacity = 0.35;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * radius;
	float a = texture(TEXTURE, UV).a * 0.20;
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * 0.5236;
		float r = (i % 2 == 0) ? 1.0 : 0.55;
		a += texture(TEXTURE, UV + vec2(cos(ang), sin(ang)) * px * r).a * 0.0667;
	}
	COLOR = vec4(0.0, 0.0, 0.0, min(a, 1.0) * opacity);
}
"""

static var _shader: Shader = null
static var _soft_shadow_shader: Shader = null

var entity: Dictionary = {}
var sprite: Sprite2D = null
var height: float = 96.0
var _combat_hud: Node2D
var shown_pv: float = 0.0
var ghost_pv: float = 0.0
var preview_text: String = ""
var hovered: bool = false
var dying: bool = false

var _t: float = 0.0
var _flash: float = 0.0
var _shake: float = 0.0
var _hop: float = 0.0
var cast_lift := 0.0
var _moving: bool = false
var _float_count: int = 0
var _float_decay: float = 0.0
var _combo: int = 0
var _has_tex: bool = false
var _mat: ShaderMaterial = null
# V30 : profondeur (ombre portée, contre-jour, lumière du biome, touffes devant les pieds)
var _shadow: Sprite2D = null
var _rim: Sprite2D = null
## V361 : contour sombre par 4 copies de la silhouette décalées en diagonale, derrière le sprite. Le contour du shader
## (FLASH_SHADER) est coupé sur mobile : sans ces copies, les unités n'avaient aucun contour sur téléphone.
const OUTLINE_PX := 2.85          # décalage des copies (≈ 1,8 px de contour sur les bords droits)
const OUTLINE_PX_ACTIVE := 3.4   # unité active ou survolée
const OUTLINE_DIRS: Array[Vector2] = [Vector2(-0.7071, -0.7071), Vector2(0.7071, -0.7071), Vector2(-0.7071, 0.7071), Vector2(0.7071, 0.7071)]
var _outl: Array[Sprite2D] = []
## Contour / flash par shader : coupé sur mobile (voir _load_texture). Modifiable pour reproduire le rendu du téléphone.
static var shader_outline: bool = not OS.has_feature("mobile")
var _base_sc: float = 1.0
var _light: Dictionary = {}
var _hit_strength := 1.0
var _spell_key := ""
var watch_yaw := 0.0
var _tilt: float = 0.0          # inclinaison (coup reçu), revient à 0
var _kb: Vector2 = Vector2.ZERO # recul (coup reçu), revient à 0
var _stretch: float = 0.0       # étirement d'élan (attaque)
var _lean: float = 0.0          # penché pendant la marche
var _move_dx: float = 0.0
var _falling: bool = false
# V31 : poses (planches d'animation) : <sprite>_back / _walk / _attack / _cast à côté du sprite
var _poses: Dictionary = {}
var _idle_tex: Texture2D = null
var _cur_pose: String = ""
var _pose_t: float = 0.0
var _act_tex: Texture2D = null
var _seq: Array = []
var _cur_tex: Texture2D = null
var _ghost: Sprite2D = null
var _ghost_fade: float = 0.0
## V154 : séquences 3D cuites (tools/bake_hero_seq.gd + tools/pack_hero_seq.py) : <sprite>_seq.txt (JSON, décrit les
## animations) et <sprite>_seq_front.png / _seq_back.png (planches compactes, V157). Quand elles existent, elles
## remplacent les poses PNG : repos, marche, attaque, sort et coup reçu sont de vraies animations image par image.
var _sq_ok: bool = false
var _sq: Dictionary = {}           # animation → {"front": [Texture2D], "back": [...], "dur", "loop", "key", "tips"}
const HERO_HEIGHT_RATIO := 1.10
var _sheet_height := 1.0
var _sq_cell: int = 0
var _sq_act: String = ""           # animation d'action en cours ("attack", "cast", "hit") ou ""
var _sq_act_t: float = 0.0
var _dead_anim: bool = false      # Animation de mort en cours (puis maintenue couchée)
var _dead_t: float = 0.0
var _dead_dur: float = 1.0
var _sq_act_dur: float = 0.4
var _sq_tip: Vector2 = Vector2(-1.0, -1.0)   # bout du bâton dans l'image affichée (pixels de la cellule)
var _ph: float = 96.0              # hauteur de l'image affichée (sert à poser les pieds sur la case)
var _run_path := false
var _path_dir := Vector2.ZERO
var _walk_step: float = 0.16       # V156 : durée d'une case du déplacement en cours (cadence des pas)
var _walk_t0: float = 0.0          # instant de départ du déplacement (la marche commence sur sa première image)
const POSES: Array[String] = ["back", "walk", "attack", "cast"]
## V34 : poses vues de dos (3/4 arrière) : <sprite>_back_idle_2, _back_walk, _back_attack_3, _back_cast…
## (<sprite>_back reste le repos de dos). Rangées sous les clés "back_idle", "back_walk"…
const BACK_POSES: Array[String] = ["idle", "walk", "attack", "cast"]
const MAX_VARIANTS: int = 9
## V35 : réglages de l'animation procédurale (respiration, marche, attaque, sort).
## Les quatre réglages de repos restent lisibles par SpriteBuilder. En combat
## la pose reste fixe. Un fichier <sprite>_anim.txt (JSON,
## exporté par SpriteBuilder) à côté du sprite les surcharge pour ce personnage.
const ANIM_DEFAUT: Dictionary = {
	"respiration": 0.014,       # amplitude d'échelle verticale au repos
	"flottement": 1.6,          # montée/descente au repos (px)
	"vitesse_repos": 2.2,       # pulsation du repos (rad/s)
	"balancement": 0.018,       # oscillation de rotation au repos (rad)
	"rebond_marche": 9.0,       # hauteur des petits sauts de marche (px)
	"ecrasement_marche": 0.07,  # écrasement à chaque appui
	"penche_marche": 0.10,      # inclinaison vers l'avant en marchant
	"elan_attaque": 26.0,       # avancée de la fente (px)
	"recul_attaque": 8.0,       # armé avant la fente (px)
	"etirement_attaque": 1.0,   # multiplicateur de l'étirement d'élan
	"saut_sort": 12.0,          # saut au lancement d'un sort (px)
}
## Bornes de sécurité (un fichier mal réglé ne doit pas casser l'affichage).
const ANIM_MAX: Dictionary = {
	"respiration": 0.08, "flottement": 12.0, "vitesse_repos": 8.0, "balancement": 0.15,
	"rebond_marche": 30.0, "ecrasement_marche": 0.3, "penche_marche": 0.4,
	"elan_attaque": 80.0, "recul_attaque": 30.0, "etirement_attaque": 3.0, "saut_sort": 40.0,
}
static var _anim_cache: Dictionary = {}
var _anim: Dictionary = ANIM_DEFAUT


## Lumière par biome : teinte du personnage, couleur du contre-jour, direction de la
## lumière (écran) et opacité de l'ombre portée.
const LIGHT := {
	"Forêt":    {"tint": Color(1.02, 1.03, 0.96), "rim": Color(1.25, 1.20, 0.80, 0.85), "dir": Vector2(-1.0, -0.6), "shadow": 0.34},
	"Montagne": {"tint": Color(0.96, 1.00, 1.08), "rim": Color(1.05, 1.20, 1.45, 0.85), "dir": Vector2(-1.0, -0.7), "shadow": 0.30},
	"Désert":   {"tint": Color(1.08, 1.02, 0.90), "rim": Color(1.45, 1.20, 0.70, 0.90), "dir": Vector2(-0.6, -1.0), "shadow": 0.42},
	"Donjon":   {"tint": Color(0.88, 0.86, 0.98), "rim": Color(0.90, 0.75, 1.30, 0.75), "dir": Vector2(1.0, -0.6), "shadow": 0.40},
	"Cristaux": {"tint": Color(0.94, 0.92, 1.08), "rim": Color(0.95, 0.85, 1.55, 0.90), "dir": Vector2(1.0, -0.5), "shadow": 0.36},
	"Marées":   {"tint": Color(0.98, 1.03, 1.05), "rim": Color(0.85, 1.35, 1.45, 0.85), "dir": Vector2(-1.0, -0.8), "shadow": 0.30},
	"Vents":    {"tint": Color(1.02, 1.04, 1.06), "rim": Color(1.25, 1.30, 1.35, 0.80), "dir": Vector2(-0.8, -1.0), "shadow": 0.26},
	"Brasier":  {"tint": Color(1.08, 0.94, 0.86), "rim": Color(1.70, 0.95, 0.45, 0.95), "dir": Vector2(1.0, 0.2), "shadow": 0.44},
	"Brumes":   {"tint": Color(0.94, 1.00, 0.97), "rim": Color(0.90, 1.30, 1.10, 0.75), "dir": Vector2(-1.0, -0.6), "shadow": 0.26},
	"Ombres":   {"tint": Color(0.90, 0.86, 1.00), "rim": Color(1.15, 0.80, 1.55, 0.90), "dir": Vector2(1.0, -0.4), "shadow": 0.40},
	"Rouages":  {"tint": Color(1.04, 0.98, 0.92), "rim": Color(1.55, 1.10, 0.60, 0.90), "dir": Vector2(1.0, -0.5), "shadow": 0.40},
	"Arènes":   {"tint": Color(1.08, 0.98, 0.90), "rim": Color(1.60, 1.05, 0.65, 0.90), "dir": Vector2(-0.7, -1.0), "shadow": 0.44},
	"Aimants":  {"tint": Color(0.94, 0.98, 1.08), "rim": Color(0.85, 1.15, 1.65, 0.90), "dir": Vector2(1.0, -0.6), "shadow": 0.38},
}


static func light_of(biome: String) -> Dictionary:
	return LIGHT.get(biome, LIGHT["Forêt"])


## Couleur de la pastille de numéro d'ordre : héros bleu, ennemi rouge, invocation verte.
static func ord_color(e: Dictionary) -> Color:
	if String(e.get("entity_type", "")) == "Summon":
		return Color(0.40, 0.85, 0.55)
	if String(e.get("team", "")) == "enemy":
		return Color(0.88, 0.16, 0.13)
	return Color(0.45, 0.70, 1.0)


## Couleur du chiffre dans la pastille : clair sur une pastille foncée (ennemis), sombre sinon.
static func ord_text_color(e: Dictionary) -> Color:
	return Color(1, 1, 1) if ord_color(e).get_luminance() < 0.5 else Color(0.1, 0.05, 0.0)


var _contact: Sprite2D = null   # ombre de contact sous les pieds (V390 : plus marquée pour les modèles 3D)
var _base_mod: Color = Color.WHITE   # V68 : teinte permanente (variantes de mécanismes)
static var _contact_tex: GradientTexture2D = null
static func _contact_texture() -> GradientTexture2D:
	if _contact_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		_contact_tex = GradientTexture2D.new()
		_contact_tex.gradient = g
		_contact_tex.fill = GradientTexture2D.FILL_RADIAL
		_contact_tex.fill_from = Vector2(0.5, 0.5)
		_contact_tex.fill_to = Vector2(1.0, 0.5)
		_contact_tex.width = 96
		_contact_tex.height = 96
	return _contact_tex


func setup(e: Dictionary) -> void:
	entity = e
	shown_pv = float(e["current_pv"])
	ghost_pv = shown_pv
	_light = light_of(_current_biome())
	# V62 : ombre de contact (ellipse douce sous les pieds) → l'unité se détache du sol
	var contact := Sprite2D.new()
	_contact = contact
	contact.texture = _contact_texture()
	contact.position = Vector2(0, -4)
	var k: float = _size_mult()
	contact.scale = Vector2(1.5 * k, 0.62 * k)
	contact.self_modulate = Color(0, 0, 0, 0.70)
	contact.z_index = -1
	add_child(contact)
	_shadow = Sprite2D.new()
	_shadow.centered = true
	add_child(_shadow)
	for i: int in OUTLINE_DIRS.size():
		var o := Sprite2D.new()
		o.visible = false
		add_child(o)
		_outl.append(o)
	_rim = Sprite2D.new()
	add_child(_rim)
	sprite = Sprite2D.new()
	add_child(sprite)
	_load_texture()
	_setup_depth()
	_load_poses()
	if not _poses.is_empty():
		_ghost = Sprite2D.new()
		_ghost.modulate.a = 0.0
		add_child(_ghost)
	# Health/statuses are above ALL fighters, not behind their own sprite.
	_combat_hud = Node2D.new()
	_combat_hud.name = "CombatHud"
	_combat_hud.z_as_relative = false
	_combat_hud.z_index = 180
	_combat_hud.draw.connect(_draw_combat_hud)
	add_child(_combat_hud)
	set_process(true)


## Réglages d'animation du sprite [tex_path] : <base>_anim.txt (JSON) s'il existe,
## sinon les valeurs par défaut. Mis en cache par chemin.
static func anim_params(tex_path: String) -> Dictionary:
	if tex_path == "":
		return ANIM_DEFAUT
	var base: String = tex_path.get_basename()
	if _anim_cache.has(base):
		return _anim_cache[base]
	var out: Dictionary = ANIM_DEFAUT.duplicate()
	var path: String = base + "_anim.txt"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k: String in ANIM_DEFAUT.keys():
					var v: Variant = (parsed as Dictionary).get(k, null)
					if v is float or v is int:
						out[k] = clampf(float(v), 0.0, float(ANIM_MAX[k]))
			else:
				push_warning("Réglages d'animation illisibles : " + path)
	_anim_cache[base] = out
	return out


func _a(k: String) -> float:
	return float(_anim.get(k, ANIM_DEFAUT[k]))


static func sheet_height_ratio(e: Dictionary) -> float:
	return HERO_HEIGHT_RATIO if e.get("team") == "player" and e.get("entity_type") == "Player" else 1.0


## Les planches dessinées ont priorité en mode sprites. Les anciennes séquences
## compactes et les PNG individuels restent disponibles si une planche manque.
static func combat_sheet_base(e: Dictionary, biome: String) -> String:
	if e.get("entity_type") == "Summon" or e.get("proc", "") != "":
		return ""
	var key := ""
	if e.get("boss", false):
		var nation := String(e.get("nation_boss", ""))
		if e.get("team") != "enemy" or not Nations.DATA.has(nation):
			return ""
		key = "boss_" + String(Nations.DATA[nation]["folder"])
	elif e.get("team") == "player" and e.get("entity_type") == "Player":
		key = sprite_key(String(e.get("classe", "")))
		if key == "mage":
			return "res://assets/sprites/players/mage"
	elif e.get("team") == "enemy":
		var tex := Nations.enemy_texture(e, biome)
		if tex != null:
			key = tex.resource_path.get_file().get_basename()
	if key == "":
		return ""
	var base := "res://assets/sprites/combat/" + key
	return base if FileAccess.file_exists(base + "_seq.txt") else ""


func _modular_player() -> bool:
	return String(entity.get("team", "")) == "player" and HeroGearRig.active() and HeroUnlock.ACTIVE_CLASSES.has(String(entity.get("classe", "")))


func _load_poses() -> void:
	_idle_tex = sprite.texture
	if _modular_player():
		_try_clip_model()
		return
	if not _has_tex or sprite.texture == null:
		return
	_idle_tex = sprite.texture
	var base: String = _idle_tex.resource_path.get_basename()
	if base == "":
		return
	var settings := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	if settings == null or not bool(settings.get("hero_3d_direct")):
		var sheet := combat_sheet_base(entity, _current_biome())
		if sheet != "" and _load_seq(sheet):
			return
	if _load_seq(base):
		# V380 : un héros à planches cuites peut aussi avoir un modèle « à clips » (Sylvain refait sous Blender) : ses clips
		# remplacent alors les tables des planches dès que le modèle est prêt (les planches restent le repli).
		if Hero3D.is_clip_model(Hero3D.model_key(entity, _current_biome())):
			_try_clip_model()
		else:
			_try_hero_3d()
		return
	# V32 : plusieurs variantes par pose (<sprite>_attack, _attack_2, _attack_3…, _idle_2, _idle_3)
	for pz: String in POSES + ["idle"]:
		var list: Array = _load_variants(base + "_" + pz, pz == "idle")
		if not list.is_empty():
			_poses[pz] = list
	# V34 : vue de dos de chaque pose
	for pz: String in BACK_POSES:
		var blist: Array = _load_variants(base + "_back_" + pz, pz == "idle")
		if not blist.is_empty():
			_poses["back_" + pz] = blist
	_try_clip_model()


## <stem>.png puis <stem>_2.png … <stem>_9.png (sans le premier si skip_first : repos de base).
func _load_variants(stem: String, skip_first: bool) -> Array:
	var list: Array = []
	for k: int in range(1, MAX_VARIANTS + 1):
		if skip_first and k == 1:
			continue
		var path: String = "%s.png" % stem if k == 1 else "%s_%d.png" % [stem, k]
		if ResourceLoader.exists(path):
			var t: Texture2D = load(path) as Texture2D
			if t != null:
				list.append(t)
	return list


## Le personnage regarde vers le haut de l'écran (on le voit de dos).
func _facing_back() -> bool:
	return CombatFacing.looks_back(entity)


## Poses d'un type selon l'orientation : la version de dos si elle existe, sinon celle de face.
func _pool(pz: String, back: bool) -> Array:
	if back and _poses.has("back_" + pz):
		return _poses["back_" + pz]
	return _poses.get(pz, [])


## Le pas d’appui et le retour en garde utilisent deux dessins supplémentaires
## de la même planche. La cadence est doublée, la durée et la frappe ne bougent pas.
const FOOTWORK := {
	"mage": [1, 3], "sylvain": [1, 0], "druide": [0, 3], "heal": [0, 2],
	"chasseur": [1, 3], "tank": [2, 0], "assassin": [3, 0], "champion": [1, 0],
	"artificier": [0, 2], "invocateur": [1, 2], "magnetiseur": [2, 0], "geomancien": [1, 3],
}


static func prepare_actions(base: String, anims: Dictionary) -> void:
	var steps: Array = FOOTWORK.get(base.get_file(), [])
	if steps.is_empty() or not (base.ends_with("/players/mage") or base.contains("/sprites/combat/")):
		return
	var walk: Dictionary = anims.walk
	for role: String in ["attack", "cast", "volley"]:
		if not anims.has(role):
			continue
		var clip: Dictionary = anims[role]
		for side: String in ["front", "back"]:
			# Les repères suivent les mêmes dessins que les pieds, y compris de dos.
			for track: String in ["frames", "tips"]:
				var src: Array = clip[track][side]
				var poses: Array = []
				for pose in src:
					poses.append(pose)
					poses.append(pose)
				poses[0] = walk[track][side][steps[0]]
				poses[-1] = walk[track][side][steps[1]]
				clip[track][side] = poses
		clip.key = int(clip.key) * 2


## V154 : charge les séquences 3D de <base>_seq.txt (voir plus haut). Renvoie true si le sprite en a.
func _load_seq(base: String) -> bool:
	var jp: String = base + "_seq.txt"
	if not FileAccess.file_exists(jp):
		return false
	var f := FileAccess.open(jp, FileAccess.READ)
	if f == null:
		return false
	var meta: Variant = JSON.parse_string(f.get_as_text())
	if not (meta is Dictionary):
		push_warning("Séquences illisibles : " + jp)
		return false
	prepare_actions(base, meta.anims)
	var sheets := {}
	for view: String in ["front", "back"]:
		var path: String = "%s_seq_%s.png" % [base, view]
		if not ResourceLoader.exists(path):
			push_warning("Planche de séquences absente : " + path)
			return false
		sheets[view] = load(path)
		if sheets[view] == null:
			return false
	var cell: int = int(meta["cell"])
	var shared_by_view := {"front": {}, "back": {}}
	for an: String in (meta["anims"] as Dictionary).keys():
		var info: Dictionary = (meta["anims"] as Dictionary)[an]
		var entry := {"dur": float(info["dur"]), "loop": bool(info["loop"]), "key": int(info["key"]), "tips": info["tips"]}
		for view2: String in ["front", "back"]:
			# V157 : planches compactes. Chaque image est rognée (x, y, l, h dans la planche) et replacée dans sa
			# cellule par les marges de l'AtlasTexture (dx, dy) ; deux images identiques partagent la même texture.
			var frames: Array = []
			var shared: Dictionary = shared_by_view[view2]
			for r: Array in ((info["frames"] as Dictionary)[view2] as Array):
				var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
				var key: String = "%d,%d" % [int(r[0]), int(r[1])]
				if not shared.has(key):
					var at := AtlasTexture.new()
					at.atlas = sheets[view2]
					at.region = rect
					at.margin = Rect2(float(r[4]), float(r[5]), float(cell) - rect.size.x, float(cell) - rect.size.y)
					shared[key] = at
				frames.append(shared[key])
			entry[view2] = frames
		_sq[an] = entry
	if not _sq.has("idle"):
		_sq.clear()
		return false
	_sq_ok = true
	_sq_cell = cell
	# le personnage occupe char_frac de la cellule : on l'affiche à la même hauteur que les autres sprites
	var target_h: float = _target_height()
	var sc: float = target_h / (float(cell) * float(meta["char_frac"]))
	_base_sc = sc
	_sheet_height = sheet_height_ratio(entity) if uses_combat_sheet() else 1.0
	sprite.scale = Vector2(sc, sc * _sheet_height)
	height = target_h * _sheet_height
	_ph = float(cell) * sc
	sprite.position = Vector2(0, -_ph * 0.5 + 6.0 - _foot_shift(sc))
	var first: Texture2D = (_sq["idle"]["front"] as Array)[0]
	sprite.texture = first
	return true


## Image à afficher : action en cours (attaque, sort, coup reçu), sinon marche ou repos en boucle.
## V161 (prototype) : héros rendu en 3D direct à la place des planches cuites (option « 3D en direct »). Les planches restent
## chargées : elles fournissent les durées, images clés et le repli tant que le modèle n'est pas prêt.
var _h3d: Hero3D = null

func _try_hero_3d() -> void:
	# autoload lu via l'arbre (pas par son identifiant) : les scripts d'outils compilés avant les autoloads restent chargeables
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	if gs == null or not bool(gs.get("hero_3d_direct")):
		return
	var key: String = Hero3D.model_key(entity, _current_biome())
	if key == "" or Hero3D.is_clip_model(key):
		return
	if not is_inside_tree():
		await tree_entered     # le squelette 3D a besoin de transformations globales
	var h := Hero3D.new()
	add_child(h)
	if not h.setup(key):
		h.queue_free()
		return
	_h3d = h


## V163 : personnages à animations intégrées (Tharok, Ingénieur) : pas de planches cuites, donc ni durées ni images clés à
## lire dans un _seq.txt. Le modèle 3D les fournit (Hero3D.MODELS[..]["clips"]) : on fabrique les mêmes tables que _load_seq,
## dès que le rendu 3D est prêt. D'ici là (ou en cas d'échec), l'ancien sprite 2D reste affiché.
func _try_clip_model() -> void:
	var modular := _modular_player()
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	if not modular and (gs == null or not bool(gs.get("hero_3d_direct"))):
		return
	var key: String = String(entity.get("classe", "")) if modular else Hero3D.model_key(entity, _current_biome())
	if not modular and (key == "" or not Hero3D.is_clip_model(key)):
		return
	if not is_inside_tree():
		await tree_entered
	var h := Hero3D.new()
	add_child(h)
	if not h.setup(key, _target_height() / (float(Hero3D.CELL) * Hero3D.CHAR_FRAC) * _screen_px_scale(), modular):
		h.queue_free()
		return
	await h.framed
	if not is_instance_valid(self) or not h.ready_ok:
		return
	_h3d = h
	var n: int = Hero3D.CLIP_FRAMES
	var clips: Dictionary = Hero3D.profile(key).get("clips", {})
	if modular:
		clips = {"idle": {"dur": 1.8, "loop": true, "key": 0.0}, "walk": {"dur": 0.65, "loop": true, "key": 0.0},
			"run": {"dur": 0.52, "loop": true, "key": 0.0}, "attack": {"dur": 0.60, "loop": false, "key": 0.48}, "volley": {"dur": 0.60, "loop": false, "key": 0.48}, "ranged": {"dur": 0.60, "loop": false, "key": 0.48},
			"cast": {"dur": 0.72, "loop": false, "key": 0.52}, "hit": {"dur": 0.35, "loop": false, "key": 0.25},
			"victory": {"dur": 0.60, "loop": false, "key": 0.45},
			"dodge": {"dur": 0.5, "loop": false, "key": 0.3},
			"dead": {"dur": 0.60, "loop": false, "key": 0.65}}
	for an: String in clips.keys():
		var m: Dictionary = clips[an]
		var fr: Array = []
		fr.resize(n)
		fr.fill(h.texture())
		_sq[an] = {"dur": float(m["dur"]), "loop": bool(m["loop"]), "key": roundi(float(m["key"]) * float(n)),
			"tips": {}, "front": fr, "back": fr}
	_sq_ok = true
	_sheet_height = 1.0
	_sq_cell = h.vp.size.x     # V386 : résolution réglée sur la taille d'affichage (1 texel ≈ 1 pixel écran)
	var target_h: float = _target_height()
	var sc: float = target_h / (float(Hero3D.CELL) * Hero3D.CHAR_FRAC)
	_base_sc = sc / h.res_k
	_set_filter_3d()
	# Switch the texture and scale atomically. Never scale the portrait as a viewport.
	_has_tex = true
	sprite.show()
	if _idle_tex == null:
		_idle_tex = h.texture()
	_apply_tex(h.texture())
	sprite.scale = Vector2(_base_sc, _base_sc)
	height = target_h
	_ph = float(Hero3D.CELL) * sc
	sprite.position = Vector2(0, -_ph * 0.5 + 6.0)


## V386 : pixels écran par pixel logique (étirement de la fenêtre × zoom de la caméra du plateau).
func _screen_px_scale() -> float:
	var vp: Viewport = get_viewport()
	if vp == null:
		return 1.0
	var z: float = vp.get_final_transform().get_scale().x
	var cam: Camera2D = vp.get_camera_2d()
	if cam != null:
		z *= cam.zoom.x
	return z


## V386 : arrondit la position d'affichage au pixel (un sprite posé entre deux pixels est rééchantillonné, donc flou).
func _snap_px(local_pos: Vector2) -> Vector2:
	var t: Transform2D = get_global_transform_with_canvas()
	var scr: Vector2 = t * local_pos
	return local_pos + t.affine_inverse().basis_xform(scr.round() - scr)


## V386 : le projet affiche les sprites en « nearest » ; un rendu 3D réduit ainsi crénelle. Le rendu étant à la taille écran,
## le filtrage linéaire donne un trait propre pour le sprite et ses copies (contour, liseré, ombre).
func _set_filter_3d() -> void:
	if _contact != null:   # V390 : ancrage au sol — ellipse de contact plus large et plus sombre
		var k: float = _size_mult()
		_contact.scale = Vector2(1.8 * k, 0.74 * k)
		_contact.self_modulate = Color(0, 0, 0, 0.82)
	var f: int = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.texture_filter = f
	_rim.texture_filter = f
	_shadow.texture_filter = f
	for o: Sprite2D in _outl:
		o.texture_filter = f


## Texture 3D en direct : mêmes règles de temps que les planches (action en cours, marche, repos), mais avec une phase continue.
func _seq_tex_3d() -> Texture2D:
	var back: bool = _facing_back()
	var view: String = "back" if back else "front"
	sprite.flip_h = false   # V391 : le modèle se tourne (±34°) au lieu d'être inversé : l'arme reste dans la bonne main
	var side: float = _side_3d()
	if _dead_anim:
		_h3d.show_pose("dead", clampf(_dead_t / _dead_dur, 0.0, 1.0), back, side)
		return _h3d.texture()
	if _sq_act != "":
		var info: Dictionary = _sq[_sq_act]
		var n: int = (info[view] as Array).size()
		var ph: float = _sq_act_t / _sq_act_dur
		if ph < 1.0:
			# la planche cuite montre l'image i à la phase i/(n-1) pendant [i/n, (i+1)/n[ : on garde l'image clé au même instant
			_h3d.show_pose(_sq_act, minf(ph * float(n) / float(n - 1), 1.0), back, side, _hit_strength, _spell_key)
			_sq_tip = _h3d.tip_px()
			return _h3d.texture()
		_sq_act = ""
	var an: String = "walk" if (_moving and _sq.has("walk")) else "idle"
	var ph2 := 0.0
	if an == "walk":
		ph2 = fposmod((_t - _walk_t0) / (_walk_step * 2.0), 1.0)
	elif _modular_player():
		var frames := 16.0 if GfxQuality.low() else 32.0
		ph2 = floorf(fposmod(_t / 3.2,1.0)*frames)/frames
	_h3d.show_pose(an, ph2, back, side, 1.0, "", shown_pv / maxf(1.0, float(entity.get("max_pv", 1))), watch_yaw)
	_sq_tip = _h3d.tip_px()
	return _h3d.texture()


func _seq_tex() -> Texture2D:
	if _h3d != null and _h3d.ready_ok:
		return _seq_tex_3d()
	var back: bool = _facing_back()
	if uses_combat_sheet():
		# La planche regarde à gauche de face et à droite de dos.
		var dir := _grid_dir_to_screen(CombatFacing.direction(entity))
		if _moving:
			dir = _path_dir
			back = dir.y < 0.0
		elif dir == Vector2.ZERO:
			dir.x = _move_dx
		sprite.flip_h = dir.x < 0.0 if back else dir.x > 0.0
	var view: String = "back" if back else "front"
	if _dead_anim:
		var fall: Array = _sq["dead"][view]
		return fall[mini(fall.size() - 1, int(_dead_t / _dead_dur * fall.size()))]
	if _sq_act != "":
		var info: Dictionary = _sq[_sq_act]
		var fr: Array = info[view]
		var idx: int = int(_sq_act_t / _sq_act_dur * float(fr.size()))
		if idx < fr.size():
			_sq_tip = _sq_tip_of(info, view, idx)
			return fr[idx]
		_sq_act = ""
	var an: String = "walk" if (_moving and _sq.has("walk")) else "idle"
	if an == "walk" and _run_path and _sq.has("run"):
		an = "run"
	var info2: Dictionary = _sq[an]
	var fr2: Array = info2[view]
	var idx2: int = 0
	if an in ["walk", "run"]:
		# V156 : un cycle de marche (deux pas) couvre deux cases, quelle que soit la vitesse du déplacement
		idx2 = int((_t - _walk_t0) / (_walk_step * 2.0) * float(fr2.size())) % fr2.size()
	_sq_tip = _sq_tip_of(info2, view, idx2)
	return fr2[idx2]


func _sq_tip_of(info: Dictionary, view: String, idx: int) -> Vector2:
	var arr: Array = (info["tips"] as Dictionary).get(view, [])
	if idx < arr.size():
		var p: Array = arr[idx]
		return Vector2(float(p[0]), float(p[1]))
	return Vector2(-1.0, -1.0)


## Facteur de durée d'une action (même règle que les poses PNG : durée demandée / 0,6 s, réglage « vitesse des animations »).
func _sq_mult(dur: float) -> float:
	var m: float = clampf(dur / 0.6, 0.7, 1.4)
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and gs.has_method("anim_duration_mult"):
		m *= float(gs.call("anim_duration_mult"))
	return m


func _sq_start(pz: String, dur: float) -> void:
	if not _sq.has(pz):
		return
	_sq_act = pz
	_sq_act_t = 0.0
	_sq_act_dur = float(_sq[pz]["dur"]) * _sq_mult(dur)


## Délai (s) entre le début de l'action [pz] et son image clé (impact du coup, sommet du geste du sort) : les effets
## (projectile, éclat, onde) partent à ce moment-là. 0 sans séquences 3D.
func impact_delay(pz: String) -> float:
	if not _sq_ok or not _sq.has(pz):
		return 0.0
	var info: Dictionary = _sq[pz]
	var n: int = (info["front"] as Array).size()
	return float(info["key"]) / float(n) * float(info["dur"]) * _sq_mult(0.6)


## Position (coordonnées du plateau) du bout du bâton dans l'image affichée ; [fallback] sans séquences 3D.
func tip_position(fallback: Vector2) -> Vector2:
	if not _sq_ok or _sq_tip.x < 0.0 or sprite == null:
		return fallback + Vector2.UP * cast_lift
	var half: float = float(_sq_cell) * 0.5
	var fx: float = -1.0 if sprite.flip_h else 1.0
	var local := Vector2((_sq_tip.x - half) * fx, _sq_tip.y - half)
	return position + sprite.transform * local


func has_pose(pz: String) -> bool:
	return _poses.has(pz)


## Joue une action. Chaque sort a sa propre chorégraphie (graine = nom du sort + classe) :
## élan éventuel (incantation, marche ou variante de repos) puis 1 à 2 frappes, enchaînées vite
## avec un fondu très court entre les poses. Sans clé : tirage au hasard.
func play_pose(pz: String, dur: float = 0.5, key: String = "") -> void:
	if _sq_ok:
		_spell_key = key
		_sq_start(pz, dur)
		return
	# V34 : de dos avec des poses d'action de dos, on ne joue que des poses de dos (jamais de mélange
	# face/dos) ; sans poses d'action de dos, on garde les poses de face comme avant.
	var back: bool = _facing_back() and (_poses.has("back_attack") or _poses.has("back_cast"))
	var atk: Array
	var cst: Array
	var walk: Array
	var rest: Array
	if back:
		atk = _poses.get("back_attack", [])
		cst = _poses.get("back_cast", [])
		walk = _poses.get("back_walk", [])
		rest = _poses.get("back_idle", []) + _poses.get("back", [])
	else:
		atk = _poses.get("attack", [])
		cst = _poses.get("cast", [])
		walk = _poses.get("walk", [])
		rest = _poses.get("idle", [])
	if atk.is_empty() and cst.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	if key != "":
		rng.seed = absi(("%s|%s|%s" % [key, String(entity.get("classe", "")), pz]).hash())
	else:
		rng.randomize()
	var main_pool: Array = atk if (pz == "attack" and not atk.is_empty()) or cst.is_empty() else cst
	var lead_pool: Array = []
	for t in cst + walk + rest:
		if not main_pool.has(t):
			lead_pool.append(t)
	var picks: Array = main_pool.duplicate()
	# mélange déterministe
	for k: int in range(picks.size() - 1, 0, -1):
		var r: int = rng.randi_range(0, k)
		var tmp = picks[k]
		picks[k] = picks[r]
		picks[r] = tmp
	_seq.clear()
	var speed: float = clampf(dur / 0.6, 0.7, 1.4)
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and gs.has_method("anim_duration_mult"):
		speed *= float(gs.call("anim_duration_mult"))
	if not lead_pool.is_empty() and rng.randf() < 0.55:
		_seq.append([lead_pool[rng.randi_range(0, lead_pool.size() - 1)], 0.09 * speed])
	var n: int = 1 if picks.size() < 2 else (2 if rng.randf() < 0.7 else 1)
	for k2: int in range(n):
		_seq.append([picks[k2], (0.12 if k2 < n - 1 else 0.20) * speed])
	_next_seq()


func _next_seq() -> void:
	if _seq.is_empty():
		_act_tex = null
		_pose_t = 0.0
		return
	var step: Array = _seq.pop_front()
	_act_tex = step[0]
	_pose_t = float(step[1])


## Texture voulue : action en cours, marche (foulée : marche / repos en alternance),
## dos (orientation vers le haut de l'écran), petite variante de repos de temps en temps.
func _wanted_tex() -> Texture2D:
	if _sq_ok:
		return _seq_tex()
	if _act_tex != null:
		return _act_tex
	# Les anciennes poses statiques suivent aussi la visée après pivot/attaque.
	# Une séquence ou un déplacement en cours garde sa propre orientation.
	if not _moving:
		face_screen_dx(CombatFacing.to_screen(CombatFacing.direction(entity)).x)
	var back: bool = _facing_back() and _poses.has("back")
	var rest: Texture2D = _poses["back"][0] if back else _idle_tex
	# V34 : foulée sur toutes les poses de marche (walk, walk_2…), de face ou de dos, entre deux repos
	var walk: Array = _pool("walk", back) if (not back or _poses.has("back_walk")) else []
	if _moving and not walk.is_empty():
		var step: int = int(_t / clampf(_walk_step, 0.14, 0.2))
		if step % 2 == 1:
			return rest
		return walk[(step >> 1) % walk.size()]
	return rest


func _apply_tex(t: Texture2D) -> void:
	if t == null or t == _cur_tex or _idle_tex == null:
		return
	# fondu court : l'ancienne pose s'efface pendant que la nouvelle apparaît (pas pour les séquences image par image)
	if _ghost != null and _cur_tex != null and not _sq_ok:
		_ghost.texture = _cur_tex
		_ghost.modulate.a = 0.85
		_ghost_fade = 0.85
		_stretch = maxf(_stretch, 0.35)
	_cur_tex = t
	sprite.texture = t
	_rim.texture = t
	_shadow.texture = t
	_shadow.offset = Vector2(0, -float(t.get_height()) * 0.5)
	# même échelle que la pose de repos : la taille du personnage ne change pas
	if not _sq_ok:
		height = float(t.get_height()) * _base_sc
		_ph = height


## Couleur du contour : bleu nuit pour les alliés, rouge sombre pour les ennemis (multipliée à la silhouette).
static func outline_color(ent: Dictionary) -> Color:
	return Color(0.04, 0.10, 0.24) if String(ent.get("team", "")) == "player" else Color(0.26, 0.05, 0.05)


## Les copies de contour suivent le sprite (texture, pose, échelle). Pas de contour pour les entités posées.
func _sync_outline() -> void:
	var show: bool = _has_tex and sprite.visible and not _falling and not _is_static()
	var active: bool = bool(entity.get("is_active", false))
	var d: float = OUTLINE_PX_ACTIVE if (active or hovered) else OUTLINE_PX
	var oc: Color = outline_color(entity)
	var a_mul: float = 1.0
	if _is3d():
		# V386 : trait net façon Dofus — environ 1 pixel écran (1,5 si actif), sombre et presque opaque, quelle que soit l'échelle
		var inv: float = 1.0 / maxf(_screen_px_scale(), 0.25)
		d = (2.1 if d == OUTLINE_PX_ACTIVE else 1.5) * inv
		a_mul *= 0.92
	elif show:
		# Sur les sprites aussi, garder un trait lisible au zoom arrière sans épaissir au zoom avant.
		d *= clampf(1.0 / maxf(_screen_px_scale(), 0.25), 0.65, 1.65)
	# Android sans shader de contour : liseré supérieur actif, encre du camp sous les pieds.
	var top: Color = oc
	if _mat == null:
		if active:
			top = Color(1.0, 0.82, 0.32)
		elif hovered:
			top = Color.WHITE if entity.get("team") == "player" else Color(1.0, 0.44, 0.31)
	for i: int in _outl.size():
		var o: Sprite2D = _outl[i]
		o.visible = show
		if not show:
			continue
		o.texture = sprite.texture
		o.offset = sprite.offset
		o.centered = sprite.centered
		o.flip_h = sprite.flip_h
		o.scale = sprite.scale
		o.rotation = sprite.rotation
		o.skew = sprite.skew
		o.position = sprite.position + OUTLINE_DIRS[i] * d
		o.self_modulate = Color(top if OUTLINE_DIRS[i].y < 0.0 else oc, sprite.self_modulate.a * sprite.modulate.a * a_mul)


## V385 : personnage rendu en 3D direct (contours, ombre, anneau et touffes sont adoucis : il se fond dans le plateau).
func _is3d() -> bool:
	return _h3d != null and _h3d.ready_ok


## Entités posées (terrain, mécanismes, balises) : pas de respiration ni de touffes.
func _is_static() -> bool:
	return bool(entity.get("static", false)) or bool(entity.get("terrain", false)) or bool(entity.get("beacon", false))


func _setup_depth() -> void:
	if not _has_tex:
		_shadow.visible = false
		_rim.visible = false
		return
	var tex: Texture2D = sprite.texture
	# Ombre portée : la silhouette, aplatie et projetée à l'opposé de la lumière
	_shadow.texture = tex
	_shadow.offset = Vector2(0, -float(tex.get_height()) * 0.5)
	_shadow.self_modulate = Color(0.02, 0.02, 0.05, float(_light["shadow"]))
	var ld: Vector2 = (_light["dir"] as Vector2).normalized()
	_shadow.skew = clampf(ld.x * 0.75, -0.9, 0.9)
	# Contre-jour : copie claire derrière le sprite, décalée vers la lumière
	_rim.texture = tex
	_rim.self_modulate = _light["rim"]
	sprite.self_modulate = _light["tint"]


## Profondeur du plateau : 0 au fond (haut de l'écran), 1 au premier plan.
func _depth_factor() -> float:
	var tree: SceneTree = get_tree()
	var gm: Node = tree.root.get_node_or_null("GameManager") if tree != null else null
	var n: int = int(gm.get("grid_size")) if gm != null else 10
	return clampf(position.y / maxf(1.0, float(2 * (n - 1)) * 32.0), 0.0, 1.0)


## Nom de fichier d'un sprite : minuscules, sans accents, « - » et espaces -> « _ »
## (« Sirène » -> sirene, « Homme-Faucon » -> homme_faucon).
static func sprite_key(raw: String) -> String:
	var k: String = raw.to_lower()
	for pair in [["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["à", "a"], ["â", "a"], ["î", "i"],
			["ï", "i"], ["ô", "o"], ["û", "u"], ["ù", "u"], ["ç", "c"]]:
		k = k.replace(pair[0], pair[1])
	return k.replace("-", "_").replace(" ", "_")


## Skin des boss nommés (nom du boss -> fichier de sprite).
const BOSS_SKINS := {
	"Gobelin Roi": "gobelin_boss", "Troll Géant": "troll_boss", "Dragon": "dragonnet_boss",
	"Squelette Seigneur": "squelette_boss", "Loup Alpha": "loup_boss",
}

## Clé de biome pour les variantes de skin ("" = forêt / sans variante).
static func _biome_key() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return ""
	var gm: Node = tree.root.get_node_or_null("GameManager")
	if gm == null:
		return ""
	match String(gm.get("fight_biome")):
		"Montagne":
			return "montagne"
		"Désert":
			return "desert"
	return ""


## Biome du combat en cours ("" hors combat).
static func _current_biome() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return ""
	var gm: Node = tree.root.get_node_or_null("GameManager")
	return String(gm.get("fight_biome")) if gm != null else ""


## Noms de fichiers de sprite à essayer, par ordre de priorité.
static func skin_names(ent: Dictionary) -> Array[String]:
	var classe: String = String(ent.get("classe", ""))
	var out: Array[String] = []
	if bool(ent.get("boss", false)):
		if BOSS_SKINS.has(classe):
			out.append(String(BOSS_SKINS[classe]))
		out.append(sprite_key(classe) + "_boss")
	# Variante de biome (loup blanc en montagne, gobelin sable dans le désert...) pour les ennemis
	if String(ent.get("team", "")) == "enemy":
		var bk: String = _biome_key()
		if bk != "":
			out.append(sprite_key(classe) + "_" + bk)
	out.append(sprite_key(classe))
	var sk: String = String(ent.get("skin", ""))
	if sk != "":
		out.append(sprite_key(sk))
	# V68 : variantes de mécanismes (bombe incendiaire, tourelle lourde…) → sprite de base teinté
	match String(ent.get("mech", "")):
		"bomb":
			out.append("bombe")
		"turret":
			out.append("tourelle")
	return out


func _find_texture() -> Texture2D:
	# Ennemis : sprite de la nation du biome en cours (Forêt = Sylvestre, Désert = Sables, ...)
	if String(entity.get("team", "")) == "enemy":
		var ntex: Texture2D = Nations.enemy_texture(entity, _current_biome())
		if ntex != null:
			return ntex
	var folders: Array[String] = ["enemies", "players"]
	if entity["team"] == "player":
		folders = ["players", "enemies"]
	if entity["entity_type"] == "Summon":
		folders = ["summons", "enemies", "players"]
	for nm: String in skin_names(entity):
		for folder: String in folders:
			for ext: String in ["png", "svg"]:
				var path: String = "res://assets/sprites/%s/%s.%s" % [folder, nm, ext]
				if ResourceLoader.exists(path):
					var res: Resource = load(path)
					if res is Texture2D:
						return res
	return null


## Échelle de taille choisie dans les réglages Graphismes (75 % à 125 %, défaut 100 %).
## EntityView n'existe que sur le plateau du mode Tactique : les autres modes ne changent pas.
func _size_mult() -> float:
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	if gs == null:
		return 1.0
	return float(gs.call("char_scale_mult", String(entity.get("team", ""))))


## Hauteur d'affichage selon le type : héros > ennemis, invocations plus petites,
## Troll/Dragonnet imposants, boss géant — fois l'échelle choisie dans les réglages.
func _target_height() -> float:
	return height_for(entity) * _size_mult() * (0.85 if _modular_player() else 1.0)


## Hauteur d'un boss à l'écran (V359 : 150 → 195 px, +30 %, pour qu'il pèse davantage face aux héros de 104 px).
const BOSS_HEIGHT := 230.0
## V361 : héros, ennemis et invocations agrandis de 10 % pour être mieux distingués sur un écran de téléphone
## (les cases ne changent pas ; le boss, déjà à 195 px, et l'Arbre non plus).
const UNIT_SCALE := 1.30
const BOSS_HEIGHT_BASE := 150.0


static func height_for(ent: Dictionary) -> float:
	if ent.get("sylve_fragment",false):
		return 56.0 * UNIT_SCALE
	if bool(ent.get("boss", false)):
		return BOSS_HEIGHT
	match String(ent.get("classe", "")):
		"Troll":
			return 118.0 * UNIT_SCALE
		"Dragonnet":
			return 100.0 * UNIT_SCALE
		"Arbre":
			return 150.0
	if ent.get("entity_type", "") == "Summon":
		return 76.0 * UNIT_SCALE
	return (104.0 if ent.get("entity_type", "") == "Player" else 92.0) * UNIT_SCALE


func _load_texture() -> void:
	var tex: Texture2D = _find_texture()
	if tex == null:
		_has_tex = false
		height = 78.0
		sprite.visible = false
		return
	_has_tex = true
	sprite.texture = tex
	_anim = anim_params(tex.resource_path)
	var target_h: float = _target_height()
	var max_w: float = (140.0 if String(entity.get("entity_type", "")) == "Player" else 112.0) * target_h / 92.0
	var sc: float = minf(target_h / float(tex.get_height()), max_w / float(tex.get_width()))
	sprite.scale = Vector2(sc, sc)
	_base_sc = sc
	height = float(tex.get_height()) * sc
	_ph = height
	sprite.position = Vector2(0, -height * 0.5 + 6.0)
	# Le shader de contour/flash peut échouer sur certains pilotes Android
	# et rendre le Sprite2D entièrement invisible. Sur mobile, privilégier la
	# texture native : le personnage reste visible même sans contour animé.
	if shader_outline:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = FLASH_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = _shader
		sprite.material = _mat
	else:
		_mat = null
		sprite.material = null
	sprite.visible = true
	if String(entity.get("mech", "")) != "" and not tex.resource_path.get_file().get_basename() == sprite_key(String(entity.get("classe", ""))):
		_base_mod = Color.WHITE.lerp(entity.get("color", Color.WHITE) as Color, 0.55)
		sprite.modulate = _base_mod


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 4.0)
	if _float_decay > 0.0:
		_float_decay -= delta
		if _float_decay <= 0.0:
			_float_count = 0
			_combo = 0
	ghost_pv = move_toward(ghost_pv, shown_pv, maxf(0.0, delta * float(entity.get("max_pv", 100)) * 0.35))
	if ghost_pv < shown_pv:
		ghost_pv = shown_pv
	if not _falling:
		_tilt = move_toward(_tilt, 0.0, delta * 1.6)
		_kb = _kb.move_toward(Vector2.ZERO, delta * 70.0)
	_stretch = move_toward(_stretch, 0.0, delta * 2.5)
	_lean = lerpf(_lean, clampf(_move_dx, -1.0, 1.0) * _a("penche_marche") if _moving else 0.0, minf(1.0, delta * 10.0))
	if _sq_act != "":
		_sq_act_t += delta
		if _sq_act == "cast" and has_meta("channeling"):
			_sq_act_t = minf(_sq_act_t, impact_delay("cast") + 0.001)
	if _dead_anim:
		_dead_t += delta
	if _act_tex != null:
		_pose_t -= delta
		if _pose_t <= 0.0:
			_next_seq()
	if _has_tex and sprite != null and (not _poses.is_empty() or _sq_ok):
		_apply_tex(_wanted_tex())
	if _has_tex and sprite != null:
		var hop_n: float = absf(sin((_t - _walk_t0) * PI / _walk_step)) if _moving else 0.0
		var hop: float = hop_n * _a("rebond_marche") + cast_lift
		# profondeur : un peu plus petit et voilé au fond du plateau
		var df: float = _depth_factor()
		var dsc: float = lerpf(0.94, 1.04, df)
		var sc: float = _base_sc * dsc
		var squash: float = (1.0 - hop_n) * _a("ecrasement_marche") if _moving else 0.0
		var etir: float = _stretch * _a("etirement_attaque")
		var sx: float = sc * (1.0 + etir * 0.10 + squash * 0.6)
		var sy: float = sc * (1.0 - etir * 0.07 - squash)
		var base_pos := Vector2(randf_range(-1.0, 1.0) * _shake * 6.0, -_ph * 0.5 + 6.0 - hop) + _kb
		base_pos.y -= _foot_shift(sy)
		sprite.scale = Vector2(sx, sy * _sheet_height)
		sprite.position = _snap_px(base_pos) if _is3d() else base_pos
		sprite.rotation = _tilt
		sprite.skew = _lean + (signf(_path_dir.x) * 0.055 if _moving and _run_path else 0.0)
		var haze: Color = Color(0.86, 0.90, 1.0).lerp(Color(1, 1, 1), df)
		var tint: Color = _light.get("tint", Color.WHITE)
		var bright: float = lerpf(0.90, 1.03, df)
		sprite.self_modulate = Color(tint.r * haze.r * bright, tint.g * haze.g * bright, tint.b * haze.b * bright)
		# contre-jour : même pose, décalé de 3 px vers la lumière
		var ld: Vector2 = (_light.get("dir", Vector2(-1, -0.6)) as Vector2).normalized()
		_rim.scale = sprite.scale
		_rim.rotation = sprite.rotation
		_rim.skew = sprite.skew
		_rim.flip_h = sprite.flip_h
		_rim.position = sprite.position + ld * 4.0
		_rim.visible = not _falling
		if _is3d():
			_rim.self_modulate = Color(_light["rim"].r, _light["rim"].g, _light["rim"].b, _light["rim"].a * 0.35)
		_sync_outline()
		# ombre portée au sol (ne suit pas le saut, se resserre quand il est en l'air)
		var air: float = clampf(hop / 14.0, 0.0, 1.0)
		_shadow.flip_h = sprite.flip_h
		_shadow.position = Vector2(_kb.x * 0.5, 6.0)
		if _is3d() and _shadow.material == null:
			if _soft_shadow_shader == null:
				_soft_shadow_shader = Shader.new()
				_soft_shadow_shader.code = SOFT_SHADOW_SHADER
			var sm := ShaderMaterial.new()
			sm.shader = _soft_shadow_shader
			sm.set_shader_parameter("radius", 9.0 * _h3d.res_k)
			_shadow.material = sm
		# contre-jour : la lumière vient de l'arrière, l'ombre s'étire vers l'avant (vers le bas de l'écran)
		_shadow.scale = Vector2(sc * (1.0 - air * 0.15), -sc * (0.34 if _is3d() else 0.46) * (1.0 - air * 0.2))
		_shadow.self_modulate.a = minf(0.60, float(_light.get("shadow", 0.35)) * 1.5) * (1.0 - air * 0.35)
		if _shadow.material != null:
			(_shadow.material as ShaderMaterial).set_shader_parameter("opacity", _shadow.self_modulate.a * 0.5)
			_shadow.self_modulate.a = 1.0
		_shadow.visible = not _falling
		if _ghost != null:
			if _ghost_fade > 0.0:
				_ghost_fade = maxf(0.0, _ghost_fade - delta * 11.0)
			_ghost.modulate.a = _ghost_fade
			_ghost.visible = _ghost_fade > 0.01
			_ghost.self_modulate = sprite.self_modulate
			_ghost.scale = sprite.scale
			_ghost.position = sprite.position
			_ghost.rotation = sprite.rotation
			_ghost.skew = sprite.skew
			_ghost.flip_h = sprite.flip_h
		if _mat != null:
			_mat.set_shader_parameter("flash", _flash)
			# Contour sombre permanent pour détacher les sprites du feuillage et du sol.
			# Le contour actif reste plus épais et coloré pour garder le repérage tactique.
			# V65 : contour un peu plus épais et teinté par camp (bleu nuit / rouge sombre).
			# V491 : en affichage lisible, le contour gagne un cran pour détacher l'unité du décor.
			var outline_w: float = 2.6 if BoardColors.readable() else 1.8
			var oc := Color(0.04, 0.10, 0.24, 0.97) if entity["team"] == "player" else Color(0.26, 0.05, 0.05, 0.97)
			if entity.get("is_active", false):
				outline_w = 2.5 + sin(_t * 5.0) * 0.35
				oc = Color(1.0, 0.83, 0.24, 1.0)
			elif hovered:
				outline_w = 2.25
				oc = Color(1, 1, 1, 0.98) if entity["team"] == "player" else Color(1.0, 0.38, 0.28, 1.0)
			if _is3d():
				# V385 : contour fin et translucide (liseré, plus de « sticker »), l'unité active reste repérable
				outline_w *= _h3d.res_k * (0.62 if entity.get("is_active", false) else 0.5)
				oc.a *= 0.55 if entity.get("is_active", false) else 0.42
			_mat.set_shader_parameter("outline", outline_w)
			_mat.set_shader_parameter("outline_color", oc)
	else:
		_hop = absf(sin(_t * 13.0)) * _a("rebond_marche") if _moving else 0.0
	queue_redraw()
	if is_instance_valid(_combat_hud):
		_combat_hud.queue_redraw()


## V391 : côté vers lequel le modèle 3D est tourné (+1 droite de l'écran, −1 gauche) ; les ennemis regardent à gauche au départ.
func _side_3d() -> float:
	if not _moving:
		var dir := _grid_dir_to_screen(CombatFacing.direction(entity))
		if not is_zero_approx(dir.x):
			return signf(dir.x)
	if _move_dx != 0.0:
		return signf(_move_dx)
	return -1.0 if String(entity.get("team", "")) == "enemy" else 1.0


func _foot_shift(sy: float) -> float:
	# La ligne d’appui est à huit pixels du bas de chaque cellule.
	return (_sheet_height - 1.0) * sy * (float(_sq_cell) * 0.5 - 8.0)


func has_volley() -> bool:
	return (uses_combat_sheet() or uses_modular_renderer()) and _sq.has("volley")


func uses_modular_renderer() -> bool:
	return _modular_player() and _is3d()


func uses_combat_sheet() -> bool:
	return _sq_ok and not _is3d() and _sq.has("victory") and _sq.has("run")


## Maintient la dernière image au sol jusqu’au faisceau.
func start_dead_anim() -> float:
	if not (_is3d() or uses_combat_sheet()) or not _sq.has("dead"):
		return 0.0
	_dead_anim = true
	_dead_t = 0.0
	_dead_dur = float(_sq["dead"]["dur"]) * _sq_mult(0.6)
	_sq_act = ""
	return _dead_dur


func face_screen_dx(dx: float) -> void:
	if absf(dx) > 0.1:
		_move_dx = signf(dx)
	if _has_tex and absf(dx) > 0.1 and not _is3d() and not uses_combat_sheet():
		sprite.flip_h = dx < 0.0


func set_hp(pv: float) -> void:
	shown_pv = pv


## V374 : rang du coup dans une série rapprochée (1 = coup isolé) — la série retombe avec les nombres flottants.
func next_combo() -> int:
	_combo = _combo + 1 if _float_decay > 0.0 else 1
	return _combo


func next_float_offset() -> float:
	var off: float = float(_float_count) * 50.0    # V374 : 50 px — un nombre monte pendant que le suivant apparaît
	_float_count += 1
	_float_decay = 0.9
	return off


# ── Animations ─────────────────────────────────────────────────────────────

func _face_step(segment: Vector2) -> void:
	_path_dir = segment
	face_screen_dx(segment.x)


func move_along(points: Array[Vector2], step_time: float = 0.16) -> Tween:
	var tw: Tween = create_tween()
	_walk_step = step_time
	_run_path = points.size() >= 3
	tw.tween_callback(func() -> void:
		_moving = true
		_walk_t0 = _t)
	var prev: Vector2 = position
	for p: Vector2 in points:
		var segment: Vector2 = p - prev
		tw.tween_callback(_face_step.bind(segment))
		tw.tween_property(self, "position", p, step_time)
		prev = p
	tw.tween_callback(func() -> void: _moving = false)
	return tw


func slide_to(points: Array[Vector2], step_time: float = 0.09) -> Tween:
	var tw: Tween = create_tween()
	for p: Vector2 in points:
		tw.tween_property(self, "position", p, step_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


func lunge(toward: Vector2, key: String = "") -> Tween:
	var dir: Vector2 = (toward - position)
	dir = dir.normalized() if dir.length() > 1.0 else Vector2.ZERO
	face_screen_dx(dir.x)
	var origin: Vector2 = position
	play_pose("attack", 0.6, key)
	var tw: Tween = create_tween()
	tw.tween_callback(func() -> void: _stretch = 1.0)
	# séquence 3D : l'élan culmine sur l'image d'impact de l'animation
	var tk: float = maxf(impact_delay("attack"), 0.14)
	tw.tween_property(self, "position", origin - dir * _a("recul_attaque"), tk * 0.5)
	tw.tween_property(self, "position", origin + dir * _a("elan_attaque"), tk * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", origin, 0.14 if not _sq_ok else _sq_act_dur - tk + 0.04)
	return tw


func cast_pose(key: String = "") -> Tween:
	play_pose("cast", 0.6, key)
	var tw: Tween = create_tween()
	var origin: Vector2 = position
	tw.tween_property(self, "position", origin + Vector2(0, -_a("saut_sort")), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", origin, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return tw


func hit_react(strength: float = 1.0, from: Vector2 = Vector2.INF) -> void:
	if _sq_ok and not dying:
		_hit_strength = strength
		_sq_start("hit", 0.4)
	_flash = 1.0
	_shake = 0.35 * strength
	# recul et bascule à l'opposé de l'attaquant
	var dir := Vector2(-_side_3d() if _is3d() else (1.0 if (sprite != null and sprite.flip_h) else -1.0), 0.0)
	if from != Vector2.INF and (position - from).length() > 1.0:
		dir = (position - from).normalized()
	_kb = Vector2(dir.x * 13.0, dir.y * 6.0) * strength
	_tilt = clampf(dir.x, -1.0, 1.0) * 0.16 * strength


## Esquive réussie : le modèle 3D évite l'impact (pas de recul ni de flash, le coup n'est pas reçu).
func dodge_react() -> void:
	if _sq_ok and not dying:
		_sq_start("dodge", 0.5)


## V47 : teinte brève du sprite (impact reçu, lueur de lanceur) qui revient à la normale.
func tint_flash(col: Color, dur: float = 0.25, amount: float = 0.65) -> void:
	if sprite == null or not is_inside_tree():
		return
	sprite.modulate = Color.WHITE.lerp(col, amount)
	var tw: Tween = create_tween()
	tw.tween_property(sprite, "modulate", _base_mod, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func pop_in() -> Tween:
	scale = Vector2(0.1, 0.1)
	modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	return tw


func vanish() -> Tween:
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2(0.2, 1.6), 0.14)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.14)
	return tw


func appear() -> Tween:
	scale = Vector2(0.2, 1.6)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate:a", 1.0, 0.1)
	return tw


func die() -> Tween:
	## V70 : mort = dissolution dans un faisceau de lumière (le faisceau est créé par GridManager).
	## Le personnage reste debout, s'illumine quand la lumière le touche, puis s'étire vers le haut et s'efface.
	dying = true
	var tw: Tween = create_tween()
	tw.tween_interval(0.16)   # la tête du faisceau arrive au sol à 0,20 s
	tw.tween_callback(func() -> void: _flash = 1.0)
	tw.tween_property(self, "modulate", Color(2.6, 2.6, 2.8, 1.0), 0.16)
	tw.tween_interval(0.14)
	tw.tween_property(self, "scale", Vector2(0.55, 1.35), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.42)
	return tw


# ── Dessin ─────────────────────────────────────────────────────────────────

func _team_color() -> Color:
	if entity.get("entity_type", "") == "Summon":
		return Color(0.35, 0.9, 0.55)
	return Color(0.3, 0.6, 1.0) if entity.get("team", "") == "player" else Color(1.0, 0.3, 0.25)


func _grid_dir_to_screen(f: Vector2i) -> Vector2:
	return CombatFacing.to_screen(f)


func _draw() -> void:
	if entity.is_empty():
		return
	var tc: Color = _team_color()
	# Ombre
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.42))
	var soft3d: bool = _is3d()
	if soft3d:
		# V385 : ombre au sol en dégradé (huit disques empilés) au lieu de trois marches nettes
		for k: int in range(8):
			draw_circle(Vector2.ZERO, 32.0 - float(k) * 3.4, Color(0, 0, 0, 0.055))
	else:
		draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.26))
		# contact au sol : petite zone très sombre juste sous les pieds
		draw_circle(Vector2.ZERO, 17.0, Color(0, 0, 0, 0.30))
		draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.22))
	# Anneau d'équipe au sol
	var active: bool = entity.get("is_active", false)
	var ring_col: Color = Color(1.0, 0.85, 0.2) if active else tc
	var ring_w: float = 4.0 + (sin(_t * 5.0) * 1.2 if active else 0.0)
	if soft3d:
		ring_w = 2.2 + (sin(_t * 5.0) * 0.6 if active else 0.0)
	draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 40, Color(ring_col.r, ring_col.g, ring_col.b, 0.62 if soft3d else 0.9), ring_w, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Arbre du Sylvain : zone de relais des soins (les 8 cases autour) en losange vert pulsant
	if bool(entity.get("relay", false)):
		var pl: float = 0.5 + 0.5 * sin(_t * 2.2)
		var hw: float = 96.0   # 1,5 case iso en largeur
		var hh: float = 48.0
		var cpt := Vector2(0, 4)
		var diamond := PackedVector2Array([cpt + Vector2(0, -hh), cpt + Vector2(hw, 0), cpt + Vector2(0, hh), cpt + Vector2(-hw, 0), cpt + Vector2(0, -hh)])
		draw_colored_polygon(diamond.slice(0, 4), Color(0.4, 1.0, 0.5, 0.08 + 0.06 * pl))
		draw_polyline(diamond, Color(0.5, 1.0, 0.6, 0.35 + 0.35 * pl), 3.0, true)

	# Boss : aura rouge pulsante au sol
	if bool(entity.get("boss", false)):
		var pulse: float = 0.5 + 0.5 * sin(_t * 3.0)
		draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.42))
		var k: float = BOSS_HEIGHT / BOSS_HEIGHT_BASE      # l'aura suit la taille du boss
		draw_arc(Vector2.ZERO, (46.0 + pulse * 6.0) * k, 0.0, TAU, 48, Color(1.0, 0.25, 0.1, 0.35 + 0.3 * pulse), 6.0 * k, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Indicateur d'orientation (utile pour les attaques dans le dos)
	# V494 : flèche plus grande et cerclée de sombre — le quart de tour de PIVOTER se voit maintenant
	# du premier coup d'œil, sans avoir à deviner la pose du sprite.
	var facing: Vector2i = entity.get("facing", Vector2i.ZERO)
	if facing != Vector2i.ZERO:
		var sd: Vector2 = _grid_dir_to_screen(facing)
		var c: Vector2 = Vector2(sd.x * 42.0, 6.0 + sd.y * 19.0)
		var perp: Vector2 = Vector2(-sd.y, sd.x) * 0.5
		var tip: Vector2 = c + sd * Vector2(14, 8)
		var left: Vector2 = c + perp * Vector2(12, 7)
		var right: Vector2 = c - perp * Vector2(12, 7)
		draw_colored_polygon(PackedVector2Array([c + (tip - c) * 1.3, c + (left - c) * 1.3, c + (right - c) * 1.3]),
			Color(0.04, 0.04, 0.08, 0.88))
		draw_colored_polygon(PackedVector2Array([tip, left, right]),
			Color(ring_col.r, ring_col.g, ring_col.b, 0.98))

	# Corps procédural si pas de sprite
	if not _has_tex and entity.get("classe", "") == "Dragonnet":
		_draw_dragonnet()
	elif not _has_tex and entity.get("classe", "") == "Troll":
		_draw_troll()
	elif not _has_tex:
		var col: Color = entity.get("color", Color(0.7, 0.4, 0.4))
		var by: float = -_hop
		draw_circle(Vector2(0, -34 + by), 26.0, col.darkened(0.25))
		draw_circle(Vector2(0, -36 + by), 24.0, col)
		draw_circle(Vector2(-8, -44 + by), 8.0, col.lightened(0.3))
		draw_circle(Vector2(-8, -38 + by), 4.5, Color.WHITE)
		draw_circle(Vector2(8, -38 + by), 4.5, Color.WHITE)
		draw_circle(Vector2(-7, -38 + by), 2.2, Color.BLACK)
		draw_circle(Vector2(9, -38 + by), 2.2, Color.BLACK)
		var font0: Font = ThemeDB.fallback_font
		draw_string(font0, Vector2(-14, -8 + by), String(entity.get("classe", "?")).substr(0, 3), HORIZONTAL_ALIGNMENT_CENTER, 28, 14, Color(1, 1, 1, 0.9))




func _draw_combat_hud() -> void:
	if entity.is_empty() or not is_instance_valid(_combat_hud):
		return
	var tc := _team_color()
	# Barre de vie
	var bw: float = 62.0
	var bh: float = 9.0
	var by2: float = -height - 18.0 - cast_lift
	# For the square viewport the body occupies CHAR_FRAC, not the whole texture.
	# Reserve the full animated height while keeping feet anchored.
	if _is3d():
		by2 = minf(by2, sprite.position.y + _ph * (Hero3D.FEET_ROW - Hero3D.CHAR_FRAC - 0.5) - 12.0)
	var maxpv: float = maxf(1.0, float(entity.get("max_pv", 1)))
	var back := Rect2(-bw * 0.5 - 2.0, by2 - 2.0, bw + 4.0, bh + 4.0)
	_combat_hud.draw_rect(back, Color(0.05, 0.05, 0.08, 0.85))
	_combat_hud.draw_rect(Rect2(-bw * 0.5, by2, bw * clampf(ghost_pv / maxpv, 0.0, 1.0), bh), Color(1, 1, 1, 0.75))
	var ratio: float = clampf(shown_pv / maxpv, 0.0, 1.0)
	var hp_col: Color
	if entity.get("team", "") == "player":
		hp_col = Color(0.3, 0.85, 0.35).lerp(Color(0.95, 0.75, 0.2), 1.0 - ratio) if ratio > 0.35 else Color(0.95, 0.3, 0.25)
	else:
		hp_col = Color(0.9, 0.25, 0.22)
	_combat_hud.draw_rect(Rect2(-bw * 0.5, by2, bw * ratio, bh), hp_col)
	# V491 : la part de vie qui va partir au prochain tour (poison, saignement, brûlure) est marquée
	# d'un segment coloré : le joueur voit venir le coup avant de perdre l'unité.
	var dot_id: String = ""
	var dot_pv: int = 0
	for st: Dictionary in entity.get("statuses", []):
		var sid: String = String(st.get("id", ""))
		if sid in ["poison", "bleed", "burn"] and int(st.get("value", 0)) > dot_pv:
			dot_pv = int(st.get("value", 0))
			dot_id = sid
	if dot_pv > 0:
		var d0: float = clampf((shown_pv - float(dot_pv)) / maxpv, 0.0, 1.0)
		var d1: float = clampf(shown_pv / maxpv, 0.0, 1.0)
		if d1 > d0:
			var dc: Color = Combat.status_info(dot_id)["color"]
			_combat_hud.draw_rect(Rect2(-bw * 0.5 + bw * d0, by2, bw * (d1 - d0), bh), Color(dc.r, dc.g, dc.b, 0.95))
	_combat_hud.draw_rect(Rect2(-bw * 0.5, by2, bw * ratio, bh * 0.4), Color(1, 1, 1, 0.22))
	_combat_hud.draw_rect(back, tc, false, 1.5)
	if dot_pv > 0 and float(dot_pv) >= shown_pv and not dying:
		var pk: float = 0.5 + 0.5 * sin(_t * 9.0)
		_combat_hud.draw_rect(back.grow(1.5), Color(1.0, 0.28, 0.18, 0.35 + 0.5 * pk), false, 2.0)
	var ord_no: int = int(entity.get("ord", 0))
	if ord_no > 0:
		var oc := Vector2(-bw * 0.5 - 16.0, by2 + bh * 0.5)
		_combat_hud.draw_circle(oc, 12.0, Color(0, 0, 0, 0.88))
		_combat_hud.draw_circle(oc, 10.5, ord_color(entity))
		_combat_hud.draw_string(ThemeDB.fallback_font, oc + Vector2(-10.0, 6.0), str(ord_no), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 17, ord_text_color(entity))

	# V68 : compte à rebours des mécanismes (bombe : tours avant explosion ; autres : tours restants)
	var life: int = int(entity.get("lifetime", -1))
	if String(entity.get("mech", "")) != "":
		var bomb: bool = String(entity.get("mech", "")) == "bomb"
		if life > 0:
			var cc := Vector2(bw * 0.5 + 18.0, by2 + bh * 0.5)
			var urgent: bool = bomb and life <= 1
			var rr: float = 15.0 + (2.0 * sin(_t * 8.0) if urgent else 0.0)
			_combat_hud.draw_circle(cc, rr + 2.0, Color(0, 0, 0, 0.9))
			_combat_hud.draw_circle(cc, rr, (entity.get("color", Color(0.92, 0.22, 0.14)) as Color) if bomb else Color(0.35, 0.62, 0.85))
			_combat_hud.draw_string_outline(ThemeDB.fallback_font, cc + Vector2(-12.0, 7.0), str(life), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 20, 4, Color(0, 0, 0, 0.9))
			_combat_hud.draw_string(ThemeDB.fallback_font, cc + Vector2(-12.0, 7.0), str(life), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 20, Color(1, 1, 0.85))
		# V63 : niveau de la bombe (étoile dorée à gauche de la barre) et couplage (éclair bleu)
		if entity.has("bomb_level"):
			var lc := Vector2(-bw * 0.5 - 18.0, by2 + bh * 0.5)
			var lv: int = int(entity.get("bomb_level", 1))
			var pts := PackedVector2Array()
			for i: int in range(10):
				var a: float = -PI * 0.5 + float(i) * PI / 5.0
				pts.append(lc + Vector2(cos(a), sin(a)) * ((17.0 if i % 2 == 0 else 8.5) + (1.5 * sin(_t * 6.0) if lv >= 4 else 0.0)))
			_combat_hud.draw_colored_polygon(pts, Color(1.0, 0.78, 0.25) if lv < 4 else Color(1.0, 0.45, 0.15))
			pts.append(pts[0])
			_combat_hud.draw_polyline(pts, Color(0, 0, 0, 0.9), 2.0, true)
			_combat_hud.draw_string(ThemeDB.fallback_font, lc + Vector2(-12.0, 7.0), str(lv), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 18, Color(0.15, 0.06, 0.0))
		if int(entity.get("link_turns", 0)) > 0:
			var kc := Vector2(bw * 0.5 + 18.0, by2 - 22.0)
			_combat_hud.draw_circle(kc, 12.0, Color(0, 0, 0, 0.85))
			_combat_hud.draw_circle(kc, 10.0, Color(0.45, 0.85, 1.0))
			_combat_hud.draw_polyline(PackedVector2Array([kc + Vector2(2, -8), kc + Vector2(-4, 1), kc + Vector2(2, 1), kc + Vector2(-2, 9)]), Color(1, 1, 1), 2.5, true)

	# Statuts
	var font: Font = ThemeDB.fallback_font
	var sts: Array = entity.get("statuses", [])
	var count: int = mini(sts.size(), 6)
	# V491 : affichage lisible → pastilles d'état plus grandes, avec un tour restant plus gros.
	var fmt: bool = BoardColors.readable()
	var ps: float = 21.0 if fmt else 17.0
	var px: float = 10.0 if fmt else 9.0
	var sx: float = -float(count) * ps * 0.5
	for i: int in range(count):
		var s: Dictionary = sts[i]
		var info: Dictionary = Combat.status_info(String(s["id"]))
		var r := Rect2(sx + float(i) * ps, by2 - (23.0 if fmt else 19.0), ps - 1.0, ps - 1.0)
		_combat_hud.draw_rect(r, Color(0, 0, 0, 0.7))
		_combat_hud.draw_rect(r.grow(-1.0), info["color"])
		_combat_hud.draw_string(font, r.position + Vector2(0, 12), String(info["icon"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Color(0, 0, 0, 0.85))
		if int(s["turns"]) < 99:
			_combat_hud.draw_string(font, r.position + Vector2(r.size.x * 0.56, 25), str(s["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 12.0, 10, Color(1, 1, 1))

	# Prévisualisation des dégâts (survol d'un sort)
	if preview_text != "":
		var pc := Color(1.0, 0.85, 0.3) if preview_text.begins_with("-") else Color(0.5, 1.0, 0.6)
		# V152 : fourchette « -min~max » → zone plus large, police réduite si le texte est long
		var lines := preview_text.split("\n", false, 1)
		var fs: int = 26 if lines[0].length() <= 6 else 22
		_combat_hud.draw_string_outline(font, Vector2(-100, by2 - 30.0), lines[0], HORIZONTAL_ALIGNMENT_CENTER, 200, fs, 7, Color(0, 0, 0, 0.95))
		_combat_hud.draw_string(font, Vector2(-100, by2 - 30.0), lines[0], HORIZONTAL_ALIGNMENT_CENTER, 200, fs, pc)
		if lines.size() > 1:
			var at := Vector2(-100, by2 - 58.0)
			_combat_hud.draw_string_outline(font, at, lines[1], HORIZONTAL_ALIGNMENT_CENTER, 200, 17, 5, Color.BLACK)
			_combat_hud.draw_string(font, at, lines[1], HORIZONTAL_ALIGNMENT_CENTER, 200, 17, Color("#ffda67"))


func _draw_dragonnet() -> void:
	var by: float = -_hop
	var flap: float = sin(_t * 9.0) * 8.0 if _moving else 0.0
	var body := Color(0.92, 0.38, 0.2)
	var dark := Color(0.62, 0.18, 0.14)
	# ailes
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -44 + by), Vector2(-48, -78 + by - flap), Vector2(-40, -40 + by), Vector2(-14, -30 + by)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -44 + by), Vector2(48, -78 + by - flap), Vector2(40, -40 + by), Vector2(14, -30 + by)]), dark)
	# queue
	draw_polyline(PackedVector2Array([Vector2(-14, -16 + by), Vector2(-34, -12 + by), Vector2(-44, -22 + by)]), body.darkened(0.2), 7.0)
	# corps
	draw_circle(Vector2(0, -30 + by), 25.0, body.darkened(0.2))
	draw_circle(Vector2(0, -32 + by), 23.0, body)
	draw_circle(Vector2(0, -24 + by), 14.0, Color(1.0, 0.82, 0.5))
	# tête
	draw_circle(Vector2(0, -62 + by), 17.0, body)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, -72 + by), Vector2(-18, -90 + by), Vector2(-5, -76 + by)]), Color(1, 0.95, 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(12, -72 + by), Vector2(18, -90 + by), Vector2(5, -76 + by)]), Color(1, 0.95, 0.8))
	draw_circle(Vector2(-6, -64 + by), 4.0, Color.WHITE)
	draw_circle(Vector2(6, -64 + by), 4.0, Color.WHITE)
	draw_circle(Vector2(-5, -64 + by), 2.0, Color(0.1, 0.0, 0.0))
	draw_circle(Vector2(7, -64 + by), 2.0, Color(0.1, 0.0, 0.0))
	draw_circle(Vector2(0, -55 + by), 3.0, Color(0.3, 0.05, 0.05))


func _draw_troll() -> void:
	var by: float = -_hop
	var skin := Color(0.45, 0.58, 0.36)
	# massue
	draw_line(Vector2(34, -20 + by), Vector2(46, -78 + by), Color(0.4, 0.26, 0.14), 8.0)
	draw_circle(Vector2(46, -82 + by), 13.0, Color(0.5, 0.33, 0.18))
	# corps massif
	draw_circle(Vector2(0, -34 + by), 32.0, skin.darkened(0.3))
	draw_circle(Vector2(0, -36 + by), 30.0, skin)
	draw_circle(Vector2(0, -28 + by), 18.0, skin.lightened(0.15))
	# bras
	draw_circle(Vector2(-30, -36 + by), 11.0, skin.darkened(0.1))
	draw_circle(Vector2(32, -30 + by), 11.0, skin.darkened(0.1))
	# tête
	draw_circle(Vector2(0, -72 + by), 17.0, skin)
	draw_circle(Vector2(-7, -75 + by), 3.5, Color(1, 0.9, 0.3))
	draw_circle(Vector2(7, -75 + by), 3.5, Color(1, 0.9, 0.3))
	draw_line(Vector2(-8, -64 + by), Vector2(8, -64 + by), Color(0.15, 0.1, 0.05), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -64 + by), Vector2(-3, -58 + by), Vector2(0, -64 + by)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(6, -64 + by), Vector2(3, -58 + by), Vector2(0, -64 + by)]), Color.WHITE)
