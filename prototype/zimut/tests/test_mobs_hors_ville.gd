extends SceneTree
## Pas de monstre en ville ni à ses abords (les combats se déroulent autour des villes, plateau dégagé).
##   godot --headless --path . -s tests/test_mobs_hors_ville.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var zone: String = "foret_sylve"
	var t: Dictionary = AdventureTerrain.zone_terrain(zone)
	var villages: Array = t.get("villages", [])
	ck(not villages.is_empty(), "la carte a des villages (%d)" % villages.size())
	var adv: Dictionary = {"mobs": {}, "moves": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# ancienne partie : un groupe planté au centre d'un village
	var v0: Vector2i = villages[0]
	AdventureMobs.groups(adv, zone).append({"id": 9999, "x": v0.x, "y": v0.y, "mobs": []})
	AdventureMobs.ensure(adv, zone, t["start"], rng)
	var in_town: int = 0
	for g: Dictionary in AdventureMobs.groups(adv, zone):
		if AdventureTerrain.in_town(zone, AdventureMobs.pos_of(g)):
			in_town += 1
	ck(AdventureMobs.groups(adv, zone).size() > 5, "la carte est peuplée (%d groupes)" % AdventureMobs.groups(adv, zone).size())
	ck(in_town == 0, "aucun groupe en ville ni à ses abords")
	ck(not AdventureMobs.by_id(adv, zone, 9999).is_empty(), "le groupe resté en ville a été replacé, pas supprimé")
	for i: int in range(30):
		AdventureMobs.wander(adv, zone, t["start"], rng)
	in_town = 0
	for g2: Dictionary in AdventureMobs.groups(adv, zone):
		if AdventureTerrain.in_town(zone, AdventureMobs.pos_of(g2)):
			in_town += 1
	ck(in_town == 0, "en flânant, les monstres n'entrent pas en ville")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
