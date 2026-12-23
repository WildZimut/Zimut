extends SceneTree
## Passe 02 (08) — Consommables (emplacement spécifique, PAS du stuff) et PNJ acheteur.
## Vérifie : effet lancé et débité UNE FOIS par combat (garde _epoch), vente du stuff LIBRE
## seulement (un objet porté n'est jamais vendu), sauvegardes anciennes (sans clés
## « consumables » / « hero_consumables ») lisibles sans effet, corne rituelle = un ennemi
## de plus, plus dur (pari volontaire, jamais sur un boss).
## Lancement : godot --headless --path . -s tests/test_consommables.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	await process_frame
	var guard: int = 0
	while (gm.get_spells_data().is_empty() or gm.get_classes_data().is_empty()) and guard < 300:
		guard += 1
		await process_frame
	check(not gm.get_spells_data().is_empty(), "données chargées")

	_test_catalogue(pm)
	_test_piles_equipement(pm)
	_test_debit_une_fois(pm, gm)
	_test_retro_compat(pm, gm)
	_test_vente_libre(pm)
	_test_corne_rituelle(gm)

	print("")
	if fails > 0:
		print("ÉCHEC : %d test(s) en erreur." % fails)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)


func _test_catalogue(pm: Node) -> void:
	print("catalogue des consommables :")
	var cs: Dictionary = pm.CONSUMABLES
	check(cs.size() >= 5, "au moins 5 consommables (%d)" % cs.size())
	var effets := {}
	for id: String in cs:
		var d: Dictionary = cs[id]
		check(d.has("label") and d.has("effect") and d.has("value") and d.has("icon"),
			"%s : label/effect/value/icon définis" % id)
		effets[String(d["effect"])] = true
	check(effets.has("force") and effets.has("intelligence") and effets.has("vita"),
		"effets force/intelligence/vita présents")
	check(effets.has("drop") and effets.has("extra_enemy"),
		"effets drop/extra_enemy présents")


func _test_piles_equipement(pm: Node) -> void:
	print("piles et équipement :")
	var data: Dictionary = {"team": [{"classe": "Tank"}, {"classe": "Mage"}]}
	pm.add_consumable(data, "elixir_force", 3)
	check(pm.consumable_qty(data, "elixir_force") == 3, "add_consumable ×3 → pile = 3")
	pm.add_consumable(data, "id_inconnu", 2)
	check(pm.consumable_qty(data, "id_inconnu") == 0, "id inconnu → pile ignorée")
	pm.equip_consumable(data, "Tank", "elixir_force")
	check(pm.hero_consumable(data, "Tank") == "elixir_force", "Tank équipe l'élixir")
	pm.equip_consumable(data, "Tank", "")
	check(pm.hero_consumable(data, "Tank") == "", "déséquipage → vide")
	pm.equip_consumable(data, "Tank", "elixir_force")
	pm.add_consumable(data, "elixir_force", -3)
	check(pm.hero_consumable(data, "Tank") == "", "pile vide → plus d'équipement actif")
	pm.add_consumable(data, "elixir_force", -2)
	check(pm.consumable_qty(data, "elixir_force") == 0, "retrait borné à 0 (pile jamais négative)")
	pm.add_consumable(data, "tonique_vita", 2)
	pm.equip_consumable(data, "Mage", "tonique_vita")
	var eq: Array = pm.equipped_consumables(data)
	check(eq.size() == 1 and String(eq[0]["id"]) == "tonique_vita" and int(eq[0]["value"]) == 25,
		"equipped_consumables → 1 flacon valide, valeur 25")


func _save_conso() -> Dictionary:
	var data: Dictionary = {"difficulty": 2,
		"team": [{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}],
		"consumables": {"elixir_force": 2, "tonique_vita": 1},
		"hero_consumables": {"Tank": "elixir_force", "Mage": "tonique_vita"}}
	return data


func _test_debit_une_fois(pm: Node, gm: Node) -> void:
	print("effet lancé et débité UNE fois par combat :")
	var data: Dictionary = _save_conso()
	gm.active_save = data
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	gm.start_battle()
	var tank: Dictionary = {}
	var mage: Dictionary = {}
	for p: Dictionary in gm.players:
		if String(p.get("classe", "")) == "Tank":
			tank = p
		elif String(p.get("classe", "")) == "Mage":
			mage = p
	check(not tank.is_empty() and int(tank.get("force", 0)) >= 5,
		"élixir de force appliqué au Tank (force = %s)" % str(tank.get("force", "?")))
	check(not mage.is_empty() and int(mage.get("max_pv", 0)) >= 25,
		"tonique de vie appliqué au Mage (max_pv = %s)" % str(mage.get("max_pv", "?")))
	check(pm.consumable_qty(data, "elixir_force") == 1, "élixir débité (2 → 1)")
	check(pm.consumable_qty(data, "tonique_vita") == 0, "tonique débité (1 → 0)")
	gm._apply_consumables()
	check(pm.consumable_qty(data, "elixir_force") == 1, "re-application dans le MÊME combat → pas de second débit (garde _epoch)")
	gm.consumable_drop_pct = 0
	gm.init_entities()
	gm.start_battle()
	check(pm.consumable_qty(data, "elixir_force") == 0, "NOUVEAU combat → l'effet se relance et débite à nouveau (2 → 0)")


func _test_retro_compat(pm: Node, gm: Node) -> void:
	print("rétro-compatibilité des anciennes sauvegardes :")
	var old: Dictionary = {"difficulty": 1, "team": [{"classe": "Tank"}], "inventory": [],
		"gold": 5}
	check((pm.consumables(old) as Dictionary).is_empty(), "save sans « consumables » → pile vide")
	check(pm.hero_consumable(old, "Tank") == "", "save sans « hero_consumables » → rien d'équipé")
	check((pm.equipped_consumables(old) as Array).is_empty(), "aucun consommable équipé")
	pm.write_save(4, old)
	var back: Dictionary = pm.load_save(4)
	check(String(back.get("name", "?")) == String(old.get("name", "?")) and int(back.get("gold", -1)) == 5,
		"ancienne save écrite et relue sans erreur")
	gm.active_save = old
	gm.set_custom_team([{"classe": "Tank"}])
	gm.init_grid()
	gm.init_entities()
	gm.start_battle()
	check(gm.consumable_drop_pct == 0 and int(old.get("consumables", {}).get("elixir_force", 0)) == 0,
		"ancienne save au combat : rien appliqué, rien débité")


func _test_vente_libre(pm: Node) -> void:
	print("vente du stuff LIBRE seulement :")
	var worn: Dictionary = {"type": "arme", "name": "Hache portée", "level": 6, "rarity": "rare"}
	var libre: Dictionary = {"type": "armure", "name": "Tunique libre", "level": 5, "rarity": "rare"}
	var data: Dictionary = {"team": [{"classe": "Tank", "equipment": {"arme": worn}}],
		"inventory": [libre], "gold": 10}
	check(pm.sell_price(libre) == 14, "prix (niv 5, rare) = (2+5)×2 = 14 (sous le broyage)")
	check(pm.sell_price({"level": 1, "rarity": "commun"}) >= 1, "prix minimal = 1 or")
	check(not bool(pm.sell_item(data, 5).get("ok", true)), "index hors bornes → refus")
	var r: Dictionary = pm.sell_item(data, 0)
	check(bool(r.get("ok", false)), "vente du stuff libre acceptée")
	check(int(data["gold"]) == 24, "or crédité (10 + 14 = 24)")
	check((data["inventory"] as Array).is_empty(), "objet libre retiré de l'inventaire")
	var eq: Dictionary = (data["team"][0]["equipment"] as Dictionary).get("arme", {}) as Dictionary
	check(String(eq.get("name", "")) == "Hache portée", "l'objet PORTÉ n'est jamais vendu")


func _test_corne_rituelle(gm: Node) -> void:
	print("corne rituelle : un ennemi de plus, plus dur :")
	var base: Dictionary = {"difficulty": 2,
		"team": [{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}]}
	gm.active_save = base
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	var n0: int = (gm.enemies as Array).size()
	var ritual: Dictionary = {"difficulty": 2, "consumables": {"corne_rituelle": 1},
		"team": [{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}],
		"hero_consumables": {"Tank": "corne_rituelle"}}
	gm.active_save = ritual
	gm.set_custom_team([{"classe": "Tank"}, {"classe": "Mage"}, {"classe": "Chasseur"}])
	gm.init_grid()
	gm.init_entities()
	var n1: int = (gm.enemies as Array).size()
	check(n1 == n0 + 1, "corne équipée → 1 ennemi de plus (%d → %d)" % [n0, n1])
	if n1 > 0:
		var last: Dictionary = (gm.enemies as Array)[n1 - 1]
		var durci: bool = false
		for s: Dictionary in last.get("statuses", []) as Array:
			if String(s.get("id", "")) == "dmg_up":
				durci = true
		var pv: int = int(last.get("max_pv", 0))
		check(durci and pv > 0, "l'ennemi rituel est durci (dmg_up=%s, max_pv=%d)" % [str(durci), pv])
	gm.active_save = {}
