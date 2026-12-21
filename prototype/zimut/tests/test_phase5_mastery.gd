extends SceneTree
## Phase 5.1 : domaine seul, sans scène, sans sauvegarde disque ni effets de combat.
const M = preload("res://scripts/MasteryProgression.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func _initialize() -> void:
	for level in [1, 9, 10, 29, 30, 59, 60, 100]:
		var expected := 3 if level >= 60 else (2 if level >= 30 else (1 if level >= 10 else 0))
		check(M.stage_for_level(level) == expected, "palier %d" % level)
		for classe: String in M.ACTIVE_CLASSES:
			var hero := {"level": level, "xp": 123, "spell_levels": {"test": 8}}
			M.ensure_entry(classe, hero)
			check(M.unlocked_stage(classe, hero) == expected, "%s niveau %d" % [classe, level])
			check(hero.xp == 123 and hero.spell_levels.test == 8, "progression inchangée")
			var before := hero.duplicate(true)
			M.ensure_entry(classe, hero)
			check(hero == before, "migration idempotente")

	# Quatre choix successifs, tous les chemins des six classes, sans trahir les voies.
	for classe: String in M.ACTIVE_CLASSES:
		var approaches := M.options(classe, 0)
		var ways := M.options(classe, 1)
		check(approaches.size() == 2 and ways.size() == 2, classe + " deux approches et deux voies")
		for approach: Dictionary in approaches:
			for way: Dictionary in ways:
				var techniques := M.options(classe, 2, way.id)
				var vocations := M.options(classe, 3, way.id)
				check(techniques.size() == 2 and vocations.size() == 2, classe + " deux techniques/vocations")
				for technique: Dictionary in techniques:
					for vocation: Dictionary in vocations:
						var hero := {"level": 1}
						M.ensure_entry(classe, hero)
						check(M.choose(classe, hero, 0, approach.id, false) == "", "choix Vagabond")
						check(M.choose(classe, hero, 1, way.id, false) != "", "Adepte non disponible Lv1")
						hero.level = 10
						check(M.choose(classe, hero, 1, way.id, false) == "", "choix Adepte")
						hero.level = 29
						check(M.choose(classe, hero, 2, technique.id, false) != "", "Maître interdit Lv29")
						hero.level = 30
						check(M.choose(classe, hero, 2, technique.id, false) == "", "choix Maître")
						hero.level = 59
						check(M.choose(classe, hero, 3, vocation.id, false) != "", "Héros interdit Lv59")
						hero.level = 60
						check(M.choose(classe, hero, 3, vocation.id, false) == "", "choix Héros")
						check(M.choices(classe, hero).size() == 4, "quatre choix actifs")
						check(M.label(classe, hero) == "Héros", "libellé Héros")
						check(M.options(classe, 3, "inconnue").is_empty(), "vocation incompatible")

	# Migration d'une vraie configuration historique.
	var legacy := {"level": 18, "xp": 4231, "hero_mastery": 2, "voie": {"main": "rempart",
		"ranks": {"rempart": 4}, "adv": "", "changes": 2},
		"talents": {"points": 3, "unlocked": {"def_vita": true}},
		"play_style": "protecteur", "spell_levels": {"Protection": 4},
		"equipment": {"arme": {"name": "Marteau"}}, "build_index": -1, "builds": []}
	var original := legacy.duplicate(true)
	M.ensure_entry("Tank", legacy)
	check(M.label("Tank", legacy) == "Maître", "Maître déjà acquis conservé sous Lv30")
	check(M.choices("Tank", legacy).get("voie") == "rempart", "voie migrée")
	var without_new_key := legacy.duplicate(true)
	without_new_key.erase(M.STATE)
	check(without_new_key == original, "sauvegarde historique intacte hors clé additive")
	check(M.choose("Tank", legacy, 2, "interception", false) == "", "technique acquise rétroactivement")
	var no_change := legacy.duplicate(true)
	check(M.choose("Tank", legacy, 1, "briseur", true) != "", "changement en combat refusé")
	check(not M.reset_choices("Tank", legacy, true), "reset en combat refusé")
	check(legacy == no_change, "aucun effet de bord du refus en combat")
	check(M.choose("Tank", legacy, 2, "percussion", false) != "", "technique de l'autre voie interdite")
	check(M.choices("Tank", legacy).get("technique") == "interception", "choix précédent conservé")
	check(M.choose("Tank", legacy, 1, "briseur", false) == "", "changement de voie gratuit")
	check(not M.choices("Tank", legacy).has("technique"), "technique dépendante libérée")
	check(legacy.voie == original.voie and legacy.talents == original.talents, "ancien build inchangé")
	check(M.reset_choices("Tank", legacy, false), "reset moderne gratuit")
	check(M.choices("Tank", legacy).is_empty() and M.unlocked_stage("Tank", legacy) == 2, "maîtrise conservée après reset")

	var inactive_legacy := {"level": 18, "build_index": -1, "builds": [
		{"voie": {"main": "rempart", "ranks": {"rempart": 4}}}]}
	M.ensure_entry("Tank", inactive_legacy)
	check(M.unlocked_stage("Tank", inactive_legacy) == 2, "ancien rang d'un build inactif conservé")
	var empty := {"level": 60}
	var unchanged := empty.duplicate(true)
	check(M.choose("Tank", empty, 3, "paladin", false) != "", "vocation sans voie refusée")
	check(empty == unchanged, "choix invalide ne modifie pas une entrée non migrée")

	var old_adv := {"level": 45, "hero_mastery": 2, "voie": {"main": "rempart",
		"ranks": {"rempart": 4}, "adv": "paladin", "adv_rank": 3}}
	M.ensure_entry("Tank", old_adv)
	check(M.unlocked_stage("Tank", old_adv) == 2, "ancienne avancée ne débloque pas Héros avant 60")
	check(old_adv.voie.adv == "paladin" and old_adv.voie.adv_rank == 3, "avancée acquise intacte")
	check(not M.choices("Tank", old_adv).has("vocation"), "vocation moderne non anticipée")
	var veteran := {"level": 70, "voie": {"main": "rempart", "adv": "paladin", "ranks": {"rempart": 4}}}
	M.ensure_entry("Tank", veteran)
	check(M.choices("Tank", veteran).get("vocation") == "paladin", "vocation déjà acquise au niveau 60+")

	# Trois configurations indépendantes, y compris les builds migrés.
	var hero := {"level": 60, "build_index": -1, "builds": []}
	M.ensure_entry("Tank", hero)
	M.choose("Tank", hero, 0, "garde_proximite", false)
	M.choose("Tank", hero, 1, "rempart", false)
	M.choose("Tank", hero, 2, "interception", false)
	M.choose("Tank", hero, 3, "paladin", false)
	var b0 := {"name": "Défense"}
	M.initialize_build("Tank", hero, b0, {})
	hero.builds.append(b0)
	var b1 := {"name": "Offense", "voie": {"main": "briseur", "adv": "fracasseur"}}
	M.initialize_build("Tank", hero, b1, {"voie": b1.voie})
	hero.builds.append(b1)
	hero.build_index = 1
	check(M.choices("Tank", hero).get("voie") == "briseur", "build migré séparément")
	check(M.choose("Tank", hero, 2, "percussion", false) == "", "technique par build")
	check(M.choose("Tank", hero, 3, "paladin", false) != "", "vocation d'une autre voie interdite")
	hero.build_index = 0
	check(M.choices("Tank", hero).get("technique") == "interception", "retour build défense")
	check(M.choices("Tank", hero).get("vocation") == "paladin", "vocation par build")
	hero.build_index = 1
	M.preserve_free_choices("Tank", hero)
	hero.build_index = -1
	check(M.choices("Tank", hero).get("technique") == "percussion", "mode libre conserve le build quitté")
	M.choose("Tank", hero, 2, "elan", false)
	hero.build_index = 1
	check(M.choices("Tank", hero).get("technique") == "percussion", "copie indépendante du mode libre")
	var restored: Dictionary = JSON.parse_string(JSON.stringify(hero))
	M.ensure_entry("Tank", restored)
	check(M.choices("Tank", restored) == M.choices("Tank", hero), "aller-retour JSON")
	check(M.unlocked_stage("Tank", restored) == 3, "Héros persistant")

	var future := {"level": 60, M.STATE: {"version": 99, "choices": {"unknown": "preserve"}}}
	var future_before := future.duplicate(true)
	M.ensure_entry("Tank", future)
	check(M.choose("Tank", future, 0, "garde_proximite", false) != "", "future version refusée")
	check(future == future_before, "future version conservée")
	var historical := {"level": 100, "voie": {"main": "aube"}}
	var hist_before := historical.duplicate(true)
	M.ensure_entry("Druide", historical)
	check(historical == hist_before, "classe historique non modifiée")

	print("Phase 5 mastery : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
