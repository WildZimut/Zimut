extends SceneTree
## Analyse statique de la taille des builds (sans combat) : pour chaque niveau et chaque taille N,
##  • choix : sorts débloqués (hors sorts exclusifs) et part emportée N / débloqués ;
##  • différence entre styles : sorts communs moyens entre les builds proposés pour 2 styles d'une classe ;
##  • pureté : part du build composée de sorts « du style » (étiquette de poids ≥ 2).
## godot --headless --path . -s tests/sim_taille_build_statique.gd
func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	print("niveau | N | débloqués | part emportée | communs entre styles (sur N) | % du build commun | pureté du style")
	for lvl: int in [10, 20, 30, 50, 80, 100]:
		for n: int in [10, 9, 8, 7, 6, 5, 4]:
			var unl_sum: float = 0.0
			var common_sum: float = 0.0
			var common_pairs: int = 0
			var pure_sum: float = 0.0
			var pure_n: int = 0
			var classes: Array = pm.class_names()
			for classe: String in classes:
				var rows: Array = pm.spells_of(classe)
				var unl: Array = []
				for r: Dictionary in rows:
					if int(r["level"]) <= lvl and Voies.spell_owner(classe, String(r["name"])) == "":
						unl.append(String(r["name"]))
				unl_sum += unl.size()
				var builds: Array = []
				for st: Dictionary in Styles.list(classe):
					var b: Array[String] = Styles.suggest(classe, String(st["id"]), unl, rows, n)
					builds.append(b)
					var core: int = 0
					for r2: Dictionary in rows:
						if b.has(String(r2["name"])) and Styles.is_core(Styles.tags_of_row(classe, r2), st):
							core += 1
					pure_sum += float(core) / maxf(1.0, b.size())
					pure_n += 1
				for i: int in builds.size():
					for j: int in range(i + 1, builds.size()):
						var c: int = 0
						for nm: String in builds[i]:
							if (builds[j] as Array).has(nm):
								c += 1
						common_sum += c
						common_pairs += 1
			var unl_avg: float = unl_sum / classes.size()
			var eff_n: float = minf(n, unl_avg)
			var com: float = common_sum / common_pairs
			print("%3d | %2d | %5.1f | %4.0f %% | %4.1f | %4.0f %% | %4.0f %%" % [lvl, n, unl_avg, 100.0 * eff_n / unl_avg, com, 100.0 * com / eff_n, 100.0 * pure_sum / pure_n])
	quit(0)
