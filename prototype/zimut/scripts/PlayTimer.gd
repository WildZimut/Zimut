extends Node
## PlayTimer.gd — Compteur de temps de jeu par partie (V46, autoload).
##
## Le temps ne tourne que pendant le jeu effectif : il démarre à l'entrée dans
## une scène de jeu (combat, Aventure, Conquête, sélection d'équipe) et se met en
## pause dès qu'on revient sur un écran de menu (Mes Parties, Accueil, Réglages).
## Le temps écoulé est ajouté à la sauvegarde : total ("playtime") et par mode
## ("playtime_modes"), affichés dans « Mes Parties ».
##
## Le mode suivi est déduit de la scène courante (pas besoin de le régler à la
## main). L'exploration ISO et ses combats partagent "adventure" ; les combats
## communs (Main/TeamSelection) suivent la campagne active. Les onglets ISO
## et Monde ouvert 3D conservent leurs compteurs distincts.

signal playtime_updated(mode: String, seconds: float)

## Persiste le temps écoulé toutes les 10 s (et à chaque changement de scène).
const SAVE_EVERY := 10.0

## Garde-fous contre un temps de jeu gonflé (V97) : une image ne compte jamais plus de MAX_STEP secondes
## (au retour d'une mise en veille / de l'arrière-plan Android, le premier « delta » couvre toute l'absence),
## le compteur s'arrête quand l'appli perd le focus, et après IDLE_LIMIT secondes sans aucune action du joueur.
const MAX_STEP := 1.0
const IDLE_LIMIT := 600.0

var _focused: bool = true        # l'appli est au premier plan
var _idle: float = 0.0           # secondes depuis la dernière action du joueur
var _running: bool = false       # le compteur tourne
var _mode: String = ""           # mode en cours ("" = aucun)
var _elapsed: float = 0.0       # secondes accumulées depuis le dernier flush
var _since_save: float = 0.0     # secondes depuis le dernier flush disque


func _ready() -> void:
	# node_added arrive parfois avant l'affectation de current_scene. Le signal
	# scene_changed est émis une fois la nouvelle scène effectivement installée.
	get_tree().scene_changed.connect(_check_scene)
	# La scène de démarrage peut être déjà chargée quand l'autoload s'initialise.
	_check_scene.call_deferred()


func _input(_event: InputEvent) -> void:
	_idle = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_flush()
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_focused = true
		_idle = 0.0


func _process(delta: float) -> void:
	if not _running:
		return
	delta = minf(delta, MAX_STEP)
	_idle += delta
	if not _focused or _idle > IDLE_LIMIT:
		return
	_elapsed += delta
	_since_save += delta
	if _since_save >= SAVE_EVERY:
		_flush()


func _exit_tree() -> void:
	_flush()


## Attribution des durées à la même clé que l'écran Mes Parties.
func mode_for_scene(path: String, save: Dictionary = {}) -> String:
	if path.ends_with("/AdventureIso.tscn") or path.ends_with("/IsoCombat.tscn"):
		return "adventure"
	if path.ends_with("/AdventureMap.tscn") or path.ends_with("/Adventure3D.tscn"):
		return "adventure"
	if path.ends_with("/AdventureOpen3D.tscn"):
		return "openworld"
	if path.ends_with("/ConquestMap.tscn"):
		return "conquest"
	if path.ends_with("/CardDuel.tscn"):
		return "cards"
	if path.ends_with("/Main.tscn") or path.ends_with("/TeamSelection.tscn"):
		match String(save.get("campaign_mode", "")):
			"adventure":
				return "openworld" if String(save.get("adventure_view", "")) == "open3d" else "adventure"
			"conquest":
				return "conquest"
		return "tactique"
	return ""


## Scène changée : le timer démarre ou se met en pause selon la nouvelle scène.
func _check_scene() -> void:
	var scene: Node = get_tree().current_scene
	var mode := mode_for_scene(scene.scene_file_path, GameManager.active_save) if scene != null else ""
	if mode.is_empty():
		_pause()
	else:
		_start(mode)


## Démarre le compteur pour `mode` (bascule de mode incluse : le temps déjà
## accumulé dans l'ancien mode est d'abord écrit dans la sauvegarde).
func _start(mode: String) -> void:
	if _running and _mode == mode:
		return
	if _running:
		_flush()
	_mode = mode
	_running = true
	_elapsed = 0.0
	_since_save = 0.0


## Met le compteur en pause et écrit le temps écoulé dans la sauvegarde.
func _pause() -> void:
	if not _running:
		return
	_flush()
	_running = false
	_mode = ""


## Écrit immédiatement le temps écoulé dans la sauvegarde. À appeler avant de
## quitter une scène de jeu en réinitialisant la partie active (sinon le temps
## depuis le dernier flush serait perdu).
func flush() -> void:
	_flush()


## Reprend le compteur en mode tactique (appelé quand une partie active est
## reprise depuis l'accueil : la scène cible, TeamSelection, démarre le timer
## d'elle-même via _check_scene, mais l'appel explicite couvre le cas où la
## scène courante ne change pas — ex. Continuer relancé depuis le menu pause).
func resume_tactique() -> void:
	_start("tactique")


## Ajoute le temps écoulé au total et au mode courant, puis l'écrit sur disque.
func _flush() -> void:
	if _elapsed <= 0.0:
		return
	var slot: int = GameManager.active_slot
	if slot < 0 or GameManager.active_save.is_empty():
		_elapsed = 0.0
		_since_save = 0.0
		return
	ProgressionManager.add_playtime(slot, GameManager.active_save, _mode, _elapsed)
	playtime_updated.emit(_mode, _elapsed)
	_elapsed = 0.0
	_since_save = 0.0
