# Planches « façon Wakfu » — Désert — Dunes Perdues

Zone : **Dunes Perdues** (biome `Désert`), dossier des outils : `sables`.

**Ambiance** : désert chaleureux : dunes dorées, oasis, palmiers, cactus, maisons de terre aux dômes, tentes colorées.

**Palette** : or, ocre, sable clair, terracotta, turquoise des oasis, touches de vert palme.

Envoyer une planche à la fois. Coller le bloc « Style commun » puis le prompt de la planche. Joindre comme référence les planches de la Sylve : prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg.

## Style commun (à mettre en tête de chaque demande)

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Dunes Perdues — désert chaleureux : dunes dorées, oasis, palmiers, cactus, maisons de terre aux dômes, tentes colorées.
Palette dominante : or, ocre, sable clair, terracotta, turquoise des oasis, touches de vert palme.
```

## Tuiles de sol — `prompts_sprites/sols/sables_tuiles.png`

```
Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines (bords continus), très peu de texture.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 sable doré ; 2 sable ocre ; 3 sable clair ; 4 sable avec petites fleurs du désert ; 5 dalles de grès ; 6 dalles de grès usées ; 7 dalles avec touffes ; 8 terre craquelée ; 9 terre avec cailloux ; 10 sable très clair ; 11 grandes dalles de terracotta ; 12 eau turquoise d'oasis ; 13 eau avec reflets ; 14 herbes sèches denses ; 15 secondes herbes sèches ; 16 grès couvert de lichen.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/sables_tuiles.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `herbe_1`, 2 `herbe_2`, 3 `herbe_3`, 4 `herbe_fleurs`, 5 `paves_1`, 6 `paves_2`, 7 `paves_herbe`, 8 `terre`, 9 `terre_cailloux`, 10 `sable`, 11 `dalles`, 12 `eau`, 13 `eau_reflets`, 14 `herbe_haute_1`, 15 `herbe_haute_2`, 16 `mousse`

</details>

## Végétation et cultures — `prompts_sprites/decors_wk/sables_vegetation_v3.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 palmier dattier ; 2 palmier éventail ; 3 acacia ; 4 arbre aux fleurs roses ; 5 cactus colonnaire ; 6 cactus en tonneau ; 7 palmier pleureur ; 8 vieil arbre à palabres ; 9 buisson sec ; 10 buisson à baies rouges ; 11 buisson aux fleurs orange ; 12 haie de cactus ; 13 carré de blé doré ; 14 carré de pois chiches ; 15 carré de millet ; 16 potager de melons et courges ; 17 meule de paille ; 18 clôture de palmes ; 19 épouvantail en tissus colorés ; 20 touffe d'herbe sèche ; 21 seconde touffe ; 22 aloès ; 23 parterre de fleurs du désert ; 24 rocher de grès ; 25 souche de palmier.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_vegetation_v3.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `arbre`, 2 `arbre_2`, 3 `arbre_3`, 4 `arbre_4`, 5 `sapin`, 6 `sapin_2`, 7 `saule`, 8 `arbre_ancien`, 9 `buisson`, 10 `buisson_2`, 11 `buisson_3`, 12 `haie`, 13 `ble`, 14 `soja`, 15 `mais`, 16 `potager`, 17 `meule`, 18 `cloture`, 19 `epouvantail`, 20 `herbe`, 21 `herbe_2`, 22 `fougeres`, 23 `fleur`, 24 `rocher_mousse`, 25 `souche_champignons`

</details>

## Village : petits bâtiments et accessoires (1 case au sol) — `prompts_sprites/decors_wk/sables_village.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 maison de terre au toit plat ; 2 tour de guet de terre ; 3 maison ronde à dôme blanc ; 4 forge fumante ; 5 échoppe à auvent rayé ; 6 maison au dôme bleu ; 7 minaret fin ; 8 petit mausolée à coupole ; 9 maison troglodyte ; 10 puits de pierre ; 11 fontaine en mosaïque ; 12 statue de sphinx sur socle ; 13 lanterne orientale ; 14 bannière orange sur mât ; 15 borne de caravane ; 16 petit pont de pierre ; 17 escalier de grès ; 18 entrée de grotte ; 19 portail magique de sable tourbillonnant ; 20 arche de grès ; 21 chariot de caravane ; 22 gros rocher de grès ; 23 petit rocher ; 24 tronc de palmier couché ; 25 tas de jarres et caisses.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_village.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `maison`, 2 `tour`, 3 `dome`, 4 `forge`, 5 `echoppe`, 6 `maison_2`, 7 `tour_2`, 8 `mausolee`, 9 `souche`, 10 `puits`, 11 `fontaine`, 12 `statue`, 13 `lanterne`, 14 `banniere`, 15 `borne`, 16 `pont`, 17 `escalier`, 18 `grotte`, 19 `portail`, 20 `arche`, 21 `chariot`, 22 `rocher`, 23 `rocher_2`, 24 `tronc`, 25 `caisses`

</details>

## Grands bâtiments — `prompts_sprites/decors_wk/sables_grands_batiments.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. Chaque bâtiment est posé sur un petit parvis assorti (dallage en losange) de la largeur de son emprise. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 grande maison à patio [2×2] ; 2 caravansérail [2×2] ; 3 souk couvert [2×2] ; 4 temple au dôme doré [2×2] ; 5 petite mosquée-chapelle [1×1] ; 6 sanctuaire de l'oasis [2×2] ; 7 temple ancien à colonnes [3×3] ; 8 bibliothèque aux coupoles [2×2] ; 9 palais du conseil [2×2] ; 10 moulin à eau (noria) [2×2] ; 11 grange de terre [2×2] ; 12 caserne [2×2] ; 13 entrepôt d'épices [2×2] ; 14 atelier d'alchimiste [1×1] ; 15 palais [3×3] ; 16 école de magie aux coupoles [3×3].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_grands_batiments.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `grande_maison`, 2 `auberge`, 3 `marche_couvert`, 4 `eglise`, 5 `chapelle`, 6 `sanctuaire`, 7 `temple`, 8 `bibliotheque`, 9 `mairie`, 10 `moulin`, 11 `grange`, 12 `caserne`, 13 `entrepot`, 14 `atelier_alchimiste`, 15 `manoir`, 16 `ecole_magie`

</details>

## Sites et lieux remarquables — `prompts_sprites/decors_wk/sables_sites.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 cimetière de stèles [2×2] ; 2 tombe isolée [1×1] ; 3 petite pyramide-crypte [1×1] ; 4 grotte dans une falaise [2×2] ; 5 gouffre de sable [2×2] ; 6 carrière de grès [2×2] ; 7 mine [1×1] ; 8 cercle de pierres [2×2] ; 9 ruines antiques [2×2] ; 10 cascade d'oasis [2×2] ; 11 source [1×1] ; 12 campement de nomades [2×2] ; 13 autel runique [1×1] ; 14 arbre-maison dans un baobab [2×2] ; 15 ponton d'oasis [1×1] ; 16 éboulis de grès [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_sites.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `cimetiere`, 2 `tombe`, 3 `crypte`, 4 `grotte_colline`, 5 `gouffre`, 6 `carriere`, 7 `mine`, 8 `cercle_pierres`, 9 `ruines`, 10 `cascade`, 11 `source_sacree`, 12 `campement`, 13 `autel`, 14 `arbre_maison`, 15 `ponton`, 16 `eboulis`

</details>

## Entrées de donjon — `prompts_sprites/decors_wk/sables_donjons.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 porte de tombeau dans une dune [2×2] ; 2 gueule de grotte [2×2] ; 3 escalier entre deux sphinx [2×2] ; 4 portail runique de sable [2×2] ; 5 porte dans un baobab creux [2×2] ; 6 tour en ruine [2×2] ; 7 trappe dans le sable [1×1] ; 8 mine abandonnée [2×2] ; 9 temple ensablé [2×2] ; 10 terrier de ver des sables [2×2] ; 11 gouffre avec échelle [2×2] ; 12 grande pyramide (boss) [3×3] ; 13 l'entrée n° 1 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 14 l'entrée n° 2 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 15 l'entrée n° 4 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 16 l'entrée n° 5 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_donjons.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `donjon_crypte`, 2 `donjon_grotte`, 3 `donjon_escalier`, 4 `donjon_portail`, 5 `donjon_arbre`, 6 `donjon_tour`, 7 `donjon_trappe`, 8 `donjon_mine`, 9 `donjon_temple`, 10 `donjon_terrier`, 11 `donjon_gouffre`, 12 `donjon_forteresse`, 13 `donjon_crypte_ferme`, 14 `donjon_grotte_ferme`, 15 `donjon_portail_ferme`, 16 `donjon_arbre_ferme`

</details>
