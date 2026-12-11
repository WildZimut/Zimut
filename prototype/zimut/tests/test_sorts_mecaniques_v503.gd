extends SceneTree
## V503 : le coup critique devient un paramètre de sort (« [crit +8%] ») et le cache de `Combat.parse`
## se réanalyse quand les données du sort changent (niveau, portée, coût, multiplicateur, effet).
##
## Lancement : godot --headless --path . -s tests/test_sorts_mecaniques_v503.gd

var fails: int = 0
var Combat = load("res://scripts/Combat.gd")
var SE = load("res://scripts/StatEffects.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell(effect: String, extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"name": "Test V503", "classe": "Mage", "cost_pa": 3, "cost_pm": 0, "range": 5,
		"effect": effect, "level_required": 1, "spell_type": "Attaque"}
	for k: String in extra.keys():
		d[k] = extra[k]
	return d


func _boot() -> void:
	await process_frame
	var gm: Node = root.get_node("GameManager")
	var guard: int = 0
	while gm.get_spells_data().is_empty() and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données de sorts chargées (%d lignes)" % gm.get_spells_data().size())

	# ── 1. Lecture de l'étiquette ───────────────────────────────────────────────────
	check(is_equal_approx(float(Combat.parse(_spell("40 dégâts magiques [crit +8%]")).get("crit_bonus", 0.0)), 0.08),
		"« [crit +8%] » lue en proportion (0,08)")
	check(is_equal_approx(float(Combat.parse(_spell("40 dégâts magiques")).get("crit_bonus", 0.0)), 0.0),
		"sans étiquette, aucun bonus de critique")
	check(is_equal_approx(float(Combat.parse(_spell("40 dégâts magiques [crit +99%]")).get("crit_bonus", 0.0)), 0.40),
		"un bonus écrit reste plafonné à 40 points")
	check(is_equal_approx(float(Combat.parse(_spell("40 dégâts magiques [crit +8%]", {"spell_level": 8})).get("crit_bonus", 0.0)), 0.10),
		"+2 points de critique au niveau de sort 8")

	# ── 2. Effet réel sur les dégâts attendus ───────────────────────────────────────
	var att: Dictionary = {"x": 0, "y": 0, "agility": 0, "fx": {}}
	var tgt: Dictionary = {"x": 1, "y": 0, "facing": Vector2i.RIGHT, "defense": 0, "fx": {}}
	var sans: int = int(Combat.calc_damage(att, tgt, 100.0, "mag", 0.0, false, true)["dmg"])
	var avec: int = int(Combat.calc_damage(att, tgt, 100.0, "mag", 0.0, false, true, 0.10)["dmg"])
	check(avec > sans, "le bonus de critique augmente les dégâts attendus (%d → %d)" % [sans, avec])
	var sur: Dictionary = {"x": 0, "y": 0, "agility": 4000.0, "fx": {}}
	var cap: float = float(SE.get_script_constant_map()["CRIT_MAX"])
	check(is_equal_approx(float(SE.crit_chance(4000.0, 0.0, 0.0)), cap),
		"l'agilité seule atteint déjà le plafond de critique (%d %%)" % roundi(cap * 100.0))
	check(int(Combat.calc_damage(sur, tgt, 100.0, "mag", 0.0, false, true, 0.40)["dmg"])
		== int(Combat.calc_damage(sur, tgt, 100.0, "mag", 0.0, false, true)["dmg"]),
		"au plafond, le bonus du sort n'ajoute plus rien")

	# ── 3. Infobulle ────────────────────────────────────────────────────────────────
	var d: String = Combat.describe(_spell("40 dégâts magiques [crit +8%]"))
	check(not d.contains("["), "l'étiquette de critique est retirée de la description")
	check(d.contains("critique") and d.contains("+8"), "la description annonce « Chance de critique : +8 % » (%s)" % d.replace("\n", " | "))

	# ── 4. Cache de parse : réanalyse quand les données changent ────────────────────
	var s: Dictionary = _spell("40 dégâts magiques [crit +8%]")
	check(int(Combat.parse(s).get("range_bonus", 0)) == 0, "niveau de sort 1 : pas de bonus de portée")
	s["spell_level"] = 8
	check(int(Combat.parse(s).get("range_bonus", 0)) == 2,
		"le profil est réanalysé quand le niveau de sort est posé après coup (portée +2)")
	var m: Dictionary = _spell("40 dégâts magiques [min 3]")
	check(int(Combat.parse(m)["min_range"]) == 3, "portée minimale lue à la première analyse")
	m["range"] = 2
	check(int(Combat.parse(m)["min_range"]) == 1, "une portée modifiée après coup est prise en compte")

	# ── 5. Les données portent l'étiquette et la lisent ─────────────────────────────
	var raw: PackedStringArray = FileAccess.get_file_as_string("res://data/sorts.txt").split("\n")
	var nb_crit: int = 0
	for i: int in range(1, raw.size()):
		var c: PackedStringArray = raw[i].split(",")
		if c.size() < 6:
			continue
		if String(c[5]).to_lower().contains("[crit +"):
			nb_crit += 1
	check(nb_crit >= 8, "sorts à bonus de critique dans les données (%d)" % nb_crit)
	var cible: Dictionary = {}
	for s2: Dictionary in gm._build_spells("Chasseur", 100):
		if String(s2["name"]) == "Tir ciblé":
			cible = s2
	check(not cible.is_empty() and is_equal_approx(float(Combat.parse(cible).get("crit_bonus", 0.0)), 0.10),
		"« Tir ciblé » porte +10 points de critique")
	check(Combat.describe(cible).contains("critique"), "son infobulle l'annonce")

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
