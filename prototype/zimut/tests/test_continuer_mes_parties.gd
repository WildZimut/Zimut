extends SceneTree
## Entrer (accueil) ouvre « Mes Parties » quand une partie existe, et non la sélection d'équipe.
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	root.get_node("GameSettings").tutorial_enabled = false
	pm.write_save(3, pm.new_game(3, "Continuer"))
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await create_timer(0.5).timeout
	var btn: Button = menu.find_child("Entrer", true, false) as Button
	check(btn != null, "bouton Entrer présent")
	check(menu.find_child("NouvellePartie", true, false) == null and menu.find_child("Continuer", true, false) == null, "un seul accès aux parties")
	if btn == null:
		quit(1)
		return
	btn.pressed.emit()
	await create_timer(0.8).timeout
	var cur: Node = current_scene
	var path: String = cur.scene_file_path if cur != null else ""
	check(path == "res://scenes/SaveSlots.tscn", "Entrer → Mes Parties (%s)" % path)
	check(cur != null and cur.find_child("HeroPickUI", true, false) == null, "aucun choix implicite à l'entrée")
	if cur != null:
		pm.new_game(4, "Nouveau héros")
		cur._on_slot_pressed(4)
		await create_timer(0.5).timeout
		var picker := cur.find_child("HeroPickUI", true, false) as HeroPickUI
		check(picker != null, "choix explicite après sélection de la nouvelle partie")
		if picker != null:
			check(picker._need == 1 and picker._candidates.size() == 6, "un seul héros parmi six")
			picker._set_focus("Chasseur")
			picker._on_toggle()
			picker._on_confirm()
			await process_frame
			var save: Dictionary = pm.load_save(4)
			check(save.get("heroes_unlocked", []) == ["Chasseur"] and save.get("team", []).size() == 1, "un héros sauvegardé")
			check(HeroUnlock.team_capacity(save) == 1, "une seule place au niveau 1")
		check(pm.load_save(3).get("name") == "Continuer", "ancienne partie intacte")
		pm.delete_save(4)
	pm.delete_save(3)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
