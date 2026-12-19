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
	"art_roulotte": 3.6, "art_tente": 3.6, "art_tisserand": 3.2, "art_alchimiste": 3.0, "art_annonces": 3.6,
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
	"pine": ["sapin", "sapin_2", "sapin_3", "arbre", "arbre_2"], "rock": ["rocher", "rocher", "rocher_2", "rocher_mousse", "rel_eboulis", "rel_aiguille"],
	"bush": ["buisson", "buisson_2", "buisson_3", "buisson_4"], "stump": ["tronc", "rocher", "souche_champignons"],
	"ruin": ["arche", "borne", "escalier", "statue", "rocher_2", "cairn", "rel_arche", "rel_aiguille"],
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
		"art_alchimiste", "puits", "hab_arbre", "art_annonces", "fontaine", "hab_abandonnee", "pl_sanctuaire", "chapelle",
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
}
## Autour d'un lieu (case d'intérêt), les obstacles à cette distance (en cases) deviennent des bâtisses.
const HAMLET_RADIUS := 3
## Villages (t["villages"]) : rayon, bâtisses, grands bâtiments.
const VILLAGE_RADIUS := 6
const VILLAGE_MAX := 16
const VILLAGE_GRANDS := 4
const VILLAGE_GRAND_RADIUS := 7
const HAMLET_MAX := 6
## Puis, autour du hameau, ce nombre d'obstacles devient champs, meules et clôtures (si la Nation en a).
const FARM_MAX := 4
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
uniform float furnace = 0.0;
global uniform vec4 iso_arena;
global uniform float iso_arena_on;
global uniform float iso_da;
global uniform sampler2D iso_arena_mask;
// Contraste du combat (façon Wakfu) : 0 dans le plateau (forme libre, masque par case), 1 au-dehors.
float arena_out(vec2 p) {
	vec2 uv = (p - iso_arena.xy) / max(iso_arena.zw - iso_arena.xy, vec2(0.001));
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return 1.0; }
	return 1.0 - smoothstep(0.2, 0.75, texture(iso_arena_mask, uv).r);
}
vec3 arena_dim(vec3 col, vec2 p) {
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
vec3 sun_patches(vec3 col, vec2 p, float t) {
	if (daylight < 0.5) { return col; }
	// Deux tailles de taches, même bruit partagé. Les trouées dérivent plus lentement que les feuilles.
	float sky = texture(noise, p * 0.017 + t * vec2(0.005, 0.002)).r;
	float leaf = texture(noise, p * 0.097 + vec2(0.37, 0.19) + t * vec2(0.007, -0.003)).r;
	float gap = smoothstep(0.43, 0.63, sky * 0.72 + leaf * 0.28);
	vec3 sun = iso_da > 1.5 ? vec3(1.05, 1.10, 1.14) : vec3(1.16, 1.095, 1.005);
	vec3 tint = mix(vec3(0.80, 0.86, 0.96), sun, gap);
	// Les plages vertes reçoivent un contre-jour jaune-vert, les ombres restent bleutées.
	if (canopy > 0.5) {
		float rain = smoothstep(0.61, 0.95, sin(t * 0.172 - 1.0));
		tint *= mix(vec3(1.0), vec3(0.75, 0.86, 1.02), rain * (1.0 - iso_arena_on));
		float green = smoothstep(0.0, 0.17, col.g - max(col.r, col.b));
		tint *= mix(vec3(1.0), mix(vec3(0.89, 1.01, 1.06), vec3(1.07, 1.12, 0.98), gap), green);
	}
	// Sur l’île peinte, seuls les rouges et orangés lumineux de la lave et des foyers pulsent.
	if (furnace > 0.5) {
		float heat = smoothstep(0.24, 0.78, col.r - col.b) * smoothstep(0.45, 0.88, col.r);
		float pulse = 0.5 + 0.5 * sin(t * 1.55 + 12.0 * leaf + dot(p, vec2(0.45, 0.31)));
		tint = mix(vec3(0.88, 0.85, 0.98), vec3(1.12, 1.02, 0.94), gap);
		tint += heat * vec3(0.26, 0.48, 0.06) * (0.35 + pulse);
	}
	// La lumière se calme en combat pour laisser la priorité aux cases et aux personnages.
	return col * mix(vec3(1.0), tint, 1.0 - 0.78 * iso_arena_on);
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
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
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
		float phase = dot(foot.xz, vec2(0.41, 0.22)) + TIME * 1.36;
		float wind = sin(phase) + 0.32 * sin(phase * 2.4);
		wind *= 1.0 + 0.66 * smoothstep(0.61, 0.95, sin(TIME * 0.172 - 1.0));
		if (focus_count > 0 && sway > 0.04) {
			vec2 d = foot.xz - focus[0].xz;
			float bend = (1.0 - smoothstep(0.05, 0.90, length(d))) * clamp(6.0 * (d.x - d.y), -1.0, 1.0);
			wind += 4.5 * bend;
		}
		VERTEX.x += sway * wind * (1.0 - UV.y) * (1.0 - UV.y) * (1.0 - iso_arena_on);
	}
	cpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	// léger biais de mipmap : sprites plus nets une fois réduits par la caméra
	vec2 coords = UV;
	if (furnace > 0.5 && ember > 0.0) {
		coords.x += sin(TIME * 4.0 + 33.0 * UV.y) * 0.005 * sin(PI * UV.y) * (1.0 - iso_arena_on);
	}
	vec4 c = texture(tex, coords, -0.7);
	// Les filets d'eau ou de roche en fusion défilent à l'intérieur du dessin.
	// La rive, la silhouette et les pierres gardent leurs coordonnées.
	if (torrent > 0.0) {
		float mineral = furnace > 0.5 ? c.r - c.b : c.b - c.r;
		float ribbon = smoothstep(0.12, 0.52, mineral) * smoothstep(0.45, 0.92, furnace > 0.5 ? c.r : c.b);
		float fall = texture(noise, vec2(3.2 * UV.x, UV.y - TIME * torrent)).r;
		float streak = smoothstep(0.39, 0.72, fall);
		c.rgb += mix(vec3(0.33, 0.34, 0.27), vec3(0.29, 0.50, 0.09), furnace) * ribbon * (streak - 0.20) * (1.0 - iso_arena_on);
	}
	// Contour encré façon Wakfu : un liseré sombre et chaud autour de la silhouette (8 voisins).
	if (outline > 0.0 && c.a < 0.5) {
		vec2 d = outline / vec2(textureSize(tex, 0));
		float an = 0.0;
		an = max(an, texture(tex, UV + vec2(d.x, 0.0)).a);
		an = max(an, texture(tex, UV - vec2(d.x, 0.0)).a);
		an = max(an, texture(tex, UV + vec2(0.0, d.y)).a);
		an = max(an, texture(tex, UV - vec2(0.0, d.y)).a);
		an = max(an, texture(tex, UV + d * 0.7).a);
		an = max(an, texture(tex, UV - d * 0.7).a);
		an = max(an, texture(tex, UV + vec2(d.x, -d.y) * 0.7).a);
		an = max(an, texture(tex, UV + vec2(-d.x, d.y) * 0.7).a);
		if (an > 0.5) { c = vec4(0.11, 0.07, 0.05, an); }
	} else if (outline > 0.0) {
		// volume : haut éclairé et doré, pied plus sombre ; lumière chaude (pas sur l'île peinte : outline = 0)
		c.rgb *= mix(0.86, 1.07, 1.0 - UV.y) * vec3(1.04, 1.0, 0.93);
	}
	// Sur les calques peints et les évents, isoler la zone déjà lumineuse.
	if (ember != 0.0 && iso_arena_on < 1.0) {
		bool hot = ember > 0.0;
		float chroma = hot ? c.r - c.b : c.b - c.g;
		float lit = smoothstep(0.17, 0.56, chroma) * smoothstep(0.32, 0.88, hot ? c.r : c.b);
		float phase = dot(foot.xz, vec2(0.71, 0.31)) + TIME * (hot ? 3.2 : 1.5);
		float flare = 0.54 + 0.28 * sin(phase + 7.0 * UV.y) + 0.18 * sin(2.4 * phase + 12.0 * UV.x);
		c.rgb += (hot ? vec3(0.24, 0.10, 0.01) : vec3(0.10, 0.07, 0.22)) * lit * flare * (1.0 - iso_arena_on);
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
		ivec2 q = ivec2(FRAGCOORD.xy) % 4;
		if (BAYER[q.y * 4 + q.x] / 16.0 < fade * 0.72) { discard; }
	}
	// Le même rayon traverse un arbre découpé et son fond peint, sans couture de lumière.
	vec3 ray = -INV_VIEW_MATRIX[2].xyz;
	vec2 ground_p = cpos.xz - ray.xz * (cpos.y / min(ray.y, -0.05));
	ALBEDO = arena_dim(sun_patches(c.rgb, ground_p, TIME), foot.xz);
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
	decor_materials.clear()
	small_decor.clear()
	_small_shown = true
	if BoardArt.is_painted(zone_id):
		return build_painted(zone_id)
	var t: Dictionary = AdventureTerrain.zone_terrain(zone_id)
	_village_stubs(t)     # P7.1 : relier les bâtisses des villages au réseau de sentiers (îles en tuiles)
	var root := Node3D.new()
	root.name = "IsoWorld"
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(zone_id.hash()) + 77031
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
	ALBEDO = arena_dim(sun_patches(c.rgb * 0.95, wpos.xz, TIME), wpos.xz);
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
	ALBEDO = arena_dim(sun_patches(c.rgb, wpos.xz, TIME), wpos.xz);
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
	float n = texture(noise, (cell + 0.5) * step_m * 0.018 + vec2(0.61, 0.27)).r;
	float h = hash(cell + vec2(3.0, 11.0));
	if (h < 0.05) { return 2.0; }                 // tuile fleurie
	if (h < 0.09) { return 5.0; }
	if (n < 0.40) { return 0.0; }
	if (n < 0.56) { return 1.0; }
	if (n < 0.70) { return 3.0; }
	return 4.0;                                   // zone d'un sol voisin (mélange entre Nations)
}

vec3 crisp_ground(vec2 s, vec2 dx, vec2 dy) {
	vec2 cell = floor(s);
	vec2 f = s - cell;
	vec2 tc = (cell + 0.5) * step_m;
	vec4 m = texture(mask, (tc - mask_origin) / mask_size);
	// sentier décidé par tuile (bord franc, comme les pavés de Wakfu), légèrement irrégulier
	float pv = m.r + (hash(cell + vec2(5.0, 9.0)) - 0.5) * 0.22;
	bool path = pv > 0.5;
	vec3 col = path ? tile(6.0 + floor(hash(cell + vec2(17.0, 3.0)) * 2.99), f, dx, dy)
		: tile(pick_zone(cell), f, dx, dy);
	// léger liseré d'herbe surélevée sur le bord des pavés voisins de l'herbe
	if (path) {
		vec2 e = min(f, 1.0 - f);
		float edge = 1.0 - smoothstep(0.0, 0.07, min(e.x, e.y));
		col *= 1.0 - edge * 0.12;
	}
	vec4 mc = texture(mask, (wpos.xz - mask_origin) / mask_size);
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
		float grain = texture(noise, wpos.xz * 0.23).r;
		float bank = smoothstep(0.01, 0.44, mc.b + 0.12 * (grain - 0.5));
		float verge = (1.0 - smoothstep(0.05, 0.33, abs(mc.r - 0.5))) * smoothstep(0.28, 0.65, grain);
		// De petites langues de mousse ou de scories recouvrent le bord des pavés.
		// Ombre de la ramure ou dépôt de cendres autour des massifs, calculé
		// dans le masque du terrain et indépendant du zoom.
		float shade = smoothstep(0.03, 0.96, mc.a + (grain - 0.5) * 0.28);
		vec3 natural = col;
		if (path && verge > 0.02) {
			natural = mix(col, tile(pick_zone(cell), f, dx, dy), 0.46 * verge);
		}
		if (region < 1.5) {
			natural *= mix(vec3(1.0), vec3(0.56, 0.81, 0.89), shade);
			natural *= mix(vec3(1.0), vec3(0.70, 0.93, 1.08), bank);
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

void fragment() {
	vec2 s = wpos.xz / step_m;
	vec2 dx = dFdx(s) * sharpen;
	vec2 dy = dFdy(s) * sharpen;
	if (crisp > 0.5) {
		ALBEDO = arena_dim(sun_patches(crisp_ground(s, dx, dy), wpos.xz, TIME), wpos.xz);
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
	ALBEDO = arena_dim(sun_patches(col, wpos.xz, TIME), wpos.xz);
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
		col = mix(col, foam, glint * depth * 0.20 * (1.0 - iso_arena_on));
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
	ALBEDO = arena_dim(clamp(col, 0.0, 1.0), wpos.xz);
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


## Masque du sol flouté. R = sentier, G = contact, B = lit, A = ombre portée.
static func ground_mask(t: Dictionary) -> ImageTexture:
	var size: Vector2i = t["size"]
	var ext := Vector2i(size.x + RING * 2, size.y + RING * 2)
	var img := Image.create(ext.x, ext.y, false, Image.FORMAT_RGBA8)
	var paths: Dictionary = t["paths"]
	var obstacles: Dictionary = t["obstacles"]
	var water: Dictionary = _surface_water(t)
	var cover: Dictionary = {}
	if t.get("biome", "") in LANDMARKS and not GfxQuality.low():
		for o: Vector2i in obstacles:
			# Lumière depuis la gauche, ombre déportée vers la droite.
			for dx: int in range(-1, 3):
				for dy: int in range(-2, 2):
					var weight := maxf(0.0, 1.0 - Vector2(dx - 0.52, dy + 0.52).length() / 2.15)
					var to := o + Vector2i(dx, dy)
					cover[to] = maxf(float(cover.get(to, 0.0)), weight)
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


