extends SceneTree
## Passe 02 (13) — Fenêtre Personnage : onglet INVENTAIRE (consommables d'abord, même structure
## de données que le chantier 08), poser / retirer depuis l'onglet, cohérence avec l'emplacement
## ⚗️ d'ÉQUIPEMENTS, ouverture en combat (lecture sûre des états en cours).
##   godot --headless --path . -s tests/test_inventaire_perso.gd

var fails := 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _find_tab(ui: Node, node_name: String) -> Node:
	for b: Node in ui._tabs_row.get_children():
		if String(b.name) == node_name:
			return b
	return null


func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var save: Dictionary = pm.new_game(4, "TestInventaire")
	pm.rebuild_team(save, ["Chasseur", "Mage"])
	save["heroes_unlocked"] = ["Chasseur", "Mage"]
	pm.ensure_roster(save)
	pm.add_consumable(save, "elixir_force", 3)
	pm.add_consumable(save, "tonique_vita", 1)
	pm.equip_consumable(save, "Mage", "tonique_vita")

	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(save, 4, "Chasseur")

	check(_find_tab(ui, "InventoryTab") != null, "l'onglet INVENTAIRE existe (InventoryTab)")
	ui._tab = "inventaire"
	ui.refresh()
	await process_frame
	await process_frame

	var sum: Node = _content_node(ui, "InventorySummary")
	check(sum != null and "4 flacon" in String((sum as Label).text), "résumé : 4 flacons en réserve")
	check(_content_node(ui, "InvVg_conso_elixir_force") != null, "vignette élixir de force (×3)")
	check(_content_node(ui, "InvVg_conso_tonique_vita") != null, "vignette tonique de vie (porté par Mage)")
	check(_content_node(ui, "InvVg_conso_gris_gris") == null, "les flacons non possédés ne sont pas listés")

	# Poser depuis l'onglet : vignette élixir sélectionnée → bouton « Équiper sur Chasseur » du détail.
	var row: Node = _content_node(ui, "InvVg_conso_elixir_force")
	check(row != null, "la vignette élixir est présente")
	if row != null:
		(row as Button).pressed.emit()
		await process_frame
	var detail: Node = _content_node(ui, "InvDetail")
	check(detail != null and "Élixir de force" in _detail_text(detail), "le détail affiche l'élixir sélectionné")
	var eq_btn: Button = null
	for b: Node in (detail as Node).find_children("*", "Button", true, false):
		if "Équiper" in (b as Button).text:
			eq_btn = b
	check(eq_btn != null and not eq_btn.disabled, "bouton « Équiper sur Chasseur » actif (détail)")
	if eq_btn != null:
		eq_btn.pressed.emit()
		await process_frame
	check(pm.hero_consumable(save, "Chasseur") == "elixir_force", "élixir équipé sur Chasseur depuis l'onglet")
	check(pm.consumable_qty(save, "elixir_force") == 3, "équiper ne débite pas (toujours ×3)")
	check(pm.load_save(4).get("hero_consumables", {}).get("Chasseur", "") == "elixir_force",
		"l'équipement est écrit dans la sauvegarde")

	# Après re-affichage, le détail (sélection conservée) propose « Retirer ».
	ui.refresh()
	await process_frame
	var detail2: Node = _content_node(ui, "InvDetail")
	var off_btn: Button = null
	for b2: Node in (detail2 as Node).find_children("*", "Button", true, false):
		if "Retirer" in (b2 as Button).text:
			off_btn = b2
	check(off_btn != null, "le détail de l'objet équipé propose « Retirer »")
	if off_btn != null:
		off_btn.pressed.emit()
		await process_frame
	check(pm.hero_consumable(save, "Chasseur") == "", "retrait : Chasseur n'a plus de flacon")

	# Cohérence avec l'emplacement ⚗️ d'ÉQUIPEMENTS : même source de données (chantier 08).
	pm.equip_consumable(save, "Chasseur", "elixir_force")
	ui.refresh()
	await process_frame
	var porteur_ok: bool = false
	for m: Dictionary in save.get("team", []) as Array:
		if String(m.get("classe", "")) == "Chasseur" and pm.hero_consumable(save, "Chasseur") == "elixir_force":
			porteur_ok = true
	check(porteur_ok, "cohérence : le héros porteur vu par la fiche = celui d'ÉQUIPEMENTS")

	# Ouverture en combat (états en cours) : la fiche s'ouvre, l'onglet existe.
	var ui2: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui2)
	ui2.open(save, 4, "Chasseur", true)
	check(ui2._classe == "Chasseur", "ouverture depuis un combat (in_combat)")
	check(_find_tab(ui2, "InventoryTab") != null, "onglet INVENTAIRE disponible aussi en combat")

func _detail_text(detail: Node) -> String:
	var out: String = ""
	for l: Label in (detail as Node).find_children("*", "Label", true, false):
		out += String(l.text) + "\n"
	return out


	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _content_node(ui: Node, node_name: String) -> Node:
	return (ui._content as Node).find_child(node_name, true, false)
