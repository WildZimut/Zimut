class_name AdvIsoExplorer
extends Adv3DExplorer
## AdvIsoExplorer.gd — Le joueur du mode « Iso (bêta) » : vue isométrique fixe façon Wakfu.
##
## Reprend tout le déplacement d'Adv3DExplorer (glissement le long des obstacles, signal cell_changed,
## praticabilité du terrain d'Aventure) et change :
##   - la caméra : orthographique, lacet 45°, tangage 30° (les tuiles 2:1 apparaissent comme en combat),
##     zoom au pincement / à la molette, pas de rotation ;
##   - le personnage : le vrai modèle 3D du héros de tête (AdvIsoActor, clips Idle / Walk) ;
##   - le déplacement au toucher : go_to() suit un chemin de cases (AdventureTerrain.find_path).

signal arrived

const ISO_PITCH := -PI / 6.0          # 30° : projection 2:1 des tuiles isométriques
const CAM_BACK := 60.0                # recul de la caméra (orthographique : seul le cadrage compte)
const ZOOM_DEFAULT := 13.5            # hauteur visible en mètres
const ZOOM_MIN := 9.0
const ZOOM_MAX := 40.0
## Au-delà de ce zoom (m visibles), herbes et fleurs ne sont plus dessinées (illisibles, coûteuses).
const SMALL_DECOR_ZOOM := 24.0
const HERO_HEIGHT := 1.85             # ≈ ½ maison, ≈ ⅖ arbre (proportions façon Wakfu)
const ARRIVE_DIST := 0.35
## Vitesse de marche à fond (m/s) : un peu plus rapide que la vue 3D (5 m/s), les cartes Iso sont grandes.
const ISO_SPEED := 6.4
var _stuck_pos := Vector3.ZERO
var _auto_stick := Vector2.ZERO        # dernière consigne donnée par le trajet (≠ stick du joueur)
var _stuck_t: float = 0.0
const STUCK_TIME := 1.2               # s sans avancer -> trajet abandonné
const FINAL_DIST := 0.12               # dernier point : on s'arrête sur la tuile touchée, pas avant
const TILE := 1.5                      # tuile de sol = case de combat (IsoGridView.STEP)
## Correction d'orientation des modèles (le maillage regarde vers +z une fois tourné de cet angle).
const MODEL_YAW := 0.0

var zoom: float = ZOOM_DEFAULT
var pitch_rad: float = ISO_PITCH     # inclinaison de la caméra (île peinte : celle de l'illustration)
var actor: AdvIsoActor = null
var zone_id: String = ""
var _path: Array[Vector3] = []
var _focus: Vector3 = Vector3.ZERO
var _pivot: Node3D = null


func _ready() -> void:
	yaw = AdvIsoWorld.CAM_YAW
	if zone_id != "":
		pitch_rad = AdvIsoWorld.pitch_for(zone_id)
		zoom = AdvIsoWorld.zoom_for(zone_id, ZOOM_DEFAULT)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	actor = AdvIsoActor.hero(hero_class, HERO_HEIGHT)
	actor.rotation.y = MODEL_YAW
	_pivot.add_child(actor)
	_pivot.add_child(AdvIsoWorld.make_shadows([Vector3(0.0, 0.0, 0.55)]))
	_model = _pivot
	_facing = PI * 0.25               # de face, vers la caméra
	_model.rotation.y = _facing
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = zoom
	camera.near = 1.0
	camera.far = 200.0
	camera.current = true
	add_child(camera)
	camera.top_level = true
	_focus = position
	_place_camera(1.0)


## Pas de rotation de caméra dans la vue isométrique.
func rotate_camera(_delta_yaw: float, _delta_pitch: float = 0.0) -> void:
	pass


func zoom_camera(factor: float) -> void:
	zoom = clampf(zoom * factor, ZOOM_MIN, maxf(ZOOM_MAX, AdvIsoWorld.zoom_for(zone_id, ZOOM_DEFAULT) * 1.8))


## Décalage libre de la caméra (glisser un doigt sur la carte) : on va voir ailleurs sans bouger le héros.
## Il revient doucement sur le héros dès que celui-ci se remet en marche.
var cam_offset: Vector3 = Vector3.ZERO
const CAM_OFFSET_MAX := 60.0


func pan_camera(world_delta: Vector3) -> void:
	world_delta.y = 0.0
	cam_offset += world_delta
	cam_offset.x = clampf(cam_offset.x, -CAM_OFFSET_MAX, CAM_OFFSET_MAX)
	cam_offset.z = clampf(cam_offset.z, -CAM_OFFSET_MAX, CAM_OFFSET_MAX)
	_focus += world_delta        # suit le doigt sans retard


## Se rendre au point p (monde) en suivant un chemin de cases ; renvoie false si inaccessible.
func go_to(p: Vector3) -> bool:
	var from: Vector2i = Adv3DWorld.world_to_cell(position)
	var to: Vector2i = Adv3DWorld.world_to_cell(p)
	_path.clear()
	# Les centres des sous-tuiles sont à 0,75 m de l’axe, au-delà de la marge
	# praticable une fois le rayon du héros pris en compte.
	var lanes: Dictionary = terrain.get("bridge_lanes", {})
	if lanes.has(to):
		p = Adv3DWorld.cell_center(to)
	if from == to and lanes.has(to):
		_path.append(p)
		return true
	if from == to:
		var t0: Vector3 = tile_center(p)
		if Adv3DWorld.point_walkable(terrain, t0):
			_path.append(t0)
			return true
		if Adv3DWorld.point_walkable(terrain, p):
			_path.append(Vector3(p.x, 0.0, p.z))
			return true
		return false
	_stuck_pos = position
	_stuck_t = 0.0
	# les cases des lieux (bâtiment au fond de la case) et des PNJ se contournent : on ne les traverse pas
	var blocked: Dictionary = {}
	for so: Vector3 in (terrain.get("solids", []) as Array):
		var sc: Vector2i = Adv3DWorld.world_to_cell(Vector3(so.x, 0.0, so.y))
		if sc != from:
			blocked[sc] = true
	var cells: Array[Vector2i] = AdventureTerrain.find_path(zone_id, from, to, blocked, true)
	if cells.is_empty() and not blocked.is_empty():
		cells = AdventureTerrain.find_path(zone_id, from, to, {}, true)
	if not cells.is_empty() and not _diagonals_clear(from, cells):
		# un passage en diagonale est encombré (rocher, tonneau, bâtiment de lieu au coin) : chemin droit
		cells = AdventureTerrain.find_path(zone_id, from, to, blocked)
		if cells.is_empty() and not blocked.is_empty():
			cells = AdventureTerrain.find_path(zone_id, from, to)
	if cells.is_empty():
		return false
	var straight: Array[Vector2i] = AdventureTerrain.straighten_path(zone_id, from, cells)
	# Garder les points de passage sur les deux berges. Un raccourci diagonal
	# peut traverser les cases du pont tout en coupant son garde-corps.
	var clean: bool = not lanes.has(from)
	for c: Vector2i in cells:
		if lanes.has(c):
			clean = false
			break
	for c0: Vector2i in straight:
		clean = clean and not lanes.has(c0) and (not blocked.has(c0) or c0 == to)
	if clean:
		cells = straight
	for c: Vector2i in cells:
		_path.append(Adv3DWorld.cell_center(c))
	# Dernier point : le centre de la tuile de sol touchée (1,5 m, celle que le joueur voit), sinon l'endroit touché.
	var tile: Vector3 = tile_center(p)
	if lanes.has(to):
		return true
	if Adv3DWorld.point_walkable(terrain, tile):
		_path[_path.size() - 1] = tile
	elif Adv3DWorld.point_walkable(terrain, p):
		_path[_path.size() - 1] = Vector3(p.x, 0.0, p.z)
	return true


## Glissement : si le pas est bloqué (rocher, tonneau, bâtiment d'un lieu), on essaie de le contourner en
## tournant le pas de 30° en 30° (à droite puis à gauche) ; les obstacles ronds ne coincent plus le héros.
func _try_move(step: Vector3) -> void:
	# Au stick, accompagner un pas dans le sens du pont sans bloquer la sortie.
	var lanes: Dictionary = terrain.get("bridge_lanes", {})
	var lane: Variant = lanes.get(Adv3DWorld.world_to_cell(position + step))
	if lane != null:
		var along_x: bool = lane.x > 0.5
		var forward := step.x if along_x else step.z
		if absf(forward) > 0.001:
			var current := position.z if along_x else position.x
			var adjust := move_toward(current, float(lane.y), absf(forward) * 0.65) - current
			if along_x:
				step.z = adjust
			else:
				step.x = adjust
	if _free(position + step):
		position += step
	else:
		var done: bool = false
		for a: float in [0.52, -0.52, 1.05, -1.05, 1.4, -1.4]:
			var st: Vector3 = Basis(Vector3.UP, a) * step
			if _free(position + st):
				position += st * 0.9
				done = true
				break
		if not done:
			if _free(position + Vector3(step.x, 0.0, 0.0)):
				position += Vector3(step.x, 0.0, 0.0)
			elif _free(position + Vector3(0.0, 0.0, step.z)):
				position += Vector3(0.0, 0.0, step.z)
	position.y = Adv3DWorld.height_at(position.x, position.z)


## Point d'arrivée du trajet en cours (là où le héros s'arrêtera).
func destination() -> Vector3:
	return _path[_path.size() - 1] if not _path.is_empty() else position


## Centre de la tuile de sol (= case de combat de 1,5 m) qui contient [p].
static func tile_center(p: Vector3) -> Vector3:
	var s: float = TILE
	return Vector3((floorf(p.x / s) + 0.5) * s, 0.0, (floorf(p.z / s) + 0.5) * s)


func stop() -> void:
	_path.clear()


func has_path() -> bool:
	return not _path.is_empty()


func path_points() -> Array[Vector3]:
	return _path


var _step_dist: float = 0.0


func _physics_process(delta: float) -> void:
	if not _path.is_empty():
		# le stick reprend la main — mais pas notre propre consigne de trajet (restée d'une image à l'autre quand
		# plusieurs pas physiques tombent dans la même image, ou quand l'écran ne relit pas le stick) : sinon le
		# trajet s'arrêtait au hasard, avant la case visée
		if frozen or (stick_input.length() > 0.12 and not stick_input.is_equal_approx(_auto_stick)):
			_path.clear()
		else:
			var tgt: Vector3 = _path[0]
			var d := Vector3(tgt.x - position.x, 0.0, tgt.z - position.z)
			var last: bool = _path.size() == 1
			# coincé (contre un bâtiment, un objet) : on abandonne le trajet au lieu de piétiner
			if position.distance_to(_stuck_pos) > 0.25:
				_stuck_pos = position
				_stuck_t = 0.0
			else:
				_stuck_t += delta
				if _stuck_t > STUCK_TIME:
					_path.clear()
					_stuck_t = 0.0
					stick_input = Vector2.ZERO
					arrived.emit()
					return
			if d.length() < (FINAL_DIST if last else ARRIVE_DIST):
				_path.remove_at(0)
				if _path.is_empty():
					# pile sur la tuile visée (le dernier pas, ralenti, finirait sinon un peu avant)
					if Adv3DWorld.point_walkable(terrain, tgt):
						position.x = tgt.x
						position.z = tgt.z
					stick_input = Vector2.ZERO
					arrived.emit()
			if not _path.is_empty():
				var tgt2: Vector3 = _path[0]
				var d2 := Vector3(tgt2.x - position.x, 0.0, tgt2.z - position.z)
				var local: Vector3 = Basis(Vector3.UP, -yaw) * d2.normalized()
				# ralentir sur le dernier mètre pour ne pas dépasser le point visé
				var amt: float = 1.0 if _path.size() > 1 else clampf(d2.length() / 0.8, 0.55, 1.0)
				stick_input = Vector2(local.x, local.z) * amt
				_auto_stick = stick_input
	var before: Vector3 = position
	super._physics_process(delta)
	if actor != null and delta > 0.0:
		var moved: Vector3 = position - before
		moved.y = 0.0
		actor.set_moving(clampf(moved.length() / delta / _speed(), 0.0, 1.0))
		# V573 : un bruit de pas tous les 0,9 m, selon le sol de la Nation
		_step_dist += moved.length()
		if _step_dist > 0.9:
			_step_dist = 0.0
			Sfx.step(-14.0)


func _place_camera(delta: float) -> void:
	if camera == null:
		return
	if cam_offset != Vector3.ZERO and (stick_input.length() > 0.1 or has_path()):
		cam_offset = cam_offset.lerp(Vector3.ZERO, clampf(delta * 3.0, 0.0, 1.0))
		if cam_offset.length() < 0.05:
			cam_offset = Vector3.ZERO
	_focus = _focus.lerp(position + cam_offset, clampf(delta * 6.0, 0.0, 1.0))
	camera.size = lerpf(camera.size, zoom, clampf(delta * 8.0, 0.0, 1.0))
	AdvIsoWorld.show_small_decor(camera.size < SMALL_DECOR_ZOOM)
	var offset: Vector3 = Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Basis(Vector3.RIGHT, pitch_rad) * Vector3(0.0, 0.0, CAM_BACK)
	var look: Vector3 = _focus + Vector3(0.0, 0.8, 0.0)
	camera.global_position = look + offset
	camera.look_at(look, Vector3.UP)


## Point du sol (y = 0) sous une position d'écran ; null si le rayon ne touche pas le sol.
func ground_point(screen_pos: Vector2) -> Variant:
	if camera == null:
		return null
	var o: Vector3 = camera.project_ray_origin(screen_pos)
	var n: Vector3 = camera.project_ray_normal(screen_pos)
	if absf(n.y) < 0.0001:
		return null
	var k: float = -o.y / n.y
	if k < 0.0:
		return null
	return o + n * k


func _speed() -> float:
	return ISO_SPEED


## Chaque pas en diagonale du chemin passe-t-il librement (points échantillonnés le long du segment) ?
func _diagonals_clear(from: Vector2i, cells: Array[Vector2i]) -> bool:
	var prev: Vector2i = from
	for c: Vector2i in cells:
		if absi(c.x - prev.x) == 1 and absi(c.y - prev.y) == 1:
			var a: Vector3 = Adv3DWorld.cell_center(prev)
			var b: Vector3 = Adv3DWorld.cell_center(c)
			for k: int in range(1, 8):
				var q: Vector3 = a.lerp(b, float(k) / 8.0)
				if not _free(q):
					return false
		prev = c
	return true
