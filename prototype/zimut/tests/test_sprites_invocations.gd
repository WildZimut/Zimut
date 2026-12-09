extends SceneTree
## Sprites des invocations statiques et des pièges : présents, recadrés (posés au sol), poids raisonnable.
##   godot --headless --path . -s tests/test_sprites_invocations.gd
var fails: int = 0
func ck(c: bool, m: String) -> void:
	print(("  ok  " if c else "  ÉCHEC  ") + m)
	if not c:
		fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var keys: Array[String] = []
	for nm: String in Combat.SUMMONS.keys():
		var info: Dictionary = Combat.SUMMONS[nm]
		if bool(info.get("static", false)) or bool(info.get("terrain", false)) or bool(info.get("beacon", false)):
			keys.append(EntityView.sprite_key(nm))
	keys.append_array(["mine", "piege_a_ressort", "piege_loup"])
	for k: String in keys:
		var path: String = "res://assets/sprites/summons/%s.png" % k
		if not ResourceLoader.exists(path):
			ck(false, "%s : sprite manquant" % k)
			continue
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var w: int = img.get_width()
		var h: int = img.get_height()
		ck(maxi(w, h) <= 512, "%s : taille %dx%d (≤ 512)" % [k, w, h])
		var used: Rect2i = img.get_used_rect()
		var bottom_gap: int = h - used.end.y
		ck(bottom_gap <= 12, "%s : posé au sol (marge basse %d px)" % [k, bottom_gap])
		ck(used.size.x * used.size.y >= int(w * h * 0.6) or used.size.x >= w - 24, "%s : recadré sur son contenu" % k)
	# Pièges : sprite choisi selon le sort
	ck(root.get_node("GameManager").trap_sprite("Poser Mine", true) == "mine", "mine → mine.png")
	ck(root.get_node("GameManager").trap_sprite("Piège à ressort", false) == "piege_a_ressort", "ressort → piege_a_ressort.png")
	ck(root.get_node("GameManager").trap_sprite("Piège à loup", false) == "piege_loup", "autre piège → piege_loup.png")
	print("ÉCHECS : %d" % fails)
	quit(1 if fails > 0 else 0)
