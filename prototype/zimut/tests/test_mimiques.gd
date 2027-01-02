extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func _init() -> void:
	for cls: String in HeroGlb.FILES:
		var hero := HeroGearRig.build(cls,{},false)
		var other := HeroGearRig.build(cls,{},false)
		var mat := hero._face.material_override as ShaderMaterial
		check(mat != other._face.material_override and hero._face.mesh == other._face.mesh,cls+" instance")
		hero.combat_pose("victory",0.48)
		check(mat.get_shader_parameter("expression").x > 0.8,cls+" victoire")
		hero.combat_pose("hit",0.23)
		check(hero._emotion.x < -0.5,cls+" douleur")
		hero.combat_pose("idle",0.4,1.0,"",0.06)
		check(hero._emotion.y > 0.4 and other._emotion.is_zero_approx(),cls+" fatigue")
		hero.combat_pose("idle",0.4)
		var angle := hero.head.rotation
		hero.combat_pose("idle",0.4)
		check(hero.head.rotation.is_equal_approx(angle),cls+" pas de dérive")
		hero.combat_pose("attack",0.36)
		check(hero._emotion.y < -0.6,cls+" concentration")
		hero.animate(0.01,2.0,0.0)
		check(hero._emotion.is_zero_approx(),cls+" retour")
		hero.free()
		other.free()
	print("Mimiques des six héros · erreurs ",failures)
	quit(int(failures > 0))
