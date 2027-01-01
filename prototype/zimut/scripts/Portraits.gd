class_name Portraits
extends RefCounted
## Portraits.gd — Cache de textures pour l'interface (timeline, panneau du personnage actif).

## Rendus des GLB en tenue de base. Une seule texture par classe, même en équipe.
const HERO_ART := {
	"Assassin": preload("res://assets/ui/heroes/Assassin.png"),
	"Chasseur": preload("res://assets/ui/heroes/Chasseur.png"),
	"Heal": preload("res://assets/ui/heroes/Heal.png"),
	"Mage": preload("res://assets/ui/heroes/Mage.png"),
	"Sylvain": preload("res://assets/ui/heroes/Sylvain.png"),
	"Tank": preload("res://assets/ui/heroes/Tank.png"),
}
const HERO_HEADS := {
	"Assassin": Rect2(98, 63, 272, 272),
	"Chasseur": Rect2(127, 57, 290, 290),
	"Heal": Rect2(83, 70, 285, 285),
	"Mage": Rect2(100, 66, 280, 280),
	"Sylvain": Rect2(76, 53, 297, 297),
	"Tank": Rect2(98, 82, 282, 282),
}

static var _cache: Dictionary = {}


## Une capture par apparence. Un seul rendu ponctuel à la fois sur mobile.
const SNAPSHOT := Vector2i(240, 384)
const MAX_LOOKS := 12
static var _dressed: Dictionary = {}
static var _pending: Array[Dictionary] = []


static func appearance_key(classe: String, eq: Dictionary) -> String:
	var look := EquipmentLook.describe(eq)
	var weapon: Dictionary = eq.get("arme", {})
	look.two_handed = ItemRules.is_two_handed(weapon)
	look.spear = String(weapon.get("name", "")).to_lower().contains("lance")
	if look.shield:
		look.shield_material = EquipmentLook.material_kind(eq.bouclier)
	for jewel in ["bague", "collier", "boucle_oreille"]:
		look[jewel] = not (eq.get(jewel, {}) as Dictionary).is_empty()
	return classe + str(look)


## Deux textures mises à jour ensemble : silhouette pour les grandes fiches,
## carré dédié au visage pour le HUD, la timeline et les miniatures.
const FACE_SIZE := Vector2i(160, 160)


static func _portrait(classe: String, eq: Dictionary, face_only: bool = false) -> Texture2D:
	var base: Texture2D = HERO_ART[classe]
	if eq.is_empty() or DisplayServer.get_name() == "headless":
		return base
	var key := appearance_key(classe, eq)
	if _dressed.has(key):
		return _dressed[key].face if face_only else _dressed[key].texture
	var img := base.get_image()
	if img == null or img.is_empty() or (img.is_compressed() and img.decompress() != OK):
		return base
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	# Le secours utilise exactement le cadre validé du portrait d'origine,
	# pas les coordonnées du futur rendu 3D.
	var face_img := img.get_region(Rect2i(HERO_HEADS[classe]))
	face_img.resize(FACE_SIZE.x, FACE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var face_tex := ImageTexture.create_from_image(face_img)
	face_tex.set_meta("hero_face", Rect2(Vector2.ZERO, Vector2(FACE_SIZE)))
	var base_scale := Vector2(SNAPSHOT) / Vector2(img.get_size())
	img.resize(SNAPSHOT.x, SNAPSHOT.y, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta("hero_face", Rect2(HERO_HEADS[classe].position * base_scale, HERO_HEADS[classe].size * base_scale))
	var job := {"classe": classe, "eq": eq.duplicate(true), "texture": tex, "face": face_tex}
	if _dressed.size() >= MAX_LOOKS:
		_dressed.erase(_dressed.keys()[0])
	_dressed[key] = job
	_pending.append(job)
	if _pending.size() == 1:
		_render_next.call_deferred()
	return face_tex if face_only else tex


## Éclairage isolé identique à la fiche d'équipement : nécessaire dans own_world_3d.
static func _add_portrait_lighting(vp: SubViewport) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -30, 0)
	light.light_energy = 1.16
	light.light_color = Color("#fff1d9")
	vp.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.55
	fill.light_color = Color("#c4dcff")
	vp.add_child(fill)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6ee")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)


## Cadrer la silhouette et ses équipements dans le viewport sans la déformer.
static func _fit_camera(camera: Camera3D, figure: Node3D) -> void:
	var inv := camera.global_transform.affine_inverse()
	var bounds := Rect2()
	var first := true
	for child in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var to_camera := inv * mesh.global_transform
		var box := mesh.get_aabb()
		for i in range(8):
			var point := to_camera * box.get_endpoint(i)
			var xy := Vector2(point.x, point.y)
			bounds = Rect2(xy, Vector2.ZERO) if first else bounds.expand(xy)
			first = false
	if first:
		return
	var center := bounds.get_center()
	camera.translate_object_local(Vector3(center.x, center.y, 0))
	var aspect := float(SNAPSHOT.x) / float(SNAPSHOT.y)
	camera.size = maxf(2.45, maxf((bounds.size.x + 0.20) / aspect, bounds.size.y + 0.18))


## Le carré suit la vraie tête du rig, même si une arme ou une cape a élargi
## le cadre de la silhouette. Aucun recadrage basé sur une coordonnée fixe.
static func _snapshot_head(camera: Camera3D, head: Node3D) -> Rect2i:
	var center := camera.unproject_position(head.to_global(Vector3(0, 0.34, 0)))
	var top := camera.unproject_position(head.to_global(Vector3(0, 0.84, 0)))
	var side := clampi(roundi(center.distance_to(top) * 2.0), 1, mini(SNAPSHOT.x, SNAPSHOT.y))
	var x := clampi(roundi(center.x - side * 0.5), 0, SNAPSHOT.x - side)
	var y := clampi(roundi(center.y - side * 0.5), 0, SNAPSHOT.y - side)
	return Rect2i(x, y, side, side)


## Une silhouette non vide n'est pas suffisante (une arme seule peut apparaître).
## Valider aussi que le centre du visage possède suffisamment de pixels éclairés.
static func _usable_face(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	var lit := 0
	var samples := 0
	for y in range(floori(img.get_height() * 0.25), ceili(img.get_height() * 0.75), 3):
		for x in range(floori(img.get_width() * 0.25), ceili(img.get_width() * 0.75), 3):
			var pixel := img.get_pixel(x, y)
			samples += 1
			if pixel.a > 0.65 and pixel.get_luminance() > 0.18:
				lit += 1
	return samples > 0 and lit >= samples * 0.25


static func _render_next() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		_pending.clear()
		return
	var job := _pending[0]
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = SNAPSHOT
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var figure := HeroGearRig.build(job.classe, job.eq, false)
	vp.add_child(figure)
	figure.rotation.y = HeroEquipmentPreview.VIEW_YAW
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	camera.position = Vector3(-0.7, 1.53, 5.2)
	vp.add_child(camera)
	_add_portrait_lighting(vp)
	tree.root.add_child(vp)
	camera.look_at(Vector3(0, 1.10, 0))
	camera.current = true
	figure.combat_pose("idle", 0.0)
	_fit_camera(camera, figure)
	var region := _snapshot_head(camera, figure.head)
	# Laisser l'arbre et les transforms se stabiliser avant l'unique rendu.
	await tree.process_frame
	if is_instance_valid(vp):
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	if is_instance_valid(vp):
		var img := vp.get_texture().get_image()
		if img != null and img.get_size() == SNAPSHOT and img.get_used_rect().has_area():
			img.convert(Image.FORMAT_RGBA8)
			var face_img := img.get_region(region)
			if _usable_face(face_img):
				face_img.resize(FACE_SIZE.x, FACE_SIZE.y, Image.INTERPOLATE_LANCZOS)
				job.texture.update(img)
				job.texture.set_meta("hero_face", Rect2(region))
				job.face.update(face_img)
		vp.queue_free()
	_pending.pop_front()
	if not _pending.is_empty():
		_render_next.call_deferred()


static func hero(classe: String, face: bool = false, save: Variant = null) -> Texture2D:
	var entity := {"classe": classe, "team": "player", "entity_type": "Player"}
	if save is Dictionary:
		entity.equipment = HeroGearRig.equipment(save, classe)
	var tex := get_texture(entity, face)
	if not face or tex == null:
		return tex
	var portrait := AtlasTexture.new()
	portrait.atlas = tex
	portrait.region = head_region(tex)
	return portrait


static func get_texture(entity: Dictionary, face_only: bool = false) -> Texture2D:
	var folders: Array[String] = ["enemies", "players"]
	if entity.get("team", "") == "player":
		var classe: String = entity.get("classe", "")
		if entity.get("entity_type", "Player") == "Player" and HERO_ART.has(classe):
			var eq: Dictionary = entity.equipment if entity.has("equipment") else HeroGearRig.equipment(HeroGearRig.active_save(), classe)
			return _portrait(classe, eq, face_only)
		folders = ["players", "enemies"]
	if entity.get("entity_type", "") == "Summon":
		folders = ["summons", "enemies", "players"]
	if Bestiaire.is_proc(String(entity.get("proc", ""))):
		var ptex: Texture2D = Bestiaire.portrait(String(entity["proc"]))
		if ptex != null:
			return ptex
	if entity.get("team", "") == "enemy":
		var biome: String = EntityView._current_biome()
		var ntex: Texture2D = Nations.enemy_texture(entity, biome)
		if ntex != null:
			return ntex
	var names: Array[String] = EntityView.skin_names(entity)
	var key: String = "%s|%s" % [folders[0], "/".join(PackedStringArray(names))]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	for nm: String in names:
		for folder: String in folders:
			for ext: String in ["png", "svg"]:
				var path: String = "res://assets/sprites/%s/%s.%s" % [folder, nm, ext]
				if tex == null and ResourceLoader.exists(path):
					var res: Resource = load(path)
					if res is Texture2D:
						tex = res
	_cache[key] = tex
	return tex


## Zone carrée du haut du sprite (visage) pour les portraits.
static func head_region(tex: Texture2D) -> Rect2:
	if tex.has_meta("hero_face"):
		return tex.get_meta("hero_face")
	for classe: String in HERO_ART:
		if tex == HERO_ART[classe]:
			return HERO_HEADS[classe]
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	var side: float = minf(w, h * 0.8)
	if tex.resource_path.contains("/players/"):
		# V31 : la tête est cherchée au-dessus du corps (les bâtons dépassent souvent au-dessus)
		var hb: Vector3 = _head_box(tex)
		# Têtes chibi (dont les nouveaux sprites Mistral) : zone plus large pour ne pas couper le menton,
		# et marge au-dessus pour les cheveux / casques.
		side = minf(minf(w, h), maxf(h * 0.40, hb.z * 1.3))
		return Rect2(clampf(hb.x - side * 0.5, 0.0, w - side), clampf(hb.y - side * 0.10, 0.0, h - side), side, side)
	if w > h * 1.1:
		# Sprites larges (tortue, loup, centaure) : la tête est à droite, carré calé sur le haut/droite
		side = minf(w, h * 0.95)
		return Rect2((w - side) * 0.9, 0.0, side, side)
	return Rect2((w - side) * 0.5, h * 0.02, side, side)


static var _head_cache: Dictionary = {}


## (centre x, haut de la tête y, taille conseillée) en pixels de texture.
static func _head_box(tex: Texture2D) -> Vector3:
	var key: String = tex.resource_path
	if _head_cache.has(key):
		return _head_cache[key]
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	var out := Vector3(w * 0.5, 0.0, h * 0.6)
	var img: Image = tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var iw: int = img.get_width()
		var ih: int = img.get_height()
		var sum: float = 0.0
		var n: int = 0
		for y: int in range(int(ih * 0.5), ih, 3):
			for x: int in range(0, iw, 3):
				if img.get_pixel(x, y).a > 0.5:
					sum += float(x)
					n += 1
		var cx: float = sum / float(n) if n > 0 else float(iw) * 0.5
		var x0: int = maxi(0, int(cx - iw * 0.12))
		var x1: int = mini(iw, int(cx + iw * 0.12))
		var top: int = 0
		for y2: int in range(ih):
			var cnt: int = 0
			for x2: int in range(x0, x1):
				if img.get_pixel(x2, y2).a > 0.5:
					cnt += 1
			if cnt > maxi(3, int((x1 - x0) * 0.25)):
				top = y2
				break
		var sx: float = w / float(iw)
		out = Vector3(cx * sx, float(top) * sx, (float(ih) - float(top)) * 0.42 * sx)
	_head_cache[key] = out
	return out

