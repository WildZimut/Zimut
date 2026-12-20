extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	assert(EquipmentLook.describe({}).weapon == "")
	assert(EquipmentLook.describe({"arme":{"name":"Épée à deux mains","type":"Arme (2 mains)"}}).weapon == "greatsword")
	assert(EquipmentLook.describe({"arme":{"name":"Double épée"},"bouclier":{"name":"Bois"}}).weapon == "dual")
	assert(not EquipmentLook.describe({"arme":{"name":"Double épée"},"bouclier":{"name":"Bois"}}).shield)
	assert(EquipmentLook.describe({"arme":{"type":"Arc"},"casque":{"name":"Casque en cuir"}}).casque == "cuir")
	for c in ["Tank", "Assassin", "Chasseur", "Mage", "Heal", "Sylvain"]:
		var preview := HeroEquipmentPreview.new()
		root.add_child(preview)
		preview.setup(c, {"arme":{"name":"Double épée"},"casque":{"material":"cuir"}})
		assert(preview._figure is Adv3DHeroRig)
		assert(preview.find_child("Casque",true,false) != null)
		assert(preview.find_children("Lame","MeshInstance3D",true,false).size() == 2)
		preview.queue_free()
	# La fiche construit l'aperçu avant de l'attacher à l'arbre.
	var bow := HeroEquipmentPreview.new()
	bow.setup("Chasseur", {"arme":{"type":"Arc"},"armure":{"material":"cuir"}})
	root.add_child(bow)
	assert(bow.find_child("Corde",true,false) != null)
	assert(bow.find_children("Lame","MeshInstance3D",true,false).is_empty())
	bow.queue_free()
	var empty := HeroEquipmentPreview.new()
	empty.setup("Assassin", {})
	root.add_child(empty)
	assert(empty.find_child("Casque",true,false) == null)
	assert(empty.find_child("Lame",true,false) == null)
	empty.queue_free()
	await process_frame
	print("PASS: actual preview mesh assembly and equipment mapping")
	quit()
