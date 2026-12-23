extends SceneTree
## Passe 02 (02) : télégraphes des zones — généraliser la couverture.
## Vérifie : le sélecteur partagéIsoSpellVfx.telegraph_wanted (2D et ISO, même fonction) marque
## toute attaque ennemie (boss compris, même mono-case) et les grosses zones alliées, ne marque
## pas les actions non offensives, et la zone télégraphée == zone réellement frappée.
## Lancement : godot --headless --path . -s tests/test_telegraphes_zones.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var ISV: GDScript = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	var tw: Callable = ISV.telegraph_wanted

	# Sélecteur partagé : ennemi (toute attaque, même mono-case), boss, zones multi-cases.
	check(tw.call("attack", "enemy", false, 1, ""), "attaque ennemie mono-case : télégraphée")
	check(tw.call("attack", "enemy", false, 5, ""), "attaque ennemie en zone : télégraphée")
	check(tw.call("attack", "enemy", true, 1, ""), "boss (même mono-case) : télégraphé")
	check(tw.call("attack", "player", false, 5, ""), "grosse zone alliée : télégraphée")
	check(tw.call("attack", "player", true, 1, "slash"), "attaque de boss alliée mono-case : télégraphée")
	check(tw.call("attack", "player", false, 1, "meteor"), "famille spectaculaire alliée : télégraphée")
	check(not tw.call("attack", "player", false, 1, "slash"), "attaque alliée mono-case simple : pas de télégraphe")
	check(not tw.call("heal", "enemy", false, 5, ""), "soin en zone : jamais télégraphé")
	check(not tw.call("buff", "enemy", false, 1, ""), "buff : jamais télégraphé")

	# Zone télégraphée == zone réellement frappée : un ennemi lance un sort de zone NON annoncé
	# (le cas qui ne passait pas par le télégraphe avant la passe 02), les cases de l'événement
	# « cast » (celles télégraphées par les deux vues) sont celles que Combat résout.
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.set_combat_seed(23)
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	check(gm.players.size() == 3 and gm.enemies.size() >= 1, "combat préparé (3 héros, ennemis posés)")

	var foe: Dictionary = gm.enemies[0]
	# Zone non annoncée : croix r1 autour de la cible (comme « Pluie de dagues » de boss sans [annonce])
	var spell: Dictionary = (load("res://scripts/Combat.gd") as GDScript)._mk("Trait de test", 2, 4,
		"12 dégâts en croix [zone croix 1]")
	var target: Dictionary = gm.players[0]
	var to: Vector2i = gm.pos_of(target)
	# cible vivante à portée, lanceur vivant : le lanceur est téléporté à côté de la cible
	var near := Vector2i(-1, -1)
	for c2: Vector2i in [to + Vector2i(1, 0), to + Vector2i(-1, 0), to + Vector2i(0, 1), to + Vector2i(0, -1)]:
		if gm.is_free(c2):
			near = c2
			break
	check(near.x >= 0, "une case libre à côté de la cible existe")
	gm._teleport_entity(foe, near)
	foe["current_pa"] = int(foe["max_pa"])
	foe["casts"] = {}
	var caught: Array = []
	gm.fx.connect(func(kind: String, d: Dictionary) -> void:
		if kind == "cast":
			caught.append(d))
	var ok: bool = gm.cast_spell(foe, spell, to)
	check(ok, "sort de zone ennemi lancé (sans [annonce])")
	check(not caught.is_empty(), "événement « cast » émis")
	if caught.is_empty():
		print("ÉCHECS : %d" % fails)
		quit(1)
		return
	var d: Dictionary = caught[0]
	var p: Dictionary = Combat.parse(spell)
	var expected: Array = Combat.zone_cells(to, int(p["zone_r"]), String(p["zone_shape"]), int(gm.grid_size))
	check((d["cells"] as Array).size() == expected.size(), "zone télégraphée = zone frappée (%d cases)" % expected.size())
	var same: bool = true
	for c: Vector2i in expected:
		if not (d["cells"] as Array).has(c):
			same = false
	check(same, "mêmes cases que Combat.zone_cells (2D)")
	check(bool(tw.call(String(d["kind"]), String((d["caster"] as Dictionary).get("team", "")),
		bool((d["caster"] as Dictionary).get("boss", false)), (d["cells"] as Array).size(), "")),
		"sélecteur : ce lancer ennemi est télégraphé dans les deux vues")

	# L'annonce complète reste réservée aux sorts [annonce] : aucun danger créé par le sort de test
	check((gm.dangers as Array).is_empty(), "sans [annonce] : aucun tour d'annonce ajouté (règles inchangées)")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
