extends SceneTree
## Compteur de tour du combat : limite des défis « rapides » exposée à l'interface.
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	var pm: Node = root.get_node("ProgressionManager")
	gm.active_save = {}
	gm.fight_objective = {}
	check(gm.turn_limit() == 0, "sans défi : pas de limite de tours")
	gm.fight_objective = {"kind": "swift"}
	check(gm.turn_limit() == pm.OBJECTIVE_SWIFT_TURNS, "objectif rapide : limite %d" % pm.OBJECTIVE_SWIFT_TURNS)
	gm.fight_objective = {"kind": "flawless"}
	check(gm.turn_limit() == 0, "objectif sans limite de tours")
	gm.fight_objective = {}
	# Même bandeau en Tactique et en ISO. Construire les contrôles avec leur police réelle.
	var ui: CanvasLayer = load("res://scripts/UIManager.gd").new()
	ui._initialized = true
	ui.game_manager = gm
	ui._root = Control.new()
	ui._root.size = Vector2(1280, 720)
	ui.add_child(ui._root)
	root.add_child(ui)
	gm.game_over = false
	gm.fight_dungeon_room = 3
	ui._build_turn_badge()
	await process_frame
	await process_frame
	var turn: Label = ui._turn_label
	var room: Label = ui._room_label
	check(room.visible and room.text.contains("3/4") and room.text.contains("glissant"), "consigne de la salle")
	check(turn.size.y > 0 and room.size.y > 0 and not turn.get_global_rect().intersects(room.get_global_rect()), "tour et salle sur deux lignes distinctes")
	gm.fight_dungeon_room = 4
	gm.init_grid()
	gm.enemies = [{"uid": 12, "roots_armed": 123, "current_pv": 360, "team": "enemy"}]
	var c := Vector2i(1, 1)
	var zone := {"sylve_roots": true, "cells": [c], "owner": 12, "team": "enemy"}
	gm.dangers = [zone]
	gm.grid[1][1] = {"current_pv": 22, "team": "player"}
	ui._refresh_turn_badge()
	await process_frame
	await process_frame
	check(room.text.contains("1 en danger") and room.text.contains("123 dégâts"), "alerte et dégâts restants")
	check(ui._turn_badge.size.x < 640.0 and not room.get_global_rect().intersects(turn.get_global_rect()), "bandeau compact sur 1280 × 720")
	gm.enemies[0].roots_armed = 9
	ui._refresh_turn_badge()
	check(room.text.contains("9 dégâts"), "cumul des frappes")
	gm.grid[1][1] = null
	ui._refresh_turn_badge()
	check(room.text.contains("reste libre"), "équipe hors des racines")
	gm.dangers.clear()
	ui._refresh_turn_badge()
	check(room.text.contains("4/4") and not room.text.contains("Racines"), "retour à la salle")
	gm.fight_dungeon_room = 0
	ui._refresh_turn_badge()
	check(not room.visible, "hors donjon")
	await process_frame
	await process_frame
	check(ui._turn_badge.size.x < 260 and ui._turn_badge.size.y < 60, "le bandeau se rétracte hors donjon")
	ui.free()
	var view: GDScript = load("res://scripts/adventure_iso/IsoGridView.gd")
	for mode: String in ["", "threat", "range", "move", "path", "ally", "target", "aoe_range", "nolos"]:
		var state := {c: mode}
		var marks: Dictionary = view._merge_dangers(state, [zone, zone])
		var expected := "danger" if mode in ["", "threat"] else mode + "_danger"
		check(state[c] == expected and marks.size() == 1, "deux annonces sur " + mode)
	var fill: Texture2D = view._danger_texture(BoardColors.RANGE)
	var hit: Texture2D = view._danger_texture(BoardColors.RANGE, BoardColors.TARGET)
	var ally: Texture2D = view._danger_texture(BoardColors.RANGE, BoardColors.ALLY)
	check(fill != hit and hit != ally and hit == view._danger_texture(BoardColors.RANGE, BoardColors.TARGET), "textures distinctes et réutilisées")
	var tile: Node2D = load("res://scripts/Cell.gd").new()
	root.add_child(tile)
	tile.blast_hl = true
	tile.in_move_range = true
	tile.refresh()
	await process_frame
	check(tile.is_processing(), "pulsation de danger en déplacement")
	tile.blast_hl = false
	tile.refresh()
	check(not tile.is_processing(), "arrêt de la pulsation")
	tile.free()
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
