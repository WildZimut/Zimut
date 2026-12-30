extends SceneTree
## Passe 04 (01) : achat/vente dans les bâtisses, via les boutons de la scène ISO.
## Couvre le vrai dictionary manager.save, les deux onglets, les refus sans débit, le stock
## déterministe, la confirmation rare, le défilement conservé, Retour par index et la recharge.
##   godot --headless --path . -s tests/test_passe04_boutiques.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _named(sc: Node, node_name: String) -> Button:
	if sc._modal_root == null:
		return null
	return sc._modal_root.find_child(node_name, true, false) as Button


func _label(sc: Node, node_name: String) -> Label:
	if sc._modal_root == null:
		return null
	return sc._modal_root.find_child(node_name, true, false) as Label


func _find_meta(node: Node, key: String, value: Variant) -> Button:
	if node == null:
		return null
	if node is Button and node.has_meta(key) and node.get_meta(key) == value:
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_meta(child, key, value)
		if found != null:
			return found
	return null


func _find_button_text(node: Node, needle: String) -> Button:
	if node == null:
		return null
	if node is Button and (node as Button).text.contains(needle):
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_button_text(child, needle)
		if found != null:
			return found
	return null


func _press(button: Button, message: String) -> bool:
	check(button != null, message)
	if button == null:
		return false
	button.pressed.emit()
	return true


func _stock_ids(stock: Array) -> Array:
	var out: Array = []
	for article: Dictionary in stock:
		out.append(String(article.get("id", "")))
	return out


func _inventory_index(data: Dictionary, item_name: String) -> int:
	var inv: Array = data.get("inventory", []) as Array
	for i: int in range(inv.size()):
		if String((inv[i] as Dictionary).get("name", "")) == item_name:
			return i
	return -1


func _ensure_interior(sc: Node, iid: String) -> int:
	var inters: Array = sc._interiors
	for i: int in range(inters.size()):
		if String((inters[i] as Dictionary).get("interior", "")) == iid:
			return i
	# Fixture d'interface si le tirage du village ne pose pas ce type : la scène et ses vrais
	# boutons sont tout de même utilisés. Les coordonnées lointaines ne déclenchent aucun trajet.
	inters.append({
		"interior": iid,
		"kind": iid,
		"cell": Vector3(9999, 0, 9999),
		"door": Vector3(9999, 0, 9999),
		"map_cell": Vector2i(-99, -99),
		"village": Vector3(-99, 0, -99),
		"mark": null,
		"name": AdvIsoInterior.short_name(iid),
	})
	return inters.size() - 1


func _open_interior_shop(sc: Node, i: int) -> void:
	sc._open_interior(i)
	_press(_named(sc, "InteriorShop"), "le bouton Acheter/Vendre de la bâtisse %d existe" % i)


func _test_stocks(pm: Node, data: Dictionary) -> void:
	var before: String = JSON.stringify(data)
	var forge_a: Array = pm.shop_stock(data, "foret_sylve", "forge")
	var forge_b: Array = pm.shop_stock(data, "foret_sylve", "forge")
	check(forge_a.size() == 6, "la forge propose six équipements (%d)" % forge_a.size())
	check(str(forge_a) == str(forge_b), "le stock de la forge est déterministe")
	var forge_ok: bool = true
	for article: Dictionary in forge_a:
		var it: Dictionary = article.get("item", {}) as Dictionary
		var slot: String = pm.slot_for_type(String(it.get("type", "")))
		if not ["arme", "armure"].has(slot) \
				or String(it.get("rarity", "")) not in ["commun", "rare"] \
				or int(it.get("level", 1)) > HeroUnlock.player_level(data) \
				or int(article.get("price", 0)) != 4 * pm.sell_price(it) \
				or int(article.get("price", 0)) <= pm.sell_price(it):
			forge_ok = false
	check(forge_ok, "forge : armes/armures communes ou rares, niveau adapté, prix = 4 × vente sans profit")
	var shop: Array = pm.shop_stock(data, "foret_sylve", "boutique")
	check(shop.size() == 6, "la boutique propose six autres équipements (%d)" % shop.size())
	var shop_ok: bool = true
	for article2: Dictionary in shop:
		var it2: Dictionary = article2.get("item", {}) as Dictionary
		if ["arme", "armure"].has(pm.slot_for_type(String(it2.get("type", "")))):
			shop_ok = false
	check(shop_ok, "la boutique ne revends pas les armes/armures de la forge")
	var herbs: Array = pm.shop_stock(data, "foret_sylve", "herboristerie")
	check(_stock_ids(herbs) == ["consumable:elixir_force", "consumable:philtre_intelligence", "consumable:corne_rituelle", "consumable:gris_gris"],
		"l'herboristerie propose les quatre consommables prévus")
	var expected_prices: Dictionary = {"elixir_force": 60, "philtre_intelligence": 60, "corne_rituelle": 40, "gris_gris": 80}
	var prices_ok: bool = herbs.size() == 4
	for article3: Dictionary in herbs:
		var cid: String = String(article3.get("consumable_id", ""))
		if int(article3.get("price", 0)) != int(expected_prices.get(cid, -1)):
			prices_ok = false
	check(prices_ok, "les prix des consommables sont ceux de la spécification")
	var bakery: Array = pm.shop_stock(data, "foret_sylve", "boulangerie")
	check(bakery.size() == 1 and String(bakery[0].get("consumable_id", "")) == "tonique_vita" \
		and int(bakery[0].get("price", 0)) == 50, "la boulangerie propose le tonique de vie à 50 or")
	check(JSON.stringify(data) == before, "consulter un stock ne crée ni ne modifie aucune donnée de sauvegarde")


func _test_hotspots() -> void:
	for iid: String in AdvIsoInterior.INTERIORS:
		var points: Array = AdvIsoInterior.hotspots(iid)
		var spaced: bool = true
		for a: int in range(points.size()):
			for b: int in range(a + 1, points.size()):
				var pa: Vector2 = points[a]["pos"] as Vector2
				var pb: Vector2 = points[b]["pos"] as Vector2
				if absf(pa.x - pb.x) < 0.30 - 0.0001 and absf(pa.y - pb.y) < 0.12 - 0.0001:
					spaced = false
		check(spaced, "%s : aucun couple de points d'intérêt ne se chevauche" % iid)
	var counter_ok: bool = false
	for h: Dictionary in AdvIsoInterior.hotspots("boutique"):
		if String(h.get("label", "")) == "Le comptoir" and String(h.get("action", "")) == "shop":
			counter_ok = true
	check(counter_ok, "Le comptoir est câblé pour ouvrir la boutique")


func _boot() -> void:
	await process_frame
	root.size = Vector2i(844, 390) # paysage de téléphone : les actions doivent rester à l'écran
	var pm: Node = root.get_node("ProgressionManager")
	var gm: Node = root.get_node("GameManager")
	var data: Dictionary = pm.new_game(4, "Passe04Boutiques")
	pm.rebuild_team(data, ["Tank"])
	(data["player"] as Dictionary)["level"] = 12
	data["gold"] = 5000
	for n: int in range(10):
		var it: Dictionary = pm.forged_item_ranked(pm.craft_recipe("Dague en fer"), 1, "commun")
		it["name"] = "Commun test %d" % n
		data["inventory"].append(it)
	var rare: Dictionary = pm.forged_item_ranked(pm.craft_recipe("Arc de chasse"), 1, "rare")
	rare["name"] = "Objet rare test"
	data["inventory"].append(rare)
	var worn: Dictionary = pm.forged_item_ranked(pm.craft_recipe("Dague en fer"), 1, "rare")
	worn["name"] = "Objet porté test"
	(data["team"][0]["equipment"] as Dictionary)["arme"] = worn

	_test_stocks(pm, data)
	_test_hotspots()

	data["campaign_mode"] = "adventure"
	data["adventure_view"] = "iso"
	var adv: Dictionary = pm.adventure_state(data)
	gm.active_save = data
	gm.active_slot = 4
	pm.adventure_unlock_zone(adv, "foret_sylve")
	pm.adventure_enter_zone(adv, "foret_sylve")
	var sc: Node = (load("res://scenes/AdventureIso.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await create_timer(2.5).timeout
	sc._close_modal()
	check(sc.manager.save == data, "la scène utilise la sauvegarde complète, pas son sous-dictionary Aventure")

	var indexes: Dictionary = {}
	for iid: String in ["forge", "boutique", "herboristerie", "boulangerie"]:
		var idx: int = _ensure_interior(sc, iid)
		indexes[iid] = idx
		sc._open_interior(idx)
		var shop_button: Button = _named(sc, "InteriorShop")
		check(shop_button != null and shop_button.custom_minimum_size.y >= 48.0,
			"%s : le bouton Acheter/Vendre est présent et sa cible tactile fait ≥ 48 px" % iid)

	# ── Achat d'un consommable via les boutons, solde visible et persistance ──────────
	var herbo: int = int(indexes["herboristerie"])
	_open_interior_shop(sc, herbo)
	await process_frame
	await process_frame
	check(_named(sc, "ShopTabBuy") != null and _named(sc, "ShopTabSell") != null, "les deux onglets Acheter/Vendre sont présents")
	var buy_tab := _named(sc, "ShopTabBuy")
	var green_buy := (buy_tab.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color
	var item_bg := (_named(sc, "ShopBuy_0").get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	check(buy_tab.disabled and green_buy.g > maxf(green_buy.b, green_buy.r), "ACHETER sélectionné en vert")
	check(item_bg.b > maxf(item_bg.g, item_bg.r), "les articles ont un fond bleu distinct")
	for tab_name: String in ["ShopTabBuy", "ShopTabSell", "ShopBack"]:
		var tab_button: Button = _named(sc, tab_name)
		check(tab_button != null and tab_button.custom_minimum_size.y >= 48.0, "%s : cible tactile ≥ 48 px" % tab_name)
	var gold_label: Label = _label(sc, "ShopGold")
	check(gold_label != null and gold_label.text.contains(str(int(data["gold"]))), "l'or courant est visible hors de la liste")
	var scroll: ScrollContainer = sc._shop_scroll()
	var quit: Button = _named(sc, "ShopQuit")
	check(scroll != null and scroll.find_child("TouchScroll", true, false) != null, "la liste utilise TouchScroll")
	check(quit != null and quit.is_visible() and quit.custom_minimum_size.y >= 48.0 \
		and scroll != null and not scroll.is_ancestor_of(quit), "QUITTER reste visible et hors de la zone défilante")
	if quit != null:
		var vp: Rect2 = sc.get_viewport().get_visible_rect()
		var qr: Rect2 = quit.get_global_rect()
		check(qr.position.y >= vp.position.y and qr.end.y <= vp.end.y + 1.0, "QUITTER tient dans l'écran paysage")
	var elixir_button: Button = _find_meta(sc._modal_root, "article_id", "consumable:elixir_force")
	var gold_before: int = int(data["gold"])
	var qty_before: int = pm.consumable_qty(data, "elixir_force")
	if _press(elixir_button, "le bouton d'achat de l'élixir existe"):
		check(int(data["gold"]) == gold_before - 60, "achat consommable : 60 pièces d'or débitées dans manager.save")
		check(pm.consumable_qty(data, "elixir_force") == qty_before + 1, "achat consommable : la pile augmente")
		var refreshed_gold: Label = _label(sc, "ShopGold")
		check(refreshed_gold != null and refreshed_gold.text.contains(str(int(data["gold"]))), "le solde est rafraîchi après l'achat")
	sc.manager.flush()
	var reloaded: Dictionary = pm.load_save(4)
	check(int(reloaded.get("gold", -1)) == int(data["gold"]) \
		and pm.consumable_qty(reloaded, "elixir_force") == pm.consumable_qty(data, "elixir_force"),
		"l'achat de consommable survit à un rechargement")

	# ── Refus sans débit ni livraison ────────────────────────────────────────────────
	gold_before = int(data["gold"])
	qty_before = pm.consumable_qty(data, "corne_rituelle")
	data["gold"] = 0
	_open_interior_shop(sc, herbo)
	var horn_button: Button = _find_meta(sc._modal_root, "article_id", "consumable:corne_rituelle")
	if _press(horn_button, "le bouton de la corne rituelle existe"):
		check(int(data["gold"]) == 0, "or insuffisant : aucun débit")
		check(pm.consumable_qty(data, "corne_rituelle") == qty_before, "or insuffisant : aucun consommable livré")
		var feedback: Label = _label(sc, "ShopFeedback")
		check(feedback != null and feedback.visible and feedback.text.contains("Or insuffisant"), "le refus affiche une raison claire")
	data["gold"] = gold_before

	# ── Achat d'un équipement, retrait du stock et invalidation de l'ancien article ──
	var forge: int = int(indexes["forge"])
	_open_interior_shop(sc, forge)
	var stock_before: Array = pm.shop_stock(data, "foret_sylve", "forge")
	check(not stock_before.is_empty(), "le stock de la forge est disponible dans l'interface")
	if not stock_before.is_empty():
		var article: Dictionary = stock_before[0]
		var article_id: String = String(article["id"])
		var price: int = int(article["price"])
		gold_before = int(data["gold"])
		var inv_before: int = (data["inventory"] as Array).size()
		var buy_button: Button = _find_meta(sc._modal_root, "article_id", article_id)
		if _press(buy_button, "le bouton du premier équipement existe"):
			check(int(data["gold"]) == gold_before - price, "achat équipement : le bon prix est débité")
			check((data["inventory"] as Array).size() == inv_before + 1, "achat équipement : l'objet rejoint le sac")
			check(bool((data.get("shop_bought", {}) as Dictionary).get(article_id, false)), "l'article acheté est mémorisé")
			check(_find_meta(sc._modal_root, "article_id", article_id) == null, "l'article acheté n'est plus représenté dans le stock affiché")
		sc.manager.flush()
		reloaded = pm.load_save(4)
		check(bool((reloaded.get("shop_bought", {}) as Dictionary).get(article_id, false)), "le stock acheté survit à un rechargement")
		check(_stock_ids(pm.shop_stock(reloaded, "foret_sylve", "forge")) == _stock_ids(pm.shop_stock(data, "foret_sylve", "forge")),
			"le stock restant est identique après rechargement")
		var balance: int = int(data["gold"])
		var count: int = (data["inventory"] as Array).size()
		var stale: Dictionary = pm.buy_item(data, "foret_sylve", "forge", {"id": article_id})
		check(not bool(stale.get("ok", true)) and int(data["gold"]) == balance \
			and (data["inventory"] as Array).size() == count, "un ancien bouton ne peut pas racheter le même article")

	# ── Vente commune via le bouton, défilement conservé ─────────────────────────────
	var boutique: int = int(indexes["boutique"])
	_open_interior_shop(sc, boutique)
	_press(_named(sc, "ShopTabSell"), "l'onglet VENDRE est pressé depuis l'achat")
	await process_frame
	await process_frame
	var sell_tab := _named(sc, "ShopTabSell")
	var green_sell := (sell_tab.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color
	check(sell_tab.disabled and green_sell == green_buy and not _named(sc, "ShopTabBuy").disabled, "la sélection verte passe sur VENDRE")
	scroll = sc._shop_scroll()
	var sell_gold: Label = _label(sc, "ShopGold")
	check(sell_gold != null and sell_gold.is_visible() and (scroll == null or not scroll.is_ancestor_of(sell_gold)),
		"l'or reste visible hors de la liste après le changement d'onglet")
	if scroll != null:
		scroll.scroll_vertical = 96
	await process_frame
	var kept: int = scroll.scroll_vertical if scroll != null else 0
	check(kept > 0, "la liste de vente peut défiler")
	var sell_index: int = _inventory_index(data, "Commun test 5")
	check(sell_index >= 0, "l'objet commun à vendre est dans le sac de manager.save")
	var sold_item: Dictionary = {}
	if sell_index >= 0:
		sold_item = (data["inventory"] as Array)[sell_index] as Dictionary
	var sell_price: int = pm.sell_price(sold_item)
	gold_before = int(data["gold"])
	var inv_before: int = (data["inventory"] as Array).size()
	var sell_button: Button = _find_meta(sc._modal_root, "inventory_index", sell_index)
	if _press(sell_button, "le bouton de vente de l'objet commun existe"):
		check(int(data["gold"]) == gold_before + sell_price, "vente : l'or augmente dans manager.save")
		check((data["inventory"] as Array).size() == inv_before - 1 \
			and _inventory_index(data, "Commun test 5") < 0, "vente : l'objet est retiré du sac")
		check(_named(sc, "ShopConfirmSell") == null, "un objet commun ne demande pas de confirmation")
		await process_frame
		await process_frame
		scroll = sc._shop_scroll()
		check(scroll != null and scroll.scroll_vertical == kept, "la position de défilement est conservée après la vente")
	sc.manager.flush()

	# ── Confirmation rare : ANNULER puis VENDRE ──────────────────────────────────────
	sc._open_shop_modal(boutique, "sell", 0)
	var rare_index: int = _inventory_index(data, "Objet rare test")
	gold_before = int(data["gold"])
	inv_before = (data["inventory"] as Array).size()
	var rare_button: Button = _find_meta(sc._modal_root, "inventory_index", rare_index)
	if _press(rare_button, "le bouton de vente de l'objet rare existe"):
		check(_named(sc, "ShopConfirmSell") != null and _named(sc, "ShopConfirmCancel") != null,
			"une vente rare affiche VENDRE et ANNULER")
		var confirm_gold: Label = _label(sc, "ShopGold")
		check(confirm_gold != null and confirm_gold.text.contains(str(gold_before)), "l'or reste visible pendant la confirmation")
		check(int(data["gold"]) == gold_before and (data["inventory"] as Array).size() == inv_before,
			"la demande de confirmation ne vend rien")
		_press(_named(sc, "ShopConfirmCancel"), "le bouton ANNULER existe")
		check(int(data["gold"]) == gold_before and _inventory_index(data, "Objet rare test") >= 0,
			"ANNULER conserve l'objet et l'or")
		rare_index = _inventory_index(data, "Objet rare test")
		var rare_still: Dictionary = {}
		if rare_index >= 0:
			rare_still = (data["inventory"] as Array)[rare_index] as Dictionary
		sell_price = pm.sell_price(rare_still)
		_press(_find_meta(sc._modal_root, "inventory_index", rare_index), "la vente rare peut être redemandée")
		_press(_named(sc, "ShopConfirmSell"), "le bouton VENDRE de confirmation existe")
		check(int(data["gold"]) == gold_before + sell_price \
			and _inventory_index(data, "Objet rare test") < 0, "VENDRE confirme le crédit et retire l'objet rare")
	sc.manager.flush()

	# ── Petit écran paysage : le refus ne repousse pas les actions hors écran ────────
	root.size = Vector2i(640, 320)
	await process_frame
	await process_frame
	var small_gold: int = int(data["gold"])
	data["gold"] = 0
	_open_interior_shop(sc, herbo)
	_press(_find_meta(sc._modal_root, "article_id", "consumable:corne_rituelle"), "le refus est aussi testé en 640 × 320")
	await process_frame
	await process_frame
	var small_quit: Button = _named(sc, "ShopQuit")
	var small_back: Button = _named(sc, "ShopBack")
	var small_vp: Rect2 = sc.get_viewport().get_visible_rect()
	for action_button: Button in [small_quit, small_back]:
		check(action_button != null and action_button.is_visible() \
			and small_vp.has_point(action_button.get_global_rect().position) \
			and small_vp.has_point(action_button.get_global_rect().end - Vector2(1, 1)),
			"640 × 320 avec refus : RETOUR/QUITTER reste entièrement à l'écran")
	var small_feedback: Label = _label(sc, "ShopFeedback")
	check(small_feedback != null and small_feedback.is_visible() and small_feedback.text.contains("Or insuffisant"),
		"640 × 320 : la raison du refus reste affichée")
	data["gold"] = small_gold

	# ── Les objets portés ne sont jamais proposés ────────────────────────────────────
	sc._open_shop_modal(boutique, "sell", 0)
	var worn_listed: bool = _find_button_text(sc._modal_root, "Objet porté test") != null
	var inv: Array = data.get("inventory", []) as Array
	for j: int in range(inv.size()):
		if String((inv[j] as Dictionary).get("name", "")) == "Objet porté test":
			worn_listed = true
	check(not worn_listed and String((data["team"][0]["equipment"] as Dictionary)["arme"].get("name", "")) == "Objet porté test",
		"l'objet porté reste sur le héros et aucun bouton de vente ne le propose")

	# ── Le comptoir ouvre la boutique ────────────────────────────────────────────────
	sc._open_interior(boutique)
	var counter: Button = _find_meta(sc._modal_root, "hotspot", "Le comptoir")
	if _press(counter, "le hotspot Le comptoir est visible dans la scène"):
		check(_named(sc, "ShopTabBuy") != null, "Le comptoir ouvre bien la boutique")

	# ── Retour vers le MÊME index, même avec deux bâtisses du même type ──────────────
	var duplicate: Dictionary = (sc._interiors[boutique] as Dictionary).duplicate(true)
	sc._interiors.append(duplicate)
	var second: int = sc._interiors.size() - 1
	sc._open_shop_modal(second, "buy", 0)
	_press(_named(sc, "ShopBack"), "le bouton RETOUR existe")
	check(sc._modal_root != null and int(sc._modal_root.get_meta("interior_index", -1)) == second \
		and String(sc._modal_root.get_meta("interior_id", "")) == "boutique",
		"RETOUR rouvre la seconde boutique par index, pas la première par type")
	_press(_named(sc, "InteriorQuit"), "le bouton QUITTER de l'intérieur existe")
	check(sc._modal_root == null, "QUITTER ferme la fenêtre")

	sc.manager.flush()
	reloaded = pm.load_save(4)
	check(int(reloaded.get("gold", -1)) == int(data["gold"]) \
		and (reloaded.get("inventory", []) as Array).size() == (data["inventory"] as Array).size(),
		"les achats et ventes finaux survivent à un rechargement")
	sc.queue_free()
	await process_frame
	gm.active_save = {}
	print("")
	print("ÉCHECS : ", fails)
	quit(0 if fails == 0 else 1)
