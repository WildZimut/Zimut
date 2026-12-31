class_name Adv3DWorld
extends RefCounted
## Adv3DWorld.gd — Terrain 3D low-poly d'une carte d'Aventure (V60, refondu en V61).
##
## Génère, à partir du terrain DÉJÀ utilisé par la carte classique (AdventureTerrain : cases,
## obstacles, sentiers, portes, lieux), une île 3D flottante : même monde, vu au sol.
## Rien n'est importé : tout est construit en code (légèreté Android, style low-poly).
## Les meshes de décor viennent de Adv3DMeshes ; personnages et marqueurs de Adv3DActors.
##
## Repère : la case (cx, cy) de la grille occupe [cx·CELL, (cx+1)·CELL] sur X et
## [cy·CELL, (cy+1)·CELL] sur Z. L'axe Y est la hauteur.

const CELL := 3.0
## V132 : distance (m) jusqu'à laquelle le tapis d'herbe rase est dessiné.
const NEAR_GRASS_RANGE := 26.0
const SKIRT := 3.4                 # profondeur de la falaise sous l'île
const OBSTACLE_RADIUS := 0.95      # rayon bloquant d'un arbre / rocher (< demi-case : les cases restent reliées)
const HEIGHT_AMPLITUDE := 0.6
const SUN_SHADOW_OFFSET := Vector3(0.28, 0.0, 0.22)   # les ombres tombent du côté opposé au soleil

## Couleurs par biome / Nation (sRGB). Clés facultatives : fog_density (brouillard), fx (particules
## d'ambiance), grass (densité d'herbe), sea (océan sous l'île).
const PALETTES := {
	"Forêt": {
		# V143 : verts moins fluo et plus variés (du vert mousse au vert tendre), soleil doré, litière de
		# feuilles au pied des arbres.
		"ground": [Color(0.31, 0.52, 0.25), Color(0.44, 0.64, 0.30), Color(0.36, 0.57, 0.24)],
		"path": Color(0.72, 0.58, 0.40), "cliff_top": Color(0.50, 0.37, 0.25), "cliff_bot": Color(0.20, 0.15, 0.13),
		"sky_top": Color(0.24, 0.50, 0.84), "sky_hor": Color(0.74, 0.88, 0.96), "fog": Color(0.74, 0.86, 0.92),
		"sun": Color(1.0, 0.91, 0.72), "ambient": Color(0.62, 0.74, 0.92),
		"macro": Color(0.50, 0.70, 0.56), "ring": Color(0.34, 0.27, 0.15, 0.50), "tuft_mul": Color(0.90, 0.92, 0.82),
	},
	# V142 : neige franche (blanc à peine bleuté), sentiers de terre battue claire, soleil plus chaud pour
	# des ombres bleues nettes, herbe rare : on se rapproche d'un diorama de montagne enneigée.
	"Montagne": {
		"ground": [Color(0.76, 0.83, 0.91), Color(0.87, 0.92, 0.97), Color(0.95, 0.97, 1.0)],
		"path": Color(0.63, 0.55, 0.47), "cliff_top": Color(0.52, 0.52, 0.57), "cliff_bot": Color(0.20, 0.20, 0.26),
		"sky_top": Color(0.28, 0.52, 0.86), "sky_hor": Color(0.82, 0.90, 0.97), "fog": Color(0.84, 0.90, 0.97),
		"sun": Color(1.0, 0.95, 0.84), "ambient": Color(0.62, 0.72, 0.96), "grass": 0.32, "macro": Color(0.86, 0.90, 0.98),
		"ring": Color(0.50, 0.40, 0.31, 0.62),
	},
	"Désert": {
		"ground": [Color(0.90, 0.74, 0.46), Color(0.94, 0.80, 0.52), Color(0.84, 0.68, 0.40)],
		"path": Color(0.74, 0.55, 0.34), "cliff_top": Color(0.70, 0.48, 0.28), "cliff_bot": Color(0.30, 0.20, 0.14),
		"sky_top": Color(0.28, 0.54, 0.88), "sky_hor": Color(0.98, 0.88, 0.72), "fog": Color(0.97, 0.86, 0.68),
		"sun": Color(1.0, 0.92, 0.72), "ambient": Color(0.92, 0.80, 0.68), "fx": "dust",
	},
	# ── Nations (couleurs reprises de Nations.DATA, ajustées pour la lumière 3D) ──
	"Cristaux": {
		"ground": [Color(0.30, 0.30, 0.46), Color(0.36, 0.36, 0.54), Color(0.26, 0.26, 0.40)],
		"path": Color(0.56, 0.56, 0.70), "cliff_top": Color(0.34, 0.32, 0.54), "cliff_bot": Color(0.11, 0.10, 0.24),
		"sky_top": Color(0.12, 0.12, 0.32), "sky_hor": Color(0.52, 0.50, 0.82), "fog": Color(0.42, 0.42, 0.70),
		"sun": Color(0.88, 0.88, 1.0), "ambient": Color(0.62, 0.62, 0.95), "fog_density": 0.0045, "fx": "sparkle", "grass": 0.5, "sat": 1.0,
	},
	"Marées": {
		"ground": [Color(0.86, 0.77, 0.55), Color(0.80, 0.71, 0.50), Color(0.50, 0.68, 0.42)],
		"path": Color(0.72, 0.58, 0.40), "cliff_top": Color(0.82, 0.72, 0.52), "cliff_bot": Color(0.42, 0.34, 0.24),
		"sky_top": Color(0.18, 0.52, 0.88), "sky_hor": Color(0.80, 0.95, 0.98), "fog": Color(0.74, 0.92, 0.96),
		"sun": Color(1.0, 0.96, 0.86), "ambient": Color(0.70, 0.88, 0.96), "fx": "spray", "grass": 0.6, "sea": true,
	},
	"Vents": {
		"ground": [Color(0.40, 0.62, 0.42), Color(0.48, 0.68, 0.48), Color(0.36, 0.56, 0.44)],
		"path": Color(0.72, 0.70, 0.60), "cliff_top": Color(0.66, 0.74, 0.78), "cliff_bot": Color(0.36, 0.44, 0.56),
		"sky_top": Color(0.30, 0.58, 0.94), "sky_hor": Color(0.84, 0.92, 1.0), "fog": Color(0.80, 0.88, 0.96),
		"sun": Color(1.0, 1.0, 0.95), "ambient": Color(0.74, 0.84, 1.0), "fog_density": 0.003, "fx": "wind", "grass": 1.2,
	},
	"Brasier": {
		# V143 : terre de CENDRE (gris-brun) et non plus aplat rouge : le rouge reste à la lave, aux braises et
		# au ciel. Herbe sèche rare couleur paille brûlée, cendre noire au pied des arbres calcinés.
		"ground": [Color(0.38, 0.32, 0.30), Color(0.49, 0.41, 0.36), Color(0.31, 0.25, 0.24)],
		"path": Color(0.52, 0.40, 0.32), "cliff_top": Color(0.36, 0.27, 0.25), "cliff_bot": Color(0.10, 0.06, 0.06),
		"sky_top": Color(0.24, 0.10, 0.10), "sky_hor": Color(0.86, 0.46, 0.26), "fog": Color(0.50, 0.30, 0.23),
		"sun": Color(1.0, 0.80, 0.60), "ambient": Color(0.80, 0.64, 0.58), "fog_density": 0.0045, "fx": "ember", "grass": 0.24, "sat": 0.92,
		"macro": Color(0.62, 0.52, 0.50), "ring": Color(0.07, 0.05, 0.05, 0.55), "tuft3d": Color(1.0, 0.66, 0.26),
		"flowers3d": [Color(1.0, 0.62, 0.20), Color(1.0, 0.84, 0.36)],
	},
	"Brumes": {
		# V143 : sol plus profond avec des plaques de tourbe sombre, joncs vert olive, fleurs pâles et froides
		# (plus de jaune ni de rose vifs), tourbe détrempée au pied des arbres morts.
		"ground": [Color(0.31, 0.45, 0.40), Color(0.43, 0.57, 0.49), Color(0.36, 0.50, 0.43)],
		"path": Color(0.44, 0.41, 0.33), "cliff_top": Color(0.40, 0.50, 0.46), "cliff_bot": Color(0.16, 0.22, 0.22),
		"sky_top": Color(0.34, 0.46, 0.50), "sky_hor": Color(0.78, 0.88, 0.86), "fog": Color(0.74, 0.85, 0.83),
		"sun": Color(0.90, 0.96, 0.92), "ambient": Color(0.66, 0.80, 0.82), "fog_density": 0.0075, "fx": "mist", "grass": 0.85,
		"macro": Color(0.60, 0.72, 0.70), "ring": Color(0.10, 0.15, 0.14, 0.50), "tuft3d": Color(0.56, 0.74, 0.50),
		"flowers3d": [Color(0.78, 0.95, 1.0), Color(0.93, 0.98, 1.0), Color(0.80, 0.86, 1.0)],
	},
	"Ombres": {
		"ground": [Color(0.30, 0.28, 0.38), Color(0.36, 0.33, 0.44), Color(0.25, 0.23, 0.32)],
		"path": Color(0.44, 0.41, 0.50), "cliff_top": Color(0.32, 0.28, 0.40), "cliff_bot": Color(0.09, 0.07, 0.14),
		"sky_top": Color(0.12, 0.09, 0.22), "sky_hor": Color(0.44, 0.36, 0.56), "fog": Color(0.34, 0.30, 0.44),
		"sun": Color(0.88, 0.80, 1.0), "ambient": Color(0.60, 0.54, 0.78), "fog_density": 0.005, "fx": "motes", "grass": 0.6, "sat": 0.95,
	},
	"Rouages": {
		"ground": [Color(0.40, 0.37, 0.34), Color(0.47, 0.43, 0.39), Color(0.34, 0.31, 0.29)],
		"path": Color(0.60, 0.52, 0.40), "cliff_top": Color(0.42, 0.36, 0.30), "cliff_bot": Color(0.15, 0.12, 0.11),
		"sky_top": Color(0.36, 0.44, 0.56), "sky_hor": Color(0.94, 0.80, 0.60), "fog": Color(0.86, 0.74, 0.60),
		"sun": Color(1.0, 0.88, 0.70), "ambient": Color(0.82, 0.74, 0.64), "fog_density": 0.005, "fx": "sparks", "grass": 0.3,
	},
	"Arènes": {
		"ground": [Color(0.78, 0.56, 0.42), Color(0.84, 0.64, 0.48), Color(0.70, 0.48, 0.36)],
		"path": Color(0.90, 0.78, 0.58), "cliff_top": Color(0.72, 0.44, 0.32), "cliff_bot": Color(0.30, 0.16, 0.12),
		"sky_top": Color(0.28, 0.50, 0.80), "sky_hor": Color(1.0, 0.86, 0.66), "fog": Color(0.98, 0.84, 0.70),
		"sun": Color(1.0, 0.92, 0.76), "ambient": Color(0.90, 0.80, 0.70), "fog_density": 0.003, "fx": "motes", "grass": 0.35,
	},
	"Aimants": {
		"ground": [Color(0.34, 0.37, 0.44), Color(0.40, 0.43, 0.50), Color(0.29, 0.32, 0.39)],
		"path": Color(0.50, 0.50, 0.54), "cliff_top": Color(0.36, 0.39, 0.46), "cliff_bot": Color(0.10, 0.11, 0.16),
		"sky_top": Color(0.16, 0.22, 0.38), "sky_hor": Color(0.62, 0.70, 0.88), "fog": Color(0.52, 0.60, 0.76),
		"sun": Color(0.88, 0.92, 1.0), "ambient": Color(0.64, 0.70, 0.86), "fog_density": 0.006, "fx": "sparks", "grass": 0.25,
	},
	"Donjon": {
		"ground": [Color(0.38, 0.38, 0.41), Color(0.45, 0.44, 0.47), Color(0.32, 0.32, 0.36)],
		"path": Color(0.52, 0.48, 0.44), "cliff_top": Color(0.36, 0.34, 0.36), "cliff_bot": Color(0.11, 0.10, 0.13),
		"sky_top": Color(0.12, 0.10, 0.20), "sky_hor": Color(0.50, 0.44, 0.54), "fog": Color(0.44, 0.40, 0.50),
		"sun": Color(0.96, 0.86, 0.76), "ambient": Color(0.62, 0.56, 0.72), "fog_density": 0.007, "fx": "motes", "grass": 0.25,
	},
}

static var _noise: FastNoiseLite = null
## Longueur des ombres au sol (1 = midi) : réglée par l'heure de la zone (cf. time_of_day).
static var shadow_len: float = 1.0
## Biomes où l'heure du jour varie d'une zone à l'autre (les Nations « sombres » gardent leur ciel).
const DAYLIGHT := ["Forêt", "Montagne", "Désert", "Vents", "Marées"]
## Biomes avec mares animées, et leur couleur d'eau (peu profonde, profonde).
const WATER := {
	"Forêt": [Color(0.30, 0.62, 0.62), Color(0.10, 0.32, 0.38)], "Brumes": [Color(0.38, 0.52, 0.40), Color(0.12, 0.24, 0.20)],
	"Marées": [Color(0.30, 0.80, 0.80), Color(0.06, 0.42, 0.56)], "Vents": [Color(0.48, 0.78, 0.86), Color(0.16, 0.44, 0.62)],
	"Désert": [Color(0.30, 0.72, 0.70), Color(0.08, 0.40, 0.48)],
}


## Heure de la zone : « jour », « matin » (lumière rosée, brume) ou « soir » (lumière dorée,
## longues ombres). Déterministe par zone ; la toute première zone reste en plein jour.
static func time_of_day(zone_id: String, biome: String) -> String:
	if not biome in DAYLIGHT or zone_id == "foret_sylve":
		return "jour"
	return ["jour", "soir", "matin", "soir"][absi(zone_id.hash()) % 4]
static var _patch_noise: FastNoiseLite = null


# ══════════════════════════════════════════════════════════════════════
#  Repère monde ↔ grille
# ══════════════════════════════════════════════════════════════════════

static func cell_center(c: Vector2i) -> Vector3:
	var p := Vector3((float(c.x) + 0.5) * CELL, 0.0, (float(c.y) + 0.5) * CELL)
	p.y = height_at(p.x, p.z)
	return p


static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func palette(biome: String) -> Dictionary:
	return PALETTES.get(biome, PALETTES["Forêt"])


## V82 — Relief du MONDE OUVERT : collines franches (amplitude par nation) en deux octaves,
## aplanies autour des lieux, du départ et des portes pour que bâtiments et sentiers restent posés.
## `set_relief` est appelé par `build` ; la vue iso garde le relief doux historique.
const OPEN_AMPLITUDE := {
	"Forêt": 1.7, "Brasier": 2.3, "Brumes": 0.9, "Montagne": 3.6, "Vents": 3.0, "Ombres": 1.5,
	"Désert": 2.0, "Marées": 1.0, "Cristaux": 2.4, "Rouages": 0.9, "Arènes": 1.2, "Aimants": 2.2, "Donjon": 1.6,
}
static var _amp: float = HEIGHT_AMPLITUDE
static var _open: bool = false
## Vue iso : le sol est un plan à y = 0 (aucun relief affiché) → les personnages sont posés à y = 0.
static var flat_relief := false
static var _hills: FastNoiseLite = null
static var _flat: Dictionary = {}          # coin → facteur 0..1 (0 = plat) ; cache
static var _anchors: Array[Vector2] = []   # cases à aplanir (lieux, départ, portes)


## Autoload ProgressionManager, relu par le nœud racine : un test qui nomme cette classe est compilé
## avant l'enregistrement des autoloads et l'accès direct y échoue.
static func _pm() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("ProgressionManager")


static func set_relief(zone_id: String, open_world: bool) -> void:
	var pm: Node = _pm()
	_open = open_world
	flat_relief = false
	_flat = {}
	_anchors = []
	if not open_world:
		_amp = HEIGHT_AMPLITUDE
		return
	var biome: String = String(pm.ADVENTURE_ZONES.get(zone_id, {}).get("biome", "Forêt"))
	_amp = float(OPEN_AMPLITUDE.get(biome, 1.6))
	if _hills == null:
		_hills = FastNoiseLite.new()
		_hills.seed = 9091
		_hills.frequency = 0.07
		_hills.fractal_octaves = 2
	# Le relief diffère d'une nation à l'autre (décalage du bruit)
	_hills.offset = Vector3(float(absi(zone_id.hash()) % 997), float(absi(zone_id.hash() / 7) % 991), 0.0)
	for k: String in pm.pois_of(zone_id).keys():
		_anchors.append(Vector2(AdventureTerrain.parse(k)))
	var meta: Dictionary = pm.ADVENTURE_ZONES.get(zone_id, {})
	var st: Array = meta.get("start", [1, 3])
	_anchors.append(Vector2(float(st[0]), float(st[1])))
	for g: Vector2i in AdventureTerrain.gates_of(zone_id).keys():
		_anchors.append(Vector2(g))


## Facteur de relief (0 = aplani, 1 = plein relief) autour des lieux.
static func _relief_factor(ix: int, iz: int) -> float:
	var key: int = ix * 4096 + iz
	if _flat.has(key):
		return _flat[key]
	var dmin: float = 99.0
	var p := Vector2(float(ix), float(iz))
	for a: Vector2 in _anchors:
		dmin = minf(dmin, p.distance_to(a + Vector2(0.5, 0.5)))
	var f: float = smoothstep(1.5, 5.0, dmin)
	_flat[key] = f
	return f


## Hauteur du coin de grille (ix, iz) : relief doux, continu d'une case à l'autre.
static func corner_h(ix: int, iz: int) -> float:
	if _open:
		var big: float = _hills.get_noise_2d(float(ix), float(iz))
		var mid: float = _noise_mid(ix, iz)
		return (big * 0.85 + mid * 0.30) * _amp * _relief_factor(ix, iz)
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 4242
		_noise.frequency = 0.11
	return _noise.get_noise_2d(float(ix), float(iz)) * HEIGHT_AMPLITUDE


static func _noise_mid(ix: int, iz: int) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 4242
		_noise.frequency = 0.11
	return _noise.get_noise_2d(float(ix), float(iz))


## Hauteur du sol au point (x, z) : interpolation bilinéaire des quatre coins de la case.
static func height_at(x: float, z: float) -> float:
	if flat_relief:
		return 0.0              # vue iso : plan de sol plat, les personnages ne s'enfoncent plus
	var fx: float = x / CELL
	var fz: float = z / CELL
	var ix: int = floori(fx)
	var iz: int = floori(fz)
	var tx: float = fx - float(ix)
	var tz: float = fz - float(iz)
	var h0: float = lerpf(corner_h(ix, iz), corner_h(ix + 1, iz), tx)
	var h1: float = lerpf(corner_h(ix, iz + 1), corner_h(ix + 1, iz + 1), tx)
	return lerpf(h0, h1, tz)


## Un point est-il praticable ? (hors île, case vide ou arbre/rocher = non.)
static func point_walkable(t: Dictionary, p: Vector3) -> bool:
	var size: Vector2i = t["size"]
	var c: Vector2i = world_to_cell(p)
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return false
	if (t["voids"] as Dictionary).has(c):
		return false
	var lane: Variant = (t.get("bridge_lanes", {}) as Dictionary).get(c)
	if lane != null:      # vue Iso : sur un pont, on marche sur le tablier, pas sur l'eau à côté
		var ln: Vector2 = lane
		if absf((p.z if ln.x > 0.5 else p.x) - ln.y) > float(t.get("bridge_lane_half", 0.8)):
			return false
	var fine: Variant = t.get("fine_walk")      # île peinte : masque praticable fin (bâtiments, eau, falaises)
	if fine is Callable and (fine as Callable).is_valid() and not (fine as Callable).call(p):
		return false
	for so: Vector3 in (t.get("solids", []) as Array):     # bâtiments des lieux (x, z, rayon)
		if Vector2(p.x - so.x, p.z - so.y).length() < so.z:
			return false
	for ds: Vector3 in (t.get("decor_solids", []) as Array):   # vue Iso : rochers, souches, tonneaux…
		if Vector2(p.x - ds.x, p.z - ds.y).length() < ds.z:
			return false
	if bool(t.get("solid_cells", false)) and (t["obstacles"] as Dictionary).has(c):
		# vue Iso : bâtiments (hameaux, sites) -> case pleine ; arbres, rochers -> gros cercle (on se faufile
		# en diagonale entre deux troncs, comme le chemin le permet)
		if (t.get("solid_full", {}) as Dictionary).has(c):
			return false
		var cc := Vector3((float(c.x) + 0.5) * CELL, p.y, (float(c.y) + 0.5) * CELL)
		return Vector2(p.x - cc.x, p.z - cc.z).length() >= float(t.get("veg_radius", OBSTACLE_RADIUS))
	if (t["obstacles"] as Dictionary).has(c) or (t.get("ponds", {}) as Dictionary).has(c):
		var ctr := Vector3((float(c.x) + 0.5) * CELL, p.y, (float(c.y) + 0.5) * CELL)
		return Vector2(p.x - ctr.x, p.z - ctr.z).length() >= OBSTACLE_RADIUS
	return true


## Bruit de « plaques » (0..1) : variations douces de la couleur du sol.
static func _patch(x: float, z: float) -> float:
	if _patch_noise == null:
		_patch_noise = FastNoiseLite.new()
		_patch_noise.seed = 777
		_patch_noise.frequency = 0.11
	return clampf(_patch_noise.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)


# ══════════════════════════════════════════════════════════════════════
#  Construction de la carte
# ══════════════════════════════════════════════════════════════════════

## Racine 3D de la zone : sol, falaises, dessous d'île, arbres/rochers, décors de sol, ombres.
static func build(zone_id: String, open_world: bool = false, settlement: Dictionary = {}) -> Node3D:
	set_relief(zone_id, open_world)
	var t: Dictionary = AdventureTerrain.zone_terrain(zone_id)
	var navigation := t
	if not settlement.is_empty():
		# Le cache de navigation reste commun à toutes les vues.
		t = t.duplicate()
		t.paths = t.paths.duplicate()
		t.paths.merge(settlement.roads)
		t.paths.merge(settlement.plaza)
		t["house_cells"] = settlement.houses
	var biome: String = String(t["biome"])
	var pal: Dictionary = palette(biome)
	var tod: String = time_of_day(zone_id, biome)
	shadow_len = 2.2 if tod == "soir" else (1.5 if tod == "matin" else 1.0)
	RenderingServer.global_shader_parameter_set(&"zimut_snow", 1.0 if Adv3DMeshes.is_snow_biome(biome) else 0.0)
	var root := Node3D.new()
	root.name = "ZoneWorld"
	root.add_child(_build_ground(zone_id, t, pal))
	_build_underside(root, zone_id, t, pal)
	_build_props(root, zone_id, t, biome)
	_build_decor(root, zone_id, t, biome)
	# Les mares et ruines évitent aussi les cultures et la piste. Ajouter
	# les réservations après la peinture du sol préserve son aspect naturel.
	if not settlement.is_empty():
		t.paths.merge(settlement.reserved)
	_build_water(root, zone_id, t, biome)
	if not settlement.is_empty():
		navigation["ponds"] = t.ponds
	Adv3DRuins.build(root, zone_id, t, biome)   # V437 : ruines à facettes autour des lieux (Sylve)
	return root


# ── Sol : couleurs lissées entre cases (plus de damier), facettes plates ──

static func _cell_color(c: Vector2i, t: Dictionary, pal: Dictionary) -> Color:
	# zones de transition (ex. Lisière du Col → Montagne au nord) : chaque case garde la couleur de SA nation
	var cb: String = String((t.get("cell_biome", {}) as Dictionary).get(c, t["biome"]))
	if cb != String(t["biome"]) and PALETTES.has(cb):
		pal = PALETTES[cb]
	if (t["paths"] as Dictionary).has(c):
		return pal["path"]
	var cols: Array = pal["ground"]
	var n: float = _patch((float(c.x) + 0.5) * CELL * 0.5, (float(c.y) + 0.5) * CELL * 0.5)
	var f: float = n * float(cols.size() - 1)
	var i: int = clampi(floori(f), 0, cols.size() - 2)
	return (cols[i] as Color).lerp(cols[i + 1], f - float(i))


static func biome_of_t(t: Dictionary) -> String:
	return String(t.get("biome", "Forêt"))


## V82 : nuances de couleur du monde ouvert — grandes régions teintées (teinte ±, clair/sombre),
## vallées plus sombres, sommets éclaircis (neige/roche pour les nations froides).
static func _open_tint(c: Color, ix: int, iz: int, biome: String) -> Color:
	var r: float = _patch(float(ix) * 0.35 + 130.0, float(iz) * 0.35 - 70.0)      # 0..1, grandes régions
	var hh: float = clampf(corner_h(ix, iz) / maxf(_amp, 0.1), -1.0, 1.0)         # -1 vallée … +1 sommet
	var h_: float = c.h + (r - 0.5) * 0.09
	var v: float = c.v * (0.90 + r * 0.18) * (1.0 + hh * 0.10)
	var out: Color = Color.from_hsv(fposmod(h_, 1.0), clampf(c.s * (1.0 - hh * 0.06), 0.0, 1.0), clampf(v, 0.0, 1.0))
	if hh > 0.45 and (biome == "Montagne" or biome == "Vents" or biome == "Cristaux"):
		out = out.lerp(Color(0.93, 0.96, 1.0), (hh - 0.45) * 0.9)
	elif hh > 0.55:
		out = out.lerp(Color(0.60, 0.55, 0.48), (hh - 0.55) * 0.5)    # affleurements rocheux
	return out


static func _build_ground(zone_id: String, t: Dictionary, pal: Dictionary) -> MeshInstance3D:
	var size: Vector2i = t["size"]
	var voids: Dictionary = t["voids"]
	# Couleur de chaque coin de grille = moyenne des cases voisines praticables (adoucit sentiers et plaques).
	var corner_col: Dictionary = {}
	for iz: int in range(size.y + 1):
		for ix: int in range(size.x + 1):
			var acc := Color(0, 0, 0, 0)
			var n: int = 0
			for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				var c := Vector2i(ix, iz) + d
				if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or voids.has(c):
					continue
				var cc: Color = _cell_color(c, t, pal)
				acc += cc
				n += 1
			if n > 0:
				var avg: Color = acc / float(n)
				var tone: float = (_patch(float(ix) * 1.7, float(iz) * 1.7) - 0.5) * 0.10
				if _open:
					avg = _open_tint(avg, ix, iz, biome_of_t(t))
				corner_col[Vector2i(ix, iz)] = Color(avg.r + tone, avg.g + tone, avg.b + tone * 0.6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs: Array = [
		[Vector2i(0, -1), Vector3(0, 0, -1)], [Vector2i(0, 1), Vector3(0, 0, 1)],
		[Vector2i(-1, 0), Vector3(-1, 0, 0)], [Vector2i(1, 0), Vector3(1, 0, 0)]]
	for cy: int in range(size.y):
		for cx: int in range(size.x):
			var c := Vector2i(cx, cy)
			if voids.has(c):
				continue
			var x0: float = float(cx) * CELL
			var x1: float = float(cx + 1) * CELL
			var z0: float = float(cy) * CELL
			var z1: float = float(cy + 1) * CELL
			var a := Vector3(x0, corner_h(cx, cy), z0)
			var b := Vector3(x1, corner_h(cx + 1, cy), z0)
			var d := Vector3(x1, corner_h(cx + 1, cy + 1), z1)
			var e := Vector3(x0, corner_h(cx, cy + 1), z1)
			var ca: Color = corner_col.get(Vector2i(cx, cy), pal["path"])
			var cb: Color = corner_col.get(Vector2i(cx + 1, cy), ca)
			var cd: Color = corner_col.get(Vector2i(cx + 1, cy + 1), ca)
			var ce: Color = corner_col.get(Vector2i(cx, cy + 1), ca)
			# Dessus : deux triangles à normales distinctes → facettes low-poly.
			var na: Vector3 = _corner_normal(cx, cy)
			var nb: Vector3 = _corner_normal(cx + 1, cy)
			var nd: Vector3 = _corner_normal(cx + 1, cy + 1)
			var ne: Vector3 = _corner_normal(cx, cy + 1)
			_tri_n(st, a, b, d, ca, cb, cd, na, nb, nd)
			_tri_n(st, a, d, e, ca, cd, ce, na, nd, ne)
			# Falaises : sur chaque bord qui touche le vide ou l'extérieur de l'île.
			for dd: Array in dirs:
				var n: Vector2i = c + (dd[0] as Vector2i)
				var edge_open: bool = n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or voids.has(n)
				if not edge_open:
					continue
				var o: Vector3 = dd[1]
				var p0: Vector3
				var p1: Vector3
				if o.z < 0.0:
					p0 = a; p1 = b
				elif o.z > 0.0:
					p0 = e; p1 = d
				elif o.x < 0.0:
					p0 = a; p1 = e
				else:
					p0 = b; p1 = d
				_skirt(st, p0, p1, o, pal, zone_id)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var gmat: ShaderMaterial = Adv3DMeshes.solid_material(true)
	# V128 : plaques plus sombres et plus froides (mousse, herbe dense) qui cassent l'aplat du sol
	var g0: Color = (pal["ground"] as Array)[0]
	var grassy: bool = g0.g > g0.r * 1.2 and g0.g > g0.b * 1.2
	var mc: Color = pal.get("macro", Color(0.56, 0.78, 0.66) if grassy else Color(0.92, 0.92, 0.94))
	gmat.set_shader_parameter("macro_col", Vector3(mc.r, mc.g, mc.b))
	gmat.set_shader_parameter("macro_amt", 0.9)
	mi.material_override = gmat
	return mi


## Normale lissée au coin de grille (ix, iz), d'après le relief voisin : fini l'aspect « blocs ».
static func _corner_normal(ix: int, iz: int) -> Vector3:
	var dx: float = corner_h(ix - 1, iz) - corner_h(ix + 1, iz)
	var dz: float = corner_h(ix, iz - 1) - corner_h(ix, iz + 1)
	return Vector3(dx, 2.0 * CELL, dz).normalized()


static func _tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var cols: Array = [ca, cb, cc]
	var vs: Array = [a, b, c]
	var ns: Array = [na, nb, nc]
	for i: int in range(3):
		st.set_color(cols[i])
		st.set_normal(ns[i])
		st.add_vertex(vs[i])


## Triangle à normale plate (le sens de la normale est forcé vers le haut).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.y < 0.0:
		n = -n
	var cols: Array = [ca, cb, cc]
	var vs: Array = [a, b, c]
	for i: int in range(3):
		st.set_color(cols[i])
		st.set_normal(n)
		st.add_vertex(vs[i])


## Pan de falaise : dégradé terre → roche sombre, avec une lèvre d'herbe au sommet et une strate.
static func _skirt(st: SurfaceTool, p0: Vector3, p1: Vector3, outward: Vector3, pal: Dictionary, zone_id: String) -> void:
	var top: Color = pal["cliff_top"]
	var mid: Color = (pal["cliff_top"] as Color).lerp(pal["cliff_bot"], 0.45)
	var bot: Color = pal["cliff_bot"]
	var lip: Color = (pal["ground"] as Array)[2]
	var y_lip: float = 0.28
	var y_mid: float = SKIRT * 0.45
	var tap: Vector3 = -outward * 1.5           # l'île s'effile vers le bas : silhouette de rocher flottant
	var q0 := Vector3(p0.x, -SKIRT, p0.z) + tap * 1.6
	var q1 := Vector3(p1.x, -SKIRT, p1.z) + tap * 1.6
	var l0 := Vector3(p0.x, p0.y - y_lip, p0.z) - outward * 0.12
	var l1 := Vector3(p1.x, p1.y - y_lip, p1.z) - outward * 0.12
	var m0 := Vector3(p0.x, -y_mid, p0.z) + tap * 0.55
	var m1 := Vector3(p1.x, -y_mid, p1.z) + tap * 0.55
	var quads: Array = [
		[p0, p1, l1, l0, lip.darkened(0.15), lip.darkened(0.15), top, top],
		[l0, l1, m1, m0, top, top, mid, mid],
		[m0, m1, q1, q0, mid, mid, bot, bot]]
	for q: Array in quads:
		var order: Array = [[0, 1, 2], [0, 2, 3]]
		for tri: Array in order:
			for i: int in tri:
				st.set_color(q[4 + i])
				st.set_normal((outward + Vector3(0, -0.35, 0)).normalized())
				st.add_vertex(q[i])


## Dessous de l'île : stalactites de roche qui pendent, pour le côté « île flottante ».
static func _build_underside(root: Node3D, zone_id: String, t: Dictionary, pal: Dictionary) -> void:
	var size: Vector2i = t["size"]
	var voids: Dictionary = t["voids"]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 5
	var xf: Array = []
	var cl: Array = []
	for cy: int in range(size.y):
		for cx: int in range(size.x):
			var c := Vector2i(cx, cy)
			if voids.has(c):
				continue
			var edge: bool = false
			for d: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or voids.has(n):
					edge = true
			var count: int = 2 if edge else (1 if rng.randf() < 0.3 else 0)
			for k: int in range(count):
				var p := Vector3((float(cx) + rng.randf_range(0.15, 0.85)) * CELL, -SKIRT + 0.2, (float(cy) + rng.randf_range(0.15, 0.85)) * CELL)
				var len: float = rng.randf_range(1.6, 4.6) * (1.0 if edge else 1.3)
				var wid: float = rng.randf_range(0.9, 1.7)
				xf.append(_xf(p, rng.randf() * TAU, Vector3(wid, len, wid)))
				cl.append(Color.WHITE)
	var mesh: Mesh = Adv3DMeshes.stalactite(pal["cliff_bot"].lerp(pal["cliff_top"], 0.35), pal["cliff_bot"].darkened(0.3))
	_multi(root, "Stalactites", mesh, xf, cl, Adv3DMeshes.solid_material(true))


# ── Arbres, rochers, cactus (MultiMesh : un seul appel de rendu par type) ──

static func _kind_category(kind: String) -> String:
	var k: String = kind.to_lower()
	if k.contains("pine") or k.contains("sapin"):
		return "pine"
	if k.contains("cactus"):
		return "cactus"
	if k.contains("palm"):
		return "palm"
	if k.contains("crystal"):
		return "crystal"
	if k.contains("pillar") or k.contains("column") or k.contains("torch") or k.contains("banner"):
		return "pillar"
	if k.contains("rock") or k.contains("stone") or k.contains("rubble") or k.contains("crate") or k.contains("jar"):
		return "rock"
	if k.contains("stump") or k.contains("log"):
		return "stump"
	if k.contains("hedge") or k.contains("bush") or k.contains("thorn"):
		return "bush"
	return "round"


## (rayon d'ombre, décalage vertical de l'ombre) par catégorie.
const SHADOW_R := {"birch": 0.95, "pine": 1.15, "round": 1.25, "rock": 1.1, "bush": 0.95, "cactus": 0.55, "palm": 0.9,
	"stump": 0.6, "crystal": 0.7, "pillar": 0.7}


## Décors de Nation qui sont des arbres (ils reçoivent le rond de sol au pied).
const RING_NATION_KINDS := ["charred_tree", "dead_tree"]


static func _build_props(root: Node3D, zone_id: String, t: Dictionary, biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 913
	var buckets: Dictionary = {}
	for k: String in ["pine", "round", "birch", "rock", "bush", "cactus", "palm", "stump", "crystal", "pillar"]:
		buckets[k] = {"xf": [], "cl": []}
	var shadow_xf: Array = []
	var shadow_cl: Array = []
	var warm: bool = biome == "Désert"
	var snow: bool = biome == "Montagne"
	var nation: Dictionary = {}          # clé de décor de Nation → {xf, cl}
	var nation_kit: Dictionary = {}      # V88 : décors de Nation rendus par un modèle du kit
	var houses: Dictionary = t.get("house_cells", {})
	for c: Vector2i in (t["obstacles"] as Dictionary).keys():
		if houses.has(c):
			continue
		var kind: String = String(t["obstacles"][c])
		if Adv3DNationMeshes.has(kind):
			var nc := Vector3((float(c.x) + 0.5) * CELL + rng.randf_range(-0.2, 0.2), 0.0, (float(c.y) + 0.5) * CELL + rng.randf_range(-0.2, 0.2))
			nc.y = height_at(nc.x, nc.z) - 0.04
			var ns: float = rng.randf_range(0.85, 1.25)
			var nv: float = rng.randf_range(0.88, 1.0)
			var nxf: Transform3D = _xf(nc, rng.randf() * TAU, Vector3(ns, ns * rng.randf_range(0.92, 1.15), ns))
			var ov: Dictionary = Adv3DKit.override_for(kind) if Adv3DKit.available() else {}
			if not ov.is_empty() and not (ov["models"] as Array).is_empty():
				if not nation_kit.has(kind):
					nation_kit[kind] = {"xf": [], "cl": [], "ov": ov}
				(nation_kit[kind]["xf"] as Array).append(nxf)
				(nation_kit[kind]["cl"] as Array).append((ov["tint"] as Color) * nv)
			else:
				if not nation.has(kind):
					nation[kind] = {"xf": [], "cl": []}
				(nation[kind]["xf"] as Array).append(nxf)
				(nation[kind]["cl"] as Array).append(Color(nv, nv, nv))
			var nsr: float = float(Adv3DNationMeshes.SHADOW.get(kind, 1.0)) * ns
			shadow_xf.append(_xf(nc + SUN_SHADOW_OFFSET * ns * shadow_len + Vector3(0, 0.11, 0), 0.0, Vector3(nsr * (0.7 + 0.3 * shadow_len), 1.0, nsr * 0.9)))
			shadow_cl.append(Color.WHITE)
			continue
		var cat: String = _kind_category(kind)
		if cat == "round" and biome == "Forêt" and rng.randf() < 0.28:
			cat = "birch"
		var ctr := Vector3((float(c.x) + 0.5) * CELL + rng.randf_range(-0.25, 0.25), 0.0, (float(c.y) + 0.5) * CELL + rng.randf_range(-0.25, 0.25))
		ctr.y = height_at(ctr.x, ctr.z)
		var s: float = rng.randf_range(0.85, 1.3)
		var tint: Color = Color.WHITE
		if cat == "round" and rng.randf() < 0.22:
			tint = Color(1.0, 0.86, 0.55) if rng.randf() < 0.6 else Color(0.85, 1.0, 0.78)
		else:
			var v: float = rng.randf_range(0.86, 1.0)
			tint = Color(v, v, v)
		(buckets[cat]["xf"] as Array).append(_xf(ctr, rng.randf() * TAU, Vector3(s, s * rng.randf_range(0.95, 1.2), s)))
		(buckets[cat]["cl"] as Array).append(tint)
		var sr: float = float(SHADOW_R.get(cat, 1.0)) * s
		shadow_xf.append(_xf(ctr + SUN_SHADOW_OFFSET * s * shadow_len + Vector3(0, 0.07, 0), 0.0, Vector3(sr * (0.7 + 0.3 * shadow_len), 1.0, sr * 0.9)))
		shadow_cl.append(Color.WHITE)
	_multi(root, "OmbresDecors", Adv3DMeshes.shadow_mesh(), shadow_xf, shadow_cl, Adv3DMeshes.shadow_material())
	var foliage: ShaderMaterial = Adv3DMeshes.foliage_material(0.16)
	var solid: ShaderMaterial = Adv3DMeshes.solid_material(true, true)
	if snow:
		# V142 : neige sur le dessus des buissons, rochers, souches et piliers
		Adv3DMeshes.snowy(foliage, 0.85)
		Adv3DMeshes.snowy(solid)
	# V143 : rond de sol dégagé au pied de chaque arbre (terre dans la neige, litière de feuilles en forêt,
	# cendre au Brasier, tourbe aux Brumes) — clé « ring » de la palette, un seul dessin par zone.
	var ring_col: Color = palette(biome).get("ring", Color(0, 0, 0, 0))
	if ring_col.a > 0.01:
		var ring_xf: Array = []
		var ring_cl: Array = []
		var trunks: Array = []
		for bk: String in ["pine", "round", "birch"]:
			trunks.append_array(buckets[bk]["xf"])
		for tk: String in RING_NATION_KINDS:
			if nation.has(tk):
				trunks.append_array(nation[tk]["xf"])
			if nation_kit.has(tk):
				trunks.append_array(nation_kit[tk]["xf"])
		for txf: Transform3D in trunks:
			var rs: float = txf.basis.get_scale().x * rng.randf_range(0.85, 1.05)
			ring_xf.append(_xf(txf.origin + Vector3(0, 0.05, 0), 0.0, Vector3(rs, 1.0, rs)))
			ring_cl.append(Color.WHITE)
		_multi(root, "TerreArbres", Adv3DMeshes.shadow_mesh(), ring_xf, ring_cl, Adv3DMeshes.dirt_ring_material(ring_col))
	var kit: bool = Adv3DKit.available()
	if kit and not snow:
		_multi_kit(root, "Pins", Adv3DKit.variants("Pine", 5), buckets["pine"]["xf"], buckets["pine"]["cl"], 0.62)
	else:
		_multi(root, "Pins", Adv3DMeshes.pine(snow), buckets["pine"]["xf"], buckets["pine"]["cl"], foliage)
	if kit:
		_multi_kit(root, "Feuillus", Adv3DKit.variants("CommonTree", 5), buckets["round"]["xf"], buckets["round"]["cl"], 0.55)
	else:
		_multi(root, "Feuillus", Adv3DMeshes.broadleaf(), buckets["round"]["xf"], buckets["round"]["cl"], foliage)
	if kit:
		_multi_kit(root, "FeuillusFins", [Adv3DKit.mesh("CommonTree_3"), Adv3DKit.mesh("CommonTree_4")], buckets["birch"]["xf"], buckets["birch"]["cl"], 0.5)
	else:
		_multi(root, "Bouleaux", Adv3DMeshes.birch(), buckets["birch"]["xf"], buckets["birch"]["cl"], foliage)
	_multi(root, "Palmiers", Adv3DMeshes.palm(), buckets["palm"]["xf"], buckets["palm"]["cl"], foliage)
	if kit:
		var rock_tint: Color = Color(1.0, 0.82, 0.58) if warm else (Color(0.82, 0.9, 1.0) if snow else Color.WHITE)
		var rock_cl: Array = []
		for rc: Color in buckets["rock"]["cl"]:
			rock_cl.append(rc * rock_tint)
		_multi_kit(root, "Rochers", Adv3DKit.variants("Rock_Medium", 3), buckets["rock"]["xf"], rock_cl, 0.62)
	else:
		_multi(root, "Rochers", Adv3DMeshes.rock(warm), buckets["rock"]["xf"], buckets["rock"]["cl"], solid)
	_multi(root, "Cactus", Adv3DMeshes.cactus(), buckets["cactus"]["xf"], buckets["cactus"]["cl"], solid)
	_multi(root, "Souches", Adv3DMeshes.stump(), buckets["stump"]["xf"], buckets["stump"]["cl"], solid)
	_multi(root, "Cristaux", Adv3DMeshes.crystal(), buckets["crystal"]["xf"], buckets["crystal"]["cl"], solid)
	if kit and Adv3DKit.arena("column") != null:
		var pil_tint: Color = Color(0.72, 0.58, 0.4) if warm else Color(0.62, 0.64, 0.7)
		var pil_cl: Array = []
		for pc: Color in buckets["pillar"]["cl"]:
			pil_cl.append(pc * pil_tint)
		_multi_kit(root, "Piliers", [Adv3DKit.arena("column"), Adv3DKit.arena("column-damaged"), Adv3DKit.arena("column")], buckets["pillar"]["xf"], pil_cl, 3.0)
	else:
		_multi(root, "Piliers", Adv3DMeshes.pillar(), buckets["pillar"]["xf"], buckets["pillar"]["cl"], solid)
	for kk: String in nation_kit.keys():
		var kd: Dictionary = nation_kit[kk]
		_multi_kit(root, "Nation_kit_" + kk, kd["ov"]["models"], kd["xf"], kd["cl"], float(kd["ov"]["k"]))
	var glow: ShaderMaterial = Adv3DNationMeshes.glow_material()
	for nk: String in nation.keys():
		_multi(root, "Nation_" + nk, Adv3DNationMeshes.mesh_for(nk), nation[nk]["xf"], nation[nk]["cl"], glow)
	# Buissons : ceux de la carte + quelques-uns posés sur les bords de falaise (non bloquants).
	var bush_xf: Array = buckets["bush"]["xf"]
	var bush_cl: Array = buckets["bush"]["cl"]
	var leafy: bool = biome in ["Forêt", "Montagne", "Désert", "Vents", "Brumes", "Marées"]
	for c2: Vector2i in _edge_cells(t):
		if not leafy or (t["obstacles"] as Dictionary).has(c2) or (t["paths"] as Dictionary).has(c2) or rng.randf() > 0.4:
			continue
		var p := Vector3((float(c2.x) + rng.randf_range(0.1, 0.9)) * CELL, 0.0, (float(c2.y) + rng.randf_range(0.1, 0.9)) * CELL)
		p.y = height_at(p.x, p.z)
		var sc: float = rng.randf_range(0.5, 0.85)
		bush_xf.append(_xf(p, rng.randf() * TAU, Vector3(sc, sc, sc)))
		bush_cl.append(Color(0.92, 0.92, 0.92))
	if kit:
		_multi_kit(root, "Buissons", [Adv3DKit.mesh("Bush_Common", true), Adv3DKit.mesh("Bush_Common_Flowers", true)], bush_xf, bush_cl, 0.8)
	else:
		_multi(root, "Buissons", Adv3DMeshes.bush(), bush_xf, bush_cl, foliage)


## Cases praticables qui touchent le vide (bord de falaise).
static func _edge_cells(t: Dictionary) -> Array:
	var size: Vector2i = t["size"]
	var voids: Dictionary = t["voids"]
	var out: Array = []
	for cy: int in range(size.y):
		for cx: int in range(size.x):
			var c := Vector2i(cx, cy)
			if voids.has(c):
				continue
			for d: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or voids.has(n):
					out.append(c)
					break
	return out


# ── Décors de sol non bloquants (herbes, fleurs, champignons…) ──────────

static func _build_decor(root: Node3D, zone_id: String, t: Dictionary, biome: String) -> void:
	var size: Vector2i = t["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 311
	var tuft_xf: Array = []
	var tuft_cl: Array = []
	var flower_xf: Array = []
	var flower_cl: Array = []
	var mush_xf: Array = []
	var mush_cl: Array = []
	var pebble_xf: Array = []
	var pebble_cl: Array = []
	var dry: bool = biome == "Désert"
	var decor: Dictionary = t["decor"]
	var flower_cols: Array = [Color(0.95, 0.38, 0.45), Color(0.98, 0.86, 0.30), Color(0.96, 0.96, 0.92), Color(0.66, 0.52, 0.96), Color(0.98, 0.62, 0.30)]
	var pal: Dictionary = palette(biome)
	var grass_k: float = float(pal.get("grass", 1.0))
	var is_nation: bool = Nations.is_new(biome)
	var ncell: Dictionary = Nations.cell_palette(biome) if is_nation else {}
	var tuft_col: Color = pal.get("tuft3d", ncell.get("tuft", Color.WHITE))      # V143 : teinte d'herbe propre à la 3D
	# V138 : herbe givrée sur la neige (les touffes vert vif juraient avec le sol des Cimes)
	# V142 : brins pâles (mesh neutre teinté) et rares — les touffes sombres faisaient un tapis sur la neige.
	var snowy: bool = Adv3DMeshes.is_snow_biome(biome)
	var frost: Color = Color(1.18, 1.34, 1.40) if snowy else pal.get("tuft_mul", Color.WHITE)
	if snowy:
		flower_cols = [Color(0.97, 0.98, 1.0), Color(0.66, 0.86, 0.99), Color(0.86, 0.92, 1.0)]   # perce-neige et fleurs de glace
	if is_nation and not (ncell.get("flowers", []) as Array).is_empty():
		flower_cols = ncell["flowers"]
	if pal.has("flowers3d"):
		flower_cols = pal["flowers3d"]
	var nat_xf: Dictionary = {}
	var nat_cl: Dictionary = {}
	# V132 : tapis d'herbe rase, dense, visible seulement près du joueur (tirage séparé : le reste du décor ne bouge pas)
	var near_xf: Array = []
	var near_cl: Array = []
	var near_rng := RandomNumberGenerator.new()
	near_rng.seed = absi(zone_id.hash()) + 4127
	var near_on: bool = not GfxQuality.low() and grass_k >= 0.3
	for cy: int in range(size.y):
		for cx: int in range(size.x):
			var c := Vector2i(cx, cy)
			if (t["voids"] as Dictionary).has(c) or (t["obstacles"] as Dictionary).has(c):
				continue
			var on_path: bool = (t["paths"] as Dictionary).has(c)
			var dens: float = _patch(float(cx) * 2.3 + 40.0, float(cy) * 2.3 + 40.0)
			if near_on and not on_path:
				for i0: int in range(int((14.0 + dens * 18.0) * minf(grass_k, 1.2))):
					var p0 := _rand_in_cell(near_rng, c)
					var s0: float = near_rng.randf_range(0.55, 1.0)
					near_xf.append(_xf(p0, near_rng.randf() * TAU, Vector3(s0 * 1.3, s0 * near_rng.randf_range(0.7, 1.1), s0 * 1.3)))
					var v0: float = near_rng.randf_range(0.70, 1.04)
					near_cl.append(Color(1.0, 0.95, 0.65) * v0 if dry else (tuft_col * v0 if is_nation else frost * v0))
			var n_tufts: int = (0 if on_path else int((2.0 + dens * 5.0) * grass_k))
			if on_path and rng.randf() < 0.35:
				n_tufts = 1                              # brins sur le bord du sentier
			for i: int in range(n_tufts):
				var p := _rand_in_cell(rng, c)
				var sc: float = rng.randf_range(0.8, 1.5)
				tuft_xf.append(_xf(p, rng.randf() * TAU, Vector3(sc, sc * rng.randf_range(0.8, 1.3), sc)))
				var v: float = rng.randf_range(0.82, 1.0)
				tuft_cl.append(Color(1.0, 0.95, 0.65) * v if dry else (tuft_col * v if is_nation else frost * v))
			var kind: String = String(decor.get(c, "")).to_lower()
			if Adv3DNationMeshes.has(kind):
				# décor de sol propre à la Nation (éclats de cristal, coquillages, os, braises…)
				if not nat_xf.has(kind):
					nat_xf[kind] = []
					nat_cl[kind] = []
				for k4: int in range(rng.randi_range(1, 3)):
					var pn := _rand_in_cell(rng, c)
					var sn: float = rng.randf_range(0.8, 1.35)
					if kind == "mushroom_big":
						sn *= 0.35
					(nat_xf[kind] as Array).append(_xf(pn, rng.randf() * TAU, Vector3(sn, sn, sn)))
					(nat_cl[kind] as Array).append(Color.WHITE)
			elif (kind.contains("flower") and (not snowy or rng.randf() < 0.45)) or (not on_path and not dry and rng.randf() < (0.025 if snowy else 0.07)):
				for k: int in range(rng.randi_range(3, 6)):
					var pf := _rand_in_cell(rng, c)
					var sf: float = rng.randf_range(0.8, 1.3)
					flower_xf.append(_xf(pf, rng.randf() * TAU, Vector3(sf, sf, sf)))
					flower_cl.append(flower_cols[(c.x * 3 + c.y) % flower_cols.size()] if k < 3 else flower_cols[rng.randi_range(0, flower_cols.size() - 1)])
			elif kind.contains("mushroom"):
				for k2: int in range(rng.randi_range(2, 4)):
					var pm := _rand_in_cell(rng, c)
					var sm: float = rng.randf_range(0.8, 1.6)
					mush_xf.append(_xf(pm, rng.randf() * TAU, Vector3(sm, sm, sm)))
					mush_cl.append(Color.WHITE)
			elif kind != "" and not kind.contains("flower") and not kind.contains("grass") and not kind.contains("reed"):
				# bois mort, os, gravats… : petits cailloux discrets
				for k3: int in range(rng.randi_range(2, 3)):
					var pp := _rand_in_cell(rng, c)
					var sp: float = rng.randf_range(0.18, 0.34)
					pebble_xf.append(_xf(pp + Vector3(0, 0.02, 0), rng.randf() * TAU, Vector3(sp, sp * 0.8, sp)))
					pebble_cl.append(Color(0.85, 0.85, 0.85))
	# Herbes en bordure de falaise : le bord paraît vivant plutôt que coupé au couteau.
	for ce: Vector2i in _edge_cells(t):
		for i2: int in range(roundi(3.0 * minf(grass_k, 1.0))):
			var pe := _rand_in_cell(rng, ce)
			var se: float = rng.randf_range(1.0, 1.7)
			tuft_xf.append(_xf(pe, rng.randf() * TAU, Vector3(se, se, se)))
			tuft_cl.append(tuft_col * 0.95 if is_nation else frost * 0.95)
	var foliage: ShaderMaterial = Adv3DMeshes.foliage_material(0.5, 0.8)      # herbe : éclairée comme le sol
	var kit: bool = Adv3DKit.available()
	if kit and biome == "Forêt":
		# V87 : une touffe sur deux est remplacée par une vraie touffe d'herbe du kit (3 variantes)
		var keep_xf: Array = []
		var keep_cl: Array = []
		var kit_xf: Array = []
		var kit_cl: Array = []
		for i3: int in range(tuft_xf.size()):
			if i3 % 3 == 0:
				kit_xf.append(tuft_xf[i3])
				kit_cl.append(Color(tuft_cl[i3].r, tuft_cl[i3].r, tuft_cl[i3].r))
			else:
				keep_xf.append(tuft_xf[i3])
				keep_cl.append(tuft_cl[i3])
		_multi_kit(root, "HerbesKit", [Adv3DKit.mesh("Grass_Common_Short"), Adv3DKit.mesh("Grass_Common_Tall"), Adv3DKit.mesh("Grass_Wispy_Short")], kit_xf, kit_cl, 0.8)
		tuft_xf = keep_xf
		tuft_cl = keep_cl
	_multi(root, "Herbes", Adv3DNationMeshes.tuft_neutral() if (is_nation or snowy) else Adv3DMeshes.tuft(), tuft_xf, tuft_cl, foliage)
	_multi(root, "HerbesProches", Adv3DNationMeshes.tuft_neutral() if (is_nation or snowy) else Adv3DMeshes.tuft(), near_xf, near_cl, foliage)
	var glow: ShaderMaterial = Adv3DNationMeshes.glow_material()
	for nk: String in nat_xf.keys():
		_multi(root, "SolNation_" + nk, Adv3DNationMeshes.mesh_for(nk), nat_xf[nk], nat_cl[nk], glow)
	if kit:
		var dl_tint: Color = {"Désert": Color(1.0, 0.85, 0.62), "Brasier": Color(0.7, 0.55, 0.5), "Ombres": Color(0.7, 0.65, 0.85), "Montagne": Color(0.85, 0.92, 1.0)}.get(biome, Color.WHITE)
		var dl_xf: Array = []
		var dl_cl: Array = []
		for pc2: Vector2i in (t["paths"] as Dictionary).keys():
			if rng.randf() < 0.28:
				var pd: Vector3 = _rand_in_cell(rng, pc2)
				var sd: float = rng.randf_range(1.0, 1.6)
				dl_xf.append(_xf(pd + Vector3(0, 0.02, 0), rng.randf() * TAU, Vector3(sd, sd, sd)))
				var dv: float = rng.randf_range(0.55, 0.72)
				dl_cl.append(Color(dv, dv, dv) * dl_tint)
		_multi_kit(root, "Dalles", [Adv3DKit.mesh("RockPath_Round_Small_1"), Adv3DKit.mesh("RockPath_Round_Small_2"), Adv3DKit.mesh("RockPath_Square_Small_1"), Adv3DKit.mesh("RockPath_Square_Small_2")], dl_xf, dl_cl, 1.0)
		if biome in ["Forêt", "Vents", "Marées"]:       # V143 : les Brumes gardent des fleurs pâles (plus les bouquets jaunes et roses du kit)
			var fk_xf: Array = []
			var fk_cl: Array = []
			for i4: int in range(0, flower_xf.size(), 4):
				fk_xf.append(flower_xf[i4])
				fk_cl.append(Color.WHITE)
			_multi_kit(root, "Fleurs", [Adv3DKit.mesh("Flower_3_Group"), Adv3DKit.mesh("Flower_4_Group")], fk_xf, fk_cl, 0.6)
		else:
			_multi(root, "Fleurs", Adv3DMeshes.flower(), flower_xf, flower_cl, Adv3DMeshes.foliage_material(0.7, 0.7))
		_multi_kit(root, "Champignons", [Adv3DKit.mesh("Mushroom_Common")], mush_xf, mush_cl, 0.9)
		_multi_kit(root, "Cailloux", [Adv3DKit.mesh("Pebble_Round_1"), Adv3DKit.mesh("Pebble_Round_2"), Adv3DKit.mesh("Pebble_Square_1"), Adv3DKit.mesh("Pebble_Square_2")], pebble_xf, pebble_cl, 3.2)
	else:
		_multi(root, "Fleurs", Adv3DMeshes.flower(), flower_xf, flower_cl, Adv3DMeshes.foliage_material(0.7, 0.7))
		_multi(root, "Champignons", Adv3DMeshes.mushroom(), mush_xf, mush_cl, Adv3DMeshes.solid_material(true, true))
		_multi(root, "Cailloux", Adv3DMeshes.rock(dry), pebble_xf, pebble_cl, Adv3DMeshes.solid_material(true, true))


# ── Mares animées (non franchissables en leur centre, comme un arbre) ──────

const POND_SHADER := """
shader_type spatial;
render_mode specular_disabled, cull_disabled, depth_draw_opaque;
uniform vec3 shallow : source_color = vec3(0.3, 0.62, 0.62);
uniform vec3 deep : source_color = vec3(0.1, 0.32, 0.38);
varying vec3 wpos;
varying float rim;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rim = COLOR.r;
}
void fragment() {
	float rip = sin(length(fract(wpos.xz / 6.0) * 6.0 - 3.0) * 6.0 - TIME * 2.2) * 0.5 + 0.5;
	float wave = sin(wpos.x * 2.3 + TIME * 1.4) * sin(wpos.z * 2.1 - TIME * 1.1);
	vec3 col = mix(deep, shallow, rim * 0.85 + 0.15);
	col += vec3(0.10, 0.12, 0.12) * smoothstep(0.55, 0.95, wave) * (1.0 - rim * 0.5);
	col += vec3(0.06) * rip * (1.0 - rim);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.82, 0.92, 1.0), fres * 0.45);
	// scintillements : petits points de lumière qui s'allument et s'éteignent
	vec2 gc = floor(wpos.xz * 7.0);
	float gh = fract(sin(dot(gc, vec2(12.9898, 78.233))) * 43758.5453);
	float tw = pow(max(0.0, sin(TIME * (1.2 + gh * 2.0) + gh * 40.0)), 14.0);
	vec2 gf = fract(wpos.xz * 7.0) - 0.5;
	float glint = step(0.82, gh) * tw * smoothstep(0.32, 0.05, length(gf)) * (1.0 - rim * 0.6);
	ALBEDO = col;
	EMISSION = col * 0.10 + vec3(1.0, 0.98, 0.9) * glint * 1.3;
	ROUGHNESS = 0.18;
	ALPHA = mix(0.85, 0.6, rim);
}
"""


## Mares : 1 à 6 par zone, sur des cases calmes (hors sentiers, lieux, portes, bords) ; berge de boue,
## roseaux et nénuphars. Les cases choisies sont notées dans t["ponds"] (praticabilité).
static func _build_water(root: Node3D, zone_id: String, t: Dictionary, biome: String) -> void:
	if not WATER.has(biome):
		t["ponds"] = {}
		return
	var size: Vector2i = t["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 1717
	var edge: Dictionary = {}
	for e: Vector2i in _edge_cells(t):
		edge[e] = true
	var busy: Dictionary = {}
	for k: Vector2i in (t["pois"] as Array):
		busy[k] = true
	for g: Vector2i in (t["gates"] as Array):
		busy[g] = true
	busy[t["start"]] = true
	var cands: Array[Vector2i] = []
	for cy: int in range(1, size.y - 1):
		for cx: int in range(1, size.x - 1):
			var c := Vector2i(cx, cy)
			if (t["voids"] as Dictionary).has(c) or (t["obstacles"] as Dictionary).has(c) or (t["paths"] as Dictionary).has(c) or edge.has(c) or busy.has(c):
				continue
			var near_busy := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if busy.has(c + d) or (t["paths"] as Dictionary).has(c + d):
					near_busy = true
			if not near_busy:
				cands.append(c)
	var want: int = clampi(cands.size() / 14, 1, 6) if biome != "Désert" else mini(1, cands.size())
	var ponds: Dictionary = {}
	var cols: Array = WATER[biome]
	var sh := Shader.new()
	sh.code = POND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("shallow", cols[0])
	mat.set_shader_parameter("deep", cols[1])
	var lily: bool = biome in ["Forêt", "Brumes"]
	var reed_xf: Array = []
	var reed_cl: Array = []
	var pad_xf: Array = []
	var pad_cl: Array = []
	while ponds.size() < want and not cands.is_empty():
		var c2: Vector2i = cands.pop_at(rng.randi_range(0, cands.size() - 1))
		var far := true
		for p0: Vector2i in ponds.keys():
			if absi(p0.x - c2.x) + absi(p0.y - c2.y) < 3:
				far = false
		if not far:
			continue
		ponds[c2] = true
		var ctr := Vector3((float(c2.x) + 0.5) * CELL, 0.0, (float(c2.y) + 0.5) * CELL)
		var hmax: float = -INF
		var hmin: float = INF
		for o: Vector2 in [Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(-1.2, 1.2), Vector2(1.2, 1.2), Vector2.ZERO]:
			var hh: float = height_at(ctr.x + o.x, ctr.z + o.y)
			hmax = maxf(hmax, hh)
			hmin = minf(hmin, hh)
		ctr.y = (hmax + hmin) * 0.5 + 0.03
		var rad: float = rng.randf_range(1.05, 1.3)
		root.add_child(_pond_mesh(ctr, rad, rng, mat, (palette(biome)["path"] as Color).darkened(0.35)))
		for i: int in range(7):
			var a: float = rng.randf() * TAU
			var pr := Vector3(ctr.x + cos(a) * rad * 0.98, 0.0, ctr.z + sin(a) * rad * 0.98)
			pr.y = height_at(pr.x, pr.z)
			var s: float = rng.randf_range(1.1, 1.8)
			reed_xf.append(_xf(pr, rng.randf() * TAU, Vector3(s * 0.8, s * 1.4, s * 0.8)))
			reed_cl.append(Color(0.80, 0.95, 0.70) if biome != "Brumes" else Color(0.70, 0.82, 0.66))
		if lily:
			for j: int in range(rng.randi_range(2, 4)):
				var a2: float = rng.randf() * TAU
				var r2: float = rng.randf_range(0.2, rad * 0.7)
				pad_xf.append(_xf(Vector3(ctr.x + cos(a2) * r2, ctr.y + 0.02, ctr.z + sin(a2) * r2), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.3)))
				pad_cl.append(Color.WHITE)
	t["ponds"] = ponds
	_multi(root, "Roseaux", Adv3DMeshes.tuft(), reed_xf, reed_cl, Adv3DMeshes.foliage_material(0.6, 0.6))
	_multi(root, "Nenuphars", _lily_pad(), pad_xf, pad_cl, Adv3DMeshes.solid_material(true))


## Disque d'eau irrégulier (couleur de sommet r = 0 au centre, 1 au bord) + berge de boue.
static func _pond_mesh(ctr: Vector3, rad: float, rng: RandomNumberGenerator, mat: Material, mud: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "Mare"
	n.position = ctr
	var segs: int = 18
	var ring: Array[Vector3] = []
	for i: int in range(segs):
		var a: float = float(i) / float(segs) * TAU
		var rr: float = rad * rng.randf_range(0.86, 1.08)
		ring.append(Vector3(cos(a) * rr, 0.0, sin(a) * rr * rng.randf_range(0.85, 1.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i2: int in range(segs):
		var j: int = (i2 + 1) % segs
		for e: Array in [[Vector3.ZERO, 0.0], [ring[j], 1.0], [ring[i2], 1.0]]:
			st.set_color(Color(e[1], 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(e[0])
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(water)
	var sb := SurfaceTool.new()
	sb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i3: int in range(segs):
		var k: int = (i3 + 1) % segs
		var a0: Vector3 = ring[i3] * 0.85 + Vector3(0, -0.02, 0)
		var a1: Vector3 = ring[k] * 0.85 + Vector3(0, -0.02, 0)
		var b0: Vector3 = ring[i3] * 1.22 + Vector3(0, -0.06, 0)
		var b1: Vector3 = ring[k] * 1.22 + Vector3(0, -0.06, 0)
		for v: Vector3 in [a0, a1, b1, a0, b1, b0]:
			sb.set_color(mud)
			sb.set_normal(Vector3.UP)
			sb.add_vertex(v)
	var bank := MeshInstance3D.new()
	bank.mesh = sb.commit()
	bank.material_override = Adv3DMeshes.solid_material(true)
	n.add_child(bank)
	return n


static func _lily_pad() -> Mesh:
	return Adv3DMeshes._cached("lily_pad", func() -> Mesh:
		var st := Adv3DMeshes._begin()
		var r := Adv3DMeshes._rng(1919)
		Adv3DMeshes.add_blob(st, Vector3.ZERO, Vector3(0.22, 0.012, 0.22), 9, 2, Color(0.20, 0.46, 0.18), Color(0.36, 0.64, 0.26), r, 0.0)
		Adv3DMeshes.add_blob(st, Vector3(0.05, 0.03, 0.04), Vector3(0.05, 0.035, 0.05), 6, 3, Color(0.95, 0.80, 0.86), Color(1.0, 0.92, 0.96), r, 0.0)
		return st.commit())


static func _rand_in_cell(rng: RandomNumberGenerator, c: Vector2i) -> Vector3:
	var p := Vector3((float(c.x) + rng.randf_range(0.08, 0.92)) * CELL, 0.0, (float(c.y) + rng.randf_range(0.08, 0.92)) * CELL)
	p.y = height_at(p.x, p.z)
	return p


static func _xf(pos: Vector3, yaw: float, scl: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP, yaw).scaled(scl)
	return Transform3D(b, pos)


## Décors de sol nombreux et petits : découpés en carrés de CHUNK mètres (MultiMesh par carré) pour que
## le moteur ne dessine que ceux qui sont dans le champ de la caméra et pas trop loin.
const CHUNK := 15.0
const CHUNKED := ["Chaumieres", "Epis", "Dalles", "Herbes", "HerbesProches", "HerbesKit", "Fleurs", "Champignons", "Cailloux", "Roseaux", "Buissons", "Nenuphars", "Feuillus", "Pins"]


static func _multi(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array, colors: Array, mat: Material) -> void:
	if xforms.is_empty():
		return
	if node_name.split("_")[0] in CHUNKED or node_name.begins_with("SolNation_"):
		var groups: Dictionary = {}
		var keep: float = GfxQuality.density() if node_name == "Herbes" else 1.0
		for i: int in range(xforms.size()):
			if keep < 1.0 and float(i % 100) >= keep * 100.0:
				continue
			var o: Vector3 = (xforms[i] as Transform3D).origin
			var key := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
			if not groups.has(key):
				groups[key] = [[], []]
			(groups[key][0] as Array).append(xforms[i])
			(groups[key][1] as Array).append(colors[i])
		var vis_end: float = 42.0 if GfxQuality.low() else 60.0
		if node_name == "HerbesProches":
			vis_end = NEAR_GRASS_RANGE          # V132 : herbe rase, seulement autour du joueur
		for k: Vector2i in groups.keys():
			var mmi: MultiMeshInstance3D = _multi_one(parent, "%s_%d_%d" % [node_name, k.x, k.y], mesh, groups[k][0], groups[k][1], mat)
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 6.0
		return
	_multi_one(parent, node_name, mesh, xforms, colors, mat)


static func _multi_one(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array, colors: Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (Adv3DMeshes.real_shadows and _casts_shadow(node_name)) \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


## V87 : décor du Nature MegaKit — les instances sont réparties entre les variantes du modèle (mise à l'échelle k).
static func _multi_kit(parent: Node3D, node_name: String, models: Array, xforms: Array, colors: Array, k: float) -> void:
	var n: int = models.size()
	if n == 0 or xforms.is_empty():
		return
	var xs: Array = []
	var cs: Array = []
	for j: int in range(n):
		xs.append([])
		cs.append([])
	for i: int in range(xforms.size()):
		var j: int = i % n
		(xs[j] as Array).append((xforms[i] as Transform3D).scaled_local(Vector3(k, k, k)))
		(cs[j] as Array).append(colors[i])
	for j: int in range(n):
		_multi(parent, "%s_%d" % [node_name, j], models[j], xs[j], cs[j], null)


## V85 : seuls les gros décors projettent l'ombre du soleil (pas l'herbe, les fleurs, les cailloux).
static func _casts_shadow(node_name: String) -> bool:
	for pre: String in ["Chaumieres", "Pins", "Feuillus", "Bouleaux", "Palmiers", "Rochers", "Cactus", "Souches", "Cristaux", "Piliers", "Buissons", "Nation_", "Ruines_arch", "Ruines_col", "Ruines_wall", "Ruines_slabs"]:
		if node_name.begins_with(pre):
			return true
	return false


# ══════════════════════════════════════════════════════════════════════
#  Ciel : nuages qui dérivent autour et sous l'île
# ══════════════════════════════════════════════════════════════════════

## Nuages (MeshInstance3D) autour de l'île ; chacun porte meta « speed » (m/s) pour la dérive.
static func make_clouds(size: Vector2i, seed_v: int, low: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "Nuages"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED   # évite les taches noires (NaN) sur GPU mobiles
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.92)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var w: float = float(size.x) * CELL
	var d: float = float(size.y) * CELL
	for i: int in range(18):
		var m := MeshInstance3D.new()
		m.mesh = Adv3DMeshes.cloud()
		m.material_override = mat
		var below: bool = i < 12 and low
		if i < 12 and not low:
			continue
		var x: float = rng.randf_range(-w * 0.7, w * 1.7)
		var z: float = rng.randf_range(-d * 0.7, d * 1.7)
		var y: float = rng.randf_range(-16.0, -7.0) if below else rng.randf_range(16.0, 30.0)
		# les nuages du dessus restent à distance de l'île pour ne jamais gêner la vue
		if not below:
			if x > -w * 0.1 and x < w * 1.1 and z > -d * 0.1 and z < d * 1.1:
				x += w * 1.6
		m.position = Vector3(x, y, z)
		var sc: float = rng.randf_range(1.2, 2.6)
		m.scale = Vector3(sc, sc * 0.8, sc)
		m.rotation.y = rng.randf() * TAU
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("speed", rng.randf_range(0.35, 0.9))
		root.add_child(m)
	root.set_meta("min_x", -w * 0.9)
	root.set_meta("max_x", w * 1.9)
	return root


# ══════════════════════════════════════════════════════════════════════
#  Océan sous l'île (Marées)
# ══════════════════════════════════════════════════════════════════════

const SEA_SHADER := """
shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform vec3 shallow : source_color = vec3(0.20, 0.72, 0.78);
uniform vec3 deep : source_color = vec3(0.04, 0.30, 0.52);
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(w.x * 0.11 + TIME * 0.7) * 0.35 + cos(w.z * 0.09 + TIME * 0.55) * 0.3 + sin((w.x + w.z) * 0.21 + TIME * 1.3) * 0.12;
	VERTEX.y += h;
	wpos = w;
}
void fragment() {
	float r = sin(wpos.x * 0.35 + TIME * 1.1) * sin(wpos.z * 0.31 - TIME * 0.9);
	float crest = smoothstep(0.72, 0.98, r);
	float far = clamp(length(VERTEX) / 140.0, 0.0, 1.0);
	vec3 col = mix(shallow, deep, 0.35 + 0.45 * far);
	col = mix(col, vec3(0.92, 0.98, 1.0), crest * 0.55 * (1.0 - far));
	ALBEDO = col;
	EMISSION = col * 0.12;
	ROUGHNESS = 0.35;
}
"""


## Mer qui ondule sous l'île (Nation des Marées) : un seul plan subdivisé, vagues dans le shader.
static func make_sea(size: Vector2i) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(420.0, 420.0)
	pm.subdivide_width = 48
	pm.subdivide_depth = 48
	var sh := Shader.new()
	sh.code = SEA_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "Ocean"
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(float(size.x) * CELL * 0.5, -10.5, float(size.y) * CELL * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ══════════════════════════════════════════════════════════════════════
#  Îlots flottants lointains (décor du ciel)
# ══════════════════════════════════════════════════════════════════════

## Quelques îlots à l'horizon ; chacun porte meta « base_y » / « phase » pour flotter doucement.
static func make_islets(size: Vector2i, biome: String, seed_v: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Ilots"
	var pal: Dictionary = palette(biome)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 99
	var w: float = float(size.x) * CELL
	var d: float = float(size.y) * CELL
	var top: Color = (pal["ground"] as Array)[0]
	var rock: Color = (pal["cliff_top"] as Color).lerp(pal["cliff_bot"], 0.2)
	var mat: ShaderMaterial = Adv3DMeshes.solid_material(true)
	var foliage: ShaderMaterial = Adv3DMeshes.foliage_material(0.12)
	var count: int = 9
	for i: int in range(count):
		var ang: float = float(i) / float(count) * TAU + rng.randf_range(-0.2, 0.2)
		var dist: float = maxf(w, d) * rng.randf_range(0.85, 1.25) + 18.0
		var n := Node3D.new()
		var cx: float = w * 0.5 + cos(ang) * dist
		var cz: float = d * 0.5 + sin(ang) * dist
		var by: float = rng.randf_range(-6.0, 9.0)
		n.position = Vector3(cx, by, cz)
		var sc: float = rng.randf_range(3.5, 8.0)
		n.scale = Vector3(sc, sc, sc)
		n.rotation.y = rng.randf() * TAU
		var body := MeshInstance3D.new()
		body.mesh = Adv3DMeshes.islet(top, rock)
		body.material_override = mat
		n.add_child(body)
		# un arbre (ou un cactus / pin) sur la plupart des îlots
		if rng.randf() < 0.8:
			var tree := MeshInstance3D.new()
			var ninf: Dictionary = Nations.info(biome) if Nations.is_new(biome) else {}
			if not ninf.is_empty() and Adv3DNationMeshes.has(String(ninf.get("obs_tree", ""))):
				tree.mesh = Adv3DNationMeshes.mesh_for(String(ninf["obs_tree"]))
				tree.material_override = Adv3DNationMeshes.glow_material()
			elif biome == "Désert":
				tree.mesh = Adv3DMeshes.cactus()
				tree.material_override = mat
			elif biome == "Montagne":
				tree.mesh = Adv3DMeshes.pine(true)
				tree.material_override = foliage
			else:
				tree.mesh = Adv3DMeshes.broadleaf() if rng.randf() < 0.6 else Adv3DMeshes.birch()
				tree.material_override = foliage
			tree.position = Vector3(rng.randf_range(-0.3, 0.3), 0.2, rng.randf_range(-0.3, 0.3))
			tree.scale = Vector3.ONE * 0.22
			n.add_child(tree)
		n.set_meta("base_y", by)
		n.set_meta("phase", rng.randf() * TAU)
		root.add_child(n)
	return root
