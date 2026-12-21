extends SceneTree
const R = preload("res://scripts/MasteryCombat.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ", message)

func _initialize() -> void:
	var hunters := [{"uid": 1, "classe": "Chasseur", R.SNAP: {"technique": "reseau_balises"}},
		{"uid": 2, "classe": "Sylvain", R.SNAP: {"voie": "gardien"}},
		{"uid": 3, "classe": "Chasseur", R.SNAP: {"approach": "tir_pose"}}]
	var summons := [
		{"uid": 10, "owner": 1, "beacon": true, "x": 3, "y": 2, "current_pv": 20},
		{"uid": 11, "owner": 1, "beacon": true, "x": 5, "y": 2, "current_pv": 20},
		{"uid": 20, "owner": 2, "x": 4, "y": 3, "current_pv": 20},
		{"uid": 21, "owner": 2, "x": 4, "y": 4, "current_pv": 0},
		{"uid": 30, "owner": 3, "beacon": true, "x": 0, "y": 0, "current_pv": 20}]
	var index := R.proximity_index(hunters, summons)
	check(index.size() <= 3 * 13, "borne de cellules par invocation pertinente")
	check(R.proximity_index([], summons).is_empty(), "compatibilité sans index")
	for y in range(9):
		for x in range(9):
			var target := {"uid": 99, "x": x, "y": y}
			var want_beacon := absi(x - 3) + absi(y - 2) <= 2 or absi(x - 5) + absi(y - 2) <= 2
			var want_summon := absi(x - 4) + absi(y - 3) <= 2
			var result := R.nearby_owners(index, target)
			check(result.beacons == ([1] if want_beacon else []), "balise unique %d,%d" % [x, y])
			check(result.summons == ([2] if want_summon else []), "invocation vivante %d,%d" % [x, y])
	check(R.nearby_owners(index, summons[2]).summons.is_empty(), "pas de proximité avec soi-même")
	# Se déplacer ou mourir reconstruit l'index, sans marqueurs fantômes.
	summons[0]["x"] = 0
	summons[1]["current_pv"] = 0
	var moved := R.proximity_index(hunters, summons)
	check(R.nearby_owners(moved, {"x": 5, "y": 2}).beacons.is_empty(), "balise morte / déplacée")
	check(R.nearby_owners(moved, {"x": 0, "y": 2}).beacons == [1], "nouvelle position")
	check(R.proximity_index([hunters[2]], summons).is_empty(), "aucune option de proximité")
	print("Phase 5.5 index : %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
