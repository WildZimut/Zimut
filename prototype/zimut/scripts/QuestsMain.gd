class_name QuestsMain
## QuestsMain.gd — Quêtes principales de Zimut (chaîne narrative, débloquée au niveau joueur 10).
##
## Logique pure (aucun rendu), comme Quests.gd. Les données vivent dans data/quetes_principales.json
## (nations, PNJ, quêtes, dialogues, récompenses) ; l'état dans la sauvegarde :
##   adv["main_quests"][zone] = {idx, st, have, items, pity, choice, spawned, acts}
##       idx   : index de la quête courante dans la chaîne (0-based) — ne recule jamais ;
##       st    : "offer" (à prendre) · "active" (en cours) · "ready" (à rendre) ;
##       have  : progrès des objectifs chasse / rapport ;
##       items : objets de quête possédés {id: n} ;
##       pity  : combats depuis le dernier butin d'objet de quête (garde-fou anti-blocage) ;
##       choice: option choisie pour une quête « choix » ;
##       spawned: l'élite de la quête courante est posée sur la carte ;
##       acts  : actes déjà annoncés par Gultur (décoratif).
## Chaîne strictement ordonnée, une quête principale active à la fois ; récompense versée une seule
## fois (turn_in). Anciennes sauvegardes : clé absente → chaîne non commencée, aucun effet.
## Marques dorées : "?" à prendre, "!" remise attendue (convention des marqueurs, rubrique séparée).

const DATA_PATH := "res://data/quetes_principales.json"
const STATE_KEY := "main_quests"
const UNLOCK_FALLBACK := 10
const FETCH_DROP_CHANCE := 0.5   # objet de quête « rapport » : chance par victoire sur la carte
const FETCH_PITY := 4            # …et garanti au bout de FETCH_PITY victoires sans butin

static var _data: Dictionary = {}


static func _load() -> Dictionary:
	if not _data.is_empty():
		return _data
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_data = parsed
	return _data


static func unlock_level(zone: String = "") -> int:
	if zone != "":
		var nat: Dictionary = _nation(zone)
		if not nat.is_empty() and nat.has("unlock_level"):
			return int(nat["unlock_level"])
	return int(_load().get("unlock_level", UNLOCK_FALLBACK))


## La chaîne est-elle débloquée pour cette sauvegarde (niveau joueur) ?
## Le seuil est celui de la nation (Sylve 10, Brasier 13) ou celui du fichier.
## Passe 03 : le niveau JOUEUR est data["player"]["level"] (V47, plafond des héros) — le seuil
## suivait save["level"], qui est la frontière de difficulté (moyenne des héros de l'équipe +
## victoires) : les quêtes s'ouvraient au niveau des HÉROS. Anciennes sauvegardes : migrées par
## HeroUnlock (niveau joueur = niveau du meilleur héros) ; le repli sur save["level"] ne sert
## qu'aux appels de test sans "player".
static func unlocked(save: Dictionary, zone: String = "") -> bool:
	var pl: int = int((save.get("player", {}) as Dictionary).get("level", 0))
	if pl > 0:
		return pl >= unlock_level(zone)
	return int(save.get("level", 1)) >= unlock_level(zone)


## La chaîne a-t-elle été démarrée dans au moins une nation ?
## Lecture strictement non mutante : contrairement à current(), cette fonction ne crée ni
## main_quests ni l'entrée d'une nation. Une simple consultation du journal ne doit donc jamais
## faire disparaître l'invitation à commencer.
static func started(adv: Dictionary) -> bool:
	var all: Variant = adv.get(STATE_KEY, {})
	if not all is Dictionary:
		return false
	for zone: Variant in (all as Dictionary).keys():
		var raw: Variant = (all as Dictionary)[zone]
		if not raw is Dictionary:
			continue
		var state: Dictionary = raw as Dictionary
		if int(state.get("idx", 0)) > 0 or String(state.get("st", "offer")) != "offer":
			return true
	return false


static func _nation(zone: String) -> Dictionary:
	for n: Dictionary in (_load().get("nations", []) as Array):
		if String(n.get("zone", "")) == zone:
			return n
	return {}


static func _quests(zone: String) -> Array:
	return _nation(zone).get("quetes", []) as Array


## {id, nom, modele, village(Vector2i), lieu} — PNJ de quêtes principales de la carte.
static func npcs_of(zone: String, villages: Array) -> Array:
	var nat: Dictionary = _nation(zone)
	if nat.is_empty():
		return []
	var out: Array = []
	for d: Dictionary in (nat.get("pnjs", []) as Array):
		var cell: Vector2i
		var lieu: String = String(d.get("lieu", ""))
		if d.has("cell"):
			var c: Array = d["cell"] as Array
			cell = Vector2i(int(c[0]), int(c[1]))
		else:
			var vi: int = int(d.get("village", 0))
			if vi < villages.size():
				cell = villages[vi] as Vector2i
			else:
				cell = (villages[0] as Vector2i) if not villages.is_empty() else Vector2i.ZERO
		out.append({"id": String(d["id"]), "name": String(d["nom"]), "model": String(d.get("modele", "Mage")),
			"village": cell, "village_name": lieu})
	return out


static func npc_by_id(zone: String, npc_id: String) -> Dictionary:
	for d: Dictionary in npcs_of(zone, []):
		if String(d["id"]) == npc_id:
			return d
	return {}


## Définition complète d'une nation de la chaîne (titre, PNJ, quêtes, annonces).
static func nation_def(zone: String) -> Dictionary:
	return _nation(zone)


## Progression lisible de la quête (suivi à l'écran, journal).
static func progress_text(q: Dictionary) -> String:
	var giver: Dictionary = q.get("giver_def", {}) as Dictionary
	match String(q.get("st", "")):
		"offer":
			return "chez %s" % Quests._short(String(giver.get("name", "?")))
		"ready":
			return "✓ à rendre à %s" % Quests._short(String(giver.get("name", "?")))
	match String(q.get("kind", "")):
		"hunt", "fetch":
			return "%d/%d" % [int(q.get("have", 0)), int(q.get("n", 1))]
		"elite":
			return "Élite : %s" % String(q.get("elite_nom", "?"))
		"explore":
			return "explorer %s" % String(q.get("lieu_nom", "?"))
		"dungeon":
			return "donjon de la Nation" if int(q.get("palier", 0)) >= 5 else "donjon palier %d" % int(q.get("palier", 0))
		"choice":
			return "parler à %s" % Quests._short(String(giver.get("name", "?")))
		"talk":
			return "voir %s" % Quests._short(String(npc_by_id(String(q.get("zone", "")), String(q.get("cible", ""))).get("name", "?")))
	return "en cours"


# ── État ─────────────────────────────────────────────────────────────────────────────

static func _st(adv: Dictionary, zone: String) -> Dictionary:
	if not adv.has(STATE_KEY) or not (adv[STATE_KEY] is Dictionary):
		adv[STATE_KEY] = {}
	var all: Dictionary = adv[STATE_KEY]
	if not all.has(zone) or not (all[zone] is Dictionary):
		all[zone] = {"idx": 0, "st": "offer", "have": 0, "items": {}, "pity": 0, "choice": "", "spawned": false, "acts": []}
	return all[zone]


## La quête courante, avec son état : {def..., st, have, need, giver_def} — {} si chaîne finie
## ou verrouillée (niveau joueur insuffisant).
static func current(adv: Dictionary, zone: String, save: Dictionary = {}) -> Dictionary:
	if not save.is_empty() and not unlocked(save, zone):
		return {}
	var s: Dictionary = _st(adv, zone)
	var qs: Array = _quests(zone)
	var idx: int = int(s.get("idx", 0))
	if idx < 0 or idx >= qs.size():
		return {}
	var q: Dictionary = qs[idx]
	q = q.duplicate(true)
	q["st"] = String(s.get("st", "offer"))
	q["have"] = int(s.get("have", 0))
	q["need"] = int(q.get("n", 1))
	q["items"] = (s.get("items", {}) as Dictionary).duplicate()
	# Quête « rapport » : la progression vit dans les objets de quête, pas dans have
	# (le journal et les barres lisent have — sans ceci, le suivi reste figé à 0/N).
	if String(q.get("kind", "")) == "fetch":
		q["have"] = mini(int((q["items"] as Dictionary).get(String(q.get("objet", "")), 0)), int(q["need"]))
	q["index"] = idx
	q["zone"] = zone
	q["main"] = true
	q["giver_def"] = npc_by_id(zone, String(q.get("donneur", "")))
	return q


## Marque dorée d'un PNJ de quête principale : "?" à prendre, "!" remise attendue, "…" en cours, "" rien.
static func mark_for(adv: Dictionary, zone: String, npc_id: String, save: Dictionary = {}) -> String:
	if not save.is_empty() and not unlocked(save, zone):
		return ""
	var q: Dictionary = current(adv, zone)
	if q.is_empty():
		return ""
	var giver: String = String(q.get("donneur", ""))
	var target: String = String(q.get("cible", ""))
	match String(q["st"]):
		"offer":
			return "?" if npc_id == giver else ""
		"active":
			match String(q.get("kind", "")):
				"talk", "choice":
					return "!" if npc_id == target else ""
				"fetch":
					if npc_id == giver and int((q["items"] as Dictionary).get(String(q.get("objet", "")), 0)) >= int(q.get("n", 1)):
						return "!"
					return "…" if npc_id == giver else ""
				# chasse, exploration, élite, donjon : l'objectif est ailleurs — le donneur
				# porte « … » pour qu'aucun PNJ de quête ne reste sans marque.
				_:
					return "…" if npc_id == giver else ""
		"ready":
			return "!" if npc_id == giver else ""
	return ""


static func accept(adv: Dictionary, zone: String, already_done: bool = false) -> Dictionary:
	var s: Dictionary = _st(adv, zone)
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(s["st"]) != "offer":
		return q
	s["st"] = "active"
	s["have"] = 0
	s["pity"] = 0
	# Lieu déjà exploré / donjon déjà terminé : la quête est d'emblée prête (jamais de blocage).
	if already_done:
		_set_ready(adv, zone, q)
		return q
	# Objet de quête déjà transmis par la quête précédente (butin garanti) : prêt d'emblée.
	var items: Dictionary = s.get("items", {}) as Dictionary
	if String(q.get("kind", "")) == "fetch" and int(items.get(String(q.get("objet", "")), 0)) >= int(q.get("n", 1)):
		_set_ready(adv, zone, q)
	return q


## Marque la quête courante prête (si elle est active) et retourne son id, "" sinon.
static func _set_ready(adv: Dictionary, zone: String, q: Dictionary) -> String:
	var s: Dictionary = _st(adv, zone)
	if String(s.get("st", "")) != "active":
		return ""
	s["st"] = "ready"
	var news: Array = adv.get("quest_news", [])
	news.append("✦ Quête principale accomplie : %s — retournez voir %s." % [String(q.get("titre", "")),
		Quests._short(String(npc_by_id(zone, String(q.get("donneur", ""))).get("name", "qui vous l'a confiée")))])
	adv["quest_news"] = news
	return String(q["id"])


## Choix de dialogue d'une quête « choix » (option : index dans q["choix"]). Retourne l'id rendu prêt.
static func make_choice(adv: Dictionary, zone: String, option: int) -> String:
	var s: Dictionary = _st(adv, zone)
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "active" or String(q.get("kind", "")) != "choice":
		return ""
	s["choice"] = maxi(0, option)
	return _set_ready(adv, zone, q)


## Conversation avec un PNJ : avance « parler » (la cible a été vue). Retourne l'id rendu prêt.
static func on_talk(adv: Dictionary, zone: String, npc_id: String) -> String:
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "active":
		return ""
	match String(q.get("kind", "")):
		"talk":
			if npc_id == String(q.get("cible", "")) and npc_id != String(q.get("donneur", "")):
				return _set_ready(adv, zone, q)
	return ""


## Un lieu a été exploré (POI complété) sur la carte.
static func on_poi_completed(adv: Dictionary, zone: String, key: String) -> String:
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "active" or String(q.get("kind", "")) != "explore":
		return ""
	if key == String(q.get("lieu_cle", "")):
		return _set_ready(adv, zone, q)
	return ""


## Un donjon a été rendu (clé « Forêt#2 » ou « Forêt »).
static func on_dungeon_cleared(adv: Dictionary, key: String) -> String:
	var nation: String = Dungeons.base(key)
	var tier: int = Dungeons.tier(key)
	for n: Dictionary in (_load().get("nations", []) as Array):
		if String(n.get("biome", "")) != nation:
			continue
		var z: String = String(n.get("zone", ""))
		var q: Dictionary = current(adv, z)
		if q.is_empty() or String(q["st"]) != "active" or String(q.get("kind", "")) != "dungeon":
			continue
		if tier == int(q.get("palier", 0)):
			return _set_ready(adv, z, q)
	return ""


## Une victoire sur la carte (groupe vaincu `gone`) : chasse, élite, butin de rapport.
static func on_mob_defeated(adv: Dictionary, zone: String, gone: Dictionary) -> String:
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "active":
		return ""
	var s: Dictionary = _st(adv, zone)
	match String(q.get("kind", "")):
		"hunt":
			s["have"] = int(s.get("have", 0)) + 1
			if int(s["have"]) >= int(q.get("n", 1)):
				return _set_ready(adv, zone, q)
		"elite":
			if String(gone.get("quest_elite", "")) == String(q.get("elite", "")):
				return _set_ready(adv, zone, q)
		"fetch":
			var oid: String = String(q.get("objet", ""))
			var need: int = int(q.get("n", 1))
			var items: Dictionary = s.get("items", {}) as Dictionary
			# Butin déjà réuni (transmis par une quête précédente) : prêt.
			if int(items.get(oid, 0)) >= need:
				return _set_ready(adv, zone, q)
			var pity: int = int(s.get("pity", 0)) + 1
			# Butin déterministe (un groupe sur deux) + garde-fou : garanti au bout de FETCH_PITY victoires.
			if int(items.get(oid, 0)) < need and (int(gone.get("id", 0)) % 2 == 0 or pity >= FETCH_PITY):
				items[oid] = int(items.get(oid, 0)) + 1
				pity = 0
				var news: Array = adv.get("quest_news", [])
				news.append("✦ Objet de quête : %s (%d/%d)." % [String(q.get("objet_nom", oid)),
					int(items[oid]), need])
				adv["quest_news"] = news
				s["items"] = items
				if int(items[oid]) >= need:
					return _set_ready(adv, zone, q)
			s["pity"] = pity
	return ""


## L'élite à poser sur la carte pour la quête courante ({} si aucune) : groupe de type « élite »
## marqué quest_elite — posé par la scène via AdventureMobs.place, puis rendu par mobs().
static func elite_to_spawn(adv: Dictionary, zone: String) -> Dictionary:
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "active" or String(q.get("kind", "")) != "elite":
		return {}
	var s: Dictionary = _st(adv, zone)
	if bool(s.get("spawned", false)):
		return {}
	var cell: Array = q.get("cell", [0, 0]) as Array
	return {"level": maxi(1, int(q.get("niveau", 12))), "count": 1, "elite": true,
		"quest_elite": String(q.get("elite", "")), "quest_name": String(q.get("elite_nom", "")),
		"cell": Vector2i(int(cell[0]), int(cell[1]))}


## Rend la quête courante : état fait, quête suivante proposée, butin de quête consommé.
static func turn_in(adv: Dictionary, zone: String) -> Dictionary:
	var s: Dictionary = _st(adv, zone)
	var q: Dictionary = current(adv, zone)
	if q.is_empty() or String(q["st"]) != "ready":
		return {}
	var loot: Dictionary = (q.get("butin", {}) as Dictionary).duplicate()
	var items: Dictionary = s.get("items", {}) as Dictionary
	items.erase(String(q.get("objet", "")))
	s["items"] = items
	s["spawned"] = false
	s["have"] = 0
	s["pity"] = 0
	s["idx"] = int(s.get("idx", 0)) + 1
	s["st"] = "offer"
	s.erase("choice")
	# Butin garanti transmis par la quête rendue (ex. la Clé-de-sève du Bûcheron).
	var grants: Dictionary = q.get("grants", {}) as Dictionary
	if not grants.is_empty():
		var gitems: Dictionary = s.get("items", {}) as Dictionary
		gitems[String(grants.get("objet", ""))] = int(grants.get("n", 1))
		s["items"] = gitems
	# Acte suivant non annoncé (Gultur, décoratif) : la scène lira acts_pending.
	var qs: Array = _quests(zone)
	var out: Dictionary = {"gold": int(q.get("or", 0)), "xp": int(q.get("xp", 0)),
		"item": (loot.get("item", {}) as Dictionary).duplicate(), "consommables": loot.get("consommables", []),
		"fin_dacte": bool(q.get("fin_dacte", false)), "titre": String(q.get("titre", ""))}
	return out


## Déblocage non encore annoncé (l'annonce Gultur est décorative : la quête reste jouable sans elle).
static func unlock_pending(save: Dictionary, adv: Dictionary, zone: String = "") -> bool:
	return unlocked(save, zone) and not bool(adv.get("main_unlock_seen", false))


## Pose l'élite de quête près de sa case (recherche en spirale d'une case libre, déterministe
## côté appelant via son rng). Retourne true si posée — l'appelant persiste alors.
static func place_elite(adv: Dictionary, zone: String, elite: Dictionary, hero: Vector2i,
		rng: RandomNumberGenerator) -> bool:
	var near: Vector2i = elite["cell"] as Vector2i
	var g: Dictionary = {"id": int(adv.get("mob_seq", 0)) + 1, "x": 0, "y": 0,
		"level": int(elite["level"]), "count": 1, "elite": true,
		"quest_elite": String(elite["quest_elite"]), "quest_name": String(elite.get("quest_name", ""))}
	for r: int in range(0, 9):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := near + Vector2i(dx, dy)
				if not AdventureTerrain.walkable(zone, c):
					continue
				if not AdventureMobs._free(adv, zone, c, hero):
					continue
				g["x"] = c.x
				g["y"] = c.y
				adv["mob_seq"] = g["id"]
				AdventureMobs.groups(adv, zone).append(g)
				var s: Dictionary = _st(adv, zone)
				s["spawned"] = true
				return true
	return false


## Le prochain acte à annoncer (Gultur, décoratif) : {} si rien à annoncer.
static func act_to_announce(adv: Dictionary, zone: String) -> Dictionary:
	var q: Dictionary = current(adv, zone)
	if q.is_empty():
		return {}
	var act: int = int(q.get("acte", 1))
	var nat: Dictionary = _nation(zone)
	var acts: Array = nat.get("actes", []) as Array
	if act < 1 or act > acts.size():
		return {}
	var annonce: Array = (acts[act - 1] as Dictionary).get("annonce", []) as Array
	if annonce.is_empty():
		return {}   # acte 1 : le déblocage parle déjà
	var s: Dictionary = _st(adv, zone)
	if (s.get("acts", []) as Array).has(act):
		return {}
	return {"acte": act, "annonce": annonce}


static func mark_act_announced(adv: Dictionary, zone: String, act: int) -> void:
	var s: Dictionary = _st(adv, zone)
	var acts: Array = s.get("acts", []) as Array
	if not acts.has(act):
		acts.append(act)
	s["acts"] = acts
