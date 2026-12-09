extends SceneTree
## Bout en bout : configuration d'un héros changée via le bouton « Héros » de la carte Aventure Iso
## (sorts actifs du build, points de caractéristiques, équipement), puis déplacement sur la carte
## (sauvegarde de la carte), puis combat : le héros entre en combat avec la nouvelle configuration.
##   godot --headless --path . -s tests/test_aventure_heros_combat.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	create_timer(240.0).timeout.connect(func() -> void: print("délai dépassé"); quit(2))
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var d: Dictionary = pm.new_game(4, "TestHerosCombat")
	pm.rebuild_team(d, ["Sylvain", "Chasseur", "Tank"])
	d["campaign_mode"] = "adventure"
	pm.adventure_state(d)
	# assez de niveaux pour avoir plusieurs sorts et des points à placer
	var ent: Dictionary = pm.roster_entry(d, "Chasseur")
	ent["level"] = 30
	ent["unspent"] = int(ent.get("unspent", 0)) + 40
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await create_timer(1.0).timeout
	if sc.has_method("_close_modal"):
		sc.call("_close_modal")
	await process_frame

	# ── fiche des héros ouverte depuis la carte ──
	sc.call("_open_heroes")
	var ui: Node = sc.get("_overlay")
	ck(ui != null, "fiche des héros ouverte depuis la carte")
	var save: Dictionary = ui.get("_save")
	var unlocked: Array[String] = Builds.unlocked_spell_names(save, "Chasseur")
	ck(unlocked.size() >= 3, "le Chasseur a plusieurs sorts débloqués (%d)" % unlocked.size())
	var wanted: Array = [unlocked[0], unlocked[unlocked.size() - 1]]
	Builds.set_active_spells(save, "Chasseur", wanted)
	var agi0: int = int(pm.member_stats(save, {"classe": "Chasseur", "equipment": {}})["agility"])
	for i: int in range(5):
		pm.invest_point(save, "Chasseur", "agility")
	ui.call("_persist")
	var agi1: int = int(pm.member_stats(save, {"classe": "Chasseur", "equipment": {}})["agility"])
	ui.emit_signal("closed")
	await process_frame

	# ── déplacement sur la carte : sauvegarde de la carte ──
	sc.get("manager").call("persist")
	ck(Builds.active_spells(pm.load_save(4), "Chasseur") == wanted, "sorts actifs toujours enregistrés après la sauvegarde de la carte")

	# ── combat ──
	var mobs: Array = sc.get("manager").call("mobs")
	sc.call("_go_combat", mobs[0])
	await process_frame
	await process_frame
	await create_timer(0.5).timeout
	var ch: Dictionary = {}
	for p: Dictionary in gm.players:
		if String(p["classe"]) == "Chasseur":
			ch = p
	ck(not ch.is_empty(), "le Chasseur est en combat")
	var names: Array = []
	for s: Dictionary in ch.get("spells", []):
		names.append(String(s["name"]))
	ck(names.size() == wanted.size() and names.has(wanted[0]) and names.has(wanted[1]),
		"en combat : exactement les sorts du build modifié (%s)" % str(names))
	ck(agi1 > agi0, "les points investis augmentent l'agilité (%d → %d)" % [agi0, agi1])
	ck(int(ch.get("agility", -1)) == agi1, "en combat : caractéristiques à jour (agilité %d → %d, combat %d)" % [agi0, agi1, int(ch.get("agility", -1))])
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
