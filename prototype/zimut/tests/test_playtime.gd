extends SceneTree
## V46 : compteur de temps de jeu par partie (total + par mode).
var fails := 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c: fails += 1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var pt: Node = root.get_node("PlayTimer")
	ck(pt != null, "autoload PlayTimer présent")

	# Nouvelle partie : champs de temps initialisés à 0
	var d: Dictionary = pm.new_game(3, "Horloge")
	ck(pm.playtime_total(d) == 0, "nouvelle partie : temps total = 0")
	ck(pm.playtime_mode(d, "tactique") == 0 and pm.playtime_mode(d, "adventure") == 0
		and pm.playtime_mode(d, "conquest") == 0, "nouvelle partie : temps par mode = 0")

	# add_playtime : incrémente le total et le mode, et persiste sur disque
	pm.add_playtime(3, d, "tactique", 90.0)
	pm.add_playtime(3, d, "tactique", 30.0)
	pm.add_playtime(3, d, "adventure", 3661.0)
	var r: Dictionary = pm.load_save(3)
	ck(pm.playtime_total(r) == 3781, "total persisté = 90+30+3661 = %d s" % pm.playtime_total(r))
	ck(pm.playtime_mode(r, "tactique") == 120, "tactique = 120 s")
	ck(pm.playtime_mode(r, "adventure") == 3661, "adventure = 3661 s")
	ck(pm.playtime_mode(r, "conquest") == 0, "conquest = 0 s (non joué)")

	# list_saves expose le temps total pour l'affichage des vignettes
	var found: bool = false
	for sv: Dictionary in pm.list_saves():
		if int(sv["id"]) == 3:
			found = true
			ck(int(sv["playtime"]) == 3781, "list_saves : playtime = %d" % int(sv["playtime"]))
	ck(found, "list_saves : la partie 4 est listée")

	# Migration : une ancienne sauvegarde sans les champs est complétée au chargement
	var legacy: Dictionary = pm.new_game(4, "Ancienne")
	legacy.erase("playtime")
	legacy.erase("playtime_modes")
	pm.write_save(4, legacy)
	var rl: Dictionary = pm.load_save(4)
	ck(rl.has("playtime") and pm.playtime_total(rl) == 0, "migration : playtime ajouté (= 0)")
	ck(rl.has("playtime_modes") and pm.playtime_mode(rl, "tactique") == 0, "migration : playtime_modes ajouté")

	# Le compteur en mémoire reflète la sauvegarde active (GameManager)
	var gm: Node = root.get_node("GameManager")
	gm.active_slot = 3
	gm.active_save = pm.load_save(3)
	pt.flush()
	pt.resume_tactique()
	ck(pt.get("_running") == true and String(pt.get("_mode")) == "tactique", "timer démarré en mode tactique")
	# Simule 2 s de jeu et force l'écriture
	pt.set("_elapsed", 2.0)
	pt.flush()
	var r2: Dictionary = pm.load_save(3)
	ck(pm.playtime_total(r2) == 3783, "timer : +2 s persistés (%d)" % pm.playtime_total(r2))
	ck(pm.playtime_mode(r2, "tactique") == 122, "timer : mode tactique incrémenté (122 s)")

	# Sans partie active, rien n'est écrit
	gm.active_save = {}
	gm.active_slot = -1
	pt.set("_elapsed", 5.0)
	pt.flush()
	var r3: Dictionary = pm.load_save(3)
	ck(pm.playtime_total(r3) == 3783, "sans partie active : le temps n'est pas écrit")

	# Routage de l'exploration et du combat dans le même compteur, distinct de la 3D.
	var iso_save := {"campaign_mode": "adventure", "adventure_view": "iso"}
	var world_save := {"campaign_mode": "adventure", "adventure_view": "open3d"}
	ck(pt.mode_for_scene("res://scenes/AdventureIso.tscn", iso_save) == "adventure", "exploration ISO → Aventure")
	ck(pt.mode_for_scene("res://scenes/IsoCombat.tscn", iso_save) == "adventure", "combat ISO → Aventure")
	ck(pt.mode_for_scene("res://scenes/AdventureOpen3D.tscn", world_save) == "openworld", "exploration 3D → Monde ouvert")
	ck(pt.mode_for_scene("res://scenes/Main.tscn", world_save) == "openworld", "combat 3D → Monde ouvert")
	ck(pt.mode_for_scene("res://scenes/Main.tscn", {}) == "tactique", "combat tactique indépendant")
	ck(pt.mode_for_scene("res://scenes/Main.tscn", {"campaign_mode": "conquest"}) == "conquest", "combat conquête → Conquête")
	ck(pt.mode_for_scene("res://scenes/SaveSlots.tscn", iso_save) == "", "menu sans compteur")
	var routed: Dictionary = pm.new_game(4, "Temps ISO")
	gm.active_slot = 4
	gm.active_save = routed
	pt._pause()
	pt._start(pt.mode_for_scene("res://scenes/AdventureIso.tscn", iso_save))
	pt.set("_elapsed", 12.0)
	pt._start(pt.mode_for_scene("res://scenes/IsoCombat.tscn", iso_save))
	ck(float(pt.get("_elapsed")) == 12.0, "transition exploration-combat sans perdre la durée")
	pt.set("_elapsed", 23.0)
	pt._start(pt.mode_for_scene("res://scenes/AdventureOpen3D.tscn", world_save))
	pt.set("_elapsed", 7.0)
	pt._pause()
	var timed: Dictionary = pm.load_save(4)
	ck(pm.playtime_mode(timed, "adventure") == 23 and pm.playtime_mode(timed, "openworld") == 7, "durées ISO et 3D persistées séparément")
	ck(pm.playtime_mode(timed, "tactique") == 0 and pm.playtime_total(timed) == 30, "total fidèle sans attribution tactique")
	gm.active_save = {}
	gm.active_slot = -1

	# Formatage des durées
	ck(pm.format_playtime(0) == "0 s", "format 0 s")
	ck(pm.format_playtime(45) == "45 s", "format 45 s")
	ck(pm.format_playtime(120) == "2 min", "format 2 min")
	ck(pm.format_playtime(3661) == "1 h 01", "format 1 h 01")

	# V97 : garde-fous contre un temps gonflé
	gm.active_slot = 3
	gm.active_save = pm.load_save(3)
	pt.flush()
	pt.resume_tactique()
	pt.set("_elapsed", 0.0)
	pt.set("_idle", 0.0)
	pt.set("_focused", true)
	pt._process(5000.0)   # un énorme « delta » (retour de veille) ne compte que MAX_STEP
	ck(absf(float(pt.get("_elapsed")) - 1.0) < 0.01, "delta plafonné à 1 s (%s)" % str(pt.get("_elapsed")))
	pt.set("_elapsed", 0.0)
	pt.set("_focused", false)
	pt._process(0.5)
	ck(float(pt.get("_elapsed")) == 0.0, "appli en arrière-plan : rien n'est compté")
	pt.set("_focused", true)
	pt.set("_idle", 601.0)
	pt._process(0.5)
	ck(float(pt.get("_elapsed")) == 0.0, "10 min sans action : le compteur s'arrête")
	pt._input(InputEventScreenTouch.new())
	pt._process(0.5)
	ck(absf(float(pt.get("_elapsed")) - 0.5) < 0.01, "une action du joueur relance le compteur")
	pt.set("_elapsed", 0.0)
	pt.flush()

	# Réparation unique d'un compteur gonflé (> 36 h dans un mode)
	var bad: Dictionary = pm.new_game(4, "Gonflée")
	bad["playtime_modes"] = {"adventure": 5 * 86400, "tactique": 600}
	bad["playtime"] = 5 * 86400 + 600
	bad["playtime_v"] = 1
	pm.write_save(4, bad)
	var rb: Dictionary = pm.load_save(4)
	ck(pm.playtime_mode(rb, "adventure") == 0, "réparation : mode gonflé remis à 0")
	ck(pm.playtime_mode(rb, "tactique") == 600 and pm.playtime_total(rb) == 600, "réparation : le reste est conservé, total recalculé")
	pm.add_playtime(4, rb, "adventure", 120.0)
	var rb2: Dictionary = pm.load_save(4)
	ck(pm.playtime_mode(rb2, "adventure") == 120, "après réparation : le temps repart normalement")

	pm.delete_save(3)
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
