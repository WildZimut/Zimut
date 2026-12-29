class_name IsoCombat
extends Node3D
## IsoCombat.gd — Combat « façon Wakfu » : le combat se joue SUR la carte isométrique, à l'endroit de la rencontre.
##
## Mêmes règles, même IA, même HUD et mêmes récompenses que le combat Tactique : GameManager (règles),
## TurnManager (IA) et UIManager (HUD, sorts, timeline, fenêtre de résultat) sont repris tels quels ; seule la
## vue change (IsoGridView à la place de GridManager). La scène s'appelle « Main » à l'exécution, comme la
## scène de combat Tactique : GameManager, UIManager et TurnManager y retrouvent /root/Main/GridManager.
##
## Le plateau est découpé dans la carte autour du point de rencontre (une case = une tuile de sol), en forme
## libre : une tache arrondie et irrégulière (rayon ≈ 6,5 cases) dans un cadre de ISO_N × ISO_N cases, rognée par
## la carte. Arbres, rochers et bâtiments de la carte restent des obstacles (inaccessibles), les vides, le hors-zone
## et le dehors de la tache des cases « void » ; seule la plus grande région d'un seul tenant est jouable.
## Les héros se placent du côté du joueur, les monstres du côté du groupe rencontré.
## En fin de combat, la fenêtre de résultat ramène à la carte (GameSettings.adventure_scene() → vue iso).
##
## Salle de donjon (mode Aventure) : quand `pending` porte `room` (1..4) et `dungeon` (clé du donjon, « Forêt » ou
## « Forêt#2 »), la scène ne découpe plus la carte mais construit la SALLE INTÉRIEURE (AdvIsoRoom) : le sol, les
## murs et la porte du fond sont l'arène. Une fois la salle nettoyée, le portail de la Nation s'allume dans la
## porte et mène à la salle suivante ; la 4e salle ramène à la carte (expédition terminée).

## Rencontre à jouer, posée par AdventureIso avant le changement de scène :
## {zone_id, center: Vector3, player: Vector3, mob: Vector3, room: int, dungeon: String}
## `room` = 0 hors donjon (combat sur la carte) ; `dungeon` = clé du donjon (« Forêt », « Forêt#2 »…).
static var pending: Dictionary = {}

const MIN_FREE := 40                 # cases libres minimales, sinon plateau dégagé
const ISO_N := 16                    # cadre du plateau (cases) ; la forme jouable est découpée dedans
const SHAPE_R := 6.6                 # rayon moyen de la tache jouable (cases)
const MAX_FREE := 150                # au-delà, la tache rétrécit (combats trop étirés)
const START_GAP := 5.0               # demi-écart (m) entre les deux camps au départ
const ENEMY_HP_ISO := 1.2            # monstres plus résistants sur la carte
const EXTRA_UNTIL := 4               # un monstre de plus si le groupe en compte moins
const ALT_STARTS := 2                # placement : cases de départ en plus par héros
const CAM_SIZE := 20.0               # hauteur visible (m) : toute la tache jouable tient à l'écran
const ROOM_CAM_SIZE := 21.0          # salle : tout le plateau (10 cases) tient à l'écran
const PITCH_ROOM := -PI / 6.0
const PORTAL_DELAY := 1.1            # délai (s) avant que le portail s'allume, la fenêtre de résultat ouverte

var gm: Node = null
var grid_view: IsoGridView = null
var ui: CanvasLayer = null
var turns: Node = null
var camera: Camera3D = null
var zone_id: String = ""
var terrain: Dictionary = {}
var world_root: Node3D = null
var _info: Dictionary = {}
var _layout: Dictionary = {}
var room_no: int = 0                 # salle de donjon jouée (0 = combat sur la carte)
var dungeon_key: String = ""         # clé du donjon (« Forêt », « Forêt#2 »…), "" hors donjon
var _room: Dictionary = {}           # salle construite (AdvIsoRoom.build) : root, layout, portal_node
## Passe 02 (12) : nappe sonore de la salle (une source par zone, AdvIsoVillageSound) — coupée au retour carte.
var _room_audio: Array = []          # [{kind, player, beat}]
var _room_snd_rng := RandomNumberGenerator.new()
var _room_snd_acc := 0.0
var _portal_layer: CanvasLayer = null
var _result_seen: bool = false          # fenêtre de résultat déjà fermée (V555)
# V557 : salle gagnée → le héros actif de l'Aventure se promène dans la salle jusqu'au portail
var _explore: bool = false
var _walker: Dictionary = {}
var _walking: bool = false
var _hint: Label = null
var _chest: Node3D = null              # V558 : coffre de salle à ramasser pendant la promenade
var _chest_cell: Vector2i = Vector2i(-1, -1)
static var _rules_shown: bool = false


func _exit_tree() -> void:
	SlowMo.reset()
	AdvIsoWorld.set_arena_strength(0.0)
	if gm != null:
		gm.detach_presentation(grid_view)
		gm.grid_size = gm.GRID_SIZE
		gm.dynamic_rules = false
		gm.dangers = []


func _ready() -> void:
	name = "Main"
	gm = GameManager
	_info = pending.duplicate()
	if _info.is_empty() or gm.active_save.is_empty():
		get_tree().change_scene_to_file.call_deferred("res://scenes/Main.tscn")
		return
	zone_id = String(_info["zone_id"])
	room_no = int(_info.get("room", 0))
	dungeon_key = String(_info.get("dungeon", ""))
	terrain = AdventureTerrain.zone_terrain(zone_id)
	if _room_mode():
		_room = AdvIsoRoom.build(String(gm.fight_biome), AdvIsoRoom.kind_for(dungeon_key), room_no)
	if _room.is_empty():
		gm.grid_size = ISO_N
		set_meta("da_biome", String(gm.fight_biome))
		set_meta("da_fg", true)
		AdvIsoWorld.make_environment(self, AdvIsoWorld.background_for(zone_id))
		world_root = AdvIsoWorld.build(zone_id)
	else:
		gm.grid_size = int((_room["layout"] as Dictionary)["n"])
		AdvIsoWorld.make_environment(self, _room["background"])
		world_root = _room["root"]
	add_child(world_root)

	grid_view = IsoGridView.new()
	grid_view.name = "GridManager"
	var center: Vector3 = _info["center"]      # déjà choisi par AdventureIso (best_center)
	if _room.is_empty():
		_layout = layout(terrain, center)
	else:
		_layout = (_room["layout"] as Dictionary).duplicate()
	grid_view.origin = _layout["origin"]
	grid_view.apply_biome(String(gm.fight_biome))
	# Passe 02 (12) : le décor destructible et la nappe sonore existent seulement dans les salles.
	grid_view.decor_root = world_root if not _room.is_empty() else null
	add_child(grid_view)
	if _room.is_empty():
		# Contraste façon Wakfu : le plateau ressort, le décor autour s'efface.
		show_arena(_layout)
		AdvIsoWorld.set_arena_strength(0.0)
		create_tween().tween_method(AdvIsoWorld.set_arena_strength, 0.0, 1.0, 0.45)
	else:
		# La salle est le décor : pas de contraste, tout le plateau est déjà éclairé.
		AdvIsoWorld.set_arena_strength(0.0)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 1.0
	camera.far = 200.0
	add_child(camera)
	_frame_combat_camera(GameSettings.iso_lower_deg, GameSettings.iso_back_step)

	ui = CanvasLayer.new()
	ui.set_script(load("res://scripts/UIManager.gd"))
	ui.name = "UIManager"
	add_child(ui)
	if GameSettings.show_perf:   # déc. 2026 : mode Debug aussi dans les combats d'Aventure
		var perf_layer := CanvasLayer.new()
		perf_layer.name = "PerfLayer"
		perf_layer.layer = 90
		add_child(perf_layer)
		var perf := PerfCounter.new()
		perf.name = "PerfCounter"
		perf.position = Vector2(16, 272)
		perf_layer.add_child(perf)
	turns = Node.new()
	turns.set_script(load("res://scripts/TurnManager.gd"))
	turns.name = "TurnManager"
	add_child(turns)

	grid_view.init(gm)
	Music.play_combat(String(gm.fight_biome))
	Sfx.ground = String(gm.fight_biome)
	ui.init(gm)
	turns.init(gm)
	gm.attach_presentation(grid_view, ui)
	_start_on_map()
	_connect_signals()
	if not _room.is_empty():
		_reveal_room()
		_spawn_room_audio()      # Passe 02 (12) : nappe sonore de la salle, coupée au retour carte


## La lumière repart de la porte. L'entrée reste jouable pendant la transition.
func _reveal_room() -> void:
	var crest := world_root.get_node_or_null("Fronton") as Sprite3D
	if crest == null or GfxQuality.low():
		return
	var tint: Color = crest.get_meta("light")
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(tint.darkened(0.86), 0.77)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var boss_room := room_no == Dungeons.ROOMS
	var intro := create_tween().set_parallel(true)
	intro.tween_property(shade, "color:a", 0.0, 0.65 if boss_room else 0.36).set_trans(Tween.TRANS_SINE)
	intro.tween_property(crest, "modulate", crest.modulate, 0.85).from(Color.WHITE.lerp(tint, 0.35) * 1.6)
	intro.chain().tween_callback(shade.queue_free)
	if boss_room:
		for enemy: Dictionary in gm.enemies:
			if enemy.get("boss", false):
				var center := grid_view.cell_world(gm.pos_of(enemy))
				grid_view._pulse(center, tint, 0.95)
				grid_view.vfx.glow(center + Vector3.UP, tint, 4.4, 0.8)
				break


## Centre du plateau : autour du point de rencontre, l'endroit qui laisse le plus de cases jouables
## (une île peinte est encombrée de bâtiments ; à égalité, le plus proche de la rencontre).
static func best_center(t: Dictionary, around: Vector3) -> Vector3:
	var half: float = IsoGridView.STEP
	var best: Vector3 = around
	var best_score: float = -1.0
	for dz: int in range(-4, 5, 2):
		for dx: int in range(-4, 5, 2):
			var c: Vector3 = around + Vector3(float(dx) * half, 0.0, float(dz) * half)
			var lay: Dictionary = layout(t, c)
			var free: int = int(lay["free"])
			# Le carré de secours de layout() ignore les obstacles. Il ne doit pas
			# battre une arène valide et forcer le cadrage sur les 256 cases.
			if (lay["obs"] as Dictionary).is_empty():
				continue
			var score: float = float(mini(free, 110)) - Vector2(dx, dz).length() * 2.0
			if score > best_score:
				best_score = score
				best = c
	return best


## Plateau de forme libre autour de [center] : {origin, n, obs (case -> tree/rock/void), free (cases jouables)}.
## Les cases sont celles d'IsoGridView (côté STEP, repère origin + (x + ½, z + ½) · STEP).
static func layout(t: Dictionary, center: Vector3) -> Dictionary:
	var n: int = ISO_N
	var half: float = IsoGridView.STEP
	var c0 := Vector2i(roundi(center.x / half), roundi(center.z / half))
	var origin := Vector3(float(c0.x - n / 2) * half, 0.0, float(c0.y - n / 2) * half)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(c0)) + 4242
	var ph1: float = rng.randf() * TAU
	var ph2: float = rng.randf() * TAU
	var a1: float = rng.randf_range(0.10, 0.20)
	var a2: float = rng.randf_range(0.05, 0.12)
	var t_obs: Dictionary = t["obstacles"]
	var radius: float = SHAPE_R
	var obs: Dictionary = {}
	var best: Array = []
	for attempt: int in range(5):
		obs = {}
		var ctr := Vector2(float(n) * 0.5 - 0.5, float(n) * 0.5 - 0.5)
		for y: int in range(n):
			for x: int in range(n):
				var c := Vector2i(x, y)
				var d := Vector2(c) - ctr
				var ang: float = atan2(d.y, d.x)
				var r: float = radius * (1.0 + a1 * sin(3.0 * ang + ph1) + a2 * sin(5.0 * ang + ph2))
				var p: Vector3 = origin + Vector3((float(x) + 0.5) * half, 0.0, (float(y) + 0.5) * half)
				var mc: Vector2i = Adv3DWorld.world_to_cell(p)
				if d.length() > r or not AdvIsoWorld.in_zone(t, mc):
					obs[c] = "void"
				elif not Adv3DWorld.point_walkable(t, p):
					var kind: String = String(t_obs.get(mc, "rock"))
					obs[c] = "rock" if kind.begins_with("rock") or kind in ["ruin", "crystal", "stump", "log"] else "tree"
		best = _largest_region(obs, n)
		if best.size() > MAX_FREE:
			radius -= 0.7
		elif best.size() < MIN_FREE * 2 and radius < float(n) * 0.5:
			radius += 0.9
		else:
			break
	if best.size() < MIN_FREE:
		return {"origin": origin, "n": n, "obs": {}, "free": n * n}
	var keep: Dictionary = {}
	for b: Vector2i in best:
		keep[b] = true
	for y3: int in range(n):
		for x3: int in range(n):
			var c3 := Vector2i(x3, y3)
			if keep.has(c3):
				continue
			# obstacle collé à la région jouable : on le garde (bâtiment, arbre visibles et infranchissables)
			var touches: bool = false
			if obs.has(c3) and String(obs[c3]) != "void":
				for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					touches = touches or keep.has(c3 + d2)
			if not touches:
				obs[c3] = "void"
	return {"origin": origin, "n": n, "obs": obs, "free": best.size()}


static func _largest_region(obs: Dictionary, n: int) -> Array:
	var seen: Dictionary = {}
	var best: Array = []
	for y2: int in range(n):
		for x2: int in range(n):
			var s := Vector2i(x2, y2)
			if obs.has(s) or seen.has(s):
				continue
			var comp: Array = []
			var stack: Array = [s]
			seen[s] = true
			while not stack.is_empty():
				var cur: Vector2i = stack.pop_back()
				comp.append(cur)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = cur + d
					if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or obs.has(nb) or seen.has(nb):
						continue
					seen[nb] = true
					stack.append(nb)
			if comp.size() > best.size():
				best = comp
	return best


## Contraste du plateau : cadre + masque des cases du plateau (jouables et obstacles) pour les shaders.
static func show_arena(lay: Dictionary) -> void:
	var n: int = int(lay["n"])
	var half: float = IsoGridView.STEP
	var o: Vector3 = lay["origin"]
	var img := Image.create(n + 2, n + 2, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	var obs: Dictionary = lay["obs"]
	for y: int in range(n):
		for x: int in range(n):
			var o2: String = String(obs.get(Vector2i(x, y), ""))
			if o2 == "":
				img.set_pixel(x + 1, y + 1, Color(1, 1, 1))          # case jouable
			elif o2 != "void":
				img.set_pixel(x + 1, y + 1, Color(0.55, 0.55, 0.55))  # obstacle du plateau (décor retiré, dalle)
	AdvIsoWorld.set_arena(o.x - half, o.z - half, o.x + float(n + 1) * half, o.z + float(n + 1) * half, ImageTexture.create_from_image(img))


## Équivalent de GameManager.reset_game(), avec le plateau tiré de la carte au lieu d'une forme aléatoire.
func _start_on_map() -> void:
	gm._epoch += 1
	gm._stop_turn_timer()
	gm.turn_timer_duration = 0.0
	gm.game_over = false
	gm.victory = false
	gm.selected_spell = null
	gm.selected_entity = null
	gm.current_turn = 0
	gm.current_player_index = 0
	gm.turn_count = 1
	gm.active_entity = {}
	if ui.has_method("hide_game_over_panel"):
		ui.hide_game_over_panel()
	gm.init_grid()
	gm.obstacles = arena_obstacles()
	# Les obstacles du monde remplacent ceux qui ont servi au tirage du sol.
	for c: Vector2i in gm.terrain.keys():
		if gm.obstacles.has(c):
			gm.terrain.erase(c)
	gm.board_shape = "square"
	# Difficulté du combat sur la carte : un monstre de plus dans les petits groupes, monstres plus résistants.
	var adv: Dictionary = gm.active_save.get("adventure", {}) if not gm.active_save.is_empty() else {}
	var cnt0: int = int(adv.get("pending_count", 0))
	if cnt0 >= 1 and cnt0 < EXTRA_UNTIL:
		adv["pending_count"] = cnt0 + 1
	gm.proc_monsters = true                 # V556 : monstres procéduraux de la Nation dans les combats Iso
	gm.init_entities()
	gm.proc_monsters = false
	Bestiaire.prewarm(gm.enemies)
	if cnt0 >= 1 and cnt0 < EXTRA_UNTIL:
		adv["pending_count"] = cnt0
	for en: Dictionary in gm.enemies:
		if en.has("sylve_role"):
			continue
		en["max_pv"] = int(round(float(en["max_pv"]) * ENEMY_HP_ISO))
		en["current_pv"] = int(en["max_pv"])
	gm.dynamic_rules = true
	gm.dangers = []
	_place_teams()
	gm._refresh_grid()
	if _placement_wanted():
		_begin_placement()
	else:
		gm.start_battle()
		_after_start()


func _after_start() -> void:
	var seen: int = int(GameSettings.tuto_seen.get("iso_rules", 0))
	if not _rules_shown and gm.game_over == false and seen < 3:   # V572 : rappel des règles aux 3 premiers combats
		_rules_shown = true
		GameSettings.tuto_seen["iso_rules"] = seen + 1
		GameSettings.save_settings()
		gm.message_requested.emit("Combat sur la carte : quitter le contact d'un ennemi coûte des PM (tacle), frapper de dos fait plus mal, et les zones rouges préparées par les monstres frappent à leur prochain tour.")


func _connect_signals() -> void:
	grid_view.cell_clicked.connect(_on_cell)
	ui.end_turn_requested.connect(gm.next_player)
	ui.restart_requested.connect(func() -> void: get_tree().reload_current_scene())
	ui.spell_selected.connect(gm.handle_spell_selected)
	var refresh: Callable = func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
		grid_view.update_entity_display()
	gm.entity_moved.connect(refresh)
	gm.entity_attacked.connect(refresh)
	gm.spell_casted.connect(refresh)
	if not gm.game_ended.is_connected(_on_game_ended):
		gm.game_ended.connect(_on_game_ended)
	if ui.has_signal("result_closed"):
		ui.connect("result_closed", _on_result_closed)


# ═══════════════════════════════════════════════════════════════════════
#  Salle de donjon : le portail s'allume une fois la salle nettoyée
# ═══════════════════════════════════════════════════════════════════════

## Combat dans une salle intérieure (donjon de Nation) plutôt que sur la carte.
func _room_mode() -> bool:
	return room_no > 0 and dungeon_key != ""


## Version publique : la fenêtre de résultat (UIManager) laisse alors le joueur dans la salle (V555).
func room_mode() -> bool:
	return _room_mode()


func _on_game_ended(victory: bool) -> void:
	if not _room_mode() or not victory:
		return
	await get_tree().create_timer(PORTAL_DELAY).timeout
	if not is_inside_tree():
		return                        # le joueur a quitté le donjon avant l'allumage
	show_portal()


## Allume le portail de la Nation dans la porte du fond et propose la salle suivante.
func show_portal() -> void:
	var node: Node3D = _room.get("portal_node") as Node3D
	var door: Node3D = _room.get("door") as Node3D
	if door != null and is_instance_valid(door):
		door.visible = false          # les battants s'effacent : le portail prend la place de la porte
	if node != null and is_instance_valid(node):
		node.visible = true
		node.scale = Vector3(0.08, 0.08, 0.08)
		create_tween().tween_property(node, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build_portal_button()
	# la fenêtre de résultat s'ouvre par-dessus : le bouton du portail attend qu'on la ferme
	if _portal_layer != null and _result_pending():
		_portal_layer.visible = false
	else:
		_start_explore()


func _result_pending() -> bool:
	return not gm.active_save.is_empty() and not (gm.active_save.get("last_result", {}) as Dictionary).is_empty() and not _result_seen


func _on_result_closed(_victory: bool) -> void:
	_result_seen = true
	if _portal_layer != null and is_instance_valid(_portal_layer):
		_portal_layer.visible = true
		_start_explore()
	elif _room_mode():
		show_portal()


func _build_portal_button() -> void:
	if _portal_layer != null and is_instance_valid(_portal_layer):
		return
	_portal_layer = CanvasLayer.new()
	_portal_layer.name = "PortailSalle"
	_portal_layer.layer = 60
	add_child(_portal_layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_top = -250.0
	box.offset_bottom = -120.0
	box.offset_left = -420.0
	box.offset_right = 420.0
	box.add_theme_constant_override("separation", 10)
	_portal_layer.add_child(box)
	var lbl := Label.new()
	lbl.text = "🌀 Le portail de la salle s'est allumé."
	_hint = lbl
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 8)
	box.add_child(lbl)
	var go := Button.new()
	go.name = "Portail"
	var last: bool = room_no >= Dungeons.ROOMS
	go.text = "🏰  SORTIR DU DONJON" if last else "🌀  SALLE %d/%d — %s" % [room_no + 1, Dungeons.ROOMS, Dungeons.room_name(room_no + 1)]
	go.custom_minimum_size = Vector2(560, 80)
	go.add_theme_font_size_override("font_size", 26)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void:
		if _explore and not _walker.is_empty():
			walk_to_portal()
		else:
			through_portal())
	box.add_child(go)


# ── Salle gagnée : promenade jusqu'au portail (V557) ─────────────────────────────────────────────────────

## Le héros actif de l'Aventure reste seul dans la salle (les autres rentrent dans le groupe) ; la caméra le suit
## et le joueur le déplace d'une case à l'autre, ou touche le portail pour l'y conduire.
func _start_explore() -> void:
	if _explore or not _room_mode():
		return
	_walker = _explorer()
	if _walker.is_empty():
		return
	_explore = true
	for e: Dictionary in gm.players:
		var v: Node3D = grid_view._view(e)
		if v == null:
			continue
		if e == _walker:
			v.visible = true
			v.scale = Vector3.ONE
			continue
		var tw: Tween = create_tween()
		tw.tween_property(v, "scale", Vector3(0.05, 0.05, 0.05), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(v.hide)
	grid_view.set_explore_mode(true)
	_spawn_chest()
	if ui != null and ui.has_method("set_suppressed"):
		ui.call("set_suppressed", true)   # plus de combat : on range le tableau de bord (sorts, timeline, fin du tour)
	if _hint != null and is_instance_valid(_hint):
		_hint.text = "🌀 Le portail s'est allumé — déplacez %s jusqu'au portail." % String(_walker.get("classe", "votre héros"))


## Héros qui incarne l'explorateur de l'Aventure (s'il est tombé : le premier héros debout, sinon le premier).
func _explorer() -> Dictionary:
	var adv: Dictionary = gm.active_save.get("adventure", {}) if not gm.active_save.is_empty() else {}
	var cls: String = String(adv.get("hero_class", ""))
	var first_alive: Dictionary = {}
	for e: Dictionary in gm.players:
		var alive: bool = int(e.get("current_pv", 0)) > 0
		if alive and first_alive.is_empty():
			first_alive = e
		if String(e.get("classe", "")) == cls and alive:
			return e
	if not first_alive.is_empty():
		return first_alive
	return gm.players[0] if not gm.players.is_empty() else {}


## Cases où l'on peut marcher : celles du plateau (ni meuble ni vide). Les autres unités ne gênent plus.
func _walkable(c: Vector2i) -> bool:
	var n: int = int(_layout.get("n", ISO_N))
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return false
	return not (_layout.get("obs", {}) as Dictionary).has(c)


func _path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev: Dictionary = {from: from}
	var q: Array[Vector2i] = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == to:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if _walkable(nb) and not prev.has(nb):
				prev[nb] = c
				q.append(nb)
	if not prev.has(to):
		return []
	var out: Array[Vector2i] = []
	var cur: Vector2i = to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	return out


func _explore_click(c: Vector2i) -> void:
	if _walking or _walker.is_empty():
		return
	if not _walkable(c):
		return
	_walk(_path(gm.pos_of(_walker), c), false)


## Case du plateau la plus proche du portail, puis les derniers pas jusqu'à lui, et l'on passe.
func walk_to_portal() -> void:
	if _walking or _walker.is_empty():
		return
	var portal: Node3D = _room.get("portal_node") as Node3D
	if portal == null:
		through_portal()
		return
	var target: Vector3 = portal.global_position
	var best := Vector2i(-1, -1)
	var best_d: float = INF
	var n: int = int(_layout.get("n", ISO_N))
	var from: Vector2i = gm.pos_of(_walker)
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if not _walkable(c):
				continue
			var d: float = grid_view.cell_world(c).distance_to(target)
			if d < best_d and (c == from or not _path(from, c).is_empty()):
				best_d = d
				best = c
	var path: Array[Vector2i] = _path(from, best) if best != from else ([] as Array[Vector2i])
	_walk(path, true)


func _walk(path: Array[Vector2i], to_portal: bool) -> void:
	var v: Node3D = grid_view._view(_walker)
	if v == null:
		return
	_walking = true
	grid_view._set_moving(v, 1.0)
	for c: Vector2i in path:
		var to: Vector3 = grid_view.cell_world(c)
		grid_view._face_point(v, to)
		var tw: Tween = create_tween()
		tw.tween_property(v, "position", to, 0.2)
		await tw.finished
		if not is_inside_tree():
			return
		_walker["x"] = c.x
		_walker["y"] = c.y
		if c == _chest_cell:
			_open_chest()
	if to_portal:
		var portal: Node3D = _room.get("portal_node") as Node3D
		if portal != null:
			var p: Vector3 = portal.global_position
			p.y = 0.0
			grid_view._face_point(v, p)
			var tw2: Tween = create_tween()
			tw2.tween_property(v, "position", p, 0.25 * maxf(1.0, v.position.distance_to(p) / 1.5))
			await tw2.finished
			var tw3: Tween = create_tween().set_parallel(true)
			tw3.tween_property(v, "scale", Vector3(0.05, 0.05, 0.05), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw3.tween_property(v, "position:y", 0.8, 0.4)
			await tw3.finished
			if is_inside_tree():
				through_portal()
			return
	grid_view._set_moving(v, 0.0)
	_walking = false
	# arrivé tout près du portail : on passe
	var portal2: Node3D = _room.get("portal_node") as Node3D
	if portal2 != null and v.position.distance_to(portal2.global_position * Vector3(1, 0, 1)) < 2.4:
		walk_to_portal()


## Coffre de salle : posé sur une case du plateau loin du héros ; il s'ouvre quand le héros y passe et donne un
## peu d'or et une ressource de la Nation. Une fois par salle gagnée.
func _spawn_chest() -> void:
	if _chest != null:
		return
	var from: Vector2i = gm.pos_of(_walker)
	var best := Vector2i(-1, -1)
	var best_d: int = -1
	var n: int = int(_layout.get("n", ISO_N))
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(dungeon_key + str(room_no))) + 17
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if not _walkable(c) or c == from:
				continue
			var steps: int = _path(from, c).size()
			if steps == 0:
				continue
			var d: int = mini(steps, 7) * 10 + rng.randi_range(0, 9)
			if d > best_d:
				best_d = d
				best = c
	if best.x < 0:
		return
	_chest_cell = best
	_chest = Node3D.new()
	_chest.name = "CoffreSalle"
	_chest.position = grid_view.cell_world(best)
	if world_root != null:
		world_root.add_child(_chest)
	else:
		add_child(_chest)
	var pal: Dictionary = AdvIsoRoom.palette(String(gm.fight_biome), "donjon")
	AdvIsoDecor._chest(_chest, pal, Vector3.ZERO, false)
	_chest.rotation.y = AdvIsoWorld.CAM_YAW
	var g := AdvIsoRoom._face(_chest, Vector3(0, 0.02, 0), 2.2, 2.2, "up", AdvIsoPiece._glow_mat(Color(1.0, 0.85, 0.35, 0.6)))
	AdvIsoDecor._pulse(g, 0.3, 0.7, 0.9)
	_chest.scale = Vector3(0.05, 0.05, 0.05)
	create_tween().tween_property(_chest, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open_chest() -> void:
	if _chest == null or _chest_cell.x < 0:
		return
	_chest_cell = Vector2i(-1, -1)
	var lvl: int = int(ProgressionManager.enemy_level_for(gm.active_save)) if not gm.active_save.is_empty() else 1
	var gold: int = 15 + 3 * lvl + 5 * room_no
	var res_name: String = String(ProgressionManager.RES_TYPES[absi(hash(dungeon_key + str(room_no))) % ProgressionManager.RES_TYPES.size()])
	var key: String = ProgressionManager.res_key(res_name, 2)
	if not gm.active_save.is_empty():
		gm.active_save["gold"] = int(gm.active_save.get("gold", 0)) + gold
		ProgressionManager.add_resources(gm.active_save, {key: 1})
		if gm.active_slot >= 0:
			ProgressionManager.write_save(gm.active_slot, gm.active_save)
	# le couvercle s'ouvre, l'or jaillit
	AdvIsoDecor._gold_pile(_chest, Vector3(0, 0.45, 0), 0.35, null)
	var tw: Tween = create_tween()
	tw.tween_property(_chest, "scale", Vector3(1.15, 0.9, 1.15), 0.12)
	tw.tween_property(_chest, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	Sfx.play("chime")
	if _hint != null and is_instance_valid(_hint):
		_hint.text = "🪙 Coffre de la salle : +%d or · +1 %s R2 — direction le portail !" % [gold, res_name]


## Toucher hors du plateau : le portail (on y va), le reste est ignoré.
func _unhandled_input(event: InputEvent) -> void:
	if not _explore or _walking or camera == null:
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or mb.pressed:
		return
	var ro: Vector3 = camera.project_ray_origin(mb.position)
	var rn: Vector3 = camera.project_ray_normal(mb.position)
	if absf(rn.y) < 0.01:
		return
	var portal: Node3D = _room.get("portal_node") as Node3D
	if portal == null:
		return
	# le portail est debout : on teste le point de la vue le plus proche de son centre (≈ 1,7 m de haut)
	var center: Vector3 = portal.global_position + Vector3(0, 1.7, 0)
	var t: float = (center - ro).dot(rn)
	var closest: Vector3 = ro + rn * t
	if closest.distance_to(center) < 2.0:
		walk_to_portal()


## Traverse le portail : salle suivante, ou retour à la carte après la salle du Gardien.
func through_portal() -> void:
	var adv: Dictionary = gm.active_save.get("adventure", {}) if not gm.active_save.is_empty() else {}
	if adv.is_empty() or _room.is_empty() or room_no >= Dungeons.ROOMS:
		exit_to_map()
		return
	var next: int = Dungeons.begin(adv, dungeon_key)
	room_no = next
	pending["room"] = next
	pending["dungeon"] = dungeon_key
	_info["room"] = next
	get_tree().reload_current_scene()


## Retour à la carte d'Aventure (fin d'expédition, ou Nation sans salle intérieure).
func exit_to_map() -> void:
	PlayTimer.flush()
	get_tree().change_scene_to_file(GameSettings.adventure_scene())


## Centre (monde) des cases jouables : la caméra vise la tache, pas le cadre.
func _frame_combat_camera(lower_deg: int, back_step: int) -> void:
	camera.size = ROOM_CAM_SIZE if not _room.is_empty() else maxf(CAM_SIZE, AdvIsoWorld.zoom_for(zone_id, CAM_SIZE))
	var look: Vector3 = arena_centroid() + Vector3(0.0, 0.6, 0.0)
	var pitch: float = AdvIsoWorld.pitch_for(zone_id) if _room.is_empty() else PITCH_ROOM
	# Même référence de combat en salle et en extérieur (35° à 30°).
	# Seuls les fonds peints imposent leur propre projection.
	if not _room.is_empty() or not BoardArt.is_painted(zone_id):
		pitch -= deg_to_rad(5.0)
	# La plongée est négative. Ajouter des degrés rapproche de l'horizontale.
	pitch += deg_to_rad(float(lower_deg))
	var offset: Vector3 = Basis(Vector3.UP, AdvIsoWorld.CAM_YAW) * Basis(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, AdvIsoExplorer.CAM_BACK)
	camera.global_position = look + offset
	camera.look_at(look, Vector3.UP)
	if _room.is_empty():
		camera.size = _combat_frame(camera.size, look)
	# Appliquer le recul après le cadrage des cases et avant de mémoriser la vue de retour.
	camera.size *= 1.0 + 0.05 * back_step
	camera.current = true
	grid_view.set_camera(camera)


func _combat_frame(original: float, look: Vector3) -> float:
	# Projection orthographique. Réserver les côtés pour les sorts et la timeline.
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(1.0, viewport_size.y)
	var required := original / 1.15
	var blocked: Dictionary = _layout.get("obs", {})
	var n := int(_layout.get("n", ISO_N))
	for y in range(n):
		for x in range(n):
			if blocked.has(Vector2i(x, y)):
				continue
			var p := camera.basis.inverse() * (grid_view.cell_world(Vector2i(x, y)) - look)
			required = maxf(required, (absf(p.x) + 1.0) * 2.0 / (0.74 * aspect))
			required = maxf(required, maxf(p.y + 2.55, -p.y + 1.0) * 2.0 / 0.90)
	return required


func arena_centroid() -> Vector3:
	var sum := Vector3.ZERO
	var k: int = 0
	var obs: Dictionary = _layout.get("obs", {})
	var n: int = int(_layout.get("n", ISO_N))
	for y: int in range(n):
		for x: int in range(n):
			if not obs.has(Vector2i(x, y)):
				sum += grid_view.cell_world(Vector2i(x, y))
				k += 1
	return sum / float(k) if k > 0 else grid_view.center_world()


## Obstacles du plateau d'après la carte (voir layout) : bâtiments, arbres, rochers → obstacles ; le reste → « void ».
func arena_obstacles() -> Dictionary:
	if _layout.is_empty():
		_layout = layout(terrain, grid_view.center_world())
	return (_layout["obs"] as Dictionary).duplicate()


## Placement : chaque combattant (héros comme monstres) tiré au hasard n'importe où sur le plateau, jamais collé à
## un autre (au moins une case d'écart), tourné vers l'adversaire le plus proche.
func _place_teams(rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var units: Array = gm.players.duplicate()
	for s: Dictionary in gm.summons:
		units.append(s)
	units.append_array(gm.enemies)
	for e: Dictionary in units:
		var p: Vector2i = gm.pos_of(e)
		if gm._in_bounds(p) and gm.grid[p.y][p.x] == e:
			gm.grid[p.y][p.x] = null
	var free: Array[Vector2i] = _free_cells()
	var taken: Dictionary = {}
	for e2: Dictionary in units:
		var c: Vector2i = _random_spot(free, taken, rng)
		if c.x < 0:
			continue
		_put(e2, c)
		taken[c] = true
	for e3: Dictionary in units:
		_face_nearest_foe(e3)


func _free_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n: int = int(gm.grid_size)
	for y: int in range(n):
		for x: int in range(n):
			if not gm.obstacles.has(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## Case libre au hasard, à au moins une case d'écart des cases [taken] (assoupli si le plateau est trop petit).
func _random_spot(free: Array[Vector2i], taken: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	for attempt: int in range(200):
		var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		if taken.has(c) or gm.grid[c.y][c.x] != null:
			continue
		var lonely: bool = true
		for q: Vector2i in taken.keys():
			lonely = lonely and maxi(absi(q.x - c.x), absi(q.y - c.y)) >= 2
		if lonely or attempt > 150:
			return c
	return Vector2i(-1, -1)


func _put(e: Dictionary, c: Vector2i) -> void:
	var p: Vector2i = gm.pos_of(e)
	if gm._in_bounds(p) and gm.grid[p.y][p.x] == e:
		gm.grid[p.y][p.x] = null
	gm.grid[c.y][c.x] = e
	e["x"] = c.x
	e["y"] = c.y


func _face_nearest_foe(e: Dictionary) -> void:
	var best: Vector2i = gm.pos_of(e)
	var bd: int = 1 << 20
	for f: Dictionary in gm.enemies_of(e):
		var d: int = Combat.manhattan(gm.pos_of(f), gm.pos_of(e))
		if d < bd:
			bd = d
			best = gm.pos_of(f)
	var dv: Vector2i = best - gm.pos_of(e)
	if dv != Vector2i.ZERO:
		e["facing"] = Vector2i(signi(dv.x), 0) if absi(dv.x) >= absi(dv.y) else Vector2i(0, signi(dv.y))


# ─── Phase de placement (façon Wakfu) ────────────────────────────────────────────────────────────
# Les positions sont tirées au hasard ; avant le premier tour, le joueur peut déplacer chaque héros sur une des
# cases de départ proposées (bleues, tirées au hasard elles aussi), ou tout relancer, puis « Prêt ».
var _placing: bool = false
var _starts: Dictionary = {}          # case -> true
var _sel: Dictionary = {}             # héros sélectionné
var _place_ui: CanvasLayer = null
static var skip_placement: bool = false


func _placement_wanted() -> bool:
	return not skip_placement and not gm.auto_mode and DisplayServer.get_name() != "headless" and not gm.players.is_empty()


func _begin_placement() -> void:
	_placing = true
	_roll_starts()
	_sel = gm.players[0]
	_build_place_ui()
	_refresh_placement()


func _roll_starts(rng: RandomNumberGenerator = null) -> void:
	_forget_line()
	_starts.clear()
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var free: Array[Vector2i] = _free_cells()
	var taken: Dictionary = {}
	for e: Dictionary in gm.all_entities():
		taken[gm.pos_of(e)] = true
	for i: int in range(gm.players.size() * ALT_STARTS):
		var c: Vector2i = _random_spot(free, taken, rng)
		if c.x < 0:
			break
		_starts[c] = true
		taken[c] = true


## Formation facultative. Les seules destinations sont les cases bleues et les
## positions des héros. Les monstres et les invocations ne bougent pas.
var _previous_line: Array[Vector2i] = []
var _line_button: Button


func _line_available() -> bool:
	return room_no == Dungeons.ROOMS and dungeon_key == "Forêt" and gm.players.size() in [2, 3]


func _suggest_line() -> Array[Vector2i]:
	if not _line_available() or gm.enemies.is_empty():
		return []
	var cells: Array[Vector2i] = []
	for p: Dictionary in gm.players:
		cells.append(gm.pos_of(p))
	for c: Vector2i in _starts:
		if gm.entity_at(c).is_empty() and not gm.obstacles.has(c):
			cells.append(c)
	# Préférer un groupe proche, avec le Tank devant et les tireurs en retrait.
	# La distance est géométrique. Ni les pièges cachés ni l'IA ne sont consultés.
	var distance := {}
	for c: Vector2i in cells:
		var nearest := 999
		for enemy: Dictionary in gm.enemies:
			nearest = mini(nearest, Combat.manhattan(c, gm.pos_of(enemy)))
		distance[c] = nearest
	var best: Array[Vector2i] = []
	var line: Array[Vector2i] = []
	_rank_lines(cells, distance, line, best, -100000)
	return best


## Au plus 9 × 8 × 7 formations, seulement à la demande du joueur.
func _rank_lines(cells: Array[Vector2i], distance: Dictionary, line: Array[Vector2i],
		best: Array[Vector2i], top: int) -> int:
	if line.size() < gm.players.size():
		for c: Vector2i in cells:
			if not line.has(c):
				line.append(c)
				top = _rank_lines(cells, distance, line, best, top)
				line.pop_back()
		return top
	var score := 0
	for i in range(line.size()):
		var d: int = distance[line[i]]
		# Au-delà de six cases, ne pas repousser le groupe au fond du plateau.
		score -= 7 * maxi(0, 4 - d)
		if gm.players[i].get("classe") == "Tank":
			score -= 2 * absi(4 - d)
		else:
			score += 2 * mini(6, d)
		for j in range(i):
			score -= 3 * maxi(0, Combat.manhattan(line[i], line[j]) - 3)
	if score > top:
		best.assign(line)
		return score
	return top


func _forget_line() -> void:
	_previous_line.clear()
	if is_instance_valid(_line_button):
		_line_button.text = "Grouper"
		_line_button.disabled = false


func _toggle_line() -> void:
	if not _placing or not _line_available():
		return
	var undo := not _previous_line.is_empty()
	var line := _previous_line.duplicate() if undo else _suggest_line()
	if line.size() != gm.players.size():
		return
	if not undo:
		var changed := false
		for i in range(line.size()):
			if line[i] != gm.pos_of(gm.players[i]):
				changed = true
				break
		if not changed:
			if is_instance_valid(_line_button):
				_line_button.text = "Déjà groupés"
				_line_button.disabled = true
			return
	# Libérer toutes les anciennes cases avant d'en réoccuper une (permutations).
	for p: Dictionary in gm.players:
		var old: Vector2i = gm.pos_of(p)
		if not undo:
			_previous_line.append(old)
		gm.grid[old.y][old.x] = null
		_starts[old] = true
	for i in range(line.size()):
		_put(gm.players[i], line[i])
		_starts.erase(line[i])
	if undo:
		_forget_line()
	elif is_instance_valid(_line_button):
		_line_button.text = "Annuler"
	for e: Dictionary in gm.all_entities():
		_face_nearest_foe(e)
	if grid_view != null:
		_refresh_placement()


func _on_cell(x: int, y: int) -> void:
	if _explore:
		_explore_click(Vector2i(x, y))
		return
	if not _placing:
		gm.handle_cell_selected(x, y)
		return
	var c := Vector2i(x, y)
	var who: Dictionary = gm.entity_at(c)
	if not who.is_empty() and gm.players.has(who):
		_sel = who
	elif _starts.has(c) and not _sel.is_empty():
		_forget_line()
		var old: Vector2i = gm.pos_of(_sel)
		_put(_sel, c)
		_starts.erase(c)
		_starts[old] = true
		for e: Dictionary in gm.all_entities():
			_face_nearest_foe(e)
		# héros suivant
		var k: int = (gm.players.find(_sel) + 1) % gm.players.size()
		_sel = gm.players[k]
	_refresh_placement()


func _refresh_placement() -> void:
	var marks: Dictionary = {}
	for c: Vector2i in _starts.keys():
		marks[c] = "start"
	for p: Dictionary in gm.players:
		marks[gm.pos_of(p)] = "hero_sel" if p == _sel else "hero"
	grid_view.placement = marks
	grid_view.update_entity_display()
	grid_view.refresh_highlights()
	gm.state_changed.emit()      # HUD (barre de sorts, timeline) : l'équipe réellement présente


func _reroll() -> void:
	_place_teams()
	_roll_starts()
	_refresh_placement()


func placement_ready() -> void:
	if not _placing:
		return
	_placing = false
	grid_view.placement = {}
	if _place_ui != null:
		_place_ui.queue_free()
		_place_ui = null
	gm._refresh_grid()
	gm.start_battle()
	_after_start()


func _build_place_ui() -> void:
	_place_ui = CanvasLayer.new()
	_place_ui.layer = 30
	add_child(_place_ui)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_top = -230.0
	box.offset_bottom = -30.0
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.add_theme_constant_override("separation", 10)
	_place_ui.add_child(box)
	var lbl := Label.new()
	lbl.text = "Placement : touchez un héros, puis une case bleue pour l'y déplacer."
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 8)
	box.add_child(lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var again := Button.new()
	again.text = "🎲 Relancer"
	again.custom_minimum_size = Vector2(240, 84)
	again.add_theme_font_size_override("font_size", 28)
	again.pressed.connect(_reroll)
	row.add_child(again)
	var go := Button.new()
	go.text = "⚔ Prêt !"
	go.custom_minimum_size = Vector2(260, 84)
	go.add_theme_font_size_override("font_size", 30)
	go.pressed.connect(placement_ready)
	row.add_child(go)
	if _line_available():
		again.custom_minimum_size.x = 200
		go.custom_minimum_size.x = 176
		_line_button = Button.new()
		_line_button.custom_minimum_size = Vector2(192, 84)
		_line_button.text = "Grouper"
		_line_button.add_theme_font_size_override("font_size", 28)
		_line_button.pressed.connect(_toggle_line)
		row.add_child(_line_button)
		row.move_child(_line_button, 1)


func _place_group(list: Array, around: Vector2i, taken: Dictionary) -> void:
	var n: int = int(gm.grid_size)
	var free: Array[Vector2i] = []
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if not gm.obstacles.has(c):
				free.append(c)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(Vector2(around)) < Vector2(b).distance_squared_to(Vector2(around)))
	# libérer les positions tirées par init_entities
	for e: Dictionary in list:
		var p: Vector2i = gm.pos_of(e)
		if gm._in_bounds(p) and gm.grid[p.y][p.x] == e:
			gm.grid[p.y][p.x] = null
	for e2: Dictionary in list:
		for c2: Vector2i in free:
			if taken.has(c2) or gm.grid[c2.y][c2.x] != null:
				continue
			taken[c2] = true
			gm.grid[c2.y][c2.x] = e2
			e2["x"] = c2.x
			e2["y"] = c2.y
			break


## Case libre la plus proche d'un point du monde.
func _nearest_cell(p: Vector3) -> Vector2i:
	var n: int = int(gm.grid_size)
	var best := Vector2i(n / 2, n / 2)
	var bd: float = 1e9
	for y: int in range(n):
		for x: int in range(n):
			var c := Vector2i(x, y)
			if gm.obstacles.has(c):
				continue
			var d: float = grid_view.cell_world(c).distance_squared_to(Vector3(p.x, 0.0, p.z))
			if d < bd:
				bd = d
				best = c
	return best


func _process(delta: float) -> void:
	if grid_view != null and grid_view.game_manager != null:
		AdvIsoWorld.set_foci(grid_view.focus_points())
	if _explore and camera != null and not _walker.is_empty():
		_follow(delta)
	if not _room_audio.is_empty():
		_update_room_audio(delta)


## Passe 02 (12) : la nappe de la salle tourne avec la même discipline que les villages
## (entretien toutes les 0,3 s — 0,6 s en Économie —, coupée si le son est désactivé).
func _spawn_room_audio() -> void:
	_room_snd_rng.seed = absi(hash(String(gm.fight_biome) + "|sallesons"))
	var span: float = float(gm.grid_size) * IsoGridView.STEP
	for s: Dictionary in AdvIsoVillageSound.room_sources(String(gm.fight_biome), _room_snd_rng):
		var pl := AudioStreamPlayer3D.new()
		pl.stream = AdvIsoVillageSound.make_stream(String(s["kind"]))
		pl.unit_size = 16.0            # une salle entière : la nappe s'entend de partout sur le plateau
		pl.max_distance = 60.0
		pl.volume_db = float(AdvIsoVillageSound.ROOM_VOLUME_DB.get(String(s["kind"]), -16.0))
		pl.position = Vector3(span * float(s.get("x", 0.5)), 1.8, span * float(s.get("z", 0.5)))
		world_root.add_child(pl)
		_room_audio.append({"kind": String(s["kind"]), "player": pl, "beat": 0.8})


func _update_room_audio(delta: float) -> void:
	_room_snd_acc += delta
	var step: float = 0.6 if GfxQuality.low() else 0.3
	if _room_snd_acc < step:
		return
	var tick: float = _room_snd_acc
	_room_snd_acc = 0.0
	for e: Dictionary in _room_audio:
		var pl: AudioStreamPlayer3D = e["player"]
		if not Sfx.enabled:
			if pl.playing:
				pl.stop()
			continue
		if AdvIsoVillageSound.is_loop(String(e["kind"])):
			if not pl.playing:
				pl.play()
		else:
			e["beat"] = float(e["beat"]) - tick
			if float(e["beat"]) <= 0.0 and not pl.playing:
				pl.play()
				e["beat"] = AdvIsoVillageSound.beat(String(e["kind"]), _room_snd_rng)


## Salle gagnée : la caméra se recentre doucement sur le héros (et le suit quand il marche).
func _follow(delta: float) -> void:
	var v: Node3D = grid_view._view(_walker)
	if v == null or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var ro: Vector3 = camera.project_ray_origin(vp)
	var rn: Vector3 = camera.project_ray_normal(vp)
	if absf(rn.y) < 0.01:
		return
	var ground: Vector3 = ro + rn * (-ro.y / rn.y)
	var off := Vector3(v.position.x - ground.x, 0.0, v.position.z - ground.z)
	camera.position += off * clampf(delta * 3.0, 0.0, 1.0)
	camera.size = lerpf(camera.size, ROOM_CAM_SIZE * (1.0 + 0.05 * GameSettings.iso_back_step) * 0.82, clampf(delta * 2.0, 0.0, 1.0))
