extends SceneTree
const M = preload("res://scripts/MasteryProgression.gd")
const R = preload("res://scripts/MasteryCombat.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func unit(classe: String, x: int, team: String = "player") -> Dictionary:
	return {"classe": classe, "uid": 12 if team == "player" else 45, "team": team, "x": x, "y": 0,
		"current_pv": 100, "max_pv": 100, "statuses": [], "_start_pos": Vector2i(x, 0), "elan": 0}

func with_choice(e: Dictionary, key: String, id: String) -> Dictionary:
	var copy := e.duplicate(true)
	copy[R.SNAP] = {key: id}
	return copy

func _initialize() -> void:
	var save := {R.SAVE_KEY: R.VERSION}
	for classe in ["Tank", "Chasseur"]:
		var hero := {"level": 60}
		for app: Dictionary in M.options(classe, 0):
			check(not R.description(classe, app.id).is_empty(), classe + app.id)
			check(M.choose(classe, hero, 0, app.id, false) == "", "approche")
			for way: Dictionary in M.options(classe, 1):
				check(not R.description(classe, way.id).is_empty(), classe + way.id)
				check(M.choose(classe, hero, 1, way.id, false) == "", "voie")
				for stage in [2, 3]:
					for option: Dictionary in M.options(classe, stage, way.id):
						check(not R.description(classe, option.id).is_empty(), classe + option.id)
						check(M.choose(classe, hero, stage, option.id, false) == "", "choix")
						var before := hero.duplicate(true)
						var snap := R.snapshot(save, classe, hero)
						check(snap[M.KEYS[stage]] == option.id, "snapshot filtré")
						check(R.snapshot({}, classe, hero).is_empty(), "ancienne partie")
						check(R.snapshot({R.SAVE_KEY: 2}, classe, hero).is_empty(), "version future")
						check(hero == before, "lecture pure")
						snap.clear()
						check(hero == before, "pas d'alias")
	var tank := unit("Tank", 0)
	var hunter := unit("Chasseur", 0)
	var target := unit("Enemy", 1, "enemy")
	var a := with_choice(tank, "approach", "percee")
	check(is_equal_approx(R.damage_multiplier(a, target, "phys"), 1.0), "percée immobile")
	a.elan = 1
	check(is_equal_approx(R.damage_multiplier(a, target, "phys"), 1.1), "percée après mouvement")
	target.x = 2
	check(is_equal_approx(R.damage_multiplier(a, target, "phys"), 1.0), "percée hors contact")
	var guard := with_choice(tank, "approach", "garde_proximite")
	check(is_equal_approx(R.cover_pct(guard), 8.0), "protection proximité")
	guard[R.SNAP] = {"approach": "garde_proximite", "technique": "interception", "vocation": "sentinelle"}
	check(is_equal_approx(R.cover_pct(guard), 25.0), "protection plafonnée")
	tank._mastery_cover = R.cover_pct(guard)
	check(is_equal_approx(R.damage_multiplier(target, tank, "phys"), 0.75), "allié couvert")
	check(is_equal_approx(R.damage_multiplier(target, tank, "phys", "field"), 1.0), "pas de couverture sur glyphe")
	var aim := with_choice(hunter, "approach", "tir_pose")
	target.x = 4
	check(is_equal_approx(R.damage_multiplier(aim, target, "phys"), 1.1), "tir posé")
	aim.x = 1
	check(is_equal_approx(R.damage_multiplier(aim, target, "phys"), 1.0), "aperçu IA : déplacement virtuel")
	var moving := with_choice(aim, "approach", "tir_mobile")
	check(is_equal_approx(R.damage_multiplier(moving, target, "phys"), 1.1), "tir mobile")
	var trapper := with_choice(hunter, "voie", "trappeur")
	check(R.trap_damage(trapper, 100) == 110, "piège")
	check(is_equal_approx(R.damage_multiplier(trapper, target, "phys", "field"), 1.1), "glyphe")
	check(is_equal_approx(R.damage_multiplier(trapper, target, "phys"), 1.0), "aucun bonus direct")
	var reactive := with_choice(hunter, "technique", "piege_reactif")
	check(R.trap_slow(reactive) == 1, "entrave du piège")
	check(R.trap_slow(hunter) == 0, "piège historique")
	var network := with_choice(hunter, "technique", "reseau_balises")
	target._mastery_beacon_owners = [12]
	check(is_equal_approx(R.damage_multiplier(network, target, "phys"), 1.12), "balise du lanceur")
	target._mastery_beacon_owners = [13]
	check(is_equal_approx(R.damage_multiplier(network, target, "phys"), 1.0), "balise étrangère")
	var capped := hunter.duplicate(true)
	capped[R.SNAP] = {"approach": "tir_pose", "voie": "faucon", "technique": "visee", "vocation": "sniper"}
	check(is_equal_approx(R.damage_multiplier(capped, target, "phys"), 1.3), "cumul plafonné")
	target.team = "player"
	check(is_equal_approx(R.damage_multiplier(capped, target, "phys"), 1.0), "tir ami inchangé")
	target.team = "enemy"
	target.terrain = true
	check(is_equal_approx(R.damage_multiplier(capped, target, "phys"), 1.0), "construction inchangée")
	var paladin := with_choice(tank, "vocation", "paladin")
	tank.current_pv = 39
	check(is_equal_approx(R.heal_multiplier(paladin, tank), 1.15), "soin d'urgence")
	tank.current_pv = 40
	check(is_equal_approx(R.heal_multiplier(paladin, tank), 1.0), "seuil strict")
	print("Phase 5.2 : %d contrôles, %d échecs" % [checks, failures])
	quit(0 if failures == 0 else 1)
