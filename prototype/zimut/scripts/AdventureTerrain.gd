class_name AdventureTerrain
extends RefCounted
## AdventureTerrain.gd — Terrain d'une zone d'Aventure (logique pure, sans rendu).
##
## Le catalogue officiel (ProgressionManager.ADVENTURE_ZONES / ADVENTURE_POIS) ne
## décrit que la taille de la zone, son départ et ses lieux. Ce script en déduit,
## de façon DÉTERMINISTE (même zone = même terrain, d'une partie à l'autre) :
##   • des obstacles de décor (arbres, rochers, pins, cactus…) qui bloquent le passage ;
##   • les sentiers qui relient le départ à chaque lieu (dessinés au sol) ;
##   • le plus court chemin entre deux cases (déplacement par appui sur une case).
##   • les portes vers les cartes voisines (milieu des bords) et les sentiers qui y mènent ;
##   • le biome de chaque case (cartes de lisière : un biome voisin déborde sur un côté).
## Garanties : jamais d'obstacle sur le départ, un lieu, une porte ou un sentier, et
## chaque lieu et chaque porte reste accessible depuis le départ.

const OBSTACLE_RATIO := 0.16

## Décors bloquants et décors de sol (non bloquants) par biome — noms de BattleScenery.draw_prop.
const OBSTACLES := {
	"Forêt": ["tree", "tree", "big_tree", "rock", "hedge", "stump"],
	"Montagne": ["pine", "pine", "rock_snow", "crystal", "pine", "rock_snow"],
	"Désert": ["cactus", "sand_pillar", "palm", "rock", "cactus", "jar"],
	"Donjon": ["stone_pillar", "rubble", "crate", "torch", "rubble", "banner"],
}
const GROUND_DECOR := {
	"Forêt": ["flowers", "grass", "mushrooms", "grass", "reeds"],
	"Montagne": ["snow_mound", "grass", "log", "stakes"],
	"Désert": ["dry_grass", "bones", "dry_grass", "log"],
	"Donjon": ["bones", "chains", "rubble"],
}

static var _cache: Dictionary = {}
static var _water_cache: Dictionary = {}
## Biomes sans rivière (le Plateau des Vents flotte dans le ciel).
const NO_RIVER := ["Vents"]
## Villages : cartes assez grandes seulement ; nombre, rayon, maisons et grands bâtiments par village.
const VILLAGE_MIN_W := 30
const VILLAGE_COUNT := 5
const VILLAGE_R := 5
const VILLAGE_HOUSES := 16
const VILLAGE_GRANDS := 4
const VILLAGE_GAP := 15.0
## Pas de monstre en ville ni à ses portes : un combat déclenché ici aurait les maisons dans l'aire de combat.
const TOWN_SAFE_R := VILLAGE_R + 4.0


## Case dans une ville ou à ses abords immédiats (aucun monstre n'y apparaît ni n'y flâne).
static func in_town(zone_id: String, p: Vector2i) -> bool:
	for v: Vector2i in (zone_terrain(zone_id).get("villages", []) as Array):
		if Vector2(p).distance_to(Vector2(v)) <= TOWN_SAFE_R:
			return true
	return false


## Obstacles bloquants d'un biome (les nations utilisent leurs propres décors).
## Autoload ProgressionManager, résolu à l'exécution : un identifiant global ne compile pas quand un
## script (test headless) charge ce fichier avant que les autoloads n'existent.
static func _pm() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("ProgressionManager")


static func _obstacles_for(biome: String) -> Array:
	if SpriteDecor.active(biome):
		return SpriteDecor.OBSTACLES
	if Nations.is_new(biome):
		var inf: Dictionary = Nations.info(biome)
		return [inf["obs_tree"], inf["obs_tree"], inf["obs_rock"], inf["obs_rock"], inf["obs_tree"]]
	return OBSTACLES.get(biome, OBSTACLES["Forêt"])


## Décors de sol (non bloquants) d'un biome.
static func _ground_for(biome: String) -> Array:
	if SpriteDecor.active(biome):
		return SpriteDecor.GROUND
	if Nations.is_new(biome):
		var out: Array = []
		for e: Array in Nations.info(biome).get("props", []):
			var k: String = String(e[0])
			if k in ["glow_orb", "fog_puff", "cloud_puff", "shell_big", "coral", "driftwood", "bones", "rubble", "smoke_vent", "thorn_bush", "stalagmite", "feather_banner", "mushroom_big"]:
				out.append(k)
		return out if not out.is_empty() else ["bones"]
	return GROUND_DECOR.get(biome, GROUND_DECOR["Forêt"])


## Trouvailles cachées d'une zone (déterministes) : { Vector2i : kind } avec kind ∈ herb | gold | relic.
static func finds_of(zone_id: String) -> Dictionary:
	var t: Dictionary = zone_terrain(zone_id)
	var size: Vector2i = t["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 777
	var out: Dictionary = {}
	var kinds: Array = ["herb", "gold", "herb", "relic", "gold", "herb", "herb", "relic", "gold", "herb"]
	var guard: int = 0
	while out.size() < kinds.size() and guard < 300:
		guard += 1
		var c := Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
		if (t["voids"] as Dictionary).has(c) or (t["obstacles"] as Dictionary).has(c) or (t["pois"] as Array).has(c) or (t["gates"] as Array).has(c) or c == t["start"] or out.has(c):
			continue
		# dispersées : pas deux trouvailles voisines
		var near: bool = false
		for o: Vector2i in out.keys():
			if absi(o.x - c.x) + absi(o.y - c.y) < 3:
				near = true
		if near:
			continue
		out[c] = kinds[out.size()]
	return out

const DIRS := {"N": Vector2i(0, -1), "E": Vector2i(1, 0), "S": Vector2i(0, 1), "W": Vector2i(-1, 0)}


# ── Monde en grille (logique pure, utilisée aussi par ProgressionManager) ──
static func grid_of(zone_id: String) -> Vector2i:
	var g: Array = _pm().ADVENTURE_ZONES.get(zone_id, {}).get("grid", [0, 0])
	return Vector2i(int(g[0]), int(g[1]))


## Carte voisine dans une direction ("" si le bord donne sur le vide).
static func neighbor(zone_id: String, dir: String) -> String:
	var target: Vector2i = grid_of(zone_id) + DIRS.get(dir, Vector2i.ZERO)
	for other: String in _pm().ADVENTURE_ZONES.keys():
		if other != zone_id and grid_of(other) == target:
			return other
	return ""


## Case de la porte d'un bord : milieu du côté (axe x de la grille = est/ouest).
static func gate_cell(zone_id: String, dir: String) -> Vector2i:
	var sz: Array = _pm().ADVENTURE_ZONES.get(zone_id, {}).get("size", [14, 10])
	var w: int = int(sz[0])
	var h: int = int(sz[1])
	match dir:
		"N": return Vector2i(w / 2, 0)
		"S": return Vector2i(w / 2, h - 1)
		"W": return Vector2i(0, h / 2)
		_: return Vector2i(w - 1, h / 2)


## Portes d'une carte : { Vector2i : {"dir", "to"} }.
static func gates_of(zone_id: String) -> Dictionary:
	var out: Dictionary = {}
	if not BoardArt.def(zone_id).is_empty():
		return out          # V83 : une planche illustrée n'a pas de portes (voyage par la carte du monde)
	for dir: String in DIRS.keys():
		var to: String = neighbor(zone_id, dir)
		if to != "":
			out[gate_cell(zone_id, dir)] = {"dir": dir, "to": to}
	return out


## V47 : contour irrégulier. Cases « hors île » d'une zone (méta "shape" de ADVENTURE_ZONES).
## Elles sont infranchissables et non dessinées. Les deux bords de façade (dernière ligne
## et dernière colonne, où est dessinée la falaise) restent pleins ; les portes, le départ,
## les lieux et leurs abords ne sont jamais coupés. Déterministe (même zone = même contour).
static func voids_of(zone_id: String) -> Dictionary:
	var meta: Dictionary = _pm().ADVENTURE_ZONES.get(zone_id, {})
	var out: Dictionary = {}
	var shape: String = String(meta.get("shape", ""))
	if shape == "":
		return out
	var sz: Array = meta.get("size", [14, 10])
	var w: int = int(sz[0])
	var h: int = int(sz[1])
	var st: Array = meta.get("start", [1, 3])
	var keep: Array[Vector2i] = [Vector2i(int(st[0]), int(st[1]))]
	for k: String in _pm().pois_of(zone_id).keys():
		keep.append(parse(k))
	for g: Vector2i in gates_of(zone_id).keys():
		keep.append(g)
	# Portes possibles (même sans voisin) : on garde leurs abords libres par prudence.
	for dir: String in DIRS.keys():
		keep.append(gate_cell(zone_id, dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 2026
	var cuts: Array[Vector2i] = []
	# Coin nord (0,0) : morsure en escalier.
	var depth_n: int = rng.randi_range(4, 6)
	for y: int in range(h):
		for x: int in range(w):
			if x + y < depth_n - 1:
				cuts.append(Vector2i(x, y))
	# Coins ouest-sud et nord-est : morsures plus courtes, bords du fond uniquement.
	var depth_w: int = rng.randi_range(3, 4)
	for i: int in range(depth_w):
		for j: int in range(depth_w - i):
			cuts.append(Vector2i(j, h - 2 - i))      # coin sud-ouest (hors dernière ligne)
			cuts.append(Vector2i(w - 2 - i, j))      # coin nord-est (hors dernière colonne)
	# Anse sur le bord nord et sur le bord ouest (loin des portes).
	var nx: int = rng.randi_range(3, maxi(3, w / 2 - 4))
	cuts.append_array([Vector2i(nx, 0), Vector2i(nx + 1, 0), Vector2i(nx + 1, 1)])
	var wy: int = rng.randi_range(h / 2 + 3, maxi(h / 2 + 3, h - 4))
	cuts.append_array([Vector2i(0, wy), Vector2i(0, wy + 1), Vector2i(1, wy)])
	# Ravin intérieur : une faille de 7 cases traversée par un pont de 2 cases au milieu.
	var rx: int = w * 2 / 3
	var ry: int = h / 3
	for dy: int in range(-3, 4):
		cuts.append(Vector2i(rx, ry + dy))
		cuts.append(Vector2i(rx + 1, ry + dy))
	cuts.erase(Vector2i(rx, ry))
	cuts.erase(Vector2i(rx + 1, ry))
	cuts.erase(Vector2i(rx, ry + 1))
	cuts.erase(Vector2i(rx + 1, ry + 1))
	# Petit étang au sud-ouest.
	var pond: Array[Vector2i] = [Vector2i(2, h - 4), Vector2i(3, h - 4), Vector2i(2, h - 3), Vector2i(3, h - 3)]
	cuts.append_array(pond)
	# Eau (vue Iso) : la faille et l'étang sont de l'eau ; plus une rivière qui se jette dans un lac.
	var biome: String = String(meta.get("biome", "Forêt"))
	var wet: Dictionary = {}
	var bridges: Array = []
	if not NO_RIVER.has(biome):
		for dy2: int in range(-3, 4):
			for dx2: int in [0, 1]:
				if dy2 != 0 and dy2 != 1:
					wet[Vector2i(rx + dx2, ry + dy2)] = true
		for pc: Vector2i in pond:
			wet[pc] = true
		# plusieurs tracés essayés : on garde celui qui frôle le moins de lieux (sinon rivière trouée)
		var river: Dictionary = {}
		var best_hits: int = 1 << 20
		for attempt: int in range(16):
			var cand: Dictionary = _river(w, h, absi(zone_id.hash()) + 5150 + attempt * 7919)
			var hits: int = 0
			for rc0: Vector2i in (cand["water"] as Dictionary).keys():
				for kp0: Vector2i in keep:
					if absi(kp0.x - rc0.x) + absi(kp0.y - rc0.y) <= 1:
						hits += 1
						break
			if hits < best_hits:
				best_hits = hits
				river = cand
			if hits == 0:
				break
		for rc: Vector2i in (river["water"] as Dictionary).keys():
			wet[rc] = true
			cuts.append(rc)
		bridges.append_array(river["bridges"])
	for c: Vector2i in cuts:
		if c.x < 0 or c.y < 0 or c.x >= w - 1 or c.y >= h - 1:
			continue
		var protected_cell: bool = false
		var guard_r: int = 1 if wet.has(c) else 2
		for kp: Vector2i in keep:
			if absi(kp.x - c.x) + absi(kp.y - c.y) <= guard_r:
				protected_cell = true
				break
		if not protected_cell:
			out[c] = "eau" if wet.has(c) else true
	# Sécurité : seules les cases reliées au départ restent jouables ; une poche isolée par les
	# coupes devient « hors île ». Si un lieu ou une porte était isolé, on renonce au contour.
	var reach: Dictionary = _reachable(Vector2i(w, h), out, keep[0])
	for y: int in range(h):
		for x: int in range(w):
			var c2 := Vector2i(x, y)
			if not out.has(c2) and not reach.has(c2):
				out[c2] = true
	for kp2: Vector2i in keep:
		if out.has(kp2):
			_water_cache[zone_id] = []
			return {}
	# Les protections des lieux peuvent avoir rogné la rivière après _river.
	# Vérifier le tracé définitif, sans jamais inonder un ancien passage.
	var kept: Array = []
	# La faille a deux voies contiguës, à valider ensemble sur leurs bords extérieurs.
	if not NO_RIVER.has(biome) and _span_clear(out, reach, keep, Vector2i(rx, ry), Vector2i.RIGHT, 2):
		for y: int in [ry, ry + 1]:
			kept.append({"cells": [Vector2i(rx, y), Vector2i(rx + 1, y)], "dir": "x"})
	# Partir du lac, où les tronçons rectilignes sont les plus rares.
	bridges.reverse()
	for b: Dictionary in bridges:
		var axis := Vector2i.RIGHT if b["dir"] == "x" else Vector2i.DOWN
		var first: Vector2i = b["cells"][0]
		var side := Vector2i(axis.y, axis.x)
		if _span_clear(out, reach, keep, first, axis, 1):
			kept.append(b)
			continue
		# Chercher le tronçon droit le plus proche dans le même méandre.
		var best := Vector2i(-1, -1)
		var distance := 1 << 20
		for along: int in range(-6, 7):
			for across: int in range(-3, 4):
				var c := first + side * along + axis * across
				var d := c.distance_squared_to(first)
				if d >= distance:
					continue
				if not _span_clear(out, reach, keep, c, axis, 1, true):
					continue
				best = c
				distance = d
		if best.x >= 0:
			out.erase(best)
			out.erase(best + axis)
			kept.append({"cells": [best, best + axis], "dir": b["dir"]})
	_water_cache[zone_id] = kept
	return out


## Deux berges accessibles et toute la largeur du lit en eau en amont et en aval.
static func _span_clear(voids: Dictionary, reach: Dictionary, keep: Array[Vector2i],
		first: Vector2i, axis: Vector2i, rows: int, relocating: bool = false) -> bool:
	var side := Vector2i(axis.y, axis.x)
	for c: Vector2i in [first, first + axis]:
		if str(voids.get(c - side, "")) != "eau" or str(voids.get(c + side * rows, "")) != "eau":
			return false
	for row: int in range(rows):
		var a := first + side * row
		for k: int in range(-1, 3):
			var c := a + axis * k
			if c in keep:
				return false
			if relocating and k in [0, 1]:
				if str(voids.get(c, "")) != "eau":
					return false
			elif not reach.has(c):
				return false
	return true


## Centres des villages : des lieux bien répartis (le plus central d'abord, puis le plus éloigné des déjà pris),
## loin du départ et des bords.
static func _village_centers(size: Vector2i, pois: Array[Vector2i], start: Vector2i, voids: Dictionary) -> Array:
	var cand: Array[Vector2i] = []
	for p: Vector2i in pois:
		if p.x >= 4 and p.y >= 4 and p.x <= size.x - 5 and p.y <= size.y - 5 and p.distance_to(Vector2(start)) > 6.0:
			var wet: int = 0
			for dy: int in range(-3, 4):
				for dx: int in range(-3, 4):
					wet += 1 if voids.has(p + Vector2i(dx, dy)) else 0
			if wet < 6:
				cand.append(p)
	var out: Array = []
	if cand.is_empty():
		return out
	var mid := Vector2(size) * 0.5
	var first: Vector2i = cand[0]
	for c: Vector2i in cand:
		if Vector2(c).distance_to(mid) < Vector2(first).distance_to(mid):
			first = c
	out.append(first)
	while out.size() < VILLAGE_COUNT:
		var best := Vector2i(-1, -1)
		var bd: float = VILLAGE_GAP
		for c2: Vector2i in cand:
			var d: float = INF
			for o: Vector2i in out:
				d = minf(d, Vector2(c2).distance_to(Vector2(o)))
			if d > bd:
				bd = d
				best = c2
		if best.x < 0:
			break
		out.append(best)
	return out


## Ponts d'une zone (vue Iso) : [{cells: [Vector2i, …], dir: "x" | "y"}] — dir = sens de la traversée.
static func bridges_of(zone_id: String) -> Array:
	if not _water_cache.has(zone_id):
		voids_of(zone_id)
	return _water_cache.get(zone_id, [])


## Rivière de 2 cases de large partie d'un bord du fond (nord ou ouest), qui serpente vers l'intérieur et se
## jette dans un lac ; 3 ponts sur ses tronçons droits. Coordonnées « le long / en travers » puis transposées.
static func _river(w: int, h: int, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var vertical: bool = rng.randf() < 0.5          # nord -> sud (sinon ouest -> est)
	var span: int = h if vertical else w            # longueur disponible
	var cross: int = w if vertical else h
	var at := func(a: int, b: int) -> Vector2i: return Vector2i(b, a) if vertical else Vector2i(a, b)
	var water: Dictionary = {}
	var b0: int = rng.randi_range(int(cross * 0.28), int(cross * 0.55))
	var length: int = rng.randi_range(int(span * 0.50), int(span * 0.68))
	var cols: Array[int] = []
	var b: int = b0
	for a: int in range(length):
		var prev: int = b
		if a > 2 and rng.randf() < 0.30:
			b = clampi(b + (1 if rng.randf() < 0.5 else -1), 4, cross - 7)
		for k: int in [mini(prev, b), maxi(prev, b), maxi(prev, b) + 1]:
			water[at.call(a, k)] = true
		cols.append(b)
	# lac au bout
	var la: float = float(length) + 1.0
	var lb: float = float(b) + 0.5
	for a2: int in range(length - 2, length + 5):
		for b2: int in range(b - 4, b + 6):
			var d: float = Vector2(float(a2) - la, (float(b2) - lb) * 0.8).length()
			if d < 2.9 + sin(float(a2 * 3 + b2)) * 0.35:
				water[at.call(a2, b2)] = true
	# ponts : tronçons droits (même colonne avant et après), espacés
	var bridges: Array = []
	var last: int = -99
	for f: float in [0.22, 0.50, 0.78]:
		var target: int = int(float(length) * f)
		for off: int in [0, 1, -1, 2, -2, 3, -3]:
			var a3: int = target + off
			if a3 < 2 or a3 > length - 3 or a3 - last < 6:
				continue
			if cols[a3 - 1] == cols[a3] and cols[a3 + 1] == cols[a3]:
				var c1: Vector2i = at.call(a3, cols[a3])
				var c2: Vector2i = at.call(a3, cols[a3] + 1)
				water.erase(c1)
				water.erase(c2)
				bridges.append({"cells": [c1, c2], "dir": "x" if vertical else "y"})
				last = a3
				break
	return {"water": water, "bridges": bridges}


## Cases atteignables depuis `from` sans traverser `voids` : { Vector2i: true }.
static func _reachable(size: Vector2i, voids: Dictionary, from: Vector2i) -> Dictionary:
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if _inside(size, n) and not voids.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


static func key(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]


static func parse(k: String) -> Vector2i:
	var parts: PackedStringArray = k.split(",")
	if parts.size() < 2:
		return Vector2i(-1, -1)
	return Vector2i(int(parts[parts.size() - 2]), int(parts[parts.size() - 1]))


## Données de terrain d'une zone : { size, start, biome, obstacles {Vector2i: kind},
##   paths {Vector2i: true}, decor {Vector2i: kind}, pois [Vector2i], gates [Vector2i],
##   voids {Vector2i: true} (cases hors île, V47),
##   cell_biome {Vector2i: biome} (uniquement les cases d'un autre biome que la carte) }
## V83 : terrain d'une planche illustrée : cases jouables = masque, aucun décor généré.
static func _board_terrain(zone_id: String) -> Dictionary:
	var key: String = "board:%s:%d" % [BoardArt.file_stem(zone_id), BoardArt.rev]
	if _cache.has(key):
		return _cache[key]
	var meta: Dictionary = _pm().ADVENTURE_ZONES.get(zone_id, {})
	var pois: Array[Vector2i] = []
	for k: String in BoardArt.pois(zone_id).keys():
		pois.append(parse(k))
	var paths: Dictionary = {}
	var sz: Vector2i = BoardArt.size(zone_id)
	for y: int in range(sz.y):
		for x: int in range(sz.x):
			if BoardArt.walkable_cell(zone_id, Vector2i(x, y)):
				paths[Vector2i(x, y)] = true
	var obstacles: Dictionary = {}
	var decor: Dictionary = {}
	var heights: Dictionary = {}
	if BoardArt.is_iso(zone_id):
		# V106 : plateau isométrique — sentiers, arbres, décors et hauteurs viennent des données de la planche.
		var d: Dictionary = BoardArt.raw(zone_id)
		paths = {}
		for k: Variant in d.get("trail", []):
			paths[parse(String(k))] = true
		for k: String in (d.get("obstacles", {}) as Dictionary).keys():
			obstacles[parse(k)] = String(d["obstacles"][k])
		for k: String in (d.get("decor", {}) as Dictionary).keys():
			decor[parse(k)] = String(d["decor"][k])
		heights = BoardArt.heights(zone_id)
		# V117 : le diorama est un rendu : ses hauteurs servent à poser le héros sur le sol,
		# pas à bloquer la marche (une pente douce quantifiée y ferait de fausses falaises).
		if BoardArt.is_diorama(zone_id):
			heights = {}
	var out: Dictionary = {"size": sz, "start": BoardArt.start(zone_id), "biome": String(meta.get("biome", "Forêt")),
		"obstacles": obstacles, "paths": paths, "decor": decor, "pois": pois, "gates": [] as Array[Vector2i],
		"cell_biome": {}, "voids": BoardArt.voids(zone_id), "heights": heights}
	if bool(BoardArt.raw(zone_id).get("painted", false)):
		out["fine_walk"] = BoardArt.fine_walk(zone_id)      # île peinte (vue Iso) : marche au pixel près
	_cache[key] = out
	return out


static func zone_terrain(zone_id: String) -> Dictionary:
	if not BoardArt.def(zone_id).is_empty():
		return _board_terrain(zone_id)
	if _cache.has(zone_id):
		return _cache[zone_id]
	var meta: Dictionary = _pm().ADVENTURE_ZONES.get(zone_id, {})
	var sz: Array = meta.get("size", [14, 10])
	var size := Vector2i(int(sz[0]), int(sz[1]))
	var st: Array = meta.get("start", [1, 3])
	var start := Vector2i(int(st[0]), int(st[1]))
	var biome: String = String(meta.get("biome", "Forêt"))
	var pois: Array[Vector2i] = []
	for k: String in _pm().pois_of(zone_id).keys():
		pois.append(parse(k))
	var gates: Array[Vector2i] = []
	for g: Vector2i in gates_of(zone_id).keys():
		gates.append(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 4099
	var voids: Dictionary = voids_of(zone_id)

	# 0) Lisière : un biome voisin gagne un côté de la carte (bord irrégulier).
	var cell_biome: Dictionary = {}
	var blend: Dictionary = meta.get("blend", {})
	if not blend.is_empty():
		var other: String = String(blend.get("biome", biome))
		var side: String = String(blend.get("side", "N"))
		for y: int in range(size.y):
			for x: int in range(size.x):
				var fx: float = float(x) / float(maxi(1, size.x - 1))
				var fy: float = float(y) / float(maxi(1, size.y - 1))
				var t: float = {"N": 1.0 - fy, "S": fy, "W": 1.0 - fx, "E": fx}.get(side, 0.0)
				if t + rng.randf_range(-0.16, 0.16) > 0.58:
					cell_biome[Vector2i(x, y)] = other

	# Eau et ponts (V-iso) : pas d'obstacle sur un pont ni sur ses deux têtes.
	var bridges: Array = bridges_of(zone_id)
	var water: Dictionary = {}
	for vc: Vector2i in voids.keys():
		if str(voids[vc]) == "eau":
			water[vc] = true
	var bridge_clear: Dictionary = {}
	for br: Dictionary in bridges:
		var along := Vector2i(1, 0) if String(br["dir"]) == "x" else Vector2i(0, 1)
		for bc: Vector2i in br["cells"]:
			# Les toits débordent sur les cases voisines en projection isométrique.
			var side := Vector2i(along.y, along.x)
			for k: int in range(-2, 3):
				for offset: int in range(-1, 2):
					bridge_clear[bc + along * k + side * offset] = true

	# 1) Sentiers : réseau en arbre qui serpente de lieu en lieu (V142, voir _trail_network).
	var paths: Dictionary = _trail_network(size, voids, start, pois, gates, absi(zone_id.hash()) + 14200)

	# 2) Obstacles : bosquets aléatoires hors sentiers / lieux / départ / abords des portes.
	var obstacles: Dictionary = {}
	var gate_mouth: Dictionary = {}
	for g: Vector2i in gates:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			gate_mouth[g + d] = true
	var wanted: int = int(float(size.x * size.y) * OBSTACLE_RATIO)
	var guard: int = 0
	while obstacles.size() < wanted and guard < 1200:
		guard += 1
		var c := Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
		if voids.has(c) or paths.has(c) or gate_mouth.has(c) or pois.has(c) or gates.has(c) or obstacles.has(c) or bridge_clear.has(c) or c.distance_to(Vector2(start)) < 1.5:
			continue
		var kinds: Array = _obstacles_for(String(cell_biome.get(c, biome)))
		obstacles[c] = String(kinds[rng.randi_range(0, kinds.size() - 1)])
		# Bosquet : une case voisine de temps en temps
		if rng.randf() < 0.45:
			var n: Vector2i = c + [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][rng.randi_range(0, 3)]
			if _inside(size, n) and not voids.has(n) and not paths.has(n) and not gate_mouth.has(n) and not pois.has(n) and not gates.has(n) and not obstacles.has(n) and not bridge_clear.has(n) and n != start:
				var nk: Array = _obstacles_for(String(cell_biome.get(n, biome)))
				obstacles[n] = String(nk[rng.randi_range(0, nk.size() - 1)])

	# 2 bis) Villages : sur les grandes cartes, quelques lieux deviennent des villages — maisons (obstacles) en
	#        couronne autour de la place, rues laissées libres, quelques blocs 2 × 2 pour les grands bâtiments.
	var villages: Array = []
	if size.x >= VILLAGE_MIN_W:
		villages = _village_centers(size, pois, start, voids)
		var vrng := RandomNumberGenerator.new()
		vrng.seed = absi(zone_id.hash()) + 7717
		var blocked := func(c: Vector2i) -> bool:
			return not _inside(size, c) or voids.has(c) or paths.has(c) or gate_mouth.has(c) or pois.has(c) \
				or gates.has(c) or bridge_clear.has(c) or c.distance_to(Vector2(start)) < 2.5
		for v: Vector2i in villages:
			var houses: Dictionary = {}
			# grands bâtiments : blocs 2 × 2 à la périphérie de la place
			var n_grand: int = 0
			for o: Vector2i in [Vector2i(-4, -4), Vector2i(2, -5), Vector2i(-5, 1), Vector2i(3, 2), Vector2i(-2, 3), Vector2i(-1, -6)]:
				if n_grand >= VILLAGE_GRANDS:
					break
				var a: Vector2i = v + o
				var ok: bool = true
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					ok = ok and not blocked.call(a + k)
				if ok:
					for k2: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						obstacles[a + k2] = String(_obstacles_for(biome)[0])
						houses[a + k2] = true
					n_grand += 1
			# maisons : une case sur deux environ, jamais collées entre elles, la place (rayon 1) reste libre
			var ring: Array = []
			for dy: int in range(-VILLAGE_R, VILLAGE_R + 1):
				for dx: int in range(-VILLAGE_R, VILLAGE_R + 1):
					if maxi(absi(dx), absi(dy)) >= 2:
						ring.append(v + Vector2i(dx, dy))
			ring.sort_custom(func(a1: Vector2i, b1: Vector2i) -> bool: return a1.distance_squared_to(v) < b1.distance_squared_to(v))
			var n_house: int = 0
			for c: Vector2i in ring:
				if n_house >= VILLAGE_HOUSES:
					break
				if blocked.call(c) or houses.has(c):
					continue
				var alone: bool = true
				for dy2: int in range(-1, 2):
					for dx2: int in range(-1, 2):
						alone = alone and not houses.has(c + Vector2i(dx2, dy2))
				if alone and vrng.randf() < 0.75:
					var kinds: Array = _obstacles_for(String(cell_biome.get(c, biome)))
					obstacles[c] = String(kinds[vrng.randi_range(0, kinds.size() - 1)])
					houses[c] = true
					n_house += 1
			# la place : pas d'obstacle autour du lieu
			for dy3: int in range(-1, 2):
				for dx3: int in range(-1, 2):
					obstacles.erase(v + Vector2i(dx3, dy3))

	# 3) Sécurité : chaque lieu et chaque porte reste accessible (sans traverser une
	#    autre porte, que le héros franchirait) ; sinon on retire les obstacles fautifs.
	for p: Vector2i in pois + gates:
		var tries: int = 0
		while _bfs_path(size, _with_gates(_merge(obstacles, voids), gates, p), start, p).is_empty() and tries < 40 and not obstacles.is_empty():
			tries += 1
			var best: Vector2i = obstacles.keys()[0]
			var best_d: float = INF
			for o: Vector2i in obstacles.keys():
				var d: float = o.distance_to(Vector2(p)) + o.distance_to(Vector2(start)) * 0.25
				if d < best_d:
					best_d = d
					best = o
			obstacles.erase(best)

	# 4) Décors de sol non bloquants (fleurs, herbes…) sur quelques cases libres.
	var decor: Dictionary = {}
	for y: int in range(size.y):
		for x: int in range(size.x):
			var c2 := Vector2i(x, y)
			if voids.has(c2) or obstacles.has(c2) or pois.has(c2) or paths.has(c2) or gates.has(c2) or c2 == start:
				continue
			var gkinds: Array = _ground_for(String(cell_biome.get(c2, biome)))
			if rng.randf() < 0.28:   # V81 : un peu plus de fleurs/herbes sur les grandes zones
				decor[c2] = String(gkinds[rng.randi_range(0, gkinds.size() - 1)])
	var out: Dictionary = {"size": size, "start": start, "biome": biome, "obstacles": obstacles,
		"paths": paths, "decor": decor, "pois": pois, "gates": gates, "cell_biome": cell_biome, "voids": voids,
		"water": water, "bridges": bridges, "bridge_clear": bridge_clear, "villages": villages}
	_cache[zone_id] = out
	return out


## V142 : réseau de sentiers « naturel ». Avant, chaque lieu recevait son plus court chemin depuis le
## départ : tous longeaient le même axe puis partaient à angle droit (un peigne de couloirs parallèles).
## Ici chaque lieu, du plus proche au plus lointain, se raccorde au point de sentier DÉJÀ tracé le plus
## proche ; le tracé suit un relief de coûts (bruit lissé) qui le fait serpenter, évite le bord des
## vides et réutilise volontiers un sentier voisin. Déterministe (même zone = mêmes sentiers).
static func _trail_network(size: Vector2i, voids: Dictionary, start: Vector2i, pois: Array[Vector2i],
		gates: Array[Vector2i], trail_seed: int) -> Dictionary:
	var paths: Dictionary = {start: true}
	if size.x < 2 or size.y < 2:
		return paths
	var rng := RandomNumberGenerator.new()
	rng.seed = trail_seed
	# Relief de coûts : valeurs tirées sur un treillis grossier (une toutes les 3 cases), interpolées.
	const STEP := 3
	var gw: int = size.x / STEP + 2
	var gh: int = size.y / STEP + 2
	var lattice := PackedFloat32Array()
	lattice.resize(gw * gh)
	for i: int in range(gw * gh):
		lattice[i] = rng.randf()
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	var gate_set: Dictionary = {}
	for g: Vector2i in gates:
		gate_set[g] = true
	for y: int in range(size.y):
		for x: int in range(size.x):
			var c := Vector2i(x, y)
			if voids.has(c):
				grid.set_point_solid(c, true)
				continue
			var fx: float = float(x) / float(STEP)
			var fy: float = float(y) / float(STEP)
			var ix: int = int(fx)
			var iy: int = int(fy)
			var tx: float = fx - float(ix)
			var ty: float = fy - float(iy)
			tx = tx * tx * (3.0 - 2.0 * tx)
			ty = ty * ty * (3.0 - 2.0 * ty)
			var n: float = lerpf(lerpf(lattice[iy * gw + ix], lattice[iy * gw + ix + 1], tx),
				lerpf(lattice[(iy + 1) * gw + ix], lattice[(iy + 1) * gw + ix + 1], tx), ty)
			var cost: float = 1.0 + 6.0 * n * n + 1.6 * rng.randf()      # relief + grain fin : le tracé ondule
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				if voids.has(c + d) or not _inside(size, c + d):
					cost += 1.5          # un sentier ne longe pas le vide ni le bord de l'île
					break
			if gate_set.has(c):
				cost += 40.0             # on ne traverse pas une porte pour aller ailleurs
			grid.set_point_weight_scale(c, cost)
	# Du plus proche au plus lointain : chaque lieu rejoint le sentier existant le plus proche.
	var targets: Array[Vector2i] = []
	targets.append_array(pois)
	targets.append_array(gates)
	targets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = absi(a.x - start.x) + absi(a.y - start.y)
		var db: int = absi(b.x - start.x) + absi(b.y - start.y)
		return da < db if da != db else (a.x < b.x if a.x != b.x else a.y < b.y))
	for t: Vector2i in targets:
		if paths.has(t) or voids.has(t) or not _inside(size, t):
			continue
		var best: Vector2i = start
		var best_d: int = 1 << 30
		for pc: Vector2i in paths.keys():
			if gate_set.has(pc):
				continue
			var dd: int = absi(pc.x - t.x) + absi(pc.y - t.y)
			if dd < best_d or (dd == best_d and (pc.x < best.x or (pc.x == best.x and pc.y < best.y))):
				best_d = dd
				best = pc
		var route: Array[Vector2i] = grid.get_id_path(best, t)
		if route.is_empty():
			route = _bfs_path(size, voids, start, t)      # repli : plus court chemin depuis le départ
		for rc: Vector2i in route:
			if not paths.has(rc):
				paths[rc] = true
				if not gate_set.has(rc):
					grid.set_point_weight_scale(rc, 0.45)     # un sentier tracé attire les suivants
	return paths


static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate()
	for k: Vector2i in b.keys():
		out[k] = true
	return out


static func _with_gates(walls: Dictionary, gates: Array[Vector2i], target: Vector2i) -> Dictionary:
	var out: Dictionary = walls.duplicate()
	for g: Vector2i in gates:
		if g != target:
			out[g] = true
	return out


## Biome d'une case (lisières : biome voisin sur un côté de la carte).
static func cell_biome(zone_id: String, p: Vector2i) -> String:
	var t: Dictionary = zone_terrain(zone_id)
	return String((t["cell_biome"] as Dictionary).get(p, t["biome"]))


static func _inside(size: Vector2i, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y


## Case franchissable (dans la zone et sans obstacle).
static func walkable(zone_id: String, p: Vector2i) -> bool:
	var t: Dictionary = zone_terrain(zone_id)
	return _inside(t["size"], p) and not (t["obstacles"] as Dictionary).has(p) and not (t["voids"] as Dictionary).has(p)


## Plus court chemin (4 directions), départ exclu ; [] si inaccessible.
## `blocked` : cases interdites en plus des obstacles (sauf la destination).
static func find_path(zone_id: String, from: Vector2i, to: Vector2i, blocked: Dictionary = {}, diagonal: bool = false) -> Array[Vector2i]:
	var t: Dictionary = zone_terrain(zone_id)
	var tsz: Vector2i = t["size"]
	if tsz.x * tsz.y >= ASTAR_MIN_CELLS or diagonal:
		return _astar_path(t, from, to, blocked, diagonal)
	var walls: Dictionary = _merge(t["obstacles"], t["voids"])
	for b: Vector2i in blocked.keys():
		if b != to:
			walls[b] = true
	return _bfs_path(t["size"], walls, from, to, t.get("heights", {}))


## V139 : cases d'une ligne droite de `a` à `b` sur la grille (4 voisins, `a` exclu, `b` inclus) : l'escalier
## le plus régulier possible, qui colle au segment a-b.
static func grid_line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = absi(b.y - a.y)
	var sx: int = signi(b.x - a.x)
	var sy: int = signi(b.y - a.y)
	var ix: int = 0
	var iy: int = 0
	var c: Vector2i = a
	while ix < dx or iy < dy:
		# avance sur l'axe le plus « en retard » par rapport au segment
		if iy >= dy or (ix < dx and (2 * ix + 1) * dy <= (2 * iy + 1) * dx):
			c.x += sx
			ix += 1
		else:
			c.y += sy
			iy += 1
		out.append(c)
	return out


## V139 : redresse un chemin. Un plus court chemin sur grille peut longer un axe puis l'autre, ou zigzaguer
## sans régularité ; ici chaque tronçon est remplacé par la ligne droite de grille entre deux de ses points
## quand toutes ses cases sont libres (même nombre de pas). Le héros marche alors en lignes droites.
static func straighten_path(zone_id: String, from: Vector2i, path: Array[Vector2i], blocked: Dictionary = {}) -> Array[Vector2i]:
	if path.size() < 3:
		return path
	var t: Dictionary = zone_terrain(zone_id)
	if not t.has("_walls"):
		t["_walls"] = _merge(t["obstacles"], t["voids"])
	var walls: Dictionary = t["_walls"]
	var heights: Dictionary = t.get("heights", {})
	var size: Vector2i = t["size"]
	var pts: Array[Vector2i] = [from]
	pts.append_array(path)
	var goal: Vector2i = path[path.size() - 1]
	var out: Array[Vector2i] = []
	var a: int = 0
	while a < pts.size() - 1:
		var hi: int = mini(pts.size() - 1, a + 64)
		var done: bool = false
		var span: int = hi - a
		while span >= 2 and not done:
			var b: int = a + span
			var line: Array[Vector2i] = grid_line(pts[a], pts[b])
			if line.size() <= span:
				var ok: bool = true
				var prev: Vector2i = pts[a]
				for c: Vector2i in line:
					if not _inside(size, c) or walls.has(c) or (blocked.has(c) and c != goal) \
							or (not heights.is_empty() and absi(int(heights.get(c, 0)) - int(heights.get(prev, 0))) > 1):
						ok = false
						break
					prev = c
				if ok:
					out.append_array(line)
					a = b
					done = true
			span = span * 3 / 4 if span > 4 else span - 1
		if not done:
			a += 1
			out.append(pts[a])
	return out


## Une marche d'une case à sa voisine est-elle possible ? (V106 : pas de falaise : écart ≤ 1 quart d'étage)
static func can_step(zone_id: String, a: Vector2i, b: Vector2i) -> bool:
	var hs: Dictionary = zone_terrain(zone_id).get("heights", {})
	return hs.is_empty() or absi(int(hs.get(b, 0)) - int(hs.get(a, 0))) <= 1


## V117 : grandes cartes (planches 144×144…) : recherche de chemin native (AStar2D, construite une fois par
## carte et gardée dans le terrain en cache) au lieu d'un parcours en largeur en GDScript (~100 ms par appui).
## Mêmes règles que _bfs_path : 4 voisins, murs = obstacles + vides, falaise si écart de hauteur > 1,
## cases « blocked » fermées le temps de la requête (sauf la destination). Chemin le plus court équivalent.
const ASTAR_MIN_CELLS := 4000

## diagonal (vue Iso) : on passe aussi en diagonale entre deux obstacles de végétation (cercles, le coin est
## libre) — jamais en coupant un coin d'eau ou de bâtiment (t["solid_full"]).
static func _astar_of(t: Dictionary, diagonal: bool = false) -> AStar2D:
	var key: String = "_astar_d" if diagonal else "_astar"
	if t.has(key):
		return t[key]
	var size: Vector2i = t["size"]
	var walls: Dictionary = _merge(t["obstacles"], t["voids"])
	var heights: Dictionary = t.get("heights", {})
	var a := AStar2D.new()
	a.reserve_space(size.x * size.y)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var c := Vector2i(x, y)
			if not walls.has(c):
				a.add_point(y * size.x + x, Vector2(x, y))
	for y: int in range(size.y):
		for x: int in range(size.x):
			var id: int = y * size.x + x
			if not a.has_point(id):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n := Vector2i(x, y) + d
				if not _inside(size, n):
					continue
				var nid: int = n.y * size.x + n.x
				if not a.has_point(nid):
					continue
				if not heights.is_empty() and absi(int(heights.get(n, 0)) - int(heights.get(Vector2i(x, y), 0))) > 1:
					continue
				a.connect_points(id, nid)
			if not diagonal:
				continue
			var full: Dictionary = t.get("solid_full", {})
			for dd: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1)]:
				var c0 := Vector2i(x, y)
				var n2 := c0 + dd
				if not _inside(size, n2):
					continue
				var nid2: int = n2.y * size.x + n2.x
				if not a.has_point(nid2):
					continue
				var k1 := Vector2i(n2.x, y)
				var k2 := Vector2i(x, n2.y)
				var ok: bool = true
				for k: Vector2i in [k1, k2]:
					if (t["voids"] as Dictionary).has(k) or full.has(k) or not _inside(size, k):
						ok = false
				if not heights.is_empty() and absi(int(heights.get(n2, 0)) - int(heights.get(c0, 0))) > 1:
					ok = false
				if ok:
					a.connect_points(id, nid2)
	t[key] = a
	return a


static func _astar_path(t: Dictionary, from: Vector2i, to: Vector2i, blocked: Dictionary, diagonal: bool = false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size: Vector2i = t["size"]
	if from == to or not _inside(size, to) or not _inside(size, from):
		return out
	var a: AStar2D = _astar_of(t, diagonal)
	var fid: int = from.y * size.x + from.x
	var tid: int = to.y * size.x + to.x
	if not a.has_point(tid) or not a.has_point(fid):
		return out
	var closed: Array[int] = []
	for b: Vector2i in blocked.keys():
		if b == to or b == from or not _inside(size, b):
			continue
		var bid: int = b.y * size.x + b.x
		if a.has_point(bid) and not a.is_point_disabled(bid):
			a.set_point_disabled(bid, true)
			closed.append(bid)
	var ids: PackedInt64Array = a.get_id_path(fid, tid)
	for bid: int in closed:
		a.set_point_disabled(bid, false)
	for i: int in range(1, ids.size()):
		out.append(Vector2i(int(ids[i]) % size.x, int(ids[i]) / size.x))
	return out


static func _bfs_path(size: Vector2i, walls: Dictionary, from: Vector2i, to: Vector2i, heights: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if from == to or not _inside(size, to) or walls.has(to):
		return out
	var came: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == to:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if not _inside(size, n) or walls.has(n) or came.has(n):
				continue
			if not heights.is_empty() and absi(int(heights.get(n, 0)) - int(heights.get(cur, 0))) > 1:
				continue          # falaise
			came[n] = cur
			queue.append(n)
	if not came.has(to):
		return out
	var p: Vector2i = to
	while p != from:
		out.push_front(p)
		p = came[p]
	return out
