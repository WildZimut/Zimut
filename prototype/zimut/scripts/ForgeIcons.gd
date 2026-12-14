class_name ForgeIcons
extends RefCounted
## ForgeIcons.gd — vignettes de la Forge (V559) : un dessin par objet du catalogue, cadre de rareté,
## éclats de caractéristique, éclats de Pierre, Pierres Élémentaires et ressources.
## Les images sont générées par tools/forge_icons.py (dessin vectoriel) dans assets/ui/forge/.

const ART := "res://assets/ui/forge/"
const ACCENTS := {"à": "a", "â": "a", "ä": "a", "á": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"î": "i", "ï": "i", "í": "i", "ô": "o", "ö": "o", "ó": "o", "ù": "u", "û": "u", "ü": "u", "ú": "u",
	"ç": "c", "œ": "oe", "æ": "ae", "ñ": "n"}
## Forme générique (objet hors catalogue) selon le type, puis l'emplacement.
const TYPE_SHAPE := {"Arc": "arc", "Bâton (1 main)": "baton", "Bâton (2 mains)": "grand_baton",
	"Hache (1 main)": "hache", "Hache (2 mains)": "hache2", "Épée (1 main)": "epee", "Épée (2 mains)": "espadon",
	"Arme (1 main)": "epee", "Arme (2 mains)": "espadon", "Chapeau": "chapeau", "Amulette": "amulette"}
const SLOT_SHAPE := {"arme": "epee", "bouclier": "bouclier", "casque": "casque", "armure": "armure",
	"bottes": "bottes", "bague": "bague", "collier": "collier", "gants": "gants", "boucle_oreille": "boucle", "cape": "cape"}
## Cadre d'un éclat selon son rang.
const SHARD_FRAME := {1: "commun", 2: "commun", 3: "rare", 4: "epique", 5: "legendaire"}

static var _cache: Dictionary = {}


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t


## « Épée de lumière » -> « epee_de_lumiere » (même règle que tools/forge_icons.py).
static func slug(name: String) -> String:
	var s: String = name.to_lower()
	var out: String = ""
	var last_us: bool = false
	for ch: String in s:
		var c: String = String(ACCENTS.get(ch, ch))
		var ok: bool = true
		for cc: String in c:
			if not ((cc >= "a" and cc <= "z") or (cc >= "0" and cc <= "9")):
				ok = false
		if ok:
			out += c
			last_us = false
		elif not last_us:
			out += "_"
			last_us = true
	return out.strip_edges().trim_prefix("_").trim_suffix("_")


## Texture de l'objet : son dessin propre, sinon la forme générique de son type, sinon l'emplacement.
static func item_tex(item: Dictionary) -> Texture2D:
	var name: String = String(item.get("name", ""))
	var t: Texture2D = tex(ART + "items/%s.png" % slug(name)) if name != "" else null
	if t != null:
		return t
	var typ: String = String(item.get("type", ""))
	var shape: String = String(TYPE_SHAPE.get(typ, ""))
	if shape == "":
		shape = String(SLOT_SHAPE.get(ProgressionManager.slot_for_type(typ), "bague"))
	t = tex(ART + "items/_%s.png" % shape)
	return t if t != null else slot_tex(ProgressionManager.slot_for_type(typ))


## Icône d'un emplacement vide (ancienne tuile de catégorie).
static func slot_tex(slot: String) -> Texture2D:
	return tex(ART + "cat_%s.png" % (slot if SLOT_SHAPE.has(slot) else "bague"))


static func frame_tex(rarity: String) -> Texture2D:
	return tex(ART + "frame_%s.png" % (rarity if ["commun", "rare", "epique", "legendaire"].has(rarity) else "commun"))


static func shard_tex(stat: String) -> Texture2D:
	return tex(ART + "shard_%s.png" % stat)


static func pshard_tex(biome: String) -> Texture2D:
	return tex(ART + "pshard_%s.png" % slug(biome))


static func stone_tex(biome: String) -> Texture2D:
	return tex(ART + "stone_%s.png" % slug(biome))


## Ressource (« Fer », « Fer@3 ») : grand dessin, sinon l'ancienne icône.
static func res_tex(key: String) -> Texture2D:
	var name: String = key.split("@")[0]
	var t: Texture2D = tex(ART + "res2_%s.png" % name)
	return t if t != null else tex(ART + "res_%s.png" % name)


static func _rect(t: Texture2D, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _badge(text: String, col: Color, size: int, bg: Color = Color(0.05, 0.05, 0.08, 0.88)) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = col.darkened(0.15)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	p.add_child(l)
	return p


static func _place(parent: Control, c: Control, preset: int, dx: float, dy: float) -> void:
	parent.add_child(c)
	c.set_anchors_preset(preset)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT] else Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT] else Control.GROW_DIRECTION_END
	c.position += Vector2(dx, dy)


## Vignette carrée : cadre de rareté + dessin. Options : rank (badge « R3 »), fort (marque ❖),
## count (« ×4 » en bas à gauche), dim (grisé), empty_slot (emplacement vide, icône pâle).
static func vignette(t: Texture2D, rarity: String, px: float, opts: Dictionary = {}) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(px, px)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr: TextureRect = _rect(frame_tex(rarity), px)
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(fr)
	var ic: TextureRect = _rect(t, px)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset: float = px * 0.11
	ic.offset_left = inset
	ic.offset_top = inset
	ic.offset_right = -inset
	ic.offset_bottom = -inset
	if bool(opts.get("empty_slot", false)):
		ic.modulate = Color(0.0, 0.0, 0.0, 0.45)
	if bool(opts.get("dim", false)):
		root.modulate = Color(0.55, 0.55, 0.6, 1.0)
	root.add_child(ic)
	var fs: int = maxi(11, int(px * 0.16))
	var rank: int = int(opts.get("rank", 0))
	if rank > 0:
		_place(root, _badge("R%d" % rank, Color(1.0, 0.86, 0.45), fs), Control.PRESET_BOTTOM_RIGHT, -2, -2)
	if int(opts.get("count", -1)) >= 0:
		var n: int = int(opts["count"])
		_place(root, _badge("×%d" % n, Color(1, 1, 1) if n > 0 else Color(0.6, 0.6, 0.65), fs), Control.PRESET_BOTTOM_LEFT, 2, -2)
	if bool(opts.get("fort", false)):
		_place(root, _badge("❖", Color(0.80, 0.68, 1.0), fs), Control.PRESET_TOP_LEFT, 2, 2)
	if String(opts.get("corner", "")) != "":
		_place(root, _badge(String(opts["corner"]), Color(0.55, 0.95, 0.6), fs, Color(0.06, 0.18, 0.10, 0.92)), Control.PRESET_TOP_RIGHT, -2, 2)
	return root


static func item_vignette(item: Dictionary, px: float, opts: Dictionary = {}) -> Control:
	var o: Dictionary = opts.duplicate()
	if not o.has("rank"):
		o["rank"] = int(item.get("rank", 1))
	if not o.has("fort"):
		o["fort"] = not Shards.lines_of(item).is_empty() or not Shards.pierre_of(item).is_empty()
	return vignette(item_tex(item), String(item.get("rarity", "commun")), px, o)


## Emplacement vide : la forme générique de l'emplacement, en ombre.
static func empty_vignette(slot: String, px: float, opts: Dictionary = {}) -> Control:
	var t: Texture2D = tex(ART + "items/_%s.png" % String(SLOT_SHAPE.get(slot, "bague")))
	var o: Dictionary = opts.duplicate()
	o["empty_slot"] = true
	return vignette(t if t != null else slot_tex(slot), "commun", px, o)


static func shard_vignette(stat: String, rank: int, px: float, count: int = -1) -> Control:
	return vignette(shard_tex(stat), String(SHARD_FRAME.get(rank, "commun")), px, {"rank": rank, "count": count, "dim": count == 0})


static func res_icon(key: String, px: float) -> TextureRect:
	return _rect(res_tex(key), px)
