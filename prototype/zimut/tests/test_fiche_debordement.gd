extends SceneTree
## test_fiche_debordement.gd — Fiche Personnages : aucun élément ne dépasse à droite de l'écran
## (écran de téléphone 1920×1080 → 1600×900 après mise à l'échelle), pour chaque classe et chaque onglet.
## Avant déc. 2026, l'onglet SORTS du Chasseur ou de l'Invocateur poussait FERMER, BUILDS et PM hors de l'écran.
## Lancement : godot --headless --path . -s tests/test_fiche_debordement.gd
var fails: int = 0

func _init() -> void:
	_boot.call_deferred()

func _offenders(n: Node, w: float, out: Array) -> bool:
	var any_child := false
	for c: Node in n.get_children():
		if _offenders(c, w, out):
			any_child = true
	if n is Control and (n as Control).is_visible_in_tree():
		var r: Rect2 = (n as Control).get_global_rect()
		if r.end.x > w + 2.0 and not any_child:
			var txt: String = ""
			if n is Label: txt = (n as Label).text.left(50)
			elif n is Button: txt = (n as Button).text.left(50)
			out.append("%s [%s] x=%d..%d min=%d « %s »" % [n.name, n.get_class(), int(r.position.x), int(r.end.x), int((n as Control).get_combined_minimum_size().x), txt])
			return true
		return any_child or r.end.x > w + 2.0
	return any_child

func _boot() -> void:
	var W: int = int(OS.get_environment("DW")) if OS.get_environment("DW") != "" else 1920
	var H: int = int(OS.get_environment("DH")) if OS.get_environment("DH") != "" else 1080
	root.size = Vector2i(W, H)
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(4, "Diag")
	pm.rebuild_team(d, ["Chasseur", "Mage", "Heal"])
	d["heroes_unlocked"] = pm.class_names()
	var classes: Array = pm.class_names()
	for c: String in classes:
		var e: Dictionary = pm.roster_entry(d, c)
		e["level"] = 45
		e["xp"] = pm.xp_for_level(45)
		Builds.on_level_up(d, c, 1, 45)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	for c: String in HeroUnlock.ACTIVE_CLASSES:
		ui.open(d, 4, c)
		for tab: String in ["hero", "stats", "spells", "gear", "mastery", "talents", "builds"]:
			ui._tab = tab
			for tv: String in (["voies", "adv", "tronc"] if tab == "talents" else [""]):
				if tv != "": ui._talent_view = tv
				ui.refresh()
				await process_frame
				await process_frame
				var out: Array = []
				_offenders(ui, float(W), out)
				print(("  ok  " if out.is_empty() else "  ÉCHEC  ") + "%s / %s %s : %d élément(s) hors écran" % [c, tab, tv, out.size()])
				if not out.is_empty():
					fails += 1
				for l: String in out.slice(0, 6):
					print("      " + l)
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
