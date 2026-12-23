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
## Le plateau n'occupe qu'une partie de la salle (V550) : autour, le reste de la pièce — estrade du trône (ou de
## l'autel dans les salles basses), tapisserie aux armoiries, étendards, braseros, statues sur socle, colonnes,
## écus accrochés aux murs. Le sol de la salle s'étend jusqu'au bord de l'écran ; le plateau se distingue par
## ses dalles plus claires et un liseré doré.
##
## Salles de château (donjon final) : pierre claire, trône, tapis, bannières. Salles de donjon (paliers
## intermédiaires) : pierre plus sombre, mousse, fissures, autel au lieu du trône, pas de tapis.
##
## Tout est déterministe (graine = biome + type + salle) : la même salle a toujours le même décor.

const N := 12                     # cadre du plateau de combat (V554 : la forme jouable y est découpée)
const BACK := 3                   # cases de salle entre le plateau et les murs du fond (estrade, colonnes…)
const FRONT := 16                 # cases de sol de salle devant le plateau (jusqu'au bord de l'écran)
const DECOR_TO := 9.0             # le décor des murs s'arrête à 9 m au-delà du plateau (hors cadre ensuite)
const WALL_H := 3.8               # hauteur des murs du fond (m)
const WALL_T := 0.7               # épaisseur des murs (m)
const DOOR_W := 3.0               # largeur de la porte du fond (m)
const DOOR_H := 3.0               # hauteur de la porte (m)
const PORTAL_W := 3.4             # largeur du portail allumé (m)
const PILLAR_EVERY := 3           # un pilier toutes les 3 cases le long des murs
const TEX := 128                  # côté des textures dessinées (px)

## Fond de la salle (ambiance) : plus sombre que la carte, la lumière ne vient que des torches.
const BACKGROUND := {"Forêt": Color(0.07, 0.09, 0.07), "Brasier": Color(0.10, 0.05, 0.04),
	"Brumes": Color(0.06, 0.09, 0.09), "Montagne": Color(0.08, 0.09, 0.11), "Vents": Color(0.09, 0.11, 0.13),
	"Ombres": Color(0.07, 0.05, 0.10), "Désert": Color(0.10, 0.08, 0.06), "Marées": Color(0.05, 0.08, 0.10),
	"Cristaux": Color(0.07, 0.08, 0.12), "Rouages": Color(0.09, 0.07, 0.05),
	"Arènes": Color(0.10, 0.07, 0.05), "Aimants": Color(0.06, 0.07, 0.10)}

## Teinte du halo du portail, par biome.
const PORTAL_GLOW := {"Forêt": Color(1.0, 0.92, 0.55), "Brasier": Color(1.0, 0.55, 0.20),
	"Brumes": Color(0.55, 1.0, 0.92), "Montagne": Color(0.70, 0.90, 1.0), "Vents": Color(0.80, 0.92, 1.0),
	"Ombres": Color(0.62, 1.0, 0.72), "Désert": Color(1.0, 0.85, 0.45), "Marées": Color(0.55, 0.92, 1.0),
	"Cristaux": Color(0.70, 0.85, 1.0), "Rouages": Color(1.0, 0.78, 0.40),
	"Arènes": Color(1.0, 0.70, 0.40), "Aimants": Color(0.55, 0.75, 1.0)}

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
	"Arènes":   {"stone": Color(0.74, 0.50, 0.38), "floor": Color(0.80, 0.64, 0.46), "accent": Color(0.76, 0.20, 0.16), "wood": Color(0.42, 0.26, 0.16), "moss": Color(0.55, 0.52, 0.30)},
	"Aimants":  {"stone": Color(0.40, 0.43, 0.50), "floor": Color(0.36, 0.38, 0.44), "accent": Color(0.36, 0.56, 0.92), "wood": Color(0.30, 0.24, 0.20), "moss": Color(0.30, 0.40, 0.55)},
	# Passe 02 (12) : le Donjon du cycle (squelettes) — pierre sombre, liseré d'os verdissant ;
	# sert aussi au sol/rebord de la vue Tactique 2D (BattleScenery.tile_tex).
	"Donjon":   {"stone": Color(0.44, 0.42, 0.52), "floor": Color(0.38, 0.36, 0.46), "accent": Color(0.62, 0.66, 0.48), "wood": Color(0.24, 0.18, 0.12), "moss": Color(0.30, 0.38, 0.30)},
}

## Accessoires de salle tirés des planches de la Nation (pas de maisons ni d'étals : on est à l'intérieur).
## Les accessoires de salle (« sal_* », planche `<nation>_salles`, voir prompts_sprites/mistral/salles_et_abords.md)
## passent en premier dès qu'ils sont découpés ; sinon les accessoires de village font l'affaire.
const PROP_ROLES := ["acc_caisses", "acc_tonneaux", "acc_sacs", "acc_banc", "acc_table", "statue", "pl_statue", "lanterne"]
const SAL_ROLES := ["sal_trone", "sal_autel", "sal_ratelier", "sal_armure", "sal_brasero", "sal_coffre", "sal_sarcophage",
	"sal_cage", "sal_cranes", "sal_bibliotheque", "sal_banquet", "sal_reserve", "sal_eboulis", "sal_nation_1",
	"sal_nation_2", "sal_nation_3"]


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
## Style des salles : "piece" (V552, une pièce entière cadrée, AdvIsoPiece) ou "salle" (grande salle + étage en coupe).
const STYLE := "piece"


static func build(biome: String, kind: String, room: int) -> Dictionary:
	if STYLE == "piece":
		return AdvIsoPiece.build(biome, kind, room)
	var pal: Dictionary = palette(biome, kind)
	var root := Node3D.new()
	root.name = "Salle"
	AdvIsoWorld.decor_materials.clear()      # comme AdvIsoWorld.build : les matériaux de l'ancienne scène partent
	var half: float = IsoGridView.STEP
	var span: float = float(N) * half
	var lo: float = -float(BACK) * half      # nu intérieur des murs du fond
	var far: float = span + float(FRONT) * half   # le sol de la salle file vers la caméra
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(biome + "|" + kind + "|" + str(room))) + 90210
	var throne_x: float = span * 0.5         # estrade au milieu du mur du fond (le long de x)
	var door_x: float = span + 0.9           # porte du même mur, vers le coin du plateau (hors de l'estrade)

	root.add_child(_floor(pal, lo, far, rng))
	_board_floor(root, pal, span)
	_contact_shadow(root, lo, far)
	if kind == "chateau":
		_carpet(root, pal, throne_x, lo + 2.9, span + ROOMS_FRONT)   # jusqu'aux murets de la grande salle
	_wall_x(root, pal, lo, far, door_x)
	_wall_z(root, pal, lo, far)
	_pillars(root, pal, lo, span + DECOR_TO, [Vector2(throne_x, 3.4), Vector2(door_x, DOOR_W * 0.5 + 0.9)])
	var door: Node3D = _door(root, pal, door_x, lo)
	_dais(root, pal, kind, throne_x, lo, rng)
	_columns(root, pal, lo, span, throne_x, door_x)
	_front_hall(root, pal, kind, span, throne_x, rng)
	_neighbours(root, pal, kind, lo, span, throne_x, rng)
	_torches_and_banners(root, pal, kind, lo, span + DECOR_TO, throne_x, door_x, rng)
	_props(root, AdvIsoWorld.nation_dir(biome), lo, span + DECOR_TO, throne_x, door_x, rng)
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
	p["nat"] = AdvIsoWorld.nation_dir(biome)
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
	var m: StandardMaterial3D = _mat(_floor_tex(pal), 0.74, Vector2(cells * 0.5, cells * 0.5))   # sol de la salle, un ton sous le plateau
	mi.material_override = m
	mi.position = Vector3((lo + hi) * 0.5, 0.0, (lo + hi) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Plateau de combat : mêmes dalles, plus claires, cerclées d'un liseré doré — on voit où se joue le combat.
static func _board_floor(root: Node3D, pal: Dictionary, span: float) -> void:
	var cells: float = span / IsoGridView.STEP
	var m: StandardMaterial3D = _mat(_floor_tex(pal), 1.0, Vector2(cells * 0.5, cells * 0.5))
	var f := _face(root, Vector3(span * 0.5, 0.002, span * 0.5), span, span, "up", m)
	f.name = "SolPlateau"
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(0.86, 0.68, 0.30)
	var w: float = 0.14
	_face(root, Vector3(span * 0.5, 0.004, -w * 0.5), span + 2.0 * w, w, "up", gold).name = "Liseré"
	_face(root, Vector3(span * 0.5, 0.004, span + w * 0.5), span + 2.0 * w, w, "up", gold).name = "Liseré"
	_face(root, Vector3(-w * 0.5, 0.004, span * 0.5), w, span, "up", gold).name = "Liseré"
	_face(root, Vector3(span + w * 0.5, 0.004, span * 0.5), w, span, "up", gold).name = "Liseré"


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


## Tapis d'apparat (salles de château) : du pied de l'estrade vers l'avant de la salle, à travers le plateau.
static func _carpet(root: Node3D, pal: Dictionary, x: float, z0: float, z1: float) -> void:
	var w: float = IsoGridView.STEP * 2.4
	var length: float = z1 - z0
	var m: StandardMaterial3D = _mat(_cloth_tex(pal, true), 0.95, Vector2(1.0, length / (w * 2.0)))
	var mi := _face(root, Vector3(x, 0.004, (z0 + z1) * 0.5), w, length, "up", m)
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


## Piliers engagés dans les murs du fond, toutes les PILLAR_EVERY cases ; `skip` : zones du mur le long de x
## à laisser libres (Vector2(centre, demi-largeur) : estrade, porte).
static func _pillars(root: Node3D, pal: Dictionary, lo: float, to: float, skip: Array) -> void:
	var tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.08), "kind": pal["kind"], "moss": pal["moss"]})
	var pw: float = 0.9
	var depth: float = 0.45
	var t: float = lo + IsoGridView.STEP * float(PILLAR_EVERY) * 0.5
	while t < to:
		var free: bool = true
		for z: Vector2 in skip:
			if absf(t - z.x) < z.y + pw * 0.5:
				free = false
		if free:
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


## Murs : torches, écus aux armoiries de la Nation et (salles de château) bannières, entre les piliers ;
## deux torches encadrent la porte. La zone de l'estrade a son propre décor.
static func _torches_and_banners(root: Node3D, pal: Dictionary, kind: String, lo: float, to: float, throne_x: float,
		door_x: float, rng: RandomNumberGenerator) -> void:
	var step: float = IsoGridView.STEP * float(PILLAR_EVERY)
	var t: float = lo + step
	var k: int = 0
	while t < to:
		for along_x: bool in [true, false]:
			if along_x and (absf(t - door_x) < DOOR_W * 0.5 + 0.8 or absf(t - throne_x) < 3.6):
				continue
			var pos: Vector3 = Vector3(t, 0.0, lo + 0.02) if along_x else Vector3(lo + 0.02, 0.0, t)
			match (k + (0 if along_x else 1)) % 3:
				0: _torch(root, pos, along_x, rng)
				1: _shield(root, pal, pos + Vector3(0, 2.3, 0), along_x, 1.0)
				_:
					if kind == "chateau":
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
static func _props(root: Node3D, nat: String, lo: float, hi: float, throne_x: float, door_x: float, rng: RandomNumberGenerator) -> void:
	if nat == "":
		return
	var pool: Array[String] = []
	for role0: String in SAL_ROLES:
		if ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/" + role0)):
			pool.append(nat + "/" + role0)
	if pool.size() < 6:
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
			if along_x and (absf(t - door_x) < DOOR_W * 0.5 + 0.9 or absf(t - throne_x) < 5.4):
				continue
			if not along_x and t > -0.5 and t < float(N) * IsoGridView.STEP + 0.5 and rng.randf() < 0.5:
				continue     # le long du plateau, côté colonnes : moins chargé
			var name2: String = pool[rng.randi_range(0, pool.size() - 1)]
			var w: float = clampf(float(AdvIsoWorld.ROLE_WIDTH.get(name2.get_file(), 1.2)) * 0.7, 0.8, 1.4)
			var card: MeshInstance3D = _card(name2, w)
			if card != null:
				card.position = Vector3(t, 0.0, inset) if along_x else Vector3(inset, 0.0, t)
				root.add_child(card)
		t += IsoGridView.STEP * 1.5


# ── Le reste de la salle : estrade, trône, armoiries, étendards, statues, colonnes ──────────────────────────

## Texture unie (petite) : pour les pièces taillées d'un bloc (or, coussins, fer).
static func _solid_tex(c: Color) -> Texture2D:
	var key: String = "uni" + c.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y: int in range(8):
		for x: int in range(8):
			var v: float = 1.0 + (0.06 if (x + y) % 5 == 0 else 0.0) - (0.05 if y == 7 else 0.0)
			img.set_pixel(x, y, Color(c.r * v, c.g * v, c.b * v))
	return _finish(img, key)


## Écu aux armoiries de la Nation : champ à la couleur d'apparat, chevron et trois besants d'or, bordure d'or.
static func _shield_tex(pal: Dictionary) -> Texture2D:
	var base: Color = pal["accent"]
	var key: String = "ecu" + base.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w: int = 64
	var h: int = 76
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gold := Color(0.93, 0.77, 0.33)
	var field: Color = base.darkened(0.05)
	for y: int in range(h):
		for x: int in range(w):
			var fx: float = (float(x) - w * 0.5) / (w * 0.5)
			var fy: float = float(y) / float(h)
			# contour de l'écu : droit sur 55 %, puis s'arrondit jusqu'à la pointe
			var half: float = 1.0 if fy < 0.55 else sqrt(maxf(0.0, 1.0 - pow((fy - 0.55) / 0.45, 2.0)))
			var inside: bool = absf(fx) <= half * 0.96 and fy > 0.02
			if not inside:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var border: bool = absf(fx) > half * 0.96 - 0.12 or fy < 0.08 or (fy > 0.55 and absf(fx) > half * 0.96 - 0.14)
			var c: Color = field
			# chevron d'or
			var chev: float = fy - (0.62 - absf(fx) * 0.42)
			if chev > 0.0 and chev < 0.11:
				c = gold
			# trois besants
			for b: Vector2 in [Vector2(-0.45, 0.24), Vector2(0.45, 0.24), Vector2(0.0, 0.8)]:
				if Vector2(fx - b.x, (fy - b.y) * 2.2).length() < 0.16:
					c = gold
			if border:
				c = gold.darkened(0.1)
			# lumière venant du haut à gauche
			c = c.lightened(0.12 * clampf(-fx * 0.5 + (0.5 - fy), 0.0, 1.0))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	return _finish(img, key)


static func _shield(root: Node3D, pal: Dictionary, pos: Vector3, along_x: bool, scale: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.albedo_texture = _shield_tex(pal)
	m.albedo_color = Color(1, 1, 1) if along_x else Color(0.82, 0.82, 0.82)
	var off: Vector3 = Vector3(0, 0, 0.07) if along_x else Vector3(0.07, 0, 0)
	var f := _face(root, pos + off, 1.0 * scale, 1.19 * scale, "+z" if along_x else "+x", m)
	f.name = "Armoiries"
	f.set_meta("piece", "Armoiries")


## Estrade au milieu du mur du fond : trois marches, trône (salles de château) ou autel (salles basses),
## tapisserie aux grandes armoiries derrière, deux braseros, deux étendards, deux statues sur socle.
static func _dais(root: Node3D, pal: Dictionary, kind: String, x: float, lo: float, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Estrade"
	n.set_meta("piece", "Estrade")
	root.add_child(n)
	var step_tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.16), "kind": "chateau", "moss": pal["moss"]})
	var widths: Array = [2.7, 2.2, 1.7]
	var depths: Array = [2.9, 2.3, 1.7]
	for i: int in range(3):
		_block(n, Vector3(x - float(widths[i]), 0.2 * float(i), lo), Vector3(x + float(widths[i]), 0.2 * float(i + 1), lo + float(depths[i])), step_tex, 1.5)
	var top: float = 0.6
	# tapisserie derrière, aux grandes armoiries
	var tap: StandardMaterial3D = _mat(_cloth_tex(pal, false), 0.92, Vector2(1.0, 1.0))
	tap.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	tap.alpha_scissor_threshold = 0.5
	_face(n, Vector3(x, 2.15, lo + 0.05), 2.4, 3.1, "+z", tap).name = "Tapisserie"
	_shield(n, pal, Vector3(x, 2.55, lo + 0.03), true, 1.15)
	var gold: Texture2D = _solid_tex(Color(0.85, 0.66, 0.28))
	var cushion: Texture2D = _solid_tex((pal["accent"] as Color).darkened(0.1))
	var wood: Texture2D = _wood_tex(pal)
	if kind == "chateau":
		# trône : dossier haut à pinacles, accoudoirs, assise et coussins à la couleur d'apparat
		var t := Node3D.new()
		t.name = "Trone"
		t.set_meta("piece", "Trone")
		n.add_child(t)
		var z0: float = lo + 0.45
		_block(t, Vector3(x - 0.75, top, z0), Vector3(x + 0.75, top + 2.5, z0 + 0.28), gold, 1.0)            # dossier
		_block(t, Vector3(x - 0.55, top + 0.6, z0 + 0.28), Vector3(x + 0.55, top + 2.25, z0 + 0.36), cushion, 1.0)
		_block(t, Vector3(x - 0.75, top, z0 + 0.28), Vector3(x + 0.75, top + 0.55, z0 + 1.15), wood, 1.0)      # assise
		_block(t, Vector3(x - 0.6, top + 0.55, z0 + 0.36), Vector3(x + 0.6, top + 0.68, z0 + 1.1), cushion, 1.0)
		for sx: float in [-1.0, 1.0]:
			_block(t, Vector3(x + sx * 0.75 - (0.0 if sx > 0 else 0.18), top, z0 + 0.28), Vector3(x + sx * 0.75 + (0.18 if sx > 0 else 0.0), top + 0.95, z0 + 1.15), gold, 1.0)
			_block(t, Vector3(x + sx * 0.62 - 0.09, top + 2.5, z0), Vector3(x + sx * 0.62 + 0.09, top + 2.85, z0 + 0.2), gold, 1.0)   # pinacles
	else:
		# autel : table de pierre, nappe à la couleur d'apparat, chandelles
		var al := Node3D.new()
		al.name = "Autel"
		al.set_meta("piece", "Autel")
		n.add_child(al)
		var alt_tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.25), "kind": "chateau", "moss": pal["moss"]})
		_block(al, Vector3(x - 1.1, top, lo + 0.5), Vector3(x + 1.1, top + 1.0, lo + 1.4), alt_tex, 1.0)
		_block(al, Vector3(x - 0.45, top + 0.02, lo + 1.4), Vector3(x + 0.45, top + 0.95, lo + 1.43), cushion, 1.0)
		for cx: float in [-0.7, -0.35, 0.35, 0.7]:
			_block(al, Vector3(x + cx - 0.05, top + 1.0, lo + 0.85), Vector3(x + cx + 0.05, top + 1.3, lo + 0.95), _solid_tex(Color(0.95, 0.92, 0.82)), 1.0)
			_flame(al, Vector3(x + cx, top + 1.42, lo + 0.9), 0.22, rng)
	# braseros et étendards de part et d'autre, statues sur socle aux extrémités
	for sx2: float in [-1.0, 1.0]:
		_brazier(n, Vector3(x + sx2 * 3.25, 0.0, lo + 1.2), rng)
		_standard(n, pal, Vector3(x + sx2 * 2.0, 0.0, lo + 3.35))
	var nat_dir: String = String(pal.get("nat", ""))
	_statue(n, nat_dir, pal, Vector3(x - 4.6, 0.0, lo + 1.0), rng)
	_statue(n, nat_dir, pal, Vector3(x + 4.6, 0.0, lo + 1.0), rng)


## Petite flamme (billboard) qui vacille.
static func _flame(parent: Node3D, pos: Vector3, size: float, rng: RandomNumberGenerator) -> MeshInstance3D:
	var flame := MeshInstance3D.new()
	flame.name = "Flamme"
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.7, size)
	flame.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_texture = _flame_tex()
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	fm.billboard_keep_scale = true
	flame.material_override = fm
	flame.position = pos
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flame)
	if not GfxQuality.low():
		var tw: Tween = flame.create_tween().set_loops()
		var d: float = rng.randf_range(0.16, 0.24)
		tw.tween_property(flame, "scale", Vector3(0.9, 1.12, 1.0), d)
		tw.tween_property(flame, "scale", Vector3(1.06, 0.92, 1.0), d * 1.3)
	return flame


## Brasero sur trépied : pieds de fer, vasque, feu et halo au sol.
static func _brazier(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var iron: Texture2D = _solid_tex(Color(0.22, 0.19, 0.17))
	var b := Node3D.new()
	b.name = "Brasero"
	b.set_meta("piece", "Brasero")
	b.position = pos
	parent.add_child(b)
	for lx: float in [-0.28, 0.22]:
		_block(b, Vector3(lx, 0.0, -0.04), Vector3(lx + 0.07, 1.05, 0.04), iron, 1.0)
	_block(b, Vector3(-0.42, 1.0, -0.42), Vector3(0.42, 1.28, 0.42), _solid_tex(Color(0.35, 0.28, 0.20)), 1.0)
	_flame(b, Vector3(0.0, 1.75, 0.0), 1.1, rng)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_texture = _glow_tex()
	glow.albedo_color = Color(1.0, 0.55, 0.2, 0.55)
	glow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_face(b, Vector3(0.0, 0.01, 0.0), 3.4, 3.4, "up", glow)


## Étendard planté : hampe, traverse dorée, étoffe aux couleurs de la Nation.
static func _standard(parent: Node3D, pal: Dictionary, pos: Vector3) -> void:
	var f := Node3D.new()
	f.name = "Etendard"
	f.set_meta("piece", "Etendard")
	f.position = pos
	parent.add_child(f)
	var pole: Texture2D = _solid_tex((pal["wood"] as Color).darkened(0.1))
	_block(f, Vector3(-0.05, 0.0, -0.05), Vector3(0.05, 3.3, 0.05), pole, 1.0)
	_block(f, Vector3(-0.55, 3.0, -0.04), Vector3(0.55, 3.08, 0.04), _solid_tex(Color(0.85, 0.66, 0.28)), 1.0)
	var m: StandardMaterial3D = _mat(_cloth_tex(pal, false), 0.95, Vector2(1.0, 1.0))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	_face(f, Vector3(0.0, 2.15, 0.06), 1.0, 1.75, "+z", m)
	_block(f, Vector3(-0.1, 3.3, -0.1), Vector3(0.1, 3.45, 0.1), _solid_tex(Color(0.85, 0.66, 0.28)), 1.0)


## Statue sur socle : statue des planches de la Nation (sinon une silhouette taillée dans la pierre).
static func _statue(parent: Node3D, nat: String, pal: Dictionary, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var s := Node3D.new()
	s.name = "Statue"
	s.set_meta("piece", "Statue")
	s.position = pos
	parent.add_child(s)
	var plinth: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.2), "kind": "chateau", "moss": pal["moss"]})
	_block(s, Vector3(-0.6, 0.0, -0.6), Vector3(0.6, 0.75, 0.6), plinth, 1.0)
	var pool: Array[String] = []
	for role: String in ["sal_armure", "statue", "pl_statue"]:
		if nat != "" and ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/" + role)):
			pool.append(nat + "/" + role)
	if not pool.is_empty():
		var card: MeshInstance3D = _card(pool[rng.randi_range(0, pool.size() - 1)], 1.3)
		if card != null:
			card.position = Vector3(0.0, 0.75, 0.0)
			s.add_child(card)
			return
	var stone: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.3), "kind": "chateau", "moss": pal["moss"]})
	_block(s, Vector3(-0.3, 0.75, -0.25), Vector3(0.3, 2.3, 0.25), stone, 1.0)
	_block(s, Vector3(-0.18, 2.3, -0.18), Vector3(0.18, 2.7, 0.18), stone, 1.0)


## Colonnes rondes entre les murs et le plateau (pas devant : elles cacheraient des cases).
static func _columns(root: Node3D, pal: Dictionary, lo: float, span: float, throne_x: float, door_x: float) -> void:
	var tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.12), "kind": pal["kind"], "moss": pal["moss"]})
	var cap: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.25), "kind": "chateau", "moss": pal["moss"]})
	var d: float = lo + 2.6
	var spots: Array[Vector3] = []
	for t: float in [span * 0.1, span * 0.5, span * 0.9]:
		spots.append(Vector3(d, 0.0, t))                    # rangée le long du mur de gauche
	for t2: float in [span * 0.05, span * 0.95]:
		if absf(t2 - throne_x) > 4.0 and absf(t2 - door_x) > 2.6:
			spots.append(Vector3(t2, 0.0, d))               # le long du mur du fond, hors estrade et porte
	for p: Vector3 in spots:
		var c := Node3D.new()
		c.name = "Colonne"
		c.set_meta("piece", "Colonne")
		c.position = p
		root.add_child(c)
		_block(c, Vector3(-0.62, 0.0, -0.62), Vector3(0.62, 0.35, 0.62), cap, 1.0)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.46
		cyl.height = WALL_H - 0.7
		cyl.radial_segments = 12
		cyl.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		var m: StandardMaterial3D = _mat(tex, 0.85, Vector2(2.0, 1.6))
		mi.material_override = m
		mi.position = Vector3(0.0, 0.35 + (WALL_H - 0.7) * 0.5, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(mi)
		_block(c, Vector3(-0.6, WALL_H - 0.35, -0.6), Vector3(0.6, WALL_H, 0.6), cap, 1.0)


## Avant de la salle (entre le plateau et le bas de l'écran) : rien de haut, pour ne jamais couvrir une case —
## rosace de pierre au sol, colonnes vues « en coupe » (base et fût tronqué, comme sur une maquette) et, dans les
## salles de château, deux tables de banquet basses de part et d'autre du tapis.
static func _front_hall(root: Node3D, pal: Dictionary, kind: String, span: float, throne_x: float, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "AvantSalle"
	n.set_meta("piece", "AvantSalle")
	root.add_child(n)
	var d: float = span + 3.2
	# rosace
	var rm: StandardMaterial3D = _mat(_rose_tex(pal), 1.0, Vector2.ONE)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_face(n, Vector3(span + 3.4, 0.005, span + 3.4), 5.0, 5.0, "up", rm).name = "Rosace"
	# colonnes en coupe
	var tex: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.12), "kind": pal["kind"], "moss": pal["moss"]})
	var cap: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).lightened(0.25), "kind": "chateau", "moss": pal["moss"]})
	var cut: Texture2D = _solid_tex((pal["stone"] as Color).darkened(0.25))
	var spots: Array[Vector3] = []
	for t: float in [span * 0.1, span * 0.5, span * 0.9]:
		spots.append(Vector3(d, 0.0, t))
		if absf(t - throne_x) > 2.5:
			spots.append(Vector3(t, 0.0, d))
	for p: Vector3 in spots:
		var c := Node3D.new()
		c.name = "ColonneCoupee"
		c.set_meta("piece", "ColonneCoupee")
		c.position = p
		n.add_child(c)
		_block(c, Vector3(-0.62, 0.0, -0.62), Vector3(0.62, 0.35, 0.62), cap, 1.0)
		var h: float = rng.randf_range(0.55, 0.9)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.44
		cyl.bottom_radius = 0.46
		cyl.height = h
		cyl.radial_segments = 12
		cyl.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = _mat(tex, 0.85, Vector2(2.0, 0.4))
		mi.position = Vector3(0.0, 0.35 + h * 0.5, 0.0)
		c.add_child(mi)
		# section : disque sombre (on voit la colonne tranchée)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.44
		disc.bottom_radius = 0.44
		disc.height = 0.02
		disc.radial_segments = 12
		var di := MeshInstance3D.new()
		di.mesh = disc
		var dm: StandardMaterial3D = _mat(cut, 1.0, Vector2.ONE)
		di.material_override = dm
		di.position = Vector3(0.0, 0.35 + h + 0.01, 0.0)
		c.add_child(di)
	if kind != "chateau":
		return
	# tables de banquet basses, nappe aux couleurs de la Nation, chandelles
	var wood: Texture2D = _wood_tex(pal)
	var cloth: Texture2D = _solid_tex((pal["accent"] as Color).darkened(0.1))
	for sx: float in [-1.0, 1.0]:
		var tx: float = throne_x + sx * 3.2
		var z0: float = span + 2.4
		var z1: float = span + 5.6
		var tb := Node3D.new()
		tb.name = "Table"
		tb.set_meta("piece", "Table")
		n.add_child(tb)
		_block(tb, Vector3(tx - 0.6, 0.72, z0), Vector3(tx + 0.6, 0.82, z1), wood, 1.0)
		_block(tb, Vector3(tx - 0.62, 0.62, z0 - 0.02), Vector3(tx - 0.3, 0.83, z1 + 0.02), cloth, 1.0)
		for lz: float in [z0 + 0.2, z1 - 0.3]:
			for lx: float in [tx - 0.5, tx + 0.4]:
				_block(tb, Vector3(lx, 0.0, lz), Vector3(lx + 0.1, 0.72, lz + 0.1), wood, 1.0)
		for k: int in range(3):
			var cz: float = lerpf(z0 + 0.6, z1 - 0.6, float(k) / 2.0)
			_block(tb, Vector3(tx - 0.04, 0.82, cz - 0.04), Vector3(tx + 0.04, 1.05, cz + 0.04), _solid_tex(Color(0.95, 0.92, 0.82)), 1.0)
			_flame(tb, Vector3(tx, 1.16, cz), 0.2, rng)


## Rosace de pierre (sol) : cercles concentriques, pétales à la couleur d'apparat, liserés d'or.
static func _rose_tex(pal: Dictionary) -> Texture2D:
	var base: Color = pal["accent"]
	var key: String = "rosace" + base.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n: int = 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var stone: Color = (pal["floor"] as Color).lightened(0.15)
	var gold := Color(0.86, 0.68, 0.30)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = (float(x) - 63.5) / 63.5
			var dy: float = (float(y) - 63.5) / 63.5
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var c := Color(0, 0, 0, 0)
			if r < 1.0:
				c = stone
				var petal: float = absf(cos(ang * 4.0))
				if r < 0.78 and r > 0.2 and r < 0.2 + 0.58 * petal:
					c = base.darkened(0.1)
				if absf(r - 0.95) < 0.035 or absf(r - 0.8) < 0.025 or absf(r - 0.2) < 0.03:
					c = gold
				if r < 0.12:
					c = gold.lightened(0.15)
				c.a = 0.92 if r < 0.97 else 0.92 * (1.0 - r) / 0.03
			img.set_pixel(x, y, c)
	return _finish(img, key)


# ── Pièces voisines (V551) ───────────────────────────────────────────────────────────────────────────────
# La salle n'est pas seule : on voit l'étage du château « en coupe », comme sur un plan de donjon. Derrière les
# murs du fond, des pièces voisines (leurs sols, leurs cloisons pleine hauteur, leurs portes, leurs meubles) ;
# devant, la grande salle se ferme par des murets coupés bas (on voit par-dessus) et d'autres pièces s'ouvrent
# au-delà, jusqu'au bord de l'écran. Les pièces voisines sont un ton plus sombres : l'œil reste sur le combat.

const ROOMS_FRONT := 6.5          # les murets de la grande salle, à 6,5 m devant le plateau
const ROOM_D := 10.0              # profondeur des pièces voisines (m)
const CUT_H := 0.7                # hauteur des murs « coupés » de l'avant (m)
const VOISIN := 0.62              # assombrissement des pièces voisines
## Thèmes des pièces voisines (tirés au sort, toujours les mêmes pour une salle donnée).
const THEMES := ["bibliotheque", "dortoir", "reserve", "armurerie", "cuisine", "chapelle"]


static func _neighbours(root: Node3D, pal: Dictionary, kind: String, lo: float, span: float, throne_x: float,
		rng: RandomNumberGenerator) -> void:
	var nb := Node3D.new()
	nb.name = "PiecesVoisines"
	nb.set_meta("piece", "PiecesVoisines")
	root.add_child(nb)
	var a: float = lo - WALL_T                  # dos des murs du fond
	var F: float = span + ROOMS_FRONT          # murets de l'avant
	var stone: Texture2D = _stone_tex(pal)
	var far_n: float = 46.0                     # au-delà, hors cadre
	# ── derrière le mur du fond (z < a) et derrière le mur de gauche (x < a) ──
	var back_z: float = a - ROOM_D
	var back_x: float = a - ROOM_D
	_room_floor(nb, pal, Rect2(back_x - ROOM_D, back_z - ROOM_D, far_n - back_x + ROOM_D, a - back_z + ROOM_D), false)
	_room_floor(nb, pal, Rect2(back_x - ROOM_D, a, a - back_x + ROOM_D, far_n - a), false)
	# cloisons parallèles (pleine hauteur) au fond des pièces voisines, avec portes
	_partition(nb, stone, Vector2(back_x - ROOM_D, back_z - WALL_T), Vector2(far_n, back_z), WALL_H, [throne_x - 6.0, span + 6.0])
	_partition(nb, stone, Vector2(back_x - WALL_T, back_z), Vector2(back_x, far_n), WALL_H, [span * 0.3, span + 8.0])
	# cloisons transversales qui découpent les pièces
	var cuts_x: Array = [-1.0, span * 0.5 + 4.2, span + 9.0]
	for cx: float in cuts_x:
		_partition(nb, stone, Vector2(cx - WALL_T * 0.5, back_z), Vector2(cx + WALL_T * 0.5, a), WALL_H, [(back_z + a) * 0.5])
	var cuts_z: Array = [span * 0.5, span + 9.0]
	for cz: float in cuts_z:
		_partition(nb, stone, Vector2(back_x, cz - WALL_T * 0.5), Vector2(a, cz + WALL_T * 0.5), WALL_H, [(back_x + a) * 0.5])
	_partition(nb, stone, Vector2(back_x - WALL_T, back_z - WALL_T), Vector2(a, a), WALL_H, [])     # bloc d'angle
	# meubles des pièces du fond (dans la partie qu'on voit par-dessus les murs)
	var themes: Array = THEMES.duplicate()
	_shuffle(themes, rng)
	var ti: int = 0
	var back_rooms: Array = [
		Rect2(-1.0, back_z, span * 0.5 + 5.2, a - back_z), Rect2(span * 0.5 + 4.2, back_z, span * 0.5 + 4.8, a - back_z),
		Rect2(back_x, -1.0, a - back_x, span * 0.5 + 1.0), Rect2(back_x, span * 0.5, a - back_x, span * 0.5 + 9.0),
	]
	for r: Rect2 in back_rooms:
		_furnish(nb, pal, String(themes[ti % themes.size()]), r, true, rng)
		_torch(nb, Vector3(r.get_center().x, 0.0, back_z + 0.02) if r.size.x > r.size.y else Vector3(back_x + 0.02, 0.0, r.get_center().y),
			r.size.x > r.size.y, rng)
		ti += 1
	# ── devant : murets coupés de la grande salle, pièces au-delà ──
	var cut: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).darkened(0.05), "kind": pal["kind"], "moss": pal["moss"]})
	_partition(nb, cut, Vector2(lo - 2.0, F), Vector2(F + WALL_T, F + WALL_T), CUT_H, [throne_x, span * 0.15])
	_partition(nb, cut, Vector2(F, lo - 2.0), Vector2(F + WALL_T, F), CUT_H, [span * 0.5, span + 3.0])
	# murs coupés qui prolongent les murs du fond vers l'avant, et cloisons des pièces de devant
	var F2: float = F + WALL_T + ROOM_D
	_partition(nb, cut, Vector2(lo - 2.0, F2), Vector2(F2 + WALL_T, F2 + WALL_T), CUT_H, [throne_x - 3.0])
	_partition(nb, cut, Vector2(F2, lo - 2.0), Vector2(F2 + WALL_T, F2), CUT_H, [span * 0.6])
	for cx2: float in [span * 0.5 - 2.2, span + 2.0]:
		_partition(nb, cut, Vector2(cx2, F + WALL_T), Vector2(cx2 + WALL_T, F2), CUT_H, [(F + F2) * 0.5])
	for cz2: float in [span * 0.5 + 1.5]:
		_partition(nb, cut, Vector2(F + WALL_T, cz2), Vector2(F2, cz2 + WALL_T), CUT_H, [(F + F2) * 0.5])
	var front_rooms: Array = [
		Rect2(lo - 2.0, F + WALL_T, span * 0.5 - 2.2 - lo + 2.0, ROOM_D),
		Rect2(span * 0.5 - 2.2 + WALL_T, F + WALL_T, span * 0.5 + 4.2 - WALL_T, ROOM_D),
		Rect2(F + WALL_T, lo - 2.0, ROOM_D, span * 0.5 + 1.5 - lo + 2.0),
		Rect2(F + WALL_T, span * 0.5 + 1.5 + WALL_T, ROOM_D, F - span * 0.5 - 1.5 - WALL_T),
		Rect2(F + WALL_T, F + WALL_T, ROOM_D, ROOM_D),
	]
	for r2: Rect2 in front_rooms:
		var wood_floor: bool = rng.randf() < 0.5
		_room_floor(nb, pal, r2, wood_floor)
		_furnish(nb, pal, String(themes[ti % themes.size()]), r2, false, rng)
		ti += 1


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t


## Sol d'une pièce voisine : dalles (ou parquet) un ton plus sombres que la grande salle.
static func _room_floor(parent: Node3D, pal: Dictionary, r: Rect2, wood: bool) -> void:
	var tex: Texture2D = _wood_tex(pal) if wood else _floor_tex(pal)
	var rep: Vector2 = Vector2(r.size.x / 2.0, r.size.y / 2.0) if wood else Vector2(r.size.x / (IsoGridView.STEP * 2.0), r.size.y / (IsoGridView.STEP * 2.0))
	var m: StandardMaterial3D = _mat(tex, VOISIN * (0.85 if wood else 1.0), rep)
	var f := _face(parent, Vector3(r.get_center().x, 0.003 if wood else -0.004, r.get_center().y), r.size.x, r.size.y, "up", m)
	f.name = "SolVoisin"


## Cloison droite (le long de x ou de z selon sa forme) de a à b, hauteur h, avec des portes (centres) :
## ouverture de 1,8 m ; pleine hauteur → embrasure sombre et linteau, mur coupé → simple passage.
static func _partition(parent: Node3D, tex: Texture2D, a: Vector2, b: Vector2, h: float, doors: Array) -> void:
	var along_x: bool = (b.x - a.x) >= (b.y - a.y)
	var t0: float = a.x if along_x else a.y
	var t1: float = b.x if along_x else b.y
	var gaps: Array = []
	for dc: float in doors:
		if dc > t0 + 1.2 and dc < t1 - 1.2:
			gaps.append(Vector2(dc - 0.9, dc + 0.9))
	gaps.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var cur: float = t0
	var segs: Array = []
	for g: Vector2 in gaps:
		segs.append(Vector2(cur, g.x))
		cur = g.y
	segs.append(Vector2(cur, t1))
	for sg: Vector2 in segs:
		if sg.y - sg.x < 0.05:
			continue
		var lo3: Vector3 = Vector3(sg.x, 0.0, a.y) if along_x else Vector3(a.x, 0.0, sg.x)
		var hi3: Vector3 = Vector3(sg.y, h, b.y) if along_x else Vector3(b.x, h, sg.y)
		var bl := _block(parent, lo3, hi3, tex, 2.0, "Cloison")
		bl.set_meta("piece", "Cloison")
		if h < 1.5:
			# mur coupé : la tranche se lit plus sombre
			var top := bl.get_child(2) as MeshInstance3D
			if top != null:
				(top.material_override as StandardMaterial3D).albedo_color = Color(0.55, 0.52, 0.5)
	if h >= 1.5:
		for g2: Vector2 in gaps:
			var dh: float = 2.6
			var lo4: Vector3 = Vector3(g2.x, dh, a.y) if along_x else Vector3(a.x, dh, g2.x)
			var hi4: Vector3 = Vector3(g2.y, h, b.y) if along_x else Vector3(b.x, h, g2.y)
			_block(parent, lo4, hi4, tex, 2.0, "Linteau")
			var dark := StandardMaterial3D.new()
			dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dark.albedo_color = Color(0.04, 0.035, 0.03)
			var mid: float = (g2.x + g2.y) * 0.5
			if along_x:
				_face(parent, Vector3(mid, dh * 0.5, a.y + 0.02), 1.8, dh, "+z", dark).name = "Passage"
			else:
				_face(parent, Vector3(a.x + 0.02, dh * 0.5, mid), 1.8, dh, "+x", dark).name = "Passage"


## Meuble une pièce voisine selon son thème. `back` : pièce du fond (on n'en voit que la partie éloignée des
## murs de la grande salle : les meubles s'y rangent contre la cloison du fond).
static func _furnish(parent: Node3D, pal: Dictionary, theme: String, r: Rect2, back: bool, rng: RandomNumberGenerator) -> void:
	var nat: String = String(pal.get("nat", ""))
	var spots: Array[Vector3] = []
	var inset: float = 1.1
	var n_spots: int = 5
	for i: int in range(n_spots):
		var u: float = (float(i) + 0.5) / float(n_spots)
		var p: Vector3
		if back:
			# contre la cloison du fond de la pièce (la plus éloignée de la grande salle)
			if r.size.x >= r.size.y:
				p = Vector3(r.position.x + inset + u * (r.size.x - 2.0 * inset), 0.0, r.position.y + inset + rng.randf_range(0.0, 1.6))
			else:
				p = Vector3(r.position.x + inset + rng.randf_range(0.0, 1.6), 0.0, r.position.y + inset + u * (r.size.y - 2.0 * inset))
		else:
			p = Vector3(r.position.x + inset + rng.randf() * (r.size.x - 2.0 * inset), 0.0, r.position.y + inset + rng.randf() * (r.size.y - 2.0 * inset))
		spots.append(p)
	var rug: bool = theme in ["bibliotheque", "dortoir", "chapelle"]
	if rug:
		var rm: StandardMaterial3D = _mat(_cloth_tex(pal, true), 0.7, Vector2(1.0, 1.0))
		var rugw: float = minf(r.size.x, r.size.y) * 0.5
		_face(parent, Vector3(r.get_center().x, 0.008, r.get_center().y), rugw, rugw * 1.4, "up", rm).name = "Tapis"
	for k: int in range(spots.size()):
		var p2: Vector3 = spots[k]
		match theme:
			"bibliotheque":
				if k % 2 == 0:
					_bookshelf(parent, pal, p2, r.size.x >= r.size.y)
				else:
					_prop_at(parent, nat, ["sal_bibliotheque", "acc_table", "lanterne"], p2, 1.2, rng)
			"dortoir":
				if k % 2 == 0:
					_bed(parent, pal, p2, r.size.x >= r.size.y)
				else:
					_prop_at(parent, nat, ["sal_coffre", "acc_caisses", "acc_sacs"], p2, 1.0, rng)
			"reserve":
				_prop_at(parent, nat, ["acc_tonneaux", "acc_caisses", "acc_sacs", "acc_caisse_ouverte", "sal_reserve"], p2, 1.3, rng)
			"armurerie":
				if k % 2 == 0:
					_rack(parent, pal, p2, r.size.x >= r.size.y)
				else:
					_prop_at(parent, nat, ["sal_armure", "sal_ratelier", "statue", "acc_caisses"], p2, 1.2, rng)
			"cuisine":
				if k == 0:
					_hearth(parent, pal, p2, rng)
				else:
					_prop_at(parent, nat, ["acc_table", "acc_tonneaux", "acc_sacs", "acc_banc"], p2, 1.2, rng)
			_:
				if k == 0:
					_prop_at(parent, nat, ["sal_autel", "statue", "pl_statue"], p2, 1.4, rng)
				else:
					_prop_at(parent, nat, ["acc_banc", "lanterne", "sal_brasero"], p2, 1.1, rng)


## Pose un accessoire des planches de la Nation (le premier rôle disponible au hasard parmi `roles`).
static func _prop_at(parent: Node3D, nat: String, roles: Array, pos: Vector3, width: float, rng: RandomNumberGenerator) -> void:
	if nat == "":
		return
	var pool: Array[String] = []
	for role: String in roles:
		if ResourceLoader.exists(AdvIsoWorld.decor_path(nat + "/" + role)):
			pool.append(nat + "/" + role)
	if pool.is_empty():
		return
	var card: MeshInstance3D = _card(pool[rng.randi_range(0, pool.size() - 1)], width * rng.randf_range(0.85, 1.1))
	if card != null:
		card.position = pos
		parent.add_child(card)


## Dos de livres de couleurs, sur trois rayons.
static func _books_tex() -> Texture2D:
	if _tex_cache.has("livres"):
		return _tex_cache["livres"]
	var w: int = 64
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var cols: Array = [Color(0.55, 0.15, 0.12), Color(0.15, 0.30, 0.50), Color(0.20, 0.42, 0.20), Color(0.60, 0.45, 0.15), Color(0.35, 0.20, 0.40)]
	for y: int in range(h):
		var shelf: bool = y % 21 < 3
		for x: int in range(w):
			var c: Color
			if shelf or x < 2 or x > w - 3:
				c = Color(0.30, 0.19, 0.10)
			else:
				var book: int = (x + (y / 21) * 3) / 5
				c = (cols[book % cols.size()] as Color) * (0.85 + 0.3 * _noise(book, y / 21, 151))
				if x % 5 == 0:
					c = c.darkened(0.5)
				if y % 21 == 8:
					c = c.lightened(0.35)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return _finish(img, "livres")


static func _bookshelf(parent: Node3D, pal: Dictionary, p: Vector3, along_x: bool) -> void:
	var w: float = 1.6
	var d: float = 0.45
	var lo3: Vector3 = p - (Vector3(w * 0.5, 0.0, d * 0.5) if along_x else Vector3(d * 0.5, 0.0, w * 0.5))
	var hi3: Vector3 = p + (Vector3(w * 0.5, 2.2, d * 0.5) if along_x else Vector3(d * 0.5, 2.2, w * 0.5))
	var b := _block(parent, lo3, hi3, _wood_tex(pal), 2.0, "Bibliotheque")
	var bm: StandardMaterial3D = _mat(_books_tex(), 0.9, Vector2.ONE)
	if along_x:
		_face(b, Vector3(p.x, 1.1, hi3.z + 0.01), w - 0.12, 2.05, "+z", bm)
	else:
		_face(b, Vector3(hi3.x + 0.01, 1.1, p.z), w - 0.12, 2.05, "+x", bm)


static func _bed(parent: Node3D, pal: Dictionary, p: Vector3, along_x: bool) -> void:
	var l: float = 2.0
	var w: float = 1.0
	var ext: Vector3 = Vector3(w * 0.5, 0.0, l * 0.5) if along_x else Vector3(l * 0.5, 0.0, w * 0.5)
	var bed := Node3D.new()
	bed.name = "Lit"
	parent.add_child(bed)
	_block(bed, p - ext, p + ext + Vector3(0, 0.45, 0), _wood_tex(pal), 1.0)
	_block(bed, p - ext + Vector3(0.05, 0.45, 0.05), p + ext + Vector3(-0.05, 0.6, -0.05), _solid_tex((pal["accent"] as Color).darkened(0.25)), 1.0)
	var pil: Vector3 = (p - ext + Vector3(0.1, 0.6, 0.1))
	var pil2: Vector3 = pil + (Vector3(w - 0.2, 0.14, 0.45) if along_x else Vector3(0.45, 0.14, w - 0.2))
	_block(bed, pil, pil2, _solid_tex(Color(0.92, 0.9, 0.84)), 1.0)


static func _rack(parent: Node3D, pal: Dictionary, p: Vector3, along_x: bool) -> void:
	var w: float = 1.4
	var rk := Node3D.new()
	rk.name = "Ratelier"
	parent.add_child(rk)
	var wood: Texture2D = _wood_tex(pal)
	var steel: Texture2D = _solid_tex(Color(0.72, 0.74, 0.78))
	var ax: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var bx: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	for s: float in [-0.5, 0.5]:
		var c: Vector3 = p + ax * s * w
		_block(rk, c - ax * 0.05 - bx * 0.05, c + ax * 0.05 + bx * 0.05 + Vector3(0, 1.6, 0), wood, 1.0)
	_block(rk, p - ax * w * 0.55 - bx * 0.05 + Vector3(0, 1.3, 0), p + ax * w * 0.55 + bx * 0.05 + Vector3(0, 1.4, 0), wood, 1.0)
	for k: int in range(4):
		var c2: Vector3 = p + ax * (-0.45 + 0.3 * float(k)) * w + bx * 0.08
		_block(rk, c2 - ax * 0.03 + Vector3(0, 0.1, 0), c2 + ax * 0.03 + bx * 0.03 + Vector3(0, 1.75, 0), steel, 1.0)


static func _hearth(parent: Node3D, pal: Dictionary, p: Vector3, rng: RandomNumberGenerator) -> void:
	var h := Node3D.new()
	h.name = "Foyer"
	parent.add_child(h)
	var st: Texture2D = _stone_tex({"stone": (pal["stone"] as Color).darkened(0.1), "kind": "chateau", "moss": pal["moss"]})
	_block(h, p + Vector3(-0.9, 0.0, -0.6), p + Vector3(0.9, 0.35, 0.6), st, 1.0)
	_block(h, p + Vector3(-0.45, 0.35, -0.45), p + Vector3(0.45, 0.85, 0.45), _solid_tex(Color(0.18, 0.17, 0.17)), 1.0)
	_flame(h, p + Vector3(0.0, 0.75, 0.55), 0.9, rng)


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
