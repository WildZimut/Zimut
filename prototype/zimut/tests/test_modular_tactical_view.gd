extends SceneTree
## Regression: the rendered texture and scale must change together and HP stays above fighters.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.active_save = {"zimut2_roster": true, "progressive_team": true, "team": [{"classe": "Chasseur", "equipment": {}}]}
	var e := {"classe": "Chasseur", "team": "player", "entity_type": "Player", "current_pv": 90, "max_pv": 90}
	var view := EntityView.new()
	root.add_child(view)
	view.setup(e)
	for i in range(5):
		await process_frame
	var ok: bool = view._h3d != null and view._h3d.ready_ok
	ok = ok and view.sprite.texture == view._h3d.texture()
	ok = ok and is_equal_approx(view.height, EntityView.height_for(e) * 0.85 * view._size_mult())
	ok = ok and view._combat_hud.z_index == 180 and not view._combat_hud.z_as_relative
	print("PASS: modular texture, size and health overlay" if ok else "FAIL: modular tactical view")
	view.queue_free()
	await process_frame
	quit(0 if ok else 1)
