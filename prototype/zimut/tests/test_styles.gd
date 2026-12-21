extends SceneTree
## test_styles.gd — Styles de jeu (déc. 2026) : chaque classe se joue d'au moins 3 façons.
##  • chaque style a assez de sorts « à lui » : MIN_TOTAL au total, MIN_DEMO avant le niveau 20 (démo) ;
##  • les builds proposés pour deux styles d'une classe sont vraiment différents ;
##  • chaque voie convient à au moins 2 styles (une voie ≠ un build).
## Lancement : godot --headless --path . -s tests/test_styles.gd

const MIN_TOTAL := 6
const MIN_DEMO := 3
const DEMO_LEVEL := 20

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	for classe: String in pm.class_names():
		var rows: Array = pm.spells_of(classe)
		var styles: Array = Styles.list(classe)
		print("=== %s" % classe)
		check(styles.size() >= 3, "%s : au moins 3 styles" % classe)
		var all_names: Array = []
		var demo_names: Array = []
		for row: Dictionary in rows:
			if Voies.spell_owner(classe, String(row["name"])) != "":
				continue   # sorts exclusifs d'une classe avancée : un héros n'en a qu'une
			all_names.append(String(row["name"]))
			if int(row["level"]) <= DEMO_LEVEL:
				demo_names.append(String(row["name"]))
		var builds: Dictionary = {}
		for st: Dictionary in styles:
			var tot: Array[String] = []
			var demo: Array[String] = []
			for row2: Dictionary in rows:
				if Styles.is_core(Styles.tags_of_row(classe, row2), st):
					tot.append(String(row2["name"]))
					if int(row2["level"]) <= DEMO_LEVEL:
						demo.append(String(row2["name"]))
			check(tot.size() >= MIN_TOTAL, "%s : %d sorts au total (min %d)" % [st["name"], tot.size(), MIN_TOTAL])
			check(demo.size() >= MIN_DEMO, "%s : %d sorts avant le niveau %d (min %d) — %s" % [st["name"], demo.size(), DEMO_LEVEL, MIN_DEMO, ", ".join(demo)])
			builds[st["id"]] = Styles.suggest(classe, String(st["id"]), all_names, rows)
			check((builds[st["id"]] as Array).size() == 10, "%s : build proposé de 10 sorts" % st["name"])
			for v: String in st["voies"]:
				check(not Voies.def(classe, v).is_empty(), "%s : voie conseillée « %s » existe" % [st["name"], v])
		# Deux styles ne proposent pas le même build (au plus 6 sorts communs sur 10)
		var ids: Array = builds.keys()
		for i: int in ids.size():
			for j: int in range(i + 1, ids.size()):
				var common: int = 0
				for n: String in builds[ids[i]]:
					if (builds[ids[j]] as Array).has(n):
						common += 1
				check(common <= 6, "%s/%s : builds différents (%d sorts communs)" % [ids[i], ids[j], common])
		# Une voie convient à au moins 2 styles
		for vd: Dictionary in Voies.list(classe):
			var n_st: int = 0
			for st2: Dictionary in styles:
				if (st2["voies"] as Array).has(String(vd["id"])):
					n_st += 1
			check(n_st >= 2, "voie %s : conseillée pour %d styles (min 2)" % [vd["name"], n_st])
	await _builds_and_ui(pm)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)


## Chaque build garde sa voie, ses rangs, son capital et son style ; la fiche propose un build par style.
func _builds_and_ui(pm: Node) -> void:
	print("=== Builds et fiche")
	var d: Dictionary = pm.new_game(5, "Styles")
	# Sauvegarde de haut niveau : héros recrutés et places d’équipe disponibles.
	d["heroes_unlocked"] = ["Tank", "Heal", "Mage"]
	d["player"] = {"level": 40, "xp": pm.xp_for_level(40)}
	pm.rebuild_team(d, ["Tank", "Heal", "Mage"])
	var e: Dictionary = pm.roster_entry(d, "Tank")
	e["level"] = 40
	e["xp"] = pm.xp_for_level(40)
	e["auto"] = true
	e["invested"] = {}
	e["unspent"] = ClassRules.total_points_for_level(40)
	d["gold"] = 0
	pm.choose_voie(d, "Tank", "rempart")
	for i: int in range(3):
		Voies.raise(d, "Tank", "rempart")
	e["play_style"] = "protecteur"
	var b0: int = Builds.create_build(d, "Tank", "Mur")
	Builds.activate(d, "Tank", b0, -1)
	var b1: int = Builds.create_build(d, "Tank", "Cogneur")
	Builds.activate(d, "Tank", b1, b0)
	pm.choose_voie(d, "Tank", "briseur")   # premier changement : gratuit
	Voies.reset(d, "Tank")
	Voies.raise(d, "Tank", "briseur")
	e["play_style"] = "colosse"
	check(Voies.main(d, "Tank") == "briseur", "build 2 : voie Briseur")
	var force_b: int = int(e["invested"].get("force", 0))
	Builds.activate(d, "Tank", b0, b1)
	check(Voies.main(d, "Tank") == "rempart" and Voies.rank(d, "Tank", "rempart") == 3, "build 1 : retrouve Rempart rang 3")
	check(String(e.get("play_style", "")) == "protecteur", "build 1 : style Protecteur")
	check(int(e["invested"].get("defense", 0)) > int(e["invested"].get("force", 0)), "build 1 : capital du Rempart (Défense)")
	check(int(d["gold"]) == 0, "changer de build ne coûte rien")
	Builds.activate(d, "Tank", b1, b0)
	check(Voies.main(d, "Tank") == "briseur" and int(e["invested"].get("force", 0)) == force_b, "build 2 : retrouve Briseur et son capital")
	check(Voies.change_cost(d, "Tank") > 0, "le prix des changements de voie n'est pas remis à zéro par les builds")
	# Fiche : bouton de style
	pm.write_save(5, d)
	var ui: CanvasLayer = (load("res://scripts/CharacterSheetUI.gd") as GDScript).new()
	root.add_child(ui)
	ui.open(d, 5, "Tank")
	check(ui._classe == "Tank", "Tank recruté et sélectionné")
	var spells_tab: Button = ui.find_child("SpellsTab", true, false)
	check(spells_tab != null and not spells_tab.disabled, "onglet Sorts accessible")
	if spells_tab != null and not spells_tab.disabled:
		spells_tab.pressed.emit()
	await process_frame
	await process_frame
	var btn: Button = ui.find_child("Style_provocateur", true, false)
	check(btn != null and not btn.disabled, "fiche SORTS : bouton du style Provocateur")
	if btn != null and not btn.disabled:
		btn.pressed.emit()
		await process_frame
	var act: Array = Builds.active_spells(d, "Tank")
	var expect: Array = Styles.suggest("Tank", "provocateur", Builds.unlocked_spell_names(d, "Tank"), pm.spells_of("Tank"), Builds.MAX_ACTIVE_SPELLS)
	check(act.size() == 10 and act == expect, "le bouton remplit le build avec les sorts du style")
	check(String(e.get("play_style", "")) == "provocateur", "le style choisi est mémorisé")
	var gear_tab: Button = ui.find_child("GearTab", true, false)
	check(gear_tab != null and not gear_tab.disabled, "onglet Équipements accessible")
	if gear_tab != null and not gear_tab.disabled:
		gear_tab.pressed.emit()
	await process_frame
	var builds_tab: Button = ui.find_child("ModernBuilds", true, false)
	check(builds_tab != null and not builds_tab.disabled, "bouton Builds dans Équipements")
	if builds_tab != null and not builds_tab.disabled:
		builds_tab.pressed.emit()
	await process_frame
	check(ui._tab == "builds" and Builds.build_count(d, "Tank") == 2, "vue BUILDS accessible, les deux builds conservés")
	pm.delete_save(5)
