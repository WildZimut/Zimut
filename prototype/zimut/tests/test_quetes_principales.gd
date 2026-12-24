extends SceneTree
## Quêtes principales (Phase 2 — Sylve) : déblocage au niveau joueur 10, chaîne strictement
## ordonnée, types d'objectifs (parler, explorer, rapporter, chasser, élite, donjon, choix),
## récompense versée une seule fois, compatibilité anciennes sauvegardes, les 15 quêtes
## terminables de bout en bout.
##   godot --headless --path . -s tests/test_quetes_principales.gd

var fails: int = 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _st(adv: Dictionary, zone: String) -> Dictionary:
	return (adv["main_quests"] as Dictionary)[zone] as Dictionary


## Joue la quête courante selon son type (actions simulées, comme le ferait le jeu).
func _play(adv: Dictionary, zone: String, QM: GDScript) -> void:
	var q: Dictionary = QM.current(adv, zone, {"level": 10})
	match String(q["kind"]):
		"talk":
			QM.on_talk(adv, zone, String(q["cible"]))
		"choice":
			QM.make_choice(adv, zone, 0)
		"explore":
			QM.on_poi_completed(adv, zone, String(q["lieu_cle"]))
		"dungeon":
			var nat: Dictionary = QM.nation_def(zone)
			var t: int = int(q["palier"])
			QM.on_dungeon_cleared(adv, Dungeons.tier_key(String(nat["biome"]), t))
		"hunt":
			for i: int in range(int(q["n"])):
				QM.on_mob_defeated(adv, zone, {"id": i + 1})
		"fetch":
			while String(_st(adv, zone)["st"]) == "active":
				QM.on_mob_defeated(adv, zone, {"id": 2})   # groupe pair : butin déterministe
		"elite":
			QM.on_mob_defeated(adv, zone, {"id": 99, "quest_elite": String(q["elite"])})
		_:
			ck(false, "type d'objectif inconnu : %s" % String(q.get("kind", "?")))


func _go() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var QM: GDScript = load("res://scripts/QuestsMain.gd")
	var zone: String = "foret_sylve"

	# ── 1. Données ──────────────────────────────────────────────────────────────────
	var nat: Dictionary = QM.nation_def(zone)
	ck(not nat.is_empty(), "les données des quêtes principales se chargent")
	var qs: Array = nat["quetes"] as Array
	ck(qs.size() == 15, "15 quêtes pour la Sylve (%d)" % qs.size())
	var ids: Dictionary = {}
	var prev_act: int = 1
	var order_ok: bool = true
	var acts: Array = nat["actes"] as Array
	for q: Dictionary in qs:
		ids[String(q["id"])] = true
		var a: int = int(q["acte"])
		if a < prev_act or a > acts.size():
			order_ok = false
		prev_act = a
	ck(order_ok, "les actes se suivent en ordre (1, 2, 3)")
	var kinds: PackedStringArray = []
	var no_repeat: bool = true
	for q2: Dictionary in qs:
		var k: String = String(q2["kind"])
		if kinds.size() > 0 and kinds[kinds.size() - 1] == k:
			no_repeat = false
		kinds.append(k)
	ck(no_repeat, "jamais deux objectifs identiques de suite")
	var dlg_ok: bool = true
	for q3: Dictionary in qs:
		if (q3["offre"] as Array).size() < 3 or (q3["offre"] as Array).size() > 5 \
				or (q3["rendu"] as Array).size() < 1 or (q3["rendu"] as Array).size() > 3:
			dlg_ok = false
	ck(dlg_ok, "dialogues : 3-5 bulles à l'offre, 1-3 au rendu")
	ck((QM.npcs_of(zone, [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4)]) as Array).size() == 5,
		"5 PNJ de quêtes principales dans la Sylve")

	# ── 2. Déblocage au niveau joueur 10 ────────────────────────────────────────────
	var adv: Dictionary = {}
	var locked: Dictionary = QM.current(adv, zone, {"level": 9})
	ck(locked.is_empty() and QM.mark_for(adv, zone, "orlane", {"level": 9}) == "",
		"niveau 9 : chaîne verrouillée, aucune marque")
	var q1: Dictionary = QM.current(adv, zone, {"level": 10})
	ck(String(q1.get("id", "")) == "s1" and String(q1["st"]) == "offer", "niveau 10 : la chaîne s'ouvre sur s1")
	ck(QM.mark_for(adv, zone, "orlane", {"level": 10}) == "?", "marque « ? » chez Orlane")
	ck(QM.mark_for(adv, zone, "colporteur", {"level": 10}) == "", "pas de marque chez les autres")

	# ── 3. Parler (s1) : remise une seule fois ─────────────────────────────────────
	QM.accept(adv, zone)
	ck(String(_st(adv, zone)["st"]) == "active", "s1 acceptée (active)")
	ck(QM.mark_for(adv, zone, "colporteur", {"level": 10}) == "!", "marque « ! » chez la cible")
	QM.on_talk(adv, zone, "colporteur")
	ck(String(_st(adv, zone)["st"]) == "ready", "parler au Colporteur : s1 prête")
	var r1: Dictionary = QM.turn_in(adv, zone)
	ck(int(r1["gold"]) == 210 and int(r1["xp"]) == 130, "récompense s1 : 210 or, 130 XP")
	ck(QM.turn_in(adv, zone).is_empty(), "récompense versée une seule fois")
	ck(String(QM.current(adv, zone, {"level": 10})["id"]) == "s2", "la chaîne avance (s2)")

	# ── 4. Explorer (s2) : lieu déjà fait ou fait en cours de quête ────────────────
	QM.accept(adv, zone)
	QM.on_poi_completed(adv, zone, "6,2")
	ck(String(_st(adv, zone)["st"]) == "ready", "explorer le Sanctuaire des runes : s2 prête")
	QM.turn_in(adv, zone)
	var adv2: Dictionary = {"main_quests": {zone: {"idx": 1, "st": "offer", "have": 0, "items": {}, "pity": 0, "choice": "", "spawned": false, "acts": [1]}}}
	QM.accept(adv2, zone, true)   # lieu déjà exploré (vieille sauvegarde) : prêt d'emblée
	ck(String(_st(adv2, zone)["st"]) == "ready", "lieu déjà exploré : jamais de blocage")

	# ── 5. Chasser (s3) : comptage par victoire sur la carte, pas ailleurs ─────────
	QM.accept(adv, zone)
	QM.on_mob_defeated(adv, "brasier_cendres", {"id": 2})
	ck(int(_st(adv, zone)["have"]) == 0, "victoire sur une autre carte : ne compte pas")
	for i: int in range(5):
		QM.on_mob_defeated(adv, zone, {"id": i + 1})
	ck(String(_st(adv, zone)["st"]) == "ready", "5 groupes chassés : s3 prête")
	QM.turn_in(adv, zone)

	# ── 6. Rapporter (s4) : butin déterministe + garde-fou ─────────────────────────
	QM.accept(adv, zone)
	for i2: int in range(5):
		if String(_st(adv, zone)["st"]) == "ready":
			break
		QM.on_mob_defeated(adv, zone, {"id": 2})
	ck(String(_st(adv, zone)["st"]) == "ready", "3 Résine-lumière ramassées : s4 prête")
	var items: Dictionary = _st(adv, zone)["items"] as Dictionary
	ck(int(items.get("resine_lumiere", 0)) == 3, "les objets de quête sont comptés (%d/3)" % int(items.get("resine_lumiere", 0)))
	QM.turn_in(adv, zone)
	ck((_st(adv, zone)["items"] as Dictionary).is_empty(), "les objets de quête sont consommés à la remise")

	# ── 7. Donjon (s5) : palier 1, hook et remise ──────────────────────────────────
	QM.accept(adv, zone)
	QM.on_dungeon_cleared(adv, "Forêt#1")
	ck(String(_st(adv, zone)["st"]) == "ready", "donjon de palier 1 rendu : s5 prête")
	var r5: Dictionary = QM.turn_in(adv, zone)
	ck(int(r5["gold"]) == 375 and int(r5["xp"]) == 280, "fin d'acte I : 375 or, 280 XP")
	ck(bool(r5["fin_dacte"]), "fin d'acte signalée")
	var act2: Dictionary = QM.act_to_announce(adv, zone)
	ck(int(act2.get("acte", 0)) == 2 and (act2["annonce"] as Array).size() >= 1,
		"l'acte II est à annoncer (Gultur, décoratif)")
	QM.mark_act_announced(adv, zone, 2)
	ck(QM.act_to_announce(adv, zone).is_empty(), "l'annonce d'acte est faite une seule fois")

	# ── 8. Choix de dialogue (s8, positionnée directement) ─────────────────────────
	var adv3: Dictionary = {"main_quests": {zone: {"idx": 7, "st": "offer", "have": 0, "items": {}, "pity": 0, "choice": "", "spawned": false, "acts": [1, 2]}}}
	QM.accept(adv3, zone)
	QM.make_choice(adv3, zone, 1)
	ck(String(_st(adv3, zone)["st"]) == "ready" and int(_st(adv3, zone)["choice"]) == 1,
		"choix de dialogue : la quête se rend après le choix (aucun blocage)")
	QM.turn_in(adv3, zone)

	# ── 9. Élite (s7) : pose sur la carte, défaite, remise ─────────────────────────
	var adv4: Dictionary = {"main_quests": {zone: {"idx": 6, "st": "offer", "have": 0, "items": {}, "pity": 0, "choice": "", "spawned": false, "acts": [1]}}}
	QM.accept(adv4, zone)
	var eg: Dictionary = QM.elite_to_spawn(adv4, zone)
	ck(not eg.is_empty() and String(eg["quest_elite"]) == "ficelleuse", "l'élite à poser est décrite (la Ficelleuse)")
	ck(QM.place_elite(adv4, zone, eg, Vector2i(3, 6), RandomNumberGenerator.new()), "l'élite est posée sur une case libre")
	var mobs: Array = AdventureMobs.groups(adv4, zone)
	var found: bool = false
	for g: Dictionary in mobs:
		if String(g.get("quest_elite", "")) == "ficelleuse":
			found = true
	ck(found, "l'élite figure dans les groupes de la carte")
	ck(QM.elite_to_spawn(adv4, zone).is_empty(), "l'élite n'est pas posée deux fois")
	QM.on_mob_defeated(adv4, zone, {"id": int(mobs[mobs.size() - 1]["id"]), "quest_elite": "ficelleuse"})
	ck(String(_st(adv4, zone)["st"]) == "ready", "élite vaincue : s7 prête")
	QM.turn_in(adv4, zone)

	# ── 10. Butin transmis (s13 → Clé-de-sève pour s14) ────────────────────────────
	var adv5: Dictionary = {"main_quests": {zone: {"idx": 12, "st": "offer", "have": 0, "items": {}, "pity": 0, "choice": "", "spawned": false, "acts": [1, 2]}}}
	QM.accept(adv5, zone)
	QM.on_mob_defeated(adv5, zone, {"id": 7, "quest_elite": "bucheron"})
	QM.turn_in(adv5, zone)
	ck(int((_st(adv5, zone)["items"] as Dictionary).get("cle_seve", 0)) == 1,
		"la Clé-de-sève du Bûcheron est transmise à la quête suivante")

	# ── 11. Les 15 quêtes terminables de bout en bout ──────────────────────────────
	var adv6: Dictionary = {}
	var total_or: int = 0
	var total_xp: int = 0
	var n_done: int = 0
	for i3: int in range(15):
		var qc: Dictionary = QM.current(adv6, zone, {"level": 10})
		ck(not qc.is_empty() and String(qc["st"]) == "offer", "quête %d/15 offerte (%s)" % [i3 + 1, String(qc.get("id", "?"))])
		QM.accept(adv6, zone)
		_play(adv6, zone, QM)
		ck(String(_st(adv6, zone)["st"]) == "ready", "quête %d/15 accomplie par le jeu simulé" % (i3 + 1))
		var rr: Dictionary = QM.turn_in(adv6, zone)
		total_or += int(rr.get("gold", 0))
		total_xp += int(rr.get("xp", 0))
		n_done += 1
	ck(n_done == 15 and QM.current(adv6, zone, {"level": 10}).is_empty(), "les 15 quêtes Sylve sont terminables de bout en bout")
	ck(total_or == 3905 and total_xp == 2610, "totaux conformes à la Phase 1 : %d or, %d XP" % [total_or, total_xp])
	ck(total_xp < 2124 + 500, "l'XP de la chaîne ne fait pas sauter la tranche (10 → ~13) : %d XP" % total_xp)

	# ── 12. Anciennes sauvegardes : aucun crash, aucun état parasite ────────────────
	var old_adv: Dictionary = {"quests": {"foret_sylve:v0:0": {"st": "done"}}, "zones_unlocked": ["foret_sylve"]}
	var qold: Dictionary = QM.current(old_adv, zone, {"level": 12})
	ck(String(qold.get("id", "")) == "s1", "ancienne sauvegarde : la chaîne démarre proprement")
	var save_old: Dictionary = pm.new_game(4, "QP vieilles parties")
	var QM2: GDScript = load("res://scripts/QuestsMain.gd")
	pm.rebuild_team(save_old, ["Chasseur"])
	save_old["level"] = 12
	var qm2: Dictionary = QM2.current(save_old.get("adventure", {}), zone, save_old)
	ck(String(qm2.get("id", "")) == "s1", "sauvegarde complète sans main_quests : quête s1 lisible")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
