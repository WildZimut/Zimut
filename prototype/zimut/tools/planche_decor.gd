extends SceneTree
## Passe 03 (04) — Planche de contrôle du décor : tous les sprites de décor des 10 nations posés
## sur un fond d'herbe, et liste des sprites dont le socle carré est peint dans l'image
## (règle « tout élément doit avoir l'air né du sol » : pas de dalle propre à l'image).
## Détection : bord gauche/droit du bas de l'image droits (régression linéaire, résidu < 1,6 px)
## sur une base large — le pourtour d'un socle en losange isométrique, qu'un tas ou un tronc
## organique n'a jamais.
##   godot --headless --path . -s tools/planche_decor.gd [-- sortie]
## Sortie : planche_<nation>.png + socles_detectes.txt dans `sortie` (défaut tools/planche_decor_sortie).

const CELL_PX := 132
const COLS := 10


func _init() -> void:
	_run.call_deferred()


func _linear_fit(rows: Array) -> Dictionary:
	# moindres carrés sur (y, x) : renvoie {a, b, rms}
	var n: int = rows.size()
	if n < 6:
		return {}
	var sy: float = 0.0
	var sx: float = 0.0
	for r: Array in rows:
		sy += float(r[0])
		sx += float(r[1])
	var my: float = sy / float(n)
	var mx: float = sx / float(n)
	var num: float = 0.0
	var den: float = 0.0
	for r: Array in rows:
		num += (float(r[0]) - my) * (float(r[1]) - mx)
		den += (float(r[0]) - my) * (float(r[0]) - my)
	if den <= 0.0:
		return {}
	var a: float = num / den
	var b: float = mx - a * my
	var rms: float = 0.0
	for r: Array in rows:
		var e: float = float(r[1]) - (a * float(r[0]) + b)
		rms += e * e
	return {"a": a, "b": b, "rms": sqrt(rms / float(n))}


## Socle peint dans l'image ? Base large du bas, bords droits et continus jusqu'au fond.
func _has_socle(img: Image) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var top: int = h
	var bottom: int = -1
	for y: int in range(h):
		for x: int in range(w):
			if img.get_pixel(x, y).a > 0.5:
				top = mini(top, y)
				bottom = maxi(bottom, y)
				break
	for x: int in range(w - 1, -1, -1):
		for y: int in range(h):
			if img.get_pixel(x, y).a > 0.5:
				bottom = maxi(bottom, y)
				break
	if bottom < 0 or bottom - top < 24:
		return false
	var left: Array = []
	var right: Array = []
	var y0: int = bottom - (bottom - top) / 3        # tiers inférieur : là où vit le socle
	for y: int in range(y0, bottom + 1):
		var l: int = -1
		var r: int = -1
		for x: int in range(w):
			if img.get_pixel(x, y).a > 0.5:
				l = x
				break
		for x: int in range(w - 1, -1, -1):
			if img.get_pixel(x, y).a > 0.5:
				r = x
				break
		if l < 0 or r <= l:
			continue
		left.append([y, float(l)])
		right.append([y, float(r)])
	if left.size() < 8:
		return false
	var fl: Dictionary = _linear_fit(left)
	var fr: Dictionary = _linear_fit(right)
	if fl.is_empty() or fr.is_empty():
		return false
	var w_top: float = (float(right[0][1]) - float(left[0][1]))
	var w_bot: float = (float(right[right.size() - 1][1]) - float(left[left.size() - 1][1]))
	var wide: float = maxf(w_top, w_bot)
	return fl["rms"] < 1.6 and fr["rms"] < 1.6 and wide > float(w) * 0.34


func _run() -> void:
	await process_frame
	var IW: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://tools/planche_decor_sortie"
	var base: String = out_dir.replace("res://", "")
	if base.begins_with("/"):
		DirAccess.make_dir_recursive_absolute(base)
	else:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + base))
	var retired: Array = ["rel_eboulis", "rel_aiguille"]   # retirés des familles (passe 03)
	var report: Array = []
	var grass := Color(0.37, 0.52, 0.27)
	var nations: Dictionary = IW.NATION_DIR
	for biome: String in nations.keys():
		var nat: String = String(nations[biome]) + "/"
		var dir_path: String = "res://assets/sprites/decor/" + nat
		var names: Array = []
		var d: DirAccess = DirAccess.open(ProjectSettings.globalize_path(dir_path))
		if d == null:
			continue
		for f: String in d.get_files():
			if (f.ends_with(".webp") or f.ends_with(".png")) and not f.ends_with(".import"):
				names.append(f.get_basename())
		names.sort()
		if names.is_empty():
			continue
		var rows_n: int = ceili(float(names.size()) / float(COLS))
		var board := Image.create(COLS * CELL_PX, rows_n * CELL_PX, false, Image.FORMAT_RGBA8)
		board.fill(grass)
		for i: int in range(names.size()):
			var tex: Texture2D = IW.decor_texture(nat + names[i])
			if tex == null:
				continue
			var img: Image = tex.get_image()
			img.convert(Image.FORMAT_RGBA8)
			var socle: bool = _has_socle(img)
			if socle:
				report.append("%-14s %-28s socle peint dans l'image%s" % [biome, nat + names[i],
					("  → RETIRÉ des familles (passe 03)" if retired.has(names[i]) else "")])
			var k: float = minf(float(CELL_PX - 16) / float(img.get_width()), float(CELL_PX - 22) / float(img.get_height()))
			k = minf(k, 1.0)
			var dw: int = maxi(1, int(float(img.get_width()) * k))
			var dh: int = maxi(1, int(float(img.get_height()) * k))
			img.resize(dw, dh, Image.INTERPOLATE_LANCZOS)
			var col: int = i % COLS
			var row: int = i / COLS
			var px: int = col * CELL_PX + (CELL_PX - dw) / 2
			var py: int = row * CELL_PX + (CELL_PX - 6) - dh      # pied posé sur le bas de la case
			board.blit_rect(img, Rect2i(0, 0, dw, dh), Vector2i(px, py))
		var short: String = nat.trim_suffix("/").trim_suffix("_wk").to_lower()
		var board_path: String = base + "/planche_%s.png" % short
		board.save_png(ProjectSettings.globalize_path("res://" + base + "/planche_%s.png" % short))
		print("planche : ", board_path, " (%d sprites)" % names.size())
	var txt := ""
	if report.is_empty():
		txt = "Aucun socle peint détecté.\n"
	else:
		txt = "\n".join(report) + "\n"
	var f: FileAccess = FileAccess.open("res://" + base + "/socles_detectes.txt", FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	print("socles détectés : ", report.size())
	for line: String in report:
		print("  ", line)
	quit(0)
