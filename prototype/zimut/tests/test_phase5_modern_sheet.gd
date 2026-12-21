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
	# Fiche réelle, quatre onglets, choix et protection pendant la consultation combat.
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui._gear_preview_enabled = false # le test vérifie les contrôles, pas le chargement du modèle
	ui.open(d, -1, "Tank")
	await process_frame
	await process_frame
	check(ui._tab == "gear", "équipements en premier")
	check(ui._tabs_row.get_child_count() == 4, "quatre onglets")
	for n: String in ["GearTab", "StatsTab", "MasteryTab", "SpellsTab", "ModernBuilds"]:
		check(ui.find_child(n, true, false) != null, n)
	var tab: Button = ui.find_child("MasteryTab", true, false)
	if tab != null:
		tab.pressed.emit()
	await process_frame
	check(ui._tab == "mastery", "onglet de maîtrise")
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
	ui.queue_free()
	print("Phase 5.4 moderne : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
