class_name HeroEquipmentPreview
extends SubViewportContainer
## Equipment sheet renders the same articulated vagabond as gameplay.
var _figure: Adv3DHeroRig

func setup(classe: String, equipment: Dictionary) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.name = "EquipmentViewport"
	vp.size = Vector2i(320, 400)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if GfxQuality.low() else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.85
	camera.position = Vector3(2.2, 1.98, 5.2)
	world.add_child(camera)
	camera.transform = Transform3D(Basis.IDENTITY, camera.position).looking_at(Vector3(0, 1.08, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -30, 0)
	light.light_energy = 1.2
	world.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.45
	world.add_child(fill)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6ee")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	_figure = Adv3DHeroModel.make_hero(classe, true, false) as Adv3DHeroRig
	world.add_child(_figure)
	HeroGearRig.apply(_figure, equipment)
	_figure.combat_pose("idle", 0.0)
