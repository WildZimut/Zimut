extends SceneTree
## V491 : affichage lisible, palier de qualité « Ultra », bords de terrain adoucis, barre de vie
## enrichie (segment des altérations) et décor réactif au passage des personnages.
##
## Lancement : godot --headless --path . -s tests/test_affichage_v491.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame

	# 1. Qualité graphique : quatre paliers dont « Ultra », densité et cadence de redessin valides.
	check(GfxQuality.LABELS.size() == 4 and GfxQuality.LABELS[3] == "Ultra", "qualité : le palier Ultra est proposé")
	check(GfxQuality.redraw_stride() >= 1, "qualité : cadence de redessin au moins d'une image sur une")
	check(GfxQuality.density() > 0.0, "qualité : densité de décor non nulle")
	var base_density: float = GfxQuality.density()
	var gs: Node = root.get_node("GameSettings")
	var saved_quality: int = int(gs.get("graphics_quality"))
	gs.set("graphics_quality", 3)
	check(GfxQuality.ultra(), "qualité : le palier Ultra est reconnu")
	check(GfxQuality.density() >= base_density, "qualité : Ultra ne réduit pas la densité")
	check(GfxQuality.redraw_stride() == 1, "qualité : Ultra redessine chaque image")
	gs.set("graphics_quality", 1)
	check(GfxQuality.low() and GfxQuality.redraw_stride() > 1, "qualité : Économie espace les redessins")
	gs.set("graphics_quality", saved_quality)

	# 2. Palette lisible : bascule dans les deux sens, traits plus épais, retour exact.
	var std_range: Color = BoardColors.RANGE
	var std_move: Color = BoardColors.MOVE
	var std_target: Color = BoardColors.TARGET
	BoardColors.apply_mode(true)
	check(BoardColors.readable(), "lisibilité : le mode est actif")
	check(BoardColors.edge_width(2.0) > 2.0, "lisibilité : les traits sont épaissis")
	# V494 : les deux codes imposés (bleu de portée, vert de déplacement) ne bougent plus d'un mode à
	# l'autre ; ce sont les accents secondaires et l'épaisseur des traits qui changent.
	check(BoardColors.RANGE.to_html(false) == std_range.to_html(false) and BoardColors.MOVE.to_html(false) == std_move.to_html(false),
		"lisibilité : les codes imposés ne changent pas")
	check(BoardColors.TARGET != std_target, "lisibilité : les accents secondaires changent")
	BoardColors.apply_mode(false)
	check(not BoardColors.readable(), "lisibilité : le mode se coupe")
	check(BoardColors.RANGE == std_range and BoardColors.MOVE == std_move and BoardColors.TARGET == std_target,
		"lisibilité : la palette standard revient à l'identique")
	check(is_equal_approx(BoardColors.edge_width(2.0), 2.0), "lisibilité : plus d'épaississement hors mode")

	# 3. Réglage persistant : l'affichage lisible est enregistré et applique la palette.
	gs.call("set_readable_display", true)
	check(bool(gs.get("readable_display")) and BoardColors.readable(), "réglages : activer l'affichage lisible applique la palette")
	var saved: String = FileAccess.get_file_as_string("user://settings.json")
	check(saved.contains("\"readable_display\": true"), "réglages : le choix est écrit dans settings.json")
	gs.call("set_readable_display", false)
	check(not BoardColors.readable(), "réglages : couper l'affichage lisible restaure la palette")

	# 4. Barre de vie : dégâts des altérations prévisualisés et prévision d'un coup fatal.
	var gm: Node = root.get_node("GameManager")
	var victime: Dictionary = {"uid": 1, "current_pv": 40, "max_pv": 60, "statuses": [
		{"id": "poison", "turns": 3, "value": 7.0},
		{"id": "burn", "turns": 2, "value": 5.0},
		{"id": "slow", "turns": 1, "value": 2.0},
	]}
	check(int(gm.call("dot_damage_preview", victime)) == 12, "barre de vie : poison + brûlure = 12 dégâts annoncés")
	check(not bool(gm.call("dot_will_kill", victime)), "barre de vie : pas de bordure d'alerte à 40 PV")
	victime["current_pv"] = 12
	check(bool(gm.call("dot_will_kill", victime)), "barre de vie : bordure d'alerte si le prochain tour tue")
	victime["current_pv"] = 0
	check(not bool(gm.call("dot_will_kill", victime)), "barre de vie : pas d'alerte sur une cible déjà à terre")
	check(int(gm.call("dot_damage_preview", {"statuses": []})) == 0, "barre de vie : aucune altération, aucun segment")

	# 5. Terrain : les bords se rejoignent entre cases de même matière et se fondent sinon.
	var plein: PackedVector2Array = TerrainShape.diamond("eau", ["eau", "eau", "eau", "eau"], 0.95, 64.0, 32.0)
	check(plein.size() == 4, "terrain : losange à quatre coins")
	check(is_equal_approx(plein[1].x, 64.0) and is_equal_approx(plein[3].x, -64.0),
		"terrain : une mare continue rejoint le losange plein")
	var isole: PackedVector2Array = TerrainShape.diamond("eau", ["", "", "", ""], 0.95, 64.0, 32.0)
	check(is_equal_approx(isole[1].x, 64.0 * 0.95), "terrain : une mare isolée garde son bord rentré")
	var mixte: PackedVector2Array = TerrainShape.diamond("eau", ["", "eau", "", ""], 0.95, 64.0, 32.0)
	check(is_equal_approx(mixte[1].x, 64.0) and is_equal_approx(mixte[0].x, 0.0)
			and is_equal_approx(mixte[3].x, -64.0 * 0.95),
		"terrain : seul le côté qui touche la même matière s'étend")
	check(TerrainShape.diamond("", [], 0.95, 64.0, 32.0).size() == 4, "terrain : sans voisins connus, losange standard")
	check(TerrainShape.DIRECTIONS.size() == 4 and TerrainShape.DIRECTIONS[0] == Vector2i(0, -1),
		"terrain : l'ordre des voisins suit GridManager")

	# 6. Décor réactif : les salves naissent, se limitent et meurent d'elles-mêmes.
	var decor := CellReactions.new()
	root.add_child(decor)
	check(decor.count() == 0, "décor : aucune particule au repos")
	decor.react("splash", Vector2(10.0, 20.0), 1.0)
	check(decor.count() > 0, "décor : l'eau éclabousse au passage")
	var avant: int = decor.count()
	decor.react("inconnu", Vector2.ZERO, 0.0)
	check(decor.count() == avant, "décor : une salve inconnue ne déclenche rien")
	decor.react("grass", Vector2.ZERO, -1.0)
	decor.react("cinders", Vector2.ZERO, 0.0)
	decor.react("frost", Vector2.ZERO, 0.0)
	check(decor.count() > avant, "décor : herbes, cendres et givre réagissent aussi")
	for i: int in range(6):
		decor.react("splash", Vector2.ZERO, 0.0)
	check(decor.count() <= CellReactions.MAX_PARTS, "décor : le nombre d'éclats reste borné")
	var guard: int = 0
	while decor.count() > 0 and guard < 200:
		guard += 1
		await create_timer(0.05).timeout
	check(decor.count() == 0, "décor : les éclats disparaissent d'eux-mêmes")
	decor.queue_free()

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
