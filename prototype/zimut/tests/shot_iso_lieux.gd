extends SceneTree
## Captures des grands bâtiments, sites et entrées de donjon de la vue Iso (Sylve par défaut).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --resolution 1280x720 --path . -s tests/shot_iso_lieux.gd -- <dossier> [zone]
func _init() -> void:
	_boot.call_deferred()


var AT: GDScript
var IW: GDScript
var DG: GDScript


func _near_walkable(zone: String, c: Vector2i) -> Vector2i:
	if AT.walkable(zone, c):
		return c
	for r: int in range(1, 6):
		for d: Vector2i in [Vector2i(r, r), Vector2i(r, 0), Vector2i(0, r), Vector2i(r, -1), Vector2i(-1, r), Vector2i(-r, 0), Vector2i(0, -r)]:
			if AT.walkable(zone, c + d):
				return c + d
	return c


func _boot() -> void:
	create_timer(280.0).timeout.connect(func() -> void: print("délai dépassé"); quit(2))
	AT = load("res://scripts/AdventureTerrain.gd")
	IW = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	DG = load("res://scripts/Dungeons.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	var zone: String = args[1] if args.size() > 1 else "foret_sylve"
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var t: Dictionary = AT.zone_terrain(zone)
	var ham: Dictionary = IW.hamlet_cells(t)
	var spots: Dictionary = {}
	for c: Vector2i in ham.keys():
		var v: String = String(ham[c])
		if v.begins_with("grand") and not spots.has("grand"):
			spots["grand"] = c + Vector2i(3, 2)
		elif v.begins_with("site#") and not spots.has("site"):
			spots["site"] = c + Vector2i(3, 2)
	var pois: Dictionary = pm.pois_of(zone)
	for k: String in pois.keys():
		if DG.is_dungeon(pois[k]) and not spots.has("donjon"):
			spots["donjon"] = AT.parse(k) + Vector2i(2, 1)
	var br: Array = t.get("bridges", [])
	if not br.is_empty():
		spots["pont"] = (br[br.size() - 1]["cells"] as Array)[0]
	var wt: Dictionary = t.get("water", {})
	var best_n: int = -1
	for wc: Vector2i in wt.keys():
		var n: int = 0
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				n += 1 if wt.has(wc + Vector2i(dx, dy)) else 0
		if n > best_n:
			best_n = n
			spots["lac"] = wc + Vector2i(3, 3)
	var hc: Dictionary = (load("res://scripts/adventure_iso/AdvIsoWorld.gd") as GDScript).call("hamlet_cells", t)
	for k: Vector2i in hc.keys():
		if String(hc[k]).begins_with("fete#"):
			spots["fete"] = k + Vector2i(2, 2)
			break
	var vil: Array = t.get("villages", [])
	for vi: int in range(vil.size()):
		spots["village%d" % (vi + 1)] = (vil[vi] as Vector2i) + Vector2i(2, 2)
	if not (t["gates"] as Array).is_empty():
		spots["porte"] = (t["gates"] as Array)[0]
	print("lieux : ", spots)
	var only: String = args[2] if args.size() > 2 else ""
	for name: String in spots.keys():
		if only != "" and not only.split(",").has(name):
			continue
		var data: Dictionary = pm.new_game(4, "CaptureLieux")
		pm.rebuild_team(data, ["Sylvain", "Chasseur", "Tank"])
		data["campaign_mode"] = "adventure"
		data["adventure_view"] = "iso"
		var adv: Dictionary = pm.adventure_state(data)
		adv["zone"] = zone
		var hp: Vector2i = _near_walkable(zone, spots[name])
		adv["hero_pos"] = [hp.x, hp.y]
		gm.active_save = data
		gm.active_slot = 4
		var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
		root.add_child(sc)
		await create_timer(2.0).timeout
		sc._close_modal()
		sc._hud.visible = false
		await create_timer(0.4).timeout
		root.get_texture().get_image().save_png("%s/lieu_%s.png" % [out, name])
		print("capture : ", name)
		sc.queue_free()
		await create_timer(0.3).timeout
	quit(0)
