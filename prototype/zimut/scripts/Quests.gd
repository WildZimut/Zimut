class_name Quests
## Quests.gd — PNJ des villages et quêtes du mode Aventure (vue Iso, première version).
##
## Logique pure (aucun rendu), sur le dictionnaire d'état Aventure `adv` de la sauvegarde :
##   adv["quests"][id] = {st, have, need, base}   id = "<zone>:<pnj>:<étape>"
##       st : "active" (en cours) · "ready" (objectif atteint, à rendre) · "done" (récompense versée)
##   adv["quest_news"]  = messages à afficher au retour sur la carte (quête prête après un combat…)
##
## Chaque carte a un PNJ par village (AdventureTerrain : 3 villages par grande carte) — plus Aldric le
## druide près de l'arrivée dans la Sylve. Chaque PNJ propose une petite chaîne de quêtes (une à la fois) :
##   chasse       : vaincre N groupes de monstres sur la carte (compté à la victoire, ProgressionManager)
##   lieux        : explorer N lieux de plus sur la carte (compté sur la progression de la carte)
##   trouvailles  : ramasser N trouvailles de plus sur la carte
##   message      : aller parler à un autre PNJ de la carte (la quête se rend chez lui)
## Les PNJ et les quêtes sont déduits de la carte (rien d'autre n'est sauvegardé que l'état ci-dessus) :
## on peut enrichir les textes ou ajouter des types sans casser les sauvegardes.

const HUNT := "chasse"
const EXPLORE := "lieux"
const FIND := "trouvailles"
const MESSAGE := "message"

## Modèles 3D des PNJ (clés de Hero3D.CLASS_MODEL), tirés par carte.
const MODELS := ["Druide", "Mage", "Chasseur", "Heal", "Géomancien", "Invocateur", "Tank", "Sylvain", "Assassin", "Artificier"]

## Noms de villages et de PNJ par Nation (biome de la carte).
const VILLAGES := {
	"Forêt": ["Clairmousse", "Bois-Fendu", "Val-aux-Fougères", "Ruisseau-Libre", "Fond-Combe"],
	"Brasier": ["Braiseval", "Forge-Rouge", "Cendrelune", "Cendreloup", "Pierrache"],
	"Brumes": ["Roselière", "Brumefond", "Pont-aux-Saules", "Mare-aux-Brises", "Gué-du-Brouillard"],
	"Montagne": ["Givrecol", "Roc-Blanc", "Haute-Combe", "Col-du-Givre", "Refuge-Haute"],
	"Vents": ["Ventvif", "Plume-Haute", "Tour-des-Brises", "Platevent", "Hautes-Herbes"],
	"Ombres": ["Noirval", "Croix-Pâle", "Sombreclos", "Croix-Noire", "Val-Mort"],
	"Désert": ["Oasis-Clair", "Sablerouge", "Puits-d'Ambre", "Oasis-du-Soir", "Roche-Sèche"],
	"Marées": ["Port-Écume", "Anse-Grise", "Récif-Doré", "Cap-des-Mouettes", "Banc-de-Sable"],
	"Cristaux": ["Prismeau", "Géode-Basse", "Lucerne", "Éclat-Rose", "Faille-Bleue"],
	"Rouages": ["Engrenage", "Valve-Neuve", "Soudure", "Piston-Vieux", "Bielle-Rouge"],
	"Arènes": ["Lice-Haute", "Porte-des-Braves", "Gradins-d'Or", "Sable-Rouge", "Forum-Vieux"],
	"Aimants": ["Pôle-Nord", "Puits-Ferreux", "Rail-Bleu", "Boussole", "Limaille-Basse"],
}
const NAMES := {
	"Forêt": ["Maëlle la cueilleuse", "Fenwick le bûcheron", "Ysolde l'herboriste", "Rowan le pisteur", "Elara la bergère"],
	"Brasier": ["Brann le forgeron", "Sélène des cendres", "Ignace le souffleur", "Vulca la fondeuse", "Pyr le veilleur"],
	"Brumes": ["Odile la passeuse", "Gaspard le pêcheur", "Nérée la guérisseuse", "Thibaut le vannier", "Léna la fileuse"],
	"Montagne": ["Torvald le guide", "Elka la trappeuse", "Halvar le mineur", "Sigrid la forgeronne", "Bror le sonneur"],
	"Vents": ["Zéphyrine la vigie", "Aloïs le cerf-voliste", "Brise l'archère", "Nora la girouette", "Cassian le meunier"],
	"Ombres": ["Mortimer le fossoyeur", "Lys la veilleuse", "Corvin le lettré", "Vesper la gardienne", "Anselme le porteur"],
	"Désert": ["Sahel le caravanier", "Amira la sourcière", "Kader le marchand", "Zohra la conteuse", "Nadir le pisteur"],
	"Marées": ["Marin le calfat", "Perle la plongeuse", "Ancre le vieux loup", "Teko le gabier", "Lise la saleuse"],
	"Cristaux": ["Opaline la tailleuse", "Quartz le prospecteur", "Iris la lanterne", "Fulgur le polisseur", "Ambre la réflectrice"],
	"Rouages": ["Gédéon le mécano", "Bielle l'inventrice", "Rivet l'apprenti", "Clovis le graisseur", "Manivelle la soudeuse"],
	"Arènes": ["Aurelia la laniste", "Brutus le vétéran", "Cassia la conductrice de char", "Decimus le crieur", "Livia la guérisseuse"],
	"Aimants": ["Ferrand le contremaître", "Ondine la sourcière", "Galène la prospectrice", "Hector le boutefeu", "Mina la cartographe"],
}
## Ce que l'on chasse, pour les textes (par Nation).
const FOES := {
	"Forêt": "les meutes de la forêt", "Brasier": "les bêtes de lave", "Brumes": "les rôdeurs des marais",
	"Montagne": "les trolls des cols", "Vents": "les pillards du plateau", "Ombres": "les morts sans repos",
	"Désert": "les fauves des dunes", "Marées": "les écumeurs de la côte", "Cristaux": "les créatures des galeries",
	"Rouages": "les automates détraqués", "Arènes": "les gladiateurs renégats", "Aimants": "les golems de minerai",
}

## Chaînes de quêtes : par rang de PNJ (rang 0 = premier village…), liste d'étapes {kind, n}.
## Pour « message », n = rang du PNJ destinataire (décalage dans la liste des PNJ de la carte).
const CHAINS := [
	[{"kind": HUNT, "n": 2}, {"kind": MESSAGE, "n": 1}, {"kind": HUNT, "n": 4}],
	[{"kind": EXPLORE, "n": 2}, {"kind": FIND, "n": 2}, {"kind": MESSAGE, "n": 1}],
	[{"kind": FIND, "n": 2}, {"kind": HUNT, "n": 3}, {"kind": EXPLORE, "n": 3}],
	[{"kind": EXPLORE, "n": 3}, {"kind": HUNT, "n": 2}, {"kind": MESSAGE, "n": 2}],
	[{"kind": FIND, "n": 3}, {"kind": MESSAGE, "n": 3}, {"kind": HUNT, "n": 3}],
]
## Aldric (Sylve) : quêtes d'initiation.
const ALDRIC_CHAIN := [{"kind": HUNT, "n": 1}, {"kind": MESSAGE, "n": 1}, {"kind": FIND, "n": 1}]
const ALDRIC_ID := "aldric"

## Passe 02 (07) : PNJ des intérieurs — un artisan par bâtisse visitable (forge, herboristerie,
## boulangerie, boutique), qui donne ou reçoit des quêtes comme les autres PNJ (une chaîne active
## à la fois, gérée par Quests.current). Les achats/ventes restent hors de ce chantier.
const INTERIOR_NPCS := {
	"forge": {"name": "Bram, forgeron", "model": "Tank"},
	"herboristerie": {"name": "Isolde, herboriste", "model": "Géomancien"},
	"boulangerie": {"name": "Nola, boulangère", "model": "Sylvain"},
	"boutique": {"name": "Vidal, marchand", "model": "Artificier"},
}


static func _biome_key(biome: String) -> String:
	return biome if VILLAGES.has(biome) else "Forêt"


## PNJ d'une carte : [{id, name, model, village, village_name, chain}] ; `village` = case du centre du village.
## Le PNJ d'un village se tient à côté de ce centre (la case exacte est choisie par la scène).
## Passe 02 (07) : `terrain` optionnel — quand il est fourni, un artisan de quête s'ajoute pour
## chaque intérieur visitable (même tirage déterministe que les intérieurs ouverts, ancré au seuil).
static func npcs_of(zone: String, biome: String, villages: Array, start: Vector2i, terrain: Dictionary = {}) -> Array:
	var out: Array = []
	var bk: String = _biome_key(biome)
	if zone == "foret_sylve":
		out.append({"id": ALDRIC_ID, "name": "Aldric, druide de la Sylve", "model": "Druide", "village": start,
			"village_name": "", "chain": ALDRIC_CHAIN})
	var h: int = absi(hash(zone))
	for i: int in range(mini(villages.size(), 5)):
		var mi: int = (h + i * 3) % MODELS.size()
		if zone == "foret_sylve" and String(MODELS[mi]) == "Druide":
			mi = (mi + 1) % MODELS.size()
		out.append({"id": "v%d" % i, "name": String(NAMES[bk][i]), "model": String(MODELS[mi]),
			"village": villages[i], "village_name": String(VILLAGES[bk][i]), "chain": CHAINS[i % CHAINS.size()]})
	if not terrain.is_empty():
		for d: Dictionary in AdvIsoInterior.interior_doors(terrain):
			var def: Dictionary = INTERIOR_NPCS.get(String(d["interior"]), {})
			if def.is_empty():
				continue
			# id unique par bâtisse (plusieurs villages peuvent offrir le même atelier) :
			# deux artisans distincts ne partagent jamais une chaîne de quêtes.
			var vi: int = villages.find(d["village"])
			var iid: String = String(d["interior"])
			out.append({"id": "int_%s_%d" % [iid, vi], "name": String(def["name"]), "model": String(def["model"]),
				"village": d["door"], "village_name": AdvIsoInterior.title(iid),
				"chain": CHAINS[out.size() % CHAINS.size()], "interior": iid})
	return out


static func qid(zone: String, npc_id: String, step: int) -> String:
	return "%s:%s:%d" % [zone, npc_id, step]


static func _all(adv: Dictionary) -> Dictionary:
	if not adv.has("quests") or not (adv["quests"] is Dictionary):
		adv["quests"] = {}
	return adv["quests"]


static func state_of(adv: Dictionary, id: String) -> Dictionary:
	return (adv.get("quests", {}) as Dictionary).get(id, {})


## PNJ destinataire d'une étape « message » ({} si aucun).
static func message_target(npcs: Array, giver_index: int, step_def: Dictionary) -> Dictionary:
	if npcs.size() < 2:
		return {}
	var j: int = (giver_index + int(step_def.get("n", 1))) % npcs.size()
	if j == giver_index:
		j = (j + 1) % npcs.size()
	return npcs[j]


## Description complète d'une étape : {id, npc, npc_index, step, kind, need, title, text, target}.
static func describe(zone: String, biome: String, npcs: Array, index: int, step: int) -> Dictionary:
	var npc: Dictionary = npcs[index]
	var chain: Array = npc["chain"]
	if step < 0 or step >= chain.size():
		return {}
	var sd: Dictionary = chain[step]
	var kind: String = String(sd["kind"])
	var q: Dictionary = {"id": qid(zone, String(npc["id"]), step), "npc": String(npc["id"]), "npc_index": index,
		"step": step, "kind": kind, "need": int(sd.get("n", 1)), "zone": zone}
	var foes: String = String(FOES.get(_biome_key(biome), "les monstres"))
	match kind:
		HUNT:
			q["title"] = "Chasse : %d groupe%s" % [q["need"], "s" if int(q["need"]) > 1 else ""]
			q["text"] = "%s s'approchent trop du village. Repoussez %d groupe%s de monstres sur cette carte." % [
				foes.left(1).to_upper() + foes.substr(1), q["need"], "s" if int(q["need"]) > 1 else ""]
		EXPLORE:
			q["title"] = "Éclaireur : %d lieux" % q["need"]
			q["text"] = "Personne n'ose s'aventurer loin d'ici. Explorez %d lieux de la carte et racontez-moi." % q["need"]
		FIND:
			q["title"] = "Trouvailles : %d" % q["need"]
			q["text"] = "Des choses précieuses traînent dans les herbes. Ramassez %d trouvailles sur la carte." % q["need"]
		MESSAGE:
			var tg: Dictionary = message_target(npcs, index, sd)
			if tg.is_empty():
				q["kind"] = HUNT
				q["need"] = 2
				q["title"] = "Chasse : 2 groupes"
				q["text"] = "Repoussez 2 groupes de monstres sur cette carte."
			else:
				q["need"] = 1
				q["target"] = String(tg["id"])
				var where: String = (" à %s" % String(tg["village_name"])) if String(tg.get("village_name", "")) != "" else ""
				q["title"] = "Message pour %s" % _short(String(tg["name"]))
				q["text"] = "Portez ce pli à %s%s. C'est important !" % [String(tg["name"]), where]
	return q


static func _short(n: String) -> String:
	var parts: PackedStringArray = n.split(" ", false)
	return parts[0].trim_suffix(",") if parts.size() > 0 else n


## Étape courante d'un PNJ : la première non rendue ; {} si la chaîne est finie.
## Ajoute "st" : "offer" (à proposer) · "active" · "ready".
static func current(adv: Dictionary, zone: String, biome: String, npcs: Array, index: int) -> Dictionary:
	var chain: Array = npcs[index]["chain"]
	for step: int in range(chain.size()):
		var q: Dictionary = describe(zone, biome, npcs, index, step)
		var s: Dictionary = state_of(adv, String(q["id"]))
		var st: String = String(s.get("st", "offer"))
		if st == "done":
			continue
		q["st"] = st
		q["have"] = int(s.get("have", 0))
		if s.has("need"):
			q["need"] = int(s["need"])
		return q
	return {}


## Compteurs de la carte utiles aux quêtes : {"pois": lieux faits, "pois_total", "finds", "finds_total"}.
static func accept(adv: Dictionary, q: Dictionary, counts: Dictionary) -> Dictionary:
	var need: int = int(q["need"])
	var base: int = 0
	match String(q["kind"]):
		EXPLORE:
			base = int(counts.get("pois", 0))
			need = mini(need, maxi(0, int(counts.get("pois_total", 0)) - base))
		FIND:
			base = int(counts.get("finds", 0))
			need = mini(need, maxi(0, int(counts.get("finds_total", 0)) - base))
	var s: Dictionary = {"st": "active", "have": 0, "need": maxi(need, 0), "base": base,
		"kind": String(q["kind"]), "title": String(q.get("title", ""))}
	if need <= 0:
		s["st"] = "ready"        # plus rien à explorer / ramasser : la quête est offerte
	_all(adv)[String(q["id"])] = s
	return s


## Y a-t-il une quête « lieux » ou « trouvailles » en cours sur la carte (qui demande les compteurs) ?
static func needs_counts(adv: Dictionary, zone: String) -> bool:
	for id: String in (adv.get("quests", {}) as Dictionary).keys():
		var s: Dictionary = adv["quests"][id]
		if id.begins_with(zone + ":") and String(s.get("st", "")) == "active" and String(s.get("kind", "")) in [EXPLORE, FIND]:
			return true
	return false


## Met à jour les quêtes « lieux » et « trouvailles » de la carte. Retourne les ids devenus prêts.
static func refresh(adv: Dictionary, zone: String, counts: Dictionary) -> Array:
	var ready: Array = []
	var all: Dictionary = _all(adv)
	for id: String in all.keys():
		if not id.begins_with(zone + ":"):
			continue
		var s: Dictionary = all[id]
		if String(s.get("st", "")) != "active" or not s.has("base"):
			continue
		var kind: String = String(s.get("kind", ""))
		var key: String = "pois" if kind == EXPLORE else ("finds" if kind == FIND else "")
		if key == "":
			continue
		s["have"] = clampi(int(counts.get(key, 0)) - int(s["base"]), 0, int(s["need"]))
		if int(s["have"]) >= int(s["need"]):
			s["st"] = "ready"
			ready.append(id)
	return ready


## Une victoire contre un groupe de la carte : avance les quêtes de chasse actives. Retourne les ids prêts.
static func on_mob_defeated(adv: Dictionary, zone: String) -> Array:
	var ready: Array = []
	var all: Dictionary = _all(adv)
	for id: String in all.keys():
		if not id.begins_with(zone + ":"):
			continue
		var s: Dictionary = all[id]
		if String(s.get("st", "")) != "active" or String(s.get("kind", "")) != HUNT:
			continue
		s["have"] = int(s.get("have", 0)) + 1
		if int(s["have"]) >= int(s["need"]):
			s["st"] = "ready"
			ready.append(id)
			var news: Array = adv.get("quest_news", [])
			news.append("📜 Quête accomplie : %s — retournez voir qui vous l'a confiée." % String(s.get("title", "chasse")))
			adv["quest_news"] = news
	return ready


## Messages en attente (vidés).
static func take_news(adv: Dictionary) -> Array:
	var n: Array = adv.get("quest_news", [])
	adv.erase("quest_news")
	return n


## Récompense d'une étape (or + XP), selon le niveau de la carte et l'étape.
static func reward(q: Dictionary, level: int) -> Dictionary:
	var lvl: int = maxi(1, level)
	var mult: float = 1.0 + 0.35 * float(int(q.get("step", 0)))
	if String(q.get("kind", "")) == MESSAGE:
		mult *= 0.7
	return {"gold": roundi(float(20 + 5 * lvl) * mult), "xp": roundi(float(30 + 10 * lvl) * mult)}


## Marque la quête comme rendue. Retourne la récompense à verser (le versement est fait par l'appelant).
static func complete(adv: Dictionary, q: Dictionary, level: int) -> Dictionary:
	var s: Dictionary = _all(adv).get(String(q["id"]), {})
	s["st"] = "done"
	s["have"] = int(s.get("need", q.get("need", 1)))
	_all(adv)[String(q["id"])] = s
	return reward(q, level)


## Quêtes en cours ou prêtes de la carte, pour le suivi à l'écran : [{title, have, need, st, npc_name}].
static func tracked(adv: Dictionary, zone: String, biome: String, npcs: Array) -> Array:
	var out: Array = []
	for i: int in range(npcs.size()):
		var q: Dictionary = current(adv, zone, biome, npcs, i)
		if q.is_empty() or String(q["st"]) == "offer":
			continue
		q["npc_name"] = String(npcs[i]["name"])
		out.append(q)
	return out


## Index du PNJ chez qui une quête « message » active se rend (-1 si aucune vers ce PNJ).
static func delivery_for(adv: Dictionary, zone: String, biome: String, npcs: Array, target_id: String) -> Dictionary:
	for i: int in range(npcs.size()):
		var q: Dictionary = current(adv, zone, biome, npcs, i)
		if not q.is_empty() and String(q["kind"]) == MESSAGE and String(q["st"]) == "active" and String(q.get("target", "")) == target_id:
			return q
	return {}


## Marque à afficher au-dessus d'un PNJ (convention de Charlie, étendue à toutes les Nations) :
## "?" (quête à proposer), "!" (remise attendue : objectif atteint chez le donneur hors message,
## ou destinataire d'un message/remise en attente), "…" (quête en cours chez lui, y compris pli
## à porter), "" (rien, chaîne terminée). La remise (delivery_for) reste prioritaire sur l'état
## propre du PNJ.
static func mark_for(adv: Dictionary, zone: String, biome: String, npcs: Array, index: int) -> String:
	if not delivery_for(adv, zone, biome, npcs, String(npcs[index]["id"])).is_empty():
		return "!"
	var q: Dictionary = current(adv, zone, biome, npcs, index)
	if q.is_empty():
		return ""
	match String(q["st"]):
		"offer":
			return "?"
		"ready":
			return "!" if String(q["kind"]) != MESSAGE else "…"
		_:
			return "…"
