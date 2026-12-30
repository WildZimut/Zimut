extends Node
## AdventureManager.gd — Logique du mode Aventure (aucun rendu).
##
## État, déplacement, brouillard de guerre, interactions des POI et ponts
## inter-modes (révélation de villes pour la Conquête). Le rendu vit dans
## AdventureMapUI.gd ; le catalogue officiel (zones, POI, énigmes) est dans
## ProgressionManager (ADVENTURE_ZONES / ADVENTURE_POIS / ADVENTURE_PUZZLES).
##
## La progression reste dans la sauvegarde commune partagée avec le mode
## Tactique et le mode Conquête (roster, XP, inventaire, forge).

signal message(text: String)
signal poi_completed(key: String)
signal zone_changed(zone_id: String)
signal cities_revealed(city_ids: Array)

const KIND_COMBAT := "combat"
const KIND_CHEST := "chest"
const KIND_PUZZLE := "puzzle"
const KIND_CAMP := "camp"
const KIND_REVEAL := "reveal"
const KIND_EXIT := "exit"

var save: Dictionary = {}
var slot: int = -1
var state: Dictionary = {}

func _ready() -> void:
	_mob_rng.randomize()
	load_state(GameManager.active_save, GameManager.active_slot)

## Charge l'état Aventure depuis une sauvegarde (ou l'initialise).
func load_state(data: Dictionary, slot_no: int) -> void:
	save = data
	slot = slot_no
	if save.is_empty() or slot < 0:
		state = {}
		return
	state = ProgressionManager.adventure_state(save)
	save["campaign_mode"] = "adventure"
	_repair_after_resize()
	# Rattraper une exploration déjà validée avant la correction des clés de lieu.
	var q := QuestsMain.current(state, zone_id(), save)
	if q.get("kind") == "explore" and q.get("st") == "active":
		var cell_key := String(q.get("lieu_cle", ""))
		if ProgressionManager.adventure_location_completed(state, zone_id(), cell_key):
			QuestsMain.on_poi_completed(state, zone_id(), cell_key)
	persist()

## V47 : une carte agrandie (ou au contour modifié) peut avoir déplacé des obstacles / cases vides ;
## un héros ou un groupe d'une ancienne sauvegarde ne doit pas se retrouver coincé sur l'une d'elles.
func _repair_after_resize() -> void:
	var zid: String = zone_id()
	_prune_board_fog(zid)
	if not AdventureTerrain.walkable(zid, hero_pos()):
		var st: Vector2i = AdventureTerrain.zone_terrain(zid)["start"]
		state["hero_pos"] = [st.x, st.y]
	var list: Array = AdventureMobs.groups(state, zid)
	for i: int in range(list.size() - 1, -1, -1):
		if not AdventureTerrain.walkable(zid, AdventureMobs.pos_of(list[i])):
			list.remove_at(i)

## V117 : la Sylve n'a que des planches (toujours révélées) : les cases « découvertes » qu'une ancienne
## sauvegarde y a accumulées ne servent plus et alourdissaient chaque sauvegarde (écrite à chaque pas).
## On en garde une seule (une liste vide relancerait la « première visite »).
func _prune_board_fog(zid: String) -> void:
	if BoardArt.def(zid).is_empty() or not BoardArt.is_diorama(zid):
		return
	var arr: Array = state.get("discovered", [])
	var prefix: String = zid + ","
	var kept: Array = []
	for k: Variant in arr:
		if not String(k).begins_with(prefix):
			kept.append(k)
	if kept.size() == arr.size():
		return
	if kept.is_empty():
		var h: Vector2i = hero_pos()
		kept.append("%s,%d,%d" % [zid, h.x, h.y])
	state["discovered"] = kept

## Zone courante du héros.
func zone_id() -> String:
	return String(state.get("zone", "foret_sylve"))

## Métadonnées de la zone courante.
func zone_meta() -> Dictionary:
	return ProgressionManager.adventure_zone_meta(zone_id())

## Nom affichable de la zone courante.
func zone_name() -> String:
	return ProgressionManager.adventure_zone_name(zone_id())

## Biome de la zone courante (rendu + combats).
func zone_biome() -> String:
	return ProgressionManager.adventure_zone_biome(zone_id())

## Dimensions de la grille de la zone courante.
func zone_size() -> Vector2i:
	if not BoardArt.def(zone_id()).is_empty():
		return BoardArt.size(zone_id())
	var s: Array = zone_meta().get("size", [14, 10])
	return Vector2i(int(s[0]), int(s[1]))

## Position du héros sur la grille.
func hero_pos() -> Vector2i:
	var p: Array = state.get("hero_pos", [1, 3])
	return Vector2i(int(p[0]), int(p[1]))

## Nombre de pas parcourus (zone et mode confondus).
func moves() -> int:
	return int(state.get("moves", 0))

## POI à une position de la zone courante ({} si aucun).
func poi_at(pos: Vector2i) -> Dictionary:
	return ProgressionManager.adventure_poi(zone_id(), pos)

## V104 : portail vers la Nation suivante (lieu « exit » marqué "portal").
func is_portal(poi: Dictionary) -> bool:
	return String(poi.get("kind", "")) == KIND_EXIT and bool(poi.get("portal", false))

## Portail scellé ? Retourne le premier donjon de la Nation encore à terminer ({} si ouvert ou si ce n'est
## pas un portail). V142 : il faut avoir terminé TOUS les donjons de la Nation, pas seulement le final.
func portal_lock(poi: Dictionary) -> Dictionary:
	if not is_portal(poi):
		return {}
	var nation: String = String(poi.get("requires", ""))
	if nation == "" or (state.get("zones_unlocked", []) as Array).has(String(poi.get("to", ""))):
		return {}
	var left: Array[String] = ProgressionManager.adventure_dungeons_left(state, zone_id())
	if left.is_empty():
		return {}
	var pois: Dictionary = ProgressionManager.adventure_zone_pois(zone_id())
	for k: String in pois.keys():
		if String(pois[k].get("name", "")) == left[0] and Dungeons.is_dungeon(pois[k]):
			var out: Dictionary = (pois[k] as Dictionary).duplicate()
			out["left"] = left
			return out
	return {"name": left[0], "left": left}

## V103 : donjon verrouillé ? Retourne le donjon à terminer d'abord ({} si ouvert ou si ce n'est pas un donjon).
func dungeon_lock(poi: Dictionary) -> Dictionary:
	if not Dungeons.is_dungeon(poi):
		return {}
	return Dungeons.locked_by(state, ProgressionManager.adventure_zone_pois(zone_id()), String(poi["guardian"]))

## Clé de sauvegarde d'un POI : "zone,x,y".
func poi_key(pos: Vector2i) -> String:
	return ProgressionManager.adventure_poi_key(zone_id(), pos)

## Le POI à cette position est-il déjà complété ?
func poi_done(pos: Vector2i) -> bool:
	# V43 : un donjon de Nation se refait autant de fois qu'on veut : jamais « terminé »
	var here: Dictionary = poi_at(pos)
	# V133 : toute sortie (portail, sentier de retour) se reprend à volonté. Avant, un sentier de retour
	# devenait « terminé » après un premier passage et ne répondait plus.
	if Dungeons.is_dungeon(here) or is_portal(here) or String(here.get("kind", "")) == KIND_EXIT:
		return false
	return ProgressionManager.adventure_poi_completed(state, poi_key(pos))

## Déplacement possible : case adjacente (4 directions), dans la grille, sans obstacle.
func can_move_to(pos: Vector2i) -> bool:
	var h := hero_pos()
	var size := zone_size()
	if pos.x < 0 or pos.y < 0 or pos.x >= size.x or pos.y >= size.y:
		return false
	if not AdventureTerrain.walkable(zone_id(), pos):
		return false
	if not AdventureMobs.at(state, zone_id(), pos).is_empty():
		return false
	if not AdventureTerrain.can_step(zone_id(), h, pos):
		return false          # V106 : falaise entre deux étages
	return absi(pos.x - h.x) + absi(pos.y - h.y) == 1

## Chemin jusqu'à une case découverte (déplacement par appui) : [] si impossible.
## On ne traverse ni le brouillard ni un camp ennemi non vaincu (sauf s'il est la destination).
func path_to(target: Vector2i) -> Array[Vector2i]:
	if not cell_discovered(target):
		return []
	var blocked: Dictionary = {}
	var size := zone_size()
	# V117 : une planche n'a pas de brouillard — inutile de passer ses 20 000 cases en revue
	if BoardArt.def(zone_id()).is_empty():
		for y: int in range(size.y):
			for x: int in range(size.x):
				var c := Vector2i(x, y)
				if not cell_discovered(c):
					blocked[c] = true
	for k: String in ProgressionManager.adventure_zone_pois(zone_id()).keys():
		var pos := AdventureTerrain.parse(k)
		var poi: Dictionary = ProgressionManager.adventure_zone_pois(zone_id())[k]
		# Les combats ordinaires non terminés bloquent le passage, mais restent
		# atteignables comme destination. Les donjons sont des portes : on peut les
		# traverser pour rejoindre les secteurs situés derrière eux.
		if String(poi.get("kind", "")) == KIND_COMBAT and not Dungeons.is_dungeon(poi) and not poi_done(pos) and pos != target:
			blocked[pos] = true
	# On ne franchit une porte que si c'est la destination choisie.
	for g: Vector2i in gates().keys():
		blocked[g] = true
	# Les groupes de monstres barrent le passage (on les affronte en les touchant).
	for mp: Vector2i in AdventureMobs.occupied(state, zone_id()).keys():
		blocked[mp] = true
	# V139 : chemin redressé — des lignes droites plutôt qu'un zigzag irrégulier
	return AdventureTerrain.straighten_path(zone_id(), hero_pos(), AdventureTerrain.find_path(zone_id(), hero_pos(), target, blocked), blocked)


## ── Portes vers les cartes voisines (monde en grille façon Dofus Touch) ──
## { Vector2i case : {"dir", "to"} } pour la carte courante.
func gates() -> Dictionary:
	return ProgressionManager.adventure_gates(zone_id())

## Porte sur cette case ({} sinon), enrichie de open / reason / name / level / biome / visited.
func gate_at(pos: Vector2i) -> Dictionary:
	var g: Dictionary = gates().get(pos, {})
	if g.is_empty():
		return {}
	var out: Dictionary = g.duplicate()
	var to: String = String(g["to"])
	out["open"] = ProgressionManager.adventure_gate_open(state, zone_id(), to)
	out["reason"] = ProgressionManager.adventure_gate_lock_reason(state, zone_id(), to)
	out["name"] = ProgressionManager.adventure_zone_name(to)
	out["level"] = ProgressionManager.adventure_zone_level(to)
	out["biome"] = ProgressionManager.adventure_zone_biome(to)
	out["visited"] = (state.get("zones_unlocked", []) as Array).has(to)
	out.merge(ProgressionManager.adventure_climb_info(zone_id(), to))
	return out

## Franchit la porte de cette case : true si le héros a changé de carte.
func cross_gate(pos: Vector2i) -> bool:
	var g: Dictionary = gates().get(pos, {})
	if g.is_empty() or hero_pos() != pos:
		return false
	if not ProgressionManager.adventure_cross(state, String(g["dir"])):
		return false
	state["steps_since_event"] = 0
	persist()
	zone_changed.emit(zone_id())
	return true

## Cartes visitées (voyage rapide depuis la mini-carte).
func visited_zones() -> Array:
	return (state.get("zones_unlocked", ["foret_sylve"]) as Array).duplicate()

## Classe qui incarne l'explorateur (une classe de l'équipe).
func hero_class() -> String:
	var team: Array[String] = []
	for m: Dictionary in save.get("team", []):
		team.append(String(m.get("classe", "")))
	var c: String = String(state.get("hero_class", ""))
	if c == "" or (not team.is_empty() and not team.has(c)):
		c = team[0] if not team.is_empty() else "Chasseur"
		state["hero_class"] = c
	return c

func set_hero_class(classe: String) -> void:
	state["hero_class"] = classe
	persist()

## Avancement de la zone courante : { done, total, fog (0-1 révélé) }.
func zone_progress() -> Dictionary:
	var pois: Dictionary = ProgressionManager.adventure_zone_pois(zone_id())
	var done: int = 0
	var total: int = 0
	for k: String in pois.keys():
		if String(pois[k].get("kind", "")) == KIND_CAMP or is_portal(pois[k]):
			continue
		total += 1
		if Dungeons.is_dungeon(pois[k]):
			# maîtrise : un donjon compte comme fait dès qu'il a été terminé une fois
			if Dungeons.clears(state, String(pois[k]["guardian"])) > 0:
				done += 1
		elif poi_done(AdventureTerrain.parse(k)):
			done += 1
	var size := zone_size()
	if not BoardArt.def(zone_id()).is_empty():
		return {"done": done, "total": total, "fog": 1.0}     # V117 : planche toujours révélée (pas de boucle sur 20 000 cases)
	var seen: int = 0
	for y: int in range(size.y):
		for x: int in range(size.x):
			if cell_discovered(Vector2i(x, y)):
				seen += 1
	return {"done": done, "total": total, "fog": float(seen) / float(maxi(1, size.x * size.y))}

## Déplace le héros d'une case : pas + brouillard de guerre révélé autour
## de la nouvelle position. Retourne les clés fraîchement découvertes.
func move_hero(pos: Vector2i) -> Array:
	if not can_move_to(pos):
		return []
	var fresh: Array = ProgressionManager.adventure_move(state, pos)
	persist_soon()
	return fresh

## Trouvailles cachées : herbes, bourses, reliques à ramasser en explorant.
func find_at(pos: Vector2i) -> String:
	return String(AdventureTerrain.finds_of(zone_id()).get(pos, ""))

func find_taken(pos: Vector2i) -> bool:
	return (state.get("finds", []) as Array).has("%s,%d,%d" % [zone_id(), pos.x, pos.y])

## Ramasse la trouvaille de la case (si elle existe et n'est pas déjà prise) ; {} sinon.
func collect_find(pos: Vector2i) -> Dictionary:
	var kind: String = find_at(pos)
	if kind == "" or find_taken(pos):
		return {}
	var taken: Array = state.get("finds", [])
	taken.append("%s,%d,%d" % [zone_id(), pos.x, pos.y])
	state["finds"] = taken
	var lvl: int = ProgressionManager.adventure_zone_level(zone_id())
	var out: Dictionary = {"kind": kind}
	match kind:
		"herb":
			var res_name: String = String(ProgressionManager.CONQUEST_BIOME_RESOURCE.get(zone_biome(), Nations.resource_of(zone_biome())))
			var res: Dictionary = {res_name: 2 + lvl / 12}
			ProgressionManager.add_resources(save, res)
			out["text"] = "Récolte : +%d %s" % [int(res[res_name]), res_name]
		"gold":
			var gold: int = 20 + 3 * lvl
			save["gold"] = int(save.get("gold", 0)) + gold
			out["text"] = "Bourse trouvée : +%d or" % gold
		_:
			var xp: int = int(ProgressionManager.ADVENTURE_BASE_XP * 0.4)
			award_exploration_xp(xp)
			out["text"] = "Relique ancienne : +%d XP" % xp
	persist()
	return out

## { found, total } des trouvailles de la zone courante.
func finds_progress() -> Dictionary:
	var all: Dictionary = AdventureTerrain.finds_of(zone_id())
	var n: int = 0
	for p: Vector2i in all.keys():
		if find_taken(p):
			n += 1
	return {"found": n, "total": all.size()}

## Une case est-elle hors brouillard dans la zone courante ?
func cell_discovered(pos: Vector2i) -> bool:
	if not BoardArt.def(zone_id()).is_empty():
		return true         # V83 : la planche est toujours visible en entier (pas de brouillard)
	# V47 : appelée pour chaque case à chaque image (cartes jusqu'à 22 × 16) : on indexe la liste
	# des cases découvertes dans un Dictionary (recalculé seulement quand la liste change).
	var arr: Array = state.get("discovered", [])
	var last: String = String(arr.back()) if not arr.is_empty() else ""
	if arr.size() != _disc_count or last != _disc_last:
		_disc_set = {}
		for k: Variant in arr:
			_disc_set[String(k)] = true
		_disc_count = arr.size()
		_disc_last = last
	return _disc_set.has("%s,%d,%d" % [String(state.get("zone", "foret_sylve")), pos.x, pos.y])

var _disc_set: Dictionary = {}
var _disc_count: int = -1
var _disc_last: String = ""

## Interaction avec le POI sous le héros. Retourne une commande décrivant
## ce que l'UI doit faire : { "action": ... } — la logique de récompense
## est ici, le rendu reste dans l'UI.
func interact() -> Dictionary:
	var pos := hero_pos()
	var poi := poi_at(pos)
	if poi.is_empty() or poi_done(pos):
		return {"action": "nothing"}
	var key := poi_key(pos)
	match String(poi.get("kind", "")):
		KIND_PUZZLE:
			var puzzle: Dictionary = ProgressionManager.ADVENTURE_PUZZLES.get(key, {})
			if puzzle.is_empty():
				return {"action": "nothing"}
			return {"action": "puzzle", "key": key, "puzzle": puzzle.duplicate(true)}
		KIND_CHEST:
			var looted: Array = open_chest(key, int(poi.get("level", 10)))
			return {"action": "chest", "loots": looted}
		KIND_CAMP:
			var xp: int = rest_at_camp(key)
			return {"action": "camp", "key": key, "xp": xp}
		KIND_REVEAL:
			var cities: Array = complete_poi(key, KIND_REVEAL)
			var names: Array = []
			for c: String in cities:
				names.append(ProgressionManager.conquest_city_name(c))
			return {"action": "reveal", "cities": cities, "names": names}
		KIND_COMBAT:
			state["pending_challenge"] = key
			state["pending_name"] = String(poi.get("name", "Défi"))
			persist()
			return {"action": "combat", "key": key, "poi": poi.duplicate(true)}
		KIND_EXIT:
			var lock: Dictionary = portal_lock(poi)
			if not lock.is_empty():
				return {"action": "portal_locked", "lock": lock, "poi": poi.duplicate(true)}
			return {"action": "exit", "key": key, "portal": is_portal(poi), "poi": poi.duplicate(true)}
		_:
			return {"action": "nothing"}

## Valide la réponse d'une énigme : récompense et complétion si correcte.
func solve_puzzle(key: String, answer: String) -> bool:
	var puzzle: Dictionary = ProgressionManager.ADVENTURE_PUZZLES.get(key, {})
	if puzzle.is_empty() or ProgressionManager.adventure_poi_completed(state, key):
		return false
	if not ProgressionManager.adventure_answer_matches(puzzle, answer):
		return false
	award_exploration_xp(int(ProgressionManager.ADVENTURE_BASE_XP * 2))
	complete_poi(key, KIND_PUZZLE)
	return true

## Énigmes de réflexion (runes, dalles) : l'interface fait jouer la partie et
## confirme la réussite ici. Même récompense qu'une énigme + une ressource bonus.
func complete_puzzle(key: String) -> Dictionary:
	var puzzle: Dictionary = ProgressionManager.ADVENTURE_PUZZLES.get(key, {})
	if puzzle.is_empty() or ProgressionManager.adventure_poi_completed(state, key):
		return {}
	var xp: int = int(ProgressionManager.ADVENTURE_BASE_XP * 2)
	award_exploration_xp(xp)
	var res: Dictionary = {String(ProgressionManager.CONQUEST_BIOME_RESOURCE.get(zone_biome(), Nations.resource_of(zone_biome()))): 3}
	ProgressionManager.add_resources(save, res)
	complete_poi(key, KIND_PUZZLE)
	return {"xp": xp, "resources": res}

## Coffre : XP d'exploration + un objet de l'inventaire commun.
func open_chest(key: String, level: int) -> Array:
	# Garde-fou local : même un appel direct ne peut pas créditer deux fois le même coffre.
	if ProgressionManager.adventure_poi_completed(state, key):
		return []
	var drops: Array = ProgressionManager._roll_loots(maxi(1, level), false)
	var looted: Array = []
	if not drops.is_empty():
		save["inventory"].append(drops[0])
		looted.append(drops[0])
	award_exploration_xp(ProgressionManager.ADVENTURE_BASE_XP)
	complete_poi(key, KIND_CHEST)
	persist()
	return looted

## Camp (source claire) : petit boost d'XP d'exploration, de nouveau disponible
## après CAMP_REST_STEPS pas (avant : réutilisable à l'infini). Retourne l'XP gagnée (0 sinon).
const CAMP_REST_STEPS := 25
func rest_at_camp(key: String) -> int:
	var rests: Dictionary = state.get("camp_rest", {})
	if rests.has(key) and moves() < int(rests[key]) + CAMP_REST_STEPS:
		return 0
	rests[key] = moves()
	state["camp_rest"] = rests
	var xp: int = int(ProgressionManager.ADVENTURE_BASE_XP * 0.5)
	award_exploration_xp(xp)
	persist()
	return xp

## Pas restants avant de pouvoir se reposer de nouveau à ce camp (0 = disponible).
func camp_rest_wait(key: String) -> int:
	var rests: Dictionary = state.get("camp_rest", {})
	if not rests.has(key):
		return 0
	return maxi(0, int(rests[key]) + CAMP_REST_STEPS - moves())

## Sortie : débloque la/les zone(s) suivante(s) et affiche le sélecteur.
func take_exit(key: String) -> Array:
	var revealed: Array = complete_poi(key, KIND_EXIT)
	persist()
	return revealed

# ── Événements de route ─────────────────────────────────────────────────
## En se déplaçant sur une case sans lieu, le héros peut vivre un petit événement
## (au plus un toutes les EVENT_COOLDOWN cases) : cueillette, cachette, sage
## voyageur ou embuscade (combat facultatif au niveau de la zone).
const EVENT_CHANCE := 0.16
const EVENT_COOLDOWN := 3
const SAGE_LINES: Array = [
	"« Les belvédères ne mentent jamais : ce que vous y voyez, vos armées pourront le prendre. »",
	"« Le Roi Squelette dort sous le Donjon. Il ne se réveille que pour ceux qui tiennent tout Zimut. »",
	"« Une source claire guérit l'âme plus vite que la meilleure potion. »",
	"« Les Sylvains plantent un arbre à chaque soin. Les blessés guérissent à l'ombre de leurs branches. »",
	"« Les gobelins chassent la nuit, les loups au crépuscule, les squelettes… quand bon leur semble. »",
	"« Dans le désert, suivez les cairns : chaque pierre posée est une promesse de retour. »",
]

func roll_event(rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var since: int = int(state.get("steps_since_event", 99)) + 1
	state["steps_since_event"] = since
	if not poi_at(hero_pos()).is_empty() or since < EVENT_COOLDOWN or rng.randf() > EVENT_CHANCE:
		return {}
	state["steps_since_event"] = 0
	state["events_seen"] = int(state.get("events_seen", 0)) + 1
	var lvl: int = ProgressionManager.adventure_zone_level(zone_id())
	var r: float = rng.randf()
	var ev: Dictionary = {}
	if r < 0.32:
		var res_name: String = String(ProgressionManager.CONQUEST_BIOME_RESOURCE.get(zone_biome(), Nations.resource_of(zone_biome())))
		var res: Dictionary = {res_name: rng.randi_range(2, 4), "Cuir": rng.randi_range(0, 2)}
		ProgressionManager.add_resources(save, res)
		ev = {"kind": "forage", "title": "Cueillette", "text": "Au détour du sentier, vous récoltez de quoi nourrir la forge.", "resources": res}
	elif r < 0.55:
		var gold: int = 15 + 2 * lvl
		save["gold"] = int(save.get("gold", 0)) + gold
		ev = {"kind": "cache", "title": "Cachette", "text": "Une bourse oubliée sous une pierre plate.", "gold": gold}
	elif r < 0.72:
		var xp: int = int(ProgressionManager.ADVENTURE_BASE_XP * 0.5)
		award_exploration_xp(xp)
		ev = {"kind": "sage", "title": "Sage voyageur", "text": String(SAGE_LINES[rng.randi_range(0, SAGE_LINES.size() - 1)]), "xp": xp}
	else:
		# Les embuscades ont laissé la place aux groupes de monstres visibles sur la carte :
		# plus d'interruption surprise, une petite trouvaille à la place.
		var gold2: int = 8 + lvl
		save["gold"] = int(save.get("gold", 0)) + gold2
		ev = {"kind": "cache", "title": "Pièces éparses", "text": "Quelques pièces brillent entre deux pierres.", "gold": gold2}
	persist()
	return ev

## Combat contre un événement (ancien système d'embuscade, conservé pour les sauvegardes et tests).
func start_event_combat(ev: Dictionary) -> void:
	var p := hero_pos()
	state["pending_challenge"] = poi_key(p)
	state["pending_level"] = int(ev.get("level", ProgressionManager.adventure_zone_level(zone_id())))
	state["pending_name"] = String(ev.get("title", "Embuscade"))
	persist()

## Change de zone (si débloquée). Le héros repart du départ de la zone.
func enter_zone(next_zone: String) -> bool:
	if not ProgressionManager.adventure_enter_zone(state, next_zone):
		return false
	persist()
	zone_changed.emit(next_zone)
	return true

## Zones accessibles depuis l'UI (sélecteur de la carte).
func available_zones() -> Array:
	return ProgressionManager.adventure_available_zones(state)

## Niveau d'un défi de combat : celui du POI, sinon le niveau de l'équipe.
func challenge_level(poi: Dictionary = {}) -> int:
	return ProgressionManager.adventure_challenge_level(save, poi)

## Complète un POI et traite ses effets inter-modes (zones, villes Conquête).
func complete_poi(key: String, kind: String) -> Array:
	var revealed: Array = ProgressionManager.adventure_complete_poi(state, key, kind)
	persist()
	poi_completed.emit(key)
	if QuestsMain.on_poi_completed(state, zone_id(), key.trim_prefix(zone_id() + ",")) != "":
		persist()
	var city_ids: Array = []
	for r: String in revealed:
		if not String(r).begins_with("zone:"):
			city_ids.append(r)
	if not city_ids.is_empty():
		cities_revealed.emit(city_ids)
	return revealed

## XP d'exploration : même moteur que le reste du jeu (roster complet).
func award_exploration_xp(xp: int) -> void:
	ProgressionManager.award_xp(save, xp)
	persist()

## Le combat Aventure est résolu par ProgressionManager après la victoire
## tactique (pending_challenge) ; on expose ici le niveau/biome du défi.
func pending_challenge() -> String:
	return String(state.get("pending_challenge", ""))

# ── Groupes de monstres errants, contrats et maîtrise (V22) ─────────────
var _mob_rng := RandomNumberGenerator.new()

func mobs() -> Array:
	return AdventureMobs.groups(state, zone_id())

func mob_at(pos: Vector2i) -> Dictionary:
	return AdventureMobs.at(state, zone_id(), pos)

## Peuple la carte / fait réapparaître un groupe si le délai est écoulé. Retourne les ajouts.
func ensure_mobs() -> Array:
	if state.is_empty():
		return []
	var added: Array = AdventureMobs.ensure(state, zone_id(), hero_pos(), _mob_rng)
	if not added.is_empty():
		persist()
	_ensure_quest_elite()
	return added


func _ensure_quest_elite() -> void:
	var eg: Dictionary = QuestsMain.elite_to_spawn(state, zone_id())
	if eg.is_empty():
		return
	if QuestsMain.place_elite(state, zone_id(), eg, hero_pos(), _mob_rng):
		persist()

## Les groupes flânent après un pas du héros (le groupe visé ne bouge pas).
func wander_mobs(frozen_id: int = -1) -> Array:
	return AdventureMobs.wander(state, zone_id(), hero_pos(), _mob_rng, frozen_id)

## Prépare le combat Tactique contre un groupe (nombre d'ennemis et niveau du groupe).
func start_mob_combat(g: Dictionary) -> void:
	state["pending_challenge"] = AdventureMobs.challenge_key(zone_id(), int(g.get("id", -1)))
	state["pending_level"] = int(g.get("level", 1))
	state["pending_count"] = int(g.get("count", 3))
	state["pending_name"] = "Élite de quête : %s" % String(g.get("quest_name", "")) if String(g.get("quest_elite", "")) != "" else AdventureMobs.label(g, zone_biome())
	state["pending_boss"] = AdventureMobs.is_boss(g)     # V506 : combat de Gardien errant
	persist()

func contract() -> Dictionary:
	return AdventureMobs.contract(state, zone_id())

func contract_offer() -> Dictionary:
	return AdventureMobs.offer(state, zone_id())

func accept_contract() -> Dictionary:
	var c: Dictionary = AdventureMobs.accept(state, zone_id(), hero_pos(), _mob_rng)
	persist()
	return c

## Récompense de contrat versée lors du dernier combat (une seule fois).
func take_contract_reward() -> Dictionary:
	var r: Dictionary = state.get("last_contract", {})
	state.erase("last_contract")
	if not r.is_empty():
		persist()
	return r

# ── Quêtes des PNJ (Quests.gd) ─────────────────────────────────────────

## PNJ de la carte courante (déduits des villages de la carte).
func quest_npcs() -> Array:
	var t: Dictionary = AdventureTerrain.zone_terrain(zone_id())
	var out: Array = Quests.npcs_of(zone_id(), zone_biome(), t.get("villages", []), t.get("start", Vector2i.ZERO), t)
	# Quêtes principales (QuestsMain) : leurs PNJ portent une chaîne vide (pas de quêtes secondaires).
	for n: Dictionary in QuestsMain.npcs_of(zone_id(), t.get("villages", []) as Array):
		n["chain"] = []
		n["main"] = true
		out.append(n)
	return out


## Quête principale courante de la carte ({} si verrouillée ou chaîne terminée).
func main_quest() -> Dictionary:
	return QuestsMain.current(state, zone_id(), save)


func accept_main_quest() -> Dictionary:
	var q: Dictionary = QuestsMain.current(state, zone_id(), save)
	var done: bool = false
	match String(q.get("kind", "")):
		"explore":
			done = poi_done(AdventureTerrain.parse(String(q.get("lieu_cle", ""))))
		"dungeon":
			done = Dungeons.clears(state, Dungeons.tier_key(zone_biome(), int(q.get("palier", 5)))) > 0
	var r: Dictionary = QuestsMain.accept(state, zone_id(), done)
	persist()
	return r


## Rend la quête principale : or, XP et butin garantis, versés une seule fois.
func turn_in_main_quest() -> Dictionary:
	var r: Dictionary = QuestsMain.turn_in(state, zone_id())
	if r.is_empty():
		return {}
	save["gold"] = int(save.get("gold", 0)) + int(r["gold"])
	award_exploration_xp(int(r["xp"]))
	ProgressionManager.main_quest_loot(save, r)
	persist()
	return r


## Conversation : les objectifs « parler » avancent quand on ouvre la fenêtre du PNJ visé.
func talk_main_quest(npc_id: String) -> String:
	var r: String = QuestsMain.on_talk(state, zone_id(), npc_id)
	if r != "":
		persist()
	return r


## Choix de dialogue d'une quête « choix » (0 = première option).
func choose_main_quest(option: int) -> String:
	var r: String = QuestsMain.make_choice(state, zone_id(), option)
	if r != "":
		persist()
	return r

## Compteurs de la carte utilisés par les quêtes « lieux » et « trouvailles ».
func quest_counts() -> Dictionary:
	# lieux faits / total sans le calcul du brouillard de zone_progress (boucle sur toutes les cases)
	var pois: Dictionary = ProgressionManager.adventure_zone_pois(zone_id())
	var done: int = 0
	var total: int = 0
	for k: String in pois.keys():
		if String(pois[k].get("kind", "")) == KIND_CAMP or is_portal(pois[k]):
			continue
		total += 1
		if Dungeons.is_dungeon(pois[k]):
			if Dungeons.clears(state, String(pois[k]["guardian"])) > 0:
				done += 1
		elif poi_done(AdventureTerrain.parse(k)):
			done += 1
	var fp: Dictionary = finds_progress()
	return {"pois": done, "pois_total": total, "finds": int(fp["found"]), "finds_total": int(fp["total"])}

## Met à jour les quêtes d'exploration ; retourne les ids devenus prêts.
func refresh_quests() -> Array:
	# appelé à chaque case : les compteurs de la carte coûtent cher (~7 ms), on ne les calcule que s'il y a
	# une quête « lieux » ou « trouvailles » en cours sur cette carte
	if not Quests.needs_counts(state, zone_id()):
		return []
	var r: Array = Quests.refresh(state, zone_id(), quest_counts())
	if not r.is_empty():
		persist_soon()
	return r

func accept_quest(q: Dictionary) -> Dictionary:
	var s: Dictionary = Quests.accept(state, q, quest_counts())
	persist()
	return s

## Rend une quête : verse or et XP d'exploration ; retourne {gold, xp}.
func turn_in_quest(q: Dictionary) -> Dictionary:
	var r: Dictionary = Quests.complete(state, q, ProgressionManager.adventure_zone_level(zone_id()))
	save["gold"] = int(save.get("gold", 0)) + int(r["gold"])
	award_exploration_xp(int(r["xp"]))
	persist()
	return r

func is_mastered(zone: String = "") -> bool:
	return (state.get("mastered", []) as Array).has(zone if zone != "" else zone_id())

## Maîtrise de la carte : tous les lieux explorés et toutes les trouvailles ramassées.
## Verse la récompense unique et la retourne ({} si pas encore, ou déjà maîtrisée).
func check_mastery() -> Dictionary:
	if is_mastered():
		return {}
	var prog: Dictionary = zone_progress()
	var fp: Dictionary = finds_progress()
	if int(prog["done"]) < int(prog["total"]) or int(fp["found"]) < int(fp["total"]):
		return {}
	var r: Dictionary = ProgressionManager.adventure_mastery_reward(save, zone_id())
	persist()
	return r


## V119 : pendant la marche, la sauvegarde (JSON complet + copie de secours + relecture, à chaque pas)
## faisait saccader le déplacement sur téléphone. On la regroupe : une écriture 1,2 s après le dernier
## pas ; toute autre action (combat, coffre, sortie…) ou la sortie de l'écran écrit immédiatement.
const PERSIST_DELAY := 1.2
var _dirty: bool = false
var _dirty_gen: int = 0

func persist_soon() -> void:
	if save.is_empty() or slot < 0:
		return
	_dirty = true
	_dirty_gen += 1
	var gen: int = _dirty_gen
	if not is_inside_tree():
		persist()
		return
	get_tree().create_timer(PERSIST_DELAY).timeout.connect(func() -> void:
		if _dirty and gen == _dirty_gen:
			persist())

func flush() -> void:
	if _dirty:
		persist()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush()

## V120 : durée de la dernière écriture de sauvegarde (ms) — lue par le compteur d'images.
var last_persist_ms: float = 0.0

func persist() -> void:
	_dirty = false
	if save.is_empty() or slot < 0:
		return
	var t0: int = Time.get_ticks_usec()
	save["adventure"] = state
	save["campaign_mode"] = "adventure"
	ProgressionManager.write_save(slot, save)
	GameManager.active_save = save
	GameManager.active_slot = slot
	last_persist_ms = float(Time.get_ticks_usec() - t0) / 1000.0
