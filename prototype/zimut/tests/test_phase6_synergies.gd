extends SceneTree
## Phase 6.3 — vrais sorts du catalogue, avec et sans état d'un autre héros.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func _initialize() -> void:
	run.call_deferred()

func spell_of(gm: Node, hero: String, title: String) -> Dictionary:
	for s: Dictionary in gm._build_spells(hero, 100):
		if s.name == title:
			return s
	return {}

func hud(gm: Node, hero: Dictionary, spell: Dictionary, target: Dictionary, label: String) -> void:
	var settings := root.get_node("GameSettings")
	var previous: bool = settings.synergy_hints
	settings.synergy_hints = true
	var grid: GDScript = load("res://scripts/GridManager.gd")
	var iso: Node = (load("res://scripts/adventure_iso/IsoGridView.gd") as GDScript).new()
	var view := Node3D.new()
	var preview := Label3D.new()
	preview.name = "Preview"
	view.add_child(preview)
	var text: String = grid.with_synergy(gm, hero, spell, target, "-60~90  KO ?")
	iso._set_preview(view, text)
	check(text == "-60~90  KO ?\n" + label and preview.text == text, "deux lignes en Tactique et ISO")
	iso.free()
	view.free()
	gm.current_turn = 0
	hero.spells = [spell]
	var ui: Node = (load("res://scripts/UIManager.gd") as GDScript).new()
	ui.set_meta("force_mobile", true)
	root.add_child(ui)
	ui.init(gm)
	check(ui._cards.size() == 1 and ui._cards[0].synergy_ready, "carte dorée")
	ui._show_tip(spell)
	check(ui._tip_label.text.contains("combo disponible"), "explication au maintien")
	check(ui._tip_label.text.contains(target.name) and ui._tip_label.text.contains(label), "cible et provenance du bonus")
	var pa: int = hero.current_pa
	hero.current_pa = 0
	ui._refresh()
	check(not ui._cards[0].synergy_ready, "PA insuffisants")
	hero.current_pa = pa
	settings.synergy_hints = false
	ui._refresh()
	check(not ui._cards[0].synergy_ready, "carte désactivée")
	check(grid.with_synergy(gm, hero, spell, target, "-60~90") == "-60~90", "aide désactivée")
	settings.synergy_hints = previous
	ui.free()

func run() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_slot = -1
	gm.set_combat_seed(603)
	for pair: Array in [
		["Chasseur", "Glyphe d'entrave", "Mage", "Foudre", "slow", 40],
		["Sylvain", "Étreinte végétale", "Chasseur", "Tir ciblé", "root", 50],
		["Chasseur", "Flèche de feu", "Heal", "Colère céleste", "burn", 40],
		["Assassin", "Poison", "Sylvain", "Fouet épineux", "poison", 40],
	]:
		gm.set_custom_team([{"classe": pair[0]}, {"classe": pair[2]}])
		gm.init_grid()
		gm.init_entities()
		gm.obstacles.clear()
		gm.terrain.clear()
		for unit: Dictionary in gm.all_entities():
			gm.grid[unit.y][unit.x] = null
		var first: Dictionary = gm.players[0]
		var second: Dictionary = gm.players[1]
		var foe: Dictionary = gm.enemies[0]
		gm.enemies = [foe]
		for unit: Dictionary in [first, second, foe]:
			unit.x = 1 if unit == second else 4
			unit.y = 2 if unit == first else 4
			gm.grid[unit.y][unit.x] = unit
		foe.max_pv = 5000
		foe.current_pv = 5000
		gm.active_entity = first
		gm._refresh_board_markers()
		var opener := spell_of(gm, pair[0], pair[1])
		var answer := spell_of(gm, pair[2], pair[3])
		check(not opener.is_empty() and not answer.is_empty(), pair[3])
		if opener.is_empty() or answer.is_empty():
			continue
		var pos: Vector2i = gm.pos_of(foe)
		check(gm.cast_spell(first, opener, pos), "préparation " + str(pair[1]))
		gm.active_entity = second
		check(Combat.has_status(foe, pair[4]), "état " + str(pair[4]))
		check(gm.validate_cast(second, answer, pos) == "", "réponse licite " + str(pair[3]))
		var profile := Combat.parse(answer)
		check(Combat.synergy_pct(profile, foe, second.casts) == pair[5], "bonus catalogue")
		check(Combat.describe(answer).contains("+%d %%" % pair[5]), "bonus décrit")
		var before: int = gm.estimate_damage(second, answer, foe)
		var bounds: Vector2i = gm.estimate_damage_range(second, answer, foe)
		var label := "%s +%d %%" % [pair[0], pair[5]]
		check(gm.synergy_hint(second, answer, foe) == label, "auteur et taux " + label)
		var rng_state: int = gm._rng.state
		check(gm.has_synergy_target(second, answer), "occasion jouable")
		hud(gm, second, answer, foe, label)
		check(gm._rng.state == rng_state, "aucun tirage pendant l’aide")
		Combat.add_status(foe, "immune", 1)
		check(not gm.has_synergy_target(second, answer), "immunité")
		Combat.remove_status(foe, "immune")
		gm.obstacles[Vector2i(2, 4)] = "tree"
		check(not gm.has_synergy_target(second, answer), "ligne de vue coupée")
		gm.obstacles.clear()
		var saved: Array = foe.statuses.duplicate(true)
		# Même focus, mêmes positions, seul l'état diffère.
		Combat.remove_status(foe, pair[4])
		check(Combat.synergy_pct(profile, foe, second.casts) == 0, "fin du bonus")
		check(before > gm.estimate_damage(second, answer, foe), "score IA " + str(pair[3]))
		check(bounds.x > gm.estimate_damage_range(second, answer, foe).x, "aperçu " + str(pair[3]))
		check(not gm.has_synergy_target(second, answer) and gm.synergy_hint(second, answer, foe).is_empty(), "aide retirée après purge")
		foe.statuses = saved
		first.max_pv = 200
		first.current_pv = 70
		check(gm.synergy_hint(second, answer, foe) == label + " · Secours", "secours annoncé au seuil")
		check(gm.relay_partner(first, profile, foe).is_empty(), "pas de secours pour son propre état")
		first.current_pv = 0
		check(gm.relay_partner(second, profile, foe).is_empty(), "un allié KO ne revient pas")
		first.current_pv = 70
		var hp: int = foe.current_pv
		check(gm.cast_spell(second, answer, pos), "résolution")
		check(first.current_pv == 86, "secours de 8 % sur combo effectif")
		foe.statuses = saved.duplicate(true)
		first.current_pv = 40
		check(gm.relay_partner(second, profile, foe).is_empty(), "un seul secours par héros et par manche")
		var actual: int = hp - foe.current_pv
		check(actual >= bounds.x - 1 and actual <= bounds.y + 1, "dégâts dans la fourchette, sans bonus en double")
	var follow := spell_of(gm, "Assassin", "Estoc rapide")
	if not follow.is_empty():
		check(Combat.synergy_pct(Combat.parse(follow), {}, {"Lame fatale": 1}) == 30, "enchaînement solo")
		check(Combat.synergy_pct(Combat.parse(follow), {}, {}) == 0, "aucun transfert de l'historique")
		var solo: Dictionary = gm.players[0]
		solo.casts = {"Lame fatale": 1}
		check(gm.synergy_hint(solo, follow, gm.enemies[0]) == "Suite +30 %", "enchaînement individuel")
		check(gm.synergy_hint(gm.players[1], follow, gm.enemies[0]).is_empty(), "historique du lanceur seulement")
	else:
		check(false, "Estoc rapide absent")
	print("Phase 6.3 — erreurs ", failures)
	quit(1 if failures else 0)
