extends SceneTree
## test_ambiance_meteo_v574.gd — V574 : ambiances sonores, bruits de pas et météo des Nations.
var failures: int = 0


func _init() -> void:
	_boot.call_deferred()


func check(c: bool, l: String) -> void:
	if c:
		print("  ok  %s" % l)
	else:
		failures += 1
		print("  ÉCHEC  %s" % l)


func _boot() -> void:
	var music: Node = root.get_node("Music")
	var sfx: Node = root.get_node("Sfx")
	var nations: Array = ["Forêt", "Brasier", "Brumes", "Arènes", "Montagne", "Aimants", "Vents", "Ombres", "Désert", "Marées", "Cristaux", "Rouages", "Donjon"]
	var amb_ok: bool = true
	for b: String in nations:
		var key: String = String((music.AMBIANCE as Dictionary).get(b, ""))
		if key == "" or not ResourceLoader.exists("res://assets/audio/ambiance/%s.ogg" % key):
			amb_ok = false
			print("     ambiance manquante : ", b)
	check(amb_ok, "une ambiance sonore par Nation (13)")
	music.ambience("Forêt")
	check(music._amb_key == "foret" and music._amb.playing, "l'ambiance de la Forêt démarre")
	music.ambience("Forêt")
	check(music._amb_key == "foret", "relancer la même ambiance ne la coupe pas")
	music.stop_ambience()
	check(music._amb_target <= -59.0, "arrêt en fondu")
	var steps_ok: bool = true
	for b: String in nations:
		var s: String = String((sfx.STEP_OF as Dictionary).get(b, ""))
		if s == "" or not (sfx._bank as Dictionary).has(s):
			steps_ok = false
	check(steps_ok, "bruit de pas propre au sol de chaque Nation")
	var ISO: GDScript = load("res://scripts/adventure_iso/AdvIsoWorld.gd")
	var weather_ok: bool = true
	for b: String in ["Forêt", "Montagne", "Brasier", "Marées", "Brumes", "Désert", "Arènes", "Vents", "Cristaux", "Ombres", "Rouages", "Aimants", "Donjon"]:
		var host := Control.new()
		root.add_child(host)
		ISO._da_weather(host, b)
		var n: int = 0
		for c: Node in host.get_children():
			if c is CPUParticles2D:
				n += 1
		if n == 0:
			weather_ok = false
			print("     pas de météo : ", b)
		host.queue_free()
	check(weather_ok, "météo propre à chaque Nation")
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
