extends SceneTree
## Intégration du parcours moderne ; slot -1 = pas d'écriture disque.
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var d: Dictionary = pm.new_game(-1, "Phase 5", "m", true)
	var legacy: Dictionary = pm.new_game(-1, "Compatibilité")
	check(MasteryCombat.enabled(d, "Tank"), "création moderne explicite")
	check(not MasteryCombat.enabled(legacy, "Tank"), "API historique en compatibilité")
	check(not legacy.has(MasteryCombat.SAVE_KEY), "pas de basculement automatique")
	d["heroes_unlocked"] = ["Tank"]
	d["team"] = [{"classe": "Tank", "equipment": {}}]
	d["gold"] = 123
	var hero: Dictionary = pm.roster_entry(d, "Tank")
	var lvl_before := int(hero["level"])
	check(MasteryProgression.unlocked_stage("Tank", hero) == 0, "Vagabond")
	check(pm.choose_mastery(d, "Tank", 1, "rempart", false) != "", "Adepte verrouillé")
	check(pm.choose_mastery(d, "Tank", 0, "percee", true) != "", "combat : modification refusée")
	check(pm.choose_mastery(d, "Tank", 0, "garde_proximite", false) == "", "premier choix gratuit")
	check(d["gold"] == 123 and int(hero["level"]) == lvl_before, "or et niveaux conservés")
	check(Styles.coherence(d, "Tank").is_empty(), "pas de bonus de style en moderne")
	check(not Voies.spell_allowed(d, "Tank", "Bouclier béni"), "sort réservé verrouillé")
	hero["level"] = 59
	check(pm.choose_mastery(d, "Tank", 1, "rempart", false) == "", "voie")
	check(pm.choose_mastery(d, "Tank", 2, "interception", false) == "", "technique")
	check(pm.choose_mastery(d, "Tank", 3, "paladin", false) != "", "vocation verrouillée niveau 59")
	hero["level"] = 60
	check(pm.choose_mastery(d, "Tank", 3, "paladin", false) == "", "vocation niveau 60")
	check(Voies.hero_mastery_label(d, "Tank") == "Héros", "libellé du quatrième palier")
	check(Voies.hero_mastery(d, "Tank") == 2, "tenue 3D de maîtrise existante conservée")
	check(Voies.spell_allowed(d, "Tank", "Bouclier béni"), "sort de Paladin")
	check(not Voies.spell_allowed(d, "Tank", "Défi collectif"), "pas sort de Sentinelle")
	check(Builds.unlocked_spell_names(d, "Tank").has("Bouclier béni"), "sélecteur de sorts")
	check(not Builds.unlocked_spell_names(d, "Tank").has("Défi collectif"), "sélecteur exclusifs filtré")
	check(pm.upgrade_spell(d, "Tank", "Défi collectif") != "", "amélioration d'un sort étranger refusée")
	check(Voies.total_bonus(d, "Tank") == {"talent": {}, "fx": {}, "conv": {}}, "pas de cumul historique")

	var b: int = Builds.create_build(d, "Tank", "Protection")
	Builds.activate(d, "Tank", b)
	check(MasteryProgression.choices("Tank", hero).get("vocation") == "paladin", "copie de build moderne")
	check(pm.choose_mastery(d, "Tank", 1, "briseur", false) == "", "respec gratuit")
	check(not MasteryProgression.choices("Tank", hero).has("vocation"), "vocation incompatible retirée")
	check(not Voies.spell_allowed(d, "Tank", "Bouclier béni"), "ancien sort désormais exclu")
	check(d["gold"] == 123, "respec sans or")
	# Aller-retour JSON sans toucher un véritable emplacement.
	var roundtrip: Dictionary = JSON.parse_string(JSON.stringify(d))
	pm.ensure_roster(roundtrip)
	check(MasteryCombat.enabled(roundtrip, "Tank"), "marqueur persistant")
	check(MasteryProgression.choices("Tank", pm.roster_entry(roundtrip, "Tank")).get("voie") == "briseur", "choix actif persistant")
	pm.ensure_roster(legacy)
	check(not MasteryCombat.enabled(legacy, "Tank"), "migration ne change pas le mode")
	# Fiche réelle, six onglets (INVENTAIRE ajouté en Passe 02-13), choix et protection en consultation combat.
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui._gear_preview_enabled = false # le test vérifie les contrôles, pas le chargement du modèle
	ui.open(d, -1, "Tank")
	await process_frame
	await process_frame
	check(ui._tab == "hero", "vue d'ensemble Héros en premier")
	check(ui._tabs_row.get_child_count() == 6, "six onglets")
	var expected_tabs := ["HeroTab", "GearTab", "InventoryTab", "StatsTab", "MasteryTab", "SpellsTab"]
	for n: String in expected_tabs:
		check(ui.find_child(n, true, false) != null, n)
	for i in range(ui._tabs_row.get_child_count()):
		check(String(ui._tabs_row.get_child(i).name) == expected_tabs[i], "ordre onglet %d" % i)
	check(ui.find_child("HeroOverview", true, false) != null, "vue d'ensemble conservée")
	check(ui.find_child("TalentsTab", true, false) == null and ui.find_child("BuildsTab", true, false) == null, "anciens onglets Voies et Builds regroupés")
	var strip: HBoxContainer = ui.find_child("HeroStrip", true, false)
	check(strip != null and strip.get_child_count() == 6, "six classes, y compris les cinq verrouillées")
	for classe in HeroUnlock.ACTIVE_CLASSES:
		var selector: Button = ui.find_child("HeroSelect_" + classe, true, false)
		check(selector != null and selector.disabled == (classe != "Tank"), "sélection : " + classe)
		if selector != null and classe != "Tank":
			selector.pressed.emit()
			check(ui._classe == "Tank", "sélection verrouillée même par signal : " + classe)
	var tab: Button = ui.find_child("MasteryTab", true, false)
	if tab != null:
		tab.pressed.emit()
	await process_frame
	check(ui._tab == "mastery", "onglet de maîtrise")
	check(ui.find_child("HeroStrip", true, false) == strip, "bandeau visible sans changer de structure")
	for stage in range(4):
		check(ui.find_child("MasteryStage_%d" % stage, true, false) != null, "palier visible")
	var option: Button = ui.find_child("MasteryChoice_2_percussion", true, false)
	check(option != null and not option.disabled, "technique de Briseur disponible")
	if option != null:
		option.pressed.emit()
	await process_frame
	check(MasteryProgression.choices("Tank", hero).get("technique") == "percussion", "sélection par la fiche")
	ui._mastery_read_only = true
	ui.refresh()
	await process_frame
	option = ui.find_child("MasteryChoice_2_elan", true, false)
	check(option != null and option.disabled, "choix désactivé pendant combat")
	ui._choose_mastery(2, "elan")
	check(MasteryProgression.choices("Tank", hero).get("technique") == "percussion", "appel direct bloqué en combat")
	# Régression réelle : partie 2.0 créée AVANT la phase 5.4 (marqueur absent).
	legacy["heroes_unlocked"] = ["Tank", "Chasseur"]
	legacy["team"] = [{"classe": "Tank", "equipment": {}}]
	legacy["gold"] = 777
	var old_hero: Dictionary = pm.roster_entry(legacy, "Tank")
	old_hero["level"] = 12
	old_hero["spell_levels"] = {"Lancer de bouclier": 2}
	old_hero["auto"] = false
	old_hero["invested"] = {"intelligence": 22} # trop cher avec les affinités de base
	old_hero["unspent"] = 0
	var old_spells: Dictionary = old_hero["spell_levels"].duplicate(true)
	var old_voie: Dictionary = (old_hero.get("voie", {}) as Dictionary).duplicate(true)
	ui.open(legacy, -1, "Tank")
	await process_frame
	await process_frame
	check(ui._tabs_row.get_child_count() == 6, "ancienne sauvegarde : six onglets aussi")
	check(String(ui._tabs_row.get_child(0).name) == "HeroTab", "Héros à gauche aussi sur ancienne sauvegarde")
	check(ui.find_child("HeroOverview", true, false) != null, "ancienne sauvegarde : vue d'ensemble")
	check(not legacy.has(MasteryCombat.SAVE_KEY), "ouvrir la fiche ne modifie pas les règles")
	var hunter: Button = ui.find_child("HeroSelect_Chasseur", true, false)
	check(hunter != null and not hunter.disabled, "chasseur déjà acquis sélectionnable")
	if hunter != null:
		hunter.pressed.emit()
	check(ui._classe == "Chasseur", "changement de héros")
	var tank: Button = ui.find_child("HeroSelect_Tank", true, false)
	if tank != null:
		tank.pressed.emit()
	var gear_tab: Button = ui.find_child("GearTab", true, false)
	gear_tab.pressed.emit()
	await process_frame
	check(ui.find_child("GearRing", true, false) != null, "équipement détaillé accessible")
	check(ui.find_child("ModernBuilds", true, false) != null, "builds accessibles depuis Équipements")
	var overview: Button = ui.find_child("HeroTab", true, false)
	if overview != null:
		overview.pressed.emit()
	await process_frame
	check(ui._tab == "hero" and ui.find_child("HeroOverview", true, false) != null, "retour direct à Héros")
	var stats_tab: Button = ui.find_child("StatsTab", true, false)
	stats_tab.pressed.emit()
	await process_frame
	check(ui.find_child("StatGrid", true, false) != null, "caractéristiques accessibles")
	var spell_tab: Button = ui.find_child("SpellsTab", true, false)
	spell_tab.pressed.emit()
	await process_frame
	check(ui.find_child("SpellFilter_active", true, false) != null, "filtre des sorts équipés accessible")
	var active: Button = ui.find_child("SpellFilter_active", true, false)
	if active != null:
		active.pressed.emit()
	check(ui._spell_filter == "active", "filtre actif")
	tab = ui.find_child("MasteryTab", true, false)
	tab.pressed.emit()
	await process_frame
	check(ui.find_child("MasteryStage_3", true, false) != null, "quatre paliers en aperçu")
	var activate: Button = ui.find_child("ActivateModernMastery", true, false)
	check(activate != null and not activate.disabled, "conversion explicite proposée")
	var preview: Button = ui.find_child("MasteryChoice_0_percee", true, false)
	check(preview != null and preview.disabled, "aucun choix moderne avant activation")
	check(not pm.activate_modern_mastery(legacy, true), "activation interdite en combat")
	if activate != null:
		activate.pressed.emit()
		await process_frame
		var confirmation: ConfirmationDialog = ui.find_child("ConfirmModernMastery", true, false)
		check(confirmation != null and not legacy.has(MasteryCombat.SAVE_KEY), "confirmation requise")
		if confirmation != null:
			confirmation.confirmed.emit()
		await process_frame
	check(MasteryCombat.enabled(legacy, "Tank"), "activation effective depuis la fiche")
	check(legacy["gold"] == 777 and old_hero["level"] == 12 and old_hero["spell_levels"] == old_spells and old_hero.get("voie", {}) == old_voie, "aucune perte d'or, niveau, sorts ou voies historiques")
	check(old_hero["invested"].is_empty() and old_hero["unspent"] == ClassRules.total_points_for_level(12), "capital rendu si l'ancienne distribution n'est plus payable")
	check(not pm.activate_modern_mastery(legacy), "conversion non répétable")
	var converted: Dictionary = JSON.parse_string(JSON.stringify(legacy))
	pm.ensure_roster(converted)
	check(MasteryCombat.enabled(converted, "Tank"), "activation persistante après JSON")
	var historical: Dictionary = pm.new_game(-1, "V1")
	historical.erase("zimut2_roster")
	check(not pm.can_activate_modern_mastery(historical) and not pm.activate_modern_mastery(historical), "pas de conversion d'une ancienne partie à roster complet")
	historical["zimut2_roster"] = true
	historical[MasteryCombat.SAVE_KEY] = 99
	check(not pm.activate_modern_mastery(historical) and historical[MasteryCombat.SAVE_KEY] == 99, "ne jamais écraser une version future")
	ui.queue_free()
	print("Phase 5.4 moderne : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
