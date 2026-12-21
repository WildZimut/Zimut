extends SceneTree
## Phase 5.0 — contrat de données indépendant des scènes, du rendu et des sauvegardes.
## Les niveaux du fichier miroir restent descriptifs, pas des autorisations de lancer un sort.

const EXPECTED := {"Tank": 45, "Assassin": 41, "Chasseur": 46, "Mage": 41, "Druide": 42,
	"Heal": 43, "Invocateur": 44, "Sylvain": 42, "Géomancien": 43, "Artificier": 46,
	"Champion": 44, "Magnétiseur": 45}
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func rows(filename: String, columns: int) -> Array[PackedStringArray]:
	var file := FileAccess.open("res://data/" + filename, FileAccess.READ)
	var result: Array[PackedStringArray] = []
	check(file != null, filename + " disponible")
	if file == null:
		return result
	var header := file.get_csv_line()
	check(header.size() == columns, filename + " en-tête")
	var line := 1
	while not file.eof_reached():
		line += 1
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].strip_edges().is_empty():
			continue
		check(row.size() == columns, "%s:%d colonnes" % [filename, line])
		if row.size() == columns:
			result.append(row)
	return result

func _initialize() -> void:
	var catalog := {}
	var count := {}
	for row in rows("sorts.txt", 17):
		var key := row[0] + "/" + row[1]
		check(not catalog.has(key), "identifiant unique : " + key)
		check(EXPECTED.has(row[0]) and not row[1].is_empty(), "classe et nom : " + key)
		check(row[6].is_valid_int() and int(row[6]) >= 1 and int(row[6]) <= 100,
			"niveau requis : " + key)
		catalog[key] = int(row[6])
		count[row[0]] = int(count.get(row[0], 0)) + 1
	check(catalog.size() == 522, "522 couples classe/sort")
	check(count == EXPECTED, "effectifs des 12 classes conservés")

	var index := {}
	for row in rows("progression_sorts.txt", 3):
		check(row[1].is_valid_int(), "niveau de l'index : " + row[0])
		for name in row[2].split(";", false):
			var key := row[0] + "/" + name
			check(not index.has(key), "index sans doublon : " + key)
			check(catalog.has(key) and int(catalog.get(key, -1)) == int(row[1]),
				"niveau indexé identique au catalogue : " + key)
			index[key] = true
	check(index.size() == catalog.size(), "index complet, classes avancées comprises")

	var icons := {}
	for row in rows("spell_icons.txt", 2):
		if not row[1].is_empty():
			icons[row[0]] = true
	for key: String in catalog:
		check(icons.has(key.get_slice("/", 1)), "icône présente : " + key)
	for row in rows("sorts_styles.txt", 3):
		check(catalog.has(row[0] + "/" + row[1]), "étiquette de sort connue : " + row[1])

	var ways := {}
	for row in rows("voies.txt", 9):
		ways[row[0] + "/" + row[1]] = true
	check(ways.size() == 24, "24 voies conservées")
	var advanced := {}
	var exclusive := {}
	for row in rows("classes_avancees.txt", 10):
		var key := row[0] + "/" + row[2]
		check(not advanced.has(key), "vocation unique : " + key)
		check(ways.has(row[0] + "/" + row[1]), "voie de la vocation : " + key)
		advanced[key] = true
		var spell_names := row[9].split("|", false)
		check(spell_names.size() == 3, "trois sorts exclusifs : " + key)
		for name in spell_names:
			var spell_key := row[0] + "/" + name
			check(catalog.has(spell_key) and not exclusive.has(spell_key),
				"propriétaire du sort exclusif : " + spell_key)
			exclusive[spell_key] = key
	check(advanced.size() == 48 and exclusive.size() == 144, "48 vocations, 144 sorts exclusifs")

	for row in rows("voies_talents.txt", 7):
		check(ways.has(row[0] + "/" + row[1]), "rang de voie connu : " + row[3])
		if not row[6].is_empty():
			check(catalog.has(row[0] + "/" + row[6].get_slice("|", 0)), "variante de voie : " + row[3])
	for row in rows("classes_avancees_rangs.txt", 7):
		check(advanced.has(row[0] + "/" + row[1]), "rang avancé connu : " + row[3])
		if not row[6].is_empty():
			check(catalog.has(row[0] + "/" + row[6].get_slice("|", 0)), "variante avancée : " + row[3])
	print("Phase 5 catalog : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
