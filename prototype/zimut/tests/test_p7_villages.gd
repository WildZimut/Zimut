extends SceneTree
## P7 — Villages, bâtiments et PNJ vivants (premier lot).
##   • moteur de comportements autonomes AdvIsoVillagerLife : métiers, répliques, choix pondéré,
##     durées variables, postes de travail et de repos, observation et LOD (P7.7) ;
##   • sentiers de village raccordés au réseau (AdvIsoWorld._village_stubs) ;
##   • lanternes le long des sentiers des villages (AdvIsoWorld._village_lanterns).
##
## Lancement : godot --headless --path . -s tests/test_p7_villages.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var VL: GDScript = load("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	check(VL != null, "le moteur de comportements se charge")
	check(AT != null and IW != null and AW != null, "terrain et monde iso se chargent")
	if VL == null or AT == null or IW == null or AW == null:
		print("ÉCHECS : %d" % fails)
		quit(1)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# 1. Métiers : libellé, répliques, diversité sur beaucoup de tirages.
	var seen: Dictionary = {}
	for i: int in range(300):
		var m: Dictionary = VL.metier_for(rng)
		seen[String(m["id"])] = true
		if not (String(m["label"]) != "" and (m["work_lines"] as Array).size() > 0 and (m["idle_lines"] as Array).size() > 0):
			seen["__invalide"] = true
	check(seen.size() == VL.METIERS.size() and not seen.has("__invalide"), "tous les métiers sont complets et tirés (%d)" % seen.size())
	var pnoms: Dictionary = {}
	for i2: int in range(50):
		pnoms[VL.name_for(rng)] = true
	check(pnoms.size() >= 5 and (pnoms.keys() as Array).all(func(n: Variant) -> bool: return (n as String) != ""), "des prénoms d'habitants sont tirés")

	# 2. Choix du comportement : valide, biaisé par le métier, retombe en flânerie sans poste.
	var forgeron: Dictionary = VL.METIERS[0]
	var pecheur: Dictionary = VL.METIERS[2]
	var valide: bool = true
	var compte := {"flaner": 0, "travailler": 0, "repos": 0, "pause": 0}
	for i3: int in range(600):
		var b: String = VL.pick_behavior(rng, forgeron, true, true)
		if not (b in VL.BEHAVIORS):
			valide = false
		compte[b] = int(compte[b]) + 1
	check(valide, "les comportements tirés sont valides")
	check(int(compte["travailler"]) > int(compte["flaner"]), "le forgeron travaille plus qu'il ne flâne (%d contre %d)" % [int(compte["travailler"]), int(compte["flaner"])])
	var compte_p := {"flaner": 0, "travailler": 0, "repos": 0, "pause": 0}
	for i4: int in range(600):
		var bp: String = VL.pick_behavior(rng, pecheur, true, true)
		compte_p[bp] = int(compte_p[bp]) + 1
	check(int(compte_p["repos"]) > int(compte_p["travailler"]), "le pêcheur se repose plus qu'il ne travaille (%d contre %d)" % [int(compte_p["repos"]), int(compte_p["travailler"])])
	var sans_poste: Dictionary = {"work": 0.9, "rest": 0.0, "flaner": 0.0, "pause": 0.0}
	var jamais_travail: bool = true
	for i5: int in range(100):
		if VL.pick_behavior(rng, sans_poste, false, false) == "travailler":
			jamais_travail = false
	check(jamais_travail, "sans poste, personne ne part travailler")
	var repli: String = VL.pick_behavior(rng, sans_poste, false, false)
	check(repli == "flaner" or repli == "pause", "sans poste, l'habitant flâne ou pause")

	# 3. Durées : variables et bornées.
	var durs: Array = []
	var dans_bornes: bool = true
	for i6: int in range(200):
		var du: float = VL.duration("repos", rng)
		durs.append(du)
		if du < 7.0 or du > 14.0:
			dans_bornes = false
	check(dans_bornes and (durs[0] != durs[100] or durs[1] != durs[101]), "les durées de repos varient (7–14 s)")

	# 4. Postes sur un terrain synthétique : près d'une bâtisse, au bord de l'eau, sinon rien.
	var fake := {"size": Vector2i(14, 14), "voids": {}, "water": {Vector2i(2, 2): true, Vector2i(2, 3): true, Vector2i(3, 2): true},
		"obstacles": {Vector2i(8, 8): true, Vector2i(8, 9): true, Vector2i(9, 8): true}, "paths": {Vector2i(5, 5): true},
		"pois": [Vector2i(6, 6)], "gates": [], "dock_cells": {}, "bridge_clear": {}}
	var ws: Variant = VL.work_spot(fake, Vector2i(9, 9), rng)
	check(ws != null, "un poste de travail est trouvé près d'une bâtisse")
	if ws != null:
		var wc: Vector2i = ws
		check(VL.cell_free(fake, wc), "le poste est une case libre")
		var colle: bool = false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			colle = colle or (fake["obstacles"] as Dictionary).has(wc + d)
		check(colle, "le poste est collé à la bâtisse")
		check(wc != Vector2i(6, 6), "le poste n'occupe pas une case de lieu")
	var rs: Variant = VL.rest_spot(fake, Vector2i(4, 4), rng)
	check(rs != null, "un coin de repos est trouvé au bord de l'eau")
	if rs != null:
		var rc: Vector2i = rs
		var bord: bool = false
		for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			bord = bord or (fake["water"] as Dictionary).has(rc + d2)
		check(bord and VL.cell_free(fake, rc), "le coin de repos touche l'eau sans y être")
	var vide := {"size": Vector2i(10, 10), "voids": {}, "water": {}, "obstacles": {}, "paths": {}, "pois": [], "gates": [], "dock_cells": {}, "bridge_clear": {}}
	check(VL.work_spot(vide, Vector2i(5, 5), rng) == null, "sans bâtisse, pas de poste de travail")
	check(VL.rest_spot(vide, Vector2i(5, 5), rng) == null, "sans eau, pas de coin de repos")

	# 5. Terrain réel : des postes existent autour des villages de la Sylve ; un coin de repos est
	#    trouvé dès qu'une case libre borde l'eau à portée (la Sylve place ses villages loin de l'eau :
	#    alors aucun coin de repos, c'est le comportement attendu).
	var t: Dictionary = AT.zone_terrain("foret_sylve")
	var villages: Array = t.get("villages", [])
	var avec_poste: int = 0
	var avec_eau_proche: int = 0
	var avec_repos: int = 0
	var coherent: bool = true
	for v: Variant in villages:
		var vc: Vector2i = v
		if VL.work_spot(t, vc, rng) != null:
			avec_poste += 1
		# scan manuel : une case libre qui touche l'eau à RADIUS_REST cases au plus du village
		var potentiel: bool = false
		for dy: int in range(-VL.RADIUS_REST, VL.RADIUS_REST + 1):
			for dx: int in range(-VL.RADIUS_REST, VL.RADIUS_REST + 1):
				var c: Vector2i = vc + Vector2i(dx, dy)
				if not VL.cell_free(t, c):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if (t["water"] as Dictionary).has(c + d):
						potentiel = true
		var rst: Variant = VL.rest_spot(t, vc, rng)
		if potentiel:
			avec_eau_proche += 1
			if rst == null:
				coherent = false
		elif rst != null:
			coherent = false
		if rst != null:
			avec_repos += 1
	check(not villages.is_empty() and avec_poste >= 1, "des postes de travail existent dans les villages (%d villages, %d postes)" % [villages.size(), avec_poste])
	check(coherent, "les coins de repos sont trouvés exactement quand une case libre borde l'eau à portée (%d villages avec eau à portée, %d coins trouvés)" % [avec_eau_proche, avec_repos])

	# 6. LOD (P7.7) : chaque image près du héros, espacé au loin, encore plus en Économie.
	check(VL.tick_interval(1.0, false) == 0.0 and VL.tick_interval(1.0, true) == 0.0, "près du héros : mise à jour chaque image")
	check(VL.tick_interval(VL.LOD_NEAR * VL.LOD_NEAR + 1.0, false) == VL.LOD_FAR_STEP, "au loin : comportements espacés")
	check(VL.tick_interval(VL.LOD_NEAR * VL.LOD_NEAR + 1.0, true) == VL.LOD_LOW_STEP, "au loin en Économie : encore plus espacés")
	check(VL.face_flip(Vector3(0, 0, 0), Vector3(2, 0, 0)) == false and VL.face_flip(Vector3(0, 0, 0), Vector3(0, 0, 2)) == true,
		"l'observation regarde du bon côté (x − z > 0 = droite de l'écran)")

	# 7. Sentiers de village : des bâtisses gagnent un raccord ; les lanternes jalonnent le village.
	var avant: int = (t["paths"] as Dictionary).size()
	var avant_keys: Dictionary = (t["paths"] as Dictionary).duplicate()
	IW._village_stubs(t)
	var apres: int = (t["paths"] as Dictionary).size()
	check(apres > avant, "des bâtisses rejoignent le réseau de sentiers (+%d cases)" % (apres - avant))
	var libres: bool = true
	for pc: Vector2i in (t["paths"] as Dictionary).keys():
		if avant_keys.has(pc):
			continue             # les sentiers d'origine finissent sur les lieux : on ne juge que les raccords
		if (t["water"] as Dictionary).has(pc) or (t["obstacles"] as Dictionary).has(pc) or (t["pois"] as Array).has(pc):
			libres = false
			break
	check(libres, "aucun raccord ne traverse l'eau, une bâtisse ou un lieu")
	var out: Array = []
	IW._village_lanterns(t, rng, out)
	check(not out.is_empty(), "des lanternes jalonnent les sentiers des villages (%d)" % out.size())
	var lanternes_ok: bool = true
	for e: Array in out:
		var c: Vector2i = AW.world_to_cell(Vector3(float(e[1]), 0.0, float(e[2])))
		if String(e[0]) != "plaza" or not IW.in_zone(t, c) or (t["paths"] as Dictionary).has(c) \
				or (t["obstacles"] as Dictionary).has(c) or (t["water"] as Dictionary).has(c):
			lanternes_ok = false
	check(lanternes_ok, "chaque lanterne est à côté du sentier, sur une case libre de la zone")

	if fails == 0:
		print("test_p7_villages : OK")
	else:
		print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
