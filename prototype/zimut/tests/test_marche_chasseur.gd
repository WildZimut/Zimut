extends SceneTree
## Marche des héros (bug 2 — buste trop rigide) : le clip Walk du Chasseur doit animer le bassin
## (rebond), le buste (torsion + inclinaison), la tête (compensation) et les coudes, boucler sans
## à-coup, et laisser les clips de combat intacts.
##   godot --headless --path . -s tests/test_marche_chasseur.gd
var fails := 0


func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


## Écart max (° ou cm) d'une piste par rapport à sa première clé.
func spread(anim: Animation, i: int, sk: Skeleton3D) -> float:
	var is_pos: bool = anim.track_get_type(i) == Animation.TYPE_POSITION_3D
	var q0: Variant = anim.rotation_track_interpolate(i, 0.0) if not is_pos else anim.position_track_interpolate(i, 0.0)
	var mx := 0.0
	for k: int in range(anim.track_get_key_count(i)):
		var t: float = float(k) * anim.length / float(anim.track_get_key_count(i) - 1)
		if is_pos:
			var v: Vector3 = anim.position_track_interpolate(i, t)
			mx = maxf(mx, absf(v.y - (q0 as Vector3).y) * 100.0)
		else:
			var q: Quaternion = anim.rotation_track_interpolate(i, t)
			mx = maxf(mx, rad_to_deg(q.angle_to(q0 as Quaternion)))
	return mx


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file("res://assets/heroes3d/chasseur.glb", st)
	var scene: Node = doc.generate_scene(st)
	root.add_child(scene)
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip: String in ["Idle", "Walk", "Attack", "Cast", "Hit", "Dead"]:
		ck(ap.has_animation(clip), "clip " + clip + " présent")
	var walk: Animation = ap.get_animation("Walk")
	# (la boucle linéaire est forcée à l'exécution par AdvIsoActor._load_hero — le glb n'a pas à la porter)
	ck(is_equal_approx(walk.length, 0.8), "Walk : 0,8 s")
	var amp: Dictionary = {}
	for i: int in range(walk.get_track_count()):
		var path := String(walk.track_get_path(i))
		amp[path.get_slice(":", path.get_slice_count(":") - 1) + ("#pos" if walk.track_get_type(i) == Animation.TYPE_POSITION_3D else "")] = spread(walk, i, sk)
	# bassin : rebond vertical (deux par cycle) et léger roulis
	ck(float(amp.get("Armature#pos", 0.0)) >= 5.0, "Walk : rebond du bassin (%.1f cm)" % float(amp.get("Armature#pos", 0.0)))
	ck(float(amp.get("Armature", 0.0)) >= 2.0, "Walk : roulis du bassin (%.1f°)" % float(amp.get("Armature", 0.0)))
	# buste : torsion (opposée aux jambes) + inclinaison, tête qui compense
	ck(float(amp.get("thorax", 0.0)) >= 6.0, "Walk : torsion du buste (%.1f°)" % float(amp.get("thorax", 0.0)))
	ck(float(amp.get("tete", 0.0)) >= 3.0, "Walk : la tête compense (%.1f°)" % float(amp.get("tete", 0.0)))
	# coudes qui plient, bras de l'arc plus sobre
	ck(float(amp.get("avantbras_r", 0.0)) >= 8.0, "Walk : coude droit qui plie (%.1f°)" % float(amp.get("avantbras_r", 0.0)))
	ck(float(amp.get("avantbras_l", 0.0)) >= 4.0 and float(amp.get("avantbras_l", 0.0)) < float(amp.get("avantbras_r", 0.0)),
		"Walk : coude gauche (arc) plus sobre (%.1f°)" % float(amp.get("avantbras_l", 0.0)))
	ck(float(amp.get("bras_l", 0.0)) < float(amp.get("bras_r", 0.0)), "Walk : bras de l'arc plus sobre")
	# boucle sans à-coup : la dernière clé des pistes de rotation revient à la première
	var seam := true
	for i: int in range(walk.get_track_count()):
		if walk.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var kc: int = walk.track_get_key_count(i)
		var d: float = rad_to_deg(walk.rotation_track_interpolate(i, 0.0).angle_to(walk.rotation_track_interpolate(i, walk.length - 0.001)))
		seam = seam and d < 1.0
	ck(seam, "Walk : boucle sans à-coup")
	# jambes inchangées (30° / 38°) — la correction ne touche que le haut du corps
	ck(absf(float(amp.get("cuisse_l", 0.0)) - 30.0) < 0.5 and absf(float(amp.get("tibia_l", 0.0)) - 38.0) < 0.5,
		"Walk : amplitude des jambes conservée")
	# les clips de combat gardent leurs poses (mêmes pistes qu'avant, hors Walk)
	var attack: Animation = ap.get_animation("Attack")
	ck(attack.get_track_count() >= 8, "Attack : pistes intactes (%d)" % attack.get_track_count())
	print("RÉSULTAT : %s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
