extends SceneTree
## Passe 03 (04) — Décor « né du sol » : plus de socles peints posés, établi adossé, marqueurs de
## lieu peints en vue Iso, noms des PNJ au-dessus de la tête.
##   godot --headless --path . -s tests/test_passe03_decor.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")

	# ── 1. Familles : plus de sprites à socle, plus d'établi bâtisse ───────────────
	var rock: Array = IW.NATION_FAMILY["rock"]
	var ruin: Array = IW.NATION_FAMILY["ruin"]
	check(not (("rel_eboulis" in rock) or ("rel_aiguille" in rock) or ("rel_aiguille" in ruin)),
		"rel_eboulis / rel_aiguille retirés des familles rock et ruin")
	check(not ("art_alchimiste" in (IW.NATION_FAMILY["building"] as Array)),
		"art_alchimiste n'est plus une bâtisse de la famille building")
	check(IW.nation_has("Forêt", "acc_alchimiste"), "l'établi existe comme accessoire (acc_alchimiste)")

	# ── 2. Pose effective : aucun sprite à socle dans le décor de la Sylve ─────────
	var t: Dictionary = AT.zone_terrain("foret_sylve")
	var rng := RandomNumberGenerator.new()
	rng.seed = absi("foret_sylve".hash()) + 4099
	var entries: Array = IW.decor_list(t, rng)
	var bad: int = 0
	var n_etabli: int = 0
	var etabli_pos: Array = []
	for e: Array in entries:
		var fam: String = String(e[0])
		var rank: int = int(fam.get_slice("#", 1)) if fam.contains("#") else -1
		var base_f: String = fam.get_slice("#", 0).get_slice(":", 0)
		var choices: Array = IW.decor_choices(String(t["biome"]), base_f)
		if choices.is_empty():
			continue
		var name: String = String((choices[rank % choices.size() if rank >= 0 else 0] as Array)[0]).get_file()
		if name == "rel_eboulis" or name == "rel_aiguille":
			bad += 1
		if base_f == "acc_alchimiste":
			n_etabli += 1
			etabli_pos.append(Vector2(float(e[1]), float(e[2])))
	check(bad == 0, "aucun rel_eboulis / rel_aiguille posé dans la Sylve (%d)" % bad)

	# ── 3. Établi d'alchimie : adossé à un atelier, jamais isolé ───────────────────
	var claims: Dictionary = IW.settlement_plan(t).get("claims", {})
	var ateliers: Array[Vector2] = []
	for c: Variant in claims.keys():
		if String(claims[c]) == "building:atelier_alchimiste":
			var cc: Vector3 = AW.cell_center(c as Vector2i)
			ateliers.append(Vector2(cc.x, cc.z))
	check(ateliers.size() >= 1, "la Sylve compte des ateliers d'alchimiste (%d)" % ateliers.size())
	var adossed: int = 0
	for a: Vector2 in ateliers:
		for p: Vector2 in etabli_pos:
			if a.distance_to(p) < 2.2:
				adossed += 1
				break
	check(adossed == ateliers.size(), "chaque atelier a son établi adossé (%d/%d)" % [adossed, ateliers.size()])
	check(n_etabli == adossed, "aucun établi posé ailleurs qu'à un atelier (%d posés, %d adossés)" % [n_etabli, adossed])

	# ── 4. Marqueurs de lieu : peints (anneau au sol + carte), jamais les cubes 3D ──
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "Passe03Decor")
	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 4
	pm.adventure_unlock_zone(adv, "foret_sylve")
	pm.adventure_enter_zone(adv, "foret_sylve")
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(2.5).timeout
	sc._close_modal()
	var pois: Dictionary = pm.pois_of("foret_sylve")
	var with_ring: int = 0
	var with_card: int = 0
	var total: int = 0
	for key: String in pois.keys():
		var node: Node3D = sc._poi_nodes.get(key)
		if node == null:
			continue
		total += 1
		var ring: bool = false
		var card: bool = false
		for ch: Node in node.get_children():
			if ch is MeshInstance3D:
				var m: Mesh = (ch as MeshInstance3D).mesh
				if m is QuadMesh:          # QuadMesh hérite de PlaneMesh : tester d'abord
					card = true
				elif m is PlaneMesh:
					ring = true
		if ring:
			with_ring += 1
		if card:
			with_card += 1
	check(total >= 1, "des lieux sont instanciés (%d)" % total)
	check(with_ring == total, "chaque lieu porte son anneau discret au sol (%d/%d)" % [with_ring, total])
	check(with_card >= 1, "les lieux portent un sprite peint par type (%d cartes)" % with_card)

	# ── 5. Noms des PNJ au-dessus de la tête, marque au-dessus du nom ──────────────
	var ok_names: bool = true
	var ok_marks: bool = true
	for e: Dictionary in sc._npcs:
		var node: Node3D = e["node"]
		var tag: Label3D = node.get_node_or_null("Name")
		var mark: Label3D = node.get_node_or_null("Mark")
		if tag == null or mark == null:
			ok_names = false
			continue
		if float(tag.position.y) <= node.top_y():
			ok_names = false
		if float(mark.position.y) <= float(tag.position.y):
			ok_marks = false
	check(ok_names, "le nom de chaque PNJ est au-dessus de la tête")
	check(ok_marks, "la marque de quête est au-dessus du nom")

	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
