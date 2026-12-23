# Planches « façon Wakfu » — Brumes — Marais des Brumes

Zone : **Marais des Brumes** (biome `Brumes`), dossier des outils : `brumes`.

**Ambiance** : marais mystérieux mais accueillant : brume légère, eaux vertes, saules pleureurs, nénuphars, champignons géants, maisons sur pilotis.

**Palette** : vert d'eau, turquoise, mauve doux, vert mousse, brun tourbe, blanc brumeux, touches de rose.

Envoyer une planche à la fois. Coller le bloc « Style commun » puis le prompt de la planche. Joindre comme référence les planches de la Sylve : prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg.

## Style commun (à mettre en tête de chaque demande)

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Marais des Brumes — marais mystérieux mais accueillant : brume légère, eaux vertes, saules pleureurs, nénuphars, champignons géants, maisons sur pilotis.
Palette dominante : vert d'eau, turquoise, mauve doux, vert mousse, brun tourbe, blanc brumeux, touches de rose.
```

## Tuiles de sol — `prompts_sprites/sols/brumes_tuiles.png`

```
Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines (bords continus), très peu de texture.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 herbe de marais vert-bleu ; 2 herbe humide foncée ; 3 herbe claire avec brume légère ; 4 herbe avec petites fleurs mauves ; 5 passerelle de planches ; 6 planches moussues ; 7 planches avec joncs ; 8 tourbe brune humide ; 9 tourbe avec cailloux ; 10 vase claire ; 11 dalles de pierre moussues ; 12 eau verte calme ; 13 eau verte avec nénuphars ; 14 joncs denses ; 15 roseaux denses ; 16 mousse spongieuse.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/brumes_tuiles.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `herbe_1`, 2 `herbe_2`, 3 `herbe_3`, 4 `herbe_fleurs`, 5 `paves_1`, 6 `paves_2`, 7 `paves_herbe`, 8 `terre`, 9 `terre_cailloux`, 10 `sable`, 11 `dalles`, 12 `eau`, 13 `eau_reflets`, 14 `herbe_haute_1`, 15 `herbe_haute_2`, 16 `mousse`

</details>

## Végétation et cultures — `prompts_sprites/decors_wk/brumes_vegetation_v3.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 saule aux feuilles bleu-vert ; 2 cyprès des marais ; 3 bouleau pâle ; 4 arbre aux fleurs mauves ; 5 conifère sombre ; 6 conifère fin couvert de mousse ; 7 saule pleureur géant ; 8 vieux cyprès aux racines aériennes ; 9 buisson de mousse ; 10 buisson à baies bleues ; 11 buisson aux fleurs roses ; 12 haie de joncs ; 13 carré de riz ; 14 carré de lentilles d'eau ; 15 carré de roseaux à massette ; 16 potager de courges et choux mauves ; 17 meule de roseaux ; 18 clôture en bois flotté ; 19 épouvantail de marais ; 20 touffe de joncs ; 21 seconde touffe d'herbes humides ; 22 fougère des marais ; 23 nénuphars en fleurs ; 24 rocher couvert de mousse ; 25 souche avec champignons luminescents bleus.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_vegetation_v3.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `arbre`, 2 `arbre_2`, 3 `arbre_3`, 4 `arbre_4`, 5 `sapin`, 6 `sapin_2`, 7 `saule`, 8 `arbre_ancien`, 9 `buisson`, 10 `buisson_2`, 11 `buisson_3`, 12 `haie`, 13 `ble`, 14 `soja`, 15 `mais`, 16 `potager`, 17 `meule`, 18 `cloture`, 19 `epouvantail`, 20 `herbe`, 21 `herbe_2`, 22 `fougeres`, 23 `fleur`, 24 `rocher_mousse`, 25 `souche_champignons`

</details>

## Village : petits bâtiments et accessoires (1 case au sol) — `prompts_sprites/decors_wk/brumes_village.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 5 × 5
(cases de 409 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.

1 maison sur pilotis au toit de chaume ; 2 tour de guet sur pilotis ; 3 hutte ronde de roseaux ; 4 forge de marais fumante ; 5 échoppe de pêcheur à auvent ; 6 maison de bois au toit mauve ; 7 tour fine de pierre moussue ; 8 petit mausolée envahi de lierre ; 9 maison dans un champignon géant ; 10 puits de pierre moussue ; 11 fontaine aux nénuphars ; 12 statue de sage encapuchonné ; 13 lanterne à luciole ; 14 bannière turquoise sur mât ; 15 borne de chemin moussue ; 16 petit pont de bois en arc ; 17 escalier de bois sur pilotis ; 18 entrée de grotte humide ; 19 portail magique de brume ; 20 arche de bois flotté ; 21 barque chargée de paniers ; 22 gros rocher moussu ; 23 petit rocher moussu ; 24 tronc flotté couché ; 25 tas de paniers et tonneaux.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_village.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `maison`, 2 `tour`, 3 `dome`, 4 `forge`, 5 `echoppe`, 6 `maison_2`, 7 `tour_2`, 8 `mausolee`, 9 `souche`, 10 `puits`, 11 `fontaine`, 12 `statue`, 13 `lanterne`, 14 `banniere`, 15 `borne`, 16 `pont`, 17 `escalier`, 18 `grotte`, 19 `portail`, 20 `arche`, 21 `chariot`, 22 `rocher`, 23 `rocher_2`, 24 `tronc`, 25 `caisses`

</details>

## Grands bâtiments — `prompts_sprites/decors_wk/brumes_grands_batiments.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. Chaque bâtiment est posé sur un petit parvis assorti (dallage en losange) de la largeur de son emprise. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 grande maison sur pilotis [2×2] ; 2 auberge du Héron [2×2] ; 3 marché flottant couvert [2×2] ; 4 temple de la Brume au clocher [2×2] ; 5 chapelle des lucioles [1×1] ; 6 sanctuaire du saule sacré [2×2] ; 7 temple ancien englouti à colonnes [3×3] ; 8 bibliothèque des herbiers [2×2] ; 9 maison du conseil à horloge [2×2] ; 10 moulin à eau [2×2] ; 11 grange à roseaux [2×2] ; 12 caserne des gardes du marais [2×2] ; 13 entrepôt de tourbe [2×2] ; 14 atelier d'herboriste aux fioles vertes [1×1] ; 15 manoir sur pilotis [3×3] ; 16 école de magie des brumes à tourelles [3×3].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_grands_batiments.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `grande_maison`, 2 `auberge`, 3 `marche_couvert`, 4 `eglise`, 5 `chapelle`, 6 `sanctuaire`, 7 `temple`, 8 `bibliotheque`, 9 `mairie`, 10 `moulin`, 11 `grange`, 12 `caserne`, 13 `entrepot`, 14 `atelier_alchimiste`, 15 `manoir`, 16 `ecole_magie`

</details>

## Sites et lieux remarquables — `prompts_sprites/decors_wk/brumes_sites.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 cimetière noyé de stèles penchées [2×2] ; 2 tombe isolée sous un saule [1×1] ; 3 crypte moussue [1×1] ; 4 grotte dans une butte de tourbe [2×2] ; 5 trou d'eau sombre et profond [2×2] ; 6 tourbière d'extraction avec grue [2×2] ; 7 entrée de galerie inondée [1×1] ; 8 cercle de pierres dans la brume [2×2] ; 9 ruines englouties [2×2] ; 10 petite chute d'eau entre des rochers moussus [2×2] ; 11 source claire entourée de pierres [1×1] ; 12 campement de pêcheurs [2×2] ; 13 autel runique couvert de lierre [1×1] ; 14 arbre-maison dans un vieux saule [2×2] ; 15 ponton de pêche [1×1] ; 16 amas de rochers et de troncs flottés [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_sites.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `cimetiere`, 2 `tombe`, 3 `crypte`, 4 `grotte_colline`, 5 `gouffre`, 6 `carriere`, 7 `mine`, 8 `cercle_pierres`, 9 `ruines`, 10 `cascade`, 11 `source_sacree`, 12 `campement`, 13 `autel`, 14 `arbre_maison`, 15 `ponton`, 16 `eboulis`

</details>

## Entrées de donjon — `prompts_sprites/decors_wk/brumes_donjons.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, de sable, d'herbe ou de terre sous les objets : le pied repose directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur.

1 porte de crypte dans une butte de mousse [2×2] ; 2 gueule de grotte suintante [2×2] ; 3 escalier englouti entre deux statues [2×2] ; 4 portail runique de brume dans des ruines [2×2] ; 5 porte dans un saule creux géant [2×2] ; 6 tour moussue en ruine [2×2] ; 7 trappe de bois au sol des marais [1×1] ; 8 galerie de tourbe abandonnée [2×2] ; 9 temple englouti dans les roseaux [2×2] ; 10 terrier de crapaud géant [2×2] ; 11 gouffre d'eau noire avec échelle [2×2] ; 12 grande porte de forteresse des brumes (boss) [3×3] ; 13 l'entrée n° 1 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 14 l'entrée n° 2 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 15 l'entrée n° 4 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2] ; 16 l'entrée n° 5 en version FERMÉE (grille, chaînes, sceau magique rouge) [2×2].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_donjons.png
```

<details><summary>Noms de fichiers produits par la découpe (pour information)</summary>

1 `donjon_crypte`, 2 `donjon_grotte`, 3 `donjon_escalier`, 4 `donjon_portail`, 5 `donjon_arbre`, 6 `donjon_tour`, 7 `donjon_trappe`, 8 `donjon_mine`, 9 `donjon_temple`, 10 `donjon_terrier`, 11 `donjon_gouffre`, 12 `donjon_forteresse`, 13 `donjon_crypte_ferme`, 14 `donjon_grotte_ferme`, 15 `donjon_portail_ferme`, 16 `donjon_arbre_ferme`

</details>
