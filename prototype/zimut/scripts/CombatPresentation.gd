class_name CombatPresentation
extends RefCounted
## Pont facultatif vers les vues Tactique/Iso, sans dépendance de scène dans le noyau.
var _grid: WeakRef
var _hud: WeakRef

func attach(grid: Node, hud: Node) -> void:
	_grid = weakref(grid)
	_hud = weakref(hud)

func detach(grid: Node) -> void:
	if _node(_grid) == grid:
		_grid = null
		_hud = null

func _node(ref: WeakRef) -> Node:
	if ref == null:
		return null
	var n := ref.get_ref() as Node
	return n if is_instance_valid(n) and not n.is_queued_for_deletion() else null

func busy() -> bool:
	var grid := _node(_grid)
	return grid != null and grid.has_method("is_busy") and grid.is_busy()

func reset_hud() -> void:
	var hud := _node(_hud)
	if hud != null and hud.has_method("hide_game_over_panel"):
		hud.hide_game_over_panel()

func refresh(biome: String) -> void:
	var grid := _node(_grid)
	if grid == null or not grid.has_method("update_entity_display"):
		return
	if grid.has_method("apply_biome"):
		grid.apply_biome(biome)
	grid.update_entity_display()
