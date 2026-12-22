extends SceneTree
## Captures de locomotion (départ, marche, course, virage, freinage) pour la phase 4.1.
##   xvfb-run -a godot --rendering-method gl_compatibility --path . -s tests/shot_locomotion.gd -- <dossier>
## Même scénario temporel avant et après modification du rig : les PNG sont comparables.

const DT := 1.0 / 60.0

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
	w.add_child(rig)
	var cam := Camera3D.new()
	cam.position = Vector3(3.2, 1.5, 0.0)
	w.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	cam.fov = 40.0
	await create_timer(0.5).timeout

	# 0–1 s repos · 1–3,5 s accélération/course · 3,5–6,5 s marche · 6,5–8 s virage · 8–10 s freinage
	var plan: Array = []
	for i in range(60): plan.append([0.0, 0.0])
	for i in range(150): plan.append([5.0, 0.0])
	for i in range(180): plan.append([1.4, 0.0])
	for i in range(90): plan.append([4.5, 3.5])
	for i in range(120): plan.append([0.0, 0.0])
	var marks := {
		"repos": 54, "depart": 66, "course": 180,
		"marche": 360, "virage": 450, "freinage": 486,
	}
	var done := {}
	for f in range(plan.size()):
		rig.animate(DT, plan[f][0], plan[f][1])
		if f == 390:
			# vue trois-quarts face : le roulis du virage est visible de face, pas de profil
			cam.position = Vector3(1.6, 1.5, 2.8)
			cam.look_at(Vector3(0, 0.95, 0))
		for name2: String in marks:
			if not done.has(name2) and f == marks[name2]:
				done[name2] = true
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out + "/" + name2 + ".png")
	quit(0)
