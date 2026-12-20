class_name VillagerRoute
extends RefCounted
## Local collision-aware routing for village pedestrians. No world mutation.
const STEP := 0.65
const MAX_VISITS := 420
const DIRS := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

static func clear_segment(a: Vector3, b: Vector3, free: Callable) -> bool:
	var count := maxi(1, ceili(a.distance_to(b) / 0.20))
	for i in range(1, count + 1):
		if not bool(free.call(a.lerp(b, float(i) / count))):
			return false
	return true

static func route(start: Vector3, goal: Vector3, free: Callable) -> Array[Vector3]:
	if clear_segment(start, goal, free):
		return [goal]
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var came := {Vector2i.ZERO: Vector2i.ZERO}
	var head := 0
	var end := Vector2i.ZERO
	var found := false
	while head < queue.size() and head < MAX_VISITS:
		var cell := queue[head]
		head += 1
		var point := start + Vector3(cell.x * STEP, 0.0, cell.y * STEP)
		if point.distance_to(goal) <= STEP * 1.5 and clear_segment(point, goal, free):
			end = cell
			found = true
			break
		for dir: Vector2i in DIRS:
			var next := cell + dir
			if came.has(next) or queue.size() >= MAX_VISITS:
				continue
			var pos := start + Vector3(next.x * STEP, 0.0, next.y * STEP)
			if clear_segment(point, pos, free):
				came[next] = cell
				queue.append(next)
	if not found:
		return []
	var result: Array[Vector3] = [goal]
	while end != Vector2i.ZERO:
		result.push_front(start + Vector3(end.x * STEP, 0.0, end.y * STEP))
		end = came[end]
	return result
