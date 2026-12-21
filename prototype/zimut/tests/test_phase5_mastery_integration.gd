extends SceneTree
## Vérifications d'intégration dans le vrai projet ; aucune écriture de slot.
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var pm: Node = root.get_node("/root/ProgressionManager")
	var data: Dictionary = pm._fresh_save()
	pm.ensure_roster(data)
	for classe: String in MasteryProgression.ACTIVE_CLASSES:
		var hero: Dictionary = pm.roster_entry(data, classe)
		check(hero.has(MasteryProgression.STATE), "entrée moderne préparée : " + classe)
		check(MasteryProgression.unlocked_stage(classe, hero) == 0, "Vagabond au départ : " + classe)
	check(not pm.roster_entry(data, "Druide").has(MasteryProgression.STATE), "historique non converti")

	var tank: Dictionary = pm.roster_entry(data, "Tank")
	data["team"] = [{"classe": "Tank", "equipment": {}}]
	data["heroes_unlocked"] = ["Tank"]
	tank["level"] = 9
	tank["xp"] = pm.xp_for_level(10) - 1
	data["player"] = {"level": 10, "xp": pm.xp_for_level(10)}
	pm.award_xp(data, 20)
	check(int(tank.get("level", 0)) == 10, "niveau individuel franchi")
	check(int(tank[MasteryProgression.STATE].get("highest_stage", -1)) == 1, "Adepte persisté lors du gain d'XP")

	# Les choix préparés n'affectent pas encore le calcul historique.
	var member: Dictionary = data["team"][0]
	var before: Dictionary = pm.member_stats(data, member)
	check(MasteryProgression.choose("Tank", tank, 0, "garde_proximite", false) == "", "choix approche")
	check(MasteryProgression.choose("Tank", tank, 1, "rempart", false) == "", "choix voie")
	check(pm.member_stats(data, member) == before, "aucun effet prématuré sur caractéristiques")
	var b0: int = Builds.create_build(data, "Tank", "Protection")
	check(b0 == 0, "création build")
	Builds.activate(data, "Tank", b0)
	check(MasteryProgression.choices("Tank", tank).get("voie") == "rempart", "copie de la voie")
	check(MasteryProgression.choose("Tank", tank, 1, "briseur", false) == "", "voie différente du build")
	Builds.deactivate(data, "Tank")
	check(MasteryProgression.choices("Tank", tank).get("voie") == "briseur", "désactivation conserve la sélection")
	Builds.activate(data, "Tank", b0)
	Builds.delete_build(data, "Tank", b0)
	check(MasteryProgression.choices("Tank", tank).get("voie") == "briseur", "suppression conserve la sélection")
	check(data["heroes_unlocked"] == ["Tank"], "recrutement inchangé")
	print("Phase 5 mastery integration : %d échecs" % failures)
	quit(1 if failures else 0)
