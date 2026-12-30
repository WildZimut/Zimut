extends RefCounted
## Chaque case annoncée garde un seul signal. Une zone sans direction ou un
## croisement reprend le « ! » commun aux attaques préparées.
static func marks(zones: Array) -> Dictionary:
	var result := {}
	for zone: Dictionary in zones:
		var step: Vector2i = zone.get("step", Vector2i.ZERO)
		if not zone.has("charge") or absi(step.x) + absi(step.y) != 1:
			step = Vector2i.ZERO
		for c: Vector2i in zone.get("cells", []):
			result[c] = Vector2i.ZERO if result.has(c) else step
	return result


## Double chevron vers le bas de l'image (+Z du plan ISO), bord sombre sur
## les portées claires. Une texture partagée entre les cases et les plateaux.
static var _texture: Texture2D
static func texture() -> Texture2D:
	if _texture != null:
		return _texture
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var p := Vector2(absf(x - 31.5), y)
			var back := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(0, 27), Vector2(22, 10)))
			var front := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(0, 53), Vector2(22, 36)))
			var dist := minf(back, front)
			var fill := Color("fff5bf") if front < back else Color("ffb64d")
			var col := fill.lerp(Color("551910"), smoothstep(4.5, 5.5, dist))
			col.a = 1.0 - smoothstep(8.0, 9.0, dist)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_texture = ImageTexture.create_from_image(img)
	return _texture
