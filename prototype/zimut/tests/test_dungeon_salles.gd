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
	if scene_root != null:
		scene_root.free()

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

	cs.call("show_portal")
	ck(port2 != null and port2.visible, "portail allumé une fois la salle nettoyée")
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
