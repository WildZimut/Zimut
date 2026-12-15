extends SceneTree
## test_sorts_distincts.gd — Repère, pour chaque classe, les sorts qui font la même chose qu'un autre
## (même signature d'effet calculée par le vrai parseur de combat ; seuls les chiffres, le coût ou la
## portée diffèrent). Un sort à 1 PA compte comme un rôle à part (petit sort d'appoint).
## Échoue s'il reste un doublon : un nouveau sort doit apporter un effet que la classe n'a pas encore.
## Lancement : godot --headless --path . -s tests/test_sorts_distincts.gd [-- Classe]

var Combat = load("res://scripts/Combat.gd")


func _init() -> void:
	_boot.call_deferred()


static func signature(p: Dictionary, pa: int) -> String:
	var ids: Array[String] = []
	for k: String in ["buffs", "debuffs", "self_buffs"]:
		for b: Dictionary in p[k]:
			ids.append(k.trim_suffix("s") + ":" + String(b["id"]))
	for d: Dictionary in p["dots"]:
		ids.append("dot:" + String(d["id"]))
	ids.sort()
	var extra: Array[String] = []
	for k2: String in ["cond", "tele", "summon", "combo_status", "chain_spell"]:
		if String(p.get(k2, "")) != "":
			extra.append("%s=%s" % [k2, p[k2]])
	if int(p["dmg"]) > 0 or int(p["adj_dmg"]) > 0 or bool(p["needs_summon"]):
		extra.append("dégâts")
	if bool(p["needs_summon"]):
		extra.append("par_invocation")
	if bool(p.get("mine", false)):
		extra.append("mine")
	for kb: String in ["dash", "swap"]:   # V562 : ruée (Champion) et échange de place (Magnétiseur)
		if bool(p.get(kb, false)):
			extra.append(kb)
	for k3: String in ["push", "pull", "ignore_def", "stun_turns", "glyph_turns"]:
		if int(p.get(k3, 0)) > 0:
			extra.append(k3)
	for gk: String in ["glyph_allies", "glyph_foes"]:
		var g: Dictionary = p.get(gk, {})
		if g.is_empty():
			continue
		var gi: Array[String] = []
		if int(g.get("dmg", 0)) > 0:
			gi.append("dégâts")
		if int(g.get("heal", 0)) > 0:
			gi.append("soin")
		for gl: String in ["buffs", "debuffs", "dots"]:
			for ge: Dictionary in g.get(gl, []):
				gi.append(String(ge["id"]))
		gi.sort()
		extra.append("%s(%s)" % [gk, ",".join(gi)])
	return ("1pa|" if pa <= 1 else "") + "%s|%s|%s|%s|pct=%s|regen=%s|cure=%s|chain=%d|zone=%d%s|adj=%s|%s|%s" % [
		p["kind"], p["aoe"], p["target"], p["dtype"] if p["kind"] == "attack" else "",
		int(p["heal_pct"]) > 0, int(p["regen"]) > 0, p["cure"], int(p["chain"]), int(p["zone_r"]),
		("" if String(p["aoe"]) != "zone" else String(p.get("zone_shape", ""))),
		int(p["adj_dmg"]) > 0, ",".join(ids), ",".join(extra)]


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var only: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	var total: int = 0
	for classe: String in pm.class_names():
		if only != "" and classe != only:
			continue
		var groups: Dictionary = {}
		var n: int = 0
		for row: Dictionary in pm.spells_of(classe):
			var spell: Dictionary = {"name": String(row["name"]), "classe": classe, "cost_pa": int(row["pa"]),
				"range": int(row["range"]), "effect": String(row["effect"]), "spell_type": String(row["type"]),
				"Degats_physiques": int(row["phys"]), "Degats_magiques": int(row["mag"]), "Soins": int(row["heal"])}
			var p: Dictionary = Combat.parse(spell)
			var sg: String = signature(p, int(row["pa"]))
			if not groups.has(sg):
				groups[sg] = []
			(groups[sg] as Array).append("niv %d %s (%d PA, po %d) : %s" % [int(row["level"]), row["name"], int(row["pa"]), int(row["range"]), row["effect"]])
			n += 1
		var dup: int = 0
		var lines: Array[String] = []
		for sg2: String in groups.keys():
			var g: Array = groups[sg2]
			if g.size() > 1:
				dup += g.size() - 1
				lines.append("  • " + sg2.get_slice("|", 0 if not sg2.begins_with("1pa") else 1) + " — " + String(sg2))
				for l: String in g:
					lines.append("      " + l)
		total += dup
		print("=== %s : %d sorts, %d en double" % [classe, n, dup])
		for l2: String in lines:
			print(l2)
	print("TOTAL DOUBLONS : %d" % total)
	# Le texte fait foi pour le recul / l'attraction, et les pièges portent leurs effets
	var fails: int = total
	var estoc: Dictionary = Combat.parse({"name": "Tir d'estoc", "classe": "Chasseur", "range": 6, "spell_type": "Attaque", "effect": "66 dégâts + repousse de 1 case"})
	print(("  ok  " if int(estoc["push"]) == 1 else "  ÉCHEC  ") + "Tir d'estoc repousse de 1 case")
	fails += 0 if int(estoc["push"]) == 1 else 1
	var frag: Dictionary = Combat.parse({"name": "Mine à fragmentation", "classe": "Artificier", "range": 4, "spell_type": "Piège",
		"effect": "Pose un piège (mine) : 65 dégâts + saignement (15 dégâts/tour; 2 tours); explose en croix si on la déclenche"})
	var ok_frag: bool = int(frag["trap"]) == 65 and bool(frag["mine"]) and (frag["dots"] as Array).size() == 1 and String(frag["dots"][0]["id"]) == "bleed"
	print(("  ok  " if ok_frag else "  ÉCHEC  ") + "Mine à fragmentation : 65 dégâts + saignement")
	fails += 0 if ok_frag else 1
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
