extends Node3D
## AdventureOpen3D.gd — 4e mode de jeu : Aventure en MONDE OUVERT 3D (façon Zelda / RPG).
##
## Même monde, même sauvegarde, même combats que les autres modes Aventure :
## la logique de jeu reste 100 % celle de AdventureManager / AdventureMobs /
## ProgressionManager (héros, loots, XP, difficulté et temps de jeu sont ceux
## de la partie, partagés avec Tactique / Aventure classique / Aventure 3D iso /
## Conquête). Seule la présentation change :
##   - déplacement libre au sol, caméra 3e personne plus basse et plus proche,
##   - toucher un groupe de monstres → le combat Tactique se lance directement,
##   - entrer dans un donjon → les salles du donjon se lancent directement,
##   - franchir une porte ouverte → la zone voisine se charge.
## Les combats restent les combats Tactiques 2D habituels (TeamSelection → Main) ;
## au retour (victoire ou défaite), on revient ici, à la même place.
##
## Lancement : « Mes Parties » → 4e bouton de mode « Monde Ouvert 3D »
## (la vue d'Aventure utilisée est mémorisée dans la sauvegarde : adventure_view).

const Hameaux = preload("res://scripts/adventure3d/SylveHameaux.gd")
const Secrets = preload("res://scripts/SylveSecrets.gd")
const Chimes = preload("res://scripts/SylveCarillons.gd")
const U = preload("res://scripts/UiKit.gd")
const MainQuestInvitation = preload("res://scripts/adventure3d/MainQuestInvitation.gd")

const MOB_TOUCH_DIST := 2.4        # distance de contact avec un groupe de monstres
const POI_TOUCH_DIST := 2.1
const GATE_TOUCH_DIST := 1.7
const PERSIST_EVERY := 3.0
const MOB_STEP_TIME := 0.7
## Caméra « monde ouvert » : plus basse que la vue 3D iso, et RECULÉE (V81) pour voir
## plus loin sur les grandes zones de nation (Zelda-like).
const OW_PITCH := -0.58
const OW_DISTANCE := 14.6

var manager: Node = null
var _leaves: CPUParticles3D = null
var zone_id: String = ""
var terrain: Dictionary = {}
var explorer: Adv3DExplorer = null
var world_root: Node3D = null
var _hamlets: Hameaux
var _chimes: Chimes
var _song_offer := ""
var _clouds: Node3D = null
var _islets: Node3D = null
var _ambient: CPUParticles3D = null
var _companion: Adv3DCompanion = null
var _minimap: Adv3DMinimap = null
var _quest_box: VBoxContainer = null
var _guide_arrow: Polygon2D
var _guide_target := Vector2i(-1, -1)
var _map_btn: Button = null
var _map_icon: Adv3DChevrons = null
var _map_tick: float = 0.0
var _cam_stick: Adv3DStick = null
var _anim_t: float = 0.0
var _rng := RandomNumberGenerator.new()

var _mob_nodes: Dictionary = {}       # id de groupe -> Node3D
var _mob_tweens: Dictionary = {}
var _poi_nodes: Dictionary = {}       # clé "x,y" -> Node3D
var _gate_nodes: Dictionary = {}      # Vector2i -> Node3D
var _declined_mobs: Dictionary = {}   # groupes au contact au retour de combat : pas de re-déclenchement
var _declined_pois: Dictionary = {}   # donjons au contact au retour de combat/défaite
var _declined_gate: Vector2i = Vector2i(-99, -99)

var _hud: CanvasLayer = null
var _stick: Adv3DStick = null
var _zone_label: Label = null
var _info_label: Label = null
var _resource_label: Label = null
var _toast: Label = null
var _toast_tween: Tween = null
var _act_btn: Button = null
var _toast_panel: PanelContainer = null
var _toast_title: Label = null
var _act_poi_key: String = ""
const Routes := preload("res://scripts/SylveRoutes.gd")
var _route_rng := RandomNumberGenerator.new()
var _route_offer := ""
var _modal_root: Control = null
var _overlay: CanvasLayer = null        # fiche héros / inventaire ouvertes par-dessus
var _drag_index: int = -1
var _touches: Dictionary = {}         # doigts actuellement posés (index -> true)
var _btn_touch: Dictionary = {}       # doigt secondaire -> bouton visé
var _dirty: bool = false
var _since_persist: float = 0.0
var _left: bool = false
var _atlas: Adv3DAtlas = null               # V504 : carte des nations (fenêtre à onglets)
var _minimap_badge: Label = null


func _ready() -> void:
	var save: Dictionary = GameManager.active_save
	if save.is_empty() or GameManager.active_slot < 0:
		get_tree().change_scene_to_file("res://scenes/SaveSlots.tscn")
		return
	_rng.randomize()
	save["adventure_view"] = "open3d"   # avant le chargement : les planches 2D ne sont actives que dans la carte 2D
	manager = Node.new()
	manager.set_script(load("res://scripts/AdventureManager.gd"))
	add_child(manager)
	manager.load_state(save, GameManager.active_slot)
	# Cette vue d'Aventure est mémorisée : au retour d'un combat, on reviendra ici.
	manager.save["adventure_view"] = "open3d"
	manager.persist()
	zone_id = manager.zone_id()
	terrain = AdventureTerrain.zone_terrain(zone_id)
	_build_environment()
	var plan := Hameaux.layout(terrain) if zone_id == "foret_sylve" else {}
	world_root = Adv3DWorld.build(zone_id, true, plan)
	add_child(world_root)
	if not plan.is_empty():
		_hamlets = Hameaux.new()
		world_root.add_child(_hamlets)
		_hamlets.populate(plan)
	var wpal: Dictionary = Adv3DWorld.palette(String(terrain["biome"]))
	_clouds = Adv3DWorld.make_clouds(terrain["size"], absi(zone_id.hash()), not bool(wpal.get("sea", false)))
	if bool(wpal.get("sea", false)):
		add_child(Adv3DWorld.make_sea(terrain["size"]))
	add_child(_clouds)
	_islets = Adv3DWorld.make_islets(terrain["size"], String(terrain["biome"]), absi(zone_id.hash()))
	if not GfxQuality.low():      # V128 : crêtes lointaines, pour un horizon au lieu d'un bord coupé net
		add_child(Adv3DLook.make_backdrop(terrain["size"], wpal, absi(zone_id.hash())))
	var ground_mist: Node3D = Adv3DLook.make_ground_mist(terrain["size"], String(terrain["biome"]), 0.0)      # V137 : brume au ras du sol (Brumes)
	if ground_mist != null:
		add_child(ground_mist)
	add_child(_islets)
	# V496 : une volée tournoie au-dessus de l'île (le ciel ne reste plus vide).
	add_child(Adv3DBirds.build(terrain["size"], absi(zone_id.hash()), String(terrain["biome"])))
	# V498 : particules d'ambiance du biome (feuilles, lucioles, neige, braises...) au-dessus de l'île.
	add_child(Adv3DAmbient.build(terrain["size"], absi(zone_id.hash()), String(terrain["biome"])))
	_build_explorer()
	_build_hud()
	_spawn_static_markers()
	manager.ensure_mobs()
	_sync_mobs(true)
	# Retour de combat/donjon : ce qui est encore au contact ne redéclenche pas tout de suite.
	var p0 := Vector2(explorer.position.x, explorer.position.z)
	for id: int in _mob_nodes.keys():
		var n0: Node3D = _mob_nodes[id]
		if Vector2(n0.position.x, n0.position.z).distance_to(p0) <= MOB_TOUCH_DIST:
			_declined_mobs[id] = true
	for key: String in ProgressionManager.pois_of(zone_id).keys():
		var poi: Dictionary = ProgressionManager.pois_of(zone_id)[key]
		if not Dungeons.is_dungeon(poi):
			continue
		var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
		if Vector2(ctr.x, ctr.z).distance_to(p0) <= POI_TOUCH_DIST:
			_declined_pois[key] = true
	PlayTimer.playtime_updated.connect(_on_playtime_updated)
	_show_toast("%s — niveau %d" % [manager.zone_name(), ProgressionManager.adventure_zone_level(zone_id)])
	_show_pending_rewards.call_deferred()
	_check_main_quest_invitation.call_deferred()


# ═══════════════════════════════════════════════════════════════════════
#  Décor général : ciel, lumière, brouillard
# ═══════════════════════════════════════════════════════════════════════

func _build_environment() -> void:
	var pal: Dictionary = Adv3DWorld.palette(String(terrain["biome"]))
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = pal["sky_top"]
	sky_mat.sky_horizon_color = pal["sky_hor"]
	sky_mat.ground_bottom_color = (pal["sky_hor"] as Color).darkened(0.35)
	sky_mat.ground_horizon_color = pal["sky_hor"]
	sky_mat.sky_curve = 0.2             # V85 : dégradé de ciel plus riche, disque solaire visible
	sky_mat.sun_angle_max = 28.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (pal.get("ambient", Color(0.78, 0.84, 0.92)) as Color).lerp(Color(0.78, 0.84, 0.92), 0.35)
	env.ambient_light_energy = 0.6          # V85 : éclairage cartoon (le soleil fait le modelé)
	env.fog_enabled = true
	env.fog_light_color = pal["fog"]
	env.fog_density = float(pal.get("fog_density", 0.0035)) * 1.25   # V81 : le brouillard voile les bords des grandes instances
	env.fog_sky_affect = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not GfxQuality.low()
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = float(pal.get("sat", 1.15)) * 0.96
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = pal["sun"]
	sun.light_energy = 0.92
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	match Adv3DWorld.time_of_day(zone_id, String(terrain["biome"])):
		"soir":
			sun.light_color = (pal["sun"] as Color).lerp(Color(1.0, 0.64, 0.38), 0.65)
			sun.light_energy = 0.95
			sun.rotation_degrees = Vector3(-20.0, -62.0, 0.0)
			sky_mat.sky_horizon_color = (pal["sky_hor"] as Color).lerp(Color(1.0, 0.62, 0.38), 0.5)
			sky_mat.sky_top_color = (pal["sky_top"] as Color).lerp(Color(0.30, 0.34, 0.62), 0.35)
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
			env.fog_light_color = (pal["fog"] as Color).lerp(Color(0.98, 0.70, 0.50), 0.45)
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.95, 0.78, 0.68), 0.3)
		"matin":
			sun.light_color = (pal["sun"] as Color).lerp(Color(1.0, 0.86, 0.78), 0.5)
			sun.rotation_degrees = Vector3(-28.0, 42.0, 0.0)
			sky_mat.sky_horizon_color = (pal["sky_hor"] as Color).lerp(Color(1.0, 0.84, 0.86), 0.35)
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
			env.fog_light_color = (pal["fog"] as Color).lerp(Color(0.94, 0.90, 0.95), 0.4)
			env.fog_density = float(pal.get("fog_density", 0.0035)) * 1.7
	Adv3DMeshes.setup_sun(sun, env)     # V85 : ombres temps réel en qualité Haute, sinon ombres rondes
	Adv3DLook.apply(env, sun, sky_mat, pal, String(terrain["biome"]), Adv3DWorld.time_of_day(zone_id, String(terrain["biome"])))   # V128 : étalonnage commun
	add_child(sun)


# ═══════════════════════════════════════════════════════════════════════
#  Explorateur
# ═══════════════════════════════════════════════════════════════════════

func _build_explorer() -> void:
	explorer = Adv3DExplorer.new()
	explorer.terrain = terrain
	explorer.hero_class = String(manager.hero_class())
	explorer.name = "Explorer"
	add_child(explorer)
	explorer.place_at(_start_position())
	# Caméra de monde ouvert : plus basse, plus proche (l'iso 3D reste dans Adventure3D).
	explorer.pitch = OW_PITCH
	explorer.distance = OW_DISTANCE
	explorer.cell_changed.connect(_on_cell_changed)
	_companion = Adv3DCompanion.create(terrain, explorer)
	if _companion != null:
		add_child(_companion)
		_companion.place_near_target()
	_build_ambient()


## Particules d'ambiance autour du joueur : lucioles (forêt), sable (désert), neige (montagne).
func _build_ambient() -> void:
	var biome: String = String(terrain["biome"])
	var p := CPUParticles3D.new()
	p.name = "Ambiance"
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(11.0, 4.0, 11.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var orb := SphereMesh.new()
	orb.radius = 0.5
	orb.height = 1.0
	orb.radial_segments = 6
	orb.rings = 3
	p.mesh = orb
	var fx: String = String(Adv3DWorld.palette(biome).get("fx", ""))
	if biome == "Montagne":
		fx = "snow"
	match fx:
		"snow":
			_amb(p, mat, 90, 7.0, Vector3(0.25, -1.0, 0.1), 0.0, 0.4, 0.08, 0.16, Color(1, 1, 1, 0.9), 0.0)
		"dust":
			_amb(p, mat, 40, 5.0, Vector3(1.2, 0.0, 0.3), 0.3, 0.9, 0.05, 0.11, Color(0.92, 0.80, 0.55, 0.7), 0.0)
		"sparkle":
			_amb(p, mat, 55, 5.0, Vector3(0, 0.12, 0), 0.05, 0.25, 0.04, 0.09, Color(0.70, 0.85, 1.0, 0.95), 2.4)
		"ember":
			_amb(p, mat, 70, 4.0, Vector3(0.3, 0.9, 0.1), 0.2, 0.8, 0.04, 0.09, Color(1.0, 0.55, 0.15, 0.95), 3.0)
		"sparks":
			_amb(p, mat, 45, 1.8, Vector3(0.2, -3.0, 0), 1.0, 2.2, 0.03, 0.06, Color(1.0, 0.78, 0.35, 1.0), 3.0)
		"motes":
			_amb(p, mat, 55, 7.0, Vector3(0, 0.03, 0), 0.05, 0.2, 0.05, 0.11, Color(0.75, 0.55, 1.0, 0.8), 1.8)
		"mist":
			_amb(p, mat, 26, 9.0, Vector3(0.18, 0.0, 0.08), 0.05, 0.2, 1.4, 2.8, Color(0.90, 0.97, 0.95, 0.13), 0.0)
			p.emission_box_extents = Vector3(13.0, 1.2, 13.0)
		"spray":
			_amb(p, mat, 45, 4.5, Vector3(0.8, 0.25, 0.4), 0.2, 0.6, 0.04, 0.09, Color(0.92, 0.98, 1.0, 0.75), 0.0)
		"wind":
			_amb(p, mat, 26, 1.6, Vector3(7.0, 0.0, 2.0), 3.0, 5.0, 1.0, 1.0, Color(1, 1, 1, 0.38), 0.0)
			var streak := BoxMesh.new()
			streak.size = Vector3(0.025, 1.4, 0.025)
			p.mesh = streak
			p.particle_flag_align_y = true
		_:
			_amb(p, mat, 40, 6.0, Vector3(0, 0.06, 0), 0.1, 0.4, 0.07, 0.14, Color(1.0, 0.95, 0.5, 0.85), 1.5)
			p.direction = Vector3.UP
			p.spread = 180.0
	p.amount = maxi(8, int(float(p.amount) * GfxQuality.density()))
	p.material_override = mat
	add_child(p)
	_ambient = p
	if biome == "Forêt":
		_build_falling_leaves()


## Forêt : quelques feuilles qui tombent en tournoyant (2e émetteur, léger).
func _build_falling_leaves() -> void:
	var lp := CPUParticles3D.new()
	lp.name = "FeuillesTombantes"
	lp.local_coords = false
	lp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lp.emission_box_extents = Vector3(10.0, 0.5, 10.0)
	lp.position = Vector3(0, 5.5, 0)
	lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.2)
	lp.mesh = quad
	var m := StandardMaterial3D.new()
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	lp.material_override = m
	lp.amount = maxi(8, int(26.0 * GfxQuality.density()))
	lp.preprocess = 7.0
	lp.lifetime = 7.0
	lp.direction = Vector3.DOWN
	lp.spread = 25.0
	lp.gravity = Vector3(0.35, -0.55, 0.15)
	lp.initial_velocity_min = 0.1
	lp.initial_velocity_max = 0.4
	lp.angle_min = 0.0
	lp.angle_max = 360.0
	lp.angular_velocity_min = -140.0
	lp.angular_velocity_max = 140.0
	lp.particle_flag_rotate_y = true
	lp.damping_min = 0.4
	lp.damping_max = 0.8
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.45, 0.72, 0.25), Color(0.85, 0.70, 0.22), Color(0.80, 0.42, 0.18)])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	lp.color_initial_ramp = g
	add_child(lp)
	_leaves = lp


func _amb(p: CPUParticles3D, mat: StandardMaterial3D, amount: int, life: float, grav: Vector3, v0: float, v1: float,
		s0: float, s1: float, col: Color, glow: float) -> void:
	p.amount = amount
	p.lifetime = life
	p.gravity = grav
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.spread = 180.0
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	mat.albedo_color = col
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b)
		mat.emission_energy_multiplier = glow


## Reprend la position 3D sauvegardée si elle correspond encore à la case du héros.
func _start_position() -> Vector3:
	var hp: Vector2i = manager.hero_pos()
	var saved: Array = manager.state.get("pos3d", [])
	if saved.size() == 2 and String(manager.state.get("pos3d_zone", "")) == zone_id:
		var p := Vector3(float(saved[0]), 0.0, float(saved[1]))
		if Adv3DWorld.world_to_cell(p) == hp and Adv3DWorld.point_walkable(terrain, p):
			return p
	if not AdventureTerrain.walkable(zone_id, hp):
		hp = terrain["start"]
	return Adv3DWorld.cell_center(hp)


# ═══════════════════════════════════════════════════════════════════════
#  Marqueurs : lieux et portes
# ═══════════════════════════════════════════════════════════════════════

## Vue Iso (AdventureIso) : obstacles en cases pleines et objets solides du décor.
func _iso_view() -> bool:
	return false


func _spawn_static_markers() -> void:
	var pois: Dictionary = ProgressionManager.pois_of(zone_id)
	var solids: Array = []
	for key: String in pois.keys():
		_make_poi_node(key, pois[key])
		if String(pois[key].get("kind", "")) in ["combat", "camp", "reveal", "puzzle", "chest"]:
			var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key)) + Vector3(0, 0, -1.35)
			solids.append(Vector3(ctr.x, ctr.z, 0.75))
	terrain["solids"] = solids
	if not _iso_view():
		terrain["solid_cells"] = false
		terrain["decor_solids"] = []
	for c: Vector2i in manager.gates().keys():
		var g: Dictionary = manager.gate_at(c)
		var node: Node3D = _make_gate_node(c, g)
		node.position = Adv3DWorld.cell_center(c)
		world_root.add_child(node)
		_gate_nodes[c] = node
	if zone_id == "foret_sylve":
		_chimes = Chimes.new()
		world_root.add_child(_chimes)
		_chimes.setup()


## Passe 02 (09) : brouillard de découverte — un lieu est visible seulement s'il a été découvert.
## Jamais masqués : les sentiers vers une autre Nation (exit) et les donjons déjà ouverts
## (la découverte ne bloque jamais l'accès à un donjon ouvert).
func _poi_visible(key: String, poi: Dictionary) -> bool:
	if String(poi.get("kind", "")) == "exit":
		return true
	if Dungeons.is_dungeon(poi) and manager.dungeon_lock(poi).is_empty():
		return true
	return ProgressionManager.adventure_poi_seen(manager.state, zone_id, key)


## Réapplique la visibilité de tous les marqueurs posés (après un déplacement : un lieu
## peut sortir du brouillard au passage du héros).
func _refresh_poi_visibility() -> void:
	for key: String in _poi_nodes.keys():
		var n: Node3D = _poi_nodes.get(key) as Node3D
		if n == null or not is_instance_valid(n):
			continue
		n.visible = _poi_visible(key, manager.poi_at(AdventureTerrain.parse(key)))


## Porte vers une autre Nation (redéfinie par la vue Iso : portail dessiné).
func _make_gate_node(_c: Vector2i, g: Dictionary) -> Node3D:
	return Adv3DActors.make_gate(String(g.get("dir", "E")), String(g.get("name", "?")), bool(g.get("open", false)))


func _make_poi_node(key: String, poi: Dictionary) -> void:
	if _poi_nodes.has(key) and is_instance_valid(_poi_nodes[key]):
		(_poi_nodes[key] as Node3D).queue_free()
	var cell: Vector2i = AdventureTerrain.parse(key)
	var done: bool = ProgressionManager.adventure_location_completed(manager.state, zone_id, key)
	var mk_kind: String = "dungeon" if Dungeons.is_dungeon(poi) else String(poi.get("kind", ""))
	var sub: String = ""
	var locked: bool = false
	if mk_kind == "dungeon":
		var info: Dictionary = _dungeon_info(poi)
		sub = String(info["short"])
		locked = bool(info["locked"])
	var node: Node3D = Adv3DActors.make_poi_marker(mk_kind, String(poi.get("name", "Lieu")), done and mk_kind != "dungeon", sub, locked)
	node.position = Adv3DWorld.cell_center(cell)
	node.visible = _poi_visible(key, poi)      # Passe 02 (09) : masqué tant que le lieu n'est pas découvert
	world_root.add_child(node)
	_poi_nodes[key] = node


# ═══════════════════════════════════════════════════════════════════════
#  Groupes de monstres
# ═══════════════════════════════════════════════════════════════════════

func _sync_mobs(snap: bool) -> void:
	var alive: Dictionary = {}
	for g: Dictionary in manager.mobs():
		var id: int = int(g.get("id", -1))
		alive[id] = true
		if not _mob_nodes.has(id):
			var node: Node3D = Adv3DActors.make_mob_group(g, AdventureMobs.label(g, manager.zone_biome()).split("·")[-1].strip_edges(), manager.zone_biome())
			node.position = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
			world_root.add_child(node)
			_mob_nodes[id] = node
		elif snap:
			(_mob_nodes[id] as Node3D).position = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
	for id2: int in _mob_nodes.keys():
		if not alive.has(id2):
			if is_instance_valid(_mob_nodes[id2]):
				(_mob_nodes[id2] as Node3D).queue_free()
			_mob_nodes.erase(id2)


func _tween_mob_step(tw: Tween, node: Node3D, to: Vector3) -> void:
	Adv3DActors.step_group(node, to, MOB_STEP_TIME)
	tw.tween_property(node, "position", to, MOB_STEP_TIME)


## Nouvelle case atteinte en marchant : pas, brouillard, trouvaille, événement, errance des monstres.
func _on_cell_changed(cell: Vector2i) -> void:
	if not AdventureTerrain.walkable(zone_id, cell) and not (manager.gates() as Dictionary).has(cell):
		return
	ProgressionManager.adventure_move(manager.state, cell)
	_refresh_poi_visibility()      # Passe 02 (09) : un lieu proche sort du brouillard au passage
	_dirty = true
	var got: Dictionary = manager.collect_find(cell)
	if not got.is_empty():
		_show_toast("✦ " + String(got.get("text", "Trouvaille")))
	var ev: Dictionary = manager.roll_event(_rng)
	if not ev.is_empty():
		_show_event(ev)
	if zone_id == "foret_sylve" and got.is_empty() and ev.is_empty() and not terrain.get("bridge_clear", {}).has(cell) and manager.poi_at(cell).is_empty():
		var id := Routes.advance(manager.state, cell, _route_night(), _route_rng, terrain.get("villages", []))
		if not id.is_empty():
			manager.persist()
	if manager != null and not manager.refresh_quests().is_empty():
		_show_info("📜  Quête accomplie", "Retournez voir qui vous l'a confiée.", U.C_GOLD, 4.0)
		_refresh_npc_marks()
	elif not got.is_empty():
		_refresh_quest_tracker()
	var frozen_id: int = -1
	for id: int in _declined_mobs.keys():
		frozen_id = id
	var moved: Array = manager.wander_mobs(frozen_id)
	for m: Dictionary in moved:
		var node: Node3D = _mob_nodes.get(int(m["id"]))
		if node == null or not is_instance_valid(node):
			continue
		var to: Vector3 = Adv3DWorld.cell_center(m["to"])
		var old: Variant = _mob_tweens.get(int(m["id"]))
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		var tw: Tween = create_tween()
		_tween_mob_step(tw, node, to)
		_mob_tweens[int(m["id"])] = tw
	if not manager.ensure_mobs().is_empty():
		_sync_mobs(false)
	if zone_id == "foret_sylve" and manager != null and AdventureTerrain.walkable(zone_id, cell):
		var clue := Secrets.visit(manager.save, manager.state, cell, _route_night())
		if not clue.is_empty():
			manager.persist()
			_refresh_info()
			_show_toast(clue)


# ═══════════════════════════════════════════════════════════════════════
#  Boucle : contacts (combat auto, donjon auto, portes auto), sauvegarde
# ═══════════════════════════════════════════════════════════════════════

func _animate_world(delta: float) -> void:
	_anim_t += delta
	if _clouds != null:
		var lo: float = _clouds.get_meta("min_x")
		var hi: float = _clouds.get_meta("max_x")
		for c: Node3D in _clouds.get_children():
			c.position.x += float(c.get_meta("speed")) * delta
			if c.position.x > hi:
				c.position.x = lo
	if _islets != null:
		for isl: Node3D in _islets.get_children():
			isl.position.y = float(isl.get_meta("base_y")) + sin(_anim_t * 0.4 + float(isl.get_meta("phase"))) * 0.8
			isl.rotation.y += delta * 0.02
	if _ambient != null and explorer != null:
		_ambient.global_position = explorer.global_position + Vector3(0, 3.0, 0)
		if _leaves != null:
			_leaves.global_position = explorer.global_position + Vector3(0, 5.5, 0)
	for k: String in _poi_nodes.keys():
		var pn: Node3D = _poi_nodes[k]
		if not is_instance_valid(pn):
			continue
		var gem: Node3D = pn.get_node_or_null("Gem")
		if gem != null:
			gem.rotation.y = _anim_t * 1.6
			gem.scale = Vector3.ONE * (1.0 + sin(_anim_t * 3.0) * 0.08)
		var pulse: Node3D = pn.get_node_or_null("Pulse")
		if pulse != null:
			var f: float = fmod(_anim_t * 0.7, 1.0)
			pulse.scale = Vector3.ONE * (0.6 + f * 0.9)
	var economy := GfxQuality.low()
	for id: int in _mob_nodes.keys():
		var mn: Node3D = _mob_nodes[id]
		if not is_instance_valid(mn):
			continue
		for ch: Node in mn.get_children():
			if ch.has_meta("phase"):
				var ph: float = float(ch.get_meta("phase"))
				if ch.has_meta("fauna"):
					var rig := ch.get_meta("fauna") as SylveRig
					var near := explorer != null and explorer.position.distance_squared_to(mn.position) < 676.0
					rig.advance(delta, ph + id * 0.163, near, economy)
					if rig.walking():
						continue
				elif Adv3DMobMeshes.floats(manager.zone_biome()):
					(ch as Node3D).position.y = 0.06 + sin(_anim_t * 1.8 + ph) * 0.08
				else:
					(ch as Node3D).position.y = absf(sin(_anim_t * 3.0 + ph)) * 0.08
				if explorer != null:
					var wp: Vector3 = mn.position + (ch as Node3D).position
					var to: Vector3 = explorer.position - wp
					if to.x * to.x + to.z * to.z < 81.0:
						(ch as Node3D).rotation.y = lerp_angle((ch as Node3D).rotation.y, atan2(to.x, to.z), clampf(delta * 4.0, 0.0, 1.0))


func _process(delta: float) -> void:
	_animate_world(delta)
	if explorer == null or _left:
		return
	if is_instance_valid(_hamlets):
		_hamlets.advance(delta, explorer.position, GfxQuality.low())
	if is_instance_valid(_chimes):
		_chimes.advance(delta, explorer.position, GfxQuality.low(), manager.state)
	_since_persist += delta
	if _dirty and _since_persist >= PERSIST_EVERY:
		_persist()
	_update_guide()
	if _modal_root != null or _overlay != null:
		explorer.stick_input = Vector2.ZERO
		return
	explorer.stick_input = _stick.value if _stick != null else Vector2.ZERO
	if _cam_stick != null and _cam_stick.value.length() > 0.12:
		var cv: Vector2 = _cam_stick.value
		explorer.rotate_camera(-cv.x * 2.4 * delta, -cv.y * 1.3 * delta)
	if _minimap != null and _minimap.visible:
		_minimap.set_player(Vector2(explorer.position.x, explorer.position.z) / Adv3DWorld.CELL, explorer.yaw)
		_map_tick += delta
		if _map_tick >= 0.4:
			_map_tick = 0.0
			_refresh_minimap_markers()
	var pos: Vector3 = explorer.position
	var pos2 := Vector2(pos.x, pos.z)
	# Les contacts « oubliés » redeviennent actifs quand on s'éloigne.
	for id: int in _declined_mobs.keys():
		var n: Node3D = _mob_nodes.get(id)
		if n == null or not is_instance_valid(n) or Vector2(n.position.x, n.position.z).distance_to(pos2) > MOB_TOUCH_DIST + 2.5:
			_declined_mobs.erase(id)
	for key: String in _declined_pois.keys():
		var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
		if Vector2(ctr.x, ctr.z).distance_to(pos2) > POI_TOUCH_DIST + 2.5:
			_declined_pois.erase(key)
	# Rencontre d'un monstre : pop-up « combattre ou non » (comme la version initiale).
	for g: Dictionary in manager.mobs():
		var id2: int = int(g.get("id", -1))
		var node: Node3D = _mob_nodes.get(id2)
		if node == null or _declined_mobs.has(id2):
			continue
		if Vector2(node.position.x, node.position.z).distance_to(pos2) <= MOB_TOUCH_DIST:
			_ask_mob_combat(g)
			return
	# Entrée d'un donjon : les salles se lancent directement.
	for key: String in ProgressionManager.pois_of(zone_id).keys():
		if _declined_pois.has(key):
			continue
		var poi: Dictionary = ProgressionManager.pois_of(zone_id)[key]
		if not Dungeons.is_dungeon(poi):
			continue
		var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
		if Vector2(ctr.x, ctr.z).distance_to(pos2) <= POI_TOUCH_DIST:
			if _modal_root != null:
				return
			_declined_pois[key] = true
			_ask_dungeon(key, poi)
			return
	# Portes : franchissement automatique si la route est ouverte.
	var gcell: Vector2i = Vector2i(-99, -99)
	for c: Vector2i in _gate_nodes.keys():
		var ctr: Vector3 = Adv3DWorld.cell_center(c)
		if Vector2(ctr.x, ctr.z).distance_to(pos2) <= GATE_TOUCH_DIST:
			gcell = c
			break
	if gcell == Vector2i(-99, -99):
		_declined_gate = Vector2i(-99, -99)
	elif gcell != _declined_gate:
		_declined_gate = gcell
		_try_gate(gcell)
		return
	# Lieux non-donjon : bouton d'action contextuel.
	_update_action_button(pos2)


# ═══════════════════════════════════════════════════════════════════════
#  Actions : combat monstre, donjon, lieux, portes
# ═══════════════════════════════════════════════════════════════════════

## V81 : rencontre avec un groupe errant → pop-up demandant si l'on veut battre ou non
## (« PLUS TARD » laisse passer le groupe jusqu'à ce qu'on s'éloigne).
func _ask_mob_combat(g: Dictionary) -> void:
	if _modal_root != null:
		return
	_emote("surpris")
	var id2: int = int(g.get("id", -1))
	var title: String = AdventureMobs.label(g, manager.zone_biome())
	var box: VBoxContainer = _modal("⚔  " + title, Color(0.90, 0.28, 0.22))
	var t: Label = U.lbl("Combat au tour par tour (mode Tactique), ennemis niveau %d, décor %s.\nVictoire : XP, objets, or et ressources pour toute l'équipe.\n\nVoulez-vous engager le combat ?" % [
		int(g.get("level", 1)), ProgressionManager.biome_label(manager.zone_biome())], 22, U.C_TXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var go: Button = _btn("⚔  COMBATTRE", Color(0.90, 0.28, 0.22), 24, Vector2(300, 84))
	go.pressed.connect(func() -> void:
		_close_modal()
		_start_mob_combat(g))
	row.add_child(go)
	var flee: Button = _btn("PLUS TARD", U.C_BORDER, 22, Vector2(220, 84))
	flee.pressed.connect(func() -> void:
		_declined_mobs[id2] = true
		_close_modal())
	row.add_child(flee)


## Le combat est accepté : combat Tactique (TeamSelection → Main), retour ici après.
func _start_mob_combat(g: Dictionary) -> void:
	_emote("surpris")
	_show_toast("⚔ %s" % AdventureMobs.label(g, manager.zone_biome()))
	_save_position()
	manager.start_mob_combat(g)
	GameManager.fight_biome = manager.zone_biome()
	_leave_to("res://scenes/TeamSelection.tscn")


## V452 : état d'un donjon → {short (2e ligne du marqueur), long (fenêtre), locked, lock (donjon à finir d'abord)}.
func _dungeon_info(poi: Dictionary) -> Dictionary:
	var g: String = String(poi.get("guardian", ""))
	var adv: Dictionary = manager.state
	var lock: Dictionary = manager.dungeon_lock(poi)
	var room: int = Dungeons.current_room(adv, g)
	var clears: int = Dungeons.clears(adv, g)
	var short: String
	var long_txt: String
	if not lock.is_empty():
		short = "🔒 Verrouillé"
		long_txt = "🔒 Verrouillé : terminez d'abord « %s »." % String(lock.get("name", "le donjon précédent"))
	elif Dungeons.in_progress(adv, g):
		short = "Salle %d/%d" % [room, Dungeons.ROOMS]
		long_txt = "Expédition en cours : salle %d/%d (%s)." % [room, Dungeons.ROOMS, Dungeons.room_name(room)]
	elif clears > 0:
		short = "✓ Terminé ×%d" % clears
		long_txt = "Donjon terminé %d fois : vous pouvez le refaire." % clears
	else:
		short = "Nouveau · %d salles" % Dungeons.ROOMS
		long_txt = "Donjon à explorer : %d salles, le Gardien vous attend à la dernière." % Dungeons.ROOMS
	return {"short": short, "long": long_txt, "locked": not lock.is_empty(), "lock": lock, "room": room, "guardian": g}


## V452 : au contact d'un donjon, une fenêtre propose d'entrer ou non (avant, le combat se lançait d'office
## et seul « Mes Parties » permettait de revenir).
func _ask_dungeon(key: String, poi: Dictionary) -> void:
	var info: Dictionary = _dungeon_info(poi)
	var g: String = String(info["guardian"])
	var title: String = "🏰  " + String(poi.get("name", "Donjon"))
	if bool(info["locked"]):
		_emote("surpris")
		var bl: VBoxContainer = _modal(title, Color(0.62, 0.64, 0.72))
		var tl: Label = U.lbl(String(info["long"]) + "\n\nLes donjons d'une Nation s'ouvrent dans l'ordre, du plus facile au plus difficile.", 22, U.C_TXT)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.add_child(tl)
		var ok: Button = _btn("COMPRIS", U.C_BORDER, 22, Vector2(260, 84))
		ok.pressed.connect(_close_modal)
		bl.add_child(ok)
		return
	var room: int = int(info["room"])
	var box: VBoxContainer = _modal(title, Color(0.90, 0.60, 0.20))
	var t: Label = U.lbl("%s\n\nProchaine salle : %s — ennemis niveau %d.\nCombat au tour par tour (mode Tactique). Une victoire fait avancer l'expédition ; une défaite la conserve.\n\nEntrer dans le donjon ?" % [
		String(info["long"]), Dungeons.room_name(room), Dungeons.room_level(g, room)], 22, U.C_TXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var go: Button = _btn("🏰  ENTRER", Color(0.90, 0.60, 0.20), 24, Vector2(260, 84))
	go.pressed.connect(func() -> void:
		_close_modal()
		_enter_dungeon(key, poi))
	row.add_child(go)
	if Dungeons.in_progress(manager.state, g):
		var rs: Button = _btn("↺ RECOMMENCER", Color(0.60, 0.50, 0.40), 20, Vector2(250, 84))
		rs.pressed.connect(func() -> void:
			Dungeons.restart(manager.state, g)
			_make_poi_node(key, poi)
			_dirty = true
			_persist()
			_close_modal()
			_show_toast("↺ %s : expédition recommencée" % String(poi.get("name", "Donjon"))))
		row.add_child(rs)
	var later: Button = _btn("PLUS TARD", U.C_BORDER, 22, Vector2(220, 84))
	later.pressed.connect(_close_modal)
	row.add_child(later)


## Entrée dans un donjon de Nation → salles du donjon en combat Tactique (4 salles, Gardien final).
func _enter_dungeon(key: String, poi: Dictionary) -> void:
	var biome: String = String(poi.get("guardian", ""))
	var cell: Vector2i = AdventureTerrain.parse(key)
	manager.state["hero_pos"] = [cell.x, cell.y]
	manager.interact()
	Dungeons.begin(manager.state, biome)
	_emote("colere")
	_save_position()
	GameManager.fight_biome = manager.zone_biome()
	_show_toast("🏰 %s — salle %d/%d" % [String(poi.get("name", "Donjon")), Dungeons.current_room(manager.state, biome), Dungeons.ROOMS])
	_leave_to("res://scenes/TeamSelection.tscn")


## Gligli réagit (bulle d'émotion) s'il est présent.
func _emote(kind: String) -> void:
	if _companion != null and is_instance_valid(_companion):
		_companion.emote(kind)


func _try_gate(c: Vector2i) -> void:
	var g: Dictionary = manager.gate_at(c)
	if g.is_empty():
		return
	if not bool(g.get("open", false)):
		var reason: String = String(g.get("reason", "Route gardée."))
		var cut: int = reason.find(":")
		if cut > 0:
			reason = reason.substr(cut + 1).strip_edges()
			reason = reason.substr(0, 1).to_upper() + reason.substr(1)
		_show_info("🔒 Route vers %s fermée" % String(g.get("name", "?")), reason, Color(0.92, 0.42, 0.34), 4.5)
		return
	_show_toast("➜ %s · niveau %d" % [String(g.get("name", "?")), int(g.get("level", 1))])
	manager.state["hero_pos"] = [c.x, c.y]
	if manager.cross_gate(c):
		manager.state.erase("pos3d")
		manager.state.erase("pos3d_zone")
		# sans cela, la sauvegarde réécrivait la position sur la carte quittée par-dessus l'arrivée : le héros
		# réapparaissait aux mêmes coordonnées sur la nouvelle carte (devant la porte suivante)
		explorer = null
		_persist()
		get_tree().reload_current_scene()
	else:
		_show_toast("Le passage est impossible pour le moment.")


func _route_night() -> bool:
	return _iso_view() and bool(load("res://scripts/adventure_iso/AdvIsoWorld.gd").is_night())


func _open_route(id: String) -> void:
	if Routes.current(manager.state, _route_night()) != id or id.is_empty():
		return
	if explorer.has_method("stop"):
		explorer.call("stop")
	var offer: Array = Routes.CARDS[id]
	var panel := _modal(offer[0], U.C_GOLD)
	var desc := U.lbl(offer[1], 22, U.C_TXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 590
	panel.add_child(desc)
	var yes := _btn(offer[2], Color(0.25, 0.62, 0.43), 22, Vector2(560, 72))
	yes.disabled = not Routes.affordable(manager.save, id)
	panel.add_child(yes)
	var no := _btn("Continuer ma route", U.C_BORDER, 22, Vector2(560, 72))
	panel.add_child(no)
	var choose := func(accept: bool) -> void:
		if _modal_root == null or not _modal_root.is_ancestor_of(yes):
			return
		var outcome := Routes.resolve(manager.save, manager.state, id, accept, _route_night(), ProgressionManager)
		_close_modal()
		_persist()
		_refresh_info()
		_show_toast(outcome)
	yes.pressed.connect(choose.bind(true))
	no.pressed.connect(choose.bind(false))


func _open_chimes() -> void:
	var pos := Vector2(explorer.position.x, explorer.position.z)
	if _modal_root != null or not is_instance_valid(_chimes) or Chimes.offer(manager.state, pos) != _song_offer:
		return
	if Chimes.claim(ProgressionManager, manager.save, manager.state, pos):
		_persist()
		_refresh_info()
		_show_toast("Cache du geai · +4 bois")
		_update_action_button(pos)
		return
	if explorer.has_method("stop"):
		explorer.call("stop")
	_chimes.reset_tune()
	var panel := _modal("Le carillon du geai", U.C_GOLD)
	var ready_now := Chimes.ready_to_play(manager.state)
	var clue := "Retrouve les trois traces de la Sylve. " + Secrets.hint(manager.state)
	if ready_now:
		clue = "Le sanglier s’éveille. Les lucioles dansent. Une plume se pose sur l’eau. Joue leur histoire dans l’ordre."
	var desc := U.lbl(clue, 22, U.C_TXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 590
	panel.add_child(desc)
	if ready_now:
		var progress := U.lbl("0 / 3 notes", 21, U.C_GOLD)
		panel.add_child(progress)
		for i in Chimes.NOTES.size():
			var note := _btn(Chimes.NOTES[i], Color("276172"), 22, Vector2(560, 62))
			note.pressed.connect(_play_note.bind(i, progress))
			panel.add_child(note)
	var leave := _btn("Reprendre la route", U.C_BORDER, 22, Vector2(560, 62))
	leave.pressed.connect(_close_modal)
	panel.add_child(leave)


func _play_note(i: int, progress: Label) -> void:
	if _modal_root == null or not _modal_root.is_ancestor_of(progress):
		return
	var count := _chimes.strike(manager.state, i)
	if count == Chimes.TUNE.size():
		_persist()
		_close_modal()
		_show_toast("Suis le geai et ses plumes bleues jusqu’à la cache.")
	elif count > 0:
		progress.text = "%d / 3 · %s" % [count, Chimes.NOTES[i]]
	else:
		progress.text = "Fausse note · Reprends au début."


func _update_action_button(pos2: Vector2) -> void:
	_song_offer = ""
	_route_offer = ""
	var near_key: String = ""
	var pois: Dictionary = ProgressionManager.pois_of(zone_id)
	for key: String in pois.keys():
		var poi: Dictionary = pois[key]
		if Dungeons.is_dungeon(poi):
			continue                      # les donjons se déclenchent au contact, sans bouton
		var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
		if Vector2(ctr.x, ctr.z).distance_to(pos2) <= POI_TOUCH_DIST:
			near_key = key
			break
	if near_key == "":
		_act_btn.visible = false
		_act_poi_key = ""
		if zone_id == "foret_sylve":
			_song_offer = Chimes.offer(manager.state, pos2)
			if not _song_offer.is_empty():
				_act_btn.visible = true
				_act_btn.disabled = false
				_act_btn.text = _song_offer
				return
			_route_offer = Routes.current(manager.state, _route_night())
			if not _route_offer.is_empty():
				_act_btn.visible = true
				_act_btn.disabled = false
				_act_btn.text = Routes.CARDS[_route_offer][0]
		return
	_act_poi_key = near_key
	var poi: Dictionary = pois[near_key]
	var done: bool = ProgressionManager.adventure_location_completed(manager.state, zone_id, near_key)
	var kind: String = String(poi.get("kind", ""))
	_act_btn.visible = true
	_act_btn.text = "%s  %s" % [_kind_icon(kind), String(poi.get("name", "Lieu"))] if (not done or kind == "camp") else "✓  %s" % String(poi.get("name", "Lieu"))
	_act_btn.disabled = done and kind != "camp"


func _kind_icon(kind: String) -> String:
	match kind:
		"combat":
			return "⚔"
		"chest":
			return "🎁"
		"camp":
			return "⛺"
		"reveal":
			return "🔭"
		"exit":
			return "➜"
		_:
			return "✦"


func _on_action_pressed() -> void:
	if not _song_offer.is_empty():
		_open_chimes()
		return
	if not _route_offer.is_empty() and _modal_root == null:
		_open_route(_route_offer)
		return
	if _act_poi_key == "" or _modal_root != null:
		return
	var key: String = _act_poi_key
	var poi: Dictionary = ProgressionManager.pois_of(zone_id).get(key, {})
	if poi.is_empty():
		return
	var kind: String = String(poi.get("kind", ""))
	var cell: Vector2i = AdventureTerrain.parse(key)
	manager.state["hero_pos"] = [cell.x, cell.y]
	match kind:
		"combat":
			_confirm_poi_combat(key, poi)
		"chest":
			var res: Dictionary = manager.interact()
			var names: Array[String] = []
			for l: Dictionary in res.get("loots", []):
				names.append(String(l.get("name", "objet")))
			_after_poi(key, poi, "Coffre ouvert !" + (" Butin : " + ", ".join(names) if not names.is_empty() else ""))
		"camp":
			var wait: int = manager.camp_rest_wait(key)
			if wait > 0:
				_show_toast("Le camp se repose encore : revenez dans %d pas." % wait)
				return
			var res2: Dictionary = manager.interact()
			_after_poi(key, poi, "Repos au camp : +%d XP d'exploration." % int(res2.get("xp", 0)))
		"reveal":
			var res3: Dictionary = manager.interact()
			var cities: Array = res3.get("names", [])
			_after_poi(key, poi, "Belvédère : %s" % (", ".join(cities) if not cities.is_empty() else "rien de nouveau"))
			if not cities.is_empty():
				Gultur.say(self, "adv_belvedere", Gultur.ADV_BELVEDERE, null)
		"exit":
			var revealed: Array = manager.take_exit(key)
			_after_poi(key, poi, "Sentier découvert !" if not revealed.is_empty() else "Le sentier est déjà connu.")
		"puzzle":
			var cmd: Dictionary = manager.interact()
			if cmd.get("action") != "puzzle":
				return
			var box := _modal("✦  " + String(poi.get("name", "Énigme")), Color(0.75, 0.65, 1.0))
			var game := preload("res://scripts/AdventurePuzzle.gd").new()
			box.add_child(game)
			explorer.frozen = true
			_modal_root.set_meta("puzzle", true)
			game.canceled.connect(_close_modal)
			game.solved.connect(_puzzle_solved.bind(key, poi), CONNECT_ONE_SHOT)
			game.setup(manager, cmd)


func _puzzle_solved(rewards: Dictionary, key: String, poi: Dictionary) -> void:
	_close_modal()
	var lines := PackedStringArray(["Énigme résolue !  +%d XP" % int(rewards.get("xp", 0))])
	var resources: Dictionary = rewards.get("resources", {})
	for res: String in resources:
		lines.append("+%d %s" % [int(resources[res]), res])
	_after_poi(key, poi, "  ·  ".join(lines))


func _refresh_npc_marks() -> void:
	_refresh_quest_tracker()


func _confirm_poi_combat(key: String, poi: Dictionary) -> void:
	var lvl: int = manager.challenge_level(poi)
	var box: VBoxContainer = _modal("⚔  " + String(poi.get("name", "Combat")), Color(0.90, 0.28, 0.22))
	var hint := SylveEncounter.clue(zone_id + "," + key, poi)
	var t: Label = U.lbl("%s\n\nCombat Tactique, ennemis niveau %d, décor %s." % [hint if hint != "" else String(poi.get("desc", "")), lvl, ProgressionManager.biome_label(manager.zone_biome())], 22, U.C_TXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var go: Button = _btn("⚔  COMBATTRE", Color(0.90, 0.28, 0.22), 24, Vector2(300, 84))
	go.pressed.connect(func() -> void:
		_close_modal()
		var cell := AdventureTerrain.parse(key)
		manager.state["hero_pos"] = [cell.x, cell.y]
		if manager.interact().get("action") != "combat":
			return
		manager.state["pending_level"] = lvl
		if hint != "":
			manager.state.erase("pending_count")
			manager.state.erase("pending_boss")
		_save_position()
		GameManager.fight_biome = manager.zone_biome()
		_launch_poi_battle(cell, hint != ""))
	row.add_child(go)
	var later: Button = _btn("PLUS TARD", U.C_BORDER, 22, Vector2(220, 84))
	later.pressed.connect(_close_modal)
	row.add_child(later)


func _launch_poi_battle(_cell: Vector2i, _pilot: bool) -> void:
	_leave_to("res://scenes/TeamSelection.tscn")


func _after_poi(key: String, poi: Dictionary, message: String) -> void:
	_make_poi_node(key, poi)
	manager.refresh_quests()
	_refresh_info()
	_refresh_minimap_markers()
	_refresh_npc_marks()
	_dirty = true
	_persist()
	_show_toast(message)
	_emote("heureux")
	# Un lieu peut faire gagner le niveau joueur qui débloque les quêtes principales.
	_check_main_quest_invitation.call_deferred()


## Événement de route (cueillette, cachette, sage voyageur).
func _show_event(ev: Dictionary) -> void:
	var parts: PackedStringArray = [String(ev.get("text", ""))]
	var res: Dictionary = ev.get("resources", {})
	for k: String in res.keys():
		parts.append("+%d %s" % [int(res[k]), k])
	if int(ev.get("gold", 0)) > 0:
		parts.append("+%d or" % int(ev["gold"]))
	if int(ev.get("xp", 0)) > 0:
		parts.append("+%d XP" % int(ev["xp"]))
	_show_info(String(ev.get("title", "Événement")), "\n".join(parts), Color(0.95, 0.85, 0.45), 4.5)


## Invitation aux quêtes principales, partagée avec Adventure3D par le module dédié.
## Les appels sont différés aux points d'entrée/sortie : jamais pendant un combat ou une modale.
func _check_main_quest_invitation() -> void:
	MainQuestInvitation.check(self)


## Contrat rempli / carte maîtrisée après un combat : annonce au retour.
func _show_pending_rewards() -> void:
	var r: Dictionary = manager.take_contract_reward()
	if not r.is_empty():
		var lines: PackedStringArray = ["+%d or · +%d XP" % [int(r.get("gold", 0)), int(r.get("xp", 0))]]
		for k: String in (r.get("resources", {}) as Dictionary).keys():
			lines.append("+%d %s" % [int(r["resources"][k]), k.replace("@", " R")])
		if r.has("item"):
			lines.append("[%s] %s" % [ItemRules.rarity_label(r["item"]), String(r["item"].get("name", "objet"))])
		_show_info("📜  " + String(r.get("title", "Contrat rempli !")), "\n".join(lines), U.C_GOLD, 6.0)
		return
	var m: Dictionary = manager.check_mastery()
	if not m.is_empty():
		var lines2: PackedStringArray = ["+%d or" % int(m.get("gold", 0))]
		for k: String in (m.get("resources", {}) as Dictionary).keys():
			lines2.append("+%d %s" % [int(m["resources"][k]), k.replace("@", " R")])
		if m.has("item"):
			lines2.append("[%s] %s" % [ItemRules.rarity_label(m["item"]), String(m["item"].get("name", "objet"))])
		_show_info("★  Carte maîtrisée !", "%s vous appartient.\n%s" % [manager.zone_name(), "\n".join(lines2)], U.C_GOLD, 6.0)


# ═══════════════════════════════════════════════════════════════════════
#  Sauvegarde / sorties de scène
# ═══════════════════════════════════════════════════════════════════════

func _save_position() -> void:
	if explorer == null:
		return
	manager.state["pos3d"] = [explorer.position.x, explorer.position.z]
	manager.state["pos3d_zone"] = zone_id
	var c: Vector2i = Adv3DWorld.world_to_cell(explorer.position)
	if AdventureTerrain.walkable(zone_id, c):
		manager.state["hero_pos"] = [c.x, c.y]


func _persist() -> void:
	_save_position()
	manager.persist()
	_dirty = false
	_since_persist = 0.0


func _leave_to(scene_path: String) -> void:
	_left = true
	_persist()
	PlayTimer.flush()
	get_tree().change_scene_to_file(scene_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_touches.clear()
		_btn_touch.clear()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if manager != null and explorer != null and not _left:
			_persist()


# ═══════════════════════════════════════════════════════════════════════
#  Interface (HUD, accès communs aux autres modes, fenêtres, messages)
# ═══════════════════════════════════════════════════════════════════════

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	if GameSettings.show_perf:          # V135 : compteur de fluidité (même réglage que la carte 2D)
		var perf := PerfCounter.new()
		perf.name = "PerfCounter"
		perf.position = Vector2(26, 122)
		root.add_child(perf)
	var look := Control.new()
	look.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look.mouse_filter = Control.MOUSE_FILTER_STOP
	look.gui_input.connect(_on_look_input)
	root.add_child(look)
	_stick = Adv3DStick.new()
	_stick.anchor_top = 0.38
	_stick.anchor_right = 0.40
	_stick.anchor_bottom = 1.0
	root.add_child(_stick)
	# Bandeau de zone + ligne commune aux modes (biome, niveau, difficulté, temps de jeu)
	_zone_label = U.lbl("", 26, U.C_GOLD, true)
	_zone_label.position = Vector2(26, 18)
	_zone_label.text = manager.zone_name()
	root.add_child(_zone_label)
	_info_label = U.lbl("", 19, Color(0.92, 0.94, 0.98))
	_info_label.position = Vector2(26, 54)
	root.add_child(_info_label)
	_resource_label = U.lbl("", 17, Color(0.72, 0.90, 0.78))
	_resource_label.position = Vector2(26, 82)
	_resource_label.custom_minimum_size = Vector2(500, 24)
	root.add_child(_resource_label)
	_refresh_info()
	# Bouton d'action contextuel (bas, entre les deux sticks)
	_act_btn = _btn("", Color(0.30, 0.55, 0.85), 27, Vector2(420, 100))
	_act_btn.anchor_left = 0.56
	_act_btn.anchor_right = 0.56
	_act_btn.anchor_top = 1.0
	_act_btn.anchor_bottom = 1.0
	_act_btn.offset_left = -210.0
	_act_btn.offset_right = 210.0
	_act_btn.offset_top = -150.0
	_act_btn.offset_bottom = -50.0
	_act_btn.visible = false
	_act_btn.pressed.connect(_on_action_pressed)
	root.add_child(_act_btn)
	# Mini-carte + bouton réduire/masquer
	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 8)
	map_box.anchor_left = 1.0
	map_box.anchor_right = 1.0
	map_box.offset_left = -500.0
	map_box.offset_right = -20.0
	map_box.offset_top = 24.0
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(map_box)
	_map_btn = _btn("", U.C_BORDER, 20, Vector2(84, 56))
	_map_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_map_icon = Adv3DChevrons.new()
	_map_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_btn.add_child(_map_icon)
	_map_btn.pressed.connect(_cycle_map_mode)
	var tools := HBoxContainer.new()
	tools.size_flags_horizontal = Control.SIZE_SHRINK_END
	tools.add_theme_constant_override("separation", 10)
	map_box.add_child(tools)
	tools.add_child(_map_btn)
	var menu := _btn("", U.C_BORDER, 22, Vector2(84, 64))
	menu.name = "AdventureMenu"
	menu.tooltip_text = "Menu d’aventure"
	menu.draw.connect(func() -> void:
		for y: int in [-10, 0, 10]:
			var mid := menu.size * 0.5 + Vector2(0, y)
			menu.draw_line(mid - Vector2(16, 0), mid + Vector2(16, 0), U.C_GOLD, 4.0, true))
	menu.pressed.connect(_open_adventure_menu)
	tools.add_child(menu)
	_minimap = Adv3DMinimap.new()
	_minimap.player_portrait = _explorer_portrait()
	_minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	map_box.add_child(_minimap)
	_minimap.tapped.connect(_open_full_map)
	_minimap_badge = U.lbl("", 20, Color(0.75, 0.95, 0.80), true)
	_minimap_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	_minimap_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_minimap_badge.add_theme_constant_override("outline_size", 6)
	map_box.add_child(_minimap_badge)
	_minimap.setup(terrain, Adv3DWorld.palette(String(terrain["biome"])))
	_guide_arrow = Polygon2D.new()
	_guide_arrow.name = "WaypointArrow"
	_guide_arrow.polygon = PackedVector2Array([Vector2(19, 0), Vector2(-13, 14), Vector2(-6, 0), Vector2(-13, -14)])
	_guide_arrow.color = Color("ffdb68")
	_guide_arrow.antialiased = true
	var rim := Line2D.new()
	rim.points = _guide_arrow.polygon
	rim.closed = true
	rim.default_color = Color("172337")
	rim.width = 3.0
	rim.antialiased = true
	_guide_arrow.add_child(rim)
	root.add_child(_guide_arrow)
	_read_pins()
	_minimap.set_mode(Adv3DMinimap.mode)
	_update_map_button()
	_refresh_minimap_markers()
	# Stick de caméra (quart bas-droit)
	_cam_stick = Adv3DStick.new()
	_cam_stick.rest_right = true
	_cam_stick.tint = Color(0.55, 0.78, 1.0)
	_cam_stick.caption = "Caméra"
	_cam_stick.anchor_left = 0.72
	_cam_stick.anchor_right = 1.0
	_cam_stick.anchor_top = 0.38
	_cam_stick.anchor_bottom = 1.0
	root.add_child(_cam_stick)
	root.move_child(map_box, -1)
	root.move_child(_act_btn, -1)
	_refresh_quest_tracker()
	# Panneau d'information (haut-centre)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -420.0
	_toast_panel.offset_right = 420.0
	_toast_panel.offset_top = 14.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	root.add_child(_toast_panel)
	var tbox := VBoxContainer.new()
	tbox.add_theme_constant_override("separation", 6)
	tbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(tbox)
	_toast_title = U.lbl("", 30, U.C_GOLD, true)
	_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_toast_title)
	_toast = U.lbl("", 25, Color(0.96, 0.95, 0.90), false)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.custom_minimum_size = Vector2(780, 0)
	tbox.add_child(_toast)


func _open_adventure_menu() -> void:
	if _modal_root != null or _overlay != null:
		return
	explorer.stick_input = Vector2.ZERO
	var shade := ColorRect.new()
	shade.name = "AdventureDrawer"
	shade.color = Color(0.02, 0.04, 0.08, 0.26)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_root = shade
	_hud.add_child(shade)
	var outside := Button.new()
	outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outside.flat = true
	outside.set_meta("backdrop", true)
	outside.focus_mode = Control.FOCUS_NONE
	outside.pressed.connect(_close_modal)
	shade.add_child(outside)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_right = -20
	panel.offset_left = -300
	panel.offset_top = 24
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", U.box(Color(0.07, 0.10, 0.17, 0.98), U.C_GOLD, 18, 2, 14))
	shade.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	panel.add_child(col)
	_menu_entry(col, "Fermer    ×", Callable())
	_menu_entry(col, "Héros", _open_heroes)
	_menu_entry(col, "Butins", _open_loot)
	_menu_entry(col, "Carte et repères", _open_full_map)
	_menu_entry(col, "Quêtes", _open_quest_log)
	_menu_entry(col, "←  Mes Parties", _leave_to.bind("res://scenes/SaveSlots.tscn"))


func _menu_entry(col: VBoxContainer, title: String, action: Callable) -> void:
	var button := _btn(title, U.C_BORDER, 22, Vector2(244, 68))
	button.pressed.connect(func() -> void:
		if _modal_root == null or not _modal_root.is_ancestor_of(button):
			return
		_close_modal()
		if action.is_valid():
			action.call())
	col.add_child(button)


## Encadré de suivi des quêtes (sous le bandeau de zone).
func _refresh_quest_tracker() -> void:
	if _zone_label == null:
		return
	if _quest_box == null or not is_instance_valid(_quest_box):
		_quest_box = VBoxContainer.new()
		_quest_box.name = "QuestTracker"
		_quest_box.position = Vector2(26, 200)
		_quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_box.add_theme_constant_override("separation", 2)
		_zone_label.get_parent().add_child(_quest_box)
	for c: Node in _quest_box.get_children():
		_quest_box.remove_child(c)
		c.queue_free()
	var list: Array = Quests.tracked(manager.state, zone_id, manager.zone_biome(), manager.quest_npcs())
	# V565 : l'en-tête ouvre le journal des quêtes (détails, PNJ sur la carte) — toujours visible
	var head: Button = U.btn("📜 Quêtes  ›", U.C_BORDER, 20, Vector2(0, 44))
	head.name = "QuestLogButton"
	head.add_theme_color_override("font_color", U.C_GOLD)
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.pressed.connect(_open_quest_log)
	_quest_box.add_child(head)
	# Code couleur : principales en rouge, secondaires en jaune (comme dans le journal).
	var mq: Dictionary = QuestsMain.current(manager.state, zone_id, manager.save)
	if not mq.is_empty():
		var ml: Label = U.lbl("✦ %s — %s" % [String(mq["titre"]), QuestsMain.progress_text(mq)], 20, Color(1.0, 0.40, 0.35))
		ml.name = "MainQuestTracker"
		ml.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		ml.add_theme_constant_override("outline_size", 5)
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_track_row(ml, "main")
	for q: Dictionary in list:
		var ready: bool = String(q["st"]) == "ready"
		var prog: String = "✓ à rendre à %s" % Quests._short(String(q["npc_name"])) if ready else "%d/%d" % [int(q["have"]), int(q["need"])]
		if String(q["kind"]) == Quests.MESSAGE and not ready:
			prog = "en cours"
		var l: Label = U.lbl("• %s — %s" % [String(q["title"]), prog], 19, Color(1.0, 0.85, 0.30) if ready else Color(0.85, 0.72, 0.28))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_track_row(l, String(q["npc"]))


func _track_row(label: Label, npc: String) -> void:
	label.text += "  ›"
	label.custom_minimum_size.y = 48
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_quest_box.add_child(label)
	var hit := Button.new()
	hit.name = "OpenQuest_" + npc
	hit.flat = true
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.pressed.connect(_open_quest_log.bind(zone_id + ":" + npc))
	label.add_child(hit)


## V565 : journal des quêtes = onglet « Quêtes » de la carte des nations.
func _open_quest_log(key: String = "") -> void:
	if _modal_root != null or _overlay != null:
		return
	_open_full_map()
	if _atlas != null and is_instance_valid(_atlas):
		_atlas.open_quests(key)


## Surchargé par la vue ISO, qui compte dans le mode Aventure.
func _playtime_mode() -> String:
	return "openworld"


## Ligne commune aux modes : biome, niveau de zone, difficulté de la partie, temps de jeu du mode.
func _refresh_info() -> void:
	if _info_label == null or manager == null:
		return
	var save: Dictionary = GameManager.active_save
	var diff: String = GameSettings.save_difficulty_label(save) if not save.is_empty() else GameSettings.difficulty_label()
	var t: int = ProgressionManager.playtime_mode(save, _playtime_mode()) if not save.is_empty() else 0
	_info_label.text = "%s · niv %d · ⚔ %s · ⏱ %s" % [
		ProgressionManager.biome_label(manager.zone_biome()),
		ProgressionManager.adventure_zone_level(zone_id),
		diff, ProgressionManager.format_playtime(t)]
	if _resource_label != null:
		var resources: Dictionary = save.get("resources", {})
		var names: Array = resources.keys()
		names.sort()
		var parts: PackedStringArray = []
		for i: int in range(mini(names.size(), 5)):
			var resource_name: String = String(names[i])
			parts.append("%s %d" % [resource_name, int(resources[resource_name])])
		_resource_label.text = "Ressources : " + ("  ·  ".join(parts) if not parts.is_empty() else "aucune récoltée")


func _on_playtime_updated(mode: String, _seconds: float) -> void:
	if mode == _playtime_mode():
		_refresh_info()


## Les fenêtres ouvertes depuis la carte (héros, butin) travaillent sur LE dictionnaire de sauvegarde du
## gestionnaire d'Aventure. Avant, on rechargeait une copie depuis le disque : les changements (build, voie,
## équipement) y étaient écrits, puis la prochaine sauvegarde de la carte réécrivait l'ancienne copie par-dessus
## et le combat reprenait la configuration d'avant.
func _share_save() -> void:
	if manager != null and not (manager.get("save") as Dictionary).is_empty():
		manager.call("persist")
		GameManager.active_save = manager.get("save")


## Accès aux héros (fiches, niveaux, caractéristiques) — même sauvegarde que tous les modes.
func _open_heroes() -> void:
	if _overlay != null or GameManager.active_slot < 0:
		return
	_share_save()
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	ui.layer = 20
	add_child(ui)
	_overlay = ui
	explorer.stick_input = Vector2.ZERO
	ui.closed.connect(func() -> void:
		_overlay = null
		ui.queue_free()
		_share_save()
		_refresh_info()
		_check_main_quest_invitation.call_deferred())
	ui.open(GameManager.active_save, GameManager.active_slot)


## Accès au butin (inventaire commun, loots des combats et coffres) — même sauvegarde.
func _open_loot() -> void:
	if _overlay != null or GameManager.active_slot < 0:
		return
	_share_save()
	var ui: CanvasLayer = (load("res://scripts/InventoryUI.gd") as GDScript).new()
	ui.layer = 20
	add_child(ui)
	_overlay = ui
	explorer.stick_input = Vector2.ZERO
	ui.closed.connect(func() -> void:
		_overlay = null
		ui.queue_free()
		_share_save()
		_refresh_info()
		_check_main_quest_invitation.call_deferred())
	ui.fusion_requested.connect(func() -> void:
		_overlay = null
		ui.queue_free()
		_check_main_quest_invitation.call_deferred())
	ui.open(GameManager.active_save, GameManager.active_slot)


# ═══════════════════════════════════════════════════════════════════════
#  Boutons : réactivité
# ═══════════════════════════════════════════════════════════════════════

func _btn(text: String, col: Color, size: int, min_size: Vector2) -> Button:
	var b: Button = U.btn(text, col, size, min_size)
	b.button_down.connect(func() -> void: _press_feedback(b, true))
	b.button_up.connect(func() -> void: _press_feedback(b, false))
	return b


func _press_feedback(b: Button, down: bool) -> void:
	if not is_instance_valid(b):
		return
	b.modulate = Color(0.78, 0.78, 0.78) if down else Color.WHITE
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2(0.96, 0.96) if down else Vector2.ONE
	if down and GameSettings.haptics_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(14)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _modal_root != null and _modal_root.name == "AdventureDrawer":
		_close_modal()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.pressed:
		var secondary: bool = not _touches.is_empty()
		_touches[t.index] = true
		if secondary:
			var b: Button = _button_at(t.position)
			if b != null:
				_btn_touch[t.index] = b
				b.button_down.emit()
				get_viewport().set_input_as_handled()
	else:
		_touches.erase(t.index)
		if _btn_touch.has(t.index):
			var tb: Button = _btn_touch[t.index]
			_btn_touch.erase(t.index)
			if is_instance_valid(tb):
				tb.button_up.emit()
				if not t.canceled and tb.is_visible_in_tree() and not tb.disabled \
						and tb.get_global_rect().grow(10.0).has_point(t.position):
					tb.pressed.emit()
			get_viewport().set_input_as_handled()


## Bouton visible sous le doigt (dans la fenêtre ouverte s'il y en a une, sinon dans le HUD).
func _button_at(p: Vector2) -> Button:
	var scope: Node = _modal_root if (_modal_root != null and is_instance_valid(_modal_root)) else _hud
	if scope == null:
		return null
	var found: Button = null
	var stack: Array[Node] = [scope]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button:
			var cand := n as Button
			if not cand.has_meta("backdrop") and cand.is_visible_in_tree() and not cand.disabled and cand.get_global_rect().grow(10.0).has_point(p):
				found = cand
		for c: Node in n.get_children():
			stack.append(c)
	return found


## Carte en plein écran (toucher la mini-carte ronde) — V81 : deux onglets,
## « Instance » (la nation courante, avec lieux / monstres / portails) et « Monde »
## (toutes les nations et leurs portails).
## V504 : fenêtre « Carte des nations » — onglets Monde, une Nation chacun, Progression.
func _open_full_map() -> void:
	if _modal_root != null or _overlay != null:
		return
	explorer.stick_input = Vector2.ZERO
	var atlas := Adv3DAtlas.new()
	atlas.name = "Atlas"
	_hud.add_child(atlas)
	atlas.closed.connect(_close_modal)
	atlas.pins_changed.connect(func() -> void:
		_read_pins()
		manager.persist())
	atlas.setup(GameManager.active_save, manager.state, zone_id,
		{"cell": Vector2(explorer.position.x, explorer.position.z) / Adv3DWorld.CELL, "yaw": explorer.yaw},
		_explorer_portrait())
	_atlas = atlas
	_modal_root = atlas


## Outils de capture et tests : passe à l'onglet suivant de la carte des nations.
func _toggle_full_map_tab() -> void:
	if _atlas != null and is_instance_valid(_atlas):
		_atlas.next_tab()


func _read_pins() -> void:
	var page: Dictionary = (manager.state.get("waypoints", {}) as Dictionary).get(zone_id, {})
	_minimap.pins = page.get("cells", [])
	var idx := int(page.get("index", -1))
	_minimap.selected_pin = idx
	_minimap.queue_redraw()
	_guide_target = Vector2i(-1, -1)
	if page.get("guide", false) and idx >= 0 and idx < _minimap.pins.size():
		_guide_target = AdventureTerrain.parse(_minimap.pins[idx])
	_guide_arrow.hide()


func _update_guide() -> void:
	if _guide_arrow == null:
		return
	if _guide_target.x < 0 or _modal_root != null or _overlay != null or explorer.frozen:
		_guide_arrow.hide()
		return
	var cam := explorer.camera
	var here := explorer.global_position
	var delta := (Vector2(_guide_target) + Vector2(0.5, 0.5)) * Adv3DWorld.CELL - Vector2(here.x, here.z)
	if delta.length() < Adv3DWorld.CELL * 0.75 or cam == null:
		_guide_arrow.hide()
		return
	# Projeter un petit pas devant le héros, jamais un point derrière la caméra.
	var origin := cam.unproject_position(here)
	var step := delta.normalized()
	var dir := (cam.unproject_position(here + Vector3(step.x, 0, step.y)) - origin).normalized()
	var bounds := get_viewport().get_visible_rect().grow(-44)
	_guide_arrow.position = (origin + dir * 102.0).clamp(bounds.position, bounds.end)
	_guide_arrow.rotation = dir.angle()
	_guide_arrow.show()


func _cycle_map_mode() -> void:
	_minimap.set_mode((Adv3DMinimap.mode + 1) % 3)
	_update_map_button()


func _update_map_button() -> void:
	if _map_btn == null:
		return
	_map_icon.expand = Adv3DMinimap.mode == Adv3DMinimap.MODE_HIDDEN
	_map_icon.count = 2 if Adv3DMinimap.mode == Adv3DMinimap.MODE_BIG else 1 if Adv3DMinimap.mode == Adv3DMinimap.MODE_SMALL else 2
	_map_icon.queue_redraw()


func _refresh_minimap_markers() -> void:
	if _minimap == null:
		return
	if _minimap_badge != null:
		var pg: Dictionary = ProgressionManager.adventure_zone_progress(manager.state, zone_id)
		_minimap_badge.text = "🧭 %d %% · %d/%d lieux" % [pg["pct"], pg["done"], pg["total"]]
	var pois: Array = []
	var defs: Dictionary = ProgressionManager.pois_of(zone_id)
	for key: String in defs.keys():
		var poi: Dictionary = defs[key]
		# Passe 02 (09) : la mini-carte suit l'état de découverte (lieux inconnus masqués).
		if not _poi_visible(key, poi):
			continue
		var is_d: bool = Dungeons.is_dungeon(poi)
		pois.append({"cell": AdventureTerrain.parse(key), "kind": String(poi.get("kind", "")), "dungeon": is_d,
			"locked": is_d and not manager.dungeon_lock(poi).is_empty(),
			"done": ProgressionManager.adventure_location_completed(manager.state, zone_id, key)})
	var gates: Array = []
	for c: Vector2i in manager.gates().keys():
		var gi: Dictionary = manager.gate_at(c)
		gates.append({"cell": c, "open": bool(gi.get("open", false)), "to": String(gi.get("to", "")),
			"name": String(gi.get("name", "")), "level": int(gi.get("level", 0)), "visited": bool(gi.get("visited", false))})
	# Île peinte (vue Iso) : pas de portes de bord ; ses sentiers vers une autre Nation s'affichent comme des accès.
	if BoardArt.is_painted(zone_id):
		var unlocked: Array = manager.state.get("zones_unlocked", [])
		for key2: String in defs.keys():
			var ex: Dictionary = defs[key2]
			var to: String = String(ex.get("to", ""))
			if String(ex.get("kind", "")) == "exit" and to != "":
				gates.append({"cell": AdventureTerrain.parse(key2), "open": bool(ex.get("back", false)) or unlocked.has(to), "to": to,
					"name": String((ProgressionManager.ADVENTURE_ZONES.get(to, {}) as Dictionary).get("name", to)),
					"level": int(ex.get("level", 0)), "visited": unlocked.has(to)})
	var mobs: Array = []
	for g: Dictionary in manager.mobs():
		mobs.append(AdventureMobs.pos_of(g))
	_minimap.set_markers(pois, gates, mobs)


func _on_look_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _drag_index == -1:
			_drag_index = t.index
		elif t.index == _drag_index and (not t.pressed or t.canceled):
			_drag_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _drag_index:
			explorer.rotate_camera(-d.relative.x * 0.006, -d.relative.y * 0.004)
	elif event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		if m.device != InputEvent.DEVICE_ID_EMULATION and (m.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
			explorer.rotate_camera(-m.relative.x * 0.006, -m.relative.y * 0.004)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			explorer.zoom_camera(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			explorer.zoom_camera(1.1)


func _show_toast(text: String) -> void:
	_show_info("", text, U.C_BORDER)


## Panneau d'information : titre facultatif, texte, couleur d'accent.
func _show_info(title: String, text: String, accent: Color, seconds: float = 3.6) -> void:
	if _toast == null or _toast_panel == null:
		return
	_toast_title.text = title
	_toast_title.visible = title != ""
	_toast_title.add_theme_color_override("font_color", accent.lightened(0.25))
	_toast.text = text
	_toast_panel.add_theme_stylebox_override("panel", U.box(Color(0.06, 0.08, 0.13, 0.9), accent, 16, 3, 18))
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.modulate.a = 1.0
	_toast_panel.scale = Vector2.ONE
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.7)


func _modal(title: String, accent: Color) -> VBoxContainer:
	_close_modal()
	explorer.stick_input = Vector2.ZERO
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(dim)
	_modal_root = dim
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", U.box(Color(0.07, 0.09, 0.15, 0.98), accent, 20, 3, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	box.add_child(U.lbl(title, 30, accent, true))
	return box


func _close_modal() -> void:
	if _modal_root != null and is_instance_valid(_modal_root):
		if _modal_root.has_meta("puzzle"):
			explorer.frozen = false
		_modal_root.queue_free()
	_modal_root = null
	_atlas = null
	# Une invitation différée par une autre fenêtre est revérifiée à sa fermeture.
	_check_main_quest_invitation.call_deferred()


## Visage du héros explorateur pour le repère « Vous » de la carte.
func _explorer_portrait() -> Texture2D:
	return Portraits.get_texture({"classe": manager.hero_class(), "team": "player", "entity_type": "Player"})
