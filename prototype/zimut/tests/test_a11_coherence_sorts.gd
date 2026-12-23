extends SceneTree
## Phase 5 / A11 — cohérence parseur ↔ infobulle ↔ colonnes de sorts.txt, avant toute édition de données.
## Le moteur lit le TEXTE (« N dégâts », « N dégâts/tour ») ; les colonnes numériques ne sont un
## repli que pour les soins (colonne prioritaire) et les attaques sans montant dans le texte.
## Toute divergence non consignée dans COL_DIVERGENCES (ou tout sort Attaque retombant sur ses
## colonnes alors que l'infobulle n'affiche pas ces valeurs) fait échouer le test.
##   godot --headless -s tests/test_a11_coherence_sorts.gd --path .

var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

## Divergences colonne ≠ texte consignées (constat A11 au head courant, à arbitrer avant édition) :
## le runtime suit le texte, la colonne est trompeuse. Clé « Classe/Nom » → motif "valeur" attendu.
const COL_DIVERGENCES := {
	"Assassin/Poison": "dot texte=49 col=88",
	"Assassin/Éviscération": "dot texte=30 col=88",
	"Sylvain/Poison de ronce": "dot texte=33 col=60",
	"Artificier/Glyphe de surcharge": "direct texte=22 col=25",
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var file := FileAccess.open("res://data/sorts.txt", FileAccess.READ)
	check(file != null, "sorts.txt disponible")
	if file == null:
		quit(1)
		return
	var header := file.get_csv_line()
	check(header.size() == 17, "sorts.txt en-tête 17 colonnes")
	var seen: Dictionary = {}
	var fallback_actif: Array = []
	var divergences: Array = []
	var line := 1
	while not file.eof_reached():
		line += 1
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].strip_edges().is_empty():
			continue
		check(row.size() == 17, "sorts.txt:%d colonnes" % line)
		if row.size() != 17:
			continue
		var key := row[0] + "/" + row[1]
		check(not seen.has(key), "identifiant unique : " + key)
		seen[key] = true
		var spell := {
			"name": row[1], "classe": row[0], "cost_pa": int(row[2]), "cost_pm": int(row[3]),
			"range": int(row[4]), "effect": row[5], "level_required": int(row[6]),
			"spell_type": row[7], "Degats_physiques": int(row[8]), "Degats_magiques": int(row[9]),
			"Soins": int(row[10]),
		}
		var t: String = row[5].to_lower()
		var p: Dictionary = Combat.parse(spell)

		# Infobulle = moteur : le montant du texte doit se retrouver dans le profil (direct,
		# adjacent, piège ou glyphe selon le mécanisme décrit).
		var gl: Dictionary = p["glyph_foes"]
		var rx := RegEx.new()
		rx.compile("(\\d+) dégâts(?!/)")
		var m := rx.search(row[5])
		if m != null:
			var candidates: Array = [int(p["dmg"]), int(p["adj_dmg"]), int(p["trap"]), int(gl.get("dmg", 0))]
			check(int(m.get_string(1)) in candidates, key + " : dégâts moteur = texte (candidats " + str(candidates) + ")")
		rx.compile("(\\d+) dégâts/tour")
		m = rx.search(row[5])
		if m != null:
			var dot_vals: Array = []
			for d in p["dots"]:
				dot_vals.append(int(float(d["value"])))
			for d in gl.get("dots", []):
				dot_vals.append(int(float(d["value"])))
			check(int(m.get_string(1)) in dot_vals, key + " : DoT moteur = texte (" + str(dot_vals) + ")")
			var all_dots: Array = p["dots"]
			if all_dots.is_empty():
				all_dots = gl.get("dots", [])
			if not all_dots.is_empty():
				check(int(all_dots[0]["turns"]) >= 1, key + " : durée DoT ≥ 1")
		rx.compile("restaure (\\d+) pv(?!/)")
		m = rx.search(row[5])
		if m != null:
			var expected: int = maxi(int(row[10]), int(m.get_string(1)))
			check(int(p["heal"]) == expected, key + " : soin moteur = colonne sinon texte")

		# Aucun sort Attaque ne doit retomber silencieusement sur ses colonnes
		# (l'infobulle n'affiche alors pas la valeur jouée) — Combat.gd repli dégâts directs.
		rx.compile("(\\d+) dégâts(?!/)")
		var direct_match := rx.search(row[5])
		if row[7] == "Attaque" and direct_match == null and int(p["dmg"]) > 0 \
				and not row[5].contains("dégâts = ") and not row[5].contains("l'invocation attaque"):
			fallback_actif.append(key)

		# Colonnes non nulles divergentes du texte : uniquement la liste consignée.
		var flags: Array = []
		rx.compile("(\\d+) dégâts(?!/)")
		var md := rx.search(row[5])
		var col_direct: int = maxi(int(row[8]), int(row[9]))
		if md != null and col_direct not in [0, int(md.get_string(1))]:
			flags.append("direct texte=%s col=%d" % [md.get_string(1), col_direct])
		rx.compile("(\\d+) dégâts/tour")
		var mt := rx.search(row[5])
		var col_dot: int = maxi(int(row[13]), int(row[14]))
		if mt != null and col_dot not in [0, int(mt.get_string(1))]:
			flags.append("dot texte=%s col=%d" % [mt.get_string(1), col_dot])
		rx.compile("restaure (\\d+) pv(?!/)")
		var mh := rx.search(row[5])
		if mh != null and int(row[10]) not in [0, int(mh.get_string(1))]:
			flags.append("heal texte=%s col=%s" % [mh.get_string(1), row[10]])
		if not flags.is_empty():
			var motif: String = String(COL_DIVERGENCES.get(key, ""))
			if motif.is_empty():
				divergences.append(key + " : " + " ; ".join(flags))
			elif motif != " ; ".join(flags):
				divergences.append(key + " : motif de liste obsolète (attendu « " + motif + " », relevé « " + " ; ".join(flags) + " »)")

	check(fallback_actif.is_empty(), "aucune attaque lue depuis les colonnes sans montant au texte : " + str(fallback_actif))
	check(divergences.is_empty(), "aucune divergence colonne/texte hors liste consignée : " + str(divergences))
	check(seen.size() == 522, "522 sorts (" + str(seen.size()) + ")")
	print("A11 — contrôles : ", checks, " / échecs : ", failures)
	quit(1 if failures else 0)
