extends SceneTree
## test_heal_sorts.gd — Sorts de bas niveau du Heal (≤ niveau 28) : chacun a un rôle distinct (déc. 2026).
## Lancement : godot --headless --path . -s tests/test_heal_sorts.gd

var fails: int = 0
var Combat = load("res://scripts/Combat.gd")


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


## Signature d'un sort : ce qu'il fait vraiment en combat (pas son nom ni ses chiffres). Un sort à 1 PA
## (petit soin d'appoint pour finir ses PA) compte comme un rôle à part.
static func signature(p: Dictionary, pa: int) -> String:
	var ids: Array[String] = []
	for k: String in ["buffs", "debuffs", "self_buffs"]:
		for b: Dictionary in p[k]:
			ids.append(k + ":" + String(b["id"]))
	for d: Dictionary in p["dots"]:
		ids.append("dot:" + String(d["id"]))
	ids.sort()
	return ("1pa|" if pa <= 1 else "") + "%s|%s|%s|pct=%s|regen=%s|cure=%s|chain=%d|zone=%d|adj=%s|%s" % [p["kind"], p["aoe"], p["target"],
		int(p["heal_pct"]) > 0, int(p["regen"]) > 0, p["cure"], int(p["chain"]), int(p["zone_r"]), int(p["adj_dmg"]) > 0, ",".join(ids)]


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var sigs: Dictionary = {}
	var parsed: Dictionary = {}
	for row: Dictionary in pm.spells_of("Heal"):
		if int(row["level"]) > 28:
			continue
		var spell: Dictionary = {"name": String(row["name"]), "classe": "Heal", "cost_pa": int(row["pa"]),
			"range": int(row["range"]), "effect": String(row["effect"]), "spell_type": String(row["type"]),
			"Degats_physiques": int(row["phys"]), "Degats_magiques": int(row["mag"]), "Soins": int(row["heal"])}
		var p: Dictionary = Combat.parse(spell)
		parsed[String(row["name"])] = p
		var sg: String = signature(p, int(row["pa"]))
		check(not sigs.has(sg), "%s : rôle distinct%s" % [row["name"], (" (même effet que " + String(sigs.get(sg, "")) + ")") if sigs.has(sg) else ""])
		sigs[sg] = String(row["name"])
	print("Effets attendus :")
	var es: Dictionary = parsed.get("Éclair sacré", {})
	check(String(es.get("kind", "")) == "attack" and int(es["dmg"]) == 20 and String((es["debuffs"] as Array)[0]["id"]) == "weaken", "Éclair sacré : dégâts + affaiblit la cible")
	var tl: Dictionary = parsed.get("Trait de lumière", {})
	check(int(tl.get("chain", 0)) == 2, "Trait de lumière : touche 2 cibles")
	var pr: Dictionary = parsed.get("Prière", {})
	check(String(pr.get("kind", "")) == "heal" and int(pr["heal_pct"]) == 20 and int(pr["heal"]) == 0, "Prière : soigne 20 % des PV max")
	var lb: Dictionary = parsed.get("Lumière bénie", {})
	check(int(lb.get("heal", 0)) == 16 and String((lb["buffs"] as Array)[0]["id"]) == "dmg_up" and String(lb["target"]) == "ally", "Lumière bénie : soin + bonus de dégâts sur l'allié")
	var rp: Dictionary = parsed.get("Prière rapide", {})
	check(int(rp.get("heal", 0)) == 20 and String((rp["buffs"] as Array)[0]["id"]) == "pm_up", "Prière rapide : soin + 1 PM pour l'allié")
	var mr: Dictionary = parsed.get("Mot de restauration", {})
	check(String(mr.get("aoe", "")) == "team" and bool(mr["cure"]), "Mot de restauration : soin de groupe qui purifie")
	print("Prière progresse avec le niveau du sort :")
	var lv5: Dictionary = {"name": "Prière", "classe": "Heal", "range": 2, "effect": "Restaure 20% PV", "spell_type": "Soin",
		"Soins": 0, "mult": 1.24, "spell_level": 5}
	check(int(Combat.parse(lv5)["heal_pct"]) == 25, "niveau 5 : 25 % des PV max")
	var prev: Dictionary = pm.spell_preview("Heal", "Prière", 3)
	check(int(prev.get("base_value", 0)) == 20 and String(prev.get("label", "")).contains("%"), "aperçu de la fiche : soin en % des PV max")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
