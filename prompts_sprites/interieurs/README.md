# Salles intérieures des châteaux et donjons

Planches des **intérieurs** des bâtiments fortifiés, une par Nation et par type de salle : ce sont les
arènes des combats de donjon du mode Aventure. Une case de planche = une salle jouable : le jeu y
découpe le plateau de combat, ses murs restent des obstacles et sa porte devient le portail vers la
salle suivante une fois la salle nettoyée.

| Nation | Planche château | Planche donjon |
|---|---|---|
| Sylve (Forêt) | `sylvestre_salles_chateau.png` | `sylvestre_salles_donjon.png` |
| Terres de Cendre (Brasier) | `brasier_salles_chateau.png` | `brasier_salles_donjon.png` |
| Marais des Brumes (Brumes) | `brumes_salles_chateau.png` | `brumes_salles_donjon.png` |
| Hauts Pics du Givre (Montagne) | `cimes_salles_chateau.png` | `cimes_salles_donjon.png` |
| Plateau des Vents (Vents) | `vents_salles_chateau.png` | `vents_salles_donjon.png` |
| Nécropole d'Ombre (Ombres) | `ombres_salles_chateau.png` | `ombres_salles_donjon.png` |
| Dunes Perdues (Sables) | `sables_salles_chateau.png` | `sables_salles_donjon.png` |
| Côtes des Marées (Marées) | `marees_salles_chateau.png` | `marees_salles_donjon.png` |
| Caverne de Cristal (Cristaux) | `cristaux_salles_chateau.png` | `cristaux_salles_donjon.png` |
| Ateliers des Rouages (Rouages) | `rouages_salles_chateau.png` | `rouages_salles_donjon.png` |

Chaque planche fait 2 × 2 : quatre salles complètes, dans cet ordre (ligne par ligne, de gauche à droite).

| Case | Planche « château » | Planche « donjon » |
|---|---|---|
| 1 | Vestibule d'entrée du château | Crypte sous le château |
| 2 | Galerie des bannières | Oubliettes |
| 3 | Sanctuaire intérieur | Réserve du donjon |
| 4 | Salle du Gardien | Antre du Gardien |

## Pourquoi la géométrie est verrouillée

Le combat se joue **dans** le décor (même principe que les combats d'Aventure sur la carte, où l'aire de
combat est la carte elle-même). Une salle doit donc livrer un plateau utilisable : un losange de sol
libre, deux murs arrière, une porte. Ces trois éléments sont à la même place dans les quatre cases de la
planche, et d'une planche à l'autre — le jeu peut alors poser la même grille, les mêmes héros et les mêmes
monstres sur n'importe quelle salle, sans réglage par image.

Verrou (voir le détail dans chaque fiche) :

| Élément | Place dans la case |
|---|---|
| Losange de sol | coin haut (50 %, 16 %), gauche (5 %, 50 %), droite (95 %, 50 %), bas (50 %, 88 %) |
| Aire jouable vide | ellipse centrale de 60 % × 34 % de la case |
| Murs | les deux bords hauts du losange, hauteur 30 % de la case au-dessus du coin haut |
| Porte (futur portail) | coin haut, largeur 18 %, hauteur 22 %, **fermée et sans lueur** |
| Accessoires | bande de 10 % le long des murs et autour de la porte |

## Pipeline

1. Générer la planche depuis la fiche `<nation>.md` (bloc « Prompt à copier tel quel »), une planche à la fois.
2. Déposer le PNG 2048 × 2048 dans ce dossier, sous le nom exact du tableau ci-dessus.
3. Découper : `python3 tools/planches_salles.py prompts_sprites/interieurs/<fichier>.png`
   → `prototype/zimut/assets/sprites/decor/salles/<dossier de la Nation>/<type>/salle_1..4.png`
   + `salles.json` (dossier du jeu : `sylve_wk`, `cimes_wk`… comme le reste du décor).
4. Contrôler : `python3 tools/planches_salles.py <fichier> --check` (empreinte identique dans les 4 cases,
   aire jouable vide, quatre composantes, aucun pixel au bord).
5. Ne pas retoucher une planche d'une autre Nation : une correction reste ciblée sur une case.

## Règles à rappeler à chaque demande

1. **Une planche à la fois**, avec le style commun en tête et les planches de décor existantes en référence.
2. **Ordre des cases strict** : vestibule/galerie/sanctuaire/salle du Gardien (château) ou
   crypte/oubliettes/réserve/antre (donjon). Les outils nomment les fichiers d'après la position.
3. **Fond blanc pur #FFFFFF**, 40 px de blanc entre les salles et les bords, aucune ombre portée sur le fond.
4. **Aucun personnage, aucun monstre, aucun texte** : le jeu place lui-même les combattants.
5. **Porte fermée** dans toutes les cases : c'est le jeu qui l'allume en portail (image de portail de la
   Nation déjà livrée dans `prompts_sprites/portails/`).

## En jeu, tant que les planches ne sont pas livrées

Les salles existent déjà, construites avec les ouvrages de fortification installés (`AdvIsoRoom.gd` :
sol pavé de la Nation, murs arrière, porte fermée, portail éteint) : les combats de donjon du mode
Aventure se jouent donc dans une salle dès maintenant. Une planche découpée remplacera ensuite le sol et
les murs de sa Nation, sans changement de règle — c'est la géométrie verrouillée ci-dessus qui le permet.

## Régénérer les fiches

```bash
python3 prompts_sprites/interieurs/generer.py
```

Les fiches sont générées : modifier les textes dans `generer.py`, jamais les `.md`.
