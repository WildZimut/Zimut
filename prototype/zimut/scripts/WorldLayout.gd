class_name WorldLayout
extends RefCounted
## WorldLayout.gd — V566 : carte du monde générée (tools/monde/gen_carte_monde.py).
##
## data/carte_monde.txt (JSON) donne l'image de la carte, ses masques d'animation et les positions
## normalisées (0–1) des nations (médaillons de la carte des nations) et des villes de la Conquête.
## Sans ce fichier (ou si l'image manque), on garde la carte peinte et ses positions saisies à la main.

const JSON_PATH := "res://data/carte_monde.txt"
const DIR := "res://assets/ui/world/"
static var _data: Dictionary = {}
static var _loaded: bool = false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(JSON_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	if parsed is Dictionary:
		_data = parsed


## La carte générée est-elle disponible ?
static func active() -> bool:
	_ensure()
	return _data.has("image") and ResourceLoader.exists(DIR + String(_data["image"]))


static func map_path(fallback: String) -> String:
	return DIR + String(_data["image"]) if active() else fallback


static func fx_path(fallback: String) -> String:
	if active() and _data.has("fx") and ResourceLoader.exists(DIR + String(_data["fx"])):
		return DIR + String(_data["fx"])
	return fallback


static func _vec(v: Variant, fb: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fb


## Position normalisée du médaillon d'une nation.
static func nation_pos(zone: String, fallback: Dictionary) -> Vector2:
	var fb: Vector2 = fallback.get(zone, Vector2(0.5, 0.5))
	if not active():
		return fb
	return _vec((_data.get("nations", {}) as Dictionary).get(zone, null), fb)


## Positions normalisées des villes de la Conquête (celles de la carte générée, sinon `fallback`).
static func city_positions(fallback: Dictionary) -> Dictionary:
	if not active():
		return fallback
	var out: Dictionary = fallback.duplicate()
	var cities: Dictionary = _data.get("cities", {})
	for id: String in cities.keys():
		out[id] = _vec(cities[id], out.get(id, Vector2(0.5, 0.5)))
	return out
