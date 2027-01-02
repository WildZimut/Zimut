extends Node
## Sfx.gd — Effets sonores synthétisés par code (aucun fichier audio requis).
## Usage : Sfx.play("hit")

const RATE := 22050

var enabled: bool = true
var _bank: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	_build()
	# Son discret sur chaque bouton du jeu (réglage « Sons »)
	get_tree().node_added.connect(_on_node_added)
	for i: int in range(8):
		var pl := AudioStreamPlayer.new()
		pl.bus = "Master"
		add_child(pl)
		_players.append(pl)


func _build() -> void:
	_bank["hit"]    = _tone(0.16, 240.0, 70.0, 0.55, 0.9, 3.0)
	_bank["crit"]   = _concat([_tone(0.05, 900.0, 400.0, 0.7, 0.9, 1.0), _tone(0.22, 200.0, 50.0, 0.5, 1.0, 2.5)])
	_bank["slash"]  = _tone(0.12, 1800.0, 600.0, 0.9, 0.5, 2.0)
	_bank["cast"]   = _tone(0.28, 380.0, 980.0, 0.05, 0.5, 1.6)
	_bank["magic"]  = _tone(0.32, 700.0, 260.0, 0.15, 0.5, 2.0)
	_bank["heal"]   = _concat([_tone(0.10, 520.0, 520.0, 0.0, 0.45, 1.0), _tone(0.10, 660.0, 660.0, 0.0, 0.45, 1.0), _tone(0.22, 880.0, 880.0, 0.0, 0.45, 2.0)])
	_bank["buff"]   = _tone(0.30, 500.0, 900.0, 0.0, 0.4, 2.2)
	_bank["debuff"] = _tone(0.30, 500.0, 160.0, 0.2, 0.45, 2.0)
	_bank["step"]   = _tone(0.05, 90.0, 60.0, 0.8, 0.35, 2.0)
	_bank["death"]  = _tone(0.55, 320.0, 45.0, 0.35, 0.7, 1.6)
	_bank["click"]  = _tone(0.04, 880.0, 880.0, 0.0, 0.3, 1.0, true)
	_bank["turn"]   = _concat([_tone(0.09, 523.0, 523.0, 0.0, 0.35, 1.5), _tone(0.14, 784.0, 784.0, 0.0, 0.35, 2.0)])
	_bank["teleport"] = _tone(0.25, 1200.0, 200.0, 0.1, 0.4, 2.0)
	_bank["trap"]   = _tone(0.2, 150.0, 400.0, 0.5, 0.6, 2.0)
	_bank["win"]    = _concat([_tone(0.14, 523.0, 523.0, 0.0, 0.4, 1.5), _tone(0.14, 659.0, 659.0, 0.0, 0.4, 1.5), _tone(0.14, 784.0, 784.0, 0.0, 0.4, 1.5), _tone(0.5, 1046.0, 1046.0, 0.0, 0.4, 2.0)])
	_bank["lose"]   = _concat([_tone(0.22, 392.0, 392.0, 0.0, 0.4, 1.5), _tone(0.22, 330.0, 330.0, 0.0, 0.4, 1.5), _tone(0.6, 196.0, 160.0, 0.1, 0.45, 2.0)])
	_bank["error"]  = _tone(0.12, 180.0, 140.0, 0.1, 0.4, 1.5, true)
	# V18 : sons d'interface
	_bank["ui"]     = _tone(0.035, 1150.0, 900.0, 0.0, 0.22, 1.2)
	_bank["forge"]  = _concat([_tone(0.05, 1600.0, 1500.0, 0.6, 0.6, 1.0), _tone(0.30, 820.0, 760.0, 0.08, 0.45, 3.0)])
	_bank["fuse"]   = _concat([_tone(0.09, 660.0, 990.0, 0.0, 0.35, 1.0), _tone(0.20, 990.0, 1320.0, 0.0, 0.35, 2.0)])
	_bank["achievement"] = _concat([_tone(0.10, 784.0, 784.0, 0.0, 0.4, 1.2), _tone(0.10, 988.0, 988.0, 0.0, 0.4, 1.2), _tone(0.10, 1175.0, 1175.0, 0.0, 0.4, 1.2), _tone(0.42, 1568.0, 1568.0, 0.0, 0.38, 2.2)])
	# V42 : bip d'alerte à l'expiration du timer de tour
	_bank["timer"]  = _concat([_tone(0.09, 660.0, 660.0, 0.0, 0.5, 1.6), _tone(0.09, 880.0, 880.0, 0.0, 0.5, 1.6), _tone(0.16, 1320.0, 440.0, 0.0, 0.45, 2.0)])
	# Déc. 2026 : impacts de sorts par famille (combat iso)
	_bank["boom"]    = _concat([_tone(0.04, 180.0, 120.0, 0.9, 0.95, 1.0), _tone(0.45, 90.0, 35.0, 0.7, 0.9, 2.2)])
	_bank["zap"]     = _concat([_tone(0.04, 2400.0, 1800.0, 0.7, 0.6, 1.5), _tone(0.03, 2600.0, 2000.0, 0.8, 0.5, 1.5), _tone(0.16, 1400.0, 300.0, 0.6, 0.55, 2.5)])
	_bank["rumble"]  = _tone(0.6, 60.0, 35.0, 0.6, 0.85, 1.4)
	_bank["whoosh"]  = _tone(0.25, 300.0, 900.0, 0.85, 0.4, 1.2)
	_bank["splash"]  = _tone(0.35, 600.0, 150.0, 0.9, 0.55, 2.0)
	_bank["crunch"]  = _concat([_tone(0.04, 500.0, 300.0, 0.8, 0.8, 1.0), _tone(0.12, 200.0, 80.0, 0.9, 0.7, 2.5)])
	_bank["chime"]   = _concat([_tone(0.12, 1046.0, 1046.0, 0.0, 0.35, 1.5), _tone(0.35, 1568.0, 1568.0, 0.0, 0.35, 2.5)])
	_bank["ice"]     = _concat([_tone(0.05, 3000.0, 2600.0, 0.3, 0.4, 1.5), _tone(0.2, 2200.0, 1800.0, 0.2, 0.35, 2.5)])
	_bank["tharok"] = _concat([_tone(0.16,146.83,146.83,0.015,0.58,2.1),
		_tone(0.15,220.0,220.0,0.015,0.45,2.3),_tone(0.52,293.66,292.0,0.01,0.48,3.8)])
	_bank["thud"]    = _tone(0.22, 140.0, 40.0, 0.6, 0.95, 2.0)
	# V573 : bruits de pas selon le sol de la Nation
	_bank["step_herbe"]  = _tone(0.07, 180.0, 90.0, 0.95, 0.30, 2.4)
	_bank["step_neige"]  = _concat([_tone(0.03, 2400.0, 1600.0, 0.95, 0.30, 1.2), _tone(0.08, 900.0, 300.0, 0.95, 0.30, 2.0)])
	_bank["step_pierre"] = _concat([_tone(0.012, 1400.0, 1100.0, 0.6, 0.35, 1.0), _tone(0.05, 260.0, 160.0, 0.5, 0.25, 2.4)])
	_bank["step_sable"]  = _tone(0.10, 3200.0, 1800.0, 0.98, 0.18, 1.6)
	_bank["step_metal"]  = _concat([_tone(0.015, 2100.0, 2000.0, 0.3, 0.30, 1.0), _tone(0.10, 620.0, 600.0, 0.1, 0.18, 3.0)])
	for k: String in _bank.keys():
		_bank[k] = _make_stream(_bank[k])


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_click_sfx"):
		(n as BaseButton).pressed.connect(func() -> void: play("ui", -4.0))


## Vibration courte (Android/iOS), si le réglage « Vibrations » est activé.
func buzz(ms: int = 30) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and not bool(gs.get("haptics_on")):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## V573 : sol sous les pieds (Nation en cours) — choisit le bruit de pas.
var ground: String = ""
const STEP_OF := {"Forêt": "step_herbe", "Brumes": "step_herbe", "Marées": "step_sable", "Désert": "step_sable",
	"Arènes": "step_sable", "Montagne": "step_neige", "Vents": "step_herbe", "Cristaux": "step_pierre",
	"Ombres": "step_pierre", "Donjon": "step_pierre", "Brasier": "step_pierre", "Rouages": "step_metal", "Aimants": "step_metal"}


func step(volume_db: float = -10.0) -> void:
	play(String(STEP_OF.get(ground, "step")), volume_db + randf_range(-2.0, 1.0))


## Passe 02 (05) : texture sonore de l'impact PAR ÉLÉMENT (banque existante, sons synthétisés).
## Joué en plus du « hit »/« crit » de base : le feu tonne, le gel craque, la foudre claque…
const IMPACT_OF := {
	"fire": "boom", "ice": "ice", "lightning": "zap", "water": "splash", "poison": "crunch",
	"nature": "crunch", "earth": "thud", "shadow": "whoosh", "holy": "chime", "arcane": "magic",
	"physical": "thud",
}


func impact(elem: String, volume_db: float = -5.0) -> void:
	play(String(IMPACT_OF.get(elem, "")), volume_db)


func play(sound: String, volume_db: float = 0.0) -> void:
	if not enabled or not _bank.has(sound):
		return
	var pl: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	pl.stream = _bank[sound]
	pl.volume_db = volume_db - 6.0
	pl.pitch_scale = randf_range(0.95, 1.05)
	pl.play()


func _tone(dur: float, f0: float, f1: float, noise: float, vol: float, decay: float, square: bool = false) -> PackedByteArray:
	var n: int = int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		phase += TAU * lerpf(f0, f1, t) / float(RATE)
		var s: float = sin(phase)
		if square:
			s = 0.6 if s > 0.0 else -0.6
		s = s * (1.0 - noise) + (randf() * 2.0 - 1.0) * noise
		var env: float = pow(1.0 - t, decay) * minf(1.0, float(i) / (RATE * 0.004))
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return data


func _concat(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part: PackedByteArray in parts:
		out.append_array(part)
	return out


func _make_stream(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
