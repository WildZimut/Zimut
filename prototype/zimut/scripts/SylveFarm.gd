extends RefCounted
## Aucun changement de collision. La porte et la parcelle viennent du même plan que les cultures.
const KEY := "sylve_farm_v1"
const REPAIR := 20
const PRICE := 35

static func plot(plan: Dictionary) -> Dictionary:
	for item: Dictionary in plan.get("plots", []):
		if item.get("kind") == "fields" and not item.get("cells", []).is_empty() and item.has("door"):
			return item
	return {}

static func restored(adv: Dictionary) -> bool:
	return adv.get("zone") == "foret_sylve" and bool(adv.get(KEY, false))

static func trade(save: Dictionary, adv: Dictionary, buying: bool, pm: Node) -> String:
	if adv.get("zone") != "foret_sylve" or restored(adv) != buying:
		return ""
	var price := PRICE if buying else REPAIR
	if int(save.get("gold", 0)) < price:
		return ""
	save.gold = int(save.gold) - price
	if buying:
		pm.add_consumable(save, "tonique_vita")
		return "Tonique de vie acheté à la ferme."
	adv[KEY] = true
	return "L’étal est réparé. La fermière vend maintenant des toniques."
