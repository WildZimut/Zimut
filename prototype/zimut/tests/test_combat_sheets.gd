extends SceneTree
## Les deux lecteurs doivent retrouver les mêmes dessins et les repères de frappe.
const HEROES := ["Mage", "Tank", "Chasseur", "Druide", "Sylvain", "Géomancien",
	"Magnétiseur", "Artificier", "Assassin", "Champion", "Invocateur", "Heal"]
const FOREST := {"Loup":"loup_forestier", "Gobelin":"araknea", "Squelette":"dryade", "Troll":"treant"}
const EMBERS := {"Gobelin":"lieutenant", "Loup":"salamandre", "Squelette":"devoreur_de_flammes", "Troll":"golem_de_lave"}
const PEAKS := {"Gobelin":"guerrier_des_monts", "Loup":"griffon_des_cimes",
	"Squelette":"garde_des_pics", "Troll":"rochebrute"}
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
	settings.set("graphics_quality", 1) # Les planches restent disponibles en Économie.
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
	_verify(view, grid, "Gobelin Roi", "boss_sylvestre", false, true)
	gm.fight_biome = "Brasier"
	grid.biome = "Brasier"
	for foe in EMBERS:
		_verify(view, grid, foe, EMBERS[foe], false)
	_verify(view, grid, "Seigneur de Lave", "boss_brasier", false, true)
	check(view.combat_sheet_base({"team":"enemy", "classe":"Dragonnet"}, "Brasier").ends_with("/devoreur_de_flammes"), "Dragonnet du Brasier")
	gm.fight_biome = "Montagne"
	grid.biome = "Montagne"
	for foe in PEAKS:
		_verify(view, grid, foe, PEAKS[foe], false)
	_verify(view, grid, "Troll Géant", "boss_cimes", false, true)
	check(view.combat_sheet_base({"team":"enemy", "classe":"Loup"}, "Désert") == "", "respect du biome")
	check(view.combat_sheet_base({"team":"enemy", "classe":"Loup", "entity_type":"Summon"}, "Forêt") == "", "invocation préservée")
	_check_world()
	check(view.combat_sheet_base({"team":"enemy", "classe":"Troll", "boss":true}, "Forêt") == "", "boss préservé")
	settings.set("hero_3d_direct", true)
	var body: Node3D = grid._make_body({"classe":"Chasseur", "team":"player", "entity_type":"Player"}, 2.0)
	check(not body.has_method("weapon_tip"), "option 3D directe")
	body.free()
	grid.free()
	print("Planches de combat — %d dessins, %d erreur(s)" % [count, failures])
	quit(1 if failures else 0)


func _verify(view: GDScript, grid: Node, classe: String, key: String, hero: bool, boss := false) -> void:
	var e := {"team":"player" if hero else "enemy", "entity_type":"Player" if hero else "Enemy",
		"classe":classe, "uid":7, "current_pv":100, "max_pv":100, "facing":Vector2i.DOWN}
	if boss:
		e.boss = true
		e.nation_boss = grid.biome
	var actor = view.new()
	root.add_child(actor)
	actor.setup(e)
	var iso = grid._make_body(e, 2.0)
	if not actor.uses_combat_sheet() or not iso.has_method("weapon_tip"):
		check(false, "chargement " + classe)
		actor.free()
		iso.free()
		return
	var ratio := 1.10 if hero else 1.0
	check(iso.scale.is_equal_approx(Vector3(1, ratio, 1)), "hauteur ISO " + key)
	check(is_equal_approx(actor.sprite.scale.y / actor.sprite.scale.x, ratio), "hauteur tactique " + key)
	var foot: float = actor.sprite.position.y + (actor._sq_cell * 0.5 - 8.0) * actor.sprite.scale.y
	check(is_equal_approx(foot, 6.0 - 8.0 * actor._base_sc), "pied tactique " + key)
	var covered := {}
	var roles := ["idle", "walk", "run", "victory", "attack", "cast", "hit", "dead"]
	check(actor.has_volley() == (key == "chasseur") and iso.has_volley() == actor.has_volley(), "tir en cloche " + key)
	if key == "chasseur":
		roles.push_front("volley")
	for role in roles:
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
			check(unique.size() >= 4, "au moins quatre poses " + classe + " " + role)
			if role in ["attack", "cast", "volley"]:
				if hero:
					check(unique.size() >= 6, "appui et retour en garde " + classe + " " + role)
				var frame: int = actor._sq[role].key
				var tip: Vector2 = actor._sq_tip_of(actor._sq[role], side, frame)
				check(Rect2(Vector2.ZERO, frames[frame].get_size()).has_point(tip), "repère " + classe)
				if role == "volley":
					check(tip.y < 0.45 * frames[frame].get_height(), "arc levé " + side)
				check(is_equal_approx(iso.release_delay(), duration * frame / frames.size()), "frappe " + classe)
	check(covered.size() == roles.size() * 8, classe + " dessins distincts")
	count += covered.size()
	actor.free()
	iso.free()


func _check_world() -> void:
	var world = load("res://scripts/adventure_iso/AdventureIso.gd").new()
	var pm := root.get_node("ProgressionManager")
	for biome in Nations.DATA:
		var guardian: Node3D = world._mob_actor(biome, "", true, 2.45)
		if biome in ["Forêt", "Montagne", "Brasier"]:
			check(guardian is Sprite3D and guardian.texture.resource_path.ends_with(
				"/boss_%s_seq_front.png" % Nations.DATA[biome].folder), "Gardien animé " + biome)
		else:
			var sprite := guardian.find_children("*", "Sprite3D", true, false)
			check(sprite.size() == 1 and sprite[0].texture == Nations.boss_texture(biome), "Gardien " + biome)
		guardian.free()
		for kind in pm.biome_enemy_types(biome):
			var mob: Node3D = world._mob_actor(biome, kind, false, 1.45)
			if biome in ["Forêt", "Montagne", "Brasier"]:
				check(mob is Sprite3D and not mob.is_processing(), "repos de " + biome)
			else:
				check(mob is AdvIsoActor and mob.model_key == "sprite", "créature de " + biome)
			mob.free()
	for biome in ["Forêt", "Brasier", "Montagne"]:
		var seen := {}
		var types: Array = pm.biome_enemy_types(biome)
		for group_id in range(1, 7):
			for i in 3:
				var kind := String(types[i % types.size()])
				var variant := Nations.roaming_skin(biome, kind, group_id, i)
				var enemy := {"team":"enemy", "classe":kind, "roaming_skin":variant}
				var tex := Nations.enemy_texture(enemy, biome)
				check(tex != null and tex == Nations.enemy_texture({"team":"enemy", "classe":variant}, biome), "apparence en combat " + biome)
				check(i > 0 or kind == variant, "chef de groupe " + biome)
				seen[tex] = true
		check(seen.size() == 4, "quatre apparences de groupe " + biome)
	var group := Node3D.new()
	root.add_child(group)
	var wolf = world._mob_actor("Forêt", "Loup", false, 1.45)
	group.add_child(wolf)
	var tw := group.create_tween()
	world._tween_mob_step(tw, group, Vector3(-2, 0, -2))
	check(wolf.is_processing() and wolf._role == "walk" and wolf.texture.resource_path.ends_with("_back.png"), "marche de dos")
	tw.custom_step(1.0)
	check(not wolf.is_processing() and wolf._role == "idle", "retour au repos fixe")
	group.free()
	world.free()
