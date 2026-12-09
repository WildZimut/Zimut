extends SceneTree
## Génère STYLES.md (styles de jeu par classe, sorts de chaque style) à partir des données.
## godot --headless --path . -s tools/gen_styles_md.gd
func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	var md: PackedStringArray = []
	md.append("# Styles de jeu (déc. 2026)")
	md.append("")
	md.append("Chaque classe se joue d'au moins **3 façons**. Un style n'est pas une voie : il se joue avec l'une ou l'autre voie (« voies conseillées ») et c'est le choix des **10 sorts actifs du build** qui le définit. Chaque héros a 3 builds ; chaque build garde sa voie, ses rangs, son capital et son style.")
	md.append("")
	md.append("- Fiche Personnages → SORTS : un bouton par style remplit le build avec 10 sorts adaptés (modifiable ensuite). Chaque sort affiche ses étiquettes (Frappe, Zone, Contrôle, Altérations, Soins, Renforts, Protection, Puissance, Invocations, Mobilité), calculées par le parseur de combat.")
	md.append("- Données : `data/styles.txt` (styles et poids des étiquettes), `data/sorts_styles.txt` (corrections d'étiquettes). Code : `scripts/Styles.gd`. Test : `tests/test_styles.gd` (≥ 6 sorts par style, ≥ 3 avant le niveau 20, builds proposés différents, chaque voie conseillée pour ≥ 2 styles).")
	md.append("- Ce fichier est généré par `tools/gen_styles_md.gd`.")
	md.append("")
	for classe: String in pm.class_names():
		var rows: Array = pm.spells_of(classe).duplicate()
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) < int(b["level"]))
		md.append("## %s" % ("Ingénieur" if classe == "Artificier" else classe))
		md.append("")
		md.append("| Style | Voies conseillées | Sorts du style (niveau) |")
		md.append("|---|---|---|")
		for st: Dictionary in Styles.list(classe):
			var vn := PackedStringArray()
			for v: String in st["voies"]:
				vn.append(Voies.voie_name(classe, v))
			var sp := PackedStringArray()
			for row: Dictionary in rows:
				if Styles.is_core(Styles.tags_of_row(classe, row), st):
					sp.append("%s (%d)" % [row["name"], int(row["level"])])
			md.append("| **%s %s** — %s | %s | %s |" % [st["icon"], st["name"], st["desc"], " ou ".join(vn), ", ".join(sp)])
		md.append("")
	var f := FileAccess.open("res://STYLES.md", FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
	quit(0)
