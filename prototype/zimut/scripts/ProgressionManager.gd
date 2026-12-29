extends Node
## ProgressionManager.gd — Progression, sauvegardes, XP et inventaire.
##
## - 5 parties (slots) maximum, stockées dans user://saves/
## - Chaque partie : une ÉQUIPE (3 persos + équipement), un INVENTAIRE de loots et un
##   ROSTER : la progression de chacune des 8 classes (niveau, XP, points de
##   caractéristiques investis / à dépenser — voir ClassRules.gd)
## - Chaque victoire rapporte de l'XP (tous les persos, les classes hors équipe en
##   reçoivent une part) et 1-4 loots avec rareté (voir ItemRules.gd)
## - Le niveau des ennemis suit le niveau moyen de l'équipe (plus de mur de difficulté)

signal progression_changed()

const SAVE_DIR := "user://saves"
const MAX_SAVES := 5
const START_LEVEL := 1
const BOSS_EVERY := 4

## Version d'équilibrage des données (classes 1..100, ennemis 1..150, points de sorts).
## Les anciennes sauvegardes (< 15) sont converties au chargement (ensure_roster).
const BALANCE_VERSION := 15

## Combats de la frontière nécessaires par niveau sur l'ANCIENNE échelle 1..50
## (index = ancien niveau). La table actuelle (niveaux 1..100) en est dérivée :
## chaque niveau demande moitié moins de combats mais il y en a deux fois plus.
const OLD_LEVEL_COMBATS: PackedInt32Array = [
	0, 3, 3, 3, 3, 3, 3, 3, 3, 3,
	3, 3, 3, 4, 4, 5, 5, 6, 7, 8,
	9, 10, 12, 14, 16, 18, 21, 24, 27, 31,
	35, 40, 45, 51, 57, 64, 71, 79, 87, 96,
	105, 115, 125, 136, 147, 158, 170, 182, 194, 207,
	200,
]
## Palier XP du roster par niveau (index = niveau) et combats par niveau :
## construits dans _build_level_tables() (≈ 2 400 combats pour passer de 1 à 100).
var LEVEL_XP: PackedInt32Array = PackedInt32Array()
var LEVEL_COMBATS: PackedInt32Array = PackedInt32Array()

## Ancien niveau (1..50) -> niveau actuel (1..100), pour la migration des sauvegardes
## et les niveaux écrits « en dur » (zones d'aventure, villes de conquête).
static func level_from_old(old_level: int) -> int:
	return clampi(roundi(1.0 + float(old_level - 1) * 99.0 / 49.0), 1, ClassRules.MAX_LEVEL)

## Niveau des zones d'aventure/conquête : les anciens niveaux 10..25 deviennent 1..100
## (courbe douce pour garder des débuts faciles : première zone = niveau 1).
static func zone_level(old_level: int) -> int:
	var t: float = clampf(float(old_level - 10) / 15.0, 0.0, 1.3)
	return clampi(roundi(1.0 + 99.0 * pow(t, 1.5)), 1, ClassRules.ENEMY_MAX_LEVEL)

## V19 : montée de niveau trop rapide au début (3 niveaux en 4 combats) : les premiers niveaux
## demandent EARLY_XP_MULT_START fois plus de combats, effet qui s'estompe jusqu'au niveau EARLY_XP_MULT_END.
const EARLY_XP_MULT_START := 2.0
const EARLY_XP_MULT_END := 30

static func _early_xp_mult(lv: int) -> float:
	var t: float = clampf(float(lv - 1) / float(EARLY_XP_MULT_END - 1), 0.0, 1.0)
	return lerpf(EARLY_XP_MULT_START, 1.0, t)

## Combats (à gain d'XP plein) nécessaires pour passer de `lv` à `lv + 1` : suite géométrique
## de XP_CURVE_FIRST (niveau 1) à XP_CURVE_LAST (niveau 100). Monter devient donc toujours plus
## long, et de plus en plus vite : la raison est constante (≈ ×1,036 par niveau).
static func combats_at(lv: int) -> float:
	var ratio: float = pow(ClassRules.XP_CURVE_LAST / ClassRules.XP_CURVE_FIRST, 1.0 / float(ClassRules.MAX_LEVEL - 1))
	return ClassRules.XP_CURVE_FIRST * pow(ratio, float(clampi(lv, 1, ClassRules.MAX_LEVEL) - 1))

func _build_level_tables() -> void:
	LEVEL_XP = PackedInt32Array()
	LEVEL_COMBATS = PackedInt32Array()
	LEVEL_XP.resize(ClassRules.MAX_LEVEL + 2)
	LEVEL_COMBATS.resize(ClassRules.MAX_LEVEL + 2)
	var acc: float = 0.0
	for lv: int in range(1, ClassRules.MAX_LEVEL + 1):
		var c: float = combats_at(lv)
		LEVEL_COMBATS[lv] = maxi(2, roundi(c))
		LEVEL_XP[lv] = roundi(acc)
		acc += c * float(_combat_xp_raw(lv)) * ClassRules.FIGHT_XP_MULT
	LEVEL_XP[ClassRules.MAX_LEVEL + 1] = roundi(acc)
	LEVEL_COMBATS[ClassRules.MAX_LEVEL + 1] = LEVEL_COMBATS[ClassRules.MAX_LEVEL]

## Ancienne courbe (avant V92), conservée pour convertir les sauvegardes : palier XP cumulé du niveau `level`.
func _legacy_xp_for_level(level: int) -> int:
	var acc: float = 0.0
	var need_prev: int = 0
	for lv: int in range(1, mini(level, ClassRules.MAX_LEVEL + 1)):
		var ol: float = 1.0 + float(lv - 1) * 49.0 / 99.0
		var i0: int = clampi(int(floor(ol)), 1, 49)
		var c_old: float = lerpf(float(OLD_LEVEL_COMBATS[i0]), float(OLD_LEVEL_COMBATS[i0 + 1]), ol - float(i0))
		var need: int = maxi(2, roundi(c_old * 0.5 * _early_xp_mult(lv)))
		if lv > 1:
			need = maxi(need, need_prev)
		need_prev = need
		acc += float(need) * float(_combat_xp_raw(lv)) * ClassRules.FIGHT_XP_MULT
	return roundi(acc)

## Convertit une XP de l'ancienne courbe vers la nouvelle en gardant le niveau et la fraction de barre.
func _convert_legacy_xp(level: int, xp: int) -> int:
	var lvl: int = clampi(level, 1, ClassRules.MAX_LEVEL)
	var old_cur: int = _legacy_xp_for_level(lvl)
	var old_nxt: int = _legacy_xp_for_level(lvl + 1)
	var frac: float = clampf(float(xp - old_cur) / float(maxi(1, old_nxt - old_cur)), 0.0, 0.999)
	var new_cur: int = xp_for_level(lvl)
	return new_cur + roundi(frac * float(xp_for_level(lvl + 1) - new_cur))

## XP de base d'un combat de niveau `fight_level` (avant FIGHT_XP_MULT et réglage de vitesse).
func _combat_xp_raw(fight_level: int) -> int:
	var lv: int = clampi(fight_level, 1, ClassRules.ENEMY_MAX_LEVEL)
	var gain: float = ClassRules.XP_PER_COMBAT_BASE * pow(ClassRules.XP_PER_COMBAT_GROWTH, float(lv - 1) * 0.5)
	return roundi(clampf(gain, ClassRules.XP_PER_COMBAT_FLOOR, ClassRules.XP_PER_COMBAT_CEIL))

## Biomes : cycle des combats. Chaque biome dure BOSS_EVERY combats, le dernier
## étant le boss du biome. Les types viennent de la colonne « Biome » de ennemis.txt.
const BIOME_ORDER: Array[String] = ["Forêt", "Montagne", "Désert"]

## Donjon : après un cycle complet des 3 biomes (12 combats), l'équipe entre dans
## le donjon — 4 salles thématiques : la salle de chaque biome (au niveau boss),
## puis la salle finale avec le big boss (Roi Squelette). Le cycle recommence
## ensuite en Forêt avec des ennemis plus forts (la difficulté suit l'équipe).
const DONJON_EVERY := 12
const DONJON_ORDER: Array[String] = ["Forêt", "Montagne", "Désert", "Donjon"]
const BIOME_LABEL := {"Forêt": "Forêt de Zimut", "Montagne": "Pics de Zimut", "Désert": "Dunes de Zimut", "Donjon": "Donjon de Zimut"}
## Types d'ennemis par biome (2 par biome, tirés de ennemis.txt).
const BIOME_ENEMIES := {
	"Forêt": ["Gobelin", "Loup"],
	"Montagne": ["Troll", "Squelette"],
	"Désert": ["Squelette", "Dragonnet"],
	"Donjon": ["Squelette", "Dragonnet"],
}
## Boss nommé de chaque biome (lignes « Boss ... » de ennemis.txt).
const BIOME_BOSSES := {
	"Forêt": "Gobelin Roi",
	"Montagne": "Troll Géant",
	"Désert": "Dragon",
	"Donjon": "Squelette Seigneur",
}
## Ressources de craft butinables (clé -> label).
const RESOURCE_LABEL := {"Fer": "Fer", "Bois": "Bois", "Cuir": "Cuir", "Magie": "Magie", "Venin": "Venin"}
## Quantités de ressources lâchées par un combat (par ennemi vaincu).
const RESOURCE_DROPS := {"Fer": 4, "Bois": 3, "Cuir": 3, "Magie": 2, "Venin": 1}

## Conquête : probabilité d'une contre-attaque ennemie après une bataille
## gagnée, et durée du pillage (en batailles) d'une ville ravagée.
## La capitale (id "capitale") ne peut JAMAIS être attaquée.
const CONQUEST_COUNTERATTACK_CHANCE := 0.35
const CONQUEST_RAVAGE_BATTLES := 3

## Siège d’une ville adverse (rouge) : 4 batailles — 3 plateaux de mobs
## de champs puis le plateau du boss. Une ville neutre (grise) se prend
## en une seule bataille de mobs.
const CONQUEST_SIEGE_BATTLES := 4

## ══════════════════════════════════════════════════════════════════════
## MODE AVENTURE — catalogue officiel (même format que la Conquête).
## La carte d’Aventure est LE MÊME MONDE que la carte de Conquête, vu au
## sol : chaque zone est rattachée à un biome et peut « révéler » des
## villes de CONQUEST_CITIES, marquées « discovered » côté Conquête
## (condition pour les attaquer — pont inter-modes).
##
## Zone : id -> { name, biome, size:[w,h], start:[x,y],
##               unlock: id de zone précédente ("" = départ),
##               reveals: [villes CONQUEST_CITIES révélées en l’explorant] }
## POI  : position "x,y" -> { kind, name, level, desc }
##   kind ∈ combat | chest | puzzle | camp (repos) | reveal (belvédère) | exit
## ADVENTURE_FOG_RADIUS : rayon de brouillard de guerre révélé autour du héros.
## ══════════════════════════════════════════════════════════════════════
const ADVENTURE_FOG_RADIUS := 2
## Les combats d'Aventure et de Conquête partagent leurs gains (XP, objets, or,
## ressources) mais n'avancent pas la campagne du mode Tactique. false = ancien comportement.
const CAMPAIGN_FIGHTS_ISOLATED := true
const ADVENTURE_BASE_XP := 60

## Monde d'Aventure façon Dofus Touch : chaque zone est une « carte » posée sur une
## grille du monde (`grid` = [x, y]). Deux cartes voisines (N/E/S/O) sont reliées par
## une porte au milieu du bord de l'île : on change de carte en y marchant.
## La grille suit la géographie de la Conquête : forêts à l'ouest, montagnes au nord,
## désert à l'est, Donjon au sud. `blend` = biome voisin qui déborde sur un côté de la
## carte (lisière). `key_poi` = combat qui ouvre les routes vers les cartes plus
## difficiles (les cartes de niveau égal ou inférieur restent toujours ouvertes).
## `unlock` est conservé pour les anciennes sauvegardes (voyage rapide).
const ADVENTURE_ZONES := {
	# V81 : UNE grande zone instanciée par NATION, reliées par 1 à 2 portails
	# maximum (cases de grille adjacentes), dans l'ordre de progression des niveaux.
	# V567 : 13 cartes (Arènes et Aimants insérées), grille en « U » sans voisinage parasite.
	# V542 : cartes agrandies (92 × 56) pour accueillir châteaux, murailles, marchés, hameaux et relief.
	# Les anciennes petites cartes (foret_ronces, lisiere_col, cretes_givre, piemont_ocre)
	# ont été fondues dans la zone de leur nation.
	"foret_sylve": {
		"name": "Grande Forêt de la Sylve", "biome": "Forêt", "size": [92, 56], "shape": "ile", "grid": [0, 0],
		"start": [3, 6], "unlock": "", "key_poi": "10,3",
		"reveals": ["clairiere", "village_brume", "pont_mousse", "abbaye_ronce", "ruines_lierre", "citadelle_ronce", "marais_spectres", "vieille_tour", "fort_racine", "bois_lune", "sanctuaire_mousse", "hutaie_doree"],
	},
	"brasier_cendres": {
		"name": "Terres de Cendre", "biome": "Brasier", "size": [92, 56], "shape": "ile", "grid": [1, 0],
		"start": [3, 6], "unlock": "foret_sylve", "key_poi": "9,6", "reveals": ["fort_cendre", "citadelle_sable", "cratere_forges", "fournaise"],
	},
	"brumes_marais": {
		"name": "Marais des Brumes", "biome": "Brumes", "size": [92, 56], "shape": "ile", "grid": [2, 0],
		"start": [3, 6], "unlock": "brasier_cendres", "key_poi": "9,3", "reveals": ["village_brume", "marais_spectres", "bois_lune", "riziere_brume"],
	},
	# V567 : Nation du Champion, entre les Brumes et les Pics.
	"arenes_cite": {
		"name": "Cité des Arènes", "biome": "Arènes", "size": [92, 56], "shape": "ile", "grid": [3, 0],
		"start": [3, 6], "unlock": "brumes_marais", "key_poi": "9,4", "reveals": ["forum_vainqueurs", "ecuries_chars", "caserne_gladiateurs", "grand_colisee"],
	},
	"montagne_pics": {
		"name": "Hauts Pics du Givre", "biome": "Montagne", "size": [92, 56], "shape": "ile", "grid": [4, 0],
		"start": [3, 6], "unlock": "arenes_cite", "key_poi": "8,3",
		"reveals": ["hameau_pin", "col_givre", "garnison", "mine_cristal", "bastion_orage", "forge_givre", "pic_foudroyant", "observatoire", "temple_soleil", "fort_cendre", "refuge_corniche", "tour_guet_givre"],
	},
	# V567 : Nation du Magnétiseur, entre les Pics et le Plateau des Vents.
	"aimants_mines": {
		"name": "Mines Aimantées", "biome": "Aimants", "size": [92, 56], "shape": "ile", "grid": [5, 0],
		"start": [3, 6], "unlock": "montagne_pics", "key_poi": "9,4", "reveals": ["puits_aimant", "galerie_limaille", "fonderie_polaire", "forteresse_magnetique"],
	},
	"vents_plateau": {
		"name": "Plateau des Vents", "biome": "Vents", "size": [92, 56], "shape": "ile", "grid": [6, 0],
		"start": [3, 6], "unlock": "aimants_mines", "key_poi": "9,4", "reveals": ["bastion_orage", "pic_foudroyant", "moulin_vents", "autel_vent"],
	},
	"ombres_necropole": {
		"name": "Nécropole d'Ombre", "biome": "Ombres", "size": [92, 56], "shape": "ile", "grid": [6, 1],
		"start": [3, 6], "unlock": "vents_plateau", "key_poi": "8,4", "reveals": ["abbaye_ronce", "citadelle_ronce", "ruines_lierre", "crypte_oubliee"],
	},
	"desert_dunes": {
		"name": "Dunes Perdues", "biome": "Désert", "size": [92, 56], "shape": "ile", "grid": [6, 2],
		"start": [3, 6], "unlock": "ombres_necropole", "key_poi": "6,4", "reveals": ["oasis", "caravanserail", "tour_sable", "caravane_dunes"],
	},
	"marees_cotes": {
		"name": "Côtes des Marées", "biome": "Marées", "size": [92, 56], "shape": "ile", "grid": [5, 2],
		"start": [3, 6], "unlock": "desert_dunes", "key_poi": "9,3", "reveals": ["port_sable", "caravanserail", "phare_perle", "havre_maree"],
	},
	"cristaux_caverne": {
		"name": "Caverne de Cristal", "biome": "Cristaux", "size": [92, 56], "shape": "ile", "grid": [4, 2],
		"start": [3, 6], "unlock": "marees_cotes", "key_poi": "9,4", "reveals": ["mine_cristal", "forge_givre", "geode_eclat", "spire_prisme"],
	},
	"rouages_atelier": {
		"name": "Ateliers des Rouages", "biome": "Rouages", "size": [92, 56], "shape": "ile", "grid": [3, 2],
		"start": [3, 6], "unlock": "cristaux_caverne", "key_poi": "9,4", "reveals": ["atelier_cuivre", "citadelle_engrenages", "hangar_engrenages", "tour_horloger"],
	},
	"portes_donjon": {
		"name": "Portes du Donjon", "biome": "Donjon", "size": [30, 21], "shape": "ile", "grid": [2, 2],
		"start": [3, 6], "unlock": "rouages_atelier", "key_poi": "8,4",
		"reveals": ["donjon_roi", "citadelle_sable", "port_sable"],
	},
}

const ADVENTURE_POIS := {
	# V81 : une grande zone par nation — le donjon de la Nation occupe le coin lointain
	# (30,18), les anciennes cartes fondues ont leurs lieux déplacés dans la zone mère.
	"foret_sylve": {
		"6,2": {"kind": "puzzle", "name": "Sanctuaire des runes", "level": 1,
			"desc": "De vieilles runes attendent une réponse."},
		"10,3": {"kind": "combat", "name": "Camp gobelin", "level": 1,
			"desc": "Des gobelins ont dressé leurs tentes."},
		"4,6": {"kind": "chest", "name": "Coffre moussu", "level": 1,
			"desc": "Un coffre à demi enseveli sous la mousse."},
		"8,8": {"kind": "camp", "name": "Source claire", "level": 1,
			"desc": "Un endroit sûr pour reprendre souffle."},
		"12,8": {"kind": "reveal", "name": "Belvédère de la Sylve", "level": 1,
			"desc": "Du haut de l’arbre, la vallée se dévoile."},
		"3,2": {"kind": "puzzle", "name": "Cercle des pierres chantantes", "level": 1,
			"desc": "Des menhirs s'illuminent puis se taisent."},
		"8,15": {"kind": "combat", "name": "Tanière du sanglier", "level": 2,
			"desc": "Un grand sanglier défend sa bauge."},
		"16,10": {"kind": "combat", "name": "Embuscade sous les pins", "level": 2,
			"desc": "Des brigands guettent le sentier."},
		"21,16": {"kind": "combat", "name": "Meute de loups gris", "level": 3,
			"desc": "Des hurlements montent des fourrés."},
		"15,18": {"kind": "camp", "name": "Clairière des lucioles", "level": 1,
			"desc": "Des lucioles dansent autour d'un feu tranquille."},
		"28,6": {"kind": "chest", "name": "Souche creuse", "level": 2,
			"desc": "Quelque chose brille au fond de la souche."},
		"27,18": {"kind": "chest", "name": "Cache du bûcheron", "level": 2,
			"desc": "Un coffre dissimulé sous des fagots."},
		# venus de foret_ronces (donjon de la Nation Sylvestre en 30,18)
		"45,27": {"kind": "combat", "guardian": "Forêt", "name": "Donjon de la Nation Sylvestre", "level": 12,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Sève."},
		"33,9": {"kind": "combat", "name": "Embûche de ronces", "level": 6,
			"desc": "Quelque chose remue sous les ronces."},
		"36,15": {"kind": "puzzle", "name": "Autel du Lierre", "level": 6,
			"desc": "L’autel du Lierre pose son énigme."},
		"39,21": {"kind": "chest", "name": "Cachette du braconnier", "level": 6,
			"desc": "Un vieux sac oublié sous une racine."},
		"42,12": {"kind": "combat", "name": "Patrouille de la Citadelle", "level": 10,
			"desc": "Des soldats des Ronces rôdent ici."},
		"48,6": {"kind": "puzzle", "name": "Dalles du cloître", "level": 6,
			"desc": "Neuf dalles gravées, certaines éteintes."},
		"30,24": {"kind": "camp", "name": "Feu de camp des pèlerins", "level": 6,
			"desc": "Des braises encore tièdes sous un abri de ronces."},
		# venus de lisiere_col
		"36,30": {"kind": "combat", "name": "Loups de la lisière", "level": 9,
			"desc": "Une meute garde le passage vers les hauteurs."},
		"42,30": {"kind": "chest", "name": "Cabane du bûcheron", "level": 9,
			"desc": "Une cabane abandonnée, la porte entrouverte."},
		"50,24": {"kind": "puzzle", "name": "Totem des deux versants", "level": 9,
			"desc": "Les runes du totem s'allument tour à tour."},
		"50,12": {"kind": "reveal", "name": "Mirador de la lisière", "level": 9,
			"desc": "D'ici, forêts et sommets se partagent l'horizon."},
		"45,33": {"kind": "camp", "name": "Halte des colporteurs", "level": 9,
			"desc": "Un abri de toile où l'on échange les nouvelles."},
	},
	"brasier_cendres": {
		"45,27": {"kind": "combat", "guardian": "Brasier", "name": "Donjon de la Nation Brasier", "level": 19,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Braise."},
		"4,3": {"kind": "combat", "name": "Lieutenants de braise", "level": 13, "desc": "Des soldats de feu montent la garde."},
		"9,6": {"kind": "combat", "name": "Golem de lave", "level": 19, "desc": "Un colosse de roche en fusion."},
		"3,8": {"kind": "chest", "name": "Forge abandonnée", "level": 13, "desc": "Une forge oubliée, encore tiède."},
		"10,2": {"kind": "puzzle", "name": "Brasero oraculaire", "level": 13, "desc": "Les flammes posent une question."},
		"12,8": {"kind": "reveal", "name": "Cratère-belvédère", "level": 13, "desc": "Du bord du cratère on voit loin."},
		"6,6": {"kind": "camp", "name": "Source chaude", "level": 13, "desc": "Une source bienfaisante."},
	},
	"brumes_marais": {
		"45,27": {"kind": "combat", "guardian": "Brumes", "name": "Donjon de la Nation Brumes", "level": 26,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Lune-des-Marais."},
		"4,3": {"kind": "combat", "name": "Rôdeurs brumeux", "level": 20, "desc": "Des formes se glissent dans la brume."},
		"9,3": {"kind": "combat", "name": "Liche du marais", "level": 26, "desc": "Un mort-vivant garde le marais."},
		"3,8": {"kind": "chest", "name": "Coffre englouti", "level": 20, "desc": "Un coffre à moitié enfoui dans la vase."},
		"10,2": {"kind": "puzzle", "name": "Champignon sage", "level": 20, "desc": "Un grand champignon pose une devinette."},
		"12,8": {"kind": "reveal", "name": "Arbre des esprits", "level": 20, "desc": "On voit loin depuis ses branches."},
		"6,6": {"kind": "camp", "name": "Cabane sur pilotis", "level": 20, "desc": "Un refuge au-dessus de l'eau."},
	},
	"montagne_pics": {
		"8,3": {"kind": "combat", "name": "Caverne du Troll", "level": 34,
			"desc": "Un troll garde le passage."},
		"3,6": {"kind": "puzzle", "name": "Runes du Col", "level": 34,
			"desc": "Des runes gelées à déchiffrer."},
		"10,8": {"kind": "chest", "name": "Grotte au cristal", "level": 34,
			"desc": "Un éclat de cristal brille au fond."},
		"12,2": {"kind": "reveal", "name": "Panneau du Givre", "level": 34,
			"desc": "Tout le massif s’étale sous vos yeux."},
		"4,2": {"kind": "puzzle", "name": "Orgue de glace", "level": 34,
			"desc": "Des stalactites résonnent au gré du vent."},
		"8,6": {"kind": "camp", "name": "Refuge du berger", "level": 34,
			"desc": "Une cabane de pierre, un poêle et du thé chaud."},
		# venus de cretes_givre (donjon de la Nation Cimes en 30,18)
		"45,27": {"kind": "combat", "guardian": "Montagne", "name": "Donjon de la Nation Cimes", "level": 41,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Givre."},
		"33,9": {"kind": "combat", "name": "Sentinelles de glace", "level": 39,
			"desc": "Des silhouettes figées bougent quand on approche."},
		"39,15": {"kind": "combat", "name": "Troll des crêtes", "level": 41,
			"desc": "Un troll énorme réclame un droit de passage."},
		"36,21": {"kind": "puzzle", "name": "Miroirs de givre", "level": 39,
			"desc": "Seize miroirs de glace, la plupart ternis."},
		"42,21": {"kind": "chest", "name": "Cache du contrebandier", "level": 39,
			"desc": "Un coffre arrimé sous un surplomb."},
		"48,9": {"kind": "reveal", "name": "Aiguille des Crêtes", "level": 39,
			"desc": "Le plus haut sommet de Zimut."},
		"30,27": {"kind": "camp", "name": "Grotte tiède", "level": 39,
			"desc": "Une source chaude fume au fond de la grotte."},
		# venus de piemont_ocre
		"36,30": {"kind": "combat", "name": "Pillards du piémont", "level": 37,
			"desc": "Des pillards rançonnent les caravanes."},
		"42,33": {"kind": "puzzle", "name": "Stèle des caravaniers", "level": 37,
			"desc": "Une stèle gravée d'une question."},
		"50,30": {"kind": "chest", "name": "Sacoche du muletier", "level": 37,
			"desc": "Une sacoche tombée d'un bât."},
		"48,24": {"kind": "reveal", "name": "Promontoire ocre", "level": 37,
			"desc": "Les dunes s'étendent jusqu'à la mer."},
		"24,30": {"kind": "camp", "name": "Bivouac des canyons", "level": 37,
			"desc": "Un feu à l'abri du vent des canyons."},
	},
	"vents_plateau": {
		"45,27": {"kind": "combat", "guardian": "Vents", "name": "Donjon de la Nation Vents", "level": 55,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre d'Azur."},
		"4,3": {"kind": "combat", "name": "Garde aérienne", "level": 49, "desc": "Des sentinelles ailées patrouillent."},
		"9,4": {"kind": "combat", "name": "Harpies du plateau", "level": 55, "desc": "Les harpies défendent leur nid."},
		"3,8": {"kind": "chest", "name": "Nid d'aigle", "level": 49, "desc": "Un nid garni de trouvailles."},
		"10,2": {"kind": "puzzle", "name": "Totem du souffle", "level": 49, "desc": "Le totem murmure une énigme."},
		"12,8": {"kind": "reveal", "name": "Tour des vents", "level": 49, "desc": "Une tour qui domine les nuages."},
		"6,6": {"kind": "camp", "name": "Abri de plume", "level": 49, "desc": "Un abri contre les rafales."},
	},
	"ombres_necropole": {
		"45,27": {"kind": "combat", "guardian": "Ombres", "name": "Donjon de la Nation Ombres", "level": 62,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre d'Ébène."},
		"4,3": {"kind": "combat", "name": "Assassins des ombres", "level": 56, "desc": "Des silhouettes jaillissent des tombes."},
		"8,4": {"kind": "combat", "name": "Spectre gardien", "level": 62, "desc": "Le gardien de la nécropole."},
		"3,8": {"kind": "chest", "name": "Caveau scellé", "level": 56, "desc": "Un caveau dont le sceau a cédé."},
		"10,2": {"kind": "puzzle", "name": "Obélisque funèbre", "level": 56, "desc": "L'obélisque exige une réponse."},
		"12,8": {"kind": "reveal", "name": "Tour du corbeau", "level": 56, "desc": "Un perchoir sur la nécropole."},
		"6,6": {"kind": "camp", "name": "Crypte tranquille", "level": 56, "desc": "Un coin de calme parmi les stèles."},
	},
	"desert_dunes": {
		"45,27": {"kind": "combat", "guardian": "Désert", "name": "Donjon de la Nation Sables", "level": 69,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre d'Ocre."},
		"6,4": {"kind": "combat", "name": "Squelettes des sables", "level": 63,
			"desc": "Des ossements s’animent à votre approche."},
		"9,2": {"kind": "puzzle", "name": "Obélisque Solaire", "level": 63,
			"desc": "L’obélisque attend sa constellation."},
		"3,8": {"kind": "chest", "name": "Épave du convoi", "level": 63,
			"desc": "Les restes d’un convoi ensevelis."},
		"12,8": {"kind": "reveal", "name": "Mirador du Désert", "level": 63,
			"desc": "Un mirador dominant les Dunes."},
		"8,8": {"kind": "puzzle", "name": "Mosaïque du soleil", "level": 63,
			"desc": "Seize tuiles de verre attendent la lumière."},
		"2,2": {"kind": "camp", "name": "Puits de l'oasis", "level": 63,
			"desc": "Une eau fraîche au fond d'un puits de grès."},
	},
	"marees_cotes": {
		"45,27": {"kind": "combat", "guardian": "Marées", "name": "Donjon de la Nation Marées", "level": 76,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Corail."},
		"4,3": {"kind": "combat", "name": "Pirates des marées", "level": 70, "desc": "Des pirates ont jeté l'ancre."},
		"9,3": {"kind": "combat", "name": "Crabe titan", "level": 76, "desc": "Un crabe gigantesque garde la crique."},
		"3,8": {"kind": "chest", "name": "Épave échouée", "level": 70, "desc": "Une épave pleine de butin."},
		"10,2": {"kind": "puzzle", "name": "Phare muet", "level": 70, "desc": "Le gardien du phare pose une devinette."},
		"12,8": {"kind": "reveal", "name": "Grand phare", "level": 70, "desc": "Du phare, on voit tout le littoral."},
		"6,6": {"kind": "camp", "name": "Plage abritée", "level": 70, "desc": "Une crique calme pour souffler."},
	},
	"cristaux_caverne": {
		"45,27": {"kind": "combat", "guardian": "Cristaux", "name": "Donjon de la Nation Cristaux", "level": 83,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Prisme."},
		"4,3": {"kind": "combat", "name": "Mineurs cristallins", "level": 77, "desc": "Des ouvriers de cristal veillent."},
		"9,4": {"kind": "combat", "name": "Golem prismatique", "level": 83, "desc": "Le gardien lumineux de la caverne."},
		"3,8": {"kind": "chest", "name": "Géode brisée", "level": 77, "desc": "Une géode pleine d'éclats précieux."},
		"10,2": {"kind": "puzzle", "name": "Miroir d'améthyste", "level": 77, "desc": "Le cristal pose son énigme."},
		"12,8": {"kind": "reveal", "name": "Dôme de cristal", "level": 77, "desc": "Une vue sur toute la caverne."},
		"6,6": {"kind": "camp", "name": "Grotte tiède", "level": 77, "desc": "Un coin chaud et abrité."},
	},
	"rouages_atelier": {
		"45,27": {"kind": "combat", "guardian": "Rouages", "name": "Donjon de la Nation Rouages", "level": 91,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre d'Airain."},
		"4,3": {"kind": "combat", "name": "Gobelins mécaniciens", "level": 84, "desc": "Des bricoleurs testent leurs inventions sur les visiteurs."},
		"9,4": {"kind": "combat", "name": "Colosse d'engrenages", "level": 91, "desc": "Une machine géante garde la grande forge."},
		"3,8": {"kind": "chest", "name": "Caisse d'outils scellée", "level": 84, "desc": "Une caisse pleine de pièces rares."},
		"10,2": {"kind": "puzzle", "name": "Tableau de commande", "level": 84, "desc": "Des cadrans à régler dans le bon ordre."},
		"12,8": {"kind": "reveal", "name": "Pont de l'horloger", "level": 84, "desc": "Le toit de l'atelier domine la région."},
		"6,6": {"kind": "camp", "name": "Chaufferie tiède", "level": 84, "desc": "Une chaudière ronronne : on s'y réchauffe."},
	},
	"portes_donjon": {
		"8,4": {"kind": "combat", "name": "Garde des Portes", "level": 92,
			"desc": "Les squelettes de la garde royale veillent encore."},
		"4,8": {"kind": "combat", "name": "Crypte oubliée", "level": 100,
			"desc": "Quelque chose gratte sous la dalle."},
		"3,3": {"kind": "puzzle", "name": "Sceau des Portes", "level": 92,
			"desc": "Sept sceaux à rallumer dans le bon ordre."},
		"12,3": {"kind": "chest", "name": "Ossuaire", "level": 92,
			"desc": "Des offrandes oubliées parmi les os."},
		"10,8": {"kind": "reveal", "name": "Tour de guet morte", "level": 92,
			"desc": "Du sommet, le Donjon du Roi Squelette."},
		"2,2": {"kind": "camp", "name": "Brasero des pèlerins", "level": 92,
			"desc": "Une flamme bleue qui ne s'éteint jamais."},
	},
	"arenes_cite": {
		"45,27": {"kind": "combat", "guardian": "Arènes", "name": "Donjon de la Nation Arènes", "level": 33,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre de Gloire."},
		"4,3": {"kind": "combat", "name": "Recrues de la lice", "level": 27, "desc": "De jeunes gladiateurs cherchent un adversaire digne de ce nom."},
		"9,4": {"kind": "combat", "name": "Champion du Grand Colisée", "level": 33, "desc": "Le favori de la foule garde la porte de la cité."},
		"3,8": {"kind": "chest", "name": "Coffre des trophées", "level": 27, "desc": "Les prix des tournois d'antan."},
		"10,2": {"kind": "puzzle", "name": "Stèle des vainqueurs", "level": 27, "desc": "Les gradins posent leur énigme au visiteur."},
		"12,8": {"kind": "reveal", "name": "Gradins supérieurs", "level": 27, "desc": "Du haut des gradins, toute la cité se dévoile."},
		"6,6": {"kind": "camp", "name": "Thermes des lutteurs", "level": 27, "desc": "Bains chauds et massages : on y panse ses plaies."},
	},
	"aimants_mines": {
		"45,27": {"kind": "combat", "guardian": "Aimants", "name": "Donjon de la Nation Aimants", "level": 48,
			"desc": "Quatre salles de plus en plus dures ; le Gardien veille sur la Pierre Polaire."},
		"4,3": {"kind": "combat", "name": "Mineurs aimantés", "level": 42, "desc": "Leur pioche colle à tout ce qui est en fer, y compris votre armure."},
		"9,4": {"kind": "combat", "name": "Golem de magnétite", "level": 48, "desc": "Un géant de minerai aimanté barre la grande galerie."},
		"3,8": {"kind": "chest", "name": "Wagonnet renversé", "level": 42, "desc": "Un wagonnet plein de minerai rare."},
		"10,2": {"kind": "puzzle", "name": "Boussoles affolées", "level": 42, "desc": "Des aiguilles à orienter vers le bon pôle."},
		"12,8": {"kind": "reveal", "name": "Chevalement de la mine", "level": 42, "desc": "Le chevalement domine toutes les galeries."},
		"6,6": {"kind": "camp", "name": "Cantine des mineurs", "level": 42, "desc": "Une soupe chaude et un poêle de fonte."},
	},
}

## Énigmes officielles des POI « puzzle » (clé = "zone,x,y").
## Énigmes officielles des POI « puzzle » (clé = "zone,x,y").
##   type « riddle » (défaut) : question, réponse + choix (la réponse tapée est aussi
##     acceptée, sans tenir compte des accents, majuscules ni articles) ;
##   type « runes »  : mémoire — reproduire une suite de `length` runes ;
##   type « lights » : dalles — allumer toutes les dalles d'une grille `size`×`size`
##     (toucher une dalle bascule aussi ses voisines), mélangée en `scramble` coups.
const ADVENTURE_PUZZLES := {
	"foret_sylve,6,2": {"type": "riddle", "text": "Je grandis quand on me nourrit, mais je meurs si l’on me donne à boire. Qui suis-je ?",
		"answer": "Le feu", "choices": ["Le feu", "L'arbre", "Le vent"], "wrong": "Les runes restent muettes."},
	"foret_sylve,36,15": {"type": "riddle", "text": "Plus j’ai de gardiens, moins je vaux. Moins j’en ai, plus je vaux. Qui suis-je ?",
		"answer": "Le secret", "choices": ["Le secret", "Le trésor", "La promesse"], "wrong": "L’autel garde son silence."},
	"montagne_pics,3,6": {"type": "riddle", "text": "Je brille sans brûler, je fuis sans marcher, je reviens chaque nuit. Qui suis-je ?",
		"answer": "La lune", "choices": ["La lune", "L'étoile filante", "Le feu follet"], "wrong": "Le givre dévore la réponse."},
	"desert_dunes,9,2": {"type": "riddle", "text": "On me jette car je perds ma valeur ; on me ramasse car j’en gagne une autre. Qui suis-je ?",
		"answer": "Une pièce de monnaie", "choices": ["Une pièce de monnaie", "Une graine", "Un os"], "wrong": "L’obélisque reste ténébreux."},
	# Planche Sylvestre v2 : les deux énigmes de la place (V103)
	"foret_sylve,40,30": {"type": "runes", "length": 4,
		"text": "Les menhirs s'illuminent un à un. Reproduisez leur chant dans le même ordre.",
		"wrong": "Les menhirs se taisent… et recommencent leur chant."},
	"foret_sylve,54,30": {"type": "riddle", "text": "Je grandis quand on me nourrit, mais je meurs si l’on me donne à boire. Qui suis-je ?",
		"answer": "Le feu", "choices": ["Le feu", "L'arbre", "Le vent"], "wrong": "Les runes restent muettes."},
	# Planche des Cimes (V103)
	"montagne_pics,56,45": {"type": "lights", "size": 4, "scramble": 5,
		"text": "Faites briller les seize miroirs. Chaque miroir touché bascule aussi ses voisins.",
		"wrong": "Le givre recouvre les miroirs."},
	"montagne_pics,52,20": {"type": "runes", "length": 6,
		"text": "Le vent joue un air sur les stalactites. Rejouez la mélodie note après note.",
		"wrong": "La glace grince : fausse note. Écoutez de nouveau."},
	"montagne_pics,20,67": {"type": "riddle", "text": "Je n'ai ni bouche ni voix, et pourtant je réponds à qui m'appelle dans la montagne. Qui suis-je ?",
		"answer": "L'écho", "choices": ["L'écho", "Le vent", "Le torrent"], "wrong": "La stèle reste silencieuse."},
	"foret_sylve,3,2": {"type": "runes", "length": 4,
		"text": "Les pierres du cercle s'allument une à une. Reproduisez leur chant dans le même ordre.",
		"wrong": "Les pierres se taisent… et recommencent leur chant."},
	"foret_sylve,48,6": {"type": "lights", "size": 3, "scramble": 3,
		"text": "Allumez les neuf dalles. Toucher une dalle bascule aussi ses voisines (haut, bas, gauche, droite).",
		"wrong": "Les dalles s'éteignent dans un soupir de pierre."},
	"montagne_pics,4,2": {"type": "runes", "length": 6,
		"text": "Le vent joue un air sur les stalactites. Rejouez la mélodie note après note.",
		"wrong": "La glace grince : fausse note. Écoutez de nouveau."},
	"desert_dunes,8,8": {"type": "lights", "size": 4, "scramble": 4,
		"text": "Faites briller les seize tuiles de la mosaïque. Chaque tuile entraîne ses voisines.",
		"wrong": "Le soleil se voile sur la mosaïque."},
	"foret_sylve,50,24": {"type": "runes", "length": 5,
		"text": "Le totem fait briller ses runes une à une. Rejouez la même suite.",
		"wrong": "Le totem s'éteint. Il recommence…"},
	"montagne_pics,36,21": {"type": "lights", "size": 4, "scramble": 5,
		"text": "Faites briller les seize miroirs. Chaque miroir touché bascule aussi ses voisins.",
		"wrong": "Le givre recouvre les miroirs."},
	"montagne_pics,42,33": {"type": "riddle", "text": "Je n'ai ni bouche ni voix, et pourtant je réponds à qui m'appelle dans la montagne. Qui suis-je ?",
		"answer": "L'écho", "choices": ["L'écho", "Le vent", "Le torrent"], "wrong": "La stèle reste silencieuse."},
	"portes_donjon,3,3": {"type": "runes", "length": 7,
		"text": "Les sept sceaux s'allument dans un ordre précis. Rallumez-les dans le même ordre.",
		"wrong": "Les sceaux se referment avec un grondement."},
	"vents_plateau,10,2": {"type": "riddle", "text": "Je traverse les montagnes sans bouger de ma place et je dévore la forêt sans dent. Qui suis-je ?",
		"answer": "Le vent", "choices": ["Le vent", "Le feu", "Le torrent"], "wrong": "Le totem reste silencieux."},
	"brumes_marais,10,2": {"type": "riddle", "text": "Plus il y a de moi, moins tu vois. Qui suis-je ?",
		"answer": "La brume", "choices": ["La brume", "La lumière", "La nuit"], "wrong": "Le champignon vire au gris."},
	"brasier_cendres,10,2": {"type": "riddle", "text": "Je nais du bois, je meurs de l'eau, et je laisse la cendre derrière moi. Qui suis-je ?",
		"answer": "Le feu", "choices": ["Le feu", "La fumée", "La lave"], "wrong": "Le brasero crache des étincelles."},
	"ombres_necropole,10,2": {"type": "runes", "length": 6,
		"text": "Les runes de l'obélisque s'éveillent une à une. Rejouez leur ordre sans faillir.",
		"wrong": "L'obélisque se tait, puis recommence."},
	"cristaux_caverne,10,2": {"type": "lights", "size": 4, "scramble": 5,
		"text": "Faites briller les seize facettes du miroir. Chaque facette touchée bascule ses voisines.",
		"wrong": "Le miroir s'éteint dans un tintement."},
	"marees_cotes,10,2": {"type": "riddle", "text": "Je monte et je descends sans jamais bouger d'un pas, deux fois par jour. Qui suis-je ?",
		"answer": "La marée", "choices": ["La marée", "Le courant", "La vague"], "wrong": "Le phare reste éteint."},
	"rouages_atelier,10,2": {"type": "runes", "length": 6,
		"text": "Les voyants du tableau s'allument un à un. Rejouez la séquence sans vous tromper.",
		"wrong": "Le tableau grésille, puis redémarre."},
	"arenes_cite,10,2": {"type": "riddle", "text": "Plus on me gagne, plus on me risque ; la foule me donne et la foule me reprend. Qui suis-je ?",
		"answer": "La gloire", "choices": ["La gloire", "L'or", "La victoire"], "wrong": "Les gradins sifflent votre réponse."},
	"aimants_mines,10,2": {"type": "lights", "size": 4, "scramble": 5,
		"text": "Alignez les seize boussoles sur le pôle. Chaque aiguille tournée entraîne ses voisines.",
		"wrong": "Les aiguilles s'affolent et repartent dans tous les sens."},
}


## Catalogue officiel des villes de Conquête (la carte de ConquestMapUI en est
## dérivée) : id -> { name, kind, biome, level }.
##   capital : imprenable, quartier général ;
##   neutral : 1 bataille de mobs ;
##   enemy   : siège en 4 batailles (3 mobs + boss du biome) ;
##   donjon_roi : objectif final, débloqué quand tout l'empire est conquis.
## Niveaux conseillés : plafonnés selon la distance à la capitale (voir test_conquest_roads :
## 5 / 18 / 30 / 45 / 60 / 85 / 120 aux étapes 1 à 7), pour que la courbe suive les routes.
const CONQUEST_CITIES := {
	"capitale":     {"name": "Sylve-Cœur",      "kind": "capital",    "biome": "Forêt",     "level": 0},
	"clairiere":    {"name": "Clairière d'Aube", "kind": "neutral",   "biome": "Forêt",     "level": 1},
	"vieille_tour": {"name": "Vieille Tour",     "kind": "enemy",     "biome": "Forêt",     "level": 6},
	"pont_mousse":  {"name": "Pont-Mousse",      "kind": "neutral",   "biome": "Forêt",     "level": 3},
	"fort_racine":  {"name": "Fort Racine",       "kind": "enemy",     "biome": "Forêt",     "level": 15},
	"hameau_pin":   {"name": "Hameau du Pin",    "kind": "neutral",   "biome": "Montagne",  "level": 26},
	"garnison":    {"name": "Garnison des Pics", "kind": "enemy",     "biome": "Montagne",  "level": 40},
	"oasis":        {"name": "Oasis Perdue",      "kind": "neutral",   "biome": "Désert",    "level": 55},
	"tour_sable":   {"name": "Tour des Sables",  "kind": "enemy",     "biome": "Désert",    "level": 72},
	"donjon_roi":   {"name": "Donjon du Roi Squelette", "kind": "enemy", "biome": "Donjon", "level": 100},
	"village_brume": {"name": "Village des Brumes", "kind": "neutral", "biome": "Brumes", "level": 3},
	"ruines_lierre": {"name": "Ruines du Lierre", "kind": "enemy", "biome": "Ombres", "level": 10},
	"abbaye_ronce": {"name": "Abbaye des Ronces", "kind": "neutral", "biome": "Ombres", "level": 15},
	"citadelle_ronce": {"name": "Citadelle des Ronces", "kind": "enemy", "biome": "Ombres", "level": 20},
	"col_givre": {"name": "Col du Givre", "kind": "neutral", "biome": "Montagne", "level": 33},
	"mine_cristal": {"name": "Mine de Cristal", "kind": "enemy", "biome": "Cristaux", "level": 47},
	"bastion_orage": {"name": "Bastion de l'Orage", "kind": "enemy", "biome": "Vents", "level": 30},
	"caravanserail": {"name": "Caravansérail Rouge", "kind": "neutral", "biome": "Marées", "level": 72},
	"observatoire": {"name": "Observatoire Solaire", "kind": "neutral", "biome": "Désert", "level": 81},
	"port_sable": {"name": "Port des Sables", "kind": "enemy", "biome": "Marées", "level": 90},
	"bois_lune": {"name": "Bois de Lune", "kind": "neutral", "biome": "Brumes", "level": 26},
	"sanctuaire_mousse": {"name": "Sanctuaire Moussu", "kind": "neutral", "biome": "Forêt", "level": 18},
	"forge_givre": {"name": "Forge du Givre", "kind": "enemy", "biome": "Cristaux", "level": 81},
	"pic_foudroyant": {"name": "Pic Foudroyant", "kind": "enemy", "biome": "Vents", "level": 45},
	"marais_spectres": {"name": "Marais des Spectres", "kind": "neutral", "biome": "Brumes", "level": 40},
	"fort_cendre": {"name": "Fort des Cendres", "kind": "enemy", "biome": "Brasier", "level": 30},
	"temple_soleil": {"name": "Temple du Soleil", "kind": "neutral", "biome": "Désert", "level": 100},
	"citadelle_sable": {"name": "Citadelle de Sable", "kind": "enemy", "biome": "Brasier", "level": 45},
	"atelier_cuivre": {"name": "Atelier de Cuivre", "kind": "neutral", "biome": "Rouages", "level": 95},
	"citadelle_engrenages": {"name": "Citadelle des Engrenages", "kind": "enemy", "biome": "Rouages", "level": 115},
	"hutaie_doree": {"name": "Hutaie Dorée", "kind": "neutral", "biome": "Forêt", "level": 10},
	"moulin_vents": {"name": "Moulin des Vents", "kind": "neutral", "biome": "Vents", "level": 20},
	"autel_vent": {"name": "Autel du Vent", "kind": "enemy", "biome": "Vents", "level": 35},
	"refuge_corniche": {"name": "Refuge de la Corniche", "kind": "neutral", "biome": "Montagne", "level": 30},
	"tour_guet_givre": {"name": "Tour de Guet du Givre", "kind": "enemy", "biome": "Montagne", "level": 42},
	"geode_eclat": {"name": "Géode de l'Éclat", "kind": "neutral", "biome": "Cristaux", "level": 50},
	"spire_prisme": {"name": "Spire du Prisme", "kind": "enemy", "biome": "Cristaux", "level": 78},
	"crypte_oubliee": {"name": "Crypte Oubliée", "kind": "enemy", "biome": "Ombres", "level": 26},
	"riziere_brume": {"name": "Rizière des Brumes", "kind": "neutral", "biome": "Brumes", "level": 32},
	"cratere_forges": {"name": "Cratère des Forges", "kind": "neutral", "biome": "Brasier", "level": 38},
	"fournaise": {"name": "Fournaise Éternelle", "kind": "enemy", "biome": "Brasier", "level": 60},
	"caravane_dunes": {"name": "Caravane des Dunes", "kind": "neutral", "biome": "Désert", "level": 76},
	"phare_perle": {"name": "Phare de la Perle", "kind": "neutral", "biome": "Marées", "level": 75},
	"havre_maree": {"name": "Havre des Marées", "kind": "neutral", "biome": "Marées", "level": 95},
	"hangar_engrenages": {"name": "Hangar des Engrenages", "kind": "neutral", "biome": "Rouages", "level": 85},
	"tour_horloger": {"name": "Tour du Grand Horloger", "kind": "enemy", "biome": "Rouages", "level": 110},
	# V567 : villes des Arènes et des Aimants
	"forum_vainqueurs": {"name": "Forum des Vainqueurs", "kind": "neutral", "biome": "Arènes", "level": 28},
	"ecuries_chars": {"name": "Écuries des Chars", "kind": "neutral", "biome": "Arènes", "level": 32},
	"caserne_gladiateurs": {"name": "Caserne des Gladiateurs", "kind": "enemy", "biome": "Arènes", "level": 38},
	"grand_colisee": {"name": "Grand Colisée", "kind": "enemy", "biome": "Arènes", "level": 52},
	"puits_aimant": {"name": "Puits de l'Aimant", "kind": "neutral", "biome": "Aimants", "level": 44},
	"galerie_limaille": {"name": "Galerie de Limaille", "kind": "neutral", "biome": "Aimants", "level": 50},
	"fonderie_polaire": {"name": "Fonderie Polaire", "kind": "enemy", "biome": "Aimants", "level": 62},
	"forteresse_magnetique": {"name": "Forteresse Magnétique", "kind": "enemy", "biome": "Aimants", "level": 74},
}

## Récompense de première annexion : chaque lieu offre un petit butin
## thématique, crédité une seule fois lorsque la ville rejoint l'empire.
const CONQUEST_CITY_REWARDS := {
	"clairiere": {"name": "Réserve des bûcherons", "resources": {"Bois": 12}, "gold": 35},
	"vieille_tour": {"name": "Coffre de la garnison", "resources": {"Fer": 10}, "gold": 55},
	"pont_mousse": {"name": "Péage du vieux pont", "resources": {"Cuir": 8}, "gold": 45},
	"fort_racine": {"name": "Arsenal de Racine", "resources": {"Fer": 16}, "gold": 70},
	"hameau_pin": {"name": "Réserve des montagnards", "resources": {"Bois": 10, "Cuir": 5}, "gold": 45},
	"garnison": {"name": "Dépôt militaire", "resources": {"Fer": 18}, "gold": 80},
	"oasis": {"name": "Cargaison de l'oasis", "resources": {"Venin": 5}, "gold": 90},
	"tour_sable": {"name": "Butin du Dragon des dunes", "resources": {"Magie": 8, "Fer": 8}, "gold": 110},
	"donjon_roi": {"name": "Trésor du Roi Squelette", "resources": {"Magie": 20, "Venin": 15, "Fer": 15}, "gold": 500},
	"village_brume": {"name": "Herbes des brumes", "resources": {"Venin": 8}, "gold": 40},
	"ruines_lierre": {"name": "Reliques du Lierre", "resources": {"Magie": 6}, "gold": 60},
	"abbaye_ronce": {"name": "Offrandes de l'abbaye", "resources": {"Magie": 5, "Bois": 5}, "gold": 55},
	"citadelle_ronce": {"name": "Trésor des Ronces", "resources": {"Fer": 12, "Cuir": 8}, "gold": 95},
	"col_givre": {"name": "Cristaux du col", "resources": {"Magie": 7}, "gold": 65},
	"mine_cristal": {"name": "Filon de cristal", "resources": {"Magie": 12, "Fer": 6}, "gold": 100},
	"bastion_orage": {"name": "Réserves du bastion", "resources": {"Fer": 15, "Bois": 8}, "gold": 100},
	"caravanserail": {"name": "Caisse des marchands", "resources": {"Cuir": 8}, "gold": 120},
	"observatoire": {"name": "Fragments stellaires", "resources": {"Magie": 10}, "gold": 110},
	"port_sable": {"name": "Cargaison des pirates", "resources": {"Cuir": 12, "Venin": 5}, "gold": 140},
	"bois_lune": {"name": "Sève de lune", "resources": {"Bois": 12, "Magie": 4}, "gold": 70},
	"sanctuaire_mousse": {"name": "Reliques du sanctuaire", "resources": {"Magie": 8, "Venin": 4}, "gold": 80},
	"forge_givre": {"name": "Caisse de la forge", "resources": {"Fer": 18, "Magie": 5}, "gold": 130},
	"pic_foudroyant": {"name": "Cœur de foudre", "resources": {"Magie": 12, "Fer": 10}, "gold": 150},
	"marais_spectres": {"name": "Essences spectrales", "resources": {"Venin": 12, "Magie": 5}, "gold": 90},
	"fort_cendre": {"name": "Réserve de cendre", "resources": {"Fer": 20, "Venin": 8}, "gold": 160},
	"temple_soleil": {"name": "Offrande solaire", "resources": {"Magie": 15}, "gold": 150},
	"citadelle_sable": {"name": "Trésor de la Citadelle", "resources": {"Fer": 20, "Cuir": 12, "Magie": 8}, "gold": 220},
	"atelier_cuivre": {"name": "Caisse de pièces détachées", "resources": {"Fer": 14, "Cuir": 6}, "gold": 120},
	"citadelle_engrenages": {"name": "Coffre du Grand Horloger", "resources": {"Fer": 24, "Magie": 10}, "gold": 260},
	"hutaie_doree": {"name": "Miellier doré", "resources": {"Bois": 14, "Magie": 3}, "gold": 65},
	"moulin_vents": {"name": "Farine du moulin", "resources": {"Bois": 8, "Cuir": 5}, "gold": 55},
	"autel_vent": {"name": "Offrande des Cimes venteuses", "resources": {"Magie": 10, "Fer": 6}, "gold": 100},
	"refuge_corniche": {"name": "Provisions des guides", "resources": {"Cuir": 7, "Fer": 6}, "gold": 70},
	"tour_guet_givre": {"name": "Réserve de la guette", "resources": {"Fer": 14, "Bois": 6}, "gold": 95},
	"geode_eclat": {"name": "Éclat brut", "resources": {"Magie": 9}, "gold": 85},
	"spire_prisme": {"name": "Prisme taillé", "resources": {"Magie": 16}, "gold": 150},
	"crypte_oubliee": {"name": "Trésor de la Crypte", "resources": {"Magie": 10, "Fer": 8}, "gold": 90},
	"riziere_brume": {"name": "Récolte de la rizière", "resources": {"Venin": 10, "Bois": 6}, "gold": 75},
	"cratere_forges": {"name": "Lingots du cratère", "resources": {"Fer": 12, "Venin": 4}, "gold": 105},
	"fournaise": {"name": "Cœur de la Fournaise", "resources": {"Fer": 22, "Magie": 6}, "gold": 200},
	"caravane_dunes": {"name": "Balles de la caravane", "resources": {"Cuir": 10, "Venin": 6}, "gold": 125},
	"phare_perle": {"name": "Nacre du phare", "resources": {"Cuir": 9, "Magie": 4}, "gold": 120},
	"havre_maree": {"name": "Cale du havre", "resources": {"Cuir": 14}, "gold": 130},
	"hangar_engrenages": {"name": "Caisse de prototypes", "resources": {"Fer": 12, "Cuir": 8}, "gold": 140},
	"tour_horloger": {"name": "Chronomètre du Grand Horloger", "resources": {"Fer": 26, "Magie": 12}, "gold": 280},
	"forum_vainqueurs": {"name": "Couronnes de laurier", "resources": {"Cuir": 8}, "gold": 60},
	"ecuries_chars": {"name": "Harnais d'apparat", "resources": {"Cuir": 10, "Bois": 4}, "gold": 70},
	"caserne_gladiateurs": {"name": "Armurerie de la caserne", "resources": {"Fer": 12, "Cuir": 8}, "gold": 110},
	"grand_colisee": {"name": "Trésor des jeux", "resources": {"Cuir": 14, "Fer": 10}, "gold": 190},
	"puits_aimant": {"name": "Minerai aimanté", "resources": {"Fer": 12}, "gold": 70},
	"galerie_limaille": {"name": "Sacs de limaille", "resources": {"Fer": 14, "Magie": 3}, "gold": 85},
	"fonderie_polaire": {"name": "Lingots polaires", "resources": {"Fer": 20, "Magie": 6}, "gold": 160},
	"forteresse_magnetique": {"name": "Cœur de magnétite", "resources": {"Fer": 24, "Magie": 10}, "gold": 230},
}

## Routes de la carte : on ne peut attaquer qu'une ville RELIÉE par route à
## son territoire (arbre technologique spatial). Les routes suivent la géographie de
## la carte peinte. Le Donjon n'ouvre qu'une fois tout le monde de Zimut tenu.
const CONQUEST_ROUTES: Array = [
	["capitale", "clairiere"], ["capitale", "pont_mousse"], ["clairiere", "vieille_tour"],
	["clairiere", "fort_racine"], ["pont_mousse", "fort_racine"], ["vieille_tour", "fort_racine"],
	["vieille_tour", "bastion_orage"], ["bastion_orage", "pic_foudroyant"], ["pic_foudroyant", "col_givre"],
	["fort_racine", "ruines_lierre"], ["pont_mousse", "sanctuaire_mousse"], ["sanctuaire_mousse", "ruines_lierre"],
	["ruines_lierre", "village_brume"], ["village_brume", "bois_lune"], ["bois_lune", "marais_spectres"],
	["sanctuaire_mousse", "village_brume"], ["sanctuaire_mousse", "fort_cendre"], ["fort_cendre", "citadelle_sable"],
	["village_brume", "citadelle_sable"], ["ruines_lierre", "citadelle_ronce"], ["citadelle_ronce", "abbaye_ronce"],
	["abbaye_ronce", "bois_lune"], ["fort_racine", "hameau_pin"], ["hameau_pin", "col_givre"],
	["col_givre", "mine_cristal"], ["mine_cristal", "garnison"], ["citadelle_ronce", "hameau_pin"],
	["col_givre", "donjon_roi"], ["garnison", "donjon_roi"], ["tour_sable", "donjon_roi"],
	["garnison", "tour_sable"], ["mine_cristal", "oasis"], ["abbaye_ronce", "observatoire"],
	["oasis", "temple_soleil"], ["temple_soleil", "tour_sable"], ["oasis", "observatoire"],
	["oasis", "caravanserail"], ["caravanserail", "observatoire"], ["caravanserail", "port_sable"],
	["port_sable", "tour_sable"], ["forge_givre", "caravanserail"], ["forge_givre", "marais_spectres"],
	["tour_sable", "citadelle_engrenages"], ["atelier_cuivre", "citadelle_engrenages"], ["tour_sable", "atelier_cuivre"],
	["sanctuaire_mousse", "hutaie_doree"], ["bastion_orage", "moulin_vents"], ["pic_foudroyant", "autel_vent"],
	["hameau_pin", "refuge_corniche"], ["col_givre", "tour_guet_givre"], ["mine_cristal", "geode_eclat"],
	["forge_givre", "spire_prisme"], ["citadelle_ronce", "crypte_oubliee"], ["bois_lune", "riziere_brume"],
	["fort_cendre", "cratere_forges"], ["citadelle_sable", "fournaise"], ["temple_soleil", "caravane_dunes"],
	["caravanserail", "phare_perle"], ["port_sable", "havre_maree"], ["atelier_cuivre", "hangar_engrenages"],
	["citadelle_engrenages", "tour_horloger"],
	# V567 : Arènes (depuis les Brumes et le Col du Givre) et Aimants (depuis le Col et le Pic Foudroyant)
	["village_brume", "forum_vainqueurs"], ["forum_vainqueurs", "ecuries_chars"], ["forum_vainqueurs", "caserne_gladiateurs"],
	["caserne_gladiateurs", "grand_colisee"], ["ecuries_chars", "col_givre"],
	["col_givre", "puits_aimant"], ["puits_aimant", "galerie_limaille"], ["galerie_limaille", "fonderie_polaire"],
	["fonderie_polaire", "forteresse_magnetique"], ["pic_foudroyant", "galerie_limaille"],
]

## Bâtiments de ressources constructibles dans les villes conquises.
## type -> { label, coûts (ressources), or, production par bataille gagnée }
const CONQUEST_BUILDINGS := {
	"scierie":  {"label": "Scierie",  "cost": {"Bois": 12},               "gold": 40,  "yield": {"Bois": 3}},
	"mine":     {"label": "Mine",     "cost": {"Fer": 12},                "gold": 60,  "yield": {"Fer": 3}},
	"tannerie": {"label": "Tannerie", "cost": {"Cuir": 12},               "gold": 50,  "yield": {"Cuir": 3}},
	"cabane":   {"label": "Cabane des mages", "cost": {"Magie": 8},        "gold": 90,  "yield": {"Magie": 2}},
	"verger":   {"label": "Verger",   "cost": {"Bois": 8, "Venin": 4},    "gold": 70,  "yield": {"Venin": 2}},
	"muraille": {"label": "Muraille (+6 défense)", "cost": {"Fer": 15},     "gold": 60,  "yield": {}},
}
## +1 niveau d'ennemi toutes les N victoires (la difficulté monte doucement)
const DIFFICULTY_CREEP_EVERY := 25

## Niveau de combat par défaut quand aucun n'est connu (combat rapide).
const DEFAULT_FIGHT_LEVEL := 20
const CLASS_ORDER: Array[String] = ["Tank", "Assassin", "Chasseur", "Mage", "Druide", "Heal", "Invocateur", "Sylvain", "Géomancien", "Artificier", "Champion", "Magnétiseur"]

## Emplacements d'équipement par personnage (clé -> type d'item accepté)
const EQUIP_SLOTS := {
	"arme": ["Arme (1 main)", "Arme (2 mains)", "Épée (1 main)", "Épée (2 mains)",
		"Bâton (1 main)", "Bâton (2 mains)", "Arc", "Hache (1 main)", "Hache (2 mains)"],
	"bouclier": ["Bouclier"],
	"casque": ["Casque", "Chapeau"],
	"armure": ["Armure"],
	"bottes": ["Bottes"],
	"bague": ["Bague", "Anneau", "Accessoire"],
	"collier": ["Collier", "Amulette"],
	"gants": ["Gants"],
	"boucle_oreille": ["Boucle d'oreille"],
	"cape": ["Cape"],
}

var _items_catalog: Array = []   # entrées stuff.txt normalisées
var _class_table: Dictionary = {}   # classe -> { niveau(int) -> ligne }
var _enemy_rows: Array = []         # lignes de ennemis.txt
var _spell_levels: Dictionary = {}  # classe -> [{ "name", "level" }]
var _craft_recipes: Array = []     # lignes de craft.txt normalisées
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_build_level_tables()
	for cid: String in CONQUEST_CITIES.keys():
		ConquestSystem.city_names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
	_load_items_catalog()
	_load_class_table()
	_load_enemy_rows()
	_load_spell_levels()
	_load_craft_recipes()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

# ═══════════════════════════════════════════════════════════════════════════
#  Catalogue d'items (stuff.txt)
# ═══════════════════════════════════════════════════════════════════════════

func _load_items_catalog() -> void:
	_items_catalog = []
	var file := FileAccess.open("res://data/stuff.txt", FileAccess.READ)
	if file == null:
		push_warning("stuff.txt introuvable — catalogue d'items vide")
		return
	var content := file.get_as_text()
	file.close()
	var lines := content.split("\n")
	if lines.size() < 2:
		return
	for i: int in range(1, lines.size()):
		var line: String = lines[i].strip_edges()
		if line.is_empty():
			continue
		var cols := line.split(",")
		if cols.size() < 8:
			continue
		var lvl: int = 1
		if cols.size() > 2:
			lvl = int(cols[2].strip_edges()) if cols[2].strip_edges().is_valid_int() else 1
		_items_catalog.append({
			"type": cols[0].strip_edges(),
			"name": cols[1].strip_edges(),
			"level": lvl,
			"force": _stat(cols, 3),
			"intelligence": _stat(cols, 4),
			"agility": _stat(cols, 5),
			"wisdom": _stat(cols, 6),
			"vita": _stat(cols, 7),
			"defense": _stat(cols, 8),
			"effect": _effect_col(cols),
			"material": cols[10].strip_edges() if cols.size() > 10 and ["fer", "cuir", "tissu"].has(cols[10].strip_edges()) else "",
		})

## L'effet est en colonne 9 ; la colonne 10 est la matière (fer, cuir, tissu ou -).
func _effect_col(cols: PackedStringArray) -> String:
	return String(cols[9].strip_edges()) if cols.size() > 9 else ""

func _stat(cols: PackedStringArray, idx: int) -> int:
	if cols.size() <= idx:
		return 0
	var v: String = cols[idx].strip_edges()
	return int(v) if v.is_valid_int() else 0

# ═══════════════════════════════════════════════════════════════════════════
#  Gestion des parties (slots)
# ═══════════════════════════════════════════════════════════════════════════

## Liste des parties existantes : [{ "id": int, "name": String, "level": int,
## "victories": int, "timestamp": String }]. Les slots vides sont omis.
func list_saves() -> Array:
	var out: Array = []
	for i: int in range(MAX_SAVES):
		var data := load_save(i)
		if not data.is_empty():
			out.append({
				"id": i,
				"name": String(data.get("name", "Partie %d" % (i + 1))),
				"level": int(data.get("level", START_LEVEL)),
				"victories": int(data.get("victories", 0)),
				"playtime": playtime_total(data),
				"timestamp": String(data.get("timestamp", "")),
			})
	return out

func save_exists(slot: int) -> bool:
	return SaveStorage.exists(_path(slot))

func _path(slot: int) -> String:
	return "%s/partie_%d.json" % [SAVE_DIR, slot]

## Les appels historiques (tests, outils) restent compatibles ; l'écran de création
## transmet explicitement modern_mastery pour les nouvelles parties du joueur.
func new_game(slot: int, game_name: String = "", gender: String = "m", modern_mastery: bool = false) -> Dictionary:
	var data := _fresh_save()
	if modern_mastery:
		data[MasteryCombat.SAVE_KEY] = MasteryCombat.VERSION
	data["gender"] = "f" if gender == "f" else "m"   # V63 : accords des textes de Gultur
	data["name"] = game_name if game_name != "" else "Partie %d" % (slot + 1)
	ensure_roster(data)
	write_save(slot, data)
	return data

func _fresh_save() -> Dictionary:
	return {
		"name": "",
		"level": START_LEVEL,
		"victories": 0,
		"team": [],           # [{ "classe": String, "equipment": {slot -> item} }]
		"inventory": [],      # [{ "type", "name", "level", "rarity", stats... }]
		"resources": {},      # { "Fer": n, "Bois": n, ... } — butin de craft
		"gold": 0,            # pièces d'or (pour le craft)
		"roster": {},         # { classe: { level, xp, invested{}, unspent, auto, spell_levels{} } }
		"player": {"level": 1, "xp": 0},   # V47 : niveau du joueur (plafond du niveau des héros)
		"heroes_unlocked": [],             # choix initial puis déblocages
		"zimut2_roster": true,
		"progressive_team": true,          # Zimut 2.0 : places 1/2/3 aux niveaux 1/10/20
		"balance_v": BALANCE_VERSION,
		"difficulty": 1,      # difficulté des mobs propre à la partie (0 Facile … 3 Enfer)
		"diff_v": 2,   # V92 : échelle de difficulté (2 = Facile ← ancien Normal…)
		"xp_curve_v": 2,      # V92 : courbe d'XP exponentielle (1 = ancienne courbe, convertie à l'ouverture)
		"playtime": 0,        # V46 : temps de jeu total en secondes
		"playtime_modes": {}, # V46 : temps de jeu par mode {"tactique": s, "adventure": s, "conquest": s}
		"pois_seen": {},      # Passe 02 (09) : lieux découverts par zone {"zone": {"x,y": true}} — absent = anciennes parties (tout découvert)
		"timestamp": Time.get_datetime_string_from_system(),
	}

func load_save(slot: int) -> Dictionary:
	if not save_exists(slot):
		return {}
	var parsed := SaveStorage.read(_path(slot))
	if parsed.is_empty():
		push_error("Sauvegarde %d illisible (et son backup)" % slot)
		return {}
	# JSON renvoie des floats pour tous les nombres : normaliser en int
	_normalize_ints(parsed, ["level", "victories", "gold", "playtime"])
	ensure_roster(parsed)   # migration des anciennes parties + normalisation
	ensure_playtime(parsed) # V46 : migration du temps de jeu
	return parsed

func _normalize_ints(d: Dictionary, keys: Array) -> void:
	for k in keys:
		if d.has(k):
			d[k] = int(d[k])

## ── Export / import d'une partie sous forme de code texte (V17) ─────────────
## Le code se colle n'importe où (note, message, mail) pour garder ou transférer
## sa partie : « ZIMUT1: » + base64 du JSON compressé (gzip).
const EXPORT_PREFIX := "ZIMUT1:"
## Extension des fichiers d'export : « .zimut » = fichier texte UTF-8 contenant exactement le code
## « ZIMUT1:<base64 du JSON gzip> ». Le préfixe porte la version du format (ZIMUT2… plus tard).
const EXPORT_EXT := "zimut"

## Nom de fichier sûr à partir d'un pseudo (lettres, chiffres, _ -).
func safe_file_stem(s: String) -> String:
	var out: String = ""
	for ch: String in s.strip_edges():
		out += ch if (ch.unicode_at(0) < 128 and (ch.is_valid_identifier() or ch == "-" or ch.is_valid_int())) else "_"
	return out if out != "" else "partie"

func export_code(data: Dictionary) -> String:
	var raw: PackedByteArray = JSON.stringify(data).to_utf8_buffer()
	return EXPORT_PREFIX + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))


## Décode un code d'export ; {} si le texte n'est pas un code valide.
func import_code(text: String) -> Dictionary:
	var t: String = text.strip_edges().replace("\n", "").replace("\r", "").replace("\t", "").replace(" ", "")
	var at: int = t.find(EXPORT_PREFIX)
	if at < 0:
		return {}
	var packed: PackedByteArray = Marshalls.base64_to_raw(t.substr(at + EXPORT_PREFIX.length()))
	if packed.is_empty():
		return {}
	var raw: PackedByteArray = packed.decompress_dynamic(64 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("team"):
		return {}
	return parsed


## Importe un code dans l'emplacement `slot` (écrase son contenu). "" si OK, sinon la raison.
func import_save(slot: int, text: String) -> String:
	var d: Dictionary = import_code(text)
	if d.is_empty():
		return "Code de sauvegarde invalide (il doit commencer par %s)." % EXPORT_PREFIX
	d["slot"] = slot
	_normalize_ints(d, ["level", "victories", "gold", "playtime"])
	ensure_roster(d)
	ensure_playtime(d)   # V46 : migration du temps de jeu
	return "" if write_save(slot, d) else "Écriture impossible."


## Nom lisible de l'écran / mode qui écrit la sauvegarde (d'après la scène courante).
func _source_label() -> String:
	var loop := Engine.get_main_loop()
	var sc: Node = (loop as SceneTree).current_scene if loop is SceneTree else null
	if sc == null:
		return "Jeu"
	var f: String = sc.scene_file_path.get_file().get_basename()
	var names: Dictionary = {"CardDuel": "Mode Cartes", "Settings": "Réglages", "SaveSlots": "Menu des parties", "Main": "Combat tactique",
		"TeamSelection": "Équipe", "Forge": "Forge", "Stones": "Pierres", "Inventory": "Inventaire", "CharacterSheet": "Fiche héros",
		"ConquestMap": "Conquête", "AdventureOpen3D": "Aventure 3D", "AdventureIso": "Aventure iso", "IsoCombat": "Combat sur la carte", "Adventure3D": "Aventure 3D", "Adventure": "Aventure 2D",
		"CityScreen": "Cité", "TeamEquipment": "Équipement"}
	return String(names.get(f, f if f != "" else "Jeu"))


func write_save(slot: int, data: Dictionary) -> bool:
	if slot < 0 or slot >= MAX_SAVES:
		return false
	data["timestamp"] = Time.get_datetime_string_from_system()
	data["saved_unix"] = int(Time.get_unix_time_from_system())
	data["saved_from"] = _source_label()   # V451 : d'où vient cette écriture (affiché dans Réglages > Sauvegarde)
	if not SaveStorage.write(_path(slot), data):
		push_error("Sauvegarde %d : écriture ou remplacement impossible" % slot)
		return false
	return true

func delete_save(slot: int) -> void:
	if slot >= 0 and slot < MAX_SAVES:
		SaveStorage.erase(_path(slot))

# ═══════════════════════════════════════════════════════════════════════════
#  Tables de données (classes.txt, ennemis.txt, sorts.txt)
# ═══════════════════════════════════════════════════════════════════════════

func _read_lines(path: String) -> PackedStringArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var txt: String = f.get_as_text()
	f.close()
	return txt.replace("\r", "").split("\n")

func _load_class_table() -> void:
	_class_table = {}
	var lines: PackedStringArray = _read_lines("res://data/classes.txt")
	for i: int in range(1, lines.size()):
		var c: PackedStringArray = lines[i].strip_edges().split(",")
		if c.size() < 11 or c[0].strip_edges() == "":
			continue
		var classe: String = c[0].strip_edges()
		if not _class_table.has(classe):
			_class_table[classe] = {}
		_class_table[classe][int(c[1])] = {
			"level": int(c[1]), "pa": int(c[2]), "pm": int(c[3]), "vita": int(c[4]),
			"force": int(c[5]), "intelligence": int(c[6]), "agility": int(c[7]),
			"wisdom": int(c[8]), "defense": int(c[9]), "xp": int(c[10]),
		}

func _load_enemy_rows() -> void:
	_enemy_rows = []
	var lines: PackedStringArray = _read_lines("res://data/ennemis.txt")
	for i: int in range(1, lines.size()):
		var c: PackedStringArray = lines[i].strip_edges().split(",")
		if c.size() < 8 or c[0].strip_edges() == "":
			continue
		_enemy_rows.append({"type": c[0].strip_edges(), "level": int(c[1]), "xp": int(c[7]),
			"biome": c[8].strip_edges() if c.size() > 8 else ""})

func _load_spell_levels() -> void:
	_spell_levels = {}
	var lines: PackedStringArray = _read_lines("res://data/sorts.txt")
	for i: int in range(1, lines.size()):
		var c: PackedStringArray = lines[i].strip_edges().split(",")
		if c.size() < 7 or c[0].strip_edges() == "":
			continue
		var classe: String = c[0].strip_edges()
		if not _spell_levels.has(classe):
			_spell_levels[classe] = []
		_spell_levels[classe].append({
			"name": c[1].strip_edges(), "level": int(c[6]),
			"pa": int(c[2]) if c[2].strip_edges().is_valid_int() else 1,
			"pm": int(c[3]) if c[3].strip_edges().is_valid_int() else 0,
			"range": int(c[4]) if c[4].strip_edges().is_valid_int() else 1,
			"effect": c[5].strip_edges(), "type": c[7].strip_edges() if c.size() > 7 else "Attaque",
			"phys": int(c[8]) if c.size() > 8 and c[8].strip_edges().is_valid_int() else 0,
			"mag": int(c[9]) if c.size() > 9 and c[9].strip_edges().is_valid_int() else 0,
			"heal": int(c[10]) if c.size() > 10 and c[10].strip_edges().is_valid_int() else 0,
		})

## Liste des classes jouables (ordre d'affichage).
## V47 : classes disponibles pour la partie (les autres sont à débloquer).
func unlocked_class_names(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c: String in class_names():
		if HeroUnlock.is_unlocked(data, c):
			out.append(c)
	return out

func class_names() -> Array[String]:
	var out: Array[String] = []
	for c: String in CLASS_ORDER:
		if _class_table.has(c):
			out.append(c)
	for c in _class_table.keys():
		if not out.has(String(c)):
			out.append(String(c))
	return out

## Ligne classes.txt de la classe au niveau donné (le plus proche en dessous).
func class_row(classe: String, level: int) -> Dictionary:
	var rows: Dictionary = _class_table.get(classe, {})
	var best: Dictionary = {}
	var best_lvl: int = -1
	for lv: int in rows.keys():
		if lv <= level and lv > best_lvl:
			best_lvl = lv
			best = rows[lv]
	return best

func xp_for_level(level: int) -> int:
	if level <= 1:
		return 0
	if LEVEL_XP.is_empty():
		_build_level_tables()
	var lv: int = clampi(level, 1, ClassRules.MAX_LEVEL)
	return int(LEVEL_XP[lv])

func level_for_xp(xp: int) -> int:
	var lvl: int = 1
	while lvl < ClassRules.MAX_LEVEL and xp >= xp_for_level(lvl + 1):
		lvl += 1
	return lvl

## XP rapportée par un combat gagné, calibrée sur le niveau du combat :
## XP_PER_COMBAT_BASE × croissance exponentielle, bornée entre
## XP_PER_COMBAT_FLOOR et XP_PER_COMBAT_CEIL pour que le rythme suivi par les
## paliers LEVEL_XP / LEVEL_COMBATS soit respecté de bout en bout.
func combat_xp(fight_level: int) -> int:
	var gain: float = float(_combat_xp_raw(fight_level))
	var settings: Node = get_node_or_null("/root/GameSettings")
	var speed: float = settings.xp_mult() if settings != null else 1.0
	return maxi(1, roundi(gain * ClassRules.FIGHT_XP_MULT * speed))

## Nombre de combats de la frontière estimé pour passer de `level` à `level + 1` (gain d'XP réduit de 25 % compris).
func combats_for_level(level: int) -> int:
	if LEVEL_COMBATS.is_empty():
		_build_level_tables()
	var lv: int = clampi(level, 1, ClassRules.MAX_LEVEL)
	var need: int = int(LEVEL_COMBATS[lv])
	if need > 0:
		return roundi(float(need) / ClassRules.XP_GAIN_MULT)   # combats réels, malus d'XP de 25 % compris
	var step: int = xp_for_level(lv + 1) - xp_for_level(lv)
	if step <= 0:
		return 1
	return maxi(1, int(round(float(step) / float(combat_xp(lv)))))

## Sorts d'une classe (ceux de « Druide » si la classe n'en a aucun, comme en combat).
func spells_of(classe: String) -> Array:
	var l: Array = _spell_levels.get(classe, [])
	if l.is_empty():
		l = _spell_levels.get("Druide", [])
	return l

func spells_unlocked_between(classe: String, from_level: int, to_level: int) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in spells_of(classe):
		var lv: int = int(s["level"])
		if lv > from_level and lv <= to_level:
			out.append(String(s["name"]))
	return out

## Prochain déblocage de sort : { "name", "level" } ou {}. Avec `data`, ignore les sorts exclusifs
## d'une autre classe avancée que celle du héros.
func next_spell(classe: String, level: int, data: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	for s: Dictionary in spells_of(classe):
		var lv: int = int(s["level"])
		if not data.is_empty() and not Voies.spell_allowed(data, classe, String(s["name"])):
			continue
		if lv > level and (best.is_empty() or lv < int(best["level"])):
			best = s
	return best

## XP rapportée par un ennemi (ennemis.txt : ligne la plus proche sous son niveau).
func xp_for_enemy(type_name: String, level: int) -> int:
	var best: Dictionary = {}
	var first: Dictionary = {}
	for r: Dictionary in _enemy_rows:
		if r["type"] != type_name:
			continue
		if first.is_empty() or int(r["level"]) < int(first["level"]):
			first = r
		if int(r["level"]) <= level and (best.is_empty() or int(r["level"]) > int(best["level"])):
			best = r
	if best.is_empty():
		best = first
	return int(best.get("xp", 0))

## Biome du combat « numéro n » : cycle global de 16 combats — 12 combats sur les
## 3 biomes (4 chacun), puis 4 salles de donjon : la salle de chaque biome
## (au niveau boss) puis la salle du big boss (Donjon). Le cycle recommence
## ensuite en Forêt avec des ennemis plus forts (la difficulté suit l'équipe).
const CYCLE := 16   # 3 biomes x BOSS_EVERY(4) combats + 4 salles de donjon

func biome_for_fight(n: int) -> String:
	var pos: int = (n - 1) % CYCLE
	if pos < BIOME_ORDER.size() * BOSS_EVERY:
		return BIOME_ORDER[int(pos / BOSS_EVERY)]
	return DONJON_ORDER[pos - BIOME_ORDER.size() * BOSS_EVERY]

## Le combat n se déroule-t-il dans le donjon ?
func in_donjon(n: int) -> bool:
	return biome_for_fight(n) == "Donjon"

## Le combat n est-il la salle du big boss (dernière du cycle) ?
func is_donjon_final(n: int) -> bool:
	return in_donjon(n) and (n - 1) % CYCLE == CYCLE - 1

## Salle du donjon pour le combat n : 1re = Forêt, 2e = Montagne, 3e = Désert,
## 4e = Donjon (big boss). Retourne "" hors donjon.
func donjon_room(n: int) -> String:
	var pos: int = (n - 1) % CYCLE
	if pos < 12:
		return ""
	return DONJON_ORDER[pos - 12]

## Biome du prochain combat d'une partie.
func next_biome(data: Dictionary) -> String:
	return biome_for_fight(next_fight_number(data))

## Nom complet du biome pour affichage.
func biome_label(biome: String) -> String:
	if Nations.is_new(biome):
		return Nations.nation_name(biome)
	return String(BIOME_LABEL.get(biome, biome))

## Types d'ennemis du biome (2 types, cf. BIOME_ENEMIES / ennemis.txt).
func biome_enemy_types(biome: String) -> Array[String]:
	if Nations.is_new(biome):
		return Nations.enemy_types(biome)
	var out: Array[String] = []
	for t: String in BIOME_ENEMIES.get(biome, ["Gobelin", "Squelette"]):
		out.append(t)
	return out

## Boss du biome.
func biome_boss(biome: String) -> String:
	if Nations.is_new(biome):
		return String(Nations.info(biome).get("boss", "Dragonnet"))
	return String(BIOME_BOSSES.get(biome, "Dragonnet"))

## Charge les recettes de craft.txt :
## Type, Nom, Niveau requis, R1, Q1, R2, Q2, R3, Q3, Coût or
func _load_craft_recipes() -> void:
	_craft_recipes = []
	var lines: PackedStringArray = _read_lines("res://data/craft.txt")
	for i: int in range(1, lines.size()):
		var c: PackedStringArray = lines[i].strip_edges().split(",")
		if c.size() < 4 or c[0].strip_edges() == "":
			continue
		var recipe := {
			"type": c[0].strip_edges(),
			"name": c[1].strip_edges(),
			"level": int(c[2]) if c[2].strip_edges().is_valid_int() else 1,
			"gold": int(c[9].strip_edges()) if c.size() > 9 and c[9].strip_edges().is_valid_int() else 0,
			"cost": {},
		}
		for j: int in [3, 5, 7]:
			if c.size() > j + 1:
					var res: String = c[j].strip_edges()
					var qty: int = int(c[j + 1].strip_edges()) if c[j + 1].strip_edges().is_valid_int() else 0
					if res == "Or" and qty > 0:
						# « Or » dans craft.txt = de l'or (pas une ressource à part) : ajouté au coût en or
						recipe["gold"] = int(recipe["gold"]) + qty
					elif res != "" and qty > 0:
							recipe["cost"][res] = qty
		_craft_recipes.append(recipe)

## Recettes disponibles, triées par niveau puis nom.
func craft_recipes() -> Array:
	var out: Array = _craft_recipes.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["level"]) != int(b["level"]):
			return int(a["level"]) < int(b["level"])
		return String(a["name"]) < String(b["name"])
	)
	return out

## Stock de ressources d'une partie ({ "Fer": n, ... }).
func resources(data: Dictionary) -> Dictionary:
	return data.get("resources", {})

## Or d'une partie (gagné avec les victoires).
func gold(data: Dictionary) -> int:
	return int(data.get("gold", 0))

## Ajoute des ressources (cumul).
func add_resources(data: Dictionary, drops: Dictionary) -> void:
	var res: Dictionary = data.get("resources", {})
	for k: String in drops.keys():
		res[k] = int(res.get(k, 0)) + int(drops[k])
	data["resources"] = res

## Recette par nom ({} si inconnue).
func craft_recipe(recipe_name: String) -> Dictionary:
	for r: Dictionary in _craft_recipes:
		if String(r["name"]) == recipe_name:
			return r
	return {}

## Objet source d'une recette : (type, nom) exact au niveau le plus proche sous celui de la
## recette, sinon le premier objet du même nom. {} si la recette n'a aucune source.
func _item_for_recipe(recipe: Dictionary) -> Dictionary:
	var item: Dictionary = {}
	var best_lvl: int = -1
	for it: Dictionary in _items_catalog:
		if String(it["name"]) != String(recipe["name"]) or String(it["type"]) != String(recipe["type"]):
			continue
		if int(it["level"]) > int(recipe["level"]):
			continue
		if int(it["level"]) > best_lvl:
			best_lvl = int(it["level"])
			item = it
	if item.is_empty():
		for it: Dictionary in _items_catalog:
			if String(it["name"]) == String(recipe["name"]):
				item = it
				break
	return item


## Objet obtenu en forgeant la recette : stats de stuff.txt (ligne la plus proche en
## dessous du niveau de la recette), rareté donnée par `recipe_rarity` (niveau de la recette).
func forged_item(recipe: Dictionary, rarity: String = "") -> Dictionary:
	var item: Dictionary = _item_for_recipe(recipe)
	if item.is_empty():
		return {}
	# Rareté selon le niveau de la recette ; tirage des bonus d'Épique/Légendaire figé par le nom
	# (l'objet affiché dans la Forge est exactement celui qui sera fabriqué).
	var frng := RandomNumberGenerator.new()
	frng.seed = hash(String(recipe["name"]))
	return ItemRules.apply_rarity(item.duplicate(), _rarity_or_default(recipe, rarity), frng)


## Rareté d'un objet forgé, selon le niveau de la recette :
## Commun (< 34), Rare (34-66), Épique (67-89), Légendaire (90 et plus).
static func recipe_rarity(recipe: Dictionary) -> String:
	var lv: int = int(recipe.get("level", 1))
	if lv >= 90:
		return "legendaire"
	if lv >= 67:
		return "epique"
	if lv >= 34:
		return "rare"
	return "commun"

## ── Forge : rangs (1..10), fusion de ressources, amélioration d'équipement ──────────────
## Une ressource a un rang : « Fer » = rang 1, « Fer@2 » = rang 2, etc. Deux ressources de même type
## et de même rang se fondent en une ressource de rang supérieur (FUSE_RATIO pour 1, + frais d'or).
## Un équipement a un rang (1..10) : stats x (1 + RANK_BONUS x (rang - 1)). Fabriquer au rang N
## demande des ressources de rang N ; améliorer N → N+1 demande des ressources de rang N+1.
const MAX_RANK := 10
const RANK_BONUS := 0.12
const FUSE_RATIO := 2
const UPGRADE_QTY := 1
## Ressource principale de chaque emplacement (coût d'amélioration).
const SLOT_MAIN_RES := {"arme": "Fer", "bouclier": "Fer", "casque": "Cuir", "armure": "Cuir", "bottes": "Cuir", "bague": "Magie"}
## V561 : une pièce d'armure s'améliore avec la ressource de sa matière.
const MATERIAL_RES := {"fer": "Fer", "cuir": "Cuir", "tissu": "Bois"}


## Ressource principale d'un objet (amélioration, bonus du broyage).
func main_res_of(item: Dictionary) -> String:
	var mat: String = String(item.get("material", ""))
	if MATERIAL_RES.has(mat):
		return String(MATERIAL_RES[mat])
	return String(SLOT_MAIN_RES.get(slot_for_type(String(item.get("type", ""))), "Magie"))


const RES_TYPES: Array[String] = ["Fer", "Bois", "Cuir", "Magie", "Venin"]


static func res_key(res_name: String, tier: int) -> String:
	return res_name if tier <= 1 else "%s@%d" % [res_name, tier]


func resource_count(data: Dictionary, res_name: String, tier: int = 1) -> int:
	return int(data.get("resources", {}).get(res_key(res_name, tier), 0))


## Or demandé pour fondre vers le rang `target_tier` (10, 20, 40 ... or).
func fuse_gold(target_tier: int) -> int:
	return 10 * (1 << maxi(0, target_tier - 2))


## Fond FUSE_RATIO ressources de rang `tier` en 1 ressource de rang tier+1. Retourne "" si OK.
func fuse_resource(data: Dictionary, res_name: String, tier: int) -> String:
	if not RES_TYPES.has(res_name):
		return "Ressource inconnue."
	if tier < 1 or tier >= MAX_RANK:
		return "Rang maximum atteint."
	var res: Dictionary = data.get("resources", {})
	var k_from: String = res_key(res_name, tier)
	if int(res.get(k_from, 0)) < FUSE_RATIO:
		return "Il faut %d × %s (rang %d)." % [FUSE_RATIO, res_name, tier]
	var gold_cost: int = fuse_gold(tier + 1)
	if int(data.get("gold", 0)) < gold_cost:
		return "Or insuffisant : %d pièces requises." % gold_cost
	res[k_from] = int(res.get(k_from, 0)) - FUSE_RATIO
	var k_to: String = res_key(res_name, tier + 1)
	res[k_to] = int(res.get(k_to, 0)) + 1
	data["resources"] = res
	data["gold"] = int(data.get("gold", 0)) - gold_cost
	progression_changed.emit()
	Achievements.bump(data, "fusions")
	Achievements.check(data)
	return ""


static func rank_mult(rank: int) -> float:
	return 1.0 + RANK_BONUS * float(clampi(rank, 1, MAX_RANK) - 1)


## Applique un rang à un objet (copie des stats de base au premier passage).
static func apply_rank(item: Dictionary, rank: int) -> void:
	rank = clampi(rank, 1, MAX_RANK)
	if not item.has("base_stats"):
		var base: Dictionary = {}
		for k: String in ItemRules.STAT_KEYS:
			if int(item.get(k, 0)) != 0:
				base[k] = int(item[k])
		item["base_stats"] = base
	var mult: float = rank_mult(rank)
	for k: String in item["base_stats"].keys():
		var v: int = int(item["base_stats"][k])
		item[k] = v if rank == 1 else maxi(v + 1, ceili(float(v) * mult - 0.001))
	item["rank"] = rank


## Coût (ressources) d'une recette au rang `tier` : x1 au rang 1, ~1/5 de la quantité ensuite
## (les ressources de rang supérieur valent FUSE_RATIO fois plus).
## V561 : rareté choisie à la forge. Coût relatif à la rareté « naturelle » de la recette
## (selon son niveau) : plus bas = moins cher, plus haut = plus cher (+ Magie, + Venin).
const RARITY_COST := {"commun": 1.0, "rare": 1.5, "epique": 2.2, "legendaire": 3.2}
const RARITY_GOLD := {"commun": 1.0, "rare": 2.0, "epique": 4.0, "legendaire": 8.0}


func _rarity_or_default(recipe: Dictionary, rarity: String) -> String:
	return rarity if RARITY_COST.has(rarity) else recipe_rarity(recipe)


func craft_cost(recipe: Dictionary, tier: int = 1, rarity: String = "") -> Dictionary:
	var out: Dictionary = {}
	var r: String = _rarity_or_default(recipe, rarity)
	var base_r: String = recipe_rarity(recipe)
	var f: float = float(RARITY_COST[r]) / float(RARITY_COST[base_r])
	var main_q: int = 0
	for k: String in recipe["cost"].keys():
		var q: int = maxi(1, roundi(float(int(recipe["cost"][k])) * f))
		main_q = maxi(main_q, q)
		if tier > 1:
			q = maxi(1, ceili(float(q) / 5.0))
		out[res_key(k, tier)] = int(out.get(res_key(k, tier), 0)) + q
	# Au-dessus de la rareté naturelle : de la Magie (Épique+) puis du Venin (Légendaire)
	var steps: int = ItemRules.RARITY_ORDER.find(r) - ItemRules.RARITY_ORDER.find(base_r)
	if steps > 0 and ItemRules.RARITY_ORDER.find(r) >= 2:
		var extra: Array[String] = ["Magie"]
		if r == "legendaire":
			extra.append("Venin")
		for k: String in extra:
			var q2: int = maxi(2, roundi(float(main_q) * 0.2 * float(steps)))
			if tier > 1:
				q2 = maxi(1, ceili(float(q2) / 5.0))
			out[res_key(k, tier)] = int(out.get(res_key(k, tier), 0)) + q2
	return out


func craft_gold(recipe: Dictionary, tier: int = 1, rarity: String = "") -> int:
	var r: String = _rarity_or_default(recipe, rarity)
	var g: float = float(int(recipe["gold"])) * float(RARITY_GOLD[r]) / float(RARITY_GOLD[recipe_rarity(recipe)])
	if int(recipe["gold"]) == 0 and r != recipe_rarity(recipe) and ItemRules.RARITY_ORDER.find(r) > ItemRules.RARITY_ORDER.find(recipe_rarity(recipe)):
		g = 10.0 * float(RARITY_GOLD[r])
	return roundi(g) * maxi(1, tier)


## Objet obtenu en forgeant la recette au rang `tier` (qualité RARE).
func forged_item_ranked(recipe: Dictionary, tier: int = 1, rarity: String = "") -> Dictionary:
	var item: Dictionary = forged_item(recipe, rarity)
	if item.is_empty():
		return {}
	apply_rank(item, tier)
	return item


## État d'une recette pour l'interface : { craftable, missing: {res: n}, gold_missing, cost, gold }.
func craft_status(data: Dictionary, recipe: Dictionary, tier: int = 1, rarity: String = "") -> Dictionary:
	var res: Dictionary = data.get("resources", {})
	var cost: Dictionary = craft_cost(recipe, tier, rarity)
	var missing: Dictionary = {}
	for k: String in cost.keys():
		var lack: int = int(cost[k]) - int(res.get(k, 0))
		if lack > 0:
			missing[k] = lack
	var gold: int = craft_gold(recipe, tier, rarity)
	var gold_missing: int = maxi(0, gold - int(data.get("gold", 0)))
	return {"craftable": missing.is_empty() and gold_missing == 0, "missing": missing,
		"gold_missing": gold_missing, "cost": cost, "gold": gold}


## Fabrique l'objet de la recette au rang `tier` : consomme ressources et or, l'objet part
## dans l'inventaire. Retourne "" si OK, sinon la raison.
func craft_item(data: Dictionary, recipe_name: String, tier: int = 1, rarity: String = "") -> String:
	var recipe: Dictionary = craft_recipe(recipe_name)
	if recipe.is_empty():
		return "Recette inconnue."
	if _item_for_recipe(recipe).is_empty():
		return "Recette sans objet source : fabrication impossible."
	tier = clampi(tier, 1, MAX_RANK)
	var st: Dictionary = craft_status(data, recipe, tier, rarity)
	var res: Dictionary = data.get("resources", {})
	for k: String in st["cost"].keys():
		if int(res.get(k, 0)) < int(st["cost"][k]):
			return "Ressource insuffisante : %s (%d/%d)." % [k.replace("@", " rang "), int(res.get(k, 0)), int(st["cost"][k])]
	if int(data.get("gold", 0)) < int(st["gold"]):
		return "Or insuffisant : %d pièces requises." % int(st["gold"])
	for k: String in st["cost"].keys():
		res[k] = int(res.get(k, 0)) - int(st["cost"][k])
	data["resources"] = res
	data["gold"] = int(data.get("gold", 0)) - int(st["gold"])
	data["inventory"].append(forged_item_ranked(recipe, tier, rarity))
	data["crafted"] = int(data.get("crafted", 0)) + 1
	progression_changed.emit()
	Achievements.bump(data, "crafted")
	Achievements.set_max(data, "max_rank", tier)
	Achievements.check(data)
	return ""

## Fabrique puis équipe directement sur un membre de l'équipe. Si l'équipement échoue
## (niveau trop bas...), l'objet reste dans l'inventaire : retourne alors la raison.
func craft_and_equip(data: Dictionary, recipe_name: String, member_index: int, tier: int = 1, rarity: String = "") -> String:
	var err: String = craft_item(data, recipe_name, tier, rarity)
	if err != "":
		return err
	var idx: int = data["inventory"].size() - 1
	var eq_err: String = equip_item(data, member_index, idx)
	if eq_err != "":
		return "Objet fabriqué (en inventaire) mais non équipé : %s" % eq_err
	return ""


## Équipements améliorables : portés (équipe) puis inventaire.
## Chaque entrée : { "src": "team"|"inv", "member": i, "slot": s, "index": j, "item": {...} }.
func upgradable_items(data: Dictionary) -> Array:
	var out: Array = []
	var team: Array = data.get("team", [])
	for i: int in range(team.size()):
		var eq: Dictionary = team[i].get("equipment", {})
		for slot: String in eq.keys():
			out.append({"src": "team", "member": i, "slot": slot, "index": -1, "item": eq[slot]})
	var in_team: Array[String] = []
	for m: Dictionary in team:
		in_team.append(String(m.get("classe", "")))
	var roster: Dictionary = data.get("roster", {})
	for cl: String in roster.keys():
		if in_team.has(cl):
			continue
		var eqr: Dictionary = roster[cl].get("equipment", {})
		for slot: String in eqr.keys():
			out.append({"src": "hero", "member": -1, "classe": cl, "slot": slot, "index": -1, "item": eqr[slot]})
	var inv: Array = data.get("inventory", [])
	for j: int in range(inv.size()):
		out.append({"src": "inv", "member": -1, "slot": "", "index": j, "item": inv[j]})
	return out


## Coût d'amélioration d'un objet : { "res": clé, "qty", "gold", "rank", "next" }.
func upgrade_cost(item: Dictionary) -> Dictionary:
	var rank: int = clampi(int(item.get("rank", 1)), 1, MAX_RANK)
	var main: String = main_res_of(item)
	var nxt: int = rank + 1
	return {"res": res_key(main, nxt), "res_name": main, "qty": UPGRADE_QTY, "gold": 30 * nxt, "rank": rank, "next": nxt}


## Améliore un objet d'un rang. Retourne "" si OK, sinon la raison.
func upgrade_item(data: Dictionary, entry: Dictionary) -> String:
	var item: Dictionary = {}
	if String(entry.get("src", "")) == "team":
		var team: Array = data.get("team", [])
		var mi: int = int(entry.get("member", -1))
		if mi < 0 or mi >= team.size():
			return "Personnage introuvable."
		item = team[mi].get("equipment", {}).get(String(entry.get("slot", "")), {})
	elif String(entry.get("src", "")) == "hero":
		item = hero_equipment(data, String(entry.get("classe", ""))).get(String(entry.get("slot", "")), {})
	else:
		var inv: Array = data.get("inventory", [])
		var ij: int = int(entry.get("index", -1))
		if ij < 0 or ij >= inv.size():
			return "Objet introuvable."
		item = inv[ij]
	if item.is_empty():
		return "Objet introuvable."
	var c: Dictionary = upgrade_cost(item)
	if int(c["rank"]) >= MAX_RANK:
		return "Rang maximum atteint."
	var res: Dictionary = data.get("resources", {})
	if int(res.get(String(c["res"]), 0)) < int(c["qty"]):
		return "Il faut %d × %s (rang %d)." % [int(c["qty"]), String(c["res_name"]), int(c["next"])]
	if int(data.get("gold", 0)) < int(c["gold"]):
		return "Or insuffisant : %d pièces requises." % int(c["gold"])
	res[String(c["res"])] = int(res.get(String(c["res"]), 0)) - int(c["qty"])
	data["resources"] = res
	data["gold"] = int(data.get("gold", 0)) - int(c["gold"])
	apply_rank(item, int(c["next"]))
	progression_changed.emit()
	Achievements.check(data)
	return ""

# ═══════════════════════════════════════════════════════════════════════════
## ── Niveaux de sorts (1..10) et points de sort ───────────────────────────
## Chaque héros a 10 sorts (3 au niveau 1, les autres débloqués jusqu'au niveau 100).
## Chaque sort peut monter du niveau 1 au niveau 10 : +SPELL_LEVEL_BONUS_PCT par niveau
## sur les dégâts / soins / valeurs d'effet. On gagne 3 points de sort par niveau de héros (297 au niveau 100) ;
## passer un sort du niveau n au niveau n+1 coûte n points (45 pour 1 -> 10). Au niveau 100 : 5 sorts
## au maximum (225 points) + 72 points restants ; les 10 à fond (450) sont impossibles. Remise à zéro GRATUITE.
const SPELL_LEVEL_MAX := 10
const SPELL_LEVEL_BONUS_PCT := 6.0

## Niveau actuel d'un sort pour une classe (1 si jamais amélioré).
func spell_level(data: Dictionary, classe: String, spell_name: String) -> int:
	var e: Dictionary = roster_entry(data, classe)
	var sl: Dictionary = e.get("spell_levels", {})
	return clampi(int(sl.get(spell_name, 1)), 1, SPELL_LEVEL_MAX)

## Multiplicateur d'efficacité du sort selon son niveau (1.0 au niveau 1).
func spell_mult(data: Dictionary, classe: String, spell_name: String) -> float:
	return 1.0 + (float(spell_level(data, classe, spell_name)) - 1.0) * SPELL_LEVEL_BONUS_PCT / 100.0

## Points de sort gagnés au total par un héros de niveau `level`.
func spell_points_total(level: int) -> int:
	return maxi(0, level - 1) * ClassRules.SPELL_POINTS_PER_LEVEL

## Points de sort déjà dépensés (somme des coûts de 1 -> niveau actuel de chaque sort).
func spell_points_spent(data: Dictionary, classe: String) -> int:
	var e: Dictionary = roster_entry(data, classe)
	var spent: int = 0
	for n in e.get("spell_levels", {}).values():
		var lv: int = clampi(int(n), 1, SPELL_LEVEL_MAX)
		spent += (lv - 1) * lv / 2
	return spent

func spell_points_free(data: Dictionary, classe: String) -> int:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return 0
	return maxi(0, spell_points_total(int(e["level"])) - spell_points_spent(data, classe))

## Coût de la prochaine amélioration : { "points": int } ou {} au niveau max.
func spell_upgrade_cost(data: Dictionary, classe: String, spell_name: String) -> Dictionary:
	var lvl: int = spell_level(data, classe, spell_name)
	if lvl >= SPELL_LEVEL_MAX:
		return {}
	return {"points": lvl}

## Niveau de héros requis pour un sort de la classe (0 si inconnu).
func spell_unlock_level(classe: String, spell_name: String) -> int:
	for s: Dictionary in spells_of(classe):
		if String(s["name"]) == spell_name:
			return int(s["level"])
	return 0

## Aperçu d'un sort pour la fenêtre des sorts : { pa, pm, range, kind, target, aoe, zone,
## value (valeur principale au niveau `level`), label (Dégâts / Soin...), desc }.
func spell_preview(classe: String, spell_name: String, level: int) -> Dictionary:
	var row: Dictionary = {}
	for s: Dictionary in spells_of(classe):
		if String(s["name"]) == spell_name:
			row = s
			break
	if row.is_empty():
		return {}
	var spell: Dictionary = {
		"name": spell_name, "classe": classe, "cost_pa": int(row["pa"]), "cost_pm": int(row["pm"]),
		"range": int(row["range"]), "effect": String(row["effect"]), "level_required": int(row["level"]),
		"spell_type": String(row["type"]), "Degats_physiques": int(row["phys"]),
		"Degats_magiques": int(row["mag"]), "Soins": int(row["heal"]),
	}
	var p: Dictionary = Combat.parse(spell)
	var base: int = 0
	var label: String = ""
	match String(p["kind"]):
		"attack":
			base = maxi(int(p["dmg"]), int(p["adj_dmg"]))
			label = "Dégâts"
		"heal":
			base = int(p["heal"]) if int(p["heal"]) > 0 else int(p["regen"])
			label = "Soin"
			if int(p["heal_pct"]) > 0:
				base = int(p["heal_pct"])
				label = "Soin (% des PV max)"
		"trap":
			base = int(p["trap"])
			label = "Dégâts du piège"
		"glyph":
			var gf: Dictionary = p["glyph_foes"]
			if not gf.is_empty():
				base = int(gf["dmg"])
				label = "Dégâts du glyphe"
	if base == 0:
		for d: Dictionary in p.get("dots", []):
			base = int(float(d["value"]))
			label = "Dégâts par tour"
	var mult: float = 1.0 + (float(clampi(level, 1, SPELL_LEVEL_MAX)) - 1.0) * SPELL_LEVEL_BONUS_PCT / 100.0
	# Déc. 2026 : le sort AU NIVEAU DEMANDÉ (comme en combat) → zone, portée, durées, critique et description
	# de la fiche suivent le niveau (avant, seule la valeur principale bougeait).
	var lvl_c: int = clampi(level, 1, SPELL_LEVEL_MAX)
	var spell_l: Dictionary = spell.duplicate(true)
	if lvl_c > 1:
		spell_l["spell_level"] = lvl_c
		spell_l["mult"] = mult
	var pl: Dictionary = Combat.parse(spell_l)
	var rng_l: int = int(row["range"])
	if int(row["range"]) < 99 and Combat.range_scales(pl, int(row["range"])):
		rng_l += int(pl.get("range_bonus", 0))
	var gains: Array[String] = Combat.level_gains(spell, lvl_c, int(row["range"]))
	# Prochain palier qui apporte autre chose que de la puissance
	var next_gain: String = ""
	for lv2: int in range(lvl_c + 1, SPELL_LEVEL_MAX + 1):
		var g2: Array[String] = Combat.level_gains(spell, lv2, int(row["range"]))
		var fresh: Array[String] = []
		for gtxt: String in g2:
			if not gains.has(gtxt):
				fresh.append(gtxt)
		if not fresh.is_empty():
			next_gain = "niveau %d : %s" % [lv2, ", ".join(fresh)]
			break
	# Effet en % (bonus de dégâts/défense…) à ce niveau et au suivant, calculé par le vrai parseur
	var eff: Dictionary = {}
	for lv: int in [clampi(level, 1, SPELL_LEVEL_MAX), clampi(level + 1, 1, SPELL_LEVEL_MAX)]:
		var sp2: Dictionary = spell.duplicate(true)
		sp2.erase("_p")
		sp2["spell_level"] = lv
		sp2["mult"] = 1.0 + (float(lv) - 1.0) * SPELL_LEVEL_BONUS_PCT / 100.0
		var e2: Dictionary = Combat.pct_effect(Combat.parse(sp2))
		if e2.is_empty():
			eff = {}
			break
		if eff.is_empty():
			eff = {"label": e2["label"], "value": e2["value"], "next": e2["value"]}
		else:
			eff["next"] = e2["value"]
	return {"pct_effect": eff, "pa": int(row["pa"]), "pm": int(row["pm"]), "range": int(row["range"]), "kind": String(p["kind"]),
		"min_range": int(p["min_range"]), "cast_shape": String(p["cast_shape"]), "friendly_fire": bool(p["friendly_fire"]),
		"target": String(p["target"]), "aoe": String(p["aoe"]), "zone": int(pl["zone_r"]), "zone_shape": String(pl["zone_shape"]),
		"los": bool(p["needs_los"]), "value": Combat.scale_value(base, mult, lvl_c), "base_value": base, "label": label,
		"mult": mult, "perks": Combat.level_perks(lvl_c), "range_scales": Combat.range_scales(p, int(row["range"])),
		"range_level": rng_l, "gains": gains, "next_gain": next_gain,
		"desc": Combat.describe(spell_l), "type": String(row["type"]), "req": int(row["level"])}

## Améliore un sort d'un niveau (coûte `niveau actuel` points de sort). "" si OK, sinon la raison.
func upgrade_spell(data: Dictionary, classe: String, spell_name: String) -> String:
	if MasteryCombat.enabled(data, classe) and not Voies.spell_allowed(data, classe, spell_name):
		return "Sort réservé à une vocation héroïque."
	var cost: Dictionary = spell_upgrade_cost(data, classe, spell_name)
	if cost.is_empty():
		return "Niveau maximum atteint."
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return "Héros inconnu."
	if int(e["level"]) < spell_unlock_level(classe, spell_name):
		return "Sort pas encore débloqué."
	if spell_points_free(data, classe) < int(cost["points"]):
		return "Points de sort insuffisants : %d requis." % int(cost["points"])
	var sl: Dictionary = e.get("spell_levels", {})
	sl[spell_name] = clampi(int(sl.get(spell_name, 1)) + 1, 1, SPELL_LEVEL_MAX)
	e["spell_levels"] = sl
	e["spell_auto"] = false
	progression_changed.emit()
	return ""

## Retire un niveau d'un sort et rend ses points (gratuit).
func downgrade_spell(data: Dictionary, classe: String, spell_name: String) -> String:
	var e: Dictionary = roster_entry(data, classe)
	var sl: Dictionary = e.get("spell_levels", {})
	var lvl: int = clampi(int(sl.get(spell_name, 1)), 1, SPELL_LEVEL_MAX)
	if lvl <= 1:
		return "Rien à retirer."
	sl[spell_name] = lvl - 1
	e["spell_levels"] = sl
	e["spell_auto"] = false
	progression_changed.emit()
	return ""

## Remise à zéro GRATUITE de tous les points de sort d'un héros.
func reset_spells(data: Dictionary, classe: String) -> void:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return
	e["spell_levels"] = {}
	e["spell_auto"] = false
	progression_changed.emit()


## Répartition AUTOMATIQUE des points de sort : uniquement sur les sorts actifs du build
## (on monte d'abord les sorts de dégâts et de soin, les moins avancés en premier, puis les
## plus récents). Les points gagnés plus tard sont aussi répartis (e["spell_auto"]).
## Renvoie le nombre de niveaux de sort achetés.
func auto_spells(data: Dictionary, classe: String) -> int:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return 0
	e["spell_auto"] = true
	var lvl: int = int(e["level"])
	var actifs: Array = Builds.active_spells(data, classe)
	var cands: Array = []
	for row: Dictionary in spells_of(classe):
		if int(row["level"]) > lvl:
			continue
		if not actifs.has(String(row["name"])):
			continue
		if MasteryCombat.enabled(data, classe) and not Voies.spell_allowed(data, classe, String(row["name"])):
			continue
		var pv: Dictionary = spell_preview(classe, String(row["name"]), 1)
		var main: bool = String(pv.get("kind", "")) in ["attack", "heal", "trap", "glyph"] and int(pv.get("base_value", 0)) > 0
		cands.append({"name": String(row["name"]), "main": main, "req": int(row["level"])})
	var bought: int = 0
	while true:
		var free: int = spell_points_free(data, classe)
		var best: Dictionary = {}
		var best_key: Array = []
		for c: Dictionary in cands:
			var cost: Dictionary = spell_upgrade_cost(data, classe, String(c["name"]))
			if cost.is_empty() or int(cost["points"]) > free:
				continue
			# clé de tri : sorts principaux d'abord, puis niveau le plus bas, puis le plus récent
			var key: Array = [0 if bool(c["main"]) else 1, spell_level(data, classe, String(c["name"])), -int(c["req"])]
			if best.is_empty() or key < best_key:
				best = c
				best_key = key
		if best.is_empty():
			break
		var sl: Dictionary = e.get("spell_levels", {})
		sl[String(best["name"])] = spell_level(data, classe, String(best["name"])) + 1
		e["spell_levels"] = sl
		bought += 1
	progression_changed.emit()
	return bought

#  Roster : progression de chaque classe
# ═══════════════════════════════════════════════════════════════════════════

func _new_entry(level: int) -> Dictionary:
	return {"level": level, "xp": xp_for_level(level), "invested": {},
		"unspent": ClassRules.total_points_for_level(level), "auto": true,
		"spell_levels": {}}

## Garantit que la sauvegarde contient un roster complet et cohérent (migration
## des anciennes parties incluse). Appelé au chargement.
## Anciens noms d'invocations -> nouveaux (sprites V15d).
const SPELL_RENAMES := {
	"Invoquer Tortue": "Invoquer Golem de Pierre", "Invoquer Loup": "Invoquer Loup Spectral",
	"Invoquer Sirène": "Invoquer Requin des Marées", "Invoquer Ange": "Invoquer Élémentaire de Cristal",
	"Invoquer Homme-Faucon": "Invoquer Ombre", "Invoquer Centaure": "Invoquer Esprit de la Forêt",
	"Invoquer Buisson": "Invoquer Archer Sylvestre", "Invoquer Champignon": "Invoquer Ent de Combat",
	# V19 : sorts transformés en glyphes
	"Armure de grès": "Glyphe de grès", "Invoquer Faille": "Glyphe sismique", "Piège": "Glyphe d'entrave",
	"Fleche enflammée": "Glyphe de flammes", "Marque de la mort": "Glyphe de venin", "Invisibilité": "Glyphe d'ombre",
	# V102 : Tir rapide du Chasseur devient un sort de zone
	"Tir rapide": "Volée de flèches",
}


## Déc. 2026 : sorts partagés renommés par classe (même effet, nom propre à chaque classe).
## Appliqué à data["roster"][classe] (niveaux de sorts, builds, sorts équipés).
const CLASS_SPELL_RENAMES := {
	"Assassin": {"Cri de guerre": "Soif de sang", "Intimidation": "Menace sournoise", "Pas de côté": "Pas de l'ombre", "Marque du prédateur": "Point faible", "Entrave": "Fil d'acier"},
	"Chasseur": {"Cri de guerre": "Appel de la meute", "Pas de côté": "Roulade", "Entrave": "Filet"},
	"Artificier": {"Cri de guerre": "Moral d'acier", "Pas de côté": "Propulseur", "Marque du prédateur": "Lunette de visée", "Entrave": "Bolas mécanique"},
	"Tank": {"Second souffle": "Reprendre son souffle"},
	"Druide": {"Second souffle": "Souffle de la forêt", "Purification": "Rosée purifiante", "Trait de lumière": "Éclat d'aurore", "Inspiration": "Tourbillon de feuilles"},
	"Heal": {"Second souffle": "Prière"},
	"Invocateur": {"Second souffle": "Drain d'âme", "Purification": "Exorcisme", "Trait de lumière": "Trait spectral"},
	"Sylvain": {"Second souffle": "Bourgeon guérisseur", "Pas de côté": "Feuille au vent", "Purification": "Sève purifiante", "Régénération": "Sève régénératrice"},
	"Géomancien": {"Intimidation": "Regard de pierre", "Entrave": "Gangue de pierre", "Régénération": "Cœur d'ambre"},
	"Mage": {"Purification": "Dissipation"},
}


## Renomme les clés de sorts d'une sauvegarde existante (spell_levels, sorts mémorisés...).
func _rename_spells(node: Variant, renames: Dictionary = SPELL_RENAMES) -> void:
	if typeof(node) == TYPE_DICTIONARY:
		var d: Dictionary = node
		for k in d.keys():
			if typeof(k) == TYPE_STRING and renames.has(k):
				d[renames[k]] = d[k]
				d.erase(k)
		for k in d.keys():
			var v: Variant = d[k]
			if typeof(v) == TYPE_STRING and renames.has(v):
				d[k] = renames[v]
			else:
				_rename_spells(v, renames)
	elif typeof(node) == TYPE_ARRAY:
		var a: Array = node
		for i: int in range(a.size()):
			if typeof(a[i]) == TYPE_STRING and renames.has(a[i]):
				a[i] = renames[a[i]]
			else:
				_rename_spells(a[i], renames)


func ensure_roster(data: Dictionary) -> void:
	if data.is_empty():
		return
	_rename_spells(data)
	var ros: Dictionary = data.get("roster", {})
	for cl: String in CLASS_SPELL_RENAMES.keys():
		if ros.has(cl):
			_rename_spells(ros[cl], CLASS_SPELL_RENAMES[cl])
	var migrate: bool = int(data.get("balance_v", 0)) < BALANCE_VERSION and data.has("roster")
	var legacy_level: int = clampi(int(data.get("level", START_LEVEL)), START_LEVEL, 50)
	if int(data.get("balance_v", 0)) >= BALANCE_VERSION:
		legacy_level = clampi(int(data.get("level", START_LEVEL)), START_LEVEL, ClassRules.MAX_LEVEL)
	else:
		legacy_level = level_from_old(legacy_level)
	var fresh: bool = not data.has("roster")
	var roster: Dictionary = data.get("roster", {})
	if migrate:
		_migrate_balance(data, roster)
	var team_classes: Array[String] = []
	for m: Dictionary in data.get("team", []):
		team_classes.append(String(m.get("classe", "")))
	for classe: String in class_names():
		if not roster.has(classe):
			var lvl: int = START_LEVEL
			if not fresh:
				lvl = maxi(START_LEVEL, _roster_average(roster, team_classes) - 2)
			elif team_classes.has(classe):
				lvl = legacy_level   # ancienne partie : l'équipe rattrape le niveau des ennemis
			var e: Dictionary = _new_entry(lvl)
			e["unspent"] = ClassRules.auto_allocate(classe, e["invested"], int(e["unspent"]))
			roster[classe] = e
		var ent: Dictionary = roster[classe]
		ent["level"] = clampi(int(ent.get("level", START_LEVEL)), 1, ClassRules.MAX_LEVEL)
		ent["xp"] = int(ent.get("xp", xp_for_level(int(ent["level"]))))
		# V42 : entrée de l'arbre de talents par personnage (rétroactive)
		if not ent.has("talents"):
			ent["talents"] = {"unlocked": {}, "points": TalentTree.power_for_level(int(ent["level"]))}
		ent["unspent"] = int(ent.get("unspent", 0))
		ent["auto"] = bool(ent.get("auto", true))
		var inv: Dictionary = ent.get("invested", {})
		for k in inv.keys():
			inv[k] = int(inv[k])
		ent["invested"] = inv
		if not ent.has("spell_levels"):
			ent["spell_levels"] = {}
		# V42 : builds par personnage (rétroactif : liste vide, sorts actifs par défaut)
		Builds.ensure(data, classe)
		# Déc. 2026 : voies de spécialisation (voie principale + rangs)
		Voies.ensure(data, classe)
		# Phase 5 : stockage de maîtrise additif, sans remplacer le build historique.
		MasteryProgression.ensure_entry(classe, ent)
	data["roster"] = roster
	data["balance_v"] = BALANCE_VERSION
	_migrate_xp_curve(data)
	HeroUnlock.ensure(data, xp_for_level)   # V47 : niveau du joueur + héros débloqués (migration)
	if not data.has("difficulty"):
		# Anciennes parties : reprend le réglage global qui existait avant (Options).
		var gs: Node = get_node_or_null("/root/GameSettings")
		data["difficulty"] = int(gs.difficulty) if gs != null else 1
	# V92 : nouvelle échelle (ancien Normal → Facile, ancien Difficile → Normal, ancien Enfer → Difficile).
	if int(data.get("diff_v", 1)) < 2:
		data["difficulty"] = maxi(0, int(data["difficulty"]) - 1)
		data["diff_v"] = 2
	data["level"] = frontier_level(data)

## V92 : une sauvegarde de l'ancienne courbe d'XP (pas de « xp_curve_v ») garde ses niveaux et la fraction
## de barre en cours ; seules les valeurs d'XP sont converties vers les nouveaux paliers.
func _migrate_xp_curve(data: Dictionary) -> void:
	if int(data.get("xp_curve_v", 1)) >= 2:
		return
	var roster: Dictionary = data.get("roster", {})
	for classe: String in roster.keys():
		var ent: Dictionary = roster[classe]
		ent["xp"] = _convert_legacy_xp(int(ent.get("level", 1)), int(ent.get("xp", 0)))
	var p: Dictionary = data.get("player", {})
	if not p.is_empty():
		p["xp"] = _convert_legacy_xp(int(p.get("level", 1)), int(p.get("xp", 0)))
		data["player"] = p
	data["xp_curve_v"] = 2


## Conversion d'une sauvegarde d'avant l'équilibrage V15 : niveaux 1..50 -> 1..100,
## capital de points conservé (mêmes choix du joueur), points de sorts remis à zéro
## (les sorts ont changé), historique des niveaux de combat converti.
func _migrate_balance(data: Dictionary, roster: Dictionary) -> void:
	for classe in roster.keys():
		var ent: Dictionary = roster[classe]
		var new_lvl: int = level_from_old(clampi(int(ent.get("level", 1)), 1, 50))
		ent["level"] = new_lvl
		ent["xp"] = xp_for_level(new_lvl)
		var inv: Dictionary = ent.get("invested", {})
		var spent: int = 0
		for stat in inv.keys():
			spent += ClassRules.cost_between(String(classe), String(stat), 0, int(inv[stat]))
		ent["unspent"] = maxi(0, ClassRules.total_points_for_level(new_lvl) - spent)
		ent["spell_levels"] = {}
		if bool(ent.get("auto", true)):
			ent["unspent"] = ClassRules.auto_allocate(String(classe), inv, int(ent["unspent"]))
		ent["invested"] = inv
	var hist: Array = data.get("fight_levels", [])
	for i: int in range(hist.size()):
		hist[i] = level_from_old(clampi(int(hist[i]), 1, 50))
	data["fight_levels"] = hist
	data["balance_v"] = BALANCE_VERSION

func _roster_average(roster: Dictionary, classes: Array[String]) -> int:
	var tot: int = 0
	var n: int = 0
	for c: String in classes:
		if roster.has(c):
			tot += int(roster[c].get("level", START_LEVEL))
			n += 1
	return roundi(float(tot) / float(n)) if n > 0 else START_LEVEL

func roster_entry(data: Dictionary, classe: String) -> Dictionary:
	if not data.has("roster") or not data["roster"].has(classe):
		ensure_roster(data)
	return data.get("roster", {}).get(classe, {})

func member_level(data: Dictionary, classe: String) -> int:
	var e: Dictionary = roster_entry(data, classe)
	return int(e.get("level", START_LEVEL)) if not e.is_empty() else START_LEVEL

## Niveau minimum (au moins un héros de ce niveau) pour jouer chaque mode.
const MODE_MIN_LEVEL := {"tactique": 1, "adventure": 3, "conquest": 12}

## Plus haut niveau parmi tous les héros de la partie.
func max_hero_level(data: Dictionary) -> int:
	var best: int = START_LEVEL
	for e: Variant in (data.get("roster", {}) as Dictionary).values():
		if e is Dictionary:
			best = maxi(best, int((e as Dictionary).get("level", START_LEVEL)))
	return best


## V60 : le niveau du JOUEUR (affiché en tête de la partie) compte autant que celui du meilleur héros.
func mode_unlocked(data: Dictionary, mode: String) -> bool:
	# Mode Cartes : débloqué quand tous les héros le sont (niveau joueur 22 avec 10 classes).
	if mode == "cartes":
		return HeroUnlock.all_unlocked(data)
	var lvl: int = maxi(max_hero_level(data), HeroUnlock.player_level(data))
	return lvl >= int(MODE_MIN_LEVEL.get(mode, 1))

## ── Temps de jeu (V46) ───────────────────────────────────────────────
## Stocké dans la sauvegarde : "playtime" (total, secondes) et
## "playtime_modes" ({mode -> secondes}). Les anciennes parties sans ces
## champs sont migrées au chargement (ensure_playtime, appelé par ensure_roster).

## Au-delà de 36 h dans un seul mode, un compteur est considéré comme gonflé (réparé une fois, V97).
const PLAYTIME_SUSPECT := 36 * 3600

## Migration rétroactive : ajoute les champs de temps de jeu s'ils manquent.
func ensure_playtime(data: Dictionary) -> void:
	if data.is_empty():
		return
	_normalize_ints(data, ["playtime"])
	if not data.has("playtime") or typeof(data["playtime"]) != TYPE_INT:
		data["playtime"] = 0
	if not data.has("playtime_modes") or typeof(data["playtime_modes"]) != TYPE_DICTIONARY:
		data["playtime_modes"] = {}
	# V97 : réparation unique des compteurs gonflés (temps d'arrière-plan / de veille compté par erreur) :
	# un mode au-delà de PLAYTIME_SUSPECT est remis à zéro, le total est recalculé.
	if int(data.get("playtime_v", 0)) < 2:
		data["playtime_v"] = 2
		var modes: Dictionary = data["playtime_modes"]
		var fixed: bool = false
		for k: Variant in modes.keys():
			if int(modes[k]) > PLAYTIME_SUSPECT:
				modes[k] = 0
				fixed = true
		if fixed:
			var sum: int = 0
			for k2: Variant in modes.keys():
				sum += int(modes[k2])
			data["playtime"] = sum

## Temps de jeu total en secondes (migré si absent).
func playtime_total(data: Dictionary) -> int:
	if data.is_empty():
		return 0
	if not data.has("playtime"):
		return 0
	return maxi(0, int(data["playtime"]))

## Temps de jeu d'un mode ("tactique", "adventure" ou "conquest") en secondes.
func playtime_mode(data: Dictionary, mode: String) -> int:
	if data.is_empty() or not data.has("playtime_modes"):
		return 0
	var modes: Dictionary = data["playtime_modes"]
	if not modes.has(mode):
		return 0
	return maxi(0, int(modes[mode]))

## Ajoute `seconds` au total et au compteur du mode, en écrivant la sauvegarde.
func add_playtime(slot: int, data: Dictionary, mode: String, seconds: float) -> void:
	if slot < 0 or data.is_empty() or seconds <= 0.0:
		return
	ensure_playtime(data)
	data["playtime"] = playtime_total(data) + int(round(seconds))
	var modes: Dictionary = data["playtime_modes"]
	modes[mode] = playtime_mode(data, mode) + int(round(seconds))
	data["playtime_modes"] = modes
	write_save(slot, data)

## Formate un temps en secondes : "45 s", "12 min", "3 h 05". Toujours en
## français dans le code ; la traduction passe par en.txt (mot "min"/"h").
static func format_playtime(seconds: int) -> String:
	var s: int = maxi(0, seconds)
	if s < 60:
		return "%d s" % s
	var mins: int = s / 60
	if mins < 60:
		return "%d min" % mins
	return "%d h %02d" % [mins / 60, mins % 60]


func team_average_level(data: Dictionary) -> int:
	var classes: Array[String] = []
	for m: Dictionary in data.get("team", []):
		classes.append(String(m.get("classe", "")))
	if classes.is_empty() or not data.has("roster"):
		return START_LEVEL
	return _roster_average(data["roster"], classes)

## Niveau des ennemis du prochain combat : niveau moyen de l'équipe (+1 toutes les
## DIFFICULTY_CREEP_EVERY victoires).
func frontier_level(data: Dictionary) -> int:
	var lvl: int = team_average_level(data) + int(data.get("victories", 0)) / DIFFICULTY_CREEP_EVERY
	return clampi(lvl, 1, ClassRules.ENEMY_MAX_LEVEL)

## Niveau des ennemis du combat SÉLECTIONNÉ : le combat de la « frontière » (premier non gagné)
## s'adapte à l'équipe ; un combat déjà gagné rejoué garde le niveau auquel il a été gagné.
func enemy_level_for(data: Dictionary) -> int:
	return fight_level_of(data, selected_fight_number(data))

## Premier combat non encore gagné.
func frontier_fight_number(data: Dictionary) -> int:
	return int(data.get("victories", 0)) + 1

## Combat choisi par le joueur (0 / invalide = la frontière).
func selected_fight_number(data: Dictionary) -> int:
	var frontier: int = frontier_fight_number(data)
	var sel: int = int(data.get("selected_fight", 0))
	if sel < 1 or sel >= frontier:
		return frontier
	return sel

## Choisit le combat à jouer (1..frontière). Retourne le numéro retenu.
func select_fight(data: Dictionary, n: int) -> int:
	var frontier: int = frontier_fight_number(data)
	n = clampi(n, 1, frontier)
	data["selected_fight"] = 0 if n == frontier else n
	return n

## Niveau des ennemis du combat n (historique des combats gagnés, sinon estimation).
func fight_level_of(data: Dictionary, n: int) -> int:
	var frontier: int = frontier_fight_number(data)
	if n >= frontier:
		return frontier_level(data)
	var hist: Array = data.get("fight_levels", [])
	if n >= 1 and n <= hist.size():
		return clampi(int(hist[n - 1]), 1, ClassRules.ENEMY_MAX_LEVEL)
	return clampi(frontier_level(data) - (frontier - n) / 4, 1, ClassRules.ENEMY_MAX_LEVEL)

## Facteur d'XP selon l'écart entre le niveau du combat et celui du perso :
## combat plus bas = moins d'XP (rejouer sert à farmer les objets), plus haut = bonus.
func xp_level_factor(fight_level: int, member_level: int) -> float:
	return clampf(1.0 + float(fight_level - member_level) * 0.10, 0.10, 1.25)

## Statistiques finales d'un membre d'équipe : base (classes.txt au niveau du perso)
## + points investis + équipement (+ panoplies) + paliers PA/PM.
## PA plafonnés à 14, PM à 6 et PO à 3, quelles que soient les sources.
func member_stats(data: Dictionary, member: Dictionary) -> Dictionary:
	var classe: String = String(member.get("classe", ""))
	var ent: Dictionary = roster_entry(data, classe)
	var level: int = int(ent.get("level", START_LEVEL))
	var row: Dictionary = class_row(classe, level)
	if row.is_empty():
		return {}
	var inv: Dictionary = ent.get("invested", {})
	var agg: Dictionary = ItemRules.aggregate(member.get("equipment", {}))
	var eq: Dictionary = agg["stats"]
	var ms: Dictionary = ClassRules.milestone_bonus(classe, level)
	var fx: Dictionary = agg["fx"]
	# V27 : Pierres Élémentaires portées par le héros (stats + effets)
	var sb: Dictionary = Stones.hero_bonus(data, classe)
	for sk: String in sb["stats"].keys():
		eq[sk] = int(eq.get(sk, 0)) + int(sb["stats"][sk])
	ItemRules.merge_fx(fx, sb["fx"])
	# V151 : Bannières des Nations unies en Conquête — valables dans les trois modes
	if data.has("conquest"):
		var nb: Dictionary = ConquestSystem.banners_bonus(data.get("conquest", {}))
		for nk: String in nb["stats"].keys():
			eq[nk] = int(eq.get(nk, 0)) + int(nb["stats"][nk])
		ItemRules.merge_fx(fx, nb["fx"])
	# V42 : bonus de l'arbre de talents DU HÉROS (stocké dans le roster)
	var tb: Dictionary = TalentTree.total_bonus(data, classe)
	var pv_pct: float = 1.0 + float(tb.get("pv_pct", 0)) / 100.0
	var def_pct: float = 1.0 + float(tb.get("def_pct", 0)) / 100.0
	var dmg_pct: float = 1.0 + float(tb.get("dmg_pct", 0)) / 100.0
	var heal_pct: float = 1.0 + float(tb.get("heal_pct", 0)) / 100.0
	var crit_pct: float = float(tb.get("crit_pct", 0))
	# Déc. 2026 : voie principale (rendements des points investis) et rangs de voie (bonus + conversions)
	var voie: String = Voies.main(data, classe)
	var vb: Dictionary = Voies.total_bonus(data, classe)
	# Déc. 2026 : bonus de style (build cohérent avec son style) — mêmes clés que les rangs de voie
	var coh: Dictionary = Styles.coherence(data, classe)
	if bool(coh.get("active", false)):
		for bk: String in (coh["bonus"] as Dictionary).keys():
			var dest: String = "talent" if Voies.TALENT_KEYS.has(bk) else "fx"
			vb[dest][bk] = int(vb[dest].get(bk, 0)) + int(coh["bonus"][bk])
	var vt: Dictionary = vb["talent"]
	ItemRules.merge_fx(fx, vb["fx"])
	pv_pct += float(vt.get("pv_pct", 0)) / 100.0
	def_pct += float(vt.get("def_pct", 0)) / 100.0
	dmg_pct += float(vt.get("dmg_pct", 0)) / 100.0
	heal_pct += float(vt.get("heal_pct", 0)) / 100.0
	crit_pct += float(vt.get("crit_pct", 0))
	var inv_eff: Dictionary = {}
	for sk2: String in ClassRules.STATS:
		inv_eff[sk2] = roundi(float(inv.get(sk2, 0)) * Voies.efficiency_for(data, classe, sk2))
	var out: Dictionary = {
		"classe": classe, "level": level,
		"max_pv": roundi(float(int(row["vita"]) + int(inv_eff["vita"]) * int(ClassRules.STAT_GAIN["vita"]) + int(eq["vita"])) * pv_pct),
		"pa": mini(ClassRules.PA_CAP, int(row["pa"]) + int(ms["pa"]) + int(inv.get("pa", 0)) + int(fx.get("pa", 0)) + int(tb.get("pa", 0)) + int(vt.get("pa", 0))),
		"pm": mini(ClassRules.PM_CAP, int(row["pm"]) + int(ms["pm"]) + int(inv.get("pm", 0)) + int(fx.get("pm", 0)) + int(tb.get("pm", 0)) + int(vt.get("pm", 0))),
		"po": mini(ClassRules.PO_CAP, int(inv.get("po", 0)) + int(fx.get("po", 0))),
		"fx": fx, "sets": agg["sets"],
		"talent_dmg_pct": dmg_pct, "talent_heal_pct": heal_pct, "talent_crit_pct": crit_pct,
		"talent_def_pct": def_pct, "talent_revive_pct": int(tb.get("revive_pct", 0)) + int(vt.get("revive_pct", 0)),
		"voie": voie,
	}
	for k: String in ["force", "intelligence", "agility", "wisdom"]:
		out[k] = int(row[k]) + int(inv_eff[k]) + int(eq[k])
	out["defense"] = roundi(float(int(row["defense"]) + int(inv_eff["defense"]) + int(eq["defense"])) * def_pct)
	# Conversions de voie (ex. 30 % de la Défense s'ajoute à la Force) : après tout le reste, sans enchaînement.
	out["voie_conv"] = Voies.apply_conversions(out, vb["conv"])
	return out

## Investit 1 point de capital dans `stat`. Retourne "" si OK, sinon la raison.
func invest_point(data: Dictionary, classe: String, stat: String) -> String:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty() or not (ClassRules.STATS.has(stat) or ClassRules.BONUS_STATS.has(stat)):
		return "Statistique inconnue."
	if ClassRules.BONUS_STATS.has(stat) and int(e["invested"].get(stat, 0)) >= ClassRules.BONUS_MAX_LEVELS:
		return "Maximum %d niveaux de %s." % [ClassRules.BONUS_MAX_LEVELS, ClassRules.BONUS_STAT_LABEL[stat]]
	var cost: int = ClassRules.point_cost(classe, stat, int(e["invested"].get(stat, 0)), Voies.main(data, classe))
	if int(e["unspent"]) < cost:
		return "Capital insuffisant (%d requis)." % cost
	e["invested"][stat] = int(e["invested"].get(stat, 0)) + 1
	e["unspent"] = int(e["unspent"]) - cost
	e["auto"] = false
	return ""

## Retire 1 point investi et le rembourse.
func refund_point(data: Dictionary, classe: String, stat: String) -> String:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty() or int(e["invested"].get(stat, 0)) <= 0:
		return "Rien à retirer."
	var n: int = int(e["invested"][stat])
	e["unspent"] = int(e["unspent"]) + ClassRules.point_cost(classe, stat, n - 1, Voies.main(data, classe))
	e["invested"][stat] = n - 1
	e["auto"] = false
	return ""

## Rend tout le capital (respec gratuit) ; la classe repasse en répartition manuelle.
func reset_points(data: Dictionary, classe: String) -> void:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return
	e["invested"] = {}
	e["unspent"] = ClassRules.total_points_for_level(int(e["level"]))
	e["auto"] = false

## Répartition automatique du capital restant ; les prochains niveaux seront aussi auto-répartis.
func auto_points(data: Dictionary, classe: String) -> void:
	var e: Dictionary = roster_entry(data, classe)
	if e.is_empty():
		return
	e["unspent"] = ClassRules.auto_allocate(classe, e["invested"], int(e["unspent"]), Voies.main(data, classe))
	e["auto"] = true

## Le choix de présentation de la fiche ne dépend pas de ce marqueur. Seules
## les parties déjà 2.0 (roster limité) peuvent adopter les règles sur demande.
## Ne jamais écraser une version future ni convertir une partie V1 à 12 classes.
func can_activate_modern_mastery(data: Dictionary) -> bool:
	return not data.is_empty() and HeroUnlock.limited_roster(data) and int(data.get(MasteryCombat.SAVE_KEY, 0)) == 0


func activate_modern_mastery(data: Dictionary, in_combat: bool = false) -> bool:
	if in_combat or not can_activate_modern_mastery(data):
		return false
	# Les paliers et choix historiques ont été préparés par ensure_roster ;
	# conserver ces données ainsi que les builds, sorts, objets et talents.
	data[MasteryCombat.SAVE_KEY] = MasteryCombat.VERSION
	for classe: String in HeroUnlock.ACTIVE_CLASSES:
		var ent := roster_entry(data, classe)
		if ent.is_empty():
			continue
		MasteryProgression.ensure_entry(classe, ent)
		# La voie V1 changeait le prix des points investis. Recalculer le
		# budget sans voie et restituer le capital si l'ancienne répartition
		# dépasse le budget. Les builds inactifs seront refités à l'activation.
		var total := ClassRules.total_points_for_level(int(ent.get("level", 1)))
		var inv: Dictionary = ent.get("invested", {})
		var spent := 0
		for stat: String in ClassRules.STATS + ClassRules.BONUS_STATS:
			spent += ClassRules.cost_between(classe, stat, 0, int(inv.get(stat, 0)))
		if spent > total:
			ent["invested"] = {}
			spent = 0
		ent["unspent"] = total - spent
		# Ne pas auto-dépenser d'anciens points de voie lors de la conversion.
		# Une répartition automatique reste automatique sous les nouvelles règles.
		if bool(ent.get("auto", true)):
			ent["unspent"] = ClassRules.auto_allocate(classe, ent["invested"], int(ent["unspent"]))
	return true


## Configuration moderne : aucun coût, aucun changement de rang ou de niveau de sort.
## Il s'agit du héros / build actif, et non du niveau du joueur.
func choose_mastery(data: Dictionary, classe: String, stage: int, id: String, in_combat: bool) -> String:
	if in_combat:
		return "Choix impossible en combat."
	if not MasteryCombat.enabled(data, classe) or not HeroUnlock.is_unlocked(data, classe):
		return "Maîtrise moderne non disponible."
	var reason := MasteryProgression.choose(classe, roster_entry(data, classe), stage, id, false)
	if reason.is_empty():
		progression_changed.emit()
	return reason


func reset_mastery(data: Dictionary, classe: String, in_combat: bool) -> bool:
	if in_combat or not MasteryCombat.enabled(data, classe) or not HeroUnlock.is_unlocked(data, classe):
		return false
	var ok := MasteryProgression.reset_choices(classe, roster_entry(data, classe), false)
	if ok:
		progression_changed.emit()
	return ok


## Déc. 2026 : choisit (ou change) la voie principale d'un héros. Les coûts du capital changent avec la
## voie : en répartition auto, tout le capital est re-réparti selon la nouvelle recette ; en manuel, la
## répartition est gardée si elle reste payable, sinon le capital est rendu. Retourne "" si réussi.
func choose_voie(data: Dictionary, classe: String, voie: String) -> String:
	var why: String = Voies.choose_main(data, classe, voie)
	if why != "":
		return why
	var e: Dictionary = roster_entry(data, classe)
	if bool(e.get("auto", true)):
		e["invested"] = {}
	refit_capital(data, classe)
	progression_changed.emit()
	return ""


## Déc. 2026 : choisit la classe avancée d'un héros ; ses sorts exclusifs déjà débloqués rejoignent
## les sorts actifs s'il reste de la place. Retourne "" si réussi.
func choose_adv(data: Dictionary, classe: String, adv_id: String) -> String:
	var why: String = Voies.choose_adv(data, classe, adv_id)
	if why != "":
		return why
	var e: Dictionary = roster_entry(data, classe)
	var cur: Array = Builds.active_spells(data, classe)
	for sn: String in Voies.adv_def(classe, adv_id).get("spells", []):
		var lv: int = spell_unlock_level(classe, sn)
		if lv <= int(e["level"]) and not cur.has(sn) and cur.size() < Builds.MAX_ACTIVE_SPELLS:
			cur.append(sn)
	Builds.set_active_spells(data, classe, cur)
	if bool(e.get("voie_auto", false)):
		Voies.auto_spend(data, classe)
	progression_changed.emit()
	return ""


## Recalcule le capital libre d'un héros pour sa voie actuelle (les coûts dépendent de la voie) :
## en auto, tout ce qui reste est réparti ; en manuel, la répartition est gardée si elle reste
## payable, sinon le capital est rendu. Puis, si la répartition auto des voies est active, les
## points de voie libres sont dépensés.
func refit_capital(data: Dictionary, classe: String) -> void:
	var e: Dictionary = roster_entry(data, classe)
	var voie: String = Voies.main(data, classe)
	var total: int = ClassRules.total_points_for_level(int(e["level"]))
	var inv: Dictionary = e.get("invested", {})
	var spent: int = 0
	for st: String in inv.keys():
		spent += ClassRules.cost_between(classe, st, 0, int(inv[st]), voie)
	if spent > total:
		e["invested"] = {}
		spent = 0
	e["unspent"] = total - spent
	if bool(e.get("auto", true)):
		e["unspent"] = ClassRules.auto_allocate(classe, e["invested"], int(e["unspent"]), voie)
	if bool(e.get("voie_auto", false)):
		Voies.auto_spend(data, classe)

# ═══════════════════════════════════════════════════════════════════════════
#  XP
# ═══════════════════════════════════════════════════════════════════════════

## XP brute d'un combat à partir de la liste des ennemis [{type, level, boss}].
func fight_xp(enemies: Array, fight_level: int = 0) -> int:
	var total: float = 0.0
	for e: Dictionary in enemies:
		var xp: float = float(xp_for_enemy(String(e.get("type", "")), int(e.get("level", 1))))
		if bool(e.get("boss", false)):
			xp *= ClassRules.BOSS_XP_MULT
		total += xp
	var xp_cap: int = combat_xp(fight_level if fight_level > 0 else DEFAULT_FIGHT_LEVEL)
	return mini(roundi(total * ClassRules.FIGHT_XP_MULT), xp_cap)

## Distribue l'XP à toute la roster. Retourne le rapport par classe :
## { classe: { gain, from_level, to_level, points, spells, in_team } }
func award_xp(data: Dictionary, raw_xp: int, ratio: float = 1.0, fight_level: int = 0) -> Dictionary:
	ensure_roster(data)
	var team_classes: Array[String] = []
	for m: Dictionary in data.get("team", []):
		team_classes.append(String(m.get("classe", "")))
	var avg: int = team_average_level(data)
	var report: Dictionary = {}
	# V47 : le joueur gagne l'XP du combat à 100 % ; aucun héros ne peut dépasser son niveau.
	var raw_xp_f: float = float(raw_xp) * ClassRules.XP_GAIN_MULT   # V92 : -25 % sur tous les gains d'XP
	var p_gain: float = raw_xp_f * ratio * HeroUnlock.PLAYER_XP_MULT
	if fight_level > 0:
		p_gain *= xp_level_factor(fight_level, HeroUnlock.player_level(data))
	var player_rep: Dictionary = HeroUnlock.add_xp(data, roundi(p_gain), xp_for_level, level_for_xp)
	data["last_player"] = player_rep
	var player_cap: int = HeroUnlock.player_level(data)
	for classe: String in data["roster"].keys():
		var e: Dictionary = data["roster"][classe]
		var in_team: bool = team_classes.has(classe)
		var gain: float = raw_xp_f * ratio * ClassRules.xp_mult(classe)
		if fight_level > 0:
			gain *= xp_level_factor(fight_level, int(e["level"]))
		if not in_team:
			gain *= ClassRules.BENCH_XP_RATIO   # classes hors équipe : 10 % de l'XP
		var g: int = roundi(gain)
		var from_lvl: int = int(e["level"])
		e["xp"] = int(e["xp"]) + g
		var to_lvl: int = mini(mini(Edition.max_level(), player_cap), level_for_xp(int(e["xp"])))
		to_lvl = maxi(to_lvl, from_lvl)
		if Edition.is_demo() and to_lvl >= Edition.max_level():
			e["xp"] = mini(int(e["xp"]), xp_for_level(Edition.max_level()))   # V460 : pas d'XP au-delà du plafond de démo
		var pts: int = 0
		if to_lvl > from_lvl:
			pts = (to_lvl - from_lvl) * ClassRules.POINTS_PER_LEVEL
			e["unspent"] = int(e["unspent"]) + pts
			e["level"] = to_lvl
			# V42 : paliers de l'arbre de talents (1 point de pouvoir tous les 5 niveaux à partir du niveau 15)
			TalentTree.apply_level_up(data, classe, from_lvl, to_lvl)
			# V43 : les sorts qui se débloquent comblent les places libres du build actif
			Builds.on_level_up(data, classe, from_lvl, to_lvl)
			if bool(e.get("auto", true)):
				e["unspent"] = ClassRules.auto_allocate(classe, e["invested"], int(e["unspent"]), Voies.main(data, classe))
			if bool(e.get("voie_auto", false)):
				Voies.auto_spend(data, classe)
			if bool(e.get("spell_auto", false)):
				auto_spells(data, classe)
			MasteryProgression.ensure_entry(classe, e)
		var modern := MasteryCombat.enabled(data, classe)
		var fresh_spells: Array = spells_unlocked_between(classe, from_lvl, to_lvl)
		if modern:
			fresh_spells = fresh_spells.filter(func(n: Variant) -> bool: return Voies.spell_allowed(data, classe, String(n)))
		report[classe] = {"gain": g, "from_level": from_lvl, "to_level": to_lvl, "points": pts,
			"voie_points": 0 if modern else Voies.points_for_level(to_lvl) - Voies.points_for_level(from_lvl),
			"voie_unlocked": not modern and from_lvl < Voies.UNLOCK_LEVEL and to_lvl >= Voies.UNLOCK_LEVEL,
			"adv_unlocked": not modern and from_lvl < Voies.ADV_LEVEL and to_lvl >= Voies.ADV_LEVEL,
			"mastery_stage_unlocked": MasteryProgression.stage_for_level(to_lvl) > MasteryProgression.stage_for_level(from_lvl) if modern else false,
			"spells": fresh_spells, "in_team": in_team,
			"xp": int(e["xp"]), "xp_next": xp_for_level(mini(Edition.max_level(), to_lvl + 1)),
			"xp_cur": xp_for_level(to_lvl)}
	return report

# ═══════════════════════════════════════════════════════════════════════════
#  Victoire / défaite : progression + loots
# ═══════════════════════════════════════════════════════════════════════════

## À appeler après une victoire : XP pour tout le monde, 1-4 loots avec rareté.
## info (facultatif) : { "enemies": [{type, level, boss}], "turns": int, "boss": bool }
## Retourne la sauvegarde mise à jour (à écrire ensuite) ou {} si pas de partie active.
# ═══════════════════════════════════════════════════════════════════════════
#  V18 : objectifs de combat et synergies de classes
# ═══════════════════════════════════════════════════════════════════════════

## Duos de classes : bonus appliqué à toute l'équipe au début du combat.
## [classe A, classe B, nom, statut, valeur (%), description]
const SYNERGIES: Array = [
	["Tank", "Heal", "Rempart béni", "def_up", 10.0, "+10 % de défense pour l'équipe"],
	["Mage", "Géomancien", "Arcanes telluriques", "dmg_up", 10.0, "+10 % de dégâts pour l'équipe"],
	["Chasseur", "Assassin", "Traque", "dmg_up", 8.0, "+8 % de dégâts pour l'équipe"],
	["Druide", "Sylvain", "Cercle de la forêt", "mres_up", 12.0, "+12 % de résistance magique pour l'équipe"],
	["Invocateur", "Druide", "Pacte sauvage", "def_up", 8.0, "+8 % de défense pour l'équipe"],
	["Tank", "Mage", "Garde arcanique", "mres_up", 10.0, "+10 % de résistance magique pour l'équipe"],
	["Artificier", "Tank", "Ligne fortifiée", "def_up", 10.0, "+10 % de défense pour l'équipe"],
	["Artificier", "Chasseur", "Tir croisé", "dmg_up", 8.0, "+8 % de dégâts pour l'équipe"],
	["Champion", "Heal", "Gloire et lumière", "dmg_up", 8.0, "+8 % de dégâts pour l'équipe"],
	["Magnétiseur", "Artificier", "Ferronnerie", "def_up", 10.0, "+10 % de défense pour l'équipe"],
	["Magnétiseur", "Champion", "Lames aimantées", "dmg_up", 10.0, "+10 % de dégâts pour l'équipe"],
]

## Trios de classes (V42) : bonus plus puissant quand les 3 classes sont réunies.
## [classe A, classe B, classe C, nom, statut, valeur (%), description]
const SYNERGY_TRIOS: Array = [
	["Tank", "Mage", "Druide", "Égide arcanique", "def_up", 15.0, "+15 % de défense pour l'équipe"],
	["Tank", "Heal", "Artificier", "Bastion vivant", "def_up", 12.0, "+12 % de défense pour l'équipe"],
	["Assassin", "Chasseur", "Sylvain", "Meute", "dmg_up", 12.0, "+12 % de dégâts pour l'équipe"],
	["Mage", "Druide", "Invocateur", "Cercle ancien", "mres_up", 15.0, "+15 % de résistance magique pour l'équipe"],
	["Tank", "Chasseur", "Heal", "Ligne de front", "dmg_up", 10.0, "+10 % de dégâts pour l'équipe"],
	["Artificier", "Géomancien", "Invocateur", "Forge élémentaire", "dmg_up", 12.0, "+12 % de dégâts pour l'équipe"],
	["Assassin", "Mage", "Géomancien", "Assaut mystique", "dmg_up", 15.0, "+15 % de dégâts pour l'équipe"],
	["Druide", "Sylvain", "Heal", "Bénédiction sylvestre", "mres_up", 12.0, "+12 % de résistance magique pour l'équipe"],
]


## Synergies de trio actives pour une liste de classes.
func active_synergy_trios(classes: Array) -> Array:
	var out: Array = []
	for sy: Array in SYNERGY_TRIOS:
		if classes.has(String(sy[0])) and classes.has(String(sy[1])) and classes.has(String(sy[2])):
			out.append({"name": String(sy[3]), "status": String(sy[4]), "value": float(sy[5]),
				"desc": String(sy[6]), "trio": "%s + %s + %s" % [sy[0], sy[1], sy[2]]})
	return out


## Synergies actives pour une liste de classes : [{name, status, value, desc, pair}]
func active_synergies(classes: Array) -> Array:
	var out: Array = []
	for sy: Array in SYNERGIES:
		if classes.has(String(sy[0])) and classes.has(String(sy[1])):
			out.append({"name": String(sy[2]), "status": String(sy[3]), "value": float(sy[4]),
				"desc": String(sy[5]), "pair": "%s + %s" % [sy[0], sy[1]]})
	return out


const OBJECTIVE_SWIFT_TURNS := 4

## Objectif du prochain combat (modes Tactique et Aventure ; la Conquête a ses propres défis).
## Déterministe : le même tant que le combat n'est pas joué.
func combat_objective(data: Dictionary) -> Dictionary:
	if data.is_empty() or String(data.get("campaign_mode", "")) == "conquest":
		return {}
	var n: int = int(data.get("victories", 0)) + int(data.get("replays", 0)) + int(data.get("defeats", 0))
	var h: int = absi(("%d:%s" % [n, String(data.get("name", ""))]).hash())
	var kinds: Array = ["swift", "flawless", "chief", "no_heal", "all_hit", "hold"]
	var kind: String = String(kinds[h % kinds.size()])
	var lvl: int = enemy_level_for(data)
	var res_name: String = String(RES_TYPES[(h / 7) % RES_TYPES.size()])
	var out: Dictionary = {"kind": kind, "gold": 30 + 5 * lvl, "resources": {res_key(res_name, 2): 1 + lvl / 20}}
	match kind:
		"swift":
			out["label"] = "Gagner en %d tours ou moins" % OBJECTIVE_SWIFT_TURNS
		"flawless":
			out["label"] = "Gagner sans qu'aucun héros ne tombe"
		"chief":
			out["label"] = "Vaincre le chef (l'ennemi le plus résistant) en premier"
		"no_heal":
			out["label"] = "Gagner sans aucun soin"
		"all_hit":
			out["label"] = "Chaque héros inflige des dégâts"
		"hold":
			out["label"] = "Tenir la rune du centre à chaque fin de round"
	out["reward_text"] = "+%d or · +%d %s R2" % [int(out["gold"]), 1 + lvl / 20, res_name]
	return out


func _objective_met(obj: Dictionary, info: Dictionary) -> bool:
	match String(obj.get("kind", "")):
		"swift":
			return int(info.get("turns", 99)) <= OBJECTIVE_SWIFT_TURNS
		"flawless":
			return info.has("deaths") and int(info["deaths"]) == 0
		"chief":
			return bool(info.get("chief_first", false))
		"no_heal":
			return info.has("heal_total") and int(info["heal_total"]) == 0
		"all_hit":
			return bool(info.get("all_hit", false))
		"hold":
			return bool(info.get("rune_held", false))
	return false


## Nation dont l'éclat peut tomber après ce combat : celle du combat (Tactique), du donjon en cours
## ou, à défaut (Aventure / Conquête), une Nation tirée au hasard.
func _shard_biome(data: Dictionary, info: Dictionary, fight_no: int, campaign: bool) -> String:
	var b: String = String(info.get("biome", ""))
	if Stones.DATA.has(b):
		return b
	if campaign:
		var d: String = adventure_dungeon_biome(data)
		if d != "":
			return Dungeons.base(d)
		return String(Stones.ORDER[_rng.randi_range(0, Stones.ORDER.size() - 1)])
	return biome_for_fight(fight_no)


func register_victory(data: Dictionary, info: Dictionary = {}) -> Dictionary:
	if data.is_empty():
		return {}
	ensure_roster(data)
	var fight_no: int = selected_fight_number(data)
	# Aventure / Conquête : les gains sont partagés, mais la bataille ne compte pas
	# comme un combat de la campagne Tactique (frontière, cycle des biomes, boss).
	var campaign: bool = CAMPAIGN_FIGHTS_ISOLATED and String(data.get("campaign_mode", "")) in ["adventure", "conquest"]
	var frontier: bool = fight_no == frontier_fight_number(data) and not campaign
	var fight_level: int = campaign_fight_level(data) if campaign else enemy_level_for(data)
	var was_boss: bool = bool(info.get("boss", is_boss_fight(data)))
	# Défi optionnel de Conquête : évalué avant que le siège n'avance
	_conquest_eval_challenge(data, info)
	var enemies: Array = info.get("enemies", [])
	if enemies.is_empty():
		enemies = [{"type": "Gobelin", "level": fight_level, "boss": false},
			{"type": "Squelette", "level": fight_level, "boss": false},
			{"type": "Loup", "level": fight_level, "boss": false},
			{"type": "Dragonnet", "level": fight_level, "boss": was_boss}]
	# V453 : bonus d'une équipe réduite (1 héros ×1,5 ; 2 héros ×1,2) sur l'XP et l'or
	var team_bonus: float = ClassRules.small_team_bonus((data.get("team", []) as Array).size())
	data["last_team_bonus"] = team_bonus
	var report: Dictionary = award_xp(data, fight_xp(enemies, fight_level), team_bonus, fight_level)
	if frontier:
		data["victories"] = int(data.get("victories", 0)) + 1
		var hist: Array = data.get("fight_levels", [])
		hist.append(fight_level)
		data["fight_levels"] = hist
		data["selected_fight"] = 0
	elif not campaign:
		data["replays"] = int(data.get("replays", 0)) + 1
	# Passe 02 (08) : le gris-gris (+% de chances de butin) peut ajouter un objet.
	var loots: Array = _roll_loots(fight_level, was_boss, int(info.get("drop_bonus", 0)))
	var trophy := _sylve_trophy(data)
	if not trophy.is_empty():
		loots.append(trophy)
	for l: Dictionary in loots:
		data["inventory"].append(l)
	data["last_loots"] = loots
	# Passe 02 (08) : un consommable tombe rarement ; le gris-gris augmente la chance.
	var cs_chance: float = 0.06 + float(int(info.get("drop_bonus", 0))) / 100.0
	if _rng.randf() < cs_chance:
		var cs_ids: Array = CONSUMABLES.keys()
		var cid: String = String(cs_ids[_rng.randi_range(0, cs_ids.size() - 1)])
		add_consumable(data, cid, 1)
		data["last_consumable"] = cid
	# Butin de cartes du mode Cartes (TCG) : tombe aussi en Tactique, Aventure et Conquête
	data["last_card_loot"] = JccCollection.combat_loot(data, fight_level, was_boss, String(data.get("campaign_mode", "")) == "adventure")
	# Butin de craft : ressources selon le nombre d'ennemis vaincus, un peu d'or.
	var drops: Dictionary = _roll_resource_drops(enemies.size(), was_boss)
	add_resources(data, drops)
	var gold_gain: int = roundi(float((50 + 10 * fight_level) * (3 if was_boss else 1)) * team_bonus)
	data["gold"] = int(data.get("gold", 0)) + (gold_gain if (frontier or campaign) else int(gold_gain * 0.6))
	data["last_resources"] = drops
	# V113 : éclat de Pierre Élémentaire (rare), même si la Pierre de la Nation est déjà possédée
	var shard_drop: Dictionary = Shards.roll_fight(_rng, _shard_biome(data, info, fight_no, campaign), was_boss)
	for sb: String in shard_drop.keys():
		Shards.add(data, sb, int(shard_drop[sb]))
	data["last_shards"] = shard_drop
	# V362 : éclat de caractéristique (Force, Défense…) avec un rang qui dépend du niveau du combat
	var stat_drop: Dictionary = Shards.roll_stat_fight(_rng, fight_level, was_boss)
	var stat_got: Dictionary = {}
	if not stat_drop.is_empty():
		Shards.stat_add(data, String(stat_drop["stat"]), int(stat_drop["rank"]), 1)
		stat_got["%s|%d" % [String(stat_drop["stat"]), int(stat_drop["rank"])]] = 1
	data["last_stat_shards"] = stat_got
	data["level"] = frontier_level(data)
	data["last_result"] = {"victory": true, "xp": report, "boss": was_boss, "fight_level": fight_level,
		"turns": int(info.get("turns", 0)), "fight_no": fight_no, "replay": not frontier and not campaign}
	# Journal cumulé des loots gagnés dans cette partie
	var log_arr: Array = data.get("loot_log", [])
	for l: Dictionary in loots:
		log_arr.append({
			"type": l.get("type", ""), "name": l.get("name", ""), "level": int(l.get("level", 0)),
			"rarity": l.get("rarity", "commun"),
			"force": int(l.get("force", 0)), "intelligence": int(l.get("intelligence", 0)),
			"agility": int(l.get("agility", 0)), "wisdom": int(l.get("wisdom", 0)),
			"vita": int(l.get("vita", 0)), "defense": int(l.get("defense", 0)),
		})
	data["loot_log"] = log_arr
	# Objectif de combat (évalué avec l'objectif annoncé AVANT ce combat)
	var obj: Dictionary = info.get("objective", {})
	if not obj.is_empty():
		var ok: bool = _objective_met(obj, info)
		obj["success"] = ok
		if ok:
			data["gold"] = int(data.get("gold", 0)) + int(obj["gold"])
			add_resources(data, obj["resources"])
			Achievements.bump(data, "objectives")
		data["last_result"]["objective"] = obj
	# V43 : la Pierre Élémentaire ne tombe plus en Tactique ni en Conquête : seuls les Donjons d'Aventure la donnent (_dungeon_victory)
	# V28 : tableau des primes du jour
	var bounty_done: Array[String] = Bounties.on_victory(data, info)
	if not bounty_done.is_empty():
		data["last_result"]["bounties"] = bounty_done
	_apply_campaign_victory(data)
	# V146 : l'empire vit aussi pendant les victoires des autres modes
	if String(data.get("campaign_mode", "")) != "conquest" and data.has("conquest"):
		var cq_out: Dictionary = data.get("conquest", {})
		var names_out: Dictionary = {}
		for cid_out: String in CONQUEST_CITIES.keys():
			names_out[cid_out] = String(CONQUEST_CITIES[cid_out].get("name", cid_out))
		cq_out["_names"] = names_out
		var alert: String = ConquestSystem.outside_victory(data, cq_out, _rng, CONQUEST_ROUTES)
		cq_out.erase("_names")
		data["conquest"] = cq_out
		if alert != "" and data.has("last_result"):
			data["last_result"]["conquest_alert"] = alert
	# Succès (V18 + contre-la-montre V42 : les succès de vitesse sont des
	# records par partie, débloqués dans l'écran Succès — plus de réglage global)
	Achievements.bump(data, "wins")
	if int(info.get("deaths", 1)) == 0 and info.has("deaths"):
		Achievements.bump(data, "flawless")
	# V152 : succès de difficulté
	var gs_won: Node = get_node_or_null("/root/GameSettings")
	var diff_won: int = int(gs_won.call("save_difficulty", data)) if gs_won != null else int(data.get("difficulty", 1))
	if diff_won >= 2:
		Achievements.bump(data, "wins_hard")
		if int(info.get("deaths", 1)) == 0 and info.has("deaths"):
			Achievements.bump(data, "flawless_hard")
	if diff_won >= 3:
		Achievements.bump(data, "wins_hell")
	Achievements.record_speed(data, int(info.get("turns", 0)), was_boss)
	if was_boss:
		Achievements.bump(data, "bosses")
	Achievements.bump(data, "loots", loots.size())
	data["last_achievements"] = []
	Achievements.check(data)
	progression_changed.emit()
	return data

## Défaite : un peu d'XP de consolation, pas de loot, pas de recul.
func register_defeat(data: Dictionary, info: Dictionary = {}) -> Dictionary:
	if data.is_empty():
		return {}
	ensure_roster(data)
	var campaign: bool = CAMPAIGN_FIGHTS_ISOLATED and String(data.get("campaign_mode", "")) in ["adventure", "conquest"]
	var fight_level: int = campaign_fight_level(data) if campaign else enemy_level_for(data)
	var enemies: Array = info.get("enemies", [])
	var report: Dictionary = {}
	if not enemies.is_empty():
		report = award_xp(data, fight_xp(enemies, fight_level), ClassRules.DEFEAT_XP_RATIO, fight_level)
	data["defeats"] = int(data.get("defeats", 0)) + 1
	data["last_loots"] = []
	data["last_card_loot"] = ""
	data["last_resources"] = {}
	data["last_shards"] = {}
	data["last_stat_shards"] = {}
	data["level"] = frontier_level(data)
	data["last_result"] = {"victory": false, "xp": report, "boss": bool(info.get("boss", false)),
		"fight_level": fight_level, "turns": int(info.get("turns", 0))}
	_apply_campaign_defeat(data)
	data["last_achievements"] = []
	Achievements.check(data)
	progression_changed.emit()
	return data

## Applique les conséquences de campagne au même profil que le mode Tactique.
## La ville n'est ajoutée au territoire qu'après une victoire réelle.
## Journal court et persistant des événements de campagne.
func conquest_add_event(conquest: Dictionary, event_text: String) -> void:
	if event_text.strip_edges().is_empty():
		return
	var events: Array = conquest.get("events", [])
	events.append(event_text)
	while events.size() > 8:
		events.pop_front()
	conquest["events"] = events

## V146 : horloge de la Conquête (secondes Unix) et jour local ; `conquest_clock_override` sert aux tests.
var conquest_clock_override: int = 0

func conquest_now() -> int:
	return conquest_clock_override if conquest_clock_override > 0 else int(Time.get_unix_time_from_system())

func conquest_today() -> int:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) if conquest_clock_override <= 0 else 0
	return int(floor(float(conquest_now() + bias * 60) / float(ConquestSystem.DAY_SECONDS)))

## À l'ouverture de la carte de Conquête : impôts accumulés et offensives manquées ({} s'il ne s'est rien passé).
func conquest_process_absence(data: Dictionary) -> Dictionary:
	var conquest: Dictionary = data.get("conquest", {})
	if conquest.is_empty():
		return {}
	var names: Dictionary = {}
	for cid: String in CONQUEST_CITIES.keys():
		names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
	conquest["_names"] = names
	var report: Dictionary = ConquestSystem.process_absence(data, conquest, conquest_now(), _rng)
	conquest = data.get("conquest", conquest)
	conquest.erase("_names")
	data["conquest"] = conquest
	if not report.is_empty():
		report["text"] = ConquestSystem.absence_report_text(report, names)
	return report


func _apply_campaign_victory(data: Dictionary) -> void:
	var mode: String = String(data.get("campaign_mode", ""))
	if mode == "conquest":
		var conquest: Dictionary = data.get("conquest", {})
		var pending: String = String(conquest.get("pending_city", ""))
		# V145 : combat de DÉFENSE gagné — l'offensive est brisée ; ce n'est pas un siège.
		var defended: Dictionary = {}
		if ConquestSystem.is_defense_battle(conquest):
			defended = ConquestSystem.defense_won(data, conquest)
			conquest = data.get("conquest", conquest)
			pending = ""
		var just_conquered: String = pending
		if pending != "":
			var sieges: Dictionary = conquest.get("sieges", {})
			var progress: int = int(sieges.get(pending, 0))
			progress += 1
			if progress >= conquest_city_battles(pending, conquest):
				# Ville prise : annexion et fin du siège
				var owned: Array = conquest.get("owned", ["capitale"])
				if not owned.has(pending):
					owned.append(pending)
					conquest["owned"] = owned
					conquest_add_event(conquest, "Ville annexée : %s" % conquest_city_name(pending))
				conquest["just_annexed"] = pending
				# Général vaincu : sa forteresse est tombée, la région respire.
				var fallen_general: String = String(ConquestSystem.GENERALS.get(pending, {}).get("name", ""))
				if fallen_general != "":
					conquest_add_event(conquest, "☠ %s est vaincu ! Sa région ne lance plus d'offensives." % fallen_general)
					var remaining: int = ConquestSystem.living_generals_count(conquest)
					if remaining == 0:
						conquest_add_event(conquest, "★ Tous les généraux du Roi Squelette sont tombés : l'assaut du Donjon s'annonce moins redoutable.")
				# Butin thématique versé uniquement à la première annexion.
				var rewarded: Array = conquest.get("rewarded", [])
				var reward: Dictionary = CONQUEST_CITY_REWARDS.get(pending, {}) if not rewarded.has(pending) else {}
				if not rewarded.has(pending):
					rewarded.append(pending)
					conquest["rewarded"] = rewarded
				var lost_list: Array = conquest.get("lost", [])
				if lost_list.has(pending):
					lost_list.erase(pending)
					conquest["lost"] = lost_list
					conquest["retaken"] = pending
				if not reward.is_empty():
					var reward_resources: Dictionary = reward.get("resources", {})
					add_resources(data, reward_resources)
					data["gold"] = int(data.get("gold", 0)) + int(reward.get("gold", 0))
					conquest["last_city_reward"] = {
						"city": pending,
						"name": String(reward.get("name", "Butin de conquête")),
						"resources": reward_resources.duplicate(true),
						"gold": int(reward.get("gold", 0)),
					}
					var reward_summary: PackedStringArray = []
					for resource: String in reward_resources.keys():
						reward_summary.append("+%d %s" % [int(reward_resources[resource]), resource])
					if int(reward.get("gold", 0)) > 0:
						reward_summary.append("+%d or" % int(reward.get("gold", 0)))
					conquest_add_event(conquest, "Butin : %s (%s)" % [String(reward.get("name", "Récompense")), ", ".join(reward_summary)])
				conquest["pending_city"] = ""
				conquest.erase("pending_level")
				sieges.erase(pending)
				conquest["sieges"] = sieges
			else:
				# Siège en cours : la ville reste la cible pour la suite
				sieges[pending] = progress
				conquest["sieges"] = sieges
				conquest_add_event(conquest, "Siège : %s — %d/%d victoires" % [conquest_city_name(pending), progress, conquest_city_battles(pending, conquest)])
		# Production de l'empire : les bâtiments des villes possédées
		# rapportent leurs ressources à chaque bataille gagnée.
		var empire_yield: Dictionary = conquest_empire_yield(conquest)
		if not empire_yield.is_empty():
			add_resources(data, empire_yield)
			conquest["last_yield"] = empire_yield
		# Décrément du pillage, puis la boucle de campagne : revenus, garnisons,
		# raids, offensives annoncées et événements (ConquestSystem).
		_tick_ravage(conquest)
		var names: Dictionary = {}
		for cid: String in CONQUEST_CITIES.keys():
			names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
		data["conquest"] = conquest
		# Lieutenance : les missions de cartographie révèlent des villes encore
		# inconnues (le même état que les belvédères d'Aventure).
		var adv: Dictionary = data.get("adventure", {})
		var known: Array = adv.get("revealed_cities", [])
		var unrevealed: Array = []
		for cid: String in CONQUEST_CITIES.keys():
			if cid == "capitale" or cid == "donjon_roi":
				continue
			if not (conquest.get("owned", []) as Array).has(cid) and not known.has(cid):
				unrevealed.append(cid)
		ConquestSystem.after_victory(data, conquest, _rng, CONQUEST_ROUTES, names, just_conquered, unrevealed)
		conquest = data.get("conquest", conquest)
		# V151 : Nations unies et chapitres de campagne
		var cq_names: Dictionary = {}
		for cn: String in CONQUEST_CITIES.keys():
			cq_names[cn] = String(CONQUEST_CITIES[cn].get("name", cn))
		conquest["_names"] = cq_names
		ConquestSystem.announce_united(conquest)
		var chapters_done: Array = ConquestSystem.advance_chapters(data, conquest)
		conquest = data.get("conquest", conquest)
		conquest.erase("_names")
		if not chapters_done.is_empty():
			conquest["last_chapters"] = chapters_done.map(func(c: Dictionary) -> String: return String(c["id"]))
		# V146 : une bataille de Conquête remet l'absence à zéro ; première victoire du jour = revenus doublés
		ConquestSystem.touch_activity(conquest, conquest_now())
		var day_gold: int = ConquestSystem.daily_bonus(data, conquest, conquest_today())
		if day_gold > 0:
			var day_news: Array = conquest.get("news", [])
			day_news.push_front("☀ Première victoire du jour : revenus de l'empire doublés (+%d or)." % day_gold)
			conquest["news"] = day_news
		data["conquest"] = conquest
		if not defended.is_empty():
			var who: String = String(defended.get("general", ""))
			var txt: String = "★ OFFENSIVE BRISÉE EN PERSONNE à %s%s ! Garnison intacte. Butin : +%d or." % [
				conquest_city_name(String(defended["city"])), (" — %s bat en retraite" % who) if who != "" else "", int(defended["loot"])]
			var news: Array = conquest.get("news", [])
			news.push_front(txt)
			conquest["news"] = news
			ConquestSystem.log_event(conquest, txt)
			conquest_add_event(conquest, "Offensive brisée en personne : %s" % conquest_city_name(String(defended["city"])))
			conquest["last_defense"] = defended
			data["conquest"] = conquest
		var newly_revealed: Array = conquest.get("missions_revealed", [])
		if not newly_revealed.is_empty():
			var adv2: Dictionary = data.get("adventure", {})
			var known2: Array = adv2.get("revealed_cities", [])
			for cid: String in newly_revealed:
				if not known2.has(cid):
					known2.append(cid)
			adv2["revealed_cities"] = known2
			data["adventure"] = adv2
			conquest.erase("missions_revealed")
			data["conquest"] = conquest
		# Le choix de préparation ne s'applique qu'à une seule bataille,
		# même si le siège de cette ville nécessite plusieurs vagues.
		conquest.erase("pending_tactic")
		data["conquest"] = conquest
	elif mode == "adventure":
		var adventure: Dictionary = data.get("adventure", {})
		var pending_challenge: String = String(adventure.get("pending_challenge", ""))
		var mob: Dictionary = AdventureMobs.parse_challenge(pending_challenge)
		if not mob.is_empty():
			# Groupe de monstres errant : il disparaît, le contrat de la carte avance.
			var mz: String = String(mob["zone"])
			var gone: Dictionary = AdventureMobs.defeat(adventure, mz, int(mob["id"]))
			if not gone.is_empty():
				if AdventureMobs.is_boss(gone):
					adventure["last_boss"] = adventure_boss_reward(data, mz)
				Quests.on_mob_defeated(adventure, mz)     # quêtes de chasse des PNJ de la carte
				QuestsMain.on_mob_defeated(adventure, mz, gone)   # quêtes principales : chasse, élite, rapport
				var filled: Dictionary = AdventureMobs.progress(adventure, mz, gone)
				if not filled.is_empty():
					var rew: Dictionary = adventure_contract_reward(data, mz, filled)
					adventure["last_contract"] = rew
			adventure["pending_challenge"] = ""
			adventure.erase("pending_level")
			adventure.erase("pending_name")
			adventure.erase("pending_count")
			adventure.erase("pending_boss")
			data["adventure"] = adventure
		elif adventure_dungeon_biome(data) != "":
			_dungeon_victory(data, adventure, pending_challenge, adventure_dungeon_biome(data))
		elif pending_challenge != "":
			var completed: Array = adventure.get("completed", [])
			if not completed.has(pending_challenge):
				completed.append(pending_challenge)
			adventure["completed"] = completed
			adventure["pending_challenge"] = ""
			adventure.erase("pending_level")
			adventure.erase("pending_name")
			adventure.erase("pending_count")
			adventure.erase("pending_boss")
			data["adventure"] = adventure

## V43 : Nation du donjon dont le défi d'Aventure est en cours ("" si ce n'est pas un donjon).
func adventure_dungeon_biome(data: Dictionary) -> String:
	if String(data.get("campaign_mode", "")) != "adventure":
		return ""
	var key: String = String(data.get("adventure", {}).get("pending_challenge", ""))
	if key == "":
		return ""
	return String(adventure_poi_by_key(key).get("guardian", ""))


## V43 : une salle de donjon vient d'être gagnée. Avance l'expédition ; à la 4e salle : butin,
## tirage de la Pierre (50 % la 1re fois, puis 5 %) et bilan du donjon.
func _dungeon_victory(data: Dictionary, adventure: Dictionary, key: String, biome: String) -> void:
	var nation: String = Dungeons.base(biome)   # V82 : « Forêt#2 » → « Forêt » (paliers de donjon)
	var res: Dictionary = Dungeons.win_room(adventure, biome, _rng.randf(), Stones.has(data, nation))
	if bool(res["cleared"]):
		QuestsMain.on_dungeon_cleared(adventure, biome)   # quêtes principales : objectifs de donjon
		if String(res["stone_roll"]) == "won" and Stones.grant(data, nation):
			data["last_result"]["stone"] = nation
			Achievements.bump(data, "stones")
		elif String(res["stone_roll"]) in ["owned", "missed"]:
			# V113 : sans Pierre à gagner, le Gardien peut laisser des éclats (toujours possible)
			var sh: Dictionary = Shards.roll_dungeon(_rng, nation)
			for sb: String in sh.keys():
				Shards.add(data, sb, int(sh[sb]))
			var ls: Dictionary = data.get("last_shards", {})
			for sb2: String in sh.keys():
				ls[sb2] = int(ls.get(sb2, 0)) + int(sh[sb2])
			data["last_shards"] = ls
			res["shards"] = sh
		var lvl: int = Dungeons.room_level(biome, Dungeons.ROOMS)
		var sdrop: Dictionary = Shards.roll_stat_dungeon(_rng, lvl)   # V362 : éclat de caractéristique
		if not sdrop.is_empty():
			Shards.stat_add(data, String(sdrop["stat"]), int(sdrop["rank"]), 1)
			var lss: Dictionary = data.get("last_stat_shards", {})
			var sk: String = "%s|%d" % [String(sdrop["stat"]), int(sdrop["rank"])]
			lss[sk] = int(lss.get(sk, 0)) + 1
			data["last_stat_shards"] = lss
			res["stat_shard"] = sdrop
		var gold: int = 100 + 15 * lvl
		data["gold"] = int(data.get("gold", 0)) + gold
		var res_name: String = String(CONQUEST_BIOME_RESOURCE.get(nation, Nations.resource_of(nation)))
		var loot_res: Dictionary = {res_name: 3 + lvl / 12, res_key(res_name, 2): 1 + lvl / 30}
		add_resources(data, loot_res)
		res["gold"] = gold
		res["resources"] = loot_res
		var drops: Array = _roll_loots(lvl + 2, true)
		if not drops.is_empty():
			data["inventory"].append(drops[0])
			res["item"] = drops[0]
		# V142 : la Nation suivante s'ouvre quand TOUS les donjons de celle-ci sont terminés (portail de la carte)
		if adventure_nation_cleared(adventure, String(adventure.get("zone", ""))) \
				and String(ADVENTURE_ZONES.get(String(adventure.get("zone", "")), {}).get("biome", "")) == nation:
			var from_zone: String = String(adventure.get("zone", ""))
			var known: Array = adventure.get("zones_unlocked", [])
			for next_id: String in ADVENTURE_ZONES.keys():
				if String(ADVENTURE_ZONES[next_id].get("unlock", "")) == from_zone and not known.has(next_id):
					adventure_unlock_zone(adventure, next_id)
					res["unlocked_zone"] = next_id
		if bool(res["first_clear"]):
			var completed: Array = adventure.get("completed", [])
			if not completed.has(key):
				completed.append(key)
			adventure["completed"] = completed
	data["last_result"]["dungeon"] = res
	adventure["pending_challenge"] = ""
	adventure.erase("pending_level")
	adventure.erase("pending_name")
	adventure.erase("pending_count")
	data["adventure"] = adventure


## Récompense d'un contrat d'Aventure rempli, versée tout de suite à la sauvegarde.
## Retourne { title, zone, gold, resources, xp, item } pour l'affichage.
func adventure_contract_reward(data: Dictionary, zone: String, c: Dictionary) -> Dictionary:
	var lvl: int = maxi(1, int(c.get("level", adventure_zone_level(zone))))
	var elite: bool = String(c.get("kind", "")) == "elite"
	var mult: float = 1.6 if elite else 1.0
	var gold: int = roundi(float(40 + 8 * lvl) * mult)
	var res_name: String = String(CONQUEST_BIOME_RESOURCE.get(adventure_zone_biome(zone), Nations.resource_of(adventure_zone_biome(zone))))
	var res: Dictionary = {res_name: 3 + lvl / 8}
	if elite:
		res[res_key(res_name, 2)] = 1 + lvl / 25
	add_resources(data, res)
	data["gold"] = int(data.get("gold", 0)) + gold
	var xp: int = roundi(float(combat_xp(lvl)) * (1.5 if elite else 0.4 * float(int(c.get("need", 2)))))
	award_xp(data, xp, 1.0, lvl)
	var out: Dictionary = {"title": "Contrat d'élite rempli !" if elite else "Contrat de chasse rempli !",
		"zone": zone, "gold": gold, "resources": res, "xp": xp}
	if elite:
		var drops: Array = _roll_loots(lvl + 2, true)
		if not drops.is_empty():
			data["inventory"].append(drops[0])
			out["item"] = drops[0]
	return out

## Récompense unique de maîtrise d'une carte (tous les lieux et trouvailles) : un objet
## rare ou mieux du niveau de la carte, de l'or et des ressources.
func adventure_mastery_reward(data: Dictionary, zone: String) -> Dictionary:
	var adv: Dictionary = data.get("adventure", {})
	var mastered: Array = adv.get("mastered", [])
	if mastered.has(zone):
		return {}
	mastered.append(zone)
	adv["mastered"] = mastered
	var lvl: int = adventure_zone_level(zone)
	var gold: int = 80 + 10 * lvl
	data["gold"] = int(data.get("gold", 0)) + gold
	var res_name: String = String(CONQUEST_BIOME_RESOURCE.get(adventure_zone_biome(zone), Nations.resource_of(adventure_zone_biome(zone))))
	var res: Dictionary = {res_key(res_name, 2): 2 + lvl / 20}
	add_resources(data, res)
	var out: Dictionary = {"zone": zone, "gold": gold, "resources": res}
	var drops: Array = _roll_loots(lvl + 3, true)
	if not drops.is_empty():
		data["inventory"].append(drops[0])
		out["item"] = drops[0]
	return out

# ═══════════════════════════════════════════════════════════════════════
## V506 : récompense d'un Gardien errant vaincu sur la carte d'Aventure — or, ressources et un objet.
func adventure_boss_reward(data: Dictionary, zone: String) -> Dictionary:
	var lvl: int = adventure_zone_level(zone)
	var gold: int = 90 + 12 * lvl
	data["gold"] = int(data.get("gold", 0)) + gold
	var biome: String = adventure_zone_biome(zone)
	var res_name: String = String(CONQUEST_BIOME_RESOURCE.get(biome, Nations.resource_of(biome)))
	var res: Dictionary = {res_key(res_name, 2): 2 + lvl / 15}
	add_resources(data, res)
	var out: Dictionary = {"zone": zone, "gold": gold, "resources": res}
	var drops: Array = _roll_loots(lvl + 4, true)
	if not drops.is_empty():
		var inv: Array = data.get("inventory", [])
		inv.append(drops[0])
		data["inventory"] = inv
		out["item"] = drops[0]
	return out

#  MODE AVENTURE — état, brouillard de guerre et pont vers la Conquête
# ═══════════════════════════════════════════════════════════════════════

## Initialise (si besoin) l'état Aventure d'une sauvegarde et le retourne.
## Structure : { zone, hero_pos:[x,y], moves, discovered:["zone,x,y"...],
##              completed:["zone,x,y"...], pending_challenge:"",
##              zones_unlocked:[zone...], revealed_cities:[ville...] }
func adventure_state(data: Dictionary) -> Dictionary:
	if not data.has("adventure") or not (data["adventure"] is Dictionary) \
			or data["adventure"].is_empty():
		data["adventure"] = {
			"zone": "foret_sylve",
			"hero_pos": ADVENTURE_ZONES["foret_sylve"]["start"].duplicate(),
			"moves": 0, "discovered": [], "completed": [],
			"pending_challenge": "", "zones_unlocked": ["foret_sylve"],
			"revealed_cities": [],
		}
	var adv: Dictionary = data["adventure"]
	if not adv.has("zones_unlocked") or (adv["zones_unlocked"] as Array).is_empty():
		adv["zones_unlocked"] = ["foret_sylve"]
	# V81 : les anciennes zones fondues dans une nation disparaissent des zones débloquées.
	var zl: Array = adv["zones_unlocked"]
	var zl2: Array = []
	for z: Variant in zl:
		if ADVENTURE_ZONES.has(String(z)):
			zl2.append(z)
	if zl2.is_empty():
		zl2 = ["foret_sylve"]
	adv["zones_unlocked"] = zl2
	if String(adv.get("zone", "")) == "" or not ADVENTURE_ZONES.has(String(adv.get("zone", ""))):
		adv["zone"] = "foret_sylve"
		adv.erase("pos3d")
		adv.erase("pos3d_zone")
	# V142 : les zones débloquées suivent la règle des donjons (une ancienne règle ouvrait des Nations
	# de haut niveau trop tôt). On ne garde que les zones réellement accessibles.
	var zl3: Array = []
	for zc: String in adventure_chain():
		if adventure_zone_accessible(adv, zc):
			zl3.append(zc)
	for zo: Variant in zl2:
		if not adventure_chain().has(String(zo)) and not zl3.has(zo):
			zl3.append(zo)
	if zl3.is_empty():
		zl3 = ["foret_sylve"]
	adv["zones_unlocked"] = zl3
	var zone: Dictionary = ADVENTURE_ZONES[String(adv["zone"])]
	var pos: Array = adv.get("hero_pos", [])
	# V117 : en carte 2D, la planche peut être bien plus grande que l'île du catalogue (54×36) :
	# sans cela, un héros parti au-delà était renvoyé au départ à chaque rechargement (retour de combat…).
	var lim := Vector2i(int(zone["size"][0]), int(zone["size"][1]))
	if String(data.get("adventure_view", "")) == "map":
		var bsz: Vector2i = BoardArt.size(String(adv["zone"]))
		lim = Vector2i(maxi(lim.x, bsz.x), maxi(lim.y, bsz.y))
	if pos.size() != 2 or int(pos[0]) < 0 or int(pos[1]) < 0 \
				or int(pos[0]) >= lim.x or int(pos[1]) >= lim.y:
		adv["hero_pos"] = zone["start"].duplicate()
	for k: String in ["discovered", "completed", "revealed_cities", "finds"]:
		if not adv.has(k) or not (adv[k] is Array):
			adv[k] = []
	if not adv.has("pending_challenge"):
		adv["pending_challenge"] = ""
	# Première visite : le brouillard se lève autour du point de départ.
	if (adv["discovered"] as Array).is_empty():
		var start: Array = adv.get("hero_pos", zone["start"])
		adventure_move(adv, Vector2i(int(start[0]), int(start[1])))
		adv["moves"] = 0
	return adv

## Métadonnées d'une zone du catalogue Aventure.
func adventure_zone_meta(zone_id: String) -> Dictionary:
	return ADVENTURE_ZONES.get(zone_id, {})

## Nom affichable d'une zone (retourne l'id si inconnue).
func adventure_zone_name(zone_id: String) -> String:
	return String(ADVENTURE_ZONES.get(zone_id, {}).get("name", zone_id))

## Biome de combat / rendu d'une zone Aventure.
func adventure_zone_biome(zone_id: String) -> String:
	return String(ADVENTURE_ZONES.get(zone_id, {}).get("biome", "Forêt"))

## POI à une position donnée d'une zone : {} si pas de POI.
## POI d'après sa clé « zone,x,y » ({} si inconnu).
func adventure_poi_by_key(key: String) -> Dictionary:
	var parts: PackedStringArray = key.split(",")
	if parts.size() != 3:
		return {}
	return pois_of(parts[0]).get("%s,%s" % [parts[1], parts[2]], {})

func adventure_poi(zone_id: String, pos: Vector2i) -> Dictionary:
	var key := "%d,%d" % [pos.x, pos.y]
	return pois_of(zone_id).get(key, {})

## Tous les POI d'une zone.
func adventure_zone_pois(zone_id: String) -> Dictionary:
	return pois_of(zone_id)

static var _pois_cache: Dictionary = {}

## V81 : POI d'une zone = catalogue écrit à la main (ADVENTURE_POIS : donjons, POI clés,
## énigmes) + lieux générés de façon DÉTERMINISTE pour remplir les grandes zones par
## nation (92 × 56 depuis V542). Le cache garantit des clés stables d'une frame à l'autre (et d'une
## sauvegarde à l'autre, puisque la génération ne dépend que de zone_id).
static func pois_of(zone_id: String) -> Dictionary:
	if not BoardArt.def(zone_id).is_empty():
		return BoardArt.pois(zone_id)      # V83 : planche illustrée (carte 2D)
	if _pois_cache.has(zone_id):
		return _pois_cache[zone_id]
	var out: Dictionary = (ADVENTURE_POIS.get(zone_id, {}) as Dictionary).duplicate(true)
	var meta: Dictionary = ADVENTURE_ZONES.get(zone_id, {})
	var sz: Array = meta.get("size", [14, 10])
	if int(sz[0]) >= 40:
		var w: int = int(sz[0])
		var h: int = int(sz[1])
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(zone_id.hash()) + 8181
		var band: Vector2i = AdventureMobs.level_range(zone_id)
		var dungeon_lvl: int = int(band.y) + 1
		for k: String in out.keys():
			if String(out[k].get("guardian", "")) != "":
				dungeon_lvl = int(out[k]["level"])
		var gates: Dictionary = AdventureTerrain.gates_of(zone_id)
		var st: Array = meta.get("start", [1, 3])
		var start := Vector2i(int(st[0]), int(st[1]))
		_add_dungeon_tiers(out, meta, w, h)
		var kinds: Array[String] = ["combat", "chest", "camp", "combat", "reveal", "chest", "combat", "camp"]
		var names := {
			"combat": ["Camp de monstres", "Embuscade", "Repaire des bêtes", "Poste ennemi", "Antre du prédateur"],
			"chest": ["Coffre scellé", "Cache du voyageur", "Relique oubliée", "Sac abandonné", "Trésor enfoui"],
			"camp": ["Bivouac", "Feu de camp", "Refuge", "Clairière paisible"],
			"reveal": ["Belvédère", "Point de vue", "Tour de guet"],
		}
		var descs := {
			"combat": "Des ennemis rôdent ici.",
			"chest": "Quelque chose brille sous les débris.",
			"camp": "Un endroit sûr pour reprendre souffle.",
			"reveal": "Du sommet, la région se dévoile.",
		}
		var n: int = 0
		var guard: int = 0
		var want: int = clampi(int(12.0 * float(w) * float(h) / float(72 * 48)), 12, 24)   # ~17 lieux générés sur 92 × 56
		while n < want and guard < 1600:
			guard += 1
			var c := Vector2i(rng.randi_range(3, w - 4), rng.randi_range(3, h - 4))
			var key := "%d,%d" % [c.x, c.y]
			if out.has(key) or gates.has(c) or c == start:
				continue
			var far := true
			for k2: String in out.keys():
				var p2: Vector2i = AdventureTerrain.parse(k2)
				if absi(p2.x - c.x) + absi(p2.y - c.y) < 4:
					far = false
					break
			if not far:
				continue
			var kind: String = kinds[n % kinds.size()]
			var lvl: int = rng.randi_range(int(band.x), maxi(int(band.x), dungeon_lvl - 2))
			var pool: Array = names[kind]
			out[key] = {"kind": kind, "name": String(pool[rng.randi_range(0, pool.size() - 1)]),
				"level": lvl, "desc": String(descs[kind])}
			n += 1
	_pois_cache[zone_id] = out
	return out

## Donjons de paliers 1 à 4 d'une zone de Nation du monde généré (vues 3D) ; le palier 5 est le donjon
## principal, déjà dans ADVENTURE_POIS. V142 : QUATRE donjons de palier, soit 5 donjons par Nation comme
## sur les planches de la carte 2D (avant : seulement les paliers 2 et 4). Mêmes noms que les planches.
const DUNGEON_TIER_NAMES := {
	"Forêt": ["Grotte de la Feuille", "Antre de la Patte", "Sanctuaire de Cristal", "Crypte du Chêne Noir"],
	"Brasier": ["Galerie des Scories", "Mine de Braise", "Antre de la Salamandre", "Fosse Ardente"],
	"Brumes": ["Crypte du Marais Noir", "Ruines englouties", "Cabane des Noyés", "Souche du Vieux Saule"],
	"Montagne": ["Forge Givrée", "Caverne du Givre", "Tour des Runes Violettes", "Mine d'Or Gelée"],
	"Vents": ["Nid des Bourrasques", "Grotte Venteuse", "Pont des Rafales", "Aire des Tempêtes"],
	"Ombres": ["Chapelle Éteinte", "Caveau Funèbre", "Galerie des Murmures", "Ossuaire Profond"],
	"Désert": ["Puits Asséché", "Tombe Ensablée", "Temple du Scarabée", "Hypogée des Sables"],
	"Marées": ["Anse aux Coquillages", "Grotte Marine", "Phare Englouti", "Épave Maudite"],
	"Cristaux": ["Filon Scintillant", "Galerie Cristalline", "Salle des Prismes", "Géode Profonde"],
	"Rouages": ["Dépôt de Ferraille", "Fonderie Oubliée", "Chaîne de Montage", "Cœur des Rouages"],
	"Arènes": ["Fosse aux Fauves", "Vestiaires des Lutteurs", "Hypogée du Colisée", "Lice des Légendes"],
	"Aimants": ["Galerie Rouillée", "Filon de Magnétite", "Puits Polaire", "Cœur de l'Aimant"],
}
## Ancre de chaque palier (grille de référence 54 × 36, remise à l'échelle de la carte : w/54, h/36),
## de plus en plus loin du départ. Les paliers 2 et 4 gardent
## leur place d'avant V142 : ils sont posés en premier (voir DUNGEON_TIER_ORDER).
const DUNGEON_TIER_ANCHORS := {1: Vector2i(13, 15), 2: Vector2i(21, 25), 3: Vector2i(30, 9), 4: Vector2i(43, 8)}
const DUNGEON_TIER_ORDER: Array[int] = [2, 4, 1, 3]


static func _add_dungeon_tiers(out: Dictionary, meta: Dictionary, w: int, h: int) -> void:
	var nation: String = ""
	for k: String in out.keys():
		if String(out[k].get("guardian", "")) != "":
			nation = String(out[k]["guardian"])
	if nation == "" or not DUNGEON_TIER_NAMES.has(nation):
		return
	var names: Array = DUNGEON_TIER_NAMES[nation]
	for tier: int in DUNGEON_TIER_ORDER:
		var anchor: Vector2i = DUNGEON_TIER_ANCHORS[tier]
		anchor = Vector2i(clampi(anchor.x * w / 54, 4, w - 5), clampi(anchor.y * h / 36, 4, h - 5))
		var best := Vector2i(-1, -1)
		var best_d: float = INF
		for y: int in range(4, h - 4):
			for x: int in range(4, w - 4):
				var c := Vector2i(x, y)
				if out.has("%d,%d" % [x, y]) or (absi(x - w * 2 / 3) <= 2 and absi(y - h / 3) <= 4):
					continue          # pas sur un lieu existant ni dans le ravin
				var too_close: bool = false
				for k2: String in out.keys():
					var p2: Vector2i = AdventureTerrain.parse(k2)
					if absi(p2.x - x) + absi(p2.y - y) < 6:
						too_close = true
						break
				if too_close:
					continue
				var d: float = Vector2(c).distance_to(Vector2(anchor))
				if d < best_d:
					best_d = d
					best = c
		if best.x < 0:
			continue
		var key: String = Dungeons.tier_key(nation, tier)
		out["%d,%d" % [best.x, best.y]] = {"kind": "combat", "guardian": key, "name": String(names[tier - 1]),
			"level": Dungeons.room_level(key, Dungeons.ROOMS),
			"desc": "Quatre salles, palier %d sur %d : plus bas dans la Nation, la Pierre n'est pas ici." % [tier, Dungeons.TIERS]}


## Clé de sauvegarde d'un POI ("zone,x,y").
func adventure_poi_key(zone_id: String, pos: Vector2i) -> String:
	return "%s,%d,%d" % [zone_id, pos.x, pos.y]

## Une zone est-elle débloquée (elle-même ou son prédécesseur complété via
## son POI exit) ? Une zone sans prérequis est toujours débloquée.
func adventure_zone_unlocked(adv: Dictionary, zone_id: String) -> bool:
	var prereq: String = String(ADVENTURE_ZONES.get(zone_id, {}).get("unlock", ""))
	if prereq == "":
		return true
	return (adv.get("zones_unlocked", []) as Array).has(zone_id)

## Déplace le héros dans sa zone courante : révèle le brouillard de guerre
## autour de la nouvelle position (rayon ADVENTURE_FOG_RADIUS). Retourne
## la liste des clés nouvellement découvertes.
func adventure_move(adv: Dictionary, pos: Vector2i) -> Array:
	var zone_id: String = String(adv.get("zone", "foret_sylve"))
	var zone: Dictionary = ADVENTURE_ZONES.get(zone_id, {})
	if zone.is_empty():
		return []
	adv["hero_pos"] = [pos.x, pos.y]
	adv["moves"] = int(adv.get("moves", 0)) + 1
	# Passe 02 (09) : les lieux proches deviennent « découverts » — un seul état partagé
	# entre les vues (carte 2D, ISO, 3D, monde ouvert), posé avant le retour des planches.
	_mark_pois_seen(adv, zone_id, pos)
	# V117 : une planche (carte 2D) est toujours visible en entière : pas de brouillard à tenir à jour.
	# (sur 144×144 cases, la liste des découvertes grossissait sans fin et était parcourue à chaque pas)
	if not BoardArt.def(zone_id).is_empty():
		return []
	var discovered: Array = adv.get("discovered", [])
	var fresh: Array = []
	var radius: int = ADVENTURE_FOG_RADIUS
	var w: int = int(zone["size"][0])
	var h: int = int(zone["size"][1])
	for y: int in range(maxi(0, pos.y - radius), mini(h, pos.y + radius + 1)):
		for x: int in range(maxi(0, pos.x - radius), mini(w, pos.x + radius + 1)):
			var key := "%s,%d,%d" % [zone_id, x, y]
			if not discovered.has(key):
				discovered.append(key)
				fresh.append(key)
	adv["discovered"] = discovered
	return fresh

## Une case est-elle découverte (hors brouillard) dans la zone courante ?
func adventure_cell_discovered(adv: Dictionary, pos: Vector2i) -> bool:
	var key := "%s,%d,%d" % [String(adv.get("zone", "foret_sylve")), pos.x, pos.y]
	return (adv.get("discovered", []) as Array).has(key)


# ── Passe 02 (09) : découverte des LIEUX (POI) — un seul état partagé entre les vues ─────────────
## Sauvegarde rétro-compatible : sans clé « pois_seen » (anciennes parties), les zones déjà
## visitées sont considérées découvertes — tout reste visible, on ne rejoue pas la découverte.

## Lieux découverts d'une zone : { "x,y" : true } (tout est vu si la clé est absente).
func adventure_pois_seen(adv: Dictionary, zone_id: String) -> Dictionary:
	if not adv.has("pois_seen"):
		var all: Dictionary = {}
		for k: String in pois_of(zone_id).keys():
			all[k] = true
		return all
	return ((adv["pois_seen"] as Dictionary).get(zone_id, {}) as Dictionary)


## Un lieu précis est-il découvert (vu de près au moins une fois) ?
func adventure_poi_seen(adv: Dictionary, zone_id: String, key: String) -> bool:
	return bool(adventure_pois_seen(adv, zone_id).get(key, false))


## Marque comme découverts les lieux dans le rayon de brouillard autour du héros
## (appelé à chaque déplacement, toutes vues confondues).
func _mark_pois_seen(adv: Dictionary, zone_id: String, pos: Vector2i) -> void:
	if not adv.has("pois_seen"):
		var all_zones: Dictionary = {}
		for z: String in ADVENTURE_ZONES.keys():
			var seen_z: Dictionary = {}
			for k: String in pois_of(z).keys():
				seen_z[k] = true
			all_zones[z] = seen_z
		adv["pois_seen"] = all_zones
		return
	var seen: Dictionary = ((adv["pois_seen"] as Dictionary).get(zone_id, {}) as Dictionary)
	var changed: bool = false
	var r: int = ADVENTURE_FOG_RADIUS
	for k: String in pois_of(zone_id).keys():
		if seen.has(k):
			continue
		var p: Vector2i = AdventureTerrain.parse(k)
		if absi(p.x - pos.x) <= r and absi(p.y - pos.y) <= r:
			seen[k] = true
			changed = true
	if changed:
		(adv["pois_seen"] as Dictionary)[zone_id] = seen


## Liste des lieux d'une zone avec leur état de découverte :
## [{key, name, kind, level, state}] — state ∈ {"done", "seen", "unknown"}
## (le nom n'est révélé qu'après découverte).
func adventure_lieux_list(adv: Dictionary, zone_id: String) -> Array:
	var defs: Dictionary = pois_of(zone_id)
	var seen: Dictionary = adventure_pois_seen(adv, zone_id)
	var out: Array = []
	for k: String in defs.keys():
		var poi: Dictionary = defs[k]
		var st: String = "unknown"
		if bool(seen.get(k, false)):
			st = "done" if adventure_poi_completed(adv, "%s,%s" % [zone_id, k]) else "seen"
		out.append({"key": k, "name": String(poi.get("name", "Lieu")), "kind": String(poi.get("kind", "")),
			"level": int(poi.get("level", 0)), "dungeon": Dungeons.is_dungeon(poi), "state": st})
	return out


## Compteur de lieux découverts d'une zone : {seen, total, done}.
func adventure_lieux_progress(adv: Dictionary, zone_id: String) -> Dictionary:
	var defs: Dictionary = pois_of(zone_id)
	var seen: Dictionary = adventure_pois_seen(adv, zone_id)
	var n: int = 0
	var d: int = 0
	for k: String in defs.keys():
		if bool(seen.get(k, false)):
			n += 1
			if adventure_poi_completed(adv, "%s,%s" % [zone_id, k]):
				d += 1
	return {"seen": n, "total": defs.size(), "done": d}

## Un POI est-il déjà complété (clé "zone,x,y") ?
func adventure_poi_completed(adv: Dictionary, key: String) -> bool:
	return (adv.get("completed", []) as Array).has(key)

## La carte indexe par case, le gestionnaire enregistre « zone,x,y ».
func adventure_location_completed(adv: Dictionary, zone: String, cell_key: String) -> bool:
	var done: Array = adv.get("completed", [])
	return done.has(zone + "," + cell_key) or done.has(cell_key) or done.has(zone + ":" + cell_key)


## V456 : avancement d'une zone = lieux accomplis / lieux total (un donjon compte dès qu'il a été terminé une fois).
## → {done, total, dungeons_done, dungeons_total, pct}
func adventure_zone_progress(adv: Dictionary, zone_id: String) -> Dictionary:
	var defs: Dictionary = pois_of(zone_id)
	var done: int = 0
	var dd: int = 0
	var dt: int = 0
	for key: String in defs.keys():
		var poi: Dictionary = defs[key]
		var ok: bool = adventure_location_completed(adv, zone_id, key)
		if Dungeons.is_dungeon(poi):
			dt += 1
			ok = ok or Dungeons.clears(adv, String(poi.get("guardian", ""))) > 0
			if ok:
				dd += 1
		if ok:
			done += 1
	var total: int = defs.size()
	return {"done": done, "total": total, "dungeons_done": dd, "dungeons_total": dt,
		"pct": int(round(100.0 * float(done) / float(total))) if total > 0 else 0}


## Marque un POI complété. Si c'est une sortie (exit), débloque la zone
## suivante du catalogue. Si c'est un belvédère (reveal), révèle les villes
## de la zone côté Conquête (pont inter-modes). Retourne la liste des
## révélations ("zone:<id>" ou id de ville).
func adventure_complete_poi(adv: Dictionary, poi_key: String, kind: String = "") -> Array:
	var completed: Array = adv.get("completed", [])
	if not completed.has(poi_key):
		completed.append(poi_key)
	adv["completed"] = completed
	var zone_id: String = String(adv.get("zone", "foret_sylve"))
	var poi_kind: String = kind
	if poi_kind == "":
		poi_kind = "exit"
		var pos_part := poi_key.substr(zone_id.length() + 1)
		for k: String in pois_of(zone_id).keys():
			if k == pos_part:
				poi_kind = String(pois_of(zone_id)[k].get("kind", "exit"))
				break
	var revealed: Array = []
	# V118 : un chemin de retour (« back ») mène à la Nation précédente sans rien débloquer :
	# seule la sortie principale (portail scellé par le Gardien) ouvre la Nation suivante.
	var poi_def: Dictionary = pois_of(zone_id).get(poi_key.substr(zone_id.length() + 1), {})
	if poi_kind == "exit" and bool(poi_def.get("back", false)):
		return revealed
	if poi_kind == "exit" and adventure_nation_cleared(adv, zone_id):
		for next_id: String in ADVENTURE_ZONES.keys():
			if String(ADVENTURE_ZONES[next_id].get("unlock", "")) == zone_id:
				var unlocked: Array = adv.get("zones_unlocked", [])
				if not unlocked.has(next_id):
					unlocked.append(next_id)
					adv["zones_unlocked"] = unlocked
					revealed.append("zone:" + next_id)
	elif poi_kind == "reveal":
		var cities: Array = ADVENTURE_ZONES.get(zone_id, {}).get("reveals", [])
		var known: Array = adv.get("revealed_cities", [])
		for city_id: String in cities:
			if not known.has(city_id):
					known.append(city_id)
					revealed.append(city_id)
		adv["revealed_cities"] = known
	return revealed

## Débloque une zone Aventure (retour de conquête, événement…).
func adventure_unlock_zone(adv: Dictionary, zone_id: String) -> void:
	if not ADVENTURE_ZONES.has(zone_id):
		return
	var unlocked: Array = adv.get("zones_unlocked", [])
	if not unlocked.has(zone_id):
		unlocked.append(zone_id)
	adv["zones_unlocked"] = unlocked

## Change de zone Aventure (si débloquée) : le héros repart du point de
## départ de la zone et son brouillard y est révélé autour de lui.
func adventure_enter_zone(adv: Dictionary, zone_id: String) -> bool:
	if not ADVENTURE_ZONES.has(zone_id) or not adventure_zone_unlocked(adv, zone_id):
		return false
	adv["zone"] = zone_id
	adv["hero_pos"] = ADVENTURE_ZONES[zone_id]["start"].duplicate()
	# V115 : sur une planche (carte 2D), on part de son propre départ (le diorama a une case jouable au départ du catalogue)
	if not BoardArt.def(zone_id).is_empty():
		var bst: Vector2i = BoardArt.start(zone_id)
		adv["hero_pos"] = [bst.x, bst.y]
	var pos := Vector2i(int(adv["hero_pos"][0]), int(adv["hero_pos"][1]))
	adventure_move(adv, pos)
	adv["moves"] = maxi(0, int(adv.get("moves", 1)) - 1)
	return true

## Zones débloquées d'une partie Aventure (pour le sélecteur de l'UI).
func adventure_available_zones(adv: Dictionary) -> Array:
	var out: Array = []
	for zone_id: String in ADVENTURE_ZONES.keys():
		if adventure_zone_unlocked(adv, zone_id):
			out.append(zone_id)
	return out

# ── Monde d'Aventure : grille de cartes et portes (façon Dofus Touch) ────────
const ADVENTURE_DIRS := {"N": Vector2i(0, -1), "E": Vector2i(1, 0), "S": Vector2i(0, 1), "W": Vector2i(-1, 0)}
const ADVENTURE_OPPOSITE := {"N": "S", "S": "N", "E": "W", "W": "E"}
const ADVENTURE_DIR_LABEL := {"N": "nord", "E": "est", "S": "sud", "W": "ouest"}

## V40 : étages du monde. Les Nations des Vents et des Brumes flottent dans le ciel, celles des
## Ombres, des Cristaux et du Brasier sont sous terre ; les autres sont en surface.
## 1 = ciel, 0 = surface, -1 = profondeurs.
const ADVENTURE_LAYER := {"Vents": 1, "Brumes": 1, "Ombres": -1, "Cristaux": -1, "Brasier": -1}
const ADVENTURE_LAYER_NAME := {1: "Ciel", 0: "Surface", -1: "Profondeurs"}

func adventure_biome_layer(biome: String) -> int:
	return int(ADVENTURE_LAYER.get(biome, 0))

func adventure_zone_layer(zone_id: String) -> int:
	return adventure_biome_layer(adventure_zone_biome(zone_id))

## Passage entre deux cartes : nom et récit selon le changement d'étage (0 = même étage).
func adventure_climb_info(from_zone: String, to_zone: String) -> Dictionary:
	var a: int = adventure_zone_layer(from_zone)
	var b: int = adventure_zone_layer(to_zone)
	var d: int = b - a
	if d == 0:
		return {"climb": 0, "label": "", "text": ""}
	if b == 1:
		return {"climb": d, "label": "Courant ascendant" if a == 0 else "Colonne de brume",
			"text": "Un courant ascendant vous emporte au-dessus des nuages…" if a == 0 else "Une colonne de brume vous hisse des profondeurs jusqu'au ciel…"}
	if b == -1:
		return {"climb": d, "label": "Descente" if a == 0 else "Cascade de brume",
			"text": "Vous descendez dans les profondeurs, la lumière du jour s'éloigne…" if a == 0 else "Vous plongez dans une cascade de brume jusqu'aux profondeurs…"}
	if a == 1:
		return {"climb": d, "label": "Descente des nuées", "text": "Vous redescendez des nuées vers la terre ferme…"}
	return {"climb": d, "label": "Remontée", "text": "Vous remontez vers la surface : le jour revient…"}

## Position d'une carte sur la grille du monde (calculs dans AdventureTerrain).
func adventure_zone_grid(zone_id: String) -> Vector2i:
	return AdventureTerrain.grid_of(zone_id)

## Carte voisine dans une direction ("" si le bord de l'île donne sur le vide).
func adventure_neighbor(zone_id: String, dir: String) -> String:
	return AdventureTerrain.neighbor(zone_id, dir)

## Case de la porte d'un bord : milieu du côté (axe x de la grille = est/ouest).
func adventure_gate_cell(zone_id: String, dir: String) -> Vector2i:
	return AdventureTerrain.gate_cell(zone_id, dir)

## Portes de la carte : { Vector2i case : {"dir", "to"} }.
func adventure_gates(zone_id: String) -> Dictionary:
	return AdventureTerrain.gates_of(zone_id)

## ── Ordre des Nations et accès (V142) ───────────────────────────────────────────────────────────
## Règle unique, pour toutes les vues (carte 2D, 3D iso, monde ouvert, carte du monde) : une Nation
## s'ouvre quand TOUS les donjons de la Nation précédente ont été terminés au moins une fois.
## Aucune condition de niveau. Revenir vers une Nation déjà traversée est toujours permis.

static var _chain_cache: Array[String] = []

## Zones d'Aventure dans l'ordre de progression (chaîne des « unlock »).
static func adventure_chain() -> Array[String]:
	if not _chain_cache.is_empty():
		return _chain_cache
	var out: Array[String] = []
	var cur: String = ""
	for _i: int in range(ADVENTURE_ZONES.size()):
		var nxt: String = ""
		for z: String in ADVENTURE_ZONES.keys():
			if String(ADVENTURE_ZONES[z].get("unlock", "")) == cur and not out.has(z):
				nxt = z
				break
		if nxt == "":
			break
		out.append(nxt)
		cur = nxt
	_chain_cache = out
	return out


## Clés des donjons d'une zone de Nation (paliers 1 à 5) ; vide si la zone n'a pas de donjon.
static func adventure_dungeon_keys(zone_id: String) -> Array[String]:
	var out: Array[String] = []
	var nation: String = String(ADVENTURE_ZONES.get(zone_id, {}).get("biome", ""))
	if not DUNGEON_TIER_NAMES.has(nation):
		return out
	for t: int in range(1, Dungeons.TIERS + 1):
		out.append(Dungeons.tier_key(nation, t))
	return out


## Nom affiché d'un donjon (d'après sa clé « Forêt#2 » ou « Forêt »).
static func adventure_dungeon_name(zone_id: String, dungeon_key: String) -> String:
	var pois: Dictionary = pois_of(zone_id)
	for k: String in pois.keys():
		if String((pois[k] as Dictionary).get("guardian", "")) == dungeon_key:
			return String(pois[k].get("name", dungeon_key))
	var nation: String = Dungeons.base(dungeon_key)
	var t: int = Dungeons.tier(dungeon_key)
	if t < Dungeons.TIERS and DUNGEON_TIER_NAMES.has(nation):
		return String((DUNGEON_TIER_NAMES[nation] as Array)[t - 1])
	return "Donjon de la Nation"


## Donjons de la zone jamais terminés (noms, du palier le plus bas au plus haut).
func adventure_dungeons_left(adv: Dictionary, zone_id: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in adventure_dungeon_keys(zone_id):
		if Dungeons.clears(adv, k) <= 0:
			out.append(adventure_dungeon_name(zone_id, k))
	return out


## Tous les donjons de la Nation de cette zone ont-ils été terminés au moins une fois ?
func adventure_nation_cleared(adv: Dictionary, zone_id: String) -> bool:
	return adventure_dungeons_left(adv, zone_id).is_empty()


## Une zone est accessible si c'est la première, si le joueur s'y trouve déjà ou l'a dépassée, ou si
## la zone précédente est accessible et entièrement terminée.
func adventure_zone_accessible(adv: Dictionary, zone_id: String) -> bool:
	var chain: Array[String] = adventure_chain()
	var idx: int = chain.find(zone_id)
	if idx < 0:
		return ADVENTURE_ZONES.has(zone_id)
	if idx <= chain.find(String(adv.get("zone", ""))):
		return true
	for i: int in range(idx):
		if i >= chain.find(String(adv.get("zone", ""))) and not adventure_nation_cleared(adv, chain[i]):
			return false
	return true


## La route vers une carte voisine est-elle ouverte ? Retour en arrière : toujours. Vers la Nation
## suivante : seulement une fois tous les donjons de la Nation de départ terminés (V142).
func adventure_gate_open(adv: Dictionary, from_zone: String, to_zone: String) -> bool:
	var chain: Array[String] = adventure_chain()
	var fi: int = chain.find(from_zone)
	var ti: int = chain.find(to_zone)
	if fi < 0 or ti < 0 or ti <= fi:
		return true
	for i: int in range(fi, ti):
		if not adventure_nation_cleared(adv, chain[i]):
			return false
	return true

## Explication affichée quand une route est fermée ("" si ouverte).
func adventure_gate_lock_reason(adv: Dictionary, from_zone: String, to_zone: String) -> String:
	if adventure_gate_open(adv, from_zone, to_zone):
		return ""
	var left: Array[String] = adventure_dungeons_left(adv, from_zone)
	var total: int = adventure_dungeon_keys(from_zone).size()
	return "Le portail vers %s est scellé : terminez les %d donjons de %s (reste : %s)." % [
		adventure_zone_name(to_zone), total, adventure_zone_name(from_zone), ", ".join(PackedStringArray(left))]

## Franchit la porte `dir` de la carte courante : le héros arrive sur la carte
## voisine, une case à l'intérieur de la porte opposée. Retourne false si fermée.
func adventure_cross(adv: Dictionary, dir: String) -> bool:
	var from_zone: String = String(adv.get("zone", "foret_sylve"))
	var to_zone: String = adventure_neighbor(from_zone, dir)
	if to_zone == "" or not adventure_gate_open(adv, from_zone, to_zone):
		return false
	var unlocked: Array = adv.get("zones_unlocked", [])
	if not unlocked.has(to_zone):
		unlocked.append(to_zone)
	adv["zones_unlocked"] = unlocked
	var back: String = String(ADVENTURE_OPPOSITE[dir])
	var arrive: Vector2i = adventure_gate_cell(to_zone, back) - ADVENTURE_DIRS[back]
	adv["zone"] = to_zone
	adventure_move(adv, arrive)
	return true

## Niveau d'un combat de campagne : lieu d'Aventure ou ville de Conquête en cours,
## sinon le niveau du mode Tactique.
func campaign_fight_level(data: Dictionary) -> int:
	match String(data.get("campaign_mode", "")):
		"adventure":
			var lv: int = int(data.get("adventure", {}).get("pending_level", 0))
			if lv > 0:
				return lv
		"conquest":
			var cq: Dictionary = data.get("conquest", {})
			if String(cq.get("pending_city", "")) != "" and int(cq.get("pending_level", 0)) > 0:
				return int(cq["pending_level"])
	return enemy_level_for(data)

## Niveau d'un défi Aventure (combat/énigme) : celui du POI si fourni,
## sinon le niveau moyen de l'équipe (comme le mode Tactique).
func adventure_challenge_level(data: Dictionary, poi: Dictionary = {}) -> int:
	if not poi.is_empty() and int(poi.get("level", 0)) > 0:
		return int(poi["level"])
	return enemy_level_for(data)

## Réponse d'énigme acceptée ? Comparaison sans accents, casse, ponctuation ni
## article initial (« le feu », « Feu », « FEU ! » sont équivalents).
func adventure_answer_matches(puzzle: Dictionary, answer: String) -> bool:
	var expected: String = _norm_answer(String(puzzle.get("answer", "")))
	return expected != "" and _norm_answer(answer) == expected

func _norm_answer(t: String) -> String:
	var s2: String = t.strip_edges().to_lower()
	for pair in [["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["à", "a"], ["â", "a"], ["î", "i"], ["ï", "i"],
			["ô", "o"], ["û", "u"], ["ù", "u"], ["ç", "c"], ["’", "'"]]:
		s2 = s2.replace(pair[0], pair[1])
	for ch in [".", ",", "!", "?", ";", ":", "\"", "«", "»"]:
		s2 = s2.replace(ch, "")
	s2 = s2.strip_edges()
	for art in ["le ", "la ", "les ", "l'", "un ", "une ", "des "]:
		if s2.begins_with(art):
			s2 = s2.substr(art.length()).strip_edges()
			break
	return s2

## Niveau de référence d'une zone (plus petit niveau de ses lieux) : rencontres de route.
func adventure_zone_level(zone_id: String) -> int:
	var lvl: int = 0
	for k: String in pois_of(zone_id).keys():
		var l: int = int(pois_of(zone_id)[k].get("level", 10))
		if lvl == 0 or l < lvl:
			lvl = l
	return maxi(1, lvl if lvl > 0 else 10)

## Production totale de l'empire (bâtiments des villes possédées non
## pillées), versée à chaque bataille gagnée.
func conquest_empire_yield(conquest: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for city_id: String in conquest.get("owned", []):
		if _is_city_ravaged(conquest, city_id):
			continue
		var by: Dictionary = conquest_city_building_yield(conquest, city_id)
		for r: String in by.keys():
			out[r] = int(out.get(r, 0)) + int(by[r])
	# Merveilles des Nations (V61).
	var biomes: Dictionary = {}
	for wid: String in conquest.get("wonders", []):
		biomes[wid] = conquest_city_biome(wid)
	var wy: Dictionary = ConquestSystem.wonder_yield(conquest, biomes)
	for r: String in wy.keys():
		out[r] = int(out.get(r, 0)) + int(wy[r])
	# Les héros gouverneurs produisent aussi (ressources de leur classe).
	var gy: Dictionary = ConquestSystem.governor_yield(conquest)
	for r: String in gy.keys():
		out[r] = int(out.get(r, 0)) + int(gy[r])
	# Contrôler toutes les villes d'un biome rapporte un bonus permanent à
	# chaque victoire, même si aucune ville ne possède encore de bâtiment.
	for r: String in conquest_biome_control_bonus(conquest).keys():
		out[r] = int(out.get(r, 0)) + int(conquest_biome_control_bonus(conquest)[r])
	# Spécialités économiques des villes (V16) et routes entretenues du Chancelier.
	for r: String in ConquestSystem.trait_yield(conquest).keys():
		out[r] = int(out.get(r, 0)) + int(ConquestSystem.trait_yield(conquest)[r])
	for r: String in ConquestSystem.roadworks_yield(conquest).keys():
		out[r] = int(out.get(r, 0)) + int(ConquestSystem.roadworks_yield(conquest)[r])
	return out

## Spécialité économique d'une ville : label et production par victoire,
## mise à l'échelle du niveau de la ville.
func conquest_city_trait(city_id: String, conquest: Dictionary) -> Dictionary:
	return {"label": ConquestSystem.city_trait_text(city_id),
		"yield": ConquestSystem.city_trait_yield(conquest, city_id)}

## Bonus de domination : il faut posséder toutes les villes conquérables
## d'un biome. Le Donjon et la capitale ne comptent pas dans les biomes.
func conquest_biome_control_bonus(conquest: Dictionary) -> Dictionary:
	var owned: Array = conquest.get("owned", [])
	var biome_cities: Dictionary = {}
	var biome_owned: Dictionary = {}
	for city_id: String in CONQUEST_CITIES.keys():
		if city_id == "capitale" or city_id == "donjon_roi":
			continue
		var biome: String = String(CONQUEST_CITIES[city_id].get("biome", "Forêt"))
		biome_cities[biome] = int(biome_cities.get(biome, 0)) + 1
		if owned.has(city_id):
			biome_owned[biome] = int(biome_owned.get(biome, 0)) + 1
	var bonus: Dictionary = {}
	for biome: String in biome_cities.keys():
		if int(biome_owned.get(biome, 0)) < int(biome_cities[biome]):
			continue
		match biome:
			"Forêt":
				bonus["Bois"] = 5
			"Montagne":
				bonus["Fer"] = 5
			"Désert":
				bonus["Venin"] = 5
			_:
				if Nations.is_new(biome):
					bonus[Nations.resource_of(biome)] = 5
	return bonus

## Nombre de batailles necessaires pour prendre cette ville :
## 4 (3 mobs + boss) pour une ville adverse, 1 pour une neutre.
func conquest_city_battles(city_id: String, conquest: Dictionary = {}) -> int:
	if (conquest.get("lost", []) as Array).has(city_id):
		return 1
	return CONQUEST_SIEGE_BATTLES if String(conquest_city_kind(city_id)) == "enemy" else 1

## Type (capital/neutral/enemy) d'une ville du catalogue Conquête.
func conquest_city_kind(city_id: String) -> String:
	return String(CONQUEST_CITIES.get(city_id, {}).get("kind", "neutral"))

## Biome d'une ville (décor et bestiaire de ses batailles).
## V151 : villes d'une Nation ("*" = toutes les villes hors capitale et Donjon du Roi), triées.
var _nation_cities_cache: Dictionary = {}
func conquest_nation_cities(nation: String) -> Array:
	if _nation_cities_cache.has(nation):
		return _nation_cities_cache[nation]
	var out: Array = []
	for cid: String in CONQUEST_CITIES.keys():
		if cid == "donjon_roi":
			continue
		if nation == "*":
			if cid != "capitale":
				out.append(cid)
		elif String(CONQUEST_CITIES[cid].get("biome", "")) == nation:
			out.append(cid)
	out.sort()
	_nation_cities_cache[nation] = out
	return out

func conquest_city_biome(city_id: String) -> String:
	return String(CONQUEST_CITIES.get(city_id, {}).get("biome", "Forêt"))

## Nom d'une ville du catalogue (retourne l'id si inconnu).
func conquest_city_name(city_id: String) -> String:
	return String(CONQUEST_CITIES.get(city_id, {}).get("name", city_id))

## Récompense thématique prévue pour une ville.
func conquest_city_reward(city_id: String) -> Dictionary:
	return CONQUEST_CITY_REWARDS.get(city_id, {}).duplicate(true)

## Une ville est-elle attaquable : reliée par route au territoire ET pas
## déjà conquise. La capitale ne s'attaque jamais ; le Donjon exige de
## contrôler toutes les autres villes (fin de campagne).
## Pont Aventure : si l'Aventure a révélé des villes (belvédères), seules
## les villes révélées sont attaquables ; sans révélation (parties où
## l'Aventure n'a pas été jouée), toutes les villes reliées restent
## attaquables — rétrocompatible avec les sauvegardes existantes.
func conquest_city_attackable(conquest: Dictionary, city_id: String, adventure: Variant = null) -> bool:
	var kind: String = conquest_city_kind(city_id)
	if kind == "capital" or kind == "":
		return false
	if conquest.get("owned", []).has(city_id):
		return false
	if city_id == "donjon_roi" and not conquest_empire_complete(conquest, adventure):
		return false
	# V159 : la Nation d'une ville doit être ouverte en Aventure (une ville déjà perdue peut toujours être reprise)
	if adventure is Dictionary and not (conquest.get("lost", []) as Array).has(city_id) \
			and not conquest_city_open(adventure, city_id):
		return false
	# Une voie ouverte depuis l'empire suffit : le brouillard (villes révélées par
	# l'Aventure) ne cache que ce qui est au-delà de la frontière, jamais le
	# prochain objectif — sinon la campagne se bloquait dès la première révélation.
	return conquest_city_adjacent_to_empire(conquest, city_id)

## La ville est-elle reliée par une route à une ville de l'empire ?
func conquest_city_adjacent_to_empire(conquest: Dictionary, city_id: String) -> bool:
	var owned: Array = conquest.get("owned", [])
	for pair: Array in CONQUEST_ROUTES:
		var a: String = String(pair[0])
		var b: String = String(pair[1])
		if (a == city_id and owned.has(b)) or (b == city_id and owned.has(a)):
			return true
	return false

## Toutes les villes (hors capitale et Donjon) sont-elles conquises ?
func conquest_empire_complete(conquest: Dictionary, adventure: Variant = null) -> bool:
	var owned: Array = conquest.get("owned", [])
	for city_id: String in CONQUEST_CITIES.keys():
		if city_id == "capitale" or city_id == "donjon_roi":
			continue
		# V159 : seules les villes des Nations ouvertes en Aventure comptent
		if adventure is Dictionary and not conquest_city_open(adventure, city_id) and not owned.has(city_id):
			continue
		if not owned.has(city_id):
			return false
	return true

## V159 : lien Aventure → Conquête. Une Nation est ouverte en Conquête quand sa zone est débloquée en Aventure
## (la Sylve, nation de départ, l'est toujours ; le Donjon du Roi exige la zone « Portes du Donjon »).
func adventure_zone_of_biome(biome: String) -> String:
	for z: String in ADVENTURE_ZONES.keys():
		if String(ADVENTURE_ZONES[z].get("biome", "")) == biome:
			return z
	return ""

func conquest_nation_open(adventure: Dictionary, biome: String) -> bool:
	if biome == "Forêt":
		return true
	var zone: String = adventure_zone_of_biome(biome)
	if zone == "":
		return true
	return (adventure.get("zones_unlocked", ["foret_sylve"]) as Array).has(zone)

func conquest_city_open(adventure: Dictionary, city_id: String) -> bool:
	return conquest_nation_open(adventure, conquest_city_biome(city_id))

## Zone d'Aventure à débloquer pour ouvrir cette ville (nom lisible), "" si elle est ouverte ou sans zone.
func conquest_city_unlock_hint(adventure: Dictionary, city_id: String) -> String:
	if conquest_city_open(adventure, city_id):
		return ""
	return String(ADVENTURE_ZONES.get(adventure_zone_of_biome(conquest_city_biome(city_id)), {}).get("name", ""))

## Victoire de campagne : le Donjon du Roi Squelette est tombé.
func conquest_campaign_won(conquest: Dictionary) -> bool:
	return conquest.get("owned", []).has("donjon_roi")

## Progression du siège d’une ville adverse (batailles gagnées dessus).
func conquest_siege_progress(conquest: Dictionary, city_id: String) -> int:
	return int(conquest.get("sieges", {}).get(city_id, 0))

## Numéro de la bataille de siège à jouer (1..CONQUEST_SIEGE_BATTLES), ou 0 hors siège.
## Les 3 premières batailles opposent des mobs de champs ; la 4e est le boss.
func conquest_siege_wave(conquest: Dictionary, city_id: String) -> int:
	if not conquest.get("sieges", {}).has(city_id) and String(conquest.get("pending_city", "")) != city_id:
		return 0
	return clampi(conquest_siege_progress(conquest, city_id) + 1, 1, conquest_city_battles(city_id, conquest))

## La bataille de siège courante est-elle celle du boss ? (dernière vague)
func conquest_siege_is_boss(conquest: Dictionary, city_id: String) -> bool:
	return conquest_siege_wave(conquest, city_id) == CONQUEST_SIEGE_BATTLES

## La ville est-elle pillée (production gelée) ?
func _is_city_ravaged(conquest: Dictionary, city_id: String) -> bool:
	return int(_ravage_dict(conquest).get(city_id, 0)) > 0 \
		or ConquestSystem.is_ruined(conquest, city_id)

func _ravage_dict(conquest: Dictionary) -> Dictionary:
	var r: Dictionary = conquest.get("ravage", {})
	for k: String in r.keys():
		r[k] = int(r[k])
	return r

## Production des bâtiments d'une ville (niveau du bâtiment × facteur de la ville).
func conquest_city_building_yield(conquest: Dictionary, city_id: String) -> Dictionary:
	var out: Dictionary = {}
	if _is_city_ravaged(conquest, city_id):
		return out
	var mult: float = ConquestSystem.level_multiplier(conquest, city_id)
	for b: String in _city_buildings(conquest, city_id):
		var y: Dictionary = ConquestSystem.building_yield_at(CONQUEST_BUILDINGS.get(b, {}), ConquestSystem.building_level(conquest, city_id, b))
		for r: String in y.keys():
			out[r] = int(out.get(r, 0)) + int(roundf(float(y[r]) * mult))
	return out

## Améliore un bâtiment (V61). "" si OK.
func conquest_upgrade_building(data: Dictionary, city_id: String, building: String) -> String:
	var info: Dictionary = CONQUEST_BUILDINGS.get(building, {})
	if info.is_empty():
		return "Bâtiment inconnu."
	var err: String = ConquestSystem.upgrade_building(data, city_id, building, info, "%s — %s" % [conquest_city_name(city_id), String(info["label"])])
	if err == "":
		progression_changed.emit()
	return err

## Bâtit la Merveille de la Nation de la ville (V61). "" si OK.
func conquest_build_wonder(data: Dictionary, city_id: String) -> String:
	var err: String = ConquestSystem.build_wonder(data, city_id, conquest_city_biome(city_id), conquest_city_name(city_id))
	if err == "":
		progression_changed.emit()
	return err

## Bâtiments construits dans une ville.
func _city_buildings(conquest: Dictionary, city_id: String) -> Array:
	var builds: Dictionary = conquest.get("buildings", {})
	var lst: Array = builds.get(city_id, [])
	var out: Array = []
	for b in lst:
		out.append(String(b))
	return out

## Un combat de moins de pillage sur toutes les villes ravagées.
func _tick_ravage(conquest: Dictionary) -> void:
	var r: Dictionary = _ravage_dict(conquest)
	var cleaned: Dictionary = {}
	for k: String in r.keys():
		var v: int = int(r[k]) - 1
		if v > 0:
			cleaned[k] = v
	conquest["ravage"] = cleaned

## Contre-attaque ennemie : retourne l\'id de la ville ciblée, ou "".
## Ne cible jamais la capitale ni la ville qui vient d\'être conquise.
func _roll_counterattack(conquest: Dictionary, just_conquered: String) -> String:
	if _rng.randf() > CONQUEST_COUNTERATTACK_CHANCE:
		return ""
	var candidates: Array = []
	for city_id: String in conquest.get("owned", []):
		if city_id == "capitale" or city_id == just_conquered:
			continue
		if _is_city_ravaged(conquest, city_id):
			continue
		candidates.append(city_id)
	if candidates.is_empty():
		return ""
	return String(candidates[_rng.randi_range(0, candidates.size() - 1)])

## ── Villes évolutives, garnisons, gouverneurs, événements (ConquestSystem) ──
func conquest_city_level(conquest: Dictionary, city_id: String) -> int:
	return ConquestSystem.city_level(conquest, city_id)

func conquest_upgrade_city(data: Dictionary, city_id: String) -> String:
	var err: String = ConquestSystem.upgrade_city(data, city_id, conquest_city_name(city_id))
	if err == "":
		progression_changed.emit()
	return err

func conquest_recruit(data: Dictionary, city_id: String, n: int) -> String:
	var err: String = ConquestSystem.recruit(data, city_id, n)
	if err == "":
		progression_changed.emit()
	return err

func conquest_assign_hero(data: Dictionary, city_id: String, classe: String) -> String:
	var err: String = ConquestSystem.assign_hero(data, city_id, classe)
	if err == "":
		conquest_add_event(data["conquest"], "%s devient gouverneur de %s" % [classe, conquest_city_name(city_id)])
		progression_changed.emit()
	return err

func conquest_recall_hero(data: Dictionary, city_id: String) -> String:
	var err: String = ConquestSystem.recall_hero(data, city_id)
	if err == "":
		progression_changed.emit()
	return err

func conquest_defense(data: Dictionary, city_id: String) -> int:
	return ConquestSystem.defense(data, city_id)

## Héros (classes) en poste dans une ville : indisponibles pour les assauts.
func conquest_stationed_heroes(data: Dictionary) -> Array:
	if String(data.get("campaign_mode", "")) != "conquest":
		return []
	return ConquestSystem.stationed_heroes(data.get("conquest", {}))

## Héros en mission de lieutenance : indisponibles pour les assauts et le
## gouvernement, comme les gouverneurs.
func conquest_busy_heroes(data: Dictionary) -> Array:
	if String(data.get("campaign_mode", "")) != "conquest":
		return []
	return ConquestSystem.busy_heroes(data.get("conquest", {}))

## Missions en cours : classe -> {"type", "eta"}.
func conquest_missions(data: Dictionary) -> Dictionary:
	return ConquestSystem.missions(data.get("conquest", {}))

func conquest_mission_types() -> Array:
	return ConquestSystem.mission_types()

func conquest_mission_label(type_id: String) -> String:
	return ConquestSystem.mission_label(type_id)

func conquest_mission_text(type_id: String) -> String:
	return ConquestSystem.mission_text(type_id)

func conquest_send_mission(data: Dictionary, classe: String, type_id: String) -> String:
	var err: String = ConquestSystem.send_mission(data.get("conquest", {}), classe, type_id, data)
	if err == "":
		data["conquest"] = data.get("conquest", {})
	return err

func conquest_abort_mission(data: Dictionary, classe: String) -> String:
	var err: String = ConquestSystem.abort_mission(data.get("conquest", {}), classe)
	if err == "":
		data["conquest"] = data.get("conquest", {})
	return err

func conquest_pending_event(conquest: Dictionary) -> Dictionary:
	return ConquestSystem.pending_event(conquest)

## Plans d'assault (V59) : application au lancement du siège d'une ville
## adverse. Le blocus / l'infiltration font avancer le siège d'une vague sans
## combat ; l'Assassin utilisé revient après 1 bataille.
func conquest_apply_plan(data: Dictionary, city_id: String, plan: String) -> String:
	var conquest: Dictionary = data.get("conquest", {})
	var out: Dictionary = ConquestSystem.apply_plan(data, conquest, city_id, plan, _rng)
	if String(out.get("error", "")) != "":
		return String(out["error"])
	if bool(out.get("skipped", false)):
		var sieges: Dictionary = conquest.get("sieges", {})
		var progress: int = int(sieges.get(city_id, 0)) + 1
		if progress >= conquest_city_battles(city_id, conquest):
			_progress_to_annex(data, conquest, city_id)
		else:
			sieges[city_id] = progress
			conquest["sieges"] = sieges
			conquest_add_event(conquest, "Plan réussi : %s — %d/%d victoires" % [conquest_city_name(city_id), progress, conquest_city_battles(city_id, conquest)])
	data["conquest"] = conquest
	return ""

## Annexions déclenchées par un plan (blocus/infiltration menant à la victoire
## finale du siège) : mêmes effets que la victoire au combat, sans bataille.
func _progress_to_annex(data: Dictionary, conquest: Dictionary, city_id: String) -> void:
	var owned: Array = conquest.get("owned", ["capitale"])
	if not owned.has(city_id):
		owned.append(city_id)
		conquest["owned"] = owned
		conquest_add_event(conquest, "Ville annexée : %s" % conquest_city_name(city_id))
		conquest["just_annexed"] = city_id
		var rewarded: Array = conquest.get("rewarded", [])
		if not rewarded.has(city_id):
			var reward: Dictionary = CONQUEST_CITY_REWARDS.get(city_id, {})
			rewarded.append(city_id)
			conquest["rewarded"] = rewarded
			if not reward.is_empty():
				add_resources(data, reward.get("resources", {}))
				data["gold"] = int(data.get("gold", 0)) + int(reward.get("gold", 0))
				conquest["last_city_reward"] = {"city": city_id,
					"name": String(reward.get("name", "Butin de conquête")),
					"resources": reward.get("resources", {}).duplicate(true),
					"gold": int(reward.get("gold", 0))}
	var sieges: Dictionary = conquest.get("sieges", {})
	sieges.erase(city_id)
	conquest["sieges"] = sieges
	conquest["pending_city"] = ""
	conquest.erase("pending_level")
	var fallen_general: String = String(ConquestSystem.GENERALS.get(city_id, {}).get("name", ""))
	if fallen_general != "":
		conquest_add_event(conquest, "☠ %s est vaincu ! Sa région ne lance plus d'offensives." % fallen_general)
		if ConquestSystem.living_generals_count(conquest) == 0:
			conquest_add_event(conquest, "★ Tous les généraux du Roi Squelette sont tombés : l'assaut du Donjon s'annonce moins redoutable.")

## Garnison adverse d'une ville non possédée (reconquête ennemie, V59).
func conquest_enemy_garrison(conquest: Dictionary, city_id: String) -> int:
	return ConquestSystem.enemy_garrison(conquest, city_id)

func conquest_enemy_garrison_bonus(conquest: Dictionary, city_id: String) -> int:
	return ConquestSystem.enemy_garrison_bonus(conquest, city_id)

func conquest_plan_cost(plan: String) -> int:
	return ConquestSystem.plan_cost(plan)

func conquest_infiltration_ready(conquest: Dictionary) -> bool:
	return ConquestSystem.infiltration_ready(conquest)

## Diplomatie (V59) : annexion négociée d'une ville neutre reliée au territoire.
func conquest_negotiate_city(data: Dictionary, city_id: String) -> String:
	var conquest: Dictionary = data.get("conquest", {})
	var names: Dictionary = {}
	for cid: String in CONQUEST_CITIES.keys():
		names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
	# Garde-fou : seules les villes NEUTRES négocient (jamais une forteresse ennemie, un général ou le Donjon)
	if String(CONQUEST_CITIES.get(city_id, {}).get("kind", "")) != "neutral":
		return "Cette ville ne négocie pas : seules les villes neutres acceptent un traité."
	var hint: String = conquest_city_unlock_hint(data.get("adventure", {}), city_id)
	if hint != "" and not (conquest.get("lost", []) as Array).has(city_id):
		return "Nation fermée : débloquez « %s » en mode Aventure." % hint
	var err: String = ConquestSystem.negotiate_city(data, conquest, city_id, CONQUEST_ROUTES, names, int(CONQUEST_CITIES[city_id].get("level", 0)))
	if err == "":
		data["conquest"] = conquest
		# Un général ne peut pas être vaincu par la voie pacifique : une ville
		# neutre n'en abrite jamais (les forteresses sont "enemy").
	return err

func conquest_diplomacy_cost(conquest: Dictionary, city_id: String) -> Dictionary:
	return ConquestSystem.diplomacy_cost(conquest, city_id, int(CONQUEST_CITIES.get(city_id, {}).get("level", 0)))

## Ruine & reconstruction (V59).
func conquest_is_ruined(conquest: Dictionary, city_id: String) -> bool:
	return ConquestSystem.is_ruined(conquest, city_id)

func conquest_repair_city(data: Dictionary, city_id: String) -> String:
	var conquest: Dictionary = data.get("conquest", {})
	var err: String = ConquestSystem.repair_city(data, conquest, city_id)
	if err == "":
		data["conquest"] = conquest
	return err

## Légende (V59) : score de fin de campagne et fin obtenue.
func conquest_legend_score(data: Dictionary) -> Dictionary:
	var conquest: Dictionary = data.get("conquest", {})
	return ConquestSystem.legend_score(conquest, Stones.owned(data).size())

func conquest_legend_total(score: Dictionary) -> int:
	return ConquestSystem.legend_total(score)

func conquest_legend_ending(score: Dictionary, conquest: Dictionary) -> Dictionary:
	return ConquestSystem.legend_ending(score, conquest)

func conquest_epilogue(score: Dictionary, ending: Dictionary) -> String:
	return ConquestSystem.epilogue(score, ending)

func conquest_resolve_event(data: Dictionary, option_id: String) -> String:
	var names: Dictionary = {}
	for cid: String in CONQUEST_CITIES.keys():
		names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
	var out: String = ConquestSystem.resolve_event(data, option_id, _rng, names)
	if out != "":
		progression_changed.emit()
	return out

## Paie la préparation d'assaut. Centralisé ici pour que l'interface et les
## tests utilisent exactement les mêmes coûts et contrôles de ressources.
## Retourne "" si le paiement est accepté, sinon un message explicatif.
func conquest_pay_assault_tactic(data: Dictionary, tactic: String) -> String:
	var costs: Dictionary = {}
	var gold_cost: int = 0
	match tactic:
		"none":
			return ""
		"scouts":
			gold_cost = 25
		"sabotage":
			costs = {"Bois": 12, "Fer": 8}
		"supply":
			gold_cost = 15
			costs = {"Cuir": 6}
		_:
			return "Préparation d'assaut inconnue."
	var resources: Dictionary = data.get("resources", {})
	for resource: String in costs.keys():
		var required: int = int(costs[resource])
		if int(resources.get(resource, 0)) < required:
			return "Ressource insuffisante : %s (%d/%d)." % [resource, int(resources.get(resource, 0)), required]
	if int(data.get("gold", 0)) < gold_cost:
		return "Or insuffisant : %d pièces requises." % gold_cost
	for resource: String in costs.keys():
		resources[resource] = int(resources.get(resource, 0)) - int(costs[resource])
	data["resources"] = resources
	data["gold"] = int(data.get("gold", 0)) - gold_cost
	return ""

## ── Défis optionnels de Conquête ─────────────────────────────────────
## Chaque bataille d'assaut propose un défi facultatif (déterministe : même ville et
## même vague = même défi). Réussi, il rapporte de l'or et une ressource du biome.
##   swift    : gagner en CONQUEST_SWIFT_TURNS tours ou moins ;
##   flawless : aucun allié K.O. ;
##   class    : gagner avec une classe donnée dans l'équipe.
const CONQUEST_SWIFT_TURNS := 6
const CONQUEST_BIOME_RESOURCE := {"Forêt": "Bois", "Montagne": "Fer", "Désert": "Venin", "Donjon": "Magie"}

func conquest_challenge_for(data: Dictionary, city_id: String) -> Dictionary:
	if city_id == "" or not CONQUEST_CITIES.has(city_id):
		return {}
	var conquest: Dictionary = data.get("conquest", {})
	var wave: int = int(conquest.get("sieges", {}).get(city_id, 0))
	var h: int = absi(city_id.hash() + wave * 7919)
	var kinds: Array = ["swift", "flawless", "class"]
	var kind: String = String(kinds[h % kinds.size()])
	var level: int = int(CONQUEST_CITIES[city_id].get("level", 10))
	var res_name: String = String(CONQUEST_BIOME_RESOURCE.get(conquest_city_biome(city_id), Nations.resource_of(conquest_city_biome(city_id))))
	var out: Dictionary = {"kind": kind, "gold": 40 + 4 * level, "resources": {res_name: 4 + level / 6}}
	match kind:
		"swift":
			out["label"] = "Victoire éclair : gagner en %d tours ou moins" % CONQUEST_SWIFT_TURNS
		"flawless":
			out["label"] = "Sans pertes : aucun allié K.O."
		"class":
			var classes: Array = CLASS_ORDER.duplicate()
			var cls: String = String(classes[(h / 3) % classes.size()])
			out["class"] = cls
			out["label"] = "Avec un %s dans l'équipe" % cls
	return out

## Le défi est-il rempli ? info : { turns, deaths } transmis par GameManager.
func conquest_challenge_met(data: Dictionary, challenge: Dictionary, info: Dictionary) -> bool:
	match String(challenge.get("kind", "")):
		"swift":
			return int(info.get("turns", 99)) > 0 and int(info.get("turns", 99)) <= CONQUEST_SWIFT_TURNS
		"flawless":
			return info.has("deaths") and int(info["deaths"]) == 0
		"class":
			for m: Dictionary in data.get("team", []):
				if String(m.get("classe", "")) == String(challenge.get("class", "")):
					return true
	return false

func _conquest_eval_challenge(data: Dictionary, info: Dictionary) -> void:
	if String(data.get("campaign_mode", "")) != "conquest":
		return
	var conquest: Dictionary = data.get("conquest", {})
	var city: String = String(conquest.get("pending_city", ""))
	var ch: Dictionary = conquest_challenge_for(data, city)
	if ch.is_empty():
		conquest.erase("last_challenge")
		return
	var ok: bool = conquest_challenge_met(data, ch, info)
	ch["success"] = ok
	if ok:
		data["gold"] = int(data.get("gold", 0)) + int(ch["gold"])
		add_resources(data, ch["resources"])
		conquest_add_event(conquest, "Défi réussi : %s (+%d or)" % [String(ch["label"]), int(ch["gold"])])
	conquest["last_challenge"] = ch
	data["conquest"] = conquest

## Construire un bâtiment dans une ville conquise. Retourne "" si OK.
func conquest_build(data: Dictionary, city_id: String, building: String) -> String:
	var info: Dictionary = CONQUEST_BUILDINGS.get(building, {})
	if info.is_empty():
		return "Bâtiment inconnu."
	var conquest: Dictionary = data.get("conquest", {})
	if not conquest.get("owned", []).has(city_id):
		return "Ville non conquise."
	if _is_city_ravaged(conquest, city_id):
		return "Ville pillée : impossible de construire."
	var builds: Dictionary = conquest.get("buildings", {})
	var lst: Array = builds.get(city_id, [])
	if lst.has(building):
		return "Bâtiment déjà construit."
	if lst.size() >= ConquestSystem.building_slots(conquest, city_id):
		return "Plus d'emplacement libre : la ville doit devenir %s." % ConquestSystem.level_name(ConquestSystem.city_level_for_slots(lst.size() + 1))
	var res: Dictionary = data.get("resources", {})
	for k: String in info.get("cost", {}).keys():
		if int(res.get(k, 0)) < int(info["cost"][k]):
			return "Ressource insuffisante : %s (%d/%d)." % [k, int(res.get(k, 0)), int(info["cost"][k])]
	if int(data.get("gold", 0)) < int(info.get("gold", 0)):
		return "Or insuffisant : %d pièces requises." % int(info.get("gold", 0))
	for k: String in info.get("cost", {}).keys():
		res[k] = int(res.get(k, 0)) - int(info["cost"][k])
	data["resources"] = res
	data["gold"] = int(data.get("gold", 0)) - int(info.get("gold", 0))
	lst.append(building)
	builds[city_id] = lst
	conquest["buildings"] = builds
	conquest_add_event(conquest, "Bâtiment construit : %s — %s" % [conquest_city_name(city_id), String(info["label"])])
	data["conquest"] = conquest
	progression_changed.emit()
	return ""

## Brisage d\'un objet de l\'inventaire : le détruit et rend des ressources
## selon sa rareté et son niveau (matières pour la Forge).
const SALVAGE_RARITY := {
	"commun":     {"n": 1, "res": ["Fer", "Bois"]},
	"rare":       {"n": 2, "res": ["Fer", "Cuir", "Bois"]},
	"epique":     {"n": 3, "res": ["Magie", "Fer", "Cuir"]},
	"legendaire": {"n": 5, "res": ["Magie", "Venin", "Fer"]},
}

## Aperçu de ce que rend un objet au Briseur (sans le détruire).
func salvage_preview(it: Dictionary) -> Dictionary:
	var info: Dictionary = SALVAGE_RARITY.get(String(it.get("rarity", "commun")), SALVAGE_RARITY["commun"])
	var lvl: int = maxi(1, int(it.get("level", 1)))
	var n_per: int = maxi(1, int(round((1.0 + float(lvl) * 0.1) * float(info["n"] * 0.6))))
	var bonus: String = ""
	var rk: int = int(it.get("rank", 1))
	if rk >= 2:
		bonus = res_key(main_res_of(it), rk - 1)
	return {"total": int(info["n"]) * n_per, "pool": info["res"], "bonus": bonus}


# ── Passe 02 (08) : consommables (emplacement spécifique, PAS du stuff) ──────────────────────────
## Catalogue : effet lancé et débité À CHAQUE COMBAT (automatique, début de combat), quantités
## et valeurs = décision chiffrée de la passe 02, extensibles. Sauvegarde rétro-compatible :
## sans clé « consumables » / « hero_consumables », aucun effet (comportement actuel).
const CONSUMABLES := {
	"elixir_force": {"label": "Élixir de force", "effect": "force", "value": 5, "icon": "⚔",
		"desc": "+5 force pendant un combat"},
	"philtre_intelligence": {"label": "Philtre d'intelligence", "effect": "intelligence", "value": 5, "icon": "✦",
		"desc": "+5 intelligence pendant un combat"},
	"tonique_vita": {"label": "Tonique de vie", "effect": "vita", "value": 25, "icon": "❤",
		"desc": "+25 PV max pendant un combat"},
	"gris_gris": {"label": "Gris-gris du butin", "effect": "drop", "value": 20, "icon": "❋",
		"desc": "+20 % de chances de butin pendant un combat"},
	"corne_rituelle": {"label": "Corne rituelle", "effect": "extra_enemy", "value": 1, "icon": "📯",
		"desc": "Un ennemi de plus, plus dur — pari volontaire, butin accru"},
}


func consumables(data: Dictionary) -> Dictionary:
	return data.get("consumables", {}) as Dictionary


func consumable_qty(data: Dictionary, id: String) -> int:
	return int(consumables(data).get(id, 0))


## Gain (n > 0) ou retrait (n < 0, borné à 0) de consommables (butin, PNJ…).
func add_consumable(data: Dictionary, id: String, n: int = 1) -> void:
	if not CONSUMABLES.has(id) or n == 0:
		return
	var cs: Dictionary = consumables(data)
	cs[id] = maxi(0, int(cs.get(id, 0)) + n)
	data["consumables"] = cs
	progression_changed.emit()


## Consommable ÉQUIPÉ par un héros (un seul à la fois) ; invalide si la pile est vide.
func equip_consumable(data: Dictionary, classe: String, id: String) -> void:
	var hc: Dictionary = data.get("hero_consumables", {}) as Dictionary
	if id == "" or int(consumables(data).get(id, 0)) <= 0:
		hc.erase(classe)
	else:
		hc[classe] = id
	data["hero_consumables"] = hc
	progression_changed.emit()


func hero_consumable(data: Dictionary, classe: String) -> String:
	var id: String = String((data.get("hero_consumables", {}) as Dictionary).get(classe, ""))
	return id if consumable_qty(data, id) > 0 else ""


## Consommables valides de l'équipe, prêts à être lancés : [{classe, id, effect, value}].
func equipped_consumables(data: Dictionary) -> Array:
	var out: Array = []
	for m: Dictionary in data.get("team", []):
		var classe: String = String(m.get("classe", ""))
		var id: String = hero_consumable(data, classe)
		if id == "":
			continue
		var def: Dictionary = CONSUMABLES.get(id, {})
		if def.is_empty():
			continue
		out.append({"classe": classe, "id": id, "effect": String(def["effect"]), "value": int(def["value"])})
	return out


## Débit UNE FOIS par combat : −1 sur la pile de chaque héros équipé (après application).
func consume_equipped(data: Dictionary, applied: Array) -> void:
	var cs: Dictionary = consumables(data)
	for a: Dictionary in applied:
		var id: String = String(a["id"])
		cs[id] = maxi(0, int(cs.get(id, 0)) - 1)
	data["consumables"] = cs


# ── Passe 02 (08) : PNJ acheteur — vendre le stuff LIBRE contre de l'or ──────────────────────────
## Prix de vente (or) : lié au niveau et à la rareté, calé SOUS la valeur du broyage —
## la vente est une commodité (or immédiat), le Briseur reste le meilleur rendement.
const SELL_RARITY := {"commun": 1, "rare": 2, "epique": 4, "legendaire": 7}


func sell_price(it: Dictionary) -> int:
	return maxi(1, (2 + int(it.get("level", 1))) * int(SELL_RARITY.get(String(it.get("rarity", "commun")), 1)))


## Vente d'un objet de l'inventaire (stuff LIBRE uniquement — un objet porté n'est jamais vendu).
func sell_item(data: Dictionary, inv_index: int) -> Dictionary:
	var inv: Array = data.get("inventory", [])
	if inv_index < 0 or inv_index >= inv.size():
		return {"ok": false, "gold": 0, "reason": "Objet introuvable."}
	var it: Dictionary = inv[inv_index]
	var gold: int = sell_price(it)
	inv.remove_at(inv_index)
	data["inventory"] = inv
	data["gold"] = int(data.get("gold", 0)) + gold
	progression_changed.emit()
	return {"ok": true, "gold": gold, "reason": ""}


# ── Passe 04 (01) : stocks des bâtisses et achat atomique ─────────────────────────────
## Prix unitaires des consommables. Les équipements sont tarifés à 4 × leur prix de vente.
const SHOP_PRICES := {
	"elixir_force": 60,
	"philtre_intelligence": 60,
	"tonique_vita": 50,
	"gris_gris": 80,
	"corne_rituelle": 40,
}

const SHOP_CONSUMABLES := {
	"herboristerie": ["elixir_force", "philtre_intelligence", "corne_rituelle", "gris_gris"],
	"boulangerie": ["tonique_vita"],
}

const SHOP_EQUIPMENT_COUNT := 6
const SHOP_EQUIPMENT_BUILDINGS: Array[String] = ["forge", "boutique"]
const SHOP_FORGE_SLOTS: Array[String] = ["arme", "armure"]


## Emplacement d'équipement d'une recette ("" si son type n'est pas portable).
func _shop_recipe_slot(recipe: Dictionary) -> String:
	return slot_for_type(String(recipe.get("type", "")))


## La forge vend armes et armures ; la boutique tous les autres équipements et accessoires.
func _shop_recipe_allowed(recipe: Dictionary, building: String) -> bool:
	var slot: String = _shop_recipe_slot(recipe)
	if slot == "":
		return false
	if building == "forge":
		return SHOP_FORGE_SLOTS.has(slot)
	if building == "boutique":
		return not SHOP_FORGE_SLOTS.has(slot)
	return false


## Stock affiché par une bâtisse. Les consommables sont rechargeables ; les six équipements
## sont tirés sans hasard d'exécution depuis zone | bâtisse | niveau joueur. Leur identifiant
## ne contient pas le niveau : un article acheté ne réapparaît donc pas après une montée de niveau.
## Cette fonction ne modifie pas la sauvegarde.
func shop_stock(data: Dictionary, zone: String, building: String) -> Array:
	var out: Array = []
	for id: String in (SHOP_CONSUMABLES.get(building, []) as Array):
		var def: Dictionary = CONSUMABLES.get(id, {}) as Dictionary
		if def.is_empty():
			continue
		out.append({
			"id": "consumable:" + id,
			"kind": "consumable",
			"consumable_id": id,
			"label": String(def.get("label", id)),
			"icon": String(def.get("icon", "")),
			"price": int(SHOP_PRICES.get(id, 0)),
		})
	if not SHOP_EQUIPMENT_BUILDINGS.has(building):
		return out
	var level: int = maxi(1, HeroUnlock.player_level(data))
	var bought: Dictionary = data.get("shop_bought", {}) as Dictionary
	var candidates: Array = []
	for recipe: Dictionary in craft_recipes():
		if int(recipe.get("level", 1)) > level or not _shop_recipe_allowed(recipe, building):
			continue
		if _item_for_recipe(recipe).is_empty():
			continue
		var key: String = "%s|%s|%s|%s" % [zone, building, String(recipe.get("type", "")), String(recipe.get("name", ""))]
		candidates.append({
			"recipe": recipe,
			"key": key,
			"score": absi(hash(key + "|%d" % level)),
		})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) < int(b["score"])
		return String(a["key"]) < String(b["key"])
	)
	# Le tirage initial reste fixe : après un achat, la place reste vide plutôt que d'être
	# silencieusement remplacée par un septième article.
	for n: int in range(mini(SHOP_EQUIPMENT_COUNT, candidates.size())):
		var candidate: Dictionary = candidates[n]
		var key: String = String(candidate["key"])
		var article_id: String = "equipment:" + key
		if bool(bought.get(article_id, false)):
			continue
		var rarity: String = "rare" if absi(hash(key + "|rarity")) % 4 == 0 else "commun"
		var item: Dictionary = forged_item_ranked(candidate["recipe"] as Dictionary, 1, rarity)
		if item.is_empty():
			continue
		out.append({
			"id": article_id,
			"kind": "equipment",
			"item": item,
			"label": ItemRules.display_name(item),
			"price": 4 * sell_price(item),
		})
	return out


## Achète un article du stock courant : valide, débite puis livre sans interruption.
## L'article transmis par l'interface ne sert que d'identifiant ; prix et objet sont relus
## dans le stock canonique, ce qui invalide aussi les anciens boutons après un achat.
## Retourne { ok, reason, price }. Aucun débit ni livraison en cas de refus.
func buy_item(data: Dictionary, zone: String, building: String, article: Dictionary) -> Dictionary:
	var article_id: String = String(article.get("id", ""))
	var chosen: Dictionary = {}
	for current: Dictionary in shop_stock(data, zone, building):
		if String(current.get("id", "")) == article_id:
			chosen = current
			break
	if chosen.is_empty():
		return {"ok": false, "reason": "Cet article n'est plus en stock.", "price": 0}
	var price: int = int(chosen.get("price", 0))
	if price <= 0:
		return {"ok": false, "reason": "Cet article n'a pas de prix valide.", "price": 0}
	var kind: String = String(chosen.get("kind", ""))
	var consumable_id: String = String(chosen.get("consumable_id", ""))
	var item: Dictionary = chosen.get("item", {}) as Dictionary
	if kind == "consumable" and not CONSUMABLES.has(consumable_id):
		return {"ok": false, "reason": "Ce consommable est inconnu.", "price": price}
	if kind == "equipment" and (item.is_empty() or typeof(data.get("inventory", [])) != TYPE_ARRAY):
		return {"ok": false, "reason": "L'inventaire ne peut pas recevoir cet objet.", "price": price}
	if kind not in ["consumable", "equipment"]:
		return {"ok": false, "reason": "Type d'article inconnu.", "price": price}
	var available: int = int(data.get("gold", 0))
	if available < price:
		return {"ok": false, "reason": "Or insuffisant : %d pièces requises (%d disponibles)." % [price, available], "price": price}
	# Toutes les validations sont passées : débit et livraison forment une seule opération synchrone.
	if kind == "consumable":
		data["gold"] = available - price
		add_consumable(data, consumable_id, 1)
	else:
		var inv: Array = data.get("inventory", []) as Array
		data["gold"] = available - price
		inv.append(item.duplicate(true))
		data["inventory"] = inv
		var bought: Dictionary = data.get("shop_bought", {}) as Dictionary
		bought[article_id] = true
		data["shop_bought"] = bought
		progression_changed.emit()
	return {"ok": true, "reason": "", "price": price}


func salvage_item(data: Dictionary, inv_index: int) -> Dictionary:
	## Retourne { "ok": bool, "gains": {res: n}, "reason": "" }
	var inv: Array = data.get("inventory", [])
	if inv_index < 0 or inv_index >= inv.size():
		return {"ok": false, "gains": {}, "reason": "Objet introuvable."}
	var it: Dictionary = inv[inv_index]
	var rarity: String = String(it.get("rarity", "commun"))
	var info: Dictionary = SALVAGE_RARITY.get(rarity, SALVAGE_RARITY["commun"])
	var lvl: int = maxi(1, int(it.get("level", 1)))
	var n_per: int = maxi(1, int(round((1.0 + float(lvl) * 0.1) * float(info["n"] * 0.6))))
	var gains: Dictionary = {}
	var res_pool: Array = info["res"]
	for i: int in range(int(info["n"])):
		var res: String = String(res_pool[_rng.randi_range(0, res_pool.size() - 1)])
		gains[res] = int(gains.get(res, 0)) + n_per
	# Un objet de rang supérieur rend une ressource de rang (rang - 1)
	var rk: int = int(it.get("rank", 1))
	if rk >= 2:
		var main: String = String(SLOT_MAIN_RES.get(slot_for_type(String(it.get("type", ""))), "Magie"))
		var kk: String = res_key(main, rk - 1)
		gains[kk] = int(gains.get(kk, 0)) + 1
	inv.remove_at(inv_index)
	data["inventory"] = inv
	add_resources(data, gains)
	progression_changed.emit()
	return {"ok": true, "gains": gains, "reason": ""}

## Brise plusieurs objets d'un coup. `items` : dictionnaires d'objets (libres ou portés) ;
## un objet porté est d'abord retiré à son porteur. Retourne { "count", "gains" }.
func salvage_many(data: Dictionary, items: Array) -> Dictionary:
	var gains: Dictionary = {}
	var count: int = 0
	for it: Dictionary in items:
		var inv: Array = data.get("inventory", [])
		var idx: int = inv.find(it)
		if idx < 0:
			# objet porté : on le cherche chez les héros
			var found: bool = false
			for cl: String in class_names():
				var eq: Dictionary = hero_equipment(data, cl)
				for slot: String in eq.keys():
					if eq[slot] == it:
						unequip_hero_item(data, cl, slot)
						found = true
						break
				if found:
					break
			if not found:
				continue
			inv = data.get("inventory", [])
			idx = inv.rfind(it)
			if idx < 0:
				continue
		var r: Dictionary = salvage_item(data, idx)
		if bool(r.get("ok", false)):
			count += 1
			for k: String in (r["gains"] as Dictionary).keys():
				gains[k] = int(gains.get(k, 0)) + int(r["gains"][k])
	return {"count": count, "gains": gains}

## En cas de défaite, on ne valide pas la conquête/le défi : le joueur pourra retenter.
func _apply_campaign_defeat(data: Dictionary) -> void:
	var mode: String = String(data.get("campaign_mode", ""))
	if mode == "conquest":
		# Defaite : le siege en cours est conserve (meme cible, meme
		# progression) : le joueur peut retenter la bataille perdue.
		var conquest: Dictionary = data.get("conquest", {})
		conquest.erase("pending_tactic")
		ConquestSystem.touch_activity(conquest, conquest_now())      # V146 : même perdue, la bataille compte comme une présence
		# V145 : défense en personne perdue — la tentative est consommée, l'offensive suit son cours.
		if ConquestSystem.is_defense_battle(conquest):
			var names: Dictionary = {}
			for cid: String in CONQUEST_CITIES.keys():
				names[cid] = String(CONQUEST_CITIES[cid].get("name", cid))
			conquest["_names"] = names
			ConquestSystem.defense_lost(data, conquest)
			conquest = data.get("conquest", conquest)
			conquest.erase("_names")
		data["conquest"] = conquest
	elif mode == "adventure":
		var adventure: Dictionary = data.get("adventure", {})
		var lost_biome: String = adventure_dungeon_biome(data)
		if lost_biome != "":
			var room_lost: int = Dungeons.current_room(adventure, lost_biome)
			Dungeons.lose(adventure, lost_biome)
			if data.has("last_result"):
				data["last_result"]["dungeon"] = {"lost": true, "biome": lost_biome, "room": room_lost,
					"rooms": Dungeons.ROOMS, "reset": Dungeons.DEFEAT_RESETS}
		adventure["pending_challenge"] = ""
		adventure.erase("pending_name")
		adventure.erase("pending_count")
		data["adventure"] = adventure

## Numéro du prochain combat (1 = premier). Boss tous les BOSS_EVERY combats.
func next_fight_number(data: Dictionary) -> int:
	return selected_fight_number(data)

## Boss : 4e combat de chaque biome hors donjon ; dans le donjon, chaque salle
## est un combat de boss (salle 1-3 : boss du biome, salle 4 : big boss).
func is_boss_fight(data: Dictionary) -> bool:
	var n: int = next_fight_number(data)
	if donjon_room(n) != "":
		return true
	return n % BOSS_EVERY == 0

## Nom du boss de la salle de donjon courante : boss du biome de la salle,
## ou le big boss (Roi Squelette) pour la salle finale.
func donjon_boss(data: Dictionary) -> String:
	var n: int = next_fight_number(data)
	var room: String = donjon_room(n)
	if room == "":
		return ""
	if room == "Donjon":
		return "Roi Squelette"
	return biome_boss(room)

## Butin d'une quête principale (QuestsMain) : consommables et objet garanti de rareté donnée.
## Mutile `r` en lui ajoutant l'objet réellement généré (« item_done »).
func main_quest_loot(save: Dictionary, r: Dictionary) -> void:
	for cid: String in (r.get("consommables", []) as Array):
		add_consumable(save, cid, 1)
	var spec: Dictionary = r.get("item", {}) as Dictionary
	if not spec.is_empty():
		var it: Dictionary = _random_item(maxi(1, int(spec.get("niveau", 1))))
		if not it.is_empty():
			it = ItemRules.apply_rarity(it, String(spec.get("rarete", "rare")), _rng)
			save["inventory"].append(it)
			r["item_done"] = it


func _sylve_trophy(data: Dictionary) -> Dictionary:
	if data.get("campaign_mode") != "adventure":
		return {}
	var adv: Dictionary = data.get("adventure", {})
	var key := String(adv.get("pending_challenge", ""))
	if not key.begins_with("foret_sylve,") or adventure_poi_completed(adv, key):
		return {}
	var roles := SylveEncounter.roles(key, adventure_poi_by_key(key))
	if roles.is_empty() or roles[0] not in ["guard", "wolf"]:
		return {}
	var id: String = roles[0]
	var claims: Dictionary = adv.get("sylve_trophies", {})
	if claims.has(id):
		return {}
	claims[id] = true
	adv.sylve_trophies = claims
	var wolf := id == "wolf"
	return {"type": "Bottes" if wolf else "Cape", "name": "Bottes de la meute" if wolf else "Cape des pins",
		"level": 3 if wolf else 2, "rarity": "rare", "material": "cuir" if wolf else "tissu",
		"effect": ItemRules.PACK if wolf else ItemRules.PINE, "set": "", "vita": 2 if wolf else 4,
		"force": 1 if wolf else 0, "intelligence": 0, "agility": 1 if wolf else 0, "wisdom": 0, "defense": 1}


func _roll_loots(level: int, boss: bool = false, drop_bonus_pct: int = 0) -> Array:
	var count: int = _rng.randi_range(1, 3)
	if boss:
		count = _rng.randi_range(3, 4)
	# Passe 02 (08) : gris-gris — chaque point de % est une chance d'un objet en plus.
	if drop_bonus_pct > 0 and _rng.randf() * 100.0 < float(drop_bonus_pct):
		count += 1
	var out: Array = []
	for i: int in range(count):
		var item := _random_item(level)
		if item.is_empty():
			continue
		# Le boss garantit du rare+ sur son premier objet ; les autres tirages sont normaux
		var rarity: String = ItemRules.roll_rarity(_rng, boss and i == 0)
		out.append(ItemRules.apply_rarity(item, rarity, _rng))
	return out

## Ressources de craft lâchées par un combat : une par ennemi vaincu environ,
## choix pondéré ; le boss en garantit deux de plus.
func _roll_resource_drops(enemy_count: int, boss: bool = false) -> Dictionary:
	var drops: Dictionary = {}
	var keys: Array = RESOURCE_DROPS.keys()
	var weights: Array = []
	var total: int = 0
	for k: String in keys:
		var w: int = int(RESOURCE_DROPS[k])
		weights.append(w)
		total += w
	var n: int = maxi(1, enemy_count / 2) + (2 if boss else 0)
	for i: int in range(n):
		var r: int = _rng.randi_range(1, total)
		var rkey: String = keys[keys.size() - 1]
		var j: int = 0
		while j < keys.size() and r > 0:
			r -= int(weights[j])
			if r > 0:
				j += 1
			else:
				rkey = keys[j]
		var qty: int = _rng.randi_range(1, 2) + (1 if boss else 0)
		drops[rkey] = int(drops.get(rkey, 0)) + qty
	return drops

## Tire un item proche du niveau du combat : les objets obsolètes sont de plus en
## plus rares, et un objet légèrement au-dessus du niveau peut tomber (à convoiter).
func _random_item(level: int) -> Dictionary:
	var candidates: Array = []
	var weights: Array = []
	var total: float = 0.0
	for it: Dictionary in _items_catalog:
		var lv: int = int(it["level"])
		if lv > level + 3:
			continue
		var gap: float = maxf(0.0, float(level - lv))
		var w: float = 1.0 / pow(1.0 + gap / 5.0, 2.0)
		candidates.append(it)
		weights.append(w)
		total += w
	if candidates.is_empty():
		return {}
	var r: float = _rng.randf() * total
	for i: int in range(candidates.size()):
		r -= float(weights[i])
		if r <= 0.0:
			return candidates[i].duplicate()
	return candidates[candidates.size() - 1].duplicate()

# ═══════════════════════════════════════════════════════════════════════════
#  Équipement
# ═══════════════════════════════════════════════════════════════════════════

## Trouve l'emplacement d'équipement compatible avec un type d'item ("" sinon).
func slot_for_type(item_type: String) -> String:
	for slot: String in EQUIP_SLOTS.keys():
		if EQUIP_SLOTS[slot].has(item_type):
			return slot
	return ""

## Remplace l'équipement d'un héros (membre d'équipe ou roster) par une copie.
func set_hero_equipment(data: Dictionary, classe: String, eq: Dictionary) -> void:
	for m: Dictionary in data.get("team", []):
		if String(m.get("classe", "")) == classe:
			m["equipment"] = eq.duplicate(true)
			return
	var roster: Dictionary = data.get("roster", {})
	if not roster.has(classe):
		roster[classe] = {}
		data["roster"] = roster
	var entry: Dictionary = roster[classe]
	entry["equipment"] = eq.duplicate(true)


## Équipement d'un héros (référence vivante) : celui du membre d'équipe s'il en fait
## partie, sinon celui conservé dans le roster (gouverneurs, héros au repos).
func hero_equipment(data: Dictionary, classe: String) -> Dictionary:
	for m: Dictionary in data.get("team", []):
		if String(m.get("classe", "")) == classe:
			if not m.has("equipment"):
				m["equipment"] = {}
			return m["equipment"]
	var roster: Dictionary = data.get("roster", {})
	if not roster.has(classe):
		roster[classe] = {}
		data["roster"] = roster
	var entry: Dictionary = roster[classe]
	if not entry.has("equipment"):
		entry["equipment"] = {}
	return entry["equipment"]


## Équipe un item de l'inventaire sur un héros (équipe ou non) ; l'ancien item retourne
## à l'inventaire. Retourne "" si OK, sinon la raison.
func equip_hero_item(data: Dictionary, classe: String, item_index: int) -> String:
	var inv: Array = data.get("inventory", [])
	if not class_names().has(classe):
		return "Personnage introuvable."
	if item_index < 0 or item_index >= inv.size():
		return "Objet introuvable."
	var item: Dictionary = inv[item_index]
	var slot: String = slot_for_type(String(item["type"]))
	if slot == "":
		return "Type d'objet inconnu : %s" % String(item["type"])
	var lvl: int = member_level(data, classe)
	if int(item.get("level", 1)) > lvl:
		return "Niveau %d requis (%s est niveau %d)." % [int(item.get("level", 1)), classe, lvl]
	var equipment: Dictionary = hero_equipment(data, classe)
	if slot == "bouclier" and equipment.has("arme") and ItemRules.is_two_handed(equipment["arme"]):
		return "Arme à deux mains équipée : retirez-la pour porter un bouclier."
	inv.remove_at(item_index)
	if equipment.has(slot):
		inv.append(equipment[slot])
	if slot == "arme" and ItemRules.is_two_handed(item) and equipment.has("bouclier"):
		inv.append(equipment["bouclier"])
		equipment.erase("bouclier")
	equipment[slot] = item
	return ""


func unequip_hero_item(data: Dictionary, classe: String, slot: String) -> String:
	var equipment: Dictionary = hero_equipment(data, classe)
	if not equipment.has(slot):
		return "Emplacement vide."
	data["inventory"].append(equipment[slot])
	equipment.erase(slot)
	return ""


## Équipe un item de l'inventaire sur un membre de l'équipe (par index).
func equip_item(data: Dictionary, member_index: int, item_index: int) -> String:
	var team: Array = data.get("team", [])
	if member_index < 0 or member_index >= team.size():
		return "Personnage introuvable."
	return equip_hero_item(data, String(team[member_index].get("classe", "")), item_index)

func unequip_item(data: Dictionary, member_index: int, slot: String) -> String:
	var team: Array = data.get("team", [])
	if member_index < 0 or member_index >= team.size():
		return "Personnage introuvable."
	return unequip_hero_item(data, String(team[member_index].get("classe", "")), slot)

## Valeur totale (ItemRules.power) de l'équipement porté par un héros.
func hero_gear_power(data: Dictionary, classe: String) -> int:
	var total: int = 0
	for it: Variant in hero_equipment(data, classe).values():
		if it is Dictionary:
			total += ItemRules.power(it)
	return total

## Somme des bonus d'équipement d'un membre (panoplies incluses) : { force, intelligence,
## agility, wisdom, vita, defense }
func equipment_bonuses(member: Dictionary) -> Dictionary:
	return ItemRules.aggregate(member.get("equipment", {}))["stats"]

## Effets spéciaux d'équipement d'un membre (clés de ItemRules).
func equipment_fx(member: Dictionary) -> Dictionary:
	return ItemRules.aggregate(member.get("equipment", {}))["fx"]

## Reconstruit l'équipe depuis une liste de classes en conservant l'équipement des
## classes qui restent ; l'équipement des classes écartées retourne à l'inventaire
## (avant : il était perdu).
func rebuild_team(data: Dictionary, classes: Array) -> Array:
	var old_team: Array = data.get("team", [])
	var roster: Dictionary = data.get("roster", {})
	var new_team: Array = []
	var used: Array = []
	for classe in classes:
		var kept: Dictionary = {}
		for i: int in range(old_team.size()):
			if String(old_team[i].get("classe", "")) == String(classe) and not used.has(i):
				kept = old_team[i].get("equipment", {})
				used.append(i)
				break
		# Un héros qui revient dans l'équipe retrouve l'équipement qu'il portait au repos
		# (gouverneur, par exemple).
		if kept.is_empty() and roster.has(String(classe)) and roster[String(classe)].has("equipment"):
			kept = roster[String(classe)]["equipment"]
			roster[String(classe)].erase("equipment")
		new_team.append({"classe": String(classe), "equipment": kept})
	# Un héros écarté rend son équipement à l'inventaire, sauf s'il est gouverneur d'une
	# ville : il le garde alors (les gouverneurs ne combattent pas mais comptent leur stuff).
	var conq_state: Dictionary = data.get("conquest", {})
	for i: int in range(old_team.size()):
		if used.has(i):
			continue
		var cl: String = String(old_team[i].get("classe", ""))
		var eq_old: Dictionary = old_team[i].get("equipment", {})
		if eq_old.is_empty() or cl == "":
			continue
		if ConquestSystem.hero_city(conq_state, cl) == "":
			for slot2: String in eq_old.keys():
				data["inventory"].append(eq_old[slot2])
			continue
		if not roster.has(cl):
			roster[cl] = {}
		var dest: Dictionary = roster[cl].get("equipment", {})
		for slot: String in eq_old.keys():
			if dest.has(slot):
				data["inventory"].append(eq_old[slot])
			else:
				dest[slot] = eq_old[slot]
		roster[cl]["equipment"] = dest
	data["roster"] = roster
	data["team"] = new_team
	ensure_roster(data)
	return new_team


## Équipe automatiquement les meilleurs objets (valeur ItemRules.power) en respectant le
## niveau requis et la règle arme à 2 mains / bouclier. Retourne le nombre de changements.
func auto_equip(data: Dictionary) -> int:
	var classes: Array = []
	for member: Dictionary in data.get("team", []):
		classes.append(String(member.get("classe", "")))
	return _auto_equip_classes(data, classes)


## Même chose pour un seul héros, qu'il soit dans l'équipe ou non (fiche Personnage › Équipement).
func auto_equip_hero(data: Dictionary, classe: String) -> int:
	return _auto_equip_classes(data, [classe])


## Passe 02 (14) : « Équiper le meilleur » — candidats = les items LIBRES au début de l'action
## uniquement. Un objet qu'un héros enlève pendant la passe n'est jamais rééquipé sur un autre
## héros : le stuff déjà porté ne circule plus (avant, la cascade le faisait changer de porteur).
## Par héros : un slot ne change que si l'item libre est strictement meilleur (ItemRules.power) ;
## règles 2 mains / bouclier conservées.
func _auto_equip_classes(data: Dictionary, classes: Array) -> int:
	var free_items: Array = []
	for it: Variant in data.get("inventory", []):
		free_items.append(it)
	var changes: int = 0
	var guard: int = 0
	while guard < 80:
		guard += 1
		var inv: Array = data.get("inventory", [])
		var best_gain: int = 0
		var best_class: String = ""
		var best_it: Dictionary = {}
		for classe: Variant in classes:
			var cl: String = String(classe)
			var lvl: int = member_level(data, cl)
			var eq: Dictionary = hero_equipment(data, cl)
			for cand: Variant in free_items:
				var it: Dictionary = cand
				if _inv_index_of(inv, it) < 0:
					continue          # déjà posé pendant cette passe
				var slot: String = slot_for_type(String(it.get("type", "")))
				if slot == "" or int(it.get("level", 1)) > lvl:
					continue
				if slot == "bouclier" and eq.has("arme") and ItemRules.is_two_handed(eq["arme"]):
					continue
				var cur: Dictionary = eq.get(slot, {})
				var gain: int = ItemRules.power(it) - (ItemRules.power(cur) if not cur.is_empty() else 0)
				if slot == "arme" and ItemRules.is_two_handed(it) and eq.has("bouclier"):
					gain -= ItemRules.power(eq["bouclier"])
				if gain > best_gain:
					best_gain = gain
					best_class = cl
					best_it = it
		if best_class == "":
			break
		var pos: int = _inv_index_of(inv, best_it)
		if pos < 0 or equip_hero_item(data, best_class, pos) != "":
			break
		free_items.erase(best_it)
		changes += 1
	return changes


## Index d'un item dans l'inventaire (identité de référence, pas égalité profonde).
func _inv_index_of(inv: Array, it: Dictionary) -> int:
	for k: int in range(inv.size()):
		if is_same(inv[k], it):
			return k
	return -1


## Renomme une partie existante. Retourne "" si OK.
## V63 : genre du joueur (« m » ou « f »), pour les accords des répliques de Gultur.
func set_gender(slot: int, gender: String) -> bool:
	var data := load_save(slot)
	if data.is_empty():
		return false
	data["gender"] = "f" if gender == "f" else "m"
	return write_save(slot, data)


func rename_save(slot: int, new_name: String) -> String:
	new_name = new_name.strip_edges()
	if new_name == "":
		return "Nom vide."
	var data := load_save(slot)
	if data.is_empty():
		return "Partie introuvable."
	data["name"] = new_name
	return "" if write_save(slot, data) else "Écriture impossible."
