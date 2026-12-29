extends RefCounted
## Les coordonnées sont celles des repères de la Sylve ISO. Ni POI ni objectif de quête.
const KEY := "sylve_traces_v1"
const SPOTS := {
	"spring": [Vector2i(8, 8), "Une plume bleue flotte à la Source claire.", "Cherche une plume à la Source claire."],
	"den": [Vector2i(8, 15), "Une griffe a marqué l’entrée de la Tanière.", "Examine les traces près de la Tanière du sanglier."],
	"glade": [Vector2i(15, 18), "Les lucioles dessinent un cercle.", "Observe la Clairière des lucioles."],
}
const CHEST := Vector2i(3, 2)

static func hint(adv: Dictionary) -> String:
	if adv.get("zone") != "foret_sylve":
		return ""
	var book: Dictionary = adv.get(KEY, {})
	if book.get("opened", false):
		return "Collection de la Sylve · " + String(book.get("entry", "Plume du sous-bois"))
	for id: String in SPOTS:
		if not book.has(id):
			return String(SPOTS[id][2])
	return "Les trois traces mènent au Cercle des pierres chantantes."

static func visit(save: Dictionary, adv: Dictionary, cell: Vector2i, night: bool) -> String:
	if adv.get("zone") != "foret_sylve":
		return ""
	var book: Dictionary = adv.get(KEY, {})
	if book.get("opened", false):
		return ""
	var found := 0
	for id: String in SPOTS:
		if book.has(id):
			found += 1
	if found == SPOTS.size() and CHEST.distance_squared_to(cell) <= 2:
		book.opened = true
		book.entry = "Plume de lune" if night else "Plume du sous-bois"
		save.gold = int(save.get("gold", 0)) + 35
		return "Coffre des pierres · +35 or · " + hint(adv)
	for id: String in SPOTS:
		var at: Vector2i = SPOTS[id][0]
		if not book.has(id) and at.distance_squared_to(cell) <= 2:
			book[id] = true
			adv[KEY] = book
			return "%d/3 · %s %s" % [found + 1, SPOTS[id][1], hint(adv)]
	return ""
