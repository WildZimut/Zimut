extends SceneTree
## test_conquete_fluide_v569.gd — V569 : la carte de Conquête reste fluide.
## Réseau de routes figé (un lot de triangles), seuls les repères animés se redessinent,
## repères immobiles figés dans une image, territoire calculé pour toutes les villes.
var failures: int = 0


func _init() -> void:
	_boot.call_deferred()


func check(c: bool, l: String) -> void:
	if c:
		print("  ok  %s" % l)
	else:
		failures += 1
		print("  ÉCHEC  %s" % l)


func _boot() -> void:
	var pm: Node = root.get_node("ProgressionManager")
	root.get_node("GameSettings").tutorial_enabled = false
	var gm: Node = root.get_node("GameManager")
	var d: Dictionary = pm.new_game(4, "Test")
	pm.rebuild_team(d, ["Sylvain"])
	d["campaign_mode"] = "conquest"
	d["conquest"] = {"owned": ["capitale", "clairiere"], "pending_city": "", "battle_count": 3}
	gm.active_save = d
	gm.active_slot = 4
	var sc: Node = (load("res://scenes/ConquestMap.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	for i in 10:
		await process_frame
	var routes: Control = sc._routes
	check(routes.get_node_or_null("RoutesFx") != null, "couche animée des routes séparée du réseau fixe")
	var live: int = 0
	var total: int = 0
	for b: Node in sc._city_buttons.values():
		var pin: Node = b.get_node("CityPin")
		total += 1
		if pin._live():
			live += 1
	print("     repères animés : %d / %d" % [live, total])
	check(total >= 54 and live <= 12, "seuls quelques repères (empire, cibles) se redessinent à chaque image")
	# un repère immobile ne se redessine pas tout seul
	var still: Node = null
	for b: Node in sc._city_buttons.values():
		if not b.get_node("CityPin")._live():
			still = b.get_node("CityPin")
			break
	check(still != null and not still._moves(), "repère immobile figé")
	# territoire : toutes les villes comptent (le shader en prenait 32 au plus)
	var mat: ShaderMaterial = (sc._territory._rect as ColorRect).material
	check(int(mat.get_shader_parameter("count")) == mini(pm.CONQUEST_CITIES.size(), 64) and pm.CONQUEST_CITIES.size() > 32,
		"territoire calculé pour les %d villes" % pm.CONQUEST_CITIES.size())
	# le fond utilise le bruit précalculé
	check((sc._world_art.material as ShaderMaterial).get_shader_parameter("noise_tex") != null, "bruit précalculé pour le fond animé")
	# routes : lot de triangles (tirets et points)
	routes._bp = PackedVector2Array()
	routes._dotted(PackedVector2Array([Vector2.ZERO, Vector2(110, 0)]), 11.0, Color.WHITE, 2.0)
	check(routes._bp.size() == 10 * 8 * 3, "points de route regroupés en triangles (%d sommets)" % routes._bp.size())
	routes._bp = PackedVector2Array()
	routes._bc = PackedColorArray()
	print("")
	if failures > 0:
		print("ÉCHECS : %d" % failures)
		quit(1)
	else:
		print("OK : tous les tests passent.")
		quit(0)
