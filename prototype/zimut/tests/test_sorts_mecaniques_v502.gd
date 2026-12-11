extends SceneTree
## V502 : les trois mécaniques de sort deviennent paramétrables dans data/sorts.txt, et Chasseur et Mage
## échangent de l'allonge contre des contraintes de placement.
##   • [N/tour]       nombre de lancers par tour écrit dans les données (prime sur la règle des PA),
##                    +1 lancer au niveau de sort 8 ;
##   • [po evolutive] la portée du sort monte à ses paliers de niveau, même pour une attaque ou un soin ;
##   • [soi]          sort lancé sur soi : aucune cible à choisir, pas de portée minimale, pas de ligne de vue ;
##   • Chasseur et Mage : +2 PO jusqu'à 4, +1 au-delà, plafond 10, en échange de portées minimales.
##
## Lancement : godot --headless --path . -s tests/test_sorts_mecaniques_v502.gd

var fails: int = 0
var Combat = load("res://scripts/Combat.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell(effect: String, pa: int, extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"name": "Test V502", "classe": "Mage", "cost_pa": pa, "cost_pm": 0, "range": 5,
		"effect": effect, "level_required": 1, "spell_type": "Attaque"}
	for k: String in extra.keys():
		d[k] = extra[k]
	return d


func _free_attacks(gm: Node, classe: String) -> Array:
	var res: Array = [0, 0]
	for s: Dictionary in gm._build_spells(classe, 100):
		var p: Dictionary = Combat.parse(s)
		if String(p["kind"]) != "attack":
			continue
		res[0] = int(res[0]) + 1
		if String(p["cast_shape"]) == "" and int(p["min_range"]) <= 1:
			res[1] = int(res[1]) + 1
	return res


func _boot() -> void:
	await process_frame
	var gm: Node = root.get_node("GameManager")
	var guard: int = 0
	while gm.get_spells_data().is_empty() and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées (%d lignes)" % gm.get_spells_data().size())

	# ── 1. [N/tour] : nombre de lancers par tour écrit dans les données ──────────────
	var un: Dictionary = Combat.parse(_spell("40 dégâts magiques [1/tour]", 1))
	check(int(un.get("cast_limit", 0)) == 1, "« [1/tour] » lue dans le profil du sort")
	check(int(Combat.max_casts(_spell("40 dégâts magiques [1/tour]", 1))) == 1,
		"« [1/tour] » ramène à un lancer un sort de 1 PA (règle des PA : trois)")
	var deux: Dictionary = Combat.parse(_spell("40 dégâts magiques [2/tour]", 2))
	check(int(deux.get("cast_limit", 0)) == 2, "« [2/tour] » lue dans le profil du sort")
	check(int(Combat.max_casts(_spell("40 dégâts magiques [2/tour]", 2))) == 2,
		"« [2/tour] » ramène à deux lancers un sort de 2 PA")
	check(int(Combat.max_casts(_spell("40 dégâts magiques [3/tour]", 3))) == 3,
		"« [3/tour] » desserre la règle des PA (3 PA : deux lancers d'ordinaire)")
	check(int(Combat.parse(_spell("40 dégâts magiques [9/tour]", 1)).get("cast_limit", 0)) == 3,
		"la limite écrite reste plafonnée à trois lancers par tour")
	var haut: Dictionary = Combat.parse(_spell("40 dégâts magiques [1/tour]", 1, {"spell_level": 8}))
	check(int(haut.get("cast_limit", 0)) == 2, "un sort limité gagne un lancer au niveau de sort 8")
	check(int(Combat.parse(_spell("40 dégâts magiques", 1)).get("cast_limit", 0)) == 0,
		"sans étiquette, aucun plafond écrit : la règle des PA s'applique")
	var brut: Dictionary = {"effect": "40 dégâts magiques [2/tour]", "cost_pa": 1}
	check(int(Combat.cast_limit_of(brut)) == 2 and not brut.has("_p"),
		"la limite se lit directement dans l'effet, sans geler le profil du sort")

	# ── 2. [po evolutive] : portée qui monte avec le niveau du sort ──────────────────
	check(Combat.range_scales(Combat.parse(_spell("40 dégâts magiques [po evolutive]", 3)), 6),
		"« [po evolutive] » fait gagner de la portée à une attaque")
	check(not Combat.range_scales(Combat.parse(_spell("40 dégâts magiques", 3)), 6),
		"sans l'étiquette, une attaque ne gagne pas de portée")
	var soin: Dictionary = Combat.parse(_spell("Restaure 20 PV [po evolutive]", 2, {"spell_type": "Soin"}))
	check(Combat.range_scales(soin, 6), "« [po evolutive] » marche aussi sur un soin")
	check(int(Combat.level_perks(4)["range"]) == 1 and int(Combat.level_perks(8)["range"]) == 2,
		"paliers de portée : +1 au niveau 4, +2 au niveau 8")

	# ── 3. [soi] : sort lancé sans cible ────────────────────────────────────────────
	var selfp: Dictionary = Combat.parse(_spell("50 dégâts à tous les ennemis adjacents [zone croix 2] [soi]", 3))
	check(String(selfp["target"]) == "self", "« [soi] » force la cible sur le lanceur")
	check(int(selfp["min_range"]) == 0, "« [soi] » annule la portée minimale")
	check(not bool(selfp["needs_los"]), "« [soi] » ne demande pas de ligne de vue")
	check(int(Combat.parse(_spell("+12% défense (2 tours) [min 2] [soi]", 1)).get("min_range", -1)) == 0,
		"« [soi] » l'emporte sur une portée minimale écrite avant")

	# ── 4. Les données utilisent bien les trois mécaniques ──────────────────────────
	var raw: PackedStringArray = FileAccess.get_file_as_string("res://data/sorts.txt").split("\n")
	var limite: int = 0
	var evolutive: int = 0
	var soi: int = 0
	var ch_max: int = 0
	var mg_max: int = 0
	var courtes: Array[String] = []
	for i: int in range(1, raw.size()):
		var c: PackedStringArray = raw[i].split(",")
		if c.size() < 6:
			continue
		var low: String = String(c[5]).to_lower()
		var rng: int = int(c[4])
		if low.contains("/tour]"):
			limite += 1
		if low.contains("[po evolutive]"):
			evolutive += 1
		if low.contains("[soi]"):
			soi += 1
		# Les téléportations ne tirent pas : leur portée courte n'entre pas dans la règle d'allonge.
		var attaque: bool = not low.contains("téléport")
		if String(c[0]) == "Chasseur":
			ch_max = maxi(ch_max, rng)
			if attaque and rng >= 2 and rng < 5:
				courtes.append("Chasseur/" + String(c[1]))
		if String(c[0]) == "Mage":
			mg_max = maxi(mg_max, rng)
			if attaque and rng >= 2 and rng < 5 and not low.contains("[soi]"):
				courtes.append("Mage/" + String(c[1]))
	check(limite >= 5, "sorts à lancers limités dans les données (%d)" % limite)
	check(evolutive >= 4, "sorts à portée évolutive dans les données (%d)" % evolutive)
	check(soi >= 3, "sorts lancés sur soi dans les données (%d)" % soi)
	check(courtes.is_empty(), "plus aucun sort Chasseur ou Mage à moins de 5 PO (%s)" % ", ".join(courtes))
	check(ch_max == 10 and mg_max >= 9, "portée maximale du Chasseur (%d) et du Mage (%d), plafond 10" % [ch_max, mg_max])

	# ── 5. Contrôles par classe : les sorts libres se raréfient, l'allonge progresse ─
	# Le catalogue réel compte plus d'attaques que les seules lignes de type « Attaque » : des sorts de
	# debuff qui infligent des dégâts sont analysés en attaque. Les plafonds sont donc posés sur ce total.
	var ch: Array = _free_attacks(gm, "Chasseur")
	check(int(ch[1]) <= 12, "Chasseur : sorts d'attaque libres ramenés à %d sur %d" % [int(ch[1]), int(ch[0])])
	var mg: Array = _free_attacks(gm, "Mage")
	check(int(mg[1]) <= 16, "Mage : sorts d'attaque libres ramenés à %d sur %d" % [int(mg[1]), int(mg[0])])
	for c2: String in ["Chasseur", "Mage"]:
		var garde: bool = false
		for s2: Dictionary in gm._build_spells(c2, 100):
			var pv: Dictionary = Combat.parse(s2)
			if String(pv["kind"]) != "attack":
				continue
			if int(s2["range"]) >= 7 and int(pv["min_range"]) <= 1 and String(pv["cast_shape"]) == "":
				garde = true
		check(garde, "%s : au moins une attaque longue sans autre contrainte que la portée max" % c2)

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
