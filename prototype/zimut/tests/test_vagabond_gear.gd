extends SceneTree
## Passer par l'inventaire et les vrais objets du jeu, y compris les armes hors classe.
const PARTS := {
	"casque":"Casque", "armure":"Armure", "bottes":"Botte", "gants":"Gant",
	"cape":"Cape", "bouclier":"Bouclier", "collier":"Collier", "bague":"Bague",
	"boucle_oreille":"Boucle"
}
const ARMS := {
	"bow":"Arc", "staff":"Baton", "sword":"Lame", "greatsword":"Lame",
	"dagger":"Lame", "axe":"Arme", "mace":"Arme", "dual":"Lame"
}
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		if failures < 10: printerr("ÉCHEC ",message)
		failures += 1

func bare(h: Adv3DHeroRig, cls: String) -> void:
	check(h.find_children("Gear_*","Node3D",true,false).is_empty(), cls+" pièce résiduelle")
	check(h.chest.get_node("Chest").visible and h.head.get_node("Hair").visible,cls+" tenue")
	check(not h.held[0] and not h.held[1] and h.weapon_kind.is_empty(),cls+" mains vides")
	check(not h.nocked_arrow and h.strings.is_empty() and not h.ring and not h.mantle, cls+" accessoires")
	for side in range(2):
		check(h.fores[side].get_node("Fore").visible and h.shins[side].get_node("Shin").visible, cls+" membres")

func check_bow(h: Adv3DHeroRig, cls: String) -> void:
	check(h.find_child("Carquois",true,false)!=null and h.strings.size()==2,cls+" arc complet")
	if not h.nocked_arrow:
		check(false,cls+" flèche absente")
		return
	for role in ["attack","volley","ranged"]:
		var prev := Quaternion.IDENTITY
		for i in range(121):
			var t := i/120.0
			h.combat_pose(role,t)
			var q := h.fores[1].global_basis.orthonormalized().get_rotation_quaternion()
			if i>0: check(q.angle_to(prev)<0.25,cls+" rotation du coude "+role+" "+str(i))
			prev = q
			check(h.nocked_arrow.visible==(t>=0.205 and t<0.49),cls+" décoche")
			var nock := h.strings[0].global_position
			check(nock.distance_to(h.strings[1].global_position)<0.001,cls+" corde")
			if t>=0.31 and t<=0.425:
				check(nock.distance_to(h.fores[1].to_global(h.palm(1)))<0.012,cls+" contact de visée")
			for end in range(2):
				var point := HeroMetalwork.NOCK
				if end==1: point.y *= -1
				check(h.strings[end].to_global(Vector3.UP).distance_to(h.held[0].to_global(point))<0.001,cls+" branche")
	h.animate(1.0/60,1.0,0.0)
	check(not h.nocked_arrow.visible,cls+" flèche rangée en marche")

func check_staff(h: Adv3DHeroRig, cls: String) -> void:
	for role in ["idle","walk","run","cast","attack","dodge","hit"]:
		for tick in range(41):
			h.combat_pose(role,tick/40.0)
			var shaft := h.held[1]
			var tip := shaft.to_global(Vector3.DOWN*HeroMetalwork.FERRULE)
			if not h.two_handed and role=="idle":
				check(absf(tip.y-0.004)<0.001,cls+" bâton en appui")
			for side in ([0,1] if h.two_handed else [1]):
				var grip := shaft.to_local(h.fores[side].to_global(h.palm(side)))
				check(Vector2(grip.x,grip.z).length()<0.015,cls+" main sur le bâton "+role)

func run() -> void:
	var pm := root.get_node("ProgressionManager")
	var catalogue: Array = pm.get("_items_catalog")
	check(not catalogue.is_empty(),"catalogue absent")
	var combinations := 0
	var weapons := 0
	for cls: String in HeroGlb.FILES:
		check(EquipmentLook.supports(cls),cls+" classe prise en charge")
		var data: Dictionary = pm.new_game(4,"Vagabond")
		pm.rebuild_team(data,[cls])
		var eq := HeroGearRig.equipment(data,cls)
		check(eq.is_empty(),cls+" départ sans objet")
		var h := HeroGearRig.build(cls,eq,false)
		root.add_child(h)
		bare(h,cls)
		# Débloquer tous les niveaux uniquement dans cette sauvegarde en mémoire.
		var entry: Dictionary = pm.roster_entry(data,cls)
		entry.level = 100
		var motions := {}
		for item: Dictionary in catalogue:
			var slot: String = pm.slot_for_type(item.type)
			var label := cls+" / "+String(item.name)
			check(not slot.is_empty(),label+" sans emplacement")
			if slot.is_empty(): continue
			data.inventory = [item.duplicate(true)]
			var error: String = pm.equip_hero_item(data,cls,0)
			check(error.is_empty(),label+" "+error)
			if not error.is_empty(): continue
			eq = HeroGearRig.equipment(data,cls)
			check(eq.size()==1 and eq.get(slot)==item and data.inventory.is_empty(),label+" équipement")
			HeroGearRig.apply(h,eq)
			var mesh: String = PARTS.get(slot,"")
			if slot=="arme":
				weapons += 1
				mesh = ARMS.get(h.weapon_kind,"")
				var key := h.weapon_kind+str(h.two_handed)
				if h.weapon_kind=="bow" and not motions.has(key):
					check_bow(h,cls)
					motions[key]=true
				if h.has_ferrule and not motions.has(key):
					check_staff(h,cls)
					motions[key]=true
			var node := h.find_child(mesh,true,false) as MeshInstance3D
			check(node!=null and node.is_visible_in_tree(),label+" maillage "+mesh)
			check(pm.unequip_hero_item(data,cls,slot)=="",label+" retrait")
			check(data.inventory==[item] and eq.is_empty(),label+" inventaire restauré")
			HeroGearRig.apply(h,eq)
			bare(h,cls)
			combinations+=1
			if combinations%32==0: await process_frame
		check(motions.size()==3,cls+" arc et bâtons à une et deux mains")
		h.free()
	print(catalogue.size()," objets, ",combinations," essais, dont ",weapons," armes. ÉCHECS : ",failures)
	quit(1 if failures else 0)
