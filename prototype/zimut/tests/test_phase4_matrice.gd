extends SceneTree
## Matrice phase 4 : 6 classes × exigences (budget 45k tris, pas de T-pose, pieds au sol,
## cadre de l'aperçu, coût CPU de l'animation). Zéro échec attendu.
##   godot --headless -s tests/test_phase4_matrice.gd --path .

const CLASSES := ["Tank", "Chasseur", "Assassin", "Heal", "Mage", "Sylvain"]
const DT := 1.0 / 60.0
var fails := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("ÉCHEC ", message)
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

## Les coins de l'AABB au repos ne suivent pas la flexion de la cheville.
## Recalcul indépendant à partir des poids réels des sommets de chaque botte.
func lowest_sole(rig: Adv3DHeroRig) -> float:
	var lowest := INF
	for shin in rig.shins:
		var shoe := shin.get_node("Shin") as MeshInstance3D
		var sk := shoe.get_node(shoe.skeleton) as Skeleton3D
		var a := shoe.mesh.surface_get_arrays(0)
		var transforms: Array[Transform3D] = []
		for b in range(sk.get_bone_count()):
			transforms.append(sk.global_transform*sk.get_bone_global_pose(b)*sk.get_bone_global_rest(b).affine_inverse())
		for i in range(a[Mesh.ARRAY_VERTEX].size()):
			var p := Vector3.ZERO
			for j in range(4):
				var weight: float = a[Mesh.ARRAY_WEIGHTS][4*i+j]
				if weight>0:
					p += weight*(transforms[a[Mesh.ARRAY_BONES][4*i+j]]*a[Mesh.ARRAY_VERTEX][i])
			lowest = minf(lowest,p.y)
	return lowest

func _run() -> void:
	var perf_lines: Array = []
	for cls: String in CLASSES:
		var rig: Adv3DHeroRig = Adv3DHeroModel.make_hero(cls, true)
		root.add_child(rig)
		var parts := HeroGlb.parts(cls)
		var tri := 0
		for key: String in parts:
			if key in ["Arc", "Corde", "Carquois", "Marteau", "Bouclier"]:
				continue
			var arrays: Array = (parts[key] as Mesh).surface_get_arrays(0)
			tri += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(tri <= 45000, cls + " budget triangles: " + str(tri))
		perf_lines.append(cls + " tris=" + str(tri))

		# Pas de T-pose : le bras pointe vers le bas à la mise en route.
		rig.animate(0.0, 0.0, 0.0)
		for i in range(2):
			var down: Vector3 = (rig.fores[i].global_position - rig.arms[i].global_position).normalized()
			check(down.y < -0.5, cls + " pas de T-pose (bras " + str(i) + ")")

		# Pieds au sol en idle, marche et course : ni enterrés ni flottants.
		for mode: Array in [["idle", 0.0], ["marche", 1.4], ["course", 5.0]]:
			for f in range(90):
				rig.animate(DT, float(mode[1]), 0.0)
				if f % 6 != 0:
					continue
				var lowest := lowest_sole(rig)
				check(lowest > -0.005, cls + " " + String(mode[0]) + " pied enterré: " + str(snappedf(lowest, 0.001)))
				check(lowest < 0.055, cls + " " + String(mode[0]) + " pieds flottants: " + str(snappedf(lowest, 0.001)))

		# Poses de combat : aucun crash, et retour propre à la garde.
		for role: String in ["idle", "attack", "volley", "ranged", "cast", "hit", "dodge", "dead", "walk", "run"]:
			for ph: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
				rig.combat_pose(role, ph)
				if role!="dead":
					var contact := lowest_sole(rig)
					check(contact > -0.005 and contact < 0.045,cls+" appui "+role+" "+str(contact))
		rig.combat_pose("idle", 0.0)
		for i in range(2):
			var down2: Vector3 = (rig.fores[i].global_position - rig.arms[i].global_position).normalized()
			check(down2.y < -0.3, cls + " retour à la garde après les poses")

		# Coût CPU de l'animation (2000 pas = ~33 s de jeu).
		var t0 := Time.get_ticks_usec()
		for f in range(2000):
			rig.animate(DT, 3.0, 0.4)
		var ms: float = float(Time.get_ticks_usec() - t0) / 2000.0 / 1000.0
		check(ms < 1.0, cls + " coût animate(): " + str(snappedf(ms, 0.001)) + " ms")
		perf_lines.append(cls + " animate=" + str(snappedf(ms, 0.003)) + " ms/pas")
		rig.queue_free()

		# Cadre de l'aperçu équipement pour les six classes.
		var eq := {"arme": {"name": "Arc de chasse" if cls == "Chasseur" else "Marteau"}, "casque": {"name": "Chaperon en cuir"}, "armure": {"name": "Brigandine"}, "bottes": {"name": "bottes"}, "gants": {"name": "gants"}, "cape": {"name": "cape"}, "bouclier": {"name": "bouclier"}}
		var view := HeroEquipmentPreview.new()
		root.add_child(view)
		view.size = Vector2(192, 308)
		view.setup(cls, eq)
		await process_frame
		var fig := view._figure
		var visible := true
		for f2 in range(60):
			view._process(0.18)
			var inv := view._camera.global_transform.affine_inverse()
			for child in fig.find_children("*", "MeshInstance3D", true, false):
				var mesh := child as MeshInstance3D
				if not mesh.is_visible_in_tree():
					continue
				for corner in range(8):
					var pt := inv * (mesh.global_transform * mesh.get_aabb().get_endpoint(corner))
					if absf(pt.x) > view._camera.size * view.size.x / view.size.y / 2 or absf(pt.y) > view._camera.size / 2:
						visible = false
		check(visible, cls + " cadre aperçu équipement")
		view.queue_free()
		await process_frame

	for line: String in perf_lines:
		print(line)
	print("ÉCHECS : ", fails)
	quit(1 if fails else 0)
