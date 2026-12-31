class_name CombatFacing
extends RefCounted
## Convention visuelle commune aux combattants 2D et Iso : visée précise si
## disponible, orientation tactique pour le repli. Aucun effet sur les règles.
static func direction(entity: Dictionary) -> Vector2i:
	var aim: Vector2i = entity.get("aim_dir", Vector2i.ZERO)
	return entity.get("facing", Vector2i.ZERO) if aim == Vector2i.ZERO else aim

static func to_screen(dir: Vector2i) -> Vector2:
	return Vector2(float(dir.x - dir.y), float(dir.x + dir.y) * 0.5).normalized()

static func looks_back(entity: Dictionary) -> bool:
	return to_screen(direction(entity)).y < -0.1


## Regard secondaire, sans tourner le corps ni modifier la direction tactique.
## Recalculé seulement lors de la synchronisation du plateau.
static func watch(entity: Dictionary, opponents: Array) -> float:
	var facing := Vector2(direction(entity)).normalized()
	if facing.is_zero_approx():
		return 0.0
	var best := INF
	var yaw := 0.0
	var origin := Vector2(entity.get("x", 0), entity.get("y", 0))
	for enemy: Dictionary in opponents:
		if enemy.get("team") != "enemy" or enemy.get("terrain", false) or enemy.get("beacon", false):
			continue
		if enemy.get("current_pv", 0) <= 0 or Combat.has_status(enemy, "invisible"):
			continue
		var delta := Vector2(enemy.get("x", 0), enemy.get("y", 0)) - origin
		if delta.length_squared() >= best or facing.dot(delta) < 0.0:
			continue
		best = delta.length_squared()
		yaw = clampf(-facing.angle_to(delta), -0.44, 0.44)
	return yaw
