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
	# Les saluts et esquives ne modifient ni la case ni la phase de tir.
	for hero_class: String in ["Tank","Chasseur","Assassin","Heal","Mage","Sylvain"]:
		var hero: Adv3DHeroRig = Adv3DHeroModel.make_hero(hero_class, true, false)
		root.add_child(hero)
		for action: String in ["victory","dodge"]:
			hero.combat_pose(action, 0.0)
			var start_chest := hero.chest.global_transform
			var start_hand := hero.fores[0].global_transform
			hero.combat_pose(action, 0.32 if action == "dodge" else 0.52)
			var delta_x := absf(hero.chest.global_position.x - start_chest.origin.x)
			if action == "dodge":
				check(delta_x > 0.08, hero_class + " sort de la ligne")
			else:
				check(start_hand.origin.distance_to(hero.fores[0].global_position) > 0.07 or start_chest.basis.get_rotation_quaternion().angle_to(hero.chest.global_basis.get_rotation_quaternion()) > 0.05, hero_class + " salue")
			hero.combat_pose(action, 1.0)
			check(start_chest.is_equal_approx(hero.chest.global_transform) and start_hand.is_equal_approx(hero.fores[0].global_transform), hero_class + " reprend sa garde après " + action)
		hero.free()
	var h2: Adv3DHeroRig = Adv3DHeroModel.make_hero("Chasseur")
	root.add_child(h2)
	h2.weapon_kind = "bow"
	h2.combat_pose("idle",0.1)
	var guard_a: Vector3 = h2.chest.rotation
	h2.combat_pose("idle",0.35)
	var guard_b: Vector3 = h2.chest.rotation
	check((guard_a-guard_b).length() > 0.02,"combat guard breathes and sways")
	h2.combat_pose("attack",0.24)
	var wind_y: float = h2.torso.rotation.y
	h2.combat_pose("attack",0.6)
	check(h2.torso.rotation.y > wind_y + 0.15,"melee attack twists the spine")
	h2.combat_pose("attack",0.24)
	var wind_x: float = h2.hips.position.x
	h2.combat_pose("attack",0.6)
	check(h2.hips.position.x < wind_x - 0.04,"attack shifts the weight")
	h2.combat_pose("dodge",0.5)
	check(h2.torso.rotation.x < -0.1 and h2.hips.position.x < 0.0,"dodge leans away from the impact")
	h2.combat_pose("hit",0.25)
	check(absf(h2.torso.rotation.y) > 0.02,"hit recoil twists the torso")
	h2.animate(0.0,0.0,0.0)
	var rest_torso: float = h2.torso.rotation.x
	for i in range(12): h2.animate(1.0/60.0,5.0,0.0)
	check(h2.torso.rotation.x > rest_torso + 0.02,"departure leans forward")
	for i in range(40): h2.animate(1.0/60.0,5.0,0.0)
	var run_torso: float = h2.torso.rotation.x
	for i in range(6): h2.animate(1.0/60.0,0.0,0.0)
	check(h2.torso.rotation.x < run_torso - 0.02,"braking leans backward")
	for i in range(45): h2.animate(1.0/60.0,4.5,3.5)
	check(absf(h2.hips.rotation.z) > 0.22,"sharp turn banks the body")
	var p0: float = h2._phase
	for i in range(30): h2.animate(1.0/60.0,4.5,3.5)
	var cadence_turn: float = wrapf(h2._phase - p0,0.0,TAU)
	var h3: Adv3DHeroRig = Adv3DHeroModel.make_hero("Chasseur")
	root.add_child(h3)
	for i in range(45): h3.animate(1.0/60.0,4.5,0.0)
	var p1: float = h3._phase
	for i in range(30): h3.animate(1.0/60.0,4.5,0.0)
	var cadence_straight: float = wrapf(h3._phase - p1,0.0,TAU)
	check(cadence_turn > cadence_straight,"turns quicken the cadence")
	# Mesurer le mouvement cumulé des trois articulations, pas seulement la rotation locale.
	for speed: float in [2.0, 4.9]:
		for frame in range(100):
			h3.animate(1.0 / 60.0, speed, 0.0)
		var amplitude := Vector3.ZERO
		var head_yaw := 0.0
		for frame in range(90):
			h3.animate(1.0 / 60.0, speed, 0.0)
			var body := h3.hips.basis * h3.torso.basis * h3.chest.basis
			var gaze := body * h3.head.basis
			var e := body.get_euler()
			amplitude = amplitude.max(Vector3(e.x - (0.015 if speed < 3.4 else 0.185), e.y, e.z).abs())
			head_yaw = maxf(head_yaw, absf(gaze.get_euler().y))
		check(amplitude.y > (0.14 if speed < 3.4 else 0.20) and amplitude.z > 0.03 and amplitude.x > 0.02, "appuis et buste à %.1f m/s %s" % [speed, amplitude])
		check(head_yaw < 0.07, "regard stabilisé")
	for role: String in ["walk", "run"]:
		h3.combat_pose(role, 0.0)
		var start := h3.chest.transform
		h3.combat_pose(role, 0.25)
		check(h3.hips.rotation.y * h3.chest.rotation.y < 0.0, role + " épaules opposées au bassin")
		h3.combat_pose(role, 1.0)
		check(start.is_equal_approx(h3.chest.transform), role + " boucle continue")
	h2.queue_free()
	h3.queue_free()
	var recoil_by_class := {}
	var gestures: Array[Transform3D] = []
	for cls: String in ["Tank", "Chasseur", "Assassin", "Heal", "Mage", "Sylvain"]:
		var fighter: Adv3DHeroRig = Adv3DHeroModel.make_hero(cls, true, false)
		root.add_child(fighter)
		fighter.combat_pose("hit", 0.0)
		var guard := fighter.chest.transform
		var stance := fighter.hips.transform
		fighter.combat_pose("hit", 0.14, SpellFx.hit_strength(0.1, false, true))
		var tick := guard.basis.get_rotation_quaternion().angle_to(fighter.chest.quaternion)
		fighter.combat_pose("hit", 0.14, SpellFx.hit_strength(0.1, false, false))
		var normal := guard.basis.get_rotation_quaternion().angle_to(fighter.chest.quaternion)
		fighter.combat_pose("hit", 0.14, SpellFx.hit_strength(0.1, true, false))
		var peak := guard.basis.get_rotation_quaternion().angle_to(fighter.chest.quaternion)
		recoil_by_class[cls] = peak
		check(tick < normal and normal < peak and peak < 0.55, cls + " intensité du recul")
		fighter.combat_pose("hit", 1.0)
		check(guard.is_equal_approx(fighter.chest.transform) and stance.is_equal_approx(fighter.hips.transform), cls + " retour en garde")
		fighter.combat_pose("cast", 0.52)
		var pose := Transform3D(fighter.chest.global_basis, fighter.fores[0].global_position)
		for other in gestures:
			check(pose.origin.distance_to(other.origin) > 0.025 or pose.basis.get_rotation_quaternion().angle_to(other.basis.get_rotation_quaternion()) > 0.025, cls + " geste de sort distinct")
		gestures.append(pose)
		fighter.free()
	check(recoil_by_class.Tank < recoil_by_class.Mage, "le Tank amortit davantage")
	var class_rigs := {}
	for cls: String in ["Tank","Assassin","Heal"]:
		var rg: Adv3DHeroRig = Adv3DHeroModel.make_hero(cls, true)
		root.add_child(rg)
		rg.combat_pose("idle",0.5)
		class_rigs[cls] = rg
	check(class_rigs["Tank"].chest.rotation.x != class_rigs["Heal"].chest.rotation.x,"guards differ per class")
	var feet_tank: float = (class_rigs["Tank"].shins[0].global_position - class_rigs["Tank"].shins[1].global_position).length()
	var feet_heal: float = (class_rigs["Heal"].shins[0].global_position - class_rigs["Heal"].shins[1].global_position).length()
	check(feet_tank > feet_heal,"Tank stance wider than Heal")
	for cls: String in class_rigs.keys():
		var rg2: Adv3DHeroRig = class_rigs[cls]
		for shin in rg2.shins:
			check(shin.global_basis.y.dot(Vector3.UP) > 0.999,cls+" flat sole in guard")
		rg2.queue_free()
	await process_frame
	print("Failures: ",failures)
	quit(1 if failures else 0)
