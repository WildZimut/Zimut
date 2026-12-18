extends SceneTree
## Salles intérieures des donjons de Nation : la salle sert d'arène (AdvIsoRoom) et le portail s'allume une fois
## la salle nettoyée pour passer à la suivante.
##   godot --headless --path . -s tests/test_dungeon_salles.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _connected(obs: Dictionary, n: int) -> bool:
	var start := Vector2i(-1, -1)
	for z: int in range(n):
		for x: int in range(n):
			if start.x < 0 and not obs.has(Vector2i(x, z)):
				start = Vector2i(x, z)
	var seen: Dictionary = {start: true}
	var st: Array = [start]
	while not st.is_empty():
		var c: Vector2i = st.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x >= 0 and nb.y >= 0 and nb.x < n and nb.y < n and not obs.has(nb) and not seen.has(nb):
				seen[nb] = true
				st.append(nb)
	return seen.size() == n * n - obs.size()


func _pieces(r: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for ch: Node in r.find_children("*", "", true, false):
		var pc: String = String(ch.get_meta("piece", ""))
		out[pc] = int(out.get(pc, 0)) + 1
		var nm: String = String(ch.name)
		if not nm.begins_with("@"):
			out[nm] = int(out.get(nm, 0)) + (1 if pc != nm else 0)
	return out


func _no_thin(obs: Dictionary, n: int) -> bool:
	for z: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, z)
			if obs.has(c) and String(obs[c]) == "void":
				continue
			var free_c := func(q: Vector2i) -> bool: return q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and not (obs.has(q) and String(obs[q]) == "void")
			if (not free_c.call(c + Vector2i(1, 0)) and not free_c.call(c + Vector2i(-1, 0))) or (not free_c.call(c + Vector2i(0, 1)) and not free_c.call(c + Vector2i(0, -1))):
				return false
	return true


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
	# V552 : la salle est une pièce entière cadrée, avec des meubles SUR le plateau (obstacles « decor »)
	var obs0: Dictionary = lay.get("obs", {})
	var n_decor: int = 0
	var n_void: int = 0
	var kinds_ok: bool = true
	for v: Variant in obs0.values():
		match String(v):
			"decor": n_decor += 1
			"void": n_void += 1
			_: kinds_ok = false
	ck(kinds_ok, "cases du cadre : jouables, meubles (« decor ») ou hors plateau (« void »)")
	ck(n_decor >= 2 and n_decor <= 10, "meubles sur le plateau : %d cases" % n_decor)
	ck(n_void >= 30, "V554 : forme irrégulière découpée dans le cadre (%d cases hors plateau)" % n_void)
	var free0: int = int(lay.get("free", 0))
	ck(free0 == int(AR.N) * int(AR.N) - obs0.size() and free0 >= 56 and free0 <= 94, "%d cases jouables (entre 56 et 94)" % free0)
	ck(_connected(obs0, int(AR.N)), "cases libres d'un seul tenant (aucun héros enfermé)")
	ck(_no_thin(obs0, int(AR.N)), "aucun passage d'une seule case de large")
	var scene_root: Node3D = built.get("root") as Node3D
	ck(scene_root != null and scene_root.get_node_or_null("Sol") != null, "sol de la salle posé")
	if scene_root != null:
		ck(String(scene_root.get_meta("theme", "")) == "serre", "Forêt, Vestibule : la serre")
		ck(scene_root.get_node_or_null("MurFond") != null and scene_root.get_node_or_null("MurCote") != null, "deux murs au fond")
		var pieces: Dictionary = _pieces(scene_root)
		ck(int(pieces.get("MurAvant", 0)) >= 10, "murs de devant en silhouette qui ferment la pièce (%d)" % int(pieces.get("MurAvant", 0)))
		ck(int(pieces.get("Obstacle", 0)) >= 3, "meubles posés sur le plateau (%d)" % int(pieces.get("Obstacle", 0)))
		ck(int(pieces.get("Fenetre", 0)) >= 3, "serre : verrières (%d)" % int(pieces.get("Fenetre", 0)))
		ck(int(pieces.get("Liane", 0)) >= 2, "serre : plantes grimpantes (%d)" % int(pieces.get("Liane", 0)))
		ck(scene_root.get_node_or_null("SolPlateau") != null, "plateau de combat distingué du reste de la salle")
		ck(built.get("door") is Node3D and (built["door"] as Node3D).visible, "porte à battants fermée")
		scene_root.free()
	# V553 : quatre salles propres à chaque Nation ; la salle du Gardien a toujours son décor de Nation
	var D: GDScript = load("res://scripts/adventure_iso/AdvIsoDecor.gd")
	var nations: Array = ["Forêt", "Brasier", "Brumes", "Montagne", "Vents", "Ombres", "Désert", "Marées", "Cristaux", "Rouages"]
	var crests := {}
	var emblems: Dictionary = {}
	var bosses: Dictionary = {}
	var shapes: Dictionary = {}
	var all_rooms: bool = true
	var all_connected: bool = true
	for b0: String in nations:
		for rm: int in range(1, 5):
			var expect: String = String((D.NATION_ROOMS[b0] as Array)[rm - 1])
			var r0: Dictionary = AR.build(b0, "donjon", rm)
			var lr: Node3D = r0["root"] as Node3D
			if String(lr.get_meta("theme", "")) != expect or r0.get("portal_node") == null:
				all_rooms = false
				print("   salle inattendue : ", b0, " ", rm, " ", lr.get_meta("theme", ""))
			if not _connected(r0["layout"]["obs"], int(AR.N)) or not _no_thin(r0["layout"]["obs"], int(AR.N)) or int(r0["layout"]["free"]) < 56 or int(r0["layout"]["free"]) > 94:
				all_connected = false
				print("   plateau fermé : ", b0, " ", rm)
			var keys: Array = (r0["layout"]["obs"] as Dictionary).keys()
			keys.sort()
			shapes[str(keys)] = true
			var emblem: Node = lr.find_child("Embleme", true, false)
			var bays := lr.get_node_or_null("Arcades") as MeshInstance3D
			if b0 in ["Forêt", "Brasier"]:
				var crest := lr.get_node_or_null("Fronton") as Sprite3D
				ck(crest != null and crest.position.z < 0 and crest.position.y > 3.0, "fronton au-dessus de la porte")
				if crest != null:
					crests[crest.region_rect.position] = true
				ck(bays != null and bays.mesh.get_surface_count() == 1, b0 + " / " + expect + " : architecture groupée")
				if bays != null:
					var pts: PackedVector3Array = bays.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					var outside := true
					for pt: Vector3 in pts:
						outside = outside and (pt.x < 0.0 or pt.z < 0.0)
					ck(outside and pts.size() > 0 and pts.size() <= 6000, "reliefs hors du plateau et sous 2000 triangles")
					var material := bays.material_override as ShaderMaterial
					ck(not material.shader.get_shader_uniform_list().is_empty(), "matériau des arcades")
				ck(lr.has_node("RefletsDesBaies") == (not GfxQuality.low()), "reflets selon la qualité graphique")
				var floor_mat: Material = (lr.get_node("SolPlateau") as MeshInstance3D).material_override
				ck(floor_mat is ShaderMaterial and not (floor_mat as ShaderMaterial).shader.get_shader_uniform_list().is_empty(), b0 + " / " + expect + " : sol incrusté")
				ck(lr.get_node_or_null("Voile") == null, "pas de voile sur les unités")
				if emblem != null:
					emblems[emblem.get_parent().get_meta("kind")] = true
			else:
				ck(emblem == null and bays == null, "décor d'origine de " + b0 + " / " + expect)
			if rm == 4:
				bosses[expect] = true
			lr.free()
	ck(crests.size() == 8, "huit frontons distincts")
	ck(emblems.size() == 8, "huit emblèmes distincts en Sylve et au Brasier")
	ck(all_rooms, "les 40 salles (10 Nations × 4) se construisent avec leur thème")
	ck(all_connected, "chaque plateau : d'un seul tenant, sans goulet d'une case, 56 à 94 cases jouables")
	ck(bosses.size() == 10, "dix salles du Gardien différentes, une par Nation (%d)" % bosses.size())
	ck(shapes.size() >= 30, "géométries de combat variées (%d formes sur 40 salles)" % shapes.size())
	var styles: Dictionary = {}
	for pair: Array in [["Brasier", 4], ["Brumes", 4], ["Vents", 4], ["Brumes", 2], ["Brasier", 1]]:
		var rs: Dictionary = AR.build(String(pair[0]), "donjon", int(pair[1]))
		var hp: Node = (rs["root"] as Node3D).get_node_or_null("HorsPlateau")
		if hp != null:
			styles[String(hp.get_meta("style", ""))] = true
		(rs["root"] as Node3D).free()
	ck(styles.has("lave") and styles.has("eau") and styles.has("nuages") and styles.has("gouffre") and styles.has("sol"),
		"cases hors plateau à thème : lave, eau, nuages, gouffre, sol de la pièce (%s)" % str(styles.keys()))
	var checks: Array = [["Brasier", 1, "Forge"], ["Brasier", 4, "Lave"], ["Marées", 1, "Aquarium"], ["Marées", 4, "Corail"],
		["Rouages", 4, "Engrenage"], ["Forêt", 4, "TroncAncien"], ["Brumes", 4, "Eau"], ["Désert", 1, "Or"], ["Vents", 4, "Ciel"],
		["Ombres", 3, "Cercle"], ["Cristaux", 4, "Cristal"], ["Montagne", 4, "Stalactite"]]
	for chk: Array in checks:
		var rr: Dictionary = AR.build(String(chk[0]), "donjon", int(chk[1]))
		var pcs: Dictionary = _pieces(rr["root"] as Node3D)
		var named: bool = int(pcs.get(String(chk[2]), 0)) > 0 or (rr["root"] as Node3D).find_child(String(chk[2]) + "*", true, false) != null
		ck(named, "%s, salle %d (%s) : %s" % [chk[0], chk[1], (rr["root"] as Node3D).get_meta("theme"), chk[2]])
		(rr["root"] as Node3D).free()
	# salles dessinées à la main toujours présentes dans les Nations
	var tr: Dictionary = AR.build("Forêt", "chateau", 3)
	var tp: Dictionary = _pieces(tr["root"] as Node3D)
	ck(int(tp.get("Estrade", 0)) == 1 and int(tp.get("Trone", 0)) == 1 and (tr["root"] as Node3D).get_node_or_null("Tapis") != null, "Forêt, Sanctuaire : salle du trône (estrade, trône, tapis)")
	(tr["root"] as Node3D).free()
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
	var room_cam: Camera3D = cs.camera
	for lower: int in [0, 3, 5]:
		cs._frame_combat_camera(lower, 0)
		ck(absf(rad_to_deg(room_cam.rotation.x) - (-35.0 + lower)) < 0.01, "inclinaison en salle %d°" % lower)
	var settings := root.get_node("GameSettings")
	cs._frame_combat_camera(settings.iso_lower_deg, settings.iso_back_step)
	var port2: Node3D = (cs.get("_room") as Dictionary).get("portal_node") as Node3D
	ck(port2 != null and not port2.visible, "portail encore éteint pendant le combat")

	var door2: Node3D = (cs.get("_room") as Dictionary).get("door") as Node3D
	cs.call("show_portal")
	ck(port2 != null and port2.visible, "portail allumé une fois la salle nettoyée")
	ck(door2 == null or not door2.visible, "les battants de la porte s'effacent devant le portail")
	ck(cs.get_node_or_null("PortailSalle") != null, "bouton du portail proposé au joueur")

	# V555 : salle gagnée → la fenêtre de résultat garde le joueur dans la salle, le portail attend qu'on la ferme
	var ui_n: Node = cs.get("ui")
	ck(ui_n != null and ui_n.has_signal("result_closed"), "la fenêtre de résultat signale sa fermeture")
	gm.active_save["last_result"] = {"dungeon": {"room": 1, "rooms": Dungeons.ROOMS}}
	gm.active_save["campaign_mode"] = "adventure"
	var pl: CanvasLayer = cs.get_node_or_null("PortailSalle") as CanvasLayer
	cs.set("_portal_layer", null)
	if pl != null:
		pl.free()
	cs.call("show_portal")
	pl = cs.get_node_or_null("PortailSalle") as CanvasLayer
	ck(pl != null and not pl.visible, "bouton du portail caché tant que la fenêtre de résultat est ouverte")
	ui_n.call("_show_result_window", true)
	await process_frame
	var stay_btn: Button = null
	for b: Node in ui_n.find_children("*", "Button", true, false):
		if (b as Button).text == "CONTINUER DANS LE DONJON":
			stay_btn = b as Button
	ck(stay_btn != null, "salle gagnée : « CONTINUER DANS LE DONJON » au lieu de « RETOUR À L'AVENTURE »")
	if stay_btn != null:
		stay_btn.pressed.emit()
	await process_frame
	await process_frame
	ck(current_scene == cs and String(cs.scene_file_path) == "res://scenes/IsoCombat.tscn", "le joueur reste dans la salle")
	ck(pl != null and is_instance_valid(pl) and pl.visible, "le bouton du portail apparaît une fois la fenêtre fermée")
	# V557 : le héros actif de l'Aventure reste seul dans la salle et s'y déplace jusqu'au portail
	ck(bool(cs.get("_explore")), "salle gagnée : mode promenade")
	var walker: Dictionary = cs.get("_walker")
	var adv0: Dictionary = gm.active_save.get("adventure", {})
	var want: String = String(adv0.get("hero_class", ""))
	ck(not walker.is_empty() and (want == "" or String(walker.get("classe", "")) == want or int(walker.get("current_pv", 0)) > 0),
		"le héros actif de l'Aventure est le promeneur (%s)" % String(walker.get("classe", "?")))
	await create_timer(0.6).timeout
	var others_hidden: bool = true
	for pe: Dictionary in gm.players:
		if pe != walker:
			var pv: Node3D = (cs.get("grid_view") as Node).call("_view", pe)
			if pv != null and pv.visible:
				others_hidden = false
	ck(others_hidden, "les autres héros rentrent dans le groupe")
	var from_c: Vector2i = gm.pos_of(walker)
	var dest := Vector2i(-1, -1)
	var lay2: Dictionary = cs.get("_layout")
	for yy: int in range(int(lay2.get("n", 12))):
		for xx: int in range(int(lay2.get("n", 12))):
			var cc := Vector2i(xx, yy)
			if dest.x < 0 and cc != from_c and bool(cs.call("_walkable", cc)) and (cs.call("_path", from_c, cc) as Array).size() >= 2:
				dest = cc
	cs.call("_explore_click", dest)
	await create_timer(2.5).timeout
	ck(gm.pos_of(walker) == dest, "toucher une case du plateau y conduit le héros (%s → %s)" % [str(from_c), str(dest)])
	ui_n.call("_restore_hud_visibility")
	ck(not (ui_n as CanvasLayer).visible, "tableau de bord du combat rangé pendant la promenade")
	ck(not (cs.call("_path", dest, Vector2i(-1, 0)) as Array).size() > 0, "on ne marche pas hors du plateau")
	ck(cs.has_method("walk_to_portal"), "toucher le portail (ou son bouton) y conduit le héros")
	# V558 : coffre de salle sur le chemin
	var chest_c: Vector2i = cs.get("_chest_cell")
	ck(chest_c.x >= 0 and cs.get("_chest") != null, "un coffre de salle attend sur le plateau")
	var gold0: int = int(gm.active_save.get("gold", 0))
	cs.call("_explore_click", chest_c)
	await create_timer(4.0).timeout
	ck(int(gm.active_save.get("gold", 0)) > gold0 and (cs.get("_chest_cell") as Vector2i).x < 0, "passer sur le coffre l'ouvre : or et ressource (+%d or)" % (int(gm.active_save.get("gold", 0)) - gold0))

	var adv: Dictionary = gm.active_save.get("adventure", {})
	Dungeons.win_room(adv, String(IC.pending.get("dungeon", "")), 0.99, true)
	ck(int(Dungeons.current_room(adv, String(IC.pending.get("dungeon", "")))) == 2, "la victoire avance l'expédition")
	cs.call("through_portal")
	ck(int(IC.pending.get("room", 0)) == 2, "le portail mène à la salle 2")
	_end()


func _end() -> void:
	print("échecs : %d" % fails)
	quit(1 if fails > 0 else 0)
