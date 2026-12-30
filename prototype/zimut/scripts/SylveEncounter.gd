class_name SylveEncounter
extends RefCounted
## Les coordonnées des anciennes planches diffèrent. On consulte le lieu résolu,
## jamais un nom libre dans la sauvegarde, ni l'identifiant d'un groupe errant.
const ROLES := {
	"Tanière du sanglier": ["boar"],
	"Embuscade sous les pins": ["guard", "archer"],
	"Meute de loups gris": ["wolf", "wolf"],
}
const BASE := {"boar": "Loup", "guard": "Gobelin", "archer": "Gobelin", "wolf": "Loup"}
const LABEL := {"boar": "Sanglier moussu", "guard": "Brigand des pins", "archer": "Archer des pins", "wolf": "Loup gris"}
const CLUE := {
	"boar": "Quitte la ligne rouge pour esquiver. Contre un obstacle, le sanglier se blesse.",
	"guard": "Le brigand couvre l’archer. Garde les tonneaux comme abri ou brise-les pour tirer.",
	"wolf": "Les loups cherchent à t’encercler. Un passage étroit peut les séparer.",
}

static func roles(key: String, poi: Dictionary) -> Array:
	if not key.begins_with("foret_sylve,") or poi.get("kind") != "combat" or poi.has("guardian"):
		return []
	return ROLES.get(poi.get("name", ""), [])

## Le premier rôle identifie la rencontre. Les invocations et les pertes
## ultérieures ne changent jamais la composition tirée au départ.
static func formation(actors: Array, heroes: int) -> Array:
	if actors.is_empty() or heroes <= 1:
		return actors
	var extra: Array = {
		"boar": ["boar", "boar"],
		"guard": ["archer", "guard"],
		"wolf": ["wolf", "wolf"],
	}.get(actors[0], [])
	return actors + extra.slice(0, mini(heroes - 1, 2))

static func clue(key: String, poi: Dictionary) -> String:
	var actors := roles(key, poi)
	return "" if actors.is_empty() else CLUE[actors[0]]

## Un seul obstacle de combat, jamais un objet de la carte. On essaie le
## centre puis les cases voisines, sans tirage ni fermeture d’un passage.
const BARRELS := "sylve_barrels"
const BARREL_TEXTURE := "res://assets/sprites/decor/sylve_wk/acc_tonneaux.webp"

static func add_barrels(gm: Node) -> void:
	if gm.obstacles.values().has(BARRELS):
		return
	var mid := Vector2i(int(gm.grid_size) / 2, int(gm.grid_size) / 2)
	for radius in range(3):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var c := mid + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != radius or not gm.is_free(c) or gm.terrain.has(c):
					continue
				gm.obstacles[c] = BARRELS
				if gm._all_free_connected():
					return
				gm.obstacles.erase(c)


static func direct_break(p: Dictionary) -> bool:
	# La cible ne peut pas servir de relais, de point de ruée ou d’exécution.
	return p.kind == "attack" and p.target == "enemy" and p.aoe == "single" and int(p.dmg) > 0 \
		and int(p.chain) <= 1 and p.cond in ["", "back_crit"] and not p.needs_summon \
		and not p.get("dash", false) and not p.get("swap", false) and not p.get("annonce", false)


static func break_preview(gm: Node, aim: Vector2i, obstacle: Vector2i) -> bool:
	if gm.selected_spell == null or not gm._in_bounds(aim) or not gm.can_player_act():
		return false
	var spell: Dictionary = gm.selected_spell
	var p := Combat.parse(spell)
	if p.kind != "attack" or int(p.dmg) <= 0 or p.get("annonce", false):
		return false
	if gm.validate_cast(gm.active_entity, spell, aim) != "":
		return false
	if direct_break(p):
		if aim == obstacle:
			return true
		var victim: Dictionary = gm.entity_at(aim)
		if int(p.push) > 0 and not victim.is_empty():
			var trace: Dictionary = gm.preview_displacement(gm.active_entity, victim, int(p.push))
			return trace.get("block") == obstacle
	return p.aoe == "zone" and gm.get_aoe_cells(gm.active_entity, spell, aim).has(obstacle)


static func configure(e: Dictionary, role: String) -> void:
	e["sylve_role"] = role
	e.name = "%s Lv%d" % [LABEL[role], e.level]
	var power := int(e.force)
	# Ratio sur la fiche du biome, après le réglage de difficulté. Un seul coup par activation.
	var scale_hp: float = {"boar": 1.15, "guard": 0.60, "archer": 0.45, "wolf": 0.60}[role]
	e.max_pv = maxi(1, roundi(float(e.max_pv) * scale_hp))
	e.current_pv = e.max_pv
	match role:
		"boar":
			var charge := Combat._mk("Charge du fourré", 2, 4, "%d dégâts [ligne] [annonce]" % (power * 2))
			charge["boar_charge"] = true
			e.spells = [charge, Combat._mk("Défenses", 2, 1, "%d dégâts" % power)]
		"guard":
			e.spells = [Combat._mk("Taille du brigand", 2, 1, "%d dégâts" % power)]
		"archer":
			e.spells = [Combat._mk("Flèche des pins", 2, 5, "%d dégâts [min 2]" % power)]
		"wolf":
			e.spells = [Combat._mk("Morsure", 2, 1, "%d dégâts" % power)]

static func visible(gm: Node, e: Dictionary, target: Dictionary) -> bool:
	return gm.is_alive(target) and not target.get("terrain", false) and not target.get("beacon", false) \
		and (not Combat.has_status(target, "invisible") or Combat.manhattan(gm.pos_of(e), gm.pos_of(target)) <= 1)

static func partner(gm: Node, role: String, e: Dictionary) -> Dictionary:
	for a: Dictionary in gm.enemies:
		if a.uid != e.uid and a.get("sylve_role") == role and gm.is_alive(a):
			return a
	return {}

## Une cible à portée ce tour prime sur une cible que le relief protège.
## La recherche de déplacement est partagée avec le choix de la case.
static func can_engage(gm: Node, e: Dictionary, aim: Vector2i, costs: Dictionary, blockers: Dictionary) -> bool:
	for c: Vector2i in costs:
		var d := Combat.manhattan(c, aim)
		if e.sylve_role == "archer":
			if d >= 2 and d <= 5 and Combat.has_los(c, aim, blockers):
				return true
		elif d == 1 or (e.sylve_role == "boar" and aligned(gm, e, c, aim)):
			return true
	return false

static func prey(gm: Node, e: Dictionary, pack: bool, costs := {}, blockers := {}) -> Dictionary:
	var best := {}
	var best_score := -INF
	var foes: Array = gm.enemies_of(e)
	for f: Dictionary in foes:
		if not visible(gm, e, f):
			continue
		if Combat.has_status(e, "taunted") and f.uid != int(Combat.status_value(e, "taunted")):
			continue
		var score := -3.0 * Combat.manhattan(gm.pos_of(e), gm.pos_of(f)) - 4.0 * float(gm.hp_ratio(f))
		if pack:
			var isolated := true
			for ally: Dictionary in foes:
				if ally.uid != f.uid and visible(gm, e, ally) and Combat.manhattan(gm.pos_of(ally), gm.pos_of(f)) <= 2:
					isolated = false
					break
			if isolated:
				score += 10.0
		if foes.size() > 1 and not costs.is_empty() and can_engage(gm, e, gm.pos_of(f), costs, blockers):
			score += 40.0
		if score > best_score:
			best = f
			best_score = score
	return best

## Une seule recherche de portée par décision. Un déplacement au plus avant le coup.
## Les positions candidates ne modifient jamais la grille. validate_cast tranche à l'arrivée.
static func plan(ai: Node, e: Dictionary, acted: bool) -> Dictionary:
	var gm: Node = ai.game_manager
	if acted or gm.pending_danger_of(e) or e.get("charge_spent", false) or Combat.has_status(e, "stun"):
		return {}
	var role := String(e.sylve_role)
	var mate := partner(gm, "wolf" if role == "wolf" else "archer", e) if role in ["wolf", "guard"] else {}
	var pack := role == "wolf" and not mate.is_empty()
	var start: Vector2i = gm.pos_of(e)
	var mobile: bool = e.get("_start_pos", start) == start and e.current_pm > 0 and not Combat.has_status(e, "root")
	var reach: Dictionary = gm.compute_reach(e) if mobile else {}
	var costs: Dictionary = reach.get("cost", {start: 0})
	var blockers: Dictionary = gm.los_blockers() if role == "archer" else {}
	var target := prey(gm, e, pack, costs, blockers)
	if target.is_empty():
		return {}
	var aim: Vector2i = gm.pos_of(target)
	var separated: bool = role == "wolf" and mate.is_empty() and not e.get("regrouped", false)
	if mobile:
		# Seuls les glyphes visibles et encore actifs sur cette unité comptent.
		# Un même glyphe traversé sur plusieurs cases ne frappe qu'une fois.
		var hazards := []
		for glyph: Dictionary in gm.glyphs:
			if glyph.team != e.team and glyph.last.get(e.uid, -1) != gm.turn_count and not glyph.foes.is_empty():
				hazards.append(glyph)
		var distances: Dictionary = ai._dist_map(aim, false)
		var best := start
		var best_score := -INF
		for c: Vector2i in costs:
			var d := Combat.manhattan(c, aim)
			var steps := int(distances.get(c, 100))
			var score := -6.0 * steps - float(costs[c]) * 0.4
			match role:
				"boar":
					# Au contact, défendre la tanière au lieu de reculer pour réannoncer.
					if d == 1 and (c == start or e.get("missed_charge", false)):
						score = 50.0 - float(costs[c])
					elif aligned(gm, e, c, aim):
						score = 40.0 - absf(d - 3.0) * 2.0 - float(costs[c])
				"guard":
					if not mate.is_empty():
						var archer: Vector2i = gm.pos_of(mate)
						var gap := Combat.manhattan(archer, aim)
						if gap >= 2 and Combat.manhattan(c, archer) + d == gap:
							score += 18.0
							if Combat.manhattan(c, archer) == 1:
								score += 10.0
						elif gap <= 1 and d == 1:
							score += 16.0
					if d == 1:
						score += 12.0
					if d == 1 and Combat.is_behind(c, aim, target.facing):
						score += 7.0
				"archer":
					if d >= 2 and d <= 5 and Combat.has_los(c, aim, blockers):
						score = 40.0 - 3.0 * absf(d - 4.0) - float(costs[c])
						if gm.terrain_at(c) == "herbe":
							score += 10.0
						for offset: Vector2i in Combat.DIRS:
							if blockers.has(c + offset):
								score += 2.0
								break
					elif d == 1:
						score -= 24.0
				"wolf":
					if separated:
						score = -8.0 * absf(float(steps) - 3.0) - float(costs[c])
					elif pack and d == 1:
						var other: Vector2i = gm.pos_of(mate) - aim
						if (c.x - aim.x) * other.x + (c.y - aim.y) * other.y < 0:
							score += 15.0
						if Combat.is_behind(c, aim, target.facing):
							score += 4.0
			if not hazards.is_empty() and c != start:
				var path: Array = gm.reach_path(reach, start, c)
				for glyph: Dictionary in hazards:
					for step: Vector2i in path:
						if glyph.cells.has(step):
							score -= 35.0 if glyph.foes.get("dmg", 0) > 0 else 14.0
							break
			if gm.danger_at(c, e.team):
				score -= 55.0
			if score > best_score:
				best_score = score
				best = c
		if best != start:
			return {"type": "move", "cell": best}
	if separated:
		return {}
	for s: Dictionary in e.spells:
		if s.get("boar_charge", false) and not aligned(gm, e, start, aim):
			continue
		if gm.validate_cast(e, s, aim) == "":
			return {"type": "cast", "spell": s, "cell": aim}
	return {}

static func aligned(gm: Node, e: Dictionary, start: Vector2i, aim: Vector2i) -> bool:
	var d := Combat.manhattan(start, aim)
	if d < 2 or d > 4 or (start.x != aim.x and start.y != aim.y):
		return false
	var step := Combat.dir_to(start, aim)
	var cost := 0
	for i in range(1, d):
		var cell := start + step * i
		if gm.obstacles.has(cell) or (not gm.entity_at(cell).is_empty() and cell != gm.pos_of(e)):
			return false
		cost += 1 + int(gm.terrain_move_extra(cell))
	return cost <= int(e.max_pm)

static func announce(gm: Node, e: Dictionary, aim: Vector2i, spell: Dictionary) -> String:
	e.erase("missed_charge")
	var origin: Vector2i = gm.pos_of(e)
	var step := Combat.dir_to(origin, aim)
	var cells: Array[Vector2i] = []
	for i in range(1, int(spell.range) + 1):
		var c := origin + step * i
		if not gm._in_bounds(c) or gm.obstacles.has(c):
			break
		cells.append(c)
	gm.dangers.append({"owner": e.uid, "team": e.team, "origin": origin, "cells": cells,
		"charge": spell, "name": e.name, "step": step})
	gm.fx.emit("status", {"target": e, "text": "Charge !", "color": Color.ORANGE_RED})
	return "Charge au prochain tour ! Quitte la ligne rouge pour l’esquiver."

## Lecture seule, partagée par la résolution et le calcul du risque en jeu automatique.
static func charge_path(gm: Node, e: Dictionary, dz: Dictionary, budget: int) -> Dictionary:
	var path: Array[Vector2i] = []
	var cost := 0
	var victim := {}
	var wall := false
	for c: Vector2i in dz.cells:
		if gm.obstacles.has(c):
			wall = true
			break
		var occupant: Dictionary = gm.entity_at(c)
		if not occupant.is_empty():
			wall = bool(occupant.get("terrain", false))
			if not wall and occupant.team != e.team:
				victim = occupant
			break
		var prev: Vector2i = dz.origin if path.is_empty() else path.back()
		var price := 1 + int(gm.terrain_move_extra(c)) + int(gm.tackle_at(e, prev))
		if cost + price > budget:
			break
		path.append(c)
		cost += price
	return {"path": path, "cost": cost, "victim": victim, "wall": wall}

## Le glyphe agit immédiatement sur le sanglier couvert par la zone. Seul le
## supplément de ralentissement compte. Aucun tirage et aucun déplacement simulé.
static func prevented_charge_score(gm: Node, caster: Dictionary, boar: Dictionary, effects: Dictionary) -> float:
	if boar.get("sylve_role") != "boar" or gm.dangers.is_empty():
		return 0.0
	for status in ["immune", "immune_neg", "root", "stun", "burn"]:
		if Combat.has_status(boar, status):
			return 0.0  # une brûlure consommerait le ralentissement
	var slow := int(Combat.status_value(boar, "slow"))
	var after := slow
	for effect: Dictionary in effects.get("debuffs", []):
		if effect.id == "slow":
			after = maxi(after, int(effect.value))
	if after <= slow:
		return 0.0
	for dz: Dictionary in gm.dangers:
		if not dz.has("charge") or dz.owner != boar.uid or dz.origin != gm.pos_of(boar):
			continue
		# La Sylve n'a pas de modificateur de PM de biome. Le sanglier ne
		# reçoit pas le bonus de mobilité des loups en règles dynamiques.
		var pm := int(boar.max_pm) + int(Combat.status_value(boar, "pm_up"))
		var trace := charge_path(gm, boar, dz, maxi(0, pm - slow))
		var victim: Dictionary = trace.victim
		if victim.is_empty() or victim.team != caster.team or trace.cost <= maxi(0, pm - after):
			return 0.0
		var damage: int = gm.estimate_damage_range(boar, dz.charge, victim).x
		var chance := StatEffects.alteration_land(float(caster.get("wisdom", 0)), float(boar.get("wisdom", 0)))
		# Même prime de survie que pour une élimination, seulement si le minimum est létal.
		return chance * (minf(damage, victim.current_pv) + (60.0 if damage >= victim.current_pv else 0.0))
	return 0.0

## Aucune poursuite après l'annonce. Parcours rectiligne borné à la ligne affichée.
## Les PA sont payés à l'annonce, le déplacement consomme les PM du tour de résolution.
static func resolve(gm: Node, e: Dictionary, dz: Dictionary) -> void:
	e.charge_spent = true
	if not gm.is_alive(e) or Combat.has_status(e, "stun"):
		return
	if gm.pos_of(e) != dz.origin or Combat.has_status(e, "root"):
		gm.message_requested.emit("La charge est interrompue.")
		return
	var trace := charge_path(gm, e, dz, int(e.current_pm))
	var path: Array[Vector2i] = trace.path
	var cost: int = trace.cost
	var wall: bool = trace.wall
	var victim: Dictionary = trace.victim
	if not path.is_empty():
		gm._commit_move(e, path, cost)
		gm._refresh_board_markers()
	if not gm.is_alive(e) or gm.game_over:
		return
	if not victim.is_empty() and visible(gm, e, victim) and Combat.manhattan(gm.pos_of(e), gm.pos_of(victim)) == 1:
		var profile := Combat.parse(dz.charge)
		gm._hit_target(e, dz.charge, profile, victim, float(profile.dmg))
		return
	var front: Vector2i = gm.pos_of(e) + dz.step
	wall = wall or (gm.obstacles.has(front) and gm.obstacles[front] != "void")
	if wall:
		gm._apply_damage({}, e, maxi(1, roundi(float(e.max_pv) * 0.08)), "fall", false, false, true)
	if gm.is_alive(e):
		# La prochaine ouverture à portée de mêlée sert à frapper directement.
		e.missed_charge = true
		Combat.add_status(e, "stun", 1)
		gm.fx.emit("status", {"target": e, "text": "Choc !" if wall else "Esquivé !", "color": Color.GOLD})
