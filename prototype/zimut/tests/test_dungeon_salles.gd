extends SceneTree
## Salles intérieures des donjons de Nation : la salle sert d'arène (AdvIsoRoom) et le portail s'allume une fois
## la salle nettoyée pour passer à la suivante.
##   godot --headless --path . -s tests/test_dungeon_salles.gd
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
	var IC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")

	# ── Type de salle : salles hautes pour le donjon final, salles basses pour les paliers ──
	ck(String(AR.kind_for("Forêt")) == "chateau", "donjon final : salles de château")
	ck(String(AR.kind_for("Forêt#1")) == "donjon", "palier intermédiaire : salles de donjon")

	# ── Construction de la salle (décor déjà livré, aucune planche à générer) ──
	var built: Dictionary = AR.build("Forêt", "chateau", 1)
	ck(not built.is_empty(), "salle construite pour la Forêt")
	var lay: Dictionary = built.get("layout", {})
	ck(int(lay.get("n", 0)) == int(AR.N), "plateau de salle %d × %d" % [int(AR.N), int(AR.N)])
	ck((lay.get("obs", {}) as Dictionary).is_empty(), "aucun obstacle sur le plateau de la salle")
	ck(int(lay.get("free", 0)) == int(AR.N) * int(AR.N), "%d cases jouables" % (int(AR.N) * int(AR.N)))
	var scene_root: Node3D = built.get("root") as Node3D
	ck(scene_root != null and scene_root.get_node_or_null("Sol") != null, "sol de la salle posé")
	var cards: int = 0
	if scene_root != null:
		for c: Node in scene_root.get_children():
			if c is MeshInstance3D and String(c.name) != "Sol":
				cards += 1
	ck(cards >= 4, "murs, porte et accessoires dressés (%d images)" % cards)
	var portal: Node3D = built.get("portal_node") as Node3D
	ck(portal != null and not portal.visible, "portail éteint tant que la salle n'est pas gagnée")
	ck(built.get("background") is Color, "ambiance de salle (fond sombre)")
	# Kit modulaire (déc. 2026) : murs, piliers, porte à battants, torches ; tapis seulement dans les salles de château
	if scene_root != null:
		ck(scene_root.get_node_or_null("MurFond") != null and scene_root.get_node_or_null("MurCote") != null, "deux murs de pierre au fond")
		var pieces: Dictionary = {}
		for ch: Node in scene_root.get_children():
			var pc: String = String(ch.get_meta("piece", ""))
			pieces[pc] = int(pieces.get(pc, 0)) + 1
		ck(int(pieces.get("Pilier", 0)) >= 4, "piliers le long des murs (%d)" % int(pieces.get("Pilier", 0)))
		ck(int(pieces.get("Torche", 0)) >= 3, "torches aux murs (%d)" % int(pieces.get("Torche", 0)))
		ck(scene_root.get_node_or_null("Tapis") != null, "salle de château : tapis d'apparat")
		ck(int(pieces.get("Estrade", 0)) == 1, "estrade au fond de la salle")
		var est: Node = scene_root.get_node_or_null("Estrade")
		ck(est != null and est.get_node_or_null("Trone") != null, "salle de château : un trône sur l'estrade")
		ck(int(pieces.get("Armoiries", 0)) >= 2, "écus aux armoiries sur les murs (%d)" % int(pieces.get("Armoiries", 0)))
		# V551 : l'étage en coupe autour de la salle (pièces voisines, cloisons, portes, meubles)
		var nb: Node = scene_root.get_node_or_null("PiecesVoisines")
		ck(nb != null, "pièces voisines autour de la grande salle")
		if nb != null:
			var cnt: Dictionary = {}
			for d: Node in nb.get_children():
				var nm: String = String(d.name).rstrip("0123456789").trim_suffix("@")
				for key: String in ["SolVoisin", "Cloison", "Passage", "Bibliotheque", "Lit", "Ratelier", "Foyer"]:
					if nm.begins_with(key) or String(d.name).contains(key) or String(d.get_meta("piece", "")) == key:
						cnt[key] = int(cnt.get(key, 0)) + 1
			ck(int(cnt.get("SolVoisin", 0)) >= 6, "sols des pièces voisines (%d)" % int(cnt.get("SolVoisin", 0)))
			ck(int(cnt.get("Cloison", 0)) >= 10, "cloisons des pièces voisines (%d)" % int(cnt.get("Cloison", 0)))
			ck(int(cnt.get("Passage", 0)) >= 4, "portes entre les pièces (%d)" % int(cnt.get("Passage", 0)))
		ck(int(pieces.get("Colonne", 0)) >= 3, "colonnes autour du plateau (%d)" % int(pieces.get("Colonne", 0)))
		ck(est != null and est.find_children("*", "", false, false).filter(func(x: Node) -> bool: return String(x.get_meta("piece", "")) == "Etendard").size() == 2, "deux étendards au pied de l'estrade")
		ck(scene_root.get_node_or_null("SolPlateau") != null, "plateau de combat distingué du reste de la salle")
		ck(built.get("door") is Node3D and (built["door"] as Node3D).visible, "porte à battants fermée")
		scene_root.free()
	var low: Dictionary = AR.build("Forêt", "donjon", 2)
	ck(not low.is_empty() and (low["root"] as Node3D).get_node_or_null("Tapis") == null, "salle basse : pas de tapis")
	var low_est: Node = (low["root"] as Node3D).get_node_or_null("Estrade")
	ck(low_est != null and low_est.get_node_or_null("Autel") != null, "salle basse : un autel à la place du trône")
	(low["root"] as Node3D).free()
	var all_ok: bool = true
	for b: String in ["Forêt", "Brasier", "Brumes", "Montagne", "Vents", "Ombres", "Désert", "Marées", "Cristaux", "Rouages"]:
		var r: Dictionary = AR.build(b, "chateau", 1)
		if r.is_empty() or r.get("portal_node") == null:
			all_ok = false
			print("   salle impossible pour ", b)
		else:
			(r["root"] as Node3D).free()
	ck(all_ok, "une salle pour chacune des dix Nations")

	# ── Combat dans la salle : entrée depuis la carte iso, arène de salle, portail vers la suivante ──
	var d: Dictionary = pm.new_game(4, "SalleDonjonTest")
	pm.rebuild_team(d, ["Sylvain", "Chasseur", "Tank"])
	d["campaign_mode"] = "adventure"
	pm.adventure_state(d)
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var zone: String = String((gm.active_save.get("adventure", {}) as Dictionary).get("zone", "foret_sylve"))
	var pois: Dictionary = pm.adventure_zone_pois(zone)
	var key: String = ""
	for k: String in pois.keys():
		if Dungeons.is_dungeon(pois[k] as Dictionary):
			key = k
			break
	ck(key != "", "donjon présent sur la carte de la zone")

	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await process_frame
	if key == "":
		_end()
		return
	sc._enter_dungeon(key, pois[key] as Dictionary)
	ck(int(IC.pending.get("room", 0)) == 1, "première salle transmise au combat")
	ck(String(IC.pending.get("dungeon", "")) == String(pois[key].get("guardian", "")), "clé du donjon transmise au combat")
	await process_frame
	await process_frame
	var cs: Node = current_scene
	ck(cs != null and String(cs.scene_file_path) == "res://scenes/IsoCombat.tscn", "scène de combat chargée")
	ck(cs != null and String(cs.name) == "Main" and root.get_node_or_null("Main/GridManager") != null,
		"/root/Main/GridManager présent (règles, HUD et IA le retrouvent)")
	if cs == null or String(cs.scene_file_path) != "res://scenes/IsoCombat.tscn":
		_end()
		return
	await create_timer(0.4).timeout
	ck(int(gm.grid_size) == int(AR.N), "plateau de combat = salle (%d cases)" % int(gm.grid_size))
	ck(bool(cs.call("_room_mode")), "combat en mode salle")
	ck(cs.get_node_or_null("Salle") != null, "salle construite dans la scène de combat")
	var port2: Node3D = (cs.get("_room") as Dictionary).get("portal_node") as Node3D
	ck(port2 != null and not port2.visible, "portail encore éteint pendant le combat")

	var door2: Node3D = (cs.get("_room") as Dictionary).get("door") as Node3D
	cs.call("show_portal")
	ck(port2 != null and port2.visible, "portail allumé une fois la salle nettoyée")
	ck(door2 == null or not door2.visible, "les battants de la porte s'effacent devant le portail")
	ck(cs.get_node_or_null("PortailSalle") != null, "bouton du portail proposé au joueur")

	var adv: Dictionary = gm.active_save.get("adventure", {})
	Dungeons.win_room(adv, String(IC.pending.get("dungeon", "")), 0.99, true)
	ck(int(Dungeons.current_room(adv, String(IC.pending.get("dungeon", "")))) == 2, "la victoire avance l'expédition")
	cs.call("through_portal")
	ck(int(IC.pending.get("room", 0)) == 2, "le portail mène à la salle 2")
	_end()


func _end() -> void:
	print("échecs : %d" % fails)
	quit(1 if fails > 0 else 0)
