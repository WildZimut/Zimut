extends Node

## Music.gd — Bande son du jeu (autoload) : musique de menu et de combat par
## biome, en fondu enchaîné. Les pistes OGG bouclent (import Loop: On).
## Usage : Music.play("menu") / Music.play_combat("Forêt") / Music.stop()

const FADE_IN := 1.2
const FADE_OUT := 0.9
const BASE_DB := -6.0

## Pistes par contexte. Le combat choisit sa piste selon le biome ; deux
## variantes par biome pour la variété d'une bataille à l'autre.
const TRACKS := {
	"menu": "res://assets/audio/opening.ogg",
	"adventure": "res://assets/audio/wandering_path.ogg",
	"combat_forest": "res://assets/audio/forest_1.ogg",
	"combat_forest_2": "res://assets/audio/forest_2.ogg",
	"combat_mountain": "res://assets/audio/mountain_1.ogg",
	"combat_mountain_2": "res://assets/audio/mountain_2.ogg",
	"combat_desert": "res://assets/audio/desert_1.ogg",
	"combat_donjon": "res://assets/audio/mountain_1.ogg",
	# Nations : une boucle de combat (percussions) et une d'exploration (calme) chacune
	"combat_cristaux": "res://assets/audio/nation_cristaux_combat.ogg",
	"combat_marees": "res://assets/audio/nation_marees_combat.ogg",
	"combat_vents": "res://assets/audio/nation_vents_combat.ogg",
	"combat_brasier": "res://assets/audio/nation_brasier_combat.ogg",
	"combat_brumes": "res://assets/audio/nation_brumes_combat.ogg",
	"combat_ombres": "res://assets/audio/nation_ombres_combat.ogg",
	"explore_cristaux": "res://assets/audio/nation_cristaux_explore.ogg",
	"explore_marees": "res://assets/audio/nation_marees_explore.ogg",
	"explore_vents": "res://assets/audio/nation_vents_explore.ogg",
	"explore_brasier": "res://assets/audio/nation_brasier_explore.ogg",
	"explore_brumes": "res://assets/audio/nation_brumes_explore.ogg",
	"explore_ombres": "res://assets/audio/nation_ombres_explore.ogg",
}
const NATION_KEY := {"Cristaux": "cristaux", "Marées": "marees", "Vents": "vents", "Brasier": "brasier", "Brumes": "brumes", "Ombres": "ombres", "Rouages": "brasier", "Arènes": "brasier", "Aimants": "cristaux"}

## V573 : ambiance sonore propre à chaque Nation (vent, oiseaux, braises, foule, ressac…), synthétisée
## par tools/ambiances.py et jouée en boucle sous la musique, plus bas qu'elle.
const AMB_DB := -15.0
const AMBIANCE := {"Forêt": "foret", "Brasier": "brasier", "Brumes": "brumes", "Arènes": "arenes", "Montagne": "montagne",
	"Aimants": "aimants", "Vents": "vents", "Ombres": "ombres", "Désert": "desert", "Marées": "marees",
	"Cristaux": "cristaux", "Rouages": "rouages", "Donjon": "donjon"}

var enabled: bool = true
var _current: String = ""
var _amb: AudioStreamPlayer = null
var _amb_key: String = ""
var _amb_target: float = -60.0
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _fade_out_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_a = AudioStreamPlayer.new()
	_b = AudioStreamPlayer.new()
	for pl: AudioStreamPlayer in [_a, _b]:
		pl.bus = "Master"
		add_child(pl)
	_a.volume_db = -60.0
	_b.volume_db = -60.0
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Master"
	_amb.volume_db = -60.0
	add_child(_amb)

func _process(delta: float) -> void:
	# Fondu enchaîné simple : la piste active monte, l'ancienne descend.
	for pl: AudioStreamPlayer in [_a, _b]:
		if pl.playing and pl.volume_db < BASE_DB:
			pl.volume_db = minf(BASE_DB, pl.volume_db + delta * (60.0 / FADE_IN))
		elif not pl.playing and pl.volume_db > -60.0:
			pass
	if _amb != null and _amb.playing:
		_amb.volume_db = move_toward(_amb.volume_db, _amb_target, delta * 30.0)
		if _amb_target <= -59.0 and _amb.volume_db <= -59.0:
			_amb.stop()
			_amb_key = ""
	if _fade_out_player != null and _fade_out_player.playing:
		_fade_out_player.volume_db -= delta * (60.0 / FADE_OUT)
		if _fade_out_player.volume_db <= -60.0:
			_fade_out_player.stop()

## Lance une piste par sa clé de contexte (voir TRACKS). Sans effet si déjà
## en cours, sauf force=true (utile après une coupure).
func play(key: String, force: bool = false) -> void:
	if not enabled or not TRACKS.has(key):
		return
	if key == "menu":
		stop_ambience()
	if key == _current and _a.playing and not force:
		return
	if not ResourceLoader.exists(TRACKS[key]):
		push_warning("Piste musicale introuvable : " + TRACKS[key])
		return
	var stream: AudioStream = load(TRACKS[key]) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if stream == null:
		return
	# l'ancienne piste part en fondu, la nouvelle démarre en face
	if _a.playing:
		_fade_out_player = _a
		_a = _b
		_b = _fade_out_player
	_b.stream = stream
	_b.volume_db = -60.0
	_b.play()
	_current = key

## Ambiance de la Nation (sans effet si c'est déjà elle) ; biome inconnu ou "" : l'ambiance s'éteint.
func ambience(biome: String) -> void:
	var key: String = String(AMBIANCE.get(biome, ""))
	if not enabled or key == "":
		stop_ambience()
		return
	if key == _amb_key and _amb.playing:
		_amb_target = AMB_DB
		return
	var path: String = "res://assets/audio/ambiance/%s.ogg" % key
	if not ResourceLoader.exists(path):
		return
	var st: AudioStream = load(path) as AudioStream
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_amb.stream = st
	_amb.volume_db = -40.0
	_amb.play(randf() * 10.0)
	_amb_key = key
	_amb_target = AMB_DB


func stop_ambience() -> void:
	_amb_target = -60.0


## Musique du combat selon le biome ; variante aléatoire quand il y en a deux.
func play_combat(biome: String) -> void:
	ambience(biome)
	match biome:
		"Forêt":
			play("combat_forest_2" if _rng.randf() < 0.5 else "combat_forest")
		"Montagne":
			play("combat_mountain_2" if _rng.randf() < 0.5 else "combat_mountain")
		"Désert":
			play("combat_desert")
		"Donjon":
			play("combat_donjon")
		"Cristaux", "Marées", "Vents", "Brasier", "Brumes", "Ombres", "Rouages", "Arènes", "Aimants":
			play("combat_" + String(NATION_KEY[biome]))
		_:
			play("combat_forest")

## Musique d'exploration de l'Aventure : calme et propre à la nation, sinon le thème commun.
func play_adventure(biome: String) -> void:
	ambience(biome)
	if NATION_KEY.has(biome):
		play("explore_" + String(NATION_KEY[biome]))
	else:
		play("adventure")

func stop() -> void:
	_fade_out_player = _a if _a.playing else _b
	_current = ""
	stop_ambience()

func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		stop()
