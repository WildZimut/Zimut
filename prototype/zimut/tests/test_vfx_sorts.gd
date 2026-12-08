extends SceneTree
## Effets de sorts du combat iso : familles par nom de sort, textures présentes, lecture sans erreur.
##   godot --headless --path . -s tests/test_vfx_sorts.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var V: GDScript = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	var cases: Array = [
		["Avalanche", "attack", "phys", false, "rock"], ["Météore", "attack", "mag", true, "meteor"],
		["Tir explosif", "attack", "phys", true, "explosion"], ["Séisme ambré", "attack", "phys", false, "quake"],
		["Éclair en chaîne", "attack", "mag", true, "lightning"], ["Éclair sacré", "attack", "mag", true, "holy"],
		["Étreinte végétale", "attack", "mag", true, "plant"], ["Racine", "debuff", "mag", true, "roots"],
		["Lance de cristal", "attack", "phys", true, "crystal"], ["Lance de glace", "attack", "mag", true, "ice"],
		["Lancer de bouclier", "attack", "phys", true, "shield"], ["Tir précis", "attack", "phys", true, "arrow"],
		["Frappe puissante", "attack", "phys", false, "slash"], ["Poison", "debuff", "mag", true, "poison"],
		["Tempête de feuilles", "attack", "mag", true, "leaves"], ["Lame de l'ombre", "attack", "phys", false, "shadow"],
		["Soin", "heal", "mag", false, "heal"], ["Rempart", "buff", "phys", false, "bubble"],
		["Cri de guerre", "buff", "phys", false, ""], ["Glyphe de grès", "glyph", "mag", true, "glyph"],
	]
	for c: Array in cases:
		var st: String = V.style_for(c[0], c[1], c[2], c[3])
		ck(st == String(c[4]), "%s -> %s (%s)" % [c[0], c[4], st])
	for st2: String in ["rock", "meteor", "explosion", "quake", "lightning", "plant", "roots", "crystal", "ice", "shield",
			"arrow", "slash", "poison", "leaves", "shadow", "holy", "wave", "heal", "bubble", "glyph"]:
		ck(V.tex(V._probe(st2)) != null, "texture de " + st2)
	for extra: String in ["plante_carnivore_bouton", "plante_carnivore_fermee", "explosion_flash", "explosion_fumee",
			"impact_coup", "fissure_sol", "eclat_6", "feuille_5", "eclair_3", "bombe"]:
		ck(V.tex(extra) != null, "texture " + extra)
	# Couverture : part des sorts d'attaque qui ont un effet dédié.
	var f := FileAccess.open("res://data/sorts.txt", FileAccess.READ)
	var tot: int = 0
	var styled: int = 0
	f.get_line()
	while not f.eof_reached():
		var cols: PackedStringArray = f.get_line().split(",")
		if cols.size() < 8 or cols[7] != "Attaque":
			continue
		tot += 1
		if V.style_for(cols[1], "attack", "phys" if int(cols[8]) > 0 else "mag", int(cols[4]) > 1) != "":
			styled += 1
	print("  info  sorts d'attaque avec effet dédié : %d / %d" % [styled, tot])
	ck(styled * 10 >= tot * 7, "au moins 70 % des sorts d'attaque ont un effet dédié")
	# Lecture réelle de chaque style dans un arbre de scène.
	var vfx: Node3D = V.new()
	root.add_child(vfx)
	for st3: String in ["rock", "meteor", "explosion", "quake", "lightning", "plant", "roots", "crystal", "ice", "shield",
			"arrow", "slash", "poison", "leaves", "shadow", "holy", "wave", "heal", "bubble", "glyph"]:
		var ok: bool = await vfx.play(st3, Vector3(0, 1, 0), Vector3(4.5, 0, 4.5), [Vector3(4.5, 0, 4.5), Vector3(6, 0, 4.5)], Color.ORANGE, Color.WHITE)
		ck(ok, "lecture " + st3)
	await create_timer(1.5).timeout
	ck(Engine.time_scale == 1.0, "vitesse du jeu rétablie après les arrêts sur image")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
