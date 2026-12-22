extends SceneTree
## test_dot_fatalite.gd — S18 de l'audit : `dot_will_kill` et `dot_damage_preview` sur une
## entité réelle créée par `GameManager._base_entity` (clé `current_pv`, pas un `pv`
## synthétique). Poison et brûlure sont posés sur des cibles distinctes : combinés, ils
## déclenchent la réaction élémentaire qui consomme les statuts (comportement moteur voulu).
## Lancement : godot --headless --path . -s tests/test_dot_fatalite.gd

var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var ent: Dictionary = gm._base_entity("Cible", "Enemy", "enemy", "Gobelin", 5, Vector2i(2, 2))
	ent["max_pv"] = 100
	ent["current_pv"] = 100
	check(int(ent.get("pv", -1)) == -1, "entité réelle : pas de clé `pv`, seulement `current_pv`")
	gm._apply_status({}, ent, "poison", 3, 12.0)
	check(int(gm.call("dot_damage_preview", ent)) == 12, "poison : 12 dégâts annoncés au prochain tour")
	check(not bool(gm.call("dot_will_kill", ent)), "100 PV : pas d'alerte fatale")
	ent["current_pv"] = 12
	check(bool(gm.call("dot_will_kill", ent)), "12 PV restants : le prochain tour est fatal")
	ent["current_pv"] = 13
	check(not bool(gm.call("dot_will_kill", ent)), "13 PV restants : pas fatal (13 > 12)")
	ent["current_pv"] = 0
	check(not bool(gm.call("dot_will_kill", ent)), "cible à terre : pas d'alerte")
	ent["current_pv"] = 50
	ent["statuses"] = []
	check(int(gm.call("dot_damage_preview", ent)) == 0, "sans altération : aucun dégât annoncé")
	check(not bool(gm.call("dot_will_kill", ent)), "sans altération : jamais fatal")
	var brule: Dictionary = gm._base_entity("Cible 2", "Enemy", "enemy", "Gobelin", 5, Vector2i(4, 2))
	brule["max_pv"] = 30
	brule["current_pv"] = 30
	gm._apply_status({}, brule, "burn", 2, 9.0)
	check(int(gm.call("dot_damage_preview", brule)) == 9, "brûlure seule : 9 dégâts annoncés")
	check(not bool(gm.call("dot_will_kill", brule)), "9 dégâts sur 30 PV : pas encore fatal")
	brule["current_pv"] = 9
	check(bool(gm.call("dot_will_kill", brule)), "9 dégâts sur 9 PV : la barre signale le coup fatal")
	var multi: Dictionary = gm._base_entity("Cible 3", "Enemy", "enemy", "Gobelin", 5, Vector2i(5, 2))
	multi["max_pv"] = 40
	multi["current_pv"] = 40
	gm._apply_status({}, multi, "poison", 5, 15.0)
	gm._apply_status({}, multi, "poison", 2, 30.0)
	check(int(gm.call("dot_damage_preview", multi)) == 30, "statuts de même identifiant : la valeur max sert (30)")
	check(not bool(gm.call("dot_will_kill", multi)), "40 PV contre 30 annoncés : pas fatal")
	print("RÉSULTAT : %d échecs" % fails)
	quit(1 if fails > 0 else 0)
