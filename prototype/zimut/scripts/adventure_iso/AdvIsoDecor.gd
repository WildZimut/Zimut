class_name AdvIsoDecor
extends RefCounted
## AdvIsoDecor.gd — les salles de donjon propres à chaque Nation (V553).
##
## Chaque Nation a ses quatre salles (Vestibule, Galerie, Sanctuaire intérieur, Salle du Gardien) : forge et
## volcan au Brasier, aquarium et fonds marins aux Marées, atelier et cœur mécanique aux Rouages… Une salle est
## décrite par une FICHE (SPECS) : matière des murs et du sol, éléments verticaux, bandeau haut, objets accrochés
## aux murs, accessoires des marges, suspensions, effets au sol (lave, brume, bulles…), meubles posés sur le
## plateau (obstacles) et ambiance (fond, voile d'ombre). AdvIsoPiece pose le cadre (murs, sol, silhouettes de
## devant, géométrie de combat) ; ce fichier habille la pièce d'après sa fiche.
##
## Tout est dessiné par le code (textures procédurales aux couleurs de la Nation) ; les accessoires des planches
## de la Nation (caisses, tonneaux, statues…) sont utilisés quand ils existent.

## Salles de chaque Nation : [Vestibule, Galerie, Sanctuaire intérieur, Salle du Gardien].
const NATION_ROOMS := {
	"Forêt": ["serre", "bibliotheque", "trone", "arbre_ancien"],
	"Brasier": ["forge", "cachot", "trone", "volcan"],
	"Brumes": ["apothicaire", "crypte", "bibliotheque", "marais"],
	"Montagne": ["mine", "forge", "trone", "glacier"],
	"Vents": ["voliere", "observatoire", "bibliotheque", "sommet"],
	"Ombres": ["cachot", "crypte", "rituel", "sanctuaire_ombre"],
	"Désert": ["tresor", "bibliotheque", "tombeau", "temple_solaire"],
	"Marées": ["aquarium", "entrepot", "cachot", "fonds_marins"],
	"Cristaux": ["laboratoire", "mine_cristal", "bibliotheque", "geode"],
	"Rouages": ["atelier", "entrepot", "salle_machines", "coeur_mecanique"],
	"Arènes": ["forge", "tresor", "trone", "cachot"],
	"Aimants": ["mine", "atelier", "laboratoire", "salle_machines"],
}

## Fiches des salles habillées ici (trône, cachot et bibliothèque restent dessinés à la main par AdvIsoPiece).
## wall/floor : matière ; posts : éléments verticaux le long des murs ; high : bandeau haut ; items : objets
## accrochés aux murs (en boucle) ; margin : accessoires autour du plateau ; hang : suspensions ; fx : effets
## au sol ou dans l'air ; small/big/square : meubles du plateau (1 case, 2 cases, 2 × 2) ; bg : fond ; fog :
## voile d'ombre du haut des murs ; wall_h : hauteur des murs (bas = ciel ouvert).
const SPECS := {
	"serre": {"wall": "pierre", "floor": "dalles", "posts": "pilier", "high": "verrieres", "items": ["vigne", "pots_mur", "torche", "vigne"],
		"margin": ["plantes", "pots", "plantes", "sacs", "champignons"], "hang": "lanternes", "fx": ["feuilles", "rayons"],
		"small": ["plante_pot", "champignon", "souche"], "big": ["jardiniere"], "square": ["bassin_nenuphars"],
		"bg": Color(0.03, 0.05, 0.03), "fog": Color(0.02, 0.05, 0.02)},
	"arbre_ancien": {"wall": "roche", "floor": "terre", "posts": "racine", "high": "lianes", "items": ["racines", "champignons_mur", "vigne", "racines"],
		"margin": ["champignons", "rochers", "plantes", "champignons"], "hang": "racines", "fx": ["lucioles", "feuilles", "tronc"],
		"small": ["champignon", "souche", "rocher_mousse"], "big": ["tronc_couche"], "square": ["arbre"],
		"bg": Color(0.02, 0.04, 0.02), "fog": Color(0.01, 0.04, 0.02)},
	"forge": {"wall": "pierre", "floor": "dalles", "posts": "etai", "high": "lucarnes", "items": ["forge_murale", "ratelier", "torche", "outils"],
		"margin": ["enclume", "tonneaux", "charbon", "caisses", "brasero"], "hang": "chaines", "fx": ["braises"],
		"small": ["enclume", "chaudron", "brasero", "trempe"], "big": ["etabli"], "square": ["four"],
		"bg": Color(0.05, 0.02, 0.01), "fog": Color(0.06, 0.02, 0.0)},
	"volcan": {"wall": "roche", "floor": "roche", "posts": "", "high": "lave", "items": ["coulee", "obsidienne_mur", "coulee"],
		"margin": ["rochers", "obsidienne", "os", "rochers"], "hang": "", "fx": ["lave", "braises", "rougeoiement"],
		"small": ["obsidienne", "rocher", "brasero"], "big": ["faille"], "square": ["bassin_lave"],
		"bg": Color(0.08, 0.02, 0.0), "fog": Color(0.12, 0.03, 0.0), "tint": Color(0.9, 0.25, 0.05, 0.07)},
	"apothicaire": {"wall": "bois", "floor": "parquet", "posts": "etai", "high": "lucarnes", "items": ["bocaux", "bocaux", "herbes", "torche"],
		"margin": ["chaudron", "jarres", "plantes", "livres", "sacs"], "hang": "herbes", "fx": ["brume"],
		"small": ["chaudron", "pile_bocaux", "plante_pot"], "big": ["table_alchimie"], "square": ["grand_chaudron"],
		"bg": Color(0.03, 0.04, 0.04), "fog": Color(0.03, 0.05, 0.05)},
	"crypte": {"wall": "pierre", "floor": "dalles", "posts": "colonne", "high": "", "items": ["niche", "torche", "niche", "toile"],
		"margin": ["os", "chandelles", "urnes", "chandelles"], "hang": "chaines", "fx": ["brume"],
		"small": ["tombe", "urne", "statue"], "big": ["sarcophage"], "square": ["caveau"],
		"bg": Color(0.02, 0.02, 0.03), "fog": Color(0.02, 0.02, 0.04)},
	"marais": {"wall": "roche", "floor": "terre", "posts": "racine", "high": "lianes", "items": ["racines", "vigne", "champignons_mur"],
		"margin": ["roseaux", "champignons", "rochers", "roseaux"], "hang": "racines", "fx": ["eau_marais", "brume", "lucioles"],
		"small": ["arbre_mort", "roseaux", "rocher_mousse"], "big": ["tronc_couche"], "square": ["mare"],
		"bg": Color(0.02, 0.04, 0.04), "fog": Color(0.05, 0.08, 0.07)},
	"mine": {"wall": "roche", "floor": "terre", "posts": "etai", "high": "", "items": ["minerai", "lanterne", "outils", "minerai"],
		"margin": ["minerai", "caisses", "rochers", "tonneaux"], "hang": "lanternes", "fx": ["rails"],
		"small": ["minerai", "stalagmite", "tonneau"], "big": ["wagonnet"], "square": ["eboulis"],
		"bg": Color(0.03, 0.025, 0.02), "fog": Color(0.02, 0.015, 0.01)},
	"glacier": {"wall": "glace", "floor": "glace", "posts": "", "high": "stalactites", "items": ["glace_mur", "cristaux", "glace_mur"],
		"margin": ["glacons", "rochers", "glacons"], "hang": "", "fx": ["neige", "givre"],
		"small": ["pilier_glace", "statue_gelee", "stalagmite"], "big": ["bloc_glace"], "square": ["lac_gele"],
		"bg": Color(0.03, 0.05, 0.08), "fog": Color(0.05, 0.09, 0.14)},
	"voliere": {"wall": "pierre", "floor": "parquet", "posts": "pilier", "high": "fenetres", "items": ["perchoir", "cage_mur", "banniere", "perchoir"],
		"margin": ["plumes", "sacs", "caisses", "plumes"], "hang": "cages", "fx": ["plumes_vol", "rayons"],
		"small": ["cage_oiseaux", "perchoir_sol", "pile"], "big": ["table_cartes"], "square": ["nid"],
		"bg": Color(0.04, 0.05, 0.07), "fog": Color(0.03, 0.04, 0.06)},
	"observatoire": {"wall": "pierre", "floor": "dalles", "posts": "colonne", "high": "etoiles", "items": ["carte_celeste", "rayonnage", "carte_celeste", "torche"],
		"margin": ["livres", "chandelles", "coffre", "livres"], "hang": "lustre", "fx": ["cercle_astral"],
		"small": ["telescope", "sphere_armillaire", "globe"], "big": ["table_cartes"], "square": ["grand_telescope"],
		"bg": Color(0.02, 0.03, 0.07), "fog": Color(0.02, 0.03, 0.09)},
	"sommet": {"wall": "pierre", "floor": "dalles", "posts": "colonne", "high": "", "items": ["banniere"], "wall_h": 1.3,
		"margin": ["rochers", "plumes", "rochers"], "hang": "", "fx": ["nuages", "plumes_vol", "rayons"],
		"small": ["colonne", "statue", "rocher"], "big": ["muret"], "square": ["autel_vents"],
		"bg": Color(0.42, 0.62, 0.86), "fog": Color(0.55, 0.72, 0.92), "sky": true},
	"rituel": {"wall": "pierre", "floor": "dalles", "posts": "pilier", "high": "vitraux", "items": ["torche", "niche", "banniere", "toile"],
		"margin": ["chandelles", "os", "chandelles", "urnes"], "hang": "chaines", "fx": ["cercle_rituel", "brume"],
		"small": ["obelisque", "brasero", "tombe"], "big": ["autel"], "square": ["pentacle"],
		"bg": Color(0.03, 0.01, 0.05), "fog": Color(0.05, 0.01, 0.08)},
	"sanctuaire_ombre": {"wall": "roche", "floor": "roche", "posts": "cristal", "high": "cristaux", "items": ["faille_mur", "cristaux", "faille_mur"],
		"margin": ["cristaux", "os", "rochers", "chandelles"], "hang": "", "fx": ["brume", "eclats", "cercle_rituel"],
		"small": ["obelisque", "cristal", "rocher"], "big": ["autel"], "square": ["portail_ombre"],
		"bg": Color(0.02, 0.0, 0.04), "fog": Color(0.06, 0.0, 0.1)},
	"tresor": {"wall": "gres", "floor": "dalles", "posts": "pilier", "high": "hieroglyphes", "items": ["torche", "banniere", "ecu", "torche"],
		"margin": ["or", "coffre", "jarres", "or", "urnes"], "hang": "lanternes", "fx": ["pieces"],
		"small": ["tas_or", "coffre", "jarre"], "big": ["sarcophage"], "square": ["montagne_or"],
		"bg": Color(0.05, 0.03, 0.01), "fog": Color(0.06, 0.03, 0.0)},
	"tombeau": {"wall": "gres", "floor": "sable", "posts": "colonne", "high": "hieroglyphes", "items": ["niche", "hieroglyphes", "torche"],
		"margin": ["jarres", "os", "urnes", "chandelles"], "hang": "", "fx": ["sable_vol"],
		"small": ["jarre", "statue", "obelisque"], "big": ["sarcophage"], "square": ["caveau"],
		"bg": Color(0.04, 0.03, 0.01), "fog": Color(0.05, 0.03, 0.01)},
	"temple_solaire": {"wall": "gres", "floor": "sable", "posts": "colonne", "high": "soleil", "items": ["hieroglyphes", "statue_mur", "hieroglyphes"],
		"margin": ["jarres", "or", "plantes", "urnes"], "hang": "", "fx": ["rayons", "sable_vol"],
		"small": ["obelisque", "statue", "jarre"], "big": ["muret"], "square": ["oasis"],
		"bg": Color(0.08, 0.05, 0.02), "fog": Color(0.1, 0.06, 0.02)},
	"aquarium": {"wall": "pierre", "floor": "dalles", "posts": "pilier", "high": "hublots", "items": ["aquarium", "aquarium", "coquillages", "lanterne"],
		"margin": ["coquillages", "filets", "tonneaux", "plantes"], "hang": "lanternes", "fx": ["reflets"],
		"small": ["bocal", "corail", "coquillage"], "big": ["aquarium_sol"], "square": ["bassin"],
		"bg": Color(0.01, 0.03, 0.05), "fog": Color(0.01, 0.04, 0.07)},
	"entrepot": {"wall": "bois", "floor": "parquet", "posts": "etai", "high": "lucarnes", "items": ["cordages", "lanterne", "filet_mur", "outils"],
		"margin": ["tonneaux", "caisses", "sacs", "cordages", "ancre"], "hang": "lanternes", "fx": [],
		"small": ["tonneau", "caisses", "ancre"], "big": ["pile_caisses"], "square": ["chargement"],
		"bg": Color(0.03, 0.025, 0.02), "fog": Color(0.02, 0.015, 0.01)},
	"fonds_marins": {"wall": "corail", "floor": "sable", "posts": "corail", "high": "", "items": ["algues", "coquillages", "algues", "corail_mur"],
		"margin": ["coquillages", "rochers", "algues", "corail"], "hang": "", "fx": ["bulles", "poissons", "rayons", "algues_sol"],
		"small": ["corail", "coquillage", "rocher_algues"], "big": ["epave"], "square": ["grand_coquillage"],
		"bg": Color(0.02, 0.10, 0.18), "fog": Color(0.03, 0.16, 0.28), "tint": Color(0.1, 0.45, 0.7, 0.16)},
	"laboratoire": {"wall": "pierre", "floor": "dalles", "posts": "pilier", "high": "vitraux", "items": ["bocaux", "cristaux", "bocaux", "torche"],
		"margin": ["cristaux", "livres", "jarres", "chandelles"], "hang": "lustre", "fx": ["eclats"],
		"small": ["cristal", "pile_bocaux", "sphere_armillaire"], "big": ["table_alchimie"], "square": ["cuve"],
		"bg": Color(0.03, 0.03, 0.06), "fog": Color(0.03, 0.03, 0.08)},
	"mine_cristal": {"wall": "roche", "floor": "terre", "posts": "etai", "high": "cristaux", "items": ["cristaux", "lanterne", "minerai", "cristaux"],
		"margin": ["cristaux", "caisses", "rochers", "cristaux"], "hang": "lanternes", "fx": ["rails", "eclats"],
		"small": ["cristal", "minerai", "stalagmite"], "big": ["wagonnet"], "square": ["geode_sol"],
		"bg": Color(0.02, 0.02, 0.05), "fog": Color(0.02, 0.02, 0.07)},
	"geode": {"wall": "cristal", "floor": "roche", "posts": "cristal", "high": "cristaux", "items": ["cristaux", "cristaux", "cristaux"],
		"margin": ["cristaux", "rochers", "cristaux"], "hang": "", "fx": ["eclats", "prisme"],
		"small": ["cristal", "cristal", "stalagmite"], "big": ["faille_cristal"], "square": ["geode_sol"],
		"bg": Color(0.03, 0.02, 0.08), "fog": Color(0.06, 0.03, 0.14)},
	"atelier": {"wall": "bois", "floor": "parquet", "posts": "tuyau", "high": "engrenages", "items": ["outils", "tuyaux", "engrenage", "lanterne"],
		"margin": ["engrenages", "caisses", "tonneaux", "outils_sol"], "hang": "lanternes", "fx": ["vapeur"],
		"small": ["engrenage", "chaudiere", "piston"], "big": ["etabli"], "square": ["machine"],
		"bg": Color(0.04, 0.03, 0.02), "fog": Color(0.04, 0.03, 0.01)},
	"salle_machines": {"wall": "metal", "floor": "metal", "posts": "tuyau", "high": "engrenages", "items": ["tuyaux", "jauges", "engrenage", "tuyaux"],
		"margin": ["engrenages", "tonneaux", "charbon", "caisses"], "hang": "chaines", "fx": ["vapeur", "braises"],
		"small": ["chaudiere", "piston", "engrenage"], "big": ["convoyeur"], "square": ["machine"],
		"bg": Color(0.04, 0.03, 0.02), "fog": Color(0.05, 0.03, 0.01)},
	"coeur_mecanique": {"wall": "metal", "floor": "metal", "posts": "tuyau", "high": "grand_rouage", "items": ["tuyaux", "jauges", "tuyaux"],
		"margin": ["engrenages", "charbon", "engrenages"], "hang": "chaines", "fx": ["vapeur", "rougeoiement"],
		"small": ["piston", "engrenage", "chaudiere"], "big": ["convoyeur"], "square": ["coeur"],
		"bg": Color(0.05, 0.03, 0.01), "fog": Color(0.07, 0.04, 0.01)},
}

const HAND_MADE := ["trone", "cachot", "bibliotheque"]


static func theme_for(biome: String, room: int) -> String:
	var rooms: Array = NATION_ROOMS.get(biome, NATION_ROOMS["Forêt"])
	return String(rooms[clampi(room, 1, rooms.size()) - 1])


static func spec(theme: String) -> Dictionary:
	return SPECS.get(theme, {})


static func background(theme: String) -> Color:
	return spec(theme).get("bg", Color(0.02, 0.018, 0.015))


static func fog(theme: String) -> Color:
	return spec(theme).get("fog", Color(0.01, 0.008, 0.006))


static func wall_h(theme: String) -> float:
	return float(spec(theme).get("wall_h", AdvIsoPiece.H))


static func obstacle_kinds(theme: String, size: String) -> Array:
	return spec(theme).get(size, [])


# ── Petits outils ────────────────────────────────────────────────────────────────────────────────────────

static var _lattices: Dictionary = {}


## Grille de valeurs pseudo-aléatoires (period × period), calculée une fois par graine.
static func _lattice(seed: int, period: int) -> PackedFloat32Array:
	var key: int = seed * 4096 + period
	if _lattices.has(key):
		return _lattices[key]
	var arr := PackedFloat32Array()
	arr.resize(period * period)
	for y: int in range(period):
		for x: int in range(period):
			arr[y * period + x] = AdvIsoRoom._noise(x, y, seed)
	_lattices[key] = arr
	return arr


static func _vn(x: float, y: float, seed: int, period: int) -> float:
	var lat: PackedFloat32Array = _lattice(seed, period)
	var xi: int = int(floor(x))
	var yi: int = int(floor(y))
	var fx: float = x - float(xi)
	var fy: float = y - float(yi)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var x0: int = posmod(xi, period)
	var y0: int = posmod(yi, period)
	var x1: int = (x0 + 1) % period
	var y1: int = (y0 + 1) % period
	var a: float = lat[y0 * period + x0]
	var b: float = lat[y0 * period + x1]
	var c: float = lat[y1 * period + x0]
	var d: float = lat[y1 * period + x1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## Bruit fractal tuilable (3 octaves) sur une texture de TEX pixels.
static func _fbm(x: int, y: int, seed: int) -> float:
	var n: float = 0.0
	var amp: float = 0.5
	var cells: int = 4
	for o: int in range(3):
		var s: float = float(AdvIsoRoom.TEX) / float(cells)
		n += amp * _vn(float(x) / s, float(y) / s, seed + o * 17, cells)
		amp *= 0.5
		cells *= 2
	return n / 0.875


static func _cached(key: String) -> Texture2D:
	return AdvIsoRoom._tex_cache.get(key, null)


static func _unlit(c: Color, alpha: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if alpha or c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _tex_mat(tex: Texture2D, tint: Color, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


static func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, sides: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos + Vector3(0, h * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, pos: Vector3, r: float, mat: Material, squash: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3(1.0, squash, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Face plaquée contre un mur (le long de x : face +z ; le long de z : face +x), décalée de `off` vers la pièce.
static func _wall_face(parent: Node3D, pos: Vector3, along_x: bool, w: float, h: float, mat: Material, off: float = 0.03) -> MeshInstance3D:
	var out: Vector3 = Vector3(0, 0, off) if along_x else Vector3(off, 0, 0)
	return AdvIsoRoom._face(parent, pos + out, w, h, "+z" if along_x else "+x", mat)


## Carte verticale tournée vers la caméra (feuilles, poissons, bulles, plumes…).
static func _billboard(parent: Node3D, pos: Vector3, w: float, h: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	var m: StandardMaterial3D = mat.duplicate()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _anim() -> bool:
	return not GfxQuality.low()


static func _sway(n: Node3D, amount: float, period: float, rng: RandomNumberGenerator) -> void:
	if not _anim():
		return
	var tw: Tween = n.create_tween().set_loops()
	tw.tween_property(n, "rotation:z", amount, period * rng.randf_range(0.8, 1.2)).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "rotation:z", -amount, period * rng.randf_range(0.8, 1.2)).set_trans(Tween.TRANS_SINE)


static func _pulse(mi: MeshInstance3D, lo_a: float, hi_a: float, period: float) -> void:
	if not _anim():
		return
	var m: StandardMaterial3D = mi.material_override as StandardMaterial3D
	if m == null:
		return
	var tw: Tween = mi.create_tween().set_loops()
	var c: Color = m.albedo_color
	tw.tween_property(m, "albedo_color:a", hi_a, period).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "albedo_color:a", lo_a, period).set_trans(Tween.TRANS_SINE)
	m.albedo_color = Color(c.r, c.g, c.b, lo_a)


# ── Textures ─────────────────────────────────────────────────────────────────────────────────────────────

## Roche brute : masses claires et sombres, fissures, taches de la couleur d'accent (mousse, givre…).
static func rock_tex(base: Color, accent: Color, seed: int = 31) -> Texture2D:
	var key: String = "roche" + base.to_html(false) + accent.to_html(false) + str(seed)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var v: float = _fbm(x, y, seed)
			var ridge: float = absf(_vn(float(x) / 16.0, float(y) / 16.0, seed + 5, 8) - 0.5)
			var c: Color = base * (0.62 + 0.7 * v)
			if ridge < 0.035:
				c = c.darkened(0.45)                       # fissure
			elif ridge < 0.07:
				c = c.lightened(0.10)                      # arête éclairée
			if _vn(float(x) / 10.0, float(y) / 10.0, seed + 9, 12) > 0.72:
				c = c.lerp(accent, 0.35)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


static func sand_tex(base: Color) -> Texture2D:
	var key: String = "sable" + base.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var ripple: float = sin((float(y) + 6.0 * _vn(float(x) / 32.0, float(y) / 32.0, 3, 4)) * TAU / 16.0)
			var c: Color = base * (0.9 + 0.08 * ripple + 0.12 * (AdvIsoRoom._noise(x, y, 77) - 0.5) + 0.12 * (_fbm(x, y, 41) - 0.5))
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


static func earth_tex(base: Color, moss: Color) -> Texture2D:
	var key: String = "terre" + base.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var v: float = _fbm(x, y, 53)
			var c: Color = base.darkened(0.2) * (0.7 + 0.6 * v)
			if AdvIsoRoom._noise(x / 3, y / 3, 61) > 0.94:
				c = c.lightened(0.3)                        # cailloux
			if _vn(float(x) / 12.0, float(y) / 12.0, 67, 11) > 0.7:
				c = c.lerp(moss, 0.4)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


## Plaques de métal rivetées.
static func metal_tex(base: Color) -> Texture2D:
	var key: String = "metal" + base.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var cell: int = n / 2
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var lx: int = x % cell
			var ly: int = y % cell
			var c: Color = base * (0.85 + 0.15 * _fbm(x, y, 91) + 0.05 * sin(float(x + y) * 0.4))
			var d: int = mini(mini(lx, ly), mini(cell - 1 - lx, cell - 1 - ly))
			if d < 2:
				c = base.darkened(0.6)
			elif d < 4:
				c = c.lightened(0.12) if lx < 4 or ly < 4 else c.darkened(0.15)
			for rv: Vector2i in [Vector2i(7, 7), Vector2i(cell - 8, 7), Vector2i(7, cell - 8), Vector2i(cell - 8, cell - 8)]:
				var dd: float = Vector2(lx - rv.x, ly - rv.y).length()
				if dd < 2.6:
					c = base.lightened(0.35) if dd < 1.4 else base.darkened(0.3)
			if _vn(float(x) / 8.0, float(y) / 8.0, 97, 16) > 0.78:
				c = c.lerp(Color(0.45, 0.25, 0.12), 0.35)       # rouille
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


static func planks_tex(base: Color) -> Texture2D:
	return AdvIsoRoom._wood_tex({"wood": base, "stone": base, "floor": base, "accent": base, "moss": base, "kind": "chateau"})


static func ice_tex(base: Color) -> Texture2D:
	var key: String = "glace" + base.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var v: float = _fbm(x, y, 113)
			var streak: float = absf(_vn(float(x + y) / 20.0, float(x - y) / 40.0, 117, 64) - 0.5)
			var c: Color = base.lerp(Color(0.8, 0.92, 1.0), 0.1 + 0.3 * v) * (0.85 + 0.2 * v)
			if streak < 0.03:
				c = c.lightened(0.4)
			elif absf(v - 0.5) < 0.02:
				c = c.darkened(0.25)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


## Étagère de bocaux colorés (apothicaire, laboratoire).
static func jars_tex() -> Texture2D:
	if AdvIsoRoom._tex_cache.has("bocaux"):
		return _cached("bocaux")
	var w: int = 64
	var img := Image.create(w, w, false, Image.FORMAT_RGB8)
	var cols: Array = [Color(0.3, 0.7, 0.35), Color(0.75, 0.3, 0.6), Color(0.3, 0.55, 0.85), Color(0.85, 0.65, 0.2), Color(0.85, 0.3, 0.25)]
	for y: int in range(w):
		var row: int = y / 21
		var ly: int = y % 21
		for x: int in range(w):
			var c := Color(0.12, 0.08, 0.05)
			if ly < 3 or x < 2 or x > w - 3:
				c = Color(0.32, 0.2, 0.11)
			else:
				var jar: int = (x + row * 5) / 10
				var lx: int = (x + row * 5) % 10
				var hgt: int = 8 + int(AdvIsoRoom._noise(jar, row, 5) * 8.0)
				if lx >= 2 and lx <= 8 and ly >= 21 - hgt and ly < 20:
					var col: Color = cols[(jar + row * 2) % cols.size()]
					c = col if ly > 21 - hgt + 3 else Color(0.8, 0.85, 0.85) * 0.7
					if lx == 3:
						c = c.lightened(0.45)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, "bocaux")


static func hiero_tex(base: Color) -> Texture2D:
	var key: String = "hiero" + base.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var n: int = AdvIsoRoom.TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		var band: int = y / 32
		var ly: int = y % 32
		for x: int in range(n):
			var c: Color = base * (0.88 + 0.18 * _fbm(x, y, 131))
			if ly < 2:
				c = base.darkened(0.45)
			else:
				var gx: int = x / 16
				var lx: int = x % 16
				var g: float = AdvIsoRoom._noise(gx, band, 137)
				var gy: int = ly - 6
				var carve: bool = false
				if gy >= 0 and gy < 20 and lx >= 3 and lx < 13:
					if g < 0.25:
						carve = Vector2(lx - 8, gy - 6).length() < 3.5 or (lx == 8 and gy > 6)      # ankh-ish
					elif g < 0.5:
						carve = (gy > 12 and lx > 4) or (lx == 5 and gy > 2)                             # oiseau stylisé
					elif g < 0.75:
						carve = absi(lx - 8) + absi(gy - 10) == 5 or absi(lx - 8) + absi(gy - 10) == 2   # œil / losange
					else:
						carve = gy % 6 < 2 and lx > 4 and lx < 12
				if carve:
					c = base.darkened(0.5)
				if (band + gx) % 5 == 0 and not carve and ly > 3 and _vn(float(x) / 4.0, float(y) / 4.0, 139, 32) > 0.75:
					c = c.lerp(Color(0.2, 0.45, 0.55), 0.35)                                          # peinture passée
			c.a = 1.0
			img.set_pixel(x, y, c)
	return AdvIsoRoom._finish(img, key)


static func _alpha_tex(key: String, w: int, h: int, painter: Callable) -> Texture2D:
	if AdvIsoRoom._tex_cache.has(key):
		return _cached(key)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	painter.call(img)
	var t := ImageTexture.create_from_image(img)
	AdvIsoRoom._tex_cache[key] = t
	return t


static func fish_tex() -> Texture2D:
	return _alpha_tex("poisson", 32, 16, func(img: Image) -> void:
		for y: int in range(16):
			for x: int in range(32):
				var dx: float = (float(x) - 14.0) / 11.0
				var dy: float = (float(y) - 8.0) / 5.0
				if dx * dx + dy * dy < 1.0:
					var c := Color(1, 1, 1, 1) if y < 9 else Color(0.8, 0.8, 0.85, 1)
					if x > 20 and x < 22:
						c = Color(0.1, 0.1, 0.1, 1) if absi(y - 7) < 2 else c
					img.set_pixel(x, y, c)
				elif x < 6 and absi(y - 8) < (6 - x) + 1:
					img.set_pixel(x, y, Color(0.9, 0.9, 0.95, 1)))


static func leaf_tex() -> Texture2D:
	return _alpha_tex("feuille", 16, 16, func(img: Image) -> void:
		for y: int in range(16):
			for x: int in range(16):
				var dx: float = (float(x) - 7.5) / 3.5
				var dy: float = (float(y) - 7.5) / 7.0
				if dx * dx + dy * dy < 1.0:
					img.set_pixel(x, y, Color(1, 1, 1, 1) if x != 7 else Color(0.7, 0.7, 0.7, 1)))


## Liane : feuilles le long d'une tige qui serpente.
static func vine_tex() -> Texture2D:
	return _alpha_tex("liane", 32, 128, func(img: Image) -> void:
		for y: int in range(128):
			var cx: int = 16 + int(sin(float(y) * 0.12) * 5.0)
			for x: int in range(cx - 1, cx + 2):
				img.set_pixel(x, y, Color(0.25, 0.35, 0.15, 1))
			if y % 9 == 0:
				var side: int = 1 if (y / 9) % 2 == 0 else -1
				for ly: int in range(-3, 4):
					for lx: int in range(0, 8):
						var px: int = cx + side * lx
						var py: int = y + ly
						if px >= 0 and px < 32 and py >= 0 and py < 128 and absi(ly) <= 3 - lx / 3:
							img.set_pixel(px, py, Color(0.35, 0.62, 0.22, 1).lightened(0.15 * float(lx % 2))))


static func seaweed_tex() -> Texture2D:
	return _alpha_tex("algue", 24, 128, func(img: Image) -> void:
		for y: int in range(128):
			var cx: float = 12.0 + sin(float(y) * 0.09) * 5.0
			var wdt: float = 2.0 + 3.0 * (1.0 - float(y) / 128.0) * absf(sin(float(y) * 0.3))
			for x: int in range(24):
				if absf(float(x) - cx) < wdt:
					img.set_pixel(x, y, Color(0.3, 0.6, 0.3, 1).lightened(0.2 * float(x % 3 == 0))))


static func gear_tex() -> Texture2D:
	return _alpha_tex("engrenage", 128, 128, func(img: Image) -> void:
		for y: int in range(128):
			for x: int in range(128):
				var d := Vector2(float(x) - 63.5, float(y) - 63.5)
				var r: float = d.length()
				var ang: float = atan2(d.y, d.x)
				var tooth: bool = fposmod(ang * 12.0 / TAU, 1.0) < 0.5
				var outer: float = 62.0 if tooth else 52.0
				if r < outer and r > 10.0:
					var c := Color(1, 1, 1, 1)
					if r > 24.0 and r < 44.0 and fposmod(ang * 6.0 / TAU, 1.0) < 0.62:
						continue                                       # ajours entre les rayons
					if r < 16.0 or (r > 44.0 and r < 48.0):
						c = Color(0.75, 0.75, 0.75, 1)
					if d.x + d.y < -20.0:
						c = c.lightened(0.1)
					img.set_pixel(x, y, c))


static func rune_tex() -> Texture2D:
	return _alpha_tex("rune", 128, 128, func(img: Image) -> void:
		var pts: Array[Vector2] = []
		for k: int in range(5):
			var a: float = -PI * 0.5 + TAU * float(k) / 5.0
			pts.append(Vector2(cos(a), sin(a)) * 50.0 + Vector2(64, 64))
		for y: int in range(128):
			for x: int in range(128):
				var p := Vector2(float(x), float(y))
				var r: float = (p - Vector2(64, 64)).length()
				var on: bool = absf(r - 58.0) < 1.6 or absf(r - 52.0) < 1.0
				for k2: int in range(5):
					var a2: Vector2 = pts[k2]
					var b2: Vector2 = pts[(k2 + 2) % 5]
					var t: float = clampf((p - a2).dot(b2 - a2) / (b2 - a2).length_squared(), 0.0, 1.0)
					if (a2 + (b2 - a2) * t - p).length() < 1.4:
						on = true
				if r > 52.0 and r < 58.0 and fposmod(atan2(p.y - 64.0, p.x - 64.0) * 16.0 / TAU, 1.0) < 0.12:
					on = true
				if on:
					img.set_pixel(x, y, Color(1, 1, 1, 1)))


static func stars_tex() -> Texture2D:
	if AdvIsoRoom._tex_cache.has("etoiles"):
		return _cached("etoiles")
	var n: int = 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y: int in range(n):
		for x: int in range(n):
			var c := Color(0.05, 0.07, 0.2).lerp(Color(0.14, 0.1, 0.3), _fbm(x, y, 151))
			if AdvIsoRoom._noise(x, y, 157) > 0.985:
				c = Color(1, 0.95, 0.8)
			elif AdvIsoRoom._noise(x, y, 159) > 0.97:
				c = Color(0.6, 0.65, 0.9)
			c.a = 1.0
			img.set_pixel(x, y, c)
	var pts: Array = [Vector2i(20, 30), Vector2i(38, 22), Vector2i(55, 34), Vector2i(70, 28), Vector2i(90, 50), Vector2i(80, 80), Vector2i(60, 95)]
	for i: int in range(pts.size() - 1):
		var a: Vector2 = Vector2(pts[i])
		var b: Vector2 = Vector2(pts[i + 1])
		for k: int in range(40):
			var p: Vector2 = a.lerp(b, float(k) / 39.0)
			img.set_pixel(int(p.x), int(p.y), Color(0.75, 0.7, 0.45))
	for pt: Vector2i in pts:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				img.set_pixel(pt.x + dx, pt.y + dy, Color(1, 0.95, 0.7))
	return AdvIsoRoom._finish(img, "etoiles")


static func puff_tex() -> Texture2D:
	return AdvIsoRoom._glow_tex()


# ── Matières des murs et du sol ──────────────────────────────────────────────────────────────────────────

static func wall_tex(style: String, pal: Dictionary) -> Texture2D:
	var stone: Color = pal["stone"]
	match style:
		"roche": return rock_tex(stone.darkened(0.1), pal["moss"])
		"bois": return planks_tex((pal["wood"] as Color).lightened(0.1))
		"metal": return metal_tex(stone.lerp(Color(0.45, 0.42, 0.4), 0.5))
		"glace": return ice_tex(Color(0.38, 0.52, 0.68))
		"corail": return rock_tex(Color(0.35, 0.45, 0.5), Color(0.85, 0.45, 0.45), 37)
		"cristal": return rock_tex(Color(0.3, 0.25, 0.42), (pal["accent"] as Color).lightened(0.2), 43)
		"gres": return AdvIsoRoom._stone_tex({"stone": Color(0.78, 0.64, 0.42), "kind": "chateau", "moss": pal["moss"]})
		_: return AdvIsoRoom._stone_tex(pal)


static func floor_tex(style: String, pal: Dictionary) -> Texture2D:
	match style:
		"parquet": return AdvIsoRoom._wood_tex(pal)
		"roche": return rock_tex((pal["floor"] as Color).darkened(0.05), pal["moss"], 47)
		"terre": return earth_tex(Color(0.42, 0.33, 0.24), pal["moss"])
		"sable": return sand_tex(Color(0.80, 0.68, 0.46))
		"metal": return metal_tex((pal["floor"] as Color).lerp(Color(0.4, 0.38, 0.36), 0.5))
		"glace": return ice_tex(Color(0.5, 0.64, 0.78))
		_: return AdvIsoRoom._floor_tex(pal)


## Répétition de la texture du sol (cases : 2 cases par motif pour les dalles, 1,5 m pour les matières).
static func floor_rep(style: String) -> float:
	return 2.0 * IsoGridView.STEP if style in ["dalles", "metal"] else (2.0 if style == "parquet" else 3.0)


# ── Habillage d'une salle d'après sa fiche ───────────────────────────────────────────────────────────────

static func dress(root: Node3D, pal: Dictionary, theme: String, lo: float, span: float, e: float, door_x: float,
		rng: RandomNumberGenerator) -> void:
	var sp: Dictionary = spec(theme)
	var hw: float = wall_h(theme)
	var light: Color = pal.get("window", (pal["accent"] as Color).lerp(Color(1.0, 0.9, 0.7), 0.6))
	var n := Node3D.new()
	n.name = "Habillage"
	n.set_meta("piece", "Habillage")
	root.add_child(n)
	var walls: Texture2D = wall_tex(String(sp.get("wall", "pierre")), pal)
	# éléments verticaux le long des murs
	var posts: String = String(sp.get("posts", ""))
	if posts != "":
		for along_x: bool in [true, false]:
			var t: float = lo + 0.6
			while t < e:
				if not (along_x and absf(t - door_x) < 2.3):
					var p: Vector3 = Vector3(t, 0.0, lo) if along_x else Vector3(lo, 0.0, t)
					_post(n, pal, posts, p, along_x, hw, walls, rng)
				t += 4.6
	# bandeau haut
	var high: String = String(sp.get("high", ""))
	if high != "":
		for along_x2: bool in [true, false]:
			var t2: float = lo + 2.9
			var k: int = 0
			while t2 < e - 0.5:
				var p2: Vector3 = Vector3(t2, 0.0, lo) if along_x2 else Vector3(lo, 0.0, t2)
				_high(n, pal, high, p2, along_x2, k, light, rng)
				t2 += 4.6
				k += 1
	# objets accrochés aux murs, entre les éléments verticaux
	var items: Array = sp.get("items", [])
	var ki: int = 0
	if not items.is_empty():
		for along_x3: bool in [true, false]:
			var t3: float = lo + 2.9
			while t3 < e - 0.6:
				if along_x3 and absf(t3 - door_x) < 2.6:
					t3 += 4.6
					continue
				var p3: Vector3 = Vector3(t3, 0.0, lo) if along_x3 else Vector3(lo, 0.0, t3)
				_item(n, pal, String(items[ki % items.size()]), p3, along_x3, rng)
				ki += 1
				t3 += 4.6
		# deux torches (ou lanternes) encadrent la porte, sauf sous l'eau et au grand air
		if theme != "fonds_marins" and not bool(sp.get("sky", false)):
			_item(n, pal, "lanterne" if "lanterne" in items else "torche", Vector3(door_x - AdvIsoRoom.DOOR_W * 0.5 - 0.7, 0.0, lo), true, rng)
	# accessoires des marges (derrière, sur les côtés et devant le plateau)
	var margin: Array = sp.get("margin", [])
	if not margin.is_empty():
		var spots: Array[Vector3] = []
		var t4: float = 0.8
		while t4 < span + 2.8:
			if absf(t4 - door_x) > 2.0:
				spots.append(Vector3(t4, 0.0, lo + 0.75))
			spots.append(Vector3(lo + 0.75, 0.0, t4))
			t4 += 2.6
		for k4: int in range(5):
			var u: float = (float(k4) + 0.5) / 5.0
			spots.append(Vector3(lo + 0.6 + u * (span + 1.5 - lo), 0.0, span + rng.randf_range(1.3, 3.0)))
			spots.append(Vector3(span + rng.randf_range(1.3, 3.0), 0.0, lo + 0.6 + u * (span + 1.5 - lo)))
		var km: int = 0
		for s: Vector3 in spots:
			if rng.randf() < 0.62:
				# Passe 02 (12) : chaque accessoire de marge est un nœud isolé ; la moitié (par hachage
				# de la position, sans tirage : graines et dispositions inchangées) est destructible
				# par les sorts de zone (AdvIsoPiece.shatter_decor — purement visuel).
				var prop := Node3D.new()
				prop.position = s
				n.add_child(prop)
				_margin(prop, pal, String(margin[km % margin.size()]), Vector3.ZERO, rng)
				if absi(int(s.x * 31.0) + int(s.z * 17.0)) % 2 == 0:
					prop.set_meta("destructible", true)
				km += 1
	# suspensions
	match String(sp.get("hang", "")):
		"lustre":
			AdvIsoPiece._chandelier(n, Vector3(lo + 2.0, 5.6, span * 0.5), rng)
			AdvIsoPiece._chandelier(n, Vector3(span * 0.6, 5.6, lo + 2.0), rng)
		"lanternes":
			for p5: Vector3 in [Vector3(lo + 1.6, 0, span * 0.3), Vector3(lo + 1.6, 0, span * 0.8), Vector3(span * 0.3, 0, lo + 1.6), Vector3(span + 1.2, 0, lo + 1.6)]:
				_hanging_lantern(n, p5 + Vector3(0, 3.4, 0), rng)
		"chaines":
			for p6: Vector3 in [Vector3(lo + 1.2, 6.5, span * 0.25), Vector3(span * 0.4, 6.5, lo + 1.2), Vector3(span + 0.8, 6.5, lo + 1.2)]:
				AdvIsoPiece._chain(n, p6, 3.0, true)
		"cages":
			for p7: Vector3 in [Vector3(lo + 1.5, 4.2, span * 0.35), Vector3(span * 0.55, 4.2, lo + 1.5), Vector3(lo + 1.5, 4.6, span * 0.85)]:
				_bird_cage(n, pal, p7, true, rng)
		"racines":
			for k8: int in range(5):
				var top := Vector3(rng.randf_range(lo + 0.5, span + 2.0), hw, lo + rng.randf_range(0.3, 1.2)) if k8 % 2 == 0 \
					else Vector3(lo + rng.randf_range(0.3, 1.2), hw, rng.randf_range(lo + 0.5, span + 2.0))
				AdvIsoPiece._beam(n, top, top + Vector3(rng.randf_range(-0.5, 0.5), -rng.randf_range(5.0, 8.0), rng.randf_range(-0.3, 0.3)), rng.randf_range(0.12, 0.28), AdvIsoRoom._solid_tex(Color(0.28, 0.2, 0.12)))
		"herbes":
			for k9: int in range(6):
				var hp: Vector3 = Vector3(lo + 0.5, 3.0, lo + 1.5 + float(k9) * 1.6) if k9 % 2 == 0 else Vector3(lo + 1.5 + float(k9) * 1.6, 3.0, lo + 0.5)
				_herb_bunch(n, hp, rng)
		_:
			pass
	# effets
	for fx: String in sp.get("fx", []):
		_fx(n, pal, fx, lo, span, e, hw, light, rng)


# ── Éléments verticaux ───────────────────────────────────────────────────────────────────────────────────

static func _post(n: Node3D, pal: Dictionary, kind: String, p: Vector3, along_x: bool, hw: float, walls: Texture2D, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	match kind:
		"pilier":
			var tex: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.1), "kind": "chateau", "moss": pal["moss"]})
			AdvIsoPiece._box(n, p - side * 0.5 - out * 0.05, p + side * 0.5 + out * 0.5 + Vector3(0, hw, 0), tex)
		"etai":
			AdvIsoPiece._box(n, p - side * 0.25 + out * 0.05, p + side * 0.25 + out * 0.5 + Vector3(0, hw, 0), wood)
			AdvIsoPiece._beam(n, p + out * 0.3 + Vector3(0, 4.6, 0), p + out * 0.3 + side * 1.3 + Vector3(0, 5.8, 0), 0.25, wood, 0.78)
			AdvIsoPiece._beam(n, p + out * 0.3 + Vector3(0, 4.6, 0), p + out * 0.3 - side * 1.3 + Vector3(0, 5.8, 0), 0.25, wood, 0.78)
		"colonne":
			var tex2: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.15), "kind": "chateau", "moss": pal["moss"]})
			if String(pal.get("wall_style", "")) == "gres":
				tex2 = wall_tex("gres", pal)
			AdvIsoPiece._box(n, p - side * 0.55 + out * 0.0, p + side * 0.55 + out * 1.1 + Vector3(0, 0.35, 0), tex2)
			_cyl(n, p + out * 0.55 + Vector3(0, 0.35, 0), 0.42, 0.45, hw, AdvIsoRoom._mat(tex2, 0.88, Vector2(2.0, 6.0)))
		"tuyau":
			var pipe: StandardMaterial3D = AdvIsoRoom._mat(metal_tex(Color(0.55, 0.42, 0.28)), 0.9, Vector2(1.0, 6.0))
			_cyl(n, p + out * 0.35, 0.22, 0.22, hw, pipe)
			for y: float in [1.2, 4.0, 7.0]:
				_cyl(n, p + out * 0.35 + Vector3(0, y, 0), 0.29, 0.29, 0.18, _unlit(Color(0.35, 0.28, 0.2)))
		"cristal":
			_crystal(n, p + out * 0.6, rng.randf_range(3.0, 5.5), 0.5, (pal["accent"] as Color).lightened(0.2), rng)
		"racine":
			var root_tex: Texture2D = AdvIsoRoom._solid_tex(Color(0.30, 0.21, 0.13))
			AdvIsoPiece._beam(n, p + out * 0.4 + Vector3(0, hw, 0), p + out * 1.0 + side * rng.randf_range(-0.8, 0.8) + Vector3(0, 0.0, 0), rng.randf_range(0.4, 0.6), root_tex, 0.9)
			AdvIsoPiece._beam(n, p + out * 0.6 + Vector3(0, 1.5, 0), p + out * 1.6 + side * 0.9 - Vector3(0, 0.1, 0), 0.22, root_tex, 0.85)
		"corail":
			_coral(n, p + out * 0.7, rng.randf_range(2.0, 3.4), rng)
		_:
			pass


# ── Bandeau haut ─────────────────────────────────────────────────────────────────────────────────────────

static func _high(n: Node3D, pal: Dictionary, kind: String, p: Vector3, along_x: bool, k: int, light: Color, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	match kind:
		"fenetres":
			if k % 2 == 0:
				AdvIsoPiece._window(n, pal, p + Vector3(0, 6.4, 0), along_x, 1.6, 3.2, Color(1.0, 0.95, 0.8))
		"verrieres":
			AdvIsoPiece._window(n, pal, p + Vector3(0, 6.6, 0), along_x, 2.2, 3.6, Color(0.85, 1.0, 0.8))
		"vitraux":
			if k % 2 == 1:
				var cols: Array = [Color(0.9, 0.4, 0.6), Color(0.5, 0.5, 1.0), Color(0.6, 0.95, 0.6), (pal["accent"] as Color).lightened(0.3)]
				AdvIsoPiece._window(n, pal, p + Vector3(0, 6.5, 0), along_x, 1.4, 3.0, cols[(k / 2) % cols.size()])
		"lucarnes":
			if k % 2 == 0:
				var w: Vector3 = p + Vector3(0, 5.4, 0)
				_wall_face(n, w, along_x, 1.0, 0.8, _unlit(Color(0.75, 0.8, 0.85)))
				for b: float in [-0.3, 0.0, 0.3]:
					var side: Vector3 = Vector3(b, 0, 0) if along_x else Vector3(0, 0, b)
					AdvIsoPiece._box(n, w + side - Vector3(0.03, 0.4, 0.03), w + side + Vector3(0.03, 0.4, 0.03) + out * 0.08, AdvIsoRoom._solid_tex(Color(0.2, 0.2, 0.2)))
				_wall_face(n, w, along_x, 2.4, 2.0, AdvIsoPiece._glow_mat(Color(0.8, 0.85, 0.9, 0.3)), 0.06)
		"hublots":
			if k % 2 == 0:
				var c: Vector3 = p + Vector3(0, 5.8, 0)
				var ring := _cyl(n, c, 0.85, 0.85, 0.15, _unlit(Color(0.55, 0.42, 0.25)), 16)
				ring.rotation = Vector3(PI * 0.5, 0, 0) if along_x else Vector3(0, 0, PI * 0.5)
				ring.position = c + out * 0.08
				var glass := _cyl(n, c, 0.68, 0.68, 0.17, _unlit(Color(0.2, 0.45, 0.6)), 16)
				glass.rotation = ring.rotation
				glass.position = c + out * 0.09
				_wall_face(n, c, along_x, 3.0, 3.0, AdvIsoPiece._glow_mat(Color(0.3, 0.7, 1.0, 0.35)), 0.2)
				for f: int in range(2):
					var fish := _billboard(n, c + out * 0.3 + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.25, 0.25), 0), 0.3, 0.15, _tex_mat(fish_tex(), Color(1.0, 0.6, 0.2)))
					fish.name = "Poisson"
		"lianes":
			for j: int in range(2):
				var side2: Vector3 = Vector3(rng.randf_range(-1.6, 1.6), 0, 0) if along_x else Vector3(0, 0, rng.randf_range(-1.6, 1.6))
				var vl: float = rng.randf_range(4.0, 8.0)
				var v := _wall_face(n, p + side2 + Vector3(0, AdvIsoPiece.H - vl * 0.5, 0), along_x, 0.6, vl, _tex_mat(vine_tex(), Color(0.9, 1.0, 0.9)), 0.1 + 0.02 * float(j))
				v.name = "Liane"
		"engrenages":
			var g := _wall_gear(n, p + Vector3(0, 6.2 + float(k % 2) * 1.4, 0), along_x, 1.6 + 1.2 * float(k % 3 == 0), Color(0.72, 0.55, 0.3), 9.0 + float(k) * 2.0, k % 2 == 0)
			g.name = "Engrenage"
		"grand_rouage":
			if k == 1:
				_wall_gear(n, p + Vector3(0, 7.0, 0), along_x, 5.5, Color(0.78, 0.58, 0.28), 30.0, along_x)
				_wall_gear(n, p + Vector3(2.4 if along_x else 0, 9.8, 0 if along_x else 2.4), along_x, 3.0, Color(0.6, 0.6, 0.62), 16.0, not along_x)
			else:
				_wall_gear(n, p + Vector3(0, 6.0, 0), along_x, 2.0, Color(0.65, 0.5, 0.3), 10.0, k % 2 == 0)
		"lave":
			var crack := _wall_face(n, p + Vector3(0, 7.0, 0), along_x, 0.35, 6.0, AdvIsoPiece._glow_mat(Color(1.0, 0.45, 0.1, 0.85)), 0.05)
			crack.rotation_degrees.z = rng.randf_range(-15.0, 15.0)
			_pulse(crack, 0.5, 0.95, 1.4)
		"hieroglyphes":
			var hm: StandardMaterial3D = AdvIsoRoom._mat(hiero_tex(Color(0.8, 0.66, 0.44)), 0.95, Vector2(1.5, 1.0))
			_wall_face(n, p + Vector3(0, 5.2, 0), along_x, 4.4, 2.6, hm)
		"cristaux":
			for j2: int in range(3):
				var side3: Vector3 = Vector3(rng.randf_range(-1.5, 1.5), 0, 0) if along_x else Vector3(0, 0, rng.randf_range(-1.5, 1.5))
				_crystal(n, p + side3 + out * 0.3 + Vector3(0, rng.randf_range(4.5, 8.0), 0), rng.randf_range(0.6, 1.4), 0.25, (pal["accent"] as Color).lightened(0.3), rng)
		"stalactites":
			for j3: int in range(3):
				var side4: Vector3 = Vector3(rng.randf_range(-1.8, 1.8), 0, 0) if along_x else Vector3(0, 0, rng.randf_range(-1.8, 1.8))
				var l2: float = rng.randf_range(1.0, 2.6)
				var st := _cyl(n, p + side4 + out * rng.randf_range(0.3, 1.0) + Vector3(0, 9.5 - l2, 0), 0.32, 0.0, l2, _unlit(Color(0.75, 0.88, 0.98)), 6)
				st.name = "Stalactite"
		"etoiles":
			if k == 1:
				var sky: StandardMaterial3D = AdvIsoRoom._mat(stars_tex(), 1.0, Vector2(1.0, 1.0))
				_wall_face(n, p + Vector3(0, 7.2, 0), along_x, 5.0, 4.2, sky)
				_wall_face(n, p + Vector3(0, 7.2, 0), along_x, 7.0, 6.0, AdvIsoPiece._glow_mat(Color(0.4, 0.5, 1.0, 0.3)), 0.06)
		"soleil":
			if k == 1:
				var sun := _wall_face(n, p + Vector3(0, 7.0, 0), along_x, 3.2, 3.2, _tex_mat(gear_tex(), Color(0.95, 0.75, 0.25)))
				sun.name = "Soleil"
				_wall_face(n, p + Vector3(0, 7.0, 0), along_x, 7.0, 7.0, AdvIsoPiece._glow_mat(Color(1.0, 0.8, 0.4, 0.5)), 0.06)
			else:
				var hm2: StandardMaterial3D = AdvIsoRoom._mat(hiero_tex(Color(0.8, 0.66, 0.44)), 0.95, Vector2(1.5, 1.0))
				_wall_face(n, p + Vector3(0, 5.2, 0), along_x, 4.4, 2.6, hm2)
		_:
			pass


static func _wall_gear(n: Node3D, c: Vector3, along_x: bool, size: float, col: Color, period: float, cw: bool) -> MeshInstance3D:
	var holder := Node3D.new()
	holder.position = c + (Vector3(0, 0, 0.1) if along_x else Vector3(0.1, 0, 0))
	if not along_x:
		holder.rotation.y = PI * 0.5
	n.add_child(holder)
	var mi := AdvIsoRoom._face(holder, Vector3.ZERO, size, size, "+z", _tex_mat(gear_tex(), col))
	if _anim():
		var tw: Tween = mi.create_tween().set_loops()
		tw.tween_property(mi, "rotation:z", TAU if cw else -TAU, period).as_relative()
	return mi


# ── Objets accrochés aux murs ────────────────────────────────────────────────────────────────────────────

static func _item(n: Node3D, pal: Dictionary, kind: String, p: Vector3, along_x: bool, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var nat: String = String(pal.get("nat", ""))
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	match kind:
		"torche":
			AdvIsoRoom._torch(n, p + out * 0.02, along_x, rng)
		"banniere":
			AdvIsoRoom._banner(n, pal, p + out * 0.02, along_x)
		"ecu":
			AdvIsoRoom._shield(n, pal, p + out * 0.02 + Vector3(0, 2.6, 0), along_x, 1.0)
		"toile":
			var w := _wall_face(n, p + Vector3(0, 4.2, 0), along_x, 2.4, 2.4, _tex_mat(AdvIsoPiece._web_tex(), Color(1, 1, 1, 0.8)), 0.08)
			w.set_meta("piece", "Toile")
		"lanterne":
			AdvIsoPiece._box(n, p + out * 0.02 + Vector3(-0.04, 2.6, -0.04), p + out * 0.5 + Vector3(0.04, 2.68, 0.04), AdvIsoRoom._solid_tex(Color(0.15, 0.13, 0.12)))
			_hanging_lantern(n, p + out * 0.5 + Vector3(0, 2.6, 0), rng)
		"ratelier":
			AdvIsoRoom._rack(n, pal, p + out * 0.4, along_x)
		"rayonnage":
			AdvIsoPiece._shelf(n, wood, p + out * 0.3, along_x, 1.7, 3.2)
		"bocaux":
			var sh := AdvIsoPiece._box(n, p - side * 0.9 + out * 0.05, p + side * 0.9 + out * 0.5 + Vector3(0, 2.6, 0), wood)
			sh.set_meta("piece", "Bocaux")
			var jm: StandardMaterial3D = AdvIsoRoom._mat(jars_tex(), 0.95 if along_x else 0.8, Vector2(1.0, 1.0))
			_wall_face(n, p + out * 0.5 + Vector3(0, 1.3, 0), along_x, 1.7, 2.4, jm, 0.01)
		"herbes":
			for j: int in range(3):
				_herb_bunch(n, p + side * (float(j) - 1.0) * 0.6 + out * 0.15 + Vector3(0, 2.8, 0), rng)
		"vigne":
			var v := _wall_face(n, p + Vector3(0, 3.0, 0), along_x, 0.9, 6.0, _tex_mat(vine_tex(), Color(1, 1, 1)), 0.06)
			v.name = "Liane"
			v.set_meta("piece", "Liane")
		"pots_mur":
			AdvIsoPiece._box(n, p - side * 1.0 + out * 0.02 + Vector3(0, 1.6, 0), p + side * 1.0 + out * 0.45 + Vector3(0, 1.7, 0), wood)
			for j2: int in range(3):
				_plant_pot(n, pal, p + side * (float(j2) - 1.0) * 0.65 + out * 0.25 + Vector3(0, 1.7, 0), 0.6, rng)
		"forge_murale":
			_wall_forge(n, pal, p, along_x, rng)
		"outils":
			AdvIsoPiece._box(n, p - side * 0.9 + out * 0.02 + Vector3(0, 1.4, 0), p + side * 0.9 + out * 0.08 + Vector3(0, 2.8, 0), wood)
			var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.55, 0.56, 0.6))
			for j3: int in range(4):
				var tp: Vector3 = p + side * (-0.6 + 0.4 * float(j3)) + out * 0.1 + Vector3(0, 1.6, 0)
				AdvIsoPiece._box(n, tp - side * 0.03, tp + side * 0.03 + out * 0.04 + Vector3(0, 0.9, 0), wood)
				AdvIsoPiece._box(n, tp - side * 0.15 + Vector3(0, 0.85, 0), tp + side * 0.15 + out * 0.06 + Vector3(0, 1.05, 0), steel)
		"cellule":
			_wall_face(n, p + Vector3(0, 1.4, 0), along_x, 2.6, 2.8, _unlit(Color(0.03, 0.025, 0.02)))
			for j4: int in range(7):
				var bp: Vector3 = p + side * (-1.15 + float(j4) * 0.38) + out * 0.15
				AdvIsoPiece._box(n, bp - Vector3(0.04, 0, 0.04), bp + Vector3(0.04, 2.8, 0.04), AdvIsoRoom._solid_tex(Color(0.3, 0.29, 0.3)))
		"niche":
			_wall_face(n, p + Vector3(0, 1.5, 0), along_x, 1.6, 3.0, _unlit(Color(0.04, 0.035, 0.03)))
			var frame: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.18), "kind": "chateau", "moss": pal["moss"]})
			AdvIsoPiece._box(n, p - side * 1.0, p - side * 0.8 + out * 0.25 + Vector3(0, 3.2, 0), frame)
			AdvIsoPiece._box(n, p + side * 0.8, p + side * 1.0 + out * 0.25 + Vector3(0, 3.2, 0), frame)
			AdvIsoPiece._box(n, p - side * 1.0 + Vector3(0, 3.0, 0), p + side * 1.0 + out * 0.25 + Vector3(0, 3.4, 0), frame)
			_sarcophagus(n, pal, p + out * 0.35, along_x, true)
		"carte_celeste":
			var sm: StandardMaterial3D = AdvIsoRoom._mat(stars_tex(), 1.0, Vector2.ONE)
			_wall_face(n, p + Vector3(0, 2.5, 0), along_x, 2.0, 2.0, sm, 0.05)
			_wall_face(n, p + Vector3(0, 2.5, 0), along_x, 2.3, 2.3, _unlit(Color(0.55, 0.42, 0.2)), 0.03)
			_wall_face(n, p + Vector3(0, 2.5, 0), along_x, 1.7, 1.7, _tex_mat(rune_tex(), Color(0.9, 0.8, 0.45, 0.7)), 0.07)
		"perchoir":
			AdvIsoPiece._box(n, p + out * 0.02 + Vector3(-0.05, 2.2, -0.05), p + out * 0.9 + Vector3(0.05, 2.28, 0.05) + side * 0.02, wood)
			AdvIsoPiece._beam(n, p + out * 0.8 + Vector3(0, 2.25, 0) - side * 0.5, p + out * 0.8 + side * 0.5 + Vector3(0, 2.25, 0), 0.07, wood)
			_bird(n, pal, p + out * 0.8 + side * rng.randf_range(-0.3, 0.3) + Vector3(0, 2.5, 0), rng)
		"cage_mur":
			AdvIsoPiece._box(n, p + out * 0.02 + Vector3(-0.04, 3.0, -0.04), p + out * 0.7 + Vector3(0.04, 3.08, 0.04), AdvIsoRoom._solid_tex(Color(0.2, 0.18, 0.15)))
			_bird_cage(n, pal, p + out * 0.7 + Vector3(0, 2.9, 0), true, rng)
		"aquarium":
			_aquarium(n, pal, p + out * 0.65, along_x, 2.6, 0.9, 1.6, rng)
		"coquillages":
			for j5: int in range(5):
				var sp2: Vector3 = p + side * rng.randf_range(-1.2, 1.2) + Vector3(0, rng.randf_range(1.0, 3.5), 0)
				var shell := _wall_face(n, sp2, along_x, 0.45, 0.45, _tex_mat(AdvIsoRoom._glow_tex(), [Color(1.0, 0.75, 0.65), Color(0.95, 0.9, 0.8), Color(1.0, 0.55, 0.4)][j5 % 3]), 0.05)
				shell.name = "Coquillage"
			_starfish(n, p + side * 0.4 + Vector3(0, 2.2, 0), along_x)
		"filet_mur":
			var net := _wall_face(n, p + Vector3(0, 2.4, 0), along_x, 2.6, 2.2, _tex_mat(AdvIsoPiece._web_tex(), Color(0.75, 0.62, 0.42)), 0.06)
			net.name = "Filet"
			_wall_face(n, p + Vector3(0.0, 2.4, 0.0), along_x, 2.6, 2.2, _tex_mat(AdvIsoPiece._web_tex(), Color(0.75, 0.62, 0.42)), 0.07).rotation_degrees.z = 90.0
			for j6: int in range(3):
				_sphere(n, p + side * (float(j6) - 1.0) * 0.8 + out * 0.15 + Vector3(0, 3.4, 0), 0.14, _unlit(Color(0.4, 0.6, 0.55)))
		"cordages":
			for j7: int in range(2):
				var cp: Vector3 = p + side * (float(j7) - 0.5) * 1.2 + out * 0.15 + Vector3(0, 2.0, 0)
				var coil := _cyl(n, cp, 0.35, 0.35, 0.12, _unlit(Color(0.68, 0.56, 0.36)), 14)
				coil.rotation = Vector3(PI * 0.5, 0, 0) if along_x else Vector3(0, 0, PI * 0.5)
				coil.position = cp
				_cyl(n, cp, 0.18, 0.18, 0.13, _unlit(Color(0.25, 0.2, 0.15)), 10).rotation = coil.rotation
		"corail_mur":
			_coral(n, p + out * 0.4, rng.randf_range(1.2, 2.0), rng)
		"algues":
			for j8: int in range(3):
				var ap: Vector3 = p + side * rng.randf_range(-1.4, 1.4) + out * rng.randf_range(0.3, 0.8)
				_seaweed(n, ap, rng.randf_range(2.0, 4.0), rng)
		"minerai":
			for j9: int in range(5):
				var mp: Vector3 = p + side * rng.randf_range(-1.3, 1.3) + Vector3(0, rng.randf_range(0.6, 3.5), 0)
				var gem := _wall_face(n, mp, along_x, 0.28, 0.2, _unlit((pal["accent"] as Color).lightened(0.3)), 0.06)
				gem.name = "Minerai"
				_wall_face(n, mp, along_x, 0.9, 0.9, AdvIsoPiece._glow_mat(Color((pal["accent"] as Color).r, (pal["accent"] as Color).g, (pal["accent"] as Color).b, 0.4)), 0.07)
		"cristaux":
			for j10: int in range(3):
				_crystal(n, p + side * rng.randf_range(-1.2, 1.2) + out * 0.4, rng.randf_range(0.8, 2.0), 0.3, (pal["accent"] as Color).lightened(0.25), rng)
		"champignons_mur":
			for j11: int in range(4):
				var cp2: Vector3 = p + side * rng.randf_range(-1.2, 1.2) + out * 0.12 + Vector3(0, rng.randf_range(0.8, 3.0), 0)
				var cap := _sphere(n, cp2 + out * 0.15, rng.randf_range(0.15, 0.28), _unlit(Color(0.5, 0.95, 0.75)), 0.4)
				cap.name = "Champignon"
				_wall_face(n, cp2, along_x, 0.9, 0.9, AdvIsoPiece._glow_mat(Color(0.4, 1.0, 0.7, 0.4)), 0.2)
		"racines":
			var rt: Texture2D = AdvIsoRoom._solid_tex(Color(0.30, 0.21, 0.13))
			for j12: int in range(3):
				var top: Vector3 = p + side * rng.randf_range(-1.5, 1.5) + out * 0.2 + Vector3(0, rng.randf_range(4.0, 7.0), 0)
				AdvIsoPiece._beam(n, top, p + side * rng.randf_range(-2.0, 2.0) + out * rng.randf_range(0.5, 1.2), rng.randf_range(0.12, 0.25), rt, 0.85)
		"coulee":
			var lv := _wall_face(n, p + Vector3(0, 4.5, 0), along_x, 0.8, 9.0, AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.1, 0.95)), 0.05)
			lv.name = "Coulee"
			_pulse(lv, 0.7, 1.0, 0.9)
			_wall_face(n, p + Vector3(0, 4.5, 0), along_x, 3.0, 9.0, AdvIsoPiece._glow_mat(Color(1.0, 0.35, 0.05, 0.35)), 0.06)
			AdvIsoRoom._face(n, p + out * 0.7 + Vector3(0, 0.02, 0), 1.6, 1.4, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.1, 0.9)))
		"obsidienne_mur", "faille_mur":
			var col: Color = Color(0.08, 0.06, 0.1) if kind == "obsidienne_mur" else Color(0.05, 0.0, 0.08)
			for j13: int in range(3):
				_crystal(n, p + side * rng.randf_range(-1.2, 1.2) + out * 0.4, rng.randf_range(1.0, 2.4), 0.35, col, rng, kind == "faille_mur")
			if kind == "faille_mur":
				var rift := _wall_face(n, p + Vector3(0, 3.5, 0), along_x, 0.5, 5.0, AdvIsoPiece._glow_mat(Color(0.6, 0.2, 1.0, 0.9)), 0.05)
				_pulse(rift, 0.4, 0.95, 1.6)
		"glace_mur":
			for j14: int in range(4):
				var gp: Vector3 = p + side * rng.randf_range(-1.6, 1.6) + out * 0.3
				_crystal(n, gp, rng.randf_range(1.0, 3.0), 0.45, Color(0.7, 0.88, 1.0), rng)
		"hieroglyphes":
			var hm: StandardMaterial3D = AdvIsoRoom._mat(hiero_tex(Color(0.8, 0.66, 0.44)), 0.95, Vector2(0.7, 0.7))
			_wall_face(n, p + Vector3(0, 1.8, 0), along_x, 2.4, 2.4, hm, 0.05)
		"statue_mur":
			AdvIsoRoom._statue(n, nat, pal, p + out * 0.9, rng)
		"tuyaux":
			var pipe: StandardMaterial3D = AdvIsoRoom._mat(metal_tex(Color(0.55, 0.42, 0.28)), 0.85, Vector2(4.0, 1.0))
			for y: float in [1.3, 3.0]:
				var pp := _cyl(n, p + out * 0.25 + Vector3(0, y, 0), 0.14, 0.14, 3.6, pipe, 8)
				pp.rotation = Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
				pp.position = p + out * 0.25 + Vector3(0, y, 0)
			var wheel := _wall_gear(n, p + out * 0.25 + Vector3(0, 2.15, 0), along_x, 0.7, Color(0.7, 0.2, 0.15), 0.0, true)
			wheel.name = "Vanne"
			_steam(n, p + out * 0.5 + side * 1.2 + Vector3(0, 3.0, 0), rng)
		"jauges":
			AdvIsoPiece._box(n, p - side * 0.8 + out * 0.02 + Vector3(0, 1.4, 0), p + side * 0.8 + out * 0.2 + Vector3(0, 2.6, 0), metal_tex(Color(0.45, 0.42, 0.4)))
			for j15: int in range(3):
				var gpos: Vector3 = p + side * (-0.5 + 0.5 * float(j15)) + out * 0.22 + Vector3(0, 2.0, 0)
				_wall_face(n, gpos, along_x, 0.38, 0.38, _tex_mat(AdvIsoRoom._glow_tex(), Color(0.95, 0.92, 0.8)), 0.0)
				var needle := _wall_face(n, gpos, along_x, 0.03, 0.17, _unlit(Color(0.7, 0.1, 0.1)), 0.01)
				needle.rotation_degrees.z = rng.randf_range(-60.0, 60.0)
		"engrenage":
			_wall_gear(n, p + Vector3(0, 2.4, 0), along_x, 1.8, Color(0.7, 0.55, 0.32), 8.0, rng.randf() < 0.5)
			_wall_gear(n, p + side * 1.15 + Vector3(0, 3.3, 0), along_x, 1.1, Color(0.62, 0.62, 0.64), 5.0, rng.randf() < 0.5)
		_:
			pass


static func _hanging_lantern(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var l := Node3D.new()
	l.name = "Lanterne"
	l.set_meta("piece", "Lanterne")
	l.position = p
	n.add_child(l)
	var iron: Texture2D = AdvIsoRoom._solid_tex(Color(0.15, 0.13, 0.12))
	AdvIsoPiece._box(l, Vector3(-0.02, 0.0, -0.02), Vector3(0.02, 2.0, 0.02), iron)
	AdvIsoPiece._box(l, Vector3(-0.2, -0.55, -0.2), Vector3(0.2, -0.5, 0.2), iron)
	AdvIsoPiece._box(l, Vector3(-0.16, -0.5, -0.16), Vector3(0.16, -0.05, 0.16), AdvIsoRoom._solid_tex(Color(1.0, 0.8, 0.45)))
	AdvIsoPiece._box(l, Vector3(-0.2, -0.05, -0.2), Vector3(0.2, 0.0, 0.2), iron)
	AdvIsoRoom._face(l, Vector3(0, -0.3, 0.3), 2.2, 2.2, "+z", AdvIsoPiece._glow_mat(Color(1.0, 0.7, 0.35, 0.45)))
	_sway(l, 0.05, 2.2, rng)


static func _herb_bunch(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	AdvIsoPiece._box(n, p - Vector3(0.02, 0, 0.02), p + Vector3(0.02, 0.5, 0.02), AdvIsoRoom._solid_tex(Color(0.6, 0.5, 0.3)))
	var cols: Array = [Color(0.4, 0.55, 0.25), Color(0.55, 0.5, 0.3), Color(0.5, 0.35, 0.5)]
	var c: Color = cols[rng.randi_range(0, 2)]
	var h := _cyl(n, p - Vector3(0, 0.55, 0), 0.06, 0.2, 0.6, _unlit(c), 6)
	h.name = "Herbes"


static func _plant_pot(n: Node3D, pal: Dictionary, p: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	_cyl(n, p, 0.22 * size / 0.6, 0.16 * size / 0.6, 0.35 * size / 0.6, _unlit(Color(0.62, 0.32, 0.18)), 10)
	for j: int in range(5):
		var leaf := _billboard(n, p + Vector3(rng.randf_range(-0.15, 0.15), 0.35 * size / 0.6 + rng.randf_range(0.1, 0.4) * size, rng.randf_range(-0.15, 0.15)),
			0.35 * size, 0.6 * size, _tex_mat(leaf_tex(), Color(0.35, 0.65, 0.25).lightened(rng.randf_range(0.0, 0.25))))
		leaf.rotation.z = rng.randf_range(-0.8, 0.8)
		leaf.name = "Feuille"


static func _wall_forge(n: Node3D, pal: Dictionary, p: Vector3, along_x: bool, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var f := Node3D.new()
	f.name = "Forge"
	f.set_meta("piece", "Forge")
	n.add_child(f)
	var st: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).darkened(0.15), "kind": "donjon", "moss": pal["moss"]})
	AdvIsoPiece._box(f, p - side * 1.3, p + side * 1.3 + out * 1.3 + Vector3(0, 1.0, 0), st)
	AdvIsoPiece._box(f, p - side * 1.0 + Vector3(0, 1.0, 0), p + side * 1.0 + out * 1.0 + Vector3(0, 2.6, 0), st)
	AdvIsoPiece._box(f, p - side * 0.6 + Vector3(0, 2.6, 0), p + side * 0.6 + out * 0.6 + Vector3(0, 9.0, 0), st)       # hotte
	_wall_face(f, p + out * 1.01 + Vector3(0, 1.7, 0), along_x, 1.4, 1.1, _unlit(Color(0.1, 0.03, 0.0)), 0.0)
	var fire := _wall_face(f, p + out * 1.02 + Vector3(0, 1.4, 0), along_x, 1.3, 0.6, AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.1, 1.0)), 0.0)
	_pulse(fire, 0.7, 1.0, 0.6)
	AdvIsoRoom._flame(f, p + out * 1.05 + Vector3(0, 1.5, 0), 0.9, rng)
	_wall_face(f, p + out * 1.1 + Vector3(0, 1.5, 0), along_x, 4.0, 3.5, AdvIsoPiece._glow_mat(Color(1.0, 0.45, 0.1, 0.45)), 0.0)
	AdvIsoRoom._face(f, p + out * 2.0 + Vector3(0, 0.02, 0), 3.4, 2.6, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.45, 0.1, 0.5)))


static func _sarcophagus(n: Node3D, pal: Dictionary, p: Vector3, along_x: bool, standing: bool) -> void:
	var s := Node3D.new()
	s.name = "Sarcophage"
	s.set_meta("piece", "Sarcophage")
	n.add_child(s)
	var gold: Color = Color(0.82, 0.64, 0.3)
	var body: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.25), "kind": "chateau", "moss": pal["moss"]})
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	if standing:
		AdvIsoPiece._box(s, p - side * 0.45 - out * 0.2, p + side * 0.45 + out * 0.2 + Vector3(0, 2.3, 0), body)
		_wall_face(s, p + out * 0.2 + Vector3(0, 1.9, 0), along_x, 0.5, 0.45, _unlit(gold), 0.01)
		_wall_face(s, p + out * 0.2 + Vector3(0, 1.1, 0), along_x, 0.6, 0.12, _unlit(gold.darkened(0.2)), 0.01)
	else:
		AdvIsoPiece._box(s, p - side * 1.1 - out * 0.5, p + side * 1.1 + out * 0.5 + Vector3(0, 0.8, 0), body)
		AdvIsoPiece._box(s, p - side * 1.15 - out * 0.55 + Vector3(0, 0.8, 0), p + side * 1.15 + out * 0.55 + Vector3(0, 0.98, 0), AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.35), "kind": "chateau", "moss": pal["moss"]}))
		AdvIsoRoom._face(s, p + Vector3(0, 0.99, 0) - side * 0.6, 0.5 if along_x else 0.45, 0.45 if along_x else 0.5, "up", _unlit(gold))
		AdvIsoRoom._face(s, p + Vector3(0, 0.99, 0) + side * 0.2, (1.0 if along_x else 0.18), (0.18 if along_x else 1.0), "up", _unlit(gold.darkened(0.25)))


static func _bird(n: Node3D, pal: Dictionary, p: Vector3, rng: RandomNumberGenerator) -> void:
	var cols: Array = [Color(0.85, 0.85, 0.9), (pal["accent"] as Color).lightened(0.2), Color(0.55, 0.42, 0.3)]
	var c: Color = cols[rng.randi_range(0, 2)]
	var b := _sphere(n, p, 0.16, _unlit(c), 1.0)
	b.scale = Vector3(1.3, 0.9, 0.9)
	b.name = "Oiseau"
	_sphere(n, p + Vector3(0.12, 0.14, 0.05), 0.09, _unlit(c.lightened(0.1)))
	AdvIsoPiece._box(n, p + Vector3(0.18, 0.11, 0.03), p + Vector3(0.27, 0.14, 0.07), AdvIsoRoom._solid_tex(Color(0.9, 0.6, 0.2)))


static func _bird_cage(n: Node3D, pal: Dictionary, p: Vector3, hanging: bool, rng: RandomNumberGenerator) -> void:
	var g := Node3D.new()
	g.name = "Cage"
	g.set_meta("piece", "Cage")
	g.position = p
	n.add_child(g)
	var brass: Texture2D = AdvIsoRoom._solid_tex(Color(0.75, 0.6, 0.3))
	if hanging:
		AdvIsoPiece._box(g, Vector3(-0.02, 0, -0.02), Vector3(0.02, 3.0, 0.02), AdvIsoRoom._solid_tex(Color(0.15, 0.13, 0.12)))
	AdvIsoPiece._box(g, Vector3(-0.35, -1.0, -0.35), Vector3(0.35, -0.95, 0.35), brass)
	_cyl(g, Vector3(0, -0.12, 0), 0.05, 0.38, 0.12, _unlit(Color(0.75, 0.6, 0.3)), 10)
	for k: int in range(8):
		var a: float = TAU * float(k) / 8.0
		var bp := Vector3(cos(a) * 0.33, -0.95, sin(a) * 0.33)
		AdvIsoPiece._box(g, bp - Vector3(0.015, 0, 0.015), bp + Vector3(0.015, 0.83, 0.015), brass)
	_bird(g, pal, Vector3(0, -0.75, 0), rng)
	if hanging:
		_sway(g, 0.06, 2.6, rng)


static func _aquarium(n: Node3D, pal: Dictionary, c: Vector3, along_x: bool, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	var a := Node3D.new()
	a.name = "Aquarium"
	a.set_meta("piece", "Aquarium")
	n.add_child(a)
	var ax: Vector3 = Vector3(w * 0.5, 0, d * 0.5) if along_x else Vector3(d * 0.5, 0, w * 0.5)
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	AdvIsoPiece._box(a, c - ax, c + ax + Vector3(0, 0.8, 0), wood)
	var water: Color = Color(0.15, 0.5, 0.65)
	var gl := _unlit(Color(water.r, water.g, water.b, 0.55))
	gl.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var top: float = 0.8 + h
	# fond (sable, plantes, rocher) puis eau et poissons, verre devant
	AdvIsoRoom._face(a, c + Vector3(0, 0.82, 0), (w if along_x else d) - 0.1, (d if along_x else w) - 0.1, "up", _unlit(Color(0.85, 0.75, 0.5)))
	for k: int in range(3):
		var sp: Vector3 = c + Vector3(rng.randf_range(-ax.x + 0.2, ax.x - 0.2), 0.8, rng.randf_range(-ax.z + 0.2, ax.z - 0.2))
		_seaweed(a, sp, rng.randf_range(0.6, h - 0.2), rng)
	for k2: int in range(4):
		var fp: Vector3 = c + Vector3(rng.randf_range(-ax.x + 0.3, ax.x - 0.3), 0.8 + rng.randf_range(0.3, h - 0.3), rng.randf_range(-ax.z + 0.2, ax.z - 0.2))
		var cols: Array = [Color(1.0, 0.55, 0.15), Color(1.0, 0.85, 0.2), Color(0.4, 0.75, 1.0), Color(0.95, 0.4, 0.55)]
		var fish := _billboard(a, fp, 0.32, 0.16, _tex_mat(fish_tex(), cols[k2 % cols.size()]))
		fish.name = "Poisson"
		if _anim():
			var tw: Tween = fish.create_tween().set_loops()
			var dx: Vector3 = (Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)) * rng.randf_range(0.3, w * 0.35)
			tw.tween_property(fish, "position", fp + dx, rng.randf_range(2.0, 3.5)).set_trans(Tween.TRANS_SINE)
			tw.tween_property(fish, "position", fp - dx, rng.randf_range(2.0, 3.5)).set_trans(Tween.TRANS_SINE)
	var front: Vector3 = Vector3(0, 0, ax.z) if along_x else Vector3(ax.x, 0, 0)
	AdvIsoRoom._face(a, c + front + Vector3(0, 0.8 + h * 0.5, 0) + front.normalized() * 0.01, w if along_x else w, h, "+z" if along_x else "+x", gl)
	var side_f: Vector3 = Vector3(ax.x, 0, 0) if along_x else Vector3(0, 0, ax.z)
	AdvIsoRoom._face(a, c + side_f + Vector3(0, 0.8 + h * 0.5, 0), d, h, "+x" if along_x else "+z", gl)
	AdvIsoRoom._face(a, c + Vector3(0, top - 0.1, 0), (w if along_x else d), (d if along_x else w), "up", gl)
	var frame: Texture2D = AdvIsoRoom._solid_tex(Color(0.25, 0.22, 0.2))
	AdvIsoPiece._box(a, c - ax + Vector3(0, top, 0), c + ax + Vector3(0, top + 0.08, 0), frame)
	AdvIsoRoom._face(a, c + front + Vector3(0, 0.8 + h * 0.5, 0) + front.normalized() * 0.05, w * 1.6, h * 1.8, "+z" if along_x else "+x", AdvIsoPiece._glow_mat(Color(0.3, 0.75, 1.0, 0.35)))
	_bubbles(a, c + Vector3(0, 0.85, 0), h - 0.2, 3, rng)


static func _bubbles(n: Node3D, p: Vector3, height: float, count: int, rng: RandomNumberGenerator) -> void:
	var m: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(0.8, 0.95, 1.0, 0.8))
	for k: int in range(count):
		var b := _billboard(n, p + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, height), rng.randf_range(-0.2, 0.2)), 0.12, 0.12, m)
		b.name = "Bulle"
		if _anim():
			var tw: Tween = b.create_tween().set_loops()
			var y0: float = p.y
			tw.tween_property(b, "position:y", y0 + height, rng.randf_range(1.6, 3.2)).from(y0)


static func _starfish(n: Node3D, p: Vector3, along_x: bool) -> void:
	for k: int in range(5):
		var arm := _wall_face(n, p, along_x, 0.1, 0.42, _unlit(Color(1.0, 0.5, 0.3)), 0.06)
		arm.rotation_degrees.z = float(k) * 72.0
		arm.position += (Vector3(0, 0.15, 0)).rotated(Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0), deg_to_rad(float(k) * 72.0))


static func _seaweed(n: Node3D, p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.position = p
	n.add_child(holder)
	var s := _billboard(holder, Vector3(0, h * 0.5, 0), h * 0.22, h, _tex_mat(seaweed_tex(), Color(0.55, 0.9, 0.5).darkened(rng.randf_range(0.0, 0.3))))
	s.name = "Algue"
	_sway(holder, 0.12, 1.8, rng)


static func _coral(n: Node3D, p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var cols: Array = [Color(0.95, 0.45, 0.45), Color(1.0, 0.6, 0.3), Color(0.75, 0.4, 0.85), Color(0.95, 0.85, 0.55)]
	var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
	var holder := Node3D.new()
	holder.name = "Corail"
	holder.set_meta("piece", "Corail")
	holder.position = p
	n.add_child(holder)
	var tex: Texture2D = AdvIsoRoom._solid_tex(c)
	AdvIsoPiece._beam(holder, Vector3.ZERO, Vector3(0, h, 0), 0.22, tex, 0.95)
	for k: int in range(5):
		var y: float = h * rng.randf_range(0.25, 0.8)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.6, 1.2), rng.randf_range(-1, 1)).normalized()
		AdvIsoPiece._beam(holder, Vector3(0, y, 0), Vector3(0, y, 0) + dir * h * rng.randf_range(0.3, 0.5), 0.13, tex, 0.85)
		_sphere(holder, Vector3(0, y, 0) + dir * h * 0.45, 0.1, _unlit(c.lightened(0.25)))


static func _crystal(n: Node3D, p: Vector3, h: float, r: float, col: Color, rng: RandomNumberGenerator, dark_glow: bool = false) -> void:
	var holder := Node3D.new()
	holder.name = "Cristal"
	holder.set_meta("piece", "Cristal")
	holder.position = p
	n.add_child(holder)
	for k: int in range(3):
		var hh: float = h * (1.0 if k == 0 else rng.randf_range(0.4, 0.7))
		var rr: float = r * (1.0 if k == 0 else rng.randf_range(0.5, 0.8))
		var body := _cyl(holder, Vector3.ZERO, 0.0, rr, hh, _unlit(col.lightened(0.12 * float(k))), 6)
		body.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)) if k > 0 else Vector3.ZERO
		body.position = Vector3(rng.randf_range(-0.2, 0.2) * float(k), hh * 0.5, rng.randf_range(-0.2, 0.2) * float(k))
	var glow_c: Color = Color(0.6, 0.2, 1.0, 0.5) if dark_glow else Color(col.r, col.g, col.b, 0.4)
	var g := AdvIsoRoom._face(holder, Vector3(0, h * 0.5, 0.3), h * 1.4, h * 1.4, "+z", AdvIsoPiece._glow_mat(glow_c))
	g.rotation.y = AdvIsoWorld.CAM_YAW
	_pulse(g, glow_c.a * 0.5, glow_c.a, rng.randf_range(1.2, 2.2))


static func _steam(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var m: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(0.95, 0.95, 0.95, 0.35))
	for k: int in range(3):
		var s := _billboard(n, p, 0.8, 0.8, m)
		s.name = "Vapeur"
		if _anim():
			var tw: Tween = s.create_tween().set_loops()
			tw.tween_interval(float(k) * 0.7)
			tw.tween_property(s, "position", p + Vector3(rng.randf_range(-0.3, 0.3), 1.8, rng.randf_range(-0.3, 0.3)), 2.1).from(p)
			tw.parallel().tween_property(s, "scale", Vector3(2.2, 2.2, 2.2), 2.1).from(Vector3(0.5, 0.5, 0.5))


# ── Accessoires des marges ───────────────────────────────────────────────────────────────────────────────

static func _margin(n: Node3D, pal: Dictionary, kind: String, p: Vector3, rng: RandomNumberGenerator) -> void:
	var nat: String = String(pal.get("nat", ""))
	match kind:
		"chandelles":
			AdvIsoPiece._candles(n, p, rng.randi_range(3, 6), rng)
		"brasero":
			AdvIsoRoom._brazier(n, p, rng)
		"tonneaux", "tonneau":
			if not _card_or_none(n, nat, ["acc_tonneaux"], p, 1.2, rng):
				for k: int in range(rng.randi_range(1, 3)):
					_barrel(n, pal, p + Vector3(float(k) * 0.65 - 0.5, 0, rng.randf_range(-0.2, 0.2)))
		"caisses":
			if not _card_or_none(n, nat, ["acc_caisses", "acc_caisse_ouverte"], p, 1.1, rng):
				AdvIsoPiece._box(n, p - Vector3(0.4, 0, 0.4), p + Vector3(0.4, 0.75, 0.4), AdvIsoRoom._wood_tex(pal))
		"sacs":
			if not _card_or_none(n, nat, ["acc_sacs"], p, 1.0, rng):
				_sphere(n, p + Vector3(0, 0.3, 0), 0.38, _unlit(Color(0.72, 0.62, 0.42)), 0.8)
		"coffre":
			if not _card_or_none(n, nat, ["sal_coffre"], p, 1.0, rng):
				_chest(n, pal, p, true)
		"os":
			if not _card_or_none(n, nat, ["sal_cranes"], p, 1.0, rng):
				_bones(n, p, rng)
		"or":
			_gold_pile(n, p, rng.randf_range(0.5, 0.9), rng)
		"enclume":
			_anvil(n, p)
		"chaudron":
			_cauldron(n, pal, p, 0.6, rng)
		"champignons":
			for k2: int in range(rng.randi_range(2, 4)):
				_mushroom(n, p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.3, 0.9), rng)
		"rochers":
			_rock(n, pal, p, rng.randf_range(0.5, 1.0), rng)
		"obsidienne":
			_crystal(n, p, rng.randf_range(0.8, 1.6), 0.35, Color(0.08, 0.06, 0.1), rng)
		"stalagmites":
			_cyl(n, p, 0.0, 0.35, rng.randf_range(1.0, 2.0), AdvIsoRoom._mat(rock_tex(pal["stone"], pal["moss"]), 0.85, Vector2(1, 2)), 7)
		"glacons":
			_crystal(n, p, rng.randf_range(0.6, 1.4), 0.35, Color(0.75, 0.9, 1.0), rng)
		"jarres", "urnes":
			for k3: int in range(rng.randi_range(1, 3)):
				_jar(n, p + Vector3(float(k3) * 0.55 - 0.4, 0, rng.randf_range(-0.2, 0.2)), kind == "urnes", rng)
		"filets":
			AdvIsoRoom._face(n, p + Vector3(0, 0.03, 0), 1.6, 1.2, "up", _tex_mat(AdvIsoPiece._web_tex(), Color(0.7, 0.58, 0.38)))
			_sphere(n, p + Vector3(0.3, 0.15, 0.2), 0.15, _unlit(Color(0.4, 0.6, 0.55)))
		"ancre":
			_anchor(n, p)
		"engrenages":
			var g := AdvIsoRoom._face(n, p + Vector3(0, 0.05, 0), 1.0, 1.0, "up", _tex_mat(gear_tex(), Color(0.65, 0.5, 0.3)))
			g.name = "Engrenage"
			var g2 := AdvIsoRoom._face(n, p + Vector3(0.35, 0.09, 0.25), 0.6, 0.6, "up", _tex_mat(gear_tex(), Color(0.6, 0.6, 0.62)))
			g2.rotation.y = 0.4
		"outils_sol":
			AdvIsoPiece._box(n, p - Vector3(0.45, 0, 0.3), p + Vector3(0.45, 0.4, 0.3), AdvIsoRoom._wood_tex(pal))
			AdvIsoPiece._beam(n, p + Vector3(-0.3, 0.42, 0), p + Vector3(0.4, 0.45, 0.1), 0.05, AdvIsoRoom._solid_tex(Color(0.55, 0.55, 0.6)))
		"charbon":
			for k4: int in range(6):
				_sphere(n, p + Vector3(rng.randf_range(-0.4, 0.4), 0.1, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.12, 0.22), _unlit(Color(0.08, 0.07, 0.07)))
			AdvIsoRoom._face(n, p + Vector3(0, 0.02, 0), 1.2, 1.2, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.35, 0.05, 0.35)))
		"cristaux":
			_crystal(n, p, rng.randf_range(0.7, 1.5), 0.3, (pal["accent"] as Color).lightened(0.25), rng)
		"plantes":
			if not _card_or_none(n, nat, ["buisson", "fleurs"], p, 1.0, rng):
				_plant_pot(n, pal, p, rng.randf_range(0.6, 0.9), rng)
		"pots":
			_plant_pot(n, pal, p, rng.randf_range(0.5, 0.8), rng)
		"livres":
			for k5: int in range(rng.randi_range(2, 4)):
				AdvIsoPiece._book(n, p + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), rng)
		"plumes":
			for k6: int in range(5):
				var f := AdvIsoRoom._face(n, p + Vector3(rng.randf_range(-0.6, 0.6), 0.02, rng.randf_range(-0.6, 0.6)), 0.12, 0.4, "up", _tex_mat(leaf_tex(), Color(0.95, 0.95, 0.92)))
				f.rotation.y = rng.randf() * TAU
		"coquillages":
			for k7: int in range(3):
				_shell(n, p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.2, 0.4), rng)
		"algues":
			_seaweed(n, p, rng.randf_range(1.2, 2.4), rng)
		"corail":
			_coral(n, p, rng.randf_range(0.8, 1.6), rng)
		"roseaux":
			_reeds(n, p, rng)
		"cordages":
			var coil := _cyl(n, p, 0.45, 0.45, 0.18, _unlit(Color(0.68, 0.56, 0.36)), 14)
			coil.name = "Cordage"
			_cyl(n, p + Vector3(0, 0.0, 0), 0.22, 0.22, 0.19, _unlit(Color(0.2, 0.16, 0.12)), 10)
		"minerai":
			_rock(n, pal, p, 0.6, rng)
			_crystal(n, p + Vector3(0.2, 0.3, 0.1), 0.4, 0.15, (pal["accent"] as Color).lightened(0.3), rng)
		_:
			pass


static func _card_or_none(n: Node3D, nat: String, roles: Array, p: Vector3, w: float, rng: RandomNumberGenerator) -> bool:
	var before: int = n.get_child_count()
	AdvIsoRoom._prop_at(n, nat, roles, p, w, rng)
	return n.get_child_count() > before


static func _barrel(n: Node3D, pal: Dictionary, p: Vector3) -> void:
	var b := _cyl(n, p, 0.3, 0.3, 0.85, AdvIsoRoom._mat(AdvIsoRoom._wood_tex(pal), 0.9, Vector2(2.0, 1.0)), 12)
	b.name = "Tonneau"
	for y: float in [0.15, 0.65]:
		_cyl(n, p + Vector3(0, y, 0), 0.32, 0.32, 0.06, _unlit(Color(0.25, 0.22, 0.2)), 12)


static func _chest(n: Node3D, pal: Dictionary, p: Vector3, open: bool) -> void:
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	var gold: Texture2D = AdvIsoRoom._solid_tex(Color(0.85, 0.66, 0.28))
	AdvIsoPiece._box(n, p + Vector3(-0.5, 0, -0.32), p + Vector3(0.5, 0.55, 0.32), wood)
	AdvIsoPiece._box(n, p + Vector3(-0.52, 0.2, -0.34), p + Vector3(0.52, 0.26, 0.34), gold)
	if open:
		_gold_pile(n, p + Vector3(0, 0.45, 0), 0.4, null)
		AdvIsoPiece._box(n, p + Vector3(-0.5, 0.55, -0.42), p + Vector3(0.5, 1.15, -0.32), wood)
	else:
		AdvIsoPiece._box(n, p + Vector3(-0.5, 0.55, -0.32), p + Vector3(0.5, 0.8, 0.32), wood)


static func _gold_pile(n: Node3D, p: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var gm: StandardMaterial3D = AdvIsoRoom._mat(rock_tex(Color(0.95, 0.72, 0.22), Color(1.0, 0.95, 0.6), 233), 1.0, Vector2(2.0, 1.0))
	var g := _sphere(n, p, size, gm, 0.45)
	_sphere(n, p + Vector3(size * 0.3, size * 0.15, -size * 0.2), size * 0.55, gm, 0.6)
	g.name = "Or"
	g.set_meta("piece", "Or")
	for k: int in range(6):
		var a: float = TAU * float(k) / 6.0 + (rng.randf() if rng != null else 0.0)
		var c := _cyl(n, p + Vector3(cos(a) * size * 0.9, 0.0, sin(a) * size * 0.9), 0.1, 0.1, 0.03, _unlit(Color(1.0, 0.82, 0.3)), 10)
		c.name = "Piece"
	AdvIsoRoom._face(n, p + Vector3(0, 0.02, 0), size * 3.0, size * 3.0, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.8, 0.3, 0.18)))


static func _bones(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var bone: StandardMaterial3D = _unlit(Color(0.88, 0.85, 0.76))
	var skull := _sphere(n, p + Vector3(0, 0.17, 0), 0.17, bone)
	skull.name = "Crane"
	AdvIsoRoom._face(n, p + Vector3(-0.06, 0.2, 0.16), 0.06, 0.06, "+z", _unlit(Color(0.05, 0.05, 0.05)))
	AdvIsoRoom._face(n, p + Vector3(0.06, 0.2, 0.16), 0.06, 0.06, "+z", _unlit(Color(0.05, 0.05, 0.05)))
	for k: int in range(3):
		var a := p + Vector3(rng.randf_range(-0.5, 0.5), 0.04, rng.randf_range(-0.5, 0.5))
		AdvIsoPiece._beam(n, a, a + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4)), 0.05, AdvIsoRoom._solid_tex(Color(0.88, 0.85, 0.76)))


static func _anvil(n: Node3D, p: Vector3) -> void:
	var iron: Texture2D = AdvIsoRoom._solid_tex(Color(0.25, 0.25, 0.27))
	var a := Node3D.new()
	a.name = "Enclume"
	a.set_meta("piece", "Enclume")
	n.add_child(a)
	AdvIsoPiece._box(a, p + Vector3(-0.35, 0, -0.3), p + Vector3(0.35, 0.45, 0.3), AdvIsoRoom._solid_tex(Color(0.35, 0.25, 0.15)))
	AdvIsoPiece._box(a, p + Vector3(-0.15, 0.45, -0.12), p + Vector3(0.15, 0.7, 0.12), iron)
	AdvIsoPiece._box(a, p + Vector3(-0.45, 0.7, -0.17), p + Vector3(0.38, 0.88, 0.17), iron)
	AdvIsoPiece._beam(a, p + Vector3(0.38, 0.8, 0), p + Vector3(0.62, 0.84, 0), 0.1, iron)
	AdvIsoPiece._beam(a, p + Vector3(-0.2, 0.9, 0.05), p + Vector3(0.15, 1.02, 0.12), 0.05, AdvIsoRoom._solid_tex(Color(0.45, 0.3, 0.15)))


static func _cauldron(n: Node3D, pal: Dictionary, p: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var c := Node3D.new()
	c.name = "Chaudron"
	c.set_meta("piece", "Chaudron")
	n.add_child(c)
	var iron: StandardMaterial3D = _unlit(Color(0.14, 0.13, 0.13))
	_sphere(c, p + Vector3(0, r * 0.8, 0), r, iron, 0.8)
	var brew: Color = (pal["accent"] as Color).lerp(Color(0.4, 1.0, 0.4), 0.5)
	var top := AdvIsoRoom._face(c, p + Vector3(0, r * 1.3, 0), r * 1.5, r * 1.5, "up", _tex_mat(AdvIsoRoom._glow_tex(), brew))
	top.name = "Potion"
	AdvIsoRoom._face(c, p + Vector3(0, 0.02, 0), r * 4.0, r * 4.0, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.15, 0.4)))
	AdvIsoRoom._flame(c, p + Vector3(0, 0.2, r * 0.9), 0.4, rng)
	var bm: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(brew.r, brew.g, brew.b, 0.7))
	for k: int in range(2):
		var b := _billboard(c, p + Vector3(rng.randf_range(-0.2, 0.2), r * 1.4, 0), 0.25, 0.25, bm)
		if _anim():
			var tw: Tween = b.create_tween().set_loops()
			tw.tween_interval(float(k) * 0.8)
			tw.tween_property(b, "position:y", p.y + r * 1.4 + 1.2, 1.6).from(p.y + r * 1.4)


static func _mushroom(n: Node3D, p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var m := Node3D.new()
	m.name = "Champignon"
	m.set_meta("piece", "Champignon")
	n.add_child(m)
	var glow: bool = rng.randf() < 0.5
	var cap_c: Color = Color(0.5, 0.95, 0.75) if glow else [Color(0.85, 0.3, 0.25), Color(0.75, 0.55, 0.35)][rng.randi_range(0, 1)]
	_cyl(m, p, h * 0.12, h * 0.16, h, _unlit(Color(0.9, 0.86, 0.75)), 8)
	_sphere(m, p + Vector3(0, h, 0), h * 0.45, _unlit(cap_c), 0.45)
	if glow:
		AdvIsoRoom._face(m, p + Vector3(0, 0.02, 0), h * 3.0, h * 3.0, "up", AdvIsoPiece._glow_mat(Color(0.4, 1.0, 0.7, 0.45)))
	elif rng.randf() < 0.5:
		for k: int in range(3):
			_sphere(m, p + Vector3(rng.randf_range(-0.2, 0.2), h * 1.15, rng.randf_range(-0.2, 0.2)) * Vector3(h, 1, h) + Vector3(0, 0, 0), h * 0.06, _unlit(Color(1, 1, 0.95)))


static func _rock(n: Node3D, pal: Dictionary, p: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var r := _sphere(n, p + Vector3(0, size * 0.35, 0), size * 0.6, AdvIsoRoom._mat(rock_tex((pal["stone"] as Color), pal["moss"]), 0.9, Vector2(1, 1)), 0.7)
	r.scale = Vector3(rng.randf_range(0.9, 1.3), 0.7, rng.randf_range(0.8, 1.2))
	r.rotation.y = rng.randf() * TAU
	r.name = "Rocher"


static func _jar(n: Node3D, p: Vector3, urn: bool, rng: RandomNumberGenerator) -> void:
	var cols: Array = [Color(0.72, 0.42, 0.25), Color(0.62, 0.5, 0.35), Color(0.3, 0.45, 0.55)]
	var c: Color = cols[rng.randi_range(0, 2)]
	var h: float = rng.randf_range(0.6, 0.95) * (0.8 if urn else 1.0)
	var j := _sphere(n, p + Vector3(0, h * 0.45, 0), h * 0.35, _unlit(c), 1.25)
	j.name = "Jarre"
	_cyl(n, p + Vector3(0, h * 0.8, 0), h * 0.12, h * 0.16, h * 0.2, _unlit(c.darkened(0.1)), 10)
	_cyl(n, p + Vector3(0, h * 0.42, 0), h * 0.36, h * 0.36, h * 0.06, _unlit(Color(0.15, 0.12, 0.1) if not urn else Color(0.85, 0.66, 0.3)), 12)


static func _anchor(n: Node3D, p: Vector3) -> void:
	var iron: Texture2D = AdvIsoRoom._solid_tex(Color(0.25, 0.26, 0.28))
	var a := Node3D.new()
	a.name = "Ancre"
	a.set_meta("piece", "Ancre")
	n.add_child(a)
	AdvIsoPiece._beam(a, p + Vector3(0, 0.1, 0), p + Vector3(0, 1.8, -0.4), 0.12, iron)
	AdvIsoPiece._beam(a, p + Vector3(-0.35, 1.5, -0.33), p + Vector3(0.35, 1.5, -0.33), 0.08, iron)
	AdvIsoPiece._beam(a, p + Vector3(-0.55, 0.45, 0.1), p + Vector3(0, 0.05, 0.0), 0.1, iron)
	AdvIsoPiece._beam(a, p + Vector3(0.55, 0.45, 0.1), p + Vector3(0, 0.05, 0.0), 0.1, iron)
	var ring := _cyl(a, p + Vector3(0, 1.9, -0.42), 0.15, 0.15, 0.04, _unlit(Color(0.25, 0.26, 0.28)), 10)
	ring.rotation.x = PI * 0.5


static func _shell(n: Node3D, p: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var cols: Array = [Color(1.0, 0.8, 0.7), Color(0.95, 0.9, 0.8), Color(1.0, 0.6, 0.5)]
	var s := _sphere(n, p + Vector3(0, size * 0.3, 0), size, _unlit(cols[rng.randi_range(0, 2)]), 0.5)
	s.name = "Coquillage"
	for k: int in range(4):
		var a: float = -0.6 + 0.4 * float(k)
		AdvIsoPiece._beam(n, p + Vector3(0, size * 0.55, -size * 0.2), p + Vector3(sin(a) * size, size * 0.4, cos(a) * size * 0.9), 0.03, AdvIsoRoom._solid_tex(Color(0.85, 0.6, 0.5)))


static func _reeds(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var tex: Texture2D = AdvIsoRoom._solid_tex(Color(0.45, 0.55, 0.25))
	for k: int in range(6):
		var b := p + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var top := b + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(1.0, 1.9), rng.randf_range(-0.25, 0.25))
		var r := AdvIsoPiece._beam(n, b, top, 0.04, tex)
		r.name = "Roseau"
		if k % 2 == 0:
			AdvIsoPiece._beam(n, top - (top - b).normalized() * 0.35, top, 0.09, AdvIsoRoom._solid_tex(Color(0.4, 0.26, 0.14)))


# ── Effets ───────────────────────────────────────────────────────────────────────────────────────────────

static func _fx(n: Node3D, pal: Dictionary, kind: String, lo: float, span: float, e: float, hw: float, light: Color, rng: RandomNumberGenerator) -> void:
	match kind:
		"lave":
			# rivière de lave dans la marge de devant, bassins dans les coins
			for along_x: bool in [true, false]:
				var r := AdvIsoRoom._face(n, Vector3((lo + e) * 0.5, 0.015, span + 2.2) if along_x else Vector3(span + 2.2, 0.015, (lo + e) * 0.5),
					(e - lo) if along_x else 1.0, 1.0 if along_x else (e - lo), "up", _lava_mat())
				r.name = "Lave"
				r.set_meta("piece", "Lave")
				var g := AdvIsoRoom._face(n, r.position + Vector3(0, 0.01, 0), ((e - lo) if along_x else 3.2), (3.2 if along_x else (e - lo)), "up", AdvIsoPiece._glow_mat(Color(1.0, 0.4, 0.05, 0.55)))
				_pulse(g, 0.35, 0.65, 1.3)
			var pool := AdvIsoRoom._face(n, Vector3(lo + 0.9, 0.016, lo + 0.9), 1.6, 1.6, "up", _lava_mat())
			pool.name = "Lave"
		"braises":
			_embers(n, lo, span, e, rng)
		"rougeoiement":
			var gl := AdvIsoRoom._face(n, Vector3(span * 0.5, 0.012, span * 0.5), span * 1.8, span * 1.8, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.35, 0.05, 0.22)))
			_pulse(gl, 0.12, 0.25, 2.0)
		"feuilles", "plumes_vol", "sable_vol", "neige", "eclats", "lucioles", "pieces":
			_particles(n, kind, lo, span, e, rng)
		"rayons":
			for k: int in range(3):
				var x0: float = rng.randf_range(lo + 1.0, span + 1.0)
				var z0: float = rng.randf_range(lo + 1.0, span + 1.0)
				var c: Color = Color(0.7, 0.9, 1.0) if String(pal.get("theme", "")) == "fonds_marins" else Color(1.0, 0.95, 0.75)
				var sh := AdvIsoRoom._face(n, Vector3(x0, 5.0, z0), 1.6, 12.0, "+z", _tex_mat(AdvIsoPiece._shaft_tex(), Color(c.r, c.g, c.b, 0.18), true))
				sh.rotation = Vector3(0.0, AdvIsoWorld.CAM_YAW, 0.25)
				sh.name = "Rayon"
				AdvIsoRoom._face(n, Vector3(x0 + 1.4, 0.02, z0 + 1.4), 2.6, 2.6, "up", AdvIsoPiece._glow_mat(Color(c.r, c.g, c.b, 0.25)))
		"brume":
			var m: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(0.75, 0.85, 0.85, 0.22))
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			for k2: int in range(7):
				var p := Vector3(rng.randf_range(lo, e), 0.3, rng.randf_range(lo, e))
				if p.x > 0.5 and p.x < span - 0.5 and p.z > 0.5 and p.z < span - 0.5:
					p.y = 0.08
				var f := AdvIsoRoom._face(n, p, rng.randf_range(4.0, 7.0), rng.randf_range(3.0, 5.0), "up", m)
				f.name = "Brume"
				if _anim():
					var tw: Tween = f.create_tween().set_loops()
					tw.tween_property(f, "position:x", p.x + 1.5, rng.randf_range(5.0, 8.0)).set_trans(Tween.TRANS_SINE)
					tw.tween_property(f, "position:x", p.x - 1.0, rng.randf_range(5.0, 8.0)).set_trans(Tween.TRANS_SINE)
		"eau_marais":
			for along_x2: bool in [true, false]:
				var w := AdvIsoRoom._face(n, Vector3((lo + e) * 0.5, 0.012, span + 2.4) if along_x2 else Vector3(span + 2.4, 0.012, (lo + e) * 0.5),
					(e - lo) if along_x2 else 2.2, 2.2 if along_x2 else (e - lo), "up", _unlit(Color(0.12, 0.2, 0.15, 0.9)))
				w.name = "Eau"
				w.set_meta("piece", "Eau")
				for k3: int in range(4):
					var lp: Vector3 = w.position + (Vector3(rng.randf_range(-8, 8), 0.01, rng.randf_range(-0.6, 0.6)) if along_x2 else Vector3(rng.randf_range(-0.6, 0.6), 0.01, rng.randf_range(-8, 8)))
					AdvIsoRoom._face(n, lp, 0.5, 0.5, "up", _tex_mat(leaf_tex(), Color(0.35, 0.6, 0.25)))
		"rails":
			var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.45, 0.45, 0.48))
			var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
			var z1: float = span + 2.2
			for s: float in [-0.4, 0.4]:
				AdvIsoPiece._box(n, Vector3(lo, 0.0, z1 + s - 0.04), Vector3(e, 0.08, z1 + s + 0.04), steel).set_meta("piece", "Rail")
			var t: float = lo + 0.3
			while t < e:
				AdvIsoPiece._box(n, Vector3(t, 0.0, z1 - 0.6), Vector3(t + 0.22, 0.04, z1 + 0.6), wood)
				t += 0.8
		"cercle_rituel", "cercle_astral":
			var col: Color = Color(0.7, 0.3, 1.0, 0.75) if kind == "cercle_rituel" else Color(0.9, 0.8, 0.45, 0.6)
			var c2 := AdvIsoRoom._face(n, Vector3(span * 0.5, 0.012, span * 0.5), span * 0.55, span * 0.55, "up", _tex_mat(rune_tex(), col, true))
			c2.name = "Cercle"
			c2.set_meta("piece", "Cercle")
			_pulse(c2, col.a * 0.5, col.a, 2.2)
			if _anim():
				var tw2: Tween = c2.create_tween().set_loops()
				tw2.tween_property(c2, "rotation:y", TAU, 60.0).as_relative()
		"bulles":
			for k4: int in range(8):
				_bubbles(n, Vector3(rng.randf_range(lo + 0.5, e - 1.0), 0.2, rng.randf_range(lo + 0.5, e - 1.0)), rng.randf_range(4.0, 9.0), 2, rng)
		"poissons":
			var cols: Array = [Color(1.0, 0.6, 0.2), Color(0.4, 0.8, 1.0), Color(1.0, 0.9, 0.3), Color(0.9, 0.5, 0.8)]
			for k5: int in range(9):
				var fp := Vector3(rng.randf_range(lo, e), rng.randf_range(3.0, 8.0), rng.randf_range(lo, e))
				var fish := _billboard(n, fp, 0.6, 0.3, _tex_mat(fish_tex(), cols[k5 % cols.size()]))
				fish.name = "Poisson"
				fish.set_meta("piece", "Poisson")
				if _anim():
					var tw3: Tween = fish.create_tween().set_loops()
					var d := Vector3(rng.randf_range(2.0, 5.0), rng.randf_range(-0.4, 0.4), -rng.randf_range(1.0, 3.0))
					tw3.tween_property(fish, "position", fp + d, rng.randf_range(4.0, 7.0)).set_trans(Tween.TRANS_SINE)
					tw3.tween_property(fish, "position", fp, rng.randf_range(4.0, 7.0)).set_trans(Tween.TRANS_SINE)
		"algues_sol":
			for k6: int in range(10):
				var ap := Vector3(rng.randf_range(lo + 0.3, e - 0.5), 0.0, rng.randf_range(lo + 0.3, e - 0.5))
				if ap.x > -0.2 and ap.x < span + 0.2 and ap.z > -0.2 and ap.z < span + 0.2:
					continue
				_seaweed(n, ap, rng.randf_range(1.5, 3.5), rng)
		"nuages":
			_sky_backdrop(n, lo, rng)
			var m2: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(1, 1, 1, 0.45))
			for k7: int in range(9):
				var cp := Vector3(rng.randf_range(lo - 7.0, 14.0), rng.randf_range(-3.0, 1.0), lo - rng.randf_range(2.0, 6.0)) if k7 % 2 == 0 \
					else Vector3(lo - rng.randf_range(2.0, 6.0), rng.randf_range(-3.0, 1.0), rng.randf_range(lo - 7.0, 14.0))
				var cl := _billboard(n, cp, rng.randf_range(5.0, 9.0), rng.randf_range(2.5, 4.0), m2)
				cl.name = "Nuage"
				if _anim():
					var tw4: Tween = cl.create_tween().set_loops()
					tw4.tween_property(cl, "position:x", cp.x + 3.0, rng.randf_range(12.0, 20.0)).set_trans(Tween.TRANS_SINE)
					tw4.tween_property(cl, "position:x", cp.x, rng.randf_range(12.0, 20.0)).set_trans(Tween.TRANS_SINE)
		"vapeur":
			for k8: int in range(4):
				_steam(n, Vector3(rng.randf_range(lo + 0.5, span + 2.0), 0.5, lo + 0.6) if k8 % 2 == 0 else Vector3(lo + 0.6, 0.5, rng.randf_range(lo + 0.5, span + 2.0)), rng)
		"givre":
			AdvIsoRoom._face(n, Vector3(span * 0.5, 0.011, span * 0.5), span + 6.0, span + 6.0, "up", AdvIsoPiece._glow_mat(Color(0.6, 0.85, 1.0, 0.08)))
		"reflets":
			var rm: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(0.4, 0.8, 1.0, 0.18), true)
			for k9: int in range(6):
				var rp := Vector3(rng.randf_range(lo, e), 0.02, rng.randf_range(lo, e))
				var rf := AdvIsoRoom._face(n, rp, 2.5, 1.5, "up", rm)
				rf.name = "Reflet"
				_pulse(rf, 0.05, 0.22, rng.randf_range(1.2, 2.2))
		"prisme":
			var cols2: Array = [Color(1, 0.4, 0.4, 0.2), Color(0.4, 1, 0.5, 0.2), Color(0.5, 0.5, 1, 0.2)]
			for k10: int in range(3):
				var pf := AdvIsoRoom._face(n, Vector3(span * (0.2 + 0.3 * float(k10)), 0.02, span * (0.8 - 0.3 * float(k10))), 4.0, 1.4, "up", AdvIsoPiece._glow_mat(cols2[k10]))
				pf.rotation.y = 0.6
		"tronc":
			_giant_trunk(n, pal, Vector3(lo + 1.6, 0, lo + 1.6), rng)
		_:
			pass


static func _lava_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = rock_tex(Color(1.0, 0.45, 0.08), Color(1.0, 0.85, 0.3), 211)
	# Passe 02 (11) : vigilance de l'audit des salles (Brasier s4, « éclat fort sur petit écran ») :
	# la lave ne dépasse plus guère 1.0 — seul le cœur incandescent déclenche le halo.
	m.albedo_color = Color(1.05, 0.96, 0.8)
	m.uv1_scale = Vector3(4, 4, 1)
	return m


static func _embers(n: Node3D, lo: float, span: float, e: float, rng: RandomNumberGenerator) -> void:
	var m: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(1.0, 0.5, 0.1, 0.95), true)
	for k: int in range(14):
		var p := Vector3(rng.randf_range(lo, e), rng.randf_range(0.0, 4.0), rng.randf_range(lo, e))
		var b := _billboard(n, p, 0.14, 0.14, m)
		b.name = "Braise"
		if _anim():
			var tw: Tween = b.create_tween().set_loops()
			tw.tween_property(b, "position", p + Vector3(rng.randf_range(-0.8, 0.8), 6.0, rng.randf_range(-0.8, 0.8)), rng.randf_range(3.0, 6.0)).from(Vector3(p.x, 0.0, p.z))


static func _particles(n: Node3D, kind: String, lo: float, span: float, e: float, rng: RandomNumberGenerator) -> void:
	var tex: Texture2D = leaf_tex() if kind in ["feuilles", "plumes_vol"] else AdvIsoRoom._glow_tex()
	var col: Color
	var size: float = 0.25
	var additive: bool = false
	match kind:
		"feuilles": col = Color(0.5, 0.75, 0.3)
		"plumes_vol": col = Color(0.95, 0.95, 0.92)
		"sable_vol":
			col = Color(0.95, 0.8, 0.55, 0.5)
			size = 0.5
		"neige": col = Color(1, 1, 1, 0.9)
		"eclats":
			col = Color(0.8, 0.9, 1.0, 0.9)
			additive = true
			size = 0.18
		"lucioles":
			col = Color(0.8, 1.0, 0.4, 0.9)
			additive = true
			size = 0.18
		_:
			col = Color(1.0, 0.85, 0.3, 0.9)
			additive = true
			size = 0.16
	var m: StandardMaterial3D = _tex_mat(tex, col, additive)
	for k: int in range(16):
		var p := Vector3(rng.randf_range(lo, e), rng.randf_range(0.3, 7.0), rng.randf_range(lo, e))
		if kind == "pieces":
			p.y = 0.05
			if p.x > -0.3 and p.x < span + 0.3 and p.z > -0.3 and p.z < span + 0.3:
				continue
			var coin := _cyl(n, p, 0.1, 0.1, 0.03, _unlit(Color(1.0, 0.82, 0.3)), 10)
			coin.name = "Piece"
			continue
		var b := _billboard(n, p, size, size * (2.0 if kind == "plumes_vol" else 1.0), m)
		b.name = "Particule"
		if not _anim():
			continue
		var tw: Tween = b.create_tween().set_loops()
		match kind:
			"feuilles", "plumes_vol", "neige":
				tw.tween_property(b, "position", p + Vector3(rng.randf_range(1.0, 3.0), -6.0, rng.randf_range(-1.0, 1.0)), rng.randf_range(5.0, 9.0)).from(Vector3(p.x, 7.5, p.z))
				tw.parallel().tween_property(b, "rotation:z", TAU, 3.0).as_relative()
			"sable_vol":
				tw.tween_property(b, "position", p + Vector3(5.0, 0.5, -2.0), rng.randf_range(4.0, 7.0)).from(p)
			_:
				tw.tween_property(b, "position", p + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6), rng.randf_range(-1.0, 1.0)), rng.randf_range(2.0, 4.0)).set_trans(Tween.TRANS_SINE)
				tw.tween_property(b, "position", p, rng.randf_range(2.0, 4.0)).set_trans(Tween.TRANS_SINE)


static func _giant_trunk(n: Node3D, pal: Dictionary, p: Vector3, rng: RandomNumberGenerator) -> void:
	var bark: Texture2D = rock_tex(Color(0.36, 0.26, 0.17), Color(0.3, 0.45, 0.2), 223)
	var t := Node3D.new()
	t.name = "TroncAncien"
	t.set_meta("piece", "TroncAncien")
	n.add_child(t)
	_cyl(t, p, 1.6, 2.2, AdvIsoPiece.H, AdvIsoRoom._mat(bark, 0.9, Vector2(3.0, 6.0)), 14)
	for k: int in range(6):
		var a: float = TAU * float(k) / 6.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		AdvIsoPiece._beam(t, p + d * 1.6 + Vector3(0, 1.4, 0), p + d * rng.randf_range(3.0, 4.2) + Vector3(0, -0.1, 0), rng.randf_range(0.35, 0.6), bark, 0.85)
	for k2: int in range(4):
		_mushroom(t, p + Vector3(rng.randf_range(1.6, 2.4), rng.randf_range(1.0, 4.0), rng.randf_range(1.6, 2.4)) * Vector3(1, 0, 1) + Vector3(0, 0, 0), rng.randf_range(0.3, 0.6), rng)


# ── Meubles du plateau (obstacles) ───────────────────────────────────────────────────────────────────────

## Construit un obstacle des salles de Nation ; false si le type est inconnu (AdvIsoPiece pose alors un pupitre).
static func obstacle(n: Node3D, pal: Dictionary, kind: String, c: Vector3, size: Vector2, along_x: bool, rng: RandomNumberGenerator) -> bool:
	var ax: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var bx: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var l: float = maxf(size.x, size.y)
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	var stone: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.15), "kind": "chateau", "moss": pal["moss"]})
	var accent: Color = pal["accent"]
	var nat: String = String(pal.get("nat", ""))
	match kind:
		"plante_pot":
			_plant_pot(n, pal, c, 1.1, rng)
		"champignon":
			_mushroom(n, c, rng.randf_range(0.9, 1.4), rng)
			_mushroom(n, c + Vector3(0.35, 0, 0.3), 0.5, rng)
		"souche":
			var bark: Texture2D = rock_tex(Color(0.36, 0.26, 0.17), Color(0.3, 0.45, 0.2), 223)
			_cyl(n, c, 0.5, 0.6, 0.8, AdvIsoRoom._mat(bark, 0.9, Vector2(2, 1)), 12)
			AdvIsoRoom._face(n, c + Vector3(0, 0.81, 0), 0.95, 0.95, "up", _tex_mat(AdvIsoRoom._glow_tex(), Color(0.75, 0.6, 0.4)))
			_mushroom(n, c + Vector3(0.45, 0.0, 0.35), 0.35, rng)
		"rocher_mousse", "rocher", "rocher_algues":
			_rock(n, pal, c, rng.randf_range(1.1, 1.4), rng)
			if kind == "rocher_algues":
				_seaweed(n, c + Vector3(0.3, 0.3, 0.3), 1.2, rng)
		"jardiniere":
			AdvIsoPiece._box(n, c - ax * (l * 0.5 - 0.2) - bx * 0.5, c + ax * (l * 0.5 - 0.2) + bx * 0.5 + Vector3(0, 0.6, 0), stone)
			AdvIsoRoom._face(n, c + Vector3(0, 0.61, 0), (l - 0.6) if along_x else 0.8, 0.8 if along_x else (l - 0.6), "up", _unlit(Color(0.3, 0.22, 0.14)))
			for k: int in range(4):
				_plant_pot(n, pal, c + ax * (-l * 0.35 + l * 0.23 * float(k)) + Vector3(0, 0.45, 0), 0.8, rng)
		"bassin_nenuphars", "mare", "oasis", "bassin", "lac_gele":
			var hs: float = l * 0.5 - 0.2
			var water: Color = {"mare": Color(0.15, 0.25, 0.18), "lac_gele": Color(0.7, 0.85, 0.95), "oasis": Color(0.2, 0.55, 0.65)}.get(kind, Color(0.2, 0.45, 0.55))
			if kind in ["bassin", "bassin_nenuphars", "oasis"]:
				var rim: Texture2D = stone if kind != "oasis" else wall_tex("gres", pal)
				for s: float in [-1.0, 1.0]:
					AdvIsoPiece._box(n, c + Vector3(-hs - 0.1, 0, s * hs - 0.15), c + Vector3(hs + 0.1, 0.45, s * hs + 0.15), rim)
					AdvIsoPiece._box(n, c + Vector3(s * hs - 0.15, 0, -hs), c + Vector3(s * hs + 0.15, 0.45, hs), rim)
			else:
				for k2: int in range(8):
					var a: float = TAU * float(k2) / 8.0
					_rock(n, pal, c + Vector3(cos(a), 0, sin(a)) * hs, 0.55, rng)
			var wf := AdvIsoRoom._face(n, c + Vector3(0, 0.3 if kind in ["bassin", "bassin_nenuphars", "oasis"] else 0.04, 0), hs * 2.0, hs * 2.0, "up", _unlit(water))
			wf.name = "Eau"
			AdvIsoRoom._face(n, wf.position + Vector3(0, 0.01, 0), hs * 2.2, hs * 2.2, "up", _tex_mat(AdvIsoRoom._glow_tex(), Color(0.7, 0.9, 1.0, 0.25), true))
			if kind in ["bassin_nenuphars", "mare", "oasis"]:
				for k3: int in range(5):
					AdvIsoRoom._face(n, c + Vector3(rng.randf_range(-hs + 0.3, hs - 0.3), wf.position.y + 0.02, rng.randf_range(-hs + 0.3, hs - 0.3)), 0.5, 0.5, "up", _tex_mat(leaf_tex(), Color(0.3, 0.6, 0.25)))
			if kind == "oasis":
				_palm(n, c + Vector3(hs * 0.6, 0, -hs * 0.6), rng)
			elif kind == "mare":
				_reeds(n, c + Vector3(hs * 0.7, 0, hs * 0.7), rng)
			elif kind == "lac_gele":
				for k4: int in range(3):
					_crystal(n, c + Vector3(rng.randf_range(-hs, hs), 0, rng.randf_range(-hs, hs)), rng.randf_range(0.6, 1.2), 0.3, Color(0.75, 0.9, 1.0), rng)
			else:
				_cyl(n, c, 0.25, 0.3, 1.3, AdvIsoRoom._mat(stone, 0.9, Vector2(1, 1)), 10)
		"arbre":
			_giant_trunk(n, pal, c, rng)
		"tronc_couche":
			var bark2: Texture2D = rock_tex(Color(0.36, 0.26, 0.17), Color(0.3, 0.45, 0.2), 223)
			var tr := _cyl(n, c, 0.45, 0.55, l - 0.3, AdvIsoRoom._mat(bark2, 0.9, Vector2(2, 3)), 12)
			tr.rotation = Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
			tr.position = c + Vector3(0, 0.5, 0)
			_mushroom(n, c + ax * 0.6 + Vector3(0, 0.8, 0), 0.35, rng)
		"enclume":
			_anvil(n, c)
		"chaudron":
			_cauldron(n, pal, c, 0.5, rng)
		"grand_chaudron":
			_cauldron(n, pal, c, 1.0, rng)
		"brasero":
			AdvIsoRoom._brazier(n, c, rng)
		"trempe":
			_barrel(n, pal, c)
			AdvIsoRoom._face(n, c + Vector3(0, 0.86, 0), 0.5, 0.5, "up", _unlit(Color(0.2, 0.3, 0.35)))
			_steam(n, c + Vector3(0, 0.9, 0), rng)
		"etabli", "table_alchimie", "table_cartes":
			var half_l: float = l * 0.5 - 0.2
			AdvIsoPiece._box(n, c - ax * half_l - bx * 0.5 + Vector3(0, 0.8, 0), c + ax * half_l + bx * 0.5 + Vector3(0, 0.95, 0), wood)
			for s2: float in [-1.0, 1.0]:
				for t2: float in [-1.0, 1.0]:
					var lp: Vector3 = c + ax * s2 * (half_l - 0.12) + bx * t2 * 0.38
					AdvIsoPiece._box(n, lp - Vector3(0.07, 0, 0.07), lp + Vector3(0.07, 0.8, 0.07), wood)
			var top: Vector3 = c + Vector3(0, 0.95, 0)
			match kind:
				"etabli":
					AdvIsoPiece._box(n, top - ax * 0.3 - bx * 0.15, top + ax * 0.1 + bx * 0.15 + Vector3(0, 0.25, 0), AdvIsoRoom._solid_tex(Color(0.3, 0.3, 0.32)))
					_wall_gear_flat(n, top + ax * 0.6 + Vector3(0, 0.02, 0), 0.5)
					AdvIsoPiece._beam(n, top - ax * 0.8 + Vector3(0, 0.03, 0), top - ax * 0.4 + bx * 0.2 + Vector3(0, 0.03, 0), 0.05, AdvIsoRoom._solid_tex(Color(0.55, 0.55, 0.6)))
				"table_alchimie":
					for k5: int in range(5):
						var fp: Vector3 = top + ax * rng.randf_range(-half_l + 0.3, half_l - 0.3) + bx * rng.randf_range(-0.25, 0.25)
						var fc: Color = [Color(0.4, 1.0, 0.5), Color(0.9, 0.4, 1.0), Color(0.4, 0.7, 1.0), accent.lightened(0.3)][k5 % 4]
						_sphere(n, fp + Vector3(0, 0.15, 0), 0.13, _unlit(fc))
						_cyl(n, fp + Vector3(0, 0.25, 0), 0.04, 0.05, 0.18, _unlit(Color(0.85, 0.9, 0.9)), 6)
						AdvIsoRoom._face(n, fp + Vector3(0, 0.02, 0), 0.7, 0.7, "up", AdvIsoPiece._glow_mat(Color(fc.r, fc.g, fc.b, 0.5)))
					AdvIsoPiece._candles(n, top + ax * (half_l - 0.25), 2, rng)
				_:
					var map := AdvIsoRoom._face(n, top + Vector3(0, 0.01, 0), (half_l * 1.6) if along_x else 0.8, 0.8 if along_x else (half_l * 1.6), "up", _unlit(Color(0.9, 0.85, 0.7)))
					map.name = "Carte"
					AdvIsoRoom._face(n, top + Vector3(0, 0.015, 0), 0.6, 0.6, "up", _tex_mat(rune_tex(), Color(0.45, 0.3, 0.15, 0.9)))
					AdvIsoPiece._candles(n, top + ax * (half_l - 0.3), 1, rng)
		"four":
			var st2: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).darkened(0.15), "kind": "donjon", "moss": pal["moss"]})
			var hs2: float = l * 0.5 - 0.15
			AdvIsoPiece._box(n, c - Vector3(hs2, 0, hs2), c + Vector3(hs2, 1.6, hs2), st2)
			_cyl(n, c + Vector3(0, 1.6, 0), 0.5, 0.9, 1.2, AdvIsoRoom._mat(st2, 0.85, Vector2(2, 1)), 10)
			_cyl(n, c + Vector3(0, 2.8, 0), 0.45, 0.45, 2.5, AdvIsoRoom._mat(st2, 0.85, Vector2(2, 2)), 10)
			for face: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0)]:
				var fc2: Vector3 = c + face * (hs2 + 0.01) + Vector3(0, 0.8, 0)
				AdvIsoRoom._face(n, fc2, 1.2, 0.9, "+z" if face.z > 0 else "+x", AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.1, 1.0)))
				AdvIsoRoom._face(n, fc2 + face * 0.02, 3.0, 2.4, "+z" if face.z > 0 else "+x", AdvIsoPiece._glow_mat(Color(1.0, 0.4, 0.1, 0.4)))
			_steam(n, c + Vector3(0, 5.3, 0), rng)
		"bassin_lave":
			var hs3: float = l * 0.5 - 0.15
			for k6: int in range(10):
				var a2: float = TAU * float(k6) / 10.0
				_crystal(n, c + Vector3(cos(a2), 0, sin(a2)) * hs3, rng.randf_range(0.4, 0.9), 0.3, Color(0.1, 0.07, 0.08), rng)
			var lv := AdvIsoRoom._face(n, c + Vector3(0, 0.05, 0), hs3 * 2.0, hs3 * 2.0, "up", _lava_mat())
			lv.name = "Lave"
			var gl := AdvIsoRoom._face(n, c + Vector3(0, 0.06, 0), hs3 * 3.2, hs3 * 3.2, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.45, 0.05, 0.7)))
			_pulse(gl, 0.45, 0.8, 1.1)
			_embers_local(n, c, rng)
		"obsidienne":
			_crystal(n, c, rng.randf_range(1.4, 2.2), 0.5, Color(0.08, 0.06, 0.1), rng)
		"faille", "faille_cristal":
			var crack_c: Color = Color(1.0, 0.45, 0.08) if kind == "faille" else accent.lightened(0.3)
			for k7: int in range(int(l / 0.6)):
				var fp2: Vector3 = c + ax * (-l * 0.5 + 0.3 + 0.6 * float(k7)) + bx * rng.randf_range(-0.2, 0.2)
				_crystal(n, fp2, rng.randf_range(0.8, 1.6), 0.35, Color(0.1, 0.07, 0.08) if kind == "faille" else accent.lightened(0.15), rng)
			var cr := AdvIsoRoom._face(n, c + Vector3(0, 0.03, 0), (l - 0.3) if along_x else 0.5, 0.5 if along_x else (l - 0.3), "up", AdvIsoPiece._glow_mat(Color(crack_c.r, crack_c.g, crack_c.b, 0.95)))
			_pulse(cr, 0.6, 1.0, 1.0)
		"pile_bocaux":
			AdvIsoPiece._box(n, c - Vector3(0.45, 0, 0.45), c + Vector3(0.45, 0.6, 0.45), wood)
			for k8: int in range(5):
				var jc: Color = [Color(0.4, 1.0, 0.5), Color(0.9, 0.4, 1.0), Color(0.4, 0.7, 1.0), Color(1.0, 0.7, 0.3)][k8 % 4]
				var jp: Vector3 = c + Vector3(rng.randf_range(-0.3, 0.3), 0.6, rng.randf_range(-0.3, 0.3))
				_cyl(n, jp, 0.1, 0.12, rng.randf_range(0.25, 0.45), _unlit(Color(jc.r, jc.g, jc.b, 0.85)), 8)
		"sarcophage":
			_sarcophagus(n, pal, c, along_x, false)
		"tombe":
			AdvIsoPiece._box(n, c + Vector3(-0.45, 0, -0.15), c + Vector3(0.45, 1.2, 0.15), stone)
			_cyl(n, c + Vector3(0, 1.0, 0), 0.45, 0.45, 0.3, AdvIsoRoom._mat(stone, 0.95, Vector2.ONE), 12).rotation.x = PI * 0.5
			AdvIsoRoom._face(n, c + Vector3(0, 0.8, 0.16), 0.5, 0.08, "+z", _unlit(Color(0.2, 0.2, 0.2)))
			AdvIsoPiece._candles(n, c + Vector3(0.3, 0, 0.45), 2, rng)
		"urne", "jarre":
			_jar(n, c, kind == "urne", rng)
			_jar(n, c + Vector3(0.35, 0, 0.3), kind == "urne", rng)
		"caveau":
			var hs4: float = l * 0.5 - 0.2
			AdvIsoPiece._box(n, c - Vector3(hs4, 0, hs4), c + Vector3(hs4, 0.4, hs4), stone)
			_sarcophagus(n, pal, c + Vector3(0, 0.4, 0), along_x, false)
			for s3: float in [-1.0, 1.0]:
				for t3: float in [-1.0, 1.0]:
					_cyl(n, c + Vector3(s3 * (hs4 - 0.2), 0.4, t3 * (hs4 - 0.2)), 0.12, 0.12, 1.4, AdvIsoRoom._mat(stone, 0.9, Vector2.ONE), 8)
					AdvIsoRoom._flame(n, c + Vector3(s3 * (hs4 - 0.2), 1.95, t3 * (hs4 - 0.2)), 0.35, rng)
		"arbre_mort":
			var dark: Texture2D = AdvIsoRoom._solid_tex(Color(0.22, 0.2, 0.18))
			AdvIsoPiece._beam(n, c, c + Vector3(0.1, 2.6, -0.1), 0.3, dark)
			for k9: int in range(4):
				var bp: Vector3 = c + Vector3(0, rng.randf_range(1.2, 2.4), 0)
				AdvIsoPiece._beam(n, bp, bp + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 0.8), rng.randf_range(-1, 1)), 0.1, dark)
		"roseaux":
			_reeds(n, c, rng)
			_reeds(n, c + Vector3(0.3, 0, 0.2), rng)
		"minerai", "tonneau", "caisses":
			if kind == "minerai":
				_rock(n, pal, c, 1.2, rng)
				for k10: int in range(3):
					_crystal(n, c + Vector3(rng.randf_range(-0.3, 0.3), 0.4, rng.randf_range(-0.3, 0.3)), rng.randf_range(0.4, 0.7), 0.15, accent.lightened(0.3), rng)
			elif kind == "tonneau":
				_barrel(n, pal, c + Vector3(-0.25, 0, 0))
				_barrel(n, pal, c + Vector3(0.3, 0, 0.25))
			else:
				AdvIsoPiece._box(n, c - Vector3(0.55, 0, 0.55), c + Vector3(0.55, 1.0, 0.55), wood)
				AdvIsoPiece._box(n, c - Vector3(0.35, -1.0, 0.3), c + Vector3(0.3, 1.6, 0.35), wood)
		"stalagmite":
			_cyl(n, c, 0.0, 0.55, rng.randf_range(1.6, 2.4), AdvIsoRoom._mat(rock_tex(pal["stone"], pal["moss"]), 0.85, Vector2(1, 2)), 7)
			_cyl(n, c + Vector3(0.35, 0, 0.3), 0.0, 0.3, 0.9, AdvIsoRoom._mat(rock_tex(pal["stone"], pal["moss"]), 0.85, Vector2(1, 1)), 7)
		"wagonnet":
			var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.4, 0.4, 0.44))
			for s4: float in [-0.4, 0.4]:
				AdvIsoPiece._box(n, c - ax * (l * 0.5) + bx * s4 - bx * 0.04, c + ax * (l * 0.5) + bx * s4 + bx * 0.04 + Vector3(0, 0.08, 0), steel)
			AdvIsoPiece._box(n, c - ax * 0.7 - bx * 0.55 + Vector3(0, 0.3, 0), c + ax * 0.7 + bx * 0.55 + Vector3(0, 1.1, 0), metal_tex(Color(0.45, 0.35, 0.25)))
			_rock(n, pal, c + Vector3(0, 1.05, 0), 0.8, rng)
			_crystal(n, c + Vector3(0.2, 1.1, 0.1), 0.5, 0.15, accent.lightened(0.3), rng)
			for s5: float in [-0.45, 0.45]:
				for t4: float in [-0.6, 0.6]:
					var wh := _cyl(n, c + ax * s5 + bx * t4 + Vector3(0, 0.25, 0), 0.22, 0.22, 0.08, _unlit(Color(0.2, 0.2, 0.22)), 10)
					wh.rotation = Vector3(PI * 0.5, 0, 0) if along_x else Vector3(0, 0, PI * 0.5)
					wh.position = c + ax * s5 + bx * t4 + Vector3(0, 0.25, 0)
		"eboulis":
			for k11: int in range(6):
				_rock(n, pal, c + Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9)), rng.randf_range(0.6, 1.2), rng)
			var wood2: Texture2D = AdvIsoRoom._wood_tex(pal)
			AdvIsoPiece._beam(n, c + Vector3(-1.0, 0.2, -0.6), c + Vector3(0.8, 1.6, 0.5), 0.25, wood2)
		"pilier_glace", "statue_gelee":
			if kind == "statue_gelee":
				AdvIsoRoom._statue(n, nat, pal, c, rng)
			_crystal(n, c, 2.4 if kind == "pilier_glace" else 2.6, 0.6, Color(0.72, 0.88, 1.0, 1.0) if kind == "pilier_glace" else Color(0.7, 0.88, 1.0, 0.55), rng)
		"bloc_glace":
			var ice: Texture2D = ice_tex(Color(0.6, 0.8, 0.95))
			AdvIsoPiece._box(n, c - ax * (l * 0.5 - 0.2) - bx * 0.5, c + ax * (l * 0.5 - 0.2) + bx * 0.5 + Vector3(0, 1.3, 0), ice)
			_crystal(n, c + ax * 0.4 + Vector3(0, 1.3, 0), 0.8, 0.3, Color(0.8, 0.92, 1.0), rng)
		"cage_oiseaux":
			_bird_cage(n, pal, c + Vector3(0, 1.5, 0), false, rng)
			AdvIsoPiece._box(n, c - Vector3(0.08, 0, 0.08), c + Vector3(0.08, 0.5, 0.08), wood)
		"perchoir_sol":
			AdvIsoPiece._box(n, c - Vector3(0.08, 0, 0.08), c + Vector3(0.08, 1.8, 0.08), wood)
			AdvIsoPiece._beam(n, c + Vector3(-0.6, 1.8, 0), c + Vector3(0.6, 1.8, 0), 0.08, wood)
			_bird(n, pal, c + Vector3(-0.35, 2.0, 0), rng)
			_bird(n, pal, c + Vector3(0.4, 2.0, 0), rng)
		"pile":
			for k12: int in range(7):
				AdvIsoPiece._book(n, c + Vector3(rng.randf_range(-0.15, 0.15), 0.14 * float(k12), rng.randf_range(-0.15, 0.15)), rng)
		"nid":
			var straw: Texture2D = AdvIsoRoom._solid_tex(Color(0.72, 0.6, 0.35))
			var hs5: float = l * 0.5 - 0.3
			for k13: int in range(16):
				var a3: float = TAU * float(k13) / 16.0
				AdvIsoPiece._beam(n, c + Vector3(cos(a3), 0, sin(a3)) * hs5 + Vector3(0, 0.3, 0), c + Vector3(cos(a3 + 0.8), 0, sin(a3 + 0.8)) * hs5 + Vector3(0, 0.55, 0), 0.12, straw)
			for k14: int in range(3):
				_sphere(n, c + Vector3(rng.randf_range(-0.5, 0.5), 0.3, rng.randf_range(-0.5, 0.5)), 0.28, _unlit(Color(0.95, 0.93, 0.85)), 1.25)
			_bird(n, pal, c + Vector3(0.6, 0.8, -0.6), rng)
		"telescope", "grand_telescope":
			var big: bool = kind == "grand_telescope"
			var brass: Texture2D = AdvIsoRoom._solid_tex(Color(0.8, 0.62, 0.28))
			for k15: int in range(3):
				var a4: float = TAU * float(k15) / 3.0
				AdvIsoPiece._beam(n, c + Vector3(cos(a4), 0, sin(a4)) * (0.6 if big else 0.4), c + Vector3(0, 1.4 if big else 1.0, 0), 0.06, wood)
			var tube := _cyl(n, Vector3.ZERO, 0.18 if big else 0.11, 0.24 if big else 0.14, 2.6 if big else 1.4, AdvIsoRoom._mat(brass, 1.0, Vector2.ONE), 10)
			tube.position = c + Vector3(0, 1.6 if big else 1.15, 0)
			tube.rotation = Vector3(-0.9, AdvIsoWorld.CAM_YAW + PI, 0)
			if big:
				AdvIsoPiece._box(n, c - Vector3(1.2, 0, 1.2), c + Vector3(1.2, 0.3, 1.2), stone)
		"sphere_armillaire", "globe":
			if kind == "globe":
				AdvIsoPiece._globe(n, pal, c)
			else:
				var brass2: StandardMaterial3D = _unlit(Color(0.85, 0.66, 0.3))
				AdvIsoPiece._box(n, c - Vector3(0.3, 0, 0.3), c + Vector3(0.3, 0.15, 0.3), wood)
				_cyl(n, c + Vector3(0, 0.15, 0), 0.05, 0.08, 0.8, brass2, 6)
				for k16: int in range(3):
					var ring := _cyl(n, Vector3.ZERO, 0.5, 0.5, 0.03, brass2, 20)
					ring.position = c + Vector3(0, 1.3, 0)
					ring.rotation = Vector3(PI * 0.5, float(k16) * PI / 3.0, 0.3 * float(k16))
				_sphere(n, c + Vector3(0, 1.3, 0), 0.14, _unlit(Color(1.0, 0.8, 0.3)))
		"colonne", "muret", "statue":
			return false
		"autel_vents":
			var hs6: float = l * 0.5 - 0.3
			AdvIsoPiece._box(n, c - Vector3(hs6, 0, hs6), c + Vector3(hs6, 0.5, hs6), stone)
			AdvIsoPiece._box(n, c - Vector3(0.5, -0.5, 0.5), c + Vector3(0.5, 1.4, 0.5), stone)
			var orb := _sphere(n, c + Vector3(0, 2.0, 0), 0.35, _unlit(Color(0.75, 0.9, 1.0)))
			orb.name = "Orbe"
			var g2 := AdvIsoRoom._face(n, c + Vector3(0, 2.0, 0.3), 2.4, 2.4, "+z", AdvIsoPiece._glow_mat(Color(0.6, 0.85, 1.0, 0.6)))
			g2.rotation.y = AdvIsoWorld.CAM_YAW
			_pulse(g2, 0.3, 0.65, 1.5)
			for k17: int in range(4):
				var bn: Vector3 = c + Vector3(cos(TAU * float(k17) / 4.0 + 0.78), 0, sin(TAU * float(k17) / 4.0 + 0.78)) * (hs6 - 0.1)
				AdvIsoRoom._standard(n, pal, bn)
		"obelisque":
			var ob_c: Color = Color(0.1, 0.08, 0.14) if String(pal.get("theme", "")) in ["rituel", "sanctuaire_ombre"] else Color(0.78, 0.64, 0.42)
			var obt: Texture2D = rock_tex(ob_c, accent, 59) if ob_c.r < 0.5 else wall_tex("gres", pal)
			AdvIsoPiece._box(n, c - Vector3(0.45, 0, 0.45), c + Vector3(0.45, 0.3, 0.45), obt)
			AdvIsoPiece._box(n, c - Vector3(0.3, -0.3, 0.3), c + Vector3(0.3, 2.6, 0.3), obt)
			_cyl(n, c + Vector3(0, 2.6, 0), 0.0, 0.36, 0.5, AdvIsoRoom._mat(obt, 1.0, Vector2.ONE), 4).rotation.y = PI * 0.25
			if ob_c.r < 0.5:
				var rune := AdvIsoRoom._face(n, c + Vector3(0, 1.6, 0.31), 0.4, 0.4, "+z", _tex_mat(rune_tex(), Color(0.7, 0.3, 1.0), true))
				_pulse(rune, 0.4, 1.0, 1.6)
				AdvIsoRoom._face(n, c + Vector3(0.31, 1.6, 0), 0.4, 0.4, "+x", _tex_mat(rune_tex(), Color(0.7, 0.3, 1.0), true))
		"autel":
			var half_l2: float = l * 0.5 - 0.25
			AdvIsoPiece._box(n, c - ax * half_l2 - bx * 0.5, c + ax * half_l2 + bx * 0.5 + Vector3(0, 1.0, 0), stone)
			AdvIsoRoom._face(n, c + Vector3(0, 1.01, 0), (half_l2 * 2.0) if along_x else 0.6, 0.6 if along_x else (half_l2 * 2.0), "up", _unlit(accent.darkened(0.2)))
			AdvIsoPiece._candles(n, c + ax * (half_l2 - 0.3) + Vector3(0, 1.0, 0), 3, rng)
			AdvIsoPiece._candles(n, c - ax * (half_l2 - 0.3) + Vector3(0, 1.0, 0), 3, rng)
			_bones(n, c + Vector3(0, 1.0, 0), rng)
		"pentacle", "portail_ombre":
			var hs7: float = l * 0.5 - 0.2
			var col: Color = Color(0.7, 0.3, 1.0)
			var circ := AdvIsoRoom._face(n, c + Vector3(0, 0.03, 0), hs7 * 2.2, hs7 * 2.2, "up", _tex_mat(rune_tex(), col, true))
			_pulse(circ, 0.5, 1.0, 1.4)
			if kind == "portail_ombre":
				for s6: float in [-1.0, 1.0]:
					AdvIsoPiece._box(n, c + ax * s6 * hs7 - Vector3(0.25, 0, 0.25), c + ax * s6 * hs7 + Vector3(0.25, 3.2, 0.25), rock_tex(Color(0.1, 0.08, 0.14), accent, 59))
				var void_m := _unlit(Color(0.05, 0.0, 0.1))
				var v := AdvIsoRoom._face(n, c + Vector3(0, 1.6, 0), (hs7 * 2.0 - 0.5), 3.0, "+z" if along_x else "+x", void_m)
				v.name = "Faille"
				var vg := AdvIsoRoom._face(n, c + Vector3(0, 1.6, 0) + (Vector3(0, 0, 0.05) if along_x else Vector3(0.05, 0, 0)), hs7 * 3.0, 4.2, "+z" if along_x else "+x", AdvIsoPiece._glow_mat(Color(0.6, 0.2, 1.0, 0.7)))
				_pulse(vg, 0.4, 0.8, 1.2)
			else:
				for k18: int in range(5):
					var a5: float = -PI * 0.5 + TAU * float(k18) / 5.0
					AdvIsoPiece._candles(n, c + Vector3(cos(a5), 0, sin(a5)) * hs7 * 0.95, 2, rng)
				_crystal(n, c, 1.2, 0.35, Color(0.25, 0.05, 0.35), rng, true)
		"cristal":
			_crystal(n, c, rng.randf_range(1.6, 2.4), 0.55, accent.lightened(0.25), rng)
		"geode_sol":
			var hs8: float = l * 0.5 - 0.2
			for k19: int in range(9):
				var a6: float = TAU * float(k19) / 9.0
				_rock(n, pal, c + Vector3(cos(a6), 0, sin(a6)) * hs8, 0.7, rng)
			for k20: int in range(7):
				_crystal(n, c + Vector3(rng.randf_range(-hs8 * 0.6, hs8 * 0.6), 0, rng.randf_range(-hs8 * 0.6, hs8 * 0.6)), rng.randf_range(0.8, 2.2), 0.35, accent.lightened(rng.randf_range(0.1, 0.4)), rng)
		"cuve":
			var hs9: float = l * 0.5 - 0.35
			_cyl(n, c, hs9, hs9, 2.0, AdvIsoRoom._mat(metal_tex(Color(0.55, 0.45, 0.32)), 0.9, Vector2(3, 1)), 16)
			var liq := _cyl(n, c + Vector3(0, 0.3, 0), hs9 - 0.1, hs9 - 0.1, 1.75, _unlit(Color(accent.r, accent.g, accent.b, 0.6).lightened(0.3)), 16)
			liq.name = "Cuve"
			AdvIsoRoom._face(n, c + Vector3(0, 2.06, 0), hs9 * 2.0, hs9 * 2.0, "up", _tex_mat(AdvIsoRoom._glow_tex(), accent.lightened(0.4), true))
			_bubbles(n, c + Vector3(0, 0.3, 0), 1.7, 4, rng)
		"engrenage":
			var gh := Node3D.new()
			gh.position = c + Vector3(0, 1.1, 0)
			gh.rotation.y = AdvIsoWorld.CAM_YAW
			n.add_child(gh)
			var gm := AdvIsoRoom._face(gh, Vector3.ZERO, 2.0, 2.0, "+z", _tex_mat(gear_tex(), Color(0.72, 0.55, 0.3)))
			gm.name = "Engrenage"
			if _anim():
				var tw: Tween = gm.create_tween().set_loops()
				tw.tween_property(gm, "rotation:z", TAU, 8.0).as_relative()
			AdvIsoPiece._box(n, c - Vector3(0.5, 0, 0.3), c + Vector3(0.5, 0.2, 0.3), metal_tex(Color(0.4, 0.38, 0.36)))
		"chaudiere":
			var cop: StandardMaterial3D = AdvIsoRoom._mat(metal_tex(Color(0.7, 0.42, 0.25)), 0.95, Vector2(2, 1))
			_cyl(n, c, 0.55, 0.6, 1.6, cop, 14)
			_sphere(n, c + Vector3(0, 1.6, 0), 0.55, cop, 0.5)
			_cyl(n, c + Vector3(0, 1.8, 0), 0.12, 0.12, 2.5, cop, 8)
			AdvIsoRoom._face(n, c + Vector3(0, 0.5, 0.61), 0.45, 0.35, "+z", AdvIsoPiece._glow_mat(Color(1.0, 0.5, 0.1, 1.0)))
			_steam(n, c + Vector3(0, 4.3, 0), rng)
		"piston":
			var steel2: Texture2D = metal_tex(Color(0.55, 0.55, 0.58))
			AdvIsoPiece._box(n, c - Vector3(0.5, 0, 0.5), c + Vector3(0.5, 0.5, 0.5), steel2)
			var rod := _cyl(n, c + Vector3(0, 0.5, 0), 0.18, 0.18, 1.2, _unlit(Color(0.75, 0.76, 0.8)), 10)
			var head := AdvIsoPiece._box(n, c - Vector3(0.42, -1.6, 0.42), c + Vector3(0.42, 1.9, 0.42), steel2)
			if _anim():
				var tw2: Tween = head.create_tween().set_loops()
				tw2.tween_property(head, "position:y", -0.5, 0.7).set_trans(Tween.TRANS_SINE)
				tw2.tween_property(head, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
				var tw3: Tween = rod.create_tween().set_loops()
				tw3.tween_property(rod, "scale:y", 0.6, 0.7).set_trans(Tween.TRANS_SINE)
				tw3.tween_property(rod, "scale:y", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		"convoyeur":
			var steel3: Texture2D = metal_tex(Color(0.4, 0.38, 0.36))
			AdvIsoPiece._box(n, c - ax * (l * 0.5 - 0.1) - bx * 0.45 + Vector3(0, 0.5, 0), c + ax * (l * 0.5 - 0.1) + bx * 0.45 + Vector3(0, 0.75, 0), steel3)
			AdvIsoRoom._face(n, c + Vector3(0, 0.76, 0), (l - 0.3) if along_x else 0.8, 0.8 if along_x else (l - 0.3), "up", _unlit(Color(0.15, 0.14, 0.13)))
			for s7: float in [-1.0, 1.0]:
				AdvIsoPiece._box(n, c + ax * s7 * (l * 0.5 - 0.4) - Vector3(0.1, 0, 0.1), c + ax * s7 * (l * 0.5 - 0.4) + Vector3(0.1, 0.5, 0.1), steel3)
			for k21: int in range(3):
				var crate: Node3D = AdvIsoPiece._box(n, c + ax * (-0.9 + 0.9 * float(k21)) - Vector3(0.25, -0.76, 0.25), c + ax * (-0.9 + 0.9 * float(k21)) + Vector3(0.25, 1.2, 0.25), wood)
				if _anim():
					var tw4: Tween = crate.create_tween().set_loops()
					tw4.tween_property(crate, "position", ax * 0.9, 2.0).from(Vector3.ZERO)
		"machine", "coeur":
			var hs10: float = l * 0.5 - 0.2
			var steel4: Texture2D = metal_tex(Color(0.5, 0.45, 0.4))
			AdvIsoPiece._box(n, c - Vector3(hs10, 0, hs10), c + Vector3(hs10, 1.2, hs10), steel4)
			var gh2 := Node3D.new()
			gh2.position = c + Vector3(0, 2.4, 0)
			gh2.rotation.y = AdvIsoWorld.CAM_YAW
			n.add_child(gh2)
			var big_g := AdvIsoRoom._face(gh2, Vector3.ZERO, 2.6, 2.6, "+z", _tex_mat(gear_tex(), Color(0.8, 0.6, 0.3)))
			var small_g := AdvIsoRoom._face(gh2, Vector3(1.3, 0.8, 0.05), 1.3, 1.3, "+z", _tex_mat(gear_tex(), Color(0.62, 0.62, 0.65)))
			if _anim():
				var tw5: Tween = big_g.create_tween().set_loops()
				tw5.tween_property(big_g, "rotation:z", TAU, 10.0).as_relative()
				var tw6: Tween = small_g.create_tween().set_loops()
				tw6.tween_property(small_g, "rotation:z", -TAU, 5.0).as_relative()
			if kind == "coeur":
				var core := _sphere(n, c + Vector3(0, 1.7, 0), 0.6, _unlit(Color(1.0, 0.6, 0.2)))
				core.name = "Coeur"
				var cg := AdvIsoRoom._face(n, c + Vector3(0, 1.7, 0.5), 3.4, 3.4, "+z", AdvIsoPiece._glow_mat(Color(1.0, 0.55, 0.15, 0.75)))
				cg.rotation.y = AdvIsoWorld.CAM_YAW
				_pulse(cg, 0.4, 0.85, 0.8)
				for s8: float in [-1.0, 1.0]:
					_cyl(n, c + Vector3(s8 * hs10 * 0.8, 1.2, -hs10 * 0.8), 0.15, 0.15, 3.0, AdvIsoRoom._mat(metal_tex(Color(0.6, 0.42, 0.25)), 0.9, Vector2(1, 3)), 8)
			_steam(n, c + Vector3(-hs10 * 0.6, 1.2, hs10 * 0.6), rng)
		"bocal":
			AdvIsoPiece._box(n, c - Vector3(0.4, 0, 0.4), c + Vector3(0.4, 0.7, 0.4), wood)
			var gl2 := _sphere(n, c + Vector3(0, 1.15, 0), 0.45, _unlit(Color(0.2, 0.55, 0.7, 0.55)))
			gl2.name = "Bocal"
			var fish2 := _billboard(n, c + Vector3(0, 1.15, 0.1), 0.35, 0.18, _tex_mat(fish_tex(), Color(1.0, 0.55, 0.15)))
			fish2.name = "Poisson"
		"corail":
			_coral(n, c, rng.randf_range(1.4, 2.2), rng)
			_coral(n, c + Vector3(0.35, 0, 0.3), 0.9, rng)
		"coquillage":
			_shell(n, c, 0.6, rng)
		"grand_coquillage":
			var hs11: float = l * 0.5 - 0.3
			var shell := _sphere(n, c + Vector3(0, 0.6, 0), hs11, _unlit(Color(1.0, 0.82, 0.75)), 0.55)
			shell.name = "Coquillage"
			for k22: int in range(7):
				var a7: float = -1.2 + 0.4 * float(k22)
				AdvIsoPiece._beam(n, c + Vector3(0, 1.1, -hs11 * 0.5), c + Vector3(sin(a7) * hs11, 0.8, cos(a7) * hs11), 0.06, AdvIsoRoom._solid_tex(Color(0.9, 0.6, 0.55)))
			var pearl := _sphere(n, c + Vector3(0.3, 1.0, 0.6), 0.35, _unlit(Color(0.98, 0.97, 1.0)))
			pearl.name = "Perle"
			var pg := AdvIsoRoom._face(n, c + Vector3(0.3, 1.0, 0.95), 1.6, 1.6, "+z", AdvIsoPiece._glow_mat(Color(0.8, 0.9, 1.0, 0.5)))
			_pulse(pg, 0.25, 0.55, 1.6)
		"ancre":
			_anchor(n, c)
		"aquarium_sol":
			_aquarium(n, pal, c, along_x, l - 0.3, 0.9, 1.3, rng)
		"epave":
			var hull: Texture2D = planks_tex(Color(0.35, 0.28, 0.2))
			var half_l3: float = l * 0.5 - 0.15
			AdvIsoPiece._box(n, c - ax * half_l3 - bx * 0.6, c + ax * half_l3 + bx * 0.6 + Vector3(0, 0.6, 0), hull)
			AdvIsoPiece._box(n, c - ax * half_l3 - bx * 0.6 + Vector3(0, 0.6, 0), c + ax * (half_l3 * 0.3) - bx * 0.45 + Vector3(0, 1.3, 0), hull)
			AdvIsoPiece._beam(n, c + ax * 0.3 + Vector3(0, 0.6, 0), c + ax * 0.9 + bx * 0.4 + Vector3(0, 3.0, 0), 0.18, hull)
			_seaweed(n, c + ax * half_l3 * 0.6 + bx * 0.4, 1.5, rng)
			_chest(n, pal, c - ax * 0.6 + Vector3(0, 0.6, 0), true)
		"pile_caisses":
			var half_l4: float = l * 0.5 - 0.6
			for k23: int in range(2):
				var bp2: Vector3 = c + ax * (-half_l4 + float(k23) * half_l4 * 2.0)
				AdvIsoPiece._box(n, bp2 - Vector3(0.55, 0, 0.55), bp2 + Vector3(0.55, 1.0, 0.55), wood)
			AdvIsoPiece._box(n, c - Vector3(0.45, -1.0, 0.45), c + Vector3(0.45, 1.8, 0.45), wood)
			_barrel(n, pal, c + bx * 0.5)
		"chargement":
			for k24: int in range(4):
				var off := Vector3(-0.45 if k24 % 2 == 0 else 0.45, 0.0, -0.45 if k24 < 2 else 0.45)
				AdvIsoPiece._box(n, c + off - Vector3(0.45, 0, 0.45), c + off + Vector3(0.45, 0.9, 0.45), wood)
			AdvIsoPiece._box(n, c - Vector3(0.5, -0.9, 0.5), c + Vector3(0.5, 1.7, 0.5), wood)
			_cyl(n, c + Vector3(0, 1.7, 0), 0.35, 0.35, 0.15, _unlit(Color(0.68, 0.56, 0.36)), 12)
			AdvIsoPiece._beam(n, c + Vector3(0, 1.85, 0), c + Vector3(0, 6.0, 0), 0.04, AdvIsoRoom._solid_tex(Color(0.68, 0.56, 0.36)))
		"tas_or", "montagne_or":
			var big2: bool = kind == "montagne_or"
			_gold_pile(n, c, (l * 0.45) if big2 else 0.6, rng)
			if big2:
				_chest(n, pal, c + Vector3(0.5, 0.5, 0.4), true)
				for k25: int in range(4):
					_jar(n, c + Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)), true, rng)
		"coffre":
			_chest(n, pal, c, rng.randf() < 0.5)
		_:
			return false
	return true


static func _wall_gear_flat(n: Node3D, p: Vector3, size: float) -> void:
	AdvIsoRoom._face(n, p, size, size, "up", _tex_mat(gear_tex(), Color(0.7, 0.55, 0.3)))


static func _embers_local(n: Node3D, c: Vector3, rng: RandomNumberGenerator) -> void:
	var m: StandardMaterial3D = _tex_mat(AdvIsoRoom._glow_tex(), Color(1.0, 0.5, 0.1, 0.95), true)
	for k: int in range(5):
		var p := c + Vector3(rng.randf_range(-0.8, 0.8), 0.2, rng.randf_range(-0.8, 0.8))
		var b := _billboard(n, p, 0.12, 0.12, m)
		if _anim():
			var tw: Tween = b.create_tween().set_loops()
			tw.tween_property(b, "position:y", 3.0, rng.randf_range(1.5, 3.0)).from(0.2)


static func _palm(n: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var trunk: Texture2D = AdvIsoRoom._solid_tex(Color(0.55, 0.42, 0.28))
	var top: Vector3 = p + Vector3(0.4, 3.2, -0.2)
	AdvIsoPiece._beam(n, p, top, 0.22, trunk)
	for k: int in range(7):
		var a: float = TAU * float(k) / 7.0
		var leaf := AdvIsoPiece._beam(n, top, top + Vector3(cos(a) * 1.4, -0.5, sin(a) * 1.4), 0.08, AdvIsoRoom._solid_tex(Color(0.3, 0.6, 0.25)))
		leaf.scale = Vector3(4.0, 0.3, 1.0)


## Ciel ouvert (salles au sommet) : deux grands fonds dégradés derrière les murets, pics lointains.
static func _sky_backdrop(n: Node3D, lo: float, rng: RandomNumberGenerator) -> void:
	var tex: Texture2D = _alpha_tex("ciel", 4, 64, func(img: Image) -> void:
		for y: int in range(64):
			var t: float = float(y) / 63.0
			var c: Color = Color(0.25, 0.45, 0.8).lerp(Color(0.85, 0.92, 1.0), pow(t, 1.5))
			for x: int in range(4):
				img.set_pixel(x, y, c))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	var d: float = 14.0
	var w: float = 90.0
	AdvIsoRoom._face(n, Vector3(lo + w * 0.4, 4.0, lo - d), w, 50.0, "+z", m).name = "Ciel"
	AdvIsoRoom._face(n, Vector3(lo - d, 4.0, lo + w * 0.4), w, 50.0, "+x", m).name = "Ciel"
	var peak: Texture2D = rock_tex(Color(0.55, 0.62, 0.75), Color(0.95, 0.97, 1.0), 241)
	for k: int in range(12):
		var along_x: bool = k % 2 == 0
		var t: float = rng.randf_range(lo - 4.0, lo + 30.0)
		var h: float = rng.randf_range(4.0, 8.0)
		var p: Vector3 = Vector3(t, -14.0, lo - d + 1.5) if along_x else Vector3(lo - d + 1.5, -14.0, t)
		var cone := _cyl(n, p, 0.0, h * 0.45, h + 10.0, AdvIsoRoom._mat(peak, 0.75, Vector2(1.0, 2.0)), 6)
		cone.name = "Pic"
