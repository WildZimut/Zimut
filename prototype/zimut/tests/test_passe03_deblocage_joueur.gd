extends SceneTree
## Passe 03 — Déblocage des quêtes principales au niveau 10 du JOUEUR (pas des héros).
## Le seuil suivait save["level"] = frontière de difficulté (moyenne des héros de l'équipe +
## victoires) : un joueur avec des héros nivelés ouvrait la chaîne trop tôt. Le niveau joueur est
## data["player"]["level"] (V47, plafond des héros, XP propres).
##   godot --headless --path . -s tests/test_passe03_deblocage_joueur.gd

var fails: int = 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var QM: GDScript = load("res://scripts/QuestsMain.gd")
	var PM: GDScript = load("res://scripts/ProgressionManager.gd")
	var HU: GDScript = load("res://scripts/HeroUnlock.gd")
	ck(QM != null and PM != null and HU != null, "QuestsMain, ProgressionManager et HeroUnlock se chargent")
	ck(int(QM.unlock_level()) == 10, "seuil par défaut : niveau joueur 10")

	# ── Le bug : héros nivelés (frontière haute) mais joueur bas → toujours verrouillé ──
	var heroissime: Dictionary = {"level": 25, "victories": 30, "player": {"level": 7, "xp": 0},
		"zones_unlocked": ["foret_sylve"]}
	ck(not QM.unlocked(heroissime, "foret_sylve"),
		"frontière héros 25, joueur 7 : la chaîne Sylve reste verrouillée (le seuil ne suit plus les héros)")
	ck(QM.current({"zones_unlocked": ["foret_sylve"]}, "foret_sylve", heroissime).is_empty(),
		"aucune quête principale courante tant que le joueur est sous le seuil")
	ck(QM.mark_for({"zones_unlocked": ["foret_sylve"]}, "foret_sylve", "orlane", heroissime) == "",
		"aucune marque « ? » tant que le joueur est sous le seuil")

	# ── Au niveau joueur 10 : la chaîne Sylve s'ouvre, même avec des héros bas ──────
	var debutant: Dictionary = {"level": 10, "victories": 0, "player": {"level": 10, "xp": 0},
		"zones_unlocked": ["foret_sylve"]}
	ck(QM.unlocked(debutant, "foret_sylve"), "joueur 10 : la chaîne Sylve est débloquée")
	ck(not QM.current({"zones_unlocked": ["foret_sylve"]}, "foret_sylve", debutant).is_empty(),
		"joueur 10 : une quête principale est courante")

	# ── Seuil par nation : Sylve 10, Brasier 13 (niveau joueur) ────────────────────
	ck(not QM.unlocked(debutant, "brasier_cendres"), "joueur 10 : la chaîne Brasier reste verrouillée (13)")
	var j13: Dictionary = {"level": 30, "player": {"level": 13, "xp": 0}}
	ck(QM.unlocked(j13, "brasier_cendres"), "joueur 13 : la chaîne Brasier s'ouvre")

	# ── Anciennes sauvegardes / appels de test sans "player" : repli sur save["level"] ──
	ck(QM.unlocked({"level": 12}, "foret_sylve"), "repli (sans \"player\") : save[\"level\"] 12 → débloqué")
	ck(not QM.unlocked({"level": 9}, "foret_sylve"), "repli (sans \"player\") : save[\"level\"] 9 → verrouillé")

	# ── Une vraie sauvegarde neuve porte bien le niveau joueur ─────────────────────
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "Passe03Deblocage")
	ck(int(HU.player_level(data)) == 1, "sauvegarde neuve : niveau joueur 1 (chaîne verrouillée au départ)")
	ck(not QM.unlocked(data, "foret_sylve"), "sauvegarde neuve : quêtes principales verrouillées")

	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
