extends SceneTree
## test_nations_arenes_aimants_v567.gd — V567 : les Nations Arènes (Champion) et Aimants (Magnétiseur).
## godot --headless --path . -s tests/test_nations_arenes_aimants_v567.gd
var failures: int = 0


func _init() -> void:
	_boot.call_deferred()


func check(c: bool, l: String) -> void:
	if c:
		print("  ok  %s" % l)
	else:
		failures += 1
		print("  ÉCHEC  %s" % l)


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var NAT: GDScript = load("res://scripts/Nations.gd")
	var ISO: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var TER: GDScript = load("res://scripts/AdventureTerrain.gd")
	var MOBS: GDScript = load("res://scripts/AdventureMobs.gd")
	var ST: GDScript = load("res://scripts/Stones.gd")
	var SH: GDScript = load("res://scripts/Shards.gd")
	var BE: GDScript = load("res://scripts/BiomeEffects.gd")
	var QU: GDScript = load("res://scripts/Quests.gd")
	var BS: GDScript = load("res://scripts/Bestiaire.gd")
	var CSU: GDScript = load("res://scripts/CityScreenUI.gd")
	var CS: GDScript = load("res://scripts/ConquestSystem.gd")
	var WL: GDScript = load("res://scripts/WorldLayout.gd")
	var JCC: GDScript = load("res://scripts/JccCards.gd")
	var D: GDScript = load("res://scripts/Dungeons.gd")
	var zone_of := {"Arènes": "arenes_cite", "Aimants": "aimants_mines"}
	var hero_of := {"Arènes": "Champion", "Aimants": "Magnétiseur"}

	print("Un héros = une Nation :")
	var heroes: Dictionary = {}
	for b: String in NAT.DATA.keys():
		var h: String = String(NAT.DATA[b].get("hero", ""))
		check(not heroes.has(h), "%s n'a qu'une Nation (%s)" % [h, b])
		heroes[h] = b
	check(heroes.get("Champion", "") == "Arènes" and heroes.get("Magnétiseur", "") == "Aimants", "Champion -> Arènes, Magnétiseur -> Aimants")
	check(NAT.ORDER.size() == 12 and NAT.PROGRESSION.size() == 12, "12 Nations (hors Donjon)")

	print("Tranches et voyage :")
	var prev: int = 0
	var ok_bands: bool = true
	for b: String in NAT.PROGRESSION + ["Donjon"]:
		var r: Vector2i = NAT.level_band(b)
		if r.x != prev + 1 or r.y < r.x + 5:
			ok_bands = false
		prev = r.y
	check(ok_bands and prev == 100, "13 tranches contiguës d'au moins 6 niveaux, jusqu'à 100")
	check(NAT.level_band("Arènes").x > 25 and NAT.level_band("Aimants").x > NAT.level_band("Arènes").y, "Arènes puis Aimants juste après le déblocage des héros (niveau 25)")
	# la chaîne des zones suit l'ordre de progression des Nations
	var chain: Array[String] = []
	var cur: String = "foret_sylve"
	while cur != "":
		chain.append(String(pm.ADVENTURE_ZONES[cur]["biome"]))
		var nxt: String = ""
		for z: String in pm.ADVENTURE_ZONES.keys():
			if String(pm.ADVENTURE_ZONES[z].get("unlock", "")) == cur:
				nxt = z
		cur = nxt
	check(chain == NAT.PROGRESSION + ["Donjon"], "chaîne des zones = ordre de progression (%s)" % " → ".join(PackedStringArray(chain)))
	# grille : chaque carte n'a de portes que vers la précédente et la suivante
	var ok_gates: bool = true
	for z: String in pm.ADVENTURE_ZONES.keys():
		var prev_z: String = String(pm.ADVENTURE_ZONES[z].get("unlock", ""))
		for g: Dictionary in (TER.gates_of(z) as Dictionary).values():
			var to: String = String(g["to"])
			if to != prev_z and String(pm.ADVENTURE_ZONES[to].get("unlock", "")) != z:
				ok_gates = false
				print("     porte parasite %s -> %s" % [z, to])
	check(ok_gates, "pas de porte entre deux Nations non consécutives")

	for b: String in ["Arènes", "Aimants"]:
		var z: String = String(zone_of[b])
		var d: Dictionary = NAT.DATA[b]
		print("%s (%s) :" % [b, z])
		check(pm.ADVENTURE_ZONES.has(z) and String(pm.ADVENTURE_ZONES[z]["biome"]) == b, "zone d'Aventure")
		var band: Vector2i = NAT.level_band(b)
		var rg: Vector2i = MOBS.level_range(z)
		check(rg.x >= band.x and rg.y <= band.y, "monstres %d-%d dans la tranche" % [rg.x, rg.y])
		var guardian: bool = false
		for p: Dictionary in (pm.ADVENTURE_POIS[z] as Dictionary).values():
			if String(p.get("guardian", "")) == b:
				guardian = true
		check(guardian, "donjon de Nation (Gardien de la Pierre)")
		check(D.room_level(b, 4) == band.y, "salle du Gardien au niveau %d" % band.y)
		check(pm.DUNGEON_TIER_NAMES.has(b) and (pm.DUNGEON_TIER_NAMES[b] as Array).size() == 4, "4 donjons de palier nommés")
		# visuels
		var skins_ok: bool = true
		for s: String in d["skins"]:
			if NAT.load_enemy(String(d["folder"]), s) == null or NAT.LABEL.get(s, "") == "":
				skins_ok = false
		check(skins_ok, "sprites et noms des monstres")
		check(NAT.boss_texture(b) != null and NAT.boss_title(b) != "", "boss illustré : %s" % NAT.boss_title(b))
		check(ISO.nation_dir(b) == String(d["folder"]) + "_wk", "décors façon Wakfu (%s)" % ISO.nation_dir(b))
		check(ResourceLoader.exists(ISO.decor_path(ISO.nation_dir(b) + "/arbre")), "décor « arbre » présent")
		var tiles: Array = ISO.tileset_wk(b)
		var tiles_ok: bool = tiles.size() == 9
		for t: String in tiles:
			tiles_ok = tiles_ok and ResourceLoader.exists("res://assets/sprites/tiles/%s.png" % t)
		check(tiles_ok, "9 tuiles de sol")
		check(ResourceLoader.exists("res://assets/sprites/tiles/%s_01.png" % String(d["tile"])), "tuiles des combats")
		check((ISO.npc_sprites(b) as Array).size() >= 6, "PNJ dessinés")
		# systèmes
		check(ST.DATA.has(b) and ST.ORDER.has(b), "Pierre : %s" % ST.stone_name(b))
		check(SH.FORT.has(b), "éclat de Pierre")
		check(BE.has(b) and BE.describe(b) != "", "effet de terrain : %s" % BE.title(b))
		check((QU.VILLAGES[b] as Array).size() == 5 and (QU.NAMES[b] as Array).size() == 5 and QU.FOES.has(b), "villages et PNJ de quêtes")
		check((BS.NATION_MOBS[b] as Array).size() == 3, "bestiaire")
		check(CSU.DISTRICTS.has(b) and CSU.ART.has(b), "quartiers de ville")
		check(CS.WONDERS.has(b) and CS.NATION_BANNERS.has(b), "merveille et bannière")
		check(ResourceLoader.exists("res://assets/ui/forge/stone_%s.png" % String(d["folder"])), "icône de la Pierre")
		var cities: Array = pm.conquest_nation_cities(b)
		var rewards_ok: bool = cities.size() == 4
		for c: String in cities:
			rewards_ok = rewards_ok and pm.CONQUEST_CITY_REWARDS.has(c) and ConquestSystem.path_to(["capitale"], pm.CONQUEST_ROUTES, c).size() > 0
		check(rewards_ok, "4 villes de Conquête reliées, avec butin")
		check(WL.active() and WL.nation_pos(z, {z: Vector2(-1, -1)}) != Vector2(-1, -1), "placée sur la carte du monde procédurale")
		check(String(JCC.get_card("c_" + String(hero_of[b]).to_lower().replace("é", "e")).get("nation", "")) == b, "carte JCC du héros rattachée à la Nation")
		check(JCC.NATION_FORTS.has(b) and JCC.SYNERGIES.has(b), "fortifications et synergie JCC")
	var en: String = FileAccess.get_file_as_string("res://data/ennemis.txt")
	check(en.contains("Boss Champion Déchu,") and en.contains("Boss Titan Magnétique,"), "statistiques des deux boss")
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
