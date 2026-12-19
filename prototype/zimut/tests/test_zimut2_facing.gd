extends SceneTree
const Facing = preload("res://scripts/CombatFacing.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)
func _init() -> void:
	var e := {"facing": Vector2i.RIGHT, "aim_dir": Vector2i(-3, -1)}
	check(Facing.direction(e) == Vector2i(-3, -1), "visée de sort précise")
	check(Facing.looks_back(e), "pose de dos")
	e["aim_dir"] = Vector2i.ZERO
	check(Facing.direction(e) == Vector2i.RIGHT, "visée nulle ne masque pas orientation")
	check(not Facing.looks_back(e), "retour face après pivot")
	e.erase("aim_dir")
	e["facing"] = Vector2i.DOWN
	check(Facing.to_screen(Facing.direction(e)).x < 0, "sprite dirigé à gauche")
	check(Facing.direction({}) == Vector2i.ZERO, "pas de direction inventée")
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
