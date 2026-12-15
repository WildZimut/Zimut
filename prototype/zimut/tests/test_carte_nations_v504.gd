extends SceneTree
## V504 : « Carte des nations » de l'Aventure — onglets Monde / nations / Progression.
##
## Contrôle ce que la fenêtre affiche, sans rendu : résumés par nation (lieux, donjons, quêtes,
## portails), résumé global de la partie, et structure de la fenêtre (nombre d'onglets, titres,
## navigation, onglet d'une nation verrouillée).
##
## Lancement : godot --headless --path . -s tests/test_carte_nations_v504.gd

var fails: int = 0
## Chargé dans _boot : au tout premier instant du SceneTree de test, les autoloads (dont
## ProgressionManager) ne sont pas encore enregistrés et le script ne compilerait pas.
var Atlas: GDScript = null


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


## Carte du monde de l'onglet « Monde ». Reconnue par le chemin de son script : nommer la classe ici
## obligerait à la compiler au chargement du test, avant l'enregistrement des autoloads qu'elle utilise.
func _world_map(n: Node) -> Control:
	for c: Node in n.get_children():
		var sc: Script = c.get_script()
		if sc != null and String(sc.resource_path).ends_with("Adv3DWorldMap.gd"):
			return c as Control
		var deeper: Control = _world_map(c)
		if deeper != null:
			return deeper
	return null


func _boot() -> void:
	await process_frame
	Atlas = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	if Atlas == null:
		check(false, "le script de l'atlas se charge")
		print("ÉCHECS : ", fails)
		quit(1)
		return
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Test carte")
	d["campaign_mode"] = "adventure"
	d["adventure"] = pm.call("adventure_state", d)
	gm.active_slot = 4
	gm.active_save = d
	var adv: Dictionary = d["adventure"]
	var zones: Array = pm.ADVENTURE_ZONES.keys()
	var chain: Array = pm.adventure_chain()
	check(chain.size() == zones.size(), "chaîne des nations complète (%d nations)" % chain.size())

	# ── 1. Résumé par nation, cohérent avec le moteur ───────────────────────────────
	var dys: int = 0
	for z: String in zones:
		var s: Dictionary = Atlas.nation_summary(adv, z)
		var p: Dictionary = pm.adventure_zone_progress(adv, z)
		if int(s["done"]) != int(p["done"]) or int(s["total"]) != int(p["total"]):
			dys += 1
		if int(s["pct"]) != int(p["pct"]):
			dys += 1
	check(dys == 0, "les lieux de chaque nation suivent adventure_zone_progress")
	var s0: Dictionary = Atlas.nation_summary(adv, "foret_sylve")
	check(String(s0["name"]) != "" and int(s0["total"]) > 0, "Sylve : %d lieux, %d quêtes, %d donjons" % [
		int(s0["total"]), int(s0["quests_total"]), int(s0["dungeons_total"])])
	check(not bool(s0["locked"]), "la première nation est ouverte d'emblée")
	check(int(s0["quests_total"]) > 0, "des quêtes existent dans la Sylve (%d étapes)" % int(s0["quests_total"]))
	var gz: Dictionary = pm.adventure_gates("foret_sylve")
	var g_open: int = 0
	for c: Vector2i in gz.keys():
		var to: String = String((gz[c] as Dictionary).get("to", ""))
		if to != "" and pm.adventure_gate_open(adv, "foret_sylve", to):
			g_open += 1
	check(gz.size() >= 1, "la Sylve a %d portail(s) vers d'autres nations" % gz.size())
	check(int(s0["gates_total"]) == gz.size() and int(s0["gates_open"]) == g_open,
		"les portails de la Sylve suivent adventure_gate_open (%d/%d)" % [int(s0["gates_open"]), int(s0["gates_total"])])

	var last: String = String(chain[chain.size() - 1])
	var sl: Dictionary = Atlas.nation_summary(adv, last)
	check(bool(sl["locked"]), "la dernière nation est verrouillée au départ (%s)" % String(sl["name"]))
	check(String(sl["reason"]) != "", "sa raison est expliquée : « %s »" % String(sl["reason"]))
	var unlocked: Array = adv.get("zones_unlocked", ["foret_sylve"])
	var expect_goal: String = ""
	for z: String in chain:
		if not unlocked.has(z):
			expect_goal = z
			break
	var goal: Dictionary = Atlas.next_nation_goal(adv)
	check(not goal.is_empty() and bool(goal["locked"]) and String(goal["name"]) == pm.adventure_zone_name(expect_goal),
		"la prochaine étape de la partie est %s" % String(goal.get("name", "aucune")))
	adv["zones_unlocked"] = zones.duplicate()
	check(Atlas.next_nation_goal(adv).is_empty(), "toutes les nations découvertes : plus d'étape proposée")
	adv["zones_unlocked"] = ["foret_sylve"]

	# ── 2. Les compteurs bougent avec la progression ────────────────────────────────
	var key: String = String(pm.pois_of("foret_sylve").keys()[0])
	pm.adventure_complete_poi(adv, key, "chest")
	var s1: Dictionary = Atlas.nation_summary(adv, "foret_sylve")
	check(int(s1["done"]) == int(s0["done"]) + 1, "un lieu accompli : %d/%d" % [int(s1["done"]), int(s1["total"])])

	var biome_dj: String = "Forêt"
	adv["dungeons"] = {biome_dj: {"clears": 1, "boss_kills": 1}}
	var s2: Dictionary = Atlas.nation_summary(adv, "foret_sylve")
	check(int(s2["dungeons_done"]) >= 1, "un donjon terminé : %d/%d" % [int(s2["dungeons_done"]), int(s2["dungeons_total"])])

	var qid: String = "foret_sylve:aldric:0"
	var q: Dictionary = adv.get("quests", {})
	q[qid] = {"st": "done", "have": 1, "need": 1}
	adv["quests"] = q
	var s3: Dictionary = Atlas.nation_summary(adv, "foret_sylve")
	check(int(s3["quests_done"]) == 1, "une quête rendue : %d/%d" % [int(s3["quests_done"]), int(s3["quests_total"])])

	# ── 3. Progression globale de la partie ─────────────────────────────────────────
	var g: Dictionary = Atlas.global_summary(d, adv)
	check(int(g["nations_total"]) == zones.size(), "nations du monde : %d" % int(g["nations_total"]))
	check(int(g["nations_unlocked"]) >= 1, "nations découvertes : %d" % int(g["nations_unlocked"]))
	var sum_total: int = 0
	for z2: String in zones:
		sum_total += int((Atlas.nation_summary(adv, z2) as Dictionary)["total"])
	check(int(g["pois_total"]) == sum_total, "lieux du monde : %d (somme des nations)" % int(g["pois_total"]))
	check(int(g["pois_done"]) >= 1 and int(g["pois_pct"]) >= 0, "lieux accomplis : %d (%d %%)" % [
		int(g["pois_done"]), int(g["pois_pct"])])
	check(int(g["achievements_total"]) == Achievements.LIST.size(), "succès du jeu : %d" % int(g["achievements_total"]))
	check(int(g["dungeons_cleared"]) >= 1, "donjons distincts terminés : %d" % int(g["dungeons_cleared"]))
	check(int(g["player_level"]) >= 1 and int(g["hero_level"]) >= 1, "niveaux : joueur %d, héros %d" % [
		int(g["player_level"]), int(g["hero_level"])])
	check(int(g["quests_total"]) >= int(g["quests_done"]), "quêtes du monde : %d/%d" % [
		int(g["quests_done"]), int(g["quests_total"])])

	# Succès les plus proches : le compteur de victoires est à 0, rien ne doit être proposé à tort.
	check(Atlas.next_achievements(d, 3).size() <= 3, "au plus trois succès proposés")
	d["stats"] = {"wins": 9}
	var nx: Array = Atlas.next_achievements(d, 2)
	check(not nx.is_empty() and int(nx[0]["need"]) > int(nx[0]["have"]),
		"succès en cours détecté : %s (%d/%d)" % [String(nx[0]["name"]) if not nx.is_empty() else "aucun",
			int(nx[0]["have"]) if not nx.is_empty() else 0, int(nx[0]["need"]) if not nx.is_empty() else 0])

	# ── 4. Structure de la fenêtre : onglets et navigation ──────────────────────────
	var atlas: Control = Atlas.new()
	root.add_child(atlas)
	atlas.setup(d, adv, "brasier_cendres", {}, null)
	await process_frame
	check(atlas.tab_count() == zones.size() + 3, "%d onglets : Monde + %d nations + Quêtes + Progression" % [
		atlas.tab_count(), zones.size()])
	check(atlas.tab_title(0) == "Monde" and atlas.tab_title(atlas.tab_count() - 1) == "Progression",
		"premier onglet « Monde », dernier « Progression »")
	check(atlas.tab_title(1) != "", "deuxième onglet : %s" % atlas.tab_title(1))
	check(atlas.current_tab() == 1 + chain.find("brasier_cendres"),
		"la nation courante est ouverte par défaut (%s)" % atlas.tab_title(atlas.current_tab()))
	atlas.select_tab(0)
	check(atlas.current_tab() == 0, "aller à l'onglet Monde")
	# Toucher une nation sur la carte du monde ouvre son onglet.
	var wm: Control = _world_map(atlas)
	check(wm != null, "la carte du monde est montée dans l'onglet Monde")
	if wm != null:
		var pick: String = String(chain[2])
		wm.nation_picked.emit(pick)
		check(atlas.current_tab() == 1 + chain.find(pick),
			"toucher une nation ouvre son onglet (%s)" % atlas.tab_title(atlas.current_tab()))
	atlas.select_tab(atlas.tab_count() - 1)
	check(atlas.current_tab() == atlas.tab_count() - 1, "aller à l'onglet Progression")
	atlas.next_tab()
	check(atlas.current_tab() == 0, "passer à l'onglet suivant revient au Monde")
	# Une nation verrouillée s'affiche aussi (carte, raison, listes).
	atlas.select_tab(1 + chain.find(last))
	await process_frame
	check(atlas.current_tab() == 1 + chain.find(last) and atlas.tab_title(atlas.current_tab()) == String(sl["name"]),
		"onglet d'une nation verrouillée construit (%s)" % atlas.tab_title(atlas.current_tab()))
	# Fermeture : le signal est émis (la scène libère alors la fenêtre).
	var closed: Array = [false]
	atlas.closed.connect(func() -> void: closed[0] = true)
	atlas._on_close()
	check(bool(closed[0]), "le bouton Fermer émet le signal de fermeture")
	atlas.queue_free()
	await process_frame
	pm.delete_save(4)
	gm.active_save = {}
	gm.active_slot = -1

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
