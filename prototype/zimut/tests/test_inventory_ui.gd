extends SceneTree
## Fenêtre Inventaire : entrées (libres + portées), filtres, tri, sélection, broyage, fusion.
## godot --headless --path . -s tests/test_inventory_ui.gd
var _fails: int = 0
func _ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		print("  ÉCHEC ", msg)
		_fails += 1

func _find_label(node: Node, txt: String) -> Label:
	if node is Label and (node as Label).text.contains(txt):
		return node as Label
	for child in node.get_children():
		var found: Label = _find_label(child, txt)
		if found != null:
			return found
	return null

func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "InvUI")
	pm.rebuild_team(data, ["Tank", "Mage", "Heal"])
	data["inventory"] = [
		{"type": "Épée (1 main)", "name": "Épée A", "level": 3, "rarity": "commun", "force": 4},
		{"type": "Épée (1 main)", "name": "Épée B", "level": 9, "rarity": "rare", "force": 9},
		{"type": "Casque", "name": "Casque C", "level": 5, "rarity": "epique", "defense": 7},
		{"type": "Bottes", "name": "Bottes D", "level": 2, "rarity": "commun", "agility": 3},
		{"type": "Cape", "name": "Cape E", "level": 7, "rarity": "legendaire", "wisdom": 8},
	]
	data["roster"]["Tank"]["level"] = 20
	data["roster"]["Assassin"]["level"] = 20
	pm.equip_hero_item(data, "Tank", 1)          # Épée B portée par le Tank (équipe)
	pm.equip_hero_item(data, "Assassin", 3)       # Cape E portée par l'Assassin (hors équipe)
	var ui: CanvasLayer = (load("res://scripts/InventoryUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(data, 4)
	await process_frame
	_ok(ui._entries.size() == 5, "5 objets au total, portés compris (%d)" % ui._entries.size())
	_ok(ui._entries.filter(func(e: Dictionary) -> bool: return String(e["owner"]) != "").size() == 2, "2 objets portés")
	ui._f_status = "libres"
	ui.refresh()
	_ok(ui._shown.size() == 3, "filtre Libres : 3")
	ui._f_status = "portes"
	ui.refresh()
	_ok(ui._shown.size() == 2, "filtre Portés : 2")
	ui._f_status = "tous"
	ui._f_type = "arme"
	ui.refresh()
	_ok(ui._shown.size() == 2, "filtre type Arme : 2 (une portée, une libre)")
	ui._f_type = "all"
	ui._f_rarity = "legendaire"
	ui.refresh()
	_ok(ui._shown.size() == 1 and String(ui._shown[0]["it"]["name"]) == "Cape E", "filtre rareté Légendaire : la cape portée")
	ui._f_rarity = "all"
	ui._sort = "niveau"
	ui._desc = true
	ui.refresh()
	_ok(String(ui._shown[0]["it"]["name"]) == "Épée B", "tri niveau décroissant : Épée B d'abord")
	ui._desc = false
	ui.refresh()
	_ok(String(ui._shown[0]["it"]["name"]) == "Bottes D", "tri niveau croissant : Bottes D d'abord")
	ui._sort = "rarete"
	ui._desc = true
	ui.refresh()
	_ok(String(ui._shown[0]["it"]["name"]) == "Cape E", "tri rareté décroissant : légendaire d'abord")
	ui._sort = "nom"
	ui._desc = false
	ui.refresh()
	_ok(String(ui._shown[0]["it"]["name"]) == "Bottes D", "tri par nom croissant")
	# Sélection multiple (un libre + un porté)
	ui._sort = "rarete"
	ui._desc = true
	ui.refresh()
	for e in ui._shown:
		if String(e["it"]["name"]) in ["Casque C", "Épée B"]:
			ui._toggle(String(e["key"]))
	_ok(ui._sel.size() == 2, "2 objets sélectionnés")
	await process_frame  # purge les boutons remplacés par les refresh successifs
	var salvage_button: Button = ui.find_child("SalvageButton", true, false) as Button
	var fusion_button: Button = ui.find_child("FusionButton", true, false) as Button
	_ok(salvage_button != null and salvage_button.text == "⚒  BROYER (2)", "bouton « Broyer » avec le nombre sélectionné")
	_ok(fusion_button != null and fusion_button.text == "✦  BROYER PUIS FUSION (2)", "bouton « Broyer puis Fusion » avec le nombre sélectionné")
	var en: String = FileAccess.get_file_as_string("res://data/i18n/en.txt")
	for key: String in ["⚒  BROYER (%d)\t", "✦  BROYER PUIS FUSION (%d)\t", "Broyer %d objet(s) ?\t", "BROYER\t"]:
		_ok(en.contains("\n" + key), "clé anglaise présente : " + key.strip_edges())
	ui._ask_confirm(true)
	await process_frame
	var confirm_yes: Button = ui.find_child("ConfirmYes", true, false) as Button
	_ok(confirm_yes != null and confirm_yes.text == "BROYER", "confirmation explicite « Broyer »")
	_ok(_find_label(ui, "Broyer 2 objet(s) ?") != null, "titre de confirmation harmonisé")
	_ok(_find_label(ui, "onglet Améliorer, vue Fusion") != null, "destination de la Forge précisée")
	var fused: Array = [false]
	ui.fusion_requested.connect(func() -> void: fused[0] = true)
	var res_before: int = (data["resources"] as Dictionary).size()
	if confirm_yes != null:
		confirm_yes.pressed.emit()
		await process_frame
	else:
		ui._do_salvage(true)
	_ok(fused[0], "« Broyer puis Fusion » demande la vue Fusion de l'onglet Améliorer")
	_ok(data["inventory"].size() == 2, "libres restants : Épée A, Bottes D (%d)" % data["inventory"].size())
	_ok(not pm.hero_equipment(data, "Tank").has("arme"), "l'épée portée a été retirée puis broyée")
	_ok((data["resources"] as Dictionary).size() >= res_before and not (data["resources"] as Dictionary).is_empty(), "ressources créditées")
	ui.refresh()
	_ok(ui._entries.size() == 3, "3 objets restants dans la liste (%d)" % ui._entries.size())
	_ok(ui._sel.is_empty(), "sélection vidée")
	# Forge : show_mode
	var forge: CanvasLayer = (load("res://scripts/ForgeUI.gd") as GDScript).new()
	root.add_child(forge)
	forge.open(data, 4, 0)
	forge.show_mode("fusion")
	_ok(forge._mode == "fusion", "la Forge s'ouvre sur la vue Fusion de l'onglet Améliorer")
	pm.delete_save(4)
	print("RÉSULTAT : ", "OK" if _fails == 0 else "%d échec(s)" % _fails)
	quit(1 if _fails > 0 else 0)
