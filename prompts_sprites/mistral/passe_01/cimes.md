# Planches « façon Wakfu » — Montagne — Hauts Pics du Givre

Zone : **Hauts Pics du Givre** (biome `Montagne`), dossier des outils : `cimes`.

**Ambiance** : montagne enneigée lumineuse : neige, glace bleue, roche grise, sapins enneigés, chalets de bois aux toits rouges.

**Palette** : blanc neige, bleu glacier, gris roche, vert sapin, rouge et brun chaleureux des chalets.

Envoyer une planche à la fois. Coller le bloc « Style commun » puis le prompt de la planche. Joindre comme référence les planches de la Sylve : prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg.

## Style commun (à mettre en tête de chaque demande)

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Hauts Pics du Givre — montagne enneigée lumineuse : neige, glace bleue, roche grise, sapins enneigés, chalets de bois aux toits rouges.
Palette dominante : blanc neige, bleu glacier, gris roche, vert sapin, rouge et brun chaleureux des chalets.
```

## Tuiles de sol — `prompts_sprites/sols/cimes_tuiles.png`

```
Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines (bords continus), très peu de texture.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 neige tassée ; 2 neige légèrement bleutée ; 3 neige fraîche brillante ; 4 neige avec petites fleurs alpines ; 5 dalles de pierre grise ; 6 dalles de pierre enneigées ; 7 dalles avec touffes d'herbe ; 8 roche grise ; 9 roche avec cailloux ; 10 gravier clair ; 11 grandes dalles de granit ; 12 glace bleue ; 13 glace avec reflets ; 14 herbe alpine dense ; 15 seconde herbe alpine ; 16 pierre couverte de lichen.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/cimes_tuiles.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `herbe_1`, 2 `herbe_2`, 3 `herbe_3`, 4 `herbe_fleurs`, 5 `paves_1`, 6 `paves_2`, 7 `paves_herbe`, 8 `terre`, 9 `terre_cailloux`, 10 `sable`, 11 `dalles`, 12 `eau`, 13 `eau_reflets`, 14 `herbe_haute_1`, 15 `herbe_haute_2`, 16 `mousse`

</details>

## Végétation et cultures — `prompts_sprites/decors_wk/cimes_vegetation_v3.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 chêne enneigé ; 2 hêtre aux feuilles dorées ; 3 bouleau enneigé ; 4 arbre aux fleurs blanches ; 5 sapin enneigé ; 6 épicéa fin enneigé ; 7 mélèze doré ; 8 vieux pin noueux enneigé ; 9 buisson enneigé ; 10 buisson à baies rouges sous la neige ; 11 buisson de bruyère rose ; 12 haie de pierres sèches ; 13 carré d'orge ; 14 carré de pommes de terre ; 15 carré de seigle ; 16 potager de choux et navets ; 17 meule de foin enneigée ; 18 clôture de bois enneigée ; 19 épouvantail en manteau de laine ; 20 touffe d'herbe alpine ; 21 seconde touffe givrée ; 22 fougère givrée ; 23 parterre d'edelweiss ; 24 rocher enneigé ; 25 souche enneigée avec champignons.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_vegetation_v3.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `arbre`, 2 `arbre_2`, 3 `arbre_3`, 4 `arbre_4`, 5 `sapin`, 6 `sapin_2`, 7 `saule`, 8 `arbre_ancien`, 9 `buisson`, 10 `buisson_2`, 11 `buisson_3`, 12 `haie`, 13 `ble`, 14 `soja`, 15 `mais`, 16 `potager`, 17 `meule`, 18 `cloture`, 19 `epouvantail`, 20 `herbe`, 21 `herbe_2`, 22 `fougeres`, 23 `fleur`, 24 `rocher_mousse`, 25 `souche_champignons`

</details>

## Village : petits bâtiments et accessoires (1 case au sol) — `prompts_sprites/decors_wk/cimes_village.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 chalet de bois au toit rouge enneigé ; 2 tour de guet en pierre et bois ; 3 maison ronde de pierre au toit de lauze ; 4 forge de montagne fumante ; 5 échoppe de fourrures à auvent ; 6 chalet au toit bleu ; 7 tour fine de pierre grise ; 8 petit mausolée de granit ; 9 maison creusée dans un rocher ; 10 puits couvert de neige ; 11 fontaine gelée ; 12 statue d'alpiniste sur socle ; 13 lanterne de montagne ; 14 bannière bleue et blanche sur mât ; 15 cairn de pierres ; 16 petit pont de bois au-dessus d'un torrent ; 17 escalier taillé dans la roche ; 18 entrée de grotte glacée ; 19 portail magique de glace ; 20 arche de pierre enneigée ; 21 traîneau chargé de bois ; 22 gros rocher gris ; 23 petit rocher gris ; 24 tronc couché enneigé ; 25 tas de caisses et tonneaux.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_village.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `maison`, 2 `tour`, 3 `dome`, 4 `forge`, 5 `echoppe`, 6 `maison_2`, 7 `tour_2`, 8 `mausolee`, 9 `souche`, 10 `puits`, 11 `fontaine`, 12 `statue`, 13 `lanterne`, 14 `banniere`, 15 `borne`, 16 `pont`, 17 `escalier`, 18 `grotte`, 19 `portail`, 20 `arche`, 21 `chariot`, 22 `rocher`, 23 `rocher_2`, 24 `tronc`, 25 `caisses`

</details>

## Grands bâtiments — `prompts_sprites/decors_wk/cimes_grands_batiments.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. Chaque bâtiment est posé sur un petit parvis assorti (dallage en losange) de la largeur de son emprise. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 grand chalet à étage [2×2] ; 2 auberge du Pic avec enseigne [2×2] ; 3 marché couvert de bois [2×2] ; 4 église de montagne au clocher pointu [2×2] ; 5 chapelle de col [1×1] ; 6 sanctuaire de pierres et drapeaux de prière [2×2] ; 7 temple ancien de granit [3×3] ; 8 bibliothèque du monastère [2×2] ; 9 maison du conseil à horloge [2×2] ; 10 moulin à vent de pierre [2×2] ; 11 grange de montagne [2×2] ; 12 caserne des gardes des cols [2×2] ; 13 entrepôt de bois [2×2] ; 14 atelier d'alchimiste aux cristaux de givre [1×1] ; 15 manoir de pierre [3×3] ; 16 monastère-école de magie à tourelles [3×3].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_grands_batiments.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `grande_maison`, 2 `auberge`, 3 `marche_couvert`, 4 `eglise`, 5 `chapelle`, 6 `sanctuaire`, 7 `temple`, 8 `bibliotheque`, 9 `mairie`, 10 `moulin`, 11 `grange`, 12 `caserne`, 13 `entrepot`, 14 `atelier_alchimiste`, 15 `manoir`, 16 `ecole_magie`

</details>

## Sites et lieux remarquables — `prompts_sprites/decors_wk/cimes_sites.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 cimetière de montagne [2×2] ; 2 tombe sous un cairn [1×1] ; 3 crypte de granit [1×1] ; 4 grotte dans la falaise [2×2] ; 5 crevasse béante [2×2] ; 6 carrière de granit avec grue [2×2] ; 7 entrée de mine d'argent [1×1] ; 8 cercle de pierres levées enneigées [2×2] ; 9 ruines d'un fort [2×2] ; 10 cascade gelée [2×2] ; 11 source chaude fumante [1×1] ; 12 campement d'alpinistes [2×2] ; 13 autel runique de pierre [1×1] ; 14 chalet perché dans un grand pin [2×2] ; 15 ponton sur un lac gelé [1×1] ; 16 champ d'éboulis [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_sites.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `cimetiere`, 2 `tombe`, 3 `crypte`, 4 `grotte_colline`, 5 `gouffre`, 6 `carriere`, 7 `mine`, 8 `cercle_pierres`, 9 `ruines`, 10 `cascade`, 11 `source_sacree`, 12 `campement`, 13 `autel`, 14 `arbre_maison`, 15 `ponton`, 16 `eboulis`

</details>

## Entrées de donjon — `prompts_sprites/decors_wk/cimes_donjons.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 porte de crypte dans une butte enneigée [2×2] ; 2 gueule de grotte de glace [2×2] ; 3 escalier taillé entre deux statues de géants [2×2] ; 4 portail runique de givre [2×2] ; 5 porte dans un vieux pin creux [2×2] ; 6 tour de garde en ruine [2×2] ; 7 trappe de bois cerclée de fer dans la neige [1×1] ; 8 entrée de mine abandonnée givrée [2×2] ; 9 temple pris dans la glace [2×2] ; 10 terrier de yéti [2×2] ; 11 crevasse avec échelle et cordes [2×2] ; 12 grande porte de forteresse de glace (boss) [3×3] ; 13 l'entrée n° 1 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 14 l'entrée n° 2 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 15 l'entrée n° 4 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 16 l'entrée n° 5 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_donjons.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `donjon_crypte`, 2 `donjon_grotte`, 3 `donjon_escalier`, 4 `donjon_portail`, 5 `donjon_arbre`, 6 `donjon_tour`, 7 `donjon_trappe`, 8 `donjon_mine`, 9 `donjon_temple`, 10 `donjon_terrier`, 11 `donjon_gouffre`, 12 `donjon_forteresse`, 13 `donjon_crypte_ferme`, 14 `donjon_grotte_ferme`, 15 `donjon_portail_ferme`, 16 `donjon_arbre_ferme`

</details>
