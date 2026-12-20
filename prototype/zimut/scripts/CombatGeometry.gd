class_name CombatGeometry
extends RefCounted
## Géométrie tactique indépendante des scènes, conservant les conventions et l’ordre des cases de Combat.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func dir_to(a: Vector2i, b: Vector2i) -> Vector2i:
	var d: Vector2i = b - a
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


static func is_behind(att_pos: Vector2i, tgt_pos: Vector2i, tgt_facing: Vector2i) -> bool:
	if att_pos == tgt_pos or tgt_facing == Vector2i.ZERO:
		return false
	return dir_to(att_pos, tgt_pos) == tgt_facing


## Bresenham sur la grille : les obstacles (arbres/rochers) bloquent la vue.
static func has_los(a: Vector2i, b: Vector2i, obstacles: Dictionary) -> bool:
	var dx: int = absi(b.x - a.x)
	var dy: int = absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx - dy
	var x: int = a.x
	var y: int = a.y
	var guard: int = 0
	while guard < 64:
		guard += 1
		if x == b.x and y == b.y:
			break
		var e2: int = 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		if x == b.x and y == b.y:
			break
		if obstacles.has(Vector2i(x, y)):
			return false
	return true


## Cases touchées par une zone centrée sur `center`.
## Formes : `diamond` (losange, le « rond » du plateau), `square` (carré plein, côté 2r+1),
## `square_side` (carré de côté r), `cross` (croix de bras r), `ring` (couronne à distance r),
## `line` (segment de r cases partant de `center` à l'opposé de `origin`) et `cone` (éventail
## plein ouvert depuis le lanceur : 7 cases à r = 3, 12 à r = 4).
## `origin` = case du lanceur : elle oriente les formes directionnelles (ligne, cône).
static func zone_cells(center: Vector2i, r: int, shape: String, grid_size: int,
		origin: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	# Cône : éventail plein depuis le lanceur — 1 case, puis 3, 5, … ; 7 cases à r = 3,
	# 12 à r = 4, 17 à r = 5.
	if shape == "cone":
		var cdir: Vector2i = Vector2i(1, 0)
		if origin.x >= 0 and origin.y >= 0 and origin != center:
			cdir = dir_to(origin, center)
		var perp: Vector2i = Vector2i(cdir.y, cdir.x)
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var fwd: int = dx * cdir.x + dy * cdir.y
				var lat: int = absi(dx * perp.x + dy * perp.y)
				if fwd < 1 or lat > fwd or fwd + lat > r:
					continue
				var cc: Vector2i = Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cc, grid_size):
					out.append(cc)
		return out
	if shape == "square_side":
		var k: int = (r - 1) / 2
		for dy: int in range(-k, r - k):
			for dx: int in range(-k, r - k):
				var cs := Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cs, grid_size):
					out.append(cs)
		return out
	if shape == "cross" or shape == "ring" or shape == "line":
		if shape != "ring" and _in_grid(center, grid_size):
			out.append(center)
		if shape == "line":
			var dir: Vector2i = Vector2i(1, 0)
			if origin.x >= 0 and origin.y >= 0 and origin != center:
				dir = dir_to(origin, center)
			for i: int in range(1, maxi(1, r)):
				var cl := center + dir * i
				if _in_grid(cl, grid_size):
					out.append(cl)
				else:
					break
			return out
		if shape == "cross":
			for d: Vector2i in DIRS:
				for i: int in range(1, maxi(1, r) + 1):
					var cc := center + d * i
					if _in_grid(cc, grid_size):
						out.append(cc)
			return out
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if absi(dx) + absi(dy) != r:
					continue
				var cr := Vector2i(center.x + dx, center.y + dy)
				if _in_grid(cr, grid_size):
					out.append(cr)
		return out
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			if shape == "diamond" and absi(dx) + absi(dy) > r:
				continue
			var c := Vector2i(center.x + dx, center.y + dy)
			if _in_grid(c, grid_size):
				out.append(c)
	return out


static func _in_grid(c: Vector2i, grid_size: int) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < grid_size and c.y < grid_size


## Contrainte d'incantation d'un sort : "" (aucune), "line" (même ligne ou colonne),
## "diag" (même diagonale) ou "cross" (les deux). Le placement devient une condition de tir.
static func align_ok(from: Vector2i, to: Vector2i, cast_shape: String) -> bool:
	if cast_shape == "" or from == to:
		return true
	var dx: int = absi(to.x - from.x)
	var dy: int = absi(to.y - from.y)
	match cast_shape:
		"line":
			return dx == 0 or dy == 0
		"diag":
			return dx == dy
		"cross":
			return dx == 0 or dy == 0 or dx == dy
	return true
