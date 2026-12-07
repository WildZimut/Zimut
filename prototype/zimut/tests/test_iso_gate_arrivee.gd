extends SceneTree
## Franchir une porte en vue Iso : on arrive devant la porte qui revient vers la carte quittée (pas aux mêmes
## coordonnées que sur la carte précédente).   godot --headless --path . -s tests/test_iso_gate_arrivee.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	create_timer(80.0).timeout.connect(func() -> void:
		print("délai dépassé")
		quit(2))
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var d: Dictionary = pm.new_game(4, "GateT")
	d["campaign_mode"] = "adventure"
	var adv: Dictionary = pm.adventure_state(d)
	# dans les Terres de Cendre, sur la porte ouest (retour vers la Sylve : toujours ouverte)
	var gate := Vector2i(-1, -1)
	for g: Vector2i in AT.gates_of("brasier_cendres").keys():
		if String(AT.gates_of("brasier_cendres")[g]["to"]) == "foret_sylve":
			gate = g
	ck(gate.x >= 0, "porte des Terres de Cendre vers la Sylve")
	adv["zone"] = "brasier_cendres"
	adv["zones_unlocked"] = ["foret_sylve", "brasier_cendres"]
	adv["hero_pos"] = [gate.x, gate.y]
	pm.write_save(4, d)
	gm.active_save = pm.load_save(4)
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	current_scene = sc
	await process_frame
	await process_frame
	sc = current_scene
	ck(is_instance_valid(sc) and sc.explorer != null, "scène Iso ouverte dans les Terres de Cendre")
	if is_instance_valid(sc) and sc.explorer != null:
		sc.explorer.position = AW.cell_center(gate)
		sc._try_gate(gate)
	var st: Dictionary = gm.active_save.get("adventure", {})
	var hp := Vector2i(int(st["hero_pos"][0]), int(st["hero_pos"][1]))
	var back := Vector2i(-1, -1)
	for g2: Vector2i in AT.gates_of("foret_sylve").keys():
		if String(AT.gates_of("foret_sylve")[g2]["to"]) == "brasier_cendres":
			back = g2
	ck(String(st.get("zone", "")) == "foret_sylve", "arrivé dans la Sylve")
	ck(back.x >= 0 and Vector2(hp).distance_to(Vector2(back)) <= 3.0, "devant la porte vers les Terres de Cendre (%s, porte %s)" % [hp, back])
	pm.delete_save(4)
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
