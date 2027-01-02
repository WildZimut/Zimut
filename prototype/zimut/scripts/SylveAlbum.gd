extends RefCounted
## Feuillet partagé par les succès et les trophées. Aucune migration : on relit
## les rencontres déjà enregistrées, en réunissant les variantes du même loup.
const ENTRIES := {
	"Araknéa": ["Groupes de la forêt", "Écartez les héros pour éviter de les prendre dans la même toile."],
	"Loup forestier": ["Meute de loups gris", "Protégez les héros isolés. Un passage étroit coupe l’encerclement."],
	"Dryade": ["Groupes de la forêt", "Éloignez les alliés blessés de sa portée."],
	"Tréant": ["Groupes de la forêt", "Profitez de sa faible mobilité pour attaquer à distance."],
	"Sanglier moussu": ["Tanière du sanglier", "Quittez la ligne annoncée et laissez un obstacle arrêter la charge."],
	"Brigand des pins": ["Embuscade sous les pins", "Séparez-le de son archer."],
	"Archer des pins": ["Embuscade sous les pins", "Rejoignez-le au contact ou utilisez les tonneaux comme abri."],
	"Golem de mousse": ["Aventure ISO · Sylve", "Évitez la croix annoncée par son séisme."],
	"Limon sylvestre": ["Aventure ISO · Sylve", "Gardez une attaque de zone et contournez les flaques."],
	"Sentinelle d'écorce": ["Aventure ISO · Sylve", "Brisez sa ligne de tir avec les obstacles."],
	"Tharok le Végétal": ["Dernière salle du donjon", "Quittez les cases rouges ou frappez directement Tharok pour briser ses racines."],
}

static func collect(data: Dictionary) -> Dictionary:
	var album := {}
	for label: String in data.get("bestiary",{}):
		var f: Variant = data.bestiary[label]
		if not f is Dictionary or f.get("nation","Forêt") != "Forêt":
			continue
		var key := label.trim_prefix("☠ BOSS ").trim_prefix("BOSS ")
		if key == "Loup gris":
			key = "Loup forestier"
		if not ENTRIES.has(key):
			continue
		var record: Dictionary = album.get(key,{"seen":0,"killed":0,"sprite":""})
		record.seen += maxi(0,int(f.get("seen",0)))
		record.killed += maxi(0,int(f.get("killed",0)))
		if record.sprite == "":
			record.sprite = String(f.get("sprite",""))
		album[key] = record
	return album


static func victories(album: Dictionary) -> int:
	var total := 0
	for entry: Dictionary in album.values():
		total += int(entry.killed > 0)
	return total


static func title(total: int) -> String:
	if total >= ENTRIES.size(): return "Couronne de la Sylve"
	if total >= 8: return "Gardien des clairières"
	if total >= 6: return "Pisteur des pins"
	if total >= 3: return "Éclaireur des bois"
	return "Apprenti naturaliste"
