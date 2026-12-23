extends SceneTree
## A11 — Intégrité des données de sorts : parseur, infobulle et colonnes.
## Verrouille la chaîne d'autorité AVANT toute édition massive des données :
##   texte d'effet  ->  Combat.parse()  ->  combat ET infobulle (describe)
##   colonnes numériques (Degats_*, Soins…)  ->  replis documentés du parseur
## L'audit A11 : « ajouter les tests parseur/infobulle/colonnes avant toute édition
## massive » (exemple historique : Poison 49 dans le texte contre 88 en colonne).
## Lancement : godot --headless --path . -s tests/test_integrite_sorts.gd

var fails: int = 0
var rows: Array = []   # [classe, nom, spell, parse]

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1

func _init() -> void:
	_run.call_deferred()

func _num_txt(txt: String, pattern: String) -> int:
	var rx := RegEx.new()
	rx.compile(pattern)
	var mc: RegExMatch = rx.search(txt.to_lower())
	return int(mc.get_string(1)) if mc != null else -1

func _run() -> void:
	await process_frame
	var dl: Node = root.get_node("DataLoader")
	var sorts: Array = dl.spells_data
	ck(sorts.size() >= 522, "catalogue chargé (%d sorts)" % sorts.size())
	if sorts.size() < 522:
		quit(1)
		return

	var echecs_parse: Array[String] = []
	var echecs_repli: Array[String] = []
	var echecs_heal: Array[String] = []
	var echecs_infobulle: Array[String] = []
	var divergences_colonnes: Array = []
	var n_txt_direct: int = 0
	var n_repli_colonnes: int = 0
	var n_colonne_heal: int = 0
	var n_dot: int = 0

	for info: Dictionary in sorts:
		var classe: String = String(info.get("Classe", ""))
		var nom: String = String(info.get("Nom", ""))
		var spell: Dictionary = {
			"name": nom, "classe": classe,
			"cost_pa": int(info.get("Cout_PA", 1)), "cost_pm": int(info.get("Cout_PM", 0)),
			"range": int(info.get("Portee", 1)), "effect": String(info.get("Effet", "")),
			"level_required": int(info.get("Niveau_requis", 1)), "spell_type": String(info.get("Type", "Attaque")),
			"Degats_physiques": int(info.get("Degats_physiques", 0)), "Degats_magiques": int(info.get("Degats_magiques", 0)),
			"Soins": int(info.get("Soins", 0)), "Resistance_physique": int(info.get("Resistance_physique", 0)),
			"Resistance_magique": int(info.get("Resistance_magique", 0)),
			"Debuff_physique": int(info.get("Debuff_physique", 0)), "Debuff_magique": int(info.get("Debuff_magique", 0)),
			"Buff_physique": int(info.get("Buff_physique", 0)), "Buff_magique": int(info.get("Buff_magique", 0)),
		}
		var cle: String = classe + "/" + nom
		var p: Dictionary = Combat.parse(spell)
		rows.append([classe, nom, spell, p])
		var t: String = String(spell["effect"]).to_lower()
		var est_glyphe: bool = String(p["kind"]) == "glyph" or nom.to_lower().begins_with("glyphe")
		var est_piege: int = int(p.get("trap", 0))

		# 1) Parseur — le texte est l'autorité pour les dégâts directs du texte
		#    (hors glyphes → glyph_foes, pièges → trap, dégâts adjacents → adj_dmg).
		var v_direct: int = _num_txt(t, "(\\d+) dégâts(?!/)")
		if v_direct >= 0 and not t.contains("l'invocation attaque") and not est_glyphe and est_piege == 0:
			n_txt_direct += 1
			if t.contains("aux ennemis adjacents") and int(p["dmg"]) == 0:
				if int(p["adj_dmg"]) != v_direct:
					echecs_parse.append("%s : adjacents texte %d, parse %d" % [cle, v_direct, int(p["adj_dmg"])])
			elif int(p["dmg"]) != v_direct:
				echecs_parse.append("%s : texte %d, parse %d" % [cle, v_direct, int(p["dmg"])])
		# 2) Parseur — DoT du texte (valeur/tour + durée), hors glyphes (dots des glyphes dans glyph_foes).
		var v_dot: int = _num_txt(t, "(\\d+) dégâts/tour")
		if v_dot >= 0 and not est_glyphe:
			n_dot += 1
			var dots: Array = p.get("dots", [])
			var dot_val: int = int((dots[0] as Dictionary).get("value", 0)) if not dots.is_empty() else -1
			if dot_val != v_dot:
				echecs_parse.append("%s : DoT texte %d, parse %d" % [cle, v_dot, dot_val])
			var tours_txt: int = _num_txt(t, "\\((\\d+) tours\\)")
			if tours_txt >= 0 and not dots.is_empty() and int((dots[0] as Dictionary).get("turns", 0)) != tours_txt:
				echecs_parse.append("%s : durée texte %d, parse %d" % [cle, tours_txt, int((dots[0] as Dictionary).get("turns", 0))])
		# 2b) Pièges — la valeur du piège reflète les dégâts du texte.
		if est_piege > 0 and v_direct >= 0 and est_piege != v_direct:
			echecs_parse.append("%s : piège texte %d, parse %d" % [cle, v_direct, est_piege])

		# 3) Colonnes en repli — attaque sans nombre dans le texte : colonnes phys/mag.
		if v_direct < 0 and not t.contains("l'invocation attaque") and String(spell["spell_type"]) == "Attaque" \
				and (int(spell["Degats_physiques"]) > 0 or int(spell["Degats_magiques"]) > 0):
			n_repli_colonnes += 1
			var attendu: int = maxi(int(spell["Degats_physiques"]), int(spell["Degats_magiques"]))
			if int(p["dmg"]) != attendu:
				echecs_repli.append("%s : colonnes %d, parse %d" % [cle, attendu, int(p["dmg"])])
		# 4) Soins — la colonne Soins prime sur le texte quand elle est renseignée.
		if t.contains("restaure") or t.contains("soigne"):
			var col_heal: int = int(spell["Soins"])
			var txt_heal: int = maxi(_num_txt(t, "restaure (\\d+) pv(?!/)"), 0)
			if col_heal > 0:
				n_colonne_heal += 1
				if int(p["heal"]) != col_heal:
					echecs_heal.append("%s : colonne %d, parse %d" % [cle, col_heal, int(p["heal"])])
			elif txt_heal > 0 and int(p["heal"]) != txt_heal:
				echecs_heal.append("%s : texte %d, parse %d" % [cle, txt_heal, int(p["heal"])])

		# 5) Infobulle — describe() dérive du même parse : aucun crochet brut, texte à jour,
		#    lignes de contraintes conformes au parse.
		var desc: String = Combat.describe(spell)
		if desc.is_empty():
			echecs_infobulle.append(cle + " : description vide")
		elif desc.contains("["):
			echecs_infobulle.append(cle + " : crochet brut non traduit (" + desc.substr(desc.find("["), 24) + ")")
		if int(p["push"]) > 0 and not desc.contains("Repousse de %d" % int(p["push"])):
			echecs_infobulle.append(cle + " : repousse %d absent de l'infobulle" % int(p["push"]))
		if int(p["min_range"]) > 1 and not desc.contains("Portée minimale : %d" % int(p["min_range"])):
			echecs_infobulle.append(cle + " : portée minimale absente de l'infobulle")

		# 6) Colonnes non lues — divergence colonne/texte consignée (Poison 88 vs 49 : cas historique).
		var dot_txt: int = maxi(v_dot, 0)
		var col_debuff: int = int(spell["Debuff_magique"]) + int(spell["Debuff_physique"])
		if dot_txt > 0 and col_debuff > 0 and col_debuff != dot_txt:
			divergences_colonnes.append([classe, nom, "dot", dot_txt, col_debuff])
		var v_direct2: int = maxi(v_direct, 0)
		var col_deg: int = maxi(int(spell["Degats_physiques"]), int(spell["Degats_magiques"]))
		if v_direct2 > 0 and col_deg > 0 and col_deg != v_direct2:
			divergences_colonnes.append([classe, nom, "direct", v_direct2, col_deg])

	ck(echecs_parse.is_empty(), "parseur : le texte fait autorité (%d directs, %d DoT vérifiés) %s" % [n_txt_direct, n_dot, str(echecs_parse.slice(0, 5))])
	ck(echecs_repli.is_empty(), "repli colonnes : les attaques sans nombre du texte lisent phys/mag (%d sorts) %s" % [n_repli_colonnes, str(echecs_repli.slice(0, 5))])
	ck(echecs_heal.is_empty(), "soins : colonne Soins prioritaire sur le texte (%d sorts) %s" % [n_colonne_heal, str(echecs_heal.slice(0, 5))])
	ck(echecs_infobulle.is_empty(), "infobulle : describe() conforme au parse sur les 522 sorts %s" % str(echecs_infobulle.slice(0, 5)))

	# Progression de niveau : +6 %/niveau (multiplié), jamais décroissant, cohérent avec l'infobulle.
	var echecs_niveaux: Array[String] = []
	for r: Array in rows:
		var spell: Dictionary = r[2]
		var p: Dictionary = r[3]
		for k: String in ["dmg", "heal"]:
			var v1: int = int(p[k])
			if v1 <= 0:
				continue
			var nxt: Dictionary = spell.duplicate(true)
			nxt.erase("_p")
			nxt.erase("_p_key")
			nxt["spell_level"] = 5
			nxt["mult"] = 1.0 + 4 * ProgressionManager.SPELL_LEVEL_BONUS_PCT / 100.0
			var v5: int = int(Combat.parse(nxt)[k])
			if v5 < v1:
				echecs_niveaux.append("%s/%s : %d décroît à %d (niv 5)" % [r[0], r[1], v1, v5])
			break
	ck(echecs_niveaux.is_empty(), "progression de niveau jamais décroissante %s" % str(echecs_niveaux.slice(0, 5)))

	# Artefact d'audit : divergences colonnes/texte consignées (informatif, éditées seulement sur décision).
	var csv := FileAccess.open("user://integrite_sorts_colonnes.csv", FileAccess.WRITE)
	if csv != null:
		csv.store_csv_line(["classe", "sort", "champ", "texte", "colonne"])
		for d: Array in divergences_colonnes:
			csv.store_csv_line(d)
		csv.close()
	print("  info  divergences colonnes/texte consignées : %d (%s)" % [divergences_colonnes.size(), ProjectSettings.globalize_path("user://integrite_sorts_colonnes.csv")])
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
