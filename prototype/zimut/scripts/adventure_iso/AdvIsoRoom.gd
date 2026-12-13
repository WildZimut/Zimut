class_name AdvIsoRoom
extends RefCounted
## AdvIsoRoom.gd — la salle intérieure d'un donjon de Nation (mode Aventure).
##
## Un combat de donjon ne se joue plus sur la carte mais DANS la salle : le décor (sol, murs, porte) est
## l'aire de combat, comme les rencontres de carte, où l'aire de combat est la carte elle-même. La salle est
## construite avec les ouvrages déjà livrés (planches « murailles », « châteaux », entrées de donjon,
## portails) : rien à générer pour jouer. Dès qu'une planche de `prompts_sprites/interieurs/` est découpée
## dans `assets/sprites/decor/salles/<dossier de la Nation>/<type>/salle_N.png` (avec son `salles.json`), elle
## prendra la place du sol et des murs : la géométrie de cette salle est celle que verrouillent les fiches.
##
## Géométrie : un plateau carré de N cases (IsoGridView.STEP) posé à l'origine, deux murs arrière
## (côtés −x et −z, ceux que la caméra a dans le dos), une marge d'une case devant chaque mur, et la porte
## au coin du fond — fermée, c'est le portail que le combat allume une fois la salle nettoyée.
##
## Tout est déterministe (graine = biome + salle) : la même salle a toujours le même décor.

const N := 10                     # cases jouables (plateau de combat)
const MARGIN := 1.0               # marge (en cases) entre le plateau et les murs
const WALL_H := 4.2               # hauteur visée des murs (m)
const DOOR_W := 3.4               # largeur de la porte du fond (m)
const PORTAL_W := 3.6             # largeur du portail allumé (m)
const MASK_RES := 8               # pixels du masque de sol par mètre
const SHADOW_DEPTH := 1.6         # portée (m) de l'ombre de contact au pied des murs

## Fond de la salle (ambiance) : plus sombre que la carte, la lumière ne vient que des ouvertures.
const BACKGROUND := {"Forêt": Color(0.12, 0.16, 0.12), "Brasier": Color(0.16, 0.09, 0.08),
	"Brumes": Color(0.11, 0.15, 0.15), "Montagne": Color(0.14, 0.16, 0.19), "Vents": Color(0.16, 0.19, 0.22),
	"Ombres": Color(0.12, 0.10, 0.17), "Désert": Color(0.17, 0.14, 0.11), "Marées": Color(0.11, 0.15, 0.18),
	"Cristaux": Color(0.12, 0.14, 0.20), "Rouages": Color(0.15, 0.12, 0.10)}

## Teinte du halo du portail, par biome.
const PORTAL_GLOW := {"Forêt": Color(1.0, 0.92, 0.55), "Brasier": Color(1.0, 0.55, 0.20),
	"Brumes": Color(0.55, 1.0, 0.92), "Montagne": Color(0.70, 0.90, 1.0), "Vents": Color(0.80, 0.92, 1.0),
	"Ombres": Color(0.62, 1.0, 0.72), "Désert": Color(1.0, 0.85, 0.45), "Marées": Color(0.55, 0.92, 1.0),
	"Cristaux": Color(0.70, 0.85, 1.0), "Rouages": Color(1.0, 0.78, 0.40)}


## Type de salle d'un donjon : salles hautes du château pour le donjon final (avec le Gardien), salles basses
## sous le château pour les paliers intermédiaires.
static func kind_for(key: String) -> String:
	return "chateau" if Dungeons.tier(key) >= Dungeons.TIERS else "donjon"


## Couleur du vide autour du plateau : la salle est plus sombre que la carte.
static func background(biome: String) -> Color:
	return BACKGROUND.get(biome, Color(0.13, 0.14, 0.16))


## Salle d'un donjon : {root, layout, portal_node, door, background}.
## layout est le plateau attendu par IsoCombat ({origin, n, obs, free}) ; portal_node est le portail éteint,
## que IsoCombat affiche quand la salle est gagnée. Vide si la Nation n'a aucun ouvrage de fortification.
static func build(biome: String, kind: String, room: int) -> Dictionary:
	var nat: String = AdvIsoWorld.nation_dir(biome)
	if nat == "":
		return {}
	var pieces: Array[String] = _roles(nat, "muraille", 6.0)
	if pieces.is_empty():
		pieces = _roles(nat, "mur_small", 0.0)
	if pieces.is_empty():
		return {}
	AdvIsoWorld.decor_materials.clear()      # comme AdvIsoWorld.build : les matériaux de l'ancienne scène partent
	var root := Node3D.new()
	root.name = "Salle"
	var half: float = IsoGridView.STEP
	var span: float = float(N) * half
	var margin: float = MARGIN * half
	var origin := Vector2(-margin, -margin)
	var size := Vector2(span + margin * 2.0, span + margin * 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(biome + "|" + kind + "|" + str(room))) + 90210

	root.add_child(_floor(biome, origin, size, span, margin))
	_wall(root, pieces, true, origin.y, origin.x, origin.x + size.x, rng)
	_wall(root, pieces, false, origin.x, origin.y, origin.y + size.y, rng)
	var door: MeshInstance3D = _door(root, nat, origin, rng)
	_props(root, nat, origin, size, margin, rng)
	var portal: Node3D = _portal(root, nat, biome, origin)

	return {
		"root": root,
		"layout": {"origin": Vector3.ZERO, "n": N, "obs": {}, "free": N * N},
		"portal_node": portal,
		"door": door,
		"background": background(biome),
	}


## Carte verticale de la salle : comme les décors de la carte, mais sans ajourage — dans une salle, les murs et
## la porte ne doivent pas s'effacer quand un combattant passe devant.
static func _card(name: String, width: float) -> MeshInstance3D:
	var card: MeshInstance3D = AdvIsoWorld.make_card(name, width)
	if card == null:
		return null
	var q: QuadMesh = card.mesh as QuadMesh
	if q != null and q.material is ShaderMaterial:
		(q.material as ShaderMaterial).set_shader_parameter("fade_radius", 0.0)
	return card


## Rôles d'une famille disponibles pour cette Nation, filtrés sur une largeur minimale (m).
static func _roles(nat: String, fam: String, min_width: float) -> Array[String]:
	var out: Array[String] = []
	for role: String in (AdvIsoWorld.NATION_FAMILY.get(fam, []) as Array):
		if float(AdvIsoWorld.ROLE_WIDTH.get(role, 2.0)) < min_width:
			continue
		var name: String = role if role.contains("/") else nat + "/" + role
		if ResourceLoader.exists(AdvIsoWorld.decor_path(name)):
			out.append(name)
	return out


## Sol de la salle : le shader de sol des Nations, réglé sur des pavés partout (masque plein) et une ombre de
## contact au pied des murs du fond.
static func _floor(biome: String, origin: Vector2, size: Vector2, span: float, margin: float) -> MeshInstance3D:
	var img := Image.create(maxi(4, roundi(size.x * MASK_RES)), maxi(4, roundi(size.y * MASK_RES)), false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.0, 0.0, 1.0))
	var w: int = img.get_width()
	var h: int = img.get_height()
	for j: int in range(h):
		var wz: float = origin.y + (float(j) + 0.5) / float(MASK_RES)
		for i: int in range(w):
			var wx: float = origin.x + (float(i) + 0.5) / float(MASK_RES)
			var edge: float = minf(wx - origin.x, wz - origin.y)
			var shade: float = clampf(1.0 - edge / SHADOW_DEPTH, 0.0, 1.0)
			if shade > 0.0:
				img.set_pixel(i, j, Color(1.0, shade * 0.55, 0.0, 1.0))
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var pm := PlaneMesh.new()
	pm.size = Vector2(span + margin * 2.0, span + margin * 2.0)
	mi.mesh = pm
	mi.material_override = _floor_material(biome, ImageTexture.create_from_image(img), origin, size)
	mi.position = Vector3(origin.x + size.x * 0.5, 0.0, origin.y + size.y * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Matériau du sol : mêmes réglages que AdvIsoWorld._build_ground, avec le masque de la salle.
static func _floor_material(biome: String, mask: Texture2D, origin: Vector2, size: Vector2) -> ShaderMaterial:
	var names: Array[String] = []
	var wk: Array = AdvIsoWorld.tileset_wk(biome)
	var crisp: bool = not wk.is_empty()
	if crisp:
		names.assign(wk)
	else:
		var ts: Array = AdvIsoWorld.TILESET.get(biome, AdvIsoWorld.TILESET["Forêt"]) as Array
		for k: int in range(1, 7):
			names.append("%s_ground_%02d" % [String(ts[0]), k])
		for k2: int in range(1, 4):
			names.append("%s_ground_%02d" % [String(ts[1]), k2])
	var atlas: Dictionary = AdvIsoWorld._ground_atlas(names)
	var sh := Shader.new()
	sh.code = AdvIsoWorld.GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("atlas", atlas["tex"])
	mat.set_shader_parameter("mask", mask)
	mat.set_shader_parameter("noise", AdvIsoWorld.noise_texture())
	mat.set_shader_parameter("mask_origin", origin)
	mat.set_shader_parameter("mask_size", size)
	mat.set_shader_parameter("step_m", IsoGridView.STEP)
	mat.set_shader_parameter("cols", float(atlas["cols"]))
	mat.set_shader_parameter("rows", float(atlas["rows"]))
	mat.set_shader_parameter("inset", 0.02 if crisp else AdvIsoWorld.TILE_INSET)
	mat.set_shader_parameter("cloud_speed", 0.0 if GfxQuality.low() else 1.0)
	mat.set_shader_parameter("path_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("crisp", 1.0 if crisp else 0.0)
	return mat


## Un mur arrière : segments d'ouvrage posés bout à bout, la place de la porte laissée libre au coin du fond.
static func _wall(root: Node3D, pieces: Array[String], along_x: bool, line: float, start: float, end: float,
		rng: RandomNumberGenerator) -> void:
	var door_zone: float = start + DOOR_W * 0.5 + 0.6
	var t: float = start
	var k: int = rng.randi_range(0, maxi(0, pieces.size() - 1))
	while t < end - 0.6:
		var name: String = pieces[k % pieces.size()]
		var tex: Texture2D = AdvIsoWorld.decor_texture(name)
		if tex == null:
			return
		var w: float = WALL_H * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		w = minf(w, end - t + 0.5)
		var mid: float = t + w * 0.5
		if mid < door_zone:
			t = door_zone
			k += 1
			continue
		var card: MeshInstance3D = _card(name, w)
		if card != null:
			card.position = Vector3(mid, 0.0, line) if along_x else Vector3(line, 0.0, mid)
			root.add_child(card)
		t += w * 0.92
		k += 1


## Porte du fond, fermée : c'est elle que le portail remplace une fois la salle gagnée.
static func _door(root: Node3D, nat: String, origin: Vector2, _rng: RandomNumberGenerator) -> MeshInstance3D:
	var name: String = ""
	for role: String in ["donjon_portail_ferme", "donjon_crypte_ferme", "donjon_grotte_ferme", "portail"]:
		if ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/" + role)):
			name = nat + "/" + role
			break
	if name == "":
		return null
	var card: MeshInstance3D = _card(name, DOOR_W)
	if card == null:
		return null
	card.name = "Porte"
	card.position = Vector3(origin.x + 0.35, 0.0, origin.y + 0.35)
	root.add_child(card)
	return card


## Portail de la Nation, éteint : caché jusqu'à la victoire (IsoCombat.show_portal).
static func _portal(root: Node3D, nat: String, biome: String, origin: Vector2) -> Node3D:
	var pick: Array = AdvIsoWorld.portal_for(biome, biome)
	var holder := Node3D.new()
	holder.name = "Portail"
	holder.position = Vector3(origin.x + 0.35, 0.0, origin.y + 0.35)
	holder.visible = false
	root.add_child(holder)
	var glow := MeshInstance3D.new()
	glow.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(PORTAL_W * 2.1, PORTAL_W * 2.1)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var c: Color = PORTAL_GLOW.get(biome, Color(1.0, 0.95, 0.75))
	gm.albedo_color = Color(c.r, c.g, c.b, 0.32)
	glow.mesh = q
	glow.material_override = gm
	glow.position = Vector3(0.0, PORTAL_W * 0.5, -0.15)
	glow.rotation.y = AdvIsoWorld.CAM_YAW
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow)
	if not pick.is_empty():
		var card: MeshInstance3D = _card(String(pick[0]), PORTAL_W)
		if card != null:
			card.name = "Arche"
			holder.add_child(card)
	elif ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/portail")):
		var card2: MeshInstance3D = _card(nat + "/portail", PORTAL_W)
		if card2 != null:
			card2.name = "Arche"
			holder.add_child(card2)
	return holder


## Accessoires rangés le long des murs : rien sur le plateau, tout le long des deux murs du fond.
static func _props(root: Node3D, nat: String, origin: Vector2, size: Vector2, margin: float,
		rng: RandomNumberGenerator) -> void:
	var pool: Array[String] = []
	for fam: String in ["acc", "plaza", "prop", "marche_small"]:
		pool.append_array(_roles(nat, fam, 0.0))
	if pool.is_empty():
		return
	var inset: float = margin * 0.55
	var step: float = 2.6
	var t: float = origin.x + DOOR_W + margin
	while t < origin.x + size.x - margin:
		var name: String = pool[rng.randi_range(0, pool.size() - 1)]
		var w: float = float(AdvIsoWorld.ROLE_WIDTH.get(name.get_file(), 1.4)) * 0.8
		var card: MeshInstance3D = _card(name, maxf(0.7, w))
		if card != null:
			card.position = Vector3(t, 0.0, origin.y + inset)
			root.add_child(card)
		var name2: String = pool[rng.randi_range(0, pool.size() - 1)]
		var w2: float = float(AdvIsoWorld.ROLE_WIDTH.get(name2.get_file(), 1.4)) * 0.8
		var card2: MeshInstance3D = _card(name2, maxf(0.7, w2))
		if card2 != null:
			card2.position = Vector3(origin.x + inset, 0.0, t)
			root.add_child(card2)
		t += step + rng.randf_range(-0.3, 0.6)
