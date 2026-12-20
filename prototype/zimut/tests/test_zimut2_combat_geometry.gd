extends SceneTree
## Géométrie pure : aucune scène, aucune sauvegarde, aucun rendu.
const Geometry = preload("res://scripts/CombatGeometry.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)

func _init() -> void:
	var center := Vector2i(3, 3)
	check(Geometry.manhattan(Vector2i(-2, 1), Vector2i(3, 4)) == 8, "distance")
	check(Geometry.dir_to(center, center + Vector2i(2, 2)) == Vector2i.RIGHT, "priorité axe X en diagonale")
	check(Geometry.dir_to(center, center) == Vector2i.ZERO, "orientation même case")
	check(Geometry.is_behind(center + Vector2i.LEFT, center, Vector2i.RIGHT), "dos")
	check(not Geometry.is_behind(center + Vector2i.RIGHT, center, Vector2i.RIGHT), "face")
	check(not Geometry.is_behind(center, center, Vector2i.RIGHT), "même case")
	check(not Geometry.is_behind(center + Vector2i.LEFT, center, Vector2i.ZERO), "orientation inconnue")
	var end := Vector2i(6, 3)
	check(Geometry.has_los(center, end, {}), "vue libre")
	check(not Geometry.has_los(center, end, {Vector2i(4, 3): true}), "obstacle intermédiaire")
	check(Geometry.has_los(center, end, {center: true, end: true}), "extrémités ignorées")
	check(not Geometry.has_los(Vector2i.ZERO, Vector2i(4, 4), {Vector2i(2, 2): true}), "obstacle diagonal")
	check(Geometry.zone_cells(center, 2, "diamond", 8).size() == 13, "losange")
	check(Geometry.zone_cells(center, 2, "square", 8).size() == 25, "carré")
	check(Geometry.zone_cells(center, 2, "square_side", 8).size() == 4, "carré de côté 2")
	check(Geometry.zone_cells(center, 2, "cross", 8).size() == 9, "croix")
	check(Geometry.zone_cells(center, 2, "ring", 8).size() == 8, "anneau")
	check(Geometry.zone_cells(center, 3, "line", 8, center + Vector2i.LEFT) == [center, center + Vector2i.RIGHT, center + Vector2i(2, 0)], "ligne orientée et ordonnée")
	check(Geometry.zone_cells(center, 3, "cone", 8, center + Vector2i.LEFT).size() == 7, "cône")
	check(Geometry.zone_cells(Vector2i.ZERO, 2, "diamond", 8).size() == 6, "rognage bord")
	check(Geometry.align_ok(center, end, "line"), "alignement")
	check(not Geometry.align_ok(center, center + Vector2i(1, 2), "diag"), "diagonale refusée")
	check(Geometry.align_ok(center, center + Vector2i(2, 2), "cross"), "croix acceptée")
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
