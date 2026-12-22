extends SceneTree
## Matrice runtime des sorts héros : résolveur réel IsoSpellVfx.cast_recipe(),
## tel qu'appelé par GridManager (Tactique 2D) et IsoGridView (ISO), pour chaque
## contexte de distance admissible et chaque profil qualité.
## Lancement : godot --headless --path . -s tests/matrice_vfx_runtime.gd
## Le CSV complet est écrit dans user://combat_vfx_runtime.csv ; les agrégats
## sont affichés en sortie de test.

## Traitements dont la suite dépend du mécanisme (GameManager), pas du lecteur VFX.
const FOLLOW_UP := {
	"glyph": "glyph_set", "recall": "beacon", "recall_mech": "beacon",
	"recall_summon": "beacon", "revive": "summon", "reinforce": "status",
	"teleport": "teleport", "transpose": "teleport",
	"trigger": "selon_mecanisme", "trigger_all": "selon_mecanisme",
}

const LABELS := ["", "eco", "haute", "ultra"]

var fails: int = 0

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var V: GDScript = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	var combat_script: GDScript = load("res://scripts/Combat.gd")
	var V2D: GDScript = load("res://scripts/SpellVfx2D.gd")
	if V == null or V2D == null:
		ck(false, "les lecteurs VFX se chargent")
		quit(1)
		return

	var spell_text: String = FileAccess.get_file_as_string("res://data/sorts.txt")
	var rows: PackedStringArray = spell_text.replace("\r", "").split("\n")
	var settings: Node = root.get_node("GameSettings")
	var previous_quality: int = int(settings.get("graphics_quality"))

	var matrix := FileAccess.open("user://combat_vfx_runtime.csv", FileAccess.WRITE)
	if matrix == null:
		ck(false, "création du fichier de matrice runtime")
		quit(1)
		return
	matrix.store_csv_line(["classe", "sort", "kind", "dtype", "distance", "profile", "style_brut",
		"texture_sonde", "element", "classification", "suite_possible",
		"eco_2d", "eco_iso", "haute_2d", "haute_iso", "ultra_2d", "ultra_iso"])

	var anomalies: Array[String] = []
	var divergences: Array[String] = []
	var unresolved: Array[String] = []
	var counts: Dictionary = {"famille": 0, "repli_economie": 0}
	var generic_by_kind: Dictionary = {}
	var special: Dictionary = {}
	var classes: Dictionary = {}
	var seen: Dictionary = {}
	var row_count: int = 0
	var contexts_count: int = 0

	for i: int in range(1, rows.size()):
		var cols: PackedStringArray = rows[i].strip_edges().split(",")
		if cols.size() < 17 or cols[0].strip_edges() == "":
			continue
		var classe: String = cols[0].strip_edges()
		var name: String = cols[1].strip_edges()
		var key: String = classe + "/" + name
		if seen.has(key):
			anomalies.append(key + " : clé dupliquée")
		seen[key] = true
		row_count += 1
		classes[classe] = true
		var spell: Dictionary = {
			"name": name, "classe": classe,
			"cost_pa": int(cols[2]), "cost_pm": int(cols[3]), "range": int(cols[4]),
			"effect": cols[5], "level_required": int(cols[6]), "spell_type": cols[7],
			"Degats_physiques": int(cols[8]), "Degats_magiques": int(cols[9]), "Soins": int(cols[10]),
			"Resistance_physique": int(cols[11]), "Resistance_magique": int(cols[12]),
			"Debuff_physique": int(cols[13]), "Debuff_magique": int(cols[14]),
			"Buff_physique": int(cols[15]), "Buff_magique": int(cols[16]),
		}
		var parsed: Dictionary = combat_script.parse(spell)
		var kind: String = String(parsed.get("kind", "attack"))
		var dtype: String = String(parsed.get("dtype", "phys"))
		var max_range: int = int(cols[4])
		var min_range: int = int(parsed.get("min_range", 1))
		var contexts: Array[bool] = []
		if max_range == 0 or (max_range >= min_range and min_range <= 1):
			contexts.append(false)
		if max_range >= maxi(2, min_range):
			contexts.append(true)
		if contexts.is_empty():
			anomalies.append(key + " : portée incohérente")
			continue

		for ranged: bool in contexts:
			contexts_count += 1
			var distance := "distance" if ranged else ("soi" if max_range == 0 else "contact")
			var event: Dictionary = {
				"spell": name, "kind": kind, "dtype": dtype, "ranged": ranged,
				"caster": {"classe": classe, "team": "player", "entity_type": "Player"},
			}
			var recipe: Dictionary = V.cast_recipe(event)
			var raw_style: String = String(recipe.get("raw_style", ""))
			var profile: String = String(recipe.get("profile", ""))
			var element: String = String(recipe.get("element", ""))
			var effective_ranged: bool = bool(recipe.get("ranged", ranged))
			var classification: String = ""
			if raw_style == "":
				if kind == "attack" and (ranged or dtype == "phys"):
					classification = "anomalie_attaque"
					anomalies.append(key + " : attaque sans famille en " + distance)
				elif kind == "attack":
					classification = "generique_magie_contact"
				elif kind in ["buff", "debuff", "summon"]:
					classification = "generique_" + kind
				elif FOLLOW_UP.has(kind):
					classification = "action_speciale"
					special[kind] = int(special.get(kind, 0)) + 1
				else:
					classification = "a_examiner"
					unresolved.append(key + " / " + kind + " / " + distance)
				generic_by_kind[kind] = int(generic_by_kind.get(kind, 0)) + 1
			else:
				classification = "famille"
			var probe: String = String(V._probe(raw_style)) if raw_style != "" else ""
			var cells: Array[String] = []
			for quality: int in [1, 2, 3]:
				settings.set("graphics_quality", quality)
				var q_recipe: Dictionary = V.cast_recipe(event)
				var style_q: String = String(q_recipe.get("style", ""))
				var per_mode: Dictionary = {}
				for mode: String in ["2D", "iso"]:
					var result: String
					if style_q != "":
						result = "famille" if V.tex(V._probe(style_q)) != null else "anomalie_texture"
						if result == "anomalie_texture":
							anomalies.append(key + " : texture absente pour " + style_q)
					elif raw_style != "":
						result = "repli_economie" if quality == 1 and raw_style in V2D.HEAVY else "anomalie_qualite"
						if result == "anomalie_qualite":
							anomalies.append(key + " : famille " + raw_style + " inactive en " + GfxQuality.LABELS[quality])
					else:
						result = classification
					per_mode[mode] = result
					if result == "famille":
						counts["famille"] += 1
					elif result == "repli_economie":
						counts["repli_economie"] += 1
				if per_mode["2D"] != per_mode["iso"]:
					divergences.append("%s (%s, %s) : 2D=%s iso=%s" % [key, distance, GfxQuality.LABELS[quality], per_mode["2D"], per_mode["iso"]])
				cells.append(per_mode["2D"])
				cells.append(per_mode["iso"])
			settings.set("graphics_quality", previous_quality)
			var suite: String = String(FOLLOW_UP.get(kind, ""))
			if suite == "" and classification == "action_speciale":
				suite = "selon_mecanisme"
			matrix.store_csv_line([classe, name, kind, dtype, distance, profile, raw_style,
				probe, element, classification, suite] + cells)
	settings.set("graphics_quality", previous_quality)
	matrix.flush()
	var export_error := matrix.get_error()
	matrix.close()
	ck(export_error == OK, "écriture complète du CSV : " + error_string(export_error))

	ck(anomalies.is_empty(), "aucune anomalie confirmée %s" % str(anomalies))
	ck(divergences.is_empty(), "parité 2D/iso sur toute la matrice %s" % str(divergences))
	ck(row_count >= 522, "catalogue des sorts héros chargé (%d sorts)" % row_count)
	ck(classes.size() >= 12, "les douze classes sont couvertes (%d)" % classes.size())
	ck(seen.size() == row_count, "chaque sort possède une clé classe/nom unique")
	print("  info  contextes sans classification : %s" % str(unresolved))
	print("  info  actions spéciales par kind : %s" % str(special))
	print("  info  rendus de famille : %d, replis économie : %d, contextes : %d" % [counts["famille"], counts["repli_economie"], contexts_count])
	print("  info  replis génériques par kind : %s" % str(generic_by_kind))
	print("Matrice runtime : %d sorts, %d contextes, %d lignes dans %s" % [row_count, contexts_count, contexts_count, ProjectSettings.globalize_path("user://combat_vfx_runtime.csv")])
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
