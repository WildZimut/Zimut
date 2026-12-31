extends SceneTree
## Audit VFX isométrique : familles, catalogue héros et lecture des animations.
## Lancement : godot --headless --path . -s tests/test_vfx_sorts.gd

# Chemins possibles après cast dans GameManager. Leur exécution dépend des cibles.
const FOLLOW_UP := {
	"glyph": "glyph_set", "recall": "beacon", "recall_mech": "beacon",
	"recall_summon": "beacon", "revive": "summon", "reinforce": "status",
	"teleport": "teleport", "transpose": "teleport",
	"trigger": "selon_mecanisme", "trigger_all": "selon_mecanisme",
}

var fails: int = 0

func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var V: GDScript = load("res://scripts/adventure_iso/IsoSpellVfx.gd")
	var combat_script: GDScript = load("res://scripts/Combat.gd")
	var V2D: GDScript = load("res://scripts/SpellVfx2D.gd")
	if V == null or V2D == null:
		ck(false, "les lecteurs VFX se chargent")
		quit(1)
		return

	ck(V.ECONOMY_DISABLED_STYLES == V2D.HEAVY,
		"les profils Économie tactique et isométrique désactivent les mêmes familles lourdes")

	var cases: Array = [
		["Avalanche", "attack", "phys", false, "Géomancien", "rock"],
		["Boule de feu", "attack", "mag", true, "Mage", "fireball"],
		["Météore", "attack", "mag", true, "Mage", "meteor"],
		["Décharge magnétique", "attack", "phys", true, "Magnétiseur", "magnet"],
		["Tir explosif", "attack", "phys", true, "Chasseur", "explosion"],
		["Séisme ambré", "attack", "phys", false, "Géomancien", "quake"],
		["Éclair en chaîne", "attack", "mag", true, "Mage", "lightning"],
		["Éclair sacré", "attack", "mag", true, "Mage", "holy"],
		["Étreinte végétale", "attack", "mag", true, "Druide", "plant"],
		["Racine", "debuff", "mag", true, "Sylvain", "roots"],
		["Lance de cristal", "attack", "phys", true, "Géomancien", "crystal"],
		["Lance de glace", "attack", "mag", true, "Mage", "ice"],
		["Lancer de bouclier", "attack", "phys", true, "Tank", "shield"],
		["Tir précis", "attack", "phys", true, "Chasseur", "arrow"],
		["Volée de flèches", "attack", "phys", false, "Chasseur", "volley"],
		["Pluie de flèches", "attack", "phys", true, "Chasseur", "volley"],
		["Averse ardente", "attack", "magic", true, "Chasseur", "volley"],
		["Frappe puissante", "attack", "phys", false, "Tank", "slash"],
		["Poison", "debuff", "mag", true, "Assassin", "poison"],
		["Tempête de feuilles", "attack", "mag", true, "Sylvain", "leaves"],
		["Lame de l'ombre", "attack", "phys", false, "Assassin", "shadow"],
		["Soin", "heal", "mag", false, "Heal", "heal"],
		["Rempart", "buff", "phys", false, "Tank", "bubble"],
		["Cri de guerre", "buff", "phys", false, "Tank", "banner"],
		["Protection", "buff", "phys", false, "Tank", "bubble"],
		["Glyphe de grès", "glyph", "mag", true, "Géomancien", "glyph"],
		["Marteau du colosse", "attack", "phys", false, "Tank", "hammer"],
		["Tempête de sable", "attack", "mag", true, "Géomancien", "tornado"],
		["Résurrection", "heal", "mag", true, "Heal", "angel"],
		["Trait arcanique", "attack", "mag", true, "Mage", "orb"],
		["Pistolet à silex", "attack", "phys", true, "Artificier", "bullet"],
		["Onde de choc", "attack", "phys", true, "Chasseur", "shock"],
		["Piège à loup", "trap", "phys", false, "Chasseur", "trap"],
	]
	var bad: Array[String] = []
	for c: Array in cases:
		var st: String = String(V.style_for(String(c[0]), String(c[1]), String(c[2]), bool(c[3]), String(c[4])))
		if st != String(c[5]) or V.tex(V._probe(st)) == null:
			bad.append("%s → %s (attendu %s)" % [String(c[0]), st, String(c[5])])
	ck(bad.is_empty(), "les familles nommées et leurs textures sont reconnues %s" % str(bad))
	ck(V.style_for("Fente", "attack", "phys", true, "Assassin") == "dagger", "Assassin à distance : dague")
	ck(V.style_for("Charge", "attack", "phys", true, "Tank") == "slash", "Tank en élan : coup de lame")
	ck(V.style_for("Javelot lourd", "attack", "phys", true, "Tank") == "arrow", "Javelot nommé : projectile")
	ck(V.style_for("Danse des lames", "attack", "phys", true, "Assassin") == "slash", "Danse des lames : coup de lame, pas ombre")

	# ── Catalogue réel : Combat.parse() fournit kind et dtype ; la distance réelle
	#    est testée en contexte proche et à distance lorsque la portée le permet. ──
	var spell_text: String = FileAccess.get_file_as_string("res://data/sorts.txt")
	var icon_text: String = FileAccess.get_file_as_string("res://data/spell_icons.txt")
	var icon_names: Dictionary = {}
	for line: String in icon_text.replace("\r", "").split("\n"):
		var ic: PackedStringArray = line.split(",")
		if ic.size() >= 2:
			icon_names[ic[0].strip_edges()] = true

	var rows: PackedStringArray = spell_text.replace("\r", "").split("\n")
	var row_count: int = 0
	var seen: Dictionary = {}
	var missing_icons: Array[String] = []
	var missing_textures: Array[String] = []
	var family_counts: Dictionary = {}
	var empty_by_kind: Dictionary = {}
	var settings: Node = root.get_node("GameSettings")
	var previous_quality: int = int(settings.get("graphics_quality"))
	var matrix := FileAccess.open("user://combat_vfx.csv", FileAccess.WRITE)
	if matrix == null:
		ck(false, "création du fichier de couverture")
		quit(1)
		return
	matrix.store_csv_line(["classe", "sort", "kind", "dtype", "distance", "famille", "texture_sonde", "mode", "qualite", "rendu", "suite_possible"])
	var anomalies: Array[String] = []
	var classes: Dictionary = {}
	var motifs := {}
	var by_class := {}
	var matrix_rows: int = 0
	var special: Dictionary = {}
	var unresolved: Array[String] = []
	var context_count: int = 0
	for i: int in range(1, rows.size()):
		var cols: PackedStringArray = rows[i].strip_edges().split(",")
		if cols.size() < 17 or cols[0].strip_edges() == "":
			continue
		var classe: String = cols[0].strip_edges()
		var name: String = cols[1].strip_edges()
		var key: String = classe + "/" + name
		if seen.has(key):
			ck(false, "clé de sort dupliquée : " + key)
		seen[key] = true
		row_count += 1
		if not icon_names.has(name):
			missing_icons.append(key)

		var spell: Dictionary = {
			"name": name, "classe": classe,
			"cost_pa": int(cols[2]), "cost_pm": int(cols[3]), "range": int(cols[4]),
			"effect": cols[5], "level_required": int(cols[6]), "spell_type": cols[7],
			"Degats_physiques": int(cols[8]), "Degats_magiques": int(cols[9]), "Soins": int(cols[10]),
			"Resistance_physique": int(cols[11]), "Resistance_magique": int(cols[12]),
			"Debuff_physique": int(cols[13]), "Debuff_magique": int(cols[14]),
			"Buff_physique": int(cols[15]), "Buff_magique": int(cols[16]),
		}
		var parsed: Dictionary = combat_script.parse(spell)
		var kind: String = String(parsed.get("kind", "attack"))
		var dtype: String = String(parsed.get("dtype", "phys"))
		var caster := {"classe":classe, "team":"player", "entity_type":"Player"}
		var profile := SpellFx.cast_profile(caster, name, kind)
		if profile != "":
			motifs[profile] = true
			if not by_class.has(classe):
				by_class[classe] = {}
			by_class[classe][name] = profile
		if profile == "levitate":
			ck(classe == "Mage" and name in ["Éclair", "Étincelle"], "lévitation réservée au Mage " + name)
		var max_range: int = int(cols[4])
		var min_range: int = int(parsed.get("min_range", 1))
		var contexts: Array[bool] = []
		classes[classe] = true
		if max_range == 0:
			contexts.append(false)
		elif max_range >= min_range and min_range <= 1:
			contexts.append(false)
		if max_range >= maxi(2, min_range):
			contexts.append(true)
		if contexts.is_empty():
			anomalies.append(key + " : portée incohérente")
			continue
		for ranged: bool in contexts:
			context_count += 1
			var style: String = String(V.style_for(name, kind, dtype, ranged, classe))
			var distance := "distance" if ranged else ("soi" if max_range == 0 else "contact")
			var texture: String = String(V._probe(style)) if style != "" else ""
			var generic: String = "a_examiner"
			if style == "":
				if kind == "attack" and (ranged or dtype == "phys"):
					generic = "anomalie_attaque"
					anomalies.append(key + " : attaque sans famille " + distance)
				elif kind == "attack":
					generic = "generique_magie_contact"
				elif kind in ["buff", "debuff", "summon"]:
					generic = "generique_" + kind
				elif FOLLOW_UP.has(kind):
					generic = "action_speciale"
					special[kind] = int(special.get(kind, 0)) + 1
				else:
					unresolved.append(key + " / " + kind + " / " + distance)
			for quality: int in [1, 2, 3]:
				settings.set("graphics_quality", quality)
				var tactical: bool = V2D.can_play_style(style)
				var iso: bool = V.can_play_style(style)
				if tactical != iso:
					anomalies.append(key + " : divergence " + GfxQuality.LABELS[quality])
				for mode: String in ["2D", "iso"]:
					var enabled: bool = tactical if mode == "2D" else iso
					var result := generic
					if enabled:
						result = "famille"
					elif style != "":
						result = "repli_economie" if quality == 1 and style in V2D.HEAVY else "anomalie_texture"
					matrix.store_csv_line([classe, name, kind, dtype, distance, style, texture, mode, GfxQuality.LABELS[quality], result, String(FOLLOW_UP.get(kind, ""))])
					matrix_rows += 1
			if style == "":
				empty_by_kind[kind] = int(empty_by_kind.get(kind, 0)) + 1
				continue
			family_counts[style] = int(family_counts.get(style, 0)) + 1
			var probe: String = String(V._probe(style))
			if probe == "" or V.tex(probe) == null or not V2D.supports(style):
				missing_textures.append("%s (%s/%s, %s)" % [key, kind, dtype, style])

	matrix.flush()
	var export_error := matrix.get_error()
	matrix.close()
	ck(export_error == OK, "écriture complète du CSV : " + error_string(export_error))
	print("  info  contextes spéciaux par type : ", special)
	print("  info  contextes sans classification : ", unresolved)
	settings.set("graphics_quality", previous_quality)
	print("Matrice VFX : %d lignes dans %s" % [matrix_rows, ProjectSettings.globalize_path("user://combat_vfx.csv")])
	ck(anomalies.is_empty(), "cohérence de la matrice %s" % str(anomalies))
	ck(matrix_rows == context_count * 6 and context_count >= row_count, "deux modes et trois qualités par contexte")
	ck(row_count >= 522 and classes.size() >= 12, "le catalogue des sorts héros est chargé")
	ck(seen.size() == row_count, "chaque sort héros possède une clé classe/nom unique")
	ck(missing_icons.is_empty(), "tous les sorts héros ont une entrée d'icône %s" % str(missing_icons))
	ck(missing_textures.is_empty(), "toutes les familles réellement sélectionnées ont une texture 2D/iso %s" % str(missing_textures))
	print("  info  catalogue : %d sorts, %d contextes de distance" % [row_count, context_count])
	print("  info  familles sélectionnées : %s" % str(family_counts))
	print("  info  replis sans famille par kind : %s" % str(empty_by_kind))

	# ── Lecture réelle de chaque famille dans un arbre de scène ───────────────────
	var vfx: Node3D = V.new()
	root.add_child(vfx)
	# Contrôler les affectations réelles : un simple décompte global masquerait
	# une préparation manquante dans une classe et une variante de trop ailleurs.
	var mage_spells := {"Boule de feu": "flames", "Éclair": "levitate", "Étincelle": "levitate",
		"Trait de glace": "crystals", "Explosion": "cinders", "Foudre": "charge_storm"}
	var mage_profiles: Dictionary = by_class.get("Mage", {})
	for spell_name: String in mage_spells:
		ck(mage_profiles.get(spell_name) == mage_spells[spell_name], "préparation du Mage · " + spell_name)
	for hero: String in classes:
		var active_profiles := {}
		for profile: String in (by_class.get(hero, {}) as Dictionary).values():
			active_profiles[profile] = true
		if hero == "Mage":
			ck(active_profiles.size() == 5 and active_profiles.has_all(mage_spells.values()), "cinq préparations pour le Mage")
		else:
			ck(active_profiles.size() == 1 and active_profiles.has(hero), "préparation propre à la classe " + hero)
	var tactical: Node2D = V2D.new()
	root.add_child(tactical)
	var caster2 := Node2D.new()
	var caster3 := Node3D.new()
	for q in [1, 2, 3]:
		settings.set("graphics_quality", q)
		for profile: String in motifs:
			vfx.cast_fx(profile, caster3, 2.0, 0.30)
			tactical.cast_fx(profile, caster2, 100.0, 0.30)
		var count := motifs.size() * (2 if q == 1 else 4)
		ck(vfx.get_child_count() == count and tactical.get_child_count() == count,
			"textures et budget des préparations en 2D et ISO, qualité %d" % q)
		await create_timer(0.20).timeout
		var active := 0
		for child in tactical.get_children():
			if child.visible and child.position.length() > 0.0:
				active += 1
		ck(active == count, "motifs animés hors du centre de la case")
		await create_timer(0.40).timeout
		ck(vfx.get_child_count() == 0 and tactical.get_child_count() == 0, "nettoyage des préparations")
	caster2.free()
	caster3.free()
	tactical.free()
	var all_styles: Array[String] = [
		"rock", "fireball", "magnet", "meteor", "explosion", "quake", "lightning", "plant", "roots", "crystal", "ice", "shield",
		"arrow", "volley", "slash", "poison", "leaves", "shadow", "holy", "wave", "heal", "bubble", "glyph", "hammer",
		"tornado", "dagger", "orb", "angel", "bullet", "shock", "trap", "banner",
	]
	settings.set("graphics_quality", 1)
	for st: String in all_styles:
		ck(V.can_play_style(st) == (st not in V2D.HEAVY), "sélection iso Économie " + st)
	settings.set("graphics_quality", 2)
	for biome in ["Forêt", "Brasier"]:
		var before: int = vfx.get_child_count()
		vfx.ground_kick(Vector3.ZERO, biome)
		ck(vfx.get_child_count() > before, "appui " + biome)
		await create_timer(0.85).timeout
		ck(vfx.get_child_count() <= before, "fin des particules " + biome)
	for st: String in all_styles:
		var ok: bool = await vfx.play(st, Vector3(0, 1, 0), Vector3(4.5, 0, 4.5),
			[Vector3(4.5, 0, 4.5), Vector3(6, 0, 4.5)], Color.ORANGE, Color.WHITE)
		ck(ok, "lecture iso " + st)
	for el: String in ["fire", "ice", "lightning", "poison", "shadow", "holy", "nature", "earth", "water", "arcane", "physical"]:
		vfx.impact_elem(Vector3(3, 1, 3), el, el == "fire")
	for sid: String in ["stun", "root", "invisible", "dmg_up", "weaken"]:
		vfx.status_fx(Vector3(3, 0, 3), sid, sid == "dmg_up", 2.0)
	ck(await vfx.play("explosion", Vector3(0, 1, 0), Vector3(6, 0, 6), [Vector3(6, 0, 6)], Color.ORANGE, Color.WHITE, "Roquette"),
		"roquette : obus puis explosion")
	vfx.summon_fx(Vector3(3, 0, 3))
	vfx.charge_fx(Vector3(3, 1, 3), Color.ORANGE, 0.3)
	vfx.telegraph([Vector3(3, 0, 3), Vector3(4.5, 0, 3)], Color.RED)
	for t5: String in ["charge", "trainee", "zone_menace", "aura_impact", "flash_plein_ecran", "poussiere_impact", "coeur", "bouclier_icone", "chaine_icone"]:
		ck(V.tex(t5) != null, "texture vague 4 : " + t5)
	vfx.trap_fx(Vector3(3, 0, 3))
	await create_timer(1.5).timeout
	ck(Engine.time_scale == 1.0, "vitesse du jeu rétablie après les arrêts sur image")
	settings.set("graphics_quality", previous_quality)
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)

