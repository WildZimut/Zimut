extends SceneTree
## V506 : les effets de sorts dessinés du combat d'Aventure (IsoSpellVfx) sont rejoués sur le
## plateau tactique par SpellVfx2D, avec les mêmes images et les mêmes familles.
##
## Contrôle sans rendu : les images existent, chaque famille d'effet choisie pour un sort est
## prise en charge par le lecteur 2D, et chaque famille se joue sans erreur sur un nœud vide.
##
## Lancement : godot --headless --path . -s tests/test_vfx_tactique.gd

var fails: int = 0
## Chargé dans _boot : nommer ces classes dans le test les ferait compiler avant l'enregistrement
## des autoloads qu'elles lisent (Sfx, ProgressionManager…).
var Vfx: GDScript = null
var Iso: GDScript = null


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	Vfx = load("res://scripts/SpellVfx2D.gd")
	Iso = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	if Vfx == null or Iso == null:
		check(false, "les scripts d'effets se chargent")
		print("ÉCHECS : ", fails)
		quit(1)
		return
	check(true, "les scripts d'effets se chargent")

	# ── 1. Les images des effets sont là ────────────────────────────────────────────
	var missing: Array = []
	for name: String in ["rocher", "meteore", "explosion_feu", "impact_flamme", "explosion_flash", "eclair_1", "plante_carnivore_ouverte",
			"ronces_racines", "pique_cristal", "pique_glace", "bouclier_lance", "fleche", "arc_tranchant",
			"nuage_poison", "feuille_1", "lame_ombre", "rayon_sacre", "vague_eau", "eclat_soin",
			"bulle_protection", "glyphe_magique", "marteau_geant", "tornade", "dague", "orbe_arcane",
			"plume_ange", "obus", "impact_anneau", "piege_loup", "banniere"]:
		if Vfx.tex(name) == null:
			missing.append(name)
	check(missing.is_empty(), "toutes les images d'effets sont présentes %s" % str(missing))

	# ── 2. Chaque famille choisie pour un sort est prise en charge en 2D ────────────
	var cases: Array = [
		["Boule de feu", "attack", "mag", true, "Mage", "fireball"],
		["Météore", "attack", "mag", true, "Mage", "meteor"],
		["Décharge magnétique", "attack", "phys", true, "Magnétiseur", "magnet"],
		["Éclair", "attack", "mag", true, "Mage", "lightning"],
		["Tir précis", "attack", "phys", true, "Chasseur", "arrow"],
		["Frappe", "attack", "phys", false, "Tank", "slash"],
		["Étreinte végétale", "attack", "mag", true, "Druide", "plant"],
		["Fouet d'épines", "attack", "mag", true, "Sylvain", "roots"],
		["Pointe de roc", "attack", "mag", true, "Géomancien", "crystal"],
		["Lance de glace", "attack", "mag", true, "Mage", "ice"],
		["Séisme", "attack", "mag", true, "Géomancien", "quake"],
		["Éboulement", "attack", "phys", true, "Géomancien", "rock"],
		["Soin", "heal", "mag", true, "Heal", "heal"],
		["Bouclier", "buff", "mag", false, "Tank", "bubble"],
		["Cri de guerre", "buff", "mag", false, "Tank", "banner"],
		["Jugement divin", "attack", "mag", true, "Paladin", "holy"],
		["Vague", "attack", "mag", true, "Mage", "wave"],
		["Glyphe de feu", "glyph", "mag", true, "Mage", "glyph"],
	]
	var bad: Array = []
	for c: Array in cases:
		var st: String = String(Iso.style_for(String(c[0]), String(c[1]), String(c[2]), bool(c[3]), String(c[4])))
		if st != String(c[5]) or not Vfx.supports(st):
			bad.append("%s → « %s » (attendu « %s »)" % [String(c[0]), st, String(c[5])])
	check(bad.is_empty(), "les familles d'effet des sorts sont reconnues et jouables %s" % str(bad))

	# Même classification, texture et paramètres de vol sur les deux plateaux.
	var recipe: Dictionary = Iso.cast_recipe({"caster": {"classe": "Chasseur", "team": "player", "entity_type": "Player"}, "spell": "Tir précis", "kind": "attack", "dtype": "phys", "ranged": true})
	check(recipe["style"] == "arrow" and recipe["ranged"], "recette commune du tir précis")
	check(Vfx.tex("fleche") == Iso.tex("fleche"), "texture et cache communs aux deux vues")
	check(is_zero_approx(Vfx.projectile_angle(Vector2.ZERO, Vector2.RIGHT)), "flèche orientée vers la droite, pas perpendiculaire")
	check(is_equal_approx(Vfx.arrow_duration(Vector2.ZERO, Vector2(180, 0)), Iso.arrow_flight_duration(3.0)), "durée de vol commune")
	var ordered: Array = Iso.ordered_cells([Vector2(80, 40), Vector2(40, 20)], Vector2(40, 20))
	check(ordered[0] == Vector2(40, 20) and ordered.size() == 2, "cible primaire prioritaire sans doublon")

	# ── 3. Les familles se jouent sans erreur sur un nœud nu ────────────────────────
	var node = (Vfx as GDScript).new()
	root.add_child(node)
	node.play("arrow", Vector2(0, -66), Vector2(120, 0), [Vector2(120, 0)], Color.ORANGE, Color.WHITE, "Tir précis")
	var flight_found := false
	for sprite: Node in node.get_children():
		if sprite is Sprite2D and sprite.texture == Vfx.tex("fleche"):
			flight_found = is_zero_approx(sprite.rotation)
	check(flight_found, "flèche dessinée correctement orientée dès le départ")
	await create_timer(0.7).timeout
	node.play("fireball", Vector2(0, -66), Vector2(120, 0), [Vector2(120, 0)], Color.ORANGE, Color.WHITE, "Boule de feu")
	var fire_found := false
	for sprite: Node in node.get_children():
		if sprite is Sprite2D and sprite.texture == Vfx.tex("explosion_feu"):
			fire_found = true
	check(fire_found, "boule de feu dessinée en vol, pas un projectile générique")
	await create_timer(1.0).timeout
	var all_styles: Array = ["rock", "fireball", "magnet", "meteor", "explosion", "quake", "lightning", "plant", "roots", "crystal",
		"ice", "shield", "arrow", "slash", "poison", "leaves", "shadow", "holy", "wave", "heal", "bubble",
		"glyph", "hammer", "tornado", "dagger", "orb", "angel", "bullet", "shock", "trap", "banner"]
	var unsupported: Array = all_styles.filter(func(st: String) -> bool: return not Vfx.supports(st))
	check(unsupported.is_empty(), "les %d familles d'effet ont leurs images %s" % [all_styles.size(), str(unsupported)])
	# Une famille de chaque genre est jouée en entier (le reste est couvert par « supports » : jouer
	# les vingt-neuf animations complètes coûtait un quart du temps de la CI).
	var played_styles: Array = ["rock", "fireball", "magnet", "meteor", "lightning", "plant", "ice", "holy", "arrow", "slash",
		"heal", "shield", "tornado", "banner"]
	var broken: Array = []
	for st2: String in played_styles:
		var played: bool = await node.call("play", st2, Vector2.ZERO, Vector2(40, 20),
			[Vector2(40, 20), Vector2(80, 40)], Color(1.0, 0.6, 0.2), Color(1.0, 1.0, 0.8), "Test")
		if not played:
			broken.append(st2)
	check(broken.is_empty(), "les %d familles jouées se déroulent %s" % [played_styles.size(), str(broken)])
	await create_timer(1.2).timeout
	check(node.get_child_count() == 0, "les sprites d'effet se libèrent d'eux-mêmes")
	node.queue_free()

	# ── 4. Le plateau tactique branche ces effets dans ses lancements de sorts ───────
	var grid: GDScript = load("res://scripts/GridManager.gd")
	check(grid != null, "le plateau tactique se charge")
	if grid != null:
		var g: Node = (grid as GDScript).new()
		check(g.has_method("_fx_cells") and g.get("vfx") == null,
			"le plateau expose les effets dessinés et son emplacement d'effets")
		g.free()

	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
