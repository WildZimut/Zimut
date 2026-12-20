extends SceneTree
const Route = preload("res://scripts/adventure_iso/VillagerRoute.gd")
func _initialize() -> void:
	var free := func(p: Vector3) -> bool: return not (absf(p.x - 1.3) < 0.35 and absf(p.z) < 1.0)
	var goal := Vector3(2.6, 0, 0)
	var path := Route.route(Vector3.ZERO, goal, free)
	assert(path.size() > 1 and path.back() == goal)
	var prev := Vector3.ZERO
	for point in path:
		assert(Route.clear_segment(prev, point, free))
		prev = point
	assert(Route.route(Vector3.ZERO, goal, func(p: Vector3) -> bool: return p.x < 0.3).is_empty())
	print("Villager routing OK")
	quit()
