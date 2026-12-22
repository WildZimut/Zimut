extends SceneTree
## Captures de poses de combat (garde, attaque, esquive, impact) pour la phase 4.2.
##   xvfb-run -a godot --rendering-method gl_compatibility --path . -s tests/shot_combat_poses.gd -- <dossier>

func _init() -> void:
	_boot.call_deferred()

func _boot() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var w := Node3D.new()
	root.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	w.add_child(sun)
	var rig: Adv3DHeroRig = Adv3DHeroModel.make_hero("Chasseur")
	rig.weapon_kind = "bow"
	w.add_child(rig)
	var cam := Camera3D.new()
	cam.position = Vector3(1.6, 1.4, 3.0)
	w.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	cam.fov = 40.0
	await create_timer(0.5).timeout
	var shots := {
		"garde_a": ["idle", 0.1], "garde_b": ["idle", 0.35],
		"attaque_tension": ["attack", 0.24], "attaque_release": ["attack", 0.6],
		"esquive": ["dodge", 0.5], "impact": ["hit", 0.25],
	}
	for name2: String in shots:
		rig.combat_pose(shots[name2][0], shots[name2][1])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/" + name2 + ".png")
	quit(0)
