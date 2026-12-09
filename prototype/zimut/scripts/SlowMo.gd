class_name SlowMo
extends RefCounted
## SlowMo.gd — Seul point d'écriture de Engine.time_scale pendant les combats (déc. 2026).
##
## Avant, chaque effet (arrêt sur image d'un coup, ralenti du « K.O. », vitesse des tours ennemis)
## sauvegardait Engine.time_scale puis le remettait à la fin. Deux effets qui se chevauchent
## (deux K.O. d'un sort de zone, un arrêt sur image pendant le ralenti…) remettaient une valeur déjà
## ralentie : le combat restait bloqué à 6 % ou 30 % de vitesse jusqu'à la fin.
##
## Ici : time_scale = base × (plus petit facteur des ralentis en cours). Chaque ralenti a une durée
## en temps réel et se termine tout seul, même si le nœud qui l'a lancé disparaît entre-temps.

static var _base: float = 1.0
static var _holds: Dictionary = {}   # id -> facteur
static var _next_id: int = 1


## Vitesse de fond (1.0 pendant le tour du joueur, plus rapide pendant les tours de l'ordinateur).
static func set_base(v: float) -> void:
	_base = maxf(0.05, v)
	_apply()


static func base() -> float:
	return _base


## Remet tout à zéro (début / fin de combat, sortie d'écran).
static func reset() -> void:
	_holds.clear()
	_base = 1.0
	_apply()


## Ralentit le jeu au facteur `factor` pendant `sec` secondes (temps réel). Retourne l'id du ralenti.
static func pulse(factor: float, sec: float) -> int:
	var id: int = _next_id
	_next_id += 1
	_holds[id] = clampf(factor, 0.01, 1.0)
	_apply()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		release(id)
		return id
	tree.create_timer(maxf(0.0, sec), true, false, true).timeout.connect(func() -> void: release(id))
	return id


static func release(id: int) -> void:
	_holds.erase(id)
	_apply()


static func active_count() -> int:
	return _holds.size()


static func _apply() -> void:
	var f: float = 1.0
	for v: Variant in _holds.values():
		f = minf(f, float(v))
	Engine.time_scale = _base * f
