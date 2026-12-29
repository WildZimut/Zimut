extends SceneTree
const Secrets := preload("res://scripts/SylveSecrets.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var ids := Secrets.SPOTS.keys()
	var n := 0
	for a in ids:
		for b in ids:
			if a == b:
				continue
			var other := ids.duplicate()
			other.erase(a)
			other.erase(b)
			var save := {"gold":5}
			var adv := {"zone":"foret_sylve"}
			var night := n % 2 == 0
			for id in [a, b, other[0]]:
				check(Secrets.visit(save, adv, Secrets.CHEST, night).is_empty(), "pas de gain prématuré")
				var cell: Vector2i = Secrets.SPOTS[id][0]
				check(not Secrets.visit(save, adv, cell + Vector2i.RIGHT, night).is_empty(), "indice")
				adv = JSON.parse_string(JSON.stringify(adv))
				check(Secrets.visit(save, adv, cell, night).is_empty(), "indice déjà lu")
			check(Secrets.hint(adv).contains("pierres"), "indice final")
			check(Secrets.visit(save, adv, Secrets.CHEST, night).contains("35"), "coffre")
			for i in range(2):
				adv = JSON.parse_string(JSON.stringify(adv))
				check(Secrets.visit(save, adv, Secrets.CHEST, not night).is_empty() and save.gold == 40, "gain unique")
				check(Secrets.hint(adv).contains("lune" if night else "sous-bois"), "collection")
			n += 1
	check(n == 6, "six permutations")
	print(n, " parcours, erreurs ", failures)
	quit(int(failures > 0))
