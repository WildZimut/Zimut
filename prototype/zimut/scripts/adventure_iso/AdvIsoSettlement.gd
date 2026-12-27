extends RefCounted
## Planificateur de la Sylve : emprises existantes, places, rues et parcelles.
## Aucune nouvelle collision, aucun déplacement de lieu ou de porte. Ne modifie pas t.
## Les choix sont ordonnés et indépendants de la qualité graphique / du hasard du rendu.

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const RADIUS := 6
const FIELD_RADIUS := 7
const MAX_LINK := 5
const HOUSES := ["hab_chaumiere", "hab_pignon", "hab_cabane", "maison", "hab_appentis", "hab_ronde", "maison_2", "hab_etage"]
const WORKSHOPS := ["art_forge", "atelier_alchimiste", "art_boulangerie", "art_boutique"]
const CROPS := ["ble", "potager", "soja", "mais"]

static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func _radius(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

static func _protected(t: Dictionary, c: Vector2i) -> bool:
	var size: Vector2i = t["size"]
	return c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y \
		or t.get("voids", {}).has(c) or t.get("water", {}).has(c) \
		or t.get("bridge_clear", {}).has(c) or t.get("dock_cells", {}).has(c) \
		or c == t.get("start", Vector2i(-1, -1)) or c in t.get("pois", []) or c in t.get("gates", [])

static func _free(t: Dictionary, c: Vector2i) -> bool:
	return not _protected(t, c) and not t["obstacles"].has(c)

static func _sorted_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			cells.append(center + Vector2i(x, y))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := _distance(a, center)
		var db := _distance(b, center)
		return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	return cells

## Plus court raccord à une rue reliée au réseau préexistant, sans traverser une parcelle.
## Un résultat vide est un échec ; une cellule déjà sur la rue renvoie [cellule].
static func _link(t: Dictionary, door: Vector2i, network: Dictionary, reserved: Dictionary, center: Vector2i) -> Array[Vector2i]:
	if not _free(t, door) or reserved.has(door):
		return []
	var queue: Array[Vector2i] = [door]
	var parents: Dictionary = {door: door}
	var depth: Dictionary = {door: 0}
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if network.has(c):
			var result: Array[Vector2i] = [c]
			while c != door:
				c = parents[c]
				result.push_front(c)
			return result
		if int(depth[c]) >= MAX_LINK:
			continue
		for d: Vector2i in DIRS:
			var n := c + d
			if parents.has(n) or not _free(t, n) or reserved.has(n) or _radius(n, center) > FIELD_RADIUS + 1:
				continue
			parents[n] = c
			depth[n] = int(depth[c]) + 1
			queue.append(n)
	return []

static func _extend(result: Dictionary, network: Dictionary, route: Array[Vector2i]) -> void:
	for c: Vector2i in route:
		if not network.has(c):
			result["roads"][c] = true
			network[c] = true

static func _door(t: Dictionary, cells: Array[Vector2i], center: Vector2i, network: Dictionary, reserved: Dictionary) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	for c: Vector2i in cells:
		for d: Vector2i in DIRS:
			var route := _link(t, c + d, network, reserved, center)
			if not route.is_empty() and (best.is_empty() or route.size() < best.size()):
				best = route
	return best

static func _block(a: Vector2i, w: int, h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(h):
		for x: int in range(w):
			cells.append(a + Vector2i(x, y))
	return cells

static func _claimed_near(claims: Dictionary, c: Vector2i) -> bool:
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			if claims.has(c + Vector2i(x, y)):
				return true
	return false

## Chaque champ / pré est un rectangle continu de cases libres ; accès via le réseau.
## La parcelle est réservée AVANT la recherche du raccord, ce qui empêche une rue de la couper.
static func _plot(t: Dictionary, center: Vector2i, result: Dictionary, network: Dictionary, reserved: Dictionary, kind: String, candidates: Array[Vector2i]) -> Array[Vector2i]:
	for shape: Vector2i in [Vector2i(3, 2), Vector2i(2, 3), Vector2i(2, 2)]:
		for anchor: Vector2i in candidates:
			var cells := _block(anchor, shape.x, shape.y)
			var ok := true
			for c: Vector2i in cells:
				if _radius(c, center) < 3 or _radius(c, center) > FIELD_RADIUS or not _free(t, c) \
						or network.has(c) or reserved.has(c) or result["claims"].has(c):
					ok = false
					break
			if not ok:
				continue
			var trial := reserved.duplicate()
			for k: Vector2i in cells:
				trial[k] = true
			var approach := _door(t, cells, center, network, trial)
			if approach.is_empty():
				continue
			_extend(result, network, approach)
			for k: Vector2i in cells:
				result[kind][k] = true
				result["area"][k] = true
				reserved[k] = true
			result["plots"].append({"kind": kind, "center": center, "cells": cells, "door": approach[0]})
			return cells
	return []

static func plan(t: Dictionary) -> Dictionary:
	var result := {"claims": {}, "roads": {}, "plaza": {}, "fields": {}, "meadow": {}, "doors": {}, "area": {}, "plots": [], "districts": []}
	if String(t.get("biome", "")) != "Forêt":
		return result
	var centers: Array = t.get("villages", [])
	var network: Dictionary = t["paths"].duplicate()
	var reserved: Dictionary = {}
	var claims: Dictionary = result["claims"]
	for vi: int in range(centers.size()):
		var center: Vector2i = centers[vi]
		var cells := _sorted_cells(center, FIELD_RADIUS)
		var before := claims.size()
		for c: Vector2i in cells:
			if _radius(c, center) <= RADIUS:
				result["area"][c] = true
		# La place reste libre de bâtiments et d'étals ; chaque extension touche une rue.
		# Lieu central inchangé (peut être un donjon / une quête).
		for c: Vector2i in cells:
			if _radius(c, center) > 1:
				continue
			if not _free(t, c):
				continue
			var route := _link(t, c, network, reserved, center)
			if not route.is_empty():
				_extend(result, network, route)
				result["plaza"][c] = true
		# Une grande bâtisse publique sur un bloc existant, à l'écart de la façade du lieu.
		for a: Vector2i in cells:
			if _radius(a, center) > RADIUS - 1 or _radius(a, center) < 2:
				continue
			var block := _block(a, 2, 2)
			var ok := true
			for c: Vector2i in block:
				if _protected(t, c) or not t["obstacles"].has(c) or _claimed_near(claims, c) or _radius(c, center) < 2:
					ok = false
					break
			if not ok:
				continue
			var route := _door(t, block, center, network, reserved)
			if route.is_empty():
				continue
			_extend(result, network, route)
			for c: Vector2i in block:
				claims[c] = "skip"
			claims[a] = "grand:" + ["auberge", "marche_couvert", "grange", "art_halle", "mairie"][vi % 5]
			result["doors"][a] = route[0]
			break
		# Parcelles en bordure, non pas des accessoires de ferme tirés au hasard.
		var outer := cells.duplicate()
		outer.reverse()
		var field := _plot(t, center, result, network, reserved, "fields", outer)
		# Un second champ si la place le permet et un pré ouvert (pas de mur de clôture invisible).
		_plot(t, center, result, network, reserved, "fields", outer)
		_plot(t, center, result, network, reserved, "meadow", outer)
		# Un dessin agricole sur une case déjà solide, au bord du champ.
		if not field.is_empty():
			for c: Vector2i in cells:
				if _protected(t, c) or not t["obstacles"].has(c) or _claimed_near(claims, c):
					continue
				var close := false
				for f: Vector2i in field:
					close = close or _distance(c, f) == 1
				if close:
					claims[c] = "farm:" + CROPS[vi % CROPS.size()]
					break
		# Ateliers près de la place, habitations espacées, orientées vers leurs accès.
		# Un hameau sur deux est plus petit qu'un village ; pas de maisons autour de chaque POI.
		var limit: int = 10 if vi % 2 == 0 else 6
		var n := 0
		for c: Vector2i in cells:
			if n >= limit:
				break
			if _radius(c, center) < 2 or _radius(c, center) > RADIUS or _protected(t, c) \
					or not t["obstacles"].has(c) or _claimed_near(claims, c):
				continue
			var route := _door(t, [c], center, network, reserved)
			if route.is_empty():
				continue
			_extend(result, network, route)
			var role: String = WORKSHOPS[(n + vi * 2) % WORKSHOPS.size()] if n < 2 else HOUSES[(n + vi * 3) % HOUSES.size()]
			claims[c] = "building:" + role
			result["doors"][c] = route[0]
			n += 1
		result["districts"].append({"center": center, "houses": n, "claimed": claims.size() - before})
	return result
