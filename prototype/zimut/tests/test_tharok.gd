extends "res://tests/test_phase6_guardian.gd"

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	for iso in [false,true]:
		var boss := dungeon(iso)
		check(boss.get("tharok_phase") == 1,"entrée en scène")
		boss.max_pv = 1000
		boss.current_pv = 660
		gm._check_boss_phase(boss)
		check(not boss.has("roots_due"),"avant seuil")
		boss.current_pv = 650
		var pa := int(boss.max_pa)
		gm._check_boss_phase(boss)
		check(boss.get("tharok_phase") == 2 and boss.max_pa == pa+1,"éveil")
		gm._announce_roots(boss)
		check(boss.get("roots_armed") == 80,"première préparation")
		var n: int = gm.enemies.size()
		gm._strike_roots(boss,80)
		boss.current_pv = 300
		gm._check_boss_phase(boss)
		gm._announce_roots(boss)
		check(boss.get("tharok_phase") == 3 and boss.max_pa == pa+1,"troisième phase sans cumul")
		check(boss.get("roots_armed") == 60 and gm.dangers.back().get("finale",false),"dernier souffle")
		check(gm.enemies.size() == n,"pas de seconde pousse")
		gm._strike_roots(boss,60)
		gm._check_boss_phase(boss)
		check(not gm.pending_danger_of(boss) and not boss.has("roots_due"),"pas de boucle")
		boss.current_pv = 0
		gm._check_deaths()
		check(not gm.enemies.any(func(e: Dictionary) -> bool: return e.has("sprout_of")),"pousse disparue")
		boss = dungeon(iso)
		boss.current_pv = 1
		gm._check_boss_phase(boss)
		gm._announce_roots(boss)
		check(boss.get("tharok_phase")==3 and gm.dangers.size()==1,"double seuil")
	var view: Node3D = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	root.add_child(view)
	var pivot := Node3D.new()
	view.add_child(pivot)
	view._bloom(pivot,2)
	var first: MeshInstance3D = pivot.get_node("SylveHalo")
	view._bloom(pivot,3)
	var last: MeshInstance3D = pivot.get_node("SylveHalo")
	check(first.mesh != last.mesh and pivot.get_child_count() == 1,"couronne remplacée sans cumul")
	view.free()
	print("Tharok · erreurs ",failures)
	quit(int(failures > 0))
