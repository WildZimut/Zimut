# Salles de donjon et abords — planches d'accessoires pour Mistral

Depuis la V548, les salles de donjon du mode Aventure sont bâties par le code (dalles, murs, piliers, porte,
torches, tapis) et posées dans le paysage de la Nation (sol des abords dessiné par le code, arbres et rochers des
planches de végétation). Ces deux planches par Nation **enrichissent** ce décor ; elles sont facultatives : tant
qu'une planche manque, le jeu utilise ce qu'il a déjà.

| Planche | Grille | Chemin | Où ça va en jeu |
|---|---|---|---|
| Accessoires de salle | 4 × 4 | `prompts_sprites/decors_wk/<nation>_salles.png` | le long des murs, dans la marge de la salle |
| Abords du donjon | 4 × 4 | `prompts_sprites/decors_wk/<nation>_abords.png` | dans le paysage autour de la salle |

Découpe (la même que pour les autres planches « façon Wakfu ») : `python3 prototype/zimut/tools/decor_wk.py <nation>`
→ `assets/sprites/decor/<nation>_wk/sal_*.webp` et `ab_*.webp`. Rien d'autre à brancher : la salle les
utilise dès qu'ils existent.

## Règles à rappeler à chaque demande

1. **Une planche à la fois**, précédée du bloc « Style commun » de la fiche de la Nation
   (`prompts_sprites/mistral/<nation>.md` ; pour la Sylve, reprendre celui de la fiche Brasier en changeant la Nation).
2. **Ordre des cases strict** : la découpe nomme les fichiers d'après la position.
3. **Un objet par case, avec de la marge** : c'est ce qui a manqué sur les planches de châteaux, dont les objets
   débordaient de la grille et ont été coupés en deux à la découpe.
4. **Envoi en fichier image binaire** sur `main`, PNG 2048 × 2048 vérifié.
5. Correction ciblée (case n°, défaut) plutôt qu'une nouvelle planche complète.


## Sylve (Forêt) — dossier `sylvestre`

Style commun : bloc de la fiche Brasier, Nation = Sylve (forêt enchantée, pierre blonde, mousse, feuillages verts et dorés).

### Accessoires de salle — `prompts_sprites/decors_wk/sylvestre_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 arbre intérieur dans un grand bac de pierre [1×1] ; 15 autel de racines entrelacées [1×1] ; 16 nid de champignons lumineux [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sylvestre_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/sylvestre_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 arbre colossal aux racines apparentes [1×1] ; 15 cercle de champignons géants [1×1] ; 16 ruche sauvage géante dans un tronc [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sylvestre_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Terres de Cendre (Brasier) — dossier `brasier`

Style commun : bloc de [brasier.md](brasier.md).

### Accessoires de salle — `prompts_sprites/decors_wk/brasier_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 forge de fer avec enclume rougeoyante [1×1] ; 15 chaudron de lave bouillonnante [1×1] ; 16 statue de salamandre de basalte [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/brasier_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 cheminée de lave qui fume [1×1] ; 15 rocher de basalte fendu par la lave [1×1] ; 16 crâne de dragon à demi enterré [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brasier_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Marais des Brumes (Brumes) — dossier `brumes`

Style commun : bloc de [brumes.md](brumes.md).

### Accessoires de salle — `prompts_sprites/decors_wk/brumes_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 bassin d'eau verte couvert de lentilles [1×1] ; 15 chaudron de sorcière fumant [1×1] ; 16 totem de bois de mangrove [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/brumes_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 mare aux roseaux et nénuphars [1×1] ; 15 palétuvier sur ses racines-échasses [1×1] ; 16 cabane sur pilotis [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/brumes_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Hauts Pics du Givre (Montagne) — dossier `cimes`

Style commun : bloc de [cimes.md](cimes.md).

### Accessoires de salle — `prompts_sprites/decors_wk/cimes_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 cheminée de pierre avec feu [1×1] ; 15 trophée de mammouth (défenses et crâne) [1×1] ; 16 coffre pris dans la glace [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/cimes_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 pic de glace bleuté [1×1] ; 15 sapin enneigé [1×1] ; 16 cairn de pierres couvert de neige [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cimes_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Plateau des Vents (Vents) — dossier `vents`

Style commun : bloc de [vents.md](vents.md).

### Accessoires de salle — `prompts_sprites/decors_wk/vents_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 grande girouette de cuivre [1×1] ; 15 harpe éolienne [1×1] ; 16 voile tendue sur un mât [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/vents_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/vents_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 moulin à vent [1×1] ; 15 rocher flottant retenu par des chaînes [1×1] ; 16 arche de pierre sculptée par le vent [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/vents_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Nécropole d'Ombre (Ombres) — dossier `ombres`

Style commun : bloc de [ombres.md](ombres.md).

### Accessoires de salle — `prompts_sprites/decors_wk/ombres_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 candélabre aux flammes spectrales vertes [1×1] ; 15 cercueil ouvert [1×1] ; 16 miroir hanté dans un cadre noir [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/ombres_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/ombres_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 pierre tombale penchée [1×1] ; 15 arbre noir aux feux follets [1×1] ; 16 mausolée en ruine [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/ombres_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Dunes Perdues (Désert) — dossier `sables`

Style commun : bloc de [sables.md](sables.md).

### Accessoires de salle — `prompts_sprites/decors_wk/sables_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 grande jarre débordant d'or [1×1] ; 15 sarcophage peint doré [1×1] ; 16 brûle-encens fumant [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/sables_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 palmier [1×1] ; 15 obélisque gravé [1×1] ; 16 dune avec squelette de bête géante [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/sables_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Côtes des Marées (Marées) — dossier `marees`

Style commun : bloc de [marees.md](marees.md).

### Accessoires de salle — `prompts_sprites/decors_wk/marees_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 aquarium de corail [1×1] ; 15 ancre géante [1×1] ; 16 coffre de pirate [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/marees_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/marees_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 rocher de corail rose [1×1] ; 15 épave de barque échouée [1×1] ; 16 petit phare de pierre [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/marees_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Caverne de Cristal (Cristaux) — dossier `cristaux`

Style commun : bloc de [cristaux.md](cristaux.md).

### Accessoires de salle — `prompts_sprites/decors_wk/cristaux_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 géode ouverte aux cristaux violets [1×1] ; 15 lampe à cristal lumineux [1×1] ; 16 trône taillé dans le cristal [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cristaux_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/cristaux_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 amas de cristaux géants [1×1] ; 15 champignon cristallin lumineux [1×1] ; 16 arche de quartz [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/cristaux_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>


## Ateliers des Rouages (Rouages) — dossier `rouages`

Style commun : bloc de [rouages.md](rouages.md).

### Accessoires de salle — `prompts_sprites/decors_wk/rouages_salles.png`

```
Objets d'INTÉRIEUR d'un château ou d'un donjon de la Nation, posés au sol, prêts à être rangés le long d'un mur.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 trône de seigneur sur une estrade [1×1] ; 2 autel cérémoniel avec bougies [1×1] ; 3 râtelier d'armes (épées, lances, boucliers) [1×1] ; 4 armure complète sur un socle [1×1] ; 5 brasero sur pied, flammes vives [1×1] ; 6 coffre au trésor cerclé de fer, entrouvert, pièces d'or [1×1] ; 7 sarcophage de pierre au couvercle sculpté [1×2] ; 8 cage de fer suspendue à un portique de bois [1×1] ; 9 tas de crânes et d'ossements [1×1] ; 10 bibliothèque de bois chargée de grimoires [1×1] ; 11 table de banquet avec chandeliers et plats [2×1] ; 12 pile de tonneaux, caisses et sacs de réserve [1×1] ; 13 éboulis de pierres taillées tombées du plafond [1×1] ; 14 machine à vapeur aux tuyaux de cuivre [1×1] ; 15 établi d'horloger [1×1] ; 16 automate de laiton inactif [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/rouages_salles.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `sal_trone`, 2 `sal_autel`, 3 `sal_ratelier`, 4 `sal_armure`, 5 `sal_brasero`, 6 `sal_coffre`, 7 `sal_sarcophage`, 8 `sal_cage`, 9 `sal_cranes`, 10 `sal_bibliotheque`, 11 `sal_banquet`, 12 `sal_reserve`, 13 `sal_eboulis`, 14 `sal_nation_1`, 15 `sal_nation_2`, 16 `sal_nation_3`

</details>

### Abords du donjon — `prompts_sprites/decors_wk/rouages_abords.png`

```
Objets d'EXTÉRIEUR autour de l'entrée d'un donjon de la Nation, posés au sol, vus d'assez loin.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille régulière 4 × 4
(cases de 512 px), UN SEUL objet par case, centré, occupant 70 à 80 % de la hauteur de sa case, au moins
40 px de blanc entre l'objet et le bord de sa case : rien ne déborde sur une autre case. AUCUNE plaque de sol,
de dallage, d'herbe ou de sable sous les objets : le pied repose directement sur le blanc. Aucune ombre portée
sur le fond. Pas de texte, pas de cadre, pas de ligne de grille dessinée.
Ordre exact ligne par ligne, de gauche à droite.
L'emprise au sol entre crochets est en cases isométriques (1 case = 1 dalle de sol) : dessine la base de
chaque objet avec cette largeur.

1 gros rocher [2×2] ; 2 bloc rocheux couvert de mousse [1×1] ; 3 tour de guet en ruine [2×2] ; 4 pan de muraille écroulé [2×1] ; 5 colonne brisée couchée à côté de son socle [1×1] ; 6 menhir gravé de runes [1×1] ; 7 souche géante [1×1] ; 8 arbre mort aux branches tordues [1×1] ; 9 petit tas de gravats et de pierres [1×1] ; 10 tente de garde avec fanion [1×1] ; 11 feu de camp entouré de pierres [1×1] ; 12 statue de gardien érodée [1×1] ; 13 portique de pierre en ruine [2×1] ; 14 grand engrenage dressé [1×1] ; 15 cheminée d'usine fumante [1×1] ; 16 chaudière à vapeur rivetée [1×1].

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/decors_wk/rouages_abords.png
```

<details><summary>Noms de fichiers produits par la découpe</summary>

1 `ab_rocher`, 2 `ab_bloc`, 3 `ab_tour_ruine`, 4 `ab_muraille`, 5 `ab_colonne`, 6 `ab_menhir`, 7 `ab_souche`, 8 `ab_arbre_mort`, 9 `ab_gravats`, 10 `ab_tente`, 11 `ab_feu`, 12 `ab_statue`, 13 `ab_portique`, 14 `ab_nation_1`, 15 `ab_nation_2`, 16 `ab_nation_3`

</details>
