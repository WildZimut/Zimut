extends SceneTree
## V556 : monstres procéduraux des Nations (Bestiaire) — données, sorts, mélange aux combats Iso, modèles.

var fails: int = 0


func ck(cond: bool, label: String) -> void:
	print(("  ok  " if cond else "  ÉCHEC  ") + label)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var nations: Array = ["Forêt", "Brasier", "Brumes", "Montagne", "Vents", "Ombres", "Désert", "Marées", "Cristaux", "Rouages"]
	var all_nations: bool = true
	var fams: Dictionary = {}
	for b: String in nations:
		var mobs: Array = Bestiaire.nation_mobs(b)
		if mobs.size() != 3:
			all_nations = false
		for m: String in mobs:
			if not Bestiaire.is_proc(m):
				all_nations = false
			fams[Bestiaire.family(m)] = true
	ck(all_nations, "chaque Nation a trois monstres procéduraux")
	ck(fams.size() == 6, "six familles : golems, élémentaires, automates, limons, spectres, sentinelles (%d)" % fams.size())
	# sorts : chaque monstre a un kit propre, lisible par le moteur de combat
	var ok_spells: bool = true
	var names: Dictionary = {}
	for t: String in Bestiaire.TYPES.keys():
		var sp: Array = Bestiaire.spells(t, 40)
		if sp.size() < 3:
			ok_spells = false
			print("   kit trop court : ", t)
		var has_hit: bool = false
		for s: Dictionary in sp:
			names[String(s["name"])] = true
			var p: Dictionary = Combat.parse(s)
			if String(p["kind"]) == "attack" and int(p["dmg"]) > 0:
				has_hit = true
			if String(s["effect"]).contains("[annonce]") and not bool(p["annonce"]):
				ok_spells = false
			if String(s["effect"]).contains("repousse de") and int(p["push"]) <= 0:
				ok_spells = false
				print("   poussée non lue : ", s["name"])
			if String(s["effect"]).contains("attire de") and int(p["pull"]) <= 0:
				ok_spells = false
		if not has_hit:
			ok_spells = false
			print("   aucun sort de dégâts : ", t)
	ck(ok_spells, "kits de sorts lus par le moteur (dégâts, poussées, attractions, annonces)")
	ck(names.size() >= 40, "%d sorts différents pour les nouveaux monstres" % names.size())
	ck(Combat.enemy_spells("Golem de braise", 40).size() >= 3, "Combat.enemy_spells connaît les monstres procéduraux")
	var brule: bool = false
	for s2: Dictionary in Bestiaire.spells("Golem de braise", 40):
		brule = brule or String(s2["effect"]).contains("brûle")
	ck(brule, "l'élément colore les sorts (golem de braise : brûlure)")
	# mélange aux combats
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var field_any: int = 0
	var boss_kept: bool = true
	var dungeon_ok: bool = true
	for k: int in range(60):
		var base: Array[String] = ["Gobelin", "Loup", "Gobelin", "Loup"]
		var m1: Array[String] = Bestiaire.mix(base, "Forêt", 0, rng)
		for t2: String in m1:
			if Bestiaire.is_proc(t2):
				field_any += 1
				if not (t2 in ["Golem de mousse", "Limon sylvestre"]):
					dungeon_ok = false
		var bb: Array[String] = ["Gobelin", "Gobelin", "Loup", "BOSS"]
		var m2: Array[String] = Bestiaire.mix(bb, "Brasier", 4, rng)
		if m2[3] != "BOSS":
			boss_kept = false
		var cnt: int = 0
		for t3: String in Bestiaire.mix(["Troll", "Dragonnet", "Troll", "Dragonnet"] as Array[String], "Brasier", 2, rng):
			cnt += 1 if Bestiaire.is_proc(t3) else 0
		if cnt < 1:
			dungeon_ok = false
	ck(field_any > 40, "sur la carte, les groupes mêlent souvent des monstres procéduraux (%d sur 60 combats)" % field_any)
	ck(dungeon_ok, "carte : les deux monstres de champ ; donjon : au moins un monstre procédural par salle")
	ck(boss_kept, "le Gardien n'est jamais remplacé")
	# statistiques
	var e: Dictionary = {"max_pv": 100, "current_pv": 100, "force": 40, "intelligence": 40, "agility": 20, "defense": 10,
		"max_pa": 3, "current_pa": 3, "max_pm": 3, "current_pm": 3, "statuses": []}
	Bestiaire.apply(e, "Élémentaire de vent", 10)
	ck(bool(e.get("fly", false)) and String(e["proc"]) == "Élémentaire de vent" and String(e["name"]).begins_with("Élémentaire de vent"), "élémentaire : vole, nom et type posés")
	var t4: Dictionary = {"max_pv": 100, "current_pv": 100, "force": 40, "intelligence": 40, "agility": 20, "defense": 10,
		"max_pa": 3, "current_pa": 3, "max_pm": 3, "current_pm": 3, "statuses": []}
	Bestiaire.apply(t4, "Tourelle à engrenages", 10)
	ck(int(t4["max_pm"]) == 0 and int(t4["max_pa"]) == 4, "sentinelle : immobile (0 PM), +1 PA")
	# Charger après les autoloads (IsoGridView utilise Sfx).
	var actor: GDScript = load("res://scripts/adventure_iso/AdvIsoProcActor.gd")
	var built_ok: bool = true
	for t5: String in Bestiaire.TYPES.keys():
		var a: Node3D = actor.monster(t5, 1.85)
		root.add_child(a)
		var meshes: int = a.find_children("*", "MeshInstance3D", true, false).size()
		if meshes < 8 or a.scale.y <= 0.0:
			built_ok = false
			print("   modèle pauvre : ", t5, " ", meshes)
		ck(_check_motion(a, Bestiaire.family(t5)), "impact, frappe et sort : " + t5)
		a.play_role("attack")
		a.set_moving(1.0)
		await process_frame
		a.queue_free()
	ck(built_ok, "les %d monstres se construisent et s'animent" % Bestiaire.TYPES.size())
	print("échecs : %d" % fails)
	quit(1 if fails > 0 else 0)


func _check_motion(a: Node3D, family: String) -> bool:
	# Aucun await ici. On avance les horloges à la main avec le repos figé de la grille.
	a.freeze_combat_idle()
	a._process(0.0)
	var parts: Dictionary = a.get("_parts")
	var torso: Node3D = parts["torso"]
	var anchor := a.transform
	var rest := {}
	for key: String in parts:
		rest[key] = parts[key].transform
	a._process(0.4)
	if not _at_rest(parts, rest) or not is_equal_approx(a.play_role("hit"), 0.30):
		return false
	a._process(0.06)
	if torso.transform.is_equal_approx(rest["torso"]):
		return false
	var recoil := torso.transform
	a._process(0.25)
	if not _at_rest(parts, rest):
		return false
	# Une même impulsion doit avoir la même amplitude quel que soit le découpage.
	a.play_role("hit")
	for i in range(3):
		a._process(0.02)
	if not torso.transform.is_equal_approx(recoil):
		return false
	a._process(0.25)
	if not is_equal_approx(a.play_role("attack"), 0.50):
		return false
	a._process(0.13)
	if float(a.get("attack_pose")) >= 0.0:
		return false
	a._process(0.145)
	var melee := torso.transform
	if not is_equal_approx(a.get("attack_pose"), 1.0) or melee.is_equal_approx(rest["torso"]):
		return false
	a._process(0.23)
	if not _at_rest(parts, rest) or not is_equal_approx(a.play_role("cast"), 0.50):
		return false
	a._process(0.275)
	if not is_equal_approx(a.get("attack_pose"), 1.0) or torso.transform.is_equal_approx(melee):
		return false
	if family in ["automate", "sentinelle"]:
		var muzzle: Node3D = parts["arm-1" if family == "automate" else "head"]
		if muzzle.global_basis.z.normalized().dot(a.global_basis.z.normalized()) < 0.99:
			return false
		var forward := muzzle.position.z
		a._process(0.045)
		if muzzle.position.z >= forward:
			return false
	# Enchaînement avant la fin du geste, avec impact simultané.
	a.play_role("attack")
	a.play_role("hit")
	a._process(0.51)
	return _at_rest(parts, rest) and a.transform.is_equal_approx(anchor)


func _at_rest(parts: Dictionary, rest: Dictionary) -> bool:
	for key: String in parts:
		var pivot: Node3D = parts[key]
		if not pivot.transform.is_equal_approx(rest[key]):
			return false
	return true
