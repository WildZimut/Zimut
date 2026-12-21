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

func unit(classe: String, team: String = "player", x: int = 0) -> Dictionary:
	return {"classe": classe, "uid": 12 if team == "player" else 45, "team": team, "x": x, "y": 0,
		"current_pv": 100, "max_pv": 100, "statuses": [], "_start_pos": Vector2i(x, 0), "elan": 0,
		"is_active": true, "facing": Vector2i(1, 0)}

func chosen(e: Dictionary, key: String, id: String) -> Dictionary:
	var copy := e.duplicate(true)
	copy[R.SNAP] = {key: id}
	return copy

func _initialize() -> void:
	# Toutes les options distinctes des 6 classes ont une définition documentée.
	var total := 0
	for classe: String in M.ACTIVE_CLASSES:
		var ids := {}
		for option: Dictionary in M.options(classe, 0):
			ids[option.id] = true
		for way: Dictionary in M.options(classe, 1):
			ids[way.id] = true
			for stage in [2, 3]:
				for option: Dictionary in M.options(classe, stage, way.id):
					ids[option.id] = true
		check(ids.size() == 12, classe + " douze choix")
		check(R.RULES[classe].size() == ids.size(), classe + " aucune règle hors catalogue")
		for id: String in ids:
			check(not R.description(classe, id).is_empty(), classe + "/" + id)
			total += 1
		var hero := {"level": 60}
		for app: Dictionary in M.options(classe, 0):
			for way: Dictionary in M.options(classe, 1):
				for tech: Dictionary in M.options(classe, 2, way.id):
					for voc: Dictionary in M.options(classe, 3, way.id):
						check(M.choose(classe, hero, 0, app.id, false) == "", "approche")
						check(M.choose(classe, hero, 1, way.id, false) == "", "voie")
						check(M.choose(classe, hero, 2, tech.id, false) == "", "technique")
						check(M.choose(classe, hero, 3, voc.id, false) == "", "vocation")
						var snap := R.snapshot({R.SAVE_KEY: R.VERSION}, classe, hero)
						check(snap == {"approach": app.id, "voie": way.id, "technique": tech.id, "vocation": voc.id}, "parcours complet")
						check(R.snapshot({}, classe, hero).is_empty(), "compatibilité")
	check(total == 72, "72 options")
	var assassin := chosen(unit("Assassin"), "approach", "furtif")
	var enemy := unit("Enemy", "enemy", 1)
	check(is_equal_approx(R.damage_multiplier(assassin, enemy, "phys"), 1.1), "Assassin dos")
	enemy.facing = Vector2i(-1, 0)
	check(is_equal_approx(R.damage_multiplier(assassin, enemy, "phys"), 1.0), "Assassin face")
	var venom := chosen(unit("Assassin"), "technique", "propagation")
	enemy.statuses = [{"id": "poison", "turns": 2, "value": 10}]
	var before := venom.duplicate(true)
	check(R.hit_control(venom, enemy, "phys").get("id") == "slow", "Venin entrave")
	check(venom == before, "aperçu IA sans consommation")
	venom._mastery_hit_used = true
	check(R.hit_control(venom, enemy, "phys").is_empty(), "une fois par tour")
	venom._mastery_hit_used = false
	enemy.statuses.append({"id": "immune_neg", "turns": 1})
	check(R.hit_control(venom, enemy, "phys").is_empty(), "immunité")
	enemy.statuses.clear()
	check(R.hit_control(venom, enemy, "phys").is_empty(), "pas de poison")
	var heal := chosen(unit("Heal"), "approach", "prevention")
	var ally := unit("Tank")
	ally.current_pv = 80
	check(is_equal_approx(R.heal_guard(heal, ally), 10.0), "prévention santé haute")
	ally.current_pv = 100
	check(R.heal_guard(heal, ally) == 0.0, "pas de bonus sans guérison")
	ally.current_pv = 30
	check(R.heal_guard(heal, ally) == 0.0, "priorité secours")
	var rescue := chosen(heal, "approach", "secours")
	check(is_equal_approx(R.heal_multiplier(rescue, ally), 1.15), "secours")
	var bastion := chosen(heal, "vocation", "bastion")
	check(is_equal_approx(R.heal_guard(bastion, ally), 18.0), "Bastion")
	bastion._mastery_heal_used = true
	check(R.heal_guard(bastion, ally) == 0.0, "une protection par tour")
	var mage := chosen(unit("Mage"), "approach", "focalisation")
	check(is_equal_approx(R.damage_multiplier(mage, enemy, "mag"), 1.1), "Mage focalisé")
	check(is_equal_approx(R.damage_multiplier(mage, enemy, "phys"), 1.0), "pas de bonus physique")
	mage.elan = 1
	check(is_equal_approx(R.damage_multiplier(mage, enemy, "mag"), 1.0), "déplacement")
	var cold := chosen(unit("Mage"), "technique", "terrain_gele")
	enemy.tile = "glace"
	check(R.hit_control(cold, enemy, "mag").get("value") == 1.0, "glace")
	enemy.tile = ""
	check(R.hit_control(cold, enemy, "mag").is_empty(), "sol normal")
	var sylvan := chosen(unit("Sylvain"), "approach", "compagnon")
	check(R.summon_hp(sylvan, 100) == 110, "invocation renforcée")
	sylvan[R.SNAP] = {"approach": "compagnon", "technique": "symbiose", "vocation": "esprit_bois"}
	check(R.summon_hp(sylvan, 100) == 130, "PV invocation plafonnés")
	var protector := chosen(unit("Sylvain"), "technique", "bosquet_protecteur")
	ally._mastery_summon_owners = [12]
	check(R.heal_guard(protector, ally) == 15.0, "près de sa propre invocation")
	ally._mastery_summon_owners = [45]
	check(R.heal_guard(protector, ally) == 0.0, "pas invocation étrangère")
	# Un même id selon la classe doit donner des règles distinctes.
	check(R.RULES["Assassin"]["propagation"][0] != R.RULES["Mage"]["propagation"][0], "règles indexées par classe")
	check(R.hit_control(unit("Druide"), enemy, "mag").is_empty(), "historique")
	print("Phase 5.3 : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
