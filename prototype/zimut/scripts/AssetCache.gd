extends Node
## Cache des textures à budget explicite, LRU. Les textures encore référencées
## dans une scène restent valides ; l'éviction ne garantit pas la libération GPU.
## Le poids est une estimation en texels, pas une mesure de VRAM compressée.
const DEFAULT_ENTRIES := 192
const DEFAULT_TEXELS := 32 * 1024 * 1024
const MOBILE_TEXELS := 16 * 1024 * 1024
const MAX_MISSING := 256
var _cache: Dictionary = {}
var _missing: Dictionary = {}
var _weights: Dictionary = {}
var _texels := 0
var _hits := 0
var _misses := 0
var _evictions := 0
var _max_entries := DEFAULT_ENTRIES
var _max_texels := DEFAULT_TEXELS

func _ready() -> void:
	if OS.has_feature("mobile"):
		set_budget(DEFAULT_ENTRIES, MOBILE_TEXELS)

func set_budget(entries: int, texels: int) -> void:
	_max_entries = maxi(0, entries)
	_max_texels = maxi(0, texels)
	_trim()

func _trim() -> void:
	while not _cache.is_empty() and (_cache.size() > _max_entries or _texels > _max_texels):
		var key: String = _cache.keys()[0]
		_texels -= int(_weights[key])
		_weights.erase(key)
		_cache.erase(key)
		_evictions += 1

func _mark_missing(path: String) -> void:
	_missing[path] = true
	if _missing.size() > MAX_MISSING:
		_missing.erase(_missing.keys()[0])

func texture(path: String) -> Texture2D:
	if _cache.has(path):
		_hits += 1
		var hit: Texture2D = _cache[path]
		# Dictionary conserve l'ordre d'insertion, déplacer le hit à la fin.
		_cache.erase(path)
		_cache[path] = hit
		return hit
	_misses += 1
	if _missing.has(path):
		return null
	if not ResourceLoader.exists(path):
		_mark_missing(path)
		return null
	var res: Resource = load(path)
	if not res is Texture2D:
		_mark_missing(path)
		return null
	var tex := res as Texture2D
	var weight := tex.get_width() * tex.get_height()
	if _max_entries > 0 and weight <= _max_texels:
		_cache[path] = tex
		_weights[path] = weight
		_texels += weight
		_trim()
	return tex

func preload_paths(paths: Array) -> void:
	for p: String in paths:
		texture(p)

func clear() -> void:
	_cache.clear()
	_missing.clear()
	_weights.clear()
	_texels = 0

func size() -> int:
	return _cache.size()

func cached_texels() -> int:
	return _texels

func has_cached(path: String) -> bool:
	return _cache.has(path)

func diagnostics() -> String:
	return "%d/%d textures · %.1f/%.1f Mtex · %d hits / %d misses · %d evictions" % [
		_cache.size(), _max_entries, float(_texels) / 1000000.0, float(_max_texels) / 1000000.0,
		_hits, _misses, _evictions]
