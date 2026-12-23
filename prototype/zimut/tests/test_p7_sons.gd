extends SceneTree
## P7.6 — Ambiance sonore localisée des villages.
##   • moteur AdvIsoVillageSound : sources par village (vie, forge, eau, moutons), atténuation,
##     rythme des frappes, flux synthétisés (boucles refermées, frappes sèches) ;
##   • tout est statique et sans rendu : la scène crée les joueurs 3D (non testée ici).
##
## Lancement : godot --headless --path . -s tests/test_p7_sons.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var VS: GDScript = load("res://scripts/adventure_iso/AdvIsoVillageSound.gd")
	var VL: GDScript = load("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	check(VS != null and VL != null and AT != null and IW != null, "le moteur sonore et ses dépendances se chargent")
	if VS == null or VL == null or AT == null or IW == null:
		print("ÉCHECS : %d" % fails)
		quit(1)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 777

	# 1. Atténuation : plein volume près du héros, silence au loin, décroissance douce entre les deux.
	check(VS.attenuation(0.0) == 1.0 and VS.attenuation(VS.FULL) == 1.0, "plein volume à moins de FULL m")
	check(VS.attenuation(VS.HEAR) == 0.0 and VS.attenuation(VS.HEAR + 10.0) == 0.0, "silence au-delà de HEAR m")
	var mono: bool = true
	var prev: float = 2.0
	var d: float = VS.FULL
	while d < VS.HEAR:
		var a: float = VS.attenuation(d)
		if a > prev or a < 0.0 or a > 1.0:
			mono = false
		prev = a
		d += 0.5
	check(mono and prev < 0.2, "l'atténuation décroît doucement entre FULL et HEAR")

	# 2. Sources d'un village synthétique : vie au centre, forge près d'une bâtisse, eau au bord
	#    de l'eau, moutons près du mouton ; cellules valides ; tirage déterministe.
	var fake := {"size": Vector2i(14, 14), "voids": {}, "water": {Vector2i(2, 2): true, Vector2i(2, 3): true, Vector2i(3, 2): true},
		"obstacles": {Vector2i(8, 8): true, Vector2i(8, 9): true, Vector2i(9, 8): true}, "paths": {Vector2i(5, 5): true},
		"pois": [Vector2i(6, 6)], "gates": [], "dock_cells": {}, "bridge_clear": {}, "villages": [Vector2i(6, 6)]}
	var sheep_cell := Vector2i(7, 7)
	var s1: Array = VS.village_sources(fake, rng, {0: sheep_cell})
	var kinds: Dictionary = {}
	var cells_ok: bool = true
	for s: Dictionary in s1:
		var kind: String = String(s["kind"])
		kinds[kind] = true
		var c: Vector2i = s["cell"]
		match kind:
			"vie", "nuit":
				cells_ok = cells_ok and c == Vector2i(6, 6)
			"forge", "eau":
				cells_ok = cells_ok and VL.cell_free(fake, c)
			"moutons":
				cells_ok = cells_ok and c == sheep_cell
	# Passe 02 (06) : les grillons (« nuit ») s'ajoutent aux quatre sources d'origine.
	check(kinds.size() == 5 and cells_ok, "les cinq sources du village sont proposées et posées juste (%s)" % [kinds.keys()])
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	var s2: Array = VS.village_sources(fake, rng2, {0: sheep_cell})
	var pareil: bool = s1.size() == s2.size()
	for i: int in range(s1.size()):
		if String(s1[i]["kind"]) != String(s2[i]["kind"]) or (s1[i]["cell"] as Vector2i) != (s2[i]["cell"] as Vector2i):
			pareil = false
	check(pareil, "les sources sont déterministes (même tirage, mêmes sources)")
	var vide := {"size": Vector2i(10, 10), "voids": {}, "water": {}, "obstacles": {}, "paths": {}, "pois": [Vector2i(5, 5)],
		"gates": [], "dock_cells": {}, "bridge_clear": {}, "villages": [Vector2i(5, 5)]}
	var s3: Array = VS.village_sources(vide, rng, {})
	check(s3.size() == 2 and String(s3[0]["kind"]) == "vie" and String(s3[1]["kind"]) == "nuit",
		"sans bâtisse ni eau, il reste la vie du village et les grillons")

	# 3. Terrain réel : chaque village de la Sylve a au moins sa source de vie, cellules dans la zone.
	var t: Dictionary = AT.zone_terrain("foret_sylve")
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = absi(hash("foret_sylve" + "villagesons"))
	var src: Array = VS.village_sources(t, rng3, {})
	var par_village: Dictionary = {}
	var dans_zone: bool = true
	for s4: Dictionary in src:
		var k4: String = String(s4["kind"])
		var c4: Vector2i = s4["cell"]
		par_village[k4] = int(par_village.get(k4, 0)) + 1
		if not IW.in_zone(t, c4):
			dans_zone = false
		if k4 == "eau" and not VL.cell_free(t, c4):
			dans_zone = false
	check(not (t["villages"] as Array).is_empty() and int(par_village.get("vie", 0)) == (t["villages"] as Array).size(),
		"chaque village a sa source de vie (%d villages)" % (t["villages"] as Array).size())
	check(dans_zone, "les sources du terrain réel sont dans la zone (et l'eau sur une case libre)")
	check(int(par_village.get("forge", 0)) >= 1, "au moins une forge sonne dans les villages (%d)" % int(par_village.get("forge", 0)))

	# 4. Rythme des frappes : forge saccadée avec vraies pauses, moutons espacés, boucles continues.
	var b1: bool = true
	var b2: bool = true
	var pauses: bool = false
	for i2: int in range(80):
		var bf: float = VS.beat("forge", rng)
		if bf < 0.8 or bf > 5.0 or (bf > 1.6 and bf < 3.0):
			b1 = false
		pauses = pauses or bf > 3.0
		var bm: float = VS.beat("moutons", rng)
		if bm < 7.0 or bm > 15.0:
			b2 = false
	check(b1 and pauses, "les coups de marteau sont saccadés (0,8–1,6 s, pause parfois)")
	check(b2, "les bêlements sont espacés (7–15 s)")
	check(VS.beat("vie", rng) == 0.0 and VS.beat("eau", rng) == 0.0, "le brouhaha et l'eau sont des boucles continues")
	check(VS.is_loop("vie") and VS.is_loop("eau") and not VS.is_loop("forge") and not VS.is_loop("moutons"), "is_loop distingue boucles et frappes")

	# 5. Flux synthétisés : boucles refermées sur elles-mêmes, frappes sèches 16 bits au bon taux.
	for k5: String in ["vie", "eau"]:
		var st: AudioStreamWAV = VS.make_stream(k5)
		check(st != null and st.data.size() > 0 and st.loop_mode == AudioStreamWAV.LOOP_FORWARD \
			and st.loop_end == st.data.size() / 2 and st.loop_begin == 0, "boucle « %s » synthétisée et refermée" % k5)
	for k6: String in ["forge", "moutons"]:
		var st2: AudioStreamWAV = VS.make_stream(k6)
		check(st2 != null and st2.data.size() > 0 and st2.loop_mode == AudioStreamWAV.LOOP_DISABLED \
			and st2.format == AudioStreamWAV.FORMAT_16_BITS and st2.mix_rate == VS.RATE, "frappe « %s » synthétisée (16 bits, %d Hz)" % [k6, VS.RATE])

	if fails == 0:
		print("test_p7_sons : OK")
	else:
		print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
