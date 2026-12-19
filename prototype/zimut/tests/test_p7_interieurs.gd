extends SceneTree
## P7.2 — Intérieurs visitables des villages (forge, herboristerie).
##   • moteur AdvIsoInterior : détection déterministe des bâtisses à intérieur (même tirage que la
##     passe de dessin), seuil praticable collé à la bâtisse, au plus une bâtisse par intérieur ;
##   • images et points d'intérêt : fichiers présents, points dans l'image, répliques ;
##   • terrains sans village ou sans bâtisse recensée : aucune proposition.
##
## Lancement : godot --headless --path . -s tests/test_p7_interieurs.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var IT: GDScript = load("res://scripts/adventure_iso/AdvIsoInterior.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var VL: GDScript = load("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
	check(IT != null and AT != null and IW != null and VL != null, "le moteur d'intérieurs et ses dépendances se chargent")
	if IT == null or AT == null or IW == null or VL == null:
		print("ÉCHECS : %d" % fails)
		quit(1)
		return

	# 1. Terrain réel avec villages (Sylve) : des seuils sont proposés, déterministes et valides.
	var zone_id: String = "foret_sylve"
	var t: Dictionary = AT.zone_terrain(zone_id)
	var doors: Array = IT.interior_doors(t)
	var doors2: Array = IT.interior_doors(t)
	check(doors == doors2, "la détection est déterministe (deux tirages identiques)")
	# Diagnostic (à lire dans le journal CI si l'étape suivante échoue) : villages, bâtisses recensées,
	# kinds tirés, seuils trouvés.
	var claims: Dictionary = IW.hamlet_cells(t)
	var nb_bat: Dictionary = {}
	var kinds_vus: Array = []
	for c: Variant in claims.keys():
		var cl: String = String(claims[c])
		if cl.get_slice("#", 0) == "building":
			nb_bat[cl] = int(nb_bat.get(cl, 0)) + 1
			var ch: Array = IW.decor_choices(String(t["biome"]), "building")
			kinds_vus.append(String((ch[int(cl.get_slice("#", 1)) % ch.size()] as Array)[0]).get_file())
	print("diag : villages=%d bâtisses=%d kinds=%s" % [(t.get("villages", []) as Array).size(), nb_bat.size(), kinds_vus])
	check(doors.size() > 0, "la Sylve propose au moins une bâtisse à intérieur (diag ci-dessus)")
	var per_village: Dictionary = {}    # clé "village|interior" -> nb
	var all_ok: bool = true
	for d: Dictionary in doors:
		var cell: Vector2i = d["cell"] as Vector2i
		var door: Vector2i = d["door"] as Vector2i
		var home: Vector2i = d["village"] as Vector2i
		var iid: String = String(d["interior"])
		var why: String = ""
		if not IT.INTERIORS.has(iid):
			why = "intérieur inconnu"
		var key := "%s|%s" % [home, iid]
		per_village[key] = int(per_village.get(key, 0)) + 1
		if int(per_village[key]) > 1:
			why = "doublon"
		if not AT.walkable(zone_id, door) or (t["water"] as Dictionary).has(door) \
				or (t["obstacles"] as Dictionary).has(door) or (t["voids"] as Dictionary).has(door):
			why = "seuil non praticable"
		if absi(door.x - cell.x) + absi(door.y - cell.y) != 1:
			why = "seuil non collé à la bâtisse"
		# la bâtisse est dans le carré du village (rayon 6 en x et y), le seuil à une case de plus au plus
		if maxi(absi(door.x - home.x), absi(door.y - home.y)) > IW.VILLAGE_RADIUS + 1:
			why = "seuil hors village"
		var claim: String = String(IW.hamlet_cells(t).get(cell, ""))
		if claim.get_slice("#", 0) != "building":
			why = "case non bâtisse"
		if why != "":
			all_ok = false
			print("  diag : %s — %s (cell %s, seuil %s, village %s)" % [iid, why, cell, door, home])
	check(all_ok, "chaque seuil : libre, praticable, collé à sa bâtisse, dans le village, au plus un par intérieur")

	# 2. Images et points d'intérêt : fichiers présents et décodables, points dans l'image, répliques.
	var ids: Dictionary = {}
	for d2: Dictionary in doors:
		ids[String(d2["interior"])] = true
	for iid2: Variant in ids:
		var path: String = IT.image_path(String(iid2))
		check(path != "" and FileAccess.file_exists(path), "%s : l'image de la pièce existe (%s)" % [iid2, path])
		if FileAccess.file_exists(path):
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(path)
			var img := Image.new()
			check(img.load_png_from_buffer(buf) == OK and img.get_width() >= 512, "%s : l'image se décode (fond opaque)" % iid2)
		check(IT.title(String(iid2)) != "", "%s : un titre est proposé" % iid2)
		var hs: Array = IT.hotspots(String(iid2))
		check(not hs.is_empty(), "%s : au moins un point d'intérêt" % iid2)
		var hs_ok: bool = true
		for h: Dictionary in hs:
			var p: Vector2 = h["pos"] as Vector2
			if p.x < 0.05 or p.x > 0.95 or p.y < 0.05 or p.y > 0.95 \
					or String(h.get("label", "")).is_empty() or String(h.get("line", "")).is_empty():
				hs_ok = false
		check(hs_ok, "%s : points d'intérêt dans l'image, étiquettes et répliques présentes" % iid2)

	# 3. Terrains sans village, ou sans bâtisse recensée : rien n'est proposé.
	var vide := {"size": Vector2i(16, 16), "biome": "Sylve", "voids": {}, "water": {}, "obstacles": {}, "paths": {},
		"pois": [], "gates": [], "dock_cells": {}, "bridge_clear": {}, "villages": []}
	check(IT.interior_doors(vide).is_empty(), "sans village : aucune bâtisse à intérieur")
	var sans_batisse: Dictionary = vide.duplicate(true)
	sans_batisse["villages"] = [Vector2i(8, 8)]
	check(IT.interior_doors(sans_batisse).is_empty(), "village sans bâtisse recensée : aucune proposition")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
