extends SceneTree
## test_sorts_niveaux.gd — Contrôle de l'évolution des sorts de TOUS les héros avec leur niveau (1 → 10), déc. 2026.
##  • la fiche (spell_preview) montre le sort à son niveau : zone, portée et description = ce qu'applique le combat ;
##  • la valeur principale ne baisse jamais et monte à chaque niveau ; la description affiche cette valeur ;
##  • chaque sort gagne quelque chose entre le niveau 1 et le niveau 10 ;
##  • « Bonus de niveau » ne liste que des gains réels (pas de durée sur un sort sans effet qui dure) ;
##  • chaque effet garde SA durée (« -1 PA (1 tour) + -20% dégâts (2 tours) ») ;
##  • le texte d'un sort donne la même valeur que celle appliquée (Soin du Druide).
## Lancement : godot --headless --path . -s tests/test_sorts_niveaux.gd

var fails: int = 0
var oks: int = 0


func check(c: bool, m: String) -> void:
	if c:
		oks += 1
	else:
		print("  ÉCHEC  " + m)
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _spell(row: Dictionary, classe: String, lvl: int) -> Dictionary:
	var s: Dictionary = {
		"name": String(row["name"]), "classe": classe, "cost_pa": int(row["pa"]), "cost_pm": int(row["pm"]),
		"range": int(row["range"]), "effect": String(row["effect"]), "level_required": int(row["level"]),
		"spell_type": String(row["type"]), "Degats_physiques": int(row["phys"]),
		"Degats_magiques": int(row["mag"]), "Soins": int(row["heal"]),
	}
	if lvl > 1:   # comme GameManager : niveau posé avant tout Combat.parse
		s["spell_level"] = lvl
		s["mult"] = 1.0 + (float(lvl) - 1.0) * 6.0 / 100.0
	return s


func _has_duration(p: Dictionary) -> bool:
	for k: String in ["buffs", "debuffs", "self_buffs"]:
		for b: Dictionary in p.get(k, []):
			if not (String(b.get("id", "")) in ["stun", "root"] and k == "debuffs") and int(b.get("turns", 0)) > 0:
				return true
	return int(p.get("glyph_turns", 0)) > 0 or int(p.get("regen_turns", 0)) > 0


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var n_spells: int = 0
	for classe: String in pm.class_names():
		for row: Dictionary in pm.spells_of(classe):
			n_spells += 1
			var nm: String = String(row["name"])
			var tag: String = "%s / %s" % [classe, nm]
			var prev_val: int = -1
			var p1: Dictionary = Combat.parse(_spell(row, classe, 1))
			var p10: Dictionary = Combat.parse(_spell(row, classe, 10))
			var has_dur: bool = _has_duration(p1)
			for lvl: int in range(1, 11):
				var pl: Dictionary = Combat.parse(_spell(row, classe, lvl))
				var pv: Dictionary = pm.spell_preview(classe, nm, lvl)
				check(int(pv["zone"]) == int(pl["zone_r"]), "%s niv %d : zone fiche %d = combat %d" % [tag, lvl, int(pv["zone"]), int(pl["zone_r"])])
				var rng: int = int(row["range"])
				if rng < 99 and Combat.range_scales(pl, rng):
					rng += int(pl.get("range_bonus", 0))
				check(int(pv["range_level"]) == rng, "%s niv %d : portée fiche %d = combat %d" % [tag, lvl, int(pv["range_level"]), rng])
				if String(pl["aoe"]) == "zone" and int(pl["zone_r"]) > 0 and String(pl["zone_shape"]) != "square_side":
					check(String(pv["desc"]).contains("Zone : " + Combat.zone_label(pl)), "%s niv %d : description « Zone : %s »" % [tag, lvl, Combat.zone_label(pl)])
				var v: int = int(pv["value"])
				if int(pv["base_value"]) > 0:
					check(v >= prev_val, "%s niv %d : valeur %d ne baisse pas (%d avant)" % [tag, lvl, v, prev_val])
					if lvl > 1:
						check(v > prev_val, "%s niv %d : valeur %d monte (%d avant)" % [tag, lvl, v, prev_val])
					# Le texte cite la valeur du niveau (quand il citait la valeur de base)
					if String(row["effect"]).contains(str(int(pv["base_value"])) + " "):
						check(String(pv["desc"]).contains(str(v)), "%s niv %d : la description cite %d" % [tag, lvl, v])
				prev_val = v
				if not has_dur:
					for g: Variant in pv["gains"]:
						check(not String(g).begins_with("durée"), "%s niv %d : pas de « durée » sans effet qui dure" % tag)
			check(str(p1) != str(p10), "%s : le sort évolue entre le niveau 1 et le niveau 10" % tag)
	print("  %d sorts contrôlés" % n_spells)
	# Cas précis
	var pr: Dictionary = pm.spell_preview("Géomancien", "Pointe de roc", 4)
	check(int(pr["zone"]) == 3 and String(pr["desc"]).contains("croix 3"), "Pointe de roc niv 4 : zone croix 3 dans la fiche")
	check(String(pr["desc"]).contains(str(int(pr["value"])) + " dégâts"), "Pointe de roc niv 4 : dégâts du niveau dans le texte")
	var pr10: Dictionary = pm.spell_preview("Géomancien", "Pointe de roc", 10)
	check(String(pr10["desc"]).contains("critique : +8 %"), "Pointe de roc niv 10 : critique +8 %")
	check(not (pm.spell_preview("Géomancien", "Pointe de roc", 6)["gains"] as Array).has("durée +1 tour"), "Pointe de roc : pas de bonus de durée affiché")
	var mal: Dictionary = Combat.parse({"name": "x", "classe": "Mage", "cost_pa": 3, "cost_pm": 0, "range": 6, "effect": "-1 PA (1 tour) + -20% dégâts (2 tours)", "spell_type": "Debuff"})
	var turns: Dictionary = {}
	for db: Dictionary in mal["debuffs"]:
		turns[String(db["id"])] = int(db["turns"])
	check(int(turns.get("curse", 0)) == 1 and int(turns.get("weaken", 0)) == 2, "Maléfice : -1 PA 1 tour, -20 %% dégâts 2 tours (%s)" % str(turns))
	var soin: Dictionary = pm.spell_preview("Druide", "Soin", 1)
	check(String(soin["desc"]).contains(str(int(soin["value"]))), "Soin du Druide : le texte donne le vrai soin (%d)" % int(soin["value"]))
	print("\n%s (%d contrôles, %d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", oks + fails, fails])
	quit(1 if fails > 0 else 0)
