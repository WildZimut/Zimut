extends SceneTree
## Onglet INVENTAIRE complet (passe 03) : consommables, équipement libre, pierres et éclats,
## ressources de craft — avec filtres et tri. Les lignes et boutons des consommables (passe 02 - 13,
## test_inventaire_perso.gd) restent inchangés.
##   godot --headless --path . -s tests/test_inventaire_complet.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _content_node(ui: Node, node_name: String) -> Node:
	return ui._content.find_child(node_name, true, false)


func _run() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var save: Dictionary = pm.new_game(4, "TestInventaireComplet")
	pm.rebuild_team(save, ["Chasseur", "Mage"])
	save["heroes_unlocked"] = ["Chasseur", "Mage"]
	pm.ensure_roster(save)
	pm.add_consumable(save, "elixir_force", 2)
	var inv: Array = save.get("inventory", []) as Array
	inv.append({"name": "Lame de test", "type": "Épée", "rarity": "rare", "level": 3, "force": 4})
	inv.append({"name": "Lame de test", "type": "Épée", "rarity": "rare", "level": 3, "force": 4})
	inv.append({"name": "Tunique de test", "type": "Tunique", "rarity": "commun", "level": 1, "vita": 2})
	save["inventory"] = inv
	Stones.grant(save, "Forêt")
	Stones.assign(save, "Forêt", "Chasseur", 0)
	Shards.add(save, "Forêt", 4)
	save["resources"] = {"Fer": 12, "Fer@2": 3, "Bois": 7, "Cuir": 1}
	pm.add_resources(save, {"Bois": 0})

	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(save, 4, "Chasseur")
	ui._tab = "inventaire"
	ui.refresh()
	await process_frame
	await process_frame

	# ── 1. Tout est visible par défaut ──────────────────────────────────────────────
	check(_content_node(ui, "InvFilters") != null, "la rangée de filtres existe")
	check(ui._root.find_child("ForgeButton", true, false) != null, "bouton FORGE accessible depuis la fenêtre Personnage")
	check(_content_node(ui, "InvListScroll") != null, "la liste de gauche a son propre défilement (InvListScroll)")
	check(_content_node(ui, "InvSectionConso") != null, "section Consommables visible (tout)")
	check(_content_node(ui, "InvVg_conso_elixir_force") != null, "vignette consommable (InvVg_conso_elixir_force)")
	check(_content_node(ui, "InvSectionStuff") != null, "section Équipement visible")
	check(_content_node(ui, "InvSectionPierres") != null, "section Pierres & éclats visible")
	check(_content_node(ui, "InvVg_stone_Forêt") != null, "la Pierre de la Sylve est listée")
	check(_content_node(ui, "InvVg_shard_Forêt") != null, "les éclats de la Sylve sont listés")
	check(_content_node(ui, "InvSectionRes") != null, "section Ressources visible")
	check(_content_node(ui, "InvVg_res_Fer") != null, "le Fer est listé")
	check(_content_node(ui, "InvVg_res_Fer_2") != null, "le Fer R2 est listé")

	# ── 2. Les objets identiques sont regroupés (une vignette, badge ×2) ───────────
	var blades: int = 0
	var total_blades: int = 0
	for n: Node in (ui._content as Node).find_children("InvVg_stuff_*", "Button", true, false):
		var txts: Array = (n as Button).find_children("*", "Label", true, false)
		var txt: String = ""
		var qty: String = ""
		for l: Label in txts:
			if String(l.name) != "" and String(l.text).contains("Lame de test"):
				txt = String(l.text)
			if String(l.text).begins_with("×"):
				qty = String(l.text)
		if txt != "":
			blades += 1
			if qty == "×2":
				total_blades += 1
	check(blades == 1, "les deux Lames de test sont regroupées sur une vignette")
	check(total_blades == 1, "la vignette affiche ×2")

	# ── 3. Le filtre Ressources cache le reste ──────────────────────────────────────
	var bres: Button = _content_node(ui, "InvFilter_res") as Button
	check(bres != null, "le filtre Ressources existe")
	if bres != null:
		bres.pressed.emit()
		await process_frame
		await process_frame
	check(_content_node(ui, "InvSectionRes") != null, "filtre Ressources : la section Ressources est visible")
	check(_content_node(ui, "InvSectionConso") == null, "filtre Ressources : les consommables sont masqués")
	check(_content_node(ui, "InvSectionStuff") == null, "filtre Ressources : l'équipement est masqué")
	check(_content_node(ui, "InvSectionPierres") == null, "filtre Ressources : les pierres sont masquées")

	# ── 4. Le tri Quantité inverse l'ordre des ressources (Fer 12 > Bois 7 > Cuir 1) ─
	var bsort: Button = _content_node(ui, "InvSort_quantite") as Button
	if bsort != null:
		bsort.pressed.emit()
		await process_frame
		await process_frame
	var order: PackedStringArray = []
	for n2: Node in (ui._content as Node).find_children("InvVg_res_*", "Button", true, false):
		order.append(String(n2.name).trim_prefix("InvVg_res_"))
	check(order.size() == 4, "quatre ressources listées (%s)" % ", ".join(order))
	if order.size() == 4:
		check(order[0] == "Fer", "tri par quantité : le Fer (×12) est premier")
		check(order[3] == "Cuir", "tri par quantité : le Cuir (×1) est dernier")

	# ── 5. Le filtre Pierres n'affiche que pierres et éclats ────────────────────────
	var bp: Button = _content_node(ui, "InvFilter_pierres") as Button
	if bp != null:
		bp.pressed.emit()
		await process_frame
		await process_frame
	check(_content_node(ui, "InvSectionPierres") != null, "filtre Pierres : section visible")
	check(_content_node(ui, "InvSectionRes") == null, "filtre Pierres : ressources masquées")

	# ── 6. L'état du filtre survit à un rafraîchissement ────────────────────────────
	ui.refresh()
	await process_frame
	check(_content_node(ui, "InvSectionPierres") != null and _content_node(ui, "InvSectionStuff") == null,
		"le filtre choisi est conservé après refresh()")

	# ── 7. Retour à Tout ────────────────────────────────────────────────────────────
	var bt: Button = _content_node(ui, "InvFilter_tout") as Button
	if bt != null:
		bt.pressed.emit()
		await process_frame
		await process_frame
	check(_content_node(ui, "InvSectionConso") != null and _content_node(ui, "InvSectionStuff") != null
		and _content_node(ui, "InvSectionPierres") != null and _content_node(ui, "InvSectionRes") != null,
		"filtre Tout : les quatre sections sont visibles")

	ui.queue_free()
	await process_frame
	pm.delete_save(4)
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
