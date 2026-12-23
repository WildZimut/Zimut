extends SceneTree
## Passe 02 (05) : sensation des impacts — lancement, réception, effets (2D + ISO).
## Vérifie : profil de cast générique des ennemis par élément (mêmes moteurs que les héros),
## sons d'impact par élément (banque existante), compteur de sources DoT, recul 2D à poids
## variable, décal persistant quand un terrain jouable est posé.
## Lancement : godot --headless --path . -s tests/test_sensation_impacts.gd
var fails: int = 0
func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var SF: GDScript = load("res://scripts/SpellFx.gd")
	var CB: GDScript = load("res://scripts/Combat.gd")
	var sfx: Node = root.get_node("Sfx")
	await process_frame

	# ── 1) profil de cast : ennemis couverts par élément, héros inchangés
	var foe: Dictionary = {"team": "enemy", "entity_type": "Enemy", "boss": false}
	var hero: Dictionary = {"team": "player", "entity_type": "Player", "classe": "Assassin"}
	var spell_of: Dictionary = {"fire": "Trait de feu", "ice": "Trait de givre", "lightning": "Éclair de foudre",
		"water": "Vague", "poison": "Trait de venin", "nature": "Traits de ronces", "earth": "Écrasement de pierre",
		"shadow": "Toucher d'ombre", "holy": "Jugement céleste", "arcane": "Orbe", "physical": "Morsure"}
	for el: String in spell_of.keys():
		var prof: String = SF.cast_profile(foe, String(spell_of[el]), "attack", "phys" if el == "physical" else "mag")
		check(prof == "e_" + el and (SF.CAST_MOTIFS as Dictionary).has(prof),
			"profil ennemi défini pour %s (%s)" % [el, prof])
		var mote: RefCounted = SF.CastMote.new()
		mote.sample(prof, 0, 0.4)
		check(mote.tint.a > 0.0 and mote.offset.length() > 0.0,
			"mouvement générique animé pour %s (montée + halo)" % el)
	check(String(SF.cast_profile(foe, "Soin", "heal")) == "", "soin ennemi : pas de profil d'attaque")
	check(String(SF.cast_profile(hero, "Frappe", "attack")) == "Assassin", "profils de héros inchangés")
	check(String(SF.cast_profile(foe, "Glyphe de flammes", "attack")) == "e_fire", "élément déduit du nom du sort")

	# ── 2) sons d'impact par élément : chaque mappage pointe un son de la banque
	var bank: Dictionary = sfx._bank
	var all_ok: bool = true
	for el2: String in (SF.ELEMENTS as Dictionary).keys():
		var snd: String = String(sfx.IMPACT_OF.get(el2, ""))
		if snd == "" or not bank.has(snd):
			all_ok = false
	check(all_ok, "chaque élément a un son d'impact synthétisé existant")
	sfx.impact("fire")   # ne doit pas planter, même son absent
	sfx.impact("inconnu")
	check(true, "Sfx.impact tolère un élément sans mappage")

	# ── 3) compteur de sources DoT
	var t: Dictionary = {"statuses": [{"id": "poison", "turns": 3, "value": 5.0}, {"id": "burn", "turns": 2, "value": 3.0}]}
	check(int(CB.dot_sources(t)) == 2, "deux sources DoT actives → compteur ×2")
	t["statuses"].append({"id": "bleed", "turns": 2, "value": 0.0})
	check(int(CB.dot_sources(t)) == 2, "une source à valeur nulle n'est pas comptée")
	check(int(CB.dot_sources({"statuses": []})) == 0, "aucune source → 0")

	# ── 4) recul 2D à poids variable : l'amplitude suit la force du coup
	var gm: Node = root.get_node("GameManager")
	await process_frame
	gm.active_save = {"difficulty": 1}
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}])
	gm.set_combat_seed(51)
	gm.init_grid()
	gm.init_entities()
	var grid: Node = (load("res://scripts/GridManager.gd") as GDScript).new()
	root.add_child(grid)
	grid.init(gm)
	grid.update_entity_display()
	await process_frame
	var v: Node = grid._view(gm.players[0])
	check(v != null, "vue de la cible disponible")
	var kb1: float = (v._kb as Vector2).length()
	v.hit_react(1.0, Vector2.ZERO)
	var kb_light: float = (v._kb as Vector2).length()
	v.hit_react(1.9, Vector2.ZERO)
	var kb_heavy: float = (v._kb as Vector2).length()
	check(kb_heavy > kb_light, "micro-recul 2D croissant avec le poids du coup (%.0f → %.0f px)" % [kb_light, kb_heavy])
	check(kb_light > 0.0, "recul présent même sur un coup léger (parité ISO)")

	# ── 5) décal persistant ↔ terrain posé (glace / brûlé)
	gm.terrain[Vector2i(4, 4)] = "glace"
	gm.terrain[Vector2i(5, 4)] = "brule"
	grid._decal(Vector2i(4, 4), "ice")
	grid._decal(Vector2i(5, 4), "fire")
	grid._decal(Vector2i(6, 4), "ice")
	grid._decal(Vector2i(7, 4), "fire")
	var nfx: Node = grid._ground_fx
	check(nfx.get_child_count() == 4, "quatre traces au sol posées")
	var persist: int = 0
	var normal: int = 0
	for dc in nfx.get_children():
		if float(dc.life) > 100.0:
			persist += 1
		else:
			normal += 1
	check(persist == 2, "les traces sur glace/brûlé durent autant que la règle (%d persistantes)" % persist)
	check(normal == 2, "les autres gardent leur vie courte (~1,6 s) (%d)" % normal)

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
