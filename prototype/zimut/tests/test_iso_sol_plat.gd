extends SceneTree
## Vue iso : le sol affiché est un plan à y = 0, donc height_at doit renvoyer 0 (héros, PNJ et mobs
## posés au ras du sol — plus d'enfoncement ni de lévitation). Les vues 3D gardent leur relief.
## Lancement : godot --headless -s tests/test_iso_sol_plat.gd --path .
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var W: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var pm: Node = root.get_node("/root/ProgressionManager")
	check(bool(W.flat_relief) == false, "relief actif par défaut (vues 3D)")
	# Vue 3D fermée : relief doux historique, height_at s'en écarte
	W.set_relief("foret_sylve", false)
	var hmin: float = 99.0
	var hmax: float = -99.0
	for x: int in range(0, 40, 2):
		for y: int in range(0, 40, 2):
			var h: float = W.height_at(float(x) * W.CELL, float(y) * W.CELL)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
	check(hmax - hmin > 0.05, "vue 3D : relief présent (%.2f d'écart)" % (hmax - hmin))
	# Vue iso : build pose le sol plat et height_at ne s'en écarte plus
	var world: Node3D = IW.build("foret_sylve")
	check(bool(W.flat_relief), "vue iso : sol plat posé par AdvIsoWorld.build")
	var bad := 0
	for x2: int in range(0, 92):
		for y2: int in range(0, 56):
			if W.height_at(float(x2) * W.CELL + 1.1, float(y2) * W.CELL + 0.7) != 0.0:
				bad += 1
	check(bad == 0, "vue iso : height_at = 0 sur toute la zone (%d écarts)" % bad)
	var c: Vector3 = W.cell_center(Vector2i(84, 26))
	check(c.y == 0.0, "cell_center posé à y = 0 en vue iso")
	check(W.height_at(123.4, 57.9) == 0.0, "height_at = 0 hors grille aussi (pas d'enfoncement aux bords)")
	world.free()
	# Retour en vue 3D : le relief revient
	W.set_relief("montagne_pics", true)
	check(bool(W.flat_relief) == false, "retour vue 3D : relief rétabli")
	check(W.height_at(float(10) * W.CELL, float(10) * W.CELL) != 0.0, "retour vue 3D : height_at suit le relief")
	print("ÉCHECS : %d" % fails)
	quit(fails)
