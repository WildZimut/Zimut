extends SceneTree
## Passe 03 (02) — Les PNJ sont montrés sur la carte à leur vraie case de jeu.
## Pour chaque PNJ de la nation : case sur la carte (npc_pins → NpcPlacement) ==
## world_to_cell(node.position) dans la scène ISO instanciée. Même test sur une 2e nation.
##   godot --headless --path . -s tests/test_passe03_npc_positions.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var AW: GDScript = load("res://scripts/adventure3d/Adv3DWorld.gd")
	var AT: GDScript = load("res://scripts/AdventureTerrain.gd")
	var Atlas: GDScript = load("res://scripts/adventure3d/Adv3DAtlas.gd")
	var NP: GDScript = load("res://scripts/NpcPlacement.gd")
	check(NP != null, "le module NpcPlacement se charge")

	for zone: String in ["foret_sylve", "brasier_cendres"]:
		var data: Dictionary = pm.new_game(4, "Passe03PNJ")
		data["campaign_mode"] = "adventure"
		data["adventure_view"] = "iso"
		var adv: Dictionary = pm.adventure_state(data)
		gm.active_save = data
		gm.active_slot = 4
		pm.adventure_unlock_zone(adv, zone)
		pm.adventure_enter_zone(adv, zone)
		# terrain vierge (avant les solids posés par la scène) : mêmes entrées que la scène ;
		# copie profonde — le dictionnaire renvoyé est partagé et la scène va le modifier.
		AT._cache.erase(zone)
		var t: Dictionary = (AT.zone_terrain(zone) as Dictionary).duplicate(true)
		var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
		root.add_child(sc)
		await create_timer(2.5).timeout
		sc._close_modal()

		# ── Cases réelles en jeu (scène ISO) ─────────────────────────────────────
		var seen: Dictionary = {}          # id -> case en jeu
		for e: Dictionary in sc._npcs:
			var d: Dictionary = sc._npc_defs[int(e["index"])]
			var node: Node3D = e["node"]
			seen[String(d["id"])] = AW.world_to_cell((node as Node3D).position)
		check(seen.size() >= 1, "%s : la scène a placé au moins un PNJ (%d)" % [zone, seen.size()])

		# ── Carte des nations : mêmes cases que la scène ─────────────────────────
		var pins: Array = Atlas.npc_pins(adv, zone)
		var pin_cells: Dictionary = {}
		for p: Dictionary in pins:
			pin_cells[String(p["name"])] = p["cell"] as Vector2i
		# chaque PNJ placé en jeu porte une pastille exactement sur sa case
		var mismatch: int = 0
		for id: String in seen.keys():
			var on_map: bool = false
			for p: Dictionary in pins:
				if (p["cell"] as Vector2i) == seen[id]:
					on_map = true
					break
			if not on_map:
				mismatch += 1
				print("    écart : PNJ %s en jeu sur %s, absent de la carte (%s pastilles)" % [id, str(seen[id]), str(pins)])
		check(mismatch == 0, "%s : chaque PNJ de la scène est sur la carte, à sa case exacte (%d écarts)" % [zone, mismatch])
		# les pastilles correspondent toutes à une case de PNJ réelle (pas de PNJ fantôme)
		var ghost: int = 0
		for p: Dictionary in pins:
			if not (seen.values() as Array).has(p["cell"] as Vector2i):
				ghost += 1
		check(ghost == 0, "%s : aucune pastille de PNJ absent de la scène (%d fantômes)" % [zone, ghost])
		# les pastilles ne sont plus empilées sur le centre du village (bug d'origine)
		var stacked: int = 0
		for p: Dictionary in pins:
			for v: Vector2i in (t.get("villages", []) as Array):
				if (p["cell"] as Vector2i) == v:
					stacked += 1
		check(stacked == 0, "%s : aucune pastille collée sur un centre de village (%d)" % [zone, stacked])
		# au zoom 1, les pastilles ne sont pas toutes confondues en un point
		if pins.size() >= 2:
			var uniq: Dictionary = {}
			for p: Dictionary in pins:
				uniq[str(p["cell"])] = true
			check(uniq.size() >= 2, "%s : les pastilles ne sont pas toutes sur le même point (%d cases distinctes)" % [zone, uniq.size()])

		# ── Source unique : le registre de la scène porte exactement les cases réelles ──
		var spots1: Dictionary = NP.spots(zone, t, sc._npc_defs, sc.manager.gates())
		var spots2: Dictionary = NP.spots(zone, t, sc._npc_defs, sc.manager.gates())
		check(str(spots1) == str(spots2), "%s : NpcPlacement.spots est déterministe" % zone)
		# hors session, le recalcul sur terrain vierge ne peut pas reproduire les solids posés
		# par la scène (décor, bâtisses) : c'est le registre qui fait foi en session.
		var same: bool = true
		for id2: String in seen.keys():
			if not (NP.live(zone) as Dictionary).has(id2) or ((NP.live(zone) as Dictionary)[id2] as Vector2i) != seen[id2]:
				same = false
		check(same and (NP.live(zone) as Dictionary).size() == seen.size(),
			"%s : la scène enregistre ses cases exactes pour la carte (source unique)" % zone)

		sc.queue_free()
		await process_frame

	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
