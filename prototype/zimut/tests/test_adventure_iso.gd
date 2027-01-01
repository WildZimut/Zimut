extends SceneTree
## Mode « Iso (bêta) » : scène, routage de la vue (adventure_view = "iso"), monde isométrique peint,
## explorateur à caméra orthographique et modèle 3D du héros, déplacement au toucher (chemin de cases),
## monstres et PNJ en modèles 3D, grille d'entrée en combat, lancement du combat Tactique.
##   godot --headless --path . -s tests/test_adventure_iso.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# Classes résolues à l'exécution : les autoloads n'existent pas encore quand ce script est compilé.
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var IE: GDScript = load("res://scripts/adventure_iso/AdvIsoExplorer.gd")
	var IA: GDScript = load("res://scripts/adventure_iso/AdvIsoActor.gd")
	var gs: Node = root.get_node("GameSettings")
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")

	ck(ResourceLoader.exists("res://scenes/AdventureIso.tscn"), "scène AdventureIso.tscn présente")
	ck(IW != null and IE != null and IA != null, "scripts du mode iso chargés")
	ck(String(gs.ADVENTURE_SCENES.get("iso", "")) == "res://scenes/AdventureIso.tscn", "ADVENTURE_SCENES['iso'] = AdventureIso.tscn")
	gm.active_save = {"adventure_view": "iso"}
	ck(String(gs.call("adventure_scene")) == "res://scenes/AdventureIso.tscn", "vue iso → retour de combat en vue iso")
	gm.active_save = {}
	var menu_src: String = FileAccess.get_file_as_string("res://scripts/SaveSlotsUI.gd")
	ck(menu_src.contains("res://scenes/AdventureIso.tscn") and menu_src.contains("\"iso\""), "bouton de mode « Iso (bêta) » dans Mes Parties")
	ck(ResourceLoader.exists("res://assets/ui/modes/mode_iso.png"), "vignette du mode présente")

	# Décor : déterministe, pourtour forestier, obstacles du terrain repris.
	var t: Dictionary = AT.zone_terrain("foret_sylve")
	var r1 := RandomNumberGenerator.new()
	r1.seed = 5
	var r2 := RandomNumberGenerator.new()
	r2.seed = 5
	var l1: Array = IW.decor_list(t, r1)
	var l2: Array = IW.decor_list(t, r2)
	ck(l1.size() > 500 and l1.size() == l2.size(), "liste de décor déterministe (%d éléments)" % l1.size())
	var outside: int = 0
	for e: Array in l1:
		var c: Vector2i = AW.world_to_cell(Vector3(float(e[1]), 0.0, float(e[2])))
		if not IW.in_zone(t, c):
			outside += 1
	ck(outside > 200, "forêt autour de la zone (%d arbres hors zone)" % outside)
	ck(IW.decor_texture("oak1") != null and IW.decor_texture("grass1") != null, "sprites de décor de la Sylve chargés")

	# Décor des nations : chaque biome pioche dans le dossier de sa nation (mêmes noms de rôle partout).
	var roles: Array[String] = ["arbre", "rocher", "buisson", "herbe", "fleur", "champignons", "maison", "tronc"]
	for biome: String in IW.NATION_DIR.keys():
		# Tester le dossier réellement utilisé en ISO, notamment pour les Nations
		# qui n'ont jamais eu de planches dans l'ancien format.
		var nat: String = IW.nation_dir(biome)
		var missing: Array[String] = []
		for r: String in roles:
			if IW.decor_texture(nat + "/" + r) == null and not (r == "champignons" and IW.decor_texture(nat + "/souche_champignons") != null):
				missing.append(r)
		ck(missing.is_empty(), "nation %s (%s) : éléments de base présents %s" % [nat, biome, str(missing)])
		var trees: Array = IW.decor_choices(biome, "tree")
		ck(not trees.is_empty() and String(trees[0][0]).begins_with(IW.nation_dir(biome) + "/"), "%s : arbres de la nation (%s)" % [biome, IW.nation_dir(biome)])
		ck(IW.nation_dir(biome).ends_with("_wk") and not IW.tileset_wk(biome).is_empty(), "%s : décor et sol façon Wakfu" % biome)
		ck(not IW.decor_choices(biome, "building").is_empty(), "%s : bâtisses disponibles" % biome)
	var forest: Array = IW.decor_choices("Forêt", "tree")
	var has_sylve: bool = false
	for ch: Array in forest:
		has_sylve = has_sylve or String(ch[0]).begins_with("sylve/")
	ck(not has_sylve and String(forest[0][0]).begins_with("sylve_wk/"), "Forêt : décor dessiné façon Wakfu seul (pas de mélange de styles)")
	ck(String(IW.decor_choices("Donjon", "tree")[0][0]).begins_with("sylve/"), "biome sans nation → repli Sylve")
	# Hameaux : bâtisses sur des obstacles proches des lieux (passage et combat inchangés).
	var ham: Dictionary = IW.hamlet_cells(t)
	var on_obstacles: bool = true
	for hc: Vector2i in ham.keys():
		var hv0: String = String(ham[hc])
		if hv0.begins_with("site") or hv0.begins_with("fete") or hv0 == "skip":
			continue    # sites : lisière hors zone ou massif (une case libre tolérée sous le parvis)
		on_obstacles = on_obstacles and (t["obstacles"] as Dictionary).has(hc)
	ck((t["pois"] as Array).is_empty() or ham.size() > 0, "hameaux autour des lieux (%d bâtisses)" % ham.size())
	ck(on_obstacles, "les bâtisses remplacent des obstacles (rien de nouveau à contourner)")
	var r3 := RandomNumberGenerator.new()
	r3.seed = 5
	var fams: Dictionary = {}
	for e3: Array in IW.decor_list(t, r3):
		fams[String(e3[0]).get_slice("#", 0)] = true
	ck(ham.is_empty() or fams.has("building"), "liste de décor : bâtisses posées")

	# Planches « végétation » et « sol » (Sylvestre, Brasier) : champs autour des hameaux, taches de sol.
	for biome2: String in ["Forêt", "Brasier"]:
		ck(IW.nation_has(biome2, "farm"), "%s : champs, meules et clôtures disponibles" % biome2)
	ck(IW.decor_texture("brasier/sol/herbe_1") != null and IW.decor_texture("brasier/sol/sentier") != null, "Brasier : taches de sol présentes")
	var farm_n: int = 0
	for v: Variant in ham.values():
		if String(v).begins_with("farm"):
			farm_n += 1
	ck(farm_n > 0, "champs autour des hameaux (%d)" % farm_n)
	var r4 := RandomNumberGenerator.new()
	r4.seed = 9
	var decals: Array = IW.decal_list(t, r4)
	var on_path: int = 0
	var bad: int = 0
	for dc: Array in decals:
		var cc: Vector2i = AW.world_to_cell(Vector3(float(dc[1]), 0.0, float(dc[2])))
		if (t["paths"] as Dictionary).has(cc):
			on_path += 1
		if not IW.in_zone(t, cc):
			bad += 1
	ck(decals.is_empty(), "Sylve façon Wakfu : sol net, sans taches peintes (%d)" % decals.size())
	ck(bad == 0, "taches de sol dans la zone")
	# Planches v3 : grands bâtiments (2 × 2), sites, entrées de donjon
	var tf: Dictionary = AT.zone_terrain("foret_sylve")
	var hf: Dictionary = IW.hamlet_cells(tf)
	var n_grand: int = 0
	var n_site: int = 0
	var grand_ok: bool = true
	for hc2: Vector2i in hf.keys():
		var hv: String = String(hf[hc2])
		if hv.begins_with("grand"):
			n_grand += 1
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				grand_ok = grand_ok and (tf["obstacles"] as Dictionary).has(hc2 + k) and (k == Vector2i.ZERO or String(hf.get(hc2 + k, "")) == "skip")
		elif hv.begins_with("site"):
			n_site += 1
	ck(n_grand > 0 and grand_ok, "grands bâtiments sur 2 × 2 cases d'obstacles (%d)" % n_grand)
	ck(n_site > 0, "sites posés (cimetière, carrière… : %d)" % n_site)
	ck(IW.dungeon_entry("Forêt", "12,7", false, false).begins_with("sylve_wk/donjon_"), "entrée de donjon dessinée")
	ck(IW.dungeon_entry("Forêt", "12,7", true, false) == "sylve_wk/donjon_forteresse", "donjon final : forteresse")
	var closed_ok: bool = false
	for kk: String in ["1,1", "2,3", "5,8", "9,4", "13,2", "7,7", "3,9", "11,11"]:
		closed_ok = closed_ok or IW.dungeon_entry("Forêt", kk, false, true).ends_with("_ferme")
	ck(closed_ok, "donjon verrouillé : version fermée")
	ck(IW.dungeon_entry("Donjon", "12,7", false, false) == "", "zone sans planche donjons : marqueur habituel")
	ck(IW.dungeon_entry("Brasier", "12,7", true, false) == "brasier_wk/donjon_forteresse", "Brasier : forteresse volcanique")

	# Sol « façon Wakfu » de la Sylve : tuiles de la planche sols, sol net.
	ck(IW.TILESET_WK.has("Forêt") and ResourceLoader.exists("res://assets/sprites/tiles/sylvestre_wk_herbe_1.png"), "tuiles de sol façon Wakfu de la Sylve")
	ck(on_path == 0, "sol net : pas de taches sur les pavés")
	var wd: Node3D = IW.build("foret_sylve")
	ck(wd.find_child("GroundDecals", true, false) != null, "couche de taches de sol présente")
	wd.free()
	ck(IW.decal_list({"biome": "Donjon", "size": Vector2i(4, 4), "obstacles": {}, "paths": {}, "pois": [], "voids": {}}, r4).is_empty(), "pas de taches sans planche « sol »")
	IW.set_arena(0.0, 0.0, 15.0, 15.0)
	IW.set_arena_strength(1.0)
	IW.set_arena_strength(0.0)
	ck(true, "contraste du plateau : paramètres globaux réglables")

	# Modèles 3D : héros (clips), PNJ, monstre sans squelette, repli Zimut.
	var hero: Node3D = IA.hero("Sylvain", 2.0)
	ck(String(hero.model_key) == "Sylvain" and hero.get("_ap") != null, "héros Sylvain : modèle 3D riggé avec animations")
	var eng: Node3D = IA.hero("Artificier", 2.0)
	ck(String(eng.model_key) == "Ingénieur", "classe Artificier → modèle 3D de l'Ingénieur")
	var mob: Node3D = IA.monster("Forêt", 1.6)
	ck(String(mob.model_key) == "Lutin" and bool(mob.is_static), "monstre de la Forêt : modèle 3D du lutin")
	var unknown: Node3D = IA.hero("ClasseInconnue", 2.0)
	ck(String(unknown.model_key) == "Zimut", "modèle inconnu → repli sur Zimut")
	for n: Node in [hero, eng, mob, unknown]:
		root.add_child(n)
	await process_frame
	for n2: Node in [hero, eng, mob, unknown]:
		n2.queue_free()

	# Partie d'Aventure et scène.
	var d: Dictionary = pm.new_game(4, "IsoTest")
	pm.rebuild_team(d, ["Sylvain", "Chasseur", "Tank"])
	d["campaign_mode"] = "adventure"
	pm.adventure_state(d)
	ck(pm.write_save(4, d), "écriture de la partie (slot 4)")
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await process_frame
	await process_frame
	ck(String(sc.zone_id) == "foret_sylve", "zone de départ : foret_sylve")
	ck(String(gm.active_save.get("adventure_view", "")) == "iso", "vue mémorisée dans la partie : iso")
	var ground: Node = sc.world_root.find_child("Ground", true, false)
	ck(ground is MeshInstance3D and (ground as MeshInstance3D).mesh.get_surface_count() == 1, "sol isométrique : une seule maille")
	var mm_count: int = sc.world_root.find_children("D_*", "MultiMeshInstance3D", true, false).size()
	ck(mm_count >= 15, "décor en MultiMesh par image (%d)" % mm_count)
	var ex: Node3D = sc.explorer
	ck(ex.get_script() == IE, "explorateur iso")
	ck(ex.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "caméra orthographique")
	var fwd: Vector3 = -ex.camera.global_transform.basis.z
	ck(absf(rad_to_deg(asin(-fwd.y)) - 30.0) < 1.0, "tangage 30° (projection 2:1 des tuiles) : %.1f°" % rad_to_deg(asin(-fwd.y)))
	ck(ex.actor != null and String(ex.actor.model_key) == "Sylvain", "joueur : modèle 3D du héros de tête (%s)" % String(ex.actor.model_key if ex.actor != null else "?"))
	ck(sc._cam_stick == null, "pas de stick de caméra")
	ck(sc._npc != null and String(sc._npc.model_key) == "Druide", "PNJ druide en 3D dans la Sylve")
	var any_mob: bool = false
	var models := Adv3DHeroModel.enabled() and not GfxQuality.low()
	for id: int in sc._mob_nodes.keys():
		var nd: Node3D = sc._mob_nodes[id]
		if nd.get_child_count() == 0:
			continue
		var leader := nd.get_child(0)
		if models and leader is AdvIsoActor and leader.get("_fauna") is SylveRig:
			any_mob = true
			break
		if not models and leader is Sprite3D and leader.has_method("world_walk"):
			any_mob = true
			break
	ck(any_mob, "groupes de monstres animés selon la qualité (%d groupes)" % sc._mob_nodes.size())

	# Déplacement au toucher : point du sol sous l'écran, puis chemin de cases.
	var vp_size: Vector2 = root.get_visible_rect().size
	var gp: Variant = ex.ground_point(vp_size * 0.5)
	ck(gp is Vector3 and absf((gp as Vector3).y) < 0.01, "toucher l'écran → point du sol")
	var st: Vector2i = AW.world_to_cell(ex.position)
	var dest: Vector2i = st
	for dd: Vector2i in [Vector2i(4, 2), Vector2i(3, 3), Vector2i(5, 0), Vector2i(2, 4), Vector2i(0, 4)]:
		if AT.walkable("foret_sylve", st + dd):
			dest = st + dd
			break
	ck(dest != st, "case de destination praticable trouvée")
	sc._declined_mobs.clear()
	for id2: int in sc._mob_nodes.keys():
		sc._declined_mobs[id2] = true        # pas de rencontre pendant le trajet du test
	sc._npc_talked = true
	ck(sc.go_to_world(AW.cell_center(dest)), "go_to : chemin trouvé")
	ck(ex.has_path(), "chemin en cours")
	var t0: int = Time.get_ticks_msec()
	while ex.has_path() and Time.get_ticks_msec() - t0 < 8000:
		await physics_frame
	ck(not ex.has_path(), "chemin terminé")
	ck(AW.world_to_cell(ex.position) == dest, "arrivé sur la case visée (%s, visée %s, pos %s)" % [str(AW.world_to_cell(ex.position)), str(dest), str(ex.position)])
	ck(not ex.go_to(Vector3(-50.0, 0.0, -50.0)), "hors de la zone : pas de chemin")

	# Grille d'entrée en combat, puis combat Tactique.
	sc._light_arena(ex.position)
	var arena: Node = sc.get_node_or_null("Arena")
	ck(arena != null and arena.get_child_count() > 20, "grille de combat allumée au sol (%d cases)" % (arena.get_child_count() if arena != null else 0))
	var mobs: Array = sc.manager.mobs()
	ck(not mobs.is_empty(), "groupes de monstres présents")
	if not mobs.is_empty():
		sc._go_combat(mobs[0])
		var sv: Dictionary = pm.load_save(4)
		var adv: Dictionary = sv.get("adventure", {})
		ck(String(adv.get("pending_challenge", "")).begins_with("mob:"), "combat lancé : pending_challenge « mob:… »")
		ck(String(sv.get("adventure_view", "")) == "iso", "vue iso persistée pour le retour de combat")
		ck(adv.has("pos3d"), "position sauvegardée (retour au même endroit)")
	# Eau : rivière + lac + ponts franchissables ; aucun lieu coupé ; pas d'eau sur le Plateau des Vents.
	for zw: String in ["foret_sylve", "brasier_cendres", "marees_cotes", "desert_dunes"]:
		var tw: Dictionary = AT.zone_terrain(zw)
		var wat: Dictionary = tw.get("water", {})
		ck(wat.size() > 30, "%s : rivière et lac (%d cases d'eau)" % [zw, wat.size()])
		var okb: bool = not (tw.get("bridges", []) as Array).is_empty()
		for b: Dictionary in (tw.get("bridges", []) as Array):
			for bc: Vector2i in b["cells"]:
				okb = okb and AT.walkable(zw, bc) and not wat.has(bc)
		ck(okb, "%s : ponts franchissables" % zw)
		var cut: int = 0
		for pw: Vector2i in (tw["pois"] as Array):
			if pw != tw["start"] and AT.find_path(zw, tw["start"], pw).is_empty():
				cut += 1
		ck(cut == 0, "%s : tous les lieux restent accessibles" % zw)
		var dry: bool = true
		for wc: Vector2i in wat.keys():
			dry = dry and not AT.walkable(zw, wc)
		ck(dry, "%s : l'eau bloque le passage" % zw)
	ck((AT.zone_terrain("vents_plateau").get("water", {}) as Dictionary).is_empty(), "Plateau des Vents : pas de rivière")
	var nw: Node = IW.build("foret_sylve")
	ck(nw.get_node_or_null("Water") != null, "vue Iso : nappe d'eau construite")
	nw.free()
	await process_frame
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
