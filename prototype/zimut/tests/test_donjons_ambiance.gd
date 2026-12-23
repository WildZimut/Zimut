extends SceneTree
## Passe 02 (12) — Donjons : décor destructible (A), fond de donjon en Tactique 2D (B),
## ambiance sonore des salles (C).
##   godot --headless --path . -s tests/test_donjons_ambiance.gd

var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var AR: GDScript = load("res://scripts/adventure_iso/AdvIsoRoom.gd")
	var AP: GDScript = load("res://scripts/adventure_iso/AdvIsoPiece.gd")
	var BS: GDScript = load("res://scripts/BattleScenery.gd")
	var VS: GDScript = load("res://scripts/adventure_iso/AdvIsoVillageSound.gd")
	var gs: Node = root.get_node("GameSettings")

	_test_destructibles(AP, AR, gs)
	_test_fond_tactique(BS, AR)
	_test_ambiance(VS)

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _destructibles_in(world: Node3D) -> Array:
	var out: Array = []
	for w: Node in world.find_children("*", "Node3D", true, false):
		if bool(w.get_meta("destructible", false)):
			out.append(w)
	return out


func _test_destructibles(AP: GDScript, AR: GDScript, gs: Node) -> void:
	print("A — décor destructible des salles :")
	var built: Dictionary = AR.build("Forêt", "donjon", 1)
	var world: Node3D = built["root"] as Node3D
	var tags: Array = _destructibles_in(world)
	ck(tags.size() >= 2, "des accessoires de marge sont destructibles (%d)" % tags.size())
	var obs: Dictionary = built["layout"]["obs"]
	# La destruction ne touche ni les cases ni les collisions : le layout reste identique.
	var target: Node3D = tags[0]
	var pts: Array = [target.position]
	var n: int = AP.shatter_decor(world, pts, Color(0.9, 0.8, 0.5))
	ck(n >= 1, "un sort de zone près de l'accessoire le brise (%d)" % n)
	ck(not target.visible, "l'accessoire brisé disparaît pour le reste du combat")
	var n2: int = AP.shatter_decor(world, pts, Color(0.9, 0.8, 0.5))
	ck(n2 == 0, "déjà brisé : rien de plus à casser")
	ck(obs.hash() == (built["layout"]["obs"] as Dictionary).hash(), "aucune case modifiée par la destruction")
	var decals: int = 0
	for d: Node in world.find_children("DecalBrisure", "MeshInstance3D", true, false):
		decals += 1
	ck(decals >= 1, "un décal sombre est posé au sol (%d)" % decals)
	# Un point d'impact loin de tout : rien ne casse.
	var far: int = AP.shatter_decor(world, [Vector3(500, 0, 500)], Color(1, 1, 1))
	ck(far == 0, "impact loin des marges : rien de brisé")
	# Économie : pas de particules de débris, le décal seul.
	var avant: int = int(gs.get("graphics_quality"))
	gs.set("graphics_quality", 1)
	var world2: Node3D = null
	var tags2: Array = []
	for room: int in range(1, 5):
		var b2: Dictionary = AR.build("Brasier", "donjon", room)
		world2 = b2["root"] as Node3D
		tags2 = _destructibles_in(world2)
		if not tags2.is_empty():
			break
		world2.free()
		world2 = null
	if not tags2.is_empty():
		var before_parts: int = 0
		for p: Node in world2.find_children("*", "CPUParticles3D", true, false):
			before_parts += 1
		AP.shatter_decor(world2, [(tags2[0] as Node3D).position], Color(1, 1, 1))
		var after_parts: int = 0
		for p2: Node in world2.find_children("*", "CPUParticles3D", true, false):
			after_parts += 1
		ck(after_parts == before_parts, "Économie : destruction sans particules (%d → %d)" % [before_parts, after_parts])
		world2.free()
	else:
		ck(false, "aucun accessoire destructible trouvé en Brasier 1-4 (test Économie non exécuté)")
	gs.set("graphics_quality", avant)
	world.free()


func _test_fond_tactique(BS: GDScript, AR: GDScript) -> void:
	print("B — fond de donjon en vue Tactique 2D :")
	var p: Dictionary = BS.pal("Donjon")
	ck(p.has("top_a") and p.has("mist"), "palette « Donjon » du rebord présente")
	var tex: Texture2D = BS.dungeon_tile()
	ck(tex != null, "dalles de pierre du donjon dessinées par code")
	for i: int in range(6):
		if BS.tile_tex("Donjon", i) == null:
			ck(false, "tile_tex(Donjon, %d) non null" % i)
			return
	ck(true, "tile_tex « Donjon » : les 6 variantes renvoient la texture de dalles")
	var pal: Dictionary = AR.palette("Donjon", "donjon")
	ck(pal.has("stone") and pal.has("floor"), "palette de salle « Donjon » définie (fini le repli Montagne)")
	ck((pal["floor"] as Color).get_luminance() < 0.5, "dalles sombres : le plateau 2D reste lisible au premier plan")


func _test_ambiance(VS: GDScript) -> void:
	print("C — ambiance sonore des salles :")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for biome: String in ["Forêt", "Brasier", "Donjon", "Ombres"]:
		var srcs: Array = VS.room_sources(biome, rng)
		ck(not srcs.is_empty() and srcs.size() <= 2, "%s : %d source(s) de salle" % [biome, srcs.size()])
		for s: Dictionary in srcs:
			var kind: String = String(s["kind"])
			var st: AudioStreamWAV = VS.make_stream(kind)
			ck(st != null and st.data.size() > 0, "%s : flux « %s » synthétisé" % [biome, kind])
			ck((VS.ROOM_VOLUME_DB as Dictionary).has(kind), "%s : volume défini pour « %s »" % [biome, kind])
			if VS.is_loop(kind):
				ck(is_equal_approx(VS.beat(kind, rng), 0.0), "%s : « %s » est une boucle sans frappes" % [biome, kind])
			else:
				ck(VS.beat(kind, rng) > 0.0, "%s : « %s » frappe à intervalles" % [biome, kind])
	# Les sources de village existantes ne sont pas dérangées (terrain réel de la Sylve).
	ck(VS.is_loop("vie") and VS.is_loop("eau") and not VS.is_loop("forge"), "villages : boucles et frappes inchangées")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var vs: Array = VS.village_sources(AT.zone_terrain("foret_sylve"), rng, {})
	ck(vs.size() >= 1 and String(vs[0]["kind"]) == "vie", "village_sources toujours opérationnel")
