class_name AdvIsoVillagerLife
extends RefCounted
## AdvIsoVillagerLife.gd — comportements autonomes des habitants des villages (P7.4, premier lot).
##
## Les figurants ne se contentent plus de flâner : chaque habitant reçoit un métier et enchaîne des
## comportements simples mais combinables, à durées variables — flâner, travailler près d'une bâtisse,
## se reposer (au bord de l'eau quand la carte en a), marquer une pause, se tourner vers le héros qui
## passe (observation) et discuter avec un voisin (déclenché par la scène, comme avant).
##
## Tout est statique et sans rendu : la scène (AdventureIso) valide chaque case proposée avec sa propre
## marche fine (decor_solids, ponts, quais) avant d'y envoyer l'habitant — le moteur propose, la scène
## dispose. Tests : tests/test_p7_villages.gd.

## Comportements combinables ; « observer » et « discuter » sont déclenchés par la scène.
const BEHAVIORS: Array[String] = ["flaner", "travailler", "repos", "pause"]

## Métiers des habitants : pondérations de comportement (somme libre) et répliques associées.
## Le forgeron travaille beaucoup, le pêcheur rêve au bord de l'eau, le garde ronde.
const METIERS := [
	{
		"id": "forgeron", "label": "forgeron",
		"work": 0.55, "rest": 0.10, "flaner": 0.15, "pause": 0.10,
		"work_lines": ["Encore un coup de marteau…", "Ce lot d'acier est bon.", "Le fourneau ne attend pas."],
		"rest_lines": ["Le feu a bien chauffé, ce matin."],
		"idle_lines": ["Passez à la forge si une lame vous manque.", "La forge est prête, voyageur."],
	},
	{
		"id": "herboriste", "label": "herboriste",
		"work": 0.45, "rest": 0.15, "flaner": 0.25, "pause": 0.10,
		"work_lines": ["Ces fioles ne se mélangeront pas toutes seules.", "Cette racine sent bon."],
		"rest_lines": ["Mes yeux ont besoin de repos."],
		"idle_lines": ["Une tisane vous ferait du bien.", "Les baies de la Sylve sont mûres."],
	},
	{
		"id": "pecheur", "label": "pêcheur",
		"work": 0.10, "rest": 0.50, "flaner": 0.20, "pause": 0.10,
		"work_lines": ["La ligne est lancée."],
		"rest_lines": ["Le poisson se fait prier.", "Rien ne vaut le bord de l'eau."],
		"idle_lines": ["Belle journée pour pêcher.", "Gare aux monstres au bord de la rivière."],
	},
	{
		"id": "cultivateur", "label": "cultivateur",
		"work": 0.45, "rest": 0.15, "flaner": 0.25, "pause": 0.10,
		"work_lines": ["Cette terre est bonne.", "Encore un sillon et j'en ai fini."],
		"rest_lines": ["Un champ, ça se soigne."],
		"idle_lines": ["Les récoltes promettent, cette année.", "Ne piétinez pas mes semis !"],
	},
	{
		"id": "garde", "label": "garde du village",
		"work": 0.30, "rest": 0.05, "flaner": 0.40, "pause": 0.10,
		"work_lines": ["Rien à signaler.", "Je ronde, tu veilles."],
		"rest_lines": ["Mes jambes sont lourdes."],
		"idle_lines": ["Les routes sont calmes, profitez-en.", "J'ai vu des meutes au nord ce matin."],
	},
]

## Prénoms des habitants (déterministes : même habitant d'une partie à l'autre).
const NAMES := ["Borin", "Maëlle", "Aubin", "Perrette", "Gauthier", "Ysolt", "Rondeau", "Odile",
	"Bruman", "Line", "Samuel", "Théa"]

## LOD (P7.7) : au-delà de LOD_NEAR m du héros, les comportements sont calculés moins souvent.
const LOD_NEAR := 20.0
const LOD_FAR_STEP := 0.35        # s entre deux calculs (habitants éloignés)
const LOD_LOW_STEP := 0.6         # s en qualité Économie
const OBSERVE_DIST := 7.0         # rayon (m) : un habitant au repos se tourne vers le héros qui passe
const RADIUS_WORK := 4            # rayon (cases) de recherche d'un poste de travail
const RADIUS_REST := 5            # rayon (cases) de recherche d'un coin de repos au bord de l'eau

## P7.3 : poses de travail dessinées (archive de pré-intégration) — 4 images en boucle au poste
## pour les métiers artisans ; les métiers sans pose dessinée gardent l'ancien balancement.
const POSE_ROOT := "res://assets/sprites/villagers/"
const WORK_FPS := 6.0             # cadence de la boucle de travail (4 images)
const POSE_FADE := 0.25           # s de fondu entre le sprite de l'habitant et sa pose de travail
const WORK_SHEET := {"forgeron": "blacksmith", "herboriste": "herbalist", "pecheur": "fisher"}


## Les 4 poses de travail du métier (chemins res://), ou [] si le métier n'en a pas (repli).
static func work_frames(metier_id: String) -> Array:
	var base: String = String(WORK_SHEET.get(String(metier_id), ""))
	if base == "":
		return []
	var out: Array = []
	for i: int in range(4):
		var path: String = "%s%s_%02d.png" % [POSE_ROOT, base, i]
		if not FileAccess.file_exists(path):
			return []
		out.append(path)
	return out


static func metier_for(rng: RandomNumberGenerator) -> Dictionary:
	return METIERS[rng.randi_range(0, METIERS.size() - 1)]


static func name_for(rng: RandomNumberGenerator) -> String:
	return NAMES[rng.randi_range(0, NAMES.size() - 1)]


## Une réplique du métier : « work » pendant l'ouvrage, « rest » au repos, « idle » pour discuter.
static func line_for(metier: Dictionary, kind: String, rng: RandomNumberGenerator) -> String:
	var lines: Array = metier.get(kind + "_lines", [])
	if lines.is_empty():
		return ""
	return String(lines[rng.randi_range(0, lines.size() - 1)])


## Comportement suivant, tiré aux pondérations du métier ; un poste indisponible retombe en flânerie.
static func pick_behavior(rng: RandomNumberGenerator, metier: Dictionary, can_work: bool, can_rest: bool) -> String:
	var weights := {
		"flaner": float(metier.get("flaner", 0.2)), "travailler": float(metier.get("work", 0.2)),
		"repos": float(metier.get("rest", 0.2)), "pause": float(metier.get("pause", 0.1)),
	}
	if not can_work:
		weights["flaner"] = float(weights["flaner"]) + float(weights["travailler"])
		weights["travailler"] = 0.0
	if not can_rest:
		weights["flaner"] = float(weights["flaner"]) + float(weights["repos"])
		weights["repos"] = 0.0
	var total: float = 0.0
	for k: String in BEHAVIORS:
		total += float(weights[k])
	if total <= 0.0:
		return "pause"
	var roll: float = rng.randf() * total
	for k2: String in BEHAVIORS:
		roll -= float(weights[k2])
		if roll <= 0.0:
			return k2
	return "pause"


## Durées variables : travailler et se reposer durent plus longtemps que flâner ou pauser.
static func duration(beh: String, rng: RandomNumberGenerator) -> float:
	match beh:
		"travailler":
			return rng.randf_range(5.0, 10.0)
		"repos":
			return rng.randf_range(7.0, 14.0)
		"flaner":
			return rng.randf_range(2.0, 6.0)
	return rng.randf_range(1.5, 4.0)


## Passe 02 (06) : comportement de NUIT — activité réduite, déterministe à heure fixe.
## Le garde reste en ronde ; les autres rentrent (« maison ») ou se rassemblent au foyer
## (« foyer »). La scène valide chaque case avec sa marche fine : le moteur propose.
static func pick_night_behavior(rng: RandomNumberGenerator, metier: Dictionary) -> String:
	if String(metier.get("id", "")) == "garde":
		return "flaner" if rng.randf() < 0.7 else "pause"
	var r: float = rng.randf()
	if r < 0.55:
		return "maison"
	return "foyer" if r < 0.85 else "pause"


## Durées de nuit : rester chez soi ou au foyer dure plus longtemps que les activités de jour.
static func night_duration(beh: String, rng: RandomNumberGenerator) -> float:
	match beh:
		"maison":
			return rng.randf_range(9.0, 18.0)
		"foyer":
			return rng.randf_range(6.0, 12.0)
	return duration(beh, rng)


## Case libre au sens large du terrain (la marche fine et les objets posés sont vérifiés par la scène).
static func cell_free(t: Dictionary, c: Vector2i) -> bool:
	var size: Vector2i = t["size"]
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or (t["voids"] as Dictionary).has(c):
		return false
	if (t["water"] as Dictionary).has(c) or (t["obstacles"] as Dictionary).has(c) or (t["paths"] as Dictionary).has(c):
		return false
	if (t.get("dock_cells", {}) as Dictionary).has(c) or (t.get("bridge_clear", {}) as Dictionary).has(c):
		return false
	return not (t["pois"] as Array).has(c) and not (t["gates"] as Array).has(c)


## Poste de travail : une case praticable collée à une bâtisse ou à un rocher près de chez soi.
static func work_spot(t: Dictionary, home: Vector2i, rng: RandomNumberGenerator) -> Variant:
	return _spot_near(t, home, "obstacles", RADIUS_WORK, rng)


## Poste lié à l'activité réellement présente dans le plan de la Sylve.
## Hors plan, préserver l'ancien comportement pour les autres nations.
## Aucun poste inventé si la forge, le champ ou la place n'existe pas.
static func work_spot_for_role(t: Dictionary, plan: Dictionary, home: Vector2i, role: String, rng: RandomNumberGenerator) -> Variant:
	if plan.is_empty():
		return work_spot(t, home, rng)
	if role == "pecheur":
		return rest_spot(t, home, rng)
	var sites: Dictionary = {}
	if role == "cultivateur":
		sites = plan.get("fields", {})
	elif role == "garde":
		sites = plan.get("plaza", {})
	else:
		var wanted := "building:art_forge" if role == "forgeron" else "building:atelier_alchimiste" if role == "herboriste" else ""
		for c: Vector2i in plan.get("claims", {}):
			if wanted != "" and plan["claims"][c] == wanted:
				sites[c] = true
	var candidates: Array[Vector2i] = []
	var best := 9999
	for dy: int in range(-6, 7):
		for dx: int in range(-6, 7):
			var c := home + Vector2i(dx, dy)
			if not cell_free(t, c) or plan.get("roads", {}).has(c):
				continue
			var match_site: bool = role == "cultivateur" and sites.has(c)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				match_site = match_site or sites.has(c + d)
			if not match_site:
				continue
			var distance := absi(dx) + absi(dy)
			if distance < best:
				best = distance
				candidates.clear()
			if distance == best:
				candidates.append(c)
	return null if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]


## Coin de repos : au bord de l'eau quand la carte en a, sinon rien (l'habitant restera près de chez lui).
static func rest_spot(t: Dictionary, home: Vector2i, rng: RandomNumberGenerator) -> Variant:
	return _spot_near(t, home, "water", RADIUS_REST, rng)


## Une case libre qui touche l'élément demandé (bâtisse pour travailler, eau pour se reposer),
## la plus proche de chez soi à un tirage près.
static func _spot_near(t: Dictionary, home: Vector2i, fam: String, radius: int, rng: RandomNumberGenerator) -> Variant:
	var spots: Dictionary = t[fam] as Dictionary
	var best: int = 1 << 20
	var ties: Array = []
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var c := home + Vector2i(dx, dy)
			if not cell_free(t, c):
				continue
			var near: bool = false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if spots.has(c + d):
					near = true
					break
			if not near:
				continue
			var dist: int = absi(dx) + absi(dy)
			if dist < best:
				best = dist
				ties = [c]
			elif dist == best:
				ties.append(c)
	if ties.is_empty():
		return null
	return ties[rng.randi_range(0, ties.size() - 1)]


## Vers la droite de l'écran (caméra en lacet 45°) : le sprite se retourne quand la cible est à gauche.
## Même convention que les déplacements des figurants (x monde − z monde > 0 = droite de l'écran).
static func face_flip(from: Vector3, to: Vector3) -> bool:
	return (to.x - from.x) < (to.z - from.z)


## Fréquence de mise à jour (P7.7) : chaque image près du héros, espacée au loin ou en Économie.
## Renvoie 0.0 = chaque image, sinon l'intervalle (s) entre deux calculs.
static func tick_interval(dist_sq: float, low: bool) -> float:
	if dist_sq <= LOD_NEAR * LOD_NEAR:
		return 0.0
	return LOD_LOW_STEP if low else LOD_FAR_STEP
