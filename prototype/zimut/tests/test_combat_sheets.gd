extends SceneTree
## Les deux lecteurs doivent retrouver les mêmes 64 dessins et les repères de frappe.
const HEROES := ["Mage", "Tank", "Chasseur", "Druide", "Sylvain", "Géomancien",
	"Magnétiseur", "Artificier", "Assassin", "Champion", "Invocateur", "Heal"]
const FOREST := {"Loup":"loup_forestier", "Gobelin":"araknea", "Squelette":"dryade", "Troll":"treant"}
var failures := 0
var count := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("GameSettings")
	settings.set("hero_3d_direct", false)
	var gm := root.get_node("GameManager")
	gm.fight_biome = "Forêt"
	var grid = load("res://scripts/adventure_iso/IsoGridView.gd").new()
	root.add_child(grid)
	grid.biome = "Forêt"
	var view: GDScript = load("res://scripts/EntityView.gd")
	for hero in HEROES:
		_verify(view, grid, hero, view.sprite_key(hero), true)
	for foe in FOREST:
		_verify(view, grid, foe, FOREST[foe], false)
	check(view.combat_sheet_base({"team":"enemy", "classe":"Loup"}, "Montagne") == "", "respect du biome")
	check(view.combat_sheet_base({"team":"enemy", "classe":"Troll", "boss":true}, "Forêt") == "", "boss préservé")
	settings.set("hero_3d_direct", true)
	var body: Node3D = grid._make_body({"classe":"Chasseur", "team":"player", "entity_type":"Player"}, 2.0)
	check(not body.has_method("weapon_tip"), "option 3D directe")
	body.free()
	grid.free()
	print("Planches de combat — %d dessins, %d erreur(s)" % [count, failures])
	quit(1 if failures else 0)


func _verify(view: GDScript, grid: Node, classe: String, key: String, hero: bool) -> void:
	var e := {"team":"player" if hero else "enemy", "entity_type":"Player" if hero else "Enemy",
		"classe":classe, "uid":7, "current_pv":100, "max_pv":100, "facing":Vector2i.DOWN}
	var actor = view.new()
	root.add_child(actor)
	actor.setup(e)
	var iso = grid._make_body(e, 2.0)
	if not actor.uses_combat_sheet() or not iso.has_method("weapon_tip"):
		check(false, "chargement " + classe)
		actor.free()
		iso.free()
		return
	var covered := {}
	for role in ["idle", "walk", "run", "victory", "attack", "cast", "hit", "dead"]:
		var duration: float = iso.play_role(role)
		check(duration > 0.0, classe + " " + role)
		for side in ["front", "back"]:
			iso.rotation.y = 0.0 if side == "front" else PI
			var frames: Array = actor._sq[role][side]
			var unique := {}
			for i in frames.size():
				var tex: AtlasTexture = frames[i]
				iso._elapsed = (i + 0.01) * duration / frames.size()
				iso._draw_frame()
				check(iso.texture == tex.atlas and iso.region_rect == tex.region, classe + " " + role + " " + side)
				check(tex.atlas.resource_path.ends_with("/%s_seq_%s.png" % [key, side]), "apparence " + classe)
				check(Rect2(Vector2.ZERO, tex.atlas.get_size()).encloses(tex.region), "découpe " + classe)
				unique[tex.region.position] = true
				covered[[side, tex.region.position]] = true
			check(unique.size() == 4, "quatre poses " + classe + " " + role)
			if role in ["attack", "cast"]:
				var frame: int = actor._sq[role].key
				var tip: Vector2 = actor._sq_tip_of(actor._sq[role], side, frame)
				check(Rect2(Vector2.ZERO, frames[frame].get_size()).has_point(tip), "repère " + classe)
				check(is_equal_approx(iso.release_delay(), duration * frame / frames.size()), "frappe " + classe)
	check(covered.size() == 64, classe + " 64 dessins")
	count += covered.size()
	actor.free()
	iso.free()
