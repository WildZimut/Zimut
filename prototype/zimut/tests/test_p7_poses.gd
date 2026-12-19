extends SceneTree
## P7.3 — Poses de travail animées des habitants (archive de pré-intégration).
##   • AdvIsoVillagerLife.work_frames : 4 planches par métier artisan (forgeron, herboriste, pêcheur),
##     existantes et décodables, [] pour les métiers sans pose dessinée (repli balancement) ;
##   • cadence et fondu : 4 images à 6 im/s (boucle ≈ 0,667 s), fondu 0,25 s.
##
## Lancement : godot --headless --path . -s tests/test_p7_poses.gd

var fails: int = 0


func check(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1


func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	await process_frame
	var VL: GDScript = load("res://scripts/adventure_iso/AdvIsoVillagerLife.gd")
	check(VL != null, "le moteur de vie des habitants se charge")
	if VL == null:
		print("ÉCHECS : %d" % fails)
		quit(1)
		return

	# 1. Les trois métiers artisans ont une pose dessinée : 4 images, existantes et décodables.
	for id: String in ["forgeron", "herboriste", "pecheur"]:
		var frames: Array = VL.work_frames(id)
		check(frames.size() == 4, "%s : 4 poses de travail proposées" % id)
		var distinct: bool = true
		for i: int in range(frames.size()):
			var path: String = String(frames[i])
			if frames.count(path) > 1:
				distinct = false
			check(FileAccess.file_exists(path), "%s : la planche %s existe" % [id, path])
			if not FileAccess.file_exists(path):
				continue
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(path)
			var png: bool = buf.size() > 8 and buf[0] == 0x89 and buf[1] == 0x50 and buf[2] == 0x4E and buf[3] == 0x47
			check(png, "%s : %s est un PNG valide" % [id, path])
			if not png:
				continue
			var img := Image.new()
			check(img.load_png_from_buffer(buf) == OK and img.get_width() >= 200 and img.get_width() == img.get_height(),
				"%s : %s se décode et est carrée" % [id, path])
		check(distinct, "%s : les 4 poses sont distinctes" % id)

	# 2. Les métiers sans pose dessinée (et un id inconnu) retombent en repli : liste vide.
	for id2: String in ["cultivateur", "garde", "inconnu", ""]:
		check(VL.work_frames(id2).is_empty(), "%s : pas de pose dessinée, repli balancement" % (id2 if id2 != "" else "(vide)"))

	# 3. Cadence et fondu : 4 images à 6 im/s (boucle ≈ 0,667 s), fondu de 0,25 s.
	check(absf(VL.WORK_FPS - 6.0) < 0.001, "cadence de travail : 6 images/s")
	check(absf(VL.POSE_FADE - 0.25) < 0.001, "fondu pose : 0,25 s")
	check(absf(4.0 / VL.WORK_FPS - 0.667) < 0.01, "une boucle de pose dure ≈ 0,667 s")
	var sheet: Dictionary = VL.WORK_SHEET
	check(sheet.size() == 3 and String(sheet.get("forgeron", "")) == "blacksmith" \
		and String(sheet.get("herboriste", "")) == "herbalist" and String(sheet.get("pecheur", "")) == "fisher",
		"les 3 métiers artisans pointent vers leur planche")

	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
