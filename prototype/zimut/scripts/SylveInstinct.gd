extends RefCounted
## Chaque comportement suit l'espèce affichée, même quand un groupe errant
## reçoit une autre silhouette que celle de son type de statistiques.
static func configure(e: Dictionary, appearance: String) -> void:
	if e.has("sylve_role") or e.get("boss", false):
		return
	var species := appearance if Bestiaire.is_proc(appearance) else Nations.enemy_label(appearance,"Forêt")
	var power := maxi(1,int(e.force))
	match species:
		"Araknéa":
			e.fly = false
			e.spells = [
				Combat._mk("Crochets",2,1,"%d dégâts" % power),
				Combat._mk("Fil de chasse",2,4,"%d dégâts + attire de 1 case [ligne] [min 2]" % maxi(1,int(power*0.68))),
				Combat._mk("Toile collante",2,3,"Trace un glyphe (croix; 2 tours) : ennemis %d dégâts + ralentis 1 pm (1 tour) [1/tour]" % maxi(1,int(power*0.45)),"Debuff")]
		"Dryade":
			e.spells = [
				Combat._mk("Épine vive",2,4,"%d dégâts magiques" % power),
				Combat._mk("Ronces",2,1,"%d dégâts + repousse de 1 case" % maxi(1,int(power*0.78))),
				Combat._mk("Sève nourricière",3,4,"Restaure %d PV [1/tour]" % maxi(1,int(power*1.15)),"Soin")]
		"Tréant":
			e.spells = [
				Combat._mk("Branche noueuse",3,1,"%d dégâts + repousse de 1 case" % maxi(1,int(power*1.22))),
				Combat._mk("Frappe des racines",3,3,"%d dégâts en croix [zone croix 1] [annonce]" % power)]
		"Loup forestier":
			e.spells[0] = Combat._mk("Morsure de meute",2,1,"%d dégâts + saignement (%d dégâts/tour; 2 tours)" % [power,maxi(1,int(power*0.25))])
		"Golem de mousse":
			e.shell_defense = int(e.defense)
		"Limon sylvestre":
			# La réserve de vie est partagée avec les deux fragments.
			e.fragment_hp = maxi(1,int(e.max_pv*0.10))
			e.max_pv = maxi(1,e.max_pv-2*e.fragment_hp)
			e.current_pv = e.max_pv
		"Sentinelle d'écorce":
			pass
		_:
			return
	e.sylve_species = species


static func wounded(gm: Node, e: Dictionary) -> void:
	if not gm.is_alive(e):
		return
	var ratio: float = gm.hp_ratio(e)
	var label := ""
	match e.sylve_species:
		"Tréant":
			if ratio <= 0.55 and not e.has("anchored"):
				e.anchored = true
				Combat.add_status(e,"root",1,1)
				Combat.add_status(e,"def_up",2,25)
				label = "Enraciné · +25 % défense"
		"Golem de mousse":
			var cracks := int(ratio <= 0.67)+int(ratio <= 0.33)
			if cracks > int(e.get("cracks",0)):
				e.cracks = cracks
				e.defense = roundi(e.shell_defense*(1.0-cracks*0.20))
				label = "Écorce brisée · −%d %% défense" % (20*cracks)
		"Sentinelle d'écorce":
			if ratio <= 0.45 and not e.has("last_ward"):
				var ally := weakest(gm,e,3)
				if not ally.is_empty():
					e.last_ward = true
					Combat.add_status(ally,"def_up",2,20)
					gm.fx.emit("status",{"target":ally,"text":"Égide de la Sentinelle","color":Color("87eab7")})
	if not label.is_empty():
		gm.fx.emit("status",{"target":e,"text":label,"color":Color("fbce72")})


static func weakest(gm: Node, e: Dictionary, radius: int) -> Dictionary:
	var best := {}
	var ratio := 1.01
	for ally: Dictionary in gm.enemies:
		if ally.uid == e.uid or not gm.is_alive(ally) or ally.get("terrain",false):
			continue
		if Combat.manhattan(gm.pos_of(e),gm.pos_of(ally)) > radius:
			continue
		if gm.hp_ratio(ally) < ratio:
			best = ally
			ratio = gm.hp_ratio(ally)
	return best


## La mort est déjà enregistrée. On réutilise la case libérée si elle est
## disponible. Les fragments n'ajoutent ni ligne de butin ni nouvelle division.
static func divide(gm: Node, source: Dictionary) -> void:
	var center: Vector2i = gm.pos_of(source)
	var spots: Array[Vector2i] = []
	for d: Vector2i in Combat.DIRS:
		if gm.is_free(center+d):
			spots.append(center+d)
	if gm.is_free(center):
		spots.append(center)
	for i in mini(2,spots.size()):
		var cell := spots[i]
		var child: Dictionary = gm._base_entity("Éclat de limon","Enemy","enemy",source.classe,source.level,cell)
		var hp := int(source.fragment_hp)
		var power := maxi(1,roundi(source.force*0.28))
		child.merge({"max_pv":hp,"current_pv":hp,"force":power,"intelligence":power,"defense":0,
			"agility":0,"wisdom":0,"max_pa":2,"current_pa":0,"max_pm":2,"current_pm":0,
			"color":source.color,"init":source.get("init",0.0),"sylve_fragment":true,
			"spells":[Combat._mk("Éclaboussure",2,1,"%d dégâts" % power)]},true)
		gm.enemies.append(child)
		gm.grid[cell.y][cell.x] = child
		gm.turn_order.append(child)
		gm.fx.emit("summon",{"entity":child})
