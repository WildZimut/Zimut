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
const ZOOM_MAX := 26.0
const HERO_HEIGHT := 1.85             # ≈ ½ maison, ≈ ⅖ arbre (proportions façon Wakfu)
const ARRIVE_DIST := 0.35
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
	zoom = clampf(zoom * factor, ZOOM_MIN, maxf(ZOOM_MAX, AdvIsoWorld.zoom_for(zone_id, ZOOM_DEFAULT) * 1.3))


## Se rendre au point p (monde) en suivant un chemin de cases ; renvoie false si inaccessible.
func go_to(p: Vector3) -> bool:
	var from: Vector2i = Adv3DWorld.world_to_cell(position)
	var to: Vector2i = Adv3DWorld.world_to_cell(p)
	_path.clear()
	if from == to:
		var t0: Vector3 = tile_center(p)
		if Adv3DWorld.point_walkable(terrain, t0):
			_path.append(t0)
			return true
		if Adv3DWorld.point_walkable(terrain, p):
			_path.append(Vector3(p.x, 0.0, p.z))
			return true
		return false
	var cells: Array[Vector2i] = AdventureTerrain.find_path(zone_id, from, to)
	if cells.is_empty():
		return false
	cells = AdventureTerrain.straighten_path(zone_id, from, cells)
	for c: Vector2i in cells:
		_path.append(Adv3DWorld.cell_center(c))
	# Dernier point : le centre de la tuile de sol touchée (1,5 m, celle que le joueur voit), sinon l'endroit touché.
	var tile: Vector3 = tile_center(p)
	if Adv3DWorld.point_walkable(terrain, tile):
		_path[_path.size() - 1] = tile
	elif Adv3DWorld.point_walkable(terrain, p):
		_path[_path.size() - 1] = Vector3(p.x, 0.0, p.z)
	return true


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


func _physics_process(delta: float) -> void:
	if not _path.is_empty():
		if frozen or stick_input.length() > 0.12:
			_path.clear()             # le stick reprend la main
		else:
			var tgt: Vector3 = _path[0]
			var d := Vector3(tgt.x - position.x, 0.0, tgt.z - position.z)
			var last: bool = _path.size() == 1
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
	var before: Vector3 = position
	super._physics_process(delta)
	if actor != null and delta > 0.0:
		var moved: Vector3 = position - before
		moved.y = 0.0
		actor.set_moving(clampf(moved.length() / delta / SPEED, 0.0, 1.0))


func _place_camera(delta: float) -> void:
	if camera == null:
		return
	_focus = _focus.lerp(position, clampf(delta * 6.0, 0.0, 1.0))
	camera.size = lerpf(camera.size, zoom, clampf(delta * 8.0, 0.0, 1.0))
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
