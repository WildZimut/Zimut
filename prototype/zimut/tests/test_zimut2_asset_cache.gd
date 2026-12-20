extends SceneTree
const Cache = preload("res://scripts/AssetCache.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)
func _init() -> void:
	var cache := Cache.new()
	var paths: Array[String] = []
	for i in range(3):
		var path := "user://zimut2_cache_%d_%d.tres" % [OS.get_process_id(), i]
		var im := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
		im.fill(Color.RED)
		check(ResourceSaver.save(ImageTexture.create_from_image(im), path) == OK, "texture de test")
		paths.append(path)
	cache.set_budget(2, 128)
	var held: Texture2D = cache.texture(paths[0])
	cache.texture(paths[1])
	cache.texture(paths[0])
	cache.texture(paths[2])
	check(cache.size() == 2 and cache.cached_texels() == 128, "budget")
	check(cache.has_cached(paths[0]) and not cache.has_cached(paths[1]), "LRU")
	cache.set_budget(1, 64)
	check(cache.size() == 1 and cache.has_cached(paths[2]), "réduction de budget")
	check(held != null and held.get_width() == 8, "texture détenue ailleurs toujours valide")
	cache.set_budget(0, 0)
	check(cache.texture(paths[0]) != null and cache.size() == 0, "sans cache le chargement fonctionne")
	check(cache.texture("user://zimut2_missing_texture.tres") == null, "ressource absente")
	cache.clear()
	check(cache.cached_texels() == 0, "vidage")
	cache.free()
	for p in paths:
		DirAccess.remove_absolute(p)
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
