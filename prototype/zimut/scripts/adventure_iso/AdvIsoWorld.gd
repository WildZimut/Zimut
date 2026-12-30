class_name AdvIsoWorld
extends RefCounted
## AdvIsoWorld.gd — Monde du mode « Iso (bêta) » : la zone d'Aventure en vue isométrique façon Wakfu.
##
## Même terrain que les autres vues (AdventureTerrain : cases, obstacles, sentiers, vides), même repère
## (Adv3DWorld.CELL), mais rendu « peint » :
##   - sol : les tuiles isométriques 2:1 des combats (assets/sprites/tiles/<biome>_ground_XX.png), posées
##     à plat sur une grille 2 × 2 fois plus fine que les cases ; la caméra orthographique (lacet 45°,
##     tangage 30°) les fait apparaître exactement comme dans le mode Tactique ;
##   - décor : les éléments illustrés de la nation du biome (assets/sprites/decor/<nation>/, mêmes noms de
##     rôle partout : arbre, rocher, maison…) en cartes verticales tournées vers la caméra (une MultiMesh par
##     image : peu d'appels de dessin) ; la Forêt mêle la Sylvestre aux sprites de la Sylve ; autour des
##     lieux, les obstacles deviennent un hameau (maisons, tours, échoppes…) ;
##   - pourtour : une forêt dense encadre la zone et comble les vides (plus d'île qui flotte).
## Les personnages (héros, PNJ, monstres) sont les vrais modèles 3D : voir AdvIsoActor.

const CAM_YAW := PI * 0.25           # caméra placée côté +x +z, regard vers -x -z
const SUB := 2                       # tuiles de sol par côté de case
const RING := 8                      # épaisseur (en cases) de la forêt autour de la zone
const TILE_INSET := 0.14             # rognage du losange : on ne garde que l'intérieur des tuiles
const DECOR_ROOT := "res://assets/sprites/decor/"
const TILE_DIR := "res://assets/sprites/tiles/"

## Biome d'Aventure -> préfixe des tuiles de sol, et tuiles de sentier.
const TILESET := {
	"Forêt": ["forest", "desert"], "Brasier": ["brasier", "mountain"], "Brumes": ["brumes", "forest"],
	"Montagne": ["mountain", "desert"], "Vents": ["vents", "marees"], "Ombres": ["ombres", "mountain"],
	"Désert": ["desert", "marees"], "Marées": ["marees", "desert"], "Cristaux": ["cristaux", "mountain"],
	"Rouages": ["rouages", "mountain"], "Arènes": ["arenes", "desert"], "Aimants": ["aimants", "mountain"], "Donjon": ["mountain", "ombres"],
}
## Tuiles de sol « façon Wakfu » (tools/sol_tuiles.py) : 6 herbes puis 3 sentiers ; sol net, sans fondu,
## sentiers posés tuile par tuile. Les biomes absents gardent les tuiles des combats.
const TILESET_WK := {
	"Forêt": ["sylvestre_wk_herbe_1", "sylvestre_wk_herbe_2", "sylvestre_wk_herbe_fleurs", "sylvestre_wk_herbe_3",
		"rouages_wk_herbe_fleurs", "sylvestre_wk_herbe_2", "sylvestre_wk_paves_1", "sylvestre_wk_paves_2", "sylvestre_wk_paves_herbe"],
	# Mélanges entre Nations : un sol voisin donne de la variété quand il se marie bien (voir AVENTURE_ISO.md).
	"Brasier": ["brasier_wk_herbe_1", "brasier_wk_herbe_2", "brasier_wk_herbe_fleurs", "brasier_wk_herbe_3",
		"brasier_wk_herbe_haute_1", "brasier_wk_herbe_1", "brasier_wk_paves_1", "brasier_wk_paves_2", "brasier_wk_paves_herbe"],
	"Brumes": ["brumes_wk_herbe_1", "brumes_wk_herbe_2", "brumes_wk_herbe_fleurs", "brumes_wk_herbe_3",
		"brumes_wk_mousse", "brumes_wk_herbe_1", "brumes_wk_paves_1", "brumes_wk_paves_2", "brumes_wk_dalles"],
	"Montagne": ["cimes_wk_herbe_1", "cimes_wk_herbe_2", "cimes_wk_herbe_fleurs", "cimes_wk_herbe_3",
		"cimes_wk_herbe_1", "cimes_wk_mousse", "cimes_wk_paves_1", "cimes_wk_paves_2", "cimes_wk_paves_herbe"],
	"Vents": ["vents_wk_herbe_1", "vents_wk_herbe_2", "vents_wk_herbe_fleurs", "vents_wk_herbe_3",
		"vents_wk_herbe_1", "vents_wk_mousse", "vents_wk_paves_1", "vents_wk_paves_2", "vents_wk_paves_herbe"],
	"Ombres": ["ombres_wk_herbe_1", "ombres_wk_herbe_2", "ombres_wk_herbe_fleurs", "ombres_wk_herbe_3",
		"ombres_wk_herbe_1", "ombres_wk_herbe_2", "ombres_wk_paves_1", "ombres_wk_paves_2", "ombres_wk_dalles"],
	"Désert": ["sables_wk_herbe_1", "sables_wk_herbe_2", "sables_wk_herbe_fleurs", "sables_wk_herbe_3",
		"sables_wk_herbe_1", "marees_wk_terre_cailloux", "sables_wk_paves_1", "sables_wk_paves_2", "sables_wk_paves_herbe"],
	"Marées": ["marees_wk_herbe_1", "marees_wk_herbe_2", "marees_wk_herbe_fleurs", "sables_wk_herbe_3",
		"marees_wk_sable", "marees_wk_herbe_3", "marees_wk_paves_1", "marees_wk_paves_2", "marees_wk_paves_herbe"],
	"Cristaux": ["cristaux_wk_herbe_1", "cristaux_wk_herbe_2", "cristaux_wk_herbe_fleurs", "cristaux_wk_herbe_3",
		"cristaux_wk_mousse", "cristaux_wk_herbe_1", "cristaux_wk_paves_1", "cristaux_wk_paves_2", "cristaux_wk_dalles"],
	"Rouages": ["rouages_wk_herbe_1", "rouages_wk_herbe_2", "rouages_wk_herbe_fleurs", "rouages_wk_herbe_3",
		"sylvestre_wk_herbe_1", "rouages_wk_herbe_2", "rouages_wk_paves_1", "rouages_wk_paves_2", "rouages_wk_paves_herbe"],
	# V567 : sols dérivés (tools/nations_derivees.py) — sable rouge de lice ; ardoise ferreuse des mines.
	"Arènes": ["arenes_wk_herbe_1", "arenes_wk_herbe_2", "arenes_wk_herbe_fleurs", "arenes_wk_herbe_3",
		"arenes_wk_terre_cailloux", "arenes_wk_herbe_1", "arenes_wk_paves_1", "arenes_wk_paves_2", "arenes_wk_paves_herbe"],
	"Aimants": ["aimants_wk_terre_cailloux", "aimants_wk_terre", "aimants_wk_mousse", "aimants_wk_terre_cailloux",
		"aimants_wk_terre", "aimants_wk_mousse", "aimants_wk_paves_1", "aimants_wk_dalles", "aimants_wk_paves_2"],
}
## Tuiles « façon Wakfu » d'un biome : TILESET_WK, sinon les tuiles <dossier>_wk_* découpées par
## tools/sol_tuiles.py si elles existent (6 sols + 3 chemins) ; [] = tuiles des combats.
static func tileset_wk(biome: String) -> Array:
	if TILESET_WK.has(biome):
		return TILESET_WK[biome] if ResourceLoader.exists(TILE_DIR + String((TILESET_WK[biome] as Array)[0]) + ".png") else []
	var base: String = String(NATION_DIR.get(biome, ""))
	if base == "" or not ResourceLoader.exists(TILE_DIR + base + "_wk_herbe_1.png"):
		return []
	var p: String = base + "_wk_"
	return [p + "herbe_1", p + "herbe_2", p + "herbe_fleurs", p + "herbe_3", p + "herbe_1", p + "herbe_2", p + "paves_1", p + "paves_2", p + "paves_herbe"]


## Dossier de décor d'un biome : <dossier>_wk (planches façon Wakfu) dès qu'il existe, sinon le dossier de la Nation.
static func nation_dir(biome: String) -> String:
	var base: String = String(NATION_DIR.get(biome, ""))
	if base == "" or base.ends_with("_wk"):
		return base
	var wk: String = base + "_wk"
	return wk if ResourceLoader.exists(decor_path(wk + "/arbre")) else base


## Poids des 6 variantes de tuile (la 1re, la plus neutre, domine).
const TILE_WEIGHTS: Array[float] = [5.0, 4.0, 2.0, 2.0, 2.0, 1.0]

## Familles de décor de la Sylve -> [image, largeur en mètres]. Le pied de l'image est posé sur le point.
const DECOR := {
	"tree": [["sylve/oak1", 3.3], ["sylve/oak2", 3.1], ["sylve/oak3", 3.0]],
	"pine": [["sylve/pine1", 2.2], ["sylve/pine2", 2.3], ["sylve/pine3", 2.4]],
	"rock": [["sylve/rock1", 2.4], ["sylve/rock2", 2.0], ["sylve/rock3", 1.9], ["sylve/rock4", 2.0], ["sylve/rock5", 1.8]],
	"bush": [["sylve/bush1", 2.1], ["sylve/bush_flowers", 1.6]],
	"stump": [["sylve/stump", 1.9]],
	"ruin": [["sylve/wall1", 2.0], ["sylve/wall2", 2.6], ["sylve/pillar2", 1.4], ["sylve/pillar1", 0.9], ["sylve/arch", 2.9], ["sylve/stairs", 2.3]],
	"log": [["sylve/log", 2.8]],
	"crystal": [["sylve/crystal", 1.6]],
	"flowers": [["sylve/flower_red", 0.9], ["sylve/flower_white", 0.85], ["sylve/flower_blue", 0.9], ["sylve/flower_purple", 1.0], ["sylve/flower_yellow", 1.1], ["sylve/flower_orange", 0.75]],
	"grass": [["sylve/grass1", 1.1], ["sylve/grass2", 1.0], ["sylve/grass3", 0.9], ["sylve/grass4", 1.1], ["sylve/grass5", 1.1], ["sylve/grass6", 0.8]],
	"mushrooms": [["sylve/mushroom1", 1.0], ["sylve/mushroom2", 1.0], ["sylve/mushroom_big", 1.5]],
}
## Biome d'Aventure -> dossier des éléments de sa nation (assets/sprites/decor/<dossier>/).
const NATION_DIR := {
	"Forêt": "sylve_wk", "Brasier": "brasier", "Brumes": "brumes", "Montagne": "cimes", "Vents": "vents",
	"Ombres": "ombres", "Désert": "sables", "Marées": "marees", "Cristaux": "cristaux", "Rouages": "rouages",
	"Arènes": "arenes", "Aimants": "aimants",
}
## PNJ dessinés (planches Mistral découpées par tools/pnj_wk.py) : assets/sprites/npc/<nation>/pnj_NN.webp.
const NPC_ROOT := "res://assets/sprites/npc/"
## Rang du mouton dans chaque planche de PNJ (même place partout) : figurant, jamais donneur de quête.
const NPC_SHEEP := 5
static var _npc_sprite_cache: Dictionary = {}


## Chemins des PNJ dessinés de la Nation d'un biome (vide si la Nation n'en a pas).
static func npc_sprites(biome: String) -> Array:
	if _npc_sprite_cache.has(biome):
		return _npc_sprite_cache[biome]
	var nat: String = String(NATION_DIR.get(biome, "sylve_wk")).trim_suffix("_wk")
	if nat == "sylve":
		nat = "sylvestre"
	var out: Array = []
	for i: int in range(80):
		var path: String = NPC_ROOT + "%s/pnj_%02d.webp" % [nat, i]
		if not ResourceLoader.exists(path):
			break
		out.append(path)
	_npc_sprite_cache[biome] = out
	return out


## Rôle d'un élément de nation -> largeur en mètres (une case = 3 m).
const ROLE_WIDTH := {
	"arbre": 3.2, "arbre_2": 3.0, "rocher": 2.3, "rocher_2": 2.1, "buisson": 1.9, "herbe": 1.0, "fleur": 0.8,
	"champignons": 1.25, "cristaux": 1.7, "eclat": 0.9, "tronc": 2.5, "souche": 3.0, "maison": 4.1, "tour": 2.9,
	"tour_2": 3.1, "dome": 3.7, "forge": 3.6, "mausolee": 3.4, "echoppe": 3.3, "puits": 2.3, "fontaine": 3.0,
	"statue": 1.6, "statue_2": 1.6, "lanterne": 0.85, "banniere": 1.0, "borne": 1.0, "pont": 3.0, "escalier": 2.3,
	"grotte": 3.6, "portail": 2.8, "arche": 2.6, "chariot": 2.2,
	# planches « végétation »
	"arbre_3": 3.2, "arbre_4": 3.1, "arbre_5": 2.9, "arbre_6": 3.0, "sapin": 2.3, "sapin_2": 2.3, "saule": 3.2,
	"arbre_ancien": 3.6, "buisson_2": 2.0, "buisson_3": 2.0, "buisson_4": 1.9, "haie": 2.6, "ble": 2.8, "soja": 2.8,
	"mais": 2.8, "potager": 2.7, "meule": 1.9, "cloture": 2.4, "epouvantail": 1.5, "herbe_2": 1.0, "herbe_3": 1.0,
	"fougeres": 1.3, "fleurs_champs": 1.1, "rocher_mousse": 2.2, "souche_champignons": 1.9, "sapin_3": 2.3, "cairn": 1.6, "maison_2": 4.0, "caisses": 1.6,
	# grands bâtiments et sites (parvis compris) : 2 × 2 cases ; petits sites et bâtiments d'une case
	"grande_maison": 7.9, "auberge": 7.9, "marche_couvert": 7.9, "eglise": 7.9, "sanctuaire": 7.9, "temple": 7.9,
	"bibliotheque": 7.9, "mairie": 7.9, "moulin": 7.9, "grange": 7.9, "caserne": 7.9, "entrepot": 7.9, "manoir": 7.9,
	"ecole_magie": 7.9, "chapelle": 4.0, "atelier_alchimiste": 4.0,
	"cimetiere": 7.9, "carriere": 7.9, "cercle_pierres": 7.9, "ruines": 7.9, "campement": 7.9, "grotte_colline": 7.9,
	"gouffre": 7.9, "arbre_maison": 7.9, "cascade": 7.9, "eboulis": 7.9, "ponton": 4.0,
	"tombe": 3.6, "crypte": 3.8, "mine": 3.8, "source_sacree": 3.8, "autel": 3.6,
	# lot 2 « bâtiments et vie de village » (sans parvis)
	"hab_etage": 4.0, "hab_chaumiere": 4.0, "hab_tour": 2.4, "hab_pilotis": 4.0, "hab_pignon": 4.0, "hab_ronde": 3.8,
	"hab_appentis": 4.2, "hab_cabane": 3.8, "hab_rocher": 4.0, "hab_arbre": 3.2, "hab_abandonnee": 4.0,
	"hab_cour": 7.0, "hab_mitoyennes": 7.0, "hab_terrasse": 6.6, "hab_jardin": 7.2, "hab_bourgeoise": 6.6,
	"art_forge": 3.8, "art_boulangerie": 4.0, "art_boutique": 3.8, "art_etal": 3.4, "art_etal_local": 3.4,
	"art_roulotte": 3.6, "art_tente": 3.6, "art_tisserand": 3.2, "art_alchimiste": 1.9, "art_annonces": 3.6,
	"art_taverne": 7.0, "art_moulin_eau": 6.6, "art_menuiserie": 6.8, "art_banque": 6.6, "art_ecurie": 6.8, "art_halle": 6.8,
	"pl_fontaine": 5.6, "pl_kiosque": 6.0, "pl_jardin": 6.6, "pl_fontaine_murale": 1.7, "pl_statue": 1.9, "pl_puits": 2.5,
	"pl_tour_guet": 2.6, "pl_colonne": 1.6, "pl_sanctuaire": 3.0, "pl_quetes": 2.6, "pl_lampadaire": 1.5, "pl_estrade": 2.8,
	"acc_caisses": 1.5, "acc_tonneaux": 1.6, "acc_sacs": 1.4, "acc_charrette": 2.0, "acc_banc": 1.8, "acc_table": 2.0,
	"acc_tonneau_enseigne": 1.2, "acc_enseigne": 1.4, "acc_fanions": 2.4, "acc_lanterne": 0.9, "acc_jardiniere": 1.5,
	"acc_bois": 1.8, "acc_abreuvoir": 1.8, "acc_cloture": 1.8, "acc_brouette": 1.8, "acc_panier": 1.3, "acc_outils": 1.5,
	"acc_ardoise": 1.3, "acc_embleme": 1.6, "acc_potelets": 1.8, "acc_feu": 1.4, "acc_linge": 2.4, "acc_planches": 1.8,
	"acc_caisse_ouverte": 1.5, "acc_chariot": 2.0,
	"rel_bloc_1": 4.33, "rel_bloc_2": 4.33, "rel_bloc_3": 4.33, "rel_bloc_4": 4.33,
	"rel_eboulis": 2.6, "rel_aiguille": 2.0, "rel_arche": 3.2, "rel_chute": 4.4,
	"eau_pont_pierre": 7.4, "eau_pont_bois": 7.4, "eau_passerelle": 7.4, "eau_barque": 3.2, "eau_bateau": 4.4,
	"eau_roseaux": 1.7, "eau_rochers": 2.0,
	"eau_ponton": 4.4, "eau_quai": 5.2, "eau_navire": 8.4, "eau_lavoir": 3.6, "eau_cabane": 3.8, "eau_sechoir": 3.0,
	"eau_phare": 2.8, "pl_porte_ville": 9.4, "pl_rempart": 6.4,
	# planches « fortifications » (châteaux, murailles, ponts levis, marchés), 4 x 4 par Nation
	"fort_01": 9.4, "fort_02": 2.9, "fort_03": 2.9, "fort_04": 6.4, "fort_05": 9.4, "fort_06": 6.4, "fort_07": 2.4,
	"fort_08": 6.4, "fort_09": 2.4, "fort_10": 6.4, "fort_11": 6.4, "fort_12": 6.4, "fort_13": 2.5, "fort_14": 6.4,
	"fort_15": 6.4, "fort_16": 1.0, "fort_17": 6.4, "fort_18": 2.9, "fort_19": 9.4, "fort_20": 6.4, "fort_21": 6.4,
	"fort_22": 2.9, "fort_23": 7.4, "fort_24": 6.4, "fort_25": 2.9,
	"mur_01": 6.4, "mur_02": 6.4, "mur_03": 6.4, "mur_04": 6.4, "mur_05": 6.4, "mur_06": 2.3, "mur_07": 2.2,
	"mur_08": 6.4, "mur_09": 9.4, "mur_10": 1.6, "mur_11": 2.0, "mur_12": 9.4, "mur_13": 6.4, "mur_14": 6.4,
	"mur_15": 6.4, "mur_16": 6.4,
	"levi_01": 7.4, "levi_02": 7.4, "levi_03": 7.4, "levi_04": 1.6, "levi_05": 1.8, "levi_06": 1.8, "levi_07": 9.4,
	"levi_08": 7.4, "levi_09": 7.4, "levi_10": 3.2, "levi_11": 2.2, "levi_12": 2.2, "levi_13": 9.4, "levi_14": 7.4,
	"levi_15": 2.0, "levi_16": 7.4,
	"mar_01": 5.6, "mar_02": 5.6, "mar_03": 5.6, "mar_04": 5.6, "mar_05": 5.6, "mar_06": 5.6, "mar_07": 5.6,
	"mar_08": 5.6, "mar_09": 5.6, "mar_10": 5.6, "mar_11": 1.6, "mar_12": 5.6, "mar_13": 1.6, "mar_14": 1.6,
	"mar_15": 1.8, "mar_16": 5.6,
	"fete_wk/fete_chapiteau": 8.6, "fete_wk/fete_tente": 6.0, "fete_wk/fete_manege": 6.4, "fete_wk/fete_grande_roue": 6.6,
	"fete_wk/fete_roulotte": 3.4, "fete_wk/fete_podium": 2.4, "fete_wk/fete_stand_jeux": 3.0, "fete_wk/fete_ballons": 1.8,
	"fete_wk/fete_miroirs": 2.0, "fete_wk/fete_friandises": 2.8, "fete_wk/fete_guirlande": 2.4,
	"fete_wk/fete_marionnettes": 2.8, "fete_wk/fete_billetterie": 2.4, "fete_wk/fete_tonneaux": 2.0,
	"fete_wk/fete_cage": 2.6, "fete_wk/fete_affiches": 2.8,
}
## Familles de décor -> rôles de la nation (un rôle répété pèse davantage ; ceux qui manquent sont ignorés).
const NATION_FAMILY := {
	"tree": ["arbre", "arbre", "arbre_2", "arbre_3", "arbre_4", "arbre_5", "arbre_6", "saule", "arbre_ancien"],
	# Passe 03 (04 A/B) : rel_eboulis / rel_aiguille retired — leur socle carré est peint dans
	# l'image (audit tools/planche_decor.gd) ; la règle « né du sol » interdit les plaques.
	"pine": ["sapin", "sapin_2", "sapin_3", "arbre", "arbre_2"], "rock": ["rocher", "rocher", "rocher_2", "rocher_mousse"],
	"bush": ["buisson", "buisson_2", "buisson_3", "buisson_4"], "stump": ["tronc", "rocher", "souche_champignons"],
	"ruin": ["arche", "borne", "escalier", "statue", "rocher_2", "cairn", "rel_arche"],
	"chute": ["rel_chute"],
	"bloc": ["rel_bloc_1", "rel_bloc_2", "rel_bloc_3", "rel_bloc_4"],
	"log": ["tronc"], "crystal": ["cristaux", "eclat"], "flowers": ["fleur", "fleurs_champs"],
	"grass": ["herbe", "herbe_2", "herbe_3", "herbe", "fougeres"], "mushrooms": ["champignons", "champignons", "souche_champignons", "fleur", "fougeres"],
	"farm": ["ble", "potager", "soja", "meule", "mais", "cloture", "epouvantail", "haie"],
	"grand": ["art_taverne", "eglise", "hab_bourgeoise", "auberge", "pl_fontaine", "grande_maison", "art_moulin_eau",
		"moulin", "hab_cour", "bibliotheque", "art_halle", "marche_couvert", "hab_terrasse", "mairie", "pl_kiosque",
		"grange", "hab_mitoyennes", "sanctuaire", "art_banque", "temple", "hab_jardin", "manoir", "art_ecurie",
		"caserne", "art_menuiserie", "entrepot", "pl_jardin", "ecole_magie"],
	"site": ["cimetiere", "carriere", "cercle_pierres", "ruines", "campement", "grotte_colline", "gouffre", "arbre_maison",
		"cascade", "eboulis"],
	"site1": ["tombe", "crypte", "mine", "source_sacree", "autel"],
	"building": ["hab_etage", "art_boulangerie", "maison", "hab_pignon", "art_etal", "tour", "hab_chaumiere", "art_forge",
		"dome", "hab_tour", "art_boutique", "forge", "hab_appentis", "art_roulotte", "maison_2", "hab_ronde", "art_tente",
		"echoppe", "hab_pilotis", "art_etal_local", "tour_2", "hab_cabane", "art_tisserand", "mausolee", "hab_rocher",
		"puits", "hab_arbre", "art_annonces", "fontaine", "hab_abandonnee", "pl_sanctuaire", "chapelle",
		"pl_tour_guet", "atelier_alchimiste", "souche", "grotte"],
	"prop": ["pl_puits", "lanterne", "pl_statue", "banniere", "pl_quetes", "chariot", "pl_fontaine_murale", "statue",
		"pl_lampadaire", "statue_2", "pl_colonne", "borne", "pl_estrade", "caisses", "acc_charrette", "acc_fanions"],
	"bridge": ["eau_pont_pierre", "eau_pont_bois", "eau_passerelle"],
	"ponton": ["eau_ponton"],
	"quai": ["eau_quai"],
	"navire": ["eau_navire", "eau_bateau"],
	"rive": ["eau_lavoir", "eau_cabane", "eau_sechoir", "eau_phare", "art_moulin_eau", "hab_pilotis"],
	"porte": ["pl_porte_ville"],
	"rempart": ["pl_rempart"],
	# planches « fortifications »
	"chateau": ["fort_01", "fort_05", "fort_19", "fort_04", "fort_10", "fort_11", "fort_12", "fort_14", "fort_15", "fort_06", "fort_08", "fort_17", "fort_20", "fort_21", "fort_23"],
	"fort_tour": ["fort_02", "fort_03", "fort_07", "fort_09", "fort_13", "fort_16", "fort_18", "fort_22", "fort_24", "fort_25"],
	"muraille": ["mur_01", "mur_02", "mur_03", "mur_04", "mur_05", "mur_08", "mur_12", "mur_13", "mur_14", "mur_16"],
	"mur_small": ["mur_06", "mur_07", "mur_09", "mur_10", "mur_11", "mur_15"],
	"levi": ["levi_01", "levi_07", "levi_08", "levi_13", "levi_14", "levi_16", "levi_02", "levi_03"],
	"levi_small": ["levi_04", "levi_05", "levi_06", "levi_09", "levi_10", "levi_11", "levi_12", "levi_15"],
	"marche": ["mar_01", "mar_02", "mar_03", "mar_04", "mar_05", "mar_06", "mar_07", "mar_08", "mar_09", "mar_10", "mar_12", "mar_16"],
	"marche_small": ["mar_11", "mar_13", "mar_14", "mar_15"],
	# obstacles bas près des lieux (les combats s'y jouent : on voit les combattants derrière)
	"lowobs": ["acc_caisses", "acc_tonneaux", "acc_charrette", "acc_cloture", "acc_abreuvoir", "acc_bois", "acc_chariot",
		"acc_planches", "acc_sacs", "acc_brouette"],
	# place du village : petits objets autour du lieu
	"plaza": ["pl_lampadaire", "acc_banc", "acc_jardiniere", "pl_fontaine_murale", "acc_fanions", "acc_tonneau_enseigne",
		"acc_table", "pl_quetes"],
	# fête foraine (planche commune)
	"fete_main": ["fete_wk/fete_chapiteau", "fete_wk/fete_tente", "fete_wk/fete_manege", "fete_wk/fete_grande_roue"],
	"fete": ["fete_wk/fete_roulotte", "fete_wk/fete_podium", "fete_wk/fete_stand_jeux", "fete_wk/fete_ballons",
		"fete_wk/fete_miroirs", "fete_wk/fete_friandises", "fete_wk/fete_guirlande", "fete_wk/fete_marionnettes",
		"fete_wk/fete_billetterie", "fete_wk/fete_tonneaux", "fete_wk/fete_cage", "fete_wk/fete_affiches"],
	"boat": ["eau_barque", "eau_bateau"],
	"bank": ["eau_roseaux", "eau_roseaux", "eau_rochers"],
	# petits objets au pied des bâtisses (non bloquants, sur la même case que la bâtisse)
	"acc": ["acc_caisses", "acc_tonneaux", "acc_sacs", "acc_banc", "acc_table", "acc_tonneau_enseigne", "acc_enseigne",
		"acc_lanterne", "acc_jardiniere", "acc_bois", "acc_abreuvoir", "acc_brouette", "acc_panier", "acc_outils",
		"acc_ardoise", "acc_embleme", "acc_feu", "acc_linge", "acc_planches", "acc_caisse_ouverte", "acc_chariot"],
	# Passe 03 (04 D) : l'établi d'alchimie est un accessoire adossé à l'atelier, jamais une bâtisse isolée.
	"acc_alchimiste": ["art_alchimiste"],
}
## Autour d'un lieu (case d'intérêt), les obstacles à cette distance (en cases) deviennent des bâtisses.
const HAMLET_RADIUS := 3
## Villages (t["villages"]) : rayon, bâtisses, grands bâtiments.
const Settlement := preload("res://scripts/adventure_iso/AdvIsoSettlement.gd")
const VILLAGE_RADIUS := 6
const VILLAGE_MAX := 16
const VILLAGE_GRANDS := 4
const VILLAGE_GRAND_RADIUS := 7
const HAMLET_MAX := 6
## Puis, autour du hameau, ce nombre d'obstacles devient champs, meules et clôtures (si la Nation en a).
const FARM_MAX := 4
## P7.1 : sentiers de village (raccords des bâtisses) et lanternes qui jalonnent ces sentiers.
const STUBS_PER_POI := 6         # bâtisses raccordées au réseau de sentiers par village au plus
const STUB_MAX := 5              # cases de raccord par bâtisse au plus
const LANTERN_EVERY := 4         # une lanterne tous les 4 cas de sentier du village
const LANTERN_MAX := 5           # lanternes par village au plus
## Grands bâtiments (2 × 2 cases, parvis compris) : cherchés à cette distance d'un lieu ; sites dans les massifs.
const GRAND_RADIUS := 5
## Grands bâtiments par lieu (s'il reste des blocs 2 × 2 libres).
const GRAND_PER_POI := 3
const SITE_MAX := 5
const SITE1_MAX := 5
const SITE_GAP := 10
const SITE_POI_GAP := 3
## Familles dessinées comme une bâtisse vue en iso (bas de l'image = coin avant de l'emprise).
const FOOT_FAMS := ["building", "rive", "farm", "chute", "chateau", "muraille", "levi"]
const FOOT_K := 0.85
## V564 : au-delà de cette hauteur (fraction de l'image) d'un point de contact, l'ombre suit la silhouette.
const CONTACT_LIFT := 0.08
## Objets couchés en biais (le bas de l'image n'est qu'une de leurs extrémités) : leur ombre suit leur silhouette.
const LYING_DECOR := {"tronc": true, "log": true}
## Objets qui bloquent même posés sur une case praticable : famille -> rayon bloquant (m, × échelle).
const SOLID_DECOR := {
	"rock": 0.75, "stump": 0.6, "log": 0.9, "ruin": 0.7, "crystal": 0.5, "bush": 0.55, "tree": 0.9, "pine": 0.8,
	"acc": 0.45, "plaza": 0.4, "bank": 0.45, "fete": 0.6,
}
## Proportions (héros ≈ 1,6 m) : bâtiments agrandis pour que les portes dépassent le héros, petits objets réduits.
const FAMILY_SCALE := {
	"building": 1.3, "grand": 1.2, "site": 1.1, "site1": 1.2, "rive": 1.3, "fete_main": 0.95,
	"acc": 0.72, "lowobs": 0.72, "plaza": 0.78, "prop": 0.85, "boat": 0.85, "fete": 0.95,
	"chateau": 1.15, "muraille": 1.1, "levi": 1.1, "marche": 0.8, "marche_small": 0.8,
}
## Ouvrages de rive (lavoir, cabane de pêcheur…) par zone, à la place d'arbres au bord de l'eau.
const RIVE_MAX := 4
## Obstacles isolés à moins de tant de cases d'un lieu : petits objets bas (caisses, tonneaux…) plutôt qu'arbres.
const LOWOBS_RADIUS := 9.0
## Porte de ville : recul derrière la case de passage (en cases), et objets de place par lieu.
const GATE_BACK := 1.2
const PLAZA_MAX := 4
## Pont : recul du pied de la carte vers la caméra (m), pour que le tablier tombe sur ses deux cases.
const BRIDGE_FOOT := 0.0
## Familles d'eau et de village : ignorées si la Nation n'a pas l'élément (pas de repli Sylve).
const WATER_FAMS := ["bloc", "chute", "bridge", "boat", "bank", "ponton", "quai", "navire", "rive", "porte", "rempart", "lowobs", "plaza", "fete", "fete_main",
	"chateau", "fort_tour", "muraille", "mur_small", "levi", "levi_small", "marche", "marche_small"]
## Portail entre Nations : variante de la planche par Nation (1 grand anneau, 2 mur, 3 petit anneau, 4 porte)
## et largeur de l'image (m) ; l'ouverture dépasse la taille du héros.
const PORTAL_PICK := {"ombres_wk": 4, "sables_wk": 2, "cimes_wk": 1}
const PORTAL_W := 3.6
## Hauteur maximale (m) d'une bâtisse d'une case (le héros fait ~1,6 m) ; sprites écartés (style différent :
## pâte rouge sans matière, échelle fausse).
const BUILDING_MAX_H := 7.0
const DECOR_BANNED := [
	"brasier_wk/mausolee", "brasier_wk/manoir",
	# Ces deux images incluent une bande de gazon pleine sous le tablier.
	"sylve_wk/eau_passerelle", "sylve_wk/eau_pont_pierre",
]
## Centres des appuis, coordonnées normalisées depuis le haut gauche de l’image.
## Les piles et les torches décalent le barycentre de la silhouette par rapport au tablier.
const DECK_ANCHORS := {
	"sylve_wk/eau_pont_bois": [Vector2(0.13, 0.16), Vector2(0.87, 0.77)],
	"brasier_wk/eau_pont_bois": [Vector2(0.14, 0.25), Vector2(0.86, 0.77)],
	"brasier_wk/eau_passerelle": [Vector2(0.14, 0.26), Vector2(0.86, 0.78)],
	"brasier_wk/eau_pont_pierre": [Vector2(0.17, 0.21), Vector2(0.84, 0.67)],
}
## Longueur du tablier d'un pont, en cases (2 cases d'eau + un bout sur chaque berge).
const BRIDGE_LEN := 3.0
## Demi-largeur (m) du passage praticable sur un pont : on ne marche pas à côté du tablier.
const BRIDGE_LANE_HALF := 0.8
## Bombé du tablier au milieu du pont (m) : le personnage y monte.
const BRIDGE_DECK_H := 0.35
## Largeur d'un élément posé sur 2 × 2 cases : diagonale du bloc vue de face (2 · 3 m · √2), un peu rentrée.
const BLOCK2_W := 7.9
## Demi-largeur (en cases) de la trouée sans arbres autour d'une porte vers une autre Nation.
const GATE_GAP := 2
## Clés d'obstacles d'AdventureTerrain (deux jeux selon le réglage « iso » de la Sylve) -> famille de décor.
const OBSTACLE_FAMILY := {
	"tree": "tree", "big_tree": "tree", "pine": "pine", "rock": "rock", "rock_snow": "rock", "hedge": "bush",
	"bush": "bush", "stump": "stump", "ruin": "ruin", "log": "log", "crystal": "crystal",
}
const GROUND_FAMILY := {"flowers": "flowers", "grass": "grass", "mushrooms": "mushrooms", "reeds": "grass"}

## Une seule lumière pour les tuiles, l'île peinte, les calques, l'eau et les plantes.
## Coordonnées en mètres pour conserver la même échelle pendant les zooms.
const LANDSCAPE_LIGHT := """
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float daylight = 0.0;
uniform float canopy = 0.0;
float sylve_night(float ph) {
	return smoothstep(0.70, 0.84, ph) * (1.0 - smoothstep(0.88, 0.99, ph));
}
// Un sol qui sèche progressivement pendant les quelques secondes après la pluie.
float dampness(float t) {
	return smoothstep(0.06, 0.88, sin(t * 0.172 - 1.48));
}
float shower(float t) {
	return smoothstep(0.61, 0.95, sin(t * 0.172 - 1.0));
}
uniform float furnace = 0.0;
global uniform vec4 iso_arena;
global uniform float iso_arena_on;
global uniform float iso_da;
global uniform float iso_day_phase;
global uniform sampler2D iso_arena_mask;
// Contraste du combat (façon Wakfu) : 0 dans le plateau (forme libre, masque par case), 1 au-dehors.
float arena_out(vec2 p) {
	vec2 uv = (p - iso_arena.xy) / max(iso_arena.zw - iso_arena.xy, vec2(0.001));
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return 1.0; }
	return 1.0 - smoothstep(0.2, 0.75, texture(iso_arena_mask, uv).r);
}
// En projection orthographique le lointain est en haut de l'écran.
// Même voile sur les tuiles, l'eau et les arbres, sans toucher au HUD.
vec3 arena_dim(vec3 col, vec2 p, float screen_y) {
	if (canopy > 0.5 && screen_y < 0.34) {
		float haze = 1.0 - smoothstep(0.0, 0.34, screen_y);
		float night = sylve_night(iso_day_phase);
		vec3 mist = mix(vec3(0.61, 0.76, 0.77), vec3(0.19, 0.28, 0.46), night);
		// Des bancs ancrés au paysage. Deux collines à la même hauteur ne
		// se fondent plus dans une bande uniforme lors des panoramiques.
		float dawn = 1.0 - smoothstep(0.0, 0.16, min(iso_day_phase, 1.0 - iso_day_phase));
		float bank_light = 0.5 + 0.5 * sin(dot(p, vec2(0.22, -0.13)) - TIME * 0.12);
		mist = mix(mist, vec3(0.93, 0.76, 0.58), dawn * 0.42);
		col = mix(col, mist, haze * (0.09 + 0.08 * shower(TIME) + (0.07 + 0.05 * dawn) * bank_light) * (1.0 - iso_arena_on));
	}
	if (iso_arena_on <= 0.001) { return col; }
	float ao = arena_out(p) * iso_arena_on;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 dim = mix(vec3(l), col, 0.38) * vec3(0.46, 0.48, 0.56);
	vec3 dim_da = mix(vec3(l), col, 0.80) * vec3(0.74, 0.76, 0.80);
	// 2 désigne une palette froide et non une intensité double.
	float art = min(iso_da, 1.0);
	dim = mix(dim, dim_da, art);
	vec3 floor_color = mix(col, vec3(l), 0.12 * iso_arena_on);
	return mix(floor_color * (1.0 + 0.05 * iso_arena_on * (1.0 - art)), dim, ao);
}
vec3 sun_patches(vec3 col, vec2 p, float t, float crown) {
	if (daylight < 0.5) { return col; }
	// Deux tailles de taches, même bruit partagé. Les trouées dérivent plus lentement que les feuilles.
	float sky = texture(noise, p * 0.017 + t * vec2(0.005, 0.002)).r;
	float leaf = texture(noise, p * 0.097 + vec2(0.37, 0.19) + t * vec2(0.007, -0.003)).r;
	float gap = smoothstep(0.43, 0.63, sky * 0.72 + leaf * 0.28);
	vec3 sun = iso_da > 1.5 ? vec3(1.05, 1.10, 1.14) : vec3(1.16, 1.095, 1.005);
	vec3 tint = mix(vec3(0.80, 0.86, 0.96), sun, gap);
	// Les plages vertes reçoivent un contre-jour jaune-vert, les ombres restent bleutées.
	if (canopy > 0.5) {
		float rain = shower(t);
		// À la tombée du jour et sous la pluie, la lumière devient diffuse.
		// Même valeur aux deux extrémités du cycle (aube).
		float night = sylve_night(iso_day_phase);
		float direct = (1.0 - night) * (1.0 - rain * 0.85);
		float green = smoothstep(0.0, 0.17, col.g - max(col.r, col.b));
		tint *= mix(vec3(1.0), mix(vec3(0.89, 1.01, 1.06), vec3(1.07, 1.12, 0.98), gap), green);
		tint = mix(vec3(0.91, 0.95, 1.0), tint, direct);
		tint *= mix(vec3(1.0), vec3(0.75, 0.86, 1.02), rain * (1.0 - iso_arena_on));
		// Sous les houppiers, le bruit des feuilles ouvre des trouées dans l'ombre.
		// On réutilise les deux lectures ci-dessus, sans texture ni passe de plus.
		float fleck = smoothstep(0.53, 0.70, leaf) * gap * direct;
		// Ombre plus ramassée à midi. Le coeur de l'empreinte reste ancré.
		float noon = smoothstep(0.10, 0.37, iso_day_phase) * (1.0 - smoothstep(0.47, 0.70, iso_day_phase));
		float shade = mix(crown, crown * crown, noon * 0.48) * (1.0 - 0.82 * fleck) * mix(0.45, 1.0, direct);
		tint *= mix(vec3(1.0), vec3(0.56, 0.81, 0.89), shade);
		tint += vec3(0.11, 0.065, 0.012) * crown * fleck;
	}
	// Sur l’île peinte, seuls les rouges et orangés lumineux de la lave et des foyers pulsent.
	if (furnace > 0.5) {
		float heat = smoothstep(0.24, 0.78, col.r - col.b) * smoothstep(0.45, 0.88, col.r);
		float pulse = 0.5 + 0.5 * sin(t * 1.55 + 12.0 * leaf + dot(p, vec2(0.45, 0.31)));
		tint = mix(vec3(0.88, 0.85, 0.98), vec3(1.12, 1.02, 0.94), gap);
		tint += heat * vec3(0.26, 0.48, 0.06) * (0.35 + pulse);
	}
	// La lumière se calme en combat pour laisser la priorité aux cases et aux personnages.
	// Cycle du jour (480 s) : nuit bleutée, aube dorée, journée naturelle, crépuscule orangé,
	// nuit bleutée. La fin du cycle regagne l'aube : aucun saut de lumière au rebouclage.
	float ph = clamp(iso_day_phase, 0.0, 1.0);
	vec3 day_tint = vec3(1.0);
	vec3 aube = vec3(1.09, 1.02, 0.87);
	vec3 crep = vec3(1.11, 0.93, 0.76);
	vec3 nuit = vec3(0.80, 0.86, 1.12);
	if (ph < 0.22) { day_tint = mix(aube, vec3(1.0), ph / 0.22); }
	else if (ph < 0.50) { day_tint = vec3(1.0); }
	else if (ph < 0.72) { day_tint = mix(vec3(1.0), crep, (ph - 0.50) / 0.22); }
	else if (ph < 0.88) { day_tint = mix(crep, nuit, (ph - 0.72) / 0.16); }
	else { day_tint = mix(nuit, aube, (ph - 0.88) / 0.12); }
	tint = mix(tint, tint * day_tint, 1.0 - 0.85 * iso_arena_on);
	return col * mix(vec3(1.0), tint, 1.0 - 0.78 * iso_arena_on);
}

vec3 sun_patches(vec3 col, vec2 p, float t) {
	return sun_patches(col, p, t, 0.0);
}
"""


static func _bind_daylight(mat: ShaderMaterial, needs_noise: bool = false, biome: String = "") -> void:
	var enabled: bool = DA and not GfxQuality.low()
	if enabled or needs_noise:
		mat.set_shader_parameter("noise", noise_texture())
	if enabled:
		mat.set_shader_parameter("daylight", 1.0)
		mat.set_shader_parameter("canopy", 1.0 if biome == "Forêt" else 0.0)
		mat.set_shader_parameter("furnace", 1.0 if biome == "Brasier" else 0.0)


## Décor « peint » : texture découpée (alpha), sans lumière. Ce qui se trouve DEVANT le joueur (plus près de la
## caméra) et le recouvre à l'écran devient ajouré (trame), comme les arbres transparents de Wakfu.
const DECOR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float ember = 0.0;                     // chaud (+1) ou cristal violet (-1)
uniform vec3 focus[8];                          // positions (monde) des personnages à dégager
uniform int focus_count = 0;
uniform float sway = 0.0;
uniform float torrent = 0.0;
uniform float fade_radius = 1.2;                // rayon (m, plan de l'écran) de la zone ajourée
uniform float outline = 2.2;                    // épaisseur du contour encré (texels de l'image)
varying vec3 foot;
""" + LANDSCAPE_LIGHT + """
varying vec3 cpos;
void vertex() {
	foot = MODEL_MATRIX[3].xyz;                  // pied de la carte (instance)
	if (sway > 0.0 && iso_arena_on < 1.0) {
		// Une même rafale traverse le pré puis les arbres. Les cimes
		// réagissent plus tard, sans déplacer le pied de la carte.
		float along = dot(foot.xz, vec2(0.41, -0.22));
		float phase = TIME * 1.36 - along - (sway < 0.02 ? 0.53 : 0.0);
		float gust = smoothstep(0.25, 0.97, sin(phase * 0.49));
		float wind = 0.57 * sin(phase) + 0.24 * sin(phase * 2.4) + gust;
		wind *= 1.0 + 0.52 * shower(TIME);
		if (focus_count > 0 && sway > 0.04) {
			vec2 d = foot.xz - focus[0].xz;
			float bend = (1.0 - smoothstep(0.05, 0.90, length(d))) * clamp(6.0 * (d.x - d.y), -1.0, 1.0);
			wind += 4.5 * bend;
		}
		// Certaines instances sont dessinées en miroir.
		VERTEX.x += sign(MODEL_MATRIX[0].x) * sway * wind * (1.0 - UV.y) * (1.0 - UV.y) * (1.0 - iso_arena_on);
	}
	cpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	// Les contours utilisent la même empreinte projetée que le dessin, y compris dans les branches.
	vec2 coords = UV;
	if (furnace > 0.5 && ember > 0.0) {
		coords.x += sin(TIME * 4.0 + 33.0 * UV.y) * 0.005 * sin(PI * UV.y) * (1.0 - iso_arena_on);
	}
	vec2 gx = dFdx(coords);
	vec2 gy = dFdy(coords);
	vec2 texels = vec2(textureSize(tex, 0));
	float footprint = max(length(gx * texels), length(gy * texels));
	// Garder le détail au premier plan. À distance, ne pas forcer une mipmap trop fine.
	float shrink = smoothstep(1.0, 3.0, footprint);
	float detail = mix(0.82, 1.0, shrink);
	gx *= detail;
	gy *= detail;
	vec4 c = textureGrad(tex, coords, gx, gy);
	// Les filets d'eau ou de roche en fusion défilent à l'intérieur du dessin.
	// La rive, la silhouette et les pierres gardent leurs coordonnées.
	if (torrent > 0.0) {
		float mineral = furnace > 0.5 ? c.r - c.b : c.b - c.r;
		float ribbon = smoothstep(0.12, 0.52, mineral) * smoothstep(0.45, 0.92, furnace > 0.5 ? c.r : c.b);
		float fall = texture(noise, vec2(3.2 * UV.x, UV.y - TIME * torrent)).r;
		float streak = smoothstep(0.39, 0.72, fall);
		c.rgb += mix(vec3(0.33, 0.34, 0.27), vec3(0.29, 0.50, 0.09), furnace) * ribbon * (streak - 0.20) * (1.0 - iso_arena_on);
	}
	// Encre et couleur se rejoignent sur une plage d’alpha, sans bascule noir/couleur.
	if (outline > 0.0) {
		c.rgb *= mix(0.86, 1.07, 1.0 - UV.y) * vec3(1.04, 1.0, 0.93);
		if (c.a < 0.74) {
			vec2 d = outline / texels;
			vec2 diagonal = vec2(d.x, -d.y) * 0.7;
			float an = max(textureGrad(tex, coords + vec2(d.x, 0.0), gx, gy).a,
			               textureGrad(tex, coords - vec2(d.x, 0.0), gx, gy).a);
			an = max(an, textureGrad(tex, coords + vec2(0.0, d.y), gx, gy).a);
			an = max(an, textureGrad(tex, coords - vec2(0.0, d.y), gx, gy).a);
			an = max(an, textureGrad(tex, coords + d * 0.7, gx, gy).a);
			an = max(an, textureGrad(tex, coords - d * 0.7, gx, gy).a);
			an = max(an, textureGrad(tex, coords + diagonal, gx, gy).a);
			an = max(an, textureGrad(tex, coords - diagonal, gx, gy).a);
			float ink = smoothstep(0.31, 0.69, an) * (1.0 - smoothstep(0.20, 0.74, c.a));
			c.rgb = mix(c.rgb, vec3(0.11, 0.07, 0.05), ink * mix(1.0, 0.65, shrink));
			c.a = max(c.a, an * smoothstep(0.25, 0.60, an));
		}
	}
	// Sur les calques peints et les évents, isoler la zone déjà lumineuse.
	if (ember != 0.0 && iso_arena_on < 1.0) {
		bool hot = ember > 0.0;
		float chroma = hot ? c.r - c.b : c.b - c.g;
		float lit = smoothstep(0.17, 0.56, chroma) * smoothstep(0.32, 0.88, hot ? c.r : c.b);
		float phase = dot(foot.xz, vec2(0.71, 0.31)) + TIME * (hot ? 3.2 : 1.5);
		float flare = 0.54 + 0.28 * sin(phase + 7.0 * UV.y) + 0.18 * sin(2.4 * phase + 12.0 * UV.x);
		// Braises au Maximum la nuit, qui s'éteignent avant l'aube : aucun saut au rebouclage.
		float night = smoothstep(0.70, 0.84, clamp(iso_day_phase, 0.0, 1.0)) * (1.0 - smoothstep(0.88, 0.99, clamp(iso_day_phase, 0.0, 1.0)));
		c.rgb += (hot ? vec3(0.24, 0.10, 0.01) : vec3(0.10, 0.07, 0.22)) * lit * flare * (1.0 + 0.55 * night) * (1.0 - iso_arena_on);
	}
	float fade = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= focus_count) { break; }
		vec3 fv = (VIEW_MATRIX * vec4(focus[i] + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
		vec2 dd = VERTEX.xy - fv.xy;
		dd.y *= 0.75;
		if (fade_radius > 0.0 && VERTEX.z > fv.z + 1.0) {
			fade = max(fade, 1.0 - smoothstep(fade_radius * 0.55, fade_radius, length(dd)));
		}
	}
	// Combat : toute partie d'un grand élément qui, vue de la caméra, recouvre le plateau s'ajoure
	// (on suit le rayon de vue jusqu'au sol et on regarde s'il tombe dans le plateau).
	if (iso_arena_on > 0.001 && fade_radius > 0.0) {
		vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
		vec2 g = cpos.xz - fwd.xz * (cpos.y / min(fwd.y, -0.05));
		fade = max(fade, 0.22 * iso_arena_on * (1.0 - arena_out(g)));     // léger : les bâtiments du plateau restent lisibles
		// Décor posé DANS le plateau (bâtiments, arbres, touffes…) : retiré pendant le combat, plateau dégagé
		// façon Dofus ; ses cases restent bloquées (dalles d'obstacle dessinées par le combat).
		vec2 fuv = (foot.xz - iso_arena.xy) / max(iso_arena.zw - iso_arena.xy, vec2(0.001));
		if (fuv.x > 0.0 && fuv.y > 0.0 && fuv.x < 1.0 && fuv.y < 1.0 && texture(iso_arena_mask, fuv).r > 0.3) {
			if (iso_arena_on > 0.98) { discard; }
			fade = max(fade, iso_arena_on * 1.3);
		}
	}
	if (fade > 0.0) {
		// trame ordonnée 4 × 4, plus dense au centre : effet de transparence sans tri des sprites
		// La trame accompagne le décor pendant un travelling à zoom constant.
		ivec2 q = ivec2(floor(UV * texels / max(footprint, 0.001))) % 4;
		if (BAYER[q.y * 4 + q.x] / 16.0 < fade * 0.72) { discard; }
	}
	// Le même rayon traverse un arbre découpé et son fond peint, sans couture de lumière.
	vec3 ray = -INV_VIEW_MATRIX[2].xyz;
	vec2 ground_p = cpos.xz - ray.xz * (cpos.y / min(ray.y, -0.05));
	ALBEDO = arena_dim(sun_patches(c.rgb, ground_p, TIME), foot.xz, SCREEN_UV.y);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
}
"""

static var _tex_cache: Dictionary = {}
static var _choice_cache: Dictionary = {}
## Matériaux de décor de la zone en cours (mis à jour chaque image par set_focus).
static var decor_materials: Array[ShaderMaterial] = []
## Herbes et fleurs (masquées quand on dézoome loin : invisibles à cette distance, coûteuses à dessiner).
static var small_decor: Array[MultiMeshInstance3D] = []
static var _small_shown: bool = true
static var _last_foci: PackedVector3Array = PackedVector3Array()
static var _last_mat_count: int = -1


## Herbes et fleurs visibles ou non (selon le zoom).
static func show_small_decor(on: bool) -> void:
	if on == _small_shown:
		return
	_small_shown = on
	var alive: Array[MultiMeshInstance3D] = []
	for m: MultiMeshInstance3D in small_decor:
		if is_instance_valid(m):
			m.visible = on
			alive.append(m)
	small_decor = alive
static var _decor_shader: Shader = null


## Racine 3D de la zone : sol peint + décor. Le terrain est celui d'AdventureTerrain.
## Les Nations qui ont une île peinte à la main (BoardArt.PAINTED_BOARDS) l'affichent à la place.
static func build(zone_id: String) -> Node3D:
	Adv3DWorld.set_relief(zone_id, false)
	Adv3DWorld.flat_relief = true       # sol iso plat (PlaneMesh à y = 0) : héros, PNJ et mobs posés à y = 0
	decor_materials.clear()
	small_decor.clear()
	_small_shown = true
	if BoardArt.is_painted(zone_id):
		return build_painted(zone_id)
	var t: Dictionary = AdventureTerrain.zone_terrain(zone_id)
	var root := Node3D.new()
	root.name = "IsoWorld"
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 77031
	_village_stubs(t)     # P7.1 : relier les bâtisses des villages au réseau de sentiers, avant le dessin du sol
	root.add_child(_build_ground(t, rng))
	if not (t.get("water", {}) as Dictionary).is_empty():
		root.add_child(_build_water(t))
	root.add_child(build_decals(t, rng))
	root.add_child(_build_decor(t, rng))
	return root


## Inclinaison de la caméra (radians, négatif = vers le bas) : 30° (tuiles 2:1), ou celle de l'île peinte.
static func pitch_for(zone_id: String) -> float:
	if BoardArt.is_painted(zone_id):
		return -deg_to_rad(float((BoardArt.raw(zone_id).get("paint", {}) as Dictionary).get("pitch_deg", 30.0)))
	return -PI / 6.0


## Hauteur visible par défaut (m) : une île peinte s'affiche à peu près au pixel près.
static func zoom_for(zone_id: String, fallback: float) -> float:
	if BoardArt.is_painted(zone_id):
		return float((BoardArt.raw(zone_id).get("paint", {}) as Dictionary).get("zoom", fallback))
	return fallback


## Couleur du fond (le vide autour de l'île peinte) ; null hors île peinte.
static func background_for(zone_id: String) -> Variant:
	if BoardArt.is_painted(zone_id):
		var b: Array = (BoardArt.raw(zone_id).get("paint", {}) as Dictionary).get("background", [0.1, 0.1, 0.12])
		return Color(float(b[0]), float(b[1]), float(b[2]))
	return null


# ═══════════════════════════════════════════════════════════════════════
#  Île peinte : l'illustration reprojetée sur le sol + calques debout pour les éléments hauts
# ═══════════════════════════════════════════════════════════════════════

## Le sol affiche l'illustration telle quelle vue par la caméra : chaque point (x, z) du sol lit le pixel
## px = ox + k(x − z)/√2, py = oy + k·sin(p)(x + z)/√2 (repère de tools/painted_biome.py). Falaises et fond
## sont « peints sur le sol » devant l'île : vus de la caméra, ils sont exactement à leur place.
## Taches de sol (éléments « sol » des Nations) posées à plat, fondues dans le sol peint.
const DECAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float strength = 0.8;
varying vec3 wpos;
""" + LANDSCAPE_LIGHT + """
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = arena_dim(sun_patches(c.rgb * 0.95, wpos.xz, TIME), wpos.xz, SCREEN_UV.y);
	ALPHA = c.a * strength;
}
"""


## Paramètres globaux du contraste de combat (déclarés dans project.godot, [shader_globals]) :
## iso_arena = plateau [x0, z0, x1, z1] (m), iso_arena_on = intensité 0..1.
## Plateau de combat mis en valeur : le décor au-dehors s'assombrit et se désature, ce qui le masque s'ajoure.
static func set_arena(x0: float, z0: float, x1: float, z1: float, mask: Texture2D = null) -> void:
	RenderingServer.global_shader_parameter_set(&"iso_arena", Vector4(x0, z0, x1, z1))
	if mask == null:
		var img := Image.create(3, 3, false, Image.FORMAT_L8)
		img.fill(Color(1, 1, 1))
		mask = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set(&"iso_arena_mask", mask.get_rid())


static func set_arena_strength(v: float) -> void:
	RenderingServer.global_shader_parameter_set(&"iso_arena_on", clampf(v, 0.0, 1.0))


const PAINT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 crop;
uniform vec2 size;
uniform float k;
uniform float sp;
uniform vec2 o;
varying vec3 wpos;
""" + LANDSCAPE_LIGHT + """
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float r = 0.70710678;
	vec2 px = vec2(o.x + k * (wpos.x - wpos.z) * r, o.y + k * sp * (wpos.x + wpos.z) * r) - crop;
	vec2 uv = px / size;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { discard; }
	vec4 c = texture(paint, uv, -0.35);
	ALBEDO = arena_dim(sun_patches(c.rgb, wpos.xz, TIME), wpos.xz, SCREEN_UV.y);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
}
"""


static func build_painted(zone_id: String) -> Node3D:
	var d: Dictionary = BoardArt.raw(zone_id)
	var paint: Dictionary = d.get("paint", {})
	var root := Node3D.new()
	root.name = "IsoWorld"
	var k: float = float(paint.get("px_per_m", 50.0))
	var pitch: float = deg_to_rad(float(paint.get("pitch_deg", 30.0)))
	var sp: float = sin(pitch)
	var crop: Array = paint.get("crop", [0, 0])
	var sz: Array = paint.get("size", [1, 1])
	var ox: float = float(paint.get("ox", 0.0))
	var oy: float = float(paint.get("oy", 0.0))
	# Étendue du sol : les 4 coins de l'illustration recadrée, ramenés dans le monde.
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for cx: float in [float(crop[0]), float(crop[0]) + float(sz[0])]:
		for cy: float in [float(crop[1]), float(crop[1]) + float(sz[1])]:
			var a: float = (cx - ox) * sqrt(2.0) / k
			var b: float = (cy - oy) * sqrt(2.0) / (k * sp)
			var w := Vector2((a + b) * 0.5, (b - a) * 0.5)
			lo = lo.min(w)
			hi = hi.max(w)
	var sh := Shader.new()
	sh.code = PAINT_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var tex: Texture2D = load(String(paint.get("ground", ""))) as Texture2D
	_bind_daylight(mat, false, "Brasier" if zone_id == "brasier_cendres" else "")
	mat.set_shader_parameter("paint", tex)
	mat.set_shader_parameter("crop", Vector2(float(crop[0]), float(crop[1])))
	mat.set_shader_parameter("size", Vector2(float(sz[0]), float(sz[1])))
	mat.set_shader_parameter("k", k)
	mat.set_shader_parameter("sp", sp)
	mat.set_shader_parameter("o", Vector2(ox, oy))
	var pm := PlaneMesh.new()
	pm.size = hi - lo
	var g := MeshInstance3D.new()
	g.name = "Ground"
	g.mesh = pm
	g.material_override = mat
	g.position = Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.y + hi.y) * 0.5)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	# Calques debout : vus de la caméra, ils recouvrent exactement l'élément peint ; la profondeur fait le reste.
	var decor := Node3D.new()
	decor.name = "Decor"
	root.add_child(decor)
	if _decor_shader == null:
		_decor_shader = Shader.new()
		_decor_shader.code = DECOR_SHADER
	var right: Vector3 = Basis(Vector3.UP, CAM_YAW) * Vector3.RIGHT
	for o: Dictionary in (d.get("occluders", []) as Array):
		var otex: Texture2D = load(String(o["tex"])) as Texture2D if ResourceLoader.exists(String(o["tex"])) else null
		if otex == null:
			continue
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		quad.center_offset = Vector3(0.0, 0.5, 0.0)
		var om := ShaderMaterial.new()
		om.shader = _decor_shader
		_bind_daylight(om, false, "Brasier" if zone_id == "brasier_cendres" else "")
		om.set_shader_parameter("tex", otex)
		om.set_shader_parameter("fade_radius", 1.6)
		om.set_shader_parameter("outline", 0.0)      # calque de la peinture : ni contour ni retouche
		if zone_id == "brasier_cendres" and not GfxQuality.low():
			match String(o.get("name", "")):
				"forge", "grotte_lave", "dome": om.set_shader_parameter("ember", 1.0)
				"fontaine", "portail_violet", "arche_cristal": om.set_shader_parameter("ember", -1.0)
		decor_materials.append(om)
		quad.material = om
		var mi := MeshInstance3D.new()
		mi.name = "Occ_" + String(o.get("name", ""))
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base: Array = o["base"]
		mi.transform = Transform3D(Basis(Vector3.UP, CAM_YAW) * Basis.from_scale(Vector3(float(o["w"]), float(o["h"]), 1.0)),
			Vector3(float(base[0]), 0.0, float(base[1])) + right * float(o.get("off", 0.0)))
		decor.add_child(mi)
	return root


## Position du joueur pour l'ajourage du décor qui le masque (à appeler chaque image).
static func set_focus(p: Vector3) -> void:
	set_foci([p])


## Plusieurs personnages à dégager (combat : toutes les unités), 8 au plus.
static func set_foci(points: Array) -> void:
	var arr: PackedVector3Array = PackedVector3Array()
	for i: int in range(8):
		arr.append(points[i] if i < points.size() else Vector3(0.0, -1000.0, 0.0))
	var n: int = mini(points.size(), 8)
	# rien n'a bougé (vue déplacée au doigt, héros immobile) : on ne réécrit pas les centaines de matériaux
	if arr.size() == _last_foci.size() and decor_materials.size() == _last_mat_count:
		var same: bool = true
		for i2: int in range(arr.size()):
			if arr[i2].distance_squared_to(_last_foci[i2]) > 0.0004:
				same = false
				break
		if same:
			return
	_last_foci = arr
	_last_mat_count = decor_materials.size()
	for m: ShaderMaterial in decor_materials:
		m.set_shader_parameter("focus", arr)
		m.set_shader_parameter("focus_count", n)


## Appartient-on à la zone jouable (case dans la grille et pas un vide) ?
static func in_zone(t: Dictionary, c: Vector2i) -> bool:
	var size: Vector2i = t["size"]
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and not (t["voids"] as Dictionary).has(c)


# ═══════════════════════════════════════════════════════════════════════
#  P7.1 : villages dans le paysage — sentiers de raccord et lanternes
# ═══════════════════════════════════════════════════════════════════════

## Une case peut porter un raccord de sentier (ou une lanterne) : libre, dans la zone, jamais à travers
## l'eau, une bâtisse, un lieu, une porte, un quai ou un pont.
static func _stub_cell_ok(t: Dictionary, c: Vector2i) -> bool:
	return in_zone(t, c) and not (t["water"] as Dictionary).has(c) and not (t["obstacles"] as Dictionary).has(c) \
		and not (t["paths"] as Dictionary).has(c) and not (t["pois"] as Array).has(c) and not (t["gates"] as Array).has(c) \
		and not (t.get("dock_cells", {}) as Dictionary).has(c) and not (t.get("bridge_clear", {}) as Dictionary).has(c)


## P7.1 : relier les bâtisses des villages au réseau de sentiers par un petit chemin en L, déterministe
## (la parité de la bâtisse alterne le sens du coude). Les cases ajoutées sont dessinées comme sentier,
## évitées par le décor et exclues du placement des PNJ. Appelé AVANT _build_ground (sinon non dessiné) ;
## les îles peintes (build_painted) ne passent pas ici : leur illustration reste intacte.
static func _village_stubs(t: Dictionary) -> void:
	if _structured_sylve(t):
		var layout: Dictionary = settlement_plan(t)
		(t["paths"] as Dictionary).merge(layout["roads"])
		return
	var paths: Dictionary = t["paths"]
	var obstacles: Dictionary = t["obstacles"]
	for v: Variant in (t.get("villages", []) as Array):
		var vc: Vector2i = v
		# les bâtisses du village, les plus proches du centre d'abord
		var maisons: Array = []
		for dy: int in range(-VILLAGE_RADIUS, VILLAGE_RADIUS + 1):
			for dx: int in range(-VILLAGE_RADIUS, VILLAGE_RADIUS + 1):
				var c := vc + Vector2i(dx, dy)
				if obstacles.has(c) and not paths.has(c):
					maisons.append([absi(dx) + absi(dy), c])
		maisons.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and (a[1] as Vector2i) < (b[1] as Vector2i)))
		var raccordees: int = 0
		for m: Array in maisons:
			if raccordees >= STUBS_PER_POI:
				break
			if _village_stub(t, m[1] as Vector2i):
				raccordees += 1


## Raccord d'une bâtisse : un chemin en L depuis une case voisine libre jusqu'au réseau de sentiers
## (ou jusqu'à coller le réseau). Renvoie true si au moins une case de sentier a été posée.
static func _village_stub(t: Dictionary, maison: Vector2i) -> bool:
	var paths: Dictionary = t["paths"]
	# déjà raccordée : une case de sentier touche la bâtisse
	for d0: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if paths.has(maison + d0):
			return false
	# case de départ : libre, collée à la bâtisse
	var debuts: Array = []
	for d1: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var s := maison + d1
		if _stub_cell_ok(t, s):
			debuts.append(s)
	if debuts.is_empty():
		return false
	# sentier le plus proche du village (la bâtisse rejoint d'abord le cœur du réseau)
	var proche: Vector2i = maison
	var best: int = 1 << 20
	for p: Vector2i in paths.keys():
		var d: int = absi(p.x - maison.x) + absi(p.y - maison.y)
		if d < best:
			best = d
			proche = p
	if best > (VILLAGE_RADIUS + STUB_MAX) * 2:
		return false             # aucun sentier à portée : on ne trace pas à travers la carte
	var deb: Vector2i = debuts[0]            # départ le plus proche de la cible
	var bd: int = 1 << 20
	for s2: Vector2i in debuts:
		var d2: int = absi(s2.x - proche.x) + absi(s2.y - proche.y)
		if d2 < bd:
			bd = d2
			deb = s2
	# chemin en L : d'abord l'axe le plus long, la parité de la bâtisse alterne le sens du coude
	var x_first: bool = (maison.x + maison.y) % 2 == 0
	var pas: Array = []
	var cur: Vector2i = deb
	var restant: Vector2i = proche - cur
	var steps: Array = []
	for axe: int in range(2):
		if (x_first and axe == 0) or (not x_first and axe == 1):
			steps.append(Vector2i(signi(restant.x), 0))
		else:
			steps.append(Vector2i(0, signi(restant.y)))
	var pose: int = 0
	for axe2: int in range(2):
		var dir: Vector2i = steps[axe2]
		var n: int = absi(restant.x) if dir.x != 0 else absi(restant.y)
		for i: int in range(n):
			if pose >= STUB_MAX:
				break
			cur += dir
			if not _stub_cell_ok(t, cur):
				return false     # le L traverserait un obstacle : on abandonne ce raccord
			pas.append(cur)
			pose += 1
		restant = proche - cur
	# le raccord doit toucher le réseau (dernière case collée à un sentier)
	var touche: bool = false
	for d3: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		touche = touche or paths.has(cur + d3)
	if not touche:
		return false
	for c3: Vector2i in pas:
		paths[c3] = true
	return true


## P7.1 : lanternes le long des sentiers de chaque village, du centre vers la périphérie — une case
## voisine libre tous les LANTERN_EVERY cas de sentier, LANTERN_MAX par village au plus, jamais sur le
## sentier lui-même (famille « plaza » de la Nation ; _build_decor écarte de toute façon les « plaza »
## posées sur une case de sentier).
static func _village_lanterns(t: Dictionary, rng: RandomNumberGenerator, out: Array) -> void:
	var cs: float = Adv3DWorld.CELL
	for v: Variant in (t.get("villages", []) as Array):
		var vc: Vector2i = v
		var cells: Array = []
		for p: Vector2i in (t["paths"] as Dictionary).keys():
			if absi(p.x - vc.x) <= VILLAGE_RADIUS + STUB_MAX and absi(p.y - vc.y) <= VILLAGE_RADIUS + STUB_MAX:
				cells.append(p)
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - vc).length_squared() < (b - vc).length_squared())
		var n: int = 0
		var i: int = 0
		for c: Vector2i in cells:
			if n >= LANTERN_MAX:
				break
			i += 1
			if i % LANTERN_EVERY != 0:
				continue
			var cands: Array = []
			var layout: Dictionary = settlement_plan(t)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var l := c + d
				if _stub_cell_ok(t, l) and not layout.get("fields", {}).has(l) and not layout.get("meadow", {}).has(l) and not layout.get("plaza", {}).has(l) and not layout.get("doors", {}).values().has(l):
					cands.append(l)
			if cands.is_empty():
				continue
			var l2: Vector2i = cands[rng.randi_range(0, cands.size() - 1)]
			out.append(["plaza", (float(l2.x) + 0.5) * cs, (float(l2.y) + 0.5) * cs, 1.0])
			n += 1



# ═══════════════════════════════════════════════════════════════════════
#  Sol peint : tuiles des combats + masque (sentiers doux, ombres de contact) + variations
# ═══════════════════════════════════════════════════════════════════════

## Sol en un seul quad : le shader choisit une variante de tuile par sous-case (losange de la tuile appliqué
## sur le carré, dérivées continues : pas de couture de mipmap), fond le sentier dans l'herbe avec un bord
## irrégulier et une lisière plus sombre, assombrit le pied des arbres et des lisières (ombre de contact),
## module la couleur par grandes taches et fait passer l'ombre des nuages.
const GROUND_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 mask_origin;
uniform vec2 mask_size;
uniform float step_m = 1.5;
uniform float cols = 4.0;
uniform float rows = 3.0;
uniform float inset = 0.07;
uniform vec3 path_tint = vec3(1.0);
uniform float region = 0.0;          // 1 : Sylve, 2 : Terres de Cendre
uniform float sharpen = 0.55;        // < 1 : mipmap plus fin (finesse du sol)
uniform float detail = 0.30;         // force du grain fin superposé
uniform float crisp = 0.0;           // 1 : tuiles « façon Wakfu » nettes (pas de fondu, sentiers tuile par tuile)
uniform bool settlement_enabled = false;
uniform sampler2D settlement_mask : filter_linear, repeat_disable;
varying vec3 wpos;
""" + LANDSCAPE_LIGHT + """


void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 tile(float idx, vec2 f, vec2 dx, vec2 dy) {
	float col = mod(idx, cols);
	float row = floor(idx / cols);
	float k = 0.5 - inset * 0.5;
	vec2 d = vec2(0.5 + (f.x - f.y) * k, 0.5 + (f.x + f.y - 1.0) * k);
	vec2 sc = vec2(cols, rows);
	vec2 uv = (vec2(col, row) + d) / sc;
	vec2 gx = vec2(k * (dx.x - dx.y), k * (dx.x + dx.y)) / sc;
	vec2 gy = vec2(k * (dy.x - dy.y), k * (dy.x + dy.y)) / sc;
	return textureGrad(atlas, uv, gx, gy).rgb;
}

float pick_grass(float h) {
	return h < 0.34 ? 0.0 : (h < 0.60 ? 1.0 : (h < 0.72 ? 2.0 : (h < 0.84 ? 3.0 : (h < 0.95 ? 4.0 : 5.0))));
}

// Une couche de tuiles ; w : poids (fort au centre de la tuile, nul sur son bord biseauté).
void layer(vec2 s, vec2 dx, vec2 dy, float salt, out vec3 grass, out vec3 sand, out float w) {
	vec2 cell = floor(s);
	vec2 f = s - cell;
	grass = tile(pick_grass(hash(cell + salt)), f, dx, dy);
	sand = tile(6.0 + floor(hash(cell + vec2(17.0, 3.0) + salt) * 2.99), f, dx, dy);
	float a = (1.0 - abs(2.0 * f.x - 1.0)) + (1.0 - abs(2.0 * f.y - 1.0));
	w = a * a * a + 0.0001;
}

// Sol net : les variantes forment des zones (bruit lent) au lieu d'un damier ; fleurs et détails en touches rares.
float pick_zone(vec2 cell) {
	// Le choix d’une tuile doit rester constant même sur un pixel à cheval entre deux cases.
	float n = textureLod(noise, (cell + 0.5) * step_m * 0.018 + vec2(0.61, 0.27), 0.0).r;
	float h = hash(cell + vec2(3.0, 11.0));
	if (h < 0.05) { return 2.0; }                 // tuile fleurie
	if (h < 0.09) { return 5.0; }
	if (n < 0.40) { return 0.0; }
	if (n < 0.56) { return 1.0; }
	if (n < 0.70) { return 3.0; }
	return 4.0;                                   // zone d'un sol voisin (mélange entre Nations)
}

vec3 crisp_ground(vec2 s, vec2 dx, vec2 dy, out float crown) {
	crown = 0.0;
	vec2 cell = floor(s);
	vec2 f = s - cell;
	vec2 tc = (cell + 0.5) * step_m;
	vec4 m = texture(mask, (tc - mask_origin) / mask_size);
	vec4 mc = texture(mask, (wpos.xz - mask_origin) / mask_size);
	float grain = region > 0.5 ? texture(noise, wpos.xz * 0.23).r : 0.5;
	// La lisière suit le tracé continu, sans déplacer le centre du sentier.
	// Seule la frange a besoin des deux matières. En combat, retour au pavage net.
	float pv = m.r + (hash(cell + vec2(5.0, 9.0)) - 0.5) * 0.22;
	bool path = pv > 0.5;
	float paving = path ? 1.0 : 0.0;
	if (canopy > 0.5) {
		float margin = mc.r + (grain - 0.5) * 0.24;
		paving = mix(smoothstep(0.26, 0.66, margin), paving, iso_arena_on);
	}
	vec3 col = vec3(0.0);
	if (paving < 1.0) { col = tile(pick_zone(cell), f, dx, dy); }
	if (paving > 0.0) {
		vec3 stones = tile(6.0 + floor(hash(cell + vec2(17.0, 3.0)) * 2.99), f, dx, dy);
		vec2 e = min(f, 1.0 - f);
		float edge = 1.0 - smoothstep(0.0, 0.07, min(e.x, e.y));
		if (canopy > 0.5) {
			float wet = max(shower(TIME), dampness(TIME)) * (1.0 - iso_arena_on);
			float glisten = smoothstep(0.51, 0.71, grain) * (1.0 - edge);
			stones *= 1.0 - wet * (0.12 + 0.08 * edge);
			stones += vec3(0.095, 0.145, 0.18) * wet * glisten * (1.0 - mc.a);
		}
		col = mix(col, stones * (1.0 - edge * 0.12), paving);
	}
	col *= 1.0 - clamp(mc.g, 0.0, 1.0) * 0.18;          // ombre de contact, discrète
	float big = texture(noise, wpos.xz * 0.016 + vec2(0.37, 0.11)).r;
	col *= mix(vec3(0.95, 0.97, 0.93), vec3(1.04, 1.03, 0.97), smoothstep(0.25, 0.75, big));
	// DA V571 : grandes taches peintes (herbe sombre, terre sèche, lumière chaude) qui cassent la répétition.
	if (iso_da > 0.5) {
		float b2 = texture(noise, wpos.xz * 0.031 + vec2(0.71, 0.43)).r;
		float b3 = texture(noise, wpos.xz * 0.062 + vec2(0.13, 0.87)).r;
		col *= mix(iso_da > 1.5 ? vec3(0.76, 0.80, 0.90) : vec3(0.70, 0.78, 0.66), vec3(1.0), smoothstep(0.30, 0.62, big));
		float dry = smoothstep(0.60, 0.74, b2) * (0.65 + 0.35 * b3);
		// terres chaudes : taches de terre sèche ; terres froides (neige, cristal, brume) : ombres bleutées
		vec3 patch_tint = iso_da > 1.5 ? vec3(0.84, 0.90, 1.06) : vec3(1.18, 1.02, 0.70) * 0.92;
		col = mix(col, col * patch_tint, dry * 0.55);
		float lum0 = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(lum0), col, 0.82);
		col *= 0.94 + 0.12 * b3;
	}
	// Le canal bleu suit les rives, y compris au pied des ponts. Les deux matières
	// se rejoignent sur une frange irrégulière sans effacer le cœur du chemin.
	if (region > 0.5) {
		float bank = smoothstep(0.01, 0.44, mc.b + 0.12 * (grain - 0.5));
		float verge = (1.0 - smoothstep(0.05, 0.33, abs(mc.r - 0.5))) * smoothstep(0.28, 0.65, grain);
		// De petites langues de mousse ou de scories recouvrent le bord des pavés.
		// Ombre de la ramure ou dépôt de cendres autour des massifs, calculé
		// dans le masque du terrain et indépendant du zoom.
		float shade = smoothstep(0.03, 0.96, mc.a + (grain - 0.5) * 0.28);
		vec3 natural = col;
		if (canopy < 0.5 && path && verge > 0.02) {
			natural = mix(col, tile(pick_zone(cell), f, dx, dy), 0.46 * verge);
		}
		if (region < 1.5) {
			if (canopy > 0.5) {
				crown = shade;
			} else {
				natural *= mix(vec3(1.0), vec3(0.56, 0.81, 0.89), shade);
			}
			// Bande de terre humide sous la mousse, moins marquée sur les accès aux ponts.
			float damp = bank * (1.0 - 0.78 * paving);
			natural *= mix(vec3(1.0), vec3(0.70, 0.93, 1.08), damp);
			natural = mix(natural, vec3(0.25, 0.18, 0.095), damp * damp * 0.38);
			verge *= 1.0 - smoothstep(0.52, 0.88, paving);
			natural = mix(natural, natural * vec3(0.74, 1.07, 0.62) + vec3(0.025, 0.046, 0.0), verge);
		} else {
			natural *= mix(vec3(1.0), vec3(0.75, 0.69, 0.84), verge);
			natural *= mix(vec3(1.0), vec3(0.65, 0.61, 0.74), shade);
			float heat = bank * (0.50 + grain);
			if (furnace > 0.5) {
				// Réverbération de la coulée et fissures dans la croûte au bord de la lave.
				float line = 1.0 - smoothstep(0.003, 0.014, abs(grain - 0.49));
				heat += line * 1.65 * bank * (1.0 - iso_arena_on);
				heat *= 1.22 + 0.28 * sin(TIME * 1.4 + grain * 6.0 + wpos.x * 0.58);
			}
			natural = natural * (1.0 - 0.32 * bank) + vec3(0.26, 0.058, 0.007) * heat;
		}
		col = mix(natural, col, 0.84 * iso_arena_on);
	}
	return clamp(col * vec3(1.03, 1.01, 0.95), 0.0, 1.0);
}

// Le même bruit déforme la lisière et nuance la terre. Le masque relie les
// seuils au chemin sans superposer de rectangles ni de géométrie au sol.
vec3 settlement_ground(vec3 col) {
	if (!settlement_enabled) { return col; }
	vec4 plot = texture(settlement_mask, (wpos.xz - mask_origin) / mask_size);
	float grain = texture(noise, wpos.xz * 0.17).r - 0.5;
	float edge = grain * 0.34;
	float field = smoothstep(0.31, 0.86, plot.r + edge);
	float headland = 0.0;
	if (canopy > 0.5) {
		// Tour de champ non semé, coupé devant les accès aux parcelles.
		headland = smoothstep(0.12, 0.49, plot.r + edge) * (1.0 - field) * (1.0 - plot.a);
	}
	float meadow = smoothstep(0.28, 0.83, plot.g + edge);
	// Les sillons sont continus sur toute la parcelle et s'effacent au dézoom.
	float phase = wpos.x * 1.65 + grain * 0.26;
	float row = smoothstep(0.12, 0.45, abs(fract(phase) - 0.5));
	row = mix(row, 0.43, smoothstep(0.25, 0.75, fwidth(phase)));
	vec3 soil = mix(col, vec3(0.33, 0.205, 0.084), 0.72);
	vec3 crop = mix(col, vec3(0.62, 0.49, 0.135), 0.54 + grain * 0.30);
	vec3 tilled = mix(soil, crop, row) * (1.0 + grain * 0.36);
	vec3 planted = mix(col, soil, headland * 0.68);
	planted = mix(planted, tilled, field * 0.84);
	planted *= mix(vec3(1.0), vec3(1.13, 1.09, 0.78), meadow * 0.68);
	// Frange moussue des fondations, interrompue par la terre battue devant la porte.
	float moss = smoothstep(0.10, 0.64, plot.b + edge) * (1.0 - plot.a);
	float apron = smoothstep(0.18, 0.74, plot.a + edge);
	planted *= mix(vec3(1.0), vec3(0.76, 0.91, 0.69), moss);
	planted = mix(planted, vec3(0.53, 0.36, 0.19) * (1.0 + grain * 0.4), apron * 0.42);
	if (canopy > 0.5) {
		// La lumière des maisons s'étend sur le seuil réel, côté rue.
		// Une vague traverse les rangs de blé dans la direction du vent.
		float breeze = sin(dot(wpos.xz, vec2(0.41, -0.22)) - TIME * 1.36);
		planted += vec3(0.065, 0.046, 0.013) * smoothstep(0.35, 1.0, breeze) * field * row * (1.0 - iso_arena_on);
		float pool = smoothstep(0.06, 0.98, plot.a) * sylve_night(iso_day_phase);
		pool *= 1.0 + 0.23 * dampness(TIME) + 0.05 * sin(TIME * 3.2 + wpos.x);
		planted += vec3(0.27, 0.124, 0.022) * pool * (1.0 - iso_arena_on);
	}
	return mix(planted, col, iso_arena_on * 0.8);
}

void fragment() {
	vec2 s = wpos.xz / step_m;
	vec2 dx = dFdx(s);
	vec2 dy = dFdy(s);
	// En vue éloignée, filtrer les pavés et les fleurs à leur taille réelle à l’écran.
	float tiles_px = max(length(dx), length(dy)) * float(textureSize(atlas, 0).x) / cols;
	float lod_scale = mix(sharpen, 1.0, smoothstep(1.5, 5.0, tiles_px));
	dx *= lod_scale;
	dy *= lod_scale;
	if (crisp > 0.5) {
		float crown;
		vec3 ground = crisp_ground(s, dx, dy, crown);
		ALBEDO = arena_dim(sun_patches(settlement_ground(ground), wpos.xz, TIME, crown), wpos.xz, SCREEN_UV.y);
	} else {
	// Deux grilles de tuiles décalées d'une demi-tuile, fondues : plus aucun liseré de tuile visible.
	vec3 ga; vec3 sa; float wa;
	vec3 gb; vec3 sb; float wb;
	layer(s, dx, dy, 0.0, ga, sa, wa);
	layer(s + vec2(0.5), dx, dy, 41.0, gb, sb, wb);
	vec3 grass = (ga * wa + gb * wb) / (wa + wb);
	vec3 sand = (sa * wa + sb * wb) / (wa + wb);
	sand = mix(vec3(dot(sand, vec3(0.299, 0.587, 0.114))), sand, 0.55) * path_tint;
	// Grain fin : les mêmes tuiles à 2,7 fois l'échelle, en luminance seulement (brins, cailloux).
	vec3 dg; vec3 ds; float dw;
	layer(s * 2.7 + vec2(0.31, 0.77), dx * 2.7, dy * 2.7, 93.0, dg, ds, dw);
	float lg = dot(dg, vec3(0.299, 0.587, 0.114));
	float ls = dot(ds, vec3(0.299, 0.587, 0.114));
	grass *= mix(1.0, clamp(lg / 0.40, 0.6, 1.5), detail);
	sand *= mix(1.0, clamp(ls / 0.55, 0.6, 1.5), detail);
	vec4 m = texture(mask, (wpos.xz - mask_origin) / mask_size);
	float nz = texture(noise, wpos.xz * 0.09).r - 0.5;
	float pv = m.r + nz * 0.30;
	float pm = smoothstep(0.40, 0.56, pv);
	// Gravillons sur les sentiers : petites taches claires et sombres.
	float pb = texture(noise, wpos.xz * 1.15).r;
	sand *= 1.0 + (smoothstep(0.70, 0.74, pb) * 0.16) - (smoothstep(0.24, 0.20, pb) * 0.14);
	vec3 col = mix(grass, sand, pm);
	float rim = smoothstep(0.22, 0.42, pv) * (1.0 - pm);
	col *= 1.0 - rim * 0.20;
	float big = texture(noise, wpos.xz * 0.016 + vec2(0.37, 0.11)).r;
	col *= mix(vec3(0.84, 0.91, 0.78), vec3(1.10, 1.07, 0.90), smoothstep(0.25, 0.75, big));
	col *= 1.0 - clamp(m.g, 0.0, 1.0) * 0.34;
	// contraste local léger : couleurs plus franches
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = clamp(mix(vec3(lum), col, 1.10) * vec3(1.04, 1.01, 0.93), 0.0, 1.0);
	ALBEDO = arena_dim(sun_patches(settlement_ground(col), wpos.xz, TIME), wpos.xz, SCREEN_UV.y);
	}
}
"""
const MASK_RES := 4                  # pixels du masque par case

static var _noise_tex: NoiseTexture2D = null


static func _build_ground(t: Dictionary, _rng: RandomNumberGenerator) -> MeshInstance3D:
	var biome: String = String(t["biome"])
	var ts: Array = TILESET.get(biome, TILESET["Forêt"])
	var names: Array[String] = []
	var wk_tiles: Array = tileset_wk(biome)
	var crisp: bool = not wk_tiles.is_empty()
	if crisp:
		names.assign(wk_tiles)
	else:
		for k: int in range(1, 7):
			names.append("%s_ground_%02d" % [ts[0], k])
		for k2: int in range(1, 4):
			names.append("%s_ground_%02d" % [ts[1], k2])
	var atlas_info: Dictionary = _ground_atlas(names)
	var size: Vector2i = t["size"]
	var cs: float = Adv3DWorld.CELL
	var ext := Vector2i(size.x + RING * 2, size.y + RING * 2)
	var origin := Vector2(-float(RING) * cs, -float(RING) * cs)
	var world_size := Vector2(float(ext.x) * cs, float(ext.y) * cs)
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("atlas", atlas_info["tex"])
	mat.set_shader_parameter("mask", ground_mask(t))
	if _structured_sylve(t):
		mat.set_shader_parameter("settlement_enabled", true)
		mat.set_shader_parameter("settlement_mask", settlement_mask(t))
	_bind_daylight(mat, true, String(t["biome"]))
	mat.set_shader_parameter("mask_origin", origin)
	mat.set_shader_parameter("mask_size", world_size)
	mat.set_shader_parameter("step_m", cs / float(SUB))
	mat.set_shader_parameter("cols", float(atlas_info["cols"]))
	mat.set_shader_parameter("rows", float(atlas_info["rows"]))
	mat.set_shader_parameter("inset", TILE_INSET)
	# Sentier de terre battue en forêt (tuiles de sable assombries et réchauffées).
	mat.set_shader_parameter("path_tint", Vector3(0.86, 0.76, 0.60) if biome == "Forêt" and not crisp else Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("crisp", 1.0 if crisp else 0.0)
	if not GfxQuality.low():
		mat.set_shader_parameter("region", float({"Forêt": 1, "Brasier": 2}.get(biome, 0)))
	if crisp:
		mat.set_shader_parameter("inset", 0.02)
	var pm := PlaneMesh.new()
	pm.size = world_size
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(origin.x + world_size.x * 0.5, 0.0, origin.y + world_size.y * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Eau (rivière, lac, faille) : un quad au ras du sol ; le shader dessine l'eau là où le masque le dit, avec une
## berge sombre, un liseré d'écume et des reflets qui ondulent ; lave en Brasier.
const WATER_COLORS := {
	# biome : [peu profond, profond, berge, écume, lueur]
	"Forêt": [Color(0.46, 0.82, 0.80), Color(0.15, 0.52, 0.66), Color(0.40, 0.30, 0.18), Color(0.92, 0.98, 0.95), 0.0],
	"Brasier": [Color(1.0, 0.78, 0.26), Color(0.88, 0.24, 0.04), Color(0.16, 0.10, 0.08), Color(1.0, 0.93, 0.55), 1.0],
	"Brumes": [Color(0.44, 0.64, 0.52), Color(0.17, 0.36, 0.32), Color(0.28, 0.24, 0.16), Color(0.82, 0.90, 0.80), 0.0],
	"Montagne": [Color(0.72, 0.92, 0.97), Color(0.33, 0.62, 0.82), Color(0.50, 0.52, 0.56), Color(1.0, 1.0, 1.0), 0.0],
	"Ombres": [Color(0.36, 0.66, 0.62), Color(0.08, 0.26, 0.36), Color(0.16, 0.12, 0.22), Color(0.72, 1.0, 0.76), 0.25],
	"Désert": [Color(0.42, 0.88, 0.82), Color(0.08, 0.55, 0.64), Color(0.72, 0.56, 0.32), Color(0.98, 0.98, 0.90), 0.0],
	"Marées": [Color(0.42, 0.88, 0.88), Color(0.07, 0.50, 0.72), Color(0.70, 0.60, 0.40), Color(1.0, 1.0, 1.0), 0.0],
	"Cristaux": [Color(0.58, 0.92, 0.97), Color(0.20, 0.42, 0.82), Color(0.30, 0.34, 0.50), Color(0.95, 0.85, 1.0), 0.35],
	"Rouages": [Color(0.46, 0.72, 0.72), Color(0.18, 0.40, 0.48), Color(0.42, 0.28, 0.20), Color(0.92, 0.95, 0.92), 0.0],
	"Arènes": [Color(0.44, 0.82, 0.84), Color(0.12, 0.50, 0.62), Color(0.70, 0.46, 0.32), Color(0.98, 0.96, 0.90), 0.0],
	"Aimants": [Color(0.42, 0.62, 0.86), Color(0.12, 0.24, 0.48), Color(0.30, 0.32, 0.38), Color(0.80, 0.90, 1.0), 0.30],
}
const WATER_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D wmask : filter_linear, repeat_disable;
uniform vec2 mask_origin;
uniform vec2 mask_size;
uniform vec3 shallow;
uniform vec3 deep;
uniform vec3 bank;
uniform vec3 foam;
uniform float glow = 0.0;
uniform float speed = 1.0;
varying vec3 wpos;
""" + LANDSCAPE_LIGHT + """
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = (wpos.xz - mask_origin) / mask_size;
	float wob = texture(noise, wpos.xz * 0.11).r - 0.5;
	float m = texture(wmask, uv).r + wob * 0.10;
	if (m < 0.5) { discard; }
	float t = TIME * speed;
	float depth = smoothstep(0.55, 0.95, m);
	vec3 col = mix(shallow, deep, depth);
	// reflets : deux bruits qui glissent en sens contraire, seuillés en petites vaguelettes claires
	float r1 = texture(noise, wpos.xz * 0.20 + vec2(t * 0.020, t * 0.012)).r;
	float r2 = texture(noise, wpos.xz * 0.27 - vec2(t * 0.015, -t * 0.018)).r;
	float rip = smoothstep(0.60, 0.66, (r1 + r2) * 0.5);
	col = mix(col, foam, rip * (0.22 + 0.25 * glow));
	if (canopy > 0.5) {
		float glint = 1.0 - smoothstep(0.002, 0.021, abs(r1 - r2));
		float rain = shower(t);
		float active_light = 1.0 - iso_arena_on;
		// Reflet du ciel à l'aube et au couchant, brisé par le clapot.
		float dusk = 1.0 - smoothstep(0.0, 0.14, abs(iso_day_phase - 0.675));
		float sunrise = 1.0 - smoothstep(0.0, 0.12, min(iso_day_phase, 1.0 - iso_day_phase));
		float reflection = smoothstep(0.33, 0.78, r1 * 0.65 + r2 * 0.35) * depth;
		col = mix(col, vec3(0.98, 0.56, 0.29), 0.44 * max(dusk, sunrise) * reflection * (1.0 - rain) * active_light);
		// Réutiliser les deux bruits du clapot et le masque de profondeur.
		// Les filets de lumière suivent le lit de la rivière, pas la caméra.
		float night = sylve_night(iso_day_phase);
		float clear_sky = (1.0 - rain) * active_light;
		float shine = glint * depth * (1.0 - rain) * (1.0 - 0.7 * night);
		float shoal = smoothstep(0.57, 0.71, m) * (1.0 - smoothstep(0.80, 0.97, m));
		float seam_a = abs(r1 - 0.50 + wob * 0.23);
		float seam_b = abs(r2 - 0.46 - wob * 0.19);
		float lace = 1.0 - smoothstep(0.003, 0.022, min(seam_a, seam_b));
		col = mix(col, vec3(0.71, 0.98, 0.84), 0.23 * lace * shoal * clear_sky * (1.0 - night));
		// Le soir, un reflet bleu argenté se morcelle sur l'eau profonde.
		float silver = smoothstep(0.47, 0.72, r1) * (1.0 - smoothstep(0.012, 0.061, abs(r2 - 0.55 + wob * 0.32)));
		col = mix(col, vec3(0.65, 0.83, 1.0), 0.46 * silver * depth * clear_sky * night);
		// L'écume avance puis se retire sur les hauts-fonds. La frontière
		// de l'eau reste fixe, identique au masque sous le tablier.
		float crest = m - (0.66 + 0.061 * sin(t * 2.3 + wob * 7.0) + 0.15 * (r2 - 0.5));
		float wash = (1.0 - smoothstep(0.0, 0.044, abs(crest))) * smoothstep(0.36, 0.67, r1);
		float ripple = 0.0;
		if (rain > 0.0) {
			vec2 grid = wpos.xz * 0.74;
			float seed = fract(dot(floor(grid), vec2(0.38197, 0.75488)));
			float age = fract(t * (1.35 + 0.48 * seed) + seed);
			vec2 center = vec2(0.5) + 0.22 * (fract(vec2(seed * 7.0, seed * 13.0)) - 0.5);
			float dist = length(fract(grid) - center);
			float radius = age * (0.50 - 0.15 * age);
			float ring = 1.0 - smoothstep(0.005, 0.031, abs(dist - radius));
			float echo_ring = 1.0 - smoothstep(0.004, 0.024, abs(dist - radius + 0.083));
			ripple = (ring + 0.43 * echo_ring * smoothstep(0.20, 0.35, age)) * rain * (1.0 - age) * smoothstep(0.0, 0.14, age);
		}
		col = mix(col, foam, (shine * 0.20 + wash * 0.36 + ripple * 0.42) * active_light);
	}
	if (glow > 0.5) {
		// lave : croûte sombre mouvante et coeur qui pulse
		float crust = smoothstep(0.52, 0.62, texture(noise, wpos.xz * 0.16 + vec2(t * 0.006)).r);
		col = mix(col, bank * 1.6, crust * 0.55 * depth);
		if (furnace > 0.5) {
			// Plaques de basalte séparées par une veine mobile, sans lecture de texture de plus.
			float seam = abs(r1 * 0.7 + r2 * 0.3 - 0.5);
			float vein = 1.0 - smoothstep(0.005, 0.040, seam);
			col = mix(col, mix(vec3(0.20, 0.075, 0.095), col, 0.48), depth * smoothstep(0.028, 0.105, seam));
			col = mix(col, vec3(1.0, 0.83, 0.22), vein * depth * 0.83);
		}
		col *= 1.0 + 0.10 * sin(t * 1.7 + wpos.x * 0.3);
	}
	// berge : bande sombre au bord, puis liseré d'écume
	float edge = 1.0 - smoothstep(0.50, 0.555, m);
	float lip = smoothstep(0.545, 0.565, m) * (1.0 - smoothstep(0.575, 0.61, m));
	col = mix(col, foam, lip * 0.75);
	col = mix(col, bank, edge);
	if (glow < 0.5) { col = sun_patches(col, wpos.xz, TIME); }
	ALBEDO = arena_dim(clamp(col, 0.0, 1.0), wpos.xz, SCREEN_UV.y);
}
"""


## Les deux masques doivent suivre les mêmes rives. Le masque de collision reste sec sur le pont.
static func _surface_water(t: Dictionary) -> Dictionary:
	var wet: Dictionary = t.get("water", {}).duplicate()
	for bridge: Dictionary in t.get("bridges", []):
		for c: Vector2i in bridge["cells"]:
			wet[c] = true
	return wet


static func _build_water(t: Dictionary) -> MeshInstance3D:
	var size: Vector2i = t["size"]
	var water: Dictionary = _surface_water(t)
	var cs: float = Adv3DWorld.CELL
	var ext := Vector2i(size.x + RING * 2, size.y + RING * 2)
	var origin := Vector2(-float(RING) * cs, -float(RING) * cs)
	var world_size := Vector2(float(ext.x) * cs, float(ext.y) * cs)
	var img := Image.create(ext.x, ext.y, false, Image.FORMAT_L8)
	for c: Vector2i in water.keys():
		img.set_pixel(c.x + RING, c.y + RING, Color(1, 1, 1))
	# bords adoucis sans déborder : agrandi au plus proche (une case d'eau = un carré net), puis léger lissage
	# (¼ de case) — une case de terre entre deux cases d'eau reste de la terre (on ne « traverse » plus l'eau)
	img.resize(ext.x * 2, ext.y * 2, Image.INTERPOLATE_NEAREST)
	img.resize(ext.x * 8, ext.y * 8, Image.INTERPOLATE_BILINEAR)
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var pal: Array = WATER_COLORS.get(String(t["biome"]), WATER_COLORS["Forêt"])
	mat.set_shader_parameter("wmask", ImageTexture.create_from_image(img))
	_bind_daylight(mat, true, String(t["biome"]))
	mat.set_shader_parameter("mask_origin", origin)
	mat.set_shader_parameter("mask_size", world_size)
	for i: int in range(4):
		var col: Color = pal[i]
		mat.set_shader_parameter(["shallow", "deep", "bank", "foam"][i], Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("glow", float(pal[4]))
	mat.set_shader_parameter("speed", 0.0 if GfxQuality.low() else 1.0)
	var pm := PlaneMesh.new()
	pm.size = world_size
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(origin.x + world_size.x * 0.5, 0.03, origin.y + world_size.y * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Un pixel par case, filtré par le shader. R = cultures, G = prés,
## B = emprise bâtie, A = seuil. La rue garde sa texture de pavés.
static func settlement_mask(t: Dictionary) -> ImageTexture:
	var size: Vector2i = t["size"]
	var img := Image.create(size.x + RING * 2, size.y + RING * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var layout: Dictionary = settlement_plan(t)
	var pad := Vector2i(RING, RING)
	for c: Vector2i in layout.get("fields", {}):
		img.set_pixelv(c + pad, Color(1, 0, 0, 0))
	for c: Vector2i in layout.get("meadow", {}):
		img.set_pixelv(c + pad, Color(0, 1, 0, 0))
	for c: Vector2i in layout.get("claims", {}):
		if not String(layout.claims[c]).begins_with("farm:"):
			img.set_pixelv(c + pad, Color(0, 0, 1, 0))
	for c: Vector2i in layout.get("doors", {}).values():
		img.set_pixelv(c + pad, Color(0, 0, 0, 1))
	return ImageTexture.create_from_image(img)


## Empreinte en cases, orientée vers la droite de l'écran (+x, -z).
## Une seule préparation par gabarit à la construction du terrain.
static func _shadow_stamp(offset: float, lengthwise: float, across: float) -> Dictionary:
	var stamp := {}
	var direction := Vector2(1, -1).normalized()
	for x: int in range(-2, 4):
		for y: int in range(-3, 3):
			var point := Vector2(x - offset, y + offset)
			var along := point.dot(direction) / lengthwise
			var side := point.cross(direction) / across
			var weight := 1.0 - Vector2(along, side).length()
			if weight > 0.0:
				stamp[Vector2i(x, y)] = weight
	return stamp


static func _ground_cover(t: Dictionary) -> Dictionary:
	var cover := {}
	if t.get("biome", "") not in LANDMARKS or GfxQuality.low():
		return cover
	var standard: Dictionary
	var stamps := {}
	if t.biome == "Forêt" and DA:
		var tree := _shadow_stamp(0.72, 2.35, 1.60)
		stamps = {"tree": tree, "pine": tree, "big_tree": _shadow_stamp(0.94, 2.75, 2.05)}
		standard = _shadow_stamp(0.18, 1.14, 1.05)
	else:
		standard = _shadow_stamp(0.52, 2.15, 2.15)
	for o: Vector2i in t.obstacles:
		var stamp: Dictionary = stamps.get(t.obstacles[o], standard)
		for delta: Vector2i in stamp:
			var to := o + delta
			cover[to] = maxf(float(cover.get(to, 0.0)), float(stamp[delta]))
	return cover


## Masque du sol flouté. R = sentier, G = contact, B = lit, A = ombre portée.
static func ground_mask(t: Dictionary) -> ImageTexture:
	var size: Vector2i = t["size"]
	var ext := Vector2i(size.x + RING * 2, size.y + RING * 2)
	var img := Image.create(ext.x, ext.y, false, Image.FORMAT_RGBA8)
	var paths: Dictionary = t["paths"]
	var obstacles: Dictionary = t["obstacles"]
	var water: Dictionary = _surface_water(t)
	var cover := _ground_cover(t)
	# Prolonger le pavage jusqu’au pied du tablier sur les deux berges.
	var landings: Dictionary = {}
	for b: Dictionary in t.get("bridges", []):
		var axis := Vector2i.RIGHT if b["dir"] == "x" else Vector2i.DOWN
		landings[b["cells"][0] - axis] = true
		landings[b["cells"][-1] + axis] = true
	for y: int in range(ext.y):
		for x: int in range(ext.x):
			var c := Vector2i(x - RING, y - RING)
			var r: float = 1.0 if paths.has(c) or landings.has(c) else 0.0
			var g: float = 0.0
			if not in_zone(t, c):
				g = 1.0
			elif obstacles.has(c):
				g = 0.75
			img.set_pixel(x, y, Color(r, g, 1.0 if water.has(c) else 0.0, float(cover.get(c, 0.0))))
	# flou : agrandissement bicubique (bords doux et arrondis), puis léger lissage
	img.resize(ext.x * MASK_RES, ext.y * MASK_RES, Image.INTERPOLATE_CUBIC)
	img.resize(ext.x * 2, ext.y * 2, Image.INTERPOLATE_BILINEAR)
	img.resize(ext.x * MASK_RES, ext.y * MASK_RES, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(img)


## Bruit doux sans couture (taches de couleur, bord des sentiers, ombres de nuages).
static func noise_texture() -> NoiseTexture2D:
	if _noise_tex != null:
		return _noise_tex
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.generate_mipmaps = true
	nt.noise = fn
	_noise_tex = nt
	return nt


## Anticrénelage 2× (bords des modèles 3D et des sprites de décor) tant que la scène est affichée.
static func enable_msaa(node: Node) -> void:
	if GfxQuality.low():
		return
	var vp: Viewport = node.get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X
	node.tree_exiting.connect(func() -> void:
		if is_instance_valid(vp):
			vp.msaa_3d = Viewport.MSAA_DISABLED)


## Lumière et étalonnage communs à la carte et au combat sur place, plus une vignette douce.
## Sol et décor sont peints (sans éclairage) ; la lumière ne sert qu'aux marqueurs 3D.
## V571 : direction artistique plus immersive (façon Dofus) : étalonnage, sol peint, obstacles en décor, cadrage.
static var DA: bool = true
## Dernier réglage appliqué : 0 ancienne DA, 1 terres chaudes, 2 terres froides.
static var da_level: float = 0.0

## Cycle visuel du jour (s) : aube dorée, journée, crépuscule orangé, nuit bleutée,
## puis retour progressif à l'aube (aucun saut au rebouclage).
## Purement décoratif : ni les règles, ni les déplacements, ni les combats.
const DAY_CYCLE := 480.0
## Phase courante (0 aube → 0.22 matinée → 0.5 journée → 0.72 crépuscule → 0.88 nuit → 1 aube).
static var day_phase: float = 0.16

static func advance_day(delta: float) -> void:
	day_phase = fposmod(day_phase + delta / DAY_CYCLE, 1.0)
	RenderingServer.global_shader_parameter_set(&"iso_day_phase", day_phase)


# ── Passe 02 (06) : la nuit des villages ─────────────────────────────────────────────────────────
## true pendant la nuit du cycle (crépuscule profond → veille de l'aube) ; déterministe à heure fixe.
static func is_night(phase: float = day_phase) -> bool:
	return phase >= 0.76 and phase < 0.97


## Intensité nocturne 0..1 — la même rampe que la nuit bleutée du shader du sol :
## monte au crépuscule (0.70→0.84), redescend avant l'aube (0.88→0.99).
static func nightness(phase: float = day_phase) -> float:
	return smoothstep(0.70, 0.84, clampf(phase, 0.0, 1.0)) * (1.0 - smoothstep(0.88, 0.99, clampf(phase, 0.0, 1.0)))


## Fenêtres allumées la nuit (modèle : lanternes nocturnes de Conquête) : un halo chaud au seuil
## de chaque bâtisse du plan (case de porte). La scène module l'alpha avec nightness() et un
## léger vacillement. Aucun asset requis : halo radial dessiné par code.
static func add_night_windows(root: Node3D, plan: Dictionary) -> Array:
	var out: Array = []
	if plan.is_empty() or root == null:
		return out
	var glow := Gradient.new()
	glow.colors = PackedColorArray([Color(1.0, 0.86, 0.55, 1.0), Color(1.0, 0.72, 0.30, 0.0)])
	glow.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = glow
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	for c: Variant in (plan.get("doors", {}) as Dictionary):
		var s := Sprite3D.new()
		s.texture = tex
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.pixel_size = 0.055
		s.position = Adv3DWorld.cell_center(c as Vector2i) + Vector3.UP * 1.15
		s.modulate = Color(1.0, 0.82, 0.45, 0.0)
		s.visible = false
		root.add_child(s)
		out.append(s)
	return out

static func make_environment(parent: Node, background: Variant = null) -> void:
	var da_b: String = String(parent.get_meta("da_biome", ""))
	var cold: bool = da_b in ["Montagne", "Cristaux", "Brumes", "Aimants", "Vents"]
	enable_msaa(parent)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = background if background is Color else Color(0.13, 0.20, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.88, 0.84)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = not GfxQuality.low()
	env.glow_intensity = 0.30
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.0
	env.adjustment_brightness = 1.07
	da_level = (2.0 if cold else 1.0) if DA else 0.0
	RenderingServer.global_shader_parameter_set(&"iso_da", da_level)
	if DA:
		# DA V571 : couleurs plus douces, contraste plus franc, ombres bleutées (ambiance Dofus).
		env.adjustment_saturation = 0.90
		env.adjustment_contrast = 1.10
		env.adjustment_brightness = 0.98
	# Étalonnage chaud : ombres légèrement bleutées, tons moyens et clairs dorés (lumière de fin d'après-midi).
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.07, 0.07, 0.10))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(1.0, 0.97, 0.88))
	grad.add_point(0.5, Color(0.56, 0.53, 0.46))
	if DA:
		grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		grad.colors = PackedColorArray([Color(0.05, 0.07, 0.11), Color(0.52, 0.51, 0.45), Color(1.0, 0.95, 0.84)])
		if cold:
			grad.colors = PackedColorArray([Color(0.04, 0.06, 0.12), Color(0.48, 0.50, 0.53), Color(0.95, 0.97, 1.0)])
	var cc := GradientTexture1D.new()
	cc.gradient = grad
	cc.width = 256
	env.adjustment_color_correction = cc
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.9
	sun.rotation_degrees = Vector3(-55.0, -20.0, 0.0)
	sun.shadow_enabled = false
	parent.add_child(sun)
	# Vignette : lumière chaude en haut à gauche, bords assombris (le regard reste au centre).
	var layer := CanvasLayer.new()
	layer.layer = -1
	layer.name = "IsoVignette"
	parent.add_child(layer)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.80, 0.0))
	g.set_color(1, Color(0.02, 0.05, 0.03, 0.42 if DA else 0.20))
	g.add_point(0.62 if DA else 0.75, Color(0.0, 0.0, 0.0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 256
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	if DA and parent.has_meta("da_fg"):
		_da_foreground(layer, String(parent.get_meta("da_biome")))
	elif DA and String(parent.get_meta("da_biome", "")) != "":
		var host := Control.new()
		host.name = "DAWeather"
		host.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(host)
		_da_weather(host, String(parent.get_meta("da_biome")))


## DA V571 : silhouettes sombres au premier plan (bords de l'écran) et feuilles qui tombent.
static func _da_foreground(layer: CanvasLayer, biome: String) -> void:
	var host := Control.new()
	host.name = "DAForeground"
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(host)
	var dir: String = nation_dir(biome)
	if dir == "":
		dir = "sylve_wk"
	var vs: Vector2 = Vector2(1920, 864)
	# [image, ancre (fraction de l'écran), hauteur (fraction), miroir, suspendu en haut]
	var spots: Array = [[dir + "/sapin", Vector2(0.95, 1.12), 0.66, false, false], [dir + "/buisson", Vector2(0.05, 1.06), 0.30, false, false]]
	for sp: Array in spots:
		var tex: Texture2D = decor_texture(String(sp[0]))
		if tex == null:
			tex = decor_texture("sylve/" + String(sp[0]).get_file())
		if tex == null:
			continue
		var tr := TextureRect.new()
		tr.texture = tex
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.flip_h = bool(sp[3])
		var h: float = vs.y * float(sp[2])
		var w: float = h * float(tex.get_width()) / float(tex.get_height())
		tr.size = Vector2(w, h)
		tr.anchor_left = (sp[1] as Vector2).x
		tr.anchor_right = (sp[1] as Vector2).x
		tr.anchor_top = (sp[1] as Vector2).y
		tr.anchor_bottom = (sp[1] as Vector2).y
		tr.offset_left = -w * 0.5
		tr.offset_right = w * 0.5
		tr.offset_top = -h
		tr.offset_bottom = 0.0
		if bool(sp[4]):
			# feuillage qui pend du haut de l'écran : on n'en voit que le bas
			tr.flip_v = true
			tr.offset_top = -h * 0.55
			tr.offset_bottom = h * 0.45
		tr.modulate = Color(0.08, 0.11, 0.09, 0.94)
		host.add_child(tr)
	_da_weather(host, biome)


## V573 : météo propre à chaque Nation (exploration et combat), en particules 2D légères.
##   Forêt : feuilles · Cimes : neige · Brasier : braises qui montent et cendres · Marées : pluie fine
##   Brumes : nappes de brume au sol · Sables / Arènes : poussière qui file · Vents : rafales et plumes
##   Cristaux : éclats qui scintillent · Ombres : volutes violettes · Rouages : étincelles et vapeur
##   Aimants : arcs bleus · Donjon : poussière qui flotte
static func _soft_dot(w: int, h: int, hard: float = 1.0) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var e: float = pow((float(x) - (w - 1) * 0.5) / (w * 0.5), 2.0) + pow((float(y) - (h - 1) * 0.5) / (h * 0.5), 2.0)
			var a: float = clampf(1.0 - e, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a if hard < 1.0 else (1.0 if e < 1.0 else 0.0)))
	return ImageTexture.create_from_image(img)


static func _da_particles(host: Control, tex: Texture2D, amount: int, life: float, pos: Vector2, ext: Vector2, dir: Vector2,
		spread: float, vmin: float, vmax: float, grav: Vector2, smin: float, smax: float, c0: Color, c1: Color, spin: float = 0.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = ext
	p.position = pos
	p.direction = dir
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.angular_velocity_min = -spin
	p.angular_velocity_max = spin
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 0.85, 1.0])
	gr.colors = PackedColorArray([Color(c0, 0.0), c0, c1, Color(c1, 0.0)])
	p.color_ramp = gr
	host.add_child(p)
	return p


static func _da_weather(host: Control, biome: String) -> void:
	if GfxQuality.low():
		return
	var dot: Texture2D = _soft_dot(12, 12, 0.0)
	var top := Vector2(900, -30)
	var wide := Vector2(1100, 10)
	match biome:
		"Forêt", "Brumes":
			if biome == "Forêt":
				_da_particles(host, _soft_dot(10, 6), 18, 14.0, top, wide, Vector2(0.35, 1), 25.0, 30.0, 55.0, Vector2(6, 14), 0.9, 1.6,
					Color(0.86, 0.62, 0.22, 0.85), Color(0.55, 0.70, 0.25, 0.8), 90.0)
			else:
				# nappes de brume qui glissent au ras du sol
				_da_particles(host, _soft_dot(96, 48, 0.0), 14, 22.0, Vector2(960, 700), Vector2(1200, 220), Vector2(1, 0), 8.0, 12.0, 26.0, Vector2.ZERO, 4.0, 7.0,
					Color(0.86, 0.90, 0.88, 0.30), Color(0.80, 0.84, 0.84, 0.22))
				_da_particles(host, dot, 10, 6.0, Vector2(960, 600), Vector2(1000, 300), Vector2(0, -1), 60.0, 4.0, 10.0, Vector2.ZERO, 0.4, 0.8,
					Color(0.85, 1.0, 0.55, 0.0), Color(0.85, 1.0, 0.55, 0.7))     # lucioles
		"Montagne":
			_da_particles(host, dot, 90, 12.0, top, wide, Vector2(0.2, 1), 20.0, 40.0, 80.0, Vector2(4, 10), 0.6, 1.6,
				Color(1, 1, 1, 0.95), Color(0.92, 0.96, 1.0, 0.8))
		"Brasier":
			_da_particles(host, dot, 40, 6.0, Vector2(960, 900), Vector2(1100, 10), Vector2(0.1, -1), 30.0, 50.0, 110.0, Vector2(8, -6), 0.5, 1.2,
				Color(1.0, 0.75, 0.25, 1.0), Color(1.0, 0.30, 0.05, 0.8))
			_da_particles(host, dot, 24, 12.0, top, wide, Vector2(0.3, 1), 30.0, 20.0, 40.0, Vector2(4, 8), 0.7, 1.4,
				Color(0.55, 0.52, 0.50, 0.8), Color(0.35, 0.33, 0.32, 0.6))
		"Marées":
			_da_particles(host, _soft_dot(4, 34, 0.0), 260, 1.6, Vector2(900, -40), Vector2(1200, 10), Vector2(-0.25, 1), 3.0, 700.0, 900.0, Vector2.ZERO, 1.0, 1.4,
				Color(0.85, 0.92, 1.0, 0.60), Color(0.85, 0.92, 1.0, 0.45))
		"Désert", "Arènes":
			_da_particles(host, dot, 130, 5.0, Vector2(-40, 540), Vector2(10, 500), Vector2(1, -0.05), 10.0, 260.0, 420.0, Vector2(0, 6), 0.6, 1.5,
				Color(0.96, 0.82, 0.58, 0.75), Color(0.88, 0.68, 0.42, 0.5))
		"Vents":
			_da_particles(host, _soft_dot(4, 34, 0.0), 60, 2.2, Vector2(-40, 450), Vector2(10, 450), Vector2(1, 0.05), 6.0, 600.0, 900.0, Vector2.ZERO, 1.4, 2.6,
				Color(1, 1, 1, 0.50), Color(1, 1, 1, 0.25))
			_da_particles(host, _soft_dot(10, 6), 8, 8.0, Vector2(-40, 450), Vector2(10, 400), Vector2(1, -0.1), 20.0, 160.0, 260.0, Vector2(0, 20), 0.9, 1.4,
				Color(0.96, 0.96, 0.90, 0.9), Color(0.90, 0.90, 0.85, 0.7), 180.0)
		"Cristaux":
			_da_particles(host, dot, 30, 4.0, Vector2(960, 480), Vector2(1100, 480), Vector2(0, -1), 180.0, 3.0, 10.0, Vector2.ZERO, 0.5, 1.1,
				Color(0.70, 0.90, 1.0, 0.0), Color(0.85, 0.75, 1.0, 1.0))
		"Ombres":
			_da_particles(host, _soft_dot(96, 48, 0.0), 10, 14.0, Vector2(960, 800), Vector2(1100, 150), Vector2(0.2, -1), 30.0, 10.0, 24.0, Vector2.ZERO, 1.5, 3.0,
				Color(0.45, 0.25, 0.65, 0.28), Color(0.20, 0.10, 0.30, 0.18))
		"Rouages", "Aimants":
			var cc: Color = Color(1.0, 0.75, 0.30) if biome == "Rouages" else Color(0.55, 0.80, 1.0)
			_da_particles(host, dot, 60, 2.0, Vector2(960, 700), Vector2(1100, 300), Vector2(0, -1), 70.0, 60.0, 140.0, Vector2(0, 160), 0.4, 0.9,
				Color(cc, 1.0), Color(cc, 0.6))
			if biome == "Rouages":
				_da_particles(host, _soft_dot(96, 48, 0.0), 8, 10.0, Vector2(960, 860), Vector2(1100, 40), Vector2(0, -1), 20.0, 18.0, 36.0, Vector2.ZERO, 1.5, 3.0,
					Color(0.95, 0.95, 0.95, 0.26), Color(0.95, 0.95, 0.95, 0.0))
		"Donjon":
			_da_particles(host, dot, 30, 10.0, Vector2(960, 480), Vector2(1100, 480), Vector2(0.1, 0.2), 180.0, 4.0, 10.0, Vector2.ZERO, 0.4, 0.9,
				Color(0.95, 0.88, 0.70, 0.0), Color(0.95, 0.88, 0.70, 0.6))


## Atlas des tuiles (cases de 256 × 128) avec mipmaps. Une tuile absente laisse sa case vert sombre.
static func _ground_atlas(names: Array[String]) -> Dictionary:
	var key: String = ",".join(names)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var cols: int = 4
	var rows: int = int(ceil(float(names.size()) / float(cols)))
	var tw: int = 256
	var th: int = 128
	var atlas := Image.create(cols * tw, rows * th, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0.24, 0.36, 0.17))
	for i: int in range(names.size()):
		var img: Image = _image(TILE_DIR + names[i] + ".png")
		if img == null:
			continue
		if img.get_width() != tw or img.get_height() != th:
			img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		atlas.blend_rect(img, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	atlas.generate_mipmaps()
	var out: Dictionary = {"tex": ImageTexture.create_from_image(atlas), "cols": cols, "rows": rows}
	_tex_cache[key] = out
	return out


## Image RGBA8 d'une ressource (décompressée au besoin) ; null si absente.
static func _image(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


# ═══════════════════════════════════════════════════════════════════════
#  Décor : sprites illustrés en cartes verticales (MultiMesh par image)
# ═══════════════════════════════════════════════════════════════════════

## Chemin d'un sprite de décor : « dossier/rôle » (ex. « brasier/arbre »), ou un nom seul = la Sylve.
static func decor_path(name: String) -> String:
	var base: String = DECOR_ROOT + (name if name.contains("/") else "sylve/" + name)
	# éléments « façon Wakfu » enregistrés en WebP (dépôt léger), les plus anciens en PNG
	return base + ".webp" if ResourceLoader.exists(base + ".webp") else base + ".png"


## Images possibles d'une famille de décor dans un biome : [[image, largeur], …]. Éléments de la nation du
## biome (la Forêt y ajoute la Sylve) ; repli sur la Sylve s'il n'y a rien.
static func decor_choices(biome: String, fam: String) -> Array:
	var key: String = biome + "|" + fam
	if _choice_cache.has(key):
		return _choice_cache[key]
	var out: Array = []
	var nat: String = nation_dir(biome)
	if nat != "":
		for role: String in (NATION_FAMILY.get(fam, []) as Array):
			var name: String = role if role.contains("/") else nat + "/" + role
			if ResourceLoader.exists(decor_path(name)) and not DECOR_BANNED.has(name):
				out.append([name, float(ROLE_WIDTH.get(role, 2.0))])
	if (biome == "Forêt" and not nat.ends_with("_wk")) or nat == "" or out.is_empty():
		out.append_array(DECOR.get(fam, []) as Array)
	if out.is_empty():
		out = DECOR["grass"]
	_choice_cache[key] = out
	return out


## La Nation du biome a-t-elle au moins un élément de cette famille (sans repli sur la Sylve) ?
static func nation_has(biome: String, fam: String) -> bool:
	var nat: String = nation_dir(biome)
	if nat == "":
		return false
	for role: String in (NATION_FAMILY.get(fam, []) as Array):
		if ResourceLoader.exists(decor_path(role if role.contains("/") else nat + "/" + role)):
			return true
	return false


## Texture d'un sprite de décor, avec mipmaps (sinon scintillement une fois réduit par la caméra).
## Décalage au sol équivalent, vu de la caméra, d'un vecteur de l'espace : le point (v) et le point du sol
## (ground_shift(v)) tombent au même endroit de l'écran (vue orthographique, tangage 30°, lacet 45°).
static func ground_shift(v: Vector3) -> Vector3:
	var fwd := Vector3(-0.6124, -0.5, -0.6124)
	return v - fwd * (v.y / fwd.y)


## V564 : points de contact au sol d'un sprite de décor, en coordonnées locales de sa carte (x ∈ [-0,5 ; 0,5] depuis
## le milieu, y ∈ [0 ; 1] depuis le bas) : bas de la silhouette en cinq points répartis sur sa largeur opaque.
## {"pts": [Vector2…], "lift": hauteur max d'un point de contact au-dessus du bas de l'image (0 à 1)}.
## Un objet couché en biais (tronc, planches, charrette…) touche le sol bien au-dessus du bas de son image :
## son ombre doit suivre ces points, sinon il semble flotter au-dessus de sa propre ombre.
static func sprite_contacts(name: String) -> Dictionary:
	var key: String = "contact:" + name
	if _tex_cache.has(key):
		return _tex_cache[key]
	var info: Dictionary = {"pts": [Vector2(0, 0)], "lift": 0.0}
	var img: Image = _image(decor_path(name))
	if img != null:
		if img.is_compressed():
			img.decompress()
		var w: int = img.get_width()
		var h: int = img.get_height()
		var x0: int = w
		var x1: int = -1
		var stepx: int = maxi(1, w / 120)
		for x: int in range(0, w, stepx):
			for y: int in range(h - 1, -1, -maxi(1, h / 200)):
				if img.get_pixel(x, y).a > 0.35:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					break
		if x1 > x0:
			var pts: Array = []
			var lift: float = 0.0
			for f: float in [0.08, 0.3, 0.5, 0.7, 0.92]:
				var cx: int = int(lerpf(float(x0), float(x1), f))
				var low: int = -1
				for dx: int in [0, -2, 2, -4, 4]:
					var xx: int = clampi(cx + dx, 0, w - 1)
					for y2: int in range(h - 1, -1, -1):
						if img.get_pixel(xx, y2).a > 0.35:
							low = maxi(low, y2)
							break
				if low < 0:
					continue
				var v: float = 1.0 - float(low + 1) / float(h)
				pts.append(Vector2(float(cx) / float(w) - 0.5, v))
				lift = maxf(lift, v)
			if not pts.is_empty():
				info = {"pts": pts, "lift": lift}
	_tex_cache[key] = info
	return info


## Milieux des deux rangées de pilotis au niveau de l'eau, en UV.
const DOCK_ANCHORS := {
	"sylve_wk/eau_ponton": [Vector2(0.33, 0.86), Vector2(0.68, 0.56)],
	"brasier_wk/eau_ponton": [Vector2(0.27, 0.83), Vector2(0.74, 0.54)],
	"sylve_wk/eau_quai": [Vector2(0.18, 0.94), Vector2(0.88, 0.57)],
	"brasier_wk/eau_quai": [Vector2(0.16, 0.89), Vector2(0.84, 0.53)],
}


## Projette les appuis sur les centres des deux berges. Le miroir change aussi
## le signe du décalage en profondeur. Les montants restent verticaux.
static func _deck_transform(key: String, dir: String, center: Vector3, aspect: float, length_cells: float = BRIDGE_LEN) -> Transform3D:
	var left: Vector2
	var right: Vector2
	if DOCK_ANCHORS.has(key):
		left = DOCK_ANCHORS[key][0]
		right = DOCK_ANCHORS[key][1]
	elif DECK_ANCHORS.has(key):
		left = DECK_ANCHORS[key][0]
		right = DECK_ANCHORS[key][1]
	else:
		var ax := sprite_axis(key)
		var mid := Vector2(float(ax["cx"]) / float(ax["w"]), float(ax["cy"]) / float(ax["h"]))
		var half := Vector2.from_angle(-deg_to_rad(float(ax["ang"]))) * float(ax["ext"]) * 0.5
		half /= Vector2(float(ax["w"]), float(ax["h"]))
		left = mid - half
		right = mid + half
	var delta := right - left
	var flip := 1.0 if (delta.y >= 0.0) == (dir == "x") else -1.0
	var span := maxf(delta.x, 0.01)
	var width := length_cells * Adv3DWorld.CELL * cos(CAM_YAW) / span
	var height := width * aspect
	# À 30° de plongée, 1 m de profondeur se projette sur 0,5 m à l’écran.
	var depth := (1.0 if dir == "x" else -1.0) * width * flip - sqrt(3.0) * height * delta.y / span
	var basis := Basis(Vector3.UP, CAM_YAW) * Basis(Vector3(width * flip, 0.0, depth), Vector3.UP * height, Vector3.BACK)
	var uv := (left + right) * 0.5
	return Transform3D(basis, center - ground_shift(basis * Vector3(uv.x - 0.5, 1.0 - uv.y, 0.0)))


static func sprite_axis_deg(name: String) -> float:
	return float(sprite_axis(name)["ang"])


## Silhouette d'un sprite : {ang (axe long, degrés), ext (longueur le long de l'axe, px), cx, cy (barycentre, px),
## w, h (taille de l'image, px)}.
static func sprite_axis(name: String) -> Dictionary:
	var key: String = "axis:" + name
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img: Image = _image(decor_path(name))
	var ang: float = 20.0
	var info: Dictionary = {"ang": 20.0, "ext": 100.0, "cx": 50.0, "cy": 50.0, "w": 100.0, "h": 100.0}
	if img != null:
		info["w"] = float(img.get_width())
		info["h"] = float(img.get_height())
		info["cx"] = info["w"] * 0.5
		info["cy"] = info["h"] * 0.5
		info["ext"] = info["w"]
		if img.is_compressed():
			img.decompress()
		var step: int = maxi(1, img.get_width() / 160)
		var n: float = 0.0
		var sx: float = 0.0
		var sy: float = 0.0
		var pts: PackedVector2Array = []
		for y: int in range(0, img.get_height(), step):
			for x: int in range(0, img.get_width(), step):
				if img.get_pixel(x, y).a > 0.16:
					pts.append(Vector2(x, -y))
					sx += x
					sy -= y
					n += 1.0
		if n > 10.0:
			var m := Vector2(sx / n, sy / n)
			var cxx: float = 0.0
			var cyy: float = 0.0
			var cxy: float = 0.0
			for pt: Vector2 in pts:
				var d: Vector2 = pt - m
				cxx += d.x * d.x
				cyy += d.y * d.y
				cxy += d.x * d.y
			ang = rad_to_deg(0.5 * atan2(2.0 * cxy, cxx - cyy))
			var dir := Vector2(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)))
			var proj: PackedFloat32Array = []
			for pt2: Vector2 in pts:
				proj.append((pt2 - m).dot(dir))
			proj.sort()
			var lo: float = proj[int(proj.size() * 0.01)]
			var hi: float = proj[int(proj.size() * 0.99) - 1]
			info["ang"] = ang
			info["ext"] = maxf(1.0, hi - lo)
			info["cx"] = m.x
			info["cy"] = -m.y
	_tex_cache[key] = info
	return info


static func decor_texture(name: String) -> Texture2D:
	var key: String = "decor:" + name
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img: Image = _image(decor_path(name))
	var tex: Texture2D = null
	if img != null:
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## Position sur un pont : -1 hors pont, sinon hauteur du tablier (m) au point p (0 aux extrémités, bombé au
## milieu). Le tablier couvre ses 2 cases d'eau et déborde d'une demi-case sur chaque berge.
static func bridge_lift(t: Dictionary, p: Vector3) -> float:
	var cs: float = Adv3DWorld.CELL
	for b: Dictionary in (t.get("bridges", []) as Array):
		var ctr := Vector2.ZERO
		for bc: Vector2i in b["cells"]:
			ctr += (Vector2(bc) + Vector2(0.5, 0.5)) * cs
		ctr /= float((b["cells"] as Array).size())
		var axis := Vector2(1.0, 0.0) if String(b["dir"]) == "x" else Vector2(0.0, 1.0)
		var d := Vector2(p.x, p.z) - ctr
		var along: float = d.dot(axis)
		var perp: float = absf(d.dot(Vector2(-axis.y, axis.x)))
		var half: float = cs * BRIDGE_LEN * 0.5
		# Les poteaux dépassent les appuis. Avancer le héros dans le tampon de
		# profondeur avant qu’il ne disparaisse derrière la première rambarde.
		if absf(along) <= half + 0.65 and perp <= cs * 0.5:
			return BRIDGE_DECK_H * cos(clampf(along / half, -1.0, 1.0) * PI * 0.5)
	return -1.0


## Rayon vers la caméra iso (lacet 45°, tangage 30°) : avancer un point du long de ce rayon ne change
## rien à sa projection (caméra orthographique), seulement à sa profondeur.
const TOWARD_CAM := Vector3(0.6124, 0.5, 0.6124)
## Marge (m) devant le plan du tablier une fois le héros avancé.
const DECK_FRONT_MARGIN := 0.35


## Mémorise le plan (vertical) de l'image d'un pont, orienté vers la caméra : le héros qui traverse
## côté opposé à la caméra passe derrière l'image (il disparaît à l'entrée et à la sortie du pont).
static func _store_bridge_plane(t: Dictionary, e: Array, deck: Transform3D) -> void:
	var n: Vector3 = deck.basis.x.cross(Vector3.UP).normalized()
	if n.dot(TOWARD_CAM) < 0.0:
		n = -n
	for b: Dictionary in (t.get("bridges", []) as Array):
		var ctr: Vector2 = b["ctr"]
		if absf(ctr.x - float(e[1])) < 0.01 and absf(ctr.y - float(e[2])) < 0.01:
			b["plane_n"] = n
			b["plane_o"] = deck.origin
			# L'image déborde des appuis (rampes, poteaux) et son ombre portée s'étend
			# encore plus loin : on mesure de combien elle dépasse le tablier le long
			# de son axe pour couvrir les approches, pas seulement le tablier.
			var axis := Vector2(1.0, 0.0) if String(b["dir"]) == "x" else Vector2(0.0, 1.0)
			var half: float = Adv3DWorld.CELL * BRIDGE_LEN * 0.5
			var reach: float = 0.65
			for local: Vector3 in [Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, 0.0),
					Vector3(-0.5, 1.0, 0.0), Vector3(0.5, 1.0, 0.0)]:
				var q: Vector3 = deck * local
				var g: Vector2 = Vector2(q.x, q.z) - Vector2(TOWARD_CAM.x, TOWARD_CAM.z) * (q.y / TOWARD_CAM.y)
				reach = maxf(reach, absf((g - ctr).dot(axis)) - half)
			b["shadow_reach"] = reach
			return


## Déficit de profondeur (m vers la caméra) pour passer devant l'image du pont au point p : 0 si le
## héros est déjà devant le plan du tablier (ou hors d'un pont). Avancer ses vertices du long du
## rayon ( AdvIsoActor.set_front_bias ) laisse sa projection inchangée et le rend visible sur tout
## le tablier, extrémités comprises.
static func deck_cam_shift(t: Dictionary, p: Vector3) -> float:
	var cs: float = Adv3DWorld.CELL
	var shift: float = 0.0
	for b: Dictionary in (t.get("bridges", []) as Array):
		var n: Vector3 = b.get("plane_n", Vector3.ZERO)
		if n == Vector3.ZERO:
			continue
		var axis := Vector2(1.0, 0.0) if String(b["dir"]) == "x" else Vector2(0.0, 1.0)
		var d := Vector2(p.x, p.z) - (b["ctr"] as Vector2)
		var along: float = d.dot(axis)
		var perp: float = absf(d.dot(Vector2(-axis.y, axis.x)))
		var half: float = cs * BRIDGE_LEN * 0.5
		if absf(along) > half + float(b.get("shadow_reach", 0.65)) or perp > cs * 0.5:
			continue
		var s: float = n.dot(p - (b["plane_o"] as Vector3))
		shift = maxf(shift, (DECK_FRONT_MARGIN - s) / n.dot(TOWARD_CAM))
	return maxf(shift, 0.0)


## Liste des décors à poser : [famille, x, z, échelle] — obstacles du terrain, décor de sol, herbes
## semées, pourtour forestier. Séparé de la construction pour être testable sans rendu.
static func decor_list(t: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var size: Vector2i = t["size"]
	var obstacles: Dictionary = t["obstacles"]
	var ground: Dictionary = t["decor"]
	var paths: Dictionary = t["paths"]
	var keep_clear: Dictionary = t.get("bridge_clear", {}).duplicate()
	for p: Vector2i in (t["pois"] as Array):
		keep_clear[p] = true
	for g: Vector2i in (t["gates"] as Array):
		keep_clear[g] = true
	keep_clear[t["start"]] = true
	# Trouée devant chaque porte : la caméra regarde depuis +x +z, la lisière cacherait l'arche.
	var gate_gap: Dictionary = {}
	for g2: Vector2i in (t["gates"] as Array):
		for dy: int in range(-GATE_GAP, GATE_GAP + 1):
			for dx: int in range(-GATE_GAP, GATE_GAP + 1):
				gate_gap[g2 + Vector2i(dx, dy)] = true
	var hamlet: Dictionary = hamlet_cells(t)
	var layout: Dictionary = settlement_plan(t)
	var district: Dictionary = layout.get("area", {})
	var fields: Dictionary = layout.get("fields", {})
	var meadows: Dictionary = layout.get("meadow", {})
	var public_space: Dictionary = layout.get("plaza", {})
	var acc: bool = nation_has(String(t["biome"]), "acc")
	var water: Dictionary = t.get("water", {})
	var cs: float = Adv3DWorld.CELL
	var shore: Dictionary = _water_decor(t, rng, out, keep_clear)
	var mesa: Dictionary = mesa_cells(t, hamlet, shore)
	var has_bloc: bool = nation_has(String(t["biome"]), "bloc")
	var zone_salt: int = absi(hash(String(t["biome"]))) % 97
	# distance (en cases, 1 à 3) des cases hors zone au bord de la zone
	var border: Dictionary = {}
	if has_bloc:
		var front: Array[Vector2i] = []
		for by: int in range(-RING, size.y + RING):
			for bx: int in range(-RING, size.x + RING):
				var bc := Vector2i(bx, by)
				if in_zone(t, bc):
					front.append(bc)
		for dist: int in range(1, 4):
			var nxt: Array[Vector2i] = []
			for fc: Vector2i in front:
				for dn2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Vector2i = fc + dn2
					if not border.has(nc) and not in_zone(t, nc):
						border[nc] = dist
						nxt.append(nc)
			front = nxt
	var low_ok: bool = nation_has(String(t["biome"]), "lowobs")
	_gates_decor(t, out)
	if layout.is_empty():
		_plaza_decor(t, rng, out, hamlet)
	_fort_decor(t, out)
	if layout.is_empty():
		_marche_decor(t, rng, out, hamlet)
	_village_lanterns(t, rng, out)   # P7.1 : lanternes le long des sentiers des villages
	for cy: int in range(-RING, size.y + RING):
		for cx: int in range(-RING, size.x + RING):
			var c := Vector2i(cx, cy)
			var ctr := Vector2((float(cx) + 0.5) * cs, (float(cy) + 0.5) * cs)
			if water.has(c):
				continue
			if not in_zone(t, c):
				var hv: String = String(hamlet.get(c, ""))
				if hv == "skip":
					continue
				if hv.begins_with("site#"):
					out.append([hv, (float(cx) + 1.94) * cs, (float(cy) + 1.94) * cs, 1.0])
					continue
				if hv.begins_with("fete#"):
					_fete(out, cx, cy, rng)
					continue
				if gate_gap.has(c):
					if rng.randf() < 0.5:
						out.append(["grass", ctr.x + rng.randf_range(-1.2, 1.2), ctr.y + rng.randf_range(-1.2, 1.2), rng.randf_range(0.6, 0.85)])
					continue
				# Pourtour en falaises (relief) : par tronçons, le bord de la zone monte d'un étage puis de deux, avec
				# la forêt au sommet — la carte paraît posée dans un creux de plateaux.
				var bd: int = int(border.get(c, 99))
				if has_bloc and bd <= 3 and absi(hash(Vector2i(floori(cx / 6.0), floori(cy / 6.0)) + Vector2i(7, 3) * zone_salt)) % 100 < BORDER_CLIFF_PCT \
						and _cliff_supported(border, c):
					var lv: int = 1 if bd <= 1 else 2
					var rk2: int = absi(hash(c)) % 4
					for st2: int in range(lv):
						out.append(["bloc#%d" % ((rk2 + st2) % 4), (float(cx) + 1.0) * cs, (float(cy) + 1.0) * cs, 1.0, float(st2)])
					if bd >= 2 or rng.randf() < 0.4:
						out.append([["tree", "pine", "tree", "bush"][rng.randi_range(0, 3)], ctr.x + rng.randf_range(-0.4, 0.4), ctr.y + rng.randf_range(-0.4, 0.4), rng.randf_range(0.85, 1.05), float(lv)])
					continue
				# Pourtour et vides : forêt serrée (2 arbres par case, quelques rochers et buissons).
				for k: int in range(2):
					var fam: String = ["tree", "tree", "pine", "tree", "pine", "bush", "rock"][rng.randi_range(0, 6)]
					var j := Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9))
					out.append([fam, ctr.x + j.x, ctr.y + j.y, rng.randf_range(0.9, 1.15)])
				continue
			if obstacles.has(c):
				var fam2: String = String(hamlet.get(c, OBSTACLE_FAMILY.get(String(obstacles[c]), "tree")))
				# Les obstacles non bâtis du quartier restent visibles, mais bas.
				if district.has(c) and not hamlet.has(c):
					fam2 = "bush" if absi(hash(c)) % 3 != 0 else "rock"
				if fam2 == "skip":
					continue
				if fam2.begins_with("fete#"):
					_fete(out, cx, cy, rng)
					continue
				var lvl: int = int(mesa.get(c, 0))
				if lvl > 0:
					# Plateau rocheux : la case est un bloc de falaise de la Nation (pied à l'angle avant de la case),
					# deux étages au cœur du massif ; parfois un arbre ou un buisson au sommet.
					var rk: int = absi(hash(c)) % 4
					for st: int in range(lvl):
						out.append(["bloc#%d" % ((rk + st) % 4), (float(cx) + 1.0) * cs, (float(cy) + 1.0) * cs, 1.0, float(st)])
					if rng.randf() < 0.3:
						out.append([["tree", "bush", "pine"][rng.randi_range(0, 2)], ctr.x + rng.randf_range(-0.3, 0.3), ctr.y + rng.randf_range(-0.3, 0.3), rng.randf_range(0.7, 0.85), float(lvl)])
					continue
				if shore.has(c) and not hamlet.has(c):
					fam2 = String(shore[c])
				elif low_ok and not district.has(c) and not hamlet.has(c) and _isolated(obstacles, c) and _near_poi(t, c, LOWOBS_RADIUS):
					fam2 = "lowobs"
				if fam2.begins_with("grand") or fam2.begins_with("site#"):
					# bloc 2 × 2 : le pied de la carte (pointe avant du parvis) à l'angle avant du bloc
					out.append([fam2, (float(cx) + 1.94) * cs, (float(cy) + 1.94) * cs, 1.0])
					continue
				if district.has(c):
					out.append([fam2, ctr.x, ctr.y, 0.94 if fam2.begins_with("building") else 0.85])
					_etabli_si_atelier(t, fam2, acc, ctr, rng, out)
					continue
				out.append([fam2, ctr.x + rng.randf_range(-0.25, 0.25), ctr.y + rng.randf_range(-0.25, 0.25), rng.randf_range(1.0, 1.15) if fam2 == "lowobs" else rng.randf_range(0.92, 1.08)])
				# Bâtisses de hameau : un petit objet de village à leur pied (caisses, banc, linge…).
				if fam2.begins_with("building") and acc and rng.randf() < 0.7:
					out.append(["acc", ctr.x + rng.randf_range(0.5, 1.2) * (1.0 if rng.randf() < 0.5 else -0.3), ctr.y + rng.randf_range(0.7, 1.2), rng.randf_range(0.85, 1.0)])
				_etabli_si_atelier(t, fam2, acc, ctr, rng, out)
				# Les obstacles se garnissent d'un buisson ou d'une touffe à leur pied.
				if rng.randf() < 0.45:
					out.append([["grass", "flowers", "bush"][rng.randi_range(0, 2)], ctr.x + rng.randf_range(-1.1, 1.1), ctr.y + rng.randf_range(0.4, 1.1), rng.randf_range(0.7, 0.9)])
				continue
			if keep_clear.has(c) or fields.has(c) or public_space.has(c) or layout.get("roads", {}).has(c):
				continue
			if meadows.has(c):
				if absi(hash(c)) % 5 == 0:
					out.append(["flowers", ctr.x, ctr.y, 0.55])
				continue
			if ground.has(c):
				var fam3: String = String(GROUND_FAMILY.get(String(ground[c]), "grass"))
				out.append([fam3, ctr.x + rng.randf_range(-0.8, 0.8), ctr.y + rng.randf_range(-0.8, 0.8), rng.randf_range(0.85, 1.1)])
			# Lisière des sentiers : touffes et petites pierres qui mordent sur le bord.
			if not paths.has(c):
				for dn: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if paths.has(c + dn) and rng.randf() < 0.45:
						var edge := Vector2(dn) * cs * 0.45
						var efam: String = ["grass", "grass", "flowers", "grass"][rng.randi_range(0, 3)]
						var ex: float = ctr.x + edge.x + rng.randf_range(-0.6, 0.6)
						var ey: float = ctr.y + edge.y + rng.randf_range(-0.6, 0.6)
						if keep_clear.has(Vector2i(floori(ex / cs), floori(ey / cs))):
							continue
						out.append([efam, ex, ey, rng.randf_range(0.35, 0.55)])
			# Semis d'herbes hors sentiers : densité « Wakfu » sans bloquer le passage.
			if not paths.has(c) and rng.randf() < 0.55:
				var n: int = rng.randi_range(1, 2)
				for k2: int in range(n):
					out.append([["grass", "grass", "flowers", "grass", "mushrooms"][rng.randi_range(0, 4)],
						ctr.x + rng.randf_range(-1.3, 1.3), ctr.y + rng.randf_range(-1.3, 1.3), rng.randf_range(0.6, 0.85)])
	return out


## Rives et ouvrages d'eau : ponts (carte orientée selon la traversée), roseaux et rochers au bord, ponton et
## barque sur le lac, quai et navire si un lieu est proche. Rend {case d'obstacle au bord de l'eau -> « rive »}
## (lavoir, cabane de pêcheur, séchoir, phare… à la place de l'arbre). Familles orientées : « nom:x|y ».
static func _water_decor(t: Dictionary, rng: RandomNumberGenerator, out: Array, keep_clear: Dictionary) -> Dictionary:
	var shore: Dictionary = {}
	var water: Dictionary = t.get("water", {})
	if water.is_empty():
		return shore
	var cs: float = Adv3DWorld.CELL
	var obstacles: Dictionary = t["obstacles"]
	var paths: Dictionary = t["paths"]
	var bridge_cells: Dictionary = {}
	var lanes: Dictionary = {}
	for b: Dictionary in (t.get("bridges", []) as Array):
		var ctr := Vector2.ZERO
		for bc: Vector2i in b["cells"]:
			ctr += (Vector2(bc) + Vector2(0.5, 0.5)) * cs
			bridge_cells[bc] = true
			# passage praticable : une bande au milieu de la case, le long de la traversée (x : bande en z fixe)
			lanes[bc] = Vector2(1.0 if String(b["dir"]) == "x" else 0.0,
				(float(bc.y) + 0.5) * cs if String(b["dir"]) == "x" else (float(bc.x) + 0.5) * cs)
		ctr /= float((b["cells"] as Array).size())
		b["ctr"] = ctr
		out.append(["bridge:" + String(b["dir"]), ctr.x + BRIDGE_FOOT, ctr.y + BRIDGE_FOOT, 1.0])
	t["bridge_lanes"] = lanes
	# Chute d'eau (ou de lave) là où la rivière sort du bord de la carte : elle descend d'un plateau hors carte.
	if String(t["biome"]) in LANDMARKS:
		# Une case d’eau est un vide de navigation. On vérifie le lit réel,
		# sur les deux colonnes depuis le bord nord ou ouest.
		for wc: Vector2i in water:
			if wc.x != 0 and wc.y != 0:
				continue
			var flow := Vector2i.RIGHT if wc.x == 0 else Vector2i.DOWN
			var across := Vector2i(flow.y, flow.x)
			if not water.has(wc + across) or not water.has(wc + flow) or not water.has(wc + flow + across):
				continue
			var mouth := (Vector2(wc) + Vector2(0.5, 0.5) + Vector2(across) * 0.5) * cs
			out.append(["chute", mouth.x, mouth.y, 1.37])
			break
	t["bridge_lane_half"] = BRIDGE_LANE_HALF
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var size: Vector2i = t["size"]
	# eau profonde : cases entourées d'eau (le lac et les coudes larges)
	var deep: Dictionary = {}
	for c: Vector2i in water.keys():
		var full: bool = true
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				full = full and water.has(c + Vector2i(dx, dy))
		if full:
			deep[c] = true
	# rives jouables qui donnent sur l'eau profonde (à 2 cases) : ponton, quai
	var banks: Array = []
	var docks: Dictionary = {}
	t["dock_cells"] = docks
	for y: int in range(size.y):
		for x: int in range(size.x):
			var c2 := Vector2i(x, y)
			if not in_zone(t, c2) or obstacles.has(c2) or keep_clear.has(c2) or bridge_cells.has(c2) or water.has(c2):
				continue
			for d: Vector2i in dirs:
				if water.has(c2 + d) and deep.has(c2 + d * 2):
					banks.append([c2, d])
					break
	var pois: Array = t["pois"]
	var used: Array = []
	if not banks.is_empty():
		# ponton + barque : la rive la plus proche d'un sentier
		var best: Array = banks[0]
		var bd: float = 1e9
		for bk: Array in banks:
			var score: float = 99.0
			for pc: Vector2i in paths.keys():
				score = minf(score, Vector2(pc).distance_to(Vector2(bk[0])))
			if score < bd:
				bd = score
				best = bk
		var bc0: Vector2i = best[0]
		var dd: Vector2i = best[1]
		docks[bc0] = true
		keep_clear[bc0] = true
		# Une paire de pieds sur la berge, l’autre dans la première case d’eau.
		var pp := (Vector2(bc0) + Vector2(0.5, 0.5) + Vector2(dd) * 0.65) * cs
		out.append(["ponton:" + ("x" if dd.x != 0 else "y"), pp.x, pp.y, 1.0])
		var bt := (Vector2(bc0) + Vector2(0.5, 0.5) + Vector2(dd) * 1.9 + Vector2(dd.y, dd.x) * 0.9) * cs
		out.append(["boat", bt.x, bt.y, 1.0])
		used.append(bc0)
		# quai + navire si un lieu est à moins de 9 cases d'une autre rive
		for bk2: Array in banks:
			var c3: Vector2i = bk2[0]
			if Vector2(c3).distance_to(Vector2(bc0)) < 5.0:
				continue
			var near: bool = false
			for p: Vector2i in pois:
				near = near or Vector2(p).distance_to(Vector2(c3)) < 9.0
			if near:
				var d3: Vector2i = bk2[1]
				docks[c3] = true
				keep_clear[c3] = true
				var qp := (Vector2(c3) + Vector2(0.5, 0.5) + Vector2(d3) * 0.55) * cs
				out.append(["quai:" + ("x" if d3.x != 0 else "y"), qp.x, qp.y, 1.0])
				var np := (Vector2(c3) + Vector2(0.5, 0.5) + Vector2(d3) * 2.6) * cs
				out.append(["navire", np.x, np.y, 1.0])
				used.append(c3)
				break
	# obstacles au bord de l'eau : quelques ouvrages (le reste garde son arbre)
	var n_rive: int = 0
	for y2: int in range(size.y):
		for x2: int in range(size.x):
			if n_rive >= RIVE_MAX:
				break
			var c4 := Vector2i(x2, y2)
			if not in_zone(t, c4) or not obstacles.has(c4):
				continue
			var wet: bool = false
			for d4: Vector2i in dirs:
				wet = wet or water.has(c4 + d4)
			if not wet:
				continue
			var far: bool = true
			for u: Vector2i in used + shore.keys():
				far = far and Vector2(u).distance_to(Vector2(c4)) >= 6.0
			if far and absi(hash(c4)) % 3 == 0:
				shore[c4] = "rive#%d" % (absi(hash(c4)) % 97)
				n_rive += 1
	# roseaux et rochers sur les rives libres
	for y3: int in range(size.y):
		for x3: int in range(size.x):
			var c5 := Vector2i(x3, y3)
			if not in_zone(t, c5) or obstacles.has(c5) or paths.has(c5) or keep_clear.has(c5) or bridge_cells.has(c5) or used.has(c5):
				continue
			for d5: Vector2i in dirs:
				if water.has(c5 + d5) and not keep_clear.has(c5 + d5) and rng.randf() < 0.33:
					var ctr2 := (Vector2(c5) + Vector2(0.5, 0.5) + Vector2(d5) * 0.42) * cs
					out.append(["bank", ctr2.x + rng.randf_range(-0.6, 0.6), ctr2.y + rng.randf_range(-0.6, 0.6), rng.randf_range(0.7, 0.95)])
					break
	return shore


## Fête foraine sur un bloc 2 × 2 (coin [cx, cy]) : grande attraction au fond, petits stands autour.
static func _fete(out: Array, cx: int, cy: int, rng: RandomNumberGenerator) -> void:
	var cs: float = Adv3DWorld.CELL
	out.append(["fete_main#%d" % absi(hash(Vector2i(cx, cy))), (float(cx) + 1.94) * cs, (float(cy) + 1.94) * cs, 1.0])
	for o: Vector2 in [Vector2(-0.4, 2.3), Vector2(2.3, -0.4), Vector2(2.5, 1.4), Vector2(1.3, 2.6), Vector2(-0.6, 0.6)]:
		out.append(["fete", (float(cx) + o.x) * cs + rng.randf_range(-0.4, 0.4), (float(cy) + o.y) * cs + rng.randf_range(-0.4, 0.4), rng.randf_range(0.9, 1.05)])


## Plateaux rocheux (relief, lot Mistral) : certains massifs d'obstacles (forêts, rochers) de la zone, d'au
## moins MESA_MIN cases et hors hameaux / berges, deviennent des blocs de falaise empilés. Case -> étages
## (1, ou 2 au cœur du massif). Ce sont déjà des obstacles : rien ne change pour la marche.
const MESA_MIN := 4
const MESA_PCT := 70
## Part (%) des tronçons du pourtour de la carte dressés en falaises.
const BORDER_CLIFF_PCT := 55
static func mesa_cells(t: Dictionary, hamlet: Dictionary = {}, shore: Dictionary = {}) -> Dictionary:
	if t.has("mesa"):
		return t["mesa"]
	var out: Dictionary = {}
	t["mesa"] = out
	if not nation_has(String(t["biome"]), "bloc"):
		return out
	var obstacles: Dictionary = t["obstacles"]
	var seen: Dictionary = {}
	var district: Dictionary = settlement_plan(t).get("area", {})
	for c0: Vector2i in obstacles.keys():
		if seen.has(c0) or district.has(c0):
			continue
		var comp: Array[Vector2i] = []
		var stack: Array[Vector2i] = [c0]
		seen[c0] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			comp.append(c)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if obstacles.has(n) and not seen.has(n) and not hamlet.has(n) and not shore.has(n) and not district.has(n) and in_zone(t, n):
					seen[n] = true
					stack.append(n)
		if comp.size() < MESA_MIN or hamlet.has(c0) or shore.has(c0) or not in_zone(t, c0):
			continue
		var mn: Vector2i = comp[0]
		for c2: Vector2i in comp:
			if c2.y < mn.y or (c2.y == mn.y and c2.x < mn.x):
				mn = c2
		if absi(hash(String(t["biome"]) + str(mn))) % 100 >= MESA_PCT:
			continue
		for c3: Vector2i in comp:
			out[c3] = 1
	for c4: Vector2i in out.keys():
		var core: bool = true
		for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			core = core and out.has(c4 + d2)
		if core:
			out[c4] = 2
	return out


## Hauteur (m) d'un bloc de falaise de la Nation : face verticale de l'image ramenée au monde (tangage 30°).
static func mesa_step(t: Dictionary) -> float:
	var tex: Texture2D = decor_texture(String(decor_choices(String(t["biome"]), "bloc")[0][0]))
	if tex == null:
		return 1.5
	var w: float = 4.33
	var h: float = w * float(tex.get_height()) / float(tex.get_width())
	return maxf(0.5, (h - w * 0.5) / cos(deg_to_rad(30.0)))


## Passe 03 (04 C) : un tronçon du pourtour en falaises a au moins un voisin qui monte le même
## relief — jamais de cube isolé, les bords se raccordent.
static func _cliff_supported(border: Dictionary, c: Vector2i) -> bool:
	for dn: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if int(border.get(c + dn, 99)) <= 3:
			return true
	return false


static func _isolated(obstacles: Dictionary, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if obstacles.has(c + d):
			return false
	return true


static func _near_poi(t: Dictionary, c: Vector2i, r: float) -> bool:
	for p: Vector2i in (t["pois"] as Array):
		if Vector2(p).distance_to(Vector2(c)) <= r:
			return true
	return false


## Portes de ville aux passages vers les autres zones : la porte fortifiée de la Nation juste derrière l'arche,
## un pan de rempart de chaque côté (orienté le long du bord).
## Portail dessiné d'une Nation (planche « portails » de Mistral) : [image, largeur (m)] ; [] si absent.
## On prend la Nation de destination, sinon celle de la carte.
static func portal_for(dest_biome: String, here_biome: String) -> Array:
	for b: String in [dest_biome, here_biome]:
		var nat: String = nation_dir(b)
		if nat == "":
			continue
		var idx: int = int(PORTAL_PICK.get(nat, 1))
		var name: String = "%s/portail_%d" % [nat, idx]
		if ResourceLoader.exists(decor_path(name)):
			return [name, PORTAL_W]
	return []


static func _gates_decor(t: Dictionary, out: Array) -> void:
	var has_portal: bool = not portal_for("", String(t["biome"])).is_empty()
	if has_portal:
		# portails dessinés (posés par la scène sur la case de passage) : plus de porte de ville,
		# mais un pont-levis de la Nation devant le portail
		if nation_has(String(t["biome"]), "levi"):
			var cs2: float = Adv3DWorld.CELL
			var size2: Vector2i = t["size"]
			for g: Vector2i in (t["gates"] as Array):
				var outward := Vector2i(0, 1)
				if g.x <= 0:
					outward = Vector2i(-1, 0)
				elif g.x >= size2.x - 1:
					outward = Vector2i(1, 0)
				elif g.y <= 0:
					outward = Vector2i(0, -1)
				var base := Vector2(g) + Vector2(0.5, 0.5) + Vector2(outward) * (GATE_BACK + 0.8)
				out.append(["levi", (base.x + 0.9) * cs2, (base.y + 0.9) * cs2, 1.0])
		return
	if not nation_has(String(t["biome"]), "porte"):
		return
	var cs: float = Adv3DWorld.CELL
	var size: Vector2i = t["size"]
	for g: Vector2i in (t["gates"] as Array):
		var outward := Vector2i(0, 1)
		if g.x <= 0:
			outward = Vector2i(-1, 0)
		elif g.x >= size.x - 1:
			outward = Vector2i(1, 0)
		elif g.y <= 0:
			outward = Vector2i(0, -1)
		var along := Vector2i(absi(outward.y), absi(outward.x))
		var base := Vector2(g) + Vector2(0.5, 0.5) + Vector2(outward) * GATE_BACK
		# porte : pied à l'avant de son emprise (côté caméra)
		out.append(["porte", (base.x + 0.9) * cs, (base.y + 0.9) * cs, 1.0])
		if nation_has(String(t["biome"]), "rempart"):
			var dir: String = "x" if along.x != 0 else "y"
			for sgn: float in [-1.0, 1.0]:
				var rp := base + Vector2(along) * sgn * 3.2
				out.append(["rempart:" + dir, (rp.x + 0.6) * cs, (rp.y + 0.6) * cs, 1.0])


## Château de la Nation : au lieu le plus éloigné du départ (le donjon), un grand élément de la planche
## « châteaux », cerné de segments de « murailles » posés sur les obstacles du pourtour (jamais sur un sentier).
static func _fort_decor(t: Dictionary, out: Array) -> void:
	if not nation_has(String(t["biome"]), "chateau"):
		return
	var cs: float = Adv3DWorld.CELL
	var size: Vector2i = t["size"]
	var pois: Array = t["pois"]
	if pois.is_empty():
		return
	var start: Vector2i = t["start"]
	var best: Vector2i = pois[0]
	var bd: float = -1.0
	for p: Vector2i in pois:
		var d: float = Vector2(p).distance_to(Vector2(start))
		if d > bd:
			bd = d
			best = p
	# château derrière le lieu (côté opposé à la caméra : +x +z)
	var district: Dictionary = settlement_plan(t).get("area", {})
	if district.has(best):
		return # un château ne doit pas recouvrir une place habitée
	out.append(["chateau", (float(best.x) + 1.6) * cs, (float(best.y) + 1.6) * cs, 1.0])
	if not nation_has(String(t["biome"]), "muraille"):
		return
	var obstacles: Dictionary = t["obstacles"]
	var paths: Dictionary = t["paths"]
	var placed: int = 0
	for dy: int in range(-4, 5):
		for dx: int in range(-4, 5):
			if placed >= 12:
				break
			var c := best + Vector2i(dx, dy)
			if c == best or c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
				continue
			if obstacles.has(c) and not paths.has(c) and not district.has(c) and not (t["pois"] as Array).has(c) and not (t["gates"] as Array).has(c):
				out.append(["muraille", (float(c.x) + 0.5) * cs, (float(c.y) + 0.5) * cs, 1.0])
				placed += 1


## Marché : quelques étals de la planche « marchés » autour de chaque centre de village, hors sentiers et lieux.
const MARCHE_MAX := 3
static func _marche_decor(t: Dictionary, rng: RandomNumberGenerator, out: Array, hamlet: Dictionary) -> void:
	if not nation_has(String(t["biome"]), "marche"):
		return
	var cs: float = Adv3DWorld.CELL
	var paths: Dictionary = t["paths"]
	var obstacles: Dictionary = t["obstacles"]
	for v: Variant in (t.get("villages", []) as Array):
		var vc: Vector2i = v
		var n: int = 0
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				if n >= MARCHE_MAX:
					break
				var c := vc + Vector2i(dx, dy)
				if c == vc or t.get("dock_cells", {}).has(c) or t.get("bridge_clear", {}).has(c) or paths.has(c) or obstacles.has(c) or (t["pois"] as Array).has(c) or (t["gates"] as Array).has(c):
					continue
				if hamlet.get(c, "") == "skip":
					continue
				if in_zone(t, c):
					out.append(["marche" if rng.randf() < 0.6 else "marche_small", (float(c.x) + 0.5) * cs + rng.randf_range(-0.4, 0.4), (float(c.y) + 0.5) * cs + rng.randf_range(-0.4, 0.4), rng.randf_range(0.9, 1.05)])
					n += 1


## Place du village : autour des lieux entourés de bâtisses, quelques petits objets (lampadaire, banc,
## jardinière, fontaine murale…) posés en couronne, hors sentier.
static func _plaza_decor(t: Dictionary, rng: RandomNumberGenerator, out: Array, hamlet: Dictionary) -> void:
	if not nation_has(String(t["biome"]), "plaza"):
		return
	var cs: float = Adv3DWorld.CELL
	var paths: Dictionary = t["paths"]
	var obstacles: Dictionary = t["obstacles"]
	for p: Vector2i in (t["pois"] as Array):
		var houses: int = 0
		for dy: int in range(-HAMLET_RADIUS, HAMLET_RADIUS + 1):
			for dx: int in range(-HAMLET_RADIUS, HAMLET_RADIUS + 1):
				houses += 1 if String(hamlet.get(p + Vector2i(dx, dy), "")).begins_with("building") else 0
		if houses < 2:
			continue
		var n: int = 0
		var big: bool = (t.get("villages", []) as Array).has(p)
		for o: Vector2i in [Vector2i(-2, -1), Vector2i(1, -2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(2, -1),
				Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(-2, 0), Vector2i(0, -2)]:
			var c: Vector2i = p + o
			if n >= (PLAZA_MAX + 3 if big else PLAZA_MAX) or t.get("dock_cells", {}).has(c) or t.get("bridge_clear", {}).has(c) or not in_zone(t, c) or paths.has(c) or obstacles.has(c) or (t["pois"] as Array).has(c):
				continue
			out.append(["plaza", (float(c.x) + 0.5) * cs + rng.randf_range(-0.5, 0.5), (float(c.y) + 0.5) * cs + rng.randf_range(-0.5, 0.5), rng.randf_range(0.9, 1.05)])
			n += 1


## Hameaux : autour de chaque lieu, quelques obstacles proches deviennent des bâtisses (les plus proches
## d'abord), plus un accessoire (lanterne, bannière…) ; ils restent des obstacles (passage, combat inchangés).
## Valeur : « famille#rang » — le rang fait se suivre des bâtisses différentes dans un même hameau.
static func _structured_sylve(t: Dictionary) -> bool:
	return String(t.get("biome", "")) == "Forêt" and not (t.get("villages", []) as Array).is_empty()


## Plan unique par terrain (les rues ajoutées ensuite ne doivent pas changer les emplacements).
static func settlement_plan(t: Dictionary) -> Dictionary:
	if not _structured_sylve(t):
		return {}
	if not t.has("sylve_settlement"):
		t["sylve_settlement"] = Settlement.plan(t)
	return t["sylve_settlement"]


static func _settlement_rank(fam: String, role: String) -> int:
	var choices: Array = decor_choices("Forêt", fam)
	for i: int in range(choices.size()):
		if String(choices[i][0]).get_file() == role:
			return i
	return -1


## Passe 03 (04 D) : kind (fichier de sprite) d'une emprise de hameau « famille#rang ».
static func _claim_kind(t: Dictionary, claim: String) -> String:
	var choices: Array = decor_choices(String(t["biome"]), claim.get_slice("#", 0))
	if choices.is_empty():
		return ""
	return String((choices[int(claim.get_slice("#", 1)) % choices.size()] as Array)[0]).get_file()


## Passe 03 (04 D) : l'établi d'alchimie est adossé à l'atelier (derrière la bâtisse) —
## jamais posé seul au milieu de la place.
static func _etabli_si_atelier(t: Dictionary, fam2: String, acc: bool, ctr: Vector2, rng: RandomNumberGenerator, out: Array) -> void:
	if not fam2.begins_with("building") or not acc:
		return
	if _claim_kind(t, fam2) != "atelier_alchimiste":
		return
	out.append(["acc_alchimiste", ctr.x + rng.randf_range(-0.3, 0.3), ctr.y - 0.95, rng.randf_range(0.85, 0.95)])


static func hamlet_cells(t: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if _structured_sylve(t):
		var plan: Dictionary = settlement_plan(t)
		for cell: Vector2i in plan["claims"]:
			var claim: String = plan["claims"][cell]
			if claim == "skip":
				out[cell] = claim
				continue
			var fam: String = claim.get_slice(":", 0)
			var rank: int = _settlement_rank(fam, claim.get_slice(":", 1))
			if rank >= 0:
				out[cell] = "%s#%d" % [fam, rank]
			else:
				out[cell] = fam + "#0"
		if nation_has("Forêt", "site"):
			_place_sites(t, out)
		return out
	var biome: String = String(t["biome"])
	if not NATION_DIR.has(biome):
		return out
	var obstacles: Dictionary = t["obstacles"]
	var pois: Array = t["pois"]
	var grands: bool = nation_has(biome, "grand")
	var villages: Array = t.get("villages", [])
	# les villages d'abord (ils prennent leurs maisons avant les hameaux voisins)
	var order: Array = []
	for pv: Vector2i in pois:
		if villages.has(pv):
			order.push_front(pv)
		else:
			order.append(pv)
	for p: Vector2i in order:
		var pi: int = pois.find(p)
		var village: bool = villages.has(p)
		var g_radius: int = VILLAGE_GRAND_RADIUS if village else GRAND_RADIUS
		# grands bâtiments (2 × 2 cases d'obstacles) : les plus proches, jamais devant le marqueur
		for g: int in range((VILLAGE_GRANDS if village else GRAND_PER_POI) if grands else 0):
			var best_a := Vector2i(-9999, -9999)
			var best_d: int = 1 << 20
			for dy0: int in range(-g_radius, g_radius):
				for dx0: int in range(-g_radius, g_radius):
					var a := p + Vector2i(dx0, dy0)
					if not _block_free(obstacles, out, a, 2):
						continue
					var front: bool = false
					for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						var dd: Vector2i = a + k - p
						front = front or (dd.x + dd.y >= 1 and absi(dd.x) + absi(dd.y) <= 3)
					if front:
						continue
					var dist: int = absi(dx0) + absi(dy0)
					if dist < best_d:
						best_d = dist
						best_a = a
			if best_d < (1 << 20):
				_claim_block(out, best_a, 2, "grand#%d" % (pi * 4 + g))
		var radius: int = VILLAGE_RADIUS if village else HAMLET_RADIUS
		var near: Array = []
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var c := p + Vector2i(dx, dy)
				# pas de bâtisse juste devant le lieu (côté caméra, +x +z) : elle cacherait son marqueur
				if dx + dy >= 1 and absi(dx) + absi(dy) <= 2:
					continue
				if obstacles.has(c) and not out.has(c):
					near.append([absi(dx) + absi(dy), c])
		near.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and (a[1] as Vector2i) < (b[1] as Vector2i)))
		var farms: bool = nation_has(biome, "farm")
		var n_build: int = VILLAGE_MAX if village else HAMLET_MAX
		var n_prop: int = 3 if village else 1
		var placed_b: Array = []
		var k: int = 0
		for i: int in range(near.size()):
			if k >= n_build + n_prop + (FARM_MAX if farms else 0):
				break
			var c2: Vector2i = near[i][1]
			var fam: String = "building" if k < n_build else ("prop" if k < n_build + n_prop else "farm")
			if fam == "building":
				# deux bâtisses ne se touchent pas (cartes plus grandes que la case)
				var alone: bool = true
				for q: Vector2i in placed_b:
					alone = alone and maxi(absi(q.x - c2.x), absi(q.y - c2.y)) >= 2
				if not alone:
					continue
				placed_b.append(c2)
			out[c2] = "%s#%d" % [fam, pi * 17 + k]
			k += 1
	if nation_has(biome, "site"):
		_place_sites(t, out)
	return out


## Bloc n × n d'obstacles encore libres (pas déjà pris par un hameau) dont l'angle min est [a].
static func _block_free(obstacles: Dictionary, taken: Dictionary, a: Vector2i, n: int) -> bool:
	for y: int in range(n):
		for x: int in range(n):
			var c := a + Vector2i(x, y)
			if not obstacles.has(c) or taken.has(c):
				return false
	return true


## Réserve un bloc : l'angle min porte l'élément, les autres cases n'ont pas de décor (« skip »).
static func _claim_block(out: Dictionary, a: Vector2i, n: int, fam: String) -> void:
	for y: int in range(n):
		for x: int in range(n):
			out[a + Vector2i(x, y)] = "skip"
	out[a] = fam


## Sites (cimetière, carrière, cercle de pierres…) : dans les massifs d'obstacles en lisière, loin des lieux,
## espacés entre eux ; quelques petits sites (tombe, crypte, mine…) sur des obstacles isolés.
static func _place_sites(t: Dictionary, out: Dictionary) -> void:
	var district: Dictionary = settlement_plan(t).get("area", {})
	var obstacles: Dictionary = t["obstacles"]
	var pois: Array = t["pois"]
	var size: Vector2i = t["size"]
	var placed: Array = []
	var cand: Array = []
	var cand1: Array = []
	for y: int in range(-2, size.y + 1):
		for x: int in range(-2, size.x + 1):
			var a := Vector2i(x, y)
			if out.has(a) or district.has(a):
				continue
			var far: bool = true
			for p: Vector2i in pois:
				far = far and maxi(absi(p.x - a.x), absi(p.y - a.y)) >= SITE_POI_GAP
			if not far:
				continue
			# bloc 2 × 2 : soit hors de la zone en lisière (aucun effet sur le jeu), soit au moins 3 obstacles
			var blocked: int = 0
			var outside: int = 0
			var taken: bool = false
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var c := a + k
				taken = taken or out.has(c) or district.has(c) or (t["gates"] as Array).has(c) or (t.get("water", {}) as Dictionary).has(c)
				if not in_zone(t, c):
					outside += 1
				elif obstacles.has(c):
					blocked += 1
			if taken:
				continue
			# visible depuis la zone : une case jouable juste devant (côté caméra)
			var seen: bool = false
			for d: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
				seen = seen or (in_zone(t, a + d) and not obstacles.has(a + d))
			if seen and (outside == 4 or (outside == 0 and blocked >= 3) or blocked + outside == 4):
				cand.append(a)
			if in_zone(t, a) and obstacles.has(a) and not out.has(a) and seen:
				cand1.append(a)
	var h: int = absi(hash(str(size) + str(pois.size())))
	for i: int in range(cand.size()):
		if placed.size() >= SITE_MAX:
			break
		var a2: Vector2i = cand[(i * 7919 + h) % cand.size()]
		var free2: bool = true
		for k2: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			free2 = free2 and not out.has(a2 + k2)
		if not free2:
			continue
		var ok: bool = true
		for q: Vector2i in placed:
			ok = ok and maxi(absi(q.x - a2.x), absi(q.y - a2.y)) >= SITE_GAP
		if ok:
			# une fois sur trois environ, le premier site de la zone est une fête foraine
			var fete: bool = placed.is_empty() and h % 3 == 0 and ResourceLoader.exists(decor_path("fete_wk/fete_chapiteau"))
			_claim_block(out, a2, 2, ("fete#%d" if fete else "site#%d") % (placed.size() + h))
			placed.append(a2)
			# rien de haut juste devant un grand site (la bâtisse d'en face le masquait et le faisait flotter)
			for fr: Vector2i in [Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]:
				if not district.has(a2 + fr) and String(out.get(a2 + fr, "")).begins_with("building"):
					out[a2 + fr] = "bush"
			if fete:
				# clairière devant la fête : pas d'arbres de lisière entre elle et la zone
				for fy: int in range(-1, 5):
					for fx: int in range(-1, 5):
						var fc: Vector2i = a2 + Vector2i(fx, fy)
						if not out.has(fc) and not in_zone(t, fc):
							out[fc] = "skip"
	var small: int = 0
	for j: int in range(cand1.size()):
		if small >= SITE1_MAX:
			break
		var c1: Vector2i = cand1[(j * 104729 + h) % cand1.size()]
		if out.has(c1):
			continue
		var ok1: bool = true
		for q2: Vector2i in placed:
			ok1 = ok1 and maxi(absi(q2.x - c1.x), absi(q2.y - c1.y)) >= SITE_GAP / 2
		if ok1:
			out[c1] = "site1#%d" % (small + h)
			placed.append(c1)
			small += 1


## Échanges visuels à emprise constante. Le tirage du décor d’origine est conservé
## pour ne décaler ni la suite du semis, ni les collisions. Aucun ajout sur la voirie.
## Les quatre derniers de chaque biome (falaise, arbre majestueux ou volcan, étang ou
## arche, bâtisse) sont posés par _big_spots : règle de place par famille, quota et
## distance minimale, sans toucher aux cases.
const LANDMARKS := {
	"Forêt": ["vestige", "bouleau", "marches", "amanites", "quartz", "falaise_herbeuse", "grand_arbre", "etang", "maison_herboriste"],
	"Brasier": ["event", "epine", "chaudiere", "aloes", "ambre", "falaise_volcanique", "volcan", "arche_ruine", "forge"],
}
## Largeurs d’affiche des grands décors (les cinq premiers gardent celles du semis).
const LANDMARK_W := {
	"falaise_herbeuse": 3.1, "grand_arbre": 3.4, "etang": 2.6, "maison_herboriste": 2.9,
	"falaise_volcanique": 3.1, "volcan": 3.3, "arche_ruine": 2.7, "forge": 2.9,
}


static func _landmark(t: Dictionary, fam: String, e: Array, original: Array) -> Array:
	var names: Array = LANDMARKS.get(t["biome"], [])
	if names.is_empty() or e.size() > 4 or fam not in ["rock", "pine", "tree", "ruin", "log", "stump", "lowobs", "bush", "mushrooms", "flowers"]:
		return original
	var point := Vector3(float(e[1]), 0.0, float(e[2]))
	var c: Vector2i = Adv3DWorld.world_to_cell(point)
	if not in_zone(t, c) or t["paths"].has(c) or t.get("water", {}).has(c) or c == t["start"] or c in t["pois"] or c in t["gates"] or settlement_plan(t).get("area", {}).has(c):
		return original
	# Les grands décors suivent les règles de place par famille de _big_spots : leur case
	# reste un obstacle, le semis et les collisions ne changent pas. Seules les entrées
	# principales d'obstacle y ont droit : les touffes au pied ne dédoublent pas un grand décor.
	var spots: Dictionary = _big_spots(t)
	if fam in ["rock", "pine", "tree", "ruin", "log", "stump"] and spots.has(c):
		var kb: int = 5 + int(spots[c])
		return ["paysages/" + String(names[kb]), float(LANDMARK_W[String(names[kb])])]
	var h: int = absi(hash([c, fam]))
	var low: bool = fam in ["bush", "mushrooms", "flowers", "lowobs"]
	if h % (8 if low else 5) != 0:
		return original
	if (not low or fam == "bush") and not t["obstacles"].has(c):
		return original
	# Regrouper les espèces par petits massifs. Cristaux près des cours d'eau
	# ou de lave, vestiges et fours le long des routes, bois mort dans les fourrés.
	var riverside := false
	var roadside := false
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		riverside = riverside or t.get("water", {}).has(c + d)
		roadside = roadside or t["paths"].has(c + d)
	var patch: int = absi(hash(c / 4))
	var k: int
	var width: float
	if low:
		k = 4 if riverside or patch % 4 == 0 else 3
		width = 1.35 if fam == "lowobs" or fam == "bush" else 0.96
	else:
		# Les bâtisses accaparent les cases le long des chemins : les marches gagnent
		# les clairières (patch % 3 == 1) pour rester présentes sur chaque carte.
		k = 2 if roadside else (0 if riverside else ([0, 2, 1][patch % 3]))
		width = 2.45 if k == 1 else 2.75
	return ["paysages/" + String(names[k]), width]


## Cases des grands décors, choisies une fois par zone (même mécanisme que les mesas).
## Chaque famille suit sa règle de place, avec un quota et au moins une occurrence par
## famille ; deux grands éléments gardent au moins deux cases entre eux.
static func _big_spots(t: Dictionary) -> Dictionary:
	if t.has("big_spots"):
		return t["big_spots"]
	var spots: Dictionary = {}
	t["big_spots"] = spots
	var names: Array = LANDMARKS.get(t["biome"], [])
	if names.is_empty():
		return spots
	var forest: bool = String(t["biome"]) == "Forêt"
	var obstacles: Dictionary = t["obstacles"]
	var water: Dictionary = t.get("water", {})
	var mesa: Dictionary = mesa_cells(t)
	var hamlet: Dictionary = hamlet_cells(t)
	var low_ok: bool = nation_has(String(t["biome"]), "lowobs")
	var near: Array = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
		Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]
	var cands: Array = []
	for c: Vector2i in obstacles.keys():
		if not in_zone(t, c) or (t["paths"] as Dictionary).has(c) or water.has(c) or c == t["start"] or c in t["pois"] or c in t["gates"] or hamlet.has(c) or settlement_plan(t).get("area", {}).has(c):
			continue
		var fam: String = String(OBSTACLE_FAMILY.get(String(obstacles[c]), "tree"))
		if fam not in ["rock", "pine", "tree", "ruin", "log", "stump"] or absi(hash([c, fam])) % 5 != 0:
			continue
		if (mesa as Dictionary).has(c):
			continue
		var shore_side := false
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			shore_side = shore_side or water.has(c + d)
		# Rives réservées aux ouvrages d'eau ; abords des lieux restés aérés (petits objets).
		if shore_side or (low_ok and _isolated(obstacles, c) and _near_poi(t, c, LOWOBS_RADIUS)):
			continue
		var relief := false
		var ruin_near := false
		for d: Vector2i in near:
			var nc := c + d
			relief = relief or (mesa as Dictionary).has(nc)
			ruin_near = ruin_near or String(OBSTACLE_FAMILY.get(String(obstacles.get(nc, "")), "")) == "ruin"
		var score: Array = [0, 0, 0, 0]
		score[0] = 2 if relief else (1 if fam == "rock" else 0)                    # falaise : bordure de relief
		score[3] = 2 if _roadside(t, c) else -1                                    # bâtisse : accès par un chemin
		if forest:
			score[1] = 1 if fam in ["tree", "pine"] else 0                         # grand arbre : massif boisé
			score[2] = 0                                                           # étang : clairière (rives déjà habitées)
		else:
			score[1] = 2 if _isolated(obstacles, c) else (1 if fam == "tree" else 0)   # volcan : secteur dégagé
			score[2] = 2 if fam == "ruin" or ruin_near else 0                      # arche : zone de vestiges
		cands.append([score, absi(hash([c, "paysage9"])), c])
	var picked: Array[Vector2i] = []
	for f: int in [3, 0, 2, 1]:
		var pool: Array = []
		for cd: Array in cands:
			if int(cd[0][f]) >= 0:
				pool.append(cd)
		pool.sort_custom(func(a: Array, b: Array) -> bool:
			var sa: int = int(a[0][f])
			var sb: int = int(b[0][f])
			if sa != sb:
				return sa > sb
			if int(a[1]) != int(b[1]):
				return int(a[1]) < int(b[1])
			return (a[2] as Vector2i) < (b[2] as Vector2i))
		var taken := 0
		for cd: Array in pool:
			if taken >= [3, 4, 3, 4][f]:
				break
			var c: Vector2i = cd[2]
			var close := false
			for p: Vector2i in picked:
				if absi(p.x - c.x) <= 1 and absi(p.y - c.y) <= 1:
					close = true
					break
			if close:
				continue
			spots[c] = f
			picked.append(c)
			taken += 1
		if taken == 0 and not pool.is_empty():
			spots[pool[0][2]] = f
	return spots


## La case borde-t-elle un sentier (accès par un chemin pour les bâtisses) ?
static func _roadside(t: Dictionary, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if (t["paths"] as Dictionary).has(c + d):
			return true
	return false


## Les massifs utilisent les mêmes lots de sprites et les mêmes cases solides.
## Aucun tirage dans le générateur du monde, même en changeant de qualité.
static func _grove(t: Dictionary, fam: String, e: Array, pick: Array, protected: Dictionary) -> Array:
	if e.size() > 4 or fam not in ["tree", "pine", "stump", "rock"] or String(pick[0]).begins_with("paysages/"):
		return []
	var c := Adv3DWorld.world_to_cell(Vector3(e[1], 0, e[2]))
	if protected.has(c) or not t.obstacles.has(c) or settlement_plan(t).get("area", {}).has(c):
		return []
	var seed_v := absi(hash(c))
	var patch := absi(hash(c / 4)) % 5
	var forest: bool = t.biome == "Forêt"
	var nat := "sylve_wk/" if forest else "brasier_wk/"
	var main: String
	var under: String
	var size: float
	if forest:
		# Clairières de ruines, bosquets feuillus et conifères par îlots.
		if fam == "rock" or (fam == "stump" and seed_v % 3 == 0):
			main = "paysages/vestige" if seed_v % 4 == 0 else nat + "rocher_mousse"
			under = nat + "fougeres"
			size = 2.85
		else:
			var trees := ["sapin", "arbre_2", "arbre_ancien", "arbre_3", "saule"]
			main = nat + String(trees[patch]) if seed_v % 4 != 0 else String(pick[0])
			under = nat + ("sapin_2" if patch == 0 else "buisson_2")
			size = 3.9 if patch != 0 else 2.9
	else:
		var peak := patch < 3 or fam == "rock"
		# Passe 03 (04 B) : plus d'aiguille (socle peint) — le pic est un rocher détouré de la Nation.
		main = nat + "rocher_2" if peak else nat + ("arbre_ancien" if patch == 3 else "arbre_2")
		under = nat + "rocher_2" if peak else "paysages/epine"
		size = 2.7 if peak else 3.65
	return [main, size * (0.92 + float(seed_v % 7) * 0.035), under, 1.0 if seed_v % 2 == 0 else -1.0]


static func _plumes(points: Array[Vector3], hot: bool) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/adventure_iso/IsoPlumes.gdshader")
	mat.set_shader_parameter("clouds", noise_texture())
	mat.set_shader_parameter("volcanic", hot)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.35, 3.3) if hot else Vector2(3.0, 1.8)
	quad.center_offset.y = quad.size.y * 0.5
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = points.size()
	for i: int in points.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, CAM_YAW), points[i]))
	var batch := MultiMeshInstance3D.new()
	batch.name = "Fumerolles" if hot else "Embruns"
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.multimesh = mm
	return batch


## Une case de 3 m mesure 4,24 m de large à l'écran en projection à 45°.
## La marge laisse un filet de sol visible au pied de la façade.
const FRONTAGE := Adv3DWorld.CELL * sqrt(2.0) * 0.96
## Côté de la porte sur les dessins non retournés. Les autres ouvrent à gauche.
const DOOR_RIGHT := ["maison", "maison_2", "art_boutique"]


## Échelle visuelle uniquement. On préserve les seuils et on ménage la place entre voisins.
static func _facade_scale(fam: String, cell: Vector2i, layout: Dictionary) -> float:
	if fam == "grand":
		return 1.12
	var claims: Dictionary = layout.get("claims", {})
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if String(claims.get(cell + step, "")).get_slice(":", 0) in ["building", "grand", "skip"]:
			return 1.15
	return 1.36


static func _facade_flip(role: String, delta: Vector2i) -> float:
	var right := delta.x > delta.y
	return 1.0 if right == (role in DOOR_RIGHT) else -1.0


## Utilise les lots de végétation existants, sans tirage dans le générateur du
## monde ni ajout de collision. Les centres des cases et les seuils restent libres.
static func _sylve_plantings(layout: Dictionary, groups: Dictionary) -> void:
	for c: Vector2i in layout.doors:
		var door: Vector2i = layout.doors[c]
		var side := 1.0 if door.x - c.x <= door.y - c.y else -1.0
		var cells := 2 if String(layout.claims[c]).begins_with("grand:") else 1
		var corner := (Vector2(c) + Vector2.ONE * (cells - 0.1)) * Adv3DWorld.CELL
		var along := Vector2.DOWN if side > 0 else Vector2.RIGHT
		var foot := corner - along * (cells * Adv3DWorld.CELL * 0.57)
		# La façade est un panneau vertical à l'angle avant du losange. Avancer
		# les touffes le long du rayon optique, sans changer leur projection.
		var bias := (corner.x + corner.y - foot.x - foot.y + 0.42) / (TOWARD_CAM.x + TOWARD_CAM.z)
		var flower := absi(hash(c)) % 3 == 0
		_plant(groups, "fleur" if flower else "fougeres", foot, 0.91, side, bias)
		_plant(groups, "herbe", foot + along * 0.57, 0.58, -side, bias)
	for plot: Dictionary in layout.plots:
		var cells: Array = plot.cells
		var anchor: Vector2i = cells.front()
		var crop := "ble" if absi(hash(anchor)) % 2 == 0 else "soja"
		var edge_x := anchor.x if plot.door.x > anchor.x else (cells.back() as Vector2i).x
		for c: Vector2i in cells:
			# Petites pousses sur le bord opposé à l'accès, bouquets dans les prés.
			if c.x != edge_x or c.distance_squared_to(plot.door) <= 1:
				continue
			var foot := Vector2(c) * Adv3DWorld.CELL + Vector2(0.64 if c.x == anchor.x else 2.24, 0.84)
			var meadow: bool = plot.kind == "meadow"
			_plant(groups, "fleur" if meadow else crop, foot, 0.79, 1.0)
			_plant(groups, "herbe_2" if meadow else crop, foot + Vector2(0.15, 1.12), 0.64, -1.0)


static func _plant(groups: Dictionary, role: String, foot: Vector2, width: float, flip: float, bias: float = 0.0) -> void:
	var key := "sylve_wk/" + role
	var tex := decor_texture(key)
	if tex == null:
		return
	var height := width * tex.get_height() / tex.get_width()
	var basis := Basis(Vector3.UP, CAM_YAW) * Basis.from_scale(Vector3(width * flip, height, 1))
	if not groups.has(key):
		groups[key] = []
	groups[key].append(Transform3D(basis, Vector3(foot.x, 0, foot.y) + TOWARD_CAM * bias))


static func _plant_sway(leaf: String, small: bool) -> float:
	if small or leaf.begins_with("buisson"):
		return 0.045
	if leaf in ["ble", "soja", "mais", "eau_roseaux"]:
		return 0.032
	if leaf == "arbre_maison":
		return 0.0
	if leaf.begins_with("arbre") or leaf.begins_with("sapin") or leaf.begins_with("oak") or leaf.begins_with("pine") or leaf in ["saule", "bouleau", "grand_arbre"]:
		return 0.012
	return 0.0


static func _build_decor(t: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Decor"
	# image -> liste de Transform3D
	var groups: Dictionary = {}
	var shadows: Array = []
	var step_h: float = mesa_step(t)
	# Objets posés sur des cases praticables qui ont l'air solides (rochers, souches, tonneaux, bancs…) : ils
	# bloquent le passage (cercles t["decor_solids"], lus par Adv3DWorld.point_walkable et l'arène de combat).
	var dsolids: Array = []
	var no_block: Dictionary = (t["paths"] as Dictionary).duplicate()
	for kc: Vector2i in (t["pois"] as Array) + (t["gates"] as Array) + [t["start"]]:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				no_block[kc + Vector2i(dx, dy)] = true
	var regional := LANDMARKS.has(t.biome)
	var rich := regional and not GfxQuality.low()
	var plumes: Array[Vector3] = []
	var vents: Dictionary = {}
	var layout := settlement_plan(t)
	var entries := decor_list(t, rng)
	var protected := no_block.duplicate()
	protected.merge(t.get("bridge_clear", {}))
	protected.merge(t.get("dock_cells", {}))
	for e: Array in entries:
		var fam: String = String(e[0])
		var base_f: String = fam.get_slice("#", 0).get_slice(":", 0)
		if SOLID_DECOR.has(base_f):
			var cpt: Vector2i = Adv3DWorld.world_to_cell(Vector3(float(e[1]), 0.0, float(e[2])))
			if no_block.has(cpt):
				if base_f in ["acc", "plaza", "fete"]:
					continue          # pas d'objet solide sur un sentier ni devant un lieu
			elif in_zone(t, cpt) and not (t["obstacles"] as Dictionary).has(cpt):
				# vers un coin de la case : les trajets passent par les centres et les milieux de bords
				var r: float = float(SOLID_DECOR[base_f]) * float(e[3])
				var cc: Vector3 = Adv3DWorld.cell_center(cpt)
				var off := Vector2(float(e[1]) - cc.x, float(e[2]) - cc.z)
				var q := Vector2(1.0 if off.x >= 0.0 else -1.0, 1.0 if off.y >= 0.0 else -1.0).normalized()
				var dist: float = clampf(1.41 * r + 0.45, 1.2, 2.0)
				e[1] = cc.x + q.x * dist
				e[2] = cc.z + q.y * dist
				dsolids.append(Vector3(float(e[1]), float(e[2]), r))
		var rank: int = -1
		if fam.contains("#"):
			rank = int(fam.get_slice("#", 1))
			fam = fam.get_slice("#", 0)
		var bridge_dir: String = ""
		if fam.contains(":"):
			bridge_dir = fam.get_slice(":", 1)
			fam = fam.get_slice(":", 0)
		if fam in WATER_FAMS and not nation_has(String(t["biome"]), fam):
			continue
		var choices: Array = decor_choices(String(t["biome"]), fam)
		var pick: Array = choices[rank % choices.size() if rank >= 0 else rng.randi_range(0, choices.size() - 1)]
		pick = _landmark(t, fam, e, pick)
		var grove: Array = _grove(t, fam, e, pick, protected) if regional else []
		if not grove.is_empty():
			pick = [grove[0], grove[1]]
		var tex: Texture2D = decor_texture(String(pick[0]))
		if tex == null:
			continue
		var w: float = float(pick[1]) * float(e[3]) * float(FAMILY_SCALE.get(fam, 1.0))
		if not layout.is_empty() and fam in ["building", "grand"]:
			w = minf(w, FRONTAGE * (2 if fam == "grand" else 1))
		var h: float = w * float(tex.get_height()) / float(tex.get_width())
		var w_foot: float = w           # empreinte au sol (le pied reste à l'angle avant de la case)
		if fam in ["building", "grand"]:
			var lot := Adv3DWorld.world_to_cell(Vector3(e[1], 0, e[2]))
			var factor := _facade_scale(fam, lot, layout)
			w *= factor
			h *= factor
		if fam == "building" and h > BUILDING_MAX_H:
			# tours, clochers et flèches très hautes : ramenés à la hauteur d'une grande maison
			w *= BUILDING_MAX_H / h
			h = BUILDING_MAX_H
		var flip: float = -1.0 if rng.randf() < 0.5 and not fam in ["grand", "site", "site1", "porte", "bloc", "chateau", "muraille", "levi"] and bridge_dir == "" else 1.0
		if fam == "building" and not layout.is_empty():
			var cell := Adv3DWorld.world_to_cell(Vector3(e[1], 0, e[2]))
			if layout.doors.has(cell):
				flip = _facade_flip(String(pick[0]).get_file(), layout.doors[cell] - cell)
		var basis := Basis(Vector3.UP, CAM_YAW) * Basis.from_scale(Vector3(w * flip, h, 1.0))
		var deck_foot: Variant = null
		if fam == "bridge" or DOCK_ANCHORS.has(String(pick[0])):
			var center := Vector3(float(e[1]), 0.0, float(e[2]))
			var span := BRIDGE_LEN if fam == "bridge" else (0.85 if fam == "ponton" else 1.25)
			var deck := _deck_transform(String(pick[0]), bridge_dir, center, h / w, span)
			basis = deck.basis
			deck_foot = deck.origin
			if fam == "bridge":
				_store_bridge_plane(t, e, deck)
		elif bridge_dir != "":
			# Pontons, quais et remparts, sans appuis repérés.
			var nat: float = sprite_axis_deg(String(pick[0]))
			var want := -0.5 if bridge_dir == "x" else 0.5
			flip = 1.0 if (nat >= 0.0) == (want >= 0.0) or absf(nat) < 2.0 else -1.0
			var slope := want * flip - cos(PI / 6.0) * tan(deg_to_rad(nat))
			basis = Basis(Vector3.UP, CAM_YAW) * Basis(Vector3(w * flip, 0.0, -2.0 * w * slope), Vector3.UP * h, Vector3.BACK)
		var key: String = String(pick[0])
		if not groups.has(key):
			groups[key] = []
		# Bâtisses d'une case : le bas de l'image est le coin avant de leur emprise ; pied avancé vers la caméra
		# (½ largeur le long de la diagonale) pour que l'emprise soit centrée sur sa case — sinon le bâtiment
		# reculait d'une demi-case, chevauchait la case de derrière et semblait flotter.
		var foot := Vector3(float(e[1]), 0.0, float(e[2]))
		if e.size() > 4:
			foot.y = float(e[4]) * step_h          # étage d'un plateau (bloc empilé, arbre au sommet)
		if FOOT_FAMS.has(fam):
			var k: float = w_foot * 0.354 * FOOT_K
			foot += Vector3(k, 0.0, k)
		elif key.begins_with("paysages/"):
			foot += Vector3(w * 0.16, 0.0, w * 0.16)
		elif deck_foot != null:
			foot = deck_foot
		elif bridge_dir != "":
			# ouvrage en long (ponton, quai, rempart) : le bas de l'image est son extrémité avant
			var kb: float = w * 0.25
			foot += Vector3(kb, 0.0, kb)
		(groups[key] as Array).append(Transform3D(basis, foot))
		if rich:
			var base := Vector3(e[1], 0.0, e[2])
			if fam == "chute":
				plumes.append(base + Vector3(1.15, 0.05, 1.15))
			elif key in ["paysages/event", "paysages/chaudiere", "brasier_wk/arbre_ancien", "paysages/maison_herboriste", "paysages/volcan", "paysages/forge"]:
				# Une colonne de fumée au plus par secteur de quatre cases.
				var cell := Adv3DWorld.world_to_cell(base)
				var sector := cell / 4
				if in_zone(t, cell) and not vents.has(sector) and not protected.has(cell):
					vents[sector] = true
					plumes.append(base + Vector3(0.55, h * 0.35, 0.55))
			if not grove.is_empty():
				var under: String = grove[2]
				var detail := decor_texture(under)
				if detail != null:
					var sign_x: float = grove[3]
					var dw := 1.65 if under.ends_with("sapin_2") else 1.45
					var dh := dw * detail.get_height() / detail.get_width()
					var offset := Vector3(0.43 + sign_x * 0.66, 0.0, 0.43 - sign_x * 0.66)
					var sub_basis := Basis(Vector3.UP, CAM_YAW) * Basis.from_scale(Vector3(dw * sign_x, dh, 1.0))
					if not groups.has(under):
						groups[under] = []
					(groups[under] as Array).append(Transform3D(sub_basis, base + offset))
					shadows.append(Vector3(base.x + offset.x, base.z + offset.z, 0.74))
		if e.size() > 4:
			continue                # sur un plateau : pas d'ombre au sol ni d'obstacle de plus
		if key.begins_with("paysages/"):
			shadows.append(Vector3(float(e[1]), float(e[2]), w * 0.42))
		elif FOOT_FAMS.has(fam):
			shadows.append(Vector3(float(e[1]), float(e[2]), w_foot * 0.55))     # ombre sous l'emprise : ancrée au sol
		elif fam in ["fete_main", "site", "grand"]:
			# grands éléments sur 2 × 2 cases : ombre sous tout le bloc (centre une case derrière le pied), ancrée au sol
			shadows.append(Vector3(float(e[1]) - Adv3DWorld.CELL * 0.94, float(e[2]) - Adv3DWorld.CELL * 0.94, w * 0.5))
		elif not fam in ["grass", "flowers", "grand", "site", "site1", "porte", "rempart", "fete_main", "chateau", "muraille", "levi"] and not fam in WATER_FAMS:
			var ct: Dictionary = sprite_contacts(key)
			if LYING_DECOR.has(key.get_file()) and float(ct["lift"]) > CONTACT_LIFT and bridge_dir == "":
				# objet couché en biais : une ombre sous chacun de ses points de contact, ramenés au sol
				for cp: Vector2 in ct["pts"]:
					var g: Vector3 = foot + ground_shift(basis * Vector3(cp.x, cp.y, 0.0))
					shadows.append(Vector3(g.x, g.z, w * 0.2))
			else:
				shadows.append(Vector3(float(e[1]), float(e[2]), w * 0.42))
	if rich and not layout.is_empty():
		_sylve_plantings(layout, groups)
	if not plumes.is_empty():
		root.add_child(_plumes(plumes, t.biome == "Brasier"))
	for key2: String in groups.keys():
		var list: Array = groups[key2]
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		quad.center_offset = Vector3(0.0, 0.5, 0.0)
		if _decor_shader == null:
			_decor_shader = Shader.new()
			_decor_shader.code = DECOR_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = _decor_shader
		_bind_daylight(mat, false, String(t["biome"]))
		mat.set_shader_parameter("tex", decor_texture(key2))
		# les petites plantes ne masquent personne : pas d'ajourage
		var leaf: String = key2.get_file()
		if rich and DA and leaf == "rel_chute":
			mat.set_shader_parameter("torrent", 0.32 if t.biome == "Brasier" else 0.84)
		elif rich and DA and key2 in ["paysages/etang", "paysages/falaise_volcanique", "paysages/volcan"]:
			# ondulations de l’étang (eau) et coulées de lave (roche en fusion)
			mat.set_shader_parameter("torrent", 0.14 if key2 == "paysages/etang" else 0.32)
		if key2.contains("_wk/"):
			mat.set_shader_parameter("outline", 1.0)   # éléments dessinés façon Wakfu : déjà encrés
		var small: bool = leaf.begins_with("grass") or leaf.begins_with("flower") or leaf.begins_with("herbe") or leaf.begins_with("fleur") or leaf == "fougeres"
		if rich and DA and t.biome == "Forêt":
			var sway := _plant_sway(leaf, small)
			if sway > 0.0:
				mat.set_shader_parameter("sway", sway)
		# les ponts non plus : le héros marche dessus (il passe devant leur image, AdvIsoActor.set_on_bridge)
		var deck: bool = leaf.begins_with("eau_pont") or leaf.begins_with("eau_passerelle")
		mat.set_shader_parameter("fade_radius", 0.0 if small or deck else 1.2)
		if key2 in ["paysages/event", "paysages/chaudiere", "paysages/ambre", "paysages/maison_herboriste", "paysages/falaise_volcanique", "paysages/volcan", "paysages/arche_ruine", "paysages/forge"] and not GfxQuality.low():
			mat.set_shader_parameter("ember", 1.0)
		if GfxQuality.low() or key2.begins_with("paysages/"):
			mat.set_shader_parameter("outline", 0.0)   # Économie : pas de contour (8 lectures de texture de moins par pixel)
		decor_materials.append(mat)
		quad.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = list.size()
		for i: int in range(list.size()):
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "D_" + key2.replace("/", "_")
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		if small:
			small_decor.append(mmi)
	root.add_child(make_shadows(shadows))
	t["decor_solids"] = dsolids
	return root


## Carte isolée d'un élément de décor (entrée de donjon…), pied en (0, 0, 0), tournée vers la caméra ;
## son matériau s'ajoure autour du héros comme le reste du décor. null si l'image manque.
static func make_card(name: String, width: float) -> MeshInstance3D:
	var tex: Texture2D = decor_texture(name)
	if tex == null:
		return null
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * float(tex.get_height()) / float(tex.get_width()))
	quad.center_offset = Vector3(0.0, quad.size.y * 0.5, 0.0)
	if _decor_shader == null:
		_decor_shader = Shader.new()
		_decor_shader.code = DECOR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _decor_shader
	_bind_daylight(mat)
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("outline", 1.0 if name.contains("_wk/") else 2.2)
	mat.set_shader_parameter("fade_radius", 1.2)
	decor_materials.append(mat)
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.rotation.y = CAM_YAW
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Entrées de donjon dessinées (planche « donjons ») : 11 entrées ordinaires, la forteresse pour les boss,
## et une version fermée (grille, chaînes, sceau) pour celles qui en ont une.
const DUNGEON_ENTRIES := ["donjon_crypte", "donjon_grotte", "donjon_escalier", "donjon_portail", "donjon_arbre",
	"donjon_tour", "donjon_trappe", "donjon_mine", "donjon_temple", "donjon_terrier", "donjon_gouffre"]
const DUNGEON_CLOSED := {"donjon_crypte": "donjon_crypte_ferme", "donjon_grotte": "donjon_grotte_ferme",
	"donjon_portail": "donjon_portail_ferme", "donjon_arbre": "donjon_arbre_ferme"}


## Image de l'entrée d'un donjon de ce biome ("" si la Nation n'en a pas) : choix stable d'après la case du lieu.
static func dungeon_entry(biome: String, key: String, boss: bool, locked: bool) -> String:
	var nat: String = nation_dir(biome)
	if nat == "" or not ResourceLoader.exists(decor_path(nat + "/donjon_crypte")):
		return ""
	var role: String = "donjon_forteresse" if boss else String(DUNGEON_ENTRIES[absi(hash(key)) % DUNGEON_ENTRIES.size()])
	if locked and DUNGEON_CLOSED.has(role):
		role = String(DUNGEON_CLOSED[role])
	return nat + "/" + role


## Passe 03 (04 E) : sprite peint par type de lieu pour la vue Iso — [image, largeur (m)] — à la
## place du marqueur 3D gris (socles, colonnes, cristaux, coffre) qui détonnait au milieu du décor
## peint. [] = pas de carte (l'anneau au sol et l'étiquette suffisent, ex. l'arche des sentiers).
static func poi_card(biome: String, kind: String) -> Array:
	var spec: Array = []
	match kind:
		"combat":
			spec = ["paysages/enclume", 1.9]
		"puzzle":
			spec = ["paysages/grimoire", 1.7]
		"chest":
			spec = ["acc_caisse_ouverte", 1.5]
		"camp":
			spec = ["acc_feu", 1.6]
		"reveal":
			spec = ["paysages/falaise_herbeuse", 2.6]
	if spec.is_empty():
		return []
	var nm: String = String(spec[0])
	if not nm.contains("/"):
		nm = nation_dir(biome) + "/" + nm      # accessoires propres à chaque Nation
	if decor_texture(nm) == null:
		return []
	return [nm, float(spec[1])]


## Taches de sol par contexte (noms des éléments « sol » d'une Nation, répétés = plus fréquents).
const DECALS_FIELD := ["herbe_1", "herbe_2", "herbe_3", "herbe_1", "trefles", "mousse", "paquerettes", "feuilles", "champignons"]
const DECALS_PATH := ["sentier", "cailloux", "pietine", "sentier"]
const DECALS_EDGE := ["racines", "feuilles", "mousse", "champignons"]
## Sol net « façon Wakfu » : seulement des taches claires (fleurs, trèfles), jamais de terre sombre sur l'herbe.
const DECALS_FIELD_WK := ["paquerettes", "trefles", "paquerettes"]
## Taches qui détonnent dans une Nation (scarabées bleus des Sables, feuilles rousses sur la neige des Cimes).
const DECALS_SKIP := {"sables": ["champignons"], "cimes": ["feuilles"]}


## Liste des taches de sol à poser : [image, x, z, taille (m), lacet]. Vide si la Nation n'a pas de planche « sol ».
static func decal_list(t: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var nat: String = String(NATION_DIR.get(String(t["biome"]), ""))
	if nat == "" or not ResourceLoader.exists(DECOR_ROOT + nat + "/sol/herbe_1.png"):
		return out
	var have: Dictionary = {}
	for n: String in DECALS_FIELD + DECALS_PATH + DECALS_EDGE + ["sillons"]:
		have[n] = ResourceLoader.exists(DECOR_ROOT + nat + "/sol/" + n + ".png") and not (DECALS_SKIP.get(nat, []) as Array).has(n)
	var size: Vector2i = t["size"]
	var obstacles: Dictionary = t["obstacles"]
	var paths: Dictionary = t["paths"]
	var hamlet: Dictionary = hamlet_cells(t)
	var cs: float = Adv3DWorld.CELL
	var wk: bool = not tileset_wk(String(t["biome"])).is_empty()
	for cy: int in range(size.y):
		for cx: int in range(size.x):
			var c := Vector2i(cx, cy)
			if not in_zone(t, c) or obstacles.has(c) or t.get("bridge_clear", {}).has(c):
				continue
			var list: Array = DECALS_FIELD
			var p: float = 0.30
			if wk:
				if paths.has(c) or rng.randf() >= 0.12:
					continue
				list = DECALS_FIELD_WK
				p = 1.0
			elif paths.has(c):
				list = DECALS_PATH
				p = 0.16
			else:
				var near_obst: bool = false
				var near_farm: bool = false
				for dn: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					near_obst = near_obst or obstacles.has(c + dn)
					near_farm = near_farm or String(hamlet.get(c + dn, "")).begins_with("farm")
				if near_farm and have["sillons"] and rng.randf() < 0.6:
					list = ["sillons"]
					p = 1.0
				elif near_obst and rng.randf() < 0.4:
					list = DECALS_EDGE
			if rng.randf() >= p:
				continue
			var name: String = String(list[rng.randi_range(0, list.size() - 1)])
			if not have.get(name, false):
				continue
			var ctr := Vector2((float(cx) + 0.5) * cs, (float(cy) + 0.5) * cs)
			out.append([nat + "/sol/" + name, ctr.x + rng.randf_range(-0.9, 0.9), ctr.y + rng.randf_range(-0.9, 0.9),
				rng.randf_range(2.2, 3.8), rng.randf_range(0.0, TAU)])
	return out


static var _decal_shader: Shader = null


## Taches de sol : une MultiMesh de carrés posés à plat par image, sous les cases du combat.
static func build_decals(t: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "GroundDecals"
	var groups: Dictionary = {}
	for e: Array in decal_list(t, rng):
		var key: String = String(e[0])
		if not groups.has(key):
			groups[key] = []
		var sz: float = float(e[3])
		(groups[key] as Array).append(Transform3D(Basis(Vector3.UP, float(e[4])) * Basis.from_scale(Vector3(sz, 1.0, sz)),
			Vector3(float(e[1]), 0.012, float(e[2]))))
	if _decal_shader == null:
		_decal_shader = Shader.new()
		_decal_shader.code = DECAL_SHADER
	for key2: String in groups.keys():
		var tex: Texture2D = decor_texture(key2)
		if tex == null:
			continue
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, 1.0)
		var mat := ShaderMaterial.new()
		mat.shader = _decal_shader
		_bind_daylight(mat, false, String(t["biome"]))
		mat.set_shader_parameter("tex", tex)
		mat.render_priority = -2
		plane.material = mat
		var list: Array = groups[key2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plane
		mm.instance_count = list.size()
		for i: int in range(list.size()):
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "S_" + key2.get_file()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


## Ombres rondes au sol (x, z, rayon) : une MultiMesh de disques dégradés, juste au-dessus du sol.
static func make_shadows(list: Array) -> MultiMeshInstance3D:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = shadow_texture()
	mat.albedo_color = Color(0.06, 0.10, 0.05, 0.55)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = list.size()
	for i: int in range(list.size()):
		var s: Vector3 = list[i]
		var b := Basis(Vector3.UP, CAM_YAW) * Basis.from_scale(Vector3(s.z * 1.25, 1.0, s.z * 0.7))
		mm.set_instance_transform(i, Transform3D(b, Vector3(s.x, 0.02, s.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Shadows"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Disque blanc à bord doux (l'alpha porte l'ombre) : partagé par toutes les ombres rondes.
static func shadow_texture() -> Texture2D:
	if _tex_cache.has("shadow"):
		return _tex_cache["shadow"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.75))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_tex_cache["shadow"] = gt
	return gt
