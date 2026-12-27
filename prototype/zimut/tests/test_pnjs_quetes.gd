extends SceneTree
## Quêtes principales (Phase 3) — les 10 PNJ chibi générés par tools/gen_npc_quetes.py :
## clés Hero3D.MODELS, chargement des GLB (animations Idle + Talk en boucle), budget de
## triangles ≤ 20 000, pieds au sol, texture d'albédo ≤ 1024 px, JSON « modele » cohérent,
## et AdventureIso qui pose bien les PNJ principaux sur leurs modèles dédiés.
##   godot --headless --path . -s tests/test_pnjs_quetes.gd

var fails: int = 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")

	# ── 1. Clés MODELS : 10 PNJ déclarés, chemins qui existent ─────────────────────
	var ids: Array = ["orlane", "lisia", "tudan", "iarn", "colporteur",
		"harska", "dulkan", "vexa", "orun", "mere_cendre"]
	var key_of := {"mere_cendre": "NpcMereCendre"}
	for id: String in ids:
		var key: String = key_of.get(id, "Npc" + id.capitalize())
		# capitalize() donne "Mere Cendre" → traité par la table au-dessus ; pour les autres
		# il donne "Orlane", "Colporteur"… exactement la clé attendue.
		var prof: Dictionary = Hero3D.MODELS.get(key, {})
		ck(not prof.is_empty(), "Hero3D.MODELS contient %s" % key)
		if prof.is_empty():
			continue
		ck(ResourceLoader.exists(String(prof["path"])), "%s : GLB présent (%s)" % [key, String(prof["path"])])
		var clips: Dictionary = prof.get("clips", {})
		ck(String((clips.get("idle", {}) as Dictionary).get("clip", "")) == "Idle", "%s : clip idle = Idle" % key)
		ck(String((clips.get("talk", {}) as Dictionary).get("clip", "")) == "Talk", "%s : clip talk = Talk" % key)
		ck(String((clips.get("walk", {}) as Dictionary).get("clip", "")) != "", "%s : rôle walk défini" % key)

	# ── 2. JSON : les « modele » des PNJ pointent vers des clés connues ─────────────
	var data: Dictionary = QuestsMain._load()
	var seen: Array = []
	for nat: Dictionary in (data.get("nations", []) as Array):
		for p: Dictionary in (nat.get("pnjs", []) as Array):
			var mk: String = String(p.get("modele", ""))
			if mk == "":
				continue
			seen.append(mk)
			ck(Hero3D.MODELS.has(mk), "JSON %s/%s : modele %s connu de MODELS" % [String(nat["id"]), String(p["id"]), mk])
	ck(seen.size() >= 5, "au moins 5 PNJ avec modele dédié (Sylve) : %d" % seen.size())

	# ── 3. Chaque GLB : squelette + animations Idle/Talk en boucle + budget ────────
	for id: String in ids:
		var key: String = key_of.get(id, "Npc" + id.capitalize())
		var prof: Dictionary = Hero3D.MODELS.get(key, {})
		if prof.is_empty() or not ResourceLoader.exists(String(prof["path"])):
			continue
		var ps: PackedScene = load(String(prof["path"])) as PackedScene
		ck(ps != null, "%s : GLB importé" % key)
		if ps == null:
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		ck(not aps.is_empty(), "%s : AnimationPlayer présent" % key)
		if not aps.is_empty():
			var ap: AnimationPlayer = aps[0] as AnimationPlayer
			ck(ap.has_animation("Idle"), "%s : animation Idle" % key)
			ck(ap.has_animation("Talk"), "%s : animation Talk" % key)
		# squelette riggé sur l'os racine « base »
		var sks: Array = inst.find_children("*", "Skeleton3D", true, false)
		ck(not sks.is_empty(), "%s : Skeleton3D présent" % key)
		if not sks.is_empty():
			ck((sks[0] as Skeleton3D).find_bone("base") >= 0, "%s : os racine base" % key)
		# budget triangles + pieds au sol (AABB des maillages)
		var tris: int = 0
		var mn_y: float = 999.0
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			if mesh != null:
				tris += mesh.get_faces().size() / 3
				mn_y = minf(mn_y, mesh.get_aabb().position.y + mi.position.y)
		ck(tris >= 13500 and tris <= 22000, "%s : %d triangles (cible 15 000-20 000 ±10 %%)" % [key, tris])
		ck(mn_y > -0.05, "%s : pieds à l'origine (min.y = %.3f)" % [key, mn_y])
		# albédo raisonnable
		var tex_ok: bool = true
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			if mesh == null:
				continue
			for s: int in range(mesh.get_surface_count()):
				var mat: Material = mesh.surface_get_material(s)
				if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
					var t: Texture2D = (mat as StandardMaterial3D).albedo_texture
					if t.get_width() > 1024 or t.get_height() > 1024:
						tex_ok = false
		ck(tex_ok, "%s : texture ≤ 1024 px" % key)
		inst.queue_free()

	# ── 4. AdventureIso pose les PNJ principaux sur leur modèle dédié ───────────────
	var gmd: Dictionary = pm.new_game(4, "PNJ quetes")
	pm.rebuild_team(gmd, ["Chasseur", "Tank", "Mage"])
	gmd["campaign_mode"] = "adventure"
	gmd["adventure_view"] = "iso"
	gmd["level"] = 12
	(gmd["player"] as Dictionary)["level"] = 12   # Passe 03 : déblocage des quêtes principales = niveau joueur
	var adv: Dictionary = pm.adventure_state(gmd)
	gm.active_save = gmd
	gm.active_slot = 4
	var zone: String = "foret_sylve"
	pm.adventure_unlock_zone(adv, zone)
	pm.adventure_enter_zone(adv, zone)
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(3.0).timeout
	sc._close_modal()
	var expected := {"orlane": "NpcOrlane", "lisia": "NpcLisia", "tudan": "NpcTudan",
		"iarn": "NpcIarn", "colporteur": "NpcColporteur"}
	for nid: String in expected.keys():
		var node: Node = sc.find_child("Npc_" + nid, true, false)
		if node == null:
			ck(false, "Npc_%s posé sur la carte" % nid)
			continue
		var mk2: String = String(node.get("model_key"))
		ck(mk2 == String(expected[nid]), "Npc_%s : modèle %s (obtenu %s)" % [nid, expected[nid], mk2])

	# ── 5. Idem en Terre des Cendres (Phase 4) ─────────────────────────────────────
	var zoneb: String = "brasier_cendres"
	pm.adventure_unlock_zone(adv, zoneb)
	pm.adventure_enter_zone(adv, zoneb)
	var scb: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(scb)
	await create_timer(3.0).timeout
	scb._close_modal()
	var expectedb := {"harska": "NpcHarska", "mere_cendre": "NpcMereCendre", "vexa": "NpcVexa",
		"dulkan": "NpcDulkan", "orun": "NpcOrun", "colporteur": "NpcColporteur"}
	for nid2: String in expectedb.keys():
		var node2: Node = scb.find_child("Npc_" + nid2, true, false)
		if node2 == null:
			ck(false, "Npc_%s posé sur la carte du Brasier" % nid2)
			continue
		var mk3: String = String(node2.get("model_key"))
		ck(mk3 == String(expectedb[nid2]), "Npc_%s (Brasier) : modèle %s (obtenu %s)" % [nid2, expectedb[nid2], mk3])

	print("")
	if fails == 0:
		print("test_pnjs_quetes : TOUT OK")
	else:
		print("test_pnjs_quetes : %d ÉCHEC(S)" % fails)
	quit(1 if fails > 0 else 0)
