extends SceneTree
## Audit des décors de donjon — rendu des salles existantes (toutes Nations, salles 1 à 4)
## et captures cadrées comme en jeu (caméra orthographique ISO du combat), sans rien modifier.
## Captures (écran virtuel requis) :
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --display-driver x11 --rendering-method \
##     gl_compatibility --resolution 1920x864 --path . -s tests/shot_salles_audit.gd -- <dossier>
## Voir mistral/AUDIT_DECORS_DONJON.md.
func _init() -> void:
	_boot.call_deferred()

func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("capture : ", path)

func _boot() -> void:
	var AR: GDScript = load("res://scripts/adventure_iso/AdvIsoRoom.gd")
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var PM: GDScript = load("res://scripts/ProgressionManager.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out)
	var zones: Array = PM.ADVENTURE_ZONES.keys()
	var done: int = 0
	for z: String in zones:
		var biome: String = String(PM.ADVENTURE_ZONES[z]["biome"])
		for room: int in range(1, 5):
			var b: Dictionary = AR.build(biome, "", room)
			var room_root: Node3D = b["root"]
			room_root.name = "Salle_%s_%d" % [biome, room]
			root.add_child(room_root)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 21.0
			cam.near = 0.5
			cam.far = 200.0
			root.add_child(cam)
			var pitch: float = deg_to_rad(-30.0)
			var offset: Vector3 = Basis(Vector3.UP, IW.CAM_YAW) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, 55)
			cam.global_position = Vector3(7.5, 2.2, 7.5) + offset
			cam.look_at(Vector3(7.5, 2.2, 7.5), Vector3.UP)
			cam.current = true
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			_shot("%s/%s_s%d.png" % [out, biome, room])
			room_root.queue_free()
			cam.queue_free()
			await create_timer(0.2).timeout
			done += 1
	print("salles capturées : ", done)
	quit(0)
