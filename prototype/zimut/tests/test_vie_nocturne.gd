extends SceneTree
## Passe 02 (06) : la vie nocturne des villages de la Sylve.
## Vérifie : détection de la nuit déterministe à heure fixe, comportements de nuit (maison/foyer,
## garde en ronde, mouton exclu), durées de nuit, halos de fenêtres posés par le plan, source
## sonore « nuit » (grillons) proposée et bouclée.
## Lancement : godot --headless --path . -s tests/test_vie_nocturne.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var W: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var VL: GDScript = load("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
	var VS: GDScript = load("res://scripts/adventure_iso/AdvIsoVillageSound.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	await process_frame

	# ── 1) nuit déterministe à heure fixe (aube / journée / crépuscule / nuit)
	check(not W.is_night(0.0) and not W.is_night(0.5), "aube et journée : pas la nuit")
	check(not W.is_night(0.72), "crépuscule : pas encore la nuit")
	check(W.is_night(0.80) and W.is_night(0.9) and not W.is_night(0.97), "nuit entre 0.76 et 0.97")
	check(absf(W.nightness(0.5)) < 0.001, "journée : aucune lumière de nuit")
	check(W.nightness(0.86) > 0.9, "pleine nuit : fenêtres à pleine intensité")
	check(absf(W.nightness(0.5)) <= W.nightness(0.75) and W.nightness(0.75) < W.nightness(0.86),
		"rampe nocturne croissante au crépuscule")

	# ── 2) comportements de nuit déterministes (même heure, même tirage → même comportement)
	rng.seed = 7
	var forgeron: Dictionary = VL.METIERS[0]
	var garde: Dictionary = VL.METIERS[4]
	var r1: Array = []
	for i: int in range(40):
		r1.append(VL.pick_night_behavior(rng, forgeron))
	rng.seed = 7
	var r2: Array = []
	for i: int in range(40):
		r2.append(VL.pick_night_behavior(rng, forgeron))
	check(r1 == r2, "comportements de nuit déterministes (même graine)")
	var ok_night: bool = true
	for b: String in r1:
		if not b in ["maison", "foyer", "pause"]:
			ok_night = false
	check(ok_night, "la nuit, un habitant rentre, se rassemble ou marque une pause — rien d'autre")
	var garde_night: Array = []
	for i: int in range(40):
		garde_night.append(VL.pick_night_behavior(rng, garde))
	var ronde: bool = false
	for b2: String in garde_night:
		if b2 == "flaner":
			ronde = true
	check(ronde, "le garde reste en ronde la nuit")

	# ── 3) durées de nuit : rester chez soi / au foyer dure plus longtemps qu'une pause
	rng.seed = 13
	var dm: float = VL.night_duration("maison", rng)
	var df: float = VL.night_duration("foyer", rng)
	var dp: float = VL.night_duration("pause", rng)
	check(dm > dp and df > dp, "durées de nuit cohérentes (%.1f / %.1f / %.1f s)" % [dm, df, dp])

	# ── 4) fenêtres allumées : un halo par case de porte du plan, alpha piloté par la nuit
	var t: Dictionary = (load("res://scripts/AdventureTerrain.gd") as GDScript).zone_terrain("foret_sylve")
	var plan: Dictionary = W.settlement_plan(t)
	var root_w: Node3D = Node3D.new()
	root.add_child(root_w)
	var wins: Array = W.add_night_windows(root_w, plan)
	check(wins.size() == (plan.get("doors", {}) as Dictionary).size() and wins.size() > 0,
		"un halo de fenêtre par bâtisse du plan (%d)" % wins.size())
	var all_hidden: bool = true
	for w: Sprite3D in wins:
		if (w.modulate as Color).a > 0.01:
			all_hidden = false
	check(all_hidden, "le jour, les fenêtres sont éteintes (alpha 0)")
	check(W.add_night_windows(root_w, {}).is_empty(), "plan vide (hors Sylve) : aucune fenêtre")

	# ── 5) ambiance sonore nocturne : source proposée par village, boucle synthétisée
	var sources: Array = VS.village_sources(t, rng, {})
	var nuit: int = 0
	for s: Dictionary in sources:
		if String(s["kind"]) == "nuit":
			nuit += 1
	check(nuit == (t.get("villages", []) as Array).size(), "une source « nuit » proposée par village")
	check(VS.is_loop("nuit"), "les grillons sont une boucle continue")
	var st: AudioStreamWAV = VS.make_stream("nuit")
	check(st != null and st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.data.size() > 0,
		"grillons synthétisés, boucle refermée")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
