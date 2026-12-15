extends SceneTree
## V562 : sprites 2D (12 poses) d'un héros 3D à clips, pour les écrans et le mode sans « 3D en direct ».
##   xvfb-run -a godot --rendering-method gl_compatibility --path . -s tools/bake_sprites_3d.gd -- <modele.glb> <dossier> <nom>
## Écrit <dossier>/<nom>{,_idle_2,_attack,_attack_2,_cast,_cast_2}.png et les mêmes en « _back » (fond transparent,
## 2× la taille finale) ; tools/finish_sprites_3d.py réduit et ajoute le contour.
const POSES := [["", "Idle", 0.0], ["_idle_2", "Idle", 0.3], ["_attack", "Attack", 0.3], ["_attack_2", "Attack", 0.55],
	["_cast", "Cast", 0.3], ["_cast_2", "Cast", 0.6]]


func _init() -> void:
	_b.call_deferred()


func _b() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	root.transparent_bg = true
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(a[0], st) != OK:
		push_error("glb illisible")
		quit(1)
		return
	var sc: Node3D = doc.generate_scene(st)
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(sc)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.6
	var env := WorldEnvironment.new()
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.05
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.25
	world.add_child(cam)
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	for view: Array in [["", -35.0], ["_back", 145.0]]:
		var y: float = deg_to_rad(float(view[1]))
		cam.position = Vector3(sin(y) * 4.0, 1.35, cos(y) * 4.0)
		cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)
		for p: Array in POSES:
			ap.play(String(p[1]))
			ap.seek(float(p[2]) * ap.current_animation_length, true)
			ap.pause()
			for _k in 3:
				await process_frame
			var img: Image = root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s%s%s.png" % [a[1], a[2], String(view[0]), String(p[0])])
	quit(0)
