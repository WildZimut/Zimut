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
const THEMES := ["trone", "cachot", "bibliotheque"]

## Thème forcé (captures d'exemples) ; vide = choisi par le type de salle.
static var force_theme: String = ""


static func theme_for(kind: String, room: int) -> String:
	if force_theme != "":
		return force_theme
	if kind == "chateau":
		return "trone"
	return "cachot" if room % 2 == 1 else "bibliotheque"


static func build(biome: String, kind: String, room: int) -> Dictionary:
	var pal: Dictionary = AdvIsoRoom.palette(biome, kind)
	var theme: String = theme_for(kind, room)
	if theme == "cachot":
		pal["stone"] = (pal["stone"] as Color).darkened(0.12)
	var root := Node3D.new()
	root.name = "Salle"
	root.set_meta("theme", theme)
	AdvIsoWorld.decor_materials.clear()
	var span: float = float(AdvIsoRoom.N) * IsoGridView.STEP
	var lo: float = -3.0 * IsoGridView.STEP if theme == "trone" else -1.6
	var e: float = span + EDGE
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(biome + "|" + kind + "|" + str(room) + "|" + theme)) + 4242
	var door_x: float = span - 1.2 if theme != "trone" else span + 0.9

	var fl: MeshInstance3D = AdvIsoRoom._floor(pal, lo, e + 1.0, rng)
	root.add_child(fl)
	if theme == "bibliotheque":
		var wf: StandardMaterial3D = AdvIsoRoom._mat(AdvIsoRoom._wood_tex(pal), 0.62, Vector2((e - lo) / 2.0, (e - lo) / 2.0))
		AdvIsoRoom._face(root, Vector3((lo + e) * 0.5, -0.001, (lo + e) * 0.5), e - lo, e - lo, "up", wf).name = "Parquet"
		fl.visible = false
	AdvIsoRoom._board_floor(root, pal, span)
	AdvIsoRoom._contact_shadow(root, lo, e)
	_walls(root, pal, theme, lo, e, door_x)
	var door: Node3D = AdvIsoRoom._door(root, pal, door_x, lo)
	match theme:
		"trone": _trone(root, pal, kind, lo, span, e, door_x, rng)
		"cachot": _cachot(root, pal, lo, span, e, door_x, rng)
		_: _bibliotheque(root, pal, lo, span, e, door_x, rng)
	_shadows(root, lo, e)
	_frame(root, pal, theme, lo, span, e, rng)
	var portal: Node3D = AdvIsoRoom._portal(root, AdvIsoWorld.nation_dir(biome), biome, Vector3(door_x - 0.3, 0.0, lo + 1.35))
	return {
		"root": root,
		"layout": {"origin": Vector3.ZERO, "n": AdvIsoRoom.N, "obs": {}, "free": AdvIsoRoom.N * AdvIsoRoom.N},
		"portal_node": portal,
		"door": door,
		"background": Color(0.02, 0.018, 0.015),
	}


# ── Murs hauts ───────────────────────────────────────────────────────────────────────────────────────────

static func _walls(root: Node3D, pal: Dictionary, theme: String, lo: float, e: float, door_x: float) -> void:
	var tex: Texture2D = AdvIsoRoom._stone_tex(pal)
	var a: float = lo - T
	var hi: float = e + 1.2          # les murs du fond s'arrêtent dans les murs de devant
	var d0: float = door_x - AdvIsoRoom.DOOR_W * 0.5
	var d1: float = door_x + AdvIsoRoom.DOOR_W * 0.5
	AdvIsoRoom._block(root, Vector3(a, 0.0, a), Vector3(d0, H, lo), tex, 2.0, "MurFond")
	AdvIsoRoom._block(root, Vector3(d1, 0.0, a), Vector3(hi, H, lo), tex, 2.0, "MurFond")
	AdvIsoRoom._block(root, Vector3(d0, AdvIsoRoom.DOOR_H, a), Vector3(d1, H, lo), tex, 2.0, "Linteau")
	AdvIsoRoom._block(root, Vector3(a, 0.0, lo), Vector3(lo, H, hi), tex, 2.0, "MurCote")
	# soubassement : lambris (bibliothèque) ou pierre plus sombre
	var base_tex: Texture2D = AdvIsoRoom._wood_tex(pal) if theme == "bibliotheque" else AdvIsoRoom._stone_tex(
		{"stone": (pal["stone"] as Color).darkened(0.18), "kind": pal["kind"], "moss": pal["moss"]})
	var bh: float = 1.1
	AdvIsoRoom._block(root, Vector3(a, 0.0, lo), Vector3(d0 - 0.4, bh, lo + 0.12), base_tex, 1.5, "Soubassement")
	AdvIsoRoom._block(root, Vector3(d1 + 0.4, 0.0, lo), Vector3(hi, bh, lo + 0.12), base_tex, 1.5, "Soubassement")
	AdvIsoRoom._block(root, Vector3(lo, 0.0, lo + 0.12), Vector3(lo + 0.12, bh, hi), base_tex, 1.5, "Soubassement")


## Le haut des murs se perd dans l'ombre (et le bas du sol, devant, aussi) : la lumière est au centre.
static func _shadows(root: Node3D, lo: float, e: float) -> void:
	var g: Texture2D = _grad_tex()
	var hi: float = e + 1.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = g
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 2
	var top: float = 3.6
	var hh: float = H - top + 0.4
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
static func _grad_tex() -> Texture2D:
	if AdvIsoRoom._tex_cache.has("degrade"):
		return AdvIsoRoom._tex_cache["degrade"]
	var img := Image.create(4, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		var t: float = 1.0 - float(y) / 63.0
		var a: float = smoothstep(0.0, 1.0, t) * 0.93
		for x: int in range(4):
			img.set_pixel(x, y, Color(0.01, 0.008, 0.006, a))
	var tex := ImageTexture.create_from_image(img)
	AdvIsoRoom._tex_cache["degrade"] = tex
	return tex


## Le cadre : les deux murs de devant, vus de dos et en silhouette sombre — bas et ébréchés devant le plateau
## (rien ne cache une case), ils remontent jusqu'en haut aux deux bords de l'écran et ferment la pièce.
## Au-delà, le noir.
static func _frame(root: Node3D, pal: Dictionary, theme: String, lo: float, span: float, e: float, rng: RandomNumberGenerator) -> void:
	var dark: Texture2D = AdvIsoRoom._stone_tex({"stone": (pal["stone"] as Color).darkened(0.82), "kind": "donjon", "moss": (pal["moss"] as Color).darkened(0.8)})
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
			var h: float = rng.randf_range(0.5, 1.1) + pow(rise, 0.6) * (H - 1.0)
			if along_x:
				AdvIsoRoom._block(n, Vector3(t, 0.0, e), Vector3(t + w + 0.02, h, e + th), dark, 2.0, "MurAvant")
			else:
				AdvIsoRoom._block(n, Vector3(e, 0.0, t), Vector3(e + th, h, t + w + 0.02), dark, 2.0, "MurAvant")
			t += w
	# angle de devant : un pilier tronqué
	AdvIsoRoom._block(n, Vector3(e - 0.1, 0.0, e - 0.1), Vector3(e + th + 0.2, 1.6, e + th + 0.2), dark, 2.0, "MurAvant")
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
	var light: Color = Color(1.0, 0.93, 0.7)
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
	mi.material_override = _solid(Color(0.35, 0.55, 0.62))
	mi.position = p + Vector3(0, 1.2, 0)
	n.add_child(mi)
	var ring := _beam(n, p + Vector3(-0.5, 1.2, 0), p + Vector3(0.5, 1.2, 0), 0.05, AdvIsoRoom._solid_tex(Color(0.8, 0.62, 0.28)))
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
