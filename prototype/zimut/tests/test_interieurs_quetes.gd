extends SceneTree
## Passe 02 (07) : intérieurs complétés (forge, herboristerie, boulangerie, boutique),
## identifiables sur la mini-carte, et un PNJ de quête par intérieur visitable.
## Lancement : godot --headless --path . -s tests/test_interieurs_quetes.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var AI_: GDScript = load("res://scripts/adventure_iso/AdvIsoInterior.gd")
	var Q: GDScript = load("res://scripts/Quests.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	await process_frame

	# ── 1) les quatre ateliers des WORKSHOPS ont leur intérieur, avec image existante
	check((AI_.INTERIORS as Dictionary).size() == 4, "quatre intérieurs proposés (%d)" % (AI_.INTERIORS as Dictionary).size())
	var covered: Dictionary = {}
	for iid: String in AI_.INTERIORS:
		var d: Dictionary = AI_.INTERIORS[iid]
		check(String(d["image"]).begins_with("res://") and FileAccess.file_exists(String(d["image"])),
			"%s : image d'intérieur présente (%s)" % [iid, String(d["image"]).get_file()])
		check(not (d["points"] as Array).is_empty() and String(d["titre"]) != "", "%s : titre et points d'intérêt" % iid)
		for k: String in d["kinds"]:
			covered[k] = iid
	for wk: String in (load("res://scripts/adventure_iso/AdvIsoSettlement.gd") as GDScript).WORKSHOPS:
		check(covered.has(wk), "atelier « %s » → intérieur « %s »" % [wk, String(covered.get(wk, "?"))])
	check(not covered.has("art_boutique") or String(covered["art_boutique"]) == "boutique",
		"« art_boutique » ouvre désormais la boutique (plus l'herboristerie)")

	# ── 2) bâtisses visitables réelles de la Sylve : seuils praticables, tirage déterministe
	var t: Dictionary = AT.zone_terrain("foret_sylve")
	var doors1: Array = AI_.interior_doors(t)
	var doors2: Array = AI_.interior_doors(t)
	check(str(doors1) == str(doors2), "tirage des intérieurs déterministe")
	check(not doors1.is_empty(), "la Sylve expose ses bâtisses visitables (%d)" % doors1.size())
	var villages: Array = t.get("villages", []) as Array
	var per_village: Dictionary = {}
	var doors_ok: bool = true
	for d: Dictionary in doors1:
		var key: String = "%s|%s" % [str(d["village"]), String(d["interior"])]
		if per_village.has(key):
			doors_ok = false        # au plus une bâtisse par intérieur ET par village
		per_village[key] = true
		if not (t["obstacles"] as Dictionary).has(d["cell"]):
			doors_ok = false        # l'intérieur s'ouvre bien sur une bâtisse (obstacle)
	check(doors_ok, "au plus une bâtisse par intérieur et par village, seuils sur des bâtisses")

	# ── 3) PNJ de quête par intérieur : un artisan ancré au seuil, chaîne de quêtes active
	var npcs: Array = Q.npcs_of("foret_sylve", "Forêt", t.get("villages", []), t.get("start", Vector2i.ZERO), t)
	var without: Array = Q.npcs_of("foret_sylve", "Forêt", t.get("villages", []), t.get("start", Vector2i.ZERO))
	check(npcs.size() == without.size() + doors1.size(),
		"un PNJ de quête ajouté par intérieur visitable (%d → %d)" % [without.size(), npcs.size()])
	var int_ids: Dictionary = {}
	for n: Dictionary in npcs:
		if String(n["id"]).begins_with("int_"):
			int_ids[String(n["id"])] = n
	check(int_ids.size() == doors1.size(), "ids d'intérieurs uniques côté PNJ (%d)" % int_ids.size())
	var all_valid: bool = true
	for id: String in int_ids:
		var n2: Dictionary = int_ids[id]
		var iid: String = id.substr(4, id.rfind("_") - 4)
		var def: Dictionary = Q.INTERIOR_NPCS.get(iid, {})
		if def.is_empty() or String(n2["name"]) != String(def.get("name", "?")) or not Q.MODELS.has(String(n2["model"])):
			all_valid = false
	check(all_valid and int_ids.size() == doors1.size(), "un artisan unique par bâtisse (id par village), nom et modèle valides")
	# une chaîne active à la fois : current() renvoie la première étape non rendue
	var first_id: String = (int_ids.keys() as Array)[0]
	var idx: int = npcs.find(int_ids[first_id])
	if idx >= 0:
		var adv: Dictionary = {"quests": {}}
		var q: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, idx)
		check(not q.is_empty() and String(q.get("st", "")) in ["offer", "active", "ready"],
			"l'artisan propose une quête (une chaîne active : %s)" % String(q.get("title", "?")))
		Q.accept(adv, q, {"pois": 0, "pois_total": 9, "finds": 0, "finds_total": 9})
		var q2: Dictionary = Q.current(adv, "foret_sylve", "Forêt", npcs, idx)
		check(String(q2["id"]) == String(q["id"]) and String(q2["st"]) == "active",
			"chaîne : une seule étape active à la fois par PNJ")

	# ── 4) mini-carte : marqueurs d'intérieurs acceptés sans erreur (icône « interior »)
	var mm: Control = (load("res://scripts/adventure3d/Adv3DMinimap.gd") as GDScript).new()
	root.add_child(mm)
	mm.set_interiors([])
	var cells: Array = []
	for d: Dictionary in doors1:
		cells.append({"cell": d["door"]})
	mm.set_interiors(cells)
	mm.set_interiors(cells)
	await process_frame
	check(mm._interiors.size() == cells.size(), "mini-carte : %d bâtisses visitables marquées" % cells.size())
	mm.queue_free()

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
