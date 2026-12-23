class_name AdvIsoPiece
extends RefCounted
## AdvIsoPiece.gd — une salle de donjon composée comme UNE pièce entière, cadrée autour du plateau (V552).
##
## Inspiré des salles de Dofus : l'écran entier est un seul lieu. Les murs du fond montent jusqu'en haut de l'écran
## et se perdent dans l'ombre ; le sol de la pièce s'arrête à quelques mètres du plateau ; devant, des silhouettes
## sombres (poutres, rochers, murets) ferment le cadre, et au-delà c'est le noir. Tout le décor raconte la pièce :
## salle du trône (fenêtres hautes, lustres, tapisseries), cachot (étais de bois, cellule à barreaux, chaînes,
## toiles d'araignée, chandelles au sol, trappe) ou bibliothèque (rayonnages sur deux étages, galerie, échelles,
## pupitres, livres épars).
##
## Réutilise les textures et pièces dessinées par AdvIsoRoom (dalles, pierre, bois, flammes, trône…).

const H := 13.0                   # hauteur des murs du fond : ils sortent du cadre par le haut
const T := 0.8                    # épaisseur des murs
const EDGE := 4.0                 # les murs de devant (en silhouette) sont à 4 m du plateau
const N := 12                     # cadre du plateau (cases) ; la forme jouable est découpée dedans (V554)
const FREE_MIN := 66              # cases jouables : ni trop peu (combats étouffés)…
const FREE_MAX := 94              # … ni trop (combats étirés)
const THEMES := ["trone", "cachot", "bibliotheque"]

## Une pièce maîtresse par salle, ses émaux et le nombre de motifs de sa rosace.
const INLAY := preload("res://scripts/adventure_iso/IsoInlay.gdshader")
const ROOM_ART := {
	"Forêt": {
		"serre": ["lotus", Color("9ee273"), 6],
		"bibliotheque": ["grimoire", Color("efbd6c"), 8],
		"trone": ["cerf", Color("53cf98"), 10],
		"arbre_ancien": ["ancien", Color("38e7e4"), 5],
	},
	"Brasier": {
		"forge": ["enclume", Color("ff9f3c"), 12],
		"cachot": ["cage", Color("9e87bf"), 8],
		"trone": ["belier", Color("ff682e"), 10],
		"volcan": ["oeuf", Color("ff430d"), 6],
	},
}

## Atlas 4 × 2, de gauche à droite. Même motif sur la porte et à l’ouverture.
const EMBLEMS := ["lotus", "grimoire", "cerf", "ancien", "enclume", "cage", "belier", "oeuf"]


static func _pediment(root: Node3D, art: Array, x: float, z: float) -> void:
	var atlas := preload("res://assets/sprites/decor/paysages/frontons.webp")
	var index := EMBLEMS.find(art[0])
	var size := atlas.get_size() / Vector2(4, 2)
	var crest := Sprite3D.new()
	crest.name = "Fronton"
	crest.texture = atlas
	crest.region_enabled = true
	crest.region_rect = Rect2(size * Vector2(index % 4, floori(index / 4.0)), size)
	crest.pixel_size = (AdvIsoRoom.DOOR_W + 0.62) / size.x
	crest.position = Vector3(x, AdvIsoRoom.DOOR_H + 1.68, z + 0.37)
	crest.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Passe 02 (11) : émaux du fronton accordés à la rosace de la pièce (pierre légèrement teintée).
	crest.modulate = Color("cfc6bc").lerp(art[1] as Color, 0.22)
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crest)
	crest.set_meta("light", art[1])


## Thème forcé (captures d'exemples) ; vide = choisi par le type de salle.
static var force_theme: String = ""
## Nation forcée (captures d'exemples) ; vide = celle du donjon.
static var force_biome: String = ""


## V553 : chaque Nation a ses quatre salles (AdvIsoDecor.NATION_ROOMS).
static func theme_for(biome: String, room: int) -> String:
	if force_theme != "":
		return force_theme
	return AdvIsoDecor.theme_for(biome, room)


static func build(biome: String, kind: String, room: int) -> Dictionary:
	if force_biome != "":
		biome = force_biome
	var pal: Dictionary = AdvIsoRoom.palette(biome, kind)
	var theme: String = theme_for(biome, room)
	var art: Array = ROOM_ART.get(biome, {}).get(theme, [])
	if not art.is_empty():
		pal["window"] = (art[1] as Color).lerp(Color.WHITE, 0.38)
		pal["stone"] = (pal["stone"] as Color).lerp(Color("386358") if biome == "Forêt" else Color("503442"), 0.22)
	var hand: bool = theme in AdvIsoDecor.HAND_MADE
	var sp: Dictionary = AdvIsoDecor.spec(theme)
	if theme == "cachot":
		pal["stone"] = (pal["stone"] as Color).darkened(0.12)
	pal["theme"] = theme
	pal["wall_style"] = String(sp.get("wall", "pierre"))
	var root := Node3D.new()
	root.name = "Salle"
	root.set_meta("theme", theme)
	AdvIsoWorld.decor_materials.clear()
	var span: float = float(N) * IsoGridView.STEP
	var lo: float = -3.0 * IsoGridView.STEP if theme == "trone" else -1.6
	var e: float = span + EDGE
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(biome + "|" + kind + "|" + str(room) + "|" + theme)) + 4242
	var door_x: float = span - 1.2 if theme != "trone" else span + 0.9
	var hw: float = AdvIsoDecor.wall_h(theme)

	# géométrie du combat : forme jouable découpée dans le cadre N × N, meubles posés dessus
	var cells: Dictionary = _layout_cells(theme, sp, rng)
	var shape: Dictionary = cells["play"]
	var rects: Array[Rect2i] = []
	rects.assign(cells["rects"])
	# sol de la pièce et du plateau (même matière, le plateau plus clair et cerclé d'or)
	var floor_style: String = "parquet" if theme == "bibliotheque" else String(sp.get("floor", "dalles"))
	var ftex: Texture2D = AdvIsoDecor.floor_tex(floor_style, pal)
	var rep: float = AdvIsoDecor.floor_rep(floor_style)
	var fshade: float = 0.62 if floor_style == "parquet" else 0.74
	_room_floor(root, ftex, fshade, rep, lo, e + 1.0, span)
	var void_style: String = String(VOID_BY_THEME.get(theme, "sol"))
	_board(root, ftex, rep, fshade, shape, void_style, art, biome == "Brasier", kind == "chateau")
	_void_fill(root, pal, theme, sp, void_style, shape, rng)
	AdvIsoRoom._contact_shadow(root, lo, e)
	var wtex: Texture2D = AdvIsoRoom._stone_tex(pal) if hand else AdvIsoDecor.wall_tex(String(sp.get("wall", "pierre")), pal)
	_walls(root, pal, theme, lo, e, door_x, wtex, hw)
	var door: Node3D = AdvIsoRoom._door(root, pal, door_x, lo)
	match theme:
		"trone": _trone(root, pal, kind, lo, span, e, door_x, rng)
		"cachot": _cachot(root, pal, lo, span, e, door_x, rng)
		"bibliotheque": _bibliotheque(root, pal, lo, span, e, door_x, rng)
		_: AdvIsoDecor.dress(root, pal, theme, lo, span, e, door_x, rng)
	var obs: Dictionary = _place_obstacles(root, pal, theme, shape, rects, rng, art, kind == "chateau")
	if not art.is_empty():
		_pediment(root, art, door_x, lo)
		preload("res://scripts/adventure_iso/IsoArcades.gd").new().build(root, theme, biome == "Brasier", lo, door_x)
	_shadows(root, lo, e, AdvIsoDecor.fog(theme), hw)
	_frame(root, pal, theme, lo, span, e, rng, wtex, bool(sp.get("sky", false)))
	if sp.has("tint") and art.is_empty():
		_tint(root, sp["tint"], span)
	var portal: Node3D = AdvIsoRoom._portal(root, AdvIsoWorld.nation_dir(biome), biome, Vector3(door_x - 0.3, 0.0, lo + 1.35))
	return {
		"root": root,
		"layout": {"origin": Vector3.ZERO, "n": N, "obs": obs, "free": N * N - obs.size()},
		"portal_node": portal,
		"door": door,
		"background": AdvIsoDecor.background(theme),
	}


## Voile de couleur sur toute la scène (sous l'eau : bleu ; volcan : rouge) — une grande carte tournée vers la
## caméra, dessinée après tout le reste (personnages compris).
static func _tint(root: Node3D, col: Color, span: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Voile"
	var q := QuadMesh.new()
	q.size = Vector2(400.0, 400.0)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 100
	mi.material_override = m
	mi.position = Vector3(span * 0.5, 2.0, span * 0.5) + Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Vector3(0, 0, 20.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ── Murs hauts ───────────────────────────────────────────────────────────────────────────────────────────

static func _walls(root: Node3D, pal: Dictionary, theme: String, lo: float, e: float, door_x: float, tex: Texture2D, hw: float) -> void:
	var a: float = lo - T
	var hi: float = e + 1.2          # les murs du fond s'arrêtent dans les murs de devant
	var d0: float = door_x - AdvIsoRoom.DOOR_W * 0.5
	var d1: float = door_x + AdvIsoRoom.DOOR_W * 0.5
	AdvIsoRoom._block(root, Vector3(a, 0.0, a), Vector3(d0, hw, lo), tex, 2.0, "MurFond")
	AdvIsoRoom._block(root, Vector3(d1, 0.0, a), Vector3(hi, hw, lo), tex, 2.0, "MurFond")
	if hw > AdvIsoRoom.DOOR_H:
		AdvIsoRoom._block(root, Vector3(d0, AdvIsoRoom.DOOR_H, a), Vector3(d1, hw, lo), tex, 2.0, "Linteau")
	AdvIsoRoom._block(root, Vector3(a, 0.0, lo), Vector3(lo, hw, hi), tex, 2.0, "MurCote")
	if String(pal.get("wall_style", "pierre")) in ["roche", "glace", "corail", "cristal"] and not (theme in AdvIsoDecor.HAND_MADE):
		return                                   # parois naturelles : pas de soubassement taillé
	if hw < 2.0:
		return
	# soubassement : lambris (bibliothèque) ou pierre plus sombre
	var base_tex: Texture2D = AdvIsoRoom._wood_tex(pal) if theme == "bibliotheque" else AdvIsoRoom._stone_tex(
		{"stone": (pal["stone"] as Color).darkened(0.18), "kind": pal["kind"], "moss": pal["moss"]})
	var bh: float = 1.1
	AdvIsoRoom._block(root, Vector3(a, 0.0, lo), Vector3(d0 - 0.4, bh, lo + 0.12), base_tex, 1.5, "Soubassement")
	AdvIsoRoom._block(root, Vector3(d1 + 0.4, 0.0, lo), Vector3(hi, bh, lo + 0.12), base_tex, 1.5, "Soubassement")
	AdvIsoRoom._block(root, Vector3(lo, 0.0, lo + 0.12), Vector3(lo + 0.12, bh, hi), base_tex, 1.5, "Soubassement")


## Le haut des murs se perd dans l'ombre (et le bas du sol, devant, aussi) : la lumière est au centre.
static func _shadows(root: Node3D, lo: float, e: float, col: Color, hw: float) -> void:
	var g: Texture2D = _grad_tex(col)
	var hi: float = e + 1.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = g
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 2
	var top: float = 3.6
	var hh: float = H - top + 0.4
	if hw > 4.0:
		AdvIsoRoom._face(root, Vector3((lo - T + hi) * 0.5, top + hh * 0.5, lo + 0.6), hi - lo + T, hh, "+z", m).name = "OmbreHaute"
		AdvIsoRoom._face(root, Vector3(lo + 0.6, top + hh * 0.5, (lo + hi) * 0.5), hi - lo, hh, "+x", m).name = "OmbreHaute"
	# devant, le sol s'assombrit vers le bord
	var fm: StandardMaterial3D = m.duplicate()
	var depth: float = 2.2
	var f1 := AdvIsoRoom._face(root, Vector3((lo + e) * 0.5, 0.01, e - depth * 0.5), e - lo + 2.0, depth, "up", fm)
	f1.name = "OmbreSol"
	f1.rotation = Vector3(-PI * 0.5, 0.0, PI)          # dégradé vers +z
	var f2 := AdvIsoRoom._face(root, Vector3(e - depth * 0.5, 0.01, (lo + e) * 0.5), e - lo + 2.0, depth, "up", fm.duplicate())
	f2.name = "OmbreSol"
	f2.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	f2.rotate_y(-PI * 0.5)


## Dégradé vertical : transparent en bas, noir en haut.
static func _grad_tex(col: Color = Color(0.01, 0.008, 0.006)) -> Texture2D:
	var key: String = "degrade" + col.to_html(false)
	if AdvIsoRoom._tex_cache.has(key):
		return AdvIsoRoom._tex_cache[key]
	var img := Image.create(4, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		var t: float = 1.0 - float(y) / 63.0
		var a: float = smoothstep(0.0, 1.0, t) * 0.93
		for x: int in range(4):
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	var tex := ImageTexture.create_from_image(img)
	AdvIsoRoom._tex_cache[key] = tex
	return tex


## Le cadre : les deux murs de devant, vus de dos et en silhouette sombre — bas et ébréchés devant le plateau
## (rien ne cache une case), ils remontent jusqu'en haut aux deux bords de l'écran et ferment la pièce.
## Au-delà, le noir.
static func _frame(root: Node3D, pal: Dictionary, theme: String, lo: float, span: float, e: float, rng: RandomNumberGenerator,
		wtex: Texture2D = null, sky: bool = false) -> void:
	var dark: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).darkened(0.82), "kind": "donjon", "moss": (pal["moss"] as Color).darkened(0.8)})
	var shade: float = 1.0
	if wtex != null and not (theme in AdvIsoDecor.HAND_MADE) and String(pal.get("wall_style", "pierre")) != "pierre":
		dark = wtex                      # même matière que les murs (roche, bois, métal…), très assombrie
		shade = 0.16
	var n := Node3D.new()
	n.name = "Cadre"
	n.set_meta("piece", "Cadre")
	root.add_child(n)
	var th: float = 1.2
	for along_x: bool in [true, false]:
		var t: float = lo - T - 0.4
		while t < e + th:
			var w: float = rng.randf_range(0.7, 1.6)
			var rise: float = clampf((1.2 - t) / (1.2 - (lo - T)), 0.0, 1.0)          # vers le bord de l'écran : plus haut
			var h: float = rng.randf_range(0.5, 1.1) + (0.0 if sky else pow(rise, 0.6) * (H - 1.0))
			var blk: Node3D
			if along_x:
				blk = AdvIsoRoom._block(n, Vector3(t, 0.0, e), Vector3(t + w + 0.02, h, e + th), dark, 2.0, "MurAvant")
			else:
				blk = AdvIsoRoom._block(n, Vector3(e, 0.0, t), Vector3(e + th, h, t + w + 0.02), dark, 2.0, "MurAvant")
			if shade < 1.0:
				for f: Node in blk.get_children():
					var mm: StandardMaterial3D = (f as MeshInstance3D).material_override as StandardMaterial3D
					mm.albedo_color = mm.albedo_color * shade
					mm.albedo_color.a = 1.0
			t += w
	# angle de devant : un pilier tronqué
	var corner: Node3D = AdvIsoRoom._block(n, Vector3(e - 0.1, 0.0, e - 0.1), Vector3(e + th + 0.2, 1.6, e + th + 0.2), dark, 2.0, "MurAvant")
	if shade < 1.0:
		for f2: Node in corner.get_children():
			var mm2: StandardMaterial3D = (f2 as MeshInstance3D).material_override as StandardMaterial3D
			mm2.albedo_color = mm2.albedo_color * shade
			mm2.albedo_color.a = 1.0
	if theme == "cachot":
		# poutre tombée, appuyée sur le muret de gauche
		_beam(n, Vector3(lo + 0.5, 5.5, e + 0.4), Vector3(span * 0.3, 0.3, e + 0.6), 0.5, AdvIsoRoom._solid_tex(Color(0.07, 0.05, 0.04)))


## Poutre droite de a à b (boîte orientée).
static func _beam(parent: Node3D, a: Vector3, b: Vector3, thick: float, tex: Texture2D, shade: float = 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var length: float = a.distance_to(b)
	bm.size = Vector3(thick, thick, length)
	mi.mesh = bm
	mi.material_override = AdvIsoRoom._mat(tex, shade, Vector2(1.0, maxf(1.0, length / 2.0)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = (a + b) * 0.5
	var up: Vector3 = Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
	mi.look_at_from_position(mi.position, b, up)
	mi.name = "Poutre"
	return mi


static func _glow_mat(c: Color) -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	g.albedo_texture = AdvIsoRoom._glow_tex()
	g.albedo_color = c
	g.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return g


static func _solid(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## Grappe de chandelles posées au sol (ou sur un meuble), avec halo.
static func _candles(parent: Node3D, pos: Vector3, count: int, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Chandelles"
	n.set_meta("piece", "Chandelles")
	n.position = pos
	parent.add_child(n)
	var wax: Texture2D = AdvIsoRoom._solid_tex(Color(0.93, 0.86, 0.66))
	for i: int in range(count):
		var ang: float = rng.randf() * TAU
		var r: float = rng.randf_range(0.0, 0.42)
		var p := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var h: float = rng.randf_range(0.18, 0.6)
		var w: float = rng.randf_range(0.07, 0.12)
		AdvIsoRoom._block(n, p - Vector3(w, 0, w), p + Vector3(w, h, w), wax, 1.0)
		AdvIsoRoom._flame(n, p + Vector3(0, h + 0.1, 0), 0.22, rng)
	AdvIsoRoom._face(n, Vector3(0, 0.012, 0), 2.6, 2.6, "up", _glow_mat(Color(1.0, 0.7, 0.3, 0.55)))


## Fenêtre haute : embrasure, vitrail lumineux à meneaux, et rai de lumière jusqu'au sol.
static func _window(parent: Node3D, pal: Dictionary, pos: Vector3, along_x: bool, w: float, h: float, light: Color) -> void:
	var n := Node3D.new()
	n.name = "Fenetre"
	n.set_meta("piece", "Fenetre")
	parent.add_child(n)
	var facing: String = "+z" if along_x else "+x"
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var pane := StandardMaterial3D.new()
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.albedo_color = light
	AdvIsoRoom._face(n, pos + out * 0.03, w, h, facing, pane)
	var lead: StandardMaterial3D = _solid(Color(0.12, 0.10, 0.09))
	for k: int in [-1, 1]:
		AdvIsoRoom._face(n, pos + out * 0.05 + side * (float(k) * w / 6.0), 0.09, h, facing, lead)
	AdvIsoRoom._face(n, pos + out * 0.05 + Vector3(0, h * 0.1, 0), w, 0.09, facing, lead)
	var frame: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.2), "kind": "chateau", "moss": pal["moss"]})
	var a: Vector3 = pos - side * (w * 0.5 + 0.25) - Vector3(0, h * 0.5 + 0.25, 0)
	var b: Vector3 = pos + side * (w * 0.5 + 0.25) - Vector3(0, h * 0.5, 0) + out * 0.3
	AdvIsoRoom._block(n, Vector3(minf(a.x, b.x), a.y, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), b.y, maxf(a.z, b.z)), frame, 1.0)
	# arc (linteau) au-dessus
	var c: Vector3 = pos - side * (w * 0.5 + 0.25) + Vector3(0, h * 0.5, 0)
	var d: Vector3 = pos + side * (w * 0.5 + 0.25) + Vector3(0, h * 0.5 + 0.35, 0) + out * 0.3
	AdvIsoRoom._block(n, Vector3(minf(c.x, d.x), c.y, minf(c.z, d.z)), Vector3(maxf(c.x, d.x), d.y, maxf(c.z, d.z)), frame, 1.0)
	# halo et rai de lumière (oblique, jusqu'au sol)
	AdvIsoRoom._face(n, pos + out * 0.08, w * 2.6, h * 1.6, facing, _glow_mat(Color(light.r, light.g, light.b, 0.45)))
	var shaft := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w * 1.1, pos.y + 2.0)
	shaft.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.albedo_texture = _shaft_tex()
	sm.albedo_color = Color(light.r, light.g, light.b, 0.32)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.material_override = sm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(shaft)
	var foot: Vector3 = pos * Vector3(1, 0, 1) + out * (pos.y * 0.75)
	shaft.position = (pos + foot) * 0.5
	shaft.look_at_from_position(shaft.position, shaft.position + side, (pos - foot).normalized())
	shaft.rotate_object_local(Vector3.UP, PI * 0.5)
	AdvIsoRoom._face(n, foot + Vector3(0, 0.015, 0), w * 2.0, w * 2.6, "up", _glow_mat(Color(light.r, light.g, light.b, 0.35)))


static func _shaft_tex() -> Texture2D:
	if AdvIsoRoom._tex_cache.has("rai"):
		return AdvIsoRoom._tex_cache["rai"]
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		var v: float = float(y) / 63.0
		for x: int in range(32):
			var u: float = absf(float(x) / 31.0 - 0.5) * 2.0
			var a: float = (1.0 - u * u) * (0.35 + 0.65 * v) * (0.85 + 0.15 * sin(float(x) * 1.3))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	AdvIsoRoom._tex_cache["rai"] = tex
	return tex


# ── Salle du trône ───────────────────────────────────────────────────────────────────────────────────────

static func _trone(root: Node3D, pal: Dictionary, kind: String, lo: float, span: float, e: float, door_x: float,
		rng: RandomNumberGenerator) -> void:
	var throne_x: float = span * 0.5
	AdvIsoRoom._carpet(root, pal, throne_x, lo + 2.9, e + 1.0)
	AdvIsoRoom._dais(root, pal, "chateau", throne_x, lo, rng)
	var pil: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.1), "kind": "chateau", "moss": pal["moss"]})
	var light: Color = pal.get("window", Color(1.0, 0.93, 0.7))
	# piliers engagés pleine hauteur, fenêtres hautes entre eux, tapisseries longues dessous
	var spots: Array = [lo + 1.0, span * 0.22, span * 0.78, span + 1.9]
	for t: float in [lo + 0.4, span * 0.08, span * 0.38, span * 0.62, span * 0.92, e]:
		if absf(t - door_x) > 2.0:
			AdvIsoRoom._block(root, Vector3(t - 0.5, 0.0, lo - 0.05), Vector3(t + 0.5, H, lo + 0.5), pil, 2.0, "Pilier")
		AdvIsoRoom._block(root, Vector3(lo - 0.05, 0.0, t - 0.5), Vector3(lo + 0.5, H, t + 0.5), pil, 2.0, "Pilier")
	for t2: float in [span * 0.23, span * 0.77]:
		_window(root, pal, Vector3(t2, 6.3, lo), true, 1.7, 3.4, light)
	for t3: float in [span * 0.23, span * 0.5, span * 0.77]:
		_window(root, pal, Vector3(lo, 6.3, t3), false, 1.7, 3.4, light)
	for t4: float in [span * 0.5]:
		var m: StandardMaterial3D = AdvIsoRoom._mat(AdvIsoRoom._cloth_tex(pal, false), 0.8, Vector2(1.0, 1.0))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		AdvIsoRoom._face(root, Vector3(lo + 0.06, 2.7, t4), 1.5, 3.6, "+x", m).name = "Tapisserie"
		AdvIsoRoom._shield(root, pal, Vector3(lo + 0.02, 3.4, t4), false, 0.9)
	for t5: float in [span * 0.08 + 1.5, span * 0.92 - 1.5]:
		AdvIsoRoom._torch(root, Vector3(lo + 0.02, 0.0, t5), false, rng)
	AdvIsoRoom._torch(root, Vector3(door_x - AdvIsoRoom.DOOR_W * 0.5 - 0.7, 0.0, lo + 0.02), true, rng)
	AdvIsoRoom._torch(root, Vector3(door_x + AdvIsoRoom.DOOR_W * 0.5 + 0.7, 0.0, lo + 0.02), true, rng)
	# lustres suspendus (au-dessus de la marge, pas du plateau)
	_chandelier(root, Vector3(lo + 2.2, 5.6, span * 0.5), rng)
	_chandelier(root, Vector3(span + 1.4, 5.6, lo + 2.4), rng)
	# dans les marges : bancs, coffres, armures, chandeliers sur pied
	var nat: String = String(pal.get("nat", ""))
	AdvIsoRoom._statue(root, nat, pal, Vector3(lo + 1.1, 0.0, span * 0.15), rng)
	AdvIsoRoom._statue(root, nat, pal, Vector3(lo + 1.1, 0.0, span * 0.85), rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_coffre", "acc_caisses"], Vector3(span + 1.6, 0.0, span * 0.35), 1.1, rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_banquet", "acc_banc", "acc_table"], Vector3(span * 0.25, 0.0, span + 1.4), 1.6, rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_armure", "statue"], Vector3(span + 1.5, 0.0, span * 0.72), 1.2, rng)
	_candles(root, Vector3(span + 1.3, 0.0, span + 1.2), 6, rng)
	_candles(root, Vector3(lo + 1.0, 0.0, span + 1.4), 5, rng)
	for k: int in range(2):
		AdvIsoRoom._brazier(root, Vector3(span * (0.15 + 0.7 * float(k)), 0.0, span + 2.6), rng)
		AdvIsoRoom._brazier(root, Vector3(span + 2.6, 0.0, span * (0.15 + 0.7 * float(k))), rng)
	AdvIsoRoom._standard(root, pal, Vector3(span + 2.4, 0.0, span + 2.4))


## Lustre de fer : chaîne qui monte hors cadre, couronne de chandelles.
static func _chandelier(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Lustre"
	n.set_meta("piece", "Lustre")
	n.position = pos
	parent.add_child(n)
	var iron: Texture2D = AdvIsoRoom._solid_tex(Color(0.14, 0.12, 0.10))
	AdvIsoRoom._block(n, Vector3(-0.03, 0.0, -0.03), Vector3(0.03, H - pos.y + 1.0, 0.03), iron, 1.0)
	for k: int in range(8):
		var ang: float = TAU * float(k) / 8.0
		var p := Vector3(cos(ang) * 0.9, 0.0, sin(ang) * 0.9)
		AdvIsoRoom._block(n, p - Vector3(0.06, 0.08, 0.06), p + Vector3(0.06, 0.0, 0.06), iron, 1.0)
		AdvIsoRoom._block(n, p - Vector3(0.04, 0.0, 0.04), p + Vector3(0.04, 0.22, 0.04), AdvIsoRoom._solid_tex(Color(0.93, 0.86, 0.66)), 1.0)
		AdvIsoRoom._flame(n, p + Vector3(0, 0.34, 0), 0.2, rng)
		_beam(n, Vector3.ZERO + Vector3(0, 0.6, 0), p, 0.04, iron)
	AdvIsoRoom._face(n, Vector3(0, 0.3, 0), 3.4, 3.4, "+z", _glow_mat(Color(1.0, 0.7, 0.35, 0.35)))


# ── Cachot ───────────────────────────────────────────────────────────────────────────────────────────────

static func _cachot(root: Node3D, pal: Dictionary, lo: float, span: float, e: float, door_x: float,
		rng: RandomNumberGenerator) -> void:
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	var nat: String = String(pal.get("nat", ""))
	# étais de bois contre les murs : poteaux, traverse haute, jambes de force en biais
	var posts: Array = [lo + 0.3, span * 0.3, span * 0.62, e]
	for along_x: bool in [true, false]:
		for i: int in range(posts.size()):
			var t: float = posts[i]
			if along_x and absf(t - door_x) < 2.2:
				continue
			var p: Vector3 = Vector3(t, 0.0, lo + 0.25) if along_x else Vector3(lo + 0.25, 0.0, t)
			AdvIsoRoom._block(root, p - Vector3(0.25, 0, 0.25), p + Vector3(0.25, H, 0.25), wood, 1.5, "Etai")
			if i + 1 < posts.size():
				var t2: float = posts[i + 1]
				var q: Vector3 = Vector3(t2, 0.0, lo + 0.25) if along_x else Vector3(lo + 0.25, 0.0, t2)
				_beam(root, p + Vector3(0, 6.2, 0), q + Vector3(0, 6.2, 0), 0.4, wood, 0.8)
				_beam(root, p + Vector3(0, 6.0, 0), p.lerp(q, 0.35) + Vector3(0, 7.4, 0), 0.3, wood, 0.75)
	# cellule à barreaux dans le mur de gauche
	var cz: float = span * 0.46
	var cell_w: float = 3.2
	AdvIsoRoom._face(root, Vector3(lo + 0.03, 1.4, cz), cell_w, 2.8, "+x", _solid(Color(0.03, 0.025, 0.02))).name = "Cellule"
	var bars: Texture2D = AdvIsoRoom._solid_tex(Color(0.30, 0.29, 0.30))
	for k: int in range(9):
		var z: float = cz - cell_w * 0.5 + 0.2 + float(k) * (cell_w - 0.4) / 8.0
		AdvIsoRoom._block(root, Vector3(lo + 0.15, 0.0, z - 0.04), Vector3(lo + 0.23, 2.8, z + 0.04), bars, 1.0, "Barreau")
	AdvIsoRoom._block(root, Vector3(lo + 0.1, 2.8, cz - cell_w * 0.5), Vector3(lo + 0.3, 3.05, cz + cell_w * 0.5), bars, 1.0)
	AdvIsoRoom._block(root, Vector3(lo + 0.1, 1.2, cz - cell_w * 0.5), Vector3(lo + 0.28, 1.3, cz + cell_w * 0.5), bars, 1.0)
	# chaînes pendues au mur du fond, toile d'araignée dans l'angle et sur l'étai
	for cx: float in [span * 0.15, span * 0.45]:
		_chain(root, Vector3(cx, 4.2, lo + 0.15), 2.4, true)
		_chain(root, Vector3(cx + 0.9, 4.2, lo + 0.15), 1.9, true)
	_web(root, Vector3(lo + 0.05, 6.8, lo + 0.05), 4.2)
	_web(root, Vector3(span * 0.46, 5.0, lo + 0.08), 2.8, true)
	# échelle contre le mur du fond
	_ladder(root, wood, Vector3(span * 0.8, 0.0, lo + 0.35), 4.6, true)
	# torches et chandelles
	AdvIsoRoom._torch(root, Vector3(lo + 0.02, 0.0, span * 0.15), false, rng)
	AdvIsoRoom._torch(root, Vector3(lo + 0.02, 0.0, span * 0.8), false, rng)
	AdvIsoRoom._torch(root, Vector3(door_x - AdvIsoRoom.DOOR_W * 0.5 - 0.6, 0.0, lo + 0.02), true, rng)
	_candles(root, Vector3(lo + 0.8, 0.0, span + 1.2), 7, rng)
	_candles(root, Vector3(span + 1.2, 0.0, span * 0.12), 5, rng)
	_candles(root, Vector3(span * 0.3, 0.0, lo + 0.7), 4, rng)
	_candles(root, Vector3(span + 1.0, 0.0, span + 1.0), 4, rng)
	# trappe à pointes dans la marge de devant, fers et chaîne au sol
	_trapdoor(root, pal, Vector3(span + 1.3, 0.0, span * 0.62), rng)
	_chain(root, Vector3(span * 0.6, 0.02, span + 1.5), 2.6, false)
	AdvIsoRoom._prop_at(root, nat, ["acc_tonneaux", "acc_caisses"], Vector3(span * 0.15, 0.0, span + 2.6), 1.2, rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_cranes", "acc_sacs", "acc_caisse_ouverte"], Vector3(span + 2.6, 0.0, span * 0.35), 1.1, rng)
	_candles(root, Vector3(span * 0.85, 0.0, span + 2.8), 5, rng)
	# tonneaux, caisses, crânes
	AdvIsoRoom._prop_at(root, nat, ["sal_cranes", "sal_eboulis", "acc_sacs"], Vector3(lo + 0.9, 0.0, span * 0.85 + 1.0), 1.2, rng)
	AdvIsoRoom._prop_at(root, nat, ["acc_tonneaux", "sal_reserve"], Vector3(span * 0.08, 0.0, lo + 0.9), 1.3, rng)
	AdvIsoRoom._prop_at(root, nat, ["acc_caisses", "acc_caisse_ouverte"], Vector3(span * 0.62, 0.0, lo + 0.9), 1.1, rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_cage", "acc_caisses"], Vector3(span + 1.3, 0.0, span * 0.2 + 1.6), 1.2, rng)


static func _chain(parent: Node3D, top: Vector3, length: float, hanging: bool) -> void:
	var iron: StandardMaterial3D = _solid(Color(0.24, 0.23, 0.24))
	var n := Node3D.new()
	n.name = "Chaine"
	n.set_meta("piece", "Chaine")
	parent.add_child(n)
	var links: int = int(length / 0.18)
	for k: int in range(links):
		var p: Vector3 = top - Vector3(0, 0.18 * float(k), 0) if hanging else top + Vector3(0.18 * float(k), 0, sin(float(k) * 0.5) * 0.25)
		var f: String = "+z" if hanging else "up"
		AdvIsoRoom._face(n, p, 0.12 if k % 2 == 0 else 0.05, 0.16, f, iron)
	if hanging:
		AdvIsoRoom._face(n, top - Vector3(0, 0.18 * float(links) + 0.1, -0.01), 0.3, 0.12, "+z", iron)   # fer


static func _web_tex() -> Texture2D:
	if AdvIsoRoom._tex_cache.has("toile"):
		return AdvIsoRoom._tex_cache["toile"]
	var s: int = 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Color(0.85, 0.83, 0.78, 0.75)
	# toile dans un angle (coin en haut à gauche) : rayons + arcs
	for r: int in range(9):
		var ang: float = PI * 0.5 * float(r) / 8.0
		for k: int in range(s):
			var x: int = int(cos(ang) * float(k))
			var y: int = int(sin(ang) * float(k))
			if x < s and y < s:
				img.set_pixel(x, y, c)
	for ring: int in range(1, 8):
		var rad: float = float(ring) * 16.0
		for k: int in range(200):
			var ang2: float = PI * 0.5 * float(k) / 199.0
			var sag: float = 1.0 - 0.08 * sin(fmod(ang2, PI / 16.0) * 16.0)
			var x2: int = int(cos(ang2) * rad * sag)
			var y2: int = int(sin(ang2) * rad * sag)
			if x2 < s and y2 < s:
				img.set_pixel(x2, y2, c)
	var tex := ImageTexture.create_from_image(img)
	AdvIsoRoom._tex_cache["toile"] = tex
	return tex


## Toile d'araignée accrochée dans l'angle des deux murs (ou à plat sur le mur du fond).
static func _web(parent: Node3D, corner: Vector3, size: float, flat: bool = false) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _web_tex()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var f: MeshInstance3D
	if flat:
		f = AdvIsoRoom._face(parent, corner, size, size, "+z", m)
	else:
		# tendue en biais entre les deux murs, face à la caméra
		f = AdvIsoRoom._face(parent, corner + Vector3(size * 0.35, -size * 0.35, size * 0.35), size, size, "+z", m)
		f.rotation = Vector3(0.0, AdvIsoWorld.CAM_YAW, 0.0)
	f.name = "Toile"
	f.set_meta("piece", "Toile")


static func _ladder(parent: Node3D, wood: Texture2D, foot: Vector3, h: float, along_x: bool) -> void:
	var n := Node3D.new()
	n.name = "Echelle"
	n.set_meta("piece", "Echelle")
	parent.add_child(n)
	var side: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var out: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	for s: float in [-0.3, 0.3]:
		_beam(n, foot + side * s + out * 0.9, foot + side * s + Vector3(0, h, 0), 0.1, wood)
	for k: int in range(1, int(h / 0.45)):
		var f: float = float(k) * 0.45 / h
		var p: Vector3 = foot + out * 0.9 * (1.0 - f) + Vector3(0, h * f, 0)
		_beam(n, p - side * 0.3, p + side * 0.3, 0.07, wood)


## Trappe ouverte au sol : trou sombre, rebord de planches, pointes de fer.
static func _trapdoor(parent: Node3D, pal: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Trappe"
	n.set_meta("piece", "Trappe")
	parent.add_child(n)
	AdvIsoRoom._face(n, c + Vector3(0, 0.02, 0), 1.6, 1.6, "up", _solid(Color(0.02, 0.016, 0.012)))
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	AdvIsoRoom._block(n, c + Vector3(-0.95, 0, -0.95), c + Vector3(0.95, 0.12, -0.8), wood, 1.0)
	AdvIsoRoom._block(n, c + Vector3(-0.95, 0, 0.8), c + Vector3(0.95, 0.12, 0.95), wood, 1.0)
	AdvIsoRoom._block(n, c + Vector3(-0.95, 0, -0.8), c + Vector3(-0.8, 0.12, 0.8), wood, 1.0)
	AdvIsoRoom._block(n, c + Vector3(0.8, 0, -0.8), c + Vector3(0.95, 0.12, 0.8), wood, 1.0)
	# battant rabattu
	AdvIsoRoom._block(n, c + Vector3(-0.8, 0.0, -1.9), c + Vector3(0.8, 0.1, -1.0), wood, 1.0)
	var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.55, 0.55, 0.58))
	for k: int in range(6):
		var p: Vector3 = c + Vector3(rng.randf_range(-0.55, 0.55), 0.0, rng.randf_range(-0.55, 0.55))
		AdvIsoRoom._block(n, p - Vector3(0.03, 0.0, 0.03), p + Vector3(0.03, 0.35, 0.03), steel, 1.0)


# ── Bibliothèque ─────────────────────────────────────────────────────────────────────────────────────────

static func _bibliotheque(root: Node3D, pal: Dictionary, lo: float, span: float, e: float, door_x: float,
		rng: RandomNumberGenerator) -> void:
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	var nat: String = String(pal.get("nat", ""))
	var hi: float = e - 0.1
	# rayonnages sur deux étages tout le long des murs, avec une galerie (plancher + balustrade) entre les deux
	for along_x: bool in [true, false]:
		var t: float = lo + 0.2
		while t < hi:
			var w: float = 1.7
			if along_x and t + w > door_x - AdvIsoRoom.DOOR_W * 0.5 - 0.5 and t < door_x + AdvIsoRoom.DOOR_W * 0.5 + 0.5:
				t = door_x + AdvIsoRoom.DOOR_W * 0.5 + 0.5
				continue
			for floor_y: float in [0.0, 4.1]:
				var p: Vector3 = Vector3(t + w * 0.5, floor_y, lo + 0.25) if along_x else Vector3(lo + 0.25, floor_y, t + w * 0.5)
				_shelf(root, wood, p, along_x, w, 3.3 if floor_y == 0.0 else 3.6)
			t += w + 0.12
	# galerie : plancher en surplomb et balustrade
	var gd: float = 1.3
	var gy: float = 3.75
	AdvIsoRoom._block(root, Vector3(lo, gy, lo), Vector3(hi, gy + 0.3, lo + gd), wood, 1.5, "Galerie")
	AdvIsoRoom._block(root, Vector3(lo, gy, lo + gd), Vector3(lo + gd, gy + 0.3, hi), wood, 1.5, "Galerie")
	var rail: Texture2D = AdvIsoRoom._solid_tex((pal["wood"] as Color).darkened(0.2))
	AdvIsoRoom._block(root, Vector3(lo, gy + 1.0, lo + gd - 0.1), Vector3(hi, gy + 1.12, lo + gd), rail, 1.0)
	AdvIsoRoom._block(root, Vector3(lo + gd - 0.1, gy + 1.0, lo + gd), Vector3(lo + gd, gy + 1.12, hi), rail, 1.0)
	var t2: float = lo + gd + 0.3
	while t2 < hi:
		AdvIsoRoom._block(root, Vector3(t2, gy + 0.3, lo + gd - 0.08), Vector3(t2 + 0.06, gy + 1.0, lo + gd - 0.02), rail, 1.0)
		AdvIsoRoom._block(root, Vector3(lo + gd - 0.08, gy + 0.3, t2), Vector3(lo + gd - 0.02, gy + 1.0, t2 + 0.06), rail, 1.0)
		t2 += 0.45
	# poteaux sous la galerie
	for t3: float in [span * 0.25, span * 0.7]:
		AdvIsoRoom._block(root, Vector3(t3 - 0.15, 0.0, lo + gd - 0.3), Vector3(t3 + 0.15, gy, lo + gd), wood, 1.0, "Poteau")
		AdvIsoRoom._block(root, Vector3(lo + gd - 0.3, 0.0, t3 - 0.15), Vector3(lo + gd, gy, t3 + 0.15), wood, 1.0, "Poteau")
	# échelles roulantes
	_ladder(root, wood, Vector3(span * 0.45, 0.0, lo + 0.35), gy + 0.2, true)
	_ladder(root, wood, Vector3(lo + 0.35, 0.0, span * 0.85), gy + 0.2, false)
	# vitrail au-dessus de la galerie, au fond
	_window(root, pal, Vector3(lo, 7.6, span * 0.5), false, 1.6, 2.6, Color(0.75, 0.85, 1.0))
	# lustre, pupitres, globe, livres épars
	_chandelier(root, Vector3(span + 1.3, 6.0, lo + 2.5), rng)
	_lectern(root, pal, Vector3(span + 1.3, 0.0, span * 0.45), rng)
	_lectern(root, pal, Vector3(span * 0.4, 0.0, span + 1.3), rng)
	for k: int in range(14):
		var p2: Vector3
		if rng.randf() < 0.5:
			p2 = Vector3(rng.randf_range(lo + 1.5, span + 2.0), 0.0, rng.randf_range(span + 0.4, e - 0.3))
		else:
			p2 = Vector3(rng.randf_range(span + 0.4, e - 0.3), 0.0, rng.randf_range(lo + 1.5, span + 2.0))
		_book(root, p2, rng)
	AdvIsoRoom._prop_at(root, nat, ["sal_bibliotheque", "acc_caisses"], Vector3(span + 1.4, 0.0, span * 0.15), 1.2, rng)
	_candles(root, Vector3(span + 1.0, 0.0, span + 1.2), 5, rng)
	AdvIsoRoom._torch(root, Vector3(door_x - AdvIsoRoom.DOOR_W * 0.5 - 0.6, 0.0, lo + 1.3), true, rng)


static func _shelf(parent: Node3D, wood: Texture2D, base: Vector3, along_x: bool, w: float, h: float) -> void:
	var d: float = 0.5
	var ext: Vector3 = Vector3(w * 0.5, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, w * 0.5)
	var dep: Vector3 = Vector3(0.0, 0.0, d * 0.5) if along_x else Vector3(d * 0.5, 0.0, 0.0)
	var b := AdvIsoRoom._block(parent, base - ext - dep, base + ext + dep + Vector3(0, h, 0), wood, 2.0, "Rayonnage")
	var bm: StandardMaterial3D = AdvIsoRoom._mat(AdvIsoRoom._books_tex(), 0.9 if along_x else 0.75, Vector2(1.0, h / 2.0))
	if along_x:
		AdvIsoRoom._face(b, Vector3(base.x, base.y + h * 0.5, base.z + d * 0.5 + 0.01), w - 0.16, h - 0.2, "+z", bm)
	else:
		AdvIsoRoom._face(b, Vector3(base.x + d * 0.5 + 0.01, base.y + h * 0.5, base.z), w - 0.16, h - 0.2, "+x", bm)


static func _lectern(parent: Node3D, pal: Dictionary, p: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "Pupitre"
	n.set_meta("piece", "Pupitre")
	parent.add_child(n)
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	AdvIsoRoom._block(n, p + Vector3(-0.15, 0, -0.15), p + Vector3(0.15, 1.0, 0.15), wood, 1.0)
	AdvIsoRoom._block(n, p + Vector3(-0.4, 0, -0.35), p + Vector3(0.4, 0.08, 0.35), wood, 1.0)
	AdvIsoRoom._block(n, p + Vector3(-0.45, 1.0, -0.35), p + Vector3(0.45, 1.15, 0.35), wood, 1.0)
	AdvIsoRoom._face(n, p + Vector3(0, 1.16, 0), 0.7, 0.5, "up", _solid(Color(0.93, 0.89, 0.78)))
	AdvIsoRoom._block(n, p + Vector3(-0.02, 1.15, -0.25), p + Vector3(0.02, 1.17, 0.25), AdvIsoRoom._solid_tex(Color(0.3, 0.12, 0.1)), 1.0)
	AdvIsoRoom._block(n, p + Vector3(0.3, 1.15, 0.2), p + Vector3(0.36, 1.4, 0.26), AdvIsoRoom._solid_tex(Color(0.93, 0.86, 0.66)), 1.0)
	AdvIsoRoom._flame(n, p + Vector3(0.33, 1.5, 0.23), 0.18, rng)


static func _globe(parent: Node3D, pal: Dictionary, p: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Globe"
	n.set_meta("piece", "Globe")
	parent.add_child(n)
	AdvIsoRoom._block(n, p + Vector3(-0.08, 0, -0.08), p + Vector3(0.08, 0.8, 0.08), AdvIsoRoom._wood_tex(pal), 1.0)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.45
	s.height = 0.9
	mi.mesh = s
	mi.material_override = _solid(Color(0.30, 0.48, 0.52))
	mi.scale = Vector3(0.75, 0.75, 0.75)
	mi.position = p + Vector3(0, 1.2, 0)
	n.add_child(mi)
	_box(n, p + Vector3(-0.4, 0, -0.4), p + Vector3(0.4, 0.1, 0.4), AdvIsoRoom._wood_tex(pal))
	var ring := _beam(n, p + Vector3(-0.4, 1.2, 0.05), p + Vector3(0.4, 1.2, 0.05), 0.05, AdvIsoRoom._solid_tex(Color(0.8, 0.62, 0.28)))
	ring.name = "Meridien"


static func _book(parent: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var cols: Array = [Color(0.55, 0.15, 0.12), Color(0.15, 0.30, 0.50), Color(0.20, 0.42, 0.20), Color(0.60, 0.45, 0.15)]
	var n := Node3D.new()
	n.name = "Livre"
	n.set_meta("piece", "Livre")
	n.position = p
	n.rotation.y = rng.randf() * TAU
	parent.add_child(n)
	var stack: int = rng.randi_range(1, 3)
	for k: int in range(stack):
		var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
		AdvIsoRoom._block(n, Vector3(-0.22, 0.07 * float(k), -0.16), Vector3(0.22, 0.07 * float(k + 1), 0.16), AdvIsoRoom._solid_tex(c), 1.0)


# ── Obstacles sur le plateau (V552) ──────────────────────────────────────────────────────────────────────
# Chaque salle a sa géométrie de combat : des meubles posés SUR le plateau, infranchissables et qui coupent la
# vue (type d'obstacle « decor » : la salle les dessine, IsoGridView ne pose pas de dalle). Gabarits (rectangles de
# cases), retournés ou pivotés au hasard ; on vérifie que les cases libres restent d'un seul tenant.

const OBSTACLE := "decor"
const VOID := "void"
## Formes de plateau ; chaque fiche de salle peut donner les siennes (« shapes »).
const SHAPES := ["rond", "losange", "croix", "deux_zones", "anneau", "grignote", "L", "ile"]
const SHAPES_BY_THEME := {
	"trone": ["croix", "losange", "anneau", "grignote"],
	"cachot": ["deux_zones", "L", "grignote", "croix"],
	"bibliotheque": ["L", "croix", "grignote", "deux_zones"],
	"volcan": ["ile", "anneau", "deux_zones"],
	"sommet": ["ile", "rond", "grignote", "losange"],
	"marais": ["deux_zones", "croix", "grignote", "ile"],
	"geode": ["anneau", "rond", "ile"],
	"rituel": ["anneau", "rond", "losange"],
	"sanctuaire_ombre": ["anneau", "ile", "deux_zones"],
	"coeur_mecanique": ["anneau", "croix"],
	"fonds_marins": ["rond", "ile", "grignote"],
	"glacier": ["ile", "deux_zones", "grignote"],
}
## Ce qu'il y a dans les cases du cadre hors plateau : sol de la pièce (par défaut), lave, eau, gouffre, nuages.
const VOID_BY_THEME := {
	"volcan": "lave", "marais": "eau", "glacier": "eau", "aquarium": "eau", "sommet": "nuages",
	"cachot": "gouffre", "crypte": "gouffre", "rituel": "gouffre", "sanctuaire_ombre": "gouffre", "geode": "gouffre",
	"mine": "gouffre", "mine_cristal": "gouffre", "salle_machines": "gouffre", "coeur_mecanique": "gouffre",
}
const VOID_COL := {"glacier": Color(0.16, 0.28, 0.42), "aquarium": Color(0.1, 0.32, 0.42), "marais": Color(0.12, 0.2, 0.15)}
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Cases jouables (forme) et rectangles des meubles posés dessus : {play: {case: true}, rects: [Rect2i]}.
static func _layout_cells(theme: String, sp: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var shapes: Array = SHAPES_BY_THEME.get(theme, SHAPES)
	var play: Dictionary = {}
	for tries: int in range(12):
		var kind: String = String(shapes[rng.randi_range(0, shapes.size() - 1)]) if tries < 8 else "grignote"
		play = _shape(kind, rng)
		play = _clean_shape(play, rng)
		if play.size() >= FREE_MIN and play.size() <= FREE_MAX:
			break
	var rects: Array[Rect2i] = _obstacle_rects(play, rng)
	return {"play": play, "rects": rects}


static func _in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N


## Forme brute dans le cadre N × N, orientée au hasard.
static func _shape(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var out: Dictionary = {}
	var ctr := Vector2(float(N) * 0.5 - 0.5, float(N) * 0.5 - 0.5)
	var ph: float = rng.randf() * TAU
	var r: float = rng.randf_range(5.0, 5.7)
	var w: float = rng.randf_range(2.4, 3.1)
	var dep: Array[int] = []
	for k: int in range(4 * N):
		dep.append(rng.randi_range(0, 2))
	for y: int in range(N):
		for x: int in range(N):
			var d := Vector2(x, y) - ctr
			var ang: float = atan2(d.y, d.x)
			var keep: bool = false
			match kind:
				"rond":
					keep = d.length() < r * (1.0 + 0.07 * sin(3.0 * ang + ph))
				"ile":
					keep = d.length() < (r - 0.2) * (1.0 + 0.13 * sin(3.0 * ang + ph) + 0.07 * sin(5.0 * ang - ph))
				"losange":
					keep = absf(d.x) + absf(d.y) < r + 1.8
				"croix":
					keep = (absf(d.x) < w or absf(d.y) < w) and absf(d.x) + absf(d.y) < 8.6
				"deux_zones":
					var a := Vector2(2.6, 2.6)
					var b := Vector2(8.4, 8.4)
					keep = Vector2(x, y).distance_to(a) < 3.4 or Vector2(x, y).distance_to(b) < 3.4 or (absi(x - y) <= 1 and x >= 2 and x <= 9)
				"anneau":
					keep = d.length() < r + 0.4 and d.length() > 1.9
				"L":
					keep = not (x >= 7 and y <= 4) and not (x <= 1 and y >= 10) and d.length() < 7.4
				_:
					# carré grignoté : bords rongés sur 0 à 3 cases, coins coupés
					var depth_x: int = dep[x] + dep[N + x] / 2
					var depth_y: int = dep[2 * N + y] + dep[3 * N + y] / 2
					keep = y >= dep[x] and y < N - dep[N + x] and x >= dep[2 * N + y] and x < N - dep[3 * N + y] \
						and absf(d.x) + absf(d.y) < 9.6 - float(depth_x + depth_y) * 0.2
			if keep:
				out[Vector2i(x, y)] = true
	# orientation au hasard (échange des axes, miroirs)
	var swap: bool = rng.randf() < 0.5
	var mx: bool = rng.randf() < 0.5
	var mz: bool = rng.randf() < 0.5
	var t: Dictionary = {}
	for c: Vector2i in out.keys():
		var cx: int = c.y if swap else c.x
		var cy: int = c.x if swap else c.y
		if mx:
			cx = N - 1 - cx
		if mz:
			cy = N - 1 - cy
		t[Vector2i(cx, cy)] = true
	return t


## Nettoie une forme : pas de passage d'une case de large, une seule région, taille dans les bornes.
static func _clean_shape(play: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = _unthin(play)
	var guard: int = 0
	while p.size() > FREE_MAX and guard < 60:
		guard += 1
		# trop grand : on ronge le bord, quelques cases à la fois, puis on retire les goulets ainsi créés
		var edge: Array = []
		for c: Vector2i in p.keys():
			var nb: int = 0
			for d: Vector2i in DIRS:
				nb += 1 if p.has(c + d) else 0
			if nb <= 3:
				edge.append(c)
		if edge.is_empty():
			break
		edge.sort()
		for k: int in range(mini(3, p.size() - FREE_MAX)):
			p.erase(edge[rng.randi_range(0, edge.size() - 1)])
		p = _unthin(p)
	return p


## Retire les cases d'un passage d'une case de large (pas de voisin à gauche ni à droite, ou ni devant ni
## derrière), puis garde la plus grande région ; recommence tant qu'il en reste.
static func _unthin(play: Dictionary) -> Dictionary:
	var p: Dictionary = play.duplicate()
	for pass_i: int in range(12):
		var thin: Array = []
		for c: Vector2i in p.keys():
			var h: bool = not p.has(c + Vector2i(1, 0)) and not p.has(c + Vector2i(-1, 0))
			var v: bool = not p.has(c + Vector2i(0, 1)) and not p.has(c + Vector2i(0, -1))
			if h or v:
				thin.append(c)
		for c2: Vector2i in thin:
			p.erase(c2)
		p = _largest(p)
		if thin.is_empty():
			break
	return p


static func _largest(p: Dictionary) -> Dictionary:
	var seen: Dictionary = {}
	var best: Array = []
	for s: Vector2i in p.keys():
		if seen.has(s):
			continue
		var comp: Array = [s]
		var stack: Array[Vector2i] = [s]
		seen[s] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d: Vector2i in DIRS:
				var nb: Vector2i = c + d
				if p.has(nb) and not seen.has(nb):
					seen[nb] = true
					comp.append(nb)
					stack.append(nb)
		if comp.size() > best.size():
			best = comp
	var out: Dictionary = {}
	for c2: Vector2i in best:
		out[c2] = true
	return out


## Meubles : 2 à 4 petits, parfois un long ou un carré, toujours entourés de cases jouables (aucun ne bouche
## un passage) ; les cases libres restent d'un seul tenant.
static func _obstacle_rects(play: Dictionary, rng: RandomNumberGenerator) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	var taken: Dictionary = {}
	var sizes: Array[Vector2i] = []
	if play.size() > 84 and rng.randf() < 0.6:
		sizes.append(Vector2i(2, 2))
	elif rng.randf() < 0.75:
		sizes.append(Vector2i(2, 1) if rng.randf() < 0.5 else Vector2i(1, 2))
	for k: int in range(rng.randi_range(2, 4)):
		sizes.append(Vector2i(1, 1))
	var cells: Array = play.keys()
	cells.sort()
	for sz: Vector2i in sizes:
		for attempt: int in range(80):
			var o: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
			var r := Rect2i(o, sz)
			var ok: bool = true
			for z: int in range(r.position.y - 1, r.end.y + 1):
				for x: int in range(r.position.x - 1, r.end.x + 1):
					var c := Vector2i(x, z)
					if not play.has(c) or taken.has(c):
						ok = false
			if not ok:
				continue
			var trial: Dictionary = play.duplicate()
			for z2: int in range(r.position.y, r.end.y):
				for x2: int in range(r.position.x, r.end.x):
					trial.erase(Vector2i(x2, z2))
			for t: Vector2i in taken.keys():
				trial.erase(t)
			if _largest(trial).size() != trial.size():
				continue
			rects.append(r)
			for z3: int in range(r.position.y, r.end.y):
				for x3: int in range(r.position.x, r.end.x):
					taken[Vector2i(x3, z3)] = true
			break
	return rects


static func _place_obstacles(root: Node3D, pal: Dictionary, theme: String, play: Dictionary, rects: Array[Rect2i], rng: RandomNumberGenerator, art: Array, chateau: bool = false) -> Dictionary:
	var obs: Dictionary = {}
	for y: int in range(N):
		for x: int in range(N):
			if not play.has(Vector2i(x, y)):
				obs[Vector2i(x, y)] = VOID
	var holder := Node3D.new()
	holder.name = "Obstacles"
	holder.set_meta("piece", "Obstacles")
	root.add_child(holder)
	# Préférer un meuble vers le fond. Le tirage des autres meubles est inchangé.
	var anchor := Rect2i()
	for candidate: Rect2i in rects:
		if candidate.size == Vector2i.ONE and (not anchor.has_area() or candidate.position.x + candidate.position.y < anchor.position.x + anchor.position.y):
			anchor = candidate
	for r: Rect2i in rects:
		for z: int in range(r.position.y, r.end.y):
			for x2: int in range(r.position.x, r.end.x):
				obs[Vector2i(x2, z)] = OBSTACLE
		var prop: String = String(art[0]) if r == anchor and not art.is_empty() else ""
		_obstacle(holder, pal, theme, r, rng, prop, chateau)
	return obs


# ── Sol de la pièce, du plateau et des cases hors plateau ────────────────────────────────────────────────

static func _quad(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, rep: float) -> void:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z0)
	var c := Vector3(x1, y, z1)
	var d := Vector3(x0, y, z1)
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_uv(Vector2(v.x / rep, v.z / rep))
		st.add_vertex(v)


static func _mesh_node(root: Node3D, st: SurfaceTool, mat: Material, name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _floor_mat(tex: Texture2D, shade: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = AdvIsoRoom._mat(tex, shade, Vector2.ONE)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Sol de la pièce autour du cadre du plateau (le cadre lui-même est dessiné case par case).
static func _room_floor(root: Node3D, tex: Texture2D, shade: float, rep: float, lo: float, hi: float, span: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, lo, lo, hi, 0.0, -0.001, rep)
	_quad(st, lo, 0.0, 0.0, hi, -0.001, rep)
	_quad(st, span, 0.0, hi, hi, -0.001, rep)
	_quad(st, 0.0, span, span, hi, -0.001, rep)
	_mesh_node(root, st, _floor_mat(tex, shade), "Sol")


## Plateau : cases jouables (et sous les meubles) plus claires, liseré doré tout autour de la forme ; cases hors
## plateau du cadre : sol de la pièce (style « sol ») ou rien (lave, eau, gouffre : dessinés par _void_fill).
static func _board(root: Node3D, tex: Texture2D, rep: float, shade: float, play: Dictionary, void_style: String, art: Array, fire: bool, ornate: bool = false) -> void:
	var s: float = IsoGridView.STEP
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rest := SurfaceTool.new()
	rest.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := SurfaceTool.new()
	gold.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_rest: bool = false
	var w: float = 0.12
	for y: int in range(N):
		for x: int in range(N):
			var c := Vector2i(x, y)
			var x0: float = float(x) * s
			var z0: float = float(y) * s
			if play.has(c):
				_quad(st, x0, z0, x0 + s, z0 + s, 0.002, rep)
				if not play.has(c + Vector2i(1, 0)):
					_quad(gold, x0 + s - w, z0, x0 + s, z0 + s, 0.004, 1.0)
				if not play.has(c + Vector2i(-1, 0)):
					_quad(gold, x0, z0, x0 + w, z0 + s, 0.004, 1.0)
				if not play.has(c + Vector2i(0, 1)):
					_quad(gold, x0, z0 + s - w, x0 + s, z0 + s, 0.004, 1.0)
				if not play.has(c + Vector2i(0, -1)):
					_quad(gold, x0, z0, x0 + s, z0 + w, 0.004, 1.0)
			elif void_style == "sol":
				_quad(rest, x0, z0, x0 + s, z0 + s, -0.001, rep)
				has_rest = true
	var board_mat: Material = _floor_mat(tex, 1.0)
	var trim := Color(0.86, 0.68, 0.30)
	if not art.is_empty():
		trim = Color("f49b4c") if fire else Color("cace77")
		var m := ShaderMaterial.new()
		m.shader = INLAY
		m.set_shader_parameter("paving", tex)
		m.set_shader_parameter("metal", trim)
		m.set_shader_parameter("enamel", art[1])
		# Passe 02 (11) : la rosace des salles hautes du château gagne deux motifs.
		m.set_shader_parameter("petals", float(art[2]) + (2.0 if ornate else 0.0))
		m.set_shader_parameter("fire", fire)
		m.set_shader_parameter("center", Vector2.ONE * float(N) * s * 0.5)
		m.set_shader_parameter("motion", 0.0 if GfxQuality.low() else (1.3 if fire else 0.57))
		board_mat = m
	_mesh_node(root, st, board_mat, "SolPlateau")
	_mesh_node(root, gold, _solid(trim), "Liseré")
	if has_rest:
		_mesh_node(root, rest, _floor_mat(tex, shade), "SolHorsPlateau")


## Cases du cadre hors plateau : lave (volcan), eau (marais, glacier), gouffre (cachot, sommet, géode…) ou sol
## de la pièce garni de quelques accessoires.
static func _void_fill(root: Node3D, pal: Dictionary, theme: String, sp: Dictionary, style: String, play: Dictionary, rng: RandomNumberGenerator) -> void:
	var s: float = IsoGridView.STEP
	var voids: Array[Vector2i] = []
	for y: int in range(N):
		for x: int in range(N):
			if not play.has(Vector2i(x, y)):
				voids.append(Vector2i(x, y))
	if voids.is_empty():
		return
	var n := Node3D.new()
	n.name = "HorsPlateau"
	n.set_meta("piece", "HorsPlateau")
	n.set_meta("style", style)
	root.add_child(n)
	match style:
		"lave", "eau":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for c: Vector2i in voids:
				_quad(st, float(c.x) * s, float(c.y) * s, float(c.x + 1) * s, float(c.y + 1) * s, 0.0, 6.0)
			var mat: StandardMaterial3D
			if style == "lave":
				mat = AdvIsoDecor._lava_mat()
				mat.uv1_scale = Vector3.ONE
			else:
				mat = _solid(VOID_COL.get(theme, Color(0.12, 0.22, 0.2)))
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh_node(n, st, mat, "Lave" if style == "lave" else "Eau")
			var glow_c: Color = Color(1.0, 0.45, 0.08, 0.5) if style == "lave" else Color(0.6, 0.85, 1.0, 0.12)
			for c2: Vector2i in voids:
				if rng.randf() < (0.5 if style == "lave" else 0.25):
					var g := AdvIsoRoom._face(n, Vector3((float(c2.x) + 0.5) * s, 0.01, (float(c2.y) + 0.5) * s), s * 2.2, s * 2.2, "up", _glow_mat(glow_c))
					if style == "lave":
						AdvIsoDecor._pulse(g, 0.3, 0.6, rng.randf_range(0.9, 1.6))
				if style == "eau" and rng.randf() < 0.3:
					AdvIsoRoom._face(n, Vector3((float(c2.x) + rng.randf()) * s, 0.012, (float(c2.y) + rng.randf()) * s), 0.55, 0.55, "up",
						AdvIsoDecor._tex_mat(AdvIsoDecor.leaf_tex(), Color(0.3, 0.6, 0.25)))
			# rives : pierres sombres le long du plateau
			for c3: Vector2i in voids:
				for d: Vector2i in DIRS:
					if play.has(c3 + d) and rng.randf() < 0.35:
						var p := Vector3((float(c3.x) + 0.5 + float(d.x) * 0.42) * s, 0.0, (float(c3.y) + 0.5 + float(d.y) * 0.42) * s)
						AdvIsoDecor._rock(n, pal if style == "eau" else {"stone": Color(0.12, 0.09, 0.09), "moss": Color(0.3, 0.1, 0.05)}, p, rng.randf_range(0.35, 0.6), rng)
		"gouffre", "nuages":
			var depth: float = 2.2
			var st2 := SurfaceTool.new()
			st2.begin(Mesh.PRIMITIVE_TRIANGLES)
			for c4: Vector2i in voids:
				_quad(st2, float(c4.x) * s, float(c4.y) * s, float(c4.x + 1) * s, float(c4.y + 1) * s, -depth, 2.0)
			var bottom: Color = Color(0.55, 0.75, 0.95) if style == "nuages" else Color(0.015, 0.012, 0.01)
			_mesh_node(n, st2, _solid(bottom), "Gouffre")
			if style == "nuages":
				for c5: Vector2i in voids:
					if rng.randf() < 0.4:
						var cl := AdvIsoRoom._face(n, Vector3((float(c5.x) + 0.5) * s, -depth + 0.3, (float(c5.y) + 0.5) * s), s * 2.5, s * 2.5, "up",
							AdvIsoDecor._tex_mat(AdvIsoRoom._glow_tex(), Color(1, 1, 1, 0.7)))
						cl.name = "Nuage"
			# parois du gouffre : faces verticales sous les bords du plateau (et du sol de la pièce)
			var wall: Texture2D = AdvIsoDecor.wall_tex(String(sp.get("wall", "pierre")), pal) if not (theme in AdvIsoDecor.HAND_MADE) else AdvIsoRoom._stone_tex(pal)
			var cliff := SurfaceTool.new()
			cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
			for c6: Vector2i in voids:
				var x0: float = float(c6.x) * s
				var z0: float = float(c6.y) * s
				# paroi du côté −x (vue de la caméra : face +x) si la case voisine n'est pas du vide
				if play.has(c6 + Vector2i(-1, 0)) or not _in(c6 + Vector2i(-1, 0)):
					_vquad(cliff, Vector3(x0, 0, z0), Vector3(x0, 0, z0 + s), depth)
				if play.has(c6 + Vector2i(0, -1)) or not _in(c6 + Vector2i(0, -1)):
					_vquad(cliff, Vector3(x0, 0, z0), Vector3(x0 + s, 0, z0), depth)
			var cm: StandardMaterial3D = AdvIsoRoom._mat(wall, 0.45, Vector2.ONE)
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh_node(n, cliff, cm, "Paroi")
			# la pièce tout autour : le sol du cadre sous le vide est remplacé par le gouffre (déjà le cas)
		_:
			var margin: Array = sp.get("margin", {"trone": ["brasero", "chandelles"], "bibliotheque": ["livres", "chandelles"]}.get(theme, ["chandelles", "caisses"]))
			var k: int = 0
			for c7: Vector2i in voids:
				var near: bool = false
				for d2: Vector2i in DIRS:
					near = near or play.has(c7 + d2)
				if near and rng.randf() < 0.22:
					AdvIsoDecor._margin(n, pal, String(margin[k % margin.size()]), Vector3((float(c7.x) + 0.5) * s, 0.0, (float(c7.y) + 0.5) * s), rng)
					k += 1


## Face verticale du sol (y = 0) jusqu'à −depth, de a à b.
static func _vquad(st: SurfaceTool, a: Vector3, b: Vector3, depth: float) -> void:
	var a2: Vector3 = a - Vector3(0, depth, 0)
	var b2: Vector3 = b - Vector3(0, depth, 0)
	var l: float = a.distance_to(b)
	for v: Array in [[a, Vector2(0, 0)], [b, Vector2(l / 2.0, 0)], [b2, Vector2(l / 2.0, depth / 2.0)], [a, Vector2(0, 0)], [b2, Vector2(l / 2.0, depth / 2.0)], [a2, Vector2(0, depth / 2.0)]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])


## Un meuble qui occupe le rectangle de cases `r`, choisi selon le thème et la taille.
static func _obstacle(parent: Node3D, pal: Dictionary, theme: String, r: Rect2i, rng: RandomNumberGenerator, prop: String, chateau: bool = false) -> void:
	var st: float = IsoGridView.STEP
	var c := Vector3((float(r.position.x) + float(r.size.x) * 0.5) * st, 0.0, (float(r.position.y) + float(r.size.y) * 0.5) * st)
	var size := Vector2(float(r.size.x) * st, float(r.size.y) * st)
	var along_x: bool = r.size.x >= r.size.y
	var big: bool = r.size.x > 1 or r.size.y > 1
	var square: bool = r.size.x > 1 and r.size.y > 1
	var n := Node3D.new()
	n.name = "Obstacle"
	n.set_meta("piece", "Obstacle")
	parent.add_child(n)
	# ombre au sol sous le meuble
	var sh := _solid(Color(0, 0, 0, 0.35))
	sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	AdvIsoRoom._face(n, c + Vector3(0, 0.006, 0), size.x - 0.1, size.y - 0.1, "up", sh)
	var nat: String = String(pal.get("nat", ""))
	var kinds: Array
	match theme:
		"cachot":
			kinds = ["fosse"] if square else (["chevalet", "pilori_double"] if big else ["vierge", "pilori", "cage", "billot", "brasero", "etai"])
		"trone":
			kinds = ["bassin"] if square else (["banquet", "muret"] if big else ["statue", "colonne", "brasero", "armure"])
		"bibliotheque":
			kinds = ["grande_table"] if square else (["rayonnage", "table_lecture"] if big else ["globe", "pile", "pupitre", "colonne"])
		_:
			kinds = AdvIsoDecor.obstacle_kinds(theme, "square" if square else ("big" if big else "small"))
			if kinds.is_empty():
				kinds = ["pupitre"]
	if chateau:
		# Passe 02 (11) : salles hautes du château — accessoires nobles en priorité (statue, armure, colonne…).
		var nobles: Array = (kinds as Array).filter(func(k: String) -> bool:
			return k in ["statue", "armure", "colonne", "globe", "brasero", "bassin", "banquet", "bassin", "grande_table"])
		if not nobles.is_empty():
			kinds = nobles
	var kind: String = String(kinds[rng.randi_range(0, kinds.size() - 1)])
	if prop != "":
		var card: MeshInstance3D = AdvIsoWorld.make_card("paysages/" + prop, st * 1.03)
		if card != null:
			n.set_meta("kind", prop)
			card.name = "Embleme"
			# Passe 02 (11) : la pièce maîtresse se dresse sur un socle de pierre, cerclé d'un
			# halo d'émail (statique en Économie, comme toute la rosace).
			var socle: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.3), "kind": "chateau", "moss": pal["moss"]})
			_box(n, c - Vector3(0.42, 0.0, 0.42), c + Vector3(0.42, 0.24, 0.42), socle)
			# l'émail de la rosace (pal["window"] est posé depuis art[1] quand la salle a une pièce maîtresse)
			var email: Color = (pal.get("window", (pal["accent"] as Color).lerp(Color(1.0, 0.9, 0.7), 0.6)) as Color)
			var halo := _solid(Color(email.r, email.g, email.b, 0.32))
			AdvIsoRoom._face(n, c + Vector3(0.32, 0.016, 0.32), 1.35, 1.35, "up", halo)
			card.position = c + Vector3(0.32, 0.25, 0.32)
			var mat := (card.mesh as QuadMesh).material as ShaderMaterial
			mat.set_shader_parameter("outline", 0.0)
			mat.set_shader_parameter("daylight", 0.0)
			n.add_child(card)
			return
	n.set_meta("kind", kind)
	var wood: Texture2D = AdvIsoRoom._wood_tex(pal)
	var iron: Texture2D = AdvIsoRoom._solid_tex(Color(0.22, 0.21, 0.22))
	var stone: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.15), "kind": "chateau", "moss": pal["moss"]})
	var ax: Vector3 = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var bx: Vector3 = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var l: float = maxf(size.x, size.y)
	match kind:
		"chevalet":
			# table d'étirement : plateau sur pieds, rouleaux aux deux bouts, cordes
			var half_l: float = l * 0.5 - 0.25
			_box(n, c - ax * half_l - bx * 0.45 + Vector3(0, 0.7, 0), c + ax * half_l + bx * 0.45 + Vector3(0, 0.85, 0), wood)
			for s: float in [-1.0, 1.0]:
				for t: float in [-1.0, 1.0]:
					var p: Vector3 = c + ax * s * (half_l - 0.15) + bx * t * 0.35
					_box(n, p - Vector3(0.07, 0, 0.07), p + Vector3(0.07, 0.7, 0.07), wood)
				var rp: Vector3 = c + ax * s * half_l + Vector3(0, 1.0, 0)
				_beam(n, rp - bx * 0.55, rp + bx * 0.55, 0.22, wood, 0.75)
				_box(n, rp + bx * 0.55 - Vector3(0.05, 0.3, 0.05), rp + bx * 0.6 + Vector3(0.05, 0.05, 0.05), iron)
			var rope: Texture2D = AdvIsoRoom._solid_tex(Color(0.72, 0.62, 0.42))
			for t2: float in [-0.2, 0.2]:
				_beam(n, c - ax * half_l + bx * t2 + Vector3(0, 0.95, 0), c - ax * (half_l - 0.8) + bx * t2 + Vector3(0, 0.88, 0), 0.04, rope)
				_beam(n, c + ax * half_l + bx * t2 + Vector3(0, 0.95, 0), c + ax * (half_l - 0.8) + bx * t2 + Vector3(0, 0.88, 0), 0.04, rope)
		"pilori_double", "pilori":
			var count: int = 2 if kind == "pilori_double" else 1
			for k: int in range(count):
				var p2: Vector3 = c + ax * (float(k) - float(count - 1) * 0.5) * st
				_box(n, p2 - Vector3(0.1, 0, 0.1), p2 + Vector3(0.1, 1.9, 0.1), wood)
				_box(n, p2 - bx * 0.6 + Vector3(0, 1.3, 0) - ax * 0.08, p2 + bx * 0.6 + Vector3(0, 1.6, 0) + ax * 0.08, wood)
				var hole := _solid(Color(0.05, 0.04, 0.03))
				for hx: float in [-0.35, 0.0, 0.35]:
					var hp: Vector3 = p2 + bx * hx + Vector3(0, 1.45, 0) + ax * 0.09
					AdvIsoRoom._face(n, hp + Vector3(0.0, 0.0, 0.0) if along_x else hp, 0.14 if hx == 0.0 else 0.09, 0.12, "+x" if along_x else "+z", hole)
				_box(n, p2 - Vector3(0.45, 0, 0.45), p2 + Vector3(0.45, 0.12, 0.45), wood)
		"vierge":
			# vierge de fer : sarcophage de fer clouté, entrouvert
			_box(n, c + Vector3(-0.4, 0, -0.35), c + Vector3(0.4, 2.0, 0.35), iron)
			_box(n, c + Vector3(-0.3, 1.95, -0.25), c + Vector3(0.3, 2.25, 0.25), iron)
			var spk: Texture2D = AdvIsoRoom._solid_tex(Color(0.6, 0.6, 0.62))
			for k2: int in range(5):
				var y: float = 0.35 + float(k2) * 0.35
				_box(n, c + Vector3(-0.2, y, 0.35), c + Vector3(-0.16, y + 0.04, 0.45), spk)
				_box(n, c + Vector3(0.16, y, 0.35), c + Vector3(0.2, y + 0.04, 0.45), spk)
				_box(n, c + Vector3(0.4, y, -0.15), c + Vector3(0.48, y + 0.04, -0.11), spk)
			AdvIsoRoom._face(n, c + Vector3(0, 1.7, 0.36), 0.32, 0.22, "+z", _solid(Color(0.75, 0.72, 0.65)))   # visage
		"cage":
			var bars: Texture2D = AdvIsoRoom._solid_tex(Color(0.28, 0.27, 0.28))
			_box(n, c + Vector3(-0.6, 0, -0.6), c + Vector3(0.6, 0.12, 0.6), iron)
			_box(n, c + Vector3(-0.6, 1.8, -0.6), c + Vector3(0.6, 1.92, 0.6), iron)
			for k3: int in range(6):
				var t3: float = -0.55 + float(k3) * 0.22
				for pp: Vector3 in [Vector3(t3, 0, 0.55), Vector3(0.55, 0, t3), Vector3(t3, 0, -0.55), Vector3(-0.55, 0, t3)]:
					_box(n, c + pp - Vector3(0.03, 0, 0.03), c + pp + Vector3(0.03, 1.8, 0.03), bars)
			_chain(n, c + Vector3(0, 3.6, 0), 1.6, true)
			AdvIsoRoom._face(n, c + Vector3(0.1, 0.14, 0.1), 0.5, 0.3, "up", _solid(Color(0.86, 0.84, 0.78)))     # ossements
		"billot":
			_box(n, c + Vector3(-0.5, 0, -0.5), c + Vector3(0.5, 0.75, 0.5), wood)
			_beam(n, c + Vector3(-0.1, 0.75, 0.1), c + Vector3(0.45, 1.45, -0.2), 0.08, wood)
			_box(n, c + Vector3(0.25, 1.15, -0.3), c + Vector3(0.6, 1.5, -0.24), AdvIsoRoom._solid_tex(Color(0.62, 0.62, 0.66)))
			AdvIsoRoom._face(n, c + Vector3(0, 0.76, 0), 0.6, 0.5, "up", _solid(Color(0.35, 0.08, 0.06)))
		"brasero":
			AdvIsoRoom._brazier(n, c, rng)
			if theme == "cachot":
				for k4: int in range(3):
					_beam(n, c + Vector3(-0.2 + 0.2 * float(k4), 1.3, 0.0), c + Vector3(0.4 + 0.2 * float(k4), 0.0, 0.6), 0.04, iron)
		"etai":
			_box(n, c + Vector3(-0.25, 0, -0.25), c + Vector3(0.25, H, 0.25), wood)
			_beam(n, c + Vector3(0, 2.4, 0), c + Vector3(-0.9, 3.4, 0), 0.22, wood)
			_beam(n, c + Vector3(0, 2.4, 0), c + Vector3(0, 3.4, -0.9), 0.22, wood)
			_box(n, c + Vector3(-0.45, 0, -0.45), c + Vector3(0.45, 0.2, 0.45), stone)
		"fosse":
			# fosse à pointes entourée d'un rebord de pierre, chaînes qui pendent au-dessus
			var hs: float = l * 0.5 - 0.15
			AdvIsoRoom._face(n, c + Vector3(0, 0.02, 0), hs * 2.0, hs * 2.0, "up", _solid(Color(0.02, 0.015, 0.012)))
			for s2: float in [-1.0, 1.0]:
				_box(n, c + Vector3(-hs - 0.1, 0, s2 * hs - 0.15), c + Vector3(hs + 0.1, 0.35, s2 * hs + 0.15), stone)
				_box(n, c + Vector3(s2 * hs - 0.15, 0, -hs), c + Vector3(s2 * hs + 0.15, 0.35, hs), stone)
			var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.58, 0.58, 0.6))
			for k5: int in range(12):
				var p5: Vector3 = c + Vector3(rng.randf_range(-hs + 0.3, hs - 0.3), 0.0, rng.randf_range(-hs + 0.3, hs - 0.3))
				_box(n, p5 - Vector3(0.035, 0, 0.035), p5 + Vector3(0.035, 0.3, 0.035), steel)
			_chain(n, c + Vector3(-0.6, 4.5, 0.0), 2.2, true)
			_chain(n, c + Vector3(0.6, 4.5, 0.3), 1.8, true)
		"statue":
			AdvIsoRoom._statue(n, nat, pal, c, rng)
		"armure":
			_armor(n, nat, pal, c, rng)
		"colonne":
			# colonne brisée : fût, chapiteau tombé à côté
			_box(n, c + Vector3(-0.5, 0, -0.5), c + Vector3(0.5, 0.3, 0.5), stone)
			var cyl := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.38
			cm.height = 2.0
			cyl.mesh = cm
			cyl.material_override = AdvIsoRoom._mat(stone, 0.85, Vector2(2.0, 2.0))
			cyl.position = c + Vector3(0, 1.3, 0)
			n.add_child(cyl)
			_box(n, c + Vector3(-0.3, 2.3, -0.3), c + Vector3(0.2, 2.5, 0.25), stone)
		"bassin":
			# bassin carré d'eau claire, margelle de pierre, jet au centre
			var hs2: float = l * 0.5 - 0.2
			for s3: float in [-1.0, 1.0]:
				_box(n, c + Vector3(-hs2 - 0.1, 0, s3 * hs2 - 0.15), c + Vector3(hs2 + 0.1, 0.5, s3 * hs2 + 0.15), stone)
				_box(n, c + Vector3(s3 * hs2 - 0.15, 0, -hs2), c + Vector3(s3 * hs2 + 0.15, 0.5, hs2), stone)
			AdvIsoRoom._face(n, c + Vector3(0, 0.38, 0), hs2 * 2.0, hs2 * 2.0, "up", _solid((pal["accent"] as Color).lerp(Color(0.3, 0.55, 0.75), 0.7)))
			_box(n, c + Vector3(-0.25, 0, -0.25), c + Vector3(0.25, 1.2, 0.25), stone)
			AdvIsoRoom._face(n, c + Vector3(0, 0.4, 0), hs2 * 2.4, hs2 * 2.4, "up", _glow_mat(Color(0.5, 0.75, 1.0, 0.35)))
		"banquet", "grande_table", "table_lecture":
			var half_l2: float = l * 0.5 - 0.2
			var half_w: float = (minf(size.x, size.y) * 0.5 - 0.25) if square else 0.5
			_box(n, c - ax * half_l2 - bx * half_w + Vector3(0, 0.75, 0), c + ax * half_l2 + bx * half_w + Vector3(0, 0.88, 0), wood)
			for s4: float in [-1.0, 1.0]:
				for t4: float in [-1.0, 1.0]:
					var p4: Vector3 = c + ax * s4 * (half_l2 - 0.12) + bx * t4 * (half_w - 0.12)
					_box(n, p4 - Vector3(0.07, 0, 0.07), p4 + Vector3(0.07, 0.75, 0.07), wood)
			if kind == "banquet":
				AdvIsoRoom._face(n, c + Vector3(0, 0.89, 0), (half_l2 * 2.0 if along_x else 0.5), (0.5 if along_x else half_l2 * 2.0), "up", _solid((pal["accent"] as Color).darkened(0.15)))
				for k6: int in range(3):
					var cp: Vector3 = c + ax * (-half_l2 * 0.6 + half_l2 * 0.6 * float(k6)) + Vector3(0, 0.88, 0)
					_box(n, cp - Vector3(0.05, 0, 0.05), cp + Vector3(0.05, 0.3, 0.05), AdvIsoRoom._solid_tex(Color(0.93, 0.86, 0.66)))
					AdvIsoRoom._flame(n, cp + Vector3(0, 0.42, 0), 0.2, rng)
			else:
				for k7: int in range(4):
					_book(n, c + Vector3(rng.randf_range(-half_l2 + 0.3, half_l2 - 0.3), 0.88, rng.randf_range(-0.3, 0.3)) if along_x else c + Vector3(rng.randf_range(-0.3, 0.3), 0.88, rng.randf_range(-half_l2 + 0.3, half_l2 - 0.3)), rng)
				var cp2: Vector3 = c + Vector3(0, 0.88, 0)
				_box(n, cp2 - Vector3(0.05, 0, 0.05), cp2 + Vector3(0.05, 0.3, 0.05), AdvIsoRoom._solid_tex(Color(0.93, 0.86, 0.66)))
				AdvIsoRoom._flame(n, cp2 + Vector3(0, 0.42, 0), 0.2, rng)
		"muret":
			_box(n, c - ax * (l * 0.5 - 0.15) - bx * 0.3, c + ax * (l * 0.5 - 0.15) + bx * 0.3 + Vector3(0, 1.0, 0), stone)
			AdvIsoRoom._prop_at(n, nat, ["lanterne", "acc_tonneaux"], c + Vector3(0, 1.0, 0), 0.7, rng)
		"rayonnage":
			_shelf(n, wood, c, along_x, l - 0.3, 1.6)
		"globe":
			_globe(n, pal, c)
		"pile":
			for k8: int in range(7):
				_book(n, c + Vector3(rng.randf_range(-0.15, 0.15), 0.07 * float(k8) * 2.0, rng.randf_range(-0.15, 0.15)), rng)
			_candles(n, c + Vector3(0.45, 0, 0.45), 2, rng)
		"pupitre":
			_lectern(n, pal, c, rng)
		_:
			if not AdvIsoDecor.obstacle(n, pal, kind, c, size, along_x, rng):
				_lectern(n, pal, c, rng)


static func _box(parent: Node3D, a: Vector3, b: Vector3, tex: Texture2D) -> Node3D:
	return AdvIsoRoom._block(parent, Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)),
		Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)), tex, 1.0)


static func _armor(parent: Node3D, nat: String, pal: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	var stone: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).lightened(0.2), "kind": "chateau", "moss": pal["moss"]})
	_box(parent, c + Vector3(-0.45, 0, -0.45), c + Vector3(0.45, 0.25, 0.45), stone)
	AdvIsoRoom._prop_at(parent, nat, ["sal_armure", "statue", "pl_statue"], c + Vector3(0, 0.25, 0), 1.2, rng)
	if parent.get_child_count() <= 2:
		var steel: Texture2D = AdvIsoRoom._solid_tex(Color(0.62, 0.64, 0.68))
		_box(parent, c + Vector3(-0.25, 0.25, -0.15), c + Vector3(0.25, 1.6, 0.15), steel)
		_box(parent, c + Vector3(-0.15, 1.6, -0.15), c + Vector3(0.15, 1.95, 0.15), steel)


# ── Passe 02 (12) : décor destructible dans les salles (accessoires des marges) ─────────────────
## Purement visuel : aucune case, aucun dégât, aucune collision modifiée — l'accessoire touché par
## un sort de zone disparaît pour le reste du combat (poussière + décal au sol). Réduit en Économie :
## pas de particules, le décal seul. Ne touche ni aux graines ni à la disposition des salles.

## Portée de destruction autour d'une case touchée (m) — les marges sont à ~1 case du bord.
const SHATTER_R := 2.1


## Brise les accessoires « destructible » proches des points d'impact (monde) ; retourne le nombre brisé.
static func shatter_decor(world: Node3D, pts: Array, col: Color) -> int:
	if world == null or pts.is_empty():
		return 0
	var broken: int = 0
	for w: Node in world.find_children("*", "Node3D", true, false):
		var n3 := w as Node3D
		if n3 == null or not bool(n3.get_meta("destructible", false)) or not n3.visible:
			continue
		for p: Variant in pts:
			if n3.position.distance_to(p as Vector3) <= SHATTER_R:
				n3.visible = false
				broken += 1
				_debris(world, n3.position, col)
				_scorch(world, n3.position)
				break
	return broken


## Gerbe de débris (une seule salve, auto-libérée) — Économie : rien, le décal suffit.
static func _debris(world: Node3D, at: Vector3, col: Color) -> void:
	if GfxQuality.low() or world == null or not world.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.7
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.12
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	p.mesh = q
	p.color = col.lerp(Color(0.55, 0.5, 0.42), 0.6)
	p.position = at + Vector3(0, 0.5, 0)
	world.add_child(p)
	world.get_tree().create_timer(1.4).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


## Décal au sol : une tache sombre douce (même texture de halo, assombrie), posée à l'endroit brisé.
static func _scorch(world: Node3D, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "DecalBrisure"
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = AdvIsoRoom._glow_tex()
	m.albedo_color = Color(0.08, 0.06, 0.05, 0.5)
	mi.material_override = m
	mi.rotation.x = -PI * 0.5
	mi.position = at + Vector3(0, 0.02, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
