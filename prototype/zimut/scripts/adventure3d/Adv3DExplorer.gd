class_name Adv3DExplorer
extends Node3D
## Adv3DExplorer.gd — L'explorateur du monde 3D : le joueur lui-même (pas un héros).
##
## Déplacement libre sur le sol de l'île avec glissement le long des obstacles (pas de
## physique : la praticabilité vient du terrain d'Aventure, Adv3DWorld.point_walkable).
## Caméra à la 3e personne : orbite (yaw) au doigt / à la souris, inclinaison fixe douce.

signal cell_changed(cell: Vector2i)

const SPEED := 5.0               # m/s à fond (4,4 auparavant)
const RADIUS := 0.32
const CAM_DISTANCE := 10.5
const CAM_PITCH := -0.82          # radians (≈ -47°) : vue d'exploration, presque « Dofus 3D »
const PITCH_MIN := -1.30          # presque vue du dessus
const PITCH_MAX := -0.28          # presque à hauteur d'yeux
const DIST_MIN := 5.5
const DIST_MAX := 17.0
const CAM_HEIGHT := 1.1

var terrain: Dictionary = {}
var stick_input: Vector2 = Vector2.ZERO     # fourni par le HUD (x droite, y bas)
var frozen: bool = false                    # vrai pendant une fenêtre (combat, dialogue)
var camera: Camera3D = null
var yaw: float = 0.0
var current_cell: Vector2i = Vector2i(-1, -1)

var _model: Node3D = null
var _rig: Adv3DHeroRig = null             # modèle 3D animé (réglage « Modèles 3D »)
var _prev_facing: float = 0.0
var hero_class: String = ""             # classe incarnée (tenue du modèle 3D) ; vide = tenue Sylvain
var _sprite: Adv3DSpriteActor = null     # joueur « carton » (illustration) ; null = modèle low-poly de secours
var _facing: float = 0.0
var _walk_t: float = 0.0
var _breath: float = 0.0
var _cam_yaw: float = 0.0
var pitch: float = CAM_PITCH
var distance: float = CAM_DISTANCE

## V496 : empreintes de pas laissées dans le décor (neige, sable, terre, herbe piétinée).
const TRACK_MAX := 24            # empreintes simultanées (10 en qualité Économie)
const TRACK_LIFE := 7.0          # secondes avant effacement complet
var _tracks: Node3D = null
var _track_nodes: Array[MeshInstance3D] = []
var _track_life: Array[float] = []
var _track_next: int = 0
var _step_bucket: int = 0


func _ready() -> void:
	if Adv3DHeroModel.enabled():
		_rig = HeroGearRig.player(hero_class) if HeroGearRig.active() else Adv3DHeroModel.make_player(hero_class) as Adv3DHeroRig
		_model = _rig                            # vrai modèle low-poly (ombre incluse)
		add_child(_model)
		var dust3: CPUParticles3D = Adv3DActors.make_dust()
		dust3.name = "Dust"
		_model.add_child(dust3)
		_facing = yaw + PI
		_model.rotation.y = _facing
	else:
		_sprite = Adv3DSpriteActor.create("hero")
	if _model != null:
		pass
	elif _sprite != null:
		_model = _sprite
		add_child(_model)
		Adv3DActors.add_shadow(_model, 0.55)
		var dust: CPUParticles3D = Adv3DActors.make_dust()
		dust.name = "Dust"
		_model.add_child(dust)
		_facing = yaw + PI
	else:
		_model = Adv3DActors.make_explorer()
		add_child(_model)
	camera = Camera3D.new()
	camera.fov = 52.0
	camera.near = 0.2
	camera.far = 160.0
	camera.current = true
	add_child(camera)
	camera.top_level = true
	_cam_yaw = yaw
	_place_camera(1.0)


## Pose l'explorateur au point (x, z) du monde, sur le sol.
func place_at(p: Vector3) -> void:
	position = Vector3(p.x, Adv3DWorld.height_at(p.x, p.z), p.z)
	current_cell = Adv3DWorld.world_to_cell(position)
	_place_camera(1.0)


func rotate_camera(delta_yaw: float, delta_pitch: float = 0.0) -> void:
	yaw = wrapf(yaw + delta_yaw, -PI, PI)
	pitch = clampf(pitch + delta_pitch, PITCH_MIN, PITCH_MAX)


## Cap actuel du joueur (même repère que atan2(x, z)).
func facing() -> float:
	return _facing


## Angle de la caméra autour du joueur (lissé).
func camera_yaw() -> float:
	return _cam_yaw


func zoom_camera(factor: float) -> void:
	distance = clampf(distance * factor, DIST_MIN, DIST_MAX)


func _motion_input(input: Vector2, _delta: float) -> Vector2:
	return input


func _physics_process(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_Q):
		rotate_camera(1.8 * delta)
	if Input.is_physical_key_pressed(KEY_E):
		rotate_camera(-1.8 * delta)
	var before: Vector3 = position
	_prev_facing = _facing
	var input: Vector2 = stick_input + _keyboard_vector()
	if input.length() > 1.0:
		input = input.normalized()
	input = _motion_input(input, delta)
	if frozen or input.length() < 0.12:
		_idle_pose(delta)
		if _sprite != null:
			_sprite.animate(delta, 0.0)
		_animate_rig(delta, before)
		_place_camera(delta)
		return
	var dir: Vector3 = Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	var step: Vector3 = dir * _speed() * input.length() * delta
	_try_move(step)
	_face(dir, delta)
	if _sprite != null:
		_sprite.animate(delta, input.length())
	_walk_t += delta * _speed() * 2.2 * input.length()
	_animate_walk()
	_animate_rig(delta, before)
	var cell: Vector2i = Adv3DWorld.world_to_cell(position)
	if cell != current_cell:
		current_cell = cell
		cell_changed.emit(cell)
	_place_camera(delta)


## Modèle 3D : vitesse RÉELLE (glissement contre un obstacle = plus lent) et vitesse de rotation.
func _animate_rig(delta: float, before: Vector3) -> void:
	if _rig == null or delta <= 0.0:
		return
	var flat: Vector3 = position - before
	flat.y = 0.0
	var turn: float = wrapf(_facing - _prev_facing, -PI, PI) / delta
	_rig.animate(delta, flat.length() / delta, turn)
	# Sensation de vitesse : le champ de vision s'ouvre un peu en course (52° → 57°)
	camera.fov = lerpf(camera.fov, 52.0 + 5.0 * _rig.run_amount(), 1.0 - exp(-delta * 4.0))


func _keyboard_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	return v


## Glissement : on essaie le pas complet, puis chaque axe séparément.
func _try_move(step: Vector3) -> void:
	var target: Vector3 = position + step
	if _free(target):
		position = target
	elif _free(position + Vector3(step.x, 0.0, 0.0)):
		position += Vector3(step.x, 0.0, 0.0)
	elif _free(position + Vector3(0.0, 0.0, step.z)):
		position += Vector3(0.0, 0.0, step.z)
	position.y = Adv3DWorld.height_at(position.x, position.z)


func _free(p: Vector3) -> bool:
	for o: Vector2 in [Vector2(RADIUS, 0.0), Vector2(-RADIUS, 0.0), Vector2(0.0, RADIUS), Vector2(0.0, -RADIUS)]:
		if not Adv3DWorld.point_walkable(terrain, Vector3(p.x + o.x, p.y, p.z + o.y)):
			return false
	return Adv3DWorld.point_walkable(terrain, p)


func _face(dir: Vector3, delta: float) -> void:
	if _model == null or dir.length() < 0.01:
		return
	var want: float = atan2(dir.x, dir.z)
	_facing = lerp_angle(_facing, want, clampf(delta * 12.0, 0.0, 1.0))
	if _sprite == null:
		_model.rotation.y = _facing


func _animate_walk() -> void:
	if _model == null:
		return
	var tail: Node3D = _model.get_node_or_null("Body/ScarfTail")
	if tail != null:
		tail.rotation.x = -0.35 + sin(_walk_t * 1.3) * 0.18
		tail.rotation.y = sin(_walk_t * 0.9) * 0.25
	# V496 : un pas par demi-cycle de marche → une empreinte, alternée pied gauche / pied droit.
	var bucket: int = int(floor(_walk_t / PI))
	if bucket != _step_bucket:
		_step_bucket = bucket
		_drop_track()
	var swing: float = sin(_walk_t) * 0.5
	var dust: CPUParticles3D = _model.get_node_or_null("Dust")
	if dust != null:
		dust.emitting = true
	var arml: Node3D = _model.get_node_or_null("Body/ArmL")
	var armr: Node3D = _model.get_node_or_null("Body/ArmR")
	if arml != null:
		arml.rotation.x = -swing * 0.9
	if armr != null:
		armr.rotation.x = swing * 0.9
	var legl: Node3D = _model.get_node_or_null("LegL")
	var legr: Node3D = _model.get_node_or_null("LegR")
	if legl != null:
		legl.rotation.x = swing
	if legr != null:
		legr.rotation.x = -swing
	var bod: Node3D = _model.get_node_or_null("Body")
	if bod != null:
		bod.position.y = absf(sin(_walk_t)) * 0.07


## V496 : crée le porteur d'empreintes (une seule fois), en fonction de la qualité graphique.
func _ensure_tracks() -> void:
	if _tracks != null and is_instance_valid(_tracks):
		return
	_tracks = Node3D.new()
	_tracks.name = "Empreintes"
	add_child(_tracks)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.36)
	var n: int = 10 if GfxQuality.low() else TRACK_MAX
	for i: int in range(n):
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0, 0, 0, 0)
		mi.material_override = m
		mi.visible = false
		_tracks.add_child(mi)
		_track_nodes.append(mi)
		_track_life.append(0.0)


## Teinte de l'empreinte selon le sol : marque sombre sur la neige, plus discrète sur la terre.
func _track_tint() -> Color:
	var biome: String = String(terrain.get("biome", ""))
	if Adv3DMeshes.is_snow_biome(biome):
		return Color(0.54, 0.66, 0.80, 0.55)
	match biome:
		"Désert":
			return Color(0.52, 0.37, 0.20, 0.42)
		"Forêt":
			return Color(0.18, 0.25, 0.13, 0.40)
		_:
			return Color(0.28, 0.24, 0.20, 0.38)


## Pose une empreinte sous le pied qui vient de se lever.
func _drop_track() -> void:
	if terrain.is_empty():
		return
	_ensure_tracks()
	if _track_nodes.is_empty():
		return
	var side: float = 0.15 if _step_bucket % 2 == 0 else -0.15
	var off: Vector3 = Basis(Vector3.UP, _facing) * Vector3(side, 0.0, 0.0)
	var p: Vector3 = position + off
	var mi: MeshInstance3D = _track_nodes[_track_next]
	if not is_instance_valid(mi):
		return
	mi.global_position = Vector3(p.x, Adv3DWorld.height_at(p.x, p.z) + 0.035, p.z)
	mi.rotation = Vector3(-PI * 0.5, _facing, 0.0)
	mi.visible = true
	_track_life[_track_next] = TRACK_LIFE
	_track_next = (_track_next + 1) % _track_nodes.size()
	_apply_track_alpha(mi, 1.0)
	set_process(true)


func _apply_track_alpha(mi: MeshInstance3D, k: float) -> void:
	var m: StandardMaterial3D = mi.material_override
	if m == null:
		return
	var c: Color = _track_tint()
	m.albedo_color = Color(c.r, c.g, c.b, c.a * k * k)


## Effacement progressif des empreintes (aucun coût quand il n'y en a pas).
func _process(delta: float) -> void:
	if _track_life.is_empty():
		return
	var alive: int = 0
	for i: int in range(_track_life.size()):
		if _track_life[i] <= 0.0:
			continue
		_track_life[i] = maxf(0.0, _track_life[i] - delta)
		var mi: MeshInstance3D = _track_nodes[i]
		if not is_instance_valid(mi):
			continue
		_apply_track_alpha(mi, _track_life[i] / TRACK_LIFE)
		if _track_life[i] <= 0.0:
			mi.visible = false
		else:
			alive += 1
	if alive == 0 and _tracks != null:
		set_process(false)


func _idle_pose(delta: float) -> void:
	if _model == null:
		return
	var dust: CPUParticles3D = _model.get_node_or_null("Dust")
	if dust != null:
		dust.emitting = false
	_breath += delta
	var tail: Node3D = _model.get_node_or_null("Body/ScarfTail")
	if tail != null:
		tail.rotation.x = lerpf(tail.rotation.x, 0.1 + sin(_breath * 1.7) * 0.05, clampf(delta * 6.0, 0.0, 1.0))
		tail.rotation.y = lerpf(tail.rotation.y, sin(_breath * 1.1) * 0.12, clampf(delta * 6.0, 0.0, 1.0))
	var bod: Node3D = _model.get_node_or_null("Body")
	if bod != null:
		bod.position.y = sin(_breath * 2.0) * 0.012
	for nm: String in ["Body/ArmL", "Body/ArmR"]:
		var arm: Node3D = _model.get_node_or_null(nm)
		if arm != null:
			arm.rotation.x = lerpf(arm.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	for nm: String in ["LegL", "LegR"]:
		var leg: Node3D = _model.get_node_or_null(nm)
		if leg != null:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _place_camera(delta: float) -> void:
	if camera == null:
		return
	_cam_yaw = lerp_angle(_cam_yaw, yaw, clampf(delta * 10.0, 0.0, 1.0))
	var focus: Vector3 = position + Vector3(0.0, CAM_HEIGHT, 0.0)
	var offset: Vector3 = Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, distance)
	camera.global_position = focus + offset
	camera.look_at(focus, Vector3.UP)
	if _sprite != null:
		_sprite.set_facing(_facing, _cam_yaw)


## Vitesse à fond (m/s) ; la vue Iso marche un peu plus vite.
func _speed() -> float:
	return SPEED
