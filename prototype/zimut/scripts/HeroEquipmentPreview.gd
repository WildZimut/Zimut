class_name HeroEquipmentPreview
extends SubViewportContainer
## Equipment sheet renders the same articulated vagabond as gameplay.
var _figure: Adv3DHeroRig
var _viewport: SubViewport
var _camera: Camera3D
var _idle_time := 0.0
var _next_frame := 0.0

func setup(classe: String, equipment: Dictionary) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.name = "EquipmentViewport"
	vp.size = Vector2i(320, 400)
	_viewport = vp
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if GfxQuality.low() else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var camera := Camera3D.new()
	_camera = camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	camera.position = Vector3(-0.7, 1.53, 5.2)
	world.add_child(camera)
	camera.transform = Transform3D(Basis.IDENTITY, camera.position).looking_at(Vector3(0, 1.10, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -30, 0)
	light.light_energy = 1.16
	light.light_color = Color("#fff1d9")
	world.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.55
	fill.light_color = Color("#c4dcff")
	world.add_child(fill)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6ee")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	_figure = HeroGearRig.build(classe, equipment, false)
	world.add_child(_figure)
	_figure.combat_pose("idle", 0.0)
	_figure.rotation.y = -0.10
	resized.connect(_fit_camera)
	_fit_camera.call_deferred()

## Fit the complete visible silhouette, including a long weapon or shield,
## rather than clipping it when the mobile paperdoll becomes narrow.
func _fit_camera() -> void:
	if not is_instance_valid(_figure) or not is_instance_valid(_camera) or size.y <= 0.0:
		return
	var aspect := maxf(0.1, size.x / size.y)
	var inv := _camera.global_transform.affine_inverse()
	var bounds_2d := Rect2()
	var first := true
	for child in _figure.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var bounds := mesh.get_aabb()
		for i in range(8):
			var point := inv * (mesh.global_transform * bounds.get_endpoint(i))
			var xy := Vector2(point.x,point.y)
			bounds_2d = Rect2(xy,Vector2.ZERO) if first else bounds_2d.expand(xy)
			first = false
	# Extra space for the tiny idle sway and the soft skinning bounds.
	if first:
		return
	var center := bounds_2d.get_center()
	_camera.translate_object_local(Vector3(center.x,center.y,0))
	_camera.size = maxf(2.45,maxf((bounds_2d.size.x+0.21)/aspect,bounds_2d.size.y+0.18))
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Low-rate idle preview: request a render only while visible, never full-rate 3D.
func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_figure) or not is_instance_valid(_viewport):
		return
	_idle_time += delta
	if _idle_time < _next_frame:
		return
	_next_frame = _idle_time + (0.17 if GfxQuality.low() else 0.083)
	_figure.combat_pose("idle",fposmod(_idle_time/3.2,1.0))
	_figure.rotation.y = -0.10+sin(_idle_time*0.65)*0.09
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
