extends Node
## GameManager.gd — Règles et état du combat Zimut (autoload).
##
## Nouveautés par rapport à la version précédente :
##  - Tours par INITIATIVE individuelle (façon Dofus / Waven) au lieu de « camp par camp »
##  - Déplacements case par case avec pathfinding (BFS), obstacles réels
##  - Ligne de vue, portée min/max, zones d'effet, poussée, collisions
##  - Statuts avec durée (poison, étourdissement, buffs/debuffs, régénération...)
##  - Coups critiques, attaques dans le dos, résistances en %
##  - Invocations, pièges, téléportations, résurrection
##  - Événements « fx » consommés par GridManager pour animer le tout

signal turn_changed(turn: int)
signal player_changed(index: int)
signal entity_selected(entity)
signal spell_selected(spell)
signal game_ended(victory: bool)
signal entity_moved(entity, from_pos: Vector2i, to_pos: Vector2i)
signal entity_attacked(attacker, target, damage: int)
signal spell_casted(caster, spell, target, result: String)
signal message_requested(text: String)
signal turn_started(entity)
signal ai_turn_requested(entity)
signal fx(kind: String, data: Dictionary)
signal state_changed()
## V162 : le chrono de tour avance à chaque image ; seul l'affichage du chrono a besoin de le savoir (pas un rafraîchissement complet).
signal turn_timer_ticked()
## Passe 02 (01) : phase de placement avant le tour 1 en Tactique (façon Wakfu, comme en Aventure ISO) —
## émis par reset_game(true) quand le placement est voulu ; la vue (GridManager) y répond avec son UI.
signal placement_requested()
## État transitoire du placement : jamais sauvegardé, levé entre reset_game(true) et le premier tour.
var placement_phase: bool = false

const GRID_SIZE        := 10         # V73 : plateaux 10 × 10 (8 × 8 auparavant)
## Côté du plateau en cours : GRID_SIZE en Tactique ; la vue Iso l'agrandit (plateau de forme libre).
var grid_size: int = GRID_SIZE
const CELL_SIZE        := Vector2i(140, 140)   # conservé pour compatibilité
const CELL_HALF_OFFSET := Vector2i(70, 70)

const DEFAULT_PLAYER_LEVEL := 20
const DEFAULT_ENEMY_LEVEL  := 20
## Niveau des persos en « combat rapide » (sans partie sauvegardée)
const QUICK_PLAYER_LEVEL   := 20
## Niveau des ennemis : celui de la partie active (progression), sinon défaut.

const PLAYER_SPAWNS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]
const ENEMY_SPAWNS: Array[Vector2i]  = [Vector2i(6, 6), Vector2i(6, 5), Vector2i(5, 6), Vector2i(6, 4)]

const COLORS: Dictionary = {
	"Tank":      Color(0, 0.4, 0.8),
	"Assassin":  Color(0.8, 0, 0),
	"Chasseur":  Color(0, 0.8, 0),
	"Mage":      Color(0.6, 0, 0.8),
	"Druide":    Color(1, 0.8, 0),
	"Heal":      Color(0, 0.8, 0.8),
	"Invocateur": Color(0.9, 0.5, 0.1),
	"Sylvain":    Color(0.35, 0.65, 0.25),
	"Géomancien": Color(0.85, 0.62, 0.25),
	"Artificier": Color(0.90, 0.45, 0.20),
	"Champion": Color(0.78, 0.18, 0.22),
	"Magnétiseur": Color(0.45, 0.62, 0.78),
	"Gobelin":   Color(0.5, 0.8, 0.3),
	"Squelette": Color(0.8, 0.8, 0.8),
	"Loup":      Color(0.6, 0.6, 0.4),
	"Troll":     Color(0.45, 0.6, 0.35),
	"Dragonnet": Color(0.9, 0.35, 0.2),
}

## Équilibrage des ennemis (valeurs de ennemis.txt x multiplicateurs).
## Le capital de caractéristiques et l'équipement rendent l'équipe plus forte que la
## table de base : les ennemis gagnent ENEMY_LEVEL_SCALE par niveau au-dessus de 10.
const ENEMY_HP_MULT := 3.0
## V16 : 2.0 -> 1.7 pour compenser les sorts des héros / 1,5 (combats plus longs, même difficulté
## en simulation : tests/sim_balance.gd)
const ENEMY_ATK_MULT := 1.5
const ENEMY_LEVEL_SCALE := 0.0   ## le facteur de niveau est cuit dans ennemis.txt (V15)
const BOSS_HP_MULT := 1.2
const BOSS_ATK_MULT := 0.85
## Enrage : au-delà de ce tour, les ennemis frappent +10 % par tour supplémentaire
## (évite les combats interminables).
## V43 : le chrono sonne et pulse quand il reste ce nombre de secondes.
const TURN_TIMER_WARN := 5.0
const ENRAGE_AFTER_TURN := 14

var grid: Array                  = []
var obstacles: Dictionary        = {}   # Vector2i -> "tree" | "rock" | "void" (hors plateau, V43)
## V477 : terrain de combat jouable, Vector2i -> "eau" | "herbe" (cf. Combat.TERRAIN_TILES).
## L'eau amplifie la magie mais coûte 2 PM à traverser, les hautes herbes couvrent des tirs.
var terrain: Dictionary          = {}
var _terrain_expiry: Dictionary = {}  # case -> terrain attendu et round de retour à l’eau
var board_shape: String          = "square"
var traps: Array                 = []   # {pos, dmg, team, owner}
var orbs: Array                  = []   # cases bonus du plateau : {pos, kind ("pa" | "soin")}
var board_events: bool           = false  # orbes bonus (combats d'Aventure)
var _combo_mult: float           = 1.0    # bonus de dégâts pendant un combo de placement
const COMBO_MULT := 1.25
const BOSS_FURY_PCT := 30.0             # +30 % de dégâts en seconde phase
var glyphs: Array                = []   # V19 : {name, cells, team, owner, turns, foes, allies, snap, last, element}
var players: Array               = []
var enemies: Array               = []
var summons: Array               = []
var turn_order: Array            = []
var graveyard: Array             = []
var active_entity: Dictionary    = {}
var current_turn: int            = 0     # 0 = le joueur contrôle, 1 = IA en action
var current_player_index: int    = 0
var turn_count: int              = 1
var selected_entity              = null
var selected_spell               = null
var selected_cell: Vector2i      = Vector2i(0, 0)
var show_spells: bool            = false
var game_over: bool              = false
var victory: bool                = false
var auto_mode: bool              = false
## Règles « dynamiques » (combat sur la carte, mode Iso) : tacle, zones d'attaque préparées par les monstres.
var dynamic_rules: bool          = false
var dangers: Array               = []   # {owner, team, cells: Array[Vector2i], base, name}
const TACKLE_MAX := 2                   # PM de tacle au plus pour quitter le contact
const DANGER_MULT := 1.35               # puissance d'une zone préparée (× force du monstre)
var custom_team: Array           = []
var active_save: Dictionary      = {}   # sauvegarde ProgressionManager en cours
var active_slot: int             = -1
var menu_intent: String           = ""   # intention transmise à l’écran Parties (ex. nouvelle partie)
var fight_enemies: Array         = []   # [{type, level, boss}] du combat en cours (pour l'XP)
var fight_is_boss: bool          = false
var fight_nation_boss: String     = ""  # V27 : biome du boss de Nation présent dans ce combat
var fight_dungeon_room: int       = 0   # V43 : salle (1..4) d'un donjon de Nation en Aventure, 0 sinon
var _last_banner_round: int = 0
var fight_biome: String          = "Forêt"  # biome du combat en cours
var proc_monsters: bool          = false    # V556 : vue Iso — mêler les monstres procéduraux (Bestiaire) aux ennemis
## V42 : timer de tour — temps restant en secondes (0 = pas de timer actif).
var turn_timer_remaining: float  = 0.0
var _was_busy: bool = false
## V42 : timer de tour — durée totale configurée (0 = désactivé).
var turn_timer_duration: float   = 0.0
var _turn_timer_epoch: int       = -1
var _turn_timer_warned: bool     = false

var _turn_index: int = -1
var _uid_counter: int = 0
var _epoch: int = 0
var _rng := RandomNumberGenerator.new()
var _presentation := CombatPresentation.new()
## Passe 02 (08) : consommables — bonus de butin du combat courant (%), débit une seule fois
## par combat (garde par _epoch). « corne rituelle » ajoute un ennemi plus dur à init_entities.
var consumable_drop_pct: int = 0
var _consumed_epoch: int = -1
var _ritual_extra: bool = false


# ═══════════════════════════════════════════════════════════════════════════
#  Équipe personnalisée / démarrage
# ═══════════════════════════════════════════════════════════════════════════

## Fixe le flux aléatoire du combat pour un scénario reproductible (après _ready, avant reset_game).
## Ne concerne pas les récompenses/progressions hors combat.
func set_combat_seed(value: int) -> void:
	_rng.seed = value


func set_custom_team(team_data: Array) -> void:
	custom_team = team_data


func clear_custom_team() -> void:
	custom_team = []


func _ready() -> void:
	_rng.randomize()
	var data_loader: Node = get_node_or_null("/root/DataLoader")
	if data_loader == null:
		push_error("DataLoader autoload introuvable — vérifier project.godot")
		return
	if data_loader.data_loaded:
		_on_data_loaded()
	elif not data_loader.data_loaded_successfully.is_connected(_on_data_loaded):
		data_loader.data_loaded_successfully.connect(_on_data_loaded)


func _on_data_loaded() -> void:
	init_grid()
	init_entities()
	start_battle()


func get_classes_data() -> Array:
	var dl: Node = get_node_or_null("/root/DataLoader")
	return dl.classes_data if dl else []


func get_spells_data() -> Array:
	var dl: Node = get_node_or_null("/root/DataLoader")
	return dl.spells_data if dl else []


func get_enemies_data() -> Array:
	var dl: Node = get_node_or_null("/root/DataLoader")
	return dl.enemies_data if dl else []


# ═══════════════════════════════════════════════════════════════════════════
#  Grille, obstacles, entités
# ═══════════════════════════════════════════════════════════════════════════

func init_grid() -> void:
	grid = []
	for _y: int in range(grid_size):
		var row: Array = []
		for _x: int in range(grid_size):
			row.append(null)
		grid.append(row)
	_generate_obstacles()
	_generate_terrain()


## V43 : formes de plateau. Les cases « hors plateau » sont des obstacles de type "void" :
## infranchissables, sans décor, invisibles, et sans effet sur la ligne de vue.
## V47 : formes asymétriques (L, S, diagonale, îlots + pont, rectangle), orientées au hasard,
## et formes propres à chaque biome (cf. BIOME_SHAPES).
const BOARD_SHAPES: Array[String] = ["square", "octagon", "round", "ravine", "cross", "wings",
		"l_shape", "s_shape", "diagonal", "islands", "rect"]
## Formes favorisées par biome (tirées en plus du tirage général : elles reviennent plus souvent).
const BIOME_SHAPES := {
	"Forêt": ["ring", "ravine", "ring"],
	"Montagne": ["ridge", "diagonal", "ridge"],
	"Désert": ["dunes", "islands", "dunes"],
}

## Cases hors plateau pour une forme donnée (grille n × n).
## `variant` : bit 1 = miroir horizontal, bit 2 = miroir vertical, bit 4 = transposition
## (donne jusqu'à 8 orientations des formes asymétriques).
static func shape_void_cells(shape: String, n: int, variant: int = 0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var mid: float = float(n - 1) * 0.5
	var q: int = n / 2   # moitié de la grille (4 pour n = 8)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = absf(float(x) - mid)
			var dy: float = absf(float(y) - mid)
			var cut: bool = false
			match shape:
				"octagon":   # coins taillés
					cut = dx + dy > float(n) * 0.5 + 1.0
				"round":     # plateau arrondi
					cut = dx * dx + dy * dy > mid * mid * 1.9
				"ravine":    # ravin central (trou allongé)
					cut = dx < 1.0 and dy < 2.0
				"cross":     # croix : les 4 coins vides
					cut = dx > mid - 1.5 and dy > mid - 1.5
				"wings":     # deux ailes reliées par un pont central
					cut = dy < 1.0 and dx > 1.5
				"l_shape":   # en L : un quadrant retiré
					cut = x >= q and y < q
				"s_shape":   # en S : deux coins opposés retirés
					var k3: int = maxi(3, n * 3 / 8)
					cut = (x >= n - k3 and y < k3) or (x < k3 and y >= n - k3)
				"diagonal":  # bande en diagonale
					cut = absi(x - y) > n / 2 - 1
				"islands":   # deux îlots reliés par un pont étroit
					var sm: int = x + y
					cut = absi(sm - (n - 1)) <= 1 and absi(x - y) > 1
				"rect":      # rectangle 8 × 6 (ou 6 × 8 transposé)
					cut = y < 1 or y > n - 2
				"ring":      # anneau : grand trou central
					cut = dx < float(n) * 0.25 and dy < float(n) * 0.25
				"ridge":     # crête sinueuse
					cut = absf(float(y) - (mid + 1.6 * sin(float(x) * 0.85))) > float(n) * 0.33
				"dunes":     # deux cuvettes vides (positions proportionnelles à la taille du plateau)
					var ks: float = float(n - 1) / 7.0
					var rr: float = 1.7 * ks * ks
					cut = (float(x) - 1.5 * ks) * (float(x) - 1.5 * ks) + (float(y) - 5.5 * ks) * (float(y) - 5.5 * ks) <= rr \
						or (float(x) - 5.5 * ks) * (float(x) - 5.5 * ks) + (float(y) - 2.5 * ks) * (float(y) - 2.5 * ks) <= rr
			if cut:
				var cx: int = x
				var cy: int = y
				if variant & 4 != 0:
					var t: int = cx
					cx = cy
					cy = t
				if variant & 1 != 0:
					cx = n - 1 - cx
				if variant & 2 != 0:
					cy = n - 1 - cy
				out.append(Vector2i(cx, cy))
	return out


func _sylve_roles() -> Array:
	if active_save.get("campaign_mode") != "adventure":
		return []
	var key := String(active_save.get("adventure", {}).get("pending_challenge", ""))
	if not key.begins_with("foret_sylve,"):
		return []
	return SylveEncounter.roles(key, ProgressionManager.adventure_poi_by_key(key))


func _generate_obstacles() -> void:
	obstacles = {}
	var shape_pool: Array[String] = []
	shape_pool.append_array(BOARD_SHAPES)
	for bs: String in (BIOME_SHAPES.get(fight_biome, []) as Array):
		shape_pool.append(bs)
	board_shape = shape_pool[_rng.randi_range(0, shape_pool.size() - 1)]
	if board_shape != "square":
		for vc: Vector2i in shape_void_cells(board_shape, grid_size, _rng.randi_range(0, 7)):
			obstacles[vc] = "void"
		if not _all_free_connected() or grid_size * grid_size - obstacles.size() < grid_size * grid_size * 9 / 16:
			obstacles = {}
			board_shape = "square"
	var void_count: int = obstacles.size()
	var forbidden: Dictionary = {}
	# Les positions de départ seront tirées parmi toutes les cases libres :
	# les équipes peuvent donc être mélangées sur l'ensemble du plateau.
	# La forêt garde des couloirs de déplacement plus lisibles : moins d’obstacles décoratifs.
	# V73 : plus d'arbres ni de rochers bloquants SUR le plateau (ils figeaient chaque combat au même
	# endroit) : le décor reste tout autour de l'aire de combat ; seules les formes de plateau (vide)
	# et les constructions des héros (piliers, murailles…) structurent désormais le terrain.
	# Dans les trois lieux, fournir aussi du couvert au plateau classique.
	# La vue ISO utilise les obstacles réels de son arène.
	var wanted: int = 3 if grid_size == GRID_SIZE and not _sylve_roles().is_empty() else DECOR_OBSTACLES
	var tree_chance: float = 0.55
	match fight_biome:
		"Montagne":
			tree_chance = 0.25   # surtout des rochers
		"Désert":
			tree_chance = 0.45   # « tree » = cactus dessiné selon le biome (cf. Prop)
	var attempts: int = 0
	while obstacles.size() - void_count < wanted and attempts < 300:
		attempts += 1
		var c := Vector2i(_rng.randi_range(0, grid_size - 1), _rng.randi_range(0, grid_size - 1))
		if forbidden.has(c) or obstacles.has(c):
			continue
		obstacles[c] = "tree" if _rng.randf() < tree_chance else "rock"
		if not _all_free_connected():
			obstacles.erase(c)


## Terrain de combat (V477) : une mare et une zone de hautes herbes, en taches de 2 à 4 cases,
## tirées au hasard à chaque combat loin du bord du plateau. Jamais sur un obstacle.
func _generate_terrain() -> void:
	_terrain_expiry.clear()
	terrain = {}
	var specs: Array = [["eau", 2], ["herbe", 3]]
	for spec: Array in specs:
		var kind: String = String(spec[0])
		var size: int = int(spec[1]) + _rng.randi_range(0, 1)
		var start: Vector2i = Vector2i(-1, -1)
		for _try: int in range(40):
			var c := Vector2i(_rng.randi_range(1, grid_size - 2), _rng.randi_range(1, grid_size - 2))
			if obstacles.has(c) or terrain.has(c):
				continue
			start = c
			break
		if start.x < 0:
			continue
		var cells: Array[Vector2i] = [start]
		var frontier: Array[Vector2i] = [start]
		var guard: int = 0
		while cells.size() < size and not frontier.is_empty() and guard < 60:
			guard += 1
			var from: Vector2i = frontier[_rng.randi() % frontier.size()]
			var n: Vector2i = from + Combat.DIRS[_rng.randi() % Combat.DIRS.size()]
			if n.x < 1 or n.y < 1 or n.x > grid_size - 2 or n.y > grid_size - 2:
				continue
			if obstacles.has(n) or terrain.has(n) or cells.has(n):
				continue
			cells.append(n)
			frontier.append(n)
		for c2: Vector2i in cells:
			terrain[c2] = kind


## Terrain d'une case ("" si sol normal).
func terrain_at(c: Vector2i) -> String:
	return String(terrain.get(c, ""))


## Coût de déplacement supplémentaire pour entrer sur [c] (1 PM de base + terrain).
func terrain_move_extra(c: Vector2i) -> int:
	var info: Dictionary = Combat.TERRAIN_TILES.get(terrain_at(c), {})
	return maxi(0, int(info.get("move_cost", 1)) - 1)


## Arbres / rochers bloquants posés sur le plateau (0 depuis la V73).
const DECOR_OBSTACLES: int = 0


func _all_free_connected() -> bool:
	var start := Vector2i(-1, -1)
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var candidate := Vector2i(x, y)
			if not obstacles.has(candidate):
				start = candidate
				break
		if start.x >= 0:
			break
	if start.x < 0:
		return false
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d: Vector2i in Combat.DIRS:
			var n: Vector2i = cur + d
			if _in_bounds(n) and not obstacles.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen.size() == grid_size * grid_size - obstacles.size()


func _in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < grid_size and pos.y >= 0 and pos.y < grid_size


func _is_valid(pos: Vector2i) -> bool:
	return _in_bounds(pos)


func is_free(pos: Vector2i) -> bool:
	return _in_bounds(pos) and grid[pos.y][pos.x] == null and not obstacles.has(pos)


func entity_at(pos: Vector2i) -> Dictionary:
	if not _in_bounds(pos):
		return {}
	var v = grid[pos.y][pos.x]
	if v == null:
		return {}
	return v


func pos_of(e: Dictionary) -> Vector2i:
	return Vector2i(int(e.get("x", 0)), int(e.get("y", 0)))


func is_alive(e: Dictionary) -> bool:
	return not e.is_empty() and int(e.get("current_pv", 0)) > 0 and not e.get("dead", false)


func _new_uid() -> int:
	_uid_counter += 1
	return _uid_counter


func _base_entity(ename: String, etype: String, team: String, classe: String, level: int, pos: Vector2i) -> Dictionary:
	return {
		"uid": _new_uid(), "name": ename, "entity_type": etype, "team": team,
		"classe": classe, "level": level, "x": pos.x, "y": pos.y,
		"spells": [], "statuses": [], "casts": {}, "chain": 0, "is_active": false, "dead": false,
		"facing": Vector2i(1, 0) if team == "player" else Vector2i(-1, 0),
		"lifetime": -1, "fly": false, "fx": {},
	}


## Tire des positions distinctes sur toutes les cases libres du plateau.
## Alliés et ennemis partagent le même espace de déploiement et peuvent être mêlés.
func _random_spawn_positions(count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var pos := Vector2i(x, y)
			if not obstacles.has(pos):
				candidates.append(pos)
	var positions: Array[Vector2i] = []
	while positions.size() < count and not candidates.is_empty():
		var idx: int = _rng.randi_range(0, candidates.size() - 1)
		positions.append(candidates[idx])
		candidates.remove_at(idx)
	return positions


func init_entities() -> void:
	players = []
	enemies = []
	turn_order = []          # pas de restes du combat précédent (timeline de la préparation)
	active_entity = {}
	summons = []
	graveyard = []
	traps = []
	glyphs = []
	dangers = []
	orbs = []
	_combo_mult = 1.0
	SlowMo.reset()            # pas de ralenti resté du combat précédent

	var player_classes: Array = []
	if custom_team.size() >= 1 and custom_team.size() <= 3:   # V453 : équipe de 1 à 3 héros
		for m: Dictionary in custom_team:
			player_classes.append(m["classe"])
	else:
		player_classes = ["Tank", "Assassin", "Mage"]

	# Les appels directs ISO ne passent pas toujours par l'écran de sélection.
	if HeroUnlock.progressive_team(active_save) and not HeroUnlock.needs_initial_picks(active_save):
		var allowed: Array = []
		for c in player_classes:
			if HeroUnlock.is_unlocked(active_save, String(c)) and not allowed.has(c):
				allowed.append(c)
		if allowed.is_empty():
			for m: Dictionary in active_save.get("team", []):
				var c := String(m.get("classe", ""))
				if HeroUnlock.is_unlocked(active_save, c) and not allowed.has(c):
					allowed.append(c)
		if allowed.is_empty():
			allowed.assign(HeroUnlock.unlocked(active_save))
		player_classes = allowed.slice(0, HeroUnlock.team_capacity(active_save))

	var classes_data: Array = get_classes_data()
	var use_save: bool = not active_save.is_empty() and active_save.get("team", []).size() == player_classes.size()
	if use_save:
		for i: int in range(player_classes.size()):
			if String(active_save["team"][i].get("classe", "")) != String(player_classes[i]):
				use_save = false

	var bless: int = 0
	# Quatre ennemis sont prévus pour chaque combat ; on tire toutes les cases
	# en une seule fois pour garantir des positions uniques et des camps mélangés.
	# Passe 02 (08) : « corne rituelle » — un ennemi de plus et plus dur (pari volontaire).
	_ritual_extra = false
	if not active_save.is_empty():
		for a: Dictionary in ProgressionManager.equipped_consumables(active_save):
			if String(a["effect"]) == "extra_enemy":
				_ritual_extra = true
				break
	var combat_spawn_positions: Array[Vector2i] = _random_spawn_positions(player_classes.size() + 4 + (1 if _ritual_extra else 0))
	var player_spawn_positions: Array[Vector2i] = combat_spawn_positions.slice(0, player_classes.size())
	for i: int in range(player_classes.size()):
		var classe: String = player_classes[i]
		var pos: Vector2i = player_spawn_positions[i]
		var st: Dictionary = {}
		var plevel: int = QUICK_PLAYER_LEVEL
		var pfx: Dictionary = {}
		if not active_save.is_empty():
			# Stats = classes.txt au niveau du perso + points investis + équipement/panoplies.
			# V70 : même si l'équipe enregistrée ne correspond pas exactement à celle du combat
			# (ordre, héros remplacé…), on reste sur le niveau du héros dans la partie : le niveau 20
			# par défaut ne sert qu'hors partie (tests, démonstration).
			var member: Dictionary = {"classe": classe, "equipment": {}}
			if use_save:
				member = active_save["team"][i]
			else:
				# équipe du combat ≠ équipe enregistrée (ordre, héros retenu ailleurs…) : on retrouve
				# le héros par sa classe pour garder son équipement
				for m: Dictionary in active_save.get("team", []):
					if String(m.get("classe", "")) == String(classe):
						member = m
						break
			st = ProgressionManager.member_stats(active_save, member)
			if not st.is_empty():
				plevel = int(st["level"])
				pfx = st["fx"]
				st["color"] = COLORS.get(classe, Color(1, 1, 1))
			else:
				plevel = ProgressionManager.member_level(active_save, classe)
		if st.is_empty():
			st = _stats_from_csv(classes_data, classe, plevel)
			if st.is_empty():
				push_error("Classe '%s' introuvable dans classes.txt" % classe)
				continue
		var player: Dictionary = _base_entity("%s Lv%d" % [classe, plevel], "Player", "player",
			classe, plevel, pos)
		# V42 : bonus de l'arbre de talents DU HÉROS (dégâts, soins, critique)
		var talent_dmg_pct: float = float(st.get("talent_dmg_pct", 1.0))
		var talent_heal_pct: float = float(st.get("talent_heal_pct", 1.0))
		var talent_crit_pct: float = float(st.get("talent_crit_pct", 0.0))
		if not pfx.is_empty():
			pfx["talent_dmg_pct"] = talent_dmg_pct
			pfx["talent_heal_pct"] = talent_heal_pct
			pfx["talent_crit_pct"] = talent_crit_pct
			pfx["talent_revive_pct"] = int(st.get("talent_revive_pct", 0))
		player.merge({
			"max_pv": int(st["max_pv"]), "current_pv": int(st["max_pv"]),
			"force": int(st["force"]), "intelligence": int(st["intelligence"]),
			"agility": int(st["agility"]), "wisdom": int(st["wisdom"]), "defense": int(st["defense"]),
			"max_pa": int(st["pa"]), "current_pa": int(st["pa"]), "max_pm": int(st["pm"]), "current_pm": int(st["pm"]),
			"color": st["color"], "fx": pfx,
		}, true)
		# Effectif initial, indépendant des morts, résurrections et invocations.
		if classe == "Heal" and player_classes.size() == 1:
			player["_solo_heal"] = true
		player["spells"] = _build_spells(classe, plevel)
		if MasteryCombat.enabled(active_save, classe):
			player[MasteryCombat.SNAP] = MasteryCombat.snapshot(active_save, classe, ProgressionManager.roster_entry(active_save, classe))
			# Même si la sélection active est vide ou corrompue, jamais de sort réservé
			# à une vocation étrangère dans le parcours moderne.
			player["spells"] = (player["spells"] as Array).filter(func(spell: Dictionary) -> bool:
				return Voies.spell_allowed(active_save, classe, String(spell.get("name", ""))))
		# Déc. 2026 : passifs choisis (emplacements ouverts aux niveaux 10, 15 et 20)
		player["passives"] = Passives.combat_set(active_save, classe) if not active_save.is_empty() else {}
		# V42 : seuls les sorts ACTIFS du build courant sont disponibles en combat
		if not active_save.is_empty():
			var active_names: Array = Builds.active_spells(active_save, classe)
			if not active_names.is_empty():
				var kept: Array = []
				for s: Dictionary in player["spells"]:
					if active_names.has(String(s["name"])):
						kept.append(s)
				player["spells"] = kept
		# Niveaux de sorts améliorés (1..10) : multiplicateur d'efficacité. À poser AVANT tout Combat.parse :
		# parse() met son résultat en cache, un sort analysé trop tôt perdrait son bonus de niveau.
		if not active_save.is_empty():
			for s: Dictionary in player["spells"]:
				var slvl: int = ProgressionManager.spell_level(active_save, classe, String(s["name"]))
				if slvl > 1:
					s["spell_level"] = slvl
					s["mult"] = 1.0 + (float(slvl) - 1.0) * ProgressionManager.SPELL_LEVEL_BONUS_PCT / 100.0
			# Déc. 2026 : variantes de sorts des voies (puissance, portée, coût en PA) — avant Combat.parse aussi.
			Voies.apply_spell_mods(active_save, classe, player["spells"])
		# Portée bonus du perso (points de caractéristiques + objets, plafonnée à 3) et paliers de portée
		# des sorts utilitaires (niveau de sort 4 et 8)
		var po_bonus: int = int(st.get("po", 0))
		for s: Dictionary in player["spells"]:
			var sp: Dictionary = Combat.parse(s)
			if String(sp["target"]) != "self" and int(s["range"]) < 99:
				s["range"] = int(s["range"]) + po_bonus
			if int(sp.get("range_bonus", 0)) > 0 and Combat.range_scales(sp, int(s["range"]) - po_bonus):
				s["range"] = int(s["range"]) + int(sp["range_bonus"])
		# Effets d'objets actifs dès le début du combat
		if int(pfx.get("start_immune_neg", 0)) > 0:
			Combat.add_status(player, "immune_neg", int(pfx["start_immune_neg"]), 0.0)
		if int(pfx.get("start_immune", 0)) > 0:
			Combat.add_status(player, "immune", int(pfx["start_immune"]), 0.0)
		bless = maxi(bless, int(pfx.get("bless_def", 0)))
		player.erase("talent_revived")   # V42 : « Second souffle » — 1 fois par combat
		players.append(player)
		grid[pos.y][pos.x] = player
	if bless > 0:
		for pl: Dictionary in players:
			Combat.add_status(pl, "def_up", 3, float(bless))

	# ── Ennemis du biome : boss + 3 sbires tous les 4 combats, sinon 4 ennemis ──
	var lvl: int = ProgressionManager.enemy_level_for(active_save) if not active_save.is_empty() else DEFAULT_ENEMY_LEVEL
	var conquest_tactic: String = ""
	# En Conquête, la difficulté suit la ville ciblée sans créer une seconde progression.
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest":
		var conquest: Dictionary = active_save.get("conquest", {})
		if String(conquest.get("pending_city", "")) != "":
			lvl = maxi(1, int(conquest.get("pending_level", lvl)))
			conquest_tactic = String(conquest.get("pending_tactic", "none"))
			if conquest_tactic == "scouts":
				lvl = maxi(1, lvl - 1)
			# Tous les généraux vaincus : l'assaut du Donjon est affaibli (-3 niveaux).
			if String(conquest.get("pending_city", "")) == "donjon_roi" \
					and ConquestSystem.living_generals_count(conquest) == 0:
				lvl = maxi(1, lvl - 3)
			# V145 : en défense de sa propre ville, le niveau vient de l'écart force / défense, sans bonus de siège.
			ConquestSystem.mark_defense_started(conquest)
			if not ConquestSystem.is_defense_battle(conquest):
				# Un général vivant durcit le siège de sa forteresse (+3 niveaux).
				lvl = maxi(1, lvl + ConquestSystem.general_defense_bonus(conquest, String(conquest.get("pending_city", ""))))
				# Reconquête ennemie : la garnison adverse durcit les batailles.
				lvl = maxi(1, lvl + ConquestSystem.enemy_garrison_bonus(conquest, String(conquest.get("pending_city", ""))))
	# En Aventure, le défi en cours (POI) fixe le niveau du combat : le
	# brouillard, les POI et les zones sont dans ProgressionManager/AdventureManager.
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "adventure":
		var adv: Dictionary = active_save.get("adventure", {})
		if String(adv.get("pending_challenge", "")) != "":
			lvl = maxi(1, int(adv.get("pending_level", lvl)))
	fight_enemies = []
	fight_is_boss = false
	var base_roles := _sylve_roles()
	var pilot := SylveEncounter.formation(base_roles, player_classes.size())
	var boss_fight: bool = not active_save.is_empty() and ProgressionManager.is_boss_fight(active_save)
	fight_is_boss = boss_fight
	var campaign_mode: String = String(active_save.get("campaign_mode", "")) if not active_save.is_empty() else ""
	if campaign_mode in ["adventure", "conquest"]:
		boss_fight = false
		fight_is_boss = false
	# V506 : grouper un Gardien errant sur la carte d'Aventure ouvre un combat de boss
	# (le Gardien de la Nation, ses sorts et sa récompense).
	if campaign_mode == "adventure" and not active_save.is_empty() \
			and bool((active_save.get("adventure", {}) as Dictionary).get("pending_boss", false)):
		boss_fight = true
		fight_is_boss = true
	fight_nation_boss = ""
	fight_dungeon_room = 0
	# V43 : donjon de Nation (Aventure) : 4 salles ; les 3 premières opposent des groupes de plus en
	# plus forts, la 4e le Gardien (boss de la Nation, qui peut laisser la Pierre Élémentaire).
	if campaign_mode == "adventure":
		var gpoi: Dictionary = ProgressionManager.adventure_poi_by_key(String(active_save.get("adventure", {}).get("pending_challenge", "")))
		if not pilot.is_empty():
			boss_fight = false
			fight_is_boss = false
			lvl = int(gpoi.level)
		var gbiome: String = String(gpoi.get("guardian", ""))
		if gbiome != "":
			fight_dungeon_room = Dungeons.current_room(active_save.get("adventure", {}), gbiome)
			if fight_dungeon_room >= Dungeons.ROOMS:
				boss_fight = true
				fight_is_boss = true
	# Conquête : siège d’une ville adverse — la 4e bataille oppose le boss
	# du biome ; les 3 premières des mobs de champs. Une ville neutre : 1 mobs.
	var conquest_siege_boss: bool = false
	if campaign_mode == "conquest" and not active_save.is_empty():
		var cqst: Dictionary = active_save.get("conquest", {})
		var target: String = String(cqst.get("pending_city", ""))
		if target != "" and not ConquestSystem.is_defense_battle(cqst) and ProgressionManager.conquest_siege_is_boss(cqst, target):
			conquest_siege_boss = true
			boss_fight = true
			fight_is_boss = true
	# Aventure : le biome du combat est celui de la zone explorée.
	if campaign_mode == "adventure" and not active_save.is_empty():
		fight_biome = ProgressionManager.adventure_zone_biome(
			String(active_save.get("adventure", {}).get("zone", "foret_sylve")))
	elif not active_save.is_empty():
		fight_biome = ProgressionManager.next_biome(active_save)
	else:
		fight_biome = "Forêt"
	# Conquête : le biome est celui de la ville ciblée (les Dunes opposent des
	# ennemis du désert, le Donjon des squelettes).
	if campaign_mode == "conquest" and not active_save.is_empty():
		var cqst_city: String = String(active_save.get("conquest", {}).get("pending_city", ""))
		if cqst_city != "":
			fight_biome = ProgressionManager.conquest_city_biome(cqst_city)
	# Donjon : chaque salle est un combat de boss ; la salle affiche le biome de
	# la salle (décor du biome) mais le boss est celui de la salle de donjon.
	var donjon_room: String = ""
	if not active_save.is_empty() and campaign_mode == "":
		donjon_room = ProgressionManager.donjon_room(ProgressionManager.next_fight_number(active_save))
		if donjon_room != "":
			fight_biome = donjon_room
			boss_fight = true
			fight_is_boss = true
	# V144 : le fond de scène est créé avant que le biome du combat soit décidé : on le lui redonne ici
	# (sinon il gardait celui du combat précédent).
	if is_inside_tree():
		get_tree().call_group("backdrop", "set_biome", fight_biome)
	## Boss de fin de cycle : le boss est au niveau du combat, ses sbires 2 niveaux en dessous
	var minion_lvl: int = maxi(1, lvl - 2) if boss_fight else lvl
	var biome_types: Array[String] = ProgressionManager.biome_enemy_types(fight_biome)
	var enemy_types: Array[String] = []
	if not pilot.is_empty():
		for role: String in pilot:
			enemy_types.append(SylveEncounter.BASE[role])
	elif boss_fight:
		enemy_types = [biome_types[0], biome_types[0], biome_types[1], "BOSS"]
	else:
		enemy_types = [biome_types[0], biome_types[1], biome_types[0] if _rng.randf() < 0.5 else biome_types[1],
			biome_types[1] if _rng.randf() < 0.5 else biome_types[0]]
	# Aventure : un groupe de monstres errant fixe le nombre d'ennemis (2 à 4).
	if campaign_mode == "adventure" and not active_save.is_empty() and not boss_fight:
		var adv_c: Dictionary = active_save.get("adventure", {})
		var cnt: int = int(adv_c.get("pending_count", 0))
		if pilot.is_empty() and String(adv_c.get("pending_challenge", "")) != "" and cnt >= 1 and cnt < enemy_types.size():
			enemy_types = enemy_types.slice(0, cnt)
	# Maintenir le boss, réduire seulement ses sbires ; un groupe de carte plus petit
	# reste petit. Les anciennes parties gardent leur équilibrage.
	if not HeroUnlock.needs_initial_picks(active_save):
		var limit := HeroUnlock.enemy_limit(active_save, player_classes.size())
		if enemy_types.size() > limit:
			var boss := enemy_types.has("BOSS")
			enemy_types = enemy_types.slice(0, limit - (1 if boss else 0))
			if boss:
				enemy_types.append("BOSS")
	# Passe 02 (08) : l'ennemi rituel s'ajoute APRÈS les plafonds (pari volontaire, jamais sur un boss).
	if _ritual_extra and (boss_fight or enemy_types.size() >= 5):
		_ritual_extra = false
	elif _ritual_extra:
		enemy_types.append(String(biome_types[0]) if not biome_types.is_empty() else "Gobelin")
	# V556 : combats de la vue Iso (carte et salles de donjon) : une partie des ennemis sont des monstres
	# procéduraux de la Nation (golems, élémentaires, automates, limons, spectres, sentinelles).
	var roaming_id := -1
	if proc_monsters:
		if campaign_mode == "adventure" and not boss_fight and fight_dungeon_room <= 0:
			var pending := String(active_save.get("adventure", {}).get("pending_challenge", ""))
			roaming_id = int(AdventureMobs.parse_challenge(pending).get("id", -1))
		if pilot.is_empty():
			enemy_types = Bestiaire.mix(enemy_types, fight_biome, fight_dungeon_room, _rng)
		proc_monsters = false
	var enemies_data: Array = get_enemies_data()
	var enemy_spawn_positions: Array[Vector2i] = combat_spawn_positions.slice(player_classes.size(), player_classes.size() + enemy_types.size())
	for i: int in range(enemy_types.size()):
		var etype: String = enemy_types[i]
		var pos: Vector2i = enemy_spawn_positions[i]
		if etype == "BOSS":
			_spawn_boss(pos, lvl)
			continue
		var proc: bool = Bestiaire.is_proc(etype)
		var stat_type: String = Bestiaire.base_type(etype) if proc else etype
		var info: Dictionary = _find_best_match(enemies_data, "Type", stat_type, "Niveau", minion_lvl)
		if info.is_empty():
			info = _find_best_match(enemies_data, "Type", stat_type, "Niveau", 999)   # type qui débute plus haut (Troll, Dragonnet)
		if info.is_empty():
			push_error("Ennemi '%s' introuvable dans ennemis.txt" % etype)
			continue
		var lscale: float = 1.0 + float(maxi(0, lvl - 10)) * ENEMY_LEVEL_SCALE
		var settings: Node = get_node_or_null("/root/GameSettings")
		var hp_mult: float = settings.enemy_hp_mult(active_save) if settings != null else 1.0
		var atk_mult: float = settings.enemy_attack_mult(active_save) if settings != null else 1.0
		var hp_tactic_mult: float = 0.85 if conquest_tactic == "sabotage" else 1.0
		var atk_tactic_mult: float = 0.85 if conquest_tactic == "sabotage" else (0.90 if conquest_tactic == "supply" else 1.0)
		var pv: int = maxi(1, int(float(_csv_int(info, "PV", 50)) * ENEMY_HP_MULT * lscale * hp_mult * hp_tactic_mult))
		var atk: int = maxi(1, int(float(_csv_int(info, "Attaque", 10)) * ENEMY_ATK_MULT * lscale * atk_mult * atk_tactic_mult))
		var enemy: Dictionary = _base_entity("%s Lv%d" % [etype, minion_lvl], "Enemy", "enemy",
			etype, minion_lvl, pos)
		enemy.merge({
			"max_pv": pv, "current_pv": pv,
			"force": atk, "intelligence": atk, "agility": atk / 2.0, "wisdom": 0,
			"defense": _csv_int(info, "Défense", 5),
			"max_pa": _csv_int(info, "PA", 3), "current_pa": _csv_int(info, "PA", 3),
			"max_pm": _csv_int(info, "PM", 2), "current_pm": _csv_int(info, "PM", 2),
			"color": COLORS.get(etype, Color(0.8, 0.3, 0.3)),
		}, true)
		enemy["spells"] = Combat.enemy_spells(etype, atk)
		if fight_dungeon_room > 0 and Dungeons.ROOM_POWER[fight_dungeon_room - 1] > 0.0:
			Combat.add_status(enemy, "dmg_up", 999, Dungeons.ROOM_POWER[fight_dungeon_room - 1])
		var appearance := etype
		if not proc and roaming_id >= 0:
			appearance = Nations.roaming_skin(fight_biome, etype, roaming_id, i)
			if appearance != etype:
				enemy["roaming_skin"] = appearance
		var nation_label: String = Nations.enemy_label(appearance, fight_biome)
		if nation_label != "":
			enemy["name"] = "%s Lv%d" % [nation_label, minion_lvl]
		if i < pilot.size():
			SylveEncounter.configure(enemy, pilot[i])
		if proc:
			Bestiaire.apply(enemy, etype, minion_lvl)
		if etype == "Troll":
			Combat.add_status(enemy, "regen", 999, 5.0)
		if etype == "Dragonnet":
			enemy["fly"] = true
		# La formation adapte le défi sans gonfler la récompense du lieu.
		# Un éventuel ennemi rituel reste après la formation et rapporte son XP.
		if i < base_roles.size() or i >= pilot.size():
			fight_enemies.append({"type": stat_type, "level": minion_lvl, "boss": false, "proc": etype if proc else ""})
		enemies.append(enemy)
		grid[pos.y][pos.x] = enemy
	if pilot.has("guard"):
		SylveEncounter.add_barrels(self)
	# Passe 02 (08) : l'ennemi rituel (le dernier posé) est plus dur — pari volontaire du joueur.
	if _ritual_extra and not enemies.is_empty():
		var ex: Dictionary = enemies[enemies.size() - 1]
		ex["max_pv"] = int(round(float(ex["max_pv"]) * 1.35))
		ex["current_pv"] = int(ex["max_pv"])
		Combat.add_status(ex, "dmg_up", 999, 20.0)
	_refresh_board_markers()
	# Passe 02 (04) : règle de la salle de donjon, posée au démarrage de la salle.
	_apply_room_rules()


## Passe 02 (04) : règles de salle de donjon (Dungeons.ROOM_RULES) — mécaniques existantes
## uniquement, et seulement en donjon de Nation (fight_dungeon_room > 0). Rétro-compatible :
## salle sans règle (s1/s4) = comportement actuel.
func _apply_room_rules() -> void:
	if fight_dungeon_room <= 0:
		return
	var rule: Dictionary = Dungeons.room_rule(fight_dungeon_room)
	if rule.is_empty():
		return
	match String(rule.get("key", "")):
		"brume":
			for e: Dictionary in all_entities():
				for s: Dictionary in (e.get("spells", []) as Array):
					if int(s.get("range", 99)) < 99:
						s["range"] = maxi(1, int(s["range"]) - 1)
			message_requested.emit("🌫 Salle brumeuse : portée des sorts −1 dans cette salle.")
		"glisse":
			message_requested.emit("❄ Sol glissant : %d PM maximum pour tout le monde dans cette salle." % Dungeons.ROOM_GLIDE_PM)

## Boss de fin de cycle : le boss nommé du biome (ennemies.txt, lignes « Boss »).
## PV x3, attaques x1.5, +1 PA/PM, vole (comme un Dragonnet), régénère.
func _spawn_boss(pos: Vector2i, lvl: int) -> void:
	var enemies_data: Array = get_enemies_data()
	var boss_name: String = ProgressionManager.biome_boss(fight_biome)
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "" \
			and ProgressionManager.donjon_room(ProgressionManager.next_fight_number(active_save)) != "":
		boss_name = ProgressionManager.donjon_boss(active_save)
	# Conquête : l'assaut final du Donjon du Roi Squelette oppose le roi lui-même.
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest" \
			and String(active_save.get("conquest", {}).get("pending_city", "")) == "donjon_roi":
		boss_name = "Roi Squelette"
	# Conquête : la 4e bataille d'une forteresse de général oppose le général lui-même
	# (boss nommé du biome, kit du boss de Nation correspondant).
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest":
		var cq_city: String = String(active_save.get("conquest", {}).get("pending_city", ""))
		var cq_data: Dictionary = active_save.get("conquest", {})
		if cq_city != "" and ProgressionManager.conquest_siege_is_boss(cq_data, cq_city):
			var gname: String = ConquestSystem.general_boss_name(cq_data, cq_city)
			if gname != "":
				boss_name = gname
	## Type de base dont le boss reprend le kit et la skin : le nom complet est
	## « Boss Gobelin Roi » -> type de base « Gobelin » (2e mot).
	var base_type: String = String({"Gobelin Roi": "Gobelin", "Troll Géant": "Troll", "Dragon": "Dragonnet",
		"Squelette Seigneur": "Squelette", "Loup Alpha": "Loup", "Roi Squelette": "Squelette"}.get(boss_name, Nations.boss_base(boss_name) if Nations.boss_base(boss_name) != "" else "Dragonnet"))
	var info: Dictionary = _find_best_match(enemies_data, "Type", "Boss " + boss_name, "Niveau", lvl)
	if info.is_empty():
		# Aucune ligne boss au niveau du combat : prendre la ligne boss la plus proche
		# (première ligne de ce boss), sinon le type de base.
		for row: Dictionary in enemies_data:
			if String(row.get("Type", "")) == "Boss " + boss_name:
				info = row
				break
	if info.is_empty():
		info = _find_best_match(enemies_data, "Type", base_type, "Niveau", lvl)
	if info.is_empty():
		info = _find_best_match(enemies_data, "Type", base_type, "Niveau", 999)
	if info.is_empty():
		push_error("Boss '%s' introuvable dans ennemis.txt — boss remplacé par un Troll" % boss_name)
		info = _find_best_match(enemies_data, "Type", "Troll", "Niveau", lvl)
		base_type = "Troll"
		if info.is_empty():
			return
	var lscale: float = 1.0 + float(maxi(0, lvl - 10)) * ENEMY_LEVEL_SCALE
	var settings: Node = get_node_or_null("/root/GameSettings")
	var hp_mult: float = settings.enemy_hp_mult(active_save) if settings != null else 1.0
	var atk_mult: float = settings.enemy_attack_mult(active_save) if settings != null else 1.0
	var conquest_tactic: String = String(active_save.get("conquest", {}).get("pending_tactic", "none")) if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest" else "none"
	var hp_tactic_mult: float = 0.85 if conquest_tactic == "sabotage" else 1.0
	var atk_tactic_mult: float = 0.85 if conquest_tactic == "sabotage" else (0.90 if conquest_tactic == "supply" else 1.0)
	var pv: int = maxi(1, int(float(_csv_int(info, "PV", 120)) * ENEMY_HP_MULT * BOSS_HP_MULT * lscale * hp_mult * hp_tactic_mult))
	var atk: int = maxi(1, int(float(_csv_int(info, "Attaque", 20)) * ENEMY_ATK_MULT * BOSS_ATK_MULT * lscale * atk_mult * atk_tactic_mult))
	fight_enemies.append({"type": boss_name, "level": lvl, "boss": true})
	# V20 : le boss attitré du biome prend le nom et le portrait de la planche « Boss des Nations »
	var nation_boss: bool = boss_name == ProgressionManager.biome_boss(fight_biome) and Nations.boss_title(fight_biome) != ""
	var shown: String = Nations.boss_title(fight_biome) if nation_boss else boss_name
	var boss: Dictionary = _base_entity("☠ BOSS %s Lv%d" % [shown, lvl], "Enemy", "enemy", boss_name, lvl, pos)
	if nation_boss:
		boss["nation_boss"] = fight_biome
		fight_nation_boss = fight_biome
		boss["title"] = shown
	boss.merge({
		"max_pv": pv, "current_pv": pv,
		"force": atk, "intelligence": atk, "agility": atk / 2.0, "wisdom": 10,
		"defense": int(float(_csv_int(info, "Défense", 15)) * 1.5),
		"max_pa": _csv_int(info, "PA", 4) + 1, "current_pa": _csv_int(info, "PA", 4) + 1,
		"max_pm": _csv_int(info, "PM", 3) + 1, "current_pm": _csv_int(info, "PM", 3) + 1,
		"color": Color(0.9, 0.2, 0.1),
	}, true)
	boss["boss"] = true
	boss["spells"] = Combat.boss_spells(base_type, atk) + Combat.nation_boss_spells(boss_name, atk)
	boss["skin"] = base_type
	boss["fly"] = base_type == "Dragonnet"
	Combat.add_status(boss, "regen", 999, 8.0)
	# Kits spéciaux des boss nommés (Effets spéciaux de ennemis.txt)
	match boss_name:
		"Gobelin Roi":
			boss["fx"] = {"lifesteal": 5}
		"Loup Alpha":
			Combat.add_status(boss, "poison", 999, 10.0)
		"Troll Géant":
			boss["fx"] = {"mres": 50}
		"Dragon":
			boss["fx"] = {"mag_pct": 30}
		"Squelette Seigneur":
			boss["fx"] = {"crit": 20}
		"Roi Squelette":
			boss["fx"] = {"mres": 60, "lifesteal": 10}
			Combat.add_status(boss, "regen", 999, 15.0)
		"Golem Prismatique":
			boss["fx"] = {"mres": 50}
		"Crabe Titan":
			boss["fx"] = {"mres": 30}
			boss["defense"] = int(float(boss["defense"]) * 1.25)
		"Seigneur des Tempêtes":
			boss["fx"] = {"crit": 25}
			boss["fly"] = true
		"Seigneur de Lave":
			boss["fx"] = {"mag_pct": 30}
		"Liche des Brumes":
			boss["fx"] = {"lifesteal": 8}
		"Colosse d'Engrenages":
			boss["fx"] = {"phys_pct": 20}
			boss["defense"] = int(float(boss["defense"]) * 1.2)
		"Liche Éternelle":
			boss["fx"] = {"mres": 60, "lifesteal": 10}
			Combat.add_status(boss, "regen", 999, 12.0)
	if boss.get("nation_boss") == "Forêt" and fight_dungeon_room == Dungeons.ROOMS and active_save.get("campaign_mode") == "adventure":
		boss.tharok_phase = 1
		boss.spells = [
			Combat._mk("Balayage du sceptre",3,1,"%d dégâts en croix + repousse de 1 case [zone croix 1]" % atk),
			Combat._mk("Éclat de sève",2,4,"%d dégâts magiques [min 2]" % maxi(1,int(atk*0.68))),
			Combat._mk("Bois grondant",3,5,"%d dégâts en croix [zone croix 1] [annonce]" % atk)]
	enemies.append(boss)
	grid[pos.y][pos.x] = boss



func _stats_from_custom(m: Dictionary, classe: String) -> Dictionary:
	return {
		"max_pv": int(m.get("max_pv", 200)),
		"force": int(m.get("force", 10)),
		"intelligence": int(m.get("intelligence", 10)),
		"agility": int(m.get("agilite", m.get("agility", 10))),
		"wisdom": int(m.get("sagesse", m.get("wisdom", 10))),
		"defense": int(m.get("defense", 10)),
		"pa": int(m.get("pa", m.get("max_pa", 6))),
		"pm": int(m.get("pm", m.get("max_pm", 3))),
		"color": m.get("color", COLORS.get(classe, Color(1, 1, 1))),
	}


func _stats_from_csv(classes_data: Array, classe: String, level: int = DEFAULT_PLAYER_LEVEL) -> Dictionary:
	var ci: Dictionary = _find_best_match(classes_data, "Classe", classe, "Niveau", level)
	if ci.is_empty():
		return {}
	return {
		"max_pv": _csv_int(ci, "Vita (PV)", 60),
		"force": _csv_int(ci, "Force (CAC)", 10),
		"intelligence": _csv_int(ci, "Intelligence (Magie)", 10),
		"agility": _csv_int(ci, "Agilité (Vit. Atk)", 10),
		"wisdom": _csv_int(ci, "Sagesse (Précision)", 10),
		"defense": _csv_int(ci, "Défense", 10),
		"pa": _csv_int(ci, "PA", 5),
		"pm": _csv_int(ci, "PM", 3),
		"color": COLORS.get(classe, Color(1, 1, 1)),
	}


## Multiplicateur d'un bonus en % porté par les effets (fx) d'une entité : 1 + fx[key] / 100.
func _fx_mult(ent: Dictionary, key: String) -> float:
	var f: Variant = ent.get("fx", {})
	if typeof(f) != TYPE_DICTIONARY:
		return 1.0
	return 1.0 + float((f as Dictionary).get(key, 0)) / 100.0


func _build_spells(classe: String, level: int = DEFAULT_PLAYER_LEVEL) -> Array:
	var out: Array = []
	var spells_data: Array = get_spells_data()
	for pass_idx: int in range(2):
		var wanted: String = classe if pass_idx == 0 else "Druide"   # classe sans sorts → sorts de soutien
		for info: Dictionary in spells_data:
			if info.get("Classe", "") != wanted:
				continue
			var req_lvl: int = int(info.get("Niveau_requis", info.get("Niveau requis", "1")))
			if req_lvl > level:
				continue
			out.append({
				"name": info.get("Nom", "Sort"),
				"classe": classe,
				"cost_pa": int(info.get("Cout_PA", info.get("Coût PA", "1"))),
				"cost_pm": int(info.get("Cout_PM", info.get("Coût PM", "0"))),
				"range": int(info.get("Portee", info.get("Portée", "1"))),
				"effect": info.get("Effet", ""),
				"level_required": req_lvl,
				"spell_type": info.get("Type", "Attaque"),
				"Degats_physiques": int(info.get("Degats_physiques", "0")),
				"Degats_magiques": int(info.get("Degats_magiques", "0")),
				"Soins": int(info.get("Soins", "0")),
				"Resistance_physique": int(info.get("Resistance_physique", "0")),
				"Resistance_magique": int(info.get("Resistance_magique", "0")),
				"Debuff_physique": int(info.get("Debuff_physique", "0")),
				"Debuff_magique": int(info.get("Debuff_magique", "0")),
				"Buff_physique": int(info.get("Buff_physique", "0")),
				"Buff_magique": int(info.get("Buff_magique", "0")),
			})
		if not out.is_empty():
			break
	return out


func _find_best_match(data_array: Array, key_col: String, key_val: String,
		level_col: String, target_level: int) -> Dictionary:
	var best: Dictionary = {}
	var best_lvl: int = -1
	for row: Dictionary in data_array:
		if row.get(key_col, "") != key_val:
			continue
		var lvl: int = int(row.get(level_col, "0"))
		if lvl <= target_level and lvl > best_lvl:
			best = row
			best_lvl = lvl
	return best


func _csv_int(row: Dictionary, col: String, default_val: int) -> int:
	return int(row.get(col, str(default_val)))


# ═══════════════════════════════════════════════════════════════════════════
#  Accès aux équipes
# ═══════════════════════════════════════════════════════════════════════════

func all_entities() -> Array:
	var out: Array = []
	for arr: Array in [players, enemies, summons]:
		for e: Dictionary in arr:
			if is_alive(e):
				out.append(e)
	return out


func entities_of_team(team: String) -> Array:
	var out: Array = []
	for e: Dictionary in all_entities():
		if e["team"] == team:
			out.append(e)
	return out


func enemies_of(e: Dictionary) -> Array:
	return entities_of_team("enemy" if e["team"] == "player" else "player")


func summons_of(owner: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in summons:
		if is_alive(s) and int(s.get("owner", -1)) == int(owner["uid"]) and not bool(s.get("terrain", false)) and not bool(s.get("beacon", false)):
			out.append(s)
	return out


# ═══════════════════════════════════════════════════════════════════════════
#  Glyphes (V19) : zones posées au sol qui agissent 2 à 4 tours
# ═══════════════════════════════════════════════════════════════════════════

const GLYPH_MAX_PER_CASTER := 2
var _glyph_seq: int = 0


## Glyphes actifs d'un lanceur (du plus ancien au plus récent).
func glyphs_of(owner: Dictionary) -> Array:
	var out: Array = []
	for g: Dictionary in glyphs:
		if int(g["owner"]) == int(owner["uid"]):
			out.append(g)
	return out


func glyph_at(cell: Vector2i) -> Array:
	var out: Array = []
	for g: Dictionary in glyphs:
		if (g["cells"] as Array).has(cell):
			out.append(g)
	return out


## Sprite d'un piège posé (assets/sprites/summons) : mine, piège à ressort, sinon piège à loup.
static func trap_sprite(spell_name: String, mine: bool) -> String:
	if mine:
		return "mine"
	if spell_name.to_lower().contains("ressort"):
		return "piege_a_ressort"
	return "piege_loup"


func _resolve_glyph(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	var cells: Array[Vector2i] = []
	for c: Vector2i in Combat.zone_cells(cell, int(p["zone_r"]), String(p["zone_shape"]), grid_size):
		if not obstacles.has(c):
			cells.append(c)
	var mine: Array = glyphs_of(caster)
	while mine.size() >= GLYPH_MAX_PER_CASTER:
		glyphs.erase(mine[0])
		fx.emit("glyph_end", {"glyph": mine[0]})
		mine.remove_at(0)
	var snap: Dictionary = caster.duplicate(true)
	_glyph_seq += 1
	var g: Dictionary = {
		"id": _glyph_seq, "name": String(spell["name"]), "cells": cells, "team": String(caster["team"]), "owner": int(caster["uid"]),
		"turns": int(p["glyph_turns"]), "foes": p["glyph_foes"], "allies": p["glyph_allies"],
		"snap": snap, "last": {}, "center": cell,
		"element": SpellFx.element_for(String(spell["name"]), String(p["dtype"]), "glyph"),
	}
	glyphs.append(g)
	fx.emit("glyph_set", {"glyph": g, "caster": caster})
	# effet immédiat sur ceux qui se trouvent déjà dans la zone
	for e: Dictionary in all_entities():
		if is_alive(e) and cells.has(pos_of(e)):
			_glyph_apply(g, e)
	return "%s trace %s (%d tours)." % [caster["name"], spell["name"], int(g["turns"])]


## Applique les glyphes qui couvrent la case de `e` (une fois par créature et par tour de jeu).
func _glyph_tick(e: Dictionary) -> void:
	if glyphs.is_empty() or not is_alive(e) or bool(e.get("terrain", false)) or bool(e.get("beacon", false)):
		return
	var pos: Vector2i = pos_of(e)
	for g: Dictionary in glyphs.duplicate():
		if not is_alive(e):
			return
		if (g["cells"] as Array).has(pos):
			_glyph_apply(g, e)


func _glyph_apply(g: Dictionary, e: Dictionary) -> void:
	if bool(e.get("terrain", false)) or bool(e.get("beacon", false)) or not is_alive(e):
		return
	var uid: int = int(e["uid"])
	var last: Dictionary = g["last"]
	if int(last.get(uid, -1)) == turn_count:
		return
	last[uid] = turn_count
	var fx_def: Dictionary = g["allies"] if String(e["team"]) == String(g["team"]) else g["foes"]
	if fx_def.is_empty():
		return
	var owner: Dictionary = _entity_by_uid(int(g["owner"]))
	var src: Dictionary = owner if not owner.is_empty() else {}
	if int(fx_def["dmg"]) > 0:
		var r: Dictionary = Combat.calc_damage(g["snap"], e, float(fx_def["dmg"]), String(fx_def["dtype"]), 0.0, false, false, 0.0, _rng, "field")
		_apply_damage(src, e, int(r["dmg"]), String(fx_def["dtype"]), bool(r["crit"]), false, true)
	if int(fx_def.get("heal", 0)) > 0:
		_do_heal(src, e, int(fx_def["heal"]))
	if not is_alive(e):
		return
	# V488 : glyphe de purification — les alliés perdent leurs altérations en entrant dans la zone.
	if bool(fx_def.get("cure", false)) and String(e["team"]) == String(g["team"]):
		var purged: int = Combat.cure_negative(e)
		if purged > 0:
			fx.emit("status", {"target": e, "text": "Purifié", "color": Color(0.70, 1.0, 0.80)})
	for d: Dictionary in fx_def["dots"]:
		_apply_status(src, e, String(d["id"]), int(d["turns"]), float(d["value"]))
	for d2: Dictionary in fx_def["debuffs"]:
		_apply_status(src, e, String(d2["id"]), int(d2["turns"]), float(d2["value"]))
	for b: Dictionary in fx_def["buffs"]:
		_apply_status(src, e, String(b["id"]), int(b["turns"]), float(b["value"]))
	fx.emit("status", {"target": e, "text": "Glyphe", "color": SpellFx.colors(String(g["element"]))[0]})


func _entity_by_uid(uid: int) -> Dictionary:
	for x: Dictionary in all_entities():
		if int(x["uid"]) == uid and is_alive(x):
			return x
	return {}


## Fin du tour de `e` : ses glyphes vieillissent ; ceux dont le lanceur est mort disparaissent.
func _glyphs_expire(e: Dictionary) -> void:
	for g: Dictionary in glyphs.duplicate():
		var gone: bool = false
		if int(g["owner"]) == int(e["uid"]):
			g["turns"] = int(g["turns"]) - 1
			gone = int(g["turns"]) <= 0
		elif _entity_by_uid(int(g["owner"])).is_empty():
			gone = true
		if gone:
			glyphs.erase(g)
			fx.emit("glyph_end", {"glyph": g})
			message_requested.emit("%s s'efface." % g["name"])


## V73 : nombre max de constructions (piliers, murailles) d'un Géomancien sur le plateau.
const MAX_CONSTRUCTIONS: int = 3   # V76 : 4 → 3 (équilibrage : les constructions faisaient du Géomancien la classe dominante)

## Constructions distinctes (une muraille de 3 cases compte pour une) d'un Géomancien.
func constructions_of(owner: Dictionary) -> Array:
	var seen: Dictionary = {}
	for s: Dictionary in terrain_of(owner):
		if String(s.get("mech", "")) != "":
			continue
		seen[int(s.get("build", s.get("uid", -1)))] = true
	return seen.keys()


## Cases de terrain (piliers, murailles, failles, cristaux) posées par un Géomancien.
func terrain_of(owner: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in summons:
		if is_alive(s) and int(s.get("owner", -1)) == int(owner["uid"]) and bool(s.get("terrain", false)):
			out.append(s)
	return out


func hp_ratio(e: Dictionary) -> float:
	return float(e["current_pv"]) / maxf(1.0, float(e["max_pv"]))


# ═══════════════════════════════════════════════════════════════════════════
#  Déroulement du combat (initiative)
# ═══════════════════════════════════════════════════════════════════════════

## Statistiques du combat en cours (écran de victoire) : uid -> {name, classe, dmg, heal, kills, taken}
var combat_stats: Dictionary = {}
## Objectif annoncé pour ce combat (voir ProgressionManager.combat_objective) et suivi du chef
var fight_objective: Dictionary = {}
var _chief_uid: int = -1
## V480 : objectif « tenir la rune » — case à tenir et état (perdue dès un round sans héros dessus).
var objective_cell: Vector2i = Vector2i(-1, -1)
var _rune_lost: bool = false
var _first_kill_uid: int = -1
## Passe 02 (03) : objectif de victoire alternatif du combat en cours ({} = élimination de tous les
## ennemis, rétro-compatible). Posé pendant la préparation (TeamSelection), jamais sauvegardé :
## {kind: "survive"|"protect"|"hold", rounds: int, uid: int}. Il change la condition de fin,
## pas les calculs du moteur.
var combat_goal: Dictionary = {}
var _goal_hold: int = 0          # rounds consécutifs où la rune est tenue (objectif « hold »)
var _protect_uid: int = -1       # héros à protéger (objectif « protect »)


## Passe 02 (03) : choisit l'objectif de victoire du prochain combat (préparation) ;
## {} (ou kind inconnu) revient à l'élimination classique.
func set_combat_goal(goal: Dictionary) -> void:
	var kind: String = String(goal.get("kind", ""))
	combat_goal = {} if not kind in ["survive", "protect", "hold"] else goal.duplicate()


func clear_combat_goal() -> void:
	combat_goal = {}


## Héros (ou entité) à qui attribuer une action : une invocation compte pour son invocateur.
func _stat_owner(e: Dictionary) -> Dictionary:
	if e.is_empty():
		return {}
	if String(e.get("entity_type", "")) == "Summon" and int(e.get("owner", -1)) >= 0:
		for p: Dictionary in players:
			if int(p["uid"]) == int(e["owner"]):
				return p
	return e


func _stat(e: Dictionary) -> Dictionary:
	var o: Dictionary = _stat_owner(e)
	if o.is_empty():
		return {}
	var uid: int = int(o.get("uid", -1))
	if not combat_stats.has(uid):
		combat_stats[uid] = {"name": String(o.get("name", "?")), "classe": String(o.get("classe", "")),
			"team": String(o.get("team", "")), "dmg": 0, "heal": 0, "kills": 0, "taken": 0}
	return combat_stats[uid]


## V18 : objectif du combat (annoncé), chef désigné, synergies de classes appliquées.
func _setup_objective_and_synergies() -> void:
	fight_objective = ProgressionManager.combat_objective(active_save) if not active_save.is_empty() else {}
	var chief: Dictionary = {}
	for en: Dictionary in enemies:
		if chief.is_empty() or int(en.get("max_pv", 0)) > int(chief.get("max_pv", 0)):
			chief = en
	if not chief.is_empty():
		_chief_uid = int(chief["uid"])
		# V479 : le chef rayonne sur ses troupes (aura), signalé par le statut « Chef ».
		Combat.add_status(chief, "chief", 999, 0.0)
		message_requested.emit("☗ %s mène ses troupes : +15 %% de dégâts et −10 %% de dégâts subis dans un rayon de %d cases." % [String(chief.get("name", "?")), StatEffects.CHIEF_AURA_RANGE])
	objective_cell = Vector2i(-1, -1)
	_rune_lost = false
	if not fight_objective.is_empty() and String(fight_objective["kind"]) == "hold":
		objective_cell = _pick_rune_cell()
		message_requested.emit("◆ Objectif : tenir la rune dorée (marquée au sol) à chaque fin de round, à partir du round 3.")
	if not fight_objective.is_empty():
		var lab: String = String(fight_objective["label"])
		if String(fight_objective["kind"]) == "chief" and not chief.is_empty():
			lab = "Vaincre en premier le chef : %s" % String(chief.get("name", "?"))
			Combat.add_status(chief, "chief", 99, 0.0)
		message_requested.emit("◆ Objectif : %s (%s)" % [lab, String(fight_objective.get("reward_text", ""))])
	# Passe 02 (03) : objectif de victoire alternatif (survivre / protéger / tenir), s'il est posé.
	_setup_combat_goal()
	var classes: Array = []
	for p: Dictionary in players:
		classes.append(String(p.get("classe", "")))
	for sy: Dictionary in ProgressionManager.active_synergies(classes):
		for p2: Dictionary in players:
			Combat.add_status(p2, String(sy["status"]), 99, float(sy["value"]))
		message_requested.emit("✦ Synergie %s (%s) : %s" % [sy["name"], sy["pair"], sy["desc"]])
	# V42 : synergies de trio (bonus plus puissant à 3 classes)
	for sy: Dictionary in ProgressionManager.active_synergy_trios(classes):
		for p2: Dictionary in players:
			Combat.add_status(p2, String(sy["status"]), 99, float(sy["value"]))
		message_requested.emit("✦✦ Synergie %s (%s) : %s" % [sy["name"], sy["trio"], sy["desc"]])


## État en direct des objectifs du combat (panneau du mode Tactique) :
## [{icon, label, reward, state: "ok" | "ko" | "pending" | "bonus", detail}]
## Limite de tours d'un défi « rapide » du combat en cours (0 s'il n'y en a pas).
func turn_limit() -> int:
	if String(fight_objective.get("kind", "")) == "swift":
		return ProgressionManager.OBJECTIVE_SWIFT_TURNS
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest":
		var city: String = String(active_save.get("conquest", {}).get("pending_city", ""))
		var cc: Dictionary = ProgressionManager.conquest_challenge_for(active_save, city)
		if String(cc.get("kind", "")) == "swift":
			return ProgressionManager.CONQUEST_SWIFT_TURNS
	return 0


func objectives_status() -> Array:
	var out: Array = []
	var deaths: int = 0
	var heal_total: int = 0
	var hit: int = 0
	deaths = graveyard.size()
	for p: Dictionary in players:
		if not is_alive(p):
			deaths += 1
		var stp: Dictionary = combat_stats.get(int(p["uid"]), {})
		heal_total += int(stp.get("heal", 0))
		if int(stp.get("dmg", 0)) > 0:
			hit += 1
	# Passe 02 (03) : l'objectif de victoire alternatif s'affiche en tête du panneau.
	if not combat_goal.is_empty():
		var g: Dictionary = {"icon": "⚑", "label": "", "reward": "Victoire", "state": "pending", "detail": ""}
		match String(combat_goal.get("kind", "")):
			"survive":
				var n: int = maxi(1, int(combat_goal.get("rounds", GOAL_SURVIVE_ROUNDS)))
				g["label"] = "Survivre %d rounds à l'assaut" % n
				g["detail"] = "round %d / %d" % [clampi(turn_count - 1, 0, n), n]
			"protect":
				var prot: Dictionary = _entity_by_uid(_protect_uid)
				g["label"] = "Protéger %s" % String(prot.get("name", "?"))
				g["state"] = "ok" if (not prot.is_empty() and is_alive(prot)) else "ko"
				g["detail"] = "en vie" if g["state"] == "ok" else "tombé"
			"hold":
				var n2: int = maxi(1, int(combat_goal.get("rounds", GOAL_HOLD_ROUNDS)))
				g["label"] = "Tenir la rune dorée %d rounds de suite" % n2
				g["detail"] = "%d / %d" % [mini(_goal_hold, n2), n2]
		out.append(g)
	if not fight_objective.is_empty():
		var o: Dictionary = {"icon": "◆", "label": String(fight_objective.get("label", "")), "reward": String(fight_objective.get("reward_text", "")), "state": "pending", "detail": ""}
		match String(fight_objective.get("kind", "")):
			"swift":
				var lim: int = ProgressionManager.OBJECTIVE_SWIFT_TURNS
				o["state"] = "ko" if turn_count > lim else "pending"
				o["detail"] = "tour %d / %d" % [mini(turn_count, lim), lim]
			"flawless":
				o["state"] = "ko" if deaths > 0 else "pending"
			"chief":
				var ch_name: String = ""
				var ch: Dictionary = _entity_by_uid(_chief_uid)
				if not ch.is_empty():
					ch_name = String(ch.get("name", ""))
					o["label"] = "Vaincre en premier le chef : %s" % ch_name
				if _first_kill_uid >= 0:
					o["state"] = "ok" if _first_kill_uid == _chief_uid else "ko"
			"no_heal":
				o["state"] = "ko" if heal_total > 0 else "pending"
			"all_hit":
				o["state"] = "ok" if hit >= players.size() and players.size() > 0 else "pending"
				o["detail"] = "%d / %d héros" % [hit, players.size()]
			"hold":
				o["state"] = "ko" if _rune_lost else ("ok" if _rune_held() else "pending")
				o["detail"] = "rune dorée : %s" % ("tenue" if _rune_held() else "libre")
		out.append(o)
	if not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "conquest":
		var city: String = String(active_save.get("conquest", {}).get("pending_city", ""))
		var cc: Dictionary = ProgressionManager.conquest_challenge_for(active_save, city)
		if not cc.is_empty():
			var parts: PackedStringArray = ["+%d or" % int(cc.get("gold", 0))]
			for r: String in cc.get("resources", {}).keys():
				parts.append("+%d %s" % [int(cc["resources"][r]), r])
			var c2: Dictionary = {"icon": "◆", "label": "Défi : " + String(cc.get("label", "")), "reward": " · ".join(parts), "state": "pending", "detail": ""}
			match String(cc.get("kind", "")):
				"swift":
					var lim2: int = ProgressionManager.CONQUEST_SWIFT_TURNS
					c2["state"] = "ko" if turn_count > lim2 else "pending"
					c2["detail"] = "tour %d / %d" % [mini(turn_count, lim2), lim2]
				"flawless":
					c2["state"] = "ko" if deaths > 0 else "pending"
				"class":
					var has_cls: bool = false
					for p2: Dictionary in players:
						if String(p2.get("classe", "")) == String(cc.get("class", "")):
							has_cls = true
					c2["state"] = "ok" if has_cls else "ko"
			out.append(c2)
	var classes: Array = []
	for p3: Dictionary in players:
		classes.append(String(p3.get("classe", "")))
	for sy: Dictionary in ProgressionManager.active_synergies(classes):
		out.append({"icon": "✦", "label": "Synergie %s" % String(sy["name"]), "reward": String(sy["desc"]), "state": "bonus", "detail": ""})
	for sy2: Dictionary in ProgressionManager.active_synergy_trios(classes):
		out.append({"icon": "✦✦", "label": "Synergie %s" % String(sy2["name"]), "reward": String(sy2["desc"]), "state": "bonus", "detail": ""})
	return out


func start_battle() -> void:
	_epoch += 1
	combat_stats = {}
	_first_kill_uid = -1
	_chief_uid = -1
	turn_count = 1
	_last_banner_round = 0
	_turn_index = -1
	active_entity = {}
	# ISO peut déplacer les équipes après init_entities() (placement manuel
	# et automatique). Le même recalcul garantit des conditions fiables
	# dès le tout premier tour dans les deux présentations.
	_refresh_board_markers()
	turn_order = all_entities()
	for e: Dictionary in turn_order:
		# V478 : l'initiative vient de la Sagesse (tempo) et de la moitié de l'Agilité.
		e["init"] = Combat.initiative(e) + _rng.randf_range(-StatEffects.INIT_RANDOM, StatEffects.INIT_RANDOM)
		e["waited_round"] = -1
	# Bestiaire (V18) : chaque ennemi présent est inscrit
	if not active_save.is_empty():
		for en: Dictionary in enemies:
			Achievements.bestiary_seen(active_save, en, fight_biome)
	turn_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["init"] > b["init"])
	message_requested.emit("Le combat commence !")
	_setup_objective_and_synergies()
	# Passe 02 (08) : consommables équipés — l'effet se lance et se débite une fois par combat.
	_apply_consumables()
	board_events = not active_save.is_empty() and String(active_save.get("campaign_mode", "")) == "adventure"
	var greeting := "Combat !"
	for enemy: Dictionary in enemies:
		if enemy.has("tharok_phase"):
			greeting = "Tharok · Gardien de la Sylve"
			Music.play("combat_forest")
			message_requested.emit("Évitez les croix du sceptre. À 65 % de vie, les racines s'éveillent.")
			break
	fx.emit("banner", {"text": greeting})
	BiomeEffects.setup(fight_biome, turn_order)
	var biome_txt: String = BiomeEffects.describe(fight_biome)
	if biome_txt != "":
		message_requested.emit("✦ " + biome_txt)
	advance_turn()


## V478 : « Attendre » possible ? Il faut être l'unité active, ne pas avoir déjà attendu ce round,
## et qu'une unité vivante joue après soi dans la frise.
func can_wait() -> bool:
	if game_over or active_entity.is_empty():
		return false
	var e: Dictionary = active_entity
	if int(e.get("waited_round", -1)) == turn_count:
		return false
	var idx: int = _turn_index
	if idx < 0 or idx >= turn_order.size() or int(turn_order[idx].get("uid", -1)) != int(e.get("uid", -2)):
		return false
	for k: int in range(idx + 1, turn_order.size()):
		if is_alive(turn_order[k]):
			return true
	return false


## V478 : le combattant actif cède sa place à la prochaine unité vivante de la frise. Son tour revient
## juste après elle, avec ses PA/PM intacts : c'est le levier « laisse l'ennemi s'avancer ».
func wait_turn() -> bool:
	if not can_wait() or _grid_busy():
		return false
	var e: Dictionary = active_entity
	var idx: int = _turn_index
	var nxt: int = -1
	for k: int in range(idx + 1, turn_order.size()):
		if is_alive(turn_order[k]):
			nxt = k
			break
	if nxt < 0:
		return false
	e["waited_round"] = turn_count
	turn_order[idx] = turn_order[nxt]
	turn_order[nxt] = e
	_stop_turn_timer()
	active_entity = {}
	message_requested.emit("%s attend son heure." % e["name"])
	fx.emit("status", {"target": e, "text": "Attend", "color": Color(0.78, 0.86, 1.0), "good": true})
	_turn_index = idx - 1
	state_changed.emit()
	advance_turn()
	return true


func advance_turn() -> void:
	if game_over:
		return
	var guard: int = 0
	while guard < 64:
		guard += 1
		if turn_order.is_empty():
			return
		_turn_index += 1
		if _turn_index >= turn_order.size():
			_turn_index = 0
			turn_count += 1
			_round_events()
		var e: Dictionary = turn_order[_turn_index]
		if is_alive(e):
			_begin_turn(e)
			return


func _begin_turn(e: Dictionary) -> void:
	active_entity = e
	# V43 : le chrono ne concerne que les tours jouables (voir plus bas) ; on repart de zéro
	_stop_turn_timer()
	for x: Dictionary in all_entities():
		x["is_active"] = (int(x["uid"]) == int(e["uid"]))
	e["casts"] = {}
	e["chain"] = 0
	e["swapped"] = false
	e["elan"] = 0   # V561 : cases parcourues ce tour (élan du Champion)
	# Passifs (déc. 2026) : état du tour
	e["_concentre"] = bool(e.get("_concentre_next", false))
	e["_concentre_next"] = false
	e["_garde"] = false
	e["_ferveur_used"] = false
	e.erase("_pack_used")
	e.erase("_pine_used")
	e["_start_pos"] = pos_of(e)
	e["_mastery_hit_used"] = false
	e["_mastery_heal_used"] = false
	e.erase("_solo_guard_used")
	e.erase("_readable_attack")
	if int(e.get("_last_strike_round", -2)) < turn_count - 1:
		e.erase("_last_strike")
	e["_mastery_feedback_chain"] = -1
	if String(e["team"]) == "enemy" and turn_count > ENRAGE_AFTER_TURN:
		Combat.add_status(e, "dmg_up", 2, 10.0 * float(turn_count - ENRAGE_AFTER_TURN))

	var pa: int = int(e["max_pa"]) + int(Combat.status_value(e, "pa_up")) - int(Combat.status_value(e, "curse"))
	var pm: int = int(e["max_pm"]) + int(Combat.status_value(e, "pm_up")) - int(Combat.status_value(e, "slow")) \
			+ BiomeEffects.pm_bonus(fight_biome, turn_count)
	# Passe 02 (04) : salle 3 « sol glissant » — PM plafonnés pour tout le monde (summons inclus).
	if fight_dungeon_room == 3:
		pm = mini(pm, Dungeons.ROOM_GLIDE_PM)
	if turn_count != _last_banner_round:
		_last_banner_round = turn_count
		var rb: String = BiomeEffects.round_banner(fight_biome, turn_count)
		if rb != "":
			message_requested.emit("🌊 " + rb)
	# règles dynamiques : les monstres sont plus mobiles (ils poursuivent, contournent, prennent à revers)
	if dynamic_rules and not e.has("sylve_role") and String(e["team"]) == "enemy" and not bool(e.get("terrain", false)):
		pm += 2 if String(e.get("classe", "")) == "Loup" else 1   # les loups rôdent et contournent
	if Passives.has(e, "pas_cadence") and turn_count % 2 == 1:
		pm += 1
	if Combat.has_status(e, "root"):
		pm = 0
	e["current_pa"] = maxi(0, pa)
	e["current_pm"] = maxi(0, pm)

	# Effets de début de tour : dégâts sur la durée, régénération
	for s: Dictionary in e["statuses"].duplicate():
		match String(s["id"]):
			"poison", "bleed", "burn":
				var info: Dictionary = Combat.status_info(String(s["id"]))
				_apply_damage({}, e, int(s["value"]), "dot", false, false, true)
				fx.emit("status", {"target": e, "text": info["label"], "color": info["color"]})
			"regen":
				_do_heal({}, e, int(s["value"]))
	_glyph_tick(e)
	_barrier_shock_at_turn_start(e)
	e.erase("charge_spent")
	_resolve_dangers(e)
	_check_deaths()
	if is_alive(e) and not game_over and e.has("roots_due"):
		_announce_roots(e)
	if not is_alive(e) or game_over:
		active_entity = {}
		_end_turn_later(0.6)
		return

	var stunned: bool = Combat.has_status(e, "stun")
	if stunned:
		e["current_pa"] = 0
		e["current_pm"] = 0

	selected_spell = null
	selected_entity = e
	var controllable: bool = (e["entity_type"] == "Player") and not auto_mode
	current_turn = 0 if controllable else 1
	# Tours de l'ordinateur accélérés selon le réglage « Vitesse des tours ennemis »
	SlowMo.set_base(1.0 if controllable else GameSettings.combat_speed_mult())
	if e["entity_type"] == "Player":
		current_player_index = maxi(0, players.find(e))

	fx.emit("turn", {"entity": e})
	turn_started.emit(e)
	turn_changed.emit(current_turn)
	if e["entity_type"] == "Player":
		player_changed.emit(current_player_index)
	entity_selected.emit(e)
	spell_selected.emit(null)
	_refresh_grid()
	state_changed.emit()

	if stunned:
		message_requested.emit("%s est étourdi et passe son tour !" % e["name"])
		_end_turn_later(1.1)
	elif not controllable:
		ai_turn_requested.emit(e)
	else:
		if solo_guard_available(e, e) and not e.has("_solo_guard_hint"):
			e["_solo_guard_hint"] = true
			message_requested.emit("Heal solo · À 65 %% de PV ou moins, un soin direct sur vous donne +%d %% de défense physique et magique pour un tour." % SOLO_GUARD)
		# V43 : chrono de tour, uniquement pour un héros contrôlé par le joueur
		_start_turn_timer()


func _end_turn_later(delay: float) -> void:
	var ep: int = _epoch
	await get_tree().create_timer(delay).timeout
	if ep != _epoch or game_over:
		return
	if active_entity.is_empty():
		advance_turn()
	else:
		end_current_turn()


## Bouton « Fin du tour » (compatibilité : ancien nom)
func next_player() -> void:
	if game_over or current_turn != 0 or _grid_busy():
		return
	end_current_turn()


func end_current_turn() -> void:
	if game_over or active_entity.is_empty():
		return
	# V42 : annule le timer de tour (le joueur a fini avant la limite)
	_stop_turn_timer()
	var e: Dictionary = active_entity
	if e.get("sylve_role") == "wolf" and SylveEncounter.partner(self, "wolf", e).is_empty():
		e.regrouped = true
	_passives_end_turn(e)
	var bdmg: int = BiomeEffects.end_turn_damage(fight_biome, e)
	if bdmg > 0:
		_apply_damage({}, e, bdmg, "dot", false, false, true)
		fx.emit("status", {"target": e, "text": "Chaleur", "color": Color(1.0, 0.5, 0.2)})
	var kept: Array = []
	for s: Dictionary in e["statuses"]:
		s["turns"] = int(s["turns"]) - 1
		if int(s["turns"]) > 0:
			kept.append(s)
	e["statuses"] = kept
	e["casts"] = {}
	# Enchaînement : finir son tour après au moins 3 sorts lancés → +1 PM au tour suivant
	if int(e.get("chain", 0)) >= 3:
		Combat.add_status(e, "pm_up", 1, 1.0)
		message_requested.emit("✦ Enchaînement x%d : %s gagne +1 PM au prochain tour !" % [int(e["chain"]), e["name"]])
		fx.emit("status", {"target": e, "text": "Enchaînement x%d" % int(e["chain"]), "color": Color(1.0, 0.85, 0.30), "good": true})
	e["is_active"] = false
	if int(e.get("lifetime", -1)) > 0:
		e["lifetime"] = int(e["lifetime"]) - 1
		if int(e["lifetime"]) == 0:
			e["current_pv"] = 0
			message_requested.emit("%s disparaît." % e["name"])
	_tower_attacks(e)
	for tp: Dictionary in terrain_of(e):
		# Constructions et mécanismes sont permanents (lifetime -1) : seuls un ennemi ou un rappel les retirent.
		if int(tp.get("lifetime", -1)) > 0:
			tp["lifetime"] = int(tp["lifetime"]) - 1
			if int(tp["lifetime"]) <= 0:
				if String(tp.get("mech", "")) == "bomb":
					_mech_explode(e, tp)
				tp["current_pv"] = 0
				message_requested.emit("%s s'effrite." % tp["name"] if String(tp.get("mech", "")) == "" else "%s disparaît." % tp["name"])
				continue
		if tp.has("bomb_level") and is_alive(tp):
			_bomb_level_up(tp, e)
		# V110 : couplage permanent — link_turns n'est plus décrémenté en fin de tour.
	_glyphs_expire(e)
	active_entity = {}
	selected_spell = null
	spell_selected.emit(null)
	var ep: int = _epoch
	_check_deaths()
	state_changed.emit()
	await get_tree().create_timer(0.2).timeout
	if ep != _epoch or game_over:
		return
	advance_turn()


# ═══════════════════════════════════════════════════════
#  V42 : Timer de tour (10s par défaut, configurable)
# ═══════════════════════════════════════════════════════

## Démarre le chrono du tour (héros contrôlé par le joueur uniquement).
## V43 : le décompte se fait dans _process (plus de coroutine) — la jauge bouge enfin,
## il se met en pause pendant les animations (le joueur n'est pas pénalisé par les effets)
## et il avertit à 5 s de la fin.
func _start_turn_timer() -> void:
	_stop_turn_timer()
	var dur: float = GameSettings.turn_timer_seconds()
	if dur <= 0.0 or game_over or active_entity.is_empty():
		turn_timer_duration = 0.0
		return
	turn_timer_duration = dur
	turn_timer_remaining = dur
	_turn_timer_epoch = _epoch
	_turn_timer_warned = false


## Arrête le chrono du tour en cours.
func _stop_turn_timer() -> void:
	_turn_timer_epoch = -1
	_turn_timer_warned = false
	turn_timer_remaining = 0.0
	turn_timer_duration = 0.0


## Avance le chrono de `delta` secondes (temps réel). Retourne true si le temps est écoulé.
func tick_turn_timer(delta: float) -> bool:
	if turn_timer_duration <= 0.0 or _turn_timer_epoch != _epoch or game_over or active_entity.is_empty():
		return false
	if current_turn != 0:
		return false
	turn_timer_remaining = maxf(0.0, turn_timer_remaining - delta)
	if turn_timer_remaining <= TURN_TIMER_WARN and not _turn_timer_warned and turn_timer_remaining > 0.0:
		_turn_timer_warned = true
		Sfx.play("timer")
	return turn_timer_remaining <= 0.0


func _on_turn_timer_expired() -> void:
	Sfx.play("timer")
	message_requested.emit("⏱ %s n'a pas joué — tour terminé !" % String(active_entity.get("name", "?")))
	fx.emit("timer_expired", {"entity": active_entity})
	_stop_turn_timer()
	end_current_turn()


func _process(delta: float) -> void:
	if turn_timer_duration <= 0.0 or active_entity.is_empty() or game_over:
		return
	# Pause pendant les animations de sort / déplacement ; temps réel même si time_scale != 1
	var busy: bool = _grid_busy()
	if not busy:
		if tick_turn_timer(delta / maxf(0.01, Engine.time_scale)):
			_on_turn_timer_expired()
			return
	# V162 : avant, « state_changed » partait à CHAQUE image pendant le chrono : recalcul de la portée, redessin des ~100 cases,
	# des cartes de sorts, de la frise et du panneau. On ne le relance plus que lorsque les animations se terminent ;
	# le chrono, lui, ne redessine que son panneau (turn_timer_ticked).
	if _was_busy and not busy:
		state_changed.emit()
	_was_busy = busy
	turn_timer_ticked.emit()


func set_auto(value: bool) -> void:
	auto_mode = value
	message_requested.emit("Combat automatique : %s" % ("activé" if value else "désactivé"))
	if value and current_turn == 0 and not active_entity.is_empty() and not game_over:
		current_turn = 1
		turn_changed.emit(current_turn)
		ai_turn_requested.emit(active_entity)
	state_changed.emit()


func attach_presentation(grid: Node, hud: Node) -> void:
	_presentation.attach(grid, hud)

func detach_presentation(grid: Node) -> void:
	_presentation.detach(grid)

func _grid_busy() -> bool:
	return _presentation.busy()


func can_player_act() -> bool:
	return not game_over and current_turn == 0 and not active_entity.is_empty() and not _grid_busy()


## V484 : pivoter d'un quart de tour. La première orientation (aucune direction encore) est offerte,
## chaque quart suivant coûte StatEffects.ROTATE_PM : tourner le dos à un ennemi n'est plus gratuit.
func pivot_unit(e: Dictionary) -> bool:
	if not is_alive(e) or game_over or bool(e.get("terrain", false)) or bool(e.get("beacon", false)):
		return false
	var cw: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var cur: Vector2i = e.get("facing", Vector2i.ZERO)
	var idx: int = cw.find(cur)
	# V494 : une orientation hors des quatre quarts (diagonale héritée d'une poussée) est traitée comme
	# une première orientation : gratuite, et on repart de l'est au lieu de tourner au hasard.
	var cost: int = StatEffects.ROTATE_PM if idx >= 0 else 0
	if cost > 0 and int(e.get("current_pm", 0)) < cost:
		if String(e.get("team", "")) == "player":
			message_requested.emit("%s n'a plus de PM pour pivoter." % String(e.get("name", "L'unité")))
		return false
	e.erase("aim_dir")
	e["facing"] = cw[(idx + 1) % cw.size()]
	if cost > 0:
		e["current_pm"] = int(e["current_pm"]) - cost
	fx.emit("status", {"target": e, "text": "Pivote", "color": Color(0.72, 0.90, 1.0)})
	_refresh_board_markers()
	state_changed.emit()
	return true


## Pivot demandé par le joueur sur l'unité active (bouton PIVOTER / touche R).
## V494 : on ne dépend plus de can_player_act() (donc plus de la file d'effets) — un clic juste après
## un déplacement était sinon ignoré sans rien dire. Seul compte le tour du joueur.
func pivot_active() -> bool:
	if game_over or active_entity.is_empty() or String(active_entity["team"]) != "player":
		return false
	return pivot_unit(active_entity)


## Le bouton PIVOTER est-il utilisable ?
func can_pivot() -> bool:
	if active_entity.is_empty() or String(active_entity["team"]) != "player" or not can_player_act():
		return false
	var cur: Vector2i = active_entity.get("facing", Vector2i.ZERO)
	return cur == Vector2i.ZERO or int(active_entity.get("current_pm", 0)) >= StatEffects.ROTATE_PM


# ═══════════════════════════════════════════════════════════════════════════
#  Déplacement
# ═══════════════════════════════════════════════════════════════════════════

## BFS : renvoie {"cost": {pos: n}, "prev": {pos: pos}}. max_cost < 0 → PM courants.
func compute_reach(e: Dictionary, max_cost: int = -1) -> Dictionary:
	var limit: int = int(e["current_pm"]) if max_cost < 0 else max_cost
	var start: Vector2i = pos_of(e)
	var cost: Dictionary = {start: 0}
	var prev: Dictionary = {}
	var queue: Array[Vector2i] = [start]
	var flies: bool = bool(e.get("fly", false))
	# V477 : la zone de contrôle (un ennemi au contact) coûte des PM dans les deux modes de combat.
	var tackle: bool = not flies
	var foes: Array[Vector2i] = []
	if tackle:
		for f: Dictionary in enemies_of(e):
			if is_alive(f) and not bool(f.get("terrain", false)) and not bool(f.get("beacon", false)):
				foes.append(pos_of(f))
	while not queue.is_empty():
		# coûts variables (tacle) : on développe toujours la case la moins chère
		var bi: int = 0
		if tackle:
			for qi: int in range(1, queue.size()):
				if int(cost[queue[qi]]) < int(cost[queue[bi]]):
					bi = qi
		var cur: Vector2i = queue[bi]
		queue.remove_at(bi)
		if int(cost[cur]) >= limit:
			continue
		var step: int = 1
		if tackle:
			var adj: int = 0
			for fp: Vector2i in foes:
				if absi(fp.x - cur.x) + absi(fp.y - cur.y) == 1:
					adj += 1
			step += mini(adj, TACKLE_MAX)
		for d: Vector2i in Combat.DIRS:
			var n: Vector2i = cur + d
			if not _in_bounds(n) or grid[n.y][n.x] != null:
				continue
			if obstacles.has(n) and (not flies or String(obstacles[n]) == "void"):
				continue
			var nc: int = int(cost[cur]) + step + terrain_move_extra(n)
			if nc > limit or (cost.has(n) and int(cost[n]) <= nc):
				continue
			cost[n] = nc
			prev[n] = cur
			queue.append(n)
	return {"cost": cost, "prev": prev}


## PM de tacle pour quitter la case [c] : +1 par ennemi au contact (plafonné par TACKLE_MAX).
## Zone de contrôle permanente depuis la V477, dans les deux modes de combat.
func tackle_at(e: Dictionary, c: Vector2i) -> int:
	if bool(e.get("fly", false)):
		return 0
	var adj: int = 0
	for f: Dictionary in enemies_of(e):
		if is_alive(f) and not bool(f.get("terrain", false)) and not bool(f.get("beacon", false)) \
				and Combat.manhattan(pos_of(f), c) == 1:
			adj += 1
	return mini(adj, TACKLE_MAX)


## Zones préparées par l'autre camp qui couvrent [c] (danger pour une créature de [team]).
func danger_at(c: Vector2i, team: String) -> bool:
	for dz: Dictionary in dangers:
		if String(dz["team"]) != team and (dz["cells"] as Array).has(c):
			return true
	return false


## Un monstre prépare une attaque de zone (3 × 3 autour de [center]) : elle frappe au début de son prochain
## tour tout adversaire resté dedans. Les joueurs voient la zone et ont un tour pour en sortir.
func prepare_danger(owner: Dictionary, center: Vector2i, radius: int = 1, dtype: String = "phys", interruptible: bool = false) -> void:
	var cells: Array[Vector2i] = []
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var c: Vector2i = center + Vector2i(dx, dy)
			if _in_bounds(c) and String(obstacles.get(c, "")) == "":
				cells.append(c)
	var base: float = float(owner.get("force", owner.get("atk", 10))) * DANGER_MULT
	dangers.append({"owner": int(owner["uid"]), "team": String(owner["team"]), "cells": cells, "base": base,
		"name": String(owner["name"]), "dtype": dtype, "interruptible": interruptible})
	if interruptible:
		message_requested.emit("⚠ Sortez de la zone rouge ou étourdissez %s !" % owner["name"])
	else:
		message_requested.emit("⚠ %s prépare une attaque : sortez de la zone rouge !" % owner["name"])
	fx.emit("status", {"target": owner, "text": "Prépare…", "color": Color(1.0, 0.35, 0.25)})
	state_changed.emit()


func prepare_fissure(owner: Dictionary, zone: Rect2i) -> void:
	var cells: Array[Vector2i] = []
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			var cell := Vector2i(x, y)
			if _in_bounds(cell) and not obstacles.has(cell):
				cells.append(cell)
	if cells.is_empty():
		return
	owner.erase("fissure_due")
	owner.danger_cd = 1
	dangers.append({"owner": owner.uid, "team": owner.team, "cells": cells, "dtype": "mag",
		"base": float(owner.get("force", 10)) * DANGER_MULT, "name": "Faille de braise",
		"interruptible": true, "ember_line": true})
	message_requested.emit("Faille de braise ! Quittez la ligne rouge avant le prochain tour du Gardien pour affaiblir sa défense, ou étourdissez-le.")
	fx.emit("status", {"target": owner, "text": "Faille de braise", "color": Color("#ff914d")})
	state_changed.emit()


## V484 : sort marqué [annonce] — la zone visée est peinte en rouge (comme les zones préparées) et
## frappe au début du prochain tour du lanceur : la cible a un tour pour en sortir.
func _announce_spell(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	if spell.get("boar_charge", false):
		return SylveEncounter.announce(self, caster, cell, spell)
	var cells: Array[Vector2i] = get_aoe_cells(caster, spell, cell)
	if cells.is_empty():
		cells.append(cell)
	var base: float = float(p["dmg"])
	if p["needs_summon"]:
		base = float(p["summon_dmg_base"]) + float(caster["level"]) * 0.5 * float(p["summon_dmg_lvl"])
	dangers.append({"owner": int(caster["uid"]), "team": String(caster["team"]), "cells": cells,
		"base": base * DANGER_MULT, "name": String(caster["name"]), "dtype": String(p["dtype"]),
		"label": String(spell["name"])})
	fx.emit("status", {"target": caster, "text": "Prépare…", "color": Color(1.0, 0.35, 0.25)})
	state_changed.emit()
	return "%s annonce %s : la zone rouge frappe à son prochain tour !" % [caster["name"], String(spell["name"])]


## Début de tour du lanceur : ses zones préparées frappent.
func _resolve_dangers(e: Dictionary) -> void:
	if dangers.is_empty():
		return
	var kept: Array = []
	for dz: Dictionary in dangers:
		if int(dz["owner"]) != int(e["uid"]):
			kept.append(dz)
			continue
		if dz.get("interruptible", false) and (not is_alive(e) or Combat.has_status(e, "stun")):
			if is_alive(e):
				fx.emit("status", {"target": e, "text": "Interrompu", "color": Color("#ffd093")})
			continue
		if dz.has("charge"):
			SylveEncounter.resolve(self, e, dz)
			continue
		var roots := bool(dz.get("sylve_roots", false))
		if roots:
			e.erase("roots_armed")
		if roots and (not is_alive(e) or Combat.has_status(e, "stun")):
			continue
		var hit: int = 0
		for c: Vector2i in dz["cells"]:
			var t: Dictionary = entity_at(c)
			if t.is_empty() or String(t["team"]) == String(dz["team"]) or not is_alive(t):
				continue
			var dt: String = String(dz.get("dtype", "phys"))
			var r: Dictionary = Combat.calc_damage(e, t, float(dz["base"]), dt, 0.0, false, false, 0.0, _rng)
			_apply_damage(e, t, int(r["dmg"]), dt, bool(r["crit"]), false, true)
			hit += 1
		if dz.get("ember_line", false) and hit == 0:
			Combat.add_status(e, "def_down", 2, 30)
			fx.emit("status", {"target": e, "text": "Braise épuisée · −30 % défense", "color": Color("#ffb064")})
			continue
		if roots and hit == 0:
			# Les racines s’accrochent au sol. Le Gardien met un tour à se dégager.
			Combat.add_status(e, "stun", 1)
			_expose_guardian(e)
			continue
		fx.emit("status", {"target": e, "text": "💥 Déchaîne !" if hit > 0 else "Raté !", "color": Color(1.0, 0.45, 0.2)})
	dangers = kept
	state_changed.emit()


func reach_path(reach: Dictionary, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not reach["cost"].has(goal) or goal == start:
		return path
	var cur: Vector2i = goal
	var guard: int = 0
	while cur != start and guard < 200:
		guard += 1
		path.push_front(cur)
		cur = reach["prev"][cur]
	return path


func move_cells(e: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var reach: Dictionary = compute_reach(e)
	var start: Vector2i = pos_of(e)
	for c: Vector2i in reach["cost"].keys():
		if c != start:
			out.append(c)
	return out


func try_move(e: Dictionary, cell: Vector2i) -> bool:
	if not is_alive(e) or game_over:
		return false
	var start: Vector2i = pos_of(e)
	var reach: Dictionary = compute_reach(e)
	var path: Array[Vector2i] = reach_path(reach, start, cell)
	if path.is_empty():
		if Combat.has_status(e, "root"):
			message_requested.emit("%s est immobilisé !" % e["name"])
		return false
	_commit_move(e, path, int(reach["cost"][cell]))
	_after_action()
	return true


## Chemin déjà validé. Même grille, pièges, glyphes et guet pour la charge rectiligne.
func _commit_move(e: Dictionary, path: Array[Vector2i], cost: int) -> void:
	var start := pos_of(e)
	var cell: Vector2i = path.back()
	var tk: int = tackle_at(e, start)
	if tk > 0:
		fx.emit("status", {"target": e, "text": "Tacle −%d PM" % tk, "color": Color(1.0, 0.75, 0.3)})
	e["current_pm"] = int(e["current_pm"]) - cost
	e["elan"] = int(e.get("elan", 0)) + maxi(0, path.size() - 1)
	grid[start.y][start.x] = null
	grid[cell.y][cell.x] = e
	e["x"] = cell.x
	e["y"] = cell.y
	var prev_cell: Vector2i = path[path.size() - 2] if path.size() > 1 else start
	e.erase("aim_dir")
	e["facing"] = cell - prev_cell
	fx.emit("move", {"entity": e, "path": path, "from": start})
	entity_moved.emit(e, start, cell)
	if _mastery_combat_active():
		_refresh_board_markers()
	# V63 : traverser un glyphe (allié ou ennemi) déclenche son effet, comme s'y arrêter
	_glyphs_on_path(e, path)
	_barriers_on_path(e, path)
	_check_traps(e)
	_take_orbs(e, path)
	_guet_reactions(e)


## Applique les glyphes des cases traversées (case d'arrivée exclue : _check_traps s'en charge).
## Chaque glyphe ne s'applique qu'une fois par créature et par tour (garde de _glyph_apply).
func _glyphs_on_path(e: Dictionary, path: Array[Vector2i]) -> void:
	if glyphs.is_empty() or bool(e.get("terrain", false)) or bool(e.get("beacon", false)):
		return
	for i: int in range(path.size() - 1):
		if not is_alive(e):
			return
		for g: Dictionary in glyphs.duplicate():
			if (g["cells"] as Array).has(path[i]):
				_glyph_apply(g, e)


func _no_links() -> bool:
	for m: Dictionary in summons:
		if int(m.get("link_turns", 0)) > 0:
			return false
	return true


func _check_traps(e: Dictionary) -> void:
	if not is_alive(e):
		return
	_glyph_tick(e)
	var p: Vector2i = pos_of(e)
	for t: Dictionary in traps.duplicate():
		if t["pos"] == p and t["team"] != e["team"]:
			traps.erase(t)
			fx.emit("trap_trigger", {"cell": p})
			message_requested.emit("%s déclenche un piège !" % e["name"])
			_apply_damage({}, e, int(t["dmg"]), "phys", false, false, true)
			if is_alive(e):
				var owner: Dictionary = _entity_by_uid(int(t.get("owner", -1)))
				if int(t.get("mastery_slow", 0)) > 0:
					_apply_status(owner, e, "slow", 1, float(t["mastery_slow"]))
				for d: Dictionary in t.get("dots", []):
					_apply_status(owner, e, String(d["id"]), int(d["turns"]), float(d["value"]))
				for db: Dictionary in t.get("debuffs", []):
					_apply_status(owner, e, String(db["id"]), int(db["turns"]), float(db["value"]))


## Entretien des marqueurs de plateau lus par Combat.calc_damage : encerclement (nombre de côtés
## occupés par un adversaire) et terrain de la case (« eau » / « herbe »). O(unités × 4).
func _mastery_combat_active() -> bool:
	for player: Dictionary in players:
		if not player.get(MasteryCombat.SNAP, {}).is_empty():
			return true
	return false


func _refresh_board_markers() -> void:
	var entities := all_entities()
	var proximity := MasteryCombat.proximity_index(entities, summons)
	# V479 : positions des chefs (aura) par camp.
	var chiefs: Dictionary = {}
	for ch: Dictionary in entities:
		if not is_alive(ch) or not Combat.has_status(ch, "chief"):
			continue
		var team_key: String = String(ch["team"])
		if not chiefs.has(team_key):
			chiefs[team_key] = []
		(chiefs[team_key] as Array).append(pos_of(ch))
	for t: Dictionary in entities:
		if not is_alive(t):
			continue
		var tp: Vector2i = pos_of(t)
		var sides: int = 0
		var allies_adj: int = 0
		var protege: bool = false
		var mastery_cover := 0.0
		for d: Vector2i in Combat.DIRS:
			var c: Vector2i = tp + d
			if not _in_bounds(c):
				continue
			var n: Dictionary = entity_at(c)
			if n.is_empty() or not is_alive(n):
				continue
			if String(n["team"]) == String(t["team"]):
				# V484 : une construction (mur, pilier) n'est pas un camarade de ligne.
				if not bool(n.get("terrain", false)) and not bool(n.get("beacon", false)):
					allies_adj += 1
					mastery_cover = maxf(mastery_cover, MasteryCombat.cover_pct(n))
					if Passives.has(n, "protecteur"):
						protege = true   # passif Protecteur d'un allié au contact
				continue
			sides += 1
		t["flanked"] = sides
		t["tile"] = terrain_at(tp)
		var aura: bool = false
		for cp: Vector2i in (chiefs.get(String(t["team"]), []) as Array):
			if cp != tp and Combat.manhattan(cp, tp) <= StatEffects.CHIEF_AURA_RANGE:
				aura = true
				break
		t["aura"] = aura
		# V484 : ligne de front (au moins un allié au contact) ou isolement.
		var creature: bool = not bool(t.get("terrain", false))
		t["bond"] = creature and allies_adj > 0
		t["lonely"] = creature and allies_adj == 0
		t["_protege"] = protege
		t["_mastery_cover"] = mastery_cover
		if proximity.is_empty():
			t.erase("_mastery_beacon_owners")
			t.erase("_mastery_summon_owners")
		else:
			var near := MasteryCombat.nearby_owners(proximity, t)
			t["_mastery_beacon_owners"] = near["beacons"]
			t["_mastery_summon_owners"] = near["summons"]


## [guet] : une unité en garde frappe le premier adversaire qui vient à son contact (une fois).
func _guet_reactions(mover: Dictionary) -> void:
	if not is_alive(mover) or bool(mover.get("terrain", false)) or bool(mover.get("beacon", false)):
		return
	var mp: Vector2i = pos_of(mover)
	for w: Dictionary in all_entities():
		if int(w["uid"]) == int(mover["uid"]) or not is_alive(w):
			continue
		if String(w["team"]) == String(mover["team"]) or bool(w.get("terrain", false)) or bool(w.get("beacon", false)):
			continue
		if not Combat.has_status(w, "guet") or Combat.manhattan(pos_of(w), mp) != 1:
			continue
		_resolve_guet(w, mover)
		if not is_alive(mover):
			return


## Riposte d'une unité en garde : coup porté avec son meilleur sort d'attaque (60 % de sa puissance).
func _resolve_guet(watcher: Dictionary, mover: Dictionary) -> void:
	Combat.remove_status(watcher, "guet")
	var info: Dictionary = Combat.status_info("guet")
	fx.emit("status", {"target": watcher, "id": "guet", "text": "Riposte !", "color": info["color"], "good": true})
	message_requested.emit("%s était en garde et riposte sur %s !" % [watcher["name"], mover["name"]])
	var base: float = 0.0
	var dtype: String = "phys"
	for sp: Dictionary in watcher.get("spells", []):
		var parsed: Dictionary = Combat.parse(sp)
		if String(parsed["kind"]) != "attack":
			continue
		if float(parsed["dmg"]) <= base:
			continue
		base = float(parsed["dmg"])
		dtype = String(parsed["dtype"])
	if base <= 0.0:
		base = maxf(float(watcher.get("force", 0)), float(watcher.get("intelligence", 0))) * 1.2
	_aim_at(watcher, pos_of(mover))
	fx.emit("cast", {"caster": watcher, "spell": "Riposte", "kind": "attack", "dtype": dtype,
		"from": pos_of(watcher), "to": pos_of(mover), "ranged": false,
		"cells": [pos_of(mover)] as Array[Vector2i]})
	var hit: Dictionary = Combat.calc_damage(watcher, mover, base * 0.6, dtype, 0.0, false, false, 0.0, _rng)
	_apply_damage(watcher, mover, int(hit["dmg"]), dtype, bool(hit["crit"]), bool(hit["back"]), false)


# ═══════════════════════════════════════════════════════════════════════════
#  Sorts : validation
# ═══════════════════════════════════════════════════════════════════════════

func can_afford(e: Dictionary, spell: Dictionary) -> bool:
	return int(e["current_pa"]) >= int(spell["cost_pa"]) and int(e["current_pm"]) >= int(spell.get("cost_pm", 0))


func casts_left(e: Dictionary, spell: Dictionary) -> int:
	return Combat.max_casts(spell) - int(e["casts"].get(spell["name"], 0))


func spell_range_cells(caster: Dictionary, spell: Dictionary) -> Array[Vector2i]:
	var p: Dictionary = Combat.parse(spell)
	var cpos: Vector2i = pos_of(caster)
	var out: Array[Vector2i] = []
	if p["target"] == "self":
		out.append(cpos)
		return out
	var rng: int = int(spell["range"])
	rng += Passives.range_bonus(caster, rng)   # passif Œil de lynx
	var cast_shape: String = String(p.get("cast_shape", ""))
	# Déc. 2026 : obstacles de ligne de vue calculés UNE fois (avant : copie du dictionnaire pour
	# chaque case testée — très lent sur les grandes portées comme Tir précis).
	var blockers: Dictionary = los_blockers() if bool(p["needs_los"]) else {}
	for dy: int in range(-rng, rng + 1):
		for dx: int in range(-rng, rng + 1):
			var d: int = absi(dx) + absi(dy)
			if d > rng or d < int(p["min_range"]):
				continue
			var c := Vector2i(cpos.x + dx, cpos.y + dy)
			if not _in_bounds(c):
				continue
			# [ligne] / [croix] / [diagonale] : le sort ne part que dans certains axes.
			if not Combat.align_ok(cpos, c, cast_shape):
				continue
			if p["needs_los"] and d > 1 and not Combat.has_los(cpos, c, blockers):
				continue
			out.append(c)
	return out


## Même règle que spell_range_cells, pour UNE case (déc. 2026). validate_cast l'utilise : avant, il
## recalculait toute la portée pour chaque case testée (affichage des cibles et IA en O(cases²)).
func in_spell_range(caster: Dictionary, spell: Dictionary, cell: Vector2i) -> bool:
	var p: Dictionary = Combat.parse(spell)
	var cpos: Vector2i = pos_of(caster)
	if p["target"] == "self":
		return cell == cpos
	var d: int = absi(cell.x - cpos.x) + absi(cell.y - cpos.y)
	var rng: int = int(spell["range"]) + Passives.range_bonus(caster, int(spell["range"]))
	if d > rng or d < int(p["min_range"]) or not _in_bounds(cell):
		return false
	if not Combat.align_ok(cpos, cell, String(p.get("cast_shape", ""))):
		return false
	if p["needs_los"] and d > 1 and not Combat.has_los(cpos, cell, los_blockers()):
		return false
	return true


## Retourne "" si le lancer est valide, sinon la raison de l'échec.
## `in_range_known` : la case vient déjà de spell_range_cells (affichage, IA) → pas de second calcul de portée.
func validate_cast(caster: Dictionary, spell: Dictionary, cell: Vector2i, in_range_known: bool = false) -> String:
	if not can_afford(caster, spell):
		return "Pas assez de PA/PM pour %s." % spell["name"]
	if casts_left(caster, spell) <= 0:
		return "%s ne peut plus être lancé ce tour." % spell["name"]
	var p: Dictionary = Combat.parse(spell)
	if not in_range_known and not in_spell_range(caster, spell, cell):
		return "Cible hors de portée ou sans ligne de vue."
	var t: Dictionary = entity_at(cell)
	var cpos: Vector2i = pos_of(caster)
	match String(p["target"]):
		"enemy":
			if t.is_empty() and obstacles.get(cell) == SylveEncounter.BARRELS and SylveEncounter.direct_break(p):
				return ""
			if t.is_empty() or t["team"] == caster["team"]:
				return "Il faut viser un ennemi."
			if Combat.has_status(t, "invisible") and Combat.manhattan(cpos, cell) > 1:
				return "Cible invisible."
		"ally":
			if t.is_empty() or t["team"] != caster["team"]:
				return "Il faut viser un allié."
		"free_cell":
			if not is_free(cell):
				return "La case doit être libre."
		"any_entity":
			if t.is_empty() or int(t["uid"]) == int(caster["uid"]):
				return "Il faut viser une créature."
	if p["cond"] == "exec_30" and not t.is_empty() and hp_ratio(t) >= 0.3:
		return "L'ennemi doit avoir moins de 30 % de PV."
	if p["needs_summon"] or p["buff_summons"]:
		if summons_of(caster).is_empty():
			return "Aucun familier actif."
	# V484 : une seule zone annoncée à la fois (sinon le lanceur empile les frappes différées).
	if bool(p.get("annonce", false)) and pending_danger_of(caster):
		return "%s prépare déjà une attaque : attendez qu'elle frappe." % String(spell["name"])
	var terr: bool = bool(Combat.SUMMONS.get(String(p["summon"]), {}).get("terrain", false))
	var is_beacon: bool = bool(Combat.SUMMONS.get(String(p["summon"]), {}).get("beacon", false))
	if p["kind"] == "summon" and not terr and not is_beacon and summons_of(caster).size() >= 3:
		return "Trop de familiers (3 max)."
	var mech: String = String(Combat.SUMMONS.get(String(p["summon"]), {}).get("mech", ""))
	if p["kind"] == "summon" and terr and mech == "" and constructions_of(caster).size() >= MAX_CONSTRUCTIONS:
		return "%d constructions max : utilisez Rappel de pierre." % MAX_CONSTRUCTIONS
	if p["kind"] == "summon" and mech != "":
		var err: String = _validate_mech(caster, mech)
		if err != "":
			return err
	# V501 : une téléportation est un déplacement — un seul par tour, jamais si l'unité est immobilisée.
	if p["kind"] == "teleport":
		var tp_err: String = _validate_swap(caster)
		if tp_err != "":
			return tp_err
	if p["kind"] == "trigger":
		var tk: String = trigger_kind(caster, cell)
		if tk == "":
			return "Il faut viser un de vos mécanismes."
		if tk == "swap":
			var err2: String = _validate_swap(caster)
			if err2 != "":
				return err2
		if tk == "turret" and _turret_target(entity_at(cell)).is_empty():
			return "Aucune cible à portée de la tourelle."
	if p["kind"] == "recall_build":
		var tb: Dictionary = entity_at(cell)
		if tb.is_empty() or not bool(tb.get("terrain", false)) or String(tb.get("mech", "")) != "" or int(tb.get("owner", -1)) != int(caster["uid"]):
			return "Il faut viser une de vos constructions."
	if p["kind"] == "recall_mech":
		var rk: String = trigger_kind(caster, cell)
		if rk == "" or rk == "glyph":
			return "Il faut viser un de vos mécanismes."
	if p["kind"] == "link":
		var lt: Dictionary = entity_at(cell)
		if lt.is_empty() or not is_alive(lt) or int(lt.get("owner", -1)) != int(caster["uid"]) or String(lt.get("mech", "")) == "":
			return "Il faut viser un de vos mécanismes."
	if p["kind"] == "reinforce":
		if mechs_of(caster).is_empty():
			return "Aucun mécanisme à renforcer."
		if mech_cap(caster) >= BOMB_LEVEL_MULT.size() and mechs_of(caster).all(func(m): return int(m["current_pv"]) >= int(m["max_pv"])):
			return "Rien à renforcer."
	if p["kind"] == "transpose":
		var tk: String = trigger_kind(caster, cell)
		if tk != "bomb" and tk != "turret" and tk != "swap":
			return "Il faut viser un de vos mécanismes."
		var tsw: String = _validate_swap(caster)
		if tsw != "":
			return tsw
	if p["kind"] == "recall_summon":
		if t.is_empty() or not is_alive(t) or int(t.get("owner", -1)) != int(caster["uid"]) \
				or bool(t.get("terrain", false)) or String(t.get("mech", "")) != "" or bool(t.get("beacon", false)):
			return "Il faut viser une de vos invocations."
	if p["kind"] == "trigger_all" and trigger_all_count(caster) == 0:
		return "Aucun mécanisme à déclencher."
	if p["kind"] == "recall":
		if t.is_empty() or not bool(t.get("beacon", false)) or int(t.get("owner", -1)) != int(caster["uid"]):
			return "Il faut viser une de vos balises."
	if p["kind"] == "revive" and graveyard.is_empty():
		return "Aucun allié à ressusciter."
	if p["kind"] == "teleport":
		if _teleport_landing(caster, p, cell) == Vector2i(-1, -1):
			return "Aucune case libre pour atterrir."
	return ""


## Cases affectées si on lance le sort sur `cell` (pour la prévisualisation).
func get_aoe_cells(caster: Dictionary, spell: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	var p: Dictionary = Combat.parse(spell)
	var out: Array[Vector2i] = []
	var cpos: Vector2i = pos_of(caster)
	# La chaîne naturelle d’Éclair et les voisins mouillés partagent une seule liste.
	if Combat.terrain_element(spell, p) == "lightning":
		out.append(cell)
		for unit: Dictionary in _attack_targets(caster, p, cell, spell):
			var impact := pos_of(unit)
			if not out.has(impact):
				out.append(impact)
		return out
	# V110 : Déclencheur sur une bombe -> la zone d'impact de l'explosion est prévisualisée.
	if String(p["kind"]) == "trigger" and trigger_kind(caster, cell) == "bomb":
		var bm: Dictionary = entity_at(cell)
		out = Combat.zone_cells(cell, int(bm.get("bomb_radius", BOMB_RADIUS)), "diamond", grid_size)
		return out
	match String(p["aoe"]):
		"zone":
			out = Combat.zone_cells(cell, int(p["zone_r"]), String(p["zone_shape"]), grid_size, cpos)
		"adjacent_enemies":
			for d: Vector2i in Combat.DIRS:
				if _in_bounds(cpos + d):
					out.append(cpos + d)
		"enemies_in_range":
			for e: Dictionary in enemies_of(caster):
				if Combat.manhattan(cpos, pos_of(e)) <= int(spell["range"]):
					out.append(pos_of(e))
		"team":
			for e: Dictionary in entities_of_team(String(caster["team"])):
				out.append(pos_of(e))
		_:
			out.append(cell)
	return out


const RELAY_HP_LIMIT := 0.35
const RELAY_HEAL := 0.08

## Un héros en difficulté peut préparer un état pour un allié. Seule
## l’exploitation effective de cet état le soigne, une fois par manche.
func relay_partner(caster: Dictionary, profile: Dictionary, target: Dictionary) -> Dictionary:
	var combo: String = profile.get("combo_status", "")
	if combo.is_empty() or int(profile.get("combo_pct", 0)) <= 0 or caster.get("entity_type") != "Player" \
			or caster.get("team") != "player" or target.get("entity_type") != "Enemy" or target.get("terrain", false) \
			or target.get("team") == caster.team or target.get("beacon", false) or not is_alive(caster):
		return {}
	for state: Dictionary in target.get("statuses", []):
		if state.id != combo or state.get("source_team") != caster.team:
			continue
		var uid := int(state.get("source_uid", -1))
		if uid == caster.uid or uid < 0:
			return {}
		var source := _entity_by_uid(uid)
		if source.get("entity_type") == "Player" and source.team == caster.team and source.classe != caster.classe \
				and int(source.get("_relay_round", -1)) != turn_count and hp_ratio(source) <= RELAY_HP_LIMIT:
			return source
	return {}


## Libellé de la prime déjà incluse dans la fourchette. Un allié est identifié
## par sa classe, même s’il a quitté le plateau depuis la préparation.
func synergy_hint(caster: Dictionary, spell: Dictionary, target: Dictionary) -> String:
	var p := Combat.parse(spell)
	if p.kind != "attack" or not is_alive(target) or target.team == caster.team:
		return ""
	var pct := Combat.synergy_pct(p, target, caster.get("casts", {}))
	if pct <= 0 or Combat.has_status(target, "immune") or Combat.has_status(target, "immune_" + String(p.dtype)):
		return ""
	if p.cond == "kill_20" and hp_ratio(target) < 0.2:
		return ""
	var label := "Suite"
	for state: Dictionary in target.get("statuses", []):
		if state.id != p.combo_status:
			continue
		label = String(Combat.status_info(state.id).label)
		if state.get("source_team", "") == caster.team and int(state.get("source_uid", -1)) != caster.uid \
				and not String(state.get("source_class", "")).is_empty():
			label = String(state.source_class)
		break
	var relay := relay_partner(caster, p, target)
	return "%s +%d %%" % [label, pct] + (" · Secours" if not relay.is_empty() else "")


## Un repère sur la carte seulement si le sort peut profiter du bonus maintenant.
## Pas de recherche de portée tant qu’aucun ennemi ne porte la condition utile.
func has_synergy_target(caster: Dictionary, spell: Dictionary) -> bool:
	return not synergy_target(caster, spell).is_empty()


func synergy_target(caster: Dictionary, spell: Dictionary) -> Dictionary:
	var p := Combat.parse(spell)
	if p.kind != "attack" or (p.combo_status == "" and p.chain_spell == ""):
		return {}
	var candidates := {}
	var foes := enemies_of(caster)
	for foe: Dictionary in foes:
		if not Combat.has_status(foe, "invisible") and not synergy_hint(caster, spell, foe).is_empty():
			candidates[foe.uid] = true
	if candidates.is_empty():
		return {}
	# Une zone ou une chaîne peut atteindre une cible en dehors de la
	# portée du centre. Seul un impact réel sur la cible déclenche le repère.
	var centers: Array[Vector2i] = []
	if p.target == "enemy":
		for foe: Dictionary in foes:
			centers.append(pos_of(foe))
	else:
		centers = spell_range_cells(caster, spell)
	for c: Vector2i in centers:
		if validate_cast(caster, spell, c, p.target != "enemy") != "":
			continue
		for hit: Dictionary in _attack_targets(caster, p, c, spell):
			if candidates.has(hit.uid):
				return hit
	return {}


func estimate_damage(caster: Dictionary, spell: Dictionary, target: Dictionary) -> int:
	var p: Dictionary = Combat.parse(spell)
	var base: float = float(p["dmg"])
	if p["needs_summon"]:
		base = float(p["summon_dmg_base"]) + float(caster["level"]) * 0.5 * float(p["summon_dmg_lvl"])
	if base <= 0.0:
		return 0
	# Comme la fourchette et la résolution, valoriser un état posé par un allié.
	base *= 1.0 + float(Combat.synergy_pct(p, target, caster.get("casts", {}))) / 100.0
	var r: Dictionary = Combat.calc_damage(caster, target, base * focus_mult(caster, target), String(p["dtype"]),
		float(p["ignore_def"]), false, true, float(p.get("crit_bonus", 0.0)), _rng)
	return maxi(1, roundi(float(r["dmg"]) * cover_factor(caster, target)))


## V152 : fourchette de dégâts de l'aperçu — Vector2i(min, max). Min = coup normal au plus bas
## de l'aléa (×0,93), max = coup critique au plus haut (×1,07) ; un critique assuré (Marque,
## dos pour « back_crit ») relève le min. Tient compte du combo, de l'exécution et des immunités.
func estimate_damage_range(caster: Dictionary, spell: Dictionary, target: Dictionary) -> Vector2i:
	var p: Dictionary = Combat.parse(spell)
	var base: float = float(p["dmg"])
	if p["needs_summon"]:
		base = float(p["summon_dmg_base"]) + float(caster["level"]) * 0.5 * float(p["summon_dmg_lvl"])
	if base <= 0.0:
		return Vector2i.ZERO
	var dtype: String = String(p["dtype"])
	if Combat.has_status(target, "immune") or (dtype == "phys" and Combat.has_status(target, "immune_phys")) \
			or (dtype == "mag" and Combat.has_status(target, "immune_mag")):
		return Vector2i.ZERO
	if p["cond"] == "kill_20" and hp_ratio(target) < 0.2:
		var hp: int = int(target["current_pv"])
		return Vector2i(hp, hp)
	base *= 1.0 + float(Combat.synergy_pct(p, target, caster.get("casts", {}))) / 100.0
	var crit_dmg: float = float(Combat.calc_damage(caster, target, base, dtype, float(p["ignore_def"]), true, true, 0.0, _rng)["dmg"])
	var sure_crit: bool = Combat.has_status(caster, "mark") \
		or (p["cond"] == "back_crit" and Combat.is_behind(pos_of(caster), pos_of(target), target.get("facing", Vector2i.ZERO)))
	var low: float = crit_dmg if sure_crit else crit_dmg / 1.5
	var cover: float = cover_factor(caster, target) * focus_mult(caster, target)
	return Vector2i(maxi(1, roundi(low * 0.93 * cover)), maxi(1, roundi(crit_dmg * 1.07 * cover)))


# ═══════════════════════════════════════════════════════════════════════════
#  Sorts : résolution
# ═══════════════════════════════════════════════════════════════════════════

## Conserver le vecteur du tir pour les deux rendus. Les règles de dos et de
## pivot, elles, utilisent toujours les quatre directions cardinales.
func _aim_at(unit: Dictionary, cell: Vector2i) -> void:
	var start := pos_of(unit)
	if cell != start:
		unit["facing"] = Combat.dir_to(start, cell)
		unit["aim_dir"] = cell - start


## Mémoire limitée à deux lancers validés. Un soin, un utilitaire ou une
## autre attaque rompt la série. Aucun aperçu de sort ne modifie cet état.
func _remember_strike(caster: Dictionary, spell: Dictionary, kind: String, distance: int) -> void:
	if caster.get("entity_type") != "Player":
		return
	caster.erase("_readable_attack")
	if kind != "attack":
		caster.erase("_last_strike")
		return
	if caster.get("_last_strike", "") == spell.name:
		caster["_readable_attack"] = "ranged" if distance > 1 else "contact"
	caster["_last_strike"] = spell.name
	caster["_last_strike_round"] = turn_count


func cast_spell(caster: Dictionary, spell: Dictionary, cell: Vector2i) -> bool:
	if game_over or not is_alive(caster):
		return false
	var reason: String = validate_cast(caster, spell, cell)
	if reason != "":
		message_requested.emit(reason)
		fx.emit("error", {})
		return false

	var p: Dictionary = Combat.parse(spell)
	var cpos: Vector2i = pos_of(caster)
	caster["current_pa"] = int(caster["current_pa"]) - int(spell["cost_pa"])
	caster["current_pm"] = int(caster["current_pm"]) - int(spell.get("cost_pm", 0))
	caster["casts"][spell["name"]] = int(caster["casts"].get(spell["name"], 0)) + 1
	_remember_strike(caster, spell, p.kind, Combat.manhattan(cpos, cell))
	caster["chain"] = int(caster.get("chain", 0)) + 1
	if int(caster["chain"]) >= 2:
		var ch_bonus: int = mini(25, (int(caster["chain"]) - 1) * 5)
		fx.emit("status", {"target": caster, "text": "Enchaînement x%d (+%d%%)" % [int(caster["chain"]), ch_bonus], "color": Color(1.0, 0.85, 0.30), "good": true})
	_aim_at(caster, cell)

	fx.emit("cast", {
		"caster": caster, "spell": spell["name"], "kind": p["kind"], "dtype": p["dtype"],
		"from": cpos, "to": cell, "ranged": Combat.manhattan(cpos, cell) > 1,
		"cells": get_aoe_cells(caster, spell, cell),
	})

	var target: Dictionary = entity_at(cell)
	var summary: String = ""
	if bool(p.get("annonce", false)) and String(p["kind"]) == "attack":
		var announced: String = _announce_spell(caster, spell, p, cell)
		message_requested.emit(announced)
		spell_casted.emit(caster, spell, target, announced)
		_after_action()
		return true
	if bool(p.get("dash", false)) and String(p["kind"]) == "attack":
		_dash_toward(caster, cell)
	match String(p["kind"]):
		"attack":
			summary = _resolve_attack(caster, spell, p, cell)
			if bool(p.get("swap", false)) and is_alive(caster):
				_swap_with_target(caster, entity_at(cell))
		"heal":
			summary = _resolve_heal(caster, spell, p, cell)
		"buff":
			summary = _resolve_buff(caster, spell, p, cell)
		"summon":
			summary = _resolve_summon(caster, spell, p, cell)
		"teleport":
			summary = _resolve_teleport(caster, spell, p, cell)
		"trap":
			traps.append({"pos": cell, "dmg": MasteryCombat.trap_damage(caster, int(p["trap"])), "mastery_slow": MasteryCombat.trap_slow(caster), "team": caster["team"], "owner": caster["uid"], "mine": bool(p.get("mine", false)),
				"dots": (p["dots"] as Array).duplicate(true), "debuffs": (p["debuffs"] as Array).duplicate(true),
				"sprite": trap_sprite(String(spell["name"]), bool(p.get("mine", false)))})
			fx.emit("trap_set", {"cell": cell})
			summary = "%s pose un piège." % caster["name"]
		"revive":
			summary = _resolve_revive(caster, spell, p)
		"glyph":
			summary = _resolve_glyph(caster, spell, p, cell)
		"trigger":
			summary = _resolve_trigger(caster, cell)
		"trigger_all":
			summary = _resolve_trigger_all(caster)
		"recall_mech":
			summary = _resolve_recall_mech(caster, cell)
		"recall_build":
			summary = _resolve_recall_build(caster, cell)
		"reinforce":
			summary = _resolve_reinforce(caster)
		"transpose":
			var tm: Dictionary = entity_at(cell)
			_do_swap(caster, tm)
			summary = "%s échange sa place avec %s." % [caster["name"], String(tm.get("classe", "un mécanisme"))]
		"recall_summon":
			var rs: Dictionary = entity_at(cell)
			remove_entity_from_grid(rs)
			fx.emit("beacon", {"from": cell, "cells": [cell] as Array[Vector2i]})
			summary = "%s rappelle %s." % [caster["name"], String(rs.get("classe", "une invocation"))]
		"link":
			summary = _resolve_link(caster, cell)
		"recall":
			remove_entity_from_grid(target)
			fx.emit("beacon", {"from": cell, "cells": [cell] as Array[Vector2i]})
			summary = "%s rappelle une balise." % caster["name"]

	# Un échange de place, une charge ou une poussée peut inverser la visée.
	if p["kind"] == "attack" and not target.is_empty() and target != caster and target.get("team") != caster.get("team"):
		_aim_at(caster, pos_of(target))

	# Les dégâts utilisent encore le terrain annoncé avant la transformation.
	_transform_terrain(caster, cell, spell, p)

	# [guet] : le lanceur se met en garde — le premier adversaire qui vient à son contact riposte.
	if int(p.get("guet", 0)) > 0 and is_alive(caster):
		_apply_status(caster, caster, "guet", int(p["guet"]), 0.0)

	if Combat.has_status(caster, "invisible") and p["kind"] == "attack":
		Combat.remove_status(caster, "invisible")
		fx.emit("status", {"target": caster, "text": "Révélé", "color": Color(0.9, 0.9, 1.0)})

	message_requested.emit(summary)
	spell_casted.emit(caster, spell, target, summary)
	_after_action()
	return true


func _attack_targets(caster: Dictionary, p: Dictionary, cell: Vector2i, spell: Dictionary) -> Array:
	var out: Array = []
	var cpos: Vector2i = pos_of(caster)
	match String(p["aoe"]):
		"zone":
			var cells: Array[Vector2i] = Combat.zone_cells(cell, int(p["zone_r"]), String(p["zone_shape"]), grid_size, cpos)
			for e: Dictionary in enemies_of(caster):
				if cells.has(pos_of(e)):
					out.append(e)
			# [tir ami] : la zone ne distingue plus les camps (ni le lanceur).
			if bool(p.get("friendly_fire", false)):
				for a: Dictionary in entities_of_team(String(caster["team"])):
					if int(a["uid"]) != int(caster["uid"]) and is_alive(a) and not bool(a.get("terrain", false)) \
							and cells.has(pos_of(a)):
						out.append(a)
		"adjacent_enemies":
			for e: Dictionary in enemies_of(caster):
				if Combat.manhattan(cpos, pos_of(e)) == 1:
					out.append(e)
		"enemies_in_range":
			for e: Dictionary in enemies_of(caster):
				if Combat.manhattan(cpos, pos_of(e)) <= int(spell["range"]):
					out.append(e)
		_:
			var t: Dictionary = entity_at(cell)
			if not t.is_empty():
				out.append(t)
			var extra: int = int(p["chain"]) - 1
			var last: Vector2i = cell
			while extra > 0:
				var best: Dictionary = {}
				var best_d: int = 99
				for e: Dictionary in enemies_of(caster):
					var dd: int = Combat.manhattan(last, pos_of(e))
					if not out.has(e) and dd <= 3 and dd < best_d:
						best = e
						best_d = dd
				if best.is_empty():
					break
				out.append(best)
				last = pos_of(best)
				extra -= 1
	# Un seul pas depuis la case visée, sans relancer le sort, sans doubler
	# la chaîne naturelle ni le multiplicateur magique de Combat.calc_damage.
	if terrain_at(cell) == "eau" and Combat.terrain_element(spell, p) == "lightning":
		for next: Vector2i in _conducting_neighbors(caster, cell):
			var neighbor := entity_at(next)
			if not out.has(neighbor):
				out.append(neighbor)
	return out


func _resolve_attack(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	# Une attaque directe dépense son coût normal sans engendrer de victime,
	# de dégâts fictifs, de butin, de focus ni d'effet de contrôle.
	if obstacles.get(cell) == SylveEncounter.BARRELS and SylveEncounter.direct_break(p):
		obstacles.erase(cell)
		return "Tonneaux brisés ! La voie est libre."
	var targets: Array = _attack_targets(caster, p, cell, spell)
	var base: float = float(p["dmg"])
	if p["needs_summon"]:
		base = float(p["summon_dmg_base"]) + float(caster["level"]) * 0.5 * float(p["summon_dmg_lvl"])
	var total: int = 0
	var names: Array[String] = []
	for t: Dictionary in targets:
		if not is_alive(t):
			continue
		total += _hit_target(caster, spell, p, t, base)
		var nm: String = String(t["name"])
		names.append(nm if String(t.get("team", "")) == String(caster["team"]) else "%s (allié)" % nm)
	if p.aoe == "zone" and base > 0.0 and not p.get("annonce", false) and not obstacles.is_empty():
		for c: Vector2i in get_aoe_cells(caster, spell, cell):
			if obstacles.get(c) == SylveEncounter.BARRELS:
				obstacles.erase(c)
				message_requested.emit("La zone brise les tonneaux !")
	# Balises du Chasseur : chaque zone d'attaque est répliquée autour de toutes ses balises.
	if p["aoe"] == "zone":
		var rep: Dictionary = _beacon_replicas(caster, spell, p, cell, base)
		if rep.size() > 0:
			total += int(rep["dmg"])
			names.append("balises : %d réplique%s, %d" % [int(rep["hits"]), "s" if int(rep["hits"]) > 1 else "", int(rep["dmg"])])
	for b: Dictionary in p["self_buffs"]:
		_apply_status(caster, caster, String(b["id"]), int(b["turns"]), float(b["value"]))
	if names.is_empty():
		return "%s lance %s." % [caster["name"], spell["name"]]
	if total > 0:
		return "%s lance %s : %d dégâts (%s)" % [caster["name"], spell["name"], total, ", ".join(names)]
	return "%s lance %s sur %s." % [caster["name"], spell["name"], ", ".join(names)]


func _conducting_neighbors(caster: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not _in_bounds(cell) or obstacles.has(cell) or terrain_at(cell) != "eau":
		return cells
	for d: Vector2i in Combat.DIRS:
		var c := cell + d
		if not _in_bounds(c) or obstacles.has(c) or terrain_at(c) != "eau":
			continue
		var t := entity_at(c)
		if is_alive(t) and t.team != caster.team and not t.get("terrain", false) and not t.get("beacon", false) \
				and not Combat.has_status(t, "invisible"):
			cells.append(c)
	return cells


## Les deux vues consultent ce plan sans avancer le RNG ni modifier la grille.
func terrain_preview(caster: Dictionary, cell: Vector2i, spell: Dictionary, p: Dictionary) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var element := Combat.terrain_element(spell, p)
	var changes: Dictionary = Combat.TERRAIN_CHANGES.get(element, {})
	if changes.is_empty() or terrain.is_empty():
		return plan
	for c: Vector2i in get_aoe_cells(caster, spell, cell):
		var source := terrain_at(c)
		if not _in_bounds(c) or obstacles.has(c) or not changes.has(source):
			continue
		var kind: String = changes[source]
		var unit := entity_at(c)
		plan.append({"cell": c, "from": source, "to": kind, "rounds": Combat.TERRAIN_DURATION.get(kind, 0),
			"ally": is_alive(unit) and unit.team == caster.team})
	return plan


func terrain_countdown(cell: Vector2i) -> String:
	var expiry: Dictionary = _terrain_expiry.get(cell, {})
	if expiry.is_empty() or terrain_at(cell) != expiry.kind:
		return ""
	var remaining := int(expiry.round) - turn_count
	if remaining <= 0:
		return ""
	return "%s · retour à l’eau dans %d round%s" % ["Glace" if expiry.kind == "glace" else "Vapeur", remaining, "s" if remaining > 1 else ""]


func terrain_hint(caster: Dictionary, cell: Vector2i, spell: Dictionary) -> String:
	var p := Combat.parse(spell)
	if Combat.terrain_element(spell, p) == "lightning":
		var n := _conducting_neighbors(caster, cell).size()
		return "Conduction · %d voisin%s dans l’eau" % [n, "s" if n > 1 else ""] if n > 0 else ""
	return _terrain_summary(terrain_preview(caster, cell, spell, p))


func _terrain_summary(plan: Array[Dictionary]) -> String:
	var lines: Array[String] = []
	var counts := {}
	var exposed := false
	for change: Dictionary in plan:
		counts[change.to] = int(counts.get(change.to, 0)) + 1
		exposed = exposed or (change.ally and change.to == "brule")
	for kind: String in counts:
		var suffix := " ×%d" % int(counts[kind]) if counts[kind] > 1 else ""
		lines.append(String(Combat.TERRAIN_HINT[kind]) + suffix)
	if exposed:
		lines.append("Un allié perd son couvert")
	return "\n".join(lines)


func _transform_terrain(caster: Dictionary, cell: Vector2i, spell: Dictionary, p: Dictionary) -> int:
	var plan := terrain_preview(caster, cell, spell, p)
	if plan.is_empty():
		return 0
	for change: Dictionary in plan:
		terrain[change.cell] = change.to
		_terrain_expiry.erase(change.cell)
		if change.rounds > 0:
			_terrain_expiry[change.cell] = {"kind": change.to, "round": turn_count + change.rounds}
	_refresh_board_markers()
	var info := Combat.terrain_info(plan[0].to)
	fx.emit("status", {"target": caster, "text": info.label, "color": info.color, "good": true})
	message_requested.emit(_terrain_summary(plan))
	return plan.size()


func _expire_terrain() -> void:
	var changed := false
	for c: Vector2i in _terrain_expiry.keys():
		var entry: Dictionary = _terrain_expiry[c]
		if turn_count < entry.round:
			continue
		_terrain_expiry.erase(c)
		if terrain_at(c) == entry.kind and _in_bounds(c) and not obstacles.has(c):
			terrain[c] = "eau"  # toujours franchissable, même sous une unité
			changed = true
	if changed:
		_refresh_board_markers()
		message_requested.emit("La glace ou la vapeur se dissipe. L’eau conduit à nouveau la magie.")


## V484 : le lanceur a-t-il déjà une zone annoncée en attente ?
func pending_danger_of(e: Dictionary) -> bool:
	for dz: Dictionary in dangers:
		if int(dz.get("owner", -1)) == int(e.get("uid", -2)):
			return true
	return false


## V484 : première construction (mur, pilier, muraille) traversée par la ligne de tir, {} sinon.
func _crossed_construction(caster: Dictionary, tgt: Dictionary) -> Dictionary:
	var a: Vector2i = pos_of(caster)
	var b: Vector2i = pos_of(tgt)
	if Combat.manhattan(a, b) <= 1:
		return {}
	var cur: Vector2i = a
	var guard: int = 0
	while cur != b and guard < 64:
		guard += 1
		var dx: int = b.x - cur.x
		var dy: int = b.y - cur.y
		if absi(dx) >= absi(dy) and dx != 0:
			cur = cur + Vector2i(signi(dx), 0)
		elif dy != 0:
			cur = cur + Vector2i(0, signi(dy))
		if cur == b:
			break
		var mid: Dictionary = entity_at(cur)
		if mid.is_empty() or not is_alive(mid) or bool(mid.get("beacon", false)):
			continue
		if bool(mid.get("terrain", false)):
			return mid
	return {}


## V484 : un tir qui traverse une construction l'use. Une muraille tombe donc à force d'encaisser,
## et le couvert lourd disparaît avec elle.
const WALL_CHIP_PCT := 0.40

func _chip_construction(caster: Dictionary, tgt: Dictionary, dmg: int) -> void:
	if dmg <= 0 or bool(tgt.get("terrain", false)) or bool(tgt.get("beacon", false)):
		return
	var wall: Dictionary = _crossed_construction(caster, tgt)
	if wall.is_empty() or bool(wall.get("indestructible", false)):
		return
	var amount: int = maxi(1, roundi(float(dmg) * WALL_CHIP_PCT))
	_apply_damage({}, wall, amount, "phys", false, false, true)
	fx.emit("status", {"target": wall, "text": "Fissure", "color": Color(0.86, 0.76, 0.56)})
	if int(wall["current_pv"]) <= 0:
		message_requested.emit("🧱 %s se fissure et s'effondre !" % String(wall.get("name", "La construction")))


## V479 : couvert partiel — un tir qui traverse une case occupée (créature vivante) perd 20 %.
## S'applique aussi aux aperçus de dégâts, donc l'IA et la fiche lisent la même valeur.
func cover_factor(caster: Dictionary, tgt: Dictionary) -> float:
	var a: Vector2i = pos_of(caster)
	var b: Vector2i = pos_of(tgt)
	if Combat.manhattan(a, b) <= 1:
		return 1.0
	var cur: Vector2i = a
	var guard: int = 0
	while cur != b and guard < 64:
		guard += 1
		var dx: int = b.x - cur.x
		var dy: int = b.y - cur.y
		if absi(dx) >= absi(dy) and dx != 0:
			cur = cur + Vector2i(signi(dx), 0)
		elif dy != 0:
			cur = cur + Vector2i(0, signi(dy))
		if cur == b:
			break
		var mid: Dictionary = entity_at(cur)
		if mid.is_empty() or not is_alive(mid):
			continue
		if int(mid.get("uid", -1)) == int(caster.get("uid", -2)):
			continue
		if bool(mid.get("beacon", false)):
			continue
		if bool(mid.get("terrain", false)):
			# V482 : mur, pilier, muraille : couvert lourd, la ligne de tir est coupée.
			return StatEffects.HEAVY_COVER_MULT
		return StatEffects.COVER_MULT
	return 1.0


## V483 : focus d'équipe — chaque AUTRE combattant qui a déjà frappé cette cible pendant le round
## ajoute +5 % (max +15 %). Frapper ensemble devient plus rentable que se disperser.
func focus_mult(caster: Dictionary, tgt: Dictionary) -> float:
	if int(tgt.get("focus_round", -1)) != turn_count or not (tgt.get("focus_uids", []) is Array):
		return 1.0
	var others: int = 0
	for u: Variant in (tgt["focus_uids"] as Array):
		if int(u) != int(caster.get("uid", -1)):
			others += 1
	return 1.0 + 0.05 * float(mini(3, others))


## Enregistre un coup porté à [tgt] pendant le round courant (pour le focus d'équipe).
func _register_focus(caster: Dictionary, tgt: Dictionary) -> void:
	if int(tgt.get("focus_round", -1)) != turn_count or not (tgt.get("focus_uids", []) is Array):
		tgt["focus_round"] = turn_count
		tgt["focus_uids"] = []
	var arr: Array = tgt["focus_uids"]
	var uid: int = int(caster.get("uid", -1))
	if not arr.has(uid):
		arr.append(uid)


func _hit_target(caster: Dictionary, spell: Dictionary, p: Dictionary, t: Dictionary, base: float) -> int:
	var dealt: int = 0
	var cpos: Vector2i = pos_of(caster)
	var tpos: Vector2i = pos_of(t)
	if base > 0.0:
		if p["cond"] == "kill_20" and hp_ratio(t) < 0.2:
			dealt = _apply_damage(caster, t, int(t["current_pv"]), String(p["dtype"]), true, false, true)
		else:
			var forced_crit: bool = p["cond"] == "back_crit" and Combat.is_behind(cpos, tpos, t["facing"])
			var syn: int = Combat.synergy_pct(p, t, caster["casts"])
			var relay := relay_partner(caster, p, t) if syn > 0 else {}
			if syn > 0:
				fx.emit("status", {"target": t, "text": "Combo +%d%%" % syn, "color": Color(1.0, 0.82, 0.30), "good": true})
			var focus: float = focus_mult(caster, t)
			if focus > 1.0:
				fx.emit("status", {"target": t, "text": "Focus +%d%%" % roundi((focus - 1.0) * 100.0), "color": Color(1.0, 0.70, 0.30), "good": true})
			var r: Dictionary = Combat.calc_damage(caster, t, base * (1.0 + float(syn) / 100.0) * focus, String(p["dtype"]),
				float(p["ignore_def"]), forced_crit, false, float(p.get("crit_bonus", 0.0)), _rng)
			var cover: float = cover_factor(caster, t)
			var dmg_out: int = int(r["dmg"])
			if cover < 1.0 and dmg_out > 0:
				dmg_out = maxi(1, roundi(float(dmg_out) * cover))
				if bool(caster.get("is_active", false)):
					fx.emit("status", {"target": t, "text": "Couvert −20 %", "color": Color(0.80, 0.86, 0.95)})
			# Passif Seconde peau : premier coup reçu à chaque tour de jeu réduit
			if Passives.has(t, "seconde_peau") and int(t.get("_peau_round", -1)) != turn_count and dmg_out > 0:
				t["_peau_round"] = turn_count
				dmg_out = maxi(1, roundi(float(dmg_out) * (1.0 - Passives.SECONDE_PEAU_PCT / 100.0)))
				fx.emit("status", {"target": t, "text": "Seconde peau", "color": Color(0.50, 0.70, 0.98), "good": true})
			dealt = _apply_damage(caster, t, dmg_out, String(p["dtype"]), bool(r["crit"]), bool(r["back"]))
			if dealt > 0 and not relay.is_empty() and is_alive(relay):
				relay["_relay_round"] = turn_count
				_do_heal(caster, relay, maxi(1, roundi(float(relay.max_pv) * RELAY_HEAL)))
				fx.emit("status", {"target": caster, "text": "Secours · " + String(relay.classe),
					"color": Color("#91e4aa"), "good": true})
			if dealt > 0 and r.has("mastery_mult") and int(caster.get("_mastery_feedback_chain", -1)) != int(caster.get("chain", 0)):
				caster["_mastery_feedback_chain"] = int(caster.get("chain", 0))
				var pct := roundi((float(r["mastery_mult"]) - 1.0) * 100.0)
				if pct != 0:
					fx.emit("status", {"target": t, "text": "Maîtrise " + ("+" if pct > 0 else "") + str(pct) + "%", "color": Color("#aab7fa"), "good": pct < 0})
			_chip_construction(caster, t, dmg_out)
			_register_focus(caster, t)
			_passives_on_hit(caster, t, dealt)
		if Combat.has_status(caster, "mark"):
			Combat.remove_status(caster, "mark")
	if int(t["current_pv"]) <= 0:
		return dealt
	# Ne pas consommer sur une esquive, un tir ami ou une cible déjà neutralisée.
	if dealt > 0:
		var control := MasteryCombat.hit_control(caster, t, String(p["dtype"]))
		if not control.is_empty():
			caster["_mastery_hit_used"] = true
			_apply_status(caster, t, String(control["id"]), int(control["turns"]), float(control["value"]))
	if int(p["stun_turns"]) > 0 and _rng.randf() * 100.0 < float(p["stun_chance"]):
		_apply_status(caster, t, "stun", int(p["stun_turns"]), 1.0)
	for d: Dictionary in p["dots"]:
		_apply_status(caster, t, String(d["id"]), int(d["turns"]), float(d["value"]))
	for d: Dictionary in p["debuffs"]:
		var v: float = float(d["value"])
		if d["id"] == "taunted":
			v = float(caster["uid"])
		_apply_status(caster, t, String(d["id"]), int(d["turns"]), v)
	if int(p["push"]) > 0 and int(t["current_pv"]) > 0:
		_push(caster, t, int(p["push"]))
	if int(p["pull"]) > 0 and int(t["current_pv"]) > 0:
		_push(caster, t, int(p["pull"]), true)
	return dealt


## Passifs de fin de tour (déc. 2026) : Concentration (PA gardés) et Garde (pas bougé).
func _passives_end_turn(e: Dictionary) -> void:
	if not is_alive(e):
		return
	if Passives.has(e, "concentration") and int(e.get("current_pa", 0)) >= Passives.CONCENTRATION_PA:
		e["_concentre_next"] = true
		fx.emit("status", {"target": e, "text": "Concentration", "color": Color(0.98, 0.82, 0.40), "good": true})
	if Passives.has(e, "garde") and e.has("_start_pos") and pos_of(e) == (e["_start_pos"] as Vector2i):
		e["_garde"] = true
		fx.emit("status", {"target": e, "text": "Garde", "color": Color(0.50, 0.70, 0.98), "good": true})


## Applique des dégâts ; renvoie la valeur réellement infligée.
func _apply_damage(attacker: Dictionary, tgt: Dictionary, dmg: int, dtype: String,
		crit: bool, back: bool, ignore_dodge: bool = false) -> int:
	if not is_alive(tgt):
		return 0
	if Combat.has_status(tgt, "immune") or (dtype == "phys" and Combat.has_status(tgt, "immune_phys")) \
			or (dtype == "mag" and Combat.has_status(tgt, "immune_mag")):
		fx.emit("status", {"target": tgt, "text": "Immunisé", "color": Color(1, 1, 0.7)})
		return 0
	if not ignore_dodge and dtype == "phys" and Combat.has_status(tgt, "dodge"):
		# La Sagesse (précision) de l'attaquant réduit l'esquive de la cible
		var dodge_chance: float = StatEffects.dodge_chance(Combat.status_value(tgt, "dodge"), float(attacker.get("wisdom", 0)))
		if _rng.randf() * 100.0 < dodge_chance:
			fx.emit("status", {"target": tgt, "evaded": true, "text": "Esquive !", "color": Color(0.7, 0.95, 0.5)})
			return 0
	if _combo_mult > 1.0:
		dmg = roundi(float(dmg) * _combo_mult)
	var pv_before: int = int(tgt["current_pv"])
	tgt["current_pv"] = pv_before - dmg
	var real_dmg: int = mini(dmg, maxi(0, pv_before))
	if not attacker.is_empty():
		var sa: Dictionary = _stat(attacker)
		if not sa.is_empty():
			sa["dmg"] = int(sa["dmg"]) + real_dmg
			if pv_before > 0 and int(tgt["current_pv"]) <= 0:
				sa["kills"] = int(sa["kills"]) + 1
				if not active_save.is_empty():
					Achievements.bestiary_kill(active_save, tgt)
				if _first_kill_uid < 0 and String(tgt.get("team", "")) == "enemy":
					_first_kill_uid = int(tgt.get("uid", -1))
				# Passif Ferveur : vaincre un ennemi pendant son tour rend 1 PA (une fois par tour)
				if Passives.has(attacker, "ferveur") and not bool(attacker.get("_ferveur_used", false)) \
						and String(tgt.get("team", "")) != String(attacker.get("team", "")) \
						and not active_entity.is_empty() and int(active_entity.get("uid", -1)) == int(attacker.get("uid", -2)):
					attacker["_ferveur_used"] = true
					attacker["current_pa"] = int(attacker["current_pa"]) + 1
					fx.emit("status", {"target": attacker, "text": "Ferveur +1 PA", "color": Color(0.95, 0.50, 0.40), "good": true})
	var st_t: Dictionary = _stat(tgt)
	if not st_t.is_empty():
		st_t["taken"] = int(st_t["taken"]) + real_dmg
	fx.emit("damage", {
		"target": tgt, "attacker": attacker, "amount": dmg, "dtype": dtype, "crit": crit, "back": back,
		"pv_after": maxi(0, int(tgt["current_pv"])), "combo": _combo_mult > 1.0,
	})
	if tgt.get("fury", false) and tgt.has("roots_armed") and is_alive(tgt) and attacker.get("team") == "player" and dtype != "dot":
		_strike_roots(tgt, real_dmg)
	_check_boss_phase(tgt)
	if not attacker.is_empty():
		entity_attacked.emit(attacker, tgt, dmg)
		if dtype != "dot":
			_on_hit_item_effects(attacker, tgt, dmg, dtype)
	return dmg


## Passifs à l'impact d'un sort (déc. 2026) : Vampirisme (attaquant), Épines (cible, au contact).
func _passives_on_hit(caster: Dictionary, t: Dictionary, dealt: int) -> void:
	if dealt <= 0 or caster.is_empty():
		return
	if Passives.has(caster, "vampirisme") and is_alive(caster):
		_do_heal(caster, caster, maxi(1, roundi(float(dealt) * Passives.VAMPIRISME_PCT / 100.0)))
	if Passives.has(t, "epines") and is_alive(t) and is_alive(caster) \
			and Combat.manhattan(pos_of(caster), pos_of(t)) == 1:
		_apply_damage(t, caster, maxi(1, roundi(float(dealt) * Passives.EPINES_PCT / 100.0)), "dot", false, false, true)
		fx.emit("status", {"target": caster, "text": "Épines", "color": Color(0.55, 0.85, 0.40)})


## Effets d'objets déclenchés à l'impact : vol de vie, poison de l'arme.
func _on_hit_item_effects(attacker: Dictionary, tgt: Dictionary, dmg: int, dtype: String) -> void:
	var afx: Dictionary = attacker.get("fx", {})
	if dmg > 0 and attacker.team != tgt.team and not attacker.get("terrain", false):
		var heal := int(tgt.get("fx", {}).get("pine_heal", 0))
		if heal > 0 and is_alive(tgt) and not tgt.has("_pine_used") and Combat.manhattan(pos_of(attacker), pos_of(tgt)) == 1:
			tgt._pine_used = true
			_do_heal(tgt, tgt, mini(heal, dmg))
		var bonus := int(afx.get("pack_pm", 0))
		if bonus > 0 and not is_alive(tgt) and is_alive(attacker) and not attacker.has("_pack_used") \
				and active_entity.get("uid", -1) == attacker.uid and tgt.get("entity_type") == "Enemy" and not tgt.get("terrain", false):
			attacker._pack_used = true
			attacker.current_pm += bonus
			fx.emit("status", {"target": attacker, "text": "Meute +%d PM" % bonus, "color": Color(0.44, 0.94, 0.49), "good": true})
	if afx.is_empty():
		return
	var ls: int = int(afx.get("lifesteal", 0))
	if ls > 0 and dmg > 0 and is_alive(attacker):
		_do_heal(attacker, attacker, maxi(1, roundi(float(dmg) * float(ls) / 100.0)))
	var pd: int = int(afx.get("poison_hit_dmg", 0))
	if pd > 0 and dtype == "phys" and is_alive(tgt) and _rng.randf() < 0.35:
		_apply_status(attacker, tgt, "poison", int(afx.get("poison_hit_turns", 2)), float(pd))


## V491 : dégâts que le poison, le saignement et la brûlure infligeront à la cible à son prochain tour.
## Sert à dessiner sur la barre de vie la part de PV déjà condamnée.
func dot_damage_preview(e: Dictionary) -> int:
	var total: int = 0
	for s: Dictionary in e.get("statuses", []):
		if String(s.get("id", "")) in ["poison", "bleed", "burn"]:
			total += maxi(0, int(s.get("value", 0)))
	return total


## Vrai si les altérations suffisent à emporter la cible au prochain tour (bordure d'alerte).
func dot_will_kill(e: Dictionary) -> bool:
	var pv: int = int(e.get("current_pv", 0))
	if pv <= 0:
		return false
	return dot_damage_preview(e) >= pv


func _apply_status(src: Dictionary, tgt: Dictionary, id: String, turns: int, value: float) -> void:
	if not is_alive(tgt):
		return
	var info: Dictionary = Combat.status_info(id)
	if Combat.NEGATIVE.has(id):
		if Combat.has_status(tgt, "immune_neg") or Combat.has_status(tgt, "immune"):
			fx.emit("status", {"target": tgt, "text": "Résiste", "color": Color(0.8, 1.0, 0.8)})
			return
		# Altérations de contrôle : la Sagesse de la cible (vs celle du lanceur) peut les faire échouer
		if not src.is_empty() and id in ["stun", "root", "slow", "curse", "weaken"]:
			var land: float = StatEffects.alteration_land(float(src.get("wisdom", 0)), float(tgt.get("wisdom", 0)))
			if _rng.randf() > land:
				fx.emit("status", {"target": tgt, "text": "Résiste", "color": Color(0.8, 1.0, 0.8)})
				return
	if id == "poison" and not src.is_empty():
		value *= 1.0 + float(src.get("fx", {}).get("poison_pct", 0)) / 100.0
	# Passifs de durée (déc. 2026)
	if id in ["poison", "burn", "bleed"] and Passives.has(src, "venin_tenace"):
		turns += 1
	if Combat.NEGATIVE.has(id) and Passives.has(tgt, "esprit_clair"):
		turns = maxi(1, turns - 1)
	if not Combat.NEGATIVE.has(id) and Passives.has(src, "benediction_durable") and not src.is_empty() \
			and int(src.get("uid", -1)) != int(tgt.get("uid", -2)) and String(src.get("team", "")) == String(tgt.get("team", "")):
		turns += 1
	var t: int = turns
	var is_active_target: bool = not active_entity.is_empty() and int(tgt["uid"]) == int(active_entity["uid"])
	if is_active_target:
		t += 1    # survit à la fin du tour en cours
	Combat.add_status(tgt, id, t, value)
	# Après résistance seulement. La provenance disparaît avec l’état (purge,
	# réaction, expiration). Aucun lien vers un dictionnaire d’entité.
	if Combat.COMBO_LABELS.has(id):
		for applied: Dictionary in tgt.statuses:
			if applied.id == id:
				applied["source_uid"] = int(src.get("uid", -1))
				applied["source_team"] = String(src.get("team", ""))
				applied["source_class"] = String(src.get("classe", ""))
				break
	if is_active_target:
		if id == "pa_up":
			tgt["current_pa"] = int(tgt["current_pa"]) + int(value)
		elif id == "pm_up":
			tgt["current_pm"] = int(tgt["current_pm"]) + int(value)
		elif id == "curse":
			tgt["current_pa"] = maxi(0, int(tgt["current_pa"]) - int(value))
		elif id == "slow":
			tgt["current_pm"] = maxi(0, int(tgt["current_pm"]) - int(value))
		elif id == "root":
			tgt["current_pm"] = 0
		elif id == "stun":
			tgt["current_pa"] = 0
			tgt["current_pm"] = 0
	# Réactions élémentaires : deux altérations combinées (ex. poison + brûlure → combustion)
	if id in ["poison", "burn", "bleed", "slow"]:
		var rx: Dictionary = Combat.elemental_reaction(tgt)
		if not rx.is_empty():
			for cid: String in rx["consume"]:
				Combat.remove_status(tgt, cid)
			_apply_damage(src, tgt, int(rx["dmg"]), "dot", false, false, true)
			fx.emit("reaction", {"target": tgt, "id": String(rx["id"]), "label": String(rx["label"]), "dmg": int(rx["dmg"]), "color": rx["color"]})
			message_requested.emit("🔥 %s ! %s subit %d dégâts." % [String(rx["label"]), String(tgt.get("name", "?")), int(rx["dmg"])])
	var text: String = String(info["label"])
	if id in ["def_up", "mres_up", "dmg_up"]:
		text = "%s %d%%" % [text, int(value)]
	fx.emit("status", {"target": tgt, "id": id, "text": text, "color": info["color"], "good": not Combat.NEGATIVE.has(id)})


func _do_heal(_caster: Dictionary, tgt: Dictionary, amount: int) -> int:
	if not is_alive(tgt) or amount <= 0:
		return 0
	var real: int = mini(amount, int(tgt["max_pv"]) - int(tgt["current_pv"]))
	if real <= 0:
		return 0
	var sh: Dictionary = _stat(_caster)
	if not sh.is_empty():
		sh["heal"] = int(sh["heal"]) + real
	tgt["current_pv"] = int(tgt["current_pv"]) + real
	fx.emit("heal", {"target": tgt, "amount": real, "pv_after": int(tgt["current_pv"])})
	return real


## Obstacles de vue : arbres/rochers du décor + arbres invoqués par les Sylvains.
func los_blockers() -> Dictionary:
	var out: Dictionary = obstacles.duplicate()
	for vc: Vector2i in out.keys():
		if String(out[vc]) == "void":
			out.erase(vc)
	for s: Dictionary in summons:
		if bool(s.get("blocks_los", false)) and is_alive(s):
			out[pos_of(s)] = "tree"
	return out


## Montant de soin d'un sort pour une cible donnée.
func _heal_amount(caster: Dictionary, p: Dictionary, t: Dictionary) -> int:
	var amt: int = 0
	# V42 : bonus de soins de l'arbre de talents du héros
	var talent_heal: float = float(caster.get("fx", {}).get("talent_heal_pct", 1.0))
	if int(p["heal"]) > 0:
		amt = roundi(float(p["heal"]) * StatEffects.heal_mult(float(caster.get("intelligence", 0)), float(caster.get("wisdom", 0)),
			float(caster.get("fx", {}).get("heal_pct", 0)), talent_heal))
	if int(p["heal_pct"]) > 0:
		amt = roundi(float(t["max_pv"]) * float(p["heal_pct"]) / 100.0 * talent_heal)
	# Passifs de soin (déc. 2026)
	if Passives.has(caster, "main_secourable") and float(t.get("current_pv", 0)) < float(t.get("max_pv", 1)) * Passives.SECOURS_HP:
		amt = roundi(float(amt) * (1.0 + Passives.SECOURS_PCT / 100.0))
	if Passives.has(caster, "concentration") and bool(caster.get("_concentre", false)):
		amt = roundi(float(amt) * (1.0 + Passives.CONCENTRATION_PCT / 100.0))
	return roundi(float(amt) * MasteryCombat.heal_multiplier(caster, t))


## Arbres de soin vivants d'un Sylvain.
func trees_of(owner: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in summons:
		if bool(s.get("relay", false)) and int(s.get("owner", -1)) == int(owner["uid"]) and is_alive(s):
			out.append(s)
	return out

## Balises actives d'un Chasseur (3 max).
func beacons_of(owner: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in summons:
		if bool(s.get("beacon", false)) and int(s.get("owner", -1)) == int(owner["uid"]) and is_alive(s):
			out.append(s)
	return out


const SOLO_GUARD := 16.0


func solo_guard_available(caster: Dictionary, target: Dictionary) -> bool:
	return caster.get("_solo_heal", false) and not caster.has("_solo_guard_used") \
			and caster.uid == target.uid and hp_ratio(caster) <= 0.65


func _resolve_heal(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	var targets: Array = []
	if p["aoe"] == "team":
		targets = entities_of_team(String(caster["team"]))
	else:
		var t0: Dictionary = entity_at(cell)
		if not t0.is_empty():
			targets.append(t0)
	var total: int = 0
	var guard_txt := ""
	var names: Array[String] = []
	for t: Dictionary in targets:
		var amt: int = _heal_amount(caster, p, t)
		var guard_pct := MasteryCombat.heal_guard(caster, t)
		var guard := solo_guard_available(caster, t)
		var healed := _do_heal(caster, t, amt)
		if guard and healed > 0:
			caster["_solo_guard_used"] = true
			_apply_status(caster, t, "def_up", 1, SOLO_GUARD)
			_apply_status(caster, t, "mres_up", 1, SOLO_GUARD)
			guard_txt = " · Protection solo +%d %%" % SOLO_GUARD
		total += healed
		if healed > 0 and guard_pct > 0.0:
			caster["_mastery_heal_used"] = true
			_apply_status(caster, t, "def_up", 1, guard_pct)
		names.append(String(t["name"]))
		if p["cure"]:
			if Combat.cure_negative(t) > 0:
				fx.emit("status", {"target": t, "text": "Purifié", "color": Color(0.8, 1, 0.8), "good": true})
		for b: Dictionary in p["buffs"]:
			_apply_status(caster, t, String(b["id"]), int(b["turns"]), float(b["value"]))
		if int(p["adj_dmg"]) > 0 or p["dots"].size() > 0:
			for e: Dictionary in enemies_of(caster):
				if Combat.manhattan(pos_of(t), pos_of(e)) == 1:
					if int(p["adj_dmg"]) > 0:
						var r: Dictionary = Combat.calc_damage(caster, e, float(p["adj_dmg"]), "mag", 0.0, false, false, 0.0, _rng)
						_apply_damage(caster, e, int(r["dmg"]), "mag", bool(r["crit"]), false)
					for d: Dictionary in p["dots"]:
						_apply_status(caster, e, String(d["id"]), int(d["turns"]), float(d["value"]))
	for b: Dictionary in p["self_buffs"]:
		_apply_status(caster, caster, String(b["id"]), int(b["turns"]), float(b["value"]))
	# Relais de l'arbre du Sylvain : alliés ET invocations autour de l'arbre reçoivent le même soin
	var relayed: Array[String] = []
	if String(caster.get("classe", "")) == "Sylvain" and p["aoe"] != "team":
		for tree: Dictionary in trees_of(caster):
			var tp: Vector2i = pos_of(tree)
			var shown: bool = false
			for ally: Dictionary in entities_of_team(String(caster["team"])):
				if ally == tree or targets.has(ally) or not is_alive(ally):
					continue
				var ap: Vector2i = pos_of(ally)
				if maxi(absi(ap.x - tp.x), absi(ap.y - tp.y)) > 1:
					continue
				total += _do_heal(caster, ally, _heal_amount(caster, p, ally))
				relayed.append(String(ally["name"]))
				targets.append(ally)
				shown = true
			if shown:
				fx.emit("status", {"target": tree, "text": "🌳 Relais", "color": Color(0.55, 1.0, 0.55), "good": true})
	var relay_txt: String = ("  🌳 relais : %s" % ", ".join(relayed)) if not relayed.is_empty() else ""
	if names.is_empty() and relayed.is_empty():
		return "%s lance %s." % [caster["name"], spell["name"]]
	return "%s lance %s : +%d PV (%s)%s" % [caster["name"], spell["name"], total, ", ".join(names), relay_txt + guard_txt]


func _resolve_buff(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	var targets: Array = []
	if p["buff_summons"]:
		targets = summons_of(caster)
	elif p["aoe"] == "team":
		targets = entities_of_team(String(caster["team"]))
	elif p["target"] == "ally":
		var t0: Dictionary = entity_at(cell)
		if not t0.is_empty():
			targets.append(t0)
	else:
		targets.append(caster)
	var names: Array[String] = []
	for t: Dictionary in targets:
		names.append(String(t["name"]))
		for b: Dictionary in p["buffs"]:
			_apply_status(caster, t, String(b["id"]), int(b["turns"]), float(b["value"]))
		if p["cure"]:
			Combat.cure_negative(t)
			fx.emit("status", {"target": t, "text": "Purifié", "color": Color(0.8, 1, 0.8), "good": true})
	return "%s lance %s (%s)" % [caster["name"], spell["name"], ", ".join(names)]


func _resolve_summon(caster: Dictionary, _spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	var sname: String = String(p["summon"])
	var info: Dictionary = Combat.SUMMONS.get(sname, Combat.SUMMONS["Loup Spectral"])
	if bool(info.get("beacon", false)):
		# 3 balises max : la plus ancienne disparaît
		var old_b: Array = beacons_of(caster)
		while old_b.size() >= 3:
			var oldest: Dictionary = old_b.pop_front()
			message_requested.emit("La plus ancienne balise disparaît.")
			remove_entity_from_grid(oldest)
	var mech_kind: String = String(info.get("mech", ""))
	if mech_kind == "swap":
		# une seule balise de transposition à la fois
		for old_m: Dictionary in mechs_of(caster):
			if String(old_m.get("mech", "")) == "swap":
				remove_entity_from_grid(old_m)
	var s: Dictionary = _base_entity("%s (inv.)" % sname, "Summon", String(caster["team"]), sname,
		int(caster["level"]), cell)
	var scale: float = (0.7 + float(caster["level"]) / 400.0) * (1.0 + float(caster.get("intelligence", 0)) / 400.0) * float(p.get("summon_mult", 1.0)) \
			* _fx_mult(caster, "summon_pct")   # Déc. 2026 : voies (Meneur de meute, Gardien, Bâtisseur…)
	var summon_pv := MasteryCombat.summon_hp(caster, int(float(info["pv"]) * scale))
	s.merge({
		"max_pv": summon_pv, "current_pv": summon_pv,
		"force": int(float(info["force"]) * scale), "intelligence": int(float(info["force"]) * scale),
		"agility": info["agility"], "wisdom": 20, "defense": info["defense"],
		"max_pa": info["pa"], "current_pa": 0, "max_pm": info["pm"], "current_pm": 0,
		"color": info["color"], "owner": caster["uid"],
		"lifetime": int(info.get("turns", p["summon_turns"])),
		"facing": caster["facing"],
	}, true)
	if bool(info.get("terrain", false)):
		s["terrain"] = true
		s["build"] = s["uid"]          # V73 : une muraille (3 cases) = une seule construction
	if mech_kind != "":
		s["mech"] = mech_kind
		for k: String in info.keys():
			if k.begins_with("bomb_") or k.begins_with("turret_"):
				s[k] = info[k]
		if mech_kind == "bomb" or mech_kind == "turret":
			s["bomb_level"] = 1   # V63/V74 : le mécanisme monte de niveau à chaque fin de tour de son poseur
		var smu: float = float(p.get("summon_mult", 1.0))
		if smu != 1.0:   # niveau du sort : dégâts du mécanisme proportionnels
			for mk: String in ["bomb_mult", "turret_mult"]:
				if s.has(mk):
					s[mk] = float(s[mk]) * smu
	if bool(info.get("indestructible", false)):
		s["indestructible"] = true
	if bool(info.get("tower", false)):
		s["tower"] = true
	s["spells"] = Combat.summon_spells(sname)
	s["init"] = float(caster.get("init", 0.0)) - 0.01
	var is_static: bool = bool(info.get("static", false))
	if bool(info.get("unique", false)):
		# 1 seul exemplaire par invocateur : le précédent se fane
		for old: Dictionary in summons_of(caster):
			if String(old.get("classe", "")) == sname:
				remove_entity_from_grid(old)
	if bool(info.get("blocks_los", false)):
		s["blocks_los"] = true
	if bool(info.get("relay", false)):
		s["relay"] = true
	if bool(info.get("beacon", false)):
		s["beacon"] = true
	if is_static:
		s["static"] = true
	summons.append(s)
	grid[cell.y][cell.x] = s
	var span: int = int(info.get("span", 1))
	if span > 1:
		# ligne perpendiculaire à l'axe lanceur → case visée
		var cp: Vector2i = pos_of(caster)
		var d: Vector2i = cell - cp
		var perp: Vector2i = Vector2i(0, 1) if abs(d.x) >= abs(d.y) else Vector2i(1, 0)
		for k: int in range(1, (span - 1) / 2 + 1):
			for sign_v: int in [-1, 1]:
				var c2: Vector2i = cell + perp * k * sign_v
				if not is_free(c2):
					continue
				var s2: Dictionary = s.duplicate(true)
				s2["uid"] = _new_uid()
				s2["x"] = c2.x
				s2["y"] = c2.y
				summons.append(s2)
				grid[c2.y][c2.x] = s2
				fx.emit("summon", {"entity": s2})
	if not is_static:
		var idx: int = turn_order.find(caster)
		if idx >= 0:
			turn_order.insert(idx + 1, s)
		else:
			turn_order.append(s)
	fx.emit("summon", {"entity": s})
	if mech_kind == "swap":
		_do_swap(caster, s)
		return "%s pose une balise et échange sa place avec elle." % caster["name"]
	if mech_kind != "":
		return "%s pose : %s." % [caster["name"], sname]
	return "%s invoque %s !" % [caster["name"], sname]


## Balises du Chasseur : si une zone d'attaque touche une balise, elle est répliquée (même zone,
## mêmes dégâts) autour de TOUTES les balises (sauf celle qui est au centre du lancer).
## Un ennemi est touché autant de fois que de zones qui le couvrent (zone d'origine + une par balise).
func _beacon_replicas(caster: Dictionary, spell: Dictionary, p: Dictionary, cell: Vector2i, base: float) -> Dictionary:
	var zones: Array = beacon_zones(caster, spell, cell, p)
	if zones.is_empty():
		return {}
	var total: int = 0
	var hits: int = 0
	for z: Dictionary in zones:
		var rep_cells: Array[Vector2i] = z["cells"]
		# Annonce AVANT les coups : la vue rejoue l'effet du sort (flèches qui tombent…) sur la zone répliquée.
		fx.emit("beacon", {"from": z["from"], "cells": rep_cells, "spell": String(spell.get("name", "")),
			"caster": caster, "kind": String(p.get("kind", "attack")), "dtype": String(p.get("dtype", "phys"))})
		for e: Dictionary in enemies_of(caster):
			# Un ennemi est touché autant de fois que de zones qui le couvrent (origine + une par balise).
			if rep_cells.has(pos_of(e)) and is_alive(e) and not bool(e.get("beacon", false)):
				total += _hit_target(caster, spell, p, e, base)
				hits += 1
	if total <= 0:
		return {}
	return {"dmg": total, "hits": hits}


## Zones répliquées par les balises du Chasseur pour un sort de zone lancé sur `cell` :
## [{from: position de la balise, cells: cases de la zone}] — vide si la zone d'origine ne touche
## aucune balise. Sert à la résolution ET à l'aperçu avant de lancer.
func beacon_zones(caster: Dictionary, spell: Dictionary, cell: Vector2i, p: Dictionary = {}) -> Array:
	var out: Array = []
	if p.is_empty():
		p = Combat.parse(spell)
	if String(p.get("aoe", "")) != "zone" or String(p.get("kind", "")) != "attack":
		return out
	var beacons: Array = beacons_of(caster)
	if beacons.is_empty():
		return out
	var hit_cells: Array[Vector2i] = Combat.zone_cells(cell, int(p["zone_r"]), String(p["zone_shape"]), grid_size, pos_of(caster))
	var triggered: bool = false
	for b: Dictionary in beacons:
		if hit_cells.has(pos_of(b)):
			triggered = true
	if not triggered:
		return out
	for b2: Dictionary in beacons:
		var bpos: Vector2i = pos_of(b2)
		if bpos == cell:
			continue   # la zone d'origine est déjà centrée sur cette balise
		out.append({"from": bpos, "cells": Combat.zone_cells(bpos, int(p["zone_r"]), String(p["zone_shape"]), grid_size, pos_of(caster))})
	return out


## Pilier du Géomancien : attaque l'ennemi le plus proche dans un rayon de 4 cases.
const TOWER_RANGE: int = 4

func _tower_attacks(owner: Dictionary) -> void:
	for tw: Dictionary in terrain_of(owner):
		if String(tw.get("mech", "")) == "turret" and is_alive(tw):
			_turret_fire(owner, tw)
			continue
		if not bool(tw.get("tower", false)) or not is_alive(tw):
			continue
		var tpos: Vector2i = pos_of(tw)
		var best: Dictionary = {}
		var best_d: int = 99
		for e: Dictionary in enemies_of(owner):
			if not is_alive(e) or bool(e.get("terrain", false)) or Combat.has_status(e, "invisible"):
				continue
			var d: int = Combat.manhattan(tpos, pos_of(e))
			if d <= TOWER_RANGE and d < best_d:
				best = e
				best_d = d
		if best.is_empty():
			continue
		# V17/V19 : aligné sur les sorts des héros (/1,7)
		var base: float = (36.0 + float(owner["level"]) * 1.1) / 2.0 * _fx_mult(owner, "mech_pct")   # V73 : piliers plus puissants
		var r: Dictionary = Combat.calc_damage(owner, best, base, "mag", 0.0, false, false, 0.0, _rng)
		fx.emit("cast", {"caster": tw, "spell": "Éclat du pilier", "kind": "attack", "dtype": "mag",
			"from": tpos, "to": pos_of(best), "ranged": true, "cells": [pos_of(best)] as Array[Vector2i]})
		_apply_damage(owner, best, int(r["dmg"]), "mag", bool(r["crit"]), false)


# ═══════════════════════════════════════════════════════════════════════════
#  Artificier (V26) : mécanismes, Déclencheur, inversion
# ═══════════════════════════════════════════════════════════════════════════

const MECH_MAX := 5   # V68 : 5 mécanismes sur le terrain
const TURRET_RANGE := 5


## Mécanismes (bombes, tourelles, balise de transposition) posés par `owner`.
func mechs_of(owner: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in terrain_of(owner):
		if String(s.get("mech", "")) != "":
			out.append(s)
	return out


func _validate_mech(caster: Dictionary, mech: String) -> String:
	if mech == "swap":
		return _validate_swap(caster)
	var n: int = 0
	var turrets: int = 0
	for m: Dictionary in mechs_of(caster):
		if String(m["mech"]) == "swap":
			continue
		n += 1
		if String(m["mech"]) == "turret":
			turrets += 1
	if mech == "turret" and turrets >= (2 if int(caster["level"]) >= 65 else 1):
		return "Une seule tourelle à la fois."
	if n >= MECH_MAX:
		return "Trop de mécanismes (%d max)." % MECH_MAX
	return ""


## Garde-fou : un seul déplacement (inversion) par tour, impossible si immobilisé.
func _validate_swap(caster: Dictionary) -> String:
	if bool(caster.get("swapped", false)):
		return "Un seul déplacement par tour."
	if Combat.has_status(caster, "root"):
		return "%s est immobilisé !" % caster["name"]
	return ""


## Nature de ce que le Déclencheur peut actionner sur `cell` : bomb | turret | swap | mine | glyph | "".
func trigger_kind(caster: Dictionary, cell: Vector2i) -> String:
	var t: Dictionary = entity_at(cell)
	if not t.is_empty() and is_alive(t) and int(t.get("owner", -1)) == int(caster["uid"]) and String(t.get("mech", "")) != "":
		return String(t["mech"])
	for tr: Dictionary in traps:
		if tr["pos"] == cell and int(tr["owner"]) == int(caster["uid"]) and bool(tr.get("mine", false)):
			return "mine"
	for g: Dictionary in glyphs_of(caster):
		if (g["cells"] as Array).has(cell):
			return "glyph"
	return ""


func _turret_target(tw: Dictionary) -> Dictionary:
	if tw.is_empty():
		return {}
	var owner: Dictionary = _entity_by_uid(int(tw.get("owner", -1)))
	if owner.is_empty():
		return {}
	var tpos: Vector2i = pos_of(tw)
	var best: Dictionary = {}
	var best_d: int = 99
	for e: Dictionary in enemies_of(owner):
		if not is_alive(e) or bool(e.get("terrain", false)) or bool(e.get("beacon", false)) or Combat.has_status(e, "invisible"):
			continue
		var d: int = Combat.manhattan(tpos, pos_of(e))
		if d <= int(tw.get("turret_range", TURRET_RANGE)) and d < best_d:
			best = e
			best_d = d
	return best


func _turret_fire(owner: Dictionary, tw: Dictionary) -> bool:
	var best: Dictionary = _turret_target(tw)
	if best.is_empty():
		return false
	var base: float = (26.0 + float(owner["level"]) * 0.8) / 1.8 * _fx_mult(owner, "mech_pct") * float(tw.get("turret_mult", 1.0)) * BOMB_LEVEL_MULT[clampi(int(tw.get("bomb_level", 1)), 1, BOMB_LEVEL_MULT.size()) - 1]
	var r: Dictionary = Combat.calc_damage(owner, best, base, "phys", 0.0, false, false, 0.0, _rng)
	fx.emit("cast", {"caster": tw, "spell": "Tir de tourelle", "kind": "attack", "dtype": "phys",
		"from": pos_of(tw), "to": pos_of(best), "ranged": true, "cells": [pos_of(best)] as Array[Vector2i]})
	_apply_damage(owner, best, int(r["dmg"]), "phys", bool(r["crit"]), false)
	return true


## Explosion en croix (5 cases) : touche les ennemis de `owner`.
func _blast(owner: Dictionary, center: Vector2i, base: float, label: String) -> int:
	var cells: Array[Vector2i] = Combat.zone_cells(center, 1, "diamond", grid_size)
	fx.emit("cast", {"caster": owner, "spell": label, "kind": "attack", "dtype": "phys",
		"from": center, "to": center, "ranged": true, "cells": cells})
	var total: int = 0
	for e: Dictionary in enemies_of(owner):
		if is_alive(e) and cells.has(pos_of(e)) and not bool(e.get("terrain", false)) and not bool(e.get("beacon", false)):
			var r: Dictionary = Combat.calc_damage(owner, e, base, "phys", 0.0, false, false, 0.0, _rng)
			total += _apply_damage(owner, e, int(r["dmg"]), "phys", bool(r["crit"]), false)
	return total


## Rayon d'une explosion de bombe (cases autour, en losange). V110 : 3 cases (au lieu de 2).
const BOMB_RADIUS := 3

## V63 — Bombes à niveaux (esprit du Roublard) : une bombe posée commence au niveau 1 et
## gagne un niveau à chaque fin de tour de son poseur ; son explosion est multipliée d'autant.
## V74 : bombes ET tourelles montent de niveau (plafond 5, +1 par « Renforcement », 8 au maximum).
const BOMB_MAX_LEVEL := 5
const BOMB_LEVEL_MULT: Array[float] = [1.0, 1.3, 1.65, 2.0, 2.4, 2.8, 3.2, 3.6]


## Niveau maximal atteignable par les mécanismes d'un poseur.
func mech_cap(owner: Dictionary) -> int:
	return clampi(BOMB_MAX_LEVEL + int(owner.get("mech_cap_bonus", 0)), 1, BOMB_LEVEL_MULT.size())


func _bomb_level_up(b: Dictionary, owner: Dictionary = {}) -> void:
	var lv: int = int(b.get("bomb_level", 1))
	if owner.is_empty():
		owner = _bomb_owner(b)
	if lv >= (mech_cap(owner) if not owner.is_empty() else BOMB_MAX_LEVEL):
		return
	b["bomb_level"] = lv + 1
	fx.emit("status", {"target": b, "text": "Niveau %d !" % (lv + 1), "color": Color(1.0, 0.75, 0.25), "good": true})


# ═══════════════════════════════════════════════════════════════════════════
#  V63 — Couplage : deux mécanismes couplés et alignés tendent une barrière
# ═══════════════════════════════════════════════════════════════════════════

## V110 : le couplage est permanent — link_turns sert de drapeau (> 0 = couplé), il n'est plus décrémenté.
const LINK_TURNS := 9999
const LINK_MAX_GAP := 6      # cases libres au plus entre deux mécanismes couplés


## Mécanismes couplés (actifs) d'un propriétaire.
func _linked_mechs(owner_uid: int) -> Array:
	var out: Array = []
	for m: Dictionary in all_entities():
		if is_alive(m) and int(m.get("owner", -1)) == owner_uid and String(m.get("mech", "")) != "" and int(m.get("link_turns", 0)) > 0:
			out.append(m)
	return out


## Barrières actives : [{a, b, cells: Array[Vector2i], team, owner}] entre paires de mécanismes
## couplés du même propriétaire, alignés sur une ligne ou une colonne (2 à 7 cases d'écart).
func barriers() -> Array:
	var out: Array = []
	var owners: Dictionary = {}
	for m: Dictionary in all_entities():
		if is_alive(m) and String(m.get("mech", "")) != "" and int(m.get("link_turns", 0)) > 0:
			owners[int(m.get("owner", -1))] = true
	for uid: int in owners.keys():
		var ms: Array = _linked_mechs(uid)
		for i: int in range(ms.size()):
			for j: int in range(i + 1, ms.size()):
				var pa: Vector2i = pos_of(ms[i])
				var pb: Vector2i = pos_of(ms[j])
				if pa.x != pb.x and pa.y != pb.y:
					continue
				var gap: int = Combat.manhattan(pa, pb) - 1
				if gap < 1 or gap > LINK_MAX_GAP:
					continue
				var step := Vector2i(signi(pb.x - pa.x), signi(pb.y - pa.y))
				var cells: Array[Vector2i] = []
				var c: Vector2i = pa + step
				while c != pb:
					cells.append(c)
					c += step
				out.append({"a": ms[i], "b": ms[j], "cells": cells, "team": String(ms[i].get("team", "")), "owner": uid})
	return out


## Dégâts d'électrocution d'une barrière (lanceur = propriétaire des mécanismes).
func _barrier_shock(owner: Dictionary, t: Dictionary) -> int:
	if owner.is_empty() or t.is_empty() or not is_alive(t) or bool(t.get("terrain", false)) or bool(t.get("beacon", false)):
		return 0
	var r: Dictionary = Combat.calc_damage(owner, t, (20.0 + float(owner["level"]) * 0.6) / 1.8, "mag", 0.0, false, false, 0.0, _rng)
	var dmg: int = int(r["dmg"])
	if String(t.get("team", "")) == String(owner.get("team", "")):
		dmg = maxi(1, dmg / 2)   # alliés : électrocution divisée par 2
	fx.emit("status", {"target": t, "text": "Électrocuté", "color": Color(0.55, 0.85, 1.0)})
	return _apply_damage(owner, t, dmg, "mag", bool(r["crit"]), false)


## Traverser une barrière (ou s'arrêter dedans) électrocute : ennemis plein pot, alliés moitié.
## Une électrocution par case de barrière parcourue (marcher le long de la chaîne fait mal à chaque pas).
func _barriers_on_path(e: Dictionary, path: Array[Vector2i]) -> void:
	if _no_links() or path.is_empty() or bool(e.get("terrain", false)):
		return
	var bars: Array = barriers()
	for c: Vector2i in path:
		for b: Dictionary in bars:
			if not is_alive(e):
				return
			if (b["cells"] as Array).has(c):
				_barrier_shock(_entity_by_uid(int(b["owner"])), e)


## V110 : un tour qui commence dans une barrière électrique électrocute la créature
## (tous les personnages : ennemis plein pot, alliés moitié).
func _barrier_shock_at_turn_start(e: Dictionary) -> void:
	if _no_links() or not is_alive(e) or bool(e.get("terrain", false)) or bool(e.get("beacon", false)):
		return
	var p: Vector2i = pos_of(e)
	for b: Dictionary in barriers():
		if not is_alive(e):
			return
		if (b["cells"] as Array).has(p):
			_barrier_shock(_entity_by_uid(int(b["owner"])), e)


## Couplage : le mécanisme visé est couplé de façon permanente (V110) ; une barrière se tend
## vers chaque autre mécanisme couplé aligné. Elle reste franchissable, mais quiconque la traverse
## ou s'y trouve quand elle se forme est électrocuté (ennemis : plein pot, alliés : moitié).
func _resolve_link(caster: Dictionary, cell: Vector2i) -> String:
	var m: Dictionary = entity_at(cell)
	var before: int = barriers().size()
	m["link_turns"] = LINK_TURNS
	fx.emit("status", {"target": m, "text": "Couplé", "color": Color(0.45, 0.85, 1.0), "good": true})
	var bars: Array = barriers()
	var shocked: int = 0
	for b: Dictionary in bars:
		if b["a"] != m and b["b"] != m:
			continue
		fx.emit("cast", {"caster": caster, "spell": "Barrière", "kind": "attack", "dtype": "mag",
			"from": pos_of(b["a"]), "to": pos_of(b["b"]), "ranged": true, "cells": b["cells"]})
		for c: Vector2i in b["cells"]:
			var t: Dictionary = entity_at(c)
			if t.is_empty() or not is_alive(t) or bool(t.get("terrain", false)):
				continue
			_barrier_shock(caster, t)
			shocked += 1
	var made: int = bars.size() - before
	if made > 0:
		return "%s tend %d barrière(s)%s." % [caster["name"], made, (" — %d électrocuté(s)" % shocked) if shocked > 0 else ""]
	return "%s couple %s : alignez un 2e mécanisme couplé pour tendre une barrière." % [caster["name"], String(m.get("classe", "un mécanisme"))]


## Propriétaire d'une bombe, même s'il est tombé entre-temps (cimetière compris).
func _bomb_owner(bomb: Dictionary) -> Dictionary:
	var uid: int = int(bomb.get("owner", -1))
	var o: Dictionary = _entity_by_uid(uid)
	if not o.is_empty():
		return o
	for d: Dictionary in graveyard:
		if int(d.get("uid", -2)) == uid:
			return d
	return {}


## Explosion d'une bombe (rayon 2) : ennemis = dégâts pleins, autres bombes = dégâts pleins
## (réaction en chaîne si elles sont détruites), alliés (lanceur compris) = moitié.
func _mech_explode(owner: Dictionary, bomb: Dictionary) -> void:
	if bool(bomb.get("exploded", false)):
		return
	bomb["exploded"] = true
	if owner.is_empty():
		owner = _bomb_owner(bomb)
	if owner.is_empty():
		bomb["current_pv"] = 0
		return
	var center: Vector2i = pos_of(bomb)
	var blv: int = clampi(int(bomb.get("bomb_level", 1)), 1, BOMB_LEVEL_MULT.size())
	var base: float = (34.0 + float(owner["level"]) * 1.0) / 1.8 * _fx_mult(owner, "mech_pct") * float(bomb.get("bomb_mult", 1.0)) * BOMB_LEVEL_MULT[blv - 1]
	var radius: int = int(bomb.get("bomb_radius", BOMB_RADIUS))
	var st_id: String = String(bomb.get("bomb_status", ""))
	var cells: Array[Vector2i] = Combat.zone_cells(center, radius, "diamond", grid_size)
	fx.emit("cast", {"caster": owner, "spell": "Explosion", "kind": "attack", "dtype": "phys",
		"from": center, "to": center, "ranged": true, "cells": cells})
	var dealt: int = 0
	var chain: Array = []
	for e: Dictionary in all_entities():
		if e == bomb or not is_alive(e) or not cells.has(pos_of(e)) or bool(e.get("beacon", false)):
			continue
		var is_bomb: bool = String(e.get("mech", "")) == "bomb"
		if bool(e.get("terrain", false)) and not is_bomb:
			continue
		var r: Dictionary = Combat.calc_damage(owner, e, base, "phys", 0.0, false, false, 0.0, _rng)
		var dmg: int = int(r["dmg"])
		if not is_bomb and String(e.get("team", "")) == String(owner.get("team", "")):
			dmg = maxi(1, dmg / 2)
		dealt += _apply_damage(owner, e, dmg, "phys", bool(r["crit"]), false)
		if st_id != "" and not is_bomb and String(e.get("team", "")) != String(owner.get("team", "")) and is_alive(e):
			var sv: float = maxf(1.0, base * 0.25) if st_id == "burn" else 1.0
			_apply_status(owner, e, st_id, int(bomb.get("bomb_status_turns", 1)), sv)
		if is_bomb and int(e["current_pv"]) <= 0:
			chain.append(e)
	message_requested.emit("La bombe niv. %d explose ! (%d dégâts)" % [blv, dealt])
	bomb["current_pv"] = 0
	for b: Dictionary in chain:
		message_requested.emit("Réaction en chaîne !")
		_mech_explode({}, b)


## Une bombe détruite (par une attaque, ou une autre explosion) explose à son tour.
func _explode_destroyed_bombs() -> void:
	var again: bool = true
	while again:
		again = false
		for arr: Array in [players, enemies, summons]:
			for x: Dictionary in arr.duplicate():
				if String(x.get("mech", "")) == "bomb" and int(x["current_pv"]) <= 0 \
						and not bool(x.get("exploded", false)) and not bool(x.get("dead", false)):
					_mech_explode({}, x)
					again = true


## Inversion : l'Artificier et sa balise échangent leur place (1 fois par tour).
## V561 : ruée — le lanceur avance en ligne droite vers `cell` et s'arrête au contact de la cible
## (ou devant le premier obstacle). Aucun PM dépensé ; les cases parcourues nourrissent l'élan.
func _dash_toward(caster: Dictionary, cell: Vector2i) -> int:
	var start: Vector2i = pos_of(caster)
	if Combat.has_status(caster, "root"):
		return 0
	var dir: Vector2i = Combat.dir_to(start, cell)
	if dir == Vector2i.ZERO:
		return 0
	var path: Array[Vector2i] = [start]
	var cur: Vector2i = start
	for _i: int in range(Combat.manhattan(start, cell)):
		var nxt: Vector2i = cur + dir
		if nxt == cell or not _in_bounds(nxt) or obstacles.has(nxt) or grid[nxt.y][nxt.x] != null:
			break
		cur = nxt
		path.append(cur)
	if cur == start:
		return 0
	grid[start.y][start.x] = null
	grid[cur.y][cur.x] = caster
	caster["x"] = cur.x
	caster["y"] = cur.y
	caster.erase("aim_dir")
	caster["facing"] = dir
	caster["elan"] = int(caster.get("elan", 0)) + path.size() - 1
	fx.emit("move", {"entity": caster, "path": path, "from": start})
	entity_moved.emit(caster, start, cur)
	if _mastery_combat_active():
		_refresh_board_markers()
	_glyphs_on_path(caster, path)
	_barriers_on_path(caster, path)
	_check_traps(caster)
	_take_orbs(caster, path)
	return path.size() - 1


## V561 : [échange] — le lanceur et sa cible (alliée ou ennemie) échangent leurs places.
func _swap_with_target(caster: Dictionary, t: Dictionary) -> void:
	if t.is_empty() or not is_alive(t) or bool(t.get("terrain", false)) or bool(t.get("beacon", false)) \
			or bool(t.get("static", false)) or int(t.get("span", 1)) > 1:
		return
	var b: Vector2i = pos_of(t)
	_do_swap(caster, t)
	caster["swapped"] = false   # ce n'est pas la Transposition : elle reste disponible
	if is_alive(t) and pos_of(t) != b:
		_check_traps(t)


func _do_swap(caster: Dictionary, m: Dictionary) -> void:
	var a: Vector2i = pos_of(caster)
	var b: Vector2i = pos_of(m)
	grid[a.y][a.x] = m
	grid[b.y][b.x] = caster
	caster["x"] = b.x
	caster["y"] = b.y
	m["x"] = a.x
	m["y"] = a.y
	caster["swapped"] = true
	fx.emit("teleport", {"entity": caster, "from": a, "to": b})
	fx.emit("teleport", {"entity": m, "from": b, "to": a})
	entity_moved.emit(caster, a, b)
	_check_traps(caster)


func _detonate_mine(owner: Dictionary, cell: Vector2i) -> void:
	for tr: Dictionary in traps.duplicate():
		if tr["pos"] == cell and int(tr["owner"]) == int(owner["uid"]) and bool(tr.get("mine", false)):
			traps.erase(tr)
			fx.emit("trap_trigger", {"cell": cell})
			_blast(owner, cell, float(tr["dmg"]) * 1.4, "Mine")


func _retrigger_glyph(owner: Dictionary, cell: Vector2i) -> void:
	for g: Dictionary in glyphs_of(owner):
		if (g["cells"] as Array).has(cell):
			g["last"] = {}
			for e: Dictionary in all_entities():
				if is_alive(e) and (g["cells"] as Array).has(pos_of(e)):
					_glyph_apply(g, e)
			return


func _resolve_trigger(caster: Dictionary, cell: Vector2i) -> String:
	var kind: String = trigger_kind(caster, cell)
	var t: Dictionary = entity_at(cell)
	match kind:
		"bomb":
			_mech_explode(caster, t)
			remove_entity_from_grid(t)
		"turret":
			_turret_fire(caster, t)
		"swap":
			_do_swap(caster, t)
		"mine":
			_detonate_mine(caster, cell)
		"glyph":
			_retrigger_glyph(caster, cell)
	return "%s déclenche un mécanisme." % caster["name"]


## V73 : Rappel de pierre — la construction visée (pilier, ou muraille entière) rentre sous terre.
func _resolve_recall_build(caster: Dictionary, cell: Vector2i) -> String:
	var t: Dictionary = entity_at(cell)
	var bid: int = int(t.get("build", t.get("uid", -1)))
	var cells: Array[Vector2i] = []
	for s: Dictionary in terrain_of(caster).duplicate():
		if String(s.get("mech", "")) == "" and int(s.get("build", s.get("uid", -2))) == bid:
			cells.append(pos_of(s))
			remove_entity_from_grid(s)
	fx.emit("beacon", {"from": cell, "cells": cells})
	return "%s fait rentrer %s sous terre." % [caster["name"], String(t.get("classe", "une construction"))]


## V68 : Rappel — le mécanisme visé disparaît sans se déclencher (libère une place).
func _resolve_recall_mech(caster: Dictionary, cell: Vector2i) -> String:
	if trigger_kind(caster, cell) == "mine":
		for tr: Dictionary in traps.duplicate():
			if tr["pos"] == cell and int(tr["owner"]) == int(caster["uid"]):
				traps.erase(tr)
		fx.emit("beacon", {"from": cell, "cells": [cell] as Array[Vector2i]})
		return "%s récupère une mine." % caster["name"]
	var t: Dictionary = entity_at(cell)
	t["exploded"] = true   # une bombe rappelée n'explose pas
	remove_entity_from_grid(t)
	fx.emit("beacon", {"from": cell, "cells": [cell] as Array[Vector2i]})
	return "%s rappelle %s." % [caster["name"], String(t.get("classe", "un mécanisme"))]


## V74 : Renforcement — soigne tous les mécanismes et relève de 1 le niveau maximal qu'ils peuvent atteindre.
func _resolve_reinforce(caster: Dictionary) -> String:
	caster["mech_cap_bonus"] = int(caster.get("mech_cap_bonus", 0)) + (1 if mech_cap(caster) < BOMB_LEVEL_MULT.size() else 0)
	var n: int = 0
	for m: Dictionary in mechs_of(caster):
		m["current_pv"] = int(m["max_pv"])
		fx.emit("status", {"target": m, "text": "Niv. max %d" % mech_cap(caster), "color": Color(0.5, 0.9, 1.0), "good": true})
		n += 1
	return "%s renforce %d mécanisme(s) (niveau max %d)." % [caster["name"], n, mech_cap(caster)]


func trigger_all_count(caster: Dictionary) -> int:
	var n: int = 0
	for m: Dictionary in mechs_of(caster):
		if String(m["mech"]) != "swap":
			n += 1
	for tr: Dictionary in traps:
		if int(tr["owner"]) == int(caster["uid"]) and bool(tr.get("mine", false)):
			n += 1
	return n + glyphs_of(caster).size()


func _resolve_trigger_all(caster: Dictionary) -> String:
	for m: Dictionary in mechs_of(caster):
		match String(m["mech"]):
			"bomb":
				_mech_explode(caster, m)
				remove_entity_from_grid(m)
			"turret":
				_turret_fire(caster, m)
	for tr: Dictionary in traps.duplicate():
		if int(tr["owner"]) == int(caster["uid"]) and bool(tr.get("mine", false)):
			_detonate_mine(caster, tr["pos"])
	for g: Dictionary in glyphs_of(caster):
		_retrigger_glyph(caster, g["center"])
	return "%s déclenche tout son arsenal !" % caster["name"]


func _resolve_revive(caster: Dictionary, _spell: Dictionary, p: Dictionary) -> String:
	var dead: Dictionary = graveyard.pop_back()
	var spot := Vector2i(-1, -1)
	var cpos: Vector2i = pos_of(caster)
	var best: int = 99
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var c := Vector2i(x, y)
			if is_free(c) and Combat.manhattan(c, cpos) < best:
				best = Combat.manhattan(c, cpos)
				spot = c
	if spot == Vector2i(-1, -1):
		graveyard.append(dead)
		return "Pas de place pour ressusciter."
	dead["dead"] = false
	dead["current_pv"] = mini(int(dead["max_pv"]), int(p["heal"]))
	dead["statuses"] = []
	dead["x"] = spot.x
	dead["y"] = spot.y
	players.append(dead)
	grid[spot.y][spot.x] = dead
	var idx: int = turn_order.find(caster)
	turn_order.insert(idx + 1 if idx >= 0 else turn_order.size(), dead)
	fx.emit("summon", {"entity": dead})
	return "%s ressuscite %s !" % [caster["name"], dead["name"]]


# ── Téléportation ──────────────────────────────────────────────────────────

func _teleport_landing(caster: Dictionary, p: Dictionary, cell: Vector2i) -> Vector2i:
	var cpos: Vector2i = pos_of(caster)
	match String(p["tele"]):
		"group":
			return cell if is_free(cell) else Vector2i(-1, -1)
		"behind":
			var behind: Vector2i = cell + Combat.dir_to(cpos, cell)
			if is_free(behind):
				return behind
	var best := Vector2i(-1, -1)
	var bd: int = 99
	for d: Vector2i in Combat.DIRS:
		var c: Vector2i = cell + d
		if is_free(c) and Combat.manhattan(c, cpos) < bd:
			best = c
			bd = Combat.manhattan(c, cpos)
	return best


func _teleport_entity(e: Dictionary, to: Vector2i) -> void:
	var from: Vector2i = pos_of(e)
	# V498 : la case d'origine n'est vidée que si elle porte encore l'unité. Une position devenue
	# périmée (téléportation en chaîne, placement de test) ne doit pas chasser l'unité qui l'occupe.
	if _in_bounds(from):
		var cur: Variant = grid[from.y][from.x]
		if cur == null or is_same(cur, e):
			grid[from.y][from.x] = null
	grid[to.y][to.x] = e
	e["x"] = to.x
	e["y"] = to.y
	fx.emit("teleport", {"entity": e, "from": from, "to": to})
	entity_moved.emit(e, from, to)
	if _mastery_combat_active():
		_refresh_board_markers()
	_check_traps(e)
	_refresh_board_markers()


func _resolve_teleport(caster: Dictionary, _spell: Dictionary, p: Dictionary, cell: Vector2i) -> String:
	caster["swapped"] = true      # V501 : la téléportation compte comme le déplacement du tour
	var landing: Vector2i = _teleport_landing(caster, p, cell)
	if p["tele"] == "group":
		# V503 : le lanceur occupe la case d'arrivée, puis chaque allié vivant se pose au plus près.
		# Les constructions et les balises restent où elles sont (ce ne sont pas des troupes).
		_teleport_entity(caster, landing)
		var cells: Array[Vector2i] = []
		for y: int in range(grid_size):
			for x: int in range(grid_size):
				var c := Vector2i(x, y)
				if is_free(c):
					cells.append(c)
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Combat.manhattan(a, landing) < Combat.manhattan(b, landing))
		var moved: int = 0
		for a: Dictionary in entities_of_team(String(caster["team"])):
			if int(a["uid"]) == int(caster["uid"]) or not is_alive(a) \
					or bool(a.get("terrain", false)) or bool(a.get("beacon", false)):
				continue
			for c: Vector2i in cells:
				if is_free(c):
					_teleport_entity(a, c)
					moved += 1
					break
		return "%s téléporte l'équipe (%d allié(s)) !" % [caster["name"], moved]
	caster.erase("aim_dir")
	caster["facing"] = Combat.dir_to(landing, cell)
	_teleport_entity(caster, landing)
	return "%s se téléporte !" % caster["name"]


# ── Poussée ────────────────────────────────────────────────────────────────

## Combos de placement : ce qu'une poussée / attirance de `tgt` le long de `path` lui ferait traverser
## de la part du camp adverse (piège à l'arrivée, barrière électrique, glyphe). Vide si rien.
func push_combos(caster: Dictionary, tgt: Dictionary, path: Array) -> Array[String]:
	var out: Array[String] = []
	if path.is_empty() or caster.is_empty() or String(caster.get("team", "")) == String(tgt.get("team", "")):
		return out
	var team: String = String(tgt.get("team", ""))
	var dest: Vector2i = path[path.size() - 1]
	for t: Dictionary in traps:
		if t["pos"] == dest and String(t["team"]) != team:
			out.append("piège")
			break
	if not _no_links():
		for b: Dictionary in barriers():
			if String(b["team"]) == team:
				continue
			var hit: bool = false
			for c: Vector2i in path:
				if (b["cells"] as Array).has(c):
					hit = true
					break
			if hit:
				out.append("barrière")
				break
	for g: Dictionary in glyphs:
		if String(g["team"]) == team or (g.get("foes", {}) as Dictionary).is_empty():
			continue
		var gh: bool = false
		for c2: Vector2i in path:
			if (g["cells"] as Array).has(c2):
				gh = true
				break
		if gh:
			out.append("glyphe")
			break
	return out


## Une pousse liée au Gardien, hors de la liste des gains. Sa disparition
## ne conditionne jamais la victoire. On laisse les sorties des héros libres.
func _sprout(e: Dictionary) -> void:
	if e.get("tharok_phase",0) != 2 or e.has("sprouted"):
		return
	e.sprouted = true
	for dir: Vector2i in Combat.DIRS:
		var cell := pos_of(e)+dir
		if not is_free(cell) or players.any(func(h: Dictionary) -> bool: return Combat.manhattan(pos_of(h),cell) <= 1):
			continue
		var sprout := _base_entity("Rejeton de Tharok","Enemy","enemy","Troll",e.level,cell)
		var hp := maxi(1,roundi(e.max_pv*0.065))
		var power := maxi(1,roundi(e.force*0.31))
		sprout.merge({"max_pv":hp,"current_pv":hp,"max_pa":2,"current_pa":0,"max_pm":1,"current_pm":0,
			"force":power,"agility":0,"intelligence":power,"defense":0,"wisdom":0,"color":Color("9adc54"),
			"sprout_of":e.uid,"init":e.get("init",0.0),
			"spells":[Combat._mk("Écharde",2,2,"%d dégâts" % power)]},true)
		grid[cell.y][cell.x] = sprout
		enemies.append(sprout)
		turn_order.append(sprout)
		fx.emit("summon",{"entity":sprout})
		return


func _drop_sprout(e: Dictionary) -> void:
	for ally: Dictionary in enemies:
		if ally.get("sprout_of",-1) == e.uid:
			ally.current_pv = 0


## Les racines apparaissent après la résolution du tour précédent. Toute l'équipe
## peut répondre avant le prochain tour du Gardien. La pousse liée est exclue du butin.
func _announce_roots(e: Dictionary) -> void:
	if not e.has("roots_due") or not is_alive(e) or Combat.has_status(e, "stun"):
		return
	var cells: Array[Vector2i] = []
	for hero: Dictionary in players:
		if hero.get("entity_type") != "Summon" and SylveEncounter.visible(self, e, hero):
			cells.append(pos_of(hero))
	if cells.is_empty():
		return
	if pending_danger_of(e):
		return
	e.erase("roots_due")
	var finale: bool = e.get("tharok_phase",1) == 3
	if finale:
		# Une ligne perpendiculaire au rayon. Les diagonales restent libres.
		for center: Vector2i in cells.duplicate():
			var delta := center-pos_of(e)
			var side := Vector2i.DOWN if absi(delta.x) >= absi(delta.y) else Vector2i.RIGHT
			for c: Vector2i in [center+side,center-side]:
				if _in_bounds(c) and not obstacles.has(c) and not cells.has(c):
					cells.append(c)
	else:
		_sprout(e)
	var strength := maxi(1, ceili(float(e.max_pv) * (0.06 if finale else 0.08)))
	var title := "Dernier souffle" if finale else "Racines du Gardien"
	e.roots_armed = strength
	dangers.append({"owner": e.uid, "team": e.team, "cells": cells, "dtype": "phys",
		"base": (1.38 if finale else 0.95) * float(e.get("force", 10)), "name":title, "sylve_roots":true, "finale":finale})
	message_requested.emit("%s ! Quittez le rouge pour étourdir Tharok ou infligez %d dégâts directs avant son tour." % [title,strength])
	fx.emit("status", {"target": e, "text": "Racines · %d PV" % strength, "color": Color(0.94, 0.58, 0.19)})
	state_changed.emit()


func _strike_roots(e: Dictionary, damage: int) -> void:
	e.roots_armed = int(e.roots_armed) - damage
	if e.roots_armed > 0:
		fx.emit("status", {"target": e, "text": "Racines · %d PV" % e.roots_armed, "color": Color(0.94, 0.58, 0.19)})
		return
	for i in range(dangers.size() - 1, -1, -1):
		if dangers[i].get("sylve_roots", false) and dangers[i].owner == e.uid:
			dangers.remove_at(i)
	e.erase("roots_armed")
	_expose_guardian(e)
	state_changed.emit()


func _expose_guardian(e: Dictionary) -> void:
	Combat.add_status(e, "def_down", 2, 40)
	fx.emit("status", {"target": e, "text": "Racines rompues · −40 % défense", "color": Color(0.93, 0.81, 0.34)})


func _check_boss_phase(e: Dictionary) -> void:
	if not e.get("boss",false) or not is_alive(e):
		return
	var guardian: bool = e.has("tharok_phase") and fight_dungeon_room == Dungeons.ROOMS
	var fraction := hp_ratio(e)
	if guardian and fraction <= 0.30 and e.tharok_phase < 3:
		e.tharok_phase = 3
		# Une seule préparation, même si les deux seuils sont franchis d'un coup.
		e.roots_due = true
		if e.get("fury",false):
			fx.emit("boss_phase",{"entity":e,"phase":3})
			message_requested.emit("Dernier souffle ! Écartez-vous des autres héros.")
			return
	if e.get("fury",false) or fraction > (0.65 if guardian else 0.5):
		return
	e["fury"] = true
	if guardian:
		e.tharok_phase = maxi(2,e.tharok_phase)
		Music.play("combat_forest_2")
	if fight_dungeon_room == Dungeons.ROOMS and active_save.get("campaign_mode") == "adventure":
		match e.get("nation_boss", ""):
			"Forêt":
				e.roots_due = true
			"Brasier":
				e.fissure_due = true
	e["max_pa"] = int(e["max_pa"]) + 1
	e["max_pm"] = int(e["max_pm"]) + 1
	Combat.add_status(e, "dmg_up", 99, BOSS_FURY_PCT)
	fx.emit("boss_phase", {"entity":e,"phase":e.get("tharok_phase",0)})
	message_requested.emit("☠ %s entre en furie ! (+%d %% de dégâts, +1 PA, +1 PM)" % [String(e.get("name", "")), int(BOSS_FURY_PCT)])


## Début de chaque nouveau tour de jeu (combats d'Aventure) : orbes bonus.
## (Déc. 2026 : plus de renfort ennemi au tour 3 — il donnait l'impression qu'un monstre revenait
## à la vie. Seuls les boss font apparaître des sbires, avec leurs sorts d'invocation.)
## V480 : case de la rune — la plus proche du centre, libre d'obstacle et sans occupant
## (sinon le héros posé dessus la tiendrait sans avoir à se déplacer).
func _pick_rune_cell() -> Vector2i:
	var mid: int = grid_size / 2
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 999
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var c := Vector2i(x, y)
			if not is_free(c):
				continue
			var d: int = absi(x - mid) + absi(y - mid)
			if d < best_d:
				best_d = d
				best = c
	return best


func _cell_label(c: Vector2i) -> String:
	return "(%d, %d)" % [c.x + 1, c.y + 1]


## Un héros vivant occupe-t-il la rune ?
func _rune_held() -> bool:
	if objective_cell.x < 0:
		return false
	for p: Dictionary in players:
		if is_alive(p) and pos_of(p) == objective_cell:
			return true
	return false


## V480 : la rune doit être tenue à chaque fin de round (à partir du 3e) sinon l'objectif est perdu.
func _check_objective_hold() -> void:
	if String(fight_objective.get("kind", "")) != "hold" or _rune_lost:
		return
	if objective_cell.x < 0 or turn_count < 3 or _rune_held():
		return
	_rune_lost = true
	message_requested.emit("◆ Rune du centre perdue : aucun héros ne la tenait en fin de round.")
	state_changed.emit()


# ── Passe 02 (03) : objectifs de victoire alternatifs ─────────────────────────────────────────────
## survive : survivre N rounds à l'assaut · protect : un héros désigné doit survivre ·
## hold : tenir la rune N rounds consécutifs. Condition de fin uniquement — aucun calcul modifié.

const GOAL_SURVIVE_ROUNDS := 5
const GOAL_HOLD_ROUNDS := 3


func _setup_combat_goal() -> void:
	_goal_hold = 0
	_protect_uid = -1
	if combat_goal.is_empty():
		return
	match String(combat_goal.get("kind", "")):
		"survive":
			var n: int = maxi(1, int(combat_goal.get("rounds", GOAL_SURVIVE_ROUNDS)))
			message_requested.emit("⚑ Objectif de victoire : survivre %d rounds à l'assaut !" % n)
		"protect":
			var prot: Dictionary = _entity_by_uid(int(combat_goal.get("uid", -1)))
			if prot.is_empty() and not players.is_empty():
				prot = players[0]
			if prot.is_empty():
				combat_goal = {}
				return
			combat_goal["uid"] = int(prot["uid"])
			combat_goal["name"] = String(prot.get("name", ""))
			_protect_uid = int(prot["uid"])
			message_requested.emit("⚑ Objectif de victoire : %s doit survivre au combat !" % String(prot.get("name", "?")))
		"hold":
			var n2: int = maxi(1, int(combat_goal.get("rounds", GOAL_HOLD_ROUNDS)))
			if objective_cell.x < 0:
				objective_cell = _pick_rune_cell()
			message_requested.emit("⚑ Objectif de victoire : tenir la rune dorée %d rounds de suite !" % n2)


## Fin de round : compte les rounds survécus / la rune tenue, et déclare la victoire si l'objectif est atteint.
func _check_goal_rounds() -> void:
	if game_over or combat_goal.is_empty():
		return
	match String(combat_goal.get("kind", "")):
		"survive":
			var n: int = maxi(1, int(combat_goal.get("rounds", GOAL_SURVIVE_ROUNDS)))
			if turn_count - 1 >= n:
				_win_by_goal("Objectif tenu : %d rounds survécus ! VICTOIRE !" % n)
		"hold":
			if objective_cell.x < 0:
				return
			if _rune_held():
				_goal_hold += 1
				var n2: int = maxi(1, int(combat_goal.get("rounds", GOAL_HOLD_ROUNDS)))
				if _goal_hold >= n2:
					_win_by_goal("Objectif tenu : rune gardée %d rounds ! VICTOIRE !" % n2)
			else:
				if _goal_hold > 0:
					message_requested.emit("⚑ Rune non tenue ce round : le compteur repart de zéro.")
				_goal_hold = 0


## L'unité protégée est tombée : défaite immédiate (même si des héros restent debout).
func _check_protect_goal() -> void:
	if game_over or _protect_uid < 0:
		return
	var prot: Dictionary = _entity_by_uid(_protect_uid)
	if prot.is_empty() or not is_alive(prot):
		_lose_by_goal("%s est tombé : l'objectif de protection a échoué. DÉFAITE !" % String(prot.get("name", "Le protégé")))


func _win_by_goal(text: String) -> void:
	game_over = true
	victory = true
	if not active_save.is_empty() and active_slot >= 0:
		ProgressionManager.register_victory(active_save, _combat_result_info())
		ProgressionManager.write_save(active_slot, active_save)
	SlowMo.reset()
	game_ended.emit(true)
	message_requested.emit(text)


func _lose_by_goal(text: String) -> void:
	game_over = true
	victory = false
	if not active_save.is_empty() and active_slot >= 0:
		ProgressionManager.register_defeat(active_save, _combat_result_info())
		ProgressionManager.write_save(active_slot, active_save)
	SlowMo.reset()
	game_ended.emit(false)
	message_requested.emit(text)


func _round_events() -> void:
	if game_over:
		return
	_expire_terrain()
	_check_objective_hold()
	_check_goal_rounds()
	if not board_events:
		return
	if turn_count >= 2 and turn_count % 2 == 0 and orbs.size() < 2:
		_spawn_orb("pa" if (turn_count / 2) % 2 == 1 else "soin")


## Orbe sur une case libre « disputée » : à peu près à même distance des deux camps.
func _spawn_orb(kind: String) -> void:
	var best: Array[Vector2i] = []
	var best_score: float = 1e9
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var c := Vector2i(x, y)
			if obstacles.has(c) or grid[y][x] != null or _orb_at(c) >= 0:
				continue
			var trap_here: bool = false
			for t: Dictionary in traps:
				if t["pos"] == c:
					trap_here = true
			if trap_here:
				continue
			var dp: int = _min_dist(c, players)
			var de: int = _min_dist(c, enemies)
			if dp < 2 or de < 2:
				continue
			var score: float = absf(float(dp - de)) * 2.0 + float(dp + de) * 0.25
			if score < best_score - 0.01:
				best_score = score
				best = [c]
			elif absf(score - best_score) <= 0.01:
				best.append(c)
	if best.is_empty():
		return
	var orb: Dictionary = {"pos": best[_rng.randi_range(0, best.size() - 1)], "kind": kind}
	orbs.append(orb)
	fx.emit("orb_spawn", {"orb": orb})
	message_requested.emit("✦ Un orbe %s apparaît sur le plateau !" % ("de +2 PA" if kind == "pa" else "de soin"))


func _min_dist(c: Vector2i, arr: Array) -> int:
	var m: int = 99
	for e: Dictionary in arr:
		if is_alive(e):
			m = mini(m, Combat.manhattan(c, pos_of(e)))
	return m


func _orb_at(c: Vector2i) -> int:
	for i: int in range(orbs.size()):
		if orbs[i]["pos"] == c:
			return i
	return -1


## Ramasse le premier orbe du trajet (héros et monstres, pas les invocations).
func _take_orbs(e: Dictionary, path: Array) -> void:
	if orbs.is_empty() or not is_alive(e) or String(e.get("entity_type", "")) == "Summon":
		return
	for c: Vector2i in path:
		var i: int = _orb_at(c)
		if i < 0:
			continue
		var orb: Dictionary = orbs[i]
		orbs.remove_at(i)
		fx.emit("orb_take", {"orb": orb, "entity": e})
		if String(orb["kind"]) == "pa":
			e["current_pa"] = int(e["current_pa"]) + 2
			fx.emit("status", {"target": e, "text": "+2 PA", "color": Color(0.45, 0.75, 1.0)})
			message_requested.emit("✦ %s ramasse un orbe : +2 PA !" % String(e.get("name", "")))
		else:
			_do_heal({}, e, roundi(float(e["max_pv"]) * 0.2))
			message_requested.emit("✦ %s ramasse un orbe de soin !" % String(e.get("name", "")))
		return


## V109 : trajet que suivrait `tgt` s'il était poussé (ou attiré si `pull`) de `n` cases, sans rien modifier.
## Renvoie {path, collided, block} ({} si la direction est indéterminée). L'attirance ne « heurte » pas le lanceur.
func preview_displacement(caster: Dictionary, tgt: Dictionary, n: int, pull: bool = false) -> Dictionary:
	var dir: Vector2i = Combat.dir_to(pos_of(caster), pos_of(tgt))
	if dir == Vector2i.ZERO:
		return {}
	if pull:
		dir = -dir
	var path: Array[Vector2i] = []
	var collided: bool = false
	var block: Vector2i = Vector2i(-1, -1)
	for i: int in range(n):
		var nxt: Vector2i = pos_of(tgt) + dir * (path.size() + 1)
		if not _in_bounds(nxt) or obstacles.has(nxt) or grid[nxt.y][nxt.x] != null:
			collided = not pull
			block = nxt
			break
		path.append(nxt)
	return {"path": path, "collided": collided, "block": block}


## `pull` = true : la cible est attirée vers le lanceur (V108). Elle s'arrête au contact sans dégâts de collision.
func _push(caster: Dictionary, tgt: Dictionary, n: int, pull: bool = false) -> void:
	var dir: Vector2i = Combat.dir_to(pos_of(caster), pos_of(tgt))
	if dir == Vector2i.ZERO:
		return
	if pull:
		dir = -dir
	var path: Array[Vector2i] = []
	var collided: bool = false
	var coll_dmg: int = 0
	var other: Dictionary = {}
	for i: int in range(n):
		var nxt: Vector2i = pos_of(tgt) + dir * (path.size() + 1)
		if not _in_bounds(nxt) or obstacles.has(nxt) or grid[nxt.y][nxt.x] != null:
			collided = true
			coll_dmg = 0 if pull else 15 * (n - i) + int(float(caster["level"]) / 3.0)
			if _in_bounds(nxt):
				other = entity_at(nxt)
			break
		path.append(nxt)
	var from: Vector2i = pos_of(tgt)
	var combos: Array[String] = push_combos(caster, tgt, path)
	if not path.is_empty():
		var dest: Vector2i = path[path.size() - 1]
		grid[from.y][from.x] = null
		grid[dest.y][dest.x] = tgt
		tgt["x"] = dest.x
		tgt["y"] = dest.y
		if _mastery_combat_active():
			_refresh_board_markers()
	if not path.is_empty() or collided:
		fx.emit("push", {"entity": tgt, "path": path, "from": from, "collided": collided, "dir": dir})
	if collided and coll_dmg > 0:
		var block := from + dir * (path.size() + 1)
		if obstacles.get(block) == SylveEncounter.BARRELS:
			obstacles.erase(block)
			message_requested.emit("Le choc brise les tonneaux !")
		_apply_damage(caster, tgt, coll_dmg, "fall", false, false, true)
		if not other.is_empty():
			_apply_damage(caster, other, coll_dmg, "fall", false, false, true)
	if not path.is_empty():
		# Combo de placement : la cible est projetée dans un piège, une barrière ou un glyphe adverse
		# → bannière et +25 % sur ce que ça déclenche.
		if not combos.is_empty():
			fx.emit("combo", {"entity": tgt, "caster": caster, "kinds": combos})
			message_requested.emit("COMBO ! %s projeté dans : %s" % [String(tgt.get("name", "")), ", ".join(combos)])
			_combo_mult = COMBO_MULT
		_glyphs_on_path(tgt, path)
		_barriers_on_path(tgt, path)
		_check_traps(tgt)
		_combo_mult = 1.0
		_take_orbs(tgt, path)


# ═══════════════════════════════════════════════════════════════════════════
#  Morts, fin de partie
# ═══════════════════════════════════════════════════════════════════════════

func _check_deaths() -> void:
	_explode_destroyed_bombs()
	if not dangers.is_empty():
		var alive_d: Array = []
		for dz: Dictionary in dangers:
			var o: Dictionary = _entity_by_uid(int(dz["owner"]))
			if not o.is_empty() and int(o.get("current_pv", 0)) > 0:
				alive_d.append(dz)
		dangers = alive_d
	for boss: Dictionary in enemies:
		if boss.has("tharok_phase") and not is_alive(boss):
			_drop_sprout(boss)
	var dead: Array = []
	for arr: Array in [players, enemies, summons]:
		for x: Dictionary in arr:
			if int(x["current_pv"]) <= 0 and not x.get("dead", false):
				dead.append(x)
	for x: Dictionary in dead:
		# V42 : talent « Second souffle » — le héros renaît avec un % de PV (1 fois/combat)
		var revive_pct: int = int(x.get("fx", {}).get("talent_revive_pct", 0))
		if x["entity_type"] == "Player" and revive_pct > 0 and not x.get("talent_revived", false):
			x["talent_revived"] = true
			x["dead"] = false
			x["current_pv"] = maxi(1, roundi(float(x["max_pv"]) * float(revive_pct) / 100.0))
			x["is_active"] = false
			fx.emit("heal", {"target": x, "amount": int(x["current_pv"]), "pv_after": int(x["current_pv"]), "text": "Second souffle"})
			message_requested.emit("★ %s renaît avec %d PV !" % [x["name"], int(x["current_pv"])])
			_refresh_grid()
			continue
		x["dead"] = true
		x["current_pv"] = 0
		x["is_active"] = false
		var p: Vector2i = pos_of(x)
		if _in_bounds(p) and grid[p.y][p.x] == x:
			grid[p.y][p.x] = null
		players.erase(x)
		enemies.erase(x)
		summons.erase(x)
		var idx: int = turn_order.find(x)
		if idx >= 0:
			turn_order.remove_at(idx)
			if idx <= _turn_index:
				_turn_index -= 1
		if x["entity_type"] == "Player":
			graveyard.append(x)
		fx.emit("death", {"entity": x})
		if x["team"] == "enemy":
			message_requested.emit("%s est vaincu !" % x["name"])
		else:
			message_requested.emit("%s est tombé !" % x["name"])
		# V482 : le chef tombe — ses troupes perdent l'aura et encaissent 10 % de dégâts en moins.
		if Combat.has_status(x, "chief"):
			var shaken: int = 0
			for a: Dictionary in all_entities():
				if a == x or not is_alive(a) or String(a["team"]) != String(x["team"]):
					continue
				_apply_status({}, a, "demoralise", 2, 10.0)
				shaken += 1
			if shaken > 0:
				message_requested.emit("☗ Chef abattu : ses troupes sont démoralisées (−10 % de dégâts, 2 tours).")
	if not dead.is_empty():
		check_game_over()
		if not game_over:
			_check_protect_goal()
		if not game_over and not active_entity.is_empty() and not is_alive(active_entity):
			active_entity = {}


func remove_entity_from_grid(entity: Dictionary) -> void:
	entity["current_pv"] = 0
	_check_deaths()
	_refresh_grid()


func check_game_over() -> void:
	if game_over:
		return
	var alive_p: int = 0
	for p: Dictionary in players:
		if is_alive(p):
			alive_p += 1
	var alive_e: int = 0
	for e: Dictionary in enemies:
		if is_alive(e):
			alive_e += 1
	if alive_p == 0:
		game_over = true
		victory = false
		if not active_save.is_empty() and active_slot >= 0:
			ProgressionManager.register_defeat(active_save, _combat_result_info())
			ProgressionManager.write_save(active_slot, active_save)
		SlowMo.reset()
		game_ended.emit(false)
		message_requested.emit("Tous vos personnages sont tombés. DÉFAITE !")
	elif alive_e == 0:
		game_over = true
		victory = true
		if not active_save.is_empty() and active_slot >= 0:
			ProgressionManager.register_victory(active_save, _combat_result_info())
			ProgressionManager.write_save(active_slot, active_save)
		SlowMo.reset()
		game_ended.emit(true)
		message_requested.emit("Tous les ennemis sont vaincus ! VICTOIRE !")


## Passe 02 (03) : résultat du combat pour la progression (extrait de check_game_over) ;
## y ajoute l'objectif de victoire alternatif (info only, équilibrage inchangé).
func _combat_result_info() -> Dictionary:
	var deaths: int = graveyard.size()   # héros tombés (retirés de players) — V63 : ils comptaient pour 0
	for pl_d: Dictionary in players:
		if not is_alive(pl_d):
			deaths += 1
	var heal_total: int = 0
	var all_hit: bool = true
	for pl_s: Dictionary in players:
		var stp: Dictionary = combat_stats.get(int(pl_s["uid"]), {})
		heal_total += int(stp.get("heal", 0))
		if int(stp.get("dmg", 0)) <= 0:
			all_hit = false
	return {"enemies": fight_enemies, "turns": turn_count, "boss": fight_is_boss, "deaths": deaths,
		"objective": fight_objective.duplicate(), "chief_first": _first_kill_uid >= 0 and _first_kill_uid == _chief_uid,
		"heal_total": heal_total, "all_hit": all_hit, "nation_boss": fight_nation_boss, "biome": fight_biome,
		"rune_held": not _rune_lost, "goal": combat_goal.duplicate(), "drop_bonus": consumable_drop_pct}


## Passe 02 (08) : effets des consommables équipés, au début du combat — moteur = autorité des
## règles, débit affiché. Une seule fois par combat (garde _epoch). Consommable épuisé = pas
## d'effet, jamais de blocage. La corne rituelle (ennemi en plus) est posée à init_entities.
func _apply_consumables() -> void:
	consumable_drop_pct = 0
	if active_save.is_empty() or _consumed_epoch == _epoch:
		return
	_consumed_epoch = _epoch
	var applied: Array = []
	for a: Dictionary in ProgressionManager.equipped_consumables(active_save):
		var hero: Dictionary = {}
		for p: Dictionary in players:
			if String(p.get("classe", "")) == String(a["classe"]):
				hero = p
				break
		if hero.is_empty():
			continue
		var def: Dictionary = ProgressionManager.CONSUMABLES.get(String(a["id"]), {})
		match String(a["effect"]):
			"force":
				hero["force"] = int(hero.get("force", 0)) + int(a["value"])
				message_requested.emit("⚗ %s boit son %s (+%d force)." % [String(hero.get("name", "?")), String(def.get("label", "?")), int(a["value"])])
			"intelligence":
				hero["intelligence"] = int(hero.get("intelligence", 0)) + int(a["value"])
				message_requested.emit("⚗ %s boit son %s (+%d intelligence)." % [String(hero.get("name", "?")), String(def.get("label", "?")), int(a["value"])])
			"vita":
				hero["max_pv"] = int(hero.get("max_pv", 0)) + int(a["value"])
				hero["current_pv"] = int(hero.get("current_pv", 0)) + int(a["value"])
				message_requested.emit("⚗ %s boit son %s (+%d PV max)." % [String(hero.get("name", "?")), String(def.get("label", "?")), int(a["value"])])
			"drop":
				consumable_drop_pct += int(a["value"])
				message_requested.emit("⚗ %s porte un %s (+%d %% de chances de butin)." % [String(hero.get("name", "?")), String(def.get("label", "?")), int(a["value"])])
			"extra_enemy":
				message_requested.emit("📯 %s a sonné la %s : un ennemi de plus s'est joint au groupe, plus dur à battre." % [String(hero.get("name", "?")), String(def.get("label", "?"))])
			_:
				continue    # effet inconnu : rien d'appliqué, rien de débité
		applied.append(a)
	if not applied.is_empty():
		ProgressionManager.consume_equipped(active_save, applied)


func _after_action() -> void:
	_check_deaths()
	_refresh_board_markers()
	_refresh_grid()
	state_changed.emit()
	# Si l'entité active est morte (piège, collision...), on enchaîne
	if not game_over and active_entity.is_empty():
		_end_turn_later(0.8)


func reset_game(with_placement: bool = false) -> void:
	_epoch += 1
	_stop_turn_timer()
	turn_timer_duration = 0.0
	game_over = false
	victory = false
	selected_spell = null
	selected_entity = null
	current_turn = 0
	current_player_index = 0
	turn_count = 1
	active_entity = {}
	grid_size = GRID_SIZE
	_presentation.reset_hud()
	init_grid()
	init_entities()
	_refresh_grid()
	# Passe 02 (01) : avec placement, le premier tour n'est tiré qu'après la validation du joueur
	# (GridManager.placement_ready() → start_battle()). Même règle que l'Aventure ISO.
	if with_placement and not players.is_empty():
		placement_phase = true
		placement_requested.emit()
	else:
		placement_phase = false
		start_battle()


## Passe 02 (01) : le placement avant combat est voulu hors mode auto et hors tests headless
## (même condition que l'Aventure ISO, IsoCombat._placement_wanted()).
func placement_wanted() -> bool:
	return not auto_mode and DisplayServer.get_name() != "headless" and not players.is_empty()


func _refresh_grid() -> void:
	_presentation.refresh(String(fight_biome))


# ═══════════════════════════════════════════════════════════════════════════
#  Actions du joueur (entrées UI)
# ═══════════════════════════════════════════════════════════════════════════

func handle_cell_selected(x: int, y: int) -> void:
	if not can_player_act():
		return
	var e: Dictionary = active_entity
	var cell := Vector2i(x, y)
	selected_cell = cell
	if selected_spell == null and obstacles.get(cell) == SylveEncounter.BARRELS:
		message_requested.emit("Tonneaux · bloquent le passage et les tirs. Brise-les avec une attaque directe, une zone ou une projection.")
		return
	if selected_spell != null:
		var spell: Dictionary = selected_spell
		var ok: bool = cast_spell(e, spell, cell)
		if ok:
			selected_spell = null       # sort lancé : désélectionné (évite les relances involontaires)
			spell_selected.emit(selected_spell)
		return
	if is_free(cell):
		if not try_move(e, cell):
			message_requested.emit("Case hors de portée de déplacement.")
			fx.emit("error", {})
	else:
		var t: Dictionary = entity_at(cell)
		if not t.is_empty():
			entity_selected.emit(t)
			message_requested.emit("Choisissez un sort pour agir sur %s." % t["name"])


func handle_spell_selected(spell: Dictionary) -> void:
	if not can_player_act():
		return
	var e: Dictionary = active_entity
	if selected_spell != null and selected_spell["name"] == spell["name"]:
		var p: Dictionary = Combat.parse(spell)
		if p["target"] == "self" and can_afford(e, spell):
			if cast_spell(e, spell, pos_of(e)):
				selected_spell = null
				spell_selected.emit(selected_spell)
			return
		selected_spell = null
		message_requested.emit("Sort annulé.")
	else:
		if not can_afford(e, spell):
			message_requested.emit("Pas assez de PA pour %s." % spell["name"])
			fx.emit("error", {})
			return
		if casts_left(e, spell) <= 0:
			message_requested.emit("%s ne peut plus être lancé ce tour." % spell["name"])
			fx.emit("error", {})
			return
		selected_spell = spell
		fx.emit("click", {})
	spell_selected.emit(selected_spell)
