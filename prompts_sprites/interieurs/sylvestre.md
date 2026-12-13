# Sylve — salles intérieures

Deux planches : `sylvestre_salles_chateau.png` et `sylvestre_salles_donjon.png` (2 × 2, 2048 × 2048).
Matières : Pierre beige clair appareillée, **colombages de bois clair**, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.

Palette : vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures. Lumière : lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces.

Le verrou de géométrie et les contraintes de planche sont rappelés dans chaque partie ci-dessous :
ils sont identiques pour les dix Nations, seule la décoration change.

---

# Sylve — Salles de château

Planche `prompts_sprites/interieurs/sylvestre_salles_chateau.png` : grille 2 × 2, PNG 2048 × 2048, une salle complète par case — salles hautes, habitées : vestibule, galerie, sanctuaire intérieur, salle du Gardien.

Découpe (case gardée entière, jamais recadrée : la géométrie de l'arène doit rester exacte) :

```bash
python3 tools/planches_salles.py prompts_sprites/interieurs/sylvestre_salles_chateau.png
```

| Case | Position | Rôle | Fichier produit |
|---|---|---|---|
| 1 | haut-gauche | Vestibule d'entrée du château | `salle_1.png` |
| 2 | haut-droite | Galerie des bannières | `salle_2.png` |
| 3 | bas-gauche | Sanctuaire intérieur | `salle_3.png` |
| 4 | bas-droite | Salle du Gardien | `salle_4.png` |

## 1. Style commun

Planche de décor pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour brun foncé régulier (#4A3226) autour de chaque forme, aplats nets avec 2 à 3 teintes par
surface, aucun grain, aucun coup de pinceau visible, aucune texture photographique. Couleurs vives et lisibles,
détails charmants mais jamais surchargés. Lumière venant du haut à gauche, ombres internes douces. Vue
isométrique 2:1 stricte (caméra plongeante à 30°), lignes de fuite identiques d'une case à l'autre. Même style,
même contour et même finition que les planches de décor déjà livrées (`prompts_sprites/decors_wk/`,
`prompts_sprites/chateaux/`) : s'en servir comme référence de style.

## 2. Matières et palette de la Nation

Pierre beige clair appareillée, **colombages de bois clair**, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.

Palette : vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures. Lumière : lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces.

Murs : murs à colombages : soubassement de pierre beige, pans crème, croisillons de bois brun, couronnement
de poutres et de petites tuiles bleues, lierre discret dans les angles.

Sol : dallage de pierre beige clair en losanges, joints fins brun clair, quelques dalles plus claires, aucune
mousse au centre de l'aire jouable.

## 3. Verrou de géométrie (identique dans les quatre cases)

Les quatre cases montrent LA MÊME PIÈCE dans la même position, seule la décoration change : c'est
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
  hauteur, mêmes coins), sans décalage d'une case à l'autre.

## 4. Contraintes de la planche

Contraintes : image carrée 2048 × 2048, grille 2 × 2 (cases de 1024 px). UNE salle complète par case,
centrée dans sa case, séparée de ses voisines et des bords par au moins 40 px de blanc pur #FFFFFF. Aucune
ombre portée sur le blanc, aucun cadre, aucune bordure de case, aucun texte, aucun chiffre, aucune signature.
Pas de personnage, pas de monstre, pas de créature, pas d'arme tenue : le jeu y place ses combattants.
Ordre exact ligne par ligne, de gauche à droite (case 1 = haut-gauche, case 2 = haut-droite, case 3 =
bas-gauche, case 4 = bas-droite).

## 5. Prompt à copier tel quel

```text
Planche de décor : quatre salles intérieures de la Nation Sylve (Forêt), style Wakfu / Dofus.

STYLE — Planche de décor pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour brun foncé régulier (#4A3226) autour de chaque forme, aplats nets avec 2 à 3 teintes par
surface, aucun grain, aucun coup de pinceau visible, aucune texture photographique. Couleurs vives et lisibles,
détails charmants mais jamais surchargés. Lumière venant du haut à gauche, ombres internes douces. Vue
isométrique 2:1 stricte (caméra plongeante à 30°), lignes de fuite identiques d'une case à l'autre. Même style,
même contour et même finition que les planches de décor déjà livrées (`prompts_sprites/decors_wk/`,
`prompts_sprites/chateaux/`) : s'en servir comme référence de style.

MATIÈRES ET PALETTE — Pierre beige clair appareillée, colombages de bois clair, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.
Palette : vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures. Lumière : lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces. Murs : murs à colombages : soubassement de pierre beige, pans crème, croisillons de bois brun, couronnement
de poutres et de petites tuiles bleues, lierre discret dans les angles. Sol : dallage de pierre beige clair en losanges, joints fins brun clair, quelques dalles plus claires, aucune
mousse au centre de l'aire jouable.

GÉOMÉTRIE — Les quatre cases montrent LA MÊME PIÈCE dans la même position, seule la décoration change : c'est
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
  hauteur, mêmes coins), sans décalage d'une case à l'autre.

CONTENU DES QUATRE CASES (ordre de lecture, ligne par ligne, de gauche à droite) —
Case 1 (haut-gauche), salle_1 : Vestibule d'entrée du château : grand escalier de bois à double volée contre le mur du fond, tapis vert, torchères de fer, deux portraits de gardiens forestiers, bancs de bois, une vasque de cuivre.
Case 2 (haut-droite), salle_2 : Galerie des bannières : trois arcs de pierre le long des murs, bannières vertes et or, râteliers de lances, lanternes de bois, frises de feuillage sculptées.
Case 3 (bas-gauche), salle_3 : Sanctuaire intérieur : autel de pierre moussue, statue d'un esprit de la forêt sous une arche de branches, cierges, guirlandes de baies rouges, tapis de feuilles autour des murs.
Case 4 (bas-droite), salle_4 : Salle du Gardien : haut dais de pierre, siège de bois sculpté à dossier de feuilles, deux grands braseros de bronze, emblème de la Sylve (feuille d'or) au-dessus de la porte, tapisseries de chasse.

CONTRAINTES — Contraintes : image carrée 2048 × 2048, grille 2 × 2 (cases de 1024 px). UNE salle complète par case,
centrée dans sa case, séparée de ses voisines et des bords par au moins 40 px de blanc pur #FFFFFF. Aucune
ombre portée sur le blanc, aucun cadre, aucune bordure de case, aucun texte, aucun chiffre, aucune signature.
Pas de personnage, pas de monstre, pas de créature, pas d'arme tenue : le jeu y place ses combattants.
Ordre exact ligne par ligne, de gauche à droite (case 1 = haut-gauche, case 2 = haut-droite, case 3 =
bas-gauche, case 4 = bas-droite).

À ÉVITER — pas de personnage, pas de monstre, pas de créature, pas d'animal vivant, pas de texte, pas de
chiffre, pas d'étiquette, pas de cadre, pas de bordure de case, pas de grille isométrique dessinée au sol,
pas de damier de transparence, pas de fond transparent, pas de fond vert ni rose, pas d'ombre portée sur le
blanc, pas de plafond, pas de vue de dessus à plat, pas de perspective à un point de fuite, pas de pixel art,
pas de photoréalisme, pas de dégradé flou, pas de salle vide sans décor mural.
```

## 6. Prompt négatif (champ négatif du générateur)

```text
pas de personnage, pas de monstre, pas de créature, pas d'animal vivant, pas de texte, pas de
chiffre, pas d'étiquette, pas de cadre, pas de bordure de case, pas de grille isométrique dessinée au sol,
pas de damier de transparence, pas de fond transparent, pas de fond vert ni rose, pas d'ombre portée sur le
blanc, pas de plafond, pas de vue de dessus à plat, pas de perspective à un point de fuite, pas de pixel art,
pas de photoréalisme, pas de dégradé flou, pas de salle vide sans décor mural
```

## 7. Correction ciblée (si une case est ratée)

Correction ciblée sur la planche précédente : ne redessiner QUE la case indiquée, garder les trois
autres cases strictement identiques (même cadrage, même losange de sol, mêmes murs, même porte). La case
corrigée doit retrouver le VERROU DE GÉOMÉTRIE : coin haut du sol à (50 %, 16 %), coin bas à (50 %, 88 %),
ellipse centrale de 60 % × 34 % laissée vide, porte fermée au coin haut, murs arrière uniquement. Ne jamais
redessiner la planche entière ni changer l'angle de vue.

## 8. Avant de déposer la planche

- Les quatre salles sont présentes, aucune n'est coupée par un bord.
- Le losange de sol a les mêmes coins dans les quatre cases (coin haut 50 %/16 %, coin bas 50 %/88 %).
- L'ellipse centrale (60 % × 34 %) est vide dans les quatre cases : aucune arène encombrée.
- La porte du coin haut est fermée, sombre, sans halo, dans les quatre cases.
- Aucun personnage, aucun monstre, aucun texte, aucun cadre.
- Fond blanc pur #FFFFFF, marges d'au moins 40 px ; PNG 2048 × 2048.

Enregistrement : `prompts_sprites/interieurs/<nation>_salles_<type>.png`, PNG 2048 × 2048, fichier
image binaire (jamais du texte ni du base64). Vérifier que les quatre salles sont bien présentes et que le
losange de sol est au même endroit dans les quatre cases avant de déposer la planche.

---

# Sylve — Salles de donjon

Planche `prompts_sprites/interieurs/sylvestre_salles_donjon.png` : grille 2 × 2, PNG 2048 × 2048, une salle complète par case — salles basses, sous le château : crypte, oubliettes, réserve, antre du Gardien.

Découpe (case gardée entière, jamais recadrée : la géométrie de l'arène doit rester exacte) :

```bash
python3 tools/planches_salles.py prompts_sprites/interieurs/sylvestre_salles_donjon.png
```

| Case | Position | Rôle | Fichier produit |
|---|---|---|---|
| 1 | haut-gauche | Crypte sous le château | `salle_1.png` |
| 2 | haut-droite | Oubliettes | `salle_2.png` |
| 3 | bas-gauche | Réserve du donjon | `salle_3.png` |
| 4 | bas-droite | Antre du Gardien | `salle_4.png` |

## 1. Style commun

Planche de décor pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour brun foncé régulier (#4A3226) autour de chaque forme, aplats nets avec 2 à 3 teintes par
surface, aucun grain, aucun coup de pinceau visible, aucune texture photographique. Couleurs vives et lisibles,
détails charmants mais jamais surchargés. Lumière venant du haut à gauche, ombres internes douces. Vue
isométrique 2:1 stricte (caméra plongeante à 30°), lignes de fuite identiques d'une case à l'autre. Même style,
même contour et même finition que les planches de décor déjà livrées (`prompts_sprites/decors_wk/`,
`prompts_sprites/chateaux/`) : s'en servir comme référence de style.

## 2. Matières et palette de la Nation

Pierre beige clair appareillée, **colombages de bois clair**, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.

Palette : vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures. Lumière : lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces.

Murs : murs à colombages : soubassement de pierre beige, pans crème, croisillons de bois brun, couronnement
de poutres et de petites tuiles bleues, lierre discret dans les angles.

Sol : dallage de pierre beige clair en losanges, joints fins brun clair, quelques dalles plus claires, aucune
mousse au centre de l'aire jouable.

## 3. Verrou de géométrie (identique dans les quatre cases)

Les quatre cases montrent LA MÊME PIÈCE dans la même position, seule la décoration change : c'est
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
  hauteur, mêmes coins), sans décalage d'une case à l'autre.

## 4. Contraintes de la planche

Contraintes : image carrée 2048 × 2048, grille 2 × 2 (cases de 1024 px). UNE salle complète par case,
centrée dans sa case, séparée de ses voisines et des bords par au moins 40 px de blanc pur #FFFFFF. Aucune
ombre portée sur le blanc, aucun cadre, aucune bordure de case, aucun texte, aucun chiffre, aucune signature.
Pas de personnage, pas de monstre, pas de créature, pas d'arme tenue : le jeu y place ses combattants.
Ordre exact ligne par ligne, de gauche à droite (case 1 = haut-gauche, case 2 = haut-droite, case 3 =
bas-gauche, case 4 = bas-droite).

## 5. Prompt à copier tel quel

```text
Planche de décor : quatre salles intérieures de la Nation Sylve (Forêt), style Wakfu / Dofus.

STYLE — Planche de décor pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour brun foncé régulier (#4A3226) autour de chaque forme, aplats nets avec 2 à 3 teintes par
surface, aucun grain, aucun coup de pinceau visible, aucune texture photographique. Couleurs vives et lisibles,
détails charmants mais jamais surchargés. Lumière venant du haut à gauche, ombres internes douces. Vue
isométrique 2:1 stricte (caméra plongeante à 30°), lignes de fuite identiques d'une case à l'autre. Même style,
même contour et même finition que les planches de décor déjà livrées (`prompts_sprites/decors_wk/`,
`prompts_sprites/chateaux/`) : s'en servir comme référence de style.

MATIÈRES ET PALETTE — Pierre beige clair appareillée, colombages de bois clair, solives apparentes au-dessus des
murs, lambris vert tendre, tapisseries jaune paille à motif de feuilles, chaume et tuiles bleues visibles par
les ouvertures, grands feuillages qui dépassent derrière les murs.
Palette : vert tendre, vert jaune, beige crème, brun chaud du bois, tuile bleue, or doux des ferrures. Lumière : lumière dorée de fin d'après-midi venant du haut à gauche, ombres vertes douces. Murs : murs à colombages : soubassement de pierre beige, pans crème, croisillons de bois brun, couronnement
de poutres et de petites tuiles bleues, lierre discret dans les angles. Sol : dallage de pierre beige clair en losanges, joints fins brun clair, quelques dalles plus claires, aucune
mousse au centre de l'aire jouable.

GÉOMÉTRIE — Les quatre cases montrent LA MÊME PIÈCE dans la même position, seule la décoration change : c'est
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
  hauteur, mêmes coins), sans décalage d'une case à l'autre.

CONTENU DES QUATRE CASES (ordre de lecture, ligne par ligne, de gauche à droite) —
Case 1 (haut-gauche), salle_1 : Crypte sous le château : trois sarcophages de pierre beige le long des murs, niches à urnes, toiles d'araignée aux angles, racines qui traversent la voûte, cierges bas.
Case 2 (haut-droite), salle_2 : Oubliettes : geôle de pierre, barreaux de bois et de fer, chaînes aux murs, tas de paille, écuelle, graffiti de feuilles gravé dans la pierre.
Case 3 (bas-gauche), salle_3 : Réserve du donjon : tonneaux cerclés, caisses de pommes, sacs de grains, râteliers d'outils, paniers d'osier, mottes de terre tombées du plafond.
Case 4 (bas-droite), salle_4 : Antre du Gardien : racines géantes qui enserrent les murs, autel de pierre couvert de mousse lumineuse, ossements polis, deux braseros de bois vert, couronne de branches au-dessus de la porte.

CONTRAINTES — Contraintes : image carrée 2048 × 2048, grille 2 × 2 (cases de 1024 px). UNE salle complète par case,
centrée dans sa case, séparée de ses voisines et des bords par au moins 40 px de blanc pur #FFFFFF. Aucune
ombre portée sur le blanc, aucun cadre, aucune bordure de case, aucun texte, aucun chiffre, aucune signature.
Pas de personnage, pas de monstre, pas de créature, pas d'arme tenue : le jeu y place ses combattants.
Ordre exact ligne par ligne, de gauche à droite (case 1 = haut-gauche, case 2 = haut-droite, case 3 =
bas-gauche, case 4 = bas-droite).

À ÉVITER — pas de personnage, pas de monstre, pas de créature, pas d'animal vivant, pas de texte, pas de
chiffre, pas d'étiquette, pas de cadre, pas de bordure de case, pas de grille isométrique dessinée au sol,
pas de damier de transparence, pas de fond transparent, pas de fond vert ni rose, pas d'ombre portée sur le
blanc, pas de plafond, pas de vue de dessus à plat, pas de perspective à un point de fuite, pas de pixel art,
pas de photoréalisme, pas de dégradé flou, pas de salle vide sans décor mural.
```

## 6. Prompt négatif (champ négatif du générateur)

```text
pas de personnage, pas de monstre, pas de créature, pas d'animal vivant, pas de texte, pas de
chiffre, pas d'étiquette, pas de cadre, pas de bordure de case, pas de grille isométrique dessinée au sol,
pas de damier de transparence, pas de fond transparent, pas de fond vert ni rose, pas d'ombre portée sur le
blanc, pas de plafond, pas de vue de dessus à plat, pas de perspective à un point de fuite, pas de pixel art,
pas de photoréalisme, pas de dégradé flou, pas de salle vide sans décor mural
```

## 7. Correction ciblée (si une case est ratée)

Correction ciblée sur la planche précédente : ne redessiner QUE la case indiquée, garder les trois
autres cases strictement identiques (même cadrage, même losange de sol, mêmes murs, même porte). La case
corrigée doit retrouver le VERROU DE GÉOMÉTRIE : coin haut du sol à (50 %, 16 %), coin bas à (50 %, 88 %),
ellipse centrale de 60 % × 34 % laissée vide, porte fermée au coin haut, murs arrière uniquement. Ne jamais
redessiner la planche entière ni changer l'angle de vue.

## 8. Avant de déposer la planche

- Les quatre salles sont présentes, aucune n'est coupée par un bord.
- Le losange de sol a les mêmes coins dans les quatre cases (coin haut 50 %/16 %, coin bas 50 %/88 %).
- L'ellipse centrale (60 % × 34 %) est vide dans les quatre cases : aucune arène encombrée.
- La porte du coin haut est fermée, sombre, sans halo, dans les quatre cases.
- Aucun personnage, aucun monstre, aucun texte, aucun cadre.
- Fond blanc pur #FFFFFF, marges d'au moins 40 px ; PNG 2048 × 2048.

Enregistrement : `prompts_sprites/interieurs/<nation>_salles_<type>.png`, PNG 2048 × 2048, fichier
image binaire (jamais du texte ni du base64). Vérifier que les quatre salles sont bien présentes et que le
losange de sol est au même endroit dans les quatre cases avant de déposer la planche.
