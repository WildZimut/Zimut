extends SceneTree
## V565 : journal des quêtes (onglet « Quêtes » de la carte des nations) — liste des quêtes des nations
## découvertes, fiche détaillée, PNJ donneur et destinataire mis en avant sur la carte ; repères PNJ sur
## les cartes des nations ; bouton du suivi de quêtes de la vue iso.
## Lancement : godot --headless --path . -s tests/test_journal_quetes_v565.gd
var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Test journal")
	d["campaign_mode"] = "adventure"
	d["adventure"] = pm.call("adventure_state", d)
	var adv: Dictionary = d["adventure"]
	gm.active_slot = 4
	gm.active_save = d
	var Atlas: GDScript = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	var Q: GDScript = load("res://scripts/Quests.gd")
	var npcs: Array = Atlas._npcs_of("foret_sylve")
	check(npcs.size() >= 3, "PNJ de la Sylve (%d)" % npcs.size())
	# Aldric : 1re étape rendue, 2e (message) en cours ; 2e PNJ : quête prête
	var q0: Dictionary = Q.describe("foret_sylve", "Forêt", npcs, 0, 0)
	Q.accept(adv, q0, {})
	Q.complete(adv, q0, 1)
	var q1: Dictionary = Q.describe("foret_sylve", "Forêt", npcs, 0, 1)
	Q.accept(adv, q1, {})
	var q2: Dictionary = Q.describe("foret_sylve", "Forêt", npcs, 1, 0)
	Q.accept(adv, q2, {"pois": 0, "pois_total": 9, "finds": 0, "finds_total": 9})
	adv["quests"][q2["id"]]["st"] = "ready"

	# ── Entrées du journal (niveau joueur 1 : la chaîne principale est verrouillée, aucune entrée ✦)
	var ent: Array = Atlas.quest_entries(adv, "foret_sylve", d)
	check(ent.size() == npcs.size(), "une entrée par PNJ des nations découvertes (%d)" % ent.size())
	check(String(ent[0]["st"]) == "ready", "les quêtes à rendre d'abord (%s)" % String(ent[0]["st"]))
	var ald: Dictionary = {}
	for e: Dictionary in ent:
		if String(e["key"]) == "foret_sylve:aldric":
			ald = e
	check(String(ald.get("st", "")) == "active" and int(ald["step"]) == 1, "Aldric : étape 2 en cours")
	check(not (ald["target"] as Dictionary).is_empty(), "le destinataire du message est connu (%s)" % String(ald["target"].get("name", "")))
	# ── Repères PNJ
	var pins: Array = Atlas.npc_pins(adv, "foret_sylve", "aldric", String(ald["target"].get("id", "")), d)
	check(pins.size() >= npcs.size() + 5, "les PNJ des quêtes principales figurent aussi (%d)" % pins.size())
	var roles: Dictionary = {}
	for p: Dictionary in pins:
		roles[String(p["role"])] = int(roles.get(String(p["role"]), 0)) + 1
	check(int(roles.get("giver", 0)) == 1 and int(roles.get("target", 0)) == 1, "donneur et destinataire mis en avant")
	var marks: Array = []
	for p2: Dictionary in pins:
		marks.append(String(p2["mark"]))
	check(marks.has("?") and marks.has("!"), "marques de quête sur la carte (%s)" % str(marks))
	# ── Onglet Quêtes
	var atlas: Control = Atlas.new()
	root.add_child(atlas)
	atlas.setup(d, adv, "foret_sylve", {}, null)
	atlas.open_quests("foret_sylve:aldric")
	await process_frame
	check(atlas.tab_title(atlas.current_tab()) == "Quêtes", "onglet Quêtes ouvert")
	check(atlas.tab_title(atlas.tab_count() - 1) == "Progression", "Progression reste le dernier onglet")
	var card: Node = atlas.find_child("QuestCard", true, false)
	var txt: String = ""
	if card != null:
		for l: Node in card.find_children("*", "Label", true, false):
			txt += (l as Label).text + "\n"
	check(txt.contains("Destinataire") and txt.contains("Donneur") and txt.contains("Récompense"), "fiche : donneur, destinataire, récompense")
	var qmap: Node = atlas.find_child("QuestMap", true, false)
	check(qmap != null and (qmap._npcs as Array).size() >= npcs.size(), "carte de la quête avec les PNJ (%d)" % (qmap._npcs as Array).size())
	check(qmap != null and not qmap._has_player, "pas de repère « Vous » sans position du héros")
	# toucher une autre quête change la fiche
	var other: Button = atlas.find_child("Quest_" + String(ent[0]["key"]).replace(":", "_"), true, false)
	check(other != null, "ligne de la quête prête")
	if other != null:
		other.button_down.emit()
		other.pressed.emit()
		await process_frame
		check(atlas._quest_sel == String(ent[0]["key"]), "toucher une ligne ouvre sa fiche")
	# niveau joueur 10 : l'entrée « quête principale » dorée apparaît (rubrique séparée)
	# Passe 03 : le déblocage suit le niveau JOUEUR (data["player"]["level"]), pas la frontière.
	d["level"] = 10
	(d["player"] as Dictionary)["level"] = 10
	var ent10: Array = Atlas.quest_entries(adv, "foret_sylve", d)
	check(bool(ent10[0].get("main", false)) and String(ent10[0]["st"]) == "offer",
		"niveau 10 : l'entrée quête principale ouvre le journal, avant les secondaires")
	d["level"] = 1
	(d["player"] as Dictionary)["level"] = 1
	# carte d'une nation : PNJ affichés
	atlas.select_tab(1)
	await process_frame
	var found: bool = false
	for mm: Node in atlas.find_children("*", "Control", true, false):
		var sc: Script = mm.get_script()
		if sc != null and String(sc.resource_path).ends_with("Adv3DMinimap.gd") and not (mm._npcs as Array).is_empty():
			found = true
	check(found, "PNJ de quête sur la carte de la nation")
	atlas.queue_free()
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
