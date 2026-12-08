extends SceneTree
## Sorts partagés renommés par classe (déc. 2026) : données cohérentes et sauvegardes converties.
##   godot --headless --path . -s tests/test_renommage_sorts.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var R: Dictionary = pm.CLASS_SPELL_RENAMES
	# Données : plus aucun nom partagé par plusieurs classes (hors invocations communes)
	var f := FileAccess.open("res://data/sorts.txt", FileAccess.READ)
	f.get_line()
	var by_name: Dictionary = {}
	var by_class: Dictionary = {}
	while not f.eof_reached():
		var c: PackedStringArray = f.get_line().split(",")
		if c.size() < 2:
			continue
		by_name[c[1]] = int(by_name.get(c[1], 0)) + 1
		if not by_class.has(c[0]):
			by_class[c[0]] = {}
		by_class[c[0]][c[1]] = true
	var dups: Array = []
	for n: String in by_name.keys():
		if int(by_name[n]) > 1 and not n.begins_with("Invoquer "):
			dups.append(n)
	ck(dups.is_empty(), "aucun nom de sort partagé entre classes %s" % [dups])
	var all_ok: bool = true
	for cl: String in R.keys():
		for old: String in R[cl].keys():
			if not by_class[cl].has(R[cl][old]) or by_class[cl].has(old):
				all_ok = false
				print("    manque : ", cl, " ", old, " -> ", R[cl][old])
	ck(all_ok, "chaque classe a ses nouveaux noms (28)")
	# Sauvegarde ancienne : niveaux de sorts et builds convertis, classe par classe
	var d: Dictionary = pm.new_game(4, "Renommage")
	pm.rebuild_team(d, ["Assassin", "Tank", "Sylvain"])
	var ea: Dictionary = pm.roster_entry(d, "Assassin")
	ea["spell_levels"] = {"Pas de côté": 3, "Cri de guerre": 2}
	ea["builds"] = [{"name": "B1", "spells": ["Entrave", "Lame fatale"]}]
	var et: Dictionary = pm.roster_entry(d, "Tank")
	et["spell_levels"] = {"Cri de guerre": 2, "Second souffle": 4}
	pm.ensure_roster(d)
	ck(int(ea["spell_levels"].get("Pas de l'ombre", 0)) == 3 and not ea["spell_levels"].has("Pas de côté"), "Assassin : Pas de côté -> Pas de l'ombre (niveau gardé)")
	ck(ea["spell_levels"].has("Soif de sang"), "Assassin : Cri de guerre -> Soif de sang")
	ck((ea["builds"][0]["spells"] as Array).has("Fil d'acier"), "build converti (Entrave -> Fil d'acier)")
	ck(et["spell_levels"].has("Cri de guerre"), "Tank garde Cri de guerre")
	ck(int(et["spell_levels"].get("Reprendre son souffle", 0)) == 4, "Tank : Second souffle -> Reprendre son souffle")
	pm.delete_save(4)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
