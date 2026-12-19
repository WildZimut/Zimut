extends SceneTree
const Bridge = preload("res://scripts/CombatPresentation.gd")
var failures := 0
class Grid extends Node:
	var blocked := true
	var biome := ""
	var refreshes := 0
	func is_busy() -> bool:
		return blocked
	func apply_biome(value: String) -> void:
		biome = value
	func update_entity_display() -> void:
		refreshes += 1
class Hud extends Node:
	var resets := 0
	func hide_game_over_panel() -> void:
		resets += 1
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)
func _init() -> void:
	var p := Bridge.new()
	check(not p.busy(), "combat sans vue")
	p.refresh("Forêt")
	p.reset_hud()
	var grid := Grid.new()
	var hud := Hud.new()
	p.attach(grid, hud)
	check(p.busy(), "vue occupée")
	grid.blocked = false
	check(not p.busy(), "vue disponible")
	p.refresh("Forêt")
	p.reset_hud()
	check(grid.biome == "Forêt" and grid.refreshes == 1 and hud.resets == 1, "notifications")
	var next := Grid.new()
	p.attach(next, hud)
	p.detach(grid)
	check(p.busy(), "ancienne scène ne détache pas la nouvelle")
	p.detach(next)
	check(not p.busy(), "détachement")
	p.attach(next, hud)
	next.free()
	check(not p.busy(), "référence libérée")
	p.refresh("Forêt")
	grid.free()
	hud.free()
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
