class_name SaveStorage
extends RefCounted
## Stockage JSON indépendant des modes. Le fichier précédent valide est conservé
## jusqu'à la promotion du temporaire vérifié. Pas de suppression du principal
## avant un renommage, ni de remplacement d'une bonne sauvegarde par une corrompue.

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parser := JSON.new()
	var error := parser.parse(f.get_as_text())
	f.close()
	return parser.data if error == OK and parser.data is Dictionary else {}


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or not read_json(path + ".bak").is_empty()


static func read(path: String) -> Dictionary:
	var data := read_json(path)
	return read_json(path + ".bak") if data.is_empty() else data


static func _write_verified(path: String, payload: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	var error := f.get_error()
	f.close()
	return error == OK and FileAccess.get_file_as_string(path) == payload and not read_json(path).is_empty()


static func write(path: String, data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var payload := JSON.stringify(data, "\t")
	var tmp := path + ".tmp"
	if not _write_verified(tmp, payload):
		return false
	# Ne remplace le secours que si le principal est encore lisible.
	if not read_json(path).is_empty():
		var backup_tmp := path + ".bak.tmp"
		if not _write_verified(backup_tmp, FileAccess.get_file_as_string(path)):
			return false
		if DirAccess.rename_absolute(backup_tmp, path + ".bak") != OK:
			return false
	# Si le système refuse le remplacement, laisser le principal et le secours
	# intacts ; l'appelant doit traiter false, plutôt que réécrire en place.
	if DirAccess.rename_absolute(tmp, path) != OK:
		return false
	return FileAccess.get_file_as_string(path) == payload


static func erase(path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp", ".bak.tmp"]:
		var candidate := path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
