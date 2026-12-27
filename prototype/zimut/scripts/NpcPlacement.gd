class_name NpcPlacement
extends RefCounted
## Passe 03 (02) — Source unique des cases des PNJ de quête (scène ISO et carte des nations).
## Mêmes entrées (zone, terrain, définitions dans le même ordre, portes) → mêmes cases : la carte
## montre le PNJ exactement là où il se tient en jeu. Le tirage est déterministe et n'utilise
## aucun hasard : seul l'ordre des définitions et l'état du terrain comptent (l'ensemble `taken`
## et les refus en dépendent).
## Attention : la scène ISO modifie son terrain (solids des bâtisses et des PNJ…) — appeler
## `spots` au même moment des deux côtés (avant ces ajouts), avec le même dictionnaire.

## Cases posées par la scène de cette session (par zone) : la carte les lit plutôt que de
## recalculer sur un terrain depuis enrichi de solids (PNJ, bâtisses, habitants…).
static var _live: Dictionary = {}


static func register(zone_id: String, spots: Dictionary) -> void:
	_live[zone_id] = spots


## Cases réellement posées par la scène ISO cette session (`{}` si la zone n'a pas été visitée).
static func live(zone_id: String) -> Dictionary:
	return _live.get(zone_id, {}) as Dictionary


## Cases de tous les PNJ plaçables : `{id: Vector2i}` dans l'ordre des définitions.
## Un PNJ que le terrain ne peut pas accueillir est absent du résultat : la scène ne l'instancie
## pas et la carte ne l'affiche pas (une seule liste partagée).
static func spots(zone_id: String, terrain: Dictionary, defs: Array, gates: Dictionary = {}) -> Dictionary:
	var taken: Array[Vector2i] = []
	var out: Dictionary = {}
	for d: Dictionary in defs:
		var spot: Variant = spot_for(zone_id, terrain, d, taken, gates)
		if spot == null:
			continue
		taken.append(spot)
		out[String(d["id"])] = spot
	return out


## Case d'un PNJ : près du centre de son village (ou de l'arrivée pour Aldric), praticable,
## dégagée, hors des chemins et des lieux, et pas collée à un autre PNJ.
static func spot_for(zone_id: String, terrain: Dictionary, d: Dictionary, taken: Array[Vector2i], gates: Dictionary = {}) -> Variant:
	var ctr: Vector2i = d["village"]
	var aldric: bool = String(d["id"]) == Quests.ALDRIC_ID
	var rings: Array = [[Vector2i(2, -1), Vector2i(1, -2), Vector2i(2, 1), Vector2i(-1, -2), Vector2i(3, 0), Vector2i(0, 2)]] if aldric else []
	if not aldric:
		for r: int in [2, 3, 1, 4, 5, 6]:
			var ring: Array = []
			for dy: int in range(-r, r + 1):
				for dx: int in range(-r, r + 1):
					if maxi(absi(dx), absi(dy)) == r:
						ring.append(Vector2i(dx, dy))
			rings.append(ring)
	# l'artisan d'un intérieur ne se pose jamais sur le seuil de sa bâtisse (Passe 02 (07))
	var avoid: Variant = d.get("avoid", d["village"] if d.has("interior") else null)
	# la recherche stricte (place dégagée) s'étend jusqu'à 6 cases alentour : un PNJ
	# caché par un bâtiment n'est accepté qu'en tout dernier recours.
	for strict: bool in [true, false]:
		var found: Variant = _spot_pass(zone_id, terrain, gates, ctr, rings, taken, strict, avoid)
		if found != null:
			return found
	return null


static func _spot_pass(zone_id: String, terrain: Dictionary, gates: Dictionary, ctr: Vector2i, rings: Array, taken: Array[Vector2i], strict: bool, avoid: Variant = null) -> Variant:
	for ring: Array in rings:
		for dd: Vector2i in ring:
			var c: Vector2i = ctr + dd
			if avoid != null and c == (avoid as Vector2i):
				continue               # jamais sur le seuil d'un intérieur
			if not AdventureTerrain.walkable(zone_id, c) or (terrain["paths"] as Dictionary).has(c):
				continue
			if terrain.get("dock_cells", {}).has(c) or terrain.get("bridge_clear", {}).has(c) or (terrain["pois"] as Array).has(c) or gates.has(c):
				continue
			var near: bool = false
			for o: Vector2i in taken:
				if Vector2(o).distance_to(Vector2(c)) < 3.0:
					near = true
			if near:
				continue
			var p: Vector3 = Adv3DWorld.cell_center(c)
			if not Adv3DWorld.point_walkable(terrain, p):
				continue
			# rien de dessiné devant lui (les cartes du décor plus au sud cacheraient le PNJ)
			var hidden: bool = false
			for f: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
				if (terrain["obstacles"] as Dictionary).has(c + f):
					hidden = true
			for ds: Vector3 in (terrain.get("decor_solids", []) as Array):
				var rel := Vector2(ds.x - p.x, ds.y - p.z)
				if rel.x + rel.y > 0.0 and rel.length() < 2.6:
					hidden = true
			for pc: Vector2i in (terrain["pois"] as Array):    # les bâtiments des lieux sont dessinés plus grands
				var rp := Vector2(pc - c)
				if rp.x + rp.y > 0.0 and rp.length() < 3.0:
					hidden = true
			if hidden and strict:
				continue
			var free: int = 0
			for o2: Vector3 in [Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, 1.0), Vector3(0, 0, -1.0)]:
				if Adv3DWorld.point_walkable(terrain, p + o2 * 1.4):
					free += 1
			if free >= 3:
				return c
	return null
