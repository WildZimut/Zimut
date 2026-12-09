extends SceneTree
## test_slowmo.gd — Ralentis de combat (déc. 2026) : plusieurs arrêts sur image / ralentis qui se
## chevauchent (deux K.O. d'un même sort de zone…) rendent toujours la vitesse normale à la fin.
## Avant, le combat pouvait rester bloqué à 6 % ou 30 % de vitesse jusqu'à la fin.
## Lancement : godot --headless --path . -s tests/test_slowmo.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _real_wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _boot() -> void:
	SlowMo.reset()
	check(is_equal_approx(Engine.time_scale, 1.0), "vitesse normale au départ")
	# Deux K.O. presque en même temps + un arrêt sur image pendant le ralenti
	SlowMo.pulse(0.06, 0.14)
	SlowMo.pulse(0.3, 0.59)
	await _real_wait(0.05)
	SlowMo.pulse(0.06, 0.14)
	SlowMo.pulse(0.3, 0.59)
	check(Engine.time_scale < 0.1, "arrêt sur image : jeu presque figé (×%.2f)" % Engine.time_scale)
	await _real_wait(0.25)
	SlowMo.pulse(0.05, 0.1)
	check(is_equal_approx(Engine.time_scale, 0.05), "le plus fort ralenti l'emporte (×%.2f)" % Engine.time_scale)
	await _real_wait(0.15)
	check(is_equal_approx(Engine.time_scale, 0.3), "puis retour au ralenti du K.O. (×%.2f)" % Engine.time_scale)
	await _real_wait(0.6)
	check(is_equal_approx(Engine.time_scale, 1.0), "tous les ralentis finis : vitesse normale (×%.2f)" % Engine.time_scale)
	check(SlowMo.active_count() == 0, "plus aucun ralenti en cours")
	# Tours de l'ordinateur accélérés pendant un ralenti
	SlowMo.pulse(0.3, 0.2)
	SlowMo.set_base(2.0)
	check(is_equal_approx(Engine.time_scale, 0.6), "accéléré × ralenti (×%.2f)" % Engine.time_scale)
	await _real_wait(0.3)
	check(is_equal_approx(Engine.time_scale, 2.0), "fin du ralenti : vitesse des tours ennemis gardée (×%.2f)" % Engine.time_scale)
	SlowMo.reset()
	check(is_equal_approx(Engine.time_scale, 1.0), "reset : vitesse normale")
	# Aucun script n'écrit plus Engine.time_scale directement (sauf SlowMo)
	var offenders: Array = []
	for dir: String in ["res://scripts", "res://scripts/adventure_iso", "res://scripts/adventure3d"]:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd") or f == "SlowMo.gd":
				continue
			var txt: String = FileAccess.get_file_as_string(dir + "/" + f)
			var re := RegEx.create_from_string("Engine\\.time_scale\\s*=[^=]")
			if re.search(txt) != null:
				offenders.append(f)
	check(offenders.is_empty(), "Engine.time_scale n'est modifié que par SlowMo %s" % str(offenders))
	print("\n%s (%d échec(s))" % ["OK" if fails == 0 else "ÉCHEC", fails])
	quit(1 if fails > 0 else 0)
