extends SceneTree
## V559 — Nouvelle Forge : 4 onglets dans l'ordre, Forger par héros (silhouette, propositions,
## priorités), fusion sur place dans Améliorer, grille d'éclats, Broyer en sélection multiple,
## vignettes de tous les objets du catalogue.
var _fails: int = 0
func ck(c: bool, m: String) -> void:
	if c:
		print("  ok  ", m)
	else:
		print("  ÉCHEC  ", m)
		_fails += 1
func _init() -> void:
	_run.call_deferred()
func _btn(ui: Node, nm: String) -> Button:
	return ui.find_child(nm, true, false) as Button
func _run() -> void:
	var FI: GDScript = load("res://scripts/ForgeIcons.gd")
	var FA: GDScript = load("res://scripts/ForgeAdvisor.gd")
	var pm: Node = root.get_node("ProgressionManager")
	var data: Dictionary = pm.new_game(4, "ForgeV5")
	pm.rebuild_team(data, ["Tank", "Mage"])
	for c: String in ["Tank", "Mage"]:
		pm.roster_entry(data, c)["level"] = 26
	data["resources"] = {"Fer": 200, "Bois": 100, "Cuir": 60, "Magie": 40, "Venin": 20, "Fer@3": 4}
	data["gold"] = 5000

	# Vignettes : chaque objet du catalogue a son dessin
	var missing: PackedStringArray = []
	for r: Dictionary in pm.craft_recipes():
		if not ResourceLoader.exists("res://assets/ui/forge/items/%s.png" % FI.slug(String(r["name"]))):
			missing.append(String(r["name"]))
	ck(missing.is_empty(), "un dessin par recette (%s)" % ", ".join(missing))
	var or_res: int = 0
	for r: Dictionary in pm.craft_recipes():
		if (r["cost"] as Dictionary).has("Or"):
			or_res += 1
	ck(or_res == 0 and int(pm.craft_recipe("Armure de lumière")["gold"]) == 530, "« Or » des recettes compté comme de l'or (Armure de lumière : 500 + 30 or)")
	ck(FI.slug("Épée de lumière") == "epee_de_lumiere" and FI.slug("Hache d'armes du titan") == "hache_d_armes_du_titan", "slug identique au générateur")
	ck(FI.item_tex({"name": "Objet inconnu", "type": "Arc"}) != null, "objet hors catalogue : forme générique")
	var no_shard: PackedStringArray = []
	for st: String in Shards.STAT_SHARDS:
		if FI.shard_tex(st) == null:
			no_shard.append(st)
	ck(no_shard.is_empty(), "un éclat dessiné par caractéristique (%s)" % ", ".join(no_shard))
	ck(FI.stone_tex("Forêt") != null and FI.pshard_tex("Marées") != null, "Pierres et éclats de Pierre dessinés")

	var ui: CanvasLayer = (load("res://scripts/ForgeUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(data, 4, 0)
	ui._gultur_fort_shown = true
	await process_frame
	# Onglets
	var tabs: Node = ui.find_child("ForgeTabs", true, false)
	var names: PackedStringArray = []
	for b in tabs.get_children():
		names.append(String(b.name))
	ck(names == PackedStringArray(["Tab_craft", "Tab_upgrade", "Tab_fortify", "Tab_salvage"]), "onglets : Forger, Améliorer, Fortifier, Broyer (%s)" % ", ".join(names))
	ck(String((tabs.get_child(3) as Button).text).contains("Broyer"), "onglet Broyer (ex-Briseur)")
	# Forger : héros + silhouette
	ck(ui.find_child("Hero_Tank", true, false) != null and ui.find_child("Hero_Mage", true, false) != null, "liste des héros")
	var n_slots: int = 0
	for sl: String in ["arme", "bouclier", "casque", "armure", "bottes", "bague", "collier", "gants", "boucle_oreille", "cape"]:
		if ui.find_child("Slot_" + sl, true, false) != null:
			n_slots += 1
	var preview: Node = ui.find_child("HeroBody", true, false)
	ck(preview != null and preview.get("_figure").get_meta("hero_class", "") == "Tank", "modèle 3D du porteur")
	var rules: GDScript = load("res://scripts/ItemRules.gd")
	var piece := {"name": "Bottes en cuir"}
	var worn := {"bottes": piece, "arme": {"set": "fer"}, "casque": {"set": "fer"}}
	var progress: Dictionary = rules.set_progress(piece, worn)
	ck(progress.pieces.size() == 1 and progress.active.stats.is_empty(), "ni bonus anticipé ni panoplie voisine")
	worn.gants = {"set": "cuir"}
	ck(rules.set_progress(piece, worn).active.stats.agility == 4, "premier palier")
	worn.cape = {"set": "cuir"}
	worn.armure = {"set": "cuir"}
	progress = rules.set_progress(piece, worn)
	ck(progress.active.stats == {"agility": 12, "vita": 30}, "les paliers se cumulent")
	for slot in worn:
		worn[slot] = {"set": "runique"}
	ck(rules.set_progress(worn.bottes, worn).active.fx.pa == 1, "effet au sixième objet")
	ck(n_slots == 10, "10 emplacements sur la silhouette")
	ck(ui._hero == "Tank" and ui._gear_slot == "arme", "héros et emplacement par défaut")
	ck(ui.find_child("Sug_now", true, false) != null, "proposition « prêt à forger »")
	var n_sug: int = 0
	for k: String in ["now", "next", "voie"]:
		if ui.find_child("Sug_" + k, true, false) != null:
			n_sug += 1
	ck(n_sug >= 1 and n_sug <= 3, "au plus 3 propositions (%d)" % n_sug)
	# Un espadon fait perdre le bouclier et le palier de Fer, mais complète le Cuir.
	var gear := {"arme": {"name": "Épée", "set": "fer", "force": 2},
		"bouclier": {"name": "Rondache", "set": "fer", "defense": 6},
		"gants": {"name": "Gants", "set": "cuir"}}
	var original := gear.duplicate(true)
	var sword := {"name": "Espadon", "type": "Épée (2 mains)", "set": "cuir", "force": 8}
	var swap: Dictionary = rules.preview_swap(gear, "arme", sword)
	ck(gear == original and swap.shield and not swap.equipment.has("bouclier"), "aperçu sans modifier les objets portés")
	ck(swap.before.stats.defense == 10 and swap.after.stats.defense == 0 and swap.after.stats.agility == 4 and swap.after.stats.vita == 10, "cumul des paliers après échange")
	ck("Perdu" in str(swap.sets) and "Acquis" in str(swap.sets), "paliers perdus et acquis")
	ck(rules.preview_swap(swap.equipment, "bouclier", gear.bouclier).has("error"), "bouclier bloqué par l’espadon")
	var snapshot := data.duplicate(true)
	_btn(ui, "CompareGear").pressed.emit()
	await process_frame
	await process_frame
	var compare_panel := ui.find_child("ComparisonPanel", true, false) as Control
	var frame: Rect2 = ui._root.get_global_rect()
	ck(frame.encloses(compare_panel.get_global_rect()) and frame.get_center().distance_to(compare_panel.get_global_rect().get_center()) < 2.0, "comparaison centrée et contenue")
	_btn(ui, "CloseComparison").pressed.emit()
	await process_frame
	ck(data == snapshot and ui.find_child("GearComparison", true, false) == null, "comparaison fermée sans modification de la sauvegarde")
	# Priorités
	var before: Array = FA.priorities(data, "Tank")
	ck(before == ["vita", "defense"], "priorités par défaut du Tank : Vitalité, Défense (%s)" % str(before))
	_btn(ui, "PrioEdit").pressed.emit()
	await process_frame
	_btn(ui, "Prio_force").pressed.emit()
	await process_frame
	ck(FA.priorities(data, "Tank").has("force") and (data["forge_prio"]["Tank"] as Array).size() == 3, "priorité ajoutée et sauvegardée")
	# Forger et équiper depuis la proposition
	var inv_n: int = (data["inventory"] as Array).size()
	_btn(ui, "SugEquip_now").pressed.emit()
	await process_frame
	ck(not pm.hero_equipment(data, "Tank").get("arme", {}).is_empty(), "objet forgé et équipé sur le Tank")
	ck((data["inventory"] as Array).size() == inv_n, "rien de plus dans le sac")
	var equipped_model: Node = ui.find_child("HeroBody", true, false)
	_btn(ui, "Slot_bottes").pressed.emit()
	await process_frame
	ck(ui._gear_slot == "bottes" and ui.find_child("HeroBody", true, false) == equipped_model, "choix de la case sans recharger le modèle")
	var weapon := _btn(ui, "Slot_arme")
	weapon.button_down.emit()
	var timer := weapon.get_node("InspectTimer") as Timer
	weapon.button_up.emit()
	ck(timer.is_stopped(), "relâcher annule le délai")
	weapon.button_down.emit()
	await create_timer(0.55, true, false, true).timeout
	weapon.button_up.emit()
	weapon.pressed.emit()
	ck(ui.find_child("WornInspect", true, false) != null and ui._gear_slot == "bottes", "appui long sans changement de case")
	await process_frame
	var overlay := ui.find_child("WornInspect", true, false) as Control
	var panel := overlay.find_child("WornPanel", true, false) as PanelContainer
	var area := overlay.get_global_rect()
	var card := panel.get_global_rect()
	ck(area.encloses(card) and area.get_center().distance_to(card.get_center()) < 2.0, "fiche entière et centrée dans la Forge")
	ck(card.encloses(_btn(ui, "CloseInspect").get_global_rect()), "bouton Fermer entièrement dans la fiche")
	# Une taille minimale recalculée après l'ouverture ne doit pas décaler la fiche.
	panel.custom_minimum_size += Vector2(120, 60)
	await process_frame
	ck(area.get_center().distance_to(panel.get_global_rect().get_center()) < 2.0, "fiche toujours centrée après agrandissement")
	_btn(ui, "CloseInspect").pressed.emit()
	await process_frame
	weapon.button_down.emit()
	weapon.button_up.emit()
	weapon.pressed.emit()
	await process_frame
	ck(ui._gear_slot == "arme", "le toucher bref est rétabli après la fiche")
	_btn(ui, "InspectWorn").pressed.emit()
	ck(ui.find_child("WornInspect", true, false) != null, "fiche également disponible au toucher simple")
	_btn(ui, "CloseInspect").pressed.emit()
	await process_frame
	# Catalogue
	_btn(ui, "OpenCatalog").pressed.emit()
	await process_frame
	ck(ui._catalog and ui.find_child("CatalogBack", true, false) != null and ui._filter == "arme", "catalogue complet, filtré sur l'emplacement")
	_btn(ui, "CatalogBack").pressed.emit()
	await process_frame
	ck(not ui._catalog, "retour au héros")

	# Améliorer : fusion sur place
	var wep: Dictionary = pm.hero_equipment(data, "Tank")["arme"]
	pm.apply_rank(wep, 3)
	ui._set_mode("upgrade")
	for e: Dictionary in pm.upgradable_items(data):
		if is_same(e["item"], wep):
			ui._up_key = ui._entry_key(e)
	ui.refresh()
	await process_frame
	ck(ui.find_child("RankTrack", true, false) != null, "piste de rang")
	ck(ui.find_child("FusionInline", true, false) != null, "fusion proposée quand il manque Fer R4")
	var fb: Button = _btn(ui, "FuseThenUpgrade")
	ck(fb != null and not fb.disabled, "bouton « fondre puis améliorer »")
	if fb != null:
		fb.pressed.emit()
		await process_frame
	ck(int(wep.get("rank", 1)) == 4 and int(data["resources"].get("Fer@3", 0)) == 2, "fondu (Fer R3 4 → 2) puis amélioré au rang 4")
	ui.show_mode("fusion")
	await process_frame
	ck(ui._mode == "fusion" and (ui.find_child("Tab_upgrade", true, false) as Button) != null, "vue Fusion dans l'onglet Améliorer")
	ck(ui.find_child("ResGrid", true, false) != null and ui.find_child("FusionRow", true, false) != null, "Fusion : grille ressource × rang, ligne en tête de la liste")
	var fer2: int = int(data["resources"].get("Fer@2", 0))
	_btn(ui, "Res_Fer").pressed.emit()
	await process_frame
	_btn(ui, "ResCell_Fer_1").pressed.emit()
	await process_frame
	_btn(ui, "FuseGo").pressed.emit()
	await process_frame
	ck(int(data["resources"].get("Fer@2", 0)) == fer2 + 1, "case Fer R1 choisie, FONDRE ×1 : +1 Fer R2")

	# Fortifier : grille des éclats
	Shards.stat_add(data, "agility", 3, 2)
	ui._set_mode("fortify")
	for e: Dictionary in pm.upgradable_items(data):
		if is_same(e["item"], wep):
			ui._up_key = ui._entry_key(e)
	ui.refresh()
	await process_frame
	ck(ui.find_child("ShardGrid", true, false) != null and ui.find_child("HeroCaps", true, false) != null, "grille d'éclats et plafonds du porteur")
	_btn(ui, "FsCell_agility_3").pressed.emit()
	await process_frame
	ck(ui._fs_stat == "agility" and ui._fs_rank == 3, "case de la grille choisie")
	_btn(ui, "FortifyStat").pressed.emit()
	await process_frame
	ck(Shards.line_of(wep, "agility").size() > 0, "éclat posé depuis la grille")

	# Broyer : sélection multiple, objets fortifiés protégés
	data["inventory"] = []
	for it in pm._roll_loots(30, false) + pm._roll_loots(30, false) + pm._roll_loots(30, false):
		it["rarity"] = "commun"
		data["inventory"].append(it)
	while (data["inventory"] as Array).size() < 3:
		var extra: Dictionary = (data["inventory"][0] as Dictionary).duplicate(true)
		data["inventory"].append(extra)
	var guarded: Dictionary = data["inventory"][0]
	guarded["forts"] = {"force": {"v": 3, "rank": 2, "lock": false}}
	ui._set_mode("salvage")
	await process_frame
	ck(ui.find_child("BroyGrid", true, false) != null, "grille du sac")
	_btn(ui, "BroySel_commun").pressed.emit()
	await process_frame
	var n_inv: int = (data["inventory"] as Array).size()
	ck(ui._broy.size() == n_inv - 1 and not ui._broy_has(guarded), "« Tout le Commun » : %d coché(s), l'objet fortifié est protégé" % ui._broy.size())
	_btn(ui, "BroyGo").pressed.emit()
	await process_frame
	ck((data["inventory"] as Array).size() == n_inv, "1er appui : confirmation, rien de broyé")
	_btn(ui, "BroyGo").pressed.emit()
	await process_frame
	ck((data["inventory"] as Array).size() == 1 and is_same(data["inventory"][0], guarded), "broyage groupé : il ne reste que l'objet fortifié")

	ui.queue_free()
	await process_frame
	await process_frame
	pm.delete_save(4)
	print("ÉCHECS : %d" % _fails)
	quit(1 if _fails > 0 else 0)
