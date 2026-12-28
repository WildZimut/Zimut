extends Node

## GameSettings.gd — Réglages globaux du jeu (autoload) : rapidité de progression XP
## (persistée dans user://settings.json). La difficulté des combats est PROPRE À CHAQUE
## PARTIE (clé « difficulty » de la sauvegarde, réglable dans « Mes Parties ») ; la
## variable `difficulty` ci-dessous ne sert que de valeur par défaut (partie sans réglage).

signal settings_changed

const SETTINGS_PATH := "user://settings.json"

## Difficulté : index dans DIFFICULTIES (0 = Facile, 3 = Enfer).
## Échelle V92 : l'ancien Normal devient Facile, l'ancien Difficile devient Normal, l'ancien Enfer
## devient Difficile, et le nouvel Enfer est 1,5 fois plus dur que l'ancien (menace = PV × attaque :
## 1,65 × 1,2 = 1,98 avant, 2,145 × 1,38 = 2,96 maintenant). Les sauvegardes d'avant sont décalées
## d'un cran à l'ouverture (clé « diff_v ») pour conserver la difficulté réellement jouée.
const DIFFICULTIES: Array[String] = ["Facile", "Normal", "Difficile", "Enfer"]
## V152 : Normal × 1,1 réparti entre PV et attaque (× 1,05 chacun : 1,2 → 1,26).
const DIFFICULTY_HP_POWER := [1.0, 1.26, 1.65, 2.145]
## V152 : l'attaque ennemie monte à chaque niveau, toujours croissante : Normal 1,2 → 1,26
## (menace × 1,1 = 1,59), Difficile 1,2 → 1,32 (menace 2,18), Enfer 1,38 → 1,55 (menace 3,32).
const DIFFICULTY_ATK_POWER := [1.0, 1.26, 1.32, 1.55]
## Version de l'échelle de difficulté des sauvegardes (voir ProgressionManager.ensure_roster).
const DIFFICULTY_VERSION := 2

## Rapidité XP : index dans XP_SPEEDS.
const XP_SPEEDS: Array[String] = ["Lente", "Normale", "Rapide"]
const XP_SPEED_MULT := [0.6, 1.0, 1.6]

## Taille du texte des menus (agrandissement des interfaces, voir UiFit.gd).
const TEXT_SIZES: Array[String] = ["Normal", "Grand", "Très grand"]
const TEXT_SIZE_MULT := [1.0, 1.15, 1.3]

## Taille des combattants du mode Tactique, en % de la taille de base (plage 75 % à 125 %).
## Deux réglages séparés : les personnages du joueur et les adversaires.
const CHAR_SIZES: Array[String] = ["75 %", "90 %", "100 %", "110 %", "125 %"]
const CHAR_SIZE_MULT := [0.75, 0.9, 1.0, 1.1, 1.25]

## V42 : Timer de tour — limite de temps pour jouer son tour (tous personnages).
## 0 = désactivé, 1 = 10s, 2 = 20s, 3 = 30s, 4 = 60s.
## À l'expiration, le tour se termine automatiquement.
## 30 s est le mode par défaut (demande de CharlieG42).
const TURN_TIMER_MODES: Array[String] = ["Désactivé", "10 s", "20 s", "30 s", "60 s"]
const TURN_TIMER_SECONDS := [0.0, 10.0, 20.0, 30.0, 60.0]

## Vitesse des tours joués par l'ordinateur (ennemis, invocations, mode Auto).
const COMBAT_SPEEDS: Array[String] = ["Normale", "Rapide", "Très rapide"]
## V34 : vitesse des animations des personnages (poses d'attaque / incantation).
const ANIM_SPEEDS: Array[String] = ["Lente", "Normale", "Rapide", "Très rapide"]
const ANIM_SPEED_MULT: Array[float] = [1.5, 1.0, 0.7, 0.5]
const COMBAT_SPEED_MULT := [1.0, 2.0, 3.0]

var difficulty: int = 1
var combat_speed: int = 0

## Combat ISO uniquement. Un cran de recul élargit le cadre orthographique de 5 %.
const ISO_LOWER: Array[String] = ["0°", "1°", "2°", "3°", "4°", "5°"]
const ISO_BACK: Array[String] = ["0 %", "5 %", "10 %", "15 %", "20 %"]
var spell_camera := true
var synergy_hints := true
var iso_lower_deg := 0
var iso_back_step := 1
var anim_speed: int = 1
## V42 : index dans TURN_TIMER_MODES (0 = désactivé). Défaut = 30 s.
var turn_timer_mode: int = 3
## Sons d'effets / vibrations (V18)
## Langue : "fr" ou "en" (voir Loc.gd)
var language: String = "fr"
var sfx_on: bool = true
var haptics_on: bool = true
## V60 : mode Aventure en monde 3D (bêta) au lieu de la carte classique.
var adventure_3d: bool = false
## Personnages du monde 3D : vrais modèles low-poly (true) ou illustrations « carton » (false).
var adventure_models_3d: bool = true
## Carte 2D de la Sylve : "v2" (nouvelle illustration, défaut), "classic" (ancienne planche, BACKUP),
## "iso" (plateau iso de test) ou "diorama" (V115 : scène 3D pré-rendue HD-2D).
var sylvestre_board: String = "v2"
## Héros de la carte 2D d'aventure : true = modèles 3D du mode 3D cuits en sprites animés (8 directions), false = illustrations.
var adventure_walk_sprites: bool = true
## Qualité graphique : 0 = Auto, 1 = Économie, 2 = Haute (cf. GfxQuality).
var graphics_quality: int = 0
## V119 : compteur d'images par seconde sur la carte d'aventure (diagnostic de fluidité).
var show_perf: bool = false
## V491 : affichage lisible (palette contrastée, traits épais, hachures de portée, pastilles plus grandes).
var readable_display: bool = false
var hero_3d_direct: bool = false      # V161 (prototype) : Sylvain en 3D direct dans le mode Tactique
## Cinématique 3D d'ouverture (héros contre boss, entre l'intro des Pierres et l'accueil) ;
## éteinte par défaut sur mobile (8 personnages 3D en une scène n'y ont pas été mesurés).
var cinematic_3d: bool = not OS.has_feature("mobile")
## Mode Cartes : plateau en perspective « iso 2.5D » (true) ou à plat (false).
var cards_iso: bool = false
## V139 : quadrillage des cases sur la carte d'aventure 2D.
var show_grid: bool = false
## V147 : rappels Android avant une offensive de Conquête (notification locale).
var notifications_on: bool = true
var xp_speed: int = 1
var text_size: int = 1
## Index dans CHAR_SIZES : taille des personnages / des adversaires en mode Tactique (100 % par défaut).
var hero_size: int = 2
var enemy_size: int = 2
## Aide du premier combat déjà vue (ou passée).
var tutorial_done: bool = false
## Tutoriel guidé par Gultur : actif ? + étapes déjà vues { id: true }.
var tutorial_enabled: bool = true
var tuto_seen: Dictionary = {}
## V49 : sauvegarde Cloud automatique après chaque combat (si un compte Google est relié).
var cloud_auto: bool = false
## Dernière version du journal des nouveautés montrée au joueur.
var changelog_seen: String = ""
## V455 : vérification automatique des mises à jour GitHub au lancement du jeu.
var auto_update: bool = true

func _ready() -> void:
	load_settings()
	apply_render_scale()
	get_window().size_changed.connect(apply_render_scale)


## V377 : rendu à la résolution réelle de l'écran. Le jeu est conçu en 1920 × 1080 ; en mode « viewport » il est calculé
## à cette taille puis étiré (flou au-delà du 1080p). En « canvas_items », textes, interface et sprites sont dessinés
## directement à la taille de la fenêtre : la mise en page ne change pas, seule la finesse augmente.
## Coupé en qualité « Économie ». Sur mobile, les scènes 3D restent calculées en 1080p (coût maîtrisé sur tablette).
static func native_wanted() -> bool:
	return not GfxQuality.low()


func apply_render_scale() -> void:
	var w: Window = get_window()
	if w == null:
		return
	var native: bool = native_wanted()
	var mode: int = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if native else Window.CONTENT_SCALE_MODE_VIEWPORT
	if w.content_scale_mode != mode:
		w.content_scale_mode = mode
	var k: float = 1.0
	if native:
		# 3D calculée au plus en ~1080p, partout : les écrans très fins (Surface Pro : 2736 × 1824) faisaient
		# rendre 5 millions de pixels par image au processeur graphique intégré -> jeu très lent, voire planté.
		k = clampf(1080.0 / float(maxi(1, w.size.y)), 0.5, 1.0)
	if not is_equal_approx(w.scaling_3d_scale, k):
		w.scaling_3d_scale = k

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	difficulty = clampi(int(parsed.get("difficulty", difficulty)), 0, DIFFICULTIES.size() - 1)
	xp_speed = clampi(int(parsed.get("xp_speed", xp_speed)), 0, XP_SPEEDS.size() - 1)
	text_size = clampi(int(parsed.get("text_size", text_size)), 0, TEXT_SIZES.size() - 1)
	hero_size = clampi(int(parsed.get("hero_size", hero_size)), 0, CHAR_SIZES.size() - 1)
	enemy_size = clampi(int(parsed.get("enemy_size", enemy_size)), 0, CHAR_SIZES.size() - 1)
	tutorial_done = bool(parsed.get("tutorial_done", tutorial_done))
	tutorial_enabled = bool(parsed.get("tutorial_enabled", tutorial_enabled))
	changelog_seen = String(parsed.get("changelog_seen", changelog_seen))
	var seen_v: Variant = parsed.get("tuto_seen", {})
	if typeof(seen_v) == TYPE_DICTIONARY:
		tuto_seen = seen_v
	spell_camera = bool(parsed.get("spell_camera", true))
	synergy_hints = bool(parsed.get("synergy_hints", true))
	iso_lower_deg = clampi(int(parsed.get("iso_lower_deg", 0)), 0, ISO_LOWER.size() - 1)
	iso_back_step = clampi(int(parsed.get("iso_back_step", 1)), 0, ISO_BACK.size() - 1)
	combat_speed = clampi(int(parsed.get("combat_speed", combat_speed)), 0, COMBAT_SPEEDS.size() - 1)
	anim_speed = clampi(int(parsed.get("anim_speed", anim_speed)), 0, ANIM_SPEEDS.size() - 1)
	# V42 : l'ancienne clé "speedrun_mode" (contre-la-montre) est ignorée :
	# la vitesse se gagne désormais via les succès, pas via un réglage global.
	turn_timer_mode = clampi(int(parsed.get("turn_timer_mode", turn_timer_mode)), 0, TURN_TIMER_MODES.size() - 1)
	sfx_on = bool(parsed.get("sfx_on", sfx_on))
	language = String(parsed.get("language", language))
	haptics_on = bool(parsed.get("haptics_on", haptics_on))
	adventure_3d = bool(parsed.get("adventure_3d", adventure_3d))
	adventure_models_3d = bool(parsed.get("adventure_models_3d", adventure_models_3d))
	graphics_quality = clampi(int(parsed.get("graphics_quality", graphics_quality)), 0, GfxQuality.LABELS.size() - 1)
	sylvestre_board = _board_variant(String(parsed.get("sylvestre_board", sylvestre_board)))
	adventure_walk_sprites = bool(parsed.get("adventure_walk_sprites", adventure_walk_sprites))
	cloud_auto = bool(parsed.get("cloud_auto", cloud_auto))
	show_perf = bool(parsed.get("show_perf", show_perf))
	readable_display = bool(parsed.get("readable_display", readable_display))
	hero_3d_direct = bool(parsed.get("hero_3d_direct", hero_3d_direct))
	cinematic_3d = bool(parsed.get("cinematic_3d", cinematic_3d))
	cards_iso = bool(parsed.get("cards_iso", cards_iso))
	show_grid = bool(parsed.get("show_grid", show_grid))
	notifications_on = bool(parsed.get("notifications_on", notifications_on))
	auto_update = bool(parsed.get("auto_update", auto_update))
	BoardColors.apply_mode(readable_display)
	_apply_sfx()

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Impossible d'écrire les réglages")
		return
	f.store_string(JSON.stringify({"difficulty": difficulty, "hero_size": hero_size, "enemy_size": enemy_size, "show_grid": show_grid, "notifications_on": notifications_on, "xp_speed": xp_speed, "text_size": text_size, "tutorial_done": tutorial_done, "tutorial_enabled": tutorial_enabled, "tuto_seen": tuto_seen, "combat_speed": combat_speed, "spell_camera": spell_camera, "synergy_hints": synergy_hints, "iso_lower_deg": iso_lower_deg, "iso_back_step": iso_back_step, "anim_speed": anim_speed, "sfx_on": sfx_on, "haptics_on": haptics_on, "adventure_3d": adventure_3d, "adventure_models_3d": adventure_models_3d, "adventure_walk_sprites": adventure_walk_sprites, "sylvestre_board": sylvestre_board, "graphics_quality": graphics_quality, "language": language, "turn_timer_mode": turn_timer_mode, "cloud_auto": cloud_auto, "show_perf": show_perf, "readable_display": readable_display, "hero_3d_direct": hero_3d_direct, "cinematic_3d": cinematic_3d, "cards_iso": cards_iso, "changelog_seen": changelog_seen, "auto_update": auto_update}, "\t"))
	f.close()

func set_difficulty(idx: int) -> void:
	difficulty = clampi(idx, 0, DIFFICULTIES.size() - 1)
	save_settings()
	settings_changed.emit()

func set_xp_speed(idx: int) -> void:
	xp_speed = clampi(idx, 0, XP_SPEEDS.size() - 1)
	save_settings()
	settings_changed.emit()

func set_text_size(idx: int) -> void:
	text_size = clampi(idx, 0, TEXT_SIZES.size() - 1)
	save_settings()
	settings_changed.emit()

func set_hero_size(idx: int) -> void:
	hero_size = clampi(idx, 0, CHAR_SIZES.size() - 1)
	save_settings()
	settings_changed.emit()

func set_enemy_size(idx: int) -> void:
	enemy_size = clampi(idx, 0, CHAR_SIZES.size() - 1)
	save_settings()
	settings_changed.emit()

func set_language(lang: String) -> void:
	language = lang
	save_settings()
	var loc: Node = get_node_or_null("/root/Loc")
	if loc != null:
		loc.call("apply")
	settings_changed.emit()

func set_sfx(on: bool) -> void:
	sfx_on = on
	_apply_sfx()
	save_settings()

func set_cloud_auto(on: bool) -> void:
	cloud_auto = on
	save_settings()

func set_auto_update(on: bool) -> void:
	auto_update = on
	save_settings()

## Scènes des vues du mode Aventure, indexées par la vue mémorisée dans la
## sauvegarde (« adventure_view » : "map", "3d", "open3d" ou "iso").
const ADVENTURE_SCENES := {
	"map": "res://scenes/AdventureMap.tscn",
	"3d": "res://scenes/Adventure3D.tscn",
	"open3d": "res://scenes/AdventureOpen3D.tscn",
	"iso": "res://scenes/AdventureIso.tscn",
}

## Scène du mode Aventure : la vue mémorisée dans la partie active si elle existe
## (monde ouvert 3D, 3D iso, carte classique), sinon le réglage « Mode Aventure ».
func adventure_scene() -> String:
	var view: String = active_adventure_view()
	if view != "" and ADVENTURE_SCENES.has(view):
		return ADVENTURE_SCENES[view]
	return ADVENTURE_SCENES["3d" if adventure_3d else "map"]

## Vue d'Aventure mémorisée dans la partie active ("" = suivre le réglage).
func active_adventure_view() -> String:
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm == null:
		return ""
	var save: Dictionary = gm.get("active_save")
	if save.is_empty():
		return ""
	return String(save.get("adventure_view", ""))

func set_adventure_3d(on: bool) -> void:
	adventure_3d = on
	save_settings()

func set_graphics_quality(idx: int) -> void:
	graphics_quality = clampi(idx, 0, GfxQuality.LABELS.size() - 1)
	save_settings()
	apply_render_scale()


## V491 : affichage lisible (contraste des cases, traits épais, pastilles de statut lisibles).
func set_readable_display(on: bool) -> void:
	readable_display = on
	BoardColors.apply_mode(on)
	save_settings()
	settings_changed.emit()

func set_adventure_walk_sprites(on: bool) -> void:
	adventure_walk_sprites = on
	save_settings()

## Variante des cartes 2D : « v2 » (illustrées, défaut), « classic » (ancienne planche) ou « iso » (V106 : biome tactique + sprites, Sylve).
static func _board_variant(v: String) -> String:
	return v if v in ["classic", "iso", "diorama"] else "v2"

func set_sylvestre_board(variant: String) -> void:
	sylvestre_board = _board_variant(variant)
	BoardArt.rev += 1          # invalide le cache du terrain
	AdventureTerrain._cache.clear()
	save_settings()

func set_notifications(on: bool) -> void:
	notifications_on = on
	save_settings()
	if not on:
		(load("res://scripts/Notifier.gd") as GDScript).cancel_all()

func set_show_grid(on: bool) -> void:
	show_grid = on
	save_settings()

func set_hero_3d_direct(on: bool) -> void:
	hero_3d_direct = on
	save_settings()

func set_cards_iso(on: bool) -> void:
	cards_iso = on
	save_settings()

func set_cinematic_3d(on: bool) -> void:
	cinematic_3d = on
	save_settings()

func set_show_perf(on: bool) -> void:
	show_perf = on
	save_settings()

func set_adventure_models_3d(on: bool) -> void:
	adventure_models_3d = on
	save_settings()

func mark_changelog_seen(id: String) -> void:
	changelog_seen = id
	save_settings()

func set_haptics(on: bool) -> void:
	haptics_on = on
	save_settings()

func _apply_sfx() -> void:
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.set("enabled", sfx_on)

func set_synergy_hints(enabled: bool) -> void:
	synergy_hints = enabled
	save_settings()
	settings_changed.emit()

func set_spell_camera(enabled: bool) -> void:
	spell_camera = enabled
	save_settings()
	settings_changed.emit()

func set_iso_camera(lower_deg: int, back_step: int) -> void:
	iso_lower_deg = clampi(lower_deg, 0, ISO_LOWER.size() - 1)
	iso_back_step = clampi(back_step, 0, ISO_BACK.size() - 1)
	save_settings()
	settings_changed.emit()

func set_combat_speed(idx: int) -> void:
	combat_speed = clampi(idx, 0, COMBAT_SPEEDS.size() - 1)
	save_settings()
	settings_changed.emit()

## Forçage de la vitesse (simulations de test uniquement ; 0 = réglage du joueur).
var speed_override: float = 0.0

func set_anim_speed(idx: int) -> void:
	anim_speed = clampi(idx, 0, ANIM_SPEEDS.size() - 1)
	save_settings()

## V42 : définit le mode timer de tour.
func set_turn_timer_mode(idx: int) -> void:
	turn_timer_mode = clampi(idx, 0, TURN_TIMER_MODES.size() - 1)
	save_settings()
	settings_changed.emit()

## V42 : durée du timer de tour en secondes (0 = désactivé).
func turn_timer_seconds() -> float:
	return TURN_TIMER_SECONDS[clampi(turn_timer_mode, 0, TURN_TIMER_SECONDS.size() - 1)]


## Facteur de durée des poses (1 = normal, < 1 = plus rapide).
func anim_duration_mult() -> float:
	return float(ANIM_SPEED_MULT[clampi(anim_speed, 0, ANIM_SPEED_MULT.size() - 1)])


func combat_speed_mult() -> float:
	if speed_override > 0.0:
		return speed_override
	return float(COMBAT_SPEED_MULT[clampi(combat_speed, 0, COMBAT_SPEED_MULT.size() - 1)])

## Marque une étape du tutoriel de Gultur comme vue.
func mark_tuto_seen(id: String) -> void:
	tuto_seen[id] = true
	save_settings()

## « Passer le tutoriel » : désactive Gultur et l'aide du premier combat.
func skip_tutorial() -> void:
	tutorial_enabled = false
	tutorial_done = true
	save_settings()

## Relance le tutoriel depuis le début (Options).
func restart_tutorial() -> void:
	tutorial_enabled = true
	tutorial_done = false
	tuto_seen = {}
	save_settings()

func set_tutorial_done(v: bool) -> void:
	tutorial_done = v
	save_settings()

## Facteur d'agrandissement choisi par le joueur (1.0 = taille de base).
func text_mult() -> float:
	return float(TEXT_SIZE_MULT[clampi(text_size, 0, TEXT_SIZE_MULT.size() - 1)])

## Multiplicateur de taille d'un combattant du mode Tactique (1.0 = taille de base) :
## réglage « personnages » pour l'équipe du joueur, « adversaires » pour les autres.
func char_scale_mult(team: String) -> float:
	var idx: int = hero_size if team == "player" else enemy_size
	return float(CHAR_SIZE_MULT[clampi(idx, 0, CHAR_SIZE_MULT.size() - 1)])

func difficulty_label() -> String:
	return DIFFICULTIES[clampi(difficulty, 0, DIFFICULTIES.size() - 1)]

func xp_speed_label() -> String:
	return XP_SPEEDS[clampi(xp_speed, 0, XP_SPEEDS.size() - 1)]

## Difficulté d'une partie (sauvegarde) ; à défaut, la valeur par défaut.
func save_difficulty(save: Dictionary) -> int:
	return clampi(int(save.get("difficulty", difficulty)), 0, DIFFICULTIES.size() - 1)

func save_difficulty_label(save: Dictionary) -> String:
	return DIFFICULTIES[save_difficulty(save)]

## Multiplicateurs de PV et d'attaque des ennemis selon la difficulté de la partie
## (`save` vide = difficulté par défaut).
func enemy_hp_mult(save: Dictionary = {}) -> float:
	return float(DIFFICULTY_HP_POWER[save_difficulty(save)])

func enemy_attack_mult(save: Dictionary = {}) -> float:
	return float(DIFFICULTY_ATK_POWER[save_difficulty(save)])

## Compatibilité pour les éventuels scripts externes qui utilisent l'ancien nom.
func enemy_power_mult() -> float:
	return enemy_attack_mult()

## Multiplicateur du gain d'XP par combat selon la rapidité choisie.
func xp_mult() -> float:
	return float(XP_SPEED_MULT[clampi(xp_speed, 0, XP_SPEED_MULT.size() - 1)])
