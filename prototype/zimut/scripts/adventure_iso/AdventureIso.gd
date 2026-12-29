extends "res://scripts/adventure3d/AdventureOpen3D.gd"
## AdventureIso.gd — Mode « Iso (bêta) » : l'Aventure en vue isométrique façon Wakfu, avec les modèles 3D.
##
## Même monde, même sauvegarde et mêmes combats que les autres vues d'Aventure : toute la logique vient
## d'AdventureOpen3D (AdventureManager / AdventureMobs / ProgressionManager, lieux, donjons, portes,
## mini-carte, héros, butin, retour au même endroit après un combat). Ce script ne change que :
##   - le monde : AdvIsoWorld (tuiles isométriques des combats + décor illustré de la Sylve, forêt autour) ;
##   - la caméra et le joueur : AdvIsoExplorer (orthographique fixe, modèle 3D du héros de tête) ;
##   - les commandes : toucher le sol pour s'y rendre (le stick reste disponible en bas à gauche),
##     pincer / molette pour zoomer, plus de rotation de caméra ;
##   - les monstres et les Gardiens utilisent les apparences de leur nation ;
##   - le combat : façon Wakfu, joué SUR la carte à l'endroit de la rencontre (IsoCombat), après que la
##     grille de combat s'est allumée au sol.
## La vue est mémorisée dans la sauvegarde (adventure_view = "iso") : on revient ici après chaque combat.
##
## Lancement : « Mes Parties » → bouton de mode « Iso (bêta) ».

const VIEW := "iso"
const CombatSprite := preload("res://scripts/adventure_iso/CombatSprite.gd")
const NPC_TALK_DIST := 2.6
const ARENA_RADIUS := 4               # demi-côté (en cases) de la grille allumée à l'entrée en combat
const ARENA_TIME := 0.75

var _npc: AdvIsoActor = null          # premier PNJ de la carte (Aldric dans la Sylve)
var _npc_defs: Array = []             # Quests.npcs_of de la carte
var _dialog_npc_index: int = 0        # PNJ de la fenêtre de dialogue ouverte (choix, acceptation)
var _npcs: Array = []                 # [{index, node, talked}]
var _quest_box: VBoxContainer = null
var _used_sprites: Dictionary = {}    # rangs des PNJ dessinés déjà portés sur la carte
var _villagers: Array = []            # figurants : [{node, home, target, wait, sheep, cool, line, village, metier, pname, beh, phase, acc, work, rest}]
var _villager_target: int = -1        # figurant visé d'un toucher : on lui parle en arrivant à côté (P7.5)
var _villager_rng := RandomNumberGenerator.new()   # tirages de comportement (déterministes par carte)
## Passe 02 (06) : nuit des villages — halos de fenêtres allumés et plan de village en cache.
var _night_windows: Array = []
var _windows_lit := false
var _window_delay := 0.0
var _village_settlement: Dictionary = {}
var _interiors: Array = []           # P7.2 : bâtisses visitables [{interior, kind, cell, door, village}]
var _sign_delay := 0.0
var _interior_target: int = -1       # bâtisse visée d'un toucher : l'intérieur s'ouvre à l'arrivée (P7.2)
var _act_interior: int = -1          # Passe 03 (03) : bâtisse à portée du bouton « Entrer »
## Hauteur d'un PNJ dessiné (m, avant l'échelle des personnages) et figurants.
const NPC_SPRITE_H := 1.75
const VILLAGERS_PER_VILLAGE := 4
const VILLAGER_SPEED := 0.9
const VILLAGER_ROAM := 3.2
const VILLAGER_TALK_DIST := 2.4
const VILLAGER_LINES := [
	"Bienvenue à {village} !", "Belle journée, n'est-ce pas ?", "Les monstres rôdent près des routes ces temps-ci.",
	"Vous avez vu le portail ? On dit qu'il mène à une autre Nation.", "Le pont a encore tenu cet hiver.",
	"Mon pain sort du four, revenez tout à l'heure !", "Ne vous approchez pas trop de l'eau, ça glisse.",
	"Un aventurier ! Ça faisait longtemps.", "Parlez donc à l'ancien du village, il a du travail pour vous.",
	"On raconte qu'un trésor est caché sur cette carte.", "Attention aux meutes, la nuit tombe vite.",
	"Ici, tout le monde se connaît.",
]
var _npc_target: int = -1
## Rayon (m) bloqué autour d'un arbre / rocher (case de 3 m) : assez pour ne pas traverser le feuillage,
## assez petit pour se faufiler en diagonale entre deux troncs.
const VEG_RADIUS := 1.2             # PNJ visé d'un toucher : on lui parle dès qu'on arrive à portée
## true : aucun PNJ ne parle avant qu'on s'en soit éloigné (tests, retour de combat à côté d'un PNJ).
var _npc_talked: bool = false:
	set(v):
		_npc_talked = v
		for e: Dictionary in _npcs:
			e["talked"] = v
var _tap_marker: MeshInstance3D = null
var _tap_tween: Tween = null
var _press_pos: Vector2 = Vector2.ZERO
var _press_index: int = -1
var _pinch: Dictionary = {}           # index -> position, pour le zoom à deux doigts
var _pinch_dist: float = 0.0
var _mouse_drag: bool = false
var _arena_center: Vector3 = Vector3.INF
const DUNGEON_W := 4.6                 # largeur (m) d'une entrée de donjon dessinée
var _entering_combat: bool = false


func _ready() -> void:
	var save: Dictionary = GameManager.active_save
	if save.is_empty() or GameManager.active_slot < 0:
		get_tree().change_scene_to_file("res://scenes/SaveSlots.tscn")
		return
	_rng.randomize()
	AdvIsoWorld.set_arena_strength(0.0)      # retour de combat : plus de contraste de plateau
	save["adventure_view"] = VIEW     # avant le chargement : les planches 2D ne sont actives que dans la carte 2D
	manager = Node.new()
	manager.set_script(load("res://scripts/AdventureManager.gd"))
	add_child(manager)
	manager.load_state(save, GameManager.active_slot)
	manager.save["adventure_view"] = VIEW
	manager.persist()
	zone_id = manager.zone_id()
	terrain = AdventureTerrain.zone_terrain(zone_id)
	_build_environment()
	world_root = AdvIsoWorld.build(zone_id)
	add_child(world_root)
	# V498 : même ambiance de biome que la vue 3D (feuilles, lucioles, brume, neige...) sur le diorama.
	add_child(Adv3DAmbient.build(terrain["size"], absi(zone_id.hash()), String(terrain["biome"])))
	_build_explorer()
	_build_hud()
	_spawn_static_markers()
	_spawn_npc()
	manager.ensure_mobs()
	_fit_mobs_to_board()
	_sync_mobs(true)
	var p0 := Vector2(explorer.position.x, explorer.position.z)
	for id: int in _mob_nodes.keys():
		var n0: Node3D = _mob_nodes[id]
		if Vector2(n0.position.x, n0.position.z).distance_to(p0) <= MOB_TOUCH_DIST:
			_declined_mobs[id] = true
	for key: String in ProgressionManager.pois_of(zone_id).keys():
		var poi: Dictionary = ProgressionManager.pois_of(zone_id)[key]
		if not Dungeons.is_dungeon(poi):
			continue
		var ctr: Vector3 = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
		if Vector2(ctr.x, ctr.z).distance_to(p0) <= POI_TOUCH_DIST:
			_declined_pois[key] = true
	PlayTimer.playtime_updated.connect(_on_playtime_updated)
	_show_toast("%s — niveau %d" % [manager.zone_name(), ProgressionManager.adventure_zone_level(zone_id)])
	_show_pending_rewards.call_deferred()
	_check_main_quest_invitation.call_deferred()


# ═══════════════════════════════════════════════════════════════════════
#  Lumière : le sol et le décor sont peints (sans éclairage) ; la lumière sert aux marqueurs 3D
# ═══════════════════════════════════════════════════════════════════════

func _build_environment() -> void:
	set_meta("da_biome", String((ProgressionManager.ADVENTURE_ZONES.get(zone_id, {}) as Dictionary).get("biome", "")))
	Music.play_adventure(String(get_meta("da_biome")))
	Sfx.ground = String(get_meta("da_biome"))
	AdvIsoWorld.make_environment(self, AdvIsoWorld.background_for(zone_id))


func _build_explorer() -> void:
	var ex := AdvIsoExplorer.new()
	ex.terrain = terrain
	ex.zone_id = zone_id
	ex.hero_class = String(manager.hero_class())
	ex.name = "Explorer"
	explorer = ex
	add_child(explorer)
	explorer.place_at(_start_position())
	explorer.cell_changed.connect(_on_cell_changed)
	_companion = Adv3DCompanion.create(terrain, explorer)
	if _companion != null:
		add_child(_companion)
		_companion.place_near_target()
	_tap_marker = _make_tap_marker()
	add_child(_tap_marker)


# ═══════════════════════════════════════════════════════════════════════
#  HUD : celui du monde ouvert, sans stick de caméra
# ═══════════════════════════════════════════════════════════════════════

func _build_hud() -> void:
	super._build_hud()
	if _cam_stick != null:
		_cam_stick.queue_free()
		_cam_stick = null
	if _stick != null:
		# Stick plus discret, coin bas-gauche : le reste de l'écran sert au déplacement au toucher.
		_stick.anchor_top = 0.55
		_stick.anchor_right = 0.26
	var tag: Label = U.lbl("Vue iso · bêta — touchez le sol pour vous déplacer", 17, Color(0.95, 0.88, 0.62))
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tag.add_theme_constant_override("outline_size", 6)
	tag.position = Vector2(26, 116)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_label.get_parent().add_child(tag)
	if zone_id == "foret_sylve":
		var perf := _zone_label.get_parent().get_node_or_null("PerfCounter") as PerfCounter
		if perf != null:
			perf.track_minute = true
			tag.hide()
		tag.name = "MoveHint"
		tag.text = "Touchez le sol pour vous déplacer"
		# Laisser le temps de lire la consigne. Après le premier pas,
		# libérer la vue sans masquer les objectifs ni les commandes.
		explorer.cell_changed.connect(func(_cell: Vector2i) -> void:
			var fade := tag.create_tween()
			fade.tween_interval(1.6)
			fade.tween_property(tag, "modulate:a", 0.0, 0.45)
			fade.tween_callback(tag.queue_free), CONNECT_ONE_SHOT)
	# Zone qui a aussi une île peinte à la main (Terres de Cendre) : on choisit son rendu.
	if BoardArt.PAINTED_BOARDS.has(zone_id):
		var pb := Button.new()
		pb.text = "🗺  Carte dessinée" if BoardArt.painted_iso(zone_id) else "🎨  Île peinte"
		pb.tooltip_text = "Basculer entre l'île peinte à la main et la carte dessinée façon Wakfu"
		pb.add_theme_font_size_override("font_size", 16)
		pb.position = Vector2(26, 148)
		pb.pressed.connect(_toggle_painted)
		pb.name = "PaintedToggle"
		_zone_label.get_parent().add_child(pb)


## Île peinte ↔ carte dessinée (même zone, même sauvegarde) ; le héros repart du départ de la zone.
func _toggle_painted() -> void:
	var save: Dictionary = GameManager.active_save
	save["iso_peint"] = not bool(save.get("iso_peint", false))
	manager.state.erase("pos3d")
	manager.state.erase("pos3d_zone")
	manager.state["hero_pos"] = (ProgressionManager.ADVENTURE_ZONES[zone_id]["start"] as Array).duplicate()
	explorer = null
	manager.persist()
	BoardArt._stem_cache.clear()
	get_tree().reload_current_scene()


## Toucher (ou clic gauche) sur le sol : s'y rendre. Deux doigts : zoom. Molette : zoom.
func _on_look_input(event: InputEvent) -> void:
	if _modal_root != null or _overlay != null or _entering_combat:
		return
	var iso := explorer as AdvIsoExplorer
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_pinch[t.index] = t.position
			if _pinch.size() == 1:
				_press_index = t.index
				_press_pos = t.position
			else:
				_press_index = -1
				_pinch_dist = _pinch_span()
		else:
			_pinch.erase(t.index)
			if t.index == _press_index and not t.canceled and t.position.distance_to(_press_pos) < 28.0:
				_tap_at(t.position)
			if t.index == _press_index:
				_press_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		var prev: Vector2 = _pinch.get(d.index, d.position - d.relative)
		if _pinch.has(d.index):
			_pinch[d.index] = d.position
		if _pinch.size() == 1 and d.index == _press_index and d.position.distance_to(_press_pos) >= 28.0:
			_pan_screen(prev, d.position)          # un doigt qui glisse : on déplace la vue
		if _pinch.size() >= 2:
			var span: float = _pinch_span()
			if _pinch_dist > 1.0 and span > 1.0:
				iso.zoom_camera(_pinch_dist / span)
			_pinch_dist = span
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			iso.zoom_camera(0.9)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			iso.zoom_camera(1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_pos = mb.position
				_mouse_drag = true
			else:
				_mouse_drag = false
				if mb.position.distance_to(_press_pos) < 28.0:
					_tap_at(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _mouse_drag and mm.position.distance_to(_press_pos) >= 28.0:
			_pan_screen(mm.position - mm.relative, mm.position)


## Glisser sur la carte : la vue suit le doigt (le point du sol sous le doigt reste sous le doigt).
func _pan_screen(from: Vector2, to: Vector2) -> void:
	var iso := explorer as AdvIsoExplorer
	var a: Variant = iso.ground_point(from)
	var b: Variant = iso.ground_point(to)
	if a == null or b == null:
		return
	iso.pan_camera((a as Vector3) - (b as Vector3))


func _pinch_span() -> float:
	var pts: Array = _pinch.values()
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)


## Destination touchée : le PNJ, un groupe de monstres ou un point du sol.
func _tap_at(screen_pos: Vector2) -> void:
	var iso := explorer as AdvIsoExplorer
	var hit: Variant = iso.ground_point(screen_pos)
	if hit == null:
		return
	var p: Vector3 = hit
	# Toucher un personnage : on vise la case voisine la plus proche du joueur.
	var target: Vector3 = p
	_npc_target = -1
	_villager_target = -1
	_interior_target = -1
	for id: int in _mob_nodes.keys():
		var n: Node3D = _mob_nodes[id]
		if is_instance_valid(n) and Vector2(n.position.x, n.position.z).distance_to(Vector2(p.x, p.z)) < 1.6:
			target = n.position
			_declined_mobs.erase(id)
	for e: Dictionary in _npcs:
		var nn: Node3D = e["node"]
		if Vector2(nn.position.x, nn.position.z).distance_to(Vector2(p.x, p.z)) < 1.6:
			target = nn.position + (explorer.position - nn.position).normalized() * 1.4
			e["talked"] = false
			_npc_target = int(e["index"])
	# P7.5 : toucher un habitant du village (ou le mouton) amène à sa petite discussion.
	for i: int in range(_villagers.size()):
		var vn: Node3D = _villagers[i]["node"]
		if Vector2(vn.position.x, vn.position.z).distance_to(Vector2(p.x, p.z)) < 1.6:
			target = vn.position + (explorer.position - vn.position).normalized() * 1.2
			_villager_target = i
	# Passe 03 (03) : toucher la bâtisse elle-même (façade, toit, panneau, seuil) amène à son seuil
	# — priorité aux personnages, déjà traités au-dessus.
	if _interior_target < 0 and _npc_target < 0 and _villager_target < 0:
		var hit_i: int = _interior_hit(screen_pos)
		if hit_i >= 0:
			target = _interiors[hit_i]["door"] as Vector3
			_interior_target = hit_i
	if iso.go_to(target):
		_show_tap_marker(iso.destination(), true)
	else:
		_show_tap_marker(p, false)


func go_to_world(p: Vector3) -> bool:
	return (explorer as AdvIsoExplorer).go_to(p)


func _make_tap_marker() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.6, 1.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _ring_texture()
	mat.albedo_color = Color(1.0, 0.95, 0.75, 0.0)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.material = mat
	mi.mesh = pm
	mi.rotation.y = AdvIsoWorld.CAM_YAW
	mi.visible = false
	return mi


func _show_tap_marker(p: Vector3, ok: bool) -> void:
	if _tap_marker == null:
		return
	var mat := (_tap_marker.mesh as PlaneMesh).material as StandardMaterial3D
	_tap_marker.position = Vector3(p.x, 0.04, p.z)
	_tap_marker.visible = true
	_tap_marker.scale = Vector3.ONE * 1.3
	var col: Color = Color(1.0, 0.95, 0.72, 0.95) if ok else Color(1.0, 0.45, 0.35, 0.95)
	mat.albedo_color = col
	if _tap_tween != null and _tap_tween.is_valid():
		_tap_tween.kill()
	_tap_tween = create_tween().set_parallel(true)
	_tap_tween.tween_property(_tap_marker, "scale", Vector3.ONE * 0.8, 0.35)
	_tap_tween.tween_property(mat, "albedo_color:a", 0.0, 0.9).set_delay(0.3)


static func _ring_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.62, Color(1, 1, 1, 0))
	g.add_point(0.74, Color(1, 1, 1, 1))
	g.add_point(0.86, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	return gt


# ═══════════════════════════════════════════════════════════════════════
#  Île peinte : lieux discrets (le bâtiment est déjà dans l'illustration), monstres recalés
# ═══════════════════════════════════════════════════════════════════════

const POI_COLORS := {"combat": Color(1.0, 0.55, 0.45), "dungeon": Color(1.0, 0.42, 0.85), "chest": Color(1.0, 0.85, 0.40),
	"camp": Color(1.0, 0.70, 0.35), "reveal": Color(0.55, 0.85, 1.0), "puzzle": Color(0.75, 0.65, 1.0), "exit": Color(0.55, 1.0, 0.60)}


func _iso_view() -> bool:
	return true


func _spawn_static_markers() -> void:
	super._spawn_static_markers()
	if BoardArt.is_painted(zone_id):
		terrain["solids"] = []          # les bâtiments peints bloquent déjà par le masque de marche
		terrain["solid_cells"] = false
	else:
		terrain["solid_cells"] = true   # arbres, rochers : gros cercle ; bâtiments : la case entière bloque
		terrain["veg_radius"] = VEG_RADIUS
		var full: Dictionary = {}
		var hc: Dictionary = AdvIsoWorld.hamlet_cells(terrain)
		for hcell: Vector2i in hc.keys():
			if String(hc[hcell]) != "bush":
				full[hcell] = true
		terrain["solid_full"] = full
		terrain.erase("_astar_d")      # graphe diagonal recalculé avec les bâtiments


## Porte vers une autre Nation : le portail dessiné de la Nation de destination (lot Mistral), planté sur la
## case de passage, son anneau en travers du chemin (porte au nord/sud : plan le long de x ; est/ouest : miroir),
## avec le nom de la destination. Repli : l'arche 3D si la Nation n'a pas de portail.
func _make_gate_node(c: Vector2i, g: Dictionary) -> Node3D:
	var pick: Array = AdvIsoWorld.portal_for(String(g.get("biome", "")), manager.zone_biome())
	if pick.is_empty():
		return super._make_gate_node(c, g)
	var node := Node3D.new()
	var card: MeshInstance3D = AdvIsoWorld.make_card(String(pick[0]), float(pick[1]))
	var dir: String = String(g.get("dir", "E"))
	var outward: Vector3 = {"N": Vector3(0, 0, -1), "S": Vector3(0, 0, 1), "W": Vector3(-1, 0, 0), "E": Vector3(1, 0, 0)}.get(dir, Vector3.ZERO)
	if dir == "E" or dir == "W":
		card.scale.x = -1.0           # les portails sont dessinés le plan le long de x (anneau vu de face, en « \ »)
	# le pied de l'image est l'avant du socle : un peu vers la caméra ; l'anneau un peu vers le bord de la carte
	card.position = outward * Adv3DWorld.CELL * 0.25 + Vector3(0.35, 0.0, 0.35)
	node.add_child(card)
	var open: bool = bool(g.get("open", false))
	var lbl := Label3D.new()
	lbl.text = ("➜ " if open else "🔒 ") + String(g.get("name", "?"))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0012
	lbl.font_size = 30
	lbl.outline_size = 10
	lbl.modulate = Color(0.75, 1.0, 0.85) if open else Color(1.0, 0.72, 0.62)
	lbl.outline_modulate = Color(0.02, 0.05, 0.04)
	lbl.position = Vector3(0.0, float(pick[1]) * 1.05, 0.0)
	node.add_child(lbl)
	return node


func _make_poi_node(key: String, poi: Dictionary) -> void:
	# Passe 03 (04 E) : en vue Iso, jamais de marqueur 3D gris (socles, colonnes, cristaux, coffre)
	# au milieu du décor peint — même hors planche : anneau discret au sol, sprite peint par type
	# de lieu (ou l'arche / l'entrée de donjon dessinée) et étiquette.
	if _poi_nodes.has(key) and is_instance_valid(_poi_nodes[key]):
		(_poi_nodes[key] as Node3D).queue_free()
	var kind: String = "dungeon" if Dungeons.is_dungeon(poi) else String(poi.get("kind", ""))
	var done: bool = ProgressionManager.adventure_poi_completed(manager.state, key) and kind != "dungeon"
	var col: Color = POI_COLORS.get(kind, Color(1, 1, 1))
	if done:
		col = col.lerp(Color(0.6, 0.6, 0.6), 0.6)
	var node := Node3D.new()
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.2, 2.2)
	ring.mesh = pm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = _ring_texture()
	rm.albedo_color = Color(col.r, col.g, col.b, 0.85)
	rm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring.material_override = rm
	ring.rotation.y = AdvIsoWorld.CAM_YAW
	ring.position.y = 0.04
	node.add_child(ring)
	var lbl := Label3D.new()
	var sub: String = ""
	if kind == "dungeon":
		sub = "\n" + String(_dungeon_info(poi)["short"])
	elif poi.has("level") and kind != "exit":
		sub = "\nniv. %d" % int(poi["level"])
	if kind == "exit":
		# Passage vers une autre Nation : une vraie arche (voile vert), bien visible dans la peinture.
		var arch: Node3D = Adv3DActors.make_gate("N", "", true)
		arch.rotation.y = AdvIsoWorld.CAM_YAW
		node.add_child(arch)
		var to_name: String = String((ProgressionManager.ADVENTURE_ZONES.get(String(poi.get("to", "")), {}) as Dictionary).get("name", ""))
		if to_name != "":
			sub = "\n➜ " + to_name
	lbl.text = String(poi.get("name", "Lieu")) + sub
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0012
	lbl.font_size = 28
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.outline_modulate = Color(0.05, 0.02, 0.06, 0.95)
	lbl.position = Vector3(0.0, 3.4 if kind == "exit" else 1.6, 0.0)
	node.add_child(lbl)
	# Passe 03 (04 E) : sprite peint du type de lieu (feu de camp, grimoire, enclume…), et
	# l'entrée dessinée du donjon par-dessus (l'étiquette reste).
	var card_spec: Array = AdvIsoWorld.poi_card(String(terrain["biome"]), kind)
	if not card_spec.is_empty():
		var card: MeshInstance3D = AdvIsoWorld.make_card(String(card_spec[0]), float(card_spec[1]))
		if card != null:
			card.position = Vector3(0.0, 0.0, 0.0)
			node.add_child(card)
	node.position = Adv3DWorld.cell_center(AdventureTerrain.parse(key))
	node.visible = _poi_visible(key, poi)      # Passe 02 (09) : brouillard de découverte (lieux inconnus masqués)
	world_root.add_child(node)
	_poi_nodes[key] = node
	if kind == "dungeon":
		_dress_dungeon(key, poi)               # l'entrée dessinée remplace la carte générique


## Les sauvegardes peuvent provenir d'une autre vue ou d'un ancien tracé de rivière.
func _mob_spot_clear(c: Vector2i) -> bool:
	return AdventureTerrain.walkable(zone_id, c) and _villager_free(Adv3DWorld.cell_center(c))


func _fit_mobs_to_board() -> void:
	var adv: Dictionary = manager.state
	var used: Dictionary = {}
	var displaced: Array[Dictionary] = []
	for g: Dictionary in AdventureMobs.groups(adv, zone_id):
		var c: Vector2i = AdventureMobs.pos_of(g)
		if _mob_spot_clear(c) and not used.has(c):
			used[c] = true
		else:
			displaced.append(g)
	if displaced.is_empty():
		return
	var changed := false
	for g: Dictionary in displaced:
		var old: Vector2i = AdventureMobs.pos_of(g)
		var pick := _nearest_mob_spot(old, used)
		if pick != old:
			g["x"] = pick.x
			g["y"] = pick.y
			used[pick] = true
			changed = true
	if changed:
		manager.persist()


func _nearest_mob_spot(old: Vector2i, used: Dictionary) -> Vector2i:
	var sz: Vector2i = terrain["size"]
	var origin := old.clamp(Vector2i.ZERO, sz - Vector2i.ONE)
	for radius: int in range(maxi(sz.x, sz.y)):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := origin + Vector2i(dx, dy)
				if used.has(c) or c.distance_to(explorer.current_cell) < 3.0 or not _mob_spot_clear(c):
					continue
				if AdventureMobs._free(manager.state, zone_id, c, explorer.current_cell):
					return c
	return old


# ═══════════════════════════════════════════════════════════════════════
#  Monstres et PNJ : vrais modèles 3D
# ═══════════════════════════════════════════════════════════════════════

func _sync_mobs(snap: bool) -> void:
	var alive: Dictionary = {}
	for g: Dictionary in manager.mobs():
		var id: int = int(g.get("id", -1))
		alive[id] = true
		if not _mob_nodes.has(id):
			var node: Node3D = _make_mob_group(g)
			node.position = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
			world_root.add_child(node)
			_mob_nodes[id] = node
		elif snap:
			(_mob_nodes[id] as Node3D).position = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
	for id2: int in _mob_nodes.keys():
		if not alive.has(id2):
			if is_instance_valid(_mob_nodes[id2]):
				(_mob_nodes[id2] as Node3D).queue_free()
			_mob_nodes.erase(id2)


func _tween_mob_step(tw: Tween, node: Node3D, to: Vector3) -> void:
	var leader := node.get_child(0) as CombatSprite if node.get_child_count() > 0 else null
	var species := leader.species if leader != null else ""
	match species:
		"araknea":
			tw.tween_property(node, "position", to, MOB_STEP_TIME * 0.51).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"golem_de_lave", "treant":
			tw.tween_property(node, "position", to, MOB_STEP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_:
			super._tween_mob_step(tw, node, to)
	var direction := to - node.position
	for actor in node.get_children():
		if actor is CombatSprite:
			actor.rotation.y = atan2(direction.x, direction.z)
			actor.world_walk(true)
			if actor.species == "araknea":
				actor.move_path(3)
			tw.finished.connect(actor.world_walk.bind(false), CONNECT_ONE_SHOT)
		elif actor is AdvIsoActor:
			actor.set_moving(1.0)
			tw.finished.connect(actor.set_moving.bind(0.0), CONNECT_ONE_SHOT)


func _mob_actor(biome: String, kind: String, boss: bool, height: float) -> Node3D:
	var entity := {"team": "enemy", "classe": kind, "boss": boss, "nation_boss": biome if boss else ""}
	var base := EntityView.combat_sheet_base(entity, biome)
	if base != "":
		var sheet := CombatSprite.new()
		if sheet.setup(height * AdvIsoActor.ISO_ACTOR_SCALE, AdvIsoWorld.CAM_YAW, MOB_STEP_TIME * 0.5, base):
			sheet.rotation.y = AdvIsoWorld.CAM_YAW
			sheet.world_walk(false)
			return sheet
		sheet.free()
	var tex := Nations.enemy_texture(entity, biome)
	var actor := AdvIsoActor.from_sprite(tex, height) if tex != null else AdvIsoActor.monster(biome, height)
	actor.freeze_combat_idle()
	actor.rotation.y = AdvIsoWorld.CAM_YAW
	return actor


## Groupe de monstres : 1 à 3 modèles (selon l'effectif) + étiquette « nom · niv. · effectif ».
func _make_mob_group(g: Dictionary) -> Node3D:
	var n := Node3D.new()
	var count: int = clampi(int(g.get("count", 3)), 1, 6)
	var boss: bool = bool(g.get("boss", false))
	var elite: bool = bool(g.get("elite", false)) or boss
	var shown: int = 1 if count <= 1 else (2 if count <= 3 else 3)
	# Rangées décalées dans le repère de la caméra, à l'intérieur de la case.
	var right := Vector3.RIGHT.rotated(Vector3.UP, AdvIsoWorld.CAM_YAW)
	var front := Vector3.BACK.rotated(Vector3.UP, AdvIsoWorld.CAM_YAW)
	var offsets := [Vector3.ZERO]
	if shown == 2:
		offsets = [-right * 0.92, right * 0.92]
	elif shown == 3:
		offsets = [front * 0.95, -right * 0.99 - front * 0.72, right * 0.99 - front * 0.72]
	var shadows: Array = []
	var biome: String = manager.zone_biome()
	var types: Array = ProgressionManager.biome_enemy_types(biome)
	for i: int in range(shown):
		var guardian := boss and i == 0
		var h := 2.45 if guardian else (1.85 if elite else 1.45)
		var kind := "" if types.is_empty() else String(types[i % types.size()])
		if not boss:
			kind = Nations.roaming_skin(biome, kind, int(g.get("id", -1)), i)
		if shown > 1 and not guardian:
			h = minf(h, 1.24 if shown == 2 else 1.10)
		var a := _mob_actor(biome, kind, guardian, h)
		a.position = offsets[i]
		n.add_child(a)
		shadows.append(Vector3(a.position.x, a.position.z, 0.82 if guardian else 0.5))
	n.add_child(AdvIsoWorld.make_shadows(shadows))
	var lbl := Label3D.new()
	var lab: String = AdventureMobs.label(g, manager.zone_biome())
	var short: String = String(lab) if boss else lab.split("·")[-1].strip_edges()
	lbl.text = "%s · niv. %d%s" % [short, int(g.get("level", 1)), ("  ×%d" % count) if count > 1 else ""]
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0016
	lbl.font_size = 34
	lbl.outline_size = 12
	lbl.modulate = Color(1.0, 0.62, 0.30) if boss else (Color(1.0, 0.82, 0.74) if not elite else Color(1.0, 0.55, 0.45))
	lbl.outline_modulate = Color(0.18, 0.04, 0.03, 0.95)
	lbl.position = Vector3(0.0, 2.95 if boss else (2.5 if elite else 2.1), 0.0)
	n.add_child(lbl)
	return n


## PNJ de la carte (Quests.npcs_of) : Aldric près de l'arrivée dans la Sylve, puis un habitant par village.
## Chacun est un modèle 3D de héros, bloque sa case et porte une marque de quête (Quests.mark_for :
## « ? » à proposer, « ! » remise attendue).
func _spawn_npc() -> void:
	_npc_defs = manager.quest_npcs()
	# Passe 03 (02) : source unique des cases (NpcPlacement) — la carte des nations montre
	# chaque PNJ exactement sur sa case de jeu. Le terrain est celui d'avant les ajouts de
	# la scène (solids des PNJ, bâtisses…), comme côté carte.
	var spots: Dictionary = NpcPlacement.spots(zone_id, terrain, _npc_defs, manager.gates())
	NpcPlacement.register(zone_id, spots)
	var taken: Array[Vector2i] = []
	for i: int in range(_npc_defs.size()):
		var d: Dictionary = _npc_defs[i]
		if not spots.has(String(d["id"])):
			continue
		var spot: Vector2i = spots[String(d["id"])] as Vector2i
		taken.append(spot)
		var node: AdvIsoActor = null
		var sprites: Array = AdvIsoWorld.npc_sprites(manager.zone_biome())
		if bool(d.get("main", false)):
			# Quêtes principales : modèle 3D dédié (assets/npcs3d, généré par tools/gen_npc_quetes.py)
			node = AdvIsoActor.hero(String(d["model"]), 1.9)
		elif String(d["id"]) != Quests.ALDRIC_ID and sprites.size() > AdvIsoWorld.NPC_SHEEP + 1:
			# habitants : PNJ dessinés de la Nation (planche Mistral), jamais le mouton
			var si: int = (absi(hash(zone_id)) + i * 7) % sprites.size()
			if si == AdvIsoWorld.NPC_SHEEP:
				si = (si + 1) % sprites.size()
			_used_sprites[si] = true
			node = AdvIsoActor.from_sprite(load(String(sprites[si])) as Texture2D, NPC_SPRITE_H)
		else:
			node = AdvIsoActor.hero(String(d["model"]), 1.9)
		node.position = Adv3DWorld.cell_center(spot)
		if String(d["id"]) == Quests.ALDRIC_ID:
			node.position += Vector3(0.4, 0.0, -0.4)
		node.rotation.y = AdvIsoWorld.CAM_YAW
		node.name = "Npc_" + String(d["id"])
		world_root.add_child(node)
		node.add_child(AdvIsoWorld.make_shadows([Vector3(0.0, 0.0, 0.55)]))
		var mark := Label3D.new()
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		mark.fixed_size = true
		mark.pixel_size = 0.0016
		# Code couleur des quêtes : rouge = principales (marque plus haute), jaune = secondaires.
		mark.font_size = 64 if bool(d.get("main", false)) else 48
		mark.outline_size = 14 if bool(d.get("main", false)) else 12
		mark.render_priority = 10          # toujours lisible, même devant un bâtiment
		mark.modulate = Color(1.0, 0.40, 0.35) if bool(d.get("main", false)) else Color(1.0, 0.85, 0.30)
		mark.outline_modulate = Color(0.24, 0.04, 0.03) if bool(d.get("main", false)) else Color(0.25, 0.18, 0.02)
		var top: float = node.top_y() + 0.35          # juste au-dessus de la tête réelle du PNJ
		# Passe 03 (04 F) : nom au-dessus de la tête (il était écrit dessus : top - 0.45),
		# marque de quête au-dessus du nom.
		mark.position = Vector3(0.0, top + 0.62, 0.0)
		mark.name = "Mark"
		node.add_child(mark)
		var tag := Label3D.new()
		tag.text = Quests._short(String(d["name"]))
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = true
		tag.pixel_size = 0.0011
		tag.font_size = 34
		tag.outline_size = 10
		tag.modulate = Color(0.95, 0.95, 0.88)
		tag.outline_modulate = Color(0.05, 0.05, 0.08)
		# Passe 03 (04 F) : nom au-dessus de la tête (il était écrit dessus : top - 0.45).
		tag.position = Vector3(0.0, top + 0.05, 0.0)
		tag.name = "Name"
		node.add_child(tag)
		# Le PNJ bloque sa case comme un bâtiment de lieu (x, z, rayon).
		(terrain["solids"] as Array).append(Vector3(node.position.x, node.position.z, 0.6))
		_npcs.append({"index": i, "node": node, "talked": false, "mark_y": top + 0.62})
		if _npc == null:
			_npc = node
	_refresh_npc_marks()
	_spawn_villagers(taken)
	_spawn_village_audio()
	_spawn_interiors()


## P7.6 : ambiance sonore localisée — quelques sources 3D par village (brouhaha du village, bruit de
## l'eau, forge, moutons), synthétisées par AdvIsoVillageSound et validées par la marche fine.
var _village_audio: Array = []        # [{kind, src, player, beat}]
var _sound_rng := RandomNumberGenerator.new()
var _sound_acc := 0.0


func _spawn_village_audio() -> void:
	var sheep_cells: Dictionary = {}
	for v: Dictionary in _villagers:
		if bool(v["sheep"]):
			sheep_cells[int(v["village"])] = Adv3DWorld.world_to_cell((v["node"] as Node3D).position)
	_sound_rng.seed = absi(hash(zone_id + "villagesons"))
	for s: Dictionary in AdvIsoVillageSound.village_sources(terrain, _sound_rng, sheep_cells):
		var src: Vector3 = Adv3DWorld.cell_center(s["cell"])
		if not _villager_free(src):
			continue                 # la scène dispose : la case doit rester praticable
		var kind: String = String(s["kind"])
		var pl := AudioStreamPlayer3D.new()
		pl.stream = AdvIsoVillageSound.make_stream(kind)
		pl.unit_size = AdvIsoVillageSound.FULL
		pl.max_distance = AdvIsoVillageSound.HEAR
		pl.volume_db = float(AdvIsoVillageSound.VOLUME_DB.get(kind, -12.0))
		pl.position = src
		world_root.add_child(pl)
		_village_audio.append({"kind": kind, "src": src, "player": pl, "beat": 0.6})


## P7.6 : suivi léger des sources — on coupe hors d'audition, on entretient boucles et frappes
## (toutes les 0,3 s, 0,6 s en Économie ; quelques sources au total, coût négligeable).
func _update_village_audio(delta: float) -> void:
	if _village_audio.is_empty():
		return
	_sound_acc += delta
	var step: float = 0.6 if GfxQuality.low() else 0.3
	if _sound_acc < step:
		return
	var tick: float = _sound_acc
	_sound_acc = 0.0
	for e: Dictionary in _village_audio:
		var pl: AudioStreamPlayer3D = e["player"]
		var loin: bool = explorer == null \
			or (explorer.position - (e["src"] as Vector3)).length() > AdvIsoVillageSound.HEAR
		# Passe 02 (06) : les grillons ne s'entendent que la nuit (fondu avec la rampe du cycle).
		if String(e["kind"]) == "nuit":
			var nn: float = AdvIsoWorld.nightness()
			if nn <= 0.02:
				if pl.playing:
					pl.stop()
				continue
			pl.volume_db = float(AdvIsoVillageSound.VOLUME_DB.get("nuit", -14.0)) - 18.0 * (1.0 - nn)
		if loin or not Sfx.enabled:
			if pl.playing:
				pl.stop()
			continue
		var kind: String = e["kind"]
		if AdvIsoVillageSound.is_loop(kind):
			if not pl.playing:
				pl.play()
		else:
			e["beat"] = float(e["beat"]) - tick
			if float(e["beat"]) <= 0.0 and not pl.playing:
				pl.play()
				e["beat"] = AdvIsoVillageSound.beat(kind, _sound_rng)


## P7.2 : intérieurs visitables — les bâtisses dont le dessin correspond (forge, herboristerie)
## gagnent une enseigne à leur seuil ; quand le héros arrive devant, la pièce s'ouvre.
const Farm := preload("res://scripts/SylveFarm.gd")
var _farm_plot := {}
var _farm_card: Node3D
var _farm_active := false

func _refresh_farm() -> void:
	if _farm_plot.is_empty():
		return
	if is_instance_valid(_farm_card):
		_farm_card.queue_free()
	var open := Farm.restored(manager.state)
	_farm_card = AdvIsoWorld.make_card("sylve_wk/art_etal_local" if open else "sylve_wk/acc_charrette", 2.45 if open else 1.8)
	if _farm_card != null:
		_farm_card.name = "Etal" if open else "Charrette"
		_farm_card.position = Adv3DWorld.cell_center(_farm_plot.cells[0])
		world_root.add_child(_farm_card)


func _near_farm(pos: Vector2) -> bool:
	if _farm_plot.is_empty():
		return false
	var door := Adv3DWorld.cell_center(_farm_plot.door)
	return pos.distance_squared_to(Vector2(door.x, door.z)) <= 3.4 * 3.4


func _open_farm() -> void:
	if not _near_farm(Vector2(explorer.position.x, explorer.position.z)):
		return
	if explorer.has_method("stop"):
		explorer.call("stop")
	var buying := Farm.restored(manager.state)
	var price := Farm.PRICE if buying else Farm.REPAIR
	var panel := _modal("La ferme des sillons", U.C_GOLD)
	var text := "Les récoltes se vendent bien depuis ton coup de main. Un tonique pour la route ?" if buying else "La tempête a emporté le toit de mon étal. Avec quelques pièces, je pourrai rouvrir le marché."
	var info := U.lbl(text, 22, U.C_TXT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 560
	panel.add_child(info)
	var action := "Acheter un tonique de vie" if buying else "Réparer l’étal"
	var accept := _btn("%s · %d or" % [action, price], Color(0.23, 0.55, 0.37), 21, Vector2(560, 72))
	accept.disabled = int(manager.save.get("gold", 0)) < price
	panel.add_child(accept)
	accept.pressed.connect(func() -> void:
		if _modal_root == null or not _modal_root.is_ancestor_of(accept):
			return
		var outcome := Farm.trade(manager.save, manager.state, buying, ProgressionManager)
		_close_modal()
		if outcome != "":
			if not buying:
				_refresh_farm()
			_persist()
			_refresh_info()
			_show_toast(outcome))
	var leave := _btn("Repartir", U.C_BORDER, 21, Vector2(560, 72))
	leave.pressed.connect(_close_modal)
	panel.add_child(leave)


func _spawn_interiors() -> void:
	if zone_id == "foret_sylve":
		_farm_plot = Farm.plot(AdvIsoWorld.settlement_plan(terrain))
		_refresh_farm()
	for d: Dictionary in AdvIsoInterior.interior_doors(terrain):
		var home: Vector2i = d["village"] as Vector2i
		var cell: Vector2i = d["cell"] as Vector2i
		var door_cell: Variant = d["door"]
		if not _villager_free(Adv3DWorld.cell_center(door_cell)):
			# Passe 03 (03) : seuil refusé — autre case adjacente praticable, sinon la bâtisse
			# n'est ni en jeu ni sur la carte (une seule liste partagée).
			var alt: Variant = AdvIsoInterior._door_near(terrain, cell, home, door_cell)
			if alt == null or not _villager_free(Adv3DWorld.cell_center(alt)):
				continue
			door_cell = alt
		var door: Vector3 = Adv3DWorld.cell_center(door_cell)
		var mark: Node3D = AdvIsoWorld.make_card("acc_enseigne", 1.2)
		if mark != null:
			mark.position = door
			world_root.add_child(mark)
		# Passe 03 (03) : panneau billboard « icône + nom » au-dessus de la bâtisse (lisible devant
		# le décor), réservé aux bâtisses visitables, et halo au sol sur le seuil.
		var iid: String = String(d["interior"])
		var sign := Label3D.new()
		sign.text = "%s %s" % [AdvIsoInterior.icone(iid), AdvIsoInterior.short_name(iid)]
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.fixed_size = true
		sign.pixel_size = 0.0016
		sign.font_size = 56
		sign.outline_size = 14
		sign.render_priority = 10
		sign.modulate = Color(0.99, 0.95, 0.85)
		sign.outline_modulate = Color(0.10, 0.06, 0.03, 0.95)
		sign.position = Adv3DWorld.cell_center(cell) + Vector3(0.0, 3.6, 0.0)
		sign.name = "Panneau"
		world_root.add_child(sign)
		var halo: Node3D = AdvIsoInterior.make_halo(AdvIsoInterior.accent(iid))
		halo.position = door + Vector3(0.0, 0.06, 0.0)
		halo.name = "Halo"
		world_root.add_child(halo)
		_interiors.append({"interior": iid, "kind": d["kind"],
			"cell": Adv3DWorld.cell_center(cell), "map_cell": cell,
			"door": door, "village": Adv3DWorld.cell_center(home), "mark": mark, "sign": sign})
	# Passe 03 (03) : la carte lit exactement cette liste (cohérence jeu/carte) — avec la case
	# du seuil, pour vérifier qu'elle est praticable.
	var registre: Array = []
	for it: Dictionary in _interiors:
		registre.append({"cell": it["map_cell"], "name": AdvIsoInterior.short_name(String(it["interior"])),
			"door": Adv3DWorld.world_to_cell(it["door"] as Vector3)})
	AdvIsoInterior.register_doors(zone_id, registre)


## Garder le nom du commerce visé puis les enseignes les plus proches.
## L'enseigne peinte, le halo, la carte et les collisions restent indépendants.
func _update_signs(delta: float) -> void:
	if zone_id != "foret_sylve" or explorer == null or _interiors.is_empty():
		return
	_sign_delay -= delta
	if _sign_delay > 0.0:
		return
	_sign_delay = 0.20 if GfxQuality.low() else 0.10
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var screen := get_viewport().get_visible_rect()
	var visible_signs := []
	for i in range(_interiors.size()):
		var it: Dictionary = _interiors[i]
		var sign := it.get("sign") as Label3D
		if not is_instance_valid(sign):
			continue
		var distance := explorer.global_position.distance_squared_to(it.door)
		var focus := i == _interior_target or i == _act_interior
		if (not focus and distance > 29.0 * 29.0) or not cam.is_position_in_frustum(sign.global_position):
			sign.visible = false
			continue
		var at := cam.unproject_position(sign.global_position)
		var half := Vector2(clampf(sign.text.length() * 6.3, 54.0, 170.0), 19) * (screen.size.y / 720.0)
		visible_signs.append({"node": sign, "rect": Rect2(at - half, 2.0 * half), "rank": -1.0 if focus else distance})
	visible_signs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	var used: Array[Rect2] = []
	for it: Dictionary in visible_signs:
		var show_label := true
		for rect in used:
			if rect.intersects(it.rect):
				show_label = false
				break
		it.node.visible = show_label
		if show_label:
			used.append(it.rect)


## Passe 02 (07) : les intérieurs ouverts de la carte, identifiables sur la mini-carte (cases).
func minimap_interiors() -> Array:
	var out: Array = []
	for d: Dictionary in _interiors:
		out.append({"cell": d["map_cell"], "name": AdvIsoInterior.short_name(String(d["interior"]))})
	return out


## Passe 03 (03) : le toucher vise le sprite ENTIER de la bâtisse (façade, toit, panneau et seuil),
## testé en espace écran — en iso, toucher le sol au pied du mur vise la case derrière et le
## toucher rateait. Priorité aux PNJ / monstres : appelé seulement si aucun n'est visé.
func _interior_hit(screen_pos: Vector2) -> int:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return -1
	for i: int in range(_interiors.size()):
		var cell: Vector3 = _interiors[i]["cell"] as Vector3
		var door: Vector3 = _interiors[i]["door"] as Vector3
		var lo: Vector2 = Vector2(INF, INF)
		var hi: Vector2 = Vector2(-INF, -INF)
		var ok: bool = true
		for wp: Vector3 in [Vector3(cell.x, 0.1, cell.z), Vector3(cell.x, 3.0, cell.z), Vector3(cell.x, 4.6, cell.z), Vector3(door.x, 0.1, door.z)]:
			if cam.is_position_behind(wp):
				ok = false
				break
			var sp: Vector2 = cam.unproject_position(wp)
			lo = lo.min(sp)
			hi = hi.max(sp)
		if not ok:
			continue
		var rect: Rect2 = Rect2(lo, hi - lo).grow(maxf(28.0, (hi.y - lo.y) * 0.75))
		if rect.size.x >= 48.0 and rect.size.y >= 48.0 and rect.has_point(screen_pos):
			return i
	return -1


## P7.2 : une bâtisse a été touchée — dès que le héros atteint son seuil, on ouvre la pièce
## (abandon silencieux s'il vaille ailleurs entre-temps, comme un dialogue P7.5).
func _interior_when_close() -> void:
	if _interior_target < 0 or explorer == null or _modal_root != null or _left:
		return
	if _interior_target >= _interiors.size():
		_interior_target = -1
		return
	var d: float = Vector2(((_interiors[_interior_target]["door"] as Vector3).x) - explorer.position.x,
		((_interiors[_interior_target]["door"] as Vector3).z) - explorer.position.z).length()
	if d > AdvIsoInterior.DOOR_REACH + 1.5:
		# En route vers le seuil : on n'abandonne que si le héros ne marche plus
		# (cible changée, chemin introuvable) — pas parce qu'il est encore loin.
		var ex := explorer as AdvIsoExplorer
		if ex != null and ex.has_path():
			return
		_interior_target = -1
		return
	if d > AdvIsoInterior.DOOR_REACH:
		return
	var idx: int = _interior_target
	_interior_target = -1
	_open_interior(idx)


## Ouvre une fenêtre compacte : les actions restent fixes tandis que le contenu défile.
func _compact_shop_modal(box: VBoxContainer, accent: Color) -> void:
	var panel: PanelContainer = box.get_parent() as PanelContainer
	if panel == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(680.0, maxf(320.0, vp.x - 24.0)), 0)
	panel.add_theme_stylebox_override("panel", U.box(Color(0.07, 0.09, 0.15, 0.98), accent, 16, 3, 12))
	box.add_theme_constant_override("separation", 8)


func _interior_id_at(i: int) -> String:
	if i < 0 or i >= _interiors.size():
		return ""
	return String((_interiors[i] as Dictionary).get("interior", ""))


## P7.2 : ouverture d'un intérieur : image réduite, points d'intérêt espacés et accès aux
## achats/ventes. Le contenu défile au doigt ; les actions et QUITTER restent toujours visibles.
func _open_interior(i: int) -> void:
	var iid: String = _interior_id_at(i)
	if iid == "":
		return
	if explorer != null:
		(explorer as AdvIsoExplorer).stop()
	var tex: Texture2D = null
	var path: String = AdvIsoInterior.image_path(iid)
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		return                       # repli : l'image n'est pas dans le build, on ne bloque pas le héros
	var accent: Color = AdvIsoInterior.accent(iid)
	var box: VBoxContainer = _modal(AdvIsoInterior.title(iid), accent)
	_compact_shop_modal(box, accent)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var scroll := ScrollContainer.new()
	scroll.name = "InteriorScroll"
	TouchScroll.install(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(minf(560.0, maxf(280.0, vp.x - 56.0)), 140)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var room := VBoxContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("separation", 8)
	scroll.add_child(room)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(minf(480.0, maxf(280.0, vp.x - 80.0)), 220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.clip_contents = true
	room.add_child(pic)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(rect)
	var line: Label = U.lbl("Regardez autour de vous…", 18, U.C_TXT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(0, 44)
	var points: Array = AdvIsoInterior.hotspots(iid)
	for hi: int in range(points.size()):
		var h: Dictionary = points[hi]
		var b: Button = _btn(String(h["label"]), accent, 16, Vector2(144, 48))
		b.name = "InteriorHotspot_%d" % hi
		b.anchor_left = float(h["pos"].x)
		b.anchor_right = float(h["pos"].x)
		b.anchor_top = float(h["pos"].y)
		b.anchor_bottom = float(h["pos"].y)
		b.grow_horizontal = Control.GROW_DIRECTION_BOTH
		b.grow_vertical = Control.GROW_DIRECTION_BOTH
		var action: String = String(h.get("action", ""))
		b.set_meta("hotspot", String(h.get("label", "")))
		b.set_meta("action", action)
		if action == "shop":
			b.pressed.connect(_open_shop_modal.bind(i, "buy", 0))
		else:
			var line_txt: String = String(h["line"])
			b.pressed.connect(func() -> void:
				line.text = line_txt)
		pic.add_child(b)
	room.add_child(line)
	var actions := HBoxContainer.new()
	actions.name = "InteriorActions"
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	if iid in ["forge", "boutique", "herboristerie", "boulangerie"]:
		var shop: Button = _btn("🛒 ACHETER / VENDRE", accent, 18, Vector2(260, 56))
		shop.name = "InteriorShop"
		shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shop.pressed.connect(_open_shop_modal.bind(i, "buy", 0))
		actions.add_child(shop)
	var quit: Button = _btn("QUITTER", U.C_BORDER, 20, Vector2(160, 56))
	quit.name = "InteriorQuit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(_close_modal)
	actions.add_child(quit)
	if _modal_root != null:
		_modal_root.set_meta("interior_index", i)
		_modal_root.set_meta("interior_id", iid)


## Boutique à deux onglets. `i` est l'index exact de la bâtisse (pas son type), ce qui
## permet à RETOUR de rouvrir la même pièce même lorsque deux bâtisses se ressemblent.
func _open_shop_modal(i: int, tab: String = "buy", restore_scroll: int = 0) -> void:
	var iid: String = _interior_id_at(i)
	if iid == "" or manager == null:
		return
	if tab not in ["buy", "sell"]:
		tab = "buy"
	var save: Dictionary = manager.save
	var accent: Color = AdvIsoInterior.accent(iid)
	var box: VBoxContainer = _modal("🛒 " + AdvIsoInterior.title(iid), accent)
	_compact_shop_modal(box, accent)
	if _modal_root != null:
		_modal_root.set_meta("interior_index", i)
		_modal_root.set_meta("interior_id", iid)
		_modal_root.set_meta("shop_tab", tab)
	var gold := U.lbl("💰 Or : %d" % int(save.get("gold", 0)), 20, U.C_GOLD, true)
	gold.name = "ShopGold"
	box.add_child(gold)
	var tabs := HBoxContainer.new()
	tabs.name = "ShopTabs"
	tabs.add_theme_constant_override("separation", 8)
	box.add_child(tabs)
	var buy_tab: Button = _btn("ACHETER", accent, 19, Vector2(180, 52))
	buy_tab.name = "ShopTabBuy"
	buy_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_tab.disabled = tab == "buy"
	buy_tab.pressed.connect(_on_shop_tab.bind(i, "buy"))
	tabs.add_child(buy_tab)
	var sell_tab: Button = _btn("VENDRE", accent, 19, Vector2(180, 52))
	sell_tab.name = "ShopTabSell"
	sell_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_tab.disabled = tab == "sell"
	sell_tab.pressed.connect(_on_shop_tab.bind(i, "sell"))
	tabs.add_child(sell_tab)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var scroll := ScrollContainer.new()
	scroll.name = "ShopScroll"
	TouchScroll.install(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(minf(600.0, maxf(280.0, vp.x - 56.0)), clampf(vp.y * 0.26, 80.0, 280.0))
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "ShopList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	# Le refus défile avec le contenu : sa longueur ne repousse jamais RETOUR/QUITTER hors écran.
	var feedback := U.lbl("", 16, U.C_BAD)
	feedback.name = "ShopFeedback"
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.visible = false
	list.add_child(feedback)
	if tab == "buy":
		var stock: Array = ProgressionManager.shop_stock(save, zone_id, iid)
		if stock.is_empty():
			list.add_child(U.lbl("Plus rien en stock ici.", 18, U.C_TXT))
		for n: int in range(stock.size()):
			var article: Dictionary = stock[n]
			var price: int = int(article.get("price", 0))
			var text: String = ""
			if String(article.get("kind", "")) == "consumable":
				var cid: String = String(article.get("consumable_id", ""))
				text = "%s %s : %d or (possédés : %d)" % [String(article.get("icon", "")), String(article.get("label", cid)), price, ProgressionManager.consumable_qty(save, cid)]
			else:
				var it: Dictionary = article.get("item", {}) as Dictionary
				text = "%s · niv %d · %s : %d or" % [ItemRules.display_name(it), int(it.get("level", 1)), ItemRules.rarity_label(it), price]
			var b: Button = _btn(text, accent, 17, Vector2(minf(600.0, maxf(280.0, vp.x - 80.0)), 56))
			b.name = "ShopBuy_%d" % n
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.set_meta("article_id", String(article.get("id", "")))
			b.pressed.connect(_on_shop_buy.bind(i, String(article.get("id", ""))))
			list.add_child(b)
	else:
		# L'inventaire commun est le sac LIBRE : les objets portés par les héros n'y figurent pas.
		var inv: Array = save.get("inventory", []) as Array
		if inv.is_empty():
			list.add_child(U.lbl("Votre sac est vide.", 18, U.C_TXT))
		for j: int in range(inv.size()):
			var it: Dictionary = inv[j]
			var price: int = ProgressionManager.sell_price(it)
			var b: Button = _btn("%s · niv %d · %s : %d or" % [ItemRules.display_name(it), int(it.get("level", 1)), ItemRules.rarity_label(it), price], accent, 17, Vector2(minf(600.0, maxf(280.0, vp.x - 80.0)), 56))
			b.name = "ShopSell_%d" % j
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.set_meta("inventory_index", j)
			b.pressed.connect(_on_shop_sell.bind(i, j))
			list.add_child(b)
	var actions := HBoxContainer.new()
	actions.name = "ShopActions"
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var back: Button = _btn("RETOUR", U.C_BORDER, 20, Vector2(180, 56))
	back.name = "ShopBack"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_on_shop_back.bind(i))
	actions.add_child(back)
	var quit: Button = _btn("QUITTER", U.C_BORDER, 20, Vector2(160, 56))
	quit.name = "ShopQuit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(_close_modal)
	actions.add_child(quit)
	if restore_scroll > 0:
		scroll.set_deferred("scroll_vertical", restore_scroll)


func _shop_scroll() -> ScrollContainer:
	if _modal_root == null or not is_instance_valid(_modal_root):
		return null
	return _modal_root.find_child("ShopScroll", true, false) as ScrollContainer


func _shop_scroll_position() -> int:
	var scroll: ScrollContainer = _shop_scroll()
	return scroll.scroll_vertical if scroll != null else 0


func _reopen_shop(i: int, tab: String, restore_scroll: int = 0) -> void:
	_close_modal()
	_open_shop_modal(i, tab, restore_scroll)


func _on_shop_tab(i: int, tab: String) -> void:
	var current: String = "buy"
	if _modal_root != null:
		current = String(_modal_root.get_meta("shop_tab", "buy"))
	var keep: int = _shop_scroll_position() if current == tab else 0
	_reopen_shop(i, tab, keep)


func _on_shop_back(i: int) -> void:
	_close_modal()
	_open_interior(i)


func _set_shop_feedback(text: String) -> void:
	if _modal_root == null:
		return
	var label: Label = _modal_root.find_child("ShopFeedback", true, false) as Label
	if label != null:
		label.text = text
		label.visible = text != ""
		if text != "":
			var scroll: ScrollContainer = _shop_scroll()
			if scroll != null:
				scroll.set_deferred("scroll_vertical", 0)


func _on_shop_buy(i: int, article_id: String) -> void:
	var iid: String = _interior_id_at(i)
	if iid == "":
		return
	var keep: int = _shop_scroll_position()
	var r: Dictionary = ProgressionManager.buy_item(manager.save, zone_id, iid, {"id": article_id})
	if bool(r.get("ok", false)):
		manager.persist_soon()
		_reopen_shop(i, "buy", keep)
	else:
		_set_shop_feedback(String(r.get("reason", "Achat impossible.")))


func _on_shop_sell(i: int, inv_index: int) -> void:
	var inv: Array = manager.save.get("inventory", []) as Array
	if inv_index < 0 or inv_index >= inv.size():
		_set_shop_feedback("Objet introuvable.")
		return
	var it: Dictionary = inv[inv_index]
	var keep: int = _shop_scroll_position()
	if String(it.get("rarity", "commun")) in ["rare", "epique", "legendaire"]:
		_open_sell_confirmation(i, inv_index, keep)
	else:
		_sell_shop_item(i, inv_index, keep)


func _open_sell_confirmation(i: int, inv_index: int, restore_scroll: int) -> void:
	var inv: Array = manager.save.get("inventory", []) as Array
	if inv_index < 0 or inv_index >= inv.size():
		_reopen_shop(i, "sell", restore_scroll)
		return
	var it: Dictionary = inv[inv_index]
	var price: int = ProgressionManager.sell_price(it)
	var iid: String = _interior_id_at(i)
	var accent: Color = AdvIsoInterior.accent(iid)
	var box: VBoxContainer = _modal("Confirmer la vente", U.C_GOLD)
	_compact_shop_modal(box, accent)
	var gold := U.lbl("💰 Or : %d" % int(manager.save.get("gold", 0)), 20, U.C_GOLD, true)
	gold.name = "ShopGold"
	box.add_child(gold)
	if _modal_root != null:
		_modal_root.set_meta("interior_index", i)
		_modal_root.set_meta("interior_id", iid)
		_modal_root.set_meta("shop_tab", "sell")
	var text := U.lbl("Vendre %s (%s) pour %d or ?" % [ItemRules.display_name(it), ItemRules.rarity_label(it), price], 20, U.C_TXT)
	text.name = "SellConfirmText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var confirm: Button = _btn("VENDRE", U.C_GOLD, 20, Vector2(200, 56))
	confirm.name = "ShopConfirmSell"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.pressed.connect(_sell_shop_item.bind(i, inv_index, restore_scroll))
	actions.add_child(confirm)
	var cancel: Button = _btn("ANNULER", U.C_BORDER, 20, Vector2(200, 56))
	cancel.name = "ShopConfirmCancel"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_reopen_shop.bind(i, "sell", restore_scroll))
	actions.add_child(cancel)


func _sell_shop_item(i: int, inv_index: int, restore_scroll: int) -> void:
	var r: Dictionary = ProgressionManager.sell_item(manager.save, inv_index)
	if bool(r.get("ok", false)):
		manager.persist_soon()
	_reopen_shop(i, "sell", restore_scroll)
	if not bool(r.get("ok", false)):
		_set_shop_feedback(String(r.get("reason", "Vente impossible.")))


## Figurants : quelques habitants dessinés par village (et un mouton de temps en temps). Ils flânent autour de
## leur place, ne bloquent pas le passage et lancent une phrase quand le héros passe près d'eux.
func _spawn_villagers(taken: Array[Vector2i]) -> void:
	var sprites: Array = AdvIsoWorld.npc_sprites(manager.zone_biome())
	if sprites.size() < 8:
		return
	var villages: Array = terrain.get("villages", [])
	var h: int = absi(hash(zone_id + "figurants"))
	var settlement: Dictionary = AdvIsoWorld.settlement_plan(terrain)
	if zone_id == "foret_sylve":
		for vi in villages.size():
			var sign := Label3D.new()
			sign.text = "Village de la Sylve" if vi == 0 else "Hameau sylvestre %d" % (vi + 1)
			sign.position = Adv3DWorld.cell_center(villages[vi]) + Vector3.UP * 3.8
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.font_size = 36
			sign.pixel_size = 0.012
			sign.outline_size = 9
			sign.modulate = Color(1.0, 0.91, 0.65)
			sign.visibility_range_end = 17.0
			sign.visibility_range_end_margin = 3.0
			world_root.add_child(sign)
	# P7.7 : le mode Économie allège aussi le nombre de figurants.
	var per_village: int = 3 if GfxQuality.low() else VILLAGERS_PER_VILLAGE
	var k: int = 0
	for vi: int in range(villages.size()):
		for n: int in range(per_village):
			var si: int = (h + k * 11 + 3) % sprites.size()
			k += 1
			var guard: int = 0
			while _used_sprites.has(si) and guard < sprites.size():
				si = (si + 1) % sprites.size()
				guard += 1
			_used_sprites[si] = true
			var spot: Variant = _npc_spot({"id": "fig", "village": villages[vi]}, taken)
			if spot == null:
				continue
			taken.append(spot)
			var sheep: bool = si == AdvIsoWorld.NPC_SHEEP
			var node: AdvIsoActor = AdvIsoActor.from_sprite(load(String(sprites[si])) as Texture2D, NPC_SPRITE_H * (0.7 if sheep else 1.0))
			node.position = Adv3DWorld.cell_center(spot)
			node.name = "Figurant_%d" % k
			world_root.add_child(node)
			node.add_child(AdvIsoWorld.make_shadows([Vector3(0.0, 0.0, 0.42)]))
			# P7.4/P7.5 : un métier, un prénom, des postes de travail et de repos, tirés de façon
			# déterministe — le même habitant retrouve le même métier d'une partie à l'autre.
			_villager_rng.seed = h + k * 131
			var home_cell: Vector2i = Adv3DWorld.world_to_cell(node.position)
			var metier: Dictionary = AdvIsoVillagerLife.metier_for(_villager_rng)
			_villagers.append({"node": node, "home": node.position, "target": node.position, "wait": _villager_rng.randf_range(0.5, 4.0),
				"sheep": sheep, "cool": 0.0, "line": (h + k * 5) % VILLAGER_LINES.size(), "village": vi,
				"metier": metier, "pname": AdvIsoVillagerLife.name_for(_villager_rng),
				"beh": "pause", "phase": 0.0, "acc": 0.0,
				"frames": [] if sheep else AdvIsoVillagerLife.work_frames(String(metier.get("id", ""))),   # P7.3 : planches de pose (vides en repli)
				"work": null if sheep else _villager_spot(AdvIsoVillagerLife.work_spot_for_role(terrain, settlement, home_cell, String(metier.get("id", "")), _villager_rng)),
				"rest": null if sheep else _villager_spot(AdvIsoVillagerLife.rest_spot(terrain, home_cell, _villager_rng))})
	# Passe 02 (06) : la nuit des villages — fenêtres allumées (modèle Conquête) et grillons.
	if zone_id == "foret_sylve" and not settlement.is_empty():
		_night_windows = AdvIsoWorld.add_night_windows(world_root, settlement)
		_village_settlement = settlement


## Convertit un poste proposé par le moteur (case) en point du monde, validé par la marche fine
## (objets posés, ponts, quais) ; null si la case n'est pas praticable dans la scène.
func _villager_spot(spot: Variant) -> Variant:
	if spot == null:
		return null
	var p: Vector3 = Adv3DWorld.cell_center(spot)
	return p if _villager_free(p) else null


func _villager_free(p: Vector3) -> bool:
	var c := Adv3DWorld.world_to_cell(p)
	return not terrain.get("bridge_clear", {}).has(c) and not terrain.get("dock_cells", {}).has(c) and Adv3DWorld.point_walkable(terrain, p)


var _chat_until := 0.0


## Une seule conversation proche, tenue à l’écart du passage et des quêtes.
func _village_exchange(v: Dictionary) -> bool:
	var a: AdvIsoActor = v.node
	if _anim_t < _chat_until or v.sheep or v.cool > 0.0 or explorer == null or explorer.position.distance_to(a.position) > 10.0:
		return false
	for other: Dictionary in _villagers:
		if other.node == a or other.village != v.village or other.sheep or other.cool > 0.0:
			continue
		var b: AdvIsoActor = other.node
		if b.position.distance_to(a.position) > 4.5 or b.position.distance_to(other.target) > 0.1:
			continue
		_chat_until = _anim_t + 12.0
		for speaker: Dictionary in [v, other]:
			speaker.wait = 6.8
			speaker.cool = 26.0
		var fire := zone_id == "brasier_cendres"
		var right := a.position.x - a.position.z < b.position.x - b.position.z
		(a._inst.get_child(0) as Sprite3D).flip_h = not right
		(b._inst.get_child(0) as Sprite3D).flip_h = right
		_bubble(a, "La forge est prête ?" if fire else "Tu as vu les lucioles ?")
		get_tree().create_timer(3.55).timeout.connect(func() -> void:
			if is_instance_valid(b) and not _left and _modal_root == null:
				_bubble(b, "Le feu vient de prendre !" if fire else "Près de la rivière !"))
		return true
	return false


func _villager_sprite(v: Dictionary) -> Sprite3D:
	if not v.has("spr"):
		var found: Array = (v["node"] as AdvIsoActor).find_children("*", "Sprite3D", true, false)
		v["spr"] = found[0] if not found.is_empty() else null
	return v["spr"] as Sprite3D


## P7.3 : la pose de travail animée de l'habitant (second sprite, même pied et même billboarding
## que le sien), créée à la première demande ; null sans pose dessinée (le balancement reste le repli).
func _villager_pose(v: Dictionary) -> Sprite3D:
	if v.has("pose"):
		return v["pose"] as Sprite3D
	v["pose"] = null
	var frames: Array = v.get("frames", []) as Array
	var base := _villager_sprite(v)
	if frames.is_empty() or base == null:
		return null
	var tex0: Texture2D = load(String(frames[0])) as Texture2D
	if tex0 == null:
		return null
	var spr := Sprite3D.new()
	spr.texture = tex0
	spr.pixel_size = NPC_SPRITE_H * AdvIsoActor.ISO_ACTOR_SCALE / float(maxi(1, tex0.get_height()))
	spr.centered = true
	spr.offset = Vector2(0.0, float(tex0.get_height()) * 0.5)   # le pied reste posé au sol
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.position = base.position + Vector3(0.0, 0.02, 0.0)      # un souffle au-dessus : jamais coplanaire
	spr.visible = false
	(base.get_parent() as Node).add_child(spr)
	var texs: Array = []
	for p: String in frames:
		texs.append(load(p) as Texture2D)
	v["frames_tex"] = texs
	v["pose"] = spr
	return spr


func _update_villagers(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for v: Dictionary in _villagers:
		var node: AdvIsoActor = v["node"]
		v["cool"] = maxf(0.0, float(v["cool"]) - delta)
		# P7.7 : hors écran, plus aucun calcul ; au loin, les comportements sont espacés
		# (encore plus en qualité Économie — coordonné avec le P1 via GfxQuality).
		if cam != null and not cam.is_position_in_frustum(node.global_position + Vector3(0.0, 1.1, 0.0)):
			continue
		var dhero: float = 1e12 if explorer == null \
			else Vector2(node.position.x - explorer.position.x, node.position.z - explorer.position.z).length_squared()
		var interval: float = AdvIsoVillagerLife.tick_interval(dhero, GfxQuality.low())
		var dt: float = delta
		if interval > 0.0:
			v["acc"] = float(v.get("acc", 0.0)) + delta
			if float(v["acc"]) < interval:
				continue
			dt = float(v["acc"])             # un pas rattrapé contient tout le temps écoulé
			v["acc"] = 0.0
		# P7.3 : fondu d'entrée/sortie de la pose de travail (anti-saccade), puis image suivante.
		var pose: Sprite3D = _villager_pose(v)
		if pose != null:
			var frames: Array = v["frames"] as Array
			var arrived: bool = node.position.distance_to(v["target"] as Vector3) < 0.12
			var want: bool = String(v["beh"]) == "travailler" and arrived
			var fade: float = clampf(float(v.get("fade", 0.0)) + dt / AdvIsoVillagerLife.POSE_FADE * (1.0 if want else -1.0), 0.0, 1.0)
			v["fade"] = fade
			var base := _villager_sprite(v)
			if base != null:
				base.modulate = Color(1.0, 1.0, 1.0, 1.0 - fade)
				base.visible = fade < 0.999
				pose.flip_h = base.flip_h
			pose.visible = fade > 0.001
			pose.modulate = Color(1.0, 1.0, 1.0, fade)
			if want:
				var fi: int = int(float(v["phase"]) * AdvIsoVillagerLife.WORK_FPS) % frames.size()
				pose.texture = v["frames_tex"][fi] as Texture2D
		var goal: Vector3 = v["target"]
		if node.position.distance_to(goal) > 0.08 and (not v.has("route_goal") or v["route_goal"] != goal):
			v["route_goal"] = goal
			v["route"] = VillagerRoute.route(node.position, goal, _villager_free)
		var path: Array = v.get("route", [])
		while not path.is_empty() and node.position.distance_to(path[0]) < 0.08:
			path.pop_front()
		if node.position.distance_to(goal) > 0.08 and path.is_empty():
			v.erase("route_goal")
			v["target"] = node.position
			v["beh"] = "pause"
			v["wait"] = 1.5
			goal = node.position
		var waypoint: Vector3 = path[0] if not path.is_empty() else goal
		var to: Vector3 = waypoint - node.position
		to.y = 0.0
		if to.length() > 0.08:
			var mv: Vector3 = to.normalized() * minf(to.length(), VILLAGER_SPEED * dt)
			if VillagerRoute.clear_segment(node.position, node.position + mv, _villager_free):
				node.position += mv
				var spr := _villager_sprite(v)
				# vers la droite de l'écran : x monde - z monde > 0 (caméra en lacet 45°)
				if spr != null:
					spr.flip_h = (mv.x - mv.z) < 0.0
				node.set_moving(1.0)
			else:
				v.erase("route_goal")
				v["route"] = []
				node.set_moving(0.0)
		else:
			node.set_moving(0.0)
			# P7.4 : le geste du métier, en douceur — le sprite « frappe » sur place (petit balancement) ;
			# P7.3 : quand une pose dessinée existe, le fondu ci-dessous s'en charge (repli seulement).
			if String(v["beh"]) == "travailler" and node.model_key == "sprite":
				v["phase"] = float(v.get("phase", 0.0)) + dt
				var sprw := _villager_sprite(v)
				if sprw != null and _villager_pose(v) == null:
					sprw.position.y = absf(sin(float(v["phase"]) * 5.0)) * 0.05
			v["wait"] = float(v["wait"]) - dt
			# P7.4 « observation » : un habitant au repos se tourne vers le héros qui passe
			if explorer != null and float(v["cool"]) <= 0.0 and String(v["beh"]) in ["pause", "flaner", "repos"] \
					and dhero < AdvIsoVillagerLife.OBSERVE_DIST * AdvIsoVillagerLife.OBSERVE_DIST:
				var obs: Vector3 = explorer.position - node.position
				obs.y = 0.0
				if obs.length() > 0.3:
					if node.model_key == "sprite":
						var spr2 := _villager_sprite(v)
						if spr2 == null:
							continue
						spr2.flip_h = AdvIsoVillagerLife.face_flip(node.position, explorer.position)
					else:
						node.rotation.y = lerp_angle(node.rotation.y, atan2(obs.x, obs.z), 0.5)
					v["beh"] = "observer"
					v["wait"] = _villager_rng.randf_range(1.6, 3.2)
					v["cool"] = 4.0
					continue
			if float(v["wait"]) <= 0.0:
				if zone_id in ["foret_sylve", "brasier_cendres"] and _village_exchange(v):
					continue
				_pick_villager_behavior(v)
		# une phrase quand le héros passe tout près
		if explorer != null and _anim_t >= _chat_until and float(v["cool"]) <= 0.0:
			var d: float = Vector2(node.position.x - explorer.position.x, node.position.z - explorer.position.z).length()
			if d < VILLAGER_TALK_DIST:
				v["cool"] = 14.0
				_bubble(node, _villager_line(v))
	_talk_villager_when_close()


## P7.4 : comportement suivant d'un figurant, combiné à son métier et aux postes encore libres
## (les postes sont déjà des points du monde, validés au spawn puis à chaque choix).
## Passe 02 (06) : la nuit, activité réduite — chacun rentre ou se rassemble au foyer ; le garde
## reste en ronde. Les cases proposées restent validées par la marche fine (moteur propose).
func _pick_villager_behavior(v: Dictionary) -> void:
	var node: AdvIsoActor = v["node"]
	var metier: Dictionary = v.get("metier", {})
	var night: bool = AdvIsoWorld.is_night() and not (terrain.get("villages", []) as Array).is_empty() \
		and not bool(v.get("sheep", false))
	var work: Variant = v.get("work", null)
	if work != null and (night or not _villager_free(work)):
		work = null                 # poste occupé, bloqué… ou il fait nuit : on flânera à la place
	var rest: Variant = v.get("rest", null)
	if rest != null and not _villager_free(rest):
		rest = null
	var beh: String = AdvIsoVillagerLife.pick_night_behavior(_villager_rng, metier) if night \
		else AdvIsoVillagerLife.pick_behavior(_villager_rng, metier, work != null, rest != null)
	v["beh"] = beh
	v["wait"] = AdvIsoVillagerLife.night_duration(beh, _villager_rng) if night else AdvIsoVillagerLife.duration(beh, _villager_rng)
	v["phase"] = 0.0
	if node.model_key == "sprite":
		var spr3 := _villager_sprite(v)
		if spr3 != null:
			spr3.position.y = 0.0        # fin du geste du métier : le sprite se repose droit
	match beh:
		"travailler":
			v["target"] = work
			if _villager_rng.randf() < 0.3:          # de temps en temps, une réplique du métier
				var wl: String = AdvIsoVillagerLife.line_for(metier, "work", _villager_rng)
				if wl != "":
					_bubble(node, wl)
		"repos":
			if rest != null:
				v["target"] = rest
			if _villager_rng.randf() < 0.25:
				var rl: String = AdvIsoVillagerLife.line_for(metier, "rest", _villager_rng)
				if rl != "":
					_bubble(node, rl)
		"maison":
			v["target"] = v["home"]                 # chacun rentre chez soi
		"foyer":
			# rassemblement au foyer : la place du village (repli : la maison)
			var gather: Variant = _village_gather_spot(v)
			v["target"] = gather if gather != null else v["home"]
		"flaner":
			var a: float = randf() * TAU
			var p: Vector3 = (v["home"] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.8, VILLAGER_ROAM)
			if _villager_free(p):
				v["target"] = p
		"pause":
			v["target"] = node.position


## Passe 02 (06) : un point de rassemblement nocturne — une case libre de la place du village
## (foyer/feu du plan), validée par la marche fine ; null si la place n'en propose pas.
func _village_gather_spot(v: Dictionary) -> Variant:
	var villages: Array = terrain.get("villages", [])
	var vi: int = int(v.get("village", -1))
	if vi < 0 or vi >= villages.size():
		return null
	var vc: Vector2i = villages[vi]
	var plan: Dictionary = _village_settlement if not _village_settlement.is_empty() else AdvIsoWorld.settlement_plan(terrain)
	if plan.is_empty():
		return null
	var best: Variant = null
	var best_d: int = 1 << 20
	for c: Variant in (plan.get("plaza", {}) as Dictionary):
		var pc: Vector2i = c
		var d: int = absi(pc.x - vc.x) + absi(pc.y - vc.y)
		if d < best_d:
			best_d = d
			best = pc
	return _villager_spot(best)


## Passe 02 (06) : fenêtres des bâtisses allumées la nuit — l'alpha suit nightness() avec un léger vacillement.
func _update_night_windows(delta: float) -> void:
	if _night_windows.is_empty():
		return
	_window_delay -= delta
	if _window_delay > 0.0:
		return
	var n: float = AdvIsoWorld.nightness()
	var lit := n > 0.001
	_window_delay = 0.05 if lit else 0.25
	# Ne pas parcourir toutes les maisons pendant la journée.
	if not lit and not _windows_lit:
		return
	var i: int = 0
	for w: Variant in _night_windows:
		if is_instance_valid(w):
			if lit != _windows_lit:
				(w as Sprite3D).visible = lit
			(w as Sprite3D).modulate.a = (0.60 + 0.12 * sin(_anim_t * 5.0 + float(i) * 1.7)) * n
		i += 1
	_windows_lit = lit


## P7.5 : le héros a touché un habitant — dès qu'il est arrivé à côté, on lui parle.
func _talk_villager_when_close() -> void:
	if _villager_target < 0 or explorer == null or _modal_root != null or _left:
		return
	if _villager_target >= _villagers.size():
		_villager_target = -1
		return
	var v: Dictionary = _villagers[_villager_target]
	var node: AdvIsoActor = v["node"]
	var d: float = Vector2(node.position.x - explorer.position.x, node.position.z - explorer.position.z).length()
	if d > VILLAGER_TALK_DIST + 1.5:
		_villager_target = -1        # visé puis abandonné en route
		return
	if d > VILLAGER_TALK_DIST:
		return
	var idx: int = _villager_target
	_villager_target = -1
	_talk_villager(idx)


## P7.5 : discussion avec un habitant — un prénom, un métier, une réplique, et de quoi échanger.
## Les accès existants (forge, inventaire, quêtes) ne changent pas ; les services des artisans
## viendront s'y greffer progressivement.
func _talk_villager(i: int) -> void:
	if i < 0 or i >= _villagers.size():
		return
	(explorer as AdvIsoExplorer).stop()
	var v: Dictionary = _villagers[i]
	var node: AdvIsoActor = v["node"]
	v["cool"] = 22.0
	v["beh"] = "observer"            # il se tourne vers le héros pendant l'échange
	v["wait"] = 4.0
	v["target"] = node.position
	v["phase"] = 0.0
	if node.model_key == "sprite":
		var spr := _villager_sprite(v)
		if spr != null:
			spr.flip_h = AdvIsoVillagerLife.face_flip(node.position, explorer.position)
			spr.position.y = 0.0         # il lâche son outil pour parler
	else:
		var to: Vector3 = explorer.position - node.position
		node.rotation.y = atan2(to.x, to.z)
	if bool(v["sheep"]):
		for e2: Dictionary in _village_audio:
			if String(e2["kind"]) == "moutons" and (e2["src"] as Vector3).distance_to(node.position) < 2.0:
				(e2["player"] as AudioStreamPlayer3D).play()
				e2["beat"] = AdvIsoVillageSound.beat("moutons", _sound_rng)
		var box0: VBoxContainer = _modal("Mouton", Color(0.65, 0.65, 0.60))
		var b0: Label = U.lbl("Bêêê !\n\n(Un mouton. Il aura peut-être un métier un jour.)", 22, U.C_TXT)
		b0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b0.custom_minimum_size = Vector2(620, 0)
		box0.add_child(b0)
		var row0 := HBoxContainer.new()
		row0.alignment = BoxContainer.ALIGNMENT_CENTER
		row0.add_theme_constant_override("separation", 16)
		box0.add_child(row0)
		var q0: Button = _btn("QUITTER", U.C_BORDER, 22, Vector2(240, 76))
		q0.pressed.connect(_close_modal)
		row0.add_child(q0)
		return
	var metier: Dictionary = v.get("metier", {})
	var accent := Color(0.78, 0.60, 0.32)
	var title: String = "%s · %s" % [String(v.get("pname", "Habitant")), String(metier.get("label", "habitant"))]
	var box: VBoxContainer = _modal(title, accent)
	var line: String = AdvIsoVillagerLife.line_for(metier, "idle", _villager_rng)
	if line == "":
		line = String(VILLAGER_LINES[int(v["line"])])
	if zone_id == "foret_sylve":
		line += "\n\n" + Secrets.hint(manager.state)
	var b: Label = U.lbl(line, 22, U.C_TXT)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(620, 0)
	box.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var chat: Button = _btn("DISCUTER", accent, 22, Vector2(240, 76))
	chat.pressed.connect(_villager_chat.bind(i))
	row.add_child(chat)
	var quit: Button = _btn("QUITTER", U.C_BORDER, 22, Vector2(240, 76))
	quit.pressed.connect(_close_modal)
	row.add_child(quit)


## P7.5 : « Discuter » — une autre réplique du métier, en bulle au-dessus de l'habitant.
func _villager_chat(i: int) -> void:
	_close_modal()
	if i < 0 or i >= _villagers.size():
		return
	var v: Dictionary = _villagers[i]
	var node: AdvIsoActor = v["node"]
	v["cool"] = 22.0
	var kinds: Array[String] = ["idle", "work", "rest"]
	var line: String = AdvIsoVillagerLife.line_for(v.get("metier", {}), kinds[_villager_rng.randi_range(0, kinds.size() - 1)], _villager_rng)
	if line == "":
		line = _villager_line(v)
	_bubble(node, line)


func _villager_line(v: Dictionary) -> String:
	if bool(v["sheep"]):
		return "Bêêê !"
	var line: String = String(VILLAGER_LINES[int(v["line"])])
	var vname: String = ""
	var vi: int = int(v["village"])
	for d: Dictionary in _npc_defs:
		if String(d["id"]) == "v%d" % vi:
			vname = String(d.get("village_name", ""))
	return line.replace("{village}", vname if vname != "" else "notre village")


## Bulle de texte au-dessus d'un personnage pendant quelques secondes.
func _bubble(node: Node3D, text: String) -> void:
	var old: Node = node.get_node_or_null("Bulle")
	if old != null:
		old.queue_free()
	var l := Label3D.new()
	l.name = "Bulle"
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 30
	l.outline_size = 12
	l.width = 420.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(1.0, 0.98, 0.9)
	l.outline_modulate = Color(0.08, 0.06, 0.04)
	l.position = Vector3(0.0, 2.3, 0.0)
	node.add_child(l)
	get_tree().create_timer(3.5).timeout.connect(func() -> void:
		if is_instance_valid(l):
			l.queue_free())


## Case d'un PNJ (habitants du village) : délégué à NpcPlacement (Passe 03 (02), source unique).
func _npc_spot(d: Dictionary, taken: Array[Vector2i]) -> Variant:
	return NpcPlacement.spot_for(zone_id, terrain, d, taken, manager.gates())


func _refresh_npc_marks() -> void:
	var biome: String = manager.zone_biome()
	for e: Dictionary in _npcs:
		var d: Dictionary = _npc_defs[int(e["index"])]
		var mark: Label3D = (e["node"] as Node3D).get_node_or_null("Mark")
		if mark == null:
			continue
		var m: String
		if bool(d.get("main", false)):
			# Quêtes principales : marque rouge gérée par QuestsMain (jamais bloquante).
			m = QuestsMain.mark_for(manager.state, zone_id, String(d["id"]), manager.save)
			mark.modulate = Color(1.0, 0.40, 0.35) if m != "…" else Color(0.85, 0.55, 0.50)
		else:
			m = Quests.mark_for(manager.state, zone_id, biome, _npc_defs, int(e["index"]))
			mark.modulate = Color(0.85, 0.72, 0.28) if m == "…" else Color(1.0, 0.85, 0.30)
		mark.text = m
		mark.visible = m != ""
	_refresh_quest_tracker()


## Encadré de suivi des quêtes (sous le bandeau de zone).
func _refresh_quest_tracker() -> void:
	if _zone_label == null:
		return
	if _quest_box == null or not is_instance_valid(_quest_box):
		_quest_box = VBoxContainer.new()
		_quest_box.name = "QuestTracker"
		_quest_box.position = Vector2(26, 200)
		_quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_box.add_theme_constant_override("separation", 2)
		_zone_label.get_parent().add_child(_quest_box)
	for c: Node in _quest_box.get_children():
		c.queue_free()
	var list: Array = Quests.tracked(manager.state, zone_id, manager.zone_biome(), _npc_defs)
	# V565 : l'en-tête ouvre le journal des quêtes (détails, PNJ sur la carte) — toujours visible
	var head: Button = U.btn("📜 Quêtes  ›", U.C_BORDER, 20, Vector2(0, 44))
	head.name = "QuestLogButton"
	head.add_theme_color_override("font_color", U.C_GOLD)
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.pressed.connect(_open_quest_log)
	_quest_box.add_child(head)
	# Code couleur : principales en rouge, secondaires en jaune (comme dans le journal).
	var mq: Dictionary = QuestsMain.current(manager.state, zone_id, manager.save)
	if not mq.is_empty():
		var ml: Label = U.lbl("✦ %s — %s" % [String(mq["titre"]), QuestsMain.progress_text(mq)], 20, Color(1.0, 0.40, 0.35))
		ml.name = "MainQuestTracker"
		ml.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		ml.add_theme_constant_override("outline_size", 5)
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_box.add_child(ml)
	for q: Dictionary in list:
		var ready: bool = String(q["st"]) == "ready"
		var prog: String = "✓ à rendre à %s" % Quests._short(String(q["npc_name"])) if ready else "%d/%d" % [int(q["have"]), int(q["need"])]
		if String(q["kind"]) == Quests.MESSAGE and not ready:
			prog = "en cours"
		var l: Label = U.lbl("• %s — %s" % [String(q["title"]), prog], 19, Color(1.0, 0.85, 0.30) if ready else Color(0.85, 0.72, 0.28))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_box.add_child(l)


## V565 : journal des quêtes = onglet « Quêtes » de la carte des nations.
func _open_quest_log() -> void:
	_open_full_map()
	if _atlas != null and is_instance_valid(_atlas):
		_atlas.open_quests()


const Secrets := preload("res://scripts/SylveSecrets.gd")

func _on_cell_changed(cell: Vector2i) -> void:
	super._on_cell_changed(cell)
	if zone_id == "foret_sylve" and manager != null and AdventureTerrain.walkable(zone_id, cell):
		var clue := Secrets.visit(manager.save, manager.state, cell, AdvIsoWorld.is_night())
		if not clue.is_empty():
			manager.persist()
			_refresh_info()
			_show_toast(clue)
	if manager != null and not manager.refresh_quests().is_empty():
		_show_info("📜  Quête accomplie", "Retournez voir qui vous l'a confiée.", U.C_GOLD, 4.0)
		_refresh_npc_marks()


func _show_pending_rewards() -> void:
	super._show_pending_rewards()
	manager.refresh_quests()
	var news: Array = Quests.take_news(manager.state)
	if not news.is_empty():
		manager.persist_soon()
		_show_info("📜  Quête", "\n".join(PackedStringArray(news)), U.C_GOLD, 5.0)
	_refresh_npc_marks()


var _observe_in := 0.0


func _watch_groups() -> void:
	# La carte entière ne doit pas jouer une animation en permanence.
	for id: int in _mob_nodes:
		var group: Node3D = _mob_nodes[id]
		var toward := explorer.position - group.position
		if toward.length_squared() > 18.0 * 18.0:
			continue
		for child in group.get_children():
			if child is CombatSprite:
				child.watch(_anim_t + float(id % 19), toward - child.position, child.get_index())


func _process(delta: float) -> void:
	super._process(delta)
	AdvIsoWorld.advance_day(delta)
	if not _left and explorer != null and zone_id in ["foret_sylve", "brasier_cendres"]:
		_observe_in -= delta
		if _observe_in <= 0.0:
			_observe_in = 0.24 if GfxQuality.low() else 0.10
			_watch_groups()
	if explorer != null:
		AdvIsoWorld.set_focus(explorer.position)
	if not _villagers.is_empty() and not _left:
		_update_villagers(delta)
	if not _left:
		_update_night_windows(delta)
		_update_signs(delta)
		_update_village_audio(delta)
		_interior_when_close()
	if _npcs.is_empty() or explorer == null or _left or _modal_root != null:
		return
	var ex := explorer as AdvIsoExplorer
	for e: Dictionary in _npcs:
		var node: Node3D = e["node"]
		var to_hero := explorer.position - node.position
		if to_hero.length_squared() < 24.0 and node is AdvIsoActor:
			if node.model_key == "sprite":
				(node._inst.get_child(0) as Sprite3D).flip_h = to_hero.x < to_hero.z
			else:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(to_hero.x, to_hero.z), 1.0 - exp(-5.0 * delta))
		var mark: Node3D = node.get_node_or_null("Mark")
		if mark != null:
			mark.position.y = float(e.get("mark_y", 2.9)) + sin(_anim_t * 3.0 + float(e["index"])) * 0.08
		var dist: float = Vector2(node.position.x - explorer.position.x, node.position.z - explorer.position.z).length()
		if dist > NPC_TALK_DIST + 1.5:
			e["talked"] = false
		elif dist <= NPC_TALK_DIST and not bool(e["talked"]):
			# passer à côté d'un PNJ n'interrompt pas un trajet : on lui parle si on s'arrête près de lui ou si on l'a visé
			if ex.has_path() and _npc_target != int(e["index"]):
				continue
			e["talked"] = true
			_npc_target = -1
			_talk_npc(int(e["index"]))
			return


func _npc_node(index: int) -> Node3D:
	for e: Dictionary in _npcs:
		if int(e["index"]) == index:
			return e["node"]
	return null


## Dialogue avec un PNJ : message à recevoir, quête à rendre, à prendre ou en cours.
func _talk_npc(index: int = 0) -> void:
	if index < 0 or index >= _npc_defs.size():
		return
	(explorer as AdvIsoExplorer).stop()
	var node: Node3D = _npc_node(index)
	if node != null:
		var to: Vector3 = explorer.position - node.position
		node.rotation.y = atan2(to.x, to.z)
	manager.refresh_quests()
	var d: Dictionary = _npc_defs[index]
	_dialog_npc_index = index
	# Objectifs « parler » des quêtes principales : la conversation fait avancer (jamais bloquant).
	manager.talk_main_quest(String(d["id"]))
	var biome: String = manager.zone_biome()
	var accent := Color(0.45, 0.80, 0.42)
	var title: String = String(d["name"]) + ((" · " + String(d["village_name"])) if String(d.get("village_name", "")) != "" else "")
	var box: VBoxContainer = _modal(title, accent)
	if bool(d.get("main", false)):
		# PNJ principal riggé : petit hochement de tête pendant la conversation.
		if node is AdvIsoActor:
			(node as AdvIsoActor).play_role("talk")
		_main_quest_dialog(d, box, accent)
		return
	var body: String = ""
	var buttons: Array = []         # [texte, couleur, Callable]
	var delivery: Dictionary = Quests.delivery_for(manager.state, zone_id, biome, _npc_defs, String(d["id"]))
	var q: Dictionary = Quests.current(manager.state, zone_id, biome, _npc_defs, index)
	if not delivery.is_empty():
		body = "Un pli de %s ? Merci, voyageur ! Voici pour votre peine." % Quests._short(String(_npc_defs[int(delivery["npc_index"])]["name"]))
		buttons.append(["REMETTRE LE MESSAGE", U.C_GOLD, _turn_in.bind(delivery)])
	elif q.is_empty():
		body = _idle_line(d) + "\n\nVous m'avez déjà beaucoup aidé. Revenez me voir plus tard !"
		buttons.append(["AU REVOIR", accent, _close_modal])
	else:
		match String(q["st"]):
			"offer":
				body = (_greeting(d) + "\n\n" if int(q["step"]) == 0 else "") + String(q["text"])
				var rw: Dictionary = Quests.reward(q, ProgressionManager.adventure_zone_level(zone_id))
				body += "\n\nRécompense : %d or · %d XP" % [int(rw["gold"]), int(rw["xp"])]
				buttons.append(["ACCEPTER", accent, _accept_quest.bind(q)])
				buttons.append(["PLUS TARD", U.C_BORDER, _close_modal])
			"ready":
				if String(q["kind"]) == Quests.MESSAGE:
					body = "Mon pli n'est pas encore arrivé… vous y allez ?"
					buttons.append(["J'Y VAIS", accent, _close_modal])
				else:
					body = "Formidable ! « %s » : c'est fait. Voici votre récompense." % String(q["title"])
					buttons.append(["RECEVOIR", U.C_GOLD, _turn_in.bind(q)])
			_:
				if String(q["kind"]) == Quests.MESSAGE:
					body = String(q["text"])
				else:
					body = "%s\n\nOù en êtes-vous ? %d/%d." % [String(q["text"]), int(q["have"]), int(q["need"])]
				buttons.append(["EN ROUTE", accent, _close_modal])
	if String(d["id"]) == Quests.ALDRIC_ID and (q.is_empty() or int(q.get("step", 0)) == 0) and String(q.get("st", "")) == "offer":
		body += "\n\nTouchez le sol pour vous déplacer, glissez le doigt pour regarder ailleurs, pincez l'écran pour zoomer. Touchez une meute pour l'affronter."
	var t: Label = U.lbl(body, 22, U.C_TXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(620, 0)
	box.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for b: Array in buttons:
		var btn: Button = _btn(String(b[0]), b[1], 22, Vector2(240, 76))
		btn.pressed.connect(b[2] as Callable)
		row.add_child(btn)


## Dialogue des quêtes principales (PNJ « main ») : offre 3-5 bulles, progression, choix de
## dialogue, remise 1-3 bulles. Jamais bloquant : on peut refuser et revenir.
func _main_quest_dialog(d: Dictionary, box: VBoxContainer, accent: Color) -> void:
	var q: Dictionary = QuestsMain.current(manager.state, zone_id, manager.save)
	var body: String = ""
	var buttons: Array = []         # [texte, couleur, Callable]
	var giver: Dictionary = (q.get("giver_def", {}) as Dictionary) if not q.is_empty() else {}
	var giver_is_me: bool = String(d["id"]) == String(giver.get("id", ""))
	if q.is_empty():
		if not QuestsMain.unlocked(manager.save, zone_id):
			body = "%s\n\nReviens quand tu auras fait tes preuves, voyageur : les grandes affaires commencent au niveau %d." % [_idle_line(d), QuestsMain.unlock_level(zone_id)]
		else:
			body = "La chaîne des quêtes principales est accomplie. Que les Pierres vous gardent !"
		buttons.append(["AU REVOIR", accent, _close_modal])
	else:
		match String(q["st"]):
			"offer":
				if giver_is_me:
					body = "\n".join(PackedStringArray(q["offre"] as Array))
					body += "\n\nRécompense : %d or · %d XP" % [int(q["or"]), int(q["xp"])]
					buttons.append(["ACCEPTER", Color(1.0, 0.82, 0.35), _accept_main_quest])
					buttons.append(["PLUS TARD", U.C_BORDER, _close_modal])
				else:
					body = _idle_line(d) + "\n\nUne autre affaire attend, ailleurs."
					buttons.append(["AU REVOIR", accent, _close_modal])
			"active":
				match String(q.get("kind", "")):
					"talk":
						body = "\n".join(PackedStringArray((q.get("cible_dit", []) as Array)))
						buttons.append(["RETOURNER CHEZ %s" % Quests._short(String(giver.get("name", "?"))).to_upper(), accent, _close_modal])
					"choice":
						var mst: Dictionary = (manager.state.get("main_quests", {}) as Dictionary).get(zone_id, {}) as Dictionary
						var opt: int = int(mst.get("choice", -1))
						if opt >= 0:
							var replies: Array = q.get("choix_dit", []) as Array
							if opt < replies.size():
								body = "\n".join(PackedStringArray((replies[opt] as Array)))
						else:
							body = "\n".join(PackedStringArray(q["offre"] as Array)) + "\n\nAlors, qu'en dites-vous ?"
							for i: int in range((q.get("choix", []) as Array).size()):
								buttons.append([String((q["choix"] as Array)[i]).to_upper(), Color(1.0, 0.82, 0.35), _choose_main.bind(i)])
							buttons.append(["PLUS TARD", U.C_BORDER, _close_modal])
					_:
						body = "%s\n\n%s" % [String((q["offre"] as Array).back()), QuestsMain.progress_text(q)]
						buttons.append(["EN ROUTE", accent, _close_modal])
			"ready":
				if String(q.get("kind", "")) == "talk" and String(d["id"]) == String(q.get("cible", "")):
					body = "\n".join(PackedStringArray((q.get("cible_dit", []) as Array)))
					buttons.append(["RETOURNER CHEZ %s" % Quests._short(String(giver.get("name", "?"))).to_upper(), accent, _close_modal])
				elif giver_is_me:
					body = "\n".join(PackedStringArray((q.get("rendu", []) as Array)))
					body += "\n\nRécompense : %d or · %d XP" % [int(q["or"]), int(q["xp"])]
					buttons.append(["RECEVOIR", Color(1.0, 0.82, 0.35), _turn_in_main_quest])
				else:
					body = "L'affaire est faite ? Retournez voir %s." % String(giver.get("name", "qui vous l'a confiée"))
					buttons.append(["J'Y VAIS", accent, _close_modal])
	var t: Label = U.lbl(body, 22, U.C_TXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(620, 0)
	box.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for b: Array in buttons:
		var btn: Button = _btn(String(b[0]), b[1], 22, Vector2(240, 76))
		btn.pressed.connect(b[2] as Callable)
		row.add_child(btn)


func _accept_main_quest() -> void:
	manager.accept_main_quest()
	_close_modal()
	_show_info("✦  Quête principale acceptée", String((QuestsMain.current(manager.state, zone_id, manager.save)).get("titre", "")), Color(1.0, 0.82, 0.35), 3.5)
	_refresh_npc_marks()
	_check_main_quest_invitation.call_deferred()


func _choose_main(option: int) -> void:
	manager.choose_main_quest(option)
	_close_modal()
	_talk_npc(_dialog_npc_index)


func _turn_in_main_quest() -> void:
	var r: Dictionary = manager.turn_in_main_quest()
	_close_modal()
	_refresh_info()
	if not r.is_empty():
		var lines: String = "+%d or · +%d XP" % [int(r["gold"]), int(r["xp"])]
		for cid: String in (r.get("consommables", []) as Array):
			lines += "\n+1 %s" % String((ProgressionManager.CONSUMABLES.get(cid, {}) as Dictionary).get("label", cid))
		var it: Dictionary = r.get("item_done", {}) as Dictionary
		if not it.is_empty():
			lines += "\n+1 objet : %s" % String(it.get("name", "?"))
		_show_info("✦  " + String(r.get("titre", "Quête principale")) + " — terminée", lines, Color(1.0, 0.82, 0.35), 5.0)
		if bool(r.get("fin_dacte", false)):
			var act: Dictionary = QuestsMain.act_to_announce(manager.state, zone_id)
			if not act.is_empty():
				QuestsMain.mark_act_announced(manager.state, zone_id, int(act["acte"]))
				manager.persist_soon()
				Gultur.say(self, "qmain_acte_%s_%d" % [zone_id, int(act["acte"])], act["annonce"])
	_refresh_npc_marks()
	_check_main_quest_invitation.call_deferred()


func _greeting(d: Dictionary) -> String:
	if String(d["id"]) == Quests.ALDRIC_ID:
		return "Bienvenue, voyageur. Chaque victoire profite à toute votre équipe, dans tous les modes."
	return "Bienvenue à %s, voyageur ! Vous tombez bien." % String(d.get("village_name", "notre village"))


func _idle_line(d: Dictionary) -> String:
	var lines: Array = ["Belle journée pour courir l'aventure.", "Les routes sont plus sûres grâce à vous.",
		"On parle de vous jusqu'au prochain village !"]
	return String(lines[absi(hash(String(d["id"]) + zone_id)) % lines.size()])


func _accept_quest(q: Dictionary) -> void:
	var s: Dictionary = manager.accept_quest(q)
	_close_modal()
	if String(s.get("st", "")) == "ready":
		_show_info("📜  " + String(q["title"]), "Déjà accomplie ! Parlez de nouveau au PNJ.", U.C_GOLD, 4.0)
	else:
		_show_info("📜  Quête acceptée", String(q["title"]), U.C_GOLD, 3.5)
	_refresh_npc_marks()


func _turn_in(q: Dictionary) -> void:
	var r: Dictionary = manager.turn_in_quest(q)
	_close_modal()
	_refresh_info()
	_show_info("📜  " + String(q["title"]) + " — terminée", "+%d or · +%d XP" % [int(r["gold"]), int(r["xp"])], U.C_GOLD, 4.5)
	_refresh_npc_marks()
	_check_main_quest_invitation.call_deferred()


# ═══════════════════════════════════════════════════════════════════════
#  Entrée en combat : la grille s'allume sur la carte, puis combat Tactique
# ═══════════════════════════════════════════════════════════════════════

func _launch_poi_battle(cell: Vector2i, pilot: bool) -> void:
	var team: Array = combat_team() if pilot else []
	if team.is_empty():
		super._launch_poi_battle(cell, pilot)
		return
	var spot := Adv3DWorld.cell_center(cell)
	GameManager.set_custom_team(team)
	IsoCombat.pending = {"zone_id": zone_id, "center": IsoCombat.best_center(terrain, spot),
		"player": explorer.position, "mob": spot}
	_leave_to("res://scenes/IsoCombat.tscn")


func _start_mob_combat(g: Dictionary) -> void:
	if _entering_combat:
		return
	_entering_combat = true
	(explorer as AdvIsoExplorer).stop()
	explorer.frozen = true
	var mob_pos: Vector3 = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
	_arena_center = IsoCombat.best_center(terrain, (explorer.position + mob_pos) * 0.5)
	_light_arena(_arena_center)
	get_tree().create_timer(ARENA_TIME).timeout.connect(_go_combat.bind(g))


func _go_combat(g: Dictionary) -> void:
	var team_data: Array = combat_team()
	if team_data.is_empty():
		super._start_mob_combat(g)     # pas d'équipe utilisable : écran d'équipe habituel
		return
	_emote("surpris")
	_save_position()
	manager.start_mob_combat(g)
	GameManager.fight_biome = manager.zone_biome()
	GameManager.set_custom_team(team_data)
	var mob_pos: Vector3 = Adv3DWorld.cell_center(AdventureMobs.pos_of(g))
	IsoCombat.pending = {"zone_id": zone_id, "center": _arena_center if _arena_center != Vector3.INF else IsoCombat.best_center(terrain, (explorer.position + mob_pos) * 0.5),
		"player": explorer.position, "mob": mob_pos}
	_leave_to("res://scenes/IsoCombat.tscn")


## Équipe de la partie, comme l'écran d'équipe la préparerait (sans le passer : on combat sur place).
## Les héros retenus en Conquête (gouverneurs, lieutenants) restent à l'écart. Vide si personne n'est disponible.
static func combat_team() -> Array:
	var save: Dictionary = GameManager.active_save
	if save.is_empty():
		return []
	var ts: Object = (load("res://scripts/TeamSelectionUI.gd") as GDScript).new()
	var classes: Array[String] = []
	for m: Dictionary in save.get("team", []):
		var c: String = String(m.get("classe", ""))
		if c != "" and not classes.has(c) and not ts.call("_is_stationed", c):
			classes.append(c)
	var out: Array = []
	if not classes.is_empty():
		var picked: Array[String] = []
		picked.assign(classes.slice(0, HeroUnlock.team_capacity(save)))
		ts.set("team", picked)
		out = ts.call("_build_custom_team")
	(ts as Node).free()
	return out


## Entrée dans un donjon de Nation : la salle intérieure sert d'arène (AdvIsoRoom), sans écran d'équipe —
## le combat se joue dans la salle comme les rencontres se jouent sur la carte.
func _enter_dungeon(key: String, poi: Dictionary) -> void:
	var biome: String = String(poi.get("guardian", ""))
	var cell: Vector2i = AdventureTerrain.parse(key)
	manager.state["hero_pos"] = [cell.x, cell.y]
	manager.interact()
	Dungeons.begin(manager.state, biome)
	_emote("colere")
	_save_position()
	GameManager.fight_biome = manager.zone_biome()
	var room: int = Dungeons.current_room(manager.state, biome)
	# Passe 02 (04) : le joueur connaît la règle de la salle AVANT de s'engager (toast d'entrée enrichi).
	_show_toast("🏰 %s — %s" % [String(poi.get("name", "Donjon")), Dungeons.room_announce(room)])
	var team: Array = combat_team()
	if team.is_empty():
		_leave_to("res://scenes/TeamSelection.tscn")
		return
	GameManager.set_custom_team(team)
	# center ne sert qu'au repli (Nation sans ouvrage de fortification) : combat sur la carte, au lieu du donjon.
	IsoCombat.pending = {"zone_id": zone_id, "center": explorer.position, "player": explorer.position,
		"mob": explorer.position, "room": room, "dungeon": biome}
	_leave_to("res://scenes/IsoCombat.tscn")


## Cases du plateau de combat (le même découpage qu'IsoCombat), allumées en vague depuis le centre.
func _light_arena(center: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Arena"
	add_child(root)
	var half: float = IsoGridView.STEP
	var lay: Dictionary = IsoCombat.layout(terrain, center)
	IsoCombat.show_arena(lay)
	create_tween().tween_method(AdvIsoWorld.set_arena_strength, 0.0, 1.0, 0.45)
	var pm := PlaneMesh.new()
	pm.size = Vector2(half * 0.92, half * 0.92)
	var n: int = int(lay["n"])
	var o: Vector3 = lay["origin"]
	var lobs: Dictionary = lay["obs"]
	for gz: int in range(n):
		for gx: int in range(n):
			if lobs.has(Vector2i(gx, gz)):
				continue
			var p := o + Vector3((float(gx) + 0.5) * half, 0.05, (float(gz) + 0.5) * half)
			var dist: float = Vector2(float(gx) - float(n) * 0.5, float(gz) - float(n) * 0.5).length()
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = IsoGridView._frame_texture()
			mat.albedo_color = Color(1.0, 0.95, 0.75, 0.0)
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mi.material_override = mat
			mi.position = p
			root.add_child(mi)
			var tw: Tween = create_tween()
			tw.tween_interval(dist * 0.05)
			tw.tween_property(mat, "albedo_color:a", 0.55, 0.18)


# ═══════════════════════════════════════════════════════════════════════
#  Île peinte : ses sentiers vers une autre Nation font voyager (pas de portes de bord sur une planche)
# ═══════════════════════════════════════════════════════════════════════

## Sentier vers une autre Nation sur l'île peinte : clé du lieu si le héros est dessus, sinon "".
func _painted_exit(key: String) -> Dictionary:
	if key == "" or not BoardArt.is_painted(zone_id):
		return {}
	var poi: Dictionary = ProgressionManager.pois_of(zone_id).get(key, {})
	if String(poi.get("kind", "")) != "exit" or String(poi.get("to", "")) == "":
		return {}
	return poi


func _update_action_button(pos2: Vector2) -> void:
	# Passe 03 (03) : héros à moins de DOOR_REACH du seuil d'une bâtisse visitable (tactile et
	# stick) → bouton « Entrer — La forge » ; prioritaire sur les lieux et les sentiers.
	_farm_active = false
	var near_i: int = -1
	var best: float = AdvIsoInterior.DOOR_REACH
	for i: int in range(_interiors.size()):
		var door: Vector3 = _interiors[i]["door"] as Vector3
		var d: float = Vector2(door.x - pos2.x, door.z - pos2.y).length()
		if d <= best:
			best = d
			near_i = i
	if near_i >= 0:
		_act_interior = near_i
		_act_btn.visible = true
		_act_btn.disabled = false
		_act_btn.text = "🚪  Entrer — %s" % AdvIsoInterior.short_name(String(_interiors[near_i]["interior"]))
		return
	_act_interior = -1
	if _near_farm(pos2):
		_farm_active = true
		_act_poi_key = ""
		_act_btn.visible = true
		_act_btn.disabled = false
		_act_btn.text = "Ferme · Marché" if Farm.restored(manager.state) else "Ferme · Aider"
		return
	super._update_action_button(pos2)
	var poi: Dictionary = _painted_exit(_act_poi_key)
	if poi.is_empty():
		return
	var to: String = String(poi["to"])
	_act_btn.disabled = false
	_act_btn.text = "➜  Vers %s" % String((ProgressionManager.ADVENTURE_ZONES.get(to, {}) as Dictionary).get("name", to))


func _on_action_pressed() -> void:
	if _farm_active and _modal_root == null:
		_open_farm()
		return
	# Passe 03 (03) : « Entrer » — ouvre l'intérieur de la bâtisse à portée (même au stick).
	if _act_interior >= 0 and _modal_root == null:
		var idx: int = _act_interior
		_act_interior = -1
		_open_interior(idx)
		return
	var poi: Dictionary = _painted_exit(_act_poi_key)
	if poi.is_empty() or _modal_root != null:
		super._on_action_pressed()
		return
	travel_exit(_act_poi_key)


## Franchit le sentier : on arrive dans la Nation voisine devant sa porte qui ramène ici. Vrai si le voyage a lieu.
func travel_exit(key: String) -> bool:
	var poi: Dictionary = _painted_exit(key)
	if poi.is_empty():
		return false
	var to: String = String(poi["to"])
	var to_name: String = String((ProgressionManager.ADVENTURE_ZONES.get(to, {}) as Dictionary).get("name", to))
	var unlocked: Array = manager.state.get("zones_unlocked", [])
	if not bool(poi.get("back", false)) and not unlocked.has(to):
		var lock: Dictionary = manager.portal_lock(poi)
		var why: String = ("Terminez d'abord : %s." % String(lock["name"])) if lock.has("name") else "Terminez d'abord cette Nation."
		_show_info("🔒 %s" % to_name, why, Color(0.92, 0.42, 0.34), 4.5)
		return false
	if not ProgressionManager.adventure_poi_completed(manager.state, key):
		manager.take_exit(key)
	if not unlocked.has(to):
		unlocked.append(to)
		manager.state["zones_unlocked"] = unlocked
	var from: String = zone_id
	if not manager.enter_zone(to):
		_show_toast("Le passage est impossible pour le moment.")
		return false
	# devant la porte qui revient vers la Nation quittée, une case vers l'intérieur
	var gates: Dictionary = AdventureTerrain.gates_of(to)
	for gc: Vector2i in gates.keys():
		if String((gates[gc] as Dictionary).get("to", "")) == from:
			var inward: Vector2i = gc - (AdventureTerrain.DIRS.get(String(gates[gc]["dir"]), Vector2i.ZERO) as Vector2i) * 2
			if AdventureTerrain.walkable(to, inward):
				manager.state["hero_pos"] = [inward.x, inward.y]
			break
	manager.state.erase("pos3d")
	manager.state.erase("pos3d_zone")
	_show_toast("➜ %s" % to_name)
	explorer = null                 # plus de sauvegarde de la position sur l'île quittée
	manager.persist()
	get_tree().reload_current_scene()
	return true


## Donjon sur carte générée : l'entrée dessinée de la Nation remplace le marqueur 3D (l'étiquette reste).
func _dress_dungeon(key: String, poi: Dictionary) -> void:
	var node: Node3D = _poi_nodes.get(key)
	if node == null:
		return
	var info: Dictionary = _dungeon_info(poi)
	var boss: bool = Dungeons.tier(String(poi.get("guardian", ""))) >= Dungeons.TIERS     # donjon final de la Nation
	var img: String = AdvIsoWorld.dungeon_entry(manager.zone_biome(), key, boss, bool(info.get("locked", false)))
	if img == "":
		return
	var card: MeshInstance3D = AdvIsoWorld.make_card(img, DUNGEON_W * (1.25 if boss else 1.0))
	if card == null:
		return
	for ch: Node in node.get_children():
		if ch is Label3D:
			(ch as Label3D).position.y += 1.6
		elif ch is Node3D:
			(ch as Node3D).visible = false
	# l'entrée se dresse juste derrière la case du lieu : le héros s'arrête devant l'ouverture
	card.position = Vector3(-0.35, 0.0, -0.35)
	card.name = "Entree"
	node.add_child(card)
	var biome: String = manager.zone_biome()
	if not AdvIsoWorld.LANDMARKS.has(biome):
		return
	# La silhouette de l’entrée reste lisible entre les deux bouquets. Laisser
	# le seuil libre pour le héros et conserver exactement le point d’interaction.
	var width: float = (card.mesh as QuadMesh).size.x
	var shadows: Array = [Vector3(-0.35, -0.35, width * 0.46)]
	var names: Array = AdvIsoWorld.LANDMARKS[biome]
	for side: int in [-1, 1]:
		var crystal: bool = side == (1 if absi(hash(key)) % 2 == 0 else -1)
		var sprig: MeshInstance3D = AdvIsoWorld.make_card("paysages/" + String(names[4 if crystal else 3]), width * (0.25 if crystal else 0.18))
		if sprig != null:
			var mat := (sprig.mesh as QuadMesh).material as ShaderMaterial
			mat.set_shader_parameter("outline", 0.0)
			var dx: float = float(side) * width * 0.28
			sprig.position = Vector3(dx + 0.12, 0.0, -dx + 0.12)
			shadows.append(Vector3(sprig.position.x, sprig.position.z, width * 0.10))
			node.add_child(sprig)
	node.add_child(AdvIsoWorld.make_shadows(shadows))


## Le compteur d’Aventure ISO est indépendant du Monde ouvert 3D.
func _playtime_mode() -> String:
	return "adventure"
