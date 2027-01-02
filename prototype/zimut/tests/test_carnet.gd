extends SceneTree
const Album := preload("res://scripts/SylveAlbum.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var save := {"bestiary":{"Loup gris":{"seen":2,"killed":1},"Loup forestier":{"seen":3,"killed":2},
		"Dryade":{"nation":"Brumes","seen":1,"killed":1}}}
	var before := save.duplicate(true)
	var album := Album.collect(save)
	check(album.size()==1 and album["Loup forestier"].killed==3,"fusion des loups")
	check(save==before and Album.victories(album)==1,"lecture ancienne sauvegarde")
	var pm := root.get_node("ProgressionManager")
	var data: Dictionary = pm._fresh_save()
	data.bestiary = {}
	for key: String in Album.ENTRIES:
		var name := "☠ BOSS "+key if key.begins_with("Tharok") else key
		data.bestiary[name] = {"seen":1,"killed":1,"nation":"Forêt"}
	check(Achievements.stat(data,"sylve_species")==11,"collection")
	Achievements.check(data)
	for n in [3,6,8,11]:
		check(Achievements.is_unlocked(data,"sylve_"+str(n)),"titre "+str(n))
	var count := str(data.get("resources",{}))
	check(Achievements.check(data).is_empty() and count == str(data.get("resources",{})),"gain unique")
	var ui: CanvasLayer = load("res://scripts/TrophyUI.gd").new()
	root.add_child(ui)
	ui.open(data,"sylve")
	check(ui._body.get_node("SylveProgress").value == 11,"carnet complet")
	ui.free()
	print("Carnet · erreurs ",failures)
	quit(int(failures > 0))
