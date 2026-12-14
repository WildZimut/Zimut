class_name AdvIsoRoom
extends RefCounted
## AdvIsoRoom.gd — la salle intérieure d'un donjon de Nation (mode Aventure).
##
## Un combat de donjon se joue DANS la salle : le décor (sol, murs, porte) est l'aire de combat, comme les
## rencontres de carte. Déc. 2026 : la salle est un KIT MODULAIRE bâti pièce par pièce, à la façon des donjons
## de Dofus — dalles de sol calées sur les cases, deux murs de pierre au fond (côtés −x et −z, ceux que la caméra
## a dans le dos), piliers, porte à double battant au milieu du mur du fond, torches, bannières, tapis (salles de
## château), murets bas à l'avant. Les textures (dalles, pierre de taille, bois, étoffe, flamme) sont DESSINÉES
## PAR LE CODE aux couleurs de chaque Nation : rien à générer ni à découper, la salle est toujours alignée sur la
## grille. Seuls les accessoires (caisses, tonneaux, statues…) viennent des planches de la Nation.
##
## Salles de château (donjon final) : pierre claire, tapis, bannières. Salles de donjon (paliers
## intermédiaires) : pierre plus sombre, mousse, fissures, pas de tapis.
##
## Tout est déterministe (graine = biome + type + salle) : la même salle a toujours le même décor.

const N := 10                     # cases jouables (plateau de combat)
const MARGIN := 1.0               # marge (en cases) entre le plateau et les murs
const WALL_H := 3.8               # hauteur des murs du fond (m)
const WALL_T := 0.7               # épaisseur des murs (m)
const PARAPET_H := 0.45           # murets de l'avant (m) : ils ferment la salle sans cacher les combattants
const DOOR_W := 3.0               # largeur de la porte du fond (m)
const DOOR_H := 3.0               # hauteur de la porte (m)
const PORTAL_W := 3.4             # largeur du portail allumé (m)
const PILLAR_EVERY := 3           # un pilier toutes les 3 cases le long des murs
const TEX := 128                  # côté des textures dessinées (px)

## Fond de la salle (ambiance) : plus sombre que la carte, la lumière ne vient que des torches.
const BACKGROUND := {"Forêt": Color(0.07, 0.09, 0.07), "Brasier": Color(0.10, 0.05, 0.04),
	"Brumes": Color(0.06, 0.09, 0.09), "Montagne": Color(0.08, 0.09, 0.11), "Vents": Color(0.09, 0.11, 0.13),
	"Ombres": Color(0.07, 0.05, 0.10), "Désert": Color(0.10, 0.08, 0.06), "Marées": Color(0.05, 0.08, 0.10),
	"Cristaux": Color(0.07, 0.08, 0.12), "Rouages": Color(0.09, 0.07, 0.05)}

## Teinte du halo du portail, par biome.
const PORTAL_GLOW := {"Forêt": Color(1.0, 0.92, 0.55), "Brasier": Color(1.0, 0.55, 0.20),
	"Brumes": Color(0.55, 1.0, 0.92), "Montagne": Color(0.70, 0.90, 1.0), "Vents": Color(0.80, 0.92, 1.0),
	"Ombres": Color(0.62, 1.0, 0.72), "Désert": Color(1.0, 0.85, 0.45), "Marées": Color(0.55, 0.92, 1.0),
	"Cristaux": Color(0.70, 0.85, 1.0), "Rouages": Color(1.0, 0.78, 0.40)}

## Palette de chaque Nation : pierre des murs, dalles du sol, couleur d'apparat (bannières, tapis),
## bois des portes, mousse (salles basses).
const PALETTE := {
	"Forêt":    {"stone": Color(0.56, 0.54, 0.45), "floor": Color(0.50, 0.47, 0.39), "accent": Color(0.22, 0.52, 0.24), "wood": Color(0.42, 0.27, 0.14), "moss": Color(0.30, 0.45, 0.18)},
	"Brasier":  {"stone": Color(0.40, 0.31, 0.29), "floor": Color(0.42, 0.31, 0.27), "accent": Color(0.90, 0.38, 0.12), "wood": Color(0.30, 0.16, 0.10), "moss": Color(0.55, 0.22, 0.08)},
	"Brumes":   {"stone": Color(0.46, 0.53, 0.51), "floor": Color(0.42, 0.48, 0.46), "accent": Color(0.24, 0.62, 0.58), "wood": Color(0.32, 0.27, 0.20), "moss": Color(0.26, 0.45, 0.36)},
	"Montagne": {"stone": Color(0.60, 0.62, 0.66), "floor": Color(0.54, 0.56, 0.60), "accent": Color(0.28, 0.46, 0.80), "wood": Color(0.38, 0.27, 0.18), "moss": Color(0.40, 0.48, 0.40)},
	"Vents":    {"stone": Color(0.74, 0.73, 0.68), "floor": Color(0.66, 0.65, 0.60), "accent": Color(0.36, 0.64, 0.90), "wood": Color(0.48, 0.35, 0.22), "moss": Color(0.45, 0.55, 0.40)},
	"Ombres":   {"stone": Color(0.34, 0.30, 0.40), "floor": Color(0.30, 0.27, 0.35), "accent": Color(0.58, 0.30, 0.82), "wood": Color(0.24, 0.18, 0.22), "moss": Color(0.30, 0.42, 0.30)},
	"Désert":   {"stone": Color(0.80, 0.66, 0.46), "floor": Color(0.74, 0.60, 0.42), "accent": Color(0.80, 0.42, 0.16), "wood": Color(0.45, 0.30, 0.16), "moss": Color(0.55, 0.50, 0.30)},
	"Marées":   {"stone": Color(0.55, 0.62, 0.66), "floor": Color(0.48, 0.55, 0.58), "accent": Color(0.16, 0.50, 0.72), "wood": Color(0.36, 0.28, 0.20), "moss": Color(0.22, 0.48, 0.44)},
	"Cristaux": {"stone": Color(0.60, 0.62, 0.76), "floor": Color(0.52, 0.54, 0.68), "accent": Color(0.48, 0.70, 1.00), "wood": Color(0.34, 0.28, 0.32), "moss": Color(0.45, 0.60, 0.85)},
	"Rouages":  {"stone": Color(0.56, 0.43, 0.33), "floor": Color(0.48, 0.40, 0.33), "accent": Color(0.82, 0.58, 0.22), "wood": Color(0.32, 0.22, 0.14), "moss": Color(0.40, 0.36, 0.22)},
}

## Accessoires de salle tirés des planches de la Nation (pas de maisons ni d'étals : on est à l'intérieur).
const PROP_ROLES := ["acc_caisses", "acc_tonneaux", "acc_sacs", "acc_banc", "acc_table", "statue", "pl_statue", "lanterne"]


## Type de salle d'un donjon : salles hautes du château pour le donjon final (avec le Gardien), salles basses
## sous le château pour les paliers intermédiaires.
static func kind_for(key: String) -> String:
	return "chateau" if Dungeons.tier(key) >= Dungeons.TIERS else "donjon"


## Couleur du vide autour du plateau : la salle est plus sombre que la carte.
static func background(biome: String) -> Color:
	return BACKGROUND.get(biome, Color(0.13, 0.14, 0.16))


## Salle d'un donjon : {root, layout, portal_node, door, background}.
## layout est le plateau attendu par IsoCombat ({origin, n, obs, free}) ; portal_node est le portail éteint,
## que IsoCombat affiche quand la salle est gagnée (la porte, `door`, s'efface alors).
static func build(biome: String, kind: String, room: int) -> Dictionary:
	var pal: Dictionary = palette(biome, kind)
	var root := Node3D.new()
	root.name = "Salle"
	AdvIsoWorld.decor_materials.clear()      # comme AdvIsoWorld.build : les matériaux de l'ancienne scène partent
	var half: float = IsoGridView.STEP
	var span: float = float(N) * half
	var m: float = MARGIN * half
	var lo: float = -m                       # bord intérieur des murs du fond
	var hi: float = span + m                 # bord des murets de l'avant
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(biome + "|" + kind + "|" + str(room))) + 90210

	root.add_child(_floor(pal, lo, hi, rng))
	_contact_shadow(root, lo, hi)
	if kind == "chateau":
		_carpet(root, pal, span)
	var door_x: float = span * 0.5
	# mur du fond le long de x (z = lo), percé de la porte ; mur le long de z (x = lo), plein
	_wall_x(root, pal, lo, hi, door_x)
	_wall_z(root, pal, lo, hi)
	_parapets(root, pal, lo, hi)
	_pillars(root, pal, lo, hi, door_x)
	var door: Node3D = _door(root, pal, door_x, lo)
	_torches_and_banners(root, pal, kind, lo, hi, door_x, rng)
	_props(root, AdvIsoWorld.nation_dir(biome), lo, hi, door_x, rng)
	var portal: Node3D = _portal(root, AdvIsoWorld.nation_dir(biome), biome, Vector3(door_x - 0.3, 0.0, lo + 1.35))   # devant le chambranle : la carte, tournée vers la caméra, ne passe pas derrière

	return {
		"root": root,
		"layout": {"origin": Vector3.ZERO, "n": N, "obs": {}, "free": N * N},
		"portal_node": portal,
		"door": door,
		"background": background(biome),
	}


## Palette de la salle : celle de la Nation ; les salles basses (donjon) sont plus sombres et plus ternes.
static func palette(biome: String, kind: String) -> Dictionary:
	var p: Dictionary = (PALETTE.get(biome, PALETTE["Montagne"]) as Dictionary).duplicate()
	if kind != "chateau":
		for k: String in ["stone", "floor"]:
			var c: Color = p[k]
			p[k] = c.darkened(0.28).lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.2)
	p["kind"] = kind
	return p


# ── Matériaux ────────────────────────────────────────────────────────────────────────────────────────────

## Matériau sans éclairage (le relief est peint dans les textures) ; `shade` assombrit une face (lumière
## venant de la gauche), `rep` répète la texture.
static func _mat(tex: Texture2D, shade: float, rep: Vector2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(shade, shade, shade)
	m.uv1_scale = Vector3(rep.x, rep.y, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.texture_repeat = true
	return m


## Face rectangulaire (QuadMesh) : centre, largeur × hauteur, orientation ("+z", "+x", "up").
static func _face(parent: Node3D, center: Vector3, w: float, h: float, facing: String, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = center
	match facing:
		"+x": mi.rotation.y = PI * 0.5
		"up": mi.rotation.x = -PI * 0.5
		_: pass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Bloc vu de la caméra : faces +x, +z et dessus (les autres ne se voient jamais).
## min/max : coins du bloc ; `top_tex` (facultatif) pour le dessus.
static func _block(parent: Node3D, a: Vector3, b: Vector3, tex: Texture2D, tile: float, name: String = "") -> Node3D:
	var n := Node3D.new()
	if name != "":
		n.name = name
		n.set_meta("piece", name)       # les noms en double sont renommés par Godot : la pièce reste lisible ici
	parent.add_child(n)
	var sx: float = b.x - a.x
	var sy: float = b.y - a.y
	var sz: float = b.z - a.z
	_face(n, Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, b.z), sx, sy, "+z", _mat(tex, 0.92, Vector2(sx / tile, sy / tile)))
	_face(n, Vector3(b.x, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5), sz, sy, "+x", _mat(tex, 0.72, Vector2(sz / tile, sy / tile)))
	_face(n, Vector3((a.x + b.x) * 0.5, b.y, (a.z + b.z) * 0.5), sx, sz, "up", _mat(tex, 1.08, Vector2(sx / tile, sz / tile)))
	return n


# ── Textures dessinées ───────────────────────────────────────────────────────────────────────────────────

static var _tex_cache: Dictionary = {}


static func _noise(x: int, y: int, seed: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + seed * 982451653) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 1000) / 1000.0


static func _finish(img: Image, key: String) -> Texture2D:
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


## Dalles du sol : une dalle par case de combat (la grille se lit dans la pierre), joints sombres, biseau
## clair en haut à gauche, ombre en bas à droite, teinte et grain qui varient d'une dalle à l'autre.
## La texture couvre 2 × 2 cases.
static func _floor_tex(pal: Dictionary) -> Texture2D:
	var base: Color = pal["floor"]
	var dun: bool = String(pal["kind"]) != "chateau"
	var key: String = "sol" + base.to_html(false) + str(dun)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n: int = TEX
	var cell: int = n / 2
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var moss: Color = pal["moss"]
	for y: int in range(n):
		for x: int in range(n):
			var cx: int = x / cell
			var cy: int = y / cell
			var lx: int = x % cell
			var ly: int = y % cell
			var tint: float = 0.9 + 0.18 * _noise(cx, cy, 7)
			var c: Color = base * tint
			c.a = 1.0
			var grain: float = (_noise(x, y, 3) - 0.5) * 0.10 + (_noise(x / 4, y / 4, 5) - 0.5) * 0.08
			c = c.lightened(grain) if grain > 0.0 else c.darkened(-grain)
			var d: int = mini(mini(lx, ly), mini(cell - 1 - lx, cell - 1 - ly))
			if d < 2:
				c = base.darkened(0.62)                              # joint
			elif lx < 4 or ly < 4:
				c = c.lightened(0.14)                                # biseau éclairé
			elif lx > cell - 5 or ly > cell - 5:
				c = c.darkened(0.18)                                 # biseau dans l'ombre
			if dun and d >= 2 and _noise(x / 3, y / 3, 11 + cx * 3 + cy) > 0.93:
				c = c.lerp(moss, 0.55)                               # mousse entre les dalles (salles basses)
			if dun and d >= 2 and absi((lx + ly * 2 + cx * 7) % 37 - 18) == 0 and _noise(cx, cy, 13) > 0.55:
				c = c.darkened(0.45)                                 # fissure
			img.set_pixel(x, y, c)
	return _finish(img, key)


## Pierre de taille des murs et piliers : assises de 0,5 m, blocs décalés d'une assise à l'autre.
## La texture couvre 2 m × 2 m.
static func _stone_tex(pal: Dictionary) -> Texture2D:
	var base: Color = pal["stone"]
	var dun: bool = String(pal["kind"]) != "chateau"
	var key: String = "pierre" + base.to_html(false) + str(dun)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n: int = TEX
	var row: int = n / 4
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var moss: Color = pal["moss"]
	for y: int in range(n):
		var r: int = y / row
		var ly: int = y % row
		var off: int = (r % 2) * (n / 6)
		for x: int in range(n):
			var xx: int = (x + off) % n
			var bw: int = n / 3
			var b: int = xx / bw
			var lx: int = xx % bw
			var tint: float = 0.86 + 0.22 * _noise(b, r, 21)
			var c: Color = base * tint
			c.a = 1.0
			var grain: float = (_noise(x, y, 23) - 0.5) * 0.12
			c = c.lightened(grain) if grain > 0.0 else c.darkened(-grain)
			if ly < 2 or lx < 2:
				c = base.darkened(0.6)                               # joints
			elif ly < 5:
				c = c.lightened(0.12)
			elif ly > row - 4:
				c = c.darkened(0.2)
			if dun and y > n * 3 / 4 and _noise(x / 2, y / 2, 29) > 0.80 - float(y - n * 3 / 4) / float(n) * 1.6:
				c = c.lerp(moss, 0.6)                                # mousse au pied des murs
			img.set_pixel(x, y, c)
	return _finish(img, key)


## Planches de bois des battants de porte, avec ferrures.
static func _wood_tex(pal: Dictionary) -> Texture2D:
	var base: Color = pal["wood"]
	var key: String = "bois" + base.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n: int = TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var plank: int = x / (n / 5)
			var lx: int = x % (n / 5)
			var c: Color = base * (0.85 + 0.25 * _noise(plank, 0, 31))
			c.a = 1.0
			c = c.lightened(0.10 * sin(float(y) * 0.21 + float(plank) * 1.7) * _noise(x, y / 6, 33))
			if lx < 2:
				c = base.darkened(0.6)
			var band: bool = (y > n / 6 and y < n / 6 + 7) or (y > n * 4 / 6 and y < n * 4 / 6 + 7)
			if band:
				c = Color(0.20, 0.19, 0.18).lightened(0.15 if (y % 7) < 2 else 0.0)   # ferrures
				if (x % 16) == 8 and absi((y % 7) - 3) <= 1:
					c = Color(0.55, 0.52, 0.45)                                        # clous
			img.set_pixel(x, y, c)
	return _finish(img, key)


## Étoffe des bannières et du tapis : couleur d'apparat, bordure dorée, losange central.
static func _cloth_tex(pal: Dictionary, carpet: bool) -> Texture2D:
	var base: Color = pal["accent"]
	var key: String = ("tapis" if carpet else "banniere") + base.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w: int = TEX / 2
	var h: int = TEX
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gold := Color(0.92, 0.76, 0.32)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = base.darkened(0.15) * (0.92 + 0.1 * _noise(x, y / 2, 41))
			c.a = 1.0
			var bx: int = mini(x, w - 1 - x)
			if bx < 3 or (not carpet and y < 4):
				c = gold
			elif bx < 5:
				c = base.darkened(0.45)
			var cy: float = 0.45 if not carpet else 0.5
			var dx: float = absf(float(x) - w * 0.5) / (w * 0.5)
			var dy: float = absf(float(y) - h * cy) / (h * 0.18)
			if dx + dy < 0.55:
				c = gold if dx + dy > 0.38 else base.lightened(0.25)
			if not carpet and y > h - 18:
				# pointe de la bannière
				var tip: float = float(y - (h - 18)) / 18.0
				if absf(float(x) - w * 0.5) > (1.0 - tip) * w * 0.5:
					c.a = 0.0
			img.set_pixel(x, y, c)
	return _finish(img, key)


## Flamme de torche (dégradé radial chaud, alpha) et halo.
static func _flame_tex() -> Texture2D:
	if _tex_cache.has("flamme"):
		return _tex_cache["flamme"]
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = (float(x) - n * 0.5) / (n * 0.5)
			var dy: float = (float(y) - n * 0.62) / (n * 0.62)
			var r: float = sqrt(dx * dx * 2.2 + dy * dy * (0.55 if dy < 0.0 else 1.6))
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			var c: Color = Color(1.0, 0.95, 0.65).lerp(Color(1.0, 0.45, 0.08), clampf(r * 1.4, 0.0, 1.0))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * a))
	return _finish(img, "flamme")


static func _glow_tex() -> Texture2D:
	if _tex_cache.has("halo"):
		return _tex_cache["halo"]
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var r: float = Vector2(float(x) - n * 0.5, float(y) - n * 0.5).length() / (n * 0.5)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return _finish(img, "halo")


# ── Pièces du kit ────────────────────────────────────────────────────────────────────────────────────────

## Sol : dalles calées sur la grille de combat (une dalle par case), marge comprise.
static func _floor(pal: Dictionary, lo: float, hi: float, _rng: RandomNumberGenerator) -> MeshInstance3D:
	var size: float = hi - lo
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var cells: float = size / IsoGridView.STEP
	var m: StandardMaterial3D = _mat(_floor_tex(pal), 1.0, Vector2(cells * 0.5, cells * 0.5))
	mi.material_override = m
	mi.position = Vector3((lo + hi) * 0.5, 0.0, (lo + hi) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Ombre de contact au pied des deux murs du fond.
static func _contact_shadow(root: Node3D, lo: float, hi: float) -> void:
	var img := Image.create(4, 32, false, Image.FORMAT_RGBA8)
	for y: int in range(32):
		var a: float = pow(1.0 - float(y) / 31.0, 1.8) * 0.55
		for x: int in range(4):
			img.set_pixel(x, y, Color(0, 0, 0, a))
	var tex := ImageTexture.create_from_image(img)
	for along_x: bool in [true, false]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = tex
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var depth: float = 1.8
		var mi := _face(root, Vector3.ZERO, hi - lo, depth, "up", m)
		mi.name = "OmbreMur"
		if along_x:
			mi.position = Vector3((lo + hi) * 0.5, 0.006, lo + depth * 0.5)
		else:
			mi.position = Vector3(lo + depth * 0.5, 0.006, (lo + hi) * 0.5)
			mi.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			mi.rotate_y(PI * 0.5)


## Tapis d'apparat (salles de château) : de la porte vers l'avant, trois cases de large.
static func _carpet(root: Node3D, pal: Dictionary, span: float) -> void:
	var w: float = IsoGridView.STEP * 2.4
	var m: StandardMaterial3D = _mat(_cloth_tex(pal, true), 0.95, Vector2(1.0, span / (w * 2.0)))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := _face(root, Vector3(span * 0.5, 0.004, span * 0.5 - IsoGridView.STEP * 0.5), w, span + IsoGridView.STEP, "up", m)
	mi.name = "Tapis"


## Mur du fond le long de x (z = lo), percé de la porte en `door_x`.
static func _wall_x(root: Node3D, pal: Dictionary, lo: float, hi: float, door_x: float) -> void:
	var tex: Texture2D = _stone_tex(pal)
	var a: float = lo - WALL_T
	var d0: float = door_x - DOOR_W * 0.5
	var d1: float = door_x + DOOR_W * 0.5
	_block(root, Vector3(a, 0.0, a), Vector3(d0, WALL_H, lo), tex, 2.0, "MurFond")
	_block(root, Vector3(d1, 0.0, a), Vector3(hi + 0.3, WALL_H, lo), tex, 2.0, "MurFond")
	_block(root, Vector3(d0, DOOR_H, a), Vector3(d1, WALL_H, lo), tex, 2.0, "Linteau")
	# cordon de couronnement (pierre plus claire, légèrement en saillie)
	var cap: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.18), "kind": pal["kind"], "moss": pal["moss"]})
	_block(root, Vector3(a, WALL_H, a), Vector3(hi + 0.3, WALL_H + 0.22, lo + 0.18), cap, 2.0, "Corniche")


## Mur du fond le long de z (x = lo), plein.
static func _wall_z(root: Node3D, pal: Dictionary, lo: float, hi: float) -> void:
	var tex: Texture2D = _stone_tex(pal)
	var a: float = lo - WALL_T
	_block(root, Vector3(a, 0.0, lo), Vector3(lo, WALL_H, hi + 0.3), tex, 2.0, "MurCote")
	var cap: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.18), "kind": pal["kind"], "moss": pal["moss"]})
	_block(root, Vector3(a, WALL_H, lo), Vector3(lo + 0.18, WALL_H + 0.22, hi + 0.3), cap, 2.0, "Corniche")


## Murets bas de l'avant : la salle est fermée, les combattants restent visibles.
static func _parapets(root: Node3D, pal: Dictionary, lo: float, hi: float) -> void:
	var tex: Texture2D = _stone_tex(pal)
	_block(root, Vector3(lo - WALL_T, 0.0, hi), Vector3(hi + WALL_T, PARAPET_H, hi + WALL_T), tex, 2.0, "Muret")
	_block(root, Vector3(hi, 0.0, lo - WALL_T), Vector3(hi + WALL_T, PARAPET_H, hi), tex, 2.0, "Muret")


## Piliers engagés dans les murs du fond, toutes les PILLAR_EVERY cases (pas devant la porte).
static func _pillars(root: Node3D, pal: Dictionary, lo: float, hi: float, door_x: float) -> void:
	var tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.08), "kind": pal["kind"], "moss": pal["moss"]})
	var pw: float = 0.9
	var depth: float = 0.45
	var t: float = lo + IsoGridView.STEP * float(PILLAR_EVERY) * 0.5
	while t < hi - 0.5:
		if absf(t - door_x) > DOOR_W * 0.5 + pw:
			_block(root, Vector3(t - pw * 0.5, 0.0, lo - 0.05), Vector3(t + pw * 0.5, WALL_H + 0.5, lo + depth), tex, 2.0, "Pilier")
		_block(root, Vector3(lo - 0.05, 0.0, t - pw * 0.5), Vector3(lo + depth, WALL_H + 0.5, t + pw * 0.5), tex, 2.0, "Pilier")
		t += IsoGridView.STEP * float(PILLAR_EVERY)
	# pilier d'angle
	_block(root, Vector3(lo - 0.2, 0.0, lo - 0.2), Vector3(lo + depth + 0.2, WALL_H + 0.7, lo + depth + 0.2), tex, 2.0, "Pilier")


## Porte du fond : embrasure sombre, chambranle de pierre, deux battants de bois fermés.
## Le nœud « Porte » (battants) s'efface quand le portail s'allume.
static func _door(root: Node3D, pal: Dictionary, door_x: float, lo: float) -> Node3D:
	var d0: float = door_x - DOOR_W * 0.5
	var d1: float = door_x + DOOR_W * 0.5
	# embrasure : fond sombre au nu intérieur du mur
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.03, 0.025, 0.02)
	var hole := _face(root, Vector3(door_x, DOOR_H * 0.5, lo - WALL_T + 0.05), DOOR_W, DOOR_H, "+z", dark)
	hole.name = "Embrasure"
	var frame: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.22), "kind": "chateau", "moss": pal["moss"]})
	_block(root, Vector3(d0 - 0.35, 0.0, lo - 0.1), Vector3(d0, DOOR_H + 0.3, lo + 0.22), frame, 1.0, "Chambranle")
	_block(root, Vector3(d1, 0.0, lo - 0.1), Vector3(d1 + 0.35, DOOR_H + 0.3, lo + 0.22), frame, 1.0, "Chambranle")
	_block(root, Vector3(d0 - 0.35, DOOR_H, lo - 0.1), Vector3(d1 + 0.35, DOOR_H + 0.45, lo + 0.22), frame, 1.0, "Chambranle")
	var porte := Node3D.new()
	porte.name = "Porte"
	root.add_child(porte)
	var wood: Texture2D = _wood_tex(pal)
	var leaf_w: float = DOOR_W * 0.5 - 0.04
	for i: int in range(2):
		var cx: float = d0 + leaf_w * 0.5 + 0.02 + float(i) * (leaf_w + 0.04)
		_face(porte, Vector3(cx, DOOR_H * 0.5, lo - WALL_T * 0.45), leaf_w, DOOR_H - 0.02, "+z", _mat(wood, 0.9, Vector2(1.0, 1.0)))
	# anneaux de porte
	var ring := StandardMaterial3D.new()
	ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.albedo_color = Color(0.62, 0.55, 0.38)
	for s: float in [-0.35, 0.35]:
		var r := _face(porte, Vector3(door_x + s, DOOR_H * 0.48, lo - WALL_T * 0.45 + 0.03), 0.18, 0.18, "+z", ring)
		r.name = "Anneau"
	return porte


## Torches entre les piliers, et bannières aux couleurs de la Nation (salles de château).
static func _torches_and_banners(root: Node3D, pal: Dictionary, kind: String, lo: float, hi: float, door_x: float,
		rng: RandomNumberGenerator) -> void:
	var step: float = IsoGridView.STEP * float(PILLAR_EVERY)
	var t: float = lo + step
	var k: int = 0
	while t < hi - 0.5:
		for along_x: bool in [true, false]:
			if along_x and absf(t - door_x) < DOOR_W * 0.5 + 0.8:
				# la porte : deux torches qui l'encadrent
				continue
			var is_banner: bool = kind == "chateau" and (k % 2 == 1)
			var pos: Vector3 = Vector3(t, 0.0, lo + 0.02) if along_x else Vector3(lo + 0.02, 0.0, t)
			if is_banner:
				_banner(root, pal, pos, along_x)
			else:
				_torch(root, pos, along_x, rng)
		t += step
		k += 1
	_torch(root, Vector3(door_x - DOOR_W * 0.5 - 0.7, 0.0, lo + 0.02), true, rng)
	_torch(root, Vector3(door_x + DOOR_W * 0.5 + 0.7, 0.0, lo + 0.02), true, rng)


static func _torch(root: Node3D, pos: Vector3, along_x: bool, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Torche"
	n.set_meta("piece", "Torche")
	n.position = pos
	root.add_child(n)
	var iron := StandardMaterial3D.new()
	iron.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	iron.albedo_color = Color(0.16, 0.14, 0.12)
	var y: float = 2.4
	var out: Vector3 = Vector3(0, 0, 0.25) if along_x else Vector3(0.25, 0, 0)
	_face(n, Vector3(0, y - 0.15, 0) + out * 0.5, 0.12, 0.5, "+z" if along_x else "+x", iron)
	# halo chaud sur le mur
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_texture = _glow_tex()
	glow.albedo_color = Color(1.0, 0.55, 0.2, 0.8)
	glow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var g := _face(n, Vector3(0, y + 0.2, 0) + out * 0.05, 3.2, 3.2, "+z" if along_x else "+x", glow)
	g.name = "HaloMur"
	# flamme : billboard qui vacille
	var flame := MeshInstance3D.new()
	flame.name = "Flamme"
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 1.05)
	flame.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_texture = _flame_tex()
	fm.albedo_color = Color(1.0, 0.85, 0.6, 1.0)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	fm.billboard_keep_scale = true
	flame.material_override = fm
	flame.position = Vector3(0, y + 0.3, 0) + out
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(flame)
	if not GfxQuality.low():
		var tw: Tween = flame.create_tween().set_loops()
		var d: float = rng.randf_range(0.16, 0.24)
		tw.tween_property(flame, "scale", Vector3(0.9, 1.12, 1.0), d)
		tw.tween_property(flame, "scale", Vector3(1.06, 0.92, 1.0), d * 1.3)


static func _banner(root: Node3D, pal: Dictionary, pos: Vector3, along_x: bool) -> void:
	var m: StandardMaterial3D = _mat(_cloth_tex(pal, false), 0.95 if along_x else 0.8, Vector2(1.0, 1.0))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	var off: Vector3 = Vector3(0, 0, 0.06) if along_x else Vector3(0.06, 0, 0)
	var b := _face(root, pos + off + Vector3(0, 2.35, 0), 0.95, 2.4, "+z" if along_x else "+x", m)
	b.name = "Banniere"
	var rod := StandardMaterial3D.new()
	rod.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rod.albedo_color = Color(0.62, 0.50, 0.25)
	_face(root, pos + off * 1.4 + Vector3(0, 3.58, 0), 1.25, 0.08, "+z" if along_x else "+x", rod)


## Accessoires des planches de la Nation, rangés le long des murs dans la marge (rien sur le plateau).
static func _props(root: Node3D, nat: String, lo: float, hi: float, door_x: float, rng: RandomNumberGenerator) -> void:
	if nat == "":
		return
	var pool: Array[String] = []
	for role: String in PROP_ROLES:
		var name: String = nat + "/" + role
		if ResourceLoader.exists(AdvIsoWorld.decor_path(name)):
			pool.append(name)
	if pool.is_empty():
		return
	var inset: float = lo + IsoGridView.STEP * 0.5
	var t: float = lo + IsoGridView.STEP * 1.5
	while t < hi - IsoGridView.STEP:
		for along_x: bool in [true, false]:
			if rng.randf() < 0.45:
				continue
			if along_x and absf(t - door_x) < DOOR_W * 0.5 + 0.9:
				continue
			var name2: String = pool[rng.randi_range(0, pool.size() - 1)]
			var w: float = clampf(float(AdvIsoWorld.ROLE_WIDTH.get(name2.get_file(), 1.2)) * 0.7, 0.8, 1.4)
			var card: MeshInstance3D = _card(name2, w)
			if card != null:
				card.position = Vector3(t, 0.0, inset) if along_x else Vector3(inset, 0.0, t)
				root.add_child(card)
		t += IsoGridView.STEP * 1.5


## Carte verticale de la salle : comme les décors de la carte, mais sans ajourage.
static func _card(name: String, width: float) -> MeshInstance3D:
	var card: MeshInstance3D = AdvIsoWorld.make_card(name, width)
	if card == null:
		return null
	var q: QuadMesh = card.mesh as QuadMesh
	if q != null and q.material is ShaderMaterial:
		(q.material as ShaderMaterial).set_shader_parameter("fade_radius", 0.0)
	return card


## Portail de la Nation, éteint : caché jusqu'à la victoire (IsoCombat.show_portal).
static func _portal(root: Node3D, nat: String, biome: String, at: Vector3) -> Node3D:
	var pick: Array = AdvIsoWorld.portal_for(biome, biome)
	var holder := Node3D.new()
	holder.name = "Portail"
	holder.position = at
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
	gm.albedo_texture = _glow_tex()          # halo rond (sans texture, un carré clair se voyait)
	gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var c: Color = PORTAL_GLOW.get(biome, Color(1.0, 0.95, 0.75))
	gm.albedo_color = Color(c.r, c.g, c.b, 0.7)
	glow.mesh = q
	glow.material_override = gm
	glow.position = Vector3(0.0, PORTAL_W * 0.5, -0.15)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow)
	if not pick.is_empty():
		var card: MeshInstance3D = _card(String(pick[0]), PORTAL_W)
		if card != null:
			card.name = "Arche"
			holder.add_child(card)
	elif nat != "" and ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/portail")):
		var card2: MeshInstance3D = _card(nat + "/portail", PORTAL_W)
		if card2 != null:
			card2.name = "Arche"
			holder.add_child(card2)
	return holder
