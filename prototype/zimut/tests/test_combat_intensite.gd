extends SceneTree
## Intensité des combats : combos de placement (poussée dans un piège / une barrière / un glyphe adverses),
## furie des boss sous 50 % de PV, orbes bonus et renfort (combats d'Aventure).
##   godot --headless --path . -s tests/test_combat_intensite.gd
var fails: int = 0
var events: Array = []
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _clear(gm: Node) -> void:
	for e: Dictionary in gm.players + gm.enemies + gm.summons:
		if gm.grid[e["y"]][e["x"]] == e:
			gm.grid[e["y"]][e["x"]] = null
	gm.obstacles.clear()
	gm.traps.clear()
	gm.glyphs.clear()
	gm.orbs.clear()


func _place(gm: Node, e: Dictionary, c: Vector2i) -> void:
	if gm.grid[e["y"]][e["x"]] == e:
		gm.grid[e["y"]][e["x"]] = null
	e["x"] = c.x
	e["y"] = c.y
	gm.grid[c.y][c.x] = e


func _kinds() -> Array:
	var out: Array = []
	for ev: Array in events:
		out.append(ev[0])
	return out


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.fx.connect(func(k: String, d: Dictionary) -> void: events.append([k, d]))
	gm.set_custom_team([{"classe": "Chasseur"}, {"classe": "Tank"}, {"classe": "Mage"}])
	gm.init_grid()
	gm.init_entities()
	var h: Dictionary = gm.players[0]
	var foe: Dictionary = gm.enemies[0]
	_clear(gm)
	_place(gm, h, Vector2i(2, 5))
	_place(gm, foe, Vector2i(3, 5))
	foe["current_pv"] = 5000
	foe["max_pv"] = 5000
	foe["statuses"] = []

	# ── combo : poussée dans un piège adverse ──
	gm.traps.append({"pos": Vector2i(5, 5), "dmg": 100, "team": "player", "owner": int(h["uid"]), "mine": false, "dots": [], "debuffs": [], "sprite": "piege_loup"})
	var combos: Array = gm.push_combos(h, foe, [Vector2i(4, 5), Vector2i(5, 5)])
	check(combos == ["piège"], "aperçu : la poussée finit dans un piège → combo (%s)" % str(combos))
	events.clear()
	var pv0: int = int(foe["current_pv"])
	gm._push(h, foe, 2)
	check(gm.pos_of(foe) == Vector2i(5, 5), "cible poussée sur le piège")
	check(_kinds().has("combo"), "événement « combo » émis")
	check(pv0 - int(foe["current_pv"]) == 125, "piège déclenché par combo : 100 × 1,25 = 125 (%d)" % (pv0 - int(foe["current_pv"])))
	check(gm._combo_mult == 1.0, "le bonus de combo ne déborde pas après la poussée")
	# poussée simple : pas de combo
	events.clear()
	gm._push(h, foe, 1)
	check(not _kinds().has("combo"), "poussée sans piège ni barrière : pas de combo")
	# piège allié de la cible : pas de combo
	gm.traps.append({"pos": Vector2i(8, 5), "dmg": 100, "team": "enemy", "owner": -1, "mine": false, "dots": [], "debuffs": []})
	check(gm.push_combos(h, foe, [Vector2i(7, 5), Vector2i(8, 5)]).is_empty(), "piège du camp de la cible : pas de combo")
	# glyphe adverse sur le trajet
	gm.glyphs.append({"id": 77, "name": "Test", "cells": [Vector2i(7, 4)], "team": "player", "owner": int(h["uid"]), "turns": 2,
		"foes": {"dmg": 10}, "allies": {}, "snap": {}, "last": {}, "element": "fire"})
	check(gm.push_combos(h, foe, [Vector2i(7, 4)]) == ["glyphe"], "glyphe adverse traversé → combo")

	# ── furie des boss ──
	var boss: Dictionary = gm.enemies[1] if gm.enemies.size() > 1 else foe
	boss["boss"] = true
	boss["fury"] = false
	boss["max_pv"] = 1000
	boss["current_pv"] = 1000
	boss["statuses"] = []
	var pa0: int = int(boss["max_pa"])
	events.clear()
	gm._apply_damage(h, boss, 400, "phys", false, false, true)
	check(not bool(boss.get("fury", false)), "au-dessus de 50 % : pas de furie")
	gm._apply_damage(h, boss, 150, "phys", false, false, true)
	check(bool(boss.get("fury", false)), "sous 50 % : le boss entre en furie")
	check(int(boss["max_pa"]) == pa0 + 1 and Combat.status_value(boss, "dmg_up") >= 30.0, "furie : +1 PA, +30 % de dégâts")
	check(_kinds().has("boss_phase"), "événement « boss_phase » émis")
	events.clear()
	gm._apply_damage(h, boss, 10, "phys", false, false, true)
	check(not _kinds().has("boss_phase"), "la furie ne se déclenche qu'une fois")

	# ── orbes et renfort (combats d'Aventure) ──
	gm.board_events = true
	gm.fight_is_boss = false
	gm._reinforced = false
	for e: Dictionary in gm.enemies:
		e["boss"] = false
		e["current_pv"] = maxi(1, int(e["current_pv"]))
	_place(gm, h, Vector2i(1, 1))
	gm.turn_count = 2
	events.clear()
	gm._round_events()
	check(gm.orbs.size() == 1, "tour 2 : un orbe apparaît")
	check(_kinds().has("orb_spawn"), "événement « orb_spawn » émis")
	var orb: Dictionary = gm.orbs[0]
	var pa: int = int(h["current_pa"])
	gm._take_orbs(h, [orb["pos"]])
	check(gm.orbs.is_empty(), "l'orbe est ramassé en passant dessus")
	if String(orb["kind"]) == "pa":
		check(int(h["current_pa"]) == pa + 2, "orbe de PA : +2 PA")
	var n_en: int = gm.enemies.size()
	gm.turn_count = 3
	gm._round_events()
	check(gm.enemies.size() == n_en + 1, "tour 3 : un renfort ennemi arrive")
	var r: Dictionary = gm.enemies[gm.enemies.size() - 1]
	check(bool(r.get("reinforcement", false)) and gm.turn_order.has(r), "le renfort joue (dans l'ordre des tours)")
	check(gm.entity_at(gm.pos_of(r)) == r, "le renfort est posé sur le plateau")
	gm._round_events()
	check(gm.enemies.size() == n_en + 1, "un seul renfort par combat")
	gm.board_events = false
	gm.turn_count = 4
	gm.orbs.clear()
	gm._round_events()
	check(gm.orbs.is_empty(), "hors Aventure : pas d'orbe")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
