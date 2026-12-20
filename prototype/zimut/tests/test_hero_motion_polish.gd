extends SceneTree
## Verify real two-bone skinning, action-specific poses and a live modular projectile origin.
var failures := 0
func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ")+message)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var eq := {"arme":{"type":"Arc"}}
	var h := HeroGearRig.build("Chasseur",eq,false)
	root.add_child(h)
	check(h.sleeve_skeletons.size()==2 and h.trouser_skeletons.size()==2,"four articulated cloth skins")
	for i in range(2):
		var sleeve := h.arms[i].get_node("ContinuousSleeve") as MeshInstance3D
		var pants := h.legs[i].get_node("ContinuousTrousers") as MeshInstance3D
		for m in [sleeve,pants]:
			var arrays: Array = m.mesh.surface_get_arrays(0)
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var blended := false
			for w in weights:
				if w>0.01 and w<0.99: blended=true
			check(blended and m.skin!=null and m.get_node(m.skeleton) is Skeleton3D,"bound mesh with blended weights")
	h.combat_pose("idle",0.0)
	var idle := h.fores[1].quaternion
	h.combat_pose("attack",0.24)
	check(h.fores[1].quaternion.dot(idle)<0.99,"bow draw differs from idle")
	check(is_equal_approx(absf(h.sleeve_skeletons[1].get_bone_pose_rotation(1).dot(h.fores[1].quaternion)),1.0),"elbow skin follows animation")
	h.combat_pose("run",0.25)
	check(is_equal_approx(absf(h.trouser_skeletons[0].get_bone_pose_rotation(1).dot(h.shins[0].quaternion)),1.0),"knee skin follows animation")
	HeroGearRig.apply(h,{"arme":{"name":"Double épée"}})
	h.combat_pose("attack",0.49)
	check(h.weapon_kind=="dual" and h.find_children("Lame","MeshInstance3D",true,false).size()==2,"dual blades stay attached")
	var gm := root.get_node("GameManager")
	gm.active_save = {"zimut2_roster":true,"team":[{"classe":"Chasseur","equipment":eq}]}
	var view := Hero3D.new()
	root.add_child(view)
	check(view.setup("Chasseur",0,true),"tactical setup")
	await process_frame
	view.show_pose("attack",0.49,false,1)
	var tip := view.tip_px()
	check(tip.x>=0 and tip.y>=0 and tip.x<view.vp.size.x and tip.y<view.vp.size.y,"projectile starts at visible hand")
	h.queue_free()
	view.queue_free()
	await process_frame
	print("Failures: ",failures)
	quit(1 if failures else 0)
