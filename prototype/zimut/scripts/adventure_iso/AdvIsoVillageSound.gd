class_name AdvIsoVillageSound
extends RefCounted
## AdvIsoVillageSound.gd — ambiance sonore localisée des villages (P7.6).
##
## Chaque village reçoit quelques sources sonores posées dans le monde : le brouhaha doux du village
## (boucle continue au centre), le bruit de l'eau près de la rivière quand la carte en a (boucle),
## les coups de marteau de la forge (frappes saccadées près d'une bâtisse) et les bêlements du mouton
## (frappes espacées). Tout est synthétisé par code, comme Sfx.gd — aucun fichier audio requis.
##
## Le moteur est statique et sans rendu : il propose les sources (en cases du terrain), le rythme des
## frappes et les flux audio ; la scène (AdventureIso) crée les AudioStreamPlayer3D et valide chaque
## case avec sa marche fine — le moteur propose, la scène dispose. Tests : tests/test_p7_sons.gd.

const RATE := 22050

## Audition : plein volume à moins de FULL m du héros, plus rien au-delà de HEAR m.
const FULL := 7.0
const HEAR := 26.0

## Volume de base (dB) par source ; la distance s'applique ensuite via l'audio 3D.
## Passe 02 (06) : « nuit » = ambiance nocturne (grillons), volume piloté par la nuit du cycle.
const VOLUME_DB := {"vie": -14.0, "eau": -12.0, "forge": -8.0, "moutons": -10.0, "nuit": -14.0}


## Sources sonores d'une carte, village par village (déterministes) :
##   • « vie » au centre du village (toujours) ;
##   • « forge » près d'une bâtisse, « eau » au bord de la rivière (quand le terrain en propose) ;
##   • « moutons » près du mouton du village (sheep_cells : index de village → case du mouton) ;
##   • « nuit » (passe 02) près du foyer : grillons, audible seulement la nuit (la scène module).
## Les cellules renvoyées sont des propositions : la scène les valide avant de créer les joueurs.
static func village_sources(t: Dictionary, rng: RandomNumberGenerator, sheep_cells: Dictionary) -> Array:
	var out: Array = []
	var villages: Array = t.get("villages", [])
	for vi: int in range(villages.size()):
		var vc: Vector2i = villages[vi]
		out.append({"kind": "vie", "cell": vc})
		var poste: Variant = AdvIsoVillagerLife.work_spot(t, vc, rng)
		if poste != null:
			out.append({"kind": "forge", "cell": poste})
		var bord: Variant = AdvIsoVillagerLife.rest_spot(t, vc, rng)
		if bord != null:
			out.append({"kind": "eau", "cell": bord})
		if sheep_cells.has(vi):
			out.append({"kind": "moutons", "cell": sheep_cells[vi]})
		out.append({"kind": "nuit", "cell": vc})
	return out


## Gain (0..1) à la distance donnée du héros : plein volume sous FULL, silence au-delà de HEAR,
## décroissance douce entre les deux (la scène l'utilise pour savoir si la source vaut une frappe).
static func attenuation(dist: float) -> float:
	if dist <= FULL:
		return 1.0
	if dist >= HEAR:
		return 0.0
	var k: float = (dist - FULL) / (HEAR - FULL)
	return (1.0 - k) * (1.0 - k)


# ── Passe 02 (12) : ambiance sonore des salles de donjon ────────────────────────────────────────
## Une nappe par zone (gouttes, murmures, crépitements, grincements) : même moteur que les villages
## (synthèse par code, aucun fichier audio). La scène pose la 1re source au centre de la salle et la
## seconde près du fond ; « coupée au retour carte » = les joueurs meurent avec la scène.
const ROOM_VOLUME_DB := {"murmures": -18.0, "gouttes": -14.0, "crepitements": -16.0, "grincements": -18.0}
const ROOM_AMBIENCE := {
	"Forêt": ["murmures", "gouttes"], "Brasier": ["crepitements", "grincements"],
	"Brumes": ["gouttes", "grincements"], "Montagne": ["grincements", "gouttes"],
	"Vents": ["murmures", "grincements"], "Ombres": ["murmures", "gouttes"],
	"Désert": ["murmures"], "Marées": ["gouttes", "murmures"],
	"Cristaux": ["grincements", "murmures"], "Rouages": ["grincements", "crepitements"],
	"Arènes": ["murmures"], "Aimants": ["grincements"], "Donjon": ["gouttes", "murmures"],
}


## Sources d'une salle : la nappe de la zone au centre, plus la source secondaire près du fond.
static func room_sources(biome: String, rng: RandomNumberGenerator) -> Array:
	var kinds: Array = ROOM_AMBIENCE.get(biome, ["murmures"])
	var out: Array = [{"kind": String(kinds[0]), "x": 0.5, "z": 0.5}]
	if kinds.size() > 1:
		out.append({"kind": String(kinds[1]), "x": rng.randf_range(0.25, 0.75), "z": 0.12})
	return out


## true pour une boucle continue (« vie », « eau », « nuit », « murmures », « crepitements »), false pour une source à frappes.
static func is_loop(kind: String) -> bool:
	return kind == "vie" or kind == "eau" or kind == "nuit" or kind == "murmures" or kind == "crepitements"


## Délai (s) avant la prochaine frappe d'une source ponctuelle ; 0.0 pour une boucle continue.
## La forge frappe en séries saccadées, avec parfois une vraie pause (le forgeron reprend son souffle).
static func beat(kind: String, rng: RandomNumberGenerator) -> float:
	match kind:
		"forge":
			return (3.0 + rng.randf() * 2.0) if rng.randf() < 0.12 else rng.randf_range(0.8, 1.6)
		"moutons":
			return rng.randf_range(7.0, 15.0)
		"gouttes":
			return rng.randf_range(1.2, 3.6)     # les gouttes tombent à un rythme irrégulier
		"grincements":
			return rng.randf_range(4.0, 9.0)     # une charpente qui bouge de temps en temps
	return 0.0


## Flux audio d'une source : boucle continue pour « vie », « eau », « murmures » et « crepitements »,
## frappe sèche pour « forge », « moutons », « gouttes » et « grincements » (16 bits mono, synthétisé).
static func make_stream(kind: String) -> AudioStreamWAV:
	match kind:
		"forge":
			return _wav(_anvil(), false)
		"moutons":
			return _wav(_bleat(), false)
		"gouttes":
			return _wav(_drip(), false)
		"grincements":
			return _wav(_creak(), false)
		"crepitements":
			return _wav(_crackle_loop(), true)
		"murmures":
			return _wav(_murmur_loop(), true)
		"eau":
			return _wav(_water_loop(), true)
		"nuit":
			return _wav(_crickets(), true)
	return _wav(_village_loop(), true)


## Passe 02 (06) : grillons nocturnes — stridulations aiguës en séries, boucle refermée (1,6 s).
static func _crickets() -> PackedByteArray:
	var dur: float = 1.6
	var n: int = int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		# 4 séries de stridulation (3 impulsions chacune) réparties dans la boucle
		var in_serie: float = fposmod(tt, 0.4)
		var pulse: float = fposmod(in_serie, 0.05)
		var on: float = 1.0 if in_serie < 0.15 and pulse < 0.028 else 0.0
		phase += TAU * 4300.0 / float(RATE)
		var s: float = (sin(phase) * 0.5 + signf(sin(phase)) * 0.2) * on
		var env: float = on * (0.6 + 0.4 * sin(TAU * (in_serie / 0.05)))
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 32767.0))
	return _seamless(data)


## Goutte d'eau : « plop » qui descend, avec un écho atténué (une caverne qui compte les secondes).
static func _drip() -> PackedByteArray:
	var n: int = int(0.42 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		var f: float = 900.0 * exp(-9.0 * tt) + 320.0
		var s: float = sin(TAU * f * tt) * exp(-22.0 * tt)
		if tt > 0.18:      # l'écho, une goutte répercutée
			var t2: float = tt - 0.18
			s += 0.35 * sin(TAU * 640.0 * t2) * exp(-18.0 * t2)
		var env: float = minf(1.0, float(i) / (float(RATE) * 0.002))
		data.encode_s16(i * 2, int(clampf(s * env * 0.7, -1.0, 1.0) * 32767.0))
	return data


## Grincement : une lame de bois/pierre qui pie, montée lente, souffle dessous.
static func _creak() -> PackedByteArray:
	var n: int = int(0.9 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		var f: float = 130.0 + 90.0 * sin(TAU * 0.7 * tt) + 18.0 * sin(TAU * 5.0 * tt)
		phase += TAU * f / float(RATE)
		var s: float = sin(phase) * 0.4 + (randf() * 2.0 - 1.0) * 0.05
		var env: float = minf(1.0, float(i) / (float(RATE) * 0.08)) * sin(PI * clampf(tt / 0.9, 0.0, 1.0))
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 32767.0))
	return data


## Crépitement du feu : fond de braises (souffle grave) et plops aigus placés à dates fixes
## (la boucle de 3 s se referme sans couture, les plops reviennent au même endroit).
static func _crackle_loop() -> PackedByteArray:
	var n: int = int(3.0 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low: float = 0.0
	var pops: Array = [[0.31, 2600.0], [0.87, 1900.0], [1.42, 3100.0], [1.66, 2200.0], [2.28, 2700.0], [2.71, 1800.0]]
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		low = low * 0.90 + (randf() * 2.0 - 1.0) * 0.045
		var s: float = low * 0.9
		for pp: Array in pops:
			var dt: float = tt - float(pp[0])
			if dt >= 0.0 and dt < 0.05:
				s += 0.5 * sin(TAU * float(pp[1]) * dt) * exp(-70.0 * dt)
		data.encode_s16(i * 2, int(clampf(s * 1.6, -1.0, 1.0) * 32767.0))
	return _seamless(data)


## Murmures du donjon : souffle filtré qui va et vient, quelques voix très basses indistinctes.
static func _murmur_loop() -> PackedByteArray:
	var n: int = int(3.0 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low: float = 0.0
	var mid: float = 0.0
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		low = low * 0.955 + (randf() * 2.0 - 1.0) * 0.045
		mid = mid * 0.86 + (randf() * 2.0 - 1.0) * 0.05
		var breathe: float = 0.65 + 0.35 * sin(TAU * 0.5 * tt)     # 1.5 cycles en 3 s : boucle sans couture
		var voice: float = 0.14 * sin(TAU * 95.0 * tt) * (0.6 + 0.4 * sin(TAU * 1.0 * tt + 1.3))
		var s: float = (low * 1.9 + mid * 0.5) * breathe + voice
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _seamless(data)


## Coup d'enclume : partiels métalliques à décroissance rapide, plus un souffle bref.
static func _anvil() -> PackedByteArray:
	var n: int = int(0.28 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var partials := [[2180.0, 0.55, 9.0], [3270.0, 0.30, 11.0], [840.0, 0.22, 6.0]]
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		var s: float = 0.0
		for p: Array in partials:
			s += float(p[1]) * sin(TAU * float(p[0]) * tt) * exp(-float(p[2]) * tt)
		s += (randf() * 2.0 - 1.0) * 0.25 * exp(-60.0 * tt)
		var env: float = minf(1.0, float(i) / (float(RATE) * 0.002))
		data.encode_s16(i * 2, int(clampf(s * env * 0.8, -1.0, 1.0) * 32767.0))
	return data


## Bêlement : « êêê » au timbre nasal, vibrato rapide et hauteur qui retombe.
static func _bleat() -> PackedByteArray:
	var dur: float = 0.5
	var n: int = int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		var f: float = 520.0 - 160.0 * (tt / dur) + 40.0 * sin(TAU * 7.0 * tt)
		phase += TAU * f / float(RATE)
		var s: float = signf(sin(phase)) * 0.35 + sin(phase) * 0.45
		var env: float = minf(1.0, float(i) / (float(RATE) * 0.02)) * (1.0 - pow(tt / dur, 2.0) * 0.6)
		data.encode_s16(i * 2, int(clampf(s * env * 0.6, -1.0, 1.0) * 32767.0))
	return data


## Bruit d'eau : souffle filtré, gonflé par une houle lente dont la période referme la boucle.
static func _water_loop() -> PackedByteArray:
	var n: int = int(2.0 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low: float = 0.0
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		low = low * 0.94 + (randf() * 2.0 - 1.0) * 0.06
		var swell: float = 0.75 + 0.25 * sin(TAU * 1.0 * tt)    # 2 périodes en 2 s : boucle sans couture
		data.encode_s16(i * 2, int(clampf(low * swell * 2.4, -1.0, 1.0) * 32767.0))
	return _seamless(data)


## Brouhaha du village : nappe douce de quelques voix graves, tremolo lent, boucle refermée.
static func _village_loop() -> PackedByteArray:
	var n: int = int(3.0 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var voices := [[110.0, 0.30], [165.0, 0.18], [220.0, 0.12], [275.0, 0.08]]
	for i: int in range(n):
		var tt: float = float(i) / float(RATE)
		var s: float = 0.0
		var vi: int = 0
		for v: Array in voices:
			# f * 3.0 est entier : la nappe se referme sans couture au bout de la boucle
			s += float(v[1]) * sin(TAU * float(v[0]) * tt) * (0.8 + 0.2 * sin(TAU * float(1 + (vi % 2)) * tt))
			vi += 1
		data.encode_s16(i * 2, int(clampf(s * 0.5, -1.0, 1.0) * 32767.0))
	return _seamless(data)


## Referme une boucle : le début est fondu avec la fin pour qu'aucune couture ne claque.
static func _seamless(data: PackedByteArray) -> PackedByteArray:
	var f: int = int(RATE * 0.05)
	var n: int = data.size() / 2
	var out := data.duplicate()
	for i: int in range(f):
		var k: float = float(i) / float(f)
		var a: float = data.decode_s16(i * 2) / 32768.0
		var b: float = data.decode_s16((n - f + i) * 2) / 32768.0
		out.encode_s16(i * 2, int(clampf(a * k + b * (1.0 - k), -1.0, 1.0) * 32767.0))
	return out


static func _wav(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size() / 2
	return w
