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
