extends SceneTree
## V161 : prototype « Sylvain en 3D en direct » en combat (réglage hors défaut). Le rendu lui-même ne se teste pas en headless
## (pas de GPU) : on vérifie ici la logique (modèle, os, bâton, réglage, repli sur les sprites cuits).
## Lancement : godot --headless --path . -s tests/test_hero3d_direct.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()
func _view(classe: String) -> Node2D:
	var v: Node2D = load("res://scripts/EntityView.gd").new()
	root.add_child(v)
	v.setup({"uid": 5, "classe": classe, "team": "player", "entity_type": "Player", "current_pv": 10, "max_pv": 10, "x": 2, "y": 3})
	return v
func _view_ent(e: Dictionary) -> Node2D:
	var v: Node2D = load("res://scripts/EntityView.gd").new()
	root.add_child(v)
	v.setup(e)
	return v
func _boot() -> void:
	await process_frame
	var gs: Node = root.get_node("GameSettings")
	check(not bool(gs.get("hero_3d_direct")), "réglage « 3D en direct » désactivé par défaut")
	check(Hero3D.supported("Sylvain") and not Hero3D.supported("Artificier2"), "Sylvain a un modèle 3D direct, pas une classe inconnue")
	check(FileAccess.file_exists("res://assets/heroes3d/sylvain.glb"), "modèle sylvain.glb présent")
	check(FileAccess.get_file_as_bytes("res://assets/heroes3d/sylvain.glb").size() < 1_500_000, "modèle léger (< 1,5 Mo)")
	# réglage par défaut : sprites cuits, pas de 3D
	var v0: Node2D = _view("Sylvain")
	await process_frame
	check(v0._sq_ok and v0._h3d == null, "réglage éteint : sprites cuits, aucun rendu 3D")
	v0.queue_free()
	# réglage allumé : le héros 3D est créé (V380 : Sylvain est un modèle « à clips », cuit par tools/anim_heros_blender.gd)
	gs.set("hero_3d_direct", true)
	check(Hero3D.is_clip_model("Sylvain") and Hero3D.is_clip_model("Assassin") and Hero3D.is_clip_model("Mage") and Hero3D.is_clip_model("Géomancien"), "Sylvain et Assassin : modèles à clips (V380)")
	check(Hero3D.model_key({"classe": "Assassin", "team": "player"}) == "Assassin", "classe Assassin -> modèle Assassin")
	var v: Node2D = _view("Sylvain")
	for _i in range(50):
		if v._h3d != null:
			break
		await create_timer(0.1).timeout
	# sans GPU (CI headless) le cadrage ne se termine pas, donc _h3d reste nul : on vérifie alors que le rendu 3D est créé
	var made_sy: bool = v._h3d != null
	for c: Node in v.get_children():
		if c is Hero3D and (c as Hero3D)._ap != null:
			made_sy = true
	check(made_sy, "réglage allumé : héros 3D créé")
	if v._h3d != null:
		check(v._h3d.texture() != null, "texture disponible une fois cadré")
	# le héros 3D ne touche pas aux autres classes
	var v2: Node2D = _view("Paladin")
	await process_frame
	check(v2._h3d == null, "Classe sans modèle : pas de rendu 3D (aucun modèle)")
	gs.set("hero_3d_direct", false)
	# V163 : modèles à animations intégrées (Tharok = boss de la Forêt, Ingénieur = classe interne « Artificier »)
	check(Hero3D.model_key({"classe": "Gobelin Roi", "boss": true, "team": "enemy"}) == "Tharok", "boss de la Forêt -> modèle Tharok")
	check(Hero3D.model_key({"classe": "Tharok le Végétal", "boss": true, "team": "enemy"}) == "Tharok", "général Tharok -> modèle Tharok")
	check(Hero3D.model_key({"classe": "Gobelin Roi", "boss": false, "team": "enemy"}) == "", "un Gobelin Roi non-boss n'a pas de modèle 3D")
	check(Hero3D.model_key({"classe": "Artificier", "team": "player"}) == "Ingénieur", "classe Artificier -> modèle Ingénieur")
	check(Hero3D.model_key({"classe": "Artificier", "team": "enemy"}) == "", "un ennemi ne prend pas le modèle d'un héros")
	check(Hero3D.model_key({"classe": "Dragonnet", "boss": true, "title": "Kharaz le Flamboyant", "team": "enemy"}) == "Kharaz" and Hero3D.model_key({"classe": "Dragonnet", "boss": true, "team": "enemy"}) == "", "boss du Brasier reconnu par son titre, pas par son type de base")
	check(Hero3D.model_key({"classe": "Chasseur", "team": "player"}) == "Chasseur" and Hero3D.model_key({"classe": "Invocateur", "team": "player"}) == "Invocateur", "Chasseur et Invocateur ont leur modèle")
	check(Hero3D.model_key({"classe": "Tank", "team": "player"}) == "Tank", "classe Tank -> modèle Tank")
	check(Hero3D.model_key({"classe": "Vorkann le Givre", "team": "enemy", "boss": true}) == "Vorkann", "boss Vorkann le Givre -> modèle Vorkann (V378)")
	for k: String in ["Tharok", "Ingénieur", "Chasseur", "Invocateur", "Tank", "Vorkann", "Sylvain", "Assassin", "Mage", "Géomancien", "Druide", "Heal", "Kharaz"]:
		var packed: PackedScene = load(String(Hero3D.MODELS[k]["path"])) as PackedScene
		var inst: Node = packed.instantiate()
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		check(not aps.is_empty(), k + " : animations dans le .glb")
		var clips: Dictionary = Hero3D.MODELS[k]["clips"]
		var clips_ok: bool = not aps.is_empty()
		for an: String in ["idle", "walk", "attack", "cast", "hit"]:
			if not clips.has(an):
				clips_ok = false
				print("   action sans clip : ", k, " ", an)
				continue
			var c: Dictionary = clips[an]
			if not aps.is_empty():
				var ap: AnimationPlayer = aps[0] as AnimationPlayer
				if not ap.has_animation(String(c["clip"])):
					clips_ok = false
					print("   clip introuvable : ", c["clip"])
				elif float(c["t1"]) > ap.get_animation(String(c["clip"])).length + 0.001 or float(c["t0"]) > float(c["t1"]):
					clips_ok = false
					print("   plage de clip invalide : ", k, " ", an)
		check(clips_ok, k + " : chaque action pointe sur un clip existant et une plage valide")
		inst.free()
	# V378 : bouclier de Vorkann rigide (boîte x < -0,75 en pose de repos liée à 100 % à Bone_019) — il se pliait à chaque pas
	var vk: Node = (load("res://assets/heroes3d/vorkann.glb") as PackedScene).instantiate()
	var vmi: MeshInstance3D = vk.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var vsk: Skeleton3D = vk.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var var_: Array = vmi.mesh.surface_get_arrays(0)
	var vv: PackedVector3Array = var_[Mesh.ARRAY_VERTEX]
	var vb: PackedInt32Array = var_[Mesh.ARRAY_BONES]
	var vw: PackedFloat32Array = var_[Mesh.ARRAY_WEIGHTS]
	var vper: int = vb.size() / vv.size()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q: Vector3 in vv:
		lo = lo.min(q)
		hi = hi.max(q)
	var cut: float = lo.x + (hi.x - lo.x) * 0.13     # ≈ -0,75 sur un modèle de 2,03 de large (repère de l'import)
	var in_box: int = 0
	var rigid_ok: int = 0
	for vtx: int in range(vv.size()):
		if vv[vtx].x >= cut:
			continue
		in_box += 1
		var bi: int = vmi.skin.get_bind_bone(vb[vtx * vper])
		var bn: String = vsk.get_bone_name(bi) if bi >= 0 else String(vmi.skin.get_bind_name(vb[vtx * vper]))
		if bn == "Bone_019" and vw[vtx * vper] > 0.999:
			rigid_ok += 1
	check(in_box > 1000 and rigid_ok == in_box, "Vorkann : bouclier rigide (%d / %d sommets à 100 %% sur Bone_019)" % [rigid_ok, in_box])
	vk.free()
	gs.set("hero_3d_direct", true)
	var v3: Node2D = _view_ent({"uid": 9, "classe": "Gobelin Roi", "team": "enemy", "entity_type": "Enemy", "boss": true, "current_pv": 10, "max_pv": 10, "x": 3, "y": 3})
	await process_frame
	await process_frame
	# sans GPU (headless) le cadrage ne se termine pas : on vérifie seulement que le héros 3D est créé et son modèle chargé
	var made: bool = false
	for c: Node in v3.get_children():
		if c is Hero3D and (c as Hero3D)._ap != null:
			made = true
	check(made, "Tharok : rendu 3D créé pour le boss (réglage allumé), animations chargées")
	gs.set("hero_3d_direct", false)
	# HeroAnim est livré avec le jeu (scripts/), pas avec les outils
	check(FileAccess.file_exists("res://scripts/HeroAnim.gd"), "HeroAnim dans scripts/ (exporté avec le jeu)")
	# V164 : garde-fou du cadrage (sur téléphone, les héros étaient zoomés ×2 : taille de caméra ~1,3 au lieu de ~3)
	check(not Hero3D.size_plausible(1.3), "cadrage : une caméra à 1,3 (zoom ×2) est rejetée")
	check(not Hero3D.size_plausible(8.0), "cadrage : une caméra à 8 (modèle minuscule) est rejetée")
	for sz: float in [2.72, 3.15, 3.17, 3.62, 3.74, 4.42]:
		check(Hero3D.size_plausible(sz), "cadrage : %.2f (taille mesurée des 6 modèles) est acceptée" % sz)
	check(Hero3D.size_plausible(Hero3D.expected_cam_size()), "cadrage : la taille de repli est elle-même plausible")
	# V357 : cadrage de référence et recalage des couleurs
	for k: String in ["Sylvain", "Tharok", "Ingénieur", "Chasseur", "Invocateur", "Tank", "Vorkann"]:
		var prof: Dictionary = Hero3D.MODELS[k]
		var rc: Vector2 = prof.get("ref_cam", Vector2.ZERO)
		check(rc.x > 0.0 and rc.y > 0.0 and Hero3D.size_plausible(rc.x) and float(prof.get("ref_lum", 0.0)) > 0.0,
			"%s : cadrage et luminosité de référence présents et plausibles" % k)
	var g1: float = Hero3D.gamma_for(1.0, 0.57, 0.80)       # image trop claire : gamma > 1 (assombrit)
	var g2: float = Hero3D.gamma_for(1.0, 0.30, 0.15)       # image trop sombre : gamma < 1
	check(g1 > 1.0 and g2 < 1.0, "recalage : trop clair → gamma > 1, trop sombre → gamma < 1 (%.2f / %.2f)" % [g1, g2])
	check(absf(pow(0.80, g1) - 0.57) < 0.01, "recalage : 0,80^gamma retombe sur la cible 0,57 (%.3f)" % pow(0.80, g1))
	check(Hero3D.gamma_for(1.0, 0.5, 0.9999) <= 3.0 and Hero3D.gamma_for(1.0, 0.5, 0.0001) >= 0.5, "recalage : gamma borné")
	var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	for yy: int in range(4):
		for xx: int in range(4):
			im.set_pixel(xx, yy, Color(1, 1, 1, 1.0))
	im.set_pixel(4, 0, Color(1, 1, 1, 0.5))
	var st: Dictionary = Hero3D.image_stats(im)
	check(int(st["n"]) == 17 and absf(float(st["lum"]) - 1.0) < 0.01 and absf(float(st["semi"]) - 1.0 / 17.0) < 0.01,
		"image_stats : 17 pixels visibles, luminosité 1, un pixel de bord")
	print("FIN : ", fails, " échec(s)")
	quit(1 if fails > 0 else 0)
