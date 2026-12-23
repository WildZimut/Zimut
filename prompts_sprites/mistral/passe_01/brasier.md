# Planches « façon Wakfu » — Brasier — Terres de Cendre

Zone : **Terres de Cendre** (biome `Brasier`), dossier des outils : `brasier`.

**Ambiance** : terres volcaniques chaleureuses (pas sinistres) : roche sombre, braises, coulées de lave lumineuses, cendre grise, arbres aux feuillages rouges et orangés, villages de forgerons.

**Palette** : rouge braise, orange vif, jaune incandescent, gris cendre chaud, brun-noir de la roche volcanique, touches de vert olive.

Envoyer une planche à la fois. Coller le bloc « Style commun » puis le prompt de la planche. Joindre comme référence les planches de la Sylve : prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg.

## Style commun (à mettre en tête de chaque demande)

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Terres de Cendre — terres volcaniques chaleureuses (pas sinistres) : roche sombre, braises, coulées de lave lumineuses, cendre grise, arbres aux feuillages rouges et orangés, villages de forgerons.
Palette dominante : rouge braise, orange vif, jaune incandescent, gris cendre chaud, brun-noir de la roche volcanique, touches de vert olive.
```

## Tuiles de sol — `prompts_sprites/sols/brasier_tuiles.png`

```
Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines (bords continus), très peu de texture.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 cendre grise tassée ; 2 cendre gris-brun ; 3 cendre claire ; 4 cendre avec petites braises rougeoyantes ; 5 dalles de basalte ; 6 dalles de basalte fissurées ; 7 dalles de basalte avec mousse olive ; 8 terre brûlée ; 9 terre brûlée avec cailloux de pumice ; 10 sable volcanique noir ; 11 grandes dalles de pierre rouge ; 12 lave en fusion orange ; 13 lave avec croûte sombre et reflets ; 14 herbe sèche roussie dense ; 15 seconde herbe sèche roussie ; 16 pierre couverte de lichen orange.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/brasier_tuiles.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `herbe_1`, 2 `herbe_2`, 3 `herbe_3`, 4 `herbe_fleurs`, 5 `paves_1`, 6 `paves_2`, 7 `paves_herbe`, 8 `terre`, 9 `terre_cailloux`, 10 `sable`, 11 `dalles`, 12 `eau`, 13 `eau_reflets`, 14 `herbe_haute_1`, 15 `herbe_haute_2`, 16 `mousse`

</details>

## Végétation et cultures — `prompts_sprites/decors_wk/brasier_vegetation_v3.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 érable aux feuilles rouge vif ; 2 arbre aux feuilles orange flamme ; 3 bouleau blanc aux feuilles cuivrées ; 4 arbre de braise aux fleurs incandescentes ; 5 conifère noir aux aiguilles rougeoyantes ; 6 conifère calciné élancé ; 7 arbre pleureur aux lianes rouges ; 8 grand arbre ancien creux d'où sortent des braises ; 9 buisson de charbon arrondi ; 10 buisson à baies rouges brillantes ; 11 buisson aux fleurs rouges ; 12 haie de roche volcanique taillée ; 13 carré de céréale cuivrée ; 14 carré de piments verts et rouges ; 15 carré de maïs rouge ; 16 potager de citrouilles et poivrons ; 17 tas de charbon ; 18 clôture en fer forgé ; 19 épouvantail en fer et chiffons ; 20 touffe d'herbe roussie avec braises ; 21 seconde touffe d'herbe sèche ; 22 fougère rouge ; 23 parterre de fleurs de feu ; 24 rocher de lave refroidie ; 25 souche calcinée avec champignons orange lumineux.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_vegetation_v3.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `arbre`, 2 `arbre_2`, 3 `arbre_3`, 4 `arbre_4`, 5 `sapin`, 6 `sapin_2`, 7 `saule`, 8 `arbre_ancien`, 9 `buisson`, 10 `buisson_2`, 11 `buisson_3`, 12 `haie`, 13 `ble`, 14 `soja`, 15 `mais`, 16 `potager`, 17 `meule`, 18 `cloture`, 19 `epouvantail`, 20 `herbe`, 21 `herbe_2`, 22 `fougeres`, 23 `fleur`, 24 `rocher_mousse`, 25 `souche_champignons`

</details>

## Village : petits bâtiments et accessoires (1 case au sol) — `prompts_sprites/decors_wk/brasier_village.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 maison de pierre sombre au toit de tuiles rouges ; 2 tour de guet en basalte et bois noirci ; 3 maison ronde en pierre au toit de cuivre ; 4 grande forge avec cheminée fumante et enclume ; 5 échoppe de forgeron à auvent rouge (armes, outils) ; 6 maison à colombages noircis au toit rouge ; 7 tour fine de pierre rouge ; 8 petit mausolée de basalte aux braises sacrées ; 9 maison creusée dans un rocher volcanique ; 10 puits de pierre sombre ; 11 fontaine à eau chaude fumante ; 12 statue de guerrier de feu sur socle ; 13 brasero sur pied ; 14 bannière rouge et or sur mât ; 15 borne de chemin en basalte gravée d'une flamme ; 16 petit pont de pierre au-dessus d'un ruisseau de lave ; 17 escalier de basalte ; 18 entrée de grotte volcanique rougeoyante ; 19 portail magique de pierre au cercle de flammes ; 20 arche de basalte ; 21 charrette de minerai ; 22 gros rocher de basalte ; 23 petit rocher de basalte ; 24 tronc calciné couché ; 25 tas de caisses et tonneaux de poudre.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_village.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `maison`, 2 `tour`, 3 `dome`, 4 `forge`, 5 `echoppe`, 6 `maison_2`, 7 `tour_2`, 8 `mausolee`, 9 `souche`, 10 `puits`, 11 `fontaine`, 12 `statue`, 13 `lanterne`, 14 `banniere`, 15 `borne`, 16 `pont`, 17 `escalier`, 18 `grotte`, 19 `portail`, 20 `arche`, 21 `chariot`, 22 `rocher`, 23 `rocher_2`, 24 `tronc`, 25 `caisses`

</details>

## Grands bâtiments — `prompts_sprites/decors_wk/brasier_grands_batiments.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. Chaque bâtiment est posé sur un petit parvis assorti (dallage en losange) de la largeur de son emprise. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 grande maison de maître forgeron [2×2] ; 2 auberge de la Braise avec enseigne [2×2] ; 3 marché couvert aux colonnes de basalte [2×2] ; 4 temple du Feu au clocher pointu rouge [2×2] ; 5 chapelle de la flamme éternelle [1×1] ; 6 sanctuaire au foyer sacré [2×2] ; 7 temple ancien de basalte à colonnes [3×3] ; 8 bibliothèque aux vitraux orange [2×2] ; 9 maison du conseil à horloge [2×2] ; 10 moulin à vent aux ailes de toile rouge [2×2] ; 11 grande fonderie (grange) [2×2] ; 12 caserne des gardes de braise [2×2] ; 13 entrepôt de minerai [2×2] ; 14 atelier d'alchimiste aux fioles de feu [1×1] ; 15 palais de pierre rouge [3×3] ; 16 école de pyromancie à tourelles [3×3].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_grands_batiments.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `grande_maison`, 2 `auberge`, 3 `marche_couvert`, 4 `eglise`, 5 `chapelle`, 6 `sanctuaire`, 7 `temple`, 8 `bibliotheque`, 9 `mairie`, 10 `moulin`, 11 `grange`, 12 `caserne`, 13 `entrepot`, 14 `atelier_alchimiste`, 15 `manoir`, 16 `ecole_magie`

</details>

## Sites et lieux remarquables — `prompts_sprites/decors_wk/brasier_sites.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 cimetière de stèles de basalte [2×2] ; 2 tombe isolée sous un brasero [1×1] ; 3 crypte de basalte [1×1] ; 4 grotte au flanc d'un volcan [2×2] ; 5 fissure béante de lave [2×2] ; 6 carrière d'obsidienne avec grue [2×2] ; 7 entrée de mine de soufre avec rails [1×1] ; 8 cercle de menhirs ardents [2×2] ; 9 ruines calcinées [2×2] ; 10 cascade de lave entre deux rochers [2×2] ; 11 source chaude fumante entourée de pierres [1×1] ; 12 campement de forgerons (tentes et feu) [2×2] ; 13 autel runique de feu [1×1] ; 14 arbre de braise géant habité [2×2] ; 15 ponton sur un lac de lave refroidie [1×1] ; 16 champ d'éboulis volcaniques [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_sites.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `cimetiere`, 2 `tombe`, 3 `crypte`, 4 `grotte_colline`, 5 `gouffre`, 6 `carriere`, 7 `mine`, 8 `cercle_pierres`, 9 `ruines`, 10 `cascade`, 11 `source_sacree`, 12 `campement`, 13 `autel`, 14 `arbre_maison`, 15 `ponton`, 16 `eboulis`

</details>

## Entrées de donjon — `prompts_sprites/decors_wk/brasier_donjons.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 porte de crypte dans une butte de cendre [2×2] ; 2 gueule de grotte volcanique aux stalactites de feu [2×2] ; 3 escalier qui s'enfonce entre deux statues de guerriers de feu [2×2] ; 4 portail runique de flammes dans des ruines [2×2] ; 5 porte dans un arbre calciné géant [2×2] ; 6 tour de basalte en ruine à la porte béante [2×2] ; 7 trappe de fer brûlant au sol [1×1] ; 8 entrée de mine abandonnée rougeoyante [2×2] ; 9 temple englouti dans la roche volcanique [2×2] ; 10 terrier de salamandre géante [2×2] ; 11 gouffre de lave avec échelle et chaînes [2×2] ; 12 grande porte de forteresse volcanique (boss) [3×3] ; 13 l'entrée n° 1 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 14 l'entrée n° 2 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 15 l'entrée n° 4 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 16 l'entrée n° 5 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_donjons.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `donjon_crypte`, 2 `donjon_grotte`, 3 `donjon_escalier`, 4 `donjon_portail`, 5 `donjon_arbre`, 6 `donjon_tour`, 7 `donjon_trappe`, 8 `donjon_mine`, 9 `donjon_temple`, 10 `donjon_terrier`, 11 `donjon_gouffre`, 12 `donjon_forteresse`, 13 `donjon_crypte_ferme`, 14 `donjon_grotte_ferme`, 15 `donjon_portail_ferme`, 16 `donjon_arbre_ferme`

</details>
