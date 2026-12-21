extends SceneTree
## Test de la formule réelle Combat, utilisée par la résolution, l'aperçu et le score IA.
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var att := {"classe": "Chasseur", "team": "player", "x": 0, "y": 0, "force": 0, "agility": 0,
		"_start_pos": Vector2i.ZERO, "statuses": [], "current_pv": 100, "max_pv": 100}
	var target := {"classe": "Gobelin", "team": "enemy", "x": 4, "y": 0, "defense": 0,
		"facing": Vector2i(-1, 0), "statuses": [], "current_pv": 100, "max_pv": 100}
	var rng := RandomNumberGenerator.new()
	var old := Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, true, 0.0, rng)
	att[MasteryCombat.SNAP] = {"approach": "tir_pose"}
	var copy := att.duplicate(true)
	var preview := Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, true, 0.0, rng)
	check(absf(float(preview.dmg) - 1.1 * float(old.dmg)) <= 2.0, "aperçu réel majoré")
	check(att == copy, "aperçu sans Mutation")
	rng.seed = 123
	var hit := Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, false, 0.0, rng)
	att.erase(MasteryCombat.SNAP)
	rng.seed = 123
	var legacy_hit := Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, false, 0.0, rng)
	check(absf(float(hit.dmg) - 1.1 * float(legacy_hit.dmg)) <= 2.0, "résolution réelle majorée à aléa identique")
	att[MasteryCombat.SNAP] = {"approach": "tir_pose"}
	att.x = 1
	var moving_preview := Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, true, 0.0, rng)
	att.erase(MasteryCombat.SNAP)
	check(moving_preview == Combat.calc_damage(att, target, 100.0, "phys", 0.0, true, true, 0.0, rng), "simulation de déplacement sans tir posé")
	print("Phase 5.2 résolution : %d échecs" % failures)
	quit(1 if failures else 0)
