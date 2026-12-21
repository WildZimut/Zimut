class_name MasteryProgression
extends RefCounted
## Phase 5.1 : domaine des quatre maîtrises. Aucun effet de combat activé ici.
## Les choix sont préparés dans une clé additive, sans remplacer voie/rangs,
## styles, talents, niveaux de sorts ou équipements historiques.
## Les prochains lots brancheront ce domaine sur la fiche et la résolution.

const VERSION := 1
const LEVELS: Array[int] = [1, 10, 30, 60]
const LABELS: Array[String] = ["Vagabond", "Adepte", "Maître", "Héros"]
const KEYS: Array[String] = ["approach", "voie", "technique", "vocation"]
const ACTIVE_CLASSES: Array[String] = ["Tank", "Chasseur", "Assassin", "Heal", "Mage", "Sylvain"]
const STATE := "mastery_v2"
const BUILD_CHOICES := "mastery_v2_choices"

static var _definitions: Dictionary = {}
static var _loaded := false

static func supports(classe: String) -> bool:
	return ACTIVE_CLASSES.has(classe)

static func stage_for_level(level: int) -> int:
	for i in range(LEVELS.size() - 1, -1, -1):
		if level >= LEVELS[i]:
			return i
	return 0

static func _rows(path: String, columns: int) -> Array[PackedStringArray]:
	var result: Array[PackedStringArray] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("MasteryProgression: inaccessible " + path)
		return result
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == columns:
			result.append(row)
	return result

static func _add(classe: String, stage: int, voie: String, id: String, label: String) -> void:
	if not supports(classe) or id.is_empty() or stage < 0 or stage >= KEYS.size():
		return
	if not _definitions.has(classe):
		_definitions[classe] = []
	_definitions[classe].append({"stage": stage, "voie": voie, "id": id, "label": label})

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for row in _rows("res://data/voies.txt", 9):
		_add(row[0], 1, "", row[1], row[2])
	for row in _rows("res://data/classes_avancees.txt", 10):
		_add(row[0], 3, row[1], row[2], row[3])
	for row in _rows("res://data/mastery_choices.txt", 5):
		if row[1].is_valid_int() and int(row[1]) in [0, 2]:
			_add(row[0], int(row[1]), row[2], row[3], row[4])

## Les choix de Maître et Héros dépendent de la voie choisie, non du style.
## Retourne des copies : aucune mutation des définitions mises en cache.
static func options(classe: String, stage: int, voie: String = "") -> Array[Dictionary]:
	_load()
	var out: Array[Dictionary] = []
	for option: Dictionary in _definitions.get(classe, []):
		if int(option["stage"]) == stage and (String(option["voie"]).is_empty() or option["voie"] == voie):
			out.append(option.duplicate(true))
	return out

static func _valid(classe: String, stage: int, voie: String, id: String) -> bool:
	_load()
	for option: Dictionary in _definitions.get(classe, []):
		if int(option["stage"]) == stage and option["id"] == id and (String(option["voie"]).is_empty() or option["voie"] == voie):
			return true
	return false

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _state(entry: Dictionary) -> Dictionary:
	var state := _dict(entry.get(STATE, {}))
	if int(state.get("version", 0)) != VERSION:
		return {}
	return state

## La maîtrise ancienne était un maximum acquis, indépendant du build.
## Une vocation avancée préexistante ne donne pas Héros avant le niveau 60.
static func _legacy_rank_stage(classe: String, loadout: Dictionary) -> int:
	var highest := 0
	var ranks := _dict(_dict(loadout.get("voie", {})).get("ranks", {}))
	for id: Variant in ranks:
		if _valid(classe, 1, "", String(id)):
			var rank := int(ranks[id])
			highest = maxi(highest, 2 if rank >= 4 else (1 if rank > 0 else 0))
	return highest

static func _legacy_stage(classe: String, entry: Dictionary) -> int:
	var highest := maxi(clampi(int(entry.get("hero_mastery", 0)), 0, 2), _legacy_rank_stage(classe, entry))
	var builds: Variant = entry.get("builds", [])
	if builds is Array:
		for build: Variant in builds:
			if build is Dictionary:
				highest = maxi(highest, _legacy_rank_stage(classe, build))
	return highest

static func unlocked_stage(classe: String, entry: Dictionary) -> int:
	if not supports(classe):
		return 0
	var state := _state(entry)
	return maxi(stage_for_level(int(entry.get("level", 1))),
		maxi(clampi(int(state.get("highest_stage", 0)), 0, 3), _legacy_stage(classe, entry)))

static func label(classe: String, entry: Dictionary) -> String:
	return LABELS[unlocked_stage(classe, entry)]

static func _legacy_choices(classe: String, loadout: Dictionary, stage: int) -> Dictionary:
	var legacy := _dict(loadout.get("voie", {}))
	var voie := String(legacy.get("main", ""))
	var result := {}
	if stage >= 1 and _valid(classe, 1, "", voie):
		result["voie"] = voie
		var vocation := String(legacy.get("adv", ""))
		if stage >= 3 and _valid(classe, 3, voie, vocation):
			result["vocation"] = vocation
	return result

## Idempotent. Aucun champ préexistant n'est réécrit, même si sa vocation est
## inaccessible dans le nouveau système. Une version future est laissée intacte.
static func ensure_entry(classe: String, entry: Dictionary) -> void:
	if entry.is_empty() or not supports(classe):
		return
	if not entry.has(STATE):
		entry[STATE] = {"version": VERSION, "highest_stage": unlocked_stage(classe, entry),
			"choices": _legacy_choices(classe, entry, unlocked_stage(classe, entry))}
	var state := _state(entry)
	if state.is_empty():
		return
	state["highest_stage"] = unlocked_stage(classe, entry)
	if not state.has("choices"):
		state["choices"] = _legacy_choices(classe, entry, int(state["highest_stage"]))
	var builds: Variant = entry.get("builds", [])
	if builds is Array:
		for build: Variant in builds:
			if build is Dictionary and not build.has(BUILD_CHOICES):
				build[BUILD_CHOICES] = _legacy_choices(classe, build, int(state["highest_stage"]))

static func _active_build(entry: Dictionary) -> Dictionary:
	var builds: Variant = entry.get("builds", [])
	var index := int(entry.get("build_index", -1))
	if builds is Array and index >= 0 and index < builds.size():
		return _dict(builds[index])
	return {}

static func _raw_choices(entry: Dictionary) -> Dictionary:
	var state := _state(entry)
	if state.is_empty():
		return {}
	var build := _active_build(entry)
	return _dict(build.get(BUILD_CHOICES, {})) if not build.is_empty() else _dict(state.get("choices", {}))

## Lecture sans effet de bord, filtrée sur les options autorisées pour ce héros.
## Les clés inconnues ne sont pas effacées de la sauvegarde.
static func choices(classe: String, entry: Dictionary) -> Dictionary:
	var source := _raw_choices(entry)
	var result := {}
	var voie := ""
	for stage in range(KEYS.size()):
		if stage > unlocked_stage(classe, entry):
			break
		var key := KEYS[stage]
		var id := String(source.get(key, ""))
		if not id.is_empty() and _valid(classe, stage, voie, id):
			result[key] = id
			if stage == 1:
				voie = id
	return result

static func _write_choices(entry: Dictionary, selection: Dictionary) -> void:
	var build := _active_build(entry)
	if not build.is_empty():
		build[BUILD_CHOICES] = selection.duplicate(true)
	else:
		var state := _state(entry)
		if not state.is_empty():
			state["choices"] = selection.duplicate(true)

## Le contrôleur de combat/UI transmet obligatoirement l'état du combat.
## Gratuit : aucun coût, aucun changement de rang, de sort ou de caractéristique.
## Retour : "" si OK, raison sinon. Un changement de voie libère les choix
## dépendants, sans effacer les autres builds ni leurs anciennes données.
static func choose(classe: String, entry: Dictionary, stage: int, id: String, in_combat: bool) -> String:
	if in_combat:
		return "Choix impossible en combat."
	if not supports(classe) or entry.is_empty() or stage < 0 or stage >= KEYS.size():
		return "Maîtrise inconnue."
	if stage > unlocked_stage(classe, entry):
		return "Stade non débloqué."
	# Vérifier la version et l'option avant toute migration ou mutation.
	if entry.has(STATE) and _state(entry).is_empty():
		return "Version de maîtrise non prise en charge."
	var current := choices(classe, entry)
	if not entry.has(STATE):
		var source := _active_build(entry)
		current = _legacy_choices(classe, source if not source.is_empty() else entry, unlocked_stage(classe, entry))
	var voie := String(current.get("voie", ""))
	if not _valid(classe, stage, voie, id):
		return "Choix incompatible avec la voie."
	ensure_entry(classe, entry)
	var selection := _raw_choices(entry).duplicate(true)
	var key := KEYS[stage]
	if stage == 1 and String(selection.get(key, "")) != id:
		selection.erase("technique")
		selection.erase("vocation")
	selection[key] = id
	_write_choices(entry, selection)
	return ""

static func reset_choices(classe: String, entry: Dictionary, in_combat: bool) -> bool:
	if in_combat or entry.is_empty() or not supports(classe):
		return false
	ensure_entry(classe, entry)
	if _state(entry).is_empty():
		return false
	_write_choices(entry, {})
	return true

## Création d'un build : une copie explicite de la sélection active, ou
## migration de la voie du snapshot fourni. Les choix ne sont jamais partagés
## par référence entre le build et le héros.
static func initialize_build(classe: String, entry: Dictionary, build: Dictionary, snapshot: Dictionary) -> void:
	ensure_entry(classe, entry)
	if _state(entry).is_empty():
		return
	if snapshot.get(BUILD_CHOICES) is Dictionary:
		build[BUILD_CHOICES] = _dict(snapshot[BUILD_CHOICES]).duplicate(true)
	elif snapshot.has("voie"):
		build[BUILD_CHOICES] = _legacy_choices(classe, build, unlocked_stage(classe, entry))
	else:
		build[BUILD_CHOICES] = _raw_choices(entry).duplicate(true)

## Quitter ou supprimer un build actif conserve ses choix dans le mode libre,
## comme pour l'équipement et les sorts existants.
static func preserve_free_choices(classe: String, entry: Dictionary) -> void:
	if not supports(classe) or entry.is_empty():
		return
	ensure_entry(classe, entry)
	var state := _state(entry)
	if not state.is_empty() and not _active_build(entry).is_empty():
		state["choices"] = _raw_choices(entry).duplicate(true)
