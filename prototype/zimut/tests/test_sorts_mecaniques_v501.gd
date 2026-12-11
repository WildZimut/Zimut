extends SceneTree
## V501 : mécaniques transverses des sorts, contrôlées à partir des données et des règles de combat.
##   • lancers par tour (Combat.max_casts) : 3 à 1-2 PA, 2 à 3 PA, 1 à 4 PA, et 1 par invocation ;
##   • portée modifiable : +PO du personnage et +1 aux niveaux de sort 4 et 8 pour les sorts utilitaires ;
##   • cible requise ou non : enemy / ally / self / cell / free_cell / any_entity ;
##   • critique : StatEffects.crit_chance (base + agilité + objets + talents, plafonné) et « critique garanti ».
##
## Lancement : godot --headless --path . -s tests/test_sorts_mecaniques_v501.gd

var fails: int = 0
var Combat = load("res://scripts/Combat.gd")
var SE = load("res://scripts/StatEffects.gd")

const TARGETS: Array[String] = ["enemy", "ally", "self", "cell", "free_cell", "any_entity"]


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var guard: int = 0
	while gm.get_spells_data().is_empty() and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées (%d lignes)" % gm.get_spells_data().size())

	# ── 1. Nombre de lancers par tour ────────────────────────────────────────────────
	check(int(Combat.max_casts({"name": "X", "cost_pa": 1})) == 3, "1 PA : trois lancers par tour")
	check(int(Combat.max_casts({"name": "X", "cost_pa": 2})) == 3, "2 PA : trois lancers par tour")
	check(int(Combat.max_casts({"name": "X", "cost_pa": 3})) == 2, "3 PA : deux lancers par tour")
	check(int(Combat.max_casts({"name": "X", "cost_pa": 4})) == 1, "4 PA : un seul lancer par tour")
	check(int(Combat.max_casts({"name": "Invoquer Golem de Pierre", "cost_pa": 2})) == 1,
		"une invocation de créature ne part qu'une fois par tour")

	var casts := {1: 0, 2: 0, 3: 0}
	var targets := {}
	var crit_dos: int = 0
	var crit_guaranteed: int = 0
	var nb: int = 0
	for classe: String in pm.class_names():
		for s: Dictionary in gm._build_spells(classe, 100):
			nb += 1
			var p: Dictionary = Combat.parse(s)
			var mc: int = int(Combat.max_casts(s))
			casts[mc] = int(casts.get(mc, 0)) + 1
			var tg: String = String(p["target"])
			targets[tg] = int(targets.get(tg, 0)) + 1
			var low: String = String(s.get("effect", "")).to_lower()
			if low.contains("critique si dos tourné"):
				crit_dos += 1
			if low.contains("critique garanti"):
				crit_guaranteed += 1
	check(nb > 250, "tous les sorts des classes parcourus (%d)" % nb)
	check(int(casts[1]) >= int(nb * 0.15), "sorts limités à un lancer par tour (%d)" % int(casts[1]))
	check(int(casts[2]) >= int(nb * 0.15), "sorts à deux lancers par tour (%d)" % int(casts[2]))
	check(int(casts[3]) >= int(nb * 0.15), "sorts à trois lancers par tour (%d)" % int(casts[3]))

	# ── 2. Cible requise ou non ──────────────────────────────────────────────────────
	for tg2: String in targets.keys():
		check(tg2 in TARGETS, "type de cible connu : %s (%d sorts)" % [tg2, int(targets[tg2])])
	check(int(targets.get("self", 0)) >= 10,
		"sorts sans cible à lancer : %d" % int(targets.get("self", 0)))
	check(int(targets.get("enemy", 0)) >= 30,
		"sorts qui exigent une cible ennemie : %d" % int(targets.get("enemy", 0)))
	check(int(targets.get("cell", 0)) >= 10 and int(targets.get("free_cell", 0)) >= 5,
		"sorts qui visent une case : %d (libre : %d)" % [int(targets.get("cell", 0)), int(targets.get("free_cell", 0))])

	# ── 3. Portée modifiable et paliers de niveau ────────────────────────────────────
	check(int(Combat.level_perks(4)["range"]) == 1 and int(Combat.level_perks(8)["range"]) == 2,
		"portée +1 aux niveaux de sort 4 et 8")
	var util: Dictionary = Combat.parse({"name": "Test utilitaire", "classe": "Heal", "cost_pa": 1, "cost_pm": 0,
		"range": 5, "effect": "+20% défense (2 tours; allié)", "level_required": 1, "spell_type": "Buff"})
	check(Combat.range_scales(util, 5), "un sort utilitaire ciblé sur un allié gagne de la portée")
	var gl: Dictionary = Combat.parse({"name": "Test glyphe", "classe": "Géomancien", "cost_pa": 3, "cost_pm": 0,
		"range": 5, "effect": "Trace un glyphe (3x3; 3 tours) : alliés +25% résistance", "level_required": 1,
		"spell_type": "Buff"})
	check(Combat.range_scales(gl, 5), "un glyphe gagne de la portée avec son niveau")
	var atk: Dictionary = Combat.parse({"name": "Test attaque", "classe": "Mage", "cost_pa": 3, "cost_pm": 0,
		"range": 5, "effect": "40 dégâts magiques", "level_required": 1, "spell_type": "Attaque"})
	check(not Combat.range_scales(atk, 5), "une attaque ne gagne pas de portée (elle monte en puissance)")
	var heal: Dictionary = Combat.parse({"name": "Test soin", "classe": "Heal", "cost_pa": 2, "cost_pm": 0,
		"range": 5, "effect": "Restaure 20 PV", "level_required": 1, "spell_type": "Soin"})
	check(not Combat.range_scales(heal, 5), "un soin ne gagne pas de portée")

	# ── 4. Critique ─────────────────────────────────────────────────────────────────
	var consts: Dictionary = SE.get_script_constant_map()
	var base: float = float(consts["CRIT_BASE"])
	var cap: float = float(consts["CRIT_MAX"])
	check(is_equal_approx(float(SE.crit_chance(0.0, 0.0, 0.0)), base),
		"chance de critique de base (%d %%)" % roundi(base * 100.0))
	check(float(SE.crit_chance(400.0, 0.0, 0.0)) > float(SE.crit_chance(0.0, 0.0, 0.0)),
		"l'agilité augmente la chance de critique")
	check(float(SE.crit_chance(0.0, 20.0, 10.0)) > float(SE.crit_chance(0.0, 0.0, 0.0)),
		"les objets et les talents augmentent la chance de critique")
	check(float(SE.crit_chance(100000.0, 100.0, 100.0)) <= cap,
		"la chance de critique reste plafonnée (%d %%)" % roundi(cap * 100.0))
	check(crit_dos >= 4, "sorts à critique automatique dans le dos (%d)" % crit_dos)
	check(crit_guaranteed >= 1, "sorts qui garantissent un critique (%d)" % crit_guaranteed)

	# ── 5. Téléportations : elles existent et comptent pour le déplacement du tour ────
	var tele_spells: int = 0
	var tele_kinds := {}
	for classe2: String in pm.class_names():
		for s2: Dictionary in gm._build_spells(classe2, 100):
			var pp: Dictionary = Combat.parse(s2)
			if String(pp["kind"]) != "teleport":
				continue
			tele_spells += 1
			var tk2: String = String(pp["tele"])
			tele_kinds[tk2] = int(tele_kinds.get(tk2, 0)) + 1
	check(tele_spells >= 2, "sorts de téléportation présents (%d)" % tele_spells)
	for tk3: String in tele_kinds.keys():
		check(tk3 in ["behind", "near", "group"], "forme de téléportation connue : %s (%d)" % [tk3, int(tele_kinds[tk3])])
	check(String(gm.call("_validate_swap", {"name": "Test", "swapped": false})) == "",
		"un premier déplacement dans le tour est autorisé")
	check(String(gm.call("_validate_swap", {"name": "Test", "swapped": true})) != "",
		"un second déplacement dans le même tour est refusé")
	check(String(gm.call("_validate_swap", {"name": "Test", "swapped": false,
		"statuses": [{"id": "root", "turns": 1, "value": 1.0}]})) != "",
		"une unité immobilisée ne peut pas se téléporter")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
