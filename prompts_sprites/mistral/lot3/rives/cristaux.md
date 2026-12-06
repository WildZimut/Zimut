# Lot 3 — Rives — Cristaux — Caverne de Cristal

Dossier des outils : `cristaux`. Joindre les planches « eau » de la Nation (`prompts_sprites/batiments/cristaux_eau.png`).

## Style commun

```
Planche de sprites pour un jeu vidéo isométrique 2D de style fantasy cartoon, dans l'esprit des jeux
d'Ankama (Wakfu, Dofus Touch) : contour fin brun foncé, ombrages doux et lumineux, couleurs chaudes et
saturées, lumière dorée venant du haut à gauche. Formes généreuses et légèrement bombées, rien de
parfaitement droit (poutres un peu tordues, toits qui débordent largement, pierres arrondies), beaucoup
de petits détails de vie (pots, outils, linge, fanions, plantes au pied des murs). Vue isométrique 2:1
(caméra plongeante à 30°) : on voit le toit et deux façades (avant-gauche et avant-droite).
S'inspirer de l'AMBIANCE des captures jointes, sans recopier aucun bâtiment, logo, emblème ou
personnage existant : tout doit être une création originale.
Même finition que les planches de la Sylve jointes (prompts_sprites/decors_wk/sylvestre_*.png).
Nation : Cristaux — Caverne de Cristal — village souterrain lumineux.
Signature architecturale (à respecter sur TOUS les bâtiments de la planche) : murs en roche bleutée taillée incrustée de cristaux ;
toits de plaques de cristal et chapeaux de champignons géants ; ornements : cristaux roses lumineux et lanternes de quartz.
Palette dominante : bleu cristal, cyan, rose quartz, violet, blanc lumineux.
```

## Rives — `prompts_sprites/batiments/cristaux_rives.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, d'herbe ou d'eau sous les objets : le pied repose
directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre, pas de numéro.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur. Toutes les silhouettes doivent être nettement
DIFFÉRENTES les unes des autres (hauteur, forme du toit, volumes).

Ces éléments se posent au bord de l'eau d'une rivière ou d'un lac déjà dessinés par le jeu : ne dessine PAS de l'eau elle-même autour des objets (sauf la cascade et la source, qui en font partie).

1 escalier de pierre qui descend dans l'eau depuis la berge, marches moussues ; sans l'eau [1×1] ; 2 ponton de bois en L sur pilotis avec poteaux d'amarrage et cordages ; seul, sans l'eau [2×2] ; 3 embarcadère couvert d'un petit toit de plaques de cristal et chapeaux de champignons géants, banc et lanterne, sur pilotis ; sans l'eau [2×2] ; 4 petite cascade qui tombe entre deux gros rochers moussus dans un bassin, écume blanche [2×2] ; 5 segment droit de berge maçonnée (muret de pierre de soutènement, couronnement de dalles) ; sans l'eau [2×2] ; 6 angle de berge maçonnée (même muret que la case précédente, tournant à angle droit) ; sans l'eau [2×2] ; 7 groupe de feuilles et fleurs de nénuphar flottantes, dessinées à plat comme posées sur l'eau, sans l'eau [1×1] ; 8 touffe de cristaux fins et de champignons lumineux au bord de l'eau [1×1] ; 9 vieille souche moussue à demi immergée avec un champignon, sans l'eau [1×1] ; 10 petite barque échouée et retournée sur la berge, coque usée [1×1] ; 11 balise flottante ronde avec petit fanion, sans l'eau [1×1] ; 12 nasses et casiers de pêche empilés sur la berge, cordage enroulé [1×1] ; 13 carrelet : grand filet de pêche carré suspendu à une perche sur une petite plateforme [1×1] ; 14 trois grosses pierres plates alignées pour traverser à gué, sans l'eau [1×1] ; 15 champignon géant penché au-dessus de l'eau souterraine [1×1] ; 16 source qui jaillit d'un rocher fendu et coule dans une vasque naturelle [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/batiments/cristaux_rives.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `rive_escalier`, 2 `rive_ponton_angle`, 3 `rive_embarcadere`, 4 `rive_cascade`, 5 `rive_digue`, 6 `rive_digue_angle`, 7 `rive_nenuphars`, 8 `rive_massettes`, 9 `rive_souche`, 10 `rive_epave`, 11 `rive_balise`, 12 `rive_nasses`, 13 `rive_carrelet`, 14 `rive_pierres_gue`, 15 `rive_arbre_penche`, 16 `rive_source`

</details>
