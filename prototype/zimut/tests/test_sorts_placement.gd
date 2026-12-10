extends SceneTree
## test_sorts_placement.gd — Contrôle des étiquettes de placement de data/sorts.txt.
##
## Les contraintes de positionnement des sorts sont écrites dans la colonne « Effet » ([min n],
## [ligne], [croix], [diagonale], [zone …], [tir ami]) et lues par Combat.parse. Ce test garantit
## qu'aucune étiquette n'est mal orthographiée ou ignorée, que les portées minimales restent
## jouables (0 < min < portée), que les zones produisent bien le nombre de cases annoncé par leur
## forme, et que chaque famille de contrainte reste représentée dans les données.
##
## Lancement : godot --headless --path . -s tests/test_sorts_placement.gd

var fails: int = 0
var Combat = load("res://scripts/Combat.gd")

const TAG_RX := "^(?:combo .+ : bonus \\d+%|enchaînement après .+ : bonus \\d+%|min \\d+|guet(?: \\d+)?|terrain (?:glace|brule)|annonce|ligne|croix|diagonale|tir ami|zone (?:ligne|croix|anneau|losange|carre|carré|cone|cône)(?: \\d+)?)$"
const ZONE_SHAPES := {
	"ligne": "line", "croix": "cross", "anneau": "ring",
	"losange": "diamond", "carre": "square_side", "carré": "square_side",
	"cone": "cone", "cône": "cone",
}

var _tag_rx := RegEx.new()
var _bracket_rx := RegEx.new()
var _min_rx := RegEx.new()
var _zone_rx := RegEx.new()


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_tag_rx.compile(TAG_RX)
	_bracket_rx.compile("\\[([^\\]]*)\\]")
	_min_rx.compile("\\[min (\\d+)\\]")
	_zone_rx.compile("\\[zone ([a-zé]+)(?: (\\d+))?\\]")
	_boot.call_deferred()


## Nombre de cases attendu pour une forme, sur une case centrale d'un grand plateau.
static func _expected_cells(shape: String, r: int) -> int:
	match shape:
		"line":
			return r
		"ring":
			return 4 * r
		"cross":
			return 1 + 4 * r
		"diamond":
			return 1 + 2 * r * (r + 1)
		"square_side":
			return r * r
		"cone":                 # éventail plein : largeur 2.min(d, r − d) + 1 à la distance d
			var total: int = 0
			for d: int in range(1, r + 1):
				total += 2 * mini(d, r - d) + 1
			return total
	return (2 * r + 1) * (2 * r + 1)


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var guard: int = 0
	while gm.get_spells_data().is_empty() and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées (%d lignes)" % gm.get_spells_data().size())

	var tagged := {"min": 0, "shape": 0, "ff": 0}
	var zone_used := {"line": 0, "cross": 0, "ring": 0, "diamond": 0, "square_side": 0, "cone": 0}
	var bad: Array[String] = []
	var nb_spells: int = 0
	for classe: String in pm.class_names():
		for s: Dictionary in gm._build_spells(classe, 100):
			nb_spells += 1
			var effect: String = String(s.get("effect", ""))
			var low: String = effect.to_lower()
			var rng: int = int(s.get("range", 0))
			var p: Dictionary = Combat.parse(s)
			var who: String = "%s/%s" % [classe, String(s.get("name", "?"))]

			for m: RegExMatch in _bracket_rx.search_all(effect):
				var raw: String = m.get_string(1)
				if _tag_rx.search(raw.to_lower()) == null:
					bad.append("%s : étiquette inconnue [%s]" % [who, raw])

			var mm: RegExMatch = _min_rx.search(low)
			if mm != null:
				tagged["min"] += 1
				var want: int = mini(int(mm.get_string(1)), maxi(0, rng - 1))
				if int(p["min_range"]) != want:
					bad.append("%s : portée minimale %d attendue, %d lue" % [who, want, int(p["min_range"])])
				if want <= 0 or want >= rng:
					bad.append("%s : portée minimale %d inutilisable (portée %d)" % [who, want, rng])

			if low.contains("[ligne]") or low.contains("[croix]") or low.contains("[diagonale]"):
				tagged["shape"] += 1
				var shape: String = String(p["cast_shape"])
				if not (shape in ["line", "cross", "diag"]):
					bad.append("%s : contrainte de ligne non lue (%s)" % [who, shape])

			if low.contains("[tir ami]"):
				tagged["ff"] += 1
				if not bool(p["friendly_fire"]):
					bad.append("%s : [tir ami] non lu" % who)
				if String(p["kind"]) != "attack":
					bad.append("%s : [tir ami] sur un sort qui n'attaque pas" % who)

			var mz: RegExMatch = _zone_rx.search(low)
			if mz != null:
				var zshape: String = String(ZONE_SHAPES.get(mz.get_string(1), ""))
				var zr: int = int(mz.get_string(2)) if mz.get_string(2) != "" else 1
				if zshape == "":
					bad.append("%s : forme de zone inconnue « %s »" % [who, mz.get_string(1)])
					continue
				zone_used[zshape] = int(zone_used[zshape]) + 1
				if String(p["aoe"]) != "zone" or String(p["zone_shape"]) != zshape or int(p["zone_r"]) != zr:
					bad.append("%s : zone [%s %d] mal lue (aoe=%s, forme=%s, taille=%d)" % [who, mz.get_string(1), zr, String(p["aoe"]), String(p["zone_shape"]), int(p["zone_r"])])
					continue
				var cells: int = Combat.zone_cells(Vector2i(40, 40), zr, zshape, 81).size()
				if cells != _expected_cells(zshape, zr):
					bad.append("%s : zone %s %d -> %d cases au lieu de %d" % [who, zshape, zr, cells, _expected_cells(zshape, zr)])

			if effect.contains("["):
				var d: String = Combat.describe(s)
				if d.contains("["):
					bad.append("%s : étiquette laissée dans la description (%s)" % [who, d])
				if int(p["min_range"]) > 1 and not d.contains("Portée minimale"):
					bad.append("%s : portée minimale absente de la description" % who)
				if bool(p["friendly_fire"]) and not d.contains("alliés"):
					bad.append("%s : tir ami absent de la description" % who)

	for b: String in bad:
		print("  - ", b)
	check(bad.is_empty(), "toutes les étiquettes sont comprises (%d problème(s))" % bad.size())
	check(nb_spells > 250, "tous les sorts des 10 classes parcourus (%d sorts)" % nb_spells)

	print("  · sorts à portée minimale : %d · tirs en ligne/croix : %d · tirs amis : %d" % [
		int(tagged["min"]), int(tagged["shape"]), int(tagged["ff"])])
	check(int(tagged["min"]) >= 15, "portées minimales présentes (%d)" % int(tagged["min"]))
	check(int(tagged["shape"]) >= 10, "contraintes de ligne/croix présentes (%d)" % int(tagged["shape"]))
	check(int(tagged["ff"]) >= 8, "tirs amis réservés aux gros sorts (%d)" % int(tagged["ff"]))
	for sh: String in zone_used.keys():
		check(int(zone_used[sh]) > 0, "forme de zone utilisée : %s (%d sorts)" % [sh, int(zone_used[sh])])

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
