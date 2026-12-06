# Lot 3 — Rives — Brasier — Terres de Cendre

Dossier des outils : `brasier`. Joindre les planches « eau » de la Nation (`prompts_sprites/batiments/brasier_eau.png`).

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
Nation : Brasier — Terres de Cendre — cité de forgerons volcanique, chaleureuse et pas sinistre.
Signature architecturale (à respecter sur TOUS les bâtiments de la planche) : murs en pierre sombre de basalte, poutres noircies et ferrures ;
toits de tuiles rouge braise ; ornements : braseros, lanternes de feu et ferronnerie.
Palette dominante : rouge braise, orange, gris cendre chaud, brun-noir, touches d'or.
```

## Rives — `prompts_sprites/batiments/brasier_rives.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, d'herbe ou d'eau sous les objets : le pied repose
directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre, pas de numéro.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur. Toutes les silhouettes doivent être nettement
DIFFÉRENTES les unes des autres (hauteur, forme du toit, volumes).

Ces éléments se posent au bord de la lave d'une rivière ou d'un lac déjà dessinés par le jeu : ne dessine PAS de la lave elle-même autour des objets (sauf la cascade et la source, qui en font partie).

1 escalier de pierre qui descend dans l'eau depuis la berge, marches moussues ; sans l'eau [1×1] ; 2 ponton de bois en L sur pilotis avec poteaux d'amarrage et cordages ; seul, sans l'eau [2×2] ; 3 abri de fer à toit de tuiles rouge braise au bord d'un ruisseau de lave, banc et lanterne de feu ; sans la lave [2×2] ; 4 petite chute de lave qui coule entre deux rochers de basalte dans un bassin rougeoyant [2×2] ; 5 segment droit de berge maçonnée (muret de pierre de soutènement, couronnement de dalles) ; sans l'eau [2×2] ; 6 angle de berge maçonnée (même muret que la case précédente, tournant à angle droit) ; sans l'eau [2×2] ; 7 plaques de croûte de lave refroidie flottantes, fissurées d'orange, à plat [1×1] ; 8 touffe de plantes de feu aux feuilles rouges et tiges incandescentes [1×1] ; 9 souche calcinée fumante à demi plongée dans la lave refroidie [1×1] ; 10 wagonnet de mine renversé au bord de la lave [1×1] ; 11 borne de fer avec une lanterne de feu, pour signaler la lave [1×1] ; 12 seaux de fer et pinces de forgeron posés au bord de la lave [1×1] ; 13 grue de fer qui puise de la lave dans un creuset suspendu [1×1] ; 14 trois dalles de basalte alignées pour traverser la lave refroidie [1×1] ; 15 arbre calciné penché au-dessus de la lave, braises dans les branches [1×1] ; 16 geyser de vapeur qui jaillit d'un rocher fendu rougeoyant [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/batiments/brasier_rives.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `rive_escalier`, 2 `rive_ponton_angle`, 3 `rive_embarcadere`, 4 `rive_cascade`, 5 `rive_digue`, 6 `rive_digue_angle`, 7 `rive_nenuphars`, 8 `rive_massettes`, 9 `rive_souche`, 10 `rive_epave`, 11 `rive_balise`, 12 `rive_nasses`, 13 `rive_carrelet`, 14 `rive_pierres_gue`, 15 `rive_arbre_penche`, 16 `rive_source`

</details>
