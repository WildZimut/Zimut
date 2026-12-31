extends RefCounted
## Rencontres facultatives. Uniquement des valeurs JSON dans l'état Aventure.
## Le calendrier dépend des déplacements, jamais du nombre d'images affichées.
const KEY := "sylve_routes_v1"
const CARDS := {
	"harvest": ["Avant la pluie", "Le vent couche les épis. La maraîchère te demande une brassée de bois pour étayer son séchoir avant l’averse.", "Donner 2 bois · recevoir 1 tonique de vie"],
	"merchant": ["Le colporteur", "Le colporteur a gagné le village avant la pluie. Il lui reste un seul tonique dans sa sacoche.", "Acheter un tonique de vie · 25 or"],
	"wounded": ["La pisteuse blessée", "Une pisteuse s'est foulé la cheville. Elle cherche de quoi réparer son attelle et offre une prime.", "Donner 1 cuir · recevoir 18 or"],
	"pack": ["La meute nocturne", "Des loups rôdent près du troupeau. Des empreintes fraîches indiquent un détour sûr. Le berger promet un gris-gris si tu le guides.", "Guider le berger · recevoir un gris-gris"],
}

static func draw(night: bool, last: String, rng: RandomNumberGenerator) -> String:
	var pool := ["merchant", "wounded"]
	if night:
		pool.append("pack")
	pool.erase(last)
	return pool[rng.randi_range(0, pool.size() - 1)]

static func current(adv: Dictionary, night: bool) -> String:
	if adv.get("zone", "") != "foret_sylve":
		return ""
	var logbook: Dictionary = adv.get(KEY, {})
	var id := String(logbook.get("active", ""))
	if not CARDS.has(id) or (id == "pack" and not night) or int(adv.get("moves", 0)) >= int(logbook.get("until", 0)):
		return ""
	return id

static func advance(adv: Dictionary, cell: Vector2i, night: bool, rng: RandomNumberGenerator, villages: Array = []) -> String:
	if adv.get("zone", "") != "foret_sylve" or not current(adv, night).is_empty():
		return ""
	var n := int(adv.get("moves", 0))
	var book: Dictionary = adv.get(KEY, {})
	if n < int(book.get("next", 9)):
		return ""
	# Ne pas distribuer de rencontres en faisant des allers-retours sur deux cases.
	var sector := "%d,%d" % [cell.x >> 3, cell.y >> 3]
	if book.get("sector", "") == sector:
		return ""
	var id := draw(night, String(book.get("last", "")), rng)
	if book.get("last", "") != "harvest":
		for village: Vector2i in villages:
			if cell.distance_squared_to(village) <= 49:
				if rng.randf() < 0.5:
					id = "harvest"
				break
	book.merge({"last": id, "active": id, "sector": sector, "until": n + 10, "next": n + rng.randi_range(18, 30),
		"offered": int(book.get("offered", 0)) + 1}, true)
	adv[KEY] = book
	return id

static func affordable(save: Dictionary, id: String) -> bool:
	match id:
		"harvest": return int(save.get("resources", {}).get("Bois", 0)) >= 2
		"merchant": return int(save.get("gold", 0)) >= 25
		"wounded": return int(save.get("resources", {}).get("Cuir", 0)) > 0
		"pack": return true
	return false

static func resolve(save: Dictionary, adv: Dictionary, id: String, accept: bool, night: bool, pm: Node) -> String:
	if id.is_empty() or current(adv, night) != id:
		return "La rencontre est terminée."
	if accept and not affordable(save, id):
		return "Il te manque de l’or ou du cuir."
	var book: Dictionary = adv[KEY]
	book.erase("active")
	if not accept:
		book.declined = int(book.get("declined", 0)) + 1
		return "Tu poursuis ton chemin."
	book.accepted = int(book.get("accepted", 0)) + 1
	match id:
		"harvest":
			save.resources.Bois = int(save.resources.Bois) - 2
			pm.add_consumable(save, "tonique_vita")
			return "Les gerbes sont au sec. La maraîchère t’offre un tonique de vie."
		"merchant":
			save.gold = int(save.gold) - 25
			pm.add_consumable(save, "tonique_vita")
			return "Le tonique de vie rejoint tes consommables."
		"wounded":
			save.resources.Cuir = int(save.resources.Cuir) - 1
			save.gold = int(save.get("gold", 0)) + 18
			return "La pisteuse rejoint le village. Tu gagnes 18 or."
		"pack":
			pm.add_consumable(save, "gris_gris")
			return "Le troupeau est à l’abri. Tu obtiens un gris-gris du butin."
	return ""
