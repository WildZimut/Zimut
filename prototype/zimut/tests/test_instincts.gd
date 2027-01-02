extends "res://tests/test_phase6_sylve.gd"
const Instinct := preload("res://scripts/SylveInstinct.gd")

func run() -> void:
	gm = root.get_node("GameManager")
	pm = root.get_node("ProgressionManager")
	await process_frame
	ai = (load("res://scripts/TurnManager.gd") as GDScript).new()
	ai.game_manager = gm
	for iso in [false,true]:
		setup(1,iso)
		var guard: Dictionary = gm.enemies[0]
		var archer: Dictionary = gm.enemies[1]
		var first: String = guard.spells[0].name
		Instinct.configure(guard,"Gobelin")
		check(guard.spells[0].name == first,"rencontre fixe préservée")
		guard.erase("sylve_role")
		Instinct.configure(guard,"Gobelin")
		var web := Combat.parse(guard.spells[2])
		check(web.kind == "glyph","toile")
		arrange([Vector2i(1,1),Vector2i(1,4),Vector2i(1,6)])
		var aim := Vector2i(1,2)
		check(ai._score_cast(guard,guard.spells[2],web,aim)>0.0,"toile à distance")
		arrange([Vector2i(1,1),Vector2i(2,1),Vector2i(1,6)])
		check(ai._score_cast(guard,guard.spells[2],web,aim)==0.0,"morsure au contact")
		Instinct.configure(guard,"Squelette")
		check(Combat.parse(guard.spells[2]).kind == "heal","soutien de la Dryade")
		Instinct.configure(guard,"Troll")
		guard.max_pv = 100
		guard.current_pv = 50
		Instinct.wounded(gm,guard)
		check(Combat.has_status(guard,"root") and Combat.has_status(guard,"def_up"),"ancrage")
		guard.defense = 100
		Instinct.configure(guard,"Golem de mousse")
		Instinct.wounded(gm,guard)
		check(guard.defense == 80,"première fissure")
		guard.current_pv = 20
		Instinct.wounded(gm,guard)
		Instinct.wounded(gm,guard)
		check(guard.defense == 60,"pas de cumul")
		arrange([Vector2i(1,1),Vector2i(3,3),Vector2i(3,4)])
		Instinct.configure(guard,"Sentinelle d'écorce")
		Instinct.wounded(gm,guard)
		check(Combat.has_status(archer,"def_up"),"égide")
		guard.classe = "Limon sylvestre"
		Instinct.configure(guard,guard.classe)
		check(guard.max_pv == 80 and guard.fragment_hp == 10,"réserve")
		var drops: int = gm.fight_enemies.size()
		guard.current_pv = 0
		gm._check_deaths()
		check(gm.enemies.size() == 3 and gm.fight_enemies.size() == drops,"division sans butin supplémentaire")
		for child: Dictionary in gm.enemies:
			if child.uid != archer.uid:
				check(gm.entity_at(gm.pos_of(child)) == child and gm.turn_order.has(child),"cases et initiative")
				check(child.current_pv == 10 and not child.has("fragment_hp"),"génération unique")
				child.current_pv = 0
		gm._check_deaths()
		check(gm.enemies.size()==1,"fin de division")
	ai.free()
	print("Instincts · erreurs ",failures)
	quit(int(failures > 0))
