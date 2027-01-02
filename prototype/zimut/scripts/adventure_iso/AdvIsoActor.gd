class_name AdvIsoActor
extends Node3D
## AdvIsoActor.gd — Personnage du mode « Iso (bêta) » : un VRAI modèle 3D du jeu posé dans le monde.
##
## - héros et PNJ : les modèles riggés de assets/heroes3d/ (Hero3D.MODELS), avec leurs clips Idle / Walk ;
## - monstres : les modèles de assets/monstres3d/ (lutin, yeti, harpie), sans squelette : le corps se balance ;
## - repli : Zimut (assets/zimut/zimut.glb, animation Walk) si le modèle demandé manque.
## Rendu « peint » commun aux combats et à l’exploration (Hero3D : ombrage calculé, sans
## lumière de scène), donc les couleurs ne dépendent pas de l'appareil. Hauteur normalisée en mètres.

const ZIMUT_PATH := "res://assets/zimut/zimut.glb"
const ISO_SHADER := """
shader_type spatial;
render_mode cull_back, unshaded;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float gain = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float front_bias = 0.0;
uniform bool use_vertex_color = false;
""" + Hero3D.PAINT_LIGHT + """
void vertex() {
	// Toujours écrire POSITION, même hors des ponts sur mobile.
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.z += front_bias;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV, -0.5).rgb * gain * tint;
	if (use_vertex_color) { c *= COLOR.rgb; }
	ALBEDO = fighter_light(c, normalize(NORMAL), normalize(VIEW), 0.30);
}
"""

## Monstres sans squelette par biome (le reste : lutin).
const MOB_MODEL := {"Montagne": "Yeti", "Vents": "Harpie"}
const MOB_PATHS := {
	"Lutin": ["res://assets/monstres3d/lutin_mobile.glb", "res://assets/monstres3d/lutin.glb"],
	"Yeti": ["res://assets/monstres3d/yeti_mobile.glb", "res://assets/monstres3d/yeti.glb"],
	"Harpie": ["res://assets/monstres3d/harpie_mobile.glb", "res://assets/monstres3d/harpie.glb"],
}

static var _packed: Dictionary = {}
static var _iso_shader: Shader = null
var _mat: ShaderMaterial = null
var _gear_materials: Array[ShaderMaterial] = []
var _bridge_lift: float = 0.0
var _on_bridge: bool = false

var model_key: String = ""
var is_static: bool = false          # modèle sans squelette (monstres)
var height: float = 1.9
## Taille des personnages dans la vue Iso, rapportée aux bâtiments (portes plus hautes que le héros).
const ISO_ACTOR_SCALE := 0.85
## Marge au-dessus de l'os le plus haut (tête, chapeau) quand la taille est mesurée sur le squelette.
const BONE_HEAD_MARGIN := 0.12
## Correction de taille à l'œil, mesurée sur un alignement des héros (tests : silhouette rendue, de la tête aux
## pieds) : certains modèles ont une boîte de maillage qui ne reflète pas leur taille une fois animés
## (Mage, Invocateur trop grands) ou une posture de repos très ramassée (Tank).
const VISUAL_FIX := {"Mage": 0.64, "Invocateur": 0.73}
## Rapprochement (m, profondeur de vue) d'un personnage sur un pont : devant la carte du pont et ses abords.
const BRIDGE_FRONT_BIAS := 8.0
var _inst: Node3D = null
var _ap: AnimationPlayer = null
var _idle: String = ""
var _walk: String = ""
var _playing: String = ""
var _t: float = 0.0
var _phase: float = 0.0
var _moving: float = 0.0
var _turn_rate := 0.0
var _base_y: float = 0.0
var _rest_z: float = 0.0
var _gesture: Tween
var _clips: Dictionary = {}          # rôle (attack, cast, hit, dead) -> nom du clip
var _ranges: Dictionary = {}         # rôle -> [t0, t1] : portion du clip à jouer (Hero3D.MODELS)
const BLEND := 0.18                  # fondu entre clips (s)
var _freeze_gen: int = 0             # annule un gel de pose programmé si l'animation a changé entre-temps
var _idle_pose: float = -1.0         # >= 0 : repos = pose figée à cet instant du clip (ex. Tank : Axe_Stance à 5,6 s)
var _modular_role := ""
var _hit_strength := 1.0
var _spell_key := ""
var watch_yaw := 0.0
var combat_vitality := 1.0
var _modular_time := 0.0
var _hold: bool = false              # clip ponctuel en cours (marche / repos suspendus)


## Héros ou PNJ : clé de Hero3D.MODELS (« Sylvain », « Druide »…) ou classe interne (« Artificier »…).
static func hero(key_or_class: String, h: float = 1.9) -> AdvIsoActor:
	var a := AdvIsoActor.new()
	a.height = h
	var key: String = String(Hero3D.CLASS_MODEL.get(key_or_class, key_or_class))
	if not a._load_hero(key):
		a._load_zimut()
	return a


func uses_modular_renderer() -> bool:
	return _inst is Adv3DHeroRig


static func player(classe: String, h: float = 1.9) -> AdvIsoActor:
	if not HeroGearRig.active():
		return hero(classe, h)
	var a := AdvIsoActor.new()
	a.height = h
	a.model_key = classe
	a._inst = HeroGearRig.player(classe, false)
	a._inst.scale = Vector3.ONE * h * ISO_ACTOR_SCALE / 2.15
	a.add_child(a._inst)
	a._apply_modular_materials()
	return a


## Monstre d'un groupe d'Aventure (modèle choisi par biome).
static func monster(biome: String, h: float = 1.5) -> AdvIsoActor:
	var a := AdvIsoActor.new()
	a.height = h
	a._phase = randf() * TAU
	var key: String = String(MOB_MODEL.get(biome, "Lutin"))
	if not a._load_static_model(key):
		a._load_zimut()
	return a


## Monstre sans squelette d'après sa clé (« Lutin », « Yeti », « Harpie »).
static func monster_model(key: String, h: float = 1.5) -> AdvIsoActor:
	var a := AdvIsoActor.new()
	a.height = h
	a._phase = randf() * TAU
	if SylveFauna.has(key) or key == "Mouton":
		a.model_key = key
		a._inst = Node3D.new()
		a.add_child(a._inst)
		var mi := SylveFauna.add_model(a._inst, key, h * ISO_ACTOR_SCALE)
		a._fauna = mi
		a._mat = mi.material_override.duplicate() as ShaderMaterial
		mi.material_override = a._mat
		return a
	if not a._load_static_model(key):
		a._load_zimut()
	return a


## Monstre dessiné (sprite de combat de la Nation) : carte verticale tournée vers la caméra, qui se balance.
static func from_sprite(tex: Texture2D, h: float = 1.5) -> AdvIsoActor:
	var a := AdvIsoActor.new()
	a.height = h
	a._phase = randf() * TAU
	a.is_static = true
	a.model_key = "sprite"
	var holder := Node3D.new()
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = h * ISO_ACTOR_SCALE / float(maxi(1, tex.get_height()))
	spr.centered = true
	spr.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(spr)
	a._inst = holder
	a.add_child(holder)
	return a


const FOOT_Y := 0.07                  # hauteur de l'os de pied (cheville / orteils) au-dessus du sol


## Hauteur visuelle réelle de l'acteur au-dessus du sol, telle que posé par _normalize()
## (et pour un sprite : height × ISO_ACTOR_SCALE). Sert à ancrer marqueurs et étiquettes
## juste au-dessus de la tête, quelle que soit la taille du modèle.
func top_y() -> float:
	return height * ISO_ACTOR_SCALE * float(VISUAL_FIX.get(model_key, 1.0))


static func _scene(path: String) -> PackedScene:
	if not _packed.has(path):
		_packed[path] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	return _packed[path]


func _load_hero(key: String) -> bool:
	if not Hero3D.MODELS.has(key):
		return false
	var prof: Dictionary = Hero3D.MODELS[key]
	var ps: PackedScene = _scene(String(prof["path"]))
	if ps == null:
		return false
	model_key = key
	_inst = ps.instantiate() as Node3D
	add_child(_inst)
	if key == "Tharok":
		SylveGuardian.fit_body(_inst)
	var pad: String = String(prof["path"]).get_basename() + "_albedo_pad.webp"
	_apply_material(load(pad) as Texture2D if ResourceLoader.exists(pad) else null, float(prof.get("gain", 1.0)))
	_normalize()
	if key == "Tharok":
		for jewel in SylveGuardian.new().equip(_inst):
			jewel.material_override = jewel.material_override.duplicate()
			_gear_materials.append(jewel.material_override as ShaderMaterial)
	var clips: Dictionary = prof.get("clips", {})
	for role: String in clips.keys():
		var cd: Dictionary = clips[role]
		_clips[role] = String(cd.get("clip", ""))
		_ranges[role] = [float(cd.get("t0", 0.0)), float(cd.get("t1", 0.0))]
	_idle = String((clips.get("idle", {}) as Dictionary).get("clip", "Idle"))
	_walk = String((clips.get("walk", {}) as Dictionary).get("clip", "Walk"))
	# Repos décrit comme une pose (t0 = t1) pris dans un autre clip (stance de combat, marche) : on le fige à cet
	# instant, comme dans les autres modes — sinon le clip entier tourne (Tank accroupi, héros qui marchent sur place).
	var ir: Array = _ranges.get("idle", [0.0, 0.0])
	if is_equal_approx(float(ir[0]), float(ir[1])) and (float(ir[0]) > 0.0 or _idle == _walk):
		_idle_pose = float(ir[0])
	var aps: Array = _inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_ap = aps[0] as AnimationPlayer
		if key == "Tharok" and SylveGuardian.install_watch(_ap):
			_idle = SylveGuardian.WATCH
			_clips["idle"] = _idle
			_ranges["idle"] = [0.0,SylveGuardian.PERIOD]
			_idle_pose = -1.0
		for nm: String in [_idle, _walk]:
			if _ap.has_animation(nm):
				_ap.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
	set_moving(0.0)
	return true


func _load_zimut() -> void:
	var ps: PackedScene = _scene(ZIMUT_PATH)
	if ps == null:
		return
	model_key = "Zimut"
	_inst = ps.instantiate() as Node3D
	add_child(_inst)
	_apply_material(null, 1.0)
	_normalize()
	_idle = ""
	_walk = "Walk"
	var aps: Array = _inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_ap = aps[0] as AnimationPlayer
		if _ap.has_animation(_walk):
			_ap.get_animation(_walk).loop_mode = Animation.LOOP_LINEAR
	set_moving(0.0)


func _load_static_model(key: String) -> bool:
	var paths: Array = MOB_PATHS.get(key, [])
	var ps: PackedScene = null
	for p: String in paths:
		ps = _scene(p)
		if ps != null:
			break
	if ps == null:
		return false
	model_key = key
	is_static = true
	_inst = ps.instantiate() as Node3D
	add_child(_inst)
	_apply_material(null, 1.0)
	_normalize()
	return true


## Shader peint des combats (Cinematic3D.SHADER) sur toutes les surfaces ; texture « pad » si fournie.
func _apply_material(tex: Texture2D, gain: float) -> void:
	var mis: Array = _inst.find_children("*", "MeshInstance3D", true, false)
	if tex == null and not mis.is_empty():
		var src: Material = (mis[0] as MeshInstance3D).mesh.surface_get_material(0)
		if src is BaseMaterial3D:
			tex = (src as BaseMaterial3D).albedo_texture
	if _iso_shader == null:
		_iso_shader = Shader.new()
		_iso_shader.code = ISO_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _iso_shader
	_mat = mat
	mat.set_shader_parameter("gain", gain)
	mat.set_shader_parameter("sylve_guardian", model_key == "Tharok")
	mat.set_shader_parameter("tint", Vector3(1.0, 1.0, 1.0))
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
	for mi: MeshInstance3D in mis:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s: int in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(s, mat)


## ISO uses one depth bias per actor, including all attached equipment.
## Keep the illustrated GLB shader and its pigment/tint variants. Clone once
## per unique source material: bridge depth must never change shared materials
## in another actor, the equipment preview, or the 3D combat/exploration rig.
## Older procedural heroes keep their original ISO materials.
func _apply_modular_materials() -> void:
	if _iso_shader == null:
		_iso_shader = Shader.new()
		_iso_shader.code = ISO_SHADER
	var by_source: Dictionary = {}
	var by_color: Dictionary = {}
	_gear_materials.clear()
	if _inst.has_meta("glb_source"):
		var body := HeroGlb.cel()
		_mat = body.duplicate() as ShaderMaterial
		_mat.set_shader_parameter("front_bias", 0.0)
		by_source[body] = _mat
	else:
		_mat = ShaderMaterial.new()
		_mat.shader = _iso_shader
		_mat.set_shader_parameter("use_vertex_color", true)
		_mat.set_shader_parameter("front_bias", 0.0)
	for mi: MeshInstance3D in _inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var src: Material = mi.material_override
		if src == null and mi.mesh.get_surface_count() > 0:
			src = mi.mesh.surface_get_material(0)
		var mat: ShaderMaterial = _mat
		if src is ShaderMaterial and (src as ShaderMaterial).shader == HeroGlb.INK_SHADER:
			if not by_source.has(src):
				var painted := src.duplicate() as ShaderMaterial
				painted.set_shader_parameter("front_bias", 0.0)
				by_source[src] = painted
				_gear_materials.append(painted)
			mat = by_source[src]
		elif src is StandardMaterial3D:
			var col: Color = (src as StandardMaterial3D).albedo_color
			if not by_color.has(col):
				var gear_mat := ShaderMaterial.new()
				gear_mat.shader = _iso_shader
				gear_mat.set_shader_parameter("tint", Vector3(col.r, col.g, col.b))
				gear_mat.set_shader_parameter("front_bias", 0.0)
				by_color[col] = gear_mat
				_gear_materials.append(gear_mat)
			mat = by_color[col]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Matériaux privés de l'explorateur uniquement. Les aperçus et les
## combattants peuvent partager les mêmes maillages sans recevoir ce reflet.
func enable_sylve_light() -> void:
	for mat: ShaderMaterial in [_mat] + _gear_materials:
		if mat != null and mat.shader == HeroGlb.INK_SHADER:
			mat.set_shader_parameter("sylve_light", true)


## Hauteur ramenée à `height`, pieds en y = 0, centré sur l'axe.
func _normalize() -> void:
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for mi: MeshInstance3D in _inst.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = _inst.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else _rel(mi)
		var box: AABB = xf * mi.get_aabb()
		lo = lo.min(box.position)
		hi = hi.max(box.position + box.size)
	# Modèle à squelette dont la boîte du maillage ne dit pas sa vraie taille (Invocateur : armature à
	# l'échelle 100, maillage de repos minuscule et décalé) : on mesure sur les os, tête comprise.
	var blo := Vector3(1e9, 1e9, 1e9)
	var bhi := Vector3(-1e9, -1e9, -1e9)
	for sk: Skeleton3D in _inst.find_children("*", "Skeleton3D", true, false):
		var sxf: Transform3D = _inst.global_transform.affine_inverse() * sk.global_transform if sk.is_inside_tree() else _rel(sk)
		for i: int in range(sk.get_bone_count()):
			var gp: Vector3 = (sxf * sk.get_bone_global_rest(i)).origin
			blo = blo.min(gp)
			bhi = bhi.max(gp)
	if bhi.y > blo.y and hi.y > lo.y:
		var ratio: float = (hi.y - lo.y) / (bhi.y - blo.y)
		if ratio < 0.5 or ratio > 2.0:
			var bh: float = bhi.y - blo.y
			lo = Vector3(blo.x, minf(blo.y, 0.0) if blo.y < bh * 0.1 else blo.y, blo.z)
			hi = Vector3(bhi.x, bhi.y + bh * BONE_HEAD_MARGIN, bhi.z)
	if hi.y <= lo.y:
		return
	var s: float = height * ISO_ACTOR_SCALE / (hi.y - lo.y) * float(VISUAL_FIX.get(model_key, 1.0))
	_inst.scale = Vector3.ONE * s
	_inst.position = Vector3(-(lo.x + hi.x) * 0.5 * s, -lo.y * s, -(lo.z + hi.z) * 0.5 * s)
	_base_y = _inst.position.y
	_rest_z = _inst.position.z


## Transformation d'un nœud relativement à _inst, hors arbre de scène.
func _rel(n: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != _inst:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _end_gesture() -> void:
	if _gesture != null:
		_gesture.kill()
		_gesture = null
		_inst.position.z = _rest_z


## Sans clip, le geste culmine à 55 % des 300 ms, au départ de l’effet dans IsoGridView.
## Le décalage de centrage du modèle est conservé même si un coup interrompt la frappe.
func _pose_gesture(role: String) -> void:
	if role == "dead":
		create_tween().tween_property(self, "scale", Vector3(1.0, 0.05, 1.0), 0.45)
		return
	if role not in ["attack", "cast", "hit"]:
		return
	_gesture = create_tween().set_trans(Tween.TRANS_QUAD)
	if role == "hit":
		_gesture.tween_property(_inst, "position:z", _rest_z - 0.22, 0.065).set_ease(Tween.EASE_OUT)
		_gesture.tween_property(_inst, "position:z", _rest_z, 0.165).set_ease(Tween.EASE_OUT)
	else:
		var reach: float = 0.32 if role == "attack" else 0.15
		_gesture.tween_property(_inst, "position:z", _rest_z - 0.105, 0.085).set_ease(Tween.EASE_OUT)
		_gesture.tween_property(_inst, "position:z", _rest_z + reach, 0.080).set_ease(Tween.EASE_IN)
		_gesture.tween_property(_inst, "position:z", _rest_z, 0.135).set_ease(Tween.EASE_OUT)


## Joue un clip ponctuel (attack, cast, hit, dead) ; renvoie sa durée (0 si absent). « dead » reste figé à la fin.
## Monstres sans squelette : petit bond (attaque) ou recul (coup reçu) procédural.
func play_role(role: String, hit_strength: float = 1.0, spell := "") -> float:
	if _inst == null:
		return 0.0
	_end_gesture()
	if _fauna != null:
		_fauna_action = role
		_fauna_time = 0.0
		_fauna_duration = 0.38 if role == "hit" else (0.65 if role == "cast" else 0.56)
		_fauna.pose(role, 0.0, 0.55)
		return _fauna_duration
	if _inst is Adv3DHeroRig:
		_modular_role = role
		_hit_strength = hit_strength
		_spell_key = spell
		_modular_time = 0.0
		return 0.60
	if is_static or _ap == null or not _clips.has(role) or not _ap.has_animation(String(_clips[role])):
		_pose_gesture(role)
		return 0.3
	var clip: String = String(_clips[role])
	var rg: Array = _ranges.get(role, [0.0, 0.0])
	var t0: float = float(rg[0])
	var t1: float = float(rg[1])
	if t1 <= t0 and role != "dead":
		# rôle décrit comme une simple pose (ex. coup reçu du Tank) : petit recul procédural, sans changer de clip
		_pose_gesture(role)
		return 0.3
	_hold = true
	_ap.speed_scale = 1.0
	_ap.play(clip, 0.08)
	if t0 > 0.0:
		_ap.seek(t0, true)
	_playing = clip
	var dur: float = (t1 - t0) if t1 > t0 else _ap.get_animation(clip).length - t0
	if role != "dead":
		get_tree().create_timer(dur).timeout.connect(func() -> void:
			if _playing == clip:
				_hold = false
				_playing = ""
				set_moving(_moving))
	return dur


## 0 = repos, 1 = marche à pleine vitesse.
var _fauna: SylveRig
var _fauna_action := ""
var _fauna_time := 0.0
var _fauna_duration := 0.0
var _fauna_tick := 0.0

var _combat_idle := false


## Les modèles sont aussi utilisés en exploration, où le repos reste animé.
func freeze_combat_idle() -> void:
	_combat_idle = true
	if _idle != "" and _idle_pose < 0.0 and _idle != SylveGuardian.WATCH:
		_idle_pose = float(_ranges.get("idle", [0.0])[0])
	set_moving(0.0)


func set_moving(amount: float, turn_rate: float = 0.0) -> void:
	_turn_rate = clampf(turn_rate, -4.0, 4.0)
	_moving = amount
	if _ap == null or _hold:
		return
	var want: String = _walk if amount > 0.08 or _idle == "" else _idle
	if want != "" and _ap.has_animation(want):
		var switched: bool = _playing != want
		if switched:
			_ap.play(want, BLEND)
			_playing = want
			if want == _idle and _idle_pose >= 0.0 and want != _walk:
				_ap.seek(_idle_pose, true)
		if want == _idle and _idle_pose >= 0.0 and (want != _walk or amount <= 0.08):
			if want == _walk:
				_ap.seek(_idle_pose, true)
			if switched and is_inside_tree():
				# Le fondu depuis le clip précédent avance avec speed_scale : figer tout de suite le laisserait
				# bloqué au début (héros resté dans la pose du sort, ex. Ingénieur après Couplage). On fige à la fin.
				_ap.speed_scale = 1.0
				_freeze_gen += 1
				var gen: int = _freeze_gen
				get_tree().create_timer(BLEND + 0.02).timeout.connect(func() -> void:
					if gen == _freeze_gen and _ap != null and not _hold and _playing == _idle and _moving <= 0.08:
						_ap.seek(_idle_pose, true)
						_ap.speed_scale = 0.0)
				return
			_ap.speed_scale = 0.0          # pose de repos figée
			return
		_freeze_gen += 1
		if want == _walk:
			_ap.speed_scale = clampf(0.6 + amount * 0.7, 0.6, 1.4)
		else:
			_ap.speed_scale = 1.0
	if want == _walk and _idle == "" and amount <= 0.08:
		_ap.speed_scale = 0.0          # Zimut n'a qu'une marche : figée au repos


func _ready() -> void:
	if _fauna == null and not is_static and not _inst is Adv3DHeroRig:
		# l'AABB des maillages à squelette est celle de la pose de liaison : une fois l'animation lancée, on
		# recale les pieds sur le sol (sinon certains héros ont les jambes sous terre)
		get_tree().create_timer(0.25).timeout.connect(_ground_feet)


## Pose les pieds au sol : l'os de pied le plus bas (pose d'attente) à FOOT_Y au-dessus de y = 0.
func _ground_feet() -> void:
	# Les rigs modulaires sont construits pieds à y = 0. Leurs petits
	# Skeleton3D ne déforment QUE les manches et pantalons : les prendre
	# pour le squelette du corps enfonçait le personnage dans le terrain.
	if _inst == null or _inst is Adv3DHeroRig or not is_inside_tree():
		return
	var sks: Array = _inst.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var inv: Transform3D = global_transform.affine_inverse()
	var lo: float = 1e9
	var lo_any: float = 1e9
	for b: int in range(sk.get_bone_count()):
		var y: float = (inv * (sk.global_transform * sk.get_bone_global_pose(b)).origin).y
		lo_any = minf(lo_any, y)
		var nm: String = sk.get_bone_name(b).to_lower()
		if nm.contains("pied") or nm.contains("foot") or nm.contains("toe"):
			lo = minf(lo, y)
	if lo > 1e8:
		lo = lo_any
	var dy: float = FOOT_Y - lo
	if absf(dy) < 0.02 or absf(dy) > height * 0.5:
		return
	_inst.position.y += dy
	_base_y += dy


func _process(delta: float) -> void:
	if _inst == null:
		return
	if _fauna != null:
		if _fauna_action != "":
			if _fauna_action == "dead" and _fauna_time >= _fauna_duration:
				return
			_fauna_time += delta
			_fauna.pose(_fauna_action, _fauna_time / _fauna_duration, 0.55)
			if _fauna_time >= _fauna_duration and _fauna_action != "dead":
				_fauna_action = ""
		elif _moving > 0.08:
			_t = fposmod(_t + delta * _moving / 0.48, 1.0)
			_fauna.pose("walk", _t)
		else:
			_fauna_tick -= delta
			_t = fposmod(_t + delta / 3.2, 1.0)
			if _fauna_tick <= 0.0:
				_fauna_tick = 0.066 if _combat_idle else 0.10
				_fauna.pose("idle", fposmod(_t + _phase, 1.0))
		return
	if _inst is Adv3DHeroRig:
		var rig := _inst as Adv3DHeroRig
		if _modular_role != "":
			_modular_time += delta
			rig.combat_pose(_modular_role, minf(_modular_time / 0.60, 1.0), _hit_strength, _spell_key)
			if _modular_time >= 0.60 and _modular_role != "dead":
				_modular_role = ""
		elif _combat_idle and _moving <= 0.08:
			_t = fposmod(_t + delta, 3.2)
			rig.combat_pose("idle", _t / 3.2, 1.0, "", combat_vitality, watch_yaw)
		else:
			rig.animate(delta, _moving * Adv3DHeroRig.RUN_FULL, _turn_rate)
		return
	if not is_static:
		# Héros figés sur une pose de repos : légère respiration (le corps ne reste jamais pétrifié).
		if not _combat_idle and _idle_pose >= 0.0 and not _hold and _moving <= 0.08:
			_t += delta
			if not has_meta("sc0"):
				set_meta("sc0", _inst.scale)
			var sc0: Vector3 = get_meta("sc0")
			var br: float = sin(_t * 2.2 + _phase) * 0.018
			_inst.scale = Vector3(sc0.x * (1.0 - br * 0.4), sc0.y * (1.0 + br), sc0.z * (1.0 - br * 0.4))
		elif has_meta("sc0"):
			_inst.scale = get_meta("sc0")
		return
	if _combat_idle and _moving <= 0.08:
		_inst.position.y = _base_y
		_inst.rotation.z = 0.0
		return
	# Monstres sans squelette : balancement (rebond, roulis) comme en combat.
	_t += delta
	var sp: float = 7.0 if _moving > 0.08 else 2.4
	var bob: float = absf(sin(_t * sp + _phase)) * (0.10 if _moving > 0.08 else 0.04)
	_inst.position.y = _base_y + bob
	_inst.rotation.z = sin(_t * sp * 0.5 + _phase) * (0.08 if _moving > 0.08 else 0.03)


## Sur un pont : le personnage monte sur le tablier (`lift`, m) et passe devant l'image du pont.
## lift < 0 : hors pont.
func set_on_bridge(lift: float) -> void:
	var on: bool = lift >= 0.0
	var target: float = lift if on else 0.0
	if absf(target - _bridge_lift) < 0.002 and on == _on_bridge:
		return
	_on_bridge = on
	position.y += target - _bridge_lift
	_bridge_lift = target
	if _mat != null:
		_mat.set_shader_parameter("front_bias", BRIDGE_FRONT_BIAS if on else 0.0)
	for mat in _gear_materials:
		mat.set_shader_parameter("front_bias", BRIDGE_FRONT_BIAS if on else 0.0)


## Décalage de profondeur adaptatif (m vers la caméra) : aux extrémités du pont, le déficit réel
## derrière l'image du tablier dépasse le biais fixe (ou s'applique hors tablier, lift < 0).
func set_front_bias(d: float) -> void:
	var v: float = maxf(d, 0.0)
	if _mat != null:
		_mat.set_shader_parameter("front_bias", v)
	for mat in _gear_materials:
		mat.set_shader_parameter("front_bias", v)
