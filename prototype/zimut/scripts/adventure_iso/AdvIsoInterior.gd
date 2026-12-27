class_name AdvIsoInterior
extends RefCounted
## AdvIsoInterior.gd — intérieurs visitables des villages (P7.2, troisième lot).
##
## Certaines bâtisses d'un village s'ouvrent sur une pièce vue en intérieur (image de la
## pré-intégration, fond opaque) : la forge et l'herboristerie. Le moteur est statique et sans
## rendu : il repère les bâtisses dont le dessin correspond (même tirage déterministe que la passe
## de dessin : famille « building », rang → image), propose un seuil praticable et les points
## d'intérêt de la pièce ; la scène valide le seuil avec sa marche fine, ouvre la vue et câble les
## points — le moteur propose, la scène dispose. Les services des artisans s'y grefferont
## progressivement (P7.5). Tests : tests/test_p7_interieurs.gd.

const IMAGE_ROOT := "res://assets/sprites/interiors/"

## Les intérieurs proposés : kinds de bâtisses déclencheurs (parmi les choix dessinés de la
## famille « building »), image, titre, couleur d'accent et points d'intérêt — position normalisée
## dans l'image (0-1), étiquette et réplique affichée quand on les touche.
const INTERIORS := {
	"forge": {
		"image": IMAGE_ROOT + "interior_01.png",
		"titre": "La forge du village",
		"accent": Color(0.85, 0.42, 0.18),
		"kinds": ["forge", "art_forge"],
		"points": [
			{"pos": Vector2(0.50, 0.40), "label": "Le fourneau", "line": "Le feu ne s'éteint jamais ici, même la nuit."},
			{"pos": Vector2(0.64, 0.50), "label": "L'enclume", "line": "Chaque lame passée ici a chanté des heures."},
			{"pos": Vector2(0.27, 0.50), "label": "Le coffre", "line": "Les lingots du village dorment là, bien comptés."},
		],
	},
	"herboristerie": {
		"image": IMAGE_ROOT + "interior_00.png",
		"titre": "L'herboristerie du village",
		"accent": Color(0.42, 0.68, 0.38),
		"kinds": ["echoppe", "art_alchimiste", "atelier_alchimiste"],
		"points": [
			{"pos": Vector2(0.51, 0.37), "label": "Le chaudron", "line": "La décoction bout doucement, ça sent la Sylve."},
			{"pos": Vector2(0.38, 0.38), "label": "Les fioles", "line": "Chaque teinte a son usage, ne les mélangez pas."},
			{"pos": Vector2(0.70, 0.42), "label": "L'herbier", "line": "Séchées à l'ombre, ces fleurs gardent leur vertu."},
		],
	},
	# Passe 02 (07) : intérieurs complétés (les quatre ateliers d'AdvIsoSettlement.WORKSHOPS sont
	# maintenant visitables) ; les images de la pré-intégration sont réutilisées, seul le four de la
	# forge (interior_01) convient à la boulangerie, l'échoppe (interior_00) à la boutique.
	"boulangerie": {
		"image": IMAGE_ROOT + "interior_01.png",
		"titre": "La boulangerie du village",
		"accent": Color(0.90, 0.66, 0.28),
		"kinds": ["art_boulangerie"],
		"points": [
			{"pos": Vector2(0.50, 0.40), "label": "Le four à pain", "line": "La première fournée est sortie avant l'aube."},
			{"pos": Vector2(0.30, 0.50), "label": "La pétrissoire", "line": "La pâte lève tranquille, sans se presser."},
			{"pos": Vector2(0.68, 0.48), "label": "L'étal du pain", "line": "Cassez la croûte, elle chante."},
		],
	},
	"boutique": {
		"image": IMAGE_ROOT + "interior_00.png",
		"titre": "La boutique du village",
		"accent": Color(0.30, 0.52, 0.85),
		"kinds": ["art_boutique"],
		"points": [
			{"pos": Vector2(0.46, 0.42), "label": "Le comptoir", "line": "Marché des deux nations, on ne chichite pas."},
			{"pos": Vector2(0.68, 0.38), "label": "Les étagères", "line": "De tout, sauf ce que vous cherchez, ça arrive."},
			{"pos": Vector2(0.30, 0.46), "label": "La balance de prix", "line": "Poids juste, monnaie sonnante."},
		],
	},
}

const BUILDING_FAM := "building"   # bâtisses d'une case (les « grands » 2 × 2 restent des lieux)
const DOOR_REACH := 2.6            # m du seuil : l'intérieur s'ouvre à l'arrivée (comme un dialogue)


## Bâtisses à intérieur, par village : au plus une bâtisse par intérieur proposé, chaque seuil
## étant une case libre collée à la bâtisse (la plus proche du lieu). Vide si rien ne convient.
static func interior_doors(t: Dictionary) -> Array:
	var out: Array = []
	var villages: Array = t.get("villages", []) as Array
	if villages.is_empty():
		return out
	var claims: Dictionary = AdvIsoWorld.hamlet_cells(t)
	var choices: Array = AdvIsoWorld.decor_choices(String(t["biome"]), BUILDING_FAM)
	if choices.is_empty():
		return out
	var radius: int = AdvIsoWorld.VILLAGE_RADIUS
	for pv: Variant in villages:
		var home: Vector2i = pv as Vector2i
		var pris: Dictionary = {}
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if pris.size() >= INTERIORS.size():
					break
				var c: Vector2i = home + Vector2i(dx, dy)
				var claim: String = String(claims.get(c, ""))
				if claim.get_slice("#", 0) != BUILDING_FAM:
					continue
				var rank: int = int(claim.get_slice("#", 1))
				var kind: String = String((choices[rank % choices.size()] as Array)[0]).get_file()   # sans le préfixe de Nation (« sylve_wk/forge » → « forge »)
				for iid: String in INTERIORS:
					if pris.has(iid) or not (INTERIORS[iid]["kinds"] as Array).has(kind):
						continue
					var planned: Dictionary = AdvIsoWorld.settlement_plan(t).get("doors", {})
					var door: Variant = planned.get(c)
					if door == null or not _door_walkable(t, door):
						door = _door_near(t, c, home)
					if door == null:
						continue
					pris[iid] = true
					out.append({"interior": iid, "kind": kind, "cell": c, "door": door, "village": home})
					break
	return out


## Le seuil : une case praticable collée à la bâtisse, la plus proche du lieu du village
## (déterministe). Les sentiers du village sont admis — le seuil d'une boutique est devant, sur le
## chemin — de même que les ponts et quais ; sont écartés l'eau, les obstacles, les cases interdites.
## Passe 03 (03) : `banned` écarte un seuil refusé par la scène (case occupée en jeu).
static func _door_near(t: Dictionary, c: Vector2i, home: Vector2i, banned: Variant = null) -> Variant:
	var best: int = 1 << 20
	var out: Variant = null
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var e: Vector2i = c + d
		if banned != null and e == (banned as Vector2i):
			continue
		if not _door_walkable(t, e):
			continue
		var dist: int = (e - home).length_squared()
		if dist < best:
			best = dist
			out = e
	return out


## Case praticable au sens du seuil : dans la zone, ni eau, ni obstacle, ni case interdite.
## (Contrairement à AdvIsoVillagerLife.cell_free, les sentiers, ponts et quais conviennent ici :
## le héros marche dessus, c'est même là que se trouve l'entrée.)
static func _door_walkable(t: Dictionary, c: Vector2i) -> bool:
	var size: Vector2i = t["size"]
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return false
	if (t["voids"] as Dictionary).has(c) or (t["water"] as Dictionary).has(c) or (t["obstacles"] as Dictionary).has(c):
		return false
	if (t["pois"] as Array).has(c) or (t["gates"] as Array).has(c):
		return false
	if (t.get("bridge_clear", {}) as Dictionary).has(c):
		return false                 # un seuil sur un pont n'a pas de sens
	return true


## Image (chemin res://), titre, accent et points d'intérêt d'un intérieur proposé.
static func image_path(interior_id: String) -> String:
	var d: Dictionary = INTERIORS.get(String(interior_id), {})
	return String(d.get("image", ""))


static func title(interior_id: String) -> String:
	var d: Dictionary = INTERIORS.get(String(interior_id), {})
	return String(d.get("titre", ""))


## Passe 03 (03) : nom court pour le panneau au-dessus de la bâtisse et la carte.
static func short_name(interior_id: String) -> String:
	match String(interior_id):
		"forge":
			return "Forge"
		"herboristerie":
			return "Herboristerie"
		"boulangerie":
			return "Boulangerie"
		"boutique":
			return "Boutique"
	return "Maison"


## Passe 03 (03) : pictogramme du panneau (icône + nom au-dessus de la bâtisse).
static func icone(interior_id: String) -> String:
	match String(interior_id):
		"forge":
			return "⚒"
		"herboristerie":
			return "🌿"
		"boulangerie":
			return "🥖"
		"boutique":
			return "⚖"
	return "🏠"


## Passe 03 (03) : halo discret au sol sous le seuil d'une bâtisse visitable (disque doux).
static func make_halo(col: Color) -> MeshInstance3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var d: float = Vector2(float(x) + 0.5 - 32.0, float(y) + 0.5 - 32.0).length() / 30.0
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a * a * 0.55))
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


## Passe 03 (03) : registre des seuils réellement posés par la scène (une seule liste partagée) —
## la carte lit ces cases-là ; hors session, elle retombe sur la détection statique.
static var _live_doors: Dictionary = {}


static func register_doors(zone_id: String, doors: Array) -> void:
	_live_doors[zone_id] = doors


static func live_doors(zone_id: String) -> Array:
	return _live_doors.get(zone_id, []) as Array


## Seuils à afficher sur la carte pour une zone : ceux posés par la scène (cohérence jeu/carte),
## sinon la détection statique (terrain non encore visité).
static func map_doors(zone_id: String, t: Dictionary) -> Array:
	var live: Array = live_doors(zone_id)
	if not live.is_empty():
		return live
	return interior_doors(t)


static func accent(interior_id: String) -> Color:
	var d: Dictionary = INTERIORS.get(String(interior_id), {})
	return d.get("accent", Color(0.6, 0.6, 0.6)) as Color


static func hotspots(interior_id: String) -> Array:
	var d: Dictionary = INTERIORS.get(String(interior_id), {})
	return d.get("points", []) as Array
