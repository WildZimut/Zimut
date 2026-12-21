class_name HeroUnlock
extends RefCounted
## HeroUnlock.gd — Niveau du joueur et déblocage des héros (V47).
##
## · Le joueur a son propre niveau (data["player"] = {level, xp}). Il gagne l'XP de chaque
##   combat à 100 % (sans multiplicateur de classe) : son niveau suit donc de près celui
##   d'un héros que l'on emmène en permanence, sans forcément égaler le plus haut.
## · Aucun héros ne dépasse le niveau du joueur (plafond appliqué dans award_xp) ; l'XP
##   en trop est conservée et se transforme en niveau dès que le joueur monte.
## · En fin de tutoriel, le joueur choisit START_PICKS héros. Ensuite, un nouveau héros
##   se débloque (au choix) au niveau FIRST_UNLOCK_LEVEL puis tous les UNLOCK_EVERY niveaux.
##   Avec 10 héros : les 7 restants sont tous disponibles au niveau 22 du joueur.
## · Les anciennes sauvegardes gardent tous leurs héros (migration : tout est débloqué,
##   niveau joueur = niveau du meilleur héros).
##
## · V561 : certains héros (ClassRules « unlock_level ») ne se choisissent pas : ils rejoignent
##   automatiquement le joueur quand il atteint leur niveau (Champion et Magnétiseur : 25),
##   anciennes parties comprises. Ils ne comptent pas dans les déblocages au choix.
##
## Sauvegarde : data["heroes_unlocked"] = [classes], data["player"] = {"level", "xp"}.

const START_PICKS := 1
const LEGACY_START_PICKS := 3
const SECOND_SLOT_LEVEL := 10
const THIRD_SLOT_LEVEL := 20
const FIRST_UNLOCK_LEVEL := 4
const UNLOCK_EVERY := 3
## Zimut 2.0 : cinq recrutements régulièrement espacés, sans toucher aux places d'équipe.
const ZIMUT2_RECRUIT_LEVELS: Array[int] = [6, 12, 18, 24, 30]
## Le joueur gagne l'XP du combat au meilleur multiplicateur de classe (1,10) : il n'est jamais
## en retard sur un héros d'équipe, le plafond ne gêne donc que les héros qui rattrapent leur retard.
const PLAYER_XP_MULT := 1.10


## Sans marqueur, les parties historiques conservent leurs trois places et leur cadence.
static func progressive_team(data: Dictionary) -> bool:
	return bool(data.get("progressive_team", false))


static func initial_picks(data: Dictionary) -> int:
	return START_PICKS if progressive_team(data) else LEGACY_START_PICKS


static func team_capacity(data: Dictionary) -> int:
	if not progressive_team(data):
		return 3
	var level := player_level(data)
	return 3 if level >= THIRD_SLOT_LEVEL else (2 if level >= SECOND_SLOT_LEVEL else 1)


static func slot_level(slot: int) -> int:
	return THIRD_SLOT_LEVEL if slot == 3 else (SECOND_SLOT_LEVEL if slot == 2 else 1)


## La nouvelle cadence ne concerne que les parties à un héros de Zimut 2.0.
## Les parties historiques conservent leurs règles et tous les héros déjà acquis.
static func zimut2_recruitment(data: Dictionary) -> bool:
	return progressive_team(data) and limited_roster(data)


static func pick_level(data: Dictionary, n: int) -> int:
	if zimut2_recruitment(data):
		return ZIMUT2_RECRUIT_LEVELS[clampi(n - 1, 0, ZIMUT2_RECRUIT_LEVELS.size() - 1)]
	if progressive_team(data):
		if n <= 2:
			return n + 1
		return level_for_unlock(n - 2)
	return level_for_unlock(n)


static func earned_for(data: Dictionary, level: int) -> int:
	if zimut2_recruitment(data):
		var earned := 0
		for threshold: int in ZIMUT2_RECRUIT_LEVELS:
			if level >= threshold:
				earned += 1
		return earned
	var extra := 0
	if progressive_team(data):
		extra = 2 if level >= 3 else (1 if level >= 2 else 0)
	return earned_unlocks(level) + extra


## Seules les nouvelles parties changent le nombre d'adversaires.
static func enemy_limit(data: Dictionary, heroes: int) -> int:
	if not progressive_team(data):
		return 4
	return clampi(heroes + 1, 2, 4)


const ACTIVE_CLASSES: Array[String] = ["Tank", "Assassin", "Chasseur", "Mage", "Heal", "Sylvain"]

static func limited_roster(data: Dictionary) -> bool:
	return bool(data.get("zimut2_roster", false))

static func eligible(data: Dictionary, classe: String) -> bool:
	return ClassRules.CLASSES.has(classe) and (not limited_roster(data) or ACTIVE_CLASSES.has(classe))

static func _all_classes() -> Array[String]:
	var out: Array[String] = []
	for c in ClassRules.CLASSES.keys():
		out.append(String(c))
	return out


## V561 : niveau du joueur auquel le héros rejoint automatiquement l'équipe (0 = déblocage au choix).
static func gated_level(classe: String) -> int:
	return int(ClassRules.rules(classe).get("unlock_level", 0))


## Héros que l'on choisit (départ et déblocages au choix).
static func _pick_classes() -> Array[String]:
	var out: Array[String] = []
	for c: String in _all_classes():
		if gated_level(c) <= 0:
			out.append(c)
	return out


## Débloque les héros « à niveau » atteints. Renvoie les classes nouvellement débloquées.
static func apply_level_unlocks(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if data.is_empty() or not data.has("heroes_unlocked"):
		return out
	var lvl: int = player_level(data)
	for c: String in _all_classes():
		var g: int = gated_level(c)
		if eligible(data, c) and g > 0 and lvl >= g and not (data["heroes_unlocked"] as Array).has(c):
			(data["heroes_unlocked"] as Array).append(c)
			out.append(c)
	return out


## À appeler depuis ProgressionManager.ensure_roster (après construction du roster).
static func ensure(data: Dictionary, xp_for_level: Callable) -> void:
	if data.is_empty():
		return
	if not data.has("heroes_unlocked"):
		# Ancienne sauvegarde : tout est débloqué, le joueur rattrape son meilleur héros.
		data["heroes_unlocked"] = _all_classes()
		var best: int = 1
		for c in (data.get("roster", {}) as Dictionary).keys():
			best = maxi(best, int(data["roster"][c].get("level", 1)))
		data["player"] = {"level": best, "xp": int(xp_for_level.call(best))}
	var p: Dictionary = data.get("player", {})
	p["level"] = clampi(int(p.get("level", 1)), 1, ClassRules.MAX_LEVEL)
	p["xp"] = int(p.get("xp", 0))
	# Invariant : aucun héros au-dessus du joueur (niveaux fixés à la main, anciens outils…).
	var top: int = 1
	for c in (data.get("roster", {}) as Dictionary).keys():
		top = maxi(top, int(data["roster"][c].get("level", 1)))
	if top > int(p["level"]):
		p["level"] = top
	p["xp"] = maxi(int(p["xp"]), int(xp_for_level.call(int(p["level"]))))
	data["player"] = p
	var clean: Array = []
	for c in data["heroes_unlocked"]:
		if ClassRules.CLASSES.has(String(c)) and not clean.has(String(c)):
			clean.append(String(c))
	data["heroes_unlocked"] = clean
	apply_level_unlocks(data)


static func player_level(data: Dictionary) -> int:
	return int((data.get("player", {}) as Dictionary).get("level", 1))


static func player_xp(data: Dictionary) -> int:
	return int((data.get("player", {}) as Dictionary).get("xp", 0))


static func unlocked(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c in data.get("heroes_unlocked", []):
		if eligible(data, String(c)):
			out.append(String(c))
	return out


static func is_unlocked(data: Dictionary, classe: String) -> bool:
	if not eligible(data, classe):
		return false
	if data.is_empty() or not data.has("heroes_unlocked"):
		return true   # pas de partie : tout est visible (tests, menus)
	return (data["heroes_unlocked"] as Array).has(classe)


static func locked(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c: String in _all_classes():
		if eligible(data, c) and not is_unlocked(data, c):
			out.append(c)
	return out


## Héros verrouillés que l'on peut choisir (hors héros « à niveau »).
static func locked_pickable(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c: String in locked(data):
		if gated_level(c) <= 0:
			out.append(c)
	return out


## Niveau du joueur requis pour ce héros (-1 s'il est déjà débloqué).
static func unlock_level_for(data: Dictionary, classe: String) -> int:
	if is_unlocked(data, classe):
		return -1
	var g: int = gated_level(classe)
	if g > 0:
		return g
	return pick_level(data, bonus_unlocked(data) + 1)


## Faut-il encore choisir les héros de départ ?
static func needs_initial_picks(data: Dictionary) -> bool:
	return not data.is_empty() and _picked_count(data) < initial_picks(data) \
		and not locked_pickable(data).is_empty()


static func _picked_count(data: Dictionary) -> int:
	var n: int = 0
	for c in data.get("heroes_unlocked", []):
		if eligible(data, String(c)) and gated_level(String(c)) <= 0:
			n += 1
	return n


## Niveau du joueur auquel se débloque le n-ième héros bonus (n = 1, 2, …).
static func level_for_unlock(n: int) -> int:
	return FIRST_UNLOCK_LEVEL + (n - 1) * UNLOCK_EVERY


## Niveau affiché auquel tous les héros sont disponibles.
static func all_unlocked_level(data: Dictionary = {}) -> int:
	if zimut2_recruitment(data):
		# Les anciennes parties déjà complètes gardent le palier historique des Cartes.
		if not locked(data).is_empty() or bonus_unlocked(data) <= earned_for(data, player_level(data)):
			return ZIMUT2_RECRUIT_LEVELS[-1]
	var top: int = level_for_unlock(maxi(1, _pick_classes().size() - LEGACY_START_PICKS))
	for c: String in _all_classes():
		top = maxi(top, gated_level(c))
	return top


## Tous les héros sont-ils débloqués ? (condition du mode Cartes)
## Ne pas reverrouiller les Cartes pour une partie 2.0 qui avait déjà recruté
## tous les héros sous l'ancienne cadence au niveau 25 ou plus. Une partie neuve
## ne peut réunir les six héros qu'au dernier palier, niveau 30.
static func all_unlocked(data: Dictionary) -> bool:
	return locked(data).is_empty() and (not limited_roster(data) or player_level(data) >= all_unlocked_level(data))


## Nombre de héros bonus gagnés au niveau `level`.
static func earned_unlocks(level: int) -> int:
	if level < FIRST_UNLOCK_LEVEL:
		return 0
	return 1 + (level - FIRST_UNLOCK_LEVEL) / UNLOCK_EVERY


## Héros bonus déjà débloqués (au-delà des héros de départ).
static func bonus_unlocked(data: Dictionary) -> int:
	return maxi(0, _picked_count(data) - initial_picks(data))


## Déblocages gagnés mais pas encore dépensés.
static func pending_unlocks(data: Dictionary) -> int:
	if data.is_empty() or needs_initial_picks(data):
		return 0
	var n: int = earned_for(data, player_level(data)) - bonus_unlocked(data)
	return clampi(n, 0, locked_pickable(data).size())


## Niveau du joueur requis pour le prochain déblocage (-1 s'il n'en reste plus).
static func next_unlock_level(data: Dictionary) -> int:
	var best: int = -1
	if not locked_pickable(data).is_empty():
		best = pick_level(data, bonus_unlocked(data) + 1)
	for c: String in locked(data):
		var g: int = gated_level(c)
		if g > 0 and (best < 0 or g < best):
			best = g
	return best


static func pick_initial(data: Dictionary, classes: Array) -> bool:
	var seen: Array[String] = []
	for c in classes:
		if eligible(data, String(c)) and gated_level(String(c)) <= 0 and not seen.has(String(c)):
			seen.append(String(c))
	if classes.size() != initial_picks(data) or seen.size() != initial_picks(data) or not needs_initial_picks(data):
		return false
	data["heroes_unlocked"] = seen
	if progressive_team(data) and (data.get("team", []) as Array).is_empty():
		data["team"] = [{"classe": seen[0], "equipment": {}}]
	return true


static func unlock(data: Dictionary, classe: String) -> bool:
	if pending_unlocks(data) <= 0 or is_unlocked(data, classe) or not eligible(data, classe) \
			or gated_level(classe) > 0:
		return false
	(data["heroes_unlocked"] as Array).append(classe)
	return true


## Ajoute de l'XP au joueur. Retourne { from, to, gain, xp, xp_cur, xp_next, new_unlocks }.
static func add_xp(data: Dictionary, gain: int, xp_for_level: Callable, level_for_xp: Callable) -> Dictionary:
	var pending_before := pending_unlocks(data)
	var p: Dictionary = data.get("player", {"level": 1, "xp": 0})
	var from_lvl: int = int(p.get("level", 1))
	p["xp"] = int(p.get("xp", 0)) + maxi(0, gain)
	var to_lvl: int = mini(Edition.max_level(), int(level_for_xp.call(int(p["xp"]))))
	p["level"] = maxi(from_lvl, to_lvl)
	if Edition.is_demo() and int(p["level"]) >= Edition.max_level():
		# V460 : démo — au plafond, l'XP excédentaire n'est pas conservée (barre pleine).
		p["xp"] = mini(int(p["xp"]), int(xp_for_level.call(Edition.max_level())))
	data["player"] = p
	var new_unlocks: int = maxi(0, earned_for(data, int(p["level"])) - earned_for(data, from_lvl))
	if zimut2_recruitment(data):
		new_unlocks = maxi(0, pending_unlocks(data) - pending_before)
	var lvl: int = int(p["level"])
	var auto: Array[String] = apply_level_unlocks(data)
	return {"from": from_lvl, "to": lvl, "gain": gain, "xp": int(p["xp"]),
		"xp_cur": int(xp_for_level.call(lvl)),
		"xp_next": int(xp_for_level.call(mini(Edition.max_level(), lvl + 1))),
		"demo_capped": Edition.is_demo() and lvl >= Edition.max_level(),
		"new_unlocks": new_unlocks if not locked_pickable(data).is_empty() else 0,
		"auto_unlocked": auto}
