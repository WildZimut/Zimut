extends SceneTree
## V566 : exporte les données du monde pour tools/monde/gen_carte_monde.py (nations, biomes, liens entre nations,
## villes de la Conquête, emplacements actuels).
##   godot --headless --path . -s tools/monde/export_monde.gd -- <sortie.json>
func _init() -> void:
	_b.call_deferred()


func _col(c: Color) -> Array:
	return [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001)]


func _b() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/monde.json"
	var pm: Node = root.get_node("ProgressionManager")
	var NAT: GDScript = load("res://scripts/Nations.gd")
	var ISO: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var WM: GDScript = load("res://scripts/adventure3d/Adv3DWorldMap.gd")
	var CM: GDScript = load("res://scripts/ConquestMapUI.gd")
	var nations: Array = []
	for z: String in pm.adventure_chain():
		var meta: Dictionary = pm.ADVENTURE_ZONES[z]
		var biome: String = String(meta.get("biome", "Forêt"))
		var links: Array = []
		for c: Vector2i in (pm.adventure_gates(z) as Dictionary).keys():
			var to: String = String((pm.adventure_gates(z)[c] as Dictionary).get("to", ""))
			if to != "" and not links.has(to):
				links.append(to)
		for key: String in (pm.pois_of(z) as Dictionary).keys():
			var p: Dictionary = pm.pois_of(z)[key]
			if String(p.get("kind", "")) == "exit" and String(p.get("to", "")) != "" and not links.has(String(p["to"])):
				links.append(String(p["to"]))
		var nd: Dictionary = NAT.DATA.get(biome, {})
		nations.append({"zone": z, "name": pm.adventure_zone_name(z), "biome": biome,
			"folder": String(ISO.NATION_DIR.get(biome, "")), "accent": _col(nd.get("accent", Color(0.6, 0.6, 0.6))),
			"links": links, "pos": [WM.NATION_POS.get(z, Vector2(-1, -1)).x, WM.NATION_POS.get(z, Vector2(-1, -1)).y]})
	var cities: Array = []
	for id: String in pm.CONQUEST_CITIES.keys():
		var c: Dictionary = pm.CONQUEST_CITIES[id]
		var p2: Vector2 = CM.CITY_POS.get(id, Vector2(-1, -1))
		cities.append({"id": id, "name": String(c.get("name", id)), "biome": String(c.get("biome", "")),
			"kind": String(c.get("kind", "")), "pos": [p2.x, p2.y]})
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"nations": nations, "cities": cities}, "\t"))
	f.close()
	print("export : %d nations, %d villes -> %s" % [nations.size(), cities.size(), out])
	quit(0)
