extends SceneTree
## V566 : carte du monde générée (tools/monde/gen_carte_monde.py) — image, masques d'animation et positions des
## nations et des villes, utilisées par la carte des nations et la Conquête.
## Lancement : godot --headless --path . -s tests/test_carte_monde_v566.gd
var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var WL: GDScript = load("res://scripts/WorldLayout.gd")
	check(WL.active(), "carte générée disponible")
	var tex: Texture2D = load(WL.map_path(""))
	check(tex != null and tex.get_width() == 3072 and tex.get_height() == 2048, "image 3072×2048")
	check(ResourceLoader.exists(WL.fx_path("")), "masques d'animation (eau, lave, cristaux)")
	var WM: GDScript = load("res://scripts/adventure3d/Adv3DWorldMap.gd")
	var pts: Array[Vector2] = []
	for z: String in pm.adventure_chain():
		var p: Vector2 = WL.nation_pos(z, {})
		check(p.x > 0.03 and p.x < 0.97 and p.y > 0.03 and p.y < 0.97, "%s placée sur la carte %s" % [z, str(p)])
		pts.append(p)
	var dmin: float = 9.0
	for i: int in range(pts.size()):
		for j: int in range(i + 1, pts.size()):
			dmin = minf(dmin, pts[i].distance_to(pts[j]))
	check(dmin > 0.08, "nations bien séparées (écart min %.3f)" % dmin)
	var CM: GDScript = load("res://scripts/ConquestMapUI.gd")
	var fb: Dictionary = CM.get_script_constant_map()["CITY_POS"]
	var cp: Dictionary = WL.city_positions(fb)
	var missing: Array = []
	for id: String in pm.CONQUEST_CITIES.keys():
		if not (cp.has(id) and (WL._data["cities"] as Dictionary).has(id)):
			missing.append(id)
	check(missing.is_empty(), "toutes les villes de la Conquête placées (%s)" % str(missing))
	check(WM.NATION_POS.size() > 0, "positions de la carte peinte gardées en secours")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
