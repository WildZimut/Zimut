extends SceneTree
const Storage = preload("res://scripts/SaveStorage.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ÉCHEC ", label)

func _init() -> void:
	var path := "user://zimut2_storage_test_%d.json" % OS.get_process_id()
	Storage.erase(path)
	var old := {"team": [{"classe": "Mage"}], "gold": 42, "cards": {"collection": ["a"]}, "adventure": {"zone": "Forêt"}}
	var next := old.duplicate(true)
	next["gold"] = 99
	var old_json: Dictionary = JSON.parse_string(JSON.stringify(old))
	var next_json: Dictionary = JSON.parse_string(JSON.stringify(next))
	check(not Storage.exists(path), "absent")
	check(Storage.write(path, old), "premier enregistrement")
	check(Storage.read(path) == old_json, "lecture tous les modes")
	check(Storage.write(path, next), "remplacement")
	check(Storage.read(path) == next_json, "nouveau principal")
	check(Storage.read_json(path + ".bak") == old_json, "secours ancien")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("incomplet")
	corrupt.close()
	check(Storage.read(path) == old_json, "récupération corruption")
	check(Storage.write(path, next), "réécriture après corruption")
	check(Storage.read_json(path + ".bak") == old_json, "bon secours préservé")
	DirAccess.remove_absolute(path)
	check(Storage.exists(path) and Storage.read(path) == old_json, "principal manquant")
	check(not Storage.write(path, {}), "refus de sauvegarde vide")
	check(Storage.read(path) == old_json, "secours intact")
	Storage.erase(path)
	check(not Storage.exists(path), "effacement comprend le secours")
	print("ÉCHECS : ", failures)
	quit(1 if failures else 0)
