extends SceneTree
## Passe 02 (01) : phase de placement avant combat en Tactique 2D (façon Wakfu, comme en Aventure ISO).
## Vérifie : cases de départ du camp joueur (règle ISO), refus hors zone / case occupée,
## déplacement du héros sélectionné, aperçu de menace ennemie au survol, validation → tour 1.
## Lancement : godot --headless --path . -s tests/test_placement_tactique.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var IC: GDScript = load("res://scripts/adventure_iso/IsoCombat.gd")

	# Combat rapide reproductible : trois héros, plateau nu.
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Heal"}])
	gm.set_combat_seed(11)
	gm.init_grid()
	gm.init_entities()
	gm.obstacles.clear()
	check(gm.players.size() == 3, "trois héros posés par init_entities")
	check(not gm.can_player_act(), "hors combat : aucune action de joueur possible")

	var grid: Node = (load("res://scripts/GridManager.gd") as GDScript).new()
	root.add_child(grid)
	grid.init(gm)
	await process_frame

	# Parité ISO : autant de cases de départ en plus par héros.
	check(int(grid.PLACEMENT_ALT_STARTS) == int(IC.ALT_STARTS),
		"cases de départ en plus = règle ISO (%d)" % int(grid.PLACEMENT_ALT_STARTS))

	grid.begin_placement()
	check(gm.placement_phase and grid._placing, "placement ouvert : état transitoire posé (jamais sauvegardé)")
	check(grid._starts.size() >= gm.players.size(), "cases de départ proposées (%d)" % grid._starts.size())
	check(gm.active_entity.is_empty() and gm.turn_count == 1, "le tour 1 n'est pas lancé pendant le placement")
	check(gm.turn_order.is_empty(), "l'initiative n'est pas encore tirée")

	var hero: Dictionary = gm.players[0]
	var old: Vector2i = gm.pos_of(hero)
	grid._placement_click(old)                    # sélection du héros
	check(grid._sel == hero, "toucher un héros le sélectionne")

	# Refus : case libre hors zone de départ
	var far := Vector2i(-1, -1)
	for y: int in range(gm.grid_size):
		for x: int in range(gm.grid_size):
			var c := Vector2i(x, y)
			if gm.is_free(c) and not grid._starts.has(c) and maxi(absi(x - old.x), absi(y - old.y)) > grid.PLACEMENT_CAMP_R + 2:
				far = c
				break
		if far.x >= 0:
			break
	check(far.x >= 0, "une case libre hors camp existe")
	grid._placement_click(far)
	check(gm.pos_of(hero) == old, "placement refusé hors zone")

	# Refus : case occupée (toucher un allié ne le déplace pas, ça le sélectionne)
	var mate: Dictionary = gm.players[1]
	var mate_pos: Vector2i = gm.pos_of(mate)
	grid._placement_click(mate_pos)
	check(gm.pos_of(hero) == old and gm.pos_of(mate) == mate_pos, "case occupée : aucun héros déplacé")
	check(grid._sel == mate, "toucher un allié occupé ne fait que changer la sélection")
	grid._placement_click(old)                    # resélection du héros initial
	check(grid._sel == hero, "retour à la sélection du héros initial")

	# Déplacement accepté : une case de départ libre, puis l'ancienne case redevient proposée
	var dest: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in grid._starts.keys():
		if gm.is_free(c):
			dest = c
			break
	check(dest.x >= 0, "une case de départ libre existe")
	grid._placement_click(dest)
	check(gm.pos_of(hero) == dest, "héros déplacé sur la case de départ choisie")
	check(grid._starts.has(old) and not grid._starts.has(dest), "l'ancienne case est redevenue une case de départ")

	# Aperçu des menaces ennemies pendant le placement (survol)
	var foe: Dictionary = gm.enemies[0]
	grid._set_hover(gm.pos_of(foe))
	check(grid._threat_of == foe, "survoler un ennemi montre sa zone de menace")
	var threatened: int = 0
	for row: Array in grid.cell_nodes:
		for c2 in row:
			if int(c2.threat) > 0:
				threatened += 1
	check(threatened > 0, "cases de menace peintes (%d)" % threatened)
	grid._set_hover(Vector2i(-1, -1))
	check(grid._threat_of.is_empty(), "menace effacée quand le survol quitte l'ennemi")

	# Validation : le tour 1 est lancé, mêmes règles (moteur inchangé)
	grid.placement_ready()
	check(not gm.placement_phase and not grid._placing, "placement fermé après validation")
	check(grid._starts.is_empty(), "cases de départ effacées après validation")
	check(gm.turn_order.size() == gm.all_entities().size(), "initiative tirée pour toutes les entités (%d)" % gm.turn_order.size())
	check(not gm.active_entity.is_empty(), "le tour 1 est lancé (entité active désignée)")
	check(gm.turn_count == 1, "c'est bien le tour 1")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
