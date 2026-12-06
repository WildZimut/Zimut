# Lot 3 — Retouches du Brasier

Une petite planche 2 × 2. Joindre `prompts_sprites/batiments/brasier_habitations.png` et `brasier_eau.png` (style à garder).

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

## Retouches — `prompts_sprites/batiments/brasier_retouches.png`

```
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 2 × 2
(cases de 1024 px), UN SEUL objet par case, centré, occupant 75 à 85 % de la hauteur de sa case, rien ne
déborde sur une autre case. AUCUNE plaque de sol, d'herbe ou d'eau sous les objets : le pied repose
directement sur le blanc. Aucune ombre portée sur le fond. Pas de texte, pas de cadre, pas de numéro.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = la largeur d'une petite maison) :
dessine la base de chaque objet avec cette largeur. Toutes les silhouettes doivent être nettement
DIFFÉRENTES les unes des autres (hauteur, forme du toit, volumes).

Ces 4 éléments remplacent des cases du Brasier qui ressemblaient trop à la Sylve (verdure, bois clair) : ils doivent être nettement VOLCANIQUES (pierre sombre, fer, braises, lueurs orange).

1 maisonnette perchée dans un arbre calciné noir aux braises rougeoyantes, échelle de fer, petite cheminée qui fume [1×1] ; 2 jardin de forgeron : parterre bordé de pierres de lave, plantes de feu rouges et orange, petit brasero, banc de fer forgé [2×2] ; 3 pont de fer riveté à planches noircies, garde-corps en chaînes, pour franchir un ruisseau de lave (le pont SEUL, sans la lave) [2×2] ; 4 cabane de mineur en tôle de cuivre et pierre sombre sur pilotis de fer, lanterne de feu, pioche appuyée [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/batiments/brasier_retouches.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `hab_arbre`, 2 `pl_jardin`, 3 `eau_pont_bois`, 4 `eau_cabane`

</details>
