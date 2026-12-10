class_name CellReactions
extends Node2D
## CellReactions.gd — Décor réactif du plateau (V491).
##
## Le sol répond aux personnages : un pas dans l'eau éclabousse, un pas dans les hautes herbes
## plie les tiges, une case brûlée lâche des cendres et la glace craque sous le pied.
## Purement décoratif : aucun effet de jeu, aucun impact sur les règles du combat.
##
## Les éclats sont dessinés à la main (pas un nœud par particule) et se raréfient en qualité
## « Économie » (GfxQuality.density), pour rester gratuits sur un téléphone modeste.

const MAX_PARTS := 120

## Un éclat : [position, vitesse, vie restante, vie initiale, taille, couleur].
var _parts: Array = []
var _frame: int = 0


## Salve déclenchée par un pas (ou un atterrissage) sur la case [pos] du plateau.
## [kind] vaut « splash », « grass », « cinders » ou « frost » ; [dir] incline la gerbe (±1).
func react(kind: String, pos: Vector2, dir: float = 0.0) -> void:
	if _parts.size() >= MAX_PARTS:
		return
	var n: int = 6
	var col := Color.WHITE
	var spd := 45.0
	match kind:
		"splash":
			n = 9
			col = Color(0.72, 0.92, 1.0, 0.95)
			spd = 95.0
		"grass":
			n = 7
			col = Color(0.42, 0.82, 0.34, 0.95)
			spd = 55.0
		"cinders":
			n = 8
			col = Color(1.0, 0.55, 0.18, 0.95)
			spd = 65.0
		"frost":
			n = 6
			col = Color(0.86, 0.97, 1.0, 0.95)
			spd = 48.0
		_:
			return
	var nb: int = maxi(2, int(float(n) * GfxQuality.density()))
	for i: int in range(nb):
		var a: float = randf() * TAU
		var s: float = spd * randf_range(0.4, 1.15)
		var v := Vector2(cos(a) * s + dir * spd * 0.5, -absf(sin(a)) * s * 0.6)
		var life: float = randf_range(0.22, 0.5)
		_parts.append([pos + Vector2(randf_range(-14.0, 14.0), randf_range(-4.0, 10.0)),
			v, life, life, randf_range(1.4, 2.8), col])
	set_process(true)


## Nombre d'éclats vivants (tests et diagnostic).
func count() -> int:
	return _parts.size()


func _process(delta: float) -> void:
	if _parts.is_empty():
		set_process(false)
		return
	for i: int in range(_parts.size() - 1, -1, -1):
		var p: Array = _parts[i]
		p[2] = float(p[2]) - delta
		if float(p[2]) <= 0.0:
			_parts.remove_at(i)
			continue
		var v: Vector2 = p[1]
		v.y += 260.0 * delta
		v.x *= 0.94
		p[1] = v
		p[0] = (p[0] as Vector2) + v * delta
	_frame += 1
	if _frame % GfxQuality.redraw_stride() == 0:
		queue_redraw()


func _draw() -> void:
	for p: Array in _parts:
		var k: float = clampf(float(p[2]) / maxf(0.01, float(p[3])), 0.0, 1.0)
		var c: Color = p[5]
		draw_circle(p[0], float(p[4]) * (0.45 + 0.55 * k), Color(c.r, c.g, c.b, c.a * k))
