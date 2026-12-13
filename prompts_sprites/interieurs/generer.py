#!/usr/bin/env python3
"""Génère les fiches des planches « salles intérieures » (château / donjon) des dix Nations.

Chaque fiche décrit UNE planche à générer : 2 × 2 cases, 2048 × 2048, une salle complète par case.
Les quatre salles d'une planche partagent un VERROU DE GÉOMÉTRIE (même losange de sol, mêmes murs,
même porte au coin haut) : chaque case devient donc une arène de combat interchangeable — le jeu
découpe la case sans la recadrer (tools/planches_salles.py).

    python3 prompts_sprites/interieurs/generer.py

Sorties : README.md + <nation>.md (dix fiches), régénérées à chaque lancement.
"""
from __future__ import annotations

import os

HERE = os.path.dirname(os.path.abspath(__file__))

STYLE = """Planche de décor pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour brun foncé régulier (#4A3226) autour de chaque forme, aplats nets avec 2 à 3 teintes par
surface, aucun grain, aucun coup de pinceau visible, aucune texture photographique. Couleurs vives et lisibles,
détails charmants mais jamais surchargés. Lumière venant du haut à gauche, ombres internes douces. Vue
isométrique 2:1 stricte (caméra plongeante à 30°), lignes de fuite identiques d'une case à l'autre. Même style,
même contour et même finition que les planches de décor déjà livrées (`prompts_sprites/decors_wk/`,
`prompts_sprites/chateaux/`) : s'en servir comme référence de style."""

GEOMETRY = """Les quatre cases montrent LA MÊME PIÈCE dans la même position, seule la décoration change : c'est
ce qui permet au jeu d'utiliser n'importe quelle case comme arène de combat. Reproduire au pixel près, dans
chaque case :

- SOL : un losange isométrique 2:1 (largeur = 2 × hauteur) fait de tuiles identiques, avec les quatre coins à
  ces places exactes dans la case — coin haut (50 % de la largeur, 16 % de la hauteur), coin gauche (5 %, 50 %),
  coin droit (95 %, 50 %), coin bas (50 %, 88 %). Le losange affleure le bas de la case sans la toucher.
- AIRE JOUABLE : l'intérieur du losange est VIDE sur une ellipse centrale de 60 % de la largeur et 34 % de la
  hauteur de la case. Aucun meuble, aucune torche, aucun tapis, aucun gravier, aucune grille, aucun tas ne
  dépasse sur cette ellipse : les combattants du jeu s'y placent.
- MURS : deux murs arrière seulement, le long des deux bords hauts du losange (nord-ouest et nord-est), vus de
  l'intérieur. Ils montent à 30 % de la hauteur de la case au-dessus du coin haut du sol, épaisseur et
  couronnement lisibles ; aucun plafond, le ciel de la case reste blanc pur au-dessus d'eux.
- PORTE : une seule ouverture cintrée, au coin haut du losange, à la jonction des deux murs. Largeur 18 %,
  hauteur 22 % de la case. Elle est FERMÉE : deux vantaux de pierre ou de bois sombres, aucune lueur, aucun
  halo, aucune couleur vive — c'est le portail que le jeu allumera quand la salle sera nettoyée.
- ACCESSOIRES : torchères, bannières, râteliers, tonneaux, caisses, statues, tapisseries sont collés aux murs,
  sur une bande de 10 % de la case le long des murs et autour de la porte. Rien ne flotte, tout est posé.
- MÊME EMPRISE : les quatre salles occupent exactement la même surface dans leur case (même largeur, même
  hauteur, mêmes coins), sans décalage d'une case à l'autre."""

RULES = """Contraintes : image carrée 2048 × 2048, grille 2 × 2 (cases de 1024 px). UNE salle complète par case,
centrée dans sa case, séparée de ses voisines et des bords par au moins 40 px de blanc pur #FFFFFF. Aucune
ombre portée sur le blanc, aucun cadre, aucune bordure de case, aucun texte, aucun chiffre, aucune signature.
Pas de personnage, pas de monstre, pas de créature, pas d'arme tenue : le jeu y place ses combattants.
Ordre exact ligne par ligne, de gauche à droite (case 1 = haut-gauche, case 2 = haut-droite, case 3 =
bas-gauche, case 4 = bas-droite)."""

NEGATIVE = """pas de personnage, pas de monstre, pas de créature, pas d'animal vivant, pas de texte, pas de
chiffre, pas d'étiquette, pas de cadre, pas de bordure de case, pas de grille isométrique dessinée au sol,
pas de damier de transparence, pas de fond transparent, pas de fond vert ni rose, pas d'ombre portée sur le
blanc, pas de plafond, pas de vue de dessus à plat, pas de perspective à un point de fuite, pas de pixel art,
pas de photoréalisme, pas de dégradé flou, pas de salle vide sans décor mural"""

CORRECTION = """Correction ciblée sur la planche précédente : ne redessiner QUE la case indiquée, garder les trois
autres cases strictement identiques (même cadrage, même losange de sol, mêmes murs, même porte). La case
corrigée doit retrouver le VERROU DE GÉOMÉTRIE : coin haut du sol à (50 %, 16 %), coin bas à (50 %, 88 %),
ellipse centrale de 60 % × 34 % laissée vide, porte fermée au coin haut, murs arrière uniquement. Ne jamais
redessiner la planche entière ni changer l'angle de vue."""

SEND = """Enregistrement : `prompts_sprites/interieurs/<nation>_salles_<type>.png`, PNG 2048 × 2048, fichier
image binaire (jamais du texte ni du base64). Vérifier que les quatre salles sont bien présentes et que le
losange de sol est au même endroit dans les quatre cases avant de déposer la planche."""

NATIONS: dict[str, dict] = {}

NATIONS["sylvestre"] = dict(
    zone="Sylve", biome="Forêt",
    matieres="""Pierre beige clair appareillée, **colombages de bois clair**, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.""",
    palette="vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures",
    murs="""murs à colombages : soubassement de pierre beige, pans crème, croisillons de bois brun, couronnement
de poutres et de petites tuiles bleues, lierre discret dans les angles""",
    sol="""dallage de pierre beige clair en losanges, joints fins brun clair, quelques dalles plus claires, aucune
mousse au centre de l'aire jouable""",
    lumiere="lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces",
    chateau=[
        "Vestibule d'entrée du château : grand escalier de bois à double volée contre le mur du fond, tapis vert, "
        "torchères de fer, deux portraits de gardiens forestiers, bancs de bois, une vasque de cuivre",
        "Galerie des bannières : trois arcs de pierre le long des murs, bannières vertes et or, râteliers de lances, "
        "lanternes de bois, frises de feuillage sculptées",
        "Sanctuaire intérieur : autel de pierre moussue, statue d'un esprit de la forêt sous une arche de branches, "
        "cierges, guirlandes de baies rouges, tapis de feuilles autour des murs",
        "Salle du Gardien : haut dais de pierre, siège de bois sculpté à dossier de feuilles, deux grands braseros de "
        "bronze, emblème de la Sylve (feuille d'or) au-dessus de la porte, tapisseries de chasse",
    ],
    donjon=[
        "Crypte sous le château : trois sarcophages de pierre beige le long des murs, niches à urnes, toiles "
        "d'araignée aux angles, racines qui traversent la voûte, cierges bas",
        "Oubliettes : geôle de pierre, barreaux de bois et de fer, chaînes aux murs, tas de paille, écuelle, "
        "graffiti de feuilles gravé dans la pierre",
        "Réserve du donjon : tonneaux cerclés, caisses de pommes, sacs de grains, râteliers d'outils, "
        "paniers d'osier, mottes de terre tombées du plafond",
        "Antre du Gardien : racines géantes qui enserrent les murs, autel de pierre couvert de mousse lumineuse, "
        "ossements polis, deux braseros de bois vert, couronne de branches au-dessus de la porte",
    ])

NATIONS["brasier"] = dict(
    zone="Terres de Cendre", biome="Brasier",
    matieres="""Basalte noir et gris cendre, **fer forgé noirci**, fissures de lave incandescente dans les murs,
bannières de toile rouge, braises au sol près des murs, cuivre terni, poutres calcinées.""",
    palette="rouge braise, orange incandescent, jaune de lave, gris cendre chaud, noir de basalte, olive sombre",
    murs="""murs de basalte : gros blocs noirs, fissures d'où suinte une lave orange, corniche de fer forgé,
couronnement de blocs brisés, bannières rouges clouées""",
    sol="""dalles de basalte gris sombre en losanges, joints noirs, deux fines fissures rougeoyantes près des
murs seulement, aucune lueur au centre de l'aire jouable""",
    lumiere="lumière chaude de braises venant du sol et du haut à gauche, ombres froides sur le basalte",
    chateau=[
        "Vestibule de la forteresse : escalier de basalte à double volée, chaînes de herse au-dessus de la porte, "
        "torchères de fer, deux statues de guerriers de braise, enclume cérémonielle",
        "Galerie des lames : arcs de basalte, bannières rouges, râteliers d'épées et de boucliers, "
        "braseros de fer, motifs de flammes gravés dans la pierre",
        "Temple du Feu intérieur : autel de basalte, vasque de lave contenue, statue du Gardien de braise, "
        "cierges noirs, mosaïque de flammes autour des murs",
        "Salle du Gardien : dais de basalte, trône de fer noirci, deux grands braseros crachant des flammes, "
        "emblème du Brasier (flamme d'or) au-dessus de la porte, tapisseries brûlées",
    ],
    donjon=[
        "Crypte de basalte : sarcophages de pierre noire, niches d'urnes ocrées, chaînes pendantes, "
        "lueur rouge entre les dalles, cendre au sol près des murs",
        "Oubliettes de la forge : geôle de fer, barreaux épais, chaînes aux murs, enclume brisée, "
        "tas de paille noircie, seau de scories",
        "Salle des machines : soufflets géants, tuyaux de cuivre, engrenages de fonte, tas de charbon, "
        "caisses de minerai, outils rangés aux murs",
        "Antre du Gardien : fosse de lave au pied des murs, autel de basalte, colonnes de scories, "
        "chaînes de fer géantes, couronne de flammes au-dessus de la porte",
    ])

NATIONS["brumes"] = dict(
    zone="Marais des Brumes", biome="Brumes",
    matieres="""Bois flotté grisé, **pilotis et passerelles**, bardeaux mauves, torchis vert d'eau, mousse
spongieuse, lanternes à lucioles, roseaux tressés, brume légère au ras du sol près des murs.""",
    palette="vert d'eau, turquoise, mauve doux, vert mousse, brun tourbe, blanc brumeux, rose pâle",
    murs="""murs de bois et torchis : soubassement de pilotis, pans de torchis vert d'eau, croisillons de bois
flotté, couronnement de bardeaux mauves, mousse et champignons luminescents dans les angles""",
    sol="""dallage irrégulier de pierre moussue et de planches en losanges, joints sombres, deux flaques
discrètes près des murs seulement, aucune brume sur l'aire jouable""",
    lumiere="lumière diffuse et verte de sous-bois humide, halos bleus des lucioles",
    chateau=[
        "Vestibule sur pilotis : escalier de bois mouillé, passerelle intérieure, lanternes à lucioles, "
        "deux statues de hérons, vasque d'eau claire",
        "Galerie des roseaux : arcs de bois flotté, bannières turquoise, tentures de roseaux tressés, "
        "râteliers de gaffes, carillons de coquillages",
        "Sanctuaire de la Brume : autel de pierre moussue, statue d'une dame voilée sous une arche de saule, "
        "cierges de cire verte, guirlandes de nénuphars séchés",
        "Salle du Gardien : dais de bois flotté, siège à dossier de racines, deux braseros de cuivre vert, "
        "emblème des Brumes (goutte turquoise) au-dessus de la porte, tapisseries de brume",
    ],
    donjon=[
        "Crypte noyée : sarcophages de pierre moussue à demi dans l'eau, niches d'urnes, toiles d'araignée, "
        "racines pendantes, cierges flottants",
        "Oubliettes du marais : geôle de bois humide, barreaux verdis, chaînes rouillées, paille détrempée, "
        "écuelle de bois, gouttière au plafond",
        "Réserve de tourbe : ballots de tourbe, paniers de roseaux, tonneaux de saumure, filets et nasses "
        "accrochés aux murs, champignons luminescents",
        "Antre du Gardien : racines de saule géantes, autel couvert de mousse lumineuse, ossements polis, "
        "deux braseros verts, couronne de roseaux au-dessus de la porte",
    ])

NATIONS["cimes"] = dict(
    zone="Hauts Pics du Givre", biome="Montagne",
    matieres="""Granit gris appareillé, **poutres de sapin**, lambris de bois blond, tapisseries rouges à motif
de pics, vitraux glacés, givre dans les angles, peaux de bêtes, lanternes de fer.""",
    palette="gris granit, blanc neige, bleu glacier, bois blond, rouge chaleureux, vert sapin",
    murs="""murs de granit : gros blocs gris, soubassement plus sombre, corniche de pierre, couronnement de
poutres de sapin et de tuiles enneigées, tapisseries rouges et drapeaux de prière""",
    sol="""dallage de granit gris en losanges, joints clairs, deux plaques de givre près des murs seulement,
aucune neige sur l'aire jouable""",
    lumiere="lumière froide de haute montagne venant du haut à gauche, ombres bleutées, halos chauds des lanternes",
    chateau=[
        "Vestibule du château de pierre : escalier de granit à double volée, tapis rouge, torchères de fer, "
        "deux statues d'alpinistes, vasque gelée",
        "Galerie des bannières : arcs de granit, bannières bleues et blanches, râteliers de hallebardes, "
        "vitraux glacés haut sur les murs, peaux de bêtes",
        "Chapelle de col : autel de pierre, statue d'un gardien des sommets, cierges, vitrail en forme de flocon, "
        "bancs de bois",
        "Salle du Gardien : haut dais de granit, siège à dossier de bois sculpté, deux braseros de bronze, "
        "emblème des Cimes (cristal de glace) au-dessus de la porte, tapisseries de chasse",
    ],
    donjon=[
        "Crypte de granit : sarcophages de pierre, niches d'urnes, stalactites de glace, toiles d'araignée, "
        "cierges bas, givre sur les dalles",
        "Oubliettes de la tour : geôle de pierre, barreaux de fer givrés, chaînes, tas de paille gelée, "
        "écuelle, graffiti de pics gravé dans la pierre",
        "Réserve d'armes : râteliers de lances et de haches, tonneaux de mélasse, caisses de vivres, "
        "peaux de bêtes empilées, lanternes de fer",
        "Antre du Gardien : colonnes de glace, autel de granit couvert de givre, ossements polis, "
        "deux braseros bleus, couronne de stalactites au-dessus de la porte",
    ])

NATIONS["vents"] = dict(
    zone="Plateau des Vents", biome="Vents",
    matieres="""Pierre claire et ardoises bleu ciel, **bois blond et cordages**, voilages tendus, bannières jaune
paille, carillons, ouvertures ouvertes sur le ciel, cerfs-volants accrochés, nuages visibles entre les murs.""",
    palette="bleu ciel, blanc nuage, vert tendre, jaune paille, gris pierre clair, violet doux",
    murs="""murs de pierre claire : blocs réguliers, soubassement plus soutenu, ouvertures cintrées ouvertes sur
le ciel, couronnement d'ardoises bleu ciel, bannières et carillons suspendus""",
    sol="""dallage de pierre claire en losanges, joints fins, quelques dalles plus blanches près des murs,
aucun nuage au sol sur l'aire jouable""",
    lumiere="lumière vive et aérienne venant du haut à gauche, ombres légères, frissons de vent",
    chateau=[
        "Vestibule des nuages : escalier de pierre claire à double volée, voilages tendus, carillons de cuivre, "
        "deux statues d'oiseaux, vasque d'eau claire",
        "Galerie des carillons : arcs de pierre claire, bannières jaune paille, râteliers de lances, "
        "ouvertures ouvertes sur le ciel, girouettes et cerfs-volants accrochés",
        "Sanctuaire du vent : autel de pierre, statue d'une divinité aux ailes déployées, cierges, "
        "guirlandes de plumes et de rubans",
        "Salle du Gardien : haut dais de pierre claire, siège à dossier ajouré, deux braseros de cuivre, "
        "emblème des Vents (rose des vents) au-dessus de la porte, tapisseries de ciel",
    ],
    donjon=[
        "Crypte des courants d'air : sarcophages de pierre claire, niches d'urnes, toiles d'araignée agitées, "
        "plumes et poussières tourbillonnantes, cierges bas",
        "Oubliettes de la tour : geôle de pierre, barreaux de fer, chaînes, paille sèche, écuelle, "
        "courant d'air qui soulève la poussière",
        "Réserve de la tour : tonneaux, caisses de vivres, sacs de grains, cordages lovés, "
        "râteliers d'outils, lanternes suspendues qui se balancent",
        "Antre du Gardien : colonnes de pierre fendues, autel de pierre claire, ossements polis, "
        "deux braseros bleus, couronne de plumes au-dessus de la porte",
    ])

NATIONS["ombres"] = dict(
    zone="Nécropole d'Ombre", biome="Ombres",
    matieres="""Pierre violette, **ardoises bleu nuit**, tentures pourpres, fer noir et or terni, lanternes
spectrales à flamme verte, ossements polis, cierges noirs, corbeaux sculptés.""",
    palette="violet, pourpre, bleu nuit, vert spectral lumineux, gris pierre, or terni",
    murs="""murs de pierre violette : blocs réguliers, veines plus sombres, soubassement bleu nuit, corniche d'or
terni, couronnement d'ardoises bleu nuit, tentures pourpres et lanternes spectrales""",
    sol="""dallage de pierre violette en losanges, joints sombres, gravures discrètes en bordure, "
aucune lueur spectrale sur l'aire jouable""",
    lumiere="lumière froide et spectrale, halos verts des lanternes, ombres profondes",
    chateau=[
        "Vestibule de la nécropole : escalier de pierre violette à double volée, tapis pourpre, torchères de fer, "
        "deux statues de gardiens voilés, vasque d'eau noire",
        "Galerie des ancêtres : arcs de pierre violette, bannières pourpres, portraits en médaillon, "
        "râteliers de faux, lanternes spectrales",
        "Sanctuaire intérieur : autel de pierre gravée, statue d'une reine voilée sous une arche d'os, "
        "cierges noirs, cercle d'or terni autour des murs",
        "Salle du Gardien : dais de pierre violette, trône d'os et de fer, deux braseros à flamme verte, "
        "emblème des Ombres (corbeau d'or) au-dessus de la porte, tapisseries de deuil",
    ],
    donjon=[
        "Crypte : sarcophages de pierre violette, niches d'urnes, toiles d'araignée, ossements rangés, "
        "cierges noirs, corbeaux sculptés aux angles",
        "Oubliettes : geôle de pierre froide, barreaux de fer noirci, chaînes, paille grise, "
        "écuelle, graffiti de corbeaux gravé dans la pierre",
        "Charnier : casiers d'ossements polis, tonneaux de chaux, tables de pierre, "
        "draps pliés, lanternes spectrales",
        "Antre du Gardien : colonnes de pierre violette brisées, autel d'os, ossements polis, "
        "deux braseros à flamme verte, couronne d'os au-dessus de la porte",
    ])

NATIONS["sables"] = dict(
    zone="Dunes Perdues", biome="Sables",
    matieres="""Adobe ocre, **dômes blancs**, mosaïques turquoise, moucharabiehs de bois ajouré, lanternes de
cuivre, tapis rayés, tentures de laine, palmiers visibles par les ouvertures.""",
    palette="or, ocre, sable clair, terracotta, turquoise, vert palme, blanc chaux",
    murs="""murs d'adobe : pans ocres lissés, soubassement plus soutenu, frises de mosaïque turquoise, corniche
sculptée, couronnement crème et petits dômes blancs, tapis et tentures suspendus""",
    sol="""dallage de terre cuite et de pierre sable en losanges, joints clairs, frise de mosaïque turquoise
en bordure, aucun sable sur l'aire jouable""",
    lumiere="lumière chaude et rasante de fin de journée, ombres ocre, halos des lanternes de cuivre",
    chateau=[
        "Vestibule du palais : escalier d'adobe à double volée, tapis rayés, lanternes de cuivre, "
        "deux statues de gardiens au cimeterre rangé, vasque à mosaïque",
        "Galerie des arcs : arcs outrepassés, bannières turquoise, moucharabiehs ajourés, "
        "râteliers de lances, fontaine murale",
        "Sanctuaire intérieur : autel de pierre sable, statue d'un esprit du désert sous un arc de mosaïque, "
        "cierges, brûle-parfums de cuivre",
        "Salle du Gardien : dais d'adobe, siège à dossier sculpté, deux braseros de cuivre, "
        "emblème des Sables (soleil d'or) au-dessus de la porte, tapisseries rayées",
    ],
    donjon=[
        "Crypte de terre : sarcophages d'adobe, niches d'urnes peintes, toiles d'araignée, "
        "cierges bas, sable fin près des murs",
        "Oubliettes de la citadelle : geôle de pierre sable, barreaux de fer, chaînes, paille sèche, "
        "écuelle, graffiti de palmiers gravé dans la pierre",
        "Réserve du caravansérail : ballots de tissus, jarres d'huile, caisses d'épices, "
        "selles et cordes, lanternes de cuivre",
        "Antre du Gardien : colonnes d'adobe fissurées, autel de pierre sable, ossements polis, "
        "deux braseros de cuivre, couronne de palmes au-dessus de la porte",
    ])

NATIONS["marees"] = dict(
    zone="Côtes des Marées", biome="Marées",
    matieres="""Chaux blanche, **bois bleu des volets et des poutres**, cordages, filets, coquillages,
lanternes de phare, carreaux bleus, tonneaux de saumure, mouettes sculptées.""",
    palette="bleu océan, turquoise, sable clair, blanc chaux, corail, jaune doux",
    murs="""murs de chaux blanche : pans crépis, soubassement bleu, poutres de bois bleu, couronnement de
tuiles bleues, hublots ronds et filets suspendus""",
    sol="""dallage de pierre claire et de carreaux bleus en losanges, joints sable, deux coquillages près des
murs seulement, aucune flaque sur l'aire jouable""",
    lumiere="lumière franche d'embrun, ombres bleutées, halos jaunes des lanternes",
    chateau=[
        "Vestibule du fort : escalier de pierre blanche à double volée, tapis bleu, lanternes de phare, "
        "deux statues de marins, vasque à coquillages",
        "Galerie des filets : arcs blanchis, bannières turquoise, filets et cordages aux murs, "
        "râteliers de gaffes, hublots ronds",
        "Chapelle des marées : autel de pierre blanche, statue d'une divinité à la conque, cierges, "
        "carreaux bleus en bordure, guirlandes de coquillages",
        "Salle du Gardien : dais de pierre blanche, siège à dossier de bois bleu, deux braseros de cuivre, "
        "emblème des Marées (ancre d'or) au-dessus de la porte, tapisseries de voiles",
    ],
    donjon=[
        "Crypte du ressac : sarcophages de pierre blanchie, niches d'urnes, toiles d'araignée, "
        "algues sèches, cierges bas",
        "Oubliettes du fort : geôle de pierre humide, barreaux de fer, chaînes, paille salée, "
        "écuelle, graffiti d'ancre gravé dans la pierre",
        "Soute du fort : tonneaux de saumure, caisses de vivres, cordages lovés, voiles pliées, "
        "lanternes de fer",
        "Antre du Gardien : colonnes de pierre blanchie, autel de coquillages, ossements polis, "
        "deux braseros de cuivre, couronne de corail au-dessus de la porte",
    ])

NATIONS["cristaux"] = dict(
    zone="Caverne de Cristal", biome="Cristaux",
    matieres="""Roche bleutée, **veines de cristal lumineux**, gemmes bleues et roses, champignons lumineux,
fer argenté, tapisseries violettes, bassins souterrains, cristaux en colonnes.""",
    palette="bleu cristal, cyan, rose quartz, violet, blanc lumineux, gris bleuté",
    murs="""murs de roche bleutée : pans irréguliers, veines de cristal lumineux qui courent dans la pierre,
corniche d'argent, couronnement de cristaux, tapisseries violettes""",
    sol="""dallage de roche bleutée en losanges, joints sombres, fines veines claires en bordure, aucune lueur
sur l'aire jouable""",
    lumiere="lumière froide des cristaux, halos cyan et rose, ombres bleues profondes",
    chateau=[
        "Vestibule de cristal : escalier de roche bleutée à double volée, rampes de cristal, torchères d'argent, "
        "deux statues de gardiens gemmés, vasque lumineuse",
        "Galerie des gemmes : arcs de roche bleutée, bannières violettes, vitrines de cristaux, "
        "râteliers d'armes d'argent, veines lumineuses",
        "Sanctuaire intérieur : autel de cristal, statue d'un esprit de la caverne sous une arche de gemmes, "
        "cierges de cire claire, bassin lumineux",
        "Salle du Gardien : dais de roche bleutée, siège à dossier de cristal, deux braseros d'argent, "
        "emblème des Cristaux (gemme saphir) au-dessus de la porte, tapisseries violettes",
    ],
    donjon=[
        "Crypte de cristal : sarcophages de roche bleutée, niches de gemmes, toiles d'araignée, "
        "stalactites de cristal, cierges bas",
        "Oubliettes de la caverne : geôle de roche, barreaux d'argent, chaînes, paille grise, "
        "écuelle, graffiti de gemme gravé dans la pierre",
        "Réserve des gemmes : caisses de cristaux, sacs de poudre scintillante, râteliers d'outils d'argent, "
        "lanternes de cristal, table de taille",
        "Antre du Gardien : colonnes de cristal géantes, autel de gemmes, ossements polis, "
        "deux braseros à flamme cyan, couronne de cristaux au-dessus de la porte",
    ])

NATIONS["rouages"] = dict(
    zone="Ateliers des Rouages", biome="Rouages",
    matieres="""Brique rouge, **acier riveté**, engrenages et tuyaux de cuivre, horloges, lampes à gaz,
manomètres, tapis de toile cirée, cheminées de fonte.""",
    palette="cuivre, laiton doré, brique rouge, bleu acier, vert-de-gris, blanc vapeur",
    murs="""murs de brique : appareil régulier, soubassement d'acier riveté, tuyaux de cuivre qui courent,
corniche de laiton, couronnement de briques et d'engrenages décoratifs""",
    sol="""dallage de brique et de plaques d'acier rivetées en losanges, joints de laiton, grilles de
ventilation en bordure, aucune plaque sur l'aire jouable""",
    lumiere="lumière chaude des lampes à gaz, halos vert-de-gris, ombres franches",
    chateau=[
        "Vestibule de l'atelier-forteresse : escalier d'acier à double volée, rampes de cuivre, lampes à gaz, "
        "deux statues d'ingénieurs, horloge monumentale au-dessus de la porte",
        "Galerie des machines : arcs de brique, bannières bleu acier, engrenages muraux, "
        "râteliers d'outils, tuyaux de cuivre et manomètres",
        "Salle du conseil : table de laiton, carte du monde sous verre, fauteuils d'acier, "
        "horloges et plans aux murs, lampes de bureau",
        "Salle du Gardien : dais d'acier riveté, siège à dossier d'engrenages, deux braseros de laiton, "
        "emblème des Rouages (engrenage d'or) au-dessus de la porte, tapisseries techniques",
    ],
    donjon=[
        "Crypte des fondations : sarcophages d'acier, niches de pièces, toiles d'araignée et toiles "
        "graisseuses, tuyaux qui suintent, cierges bas",
        "Oubliettes de l'atelier : geôle d'acier riveté, barreaux épais, chaînes, paille grasse, "
        "écuelle de fer, graffiti d'engrenage gravé dans la brique",
        "Salle des chaudières : chaudière de fonte, tuyaux, vannes de laiton, tas de charbon, "
        "caisses d'outils, vapeur près des murs",
        "Antre du Gardien : colonnes d'acier et d'engrenages, autel de laiton, ossements polis, "
        "deux braseros de fonte, couronne d'engrenages au-dessus de la porte",
    ])

TYPES = [("chateau", "Salles de château", "salles hautes, habitées : vestibule, galerie, sanctuaire intérieur, salle du Gardien"),
         ("donjon", "Salles de donjon", "salles basses, sous le château : crypte, oubliettes, réserve, antre du Gardien")]


def plain(text: str) -> str:
    """Texte de prompt : le gras markdown des fiches n'a rien à faire dans le champ du générateur."""
    return text.replace("**", "")


def build(nat: str, kind: str, title: str, subtitle: str) -> str:
    d = NATIONS[nat]
    rooms = d[kind]
    lab = ["haut-gauche", "haut-droite", "bas-gauche", "bas-droite"]
    files = ["salle_1", "salle_2", "salle_3", "salle_4"]
    path = "prompts_sprites/interieurs/%s_salles_%s.png" % (nat, kind)
    out = []
    out.append("# %s — %s" % (d["zone"], title))
    out.append("")
    out.append("Planche `%s` : grille 2 × 2, PNG 2048 × 2048, une salle complète par case — %s." % (path, subtitle))
    out.append("")
    out.append("Découpe (case gardée entière, jamais recadrée : la géométrie de l'arène doit rester exacte) :")
    out.append("")
    out.append("```bash")
    out.append("python3 tools/planches_salles.py %s" % path)
    out.append("```")
    out.append("")
    out.append("| Case | Position | Rôle | Fichier produit |")
    out.append("|---|---|---|---|")
    for i, r in enumerate(rooms):
        out.append("| %d | %s | %s | `%s.png` |" % (i + 1, lab[i], r.split(" : ")[0], files[i]))
    out.append("")
    out.append("## 1. Style commun")
    out.append("")
    out.append(STYLE)
    out.append("")
    out.append("## 2. Matières et palette de la Nation")
    out.append("")
    out.append(d["matieres"])
    out.append("")
    out.append("Palette : %s. Lumière : %s." % (d["palette"], d["lumiere"]))
    out.append("")
    out.append("Murs : %s." % d["murs"])
    out.append("")
    out.append("Sol : %s." % d["sol"])
    out.append("")
    out.append("## 3. Verrou de géométrie (identique dans les quatre cases)")
    out.append("")
    out.append(GEOMETRY)
    out.append("")
    out.append("## 4. Contraintes de la planche")
    out.append("")
    out.append(RULES)
    out.append("")
    out.append("## 5. Prompt à copier tel quel")
    out.append("")
    out.append("```text")
    out.append("Planche de décor : quatre salles intérieures de la Nation %s (%s), style %s." % (d["zone"], d["biome"], "Wakfu / Dofus"))
    out.append("")
    out.append("STYLE — " + STYLE)
    out.append("")
    out.append("MATIÈRES ET PALETTE — " + plain(d["matieres"]))
    out.append("Palette : %s. Lumière : %s. Murs : %s. Sol : %s."
               % tuple(plain(v) for v in (d["palette"], d["lumiere"], d["murs"], d["sol"])))
    out.append("")
    out.append("GÉOMÉTRIE — " + GEOMETRY)
    out.append("")
    out.append("CONTENU DES QUATRE CASES (ordre de lecture, ligne par ligne, de gauche à droite) —")
    for i, r in enumerate(rooms):
        out.append("Case %d (%s), %s : %s." % (i + 1, lab[i], files[i], r))
    out.append("")
    out.append("CONTRAINTES — " + RULES)
    out.append("")
    out.append("À ÉVITER — " + NEGATIVE + ".")
    out.append("```")
    out.append("")
    out.append("## 6. Prompt négatif (champ négatif du générateur)")
    out.append("")
    out.append("```text")
    out.append(NEGATIVE)
    out.append("```")
    out.append("")
    out.append("## 7. Correction ciblée (si une case est ratée)")
    out.append("")
    out.append(CORRECTION)
    out.append("")
    out.append("## 8. Avant de déposer la planche")
    out.append("")
    out.append("- Les quatre salles sont présentes, aucune n'est coupée par un bord.")
    out.append("- Le losange de sol a les mêmes coins dans les quatre cases (coin haut 50 %/16 %, coin bas 50 %/88 %).")
    out.append("- L'ellipse centrale (60 % × 34 %) est vide dans les quatre cases : aucune arène encombrée.")
    out.append("- La porte du coin haut est fermée, sombre, sans halo, dans les quatre cases.")
    out.append("- Aucun personnage, aucun monstre, aucun texte, aucun cadre.")
    out.append("- Fond blanc pur #FFFFFF, marges d'au moins 40 px ; PNG 2048 × 2048.")
    out.append("")
    out.append(SEND)
    out.append("")
    return "\n".join(out)


def build_readme() -> str:
    out = []
    out.append("# Salles intérieures des châteaux et donjons")
    out.append("")
    out.append("Planches des **intérieurs** des bâtiments fortifiés, une par Nation et par type de salle : ce sont les")
    out.append("arènes des combats de donjon du mode Aventure. Une case de planche = une salle jouable : le jeu y")
    out.append("découpe le plateau de combat, ses murs restent des obstacles et sa porte devient le portail vers la")
    out.append("salle suivante une fois la salle nettoyée.")
    out.append("")
    out.append("| Nation | Planche château | Planche donjon |")
    out.append("|---|---|---|")
    for nat in NATIONS:
        out.append("| %s (%s) | `%s_salles_chateau.png` | `%s_salles_donjon.png` |"
                   % (NATIONS[nat]["zone"], NATIONS[nat]["biome"], nat, nat))
    out.append("")
    out.append("Chaque planche fait 2 × 2 : quatre salles complètes, dans cet ordre (ligne par ligne, de gauche à droite).")
    out.append("")
    out.append("| Case | Planche « château » | Planche « donjon » |")
    out.append("|---|---|---|")
    for i in range(4):
        out.append("| %d | %s | %s |" % (i + 1, NATIONS["sylvestre"]["chateau"][i].split(" : ")[0],
                                         NATIONS["sylvestre"]["donjon"][i].split(" : ")[0]))
    out.append("")
    out.append("## Pourquoi la géométrie est verrouillée")
    out.append("")
    out.append("Le combat se joue **dans** le décor (même principe que les combats d'Aventure sur la carte, où l'aire de")
    out.append("combat est la carte elle-même). Une salle doit donc livrer un plateau utilisable : un losange de sol")
    out.append("libre, deux murs arrière, une porte. Ces trois éléments sont à la même place dans les quatre cases de la")
    out.append("planche, et d'une planche à l'autre — le jeu peut alors poser la même grille, les mêmes héros et les mêmes")
    out.append("monstres sur n'importe quelle salle, sans réglage par image.")
    out.append("")
    out.append("Verrou (voir le détail dans chaque fiche) :")
    out.append("")
    out.append("| Élément | Place dans la case |")
    out.append("|---|---|")
    out.append("| Losange de sol | coin haut (50 %, 16 %), gauche (5 %, 50 %), droite (95 %, 50 %), bas (50 %, 88 %) |")
    out.append("| Aire jouable vide | ellipse centrale de 60 % × 34 % de la case |")
    out.append("| Murs | les deux bords hauts du losange, hauteur 30 % de la case au-dessus du coin haut |")
    out.append("| Porte (futur portail) | coin haut, largeur 18 %, hauteur 22 %, **fermée et sans lueur** |")
    out.append("| Accessoires | bande de 10 % le long des murs et autour de la porte |")
    out.append("")
    out.append("## Pipeline")
    out.append("")
    out.append("1. Générer la planche depuis la fiche `<nation>.md` (bloc « Prompt à copier tel quel »), une planche à la fois.")
    out.append("2. Déposer le PNG 2048 × 2048 dans ce dossier, sous le nom exact du tableau ci-dessus.")
    out.append("3. Découper : `python3 tools/planches_salles.py prompts_sprites/interieurs/<fichier>.png`")
    out.append("   → `prototype/zimut/assets/sprites/decor/salles/<dossier de la Nation>/<type>/salle_1..4.png`")
    out.append("   + `salles.json` (dossier du jeu : `sylve_wk`, `cimes_wk`… comme le reste du décor).")
    out.append("4. Contrôler : `python3 tools/planches_salles.py <fichier> --check` (empreinte identique dans les 4 cases,")
    out.append("   aire jouable vide, quatre composantes, aucun pixel au bord).")
    out.append("5. Ne pas retoucher une planche d'une autre Nation : une correction reste ciblée sur une case.")
    out.append("")
    out.append("## Règles à rappeler à chaque demande")
    out.append("")
    out.append("1. **Une planche à la fois**, avec le style commun en tête et les planches de décor existantes en référence.")
    out.append("2. **Ordre des cases strict** : vestibule/galerie/sanctuaire/salle du Gardien (château) ou")
    out.append("   crypte/oubliettes/réserve/antre (donjon). Les outils nomment les fichiers d'après la position.")
    out.append("3. **Fond blanc pur #FFFFFF**, 40 px de blanc entre les salles et les bords, aucune ombre portée sur le fond.")
    out.append("4. **Aucun personnage, aucun monstre, aucun texte** : le jeu place lui-même les combattants.")
    out.append("5. **Porte fermée** dans toutes les cases : c'est le jeu qui l'allume en portail (image de portail de la")
    out.append("   Nation déjà livrée dans `prompts_sprites/portails/`).")
    out.append("")
    out.append("## En jeu, tant que les planches ne sont pas livrées")
    out.append("")
    out.append("Les salles existent déjà, construites avec les ouvrages de fortification installés (`AdvIsoRoom.gd` :")
    out.append("sol pavé de la Nation, murs arrière, porte fermée, portail éteint) : les combats de donjon du mode")
    out.append("Aventure se jouent donc dans une salle dès maintenant. Une planche découpée remplacera ensuite le sol et")
    out.append("les murs de sa Nation, sans changement de règle — c'est la géométrie verrouillée ci-dessus qui le permet.")
    out.append("")
    out.append("## Régénérer les fiches")
    out.append("")
    out.append("```bash")
    out.append("python3 prompts_sprites/interieurs/generer.py")
    out.append("```")
    out.append("")
    out.append("Les fiches sont générées : modifier les textes dans `generer.py`, jamais les `.md`.")
    out.append("")
    return "\n".join(out)


def main() -> None:
    os.makedirs(HERE, exist_ok=True)
    with open(os.path.join(HERE, "README.md"), "w", encoding="utf-8") as f:
        f.write(build_readme())
    for nat in NATIONS:
        parts = []
        head = ["# %s — salles intérieures" % NATIONS[nat]["zone"], "",
                "Deux planches : `%s_salles_chateau.png` et `%s_salles_donjon.png` (2 × 2, 2048 × 2048)." % (nat, nat),
                "Matières : %s" % NATIONS[nat]["matieres"], "",
                "Palette : %s. Lumière : %s." % (NATIONS[nat]["palette"], NATIONS[nat]["lumiere"]), "",
                "Le verrou de géométrie et les contraintes de planche sont rappelés dans chaque partie ci-dessous :",
                "ils sont identiques pour les dix Nations, seule la décoration change.", ""]
        parts.append("\n".join(head))
        for kind, title, subtitle in TYPES:
            parts.append(build(nat, kind, title, subtitle))
        with open(os.path.join(HERE, "%s.md" % nat), "w", encoding="utf-8") as f:
            f.write("\n---\n\n".join(parts))
    print("fiches écrites : README.md + %d fiches" % len(NATIONS))


if __name__ == "__main__":
    main()
