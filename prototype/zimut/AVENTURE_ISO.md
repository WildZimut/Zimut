# Aventure « Iso (bêta) » — vue isométrique façon Wakfu

Nouvelle vue du mode Aventure, à côté de la 2D et de la 3D : **Mes Parties → Choisir un mode de jeu → Iso (bêta)**.
Même monde, même sauvegarde, mêmes combats que les autres vues : seule la présentation change.

## Ce que l'on voit

| Élément | Rendu |
|---|---|
| Sol | **sol peint** (shader) à partir des tuiles 2:1 des combats (`assets/sprites/tiles/<biome>_ground_XX.png`) : deux grilles de tuiles décalées et fondues (plus aucun liseré de tuile), sentiers aux bords irréguliers fondus dans l'herbe (terre battue en forêt), ombre de contact au pied des arbres et des lisières, grandes taches de couleur, ombre des nuages qui passe ; vignette douce |
| Décor | les **éléments illustrés de la Nation** (`assets/sprites/decor/<nation>/`, mêmes noms de rôle partout : `arbre`, `rocher`, `buisson`, `herbe`, `maison`, `tour`…) en cartes verticales tournées vers la caméra ; la Forêt mêle la Sylvestre aux sprites de la Sylve ; herbes et fleurs semées ; forêt dense autour de la zone et dans les vides ; **hameaux** autour des lieux (les obstacles les plus proches deviennent maisons, tours, échoppes… sans rien changer au passage ni aux combats) |
| Héros | le **modèle 3D du héros de tête** (`assets/heroes3d/`, clips Idle / Walk), repli sur Zimut |
| PNJ | Aldric, le druide (modèle 3D `druide.glb`), près du départ de la Sylve |
| Monstres | modèles 3D `assets/monstres3d/` (lutin ; yeti en Montagne ; harpie dans les Vents), 1 à 3 par groupe selon l'effectif, étiquette nom · niveau · effectif |
| Lieux, donjons, portes | marqueurs 3D du monde ouvert (inchangés) |
| Caméra | orthographique, lacet 45°, tangage 30° : les tuiles apparaissent exactement comme en combat |

Rendu « peint » partout : sol et décor sans éclairage, personnages avec le shader des combats et de la
cinématique (ombrage calculé, indépendant de l'appareil). Ombres rondes au sol.

## Commandes

| Action | Tactile | PC |
|---|---|---|
| Se déplacer | toucher le sol (chemin de cases calculé) ; stick en bas à gauche | clic gauche ; ZQSD / flèches |
| Aller vers un monstre / le PNJ | le toucher | clic |
| Zoomer | pincer | molette |

Toucher un groupe de monstres : on s'en approche, la fenêtre « Combattre / Plus tard » s'ouvre (comme en 3D).

## Combat façon Wakfu : sur la carte

En acceptant, **le combat se joue sur la carte, à l'endroit de la rencontre** (scène `IsoCombat`, sans passer
par l'écran d'équipe : l'équipe de la partie part au combat, hors héros retenus en Conquête).

- Plateau 10 × 10 découpé dans la carte autour de la rencontre, une case de combat = une tuile de sol (1,5 m).
  Arbres et rochers de la carte deviennent des obstacles, le hors-zone et les vides des cases « void » ; seule la
  plus grande région connexe reste jouable (plateau dégagé si elle fait moins de 40 cases).
- Héros placés du côté du joueur, monstres du côté du groupe rencontré.
- Combattants en **modèles 3D** (héros, boss, monstres de biome) avec leurs clips (marche, attaque, sort, coup
  reçu, mort) ; invocations et ennemis sans modèle : leur sprite de combat en carte verticale.
- Cases allumées au sol comme dans Wakfu : déplacement (vert), trajet, portée du sort (bleu), cibles valides,
  zone d'effet (orange), menace d'un ennemi (appui long) ; aperçu des dégâts au-dessus des cibles.
- Le décor qui masque un combattant devient ajouré.
- **Mêmes règles, même IA, même HUD, mêmes récompenses** que le combat Tactique : GameManager, TurnManager et
  UIManager sont repris tels quels, seule la vue change (`IsoGridView` remplace `GridManager`). La fenêtre de
  résultat ramène sur la carte iso, au même endroit.

## Fichiers

```
scenes/AdventureIso.tscn
scripts/adventure_iso/
  AdventureIso.gd     # scène : hérite d'AdventureOpen3D (logique, HUD, lieux, portes, sauvegarde) ; monde, caméra,
                      # toucher, monstres et PNJ 3D, grille d'entrée en combat
  AdvIsoWorld.gd      # sol (atlas de tuiles, une seule maille) et décor (une MultiMesh par image), ombres rondes
  AdvIsoExplorer.gd   # hérite d'Adv3DExplorer : caméra orthographique fixe, zoom, suivi de chemin (go_to)
  AdvIsoActor.gd      # modèles 3D : héros/PNJ (Hero3D.MODELS + clips), monstres sans squelette (balancement), repli Zimut
  IsoCombat.gd        # combat sur la carte : plateau tiré de la carte, placement, GameManager + UIManager + TurnManager
  IsoGridView.gd      # vue du combat (remplace GridManager) : cases au sol, unités 3D, animations des événements
scenes/IsoCombat.tscn         # racine nommée « Main » (GameManager / UIManager / TurnManager cherchent /root/Main/GridManager)
assets/ui/modes/mode_iso.png  # vignette du bouton de mode
tests/test_adventure_iso.gd   # headless : routage, monde, modèles, chemin, grille, lancement du combat
tests/test_iso_combat.gd      # headless : combat sur la carte complet (plateau, placement, modèles, auto → résultat)
tests/shot_adventure_iso.gd   # captures de la carte (xvfb)
tests/shot_iso_combat.gd      # captures du combat sur la carte (xvfb)
```

Branchements : `GameSettings.ADVENTURE_SCENES["iso"]`, bouton dans `SaveSlotsUI`, retour direct depuis l'écran
d'équipe (`TeamSelectionUI._adventure_world_back`), temps de jeu compté dans le bucket « openworld » (`PlayTimer`),
voile de chargement (`SceneVeil`), nom de scène (`ProgressionManager`).

## Commandes de test

```bash
godot --headless --path . -s tests/test_adventure_iso.gd
godot --headless --path . -s tests/test_iso_combat.gd
xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --resolution 1920x864 \
  --path . -s tests/shot_adventure_iso.gd -- /tmp/iso
xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --resolution 1280x720 \
  --path . -s tests/shot_iso_nations.gd -- /tmp/iso        # une zone par biome
# … shot_iso_contraste.gd (exploration puis combat), shot_iso_passages.gd (portes et sentiers entre Nations)
```

## Éléments de décor des Nations

| Biome | Dossier | Biome | Dossier |
|---|---|---|---|
| Forêt | `sylvestre` (+ `sylve`) | Ombres | `ombres` |
| Brasier | `brasier` | Désert | `sables` |
| Brumes | `brumes` | Marées | `marees` |
| Montagne | `cimes` | Cristaux | `cristaux` |
| Vents | `vents` | Rouages | `rouages` |

Les éléments sont redécoupés depuis les planches `prompts_sprites/elements/<nation>.png` par
`tools/decor_nations.py` (renommage par rôle, fond uni de la planche retiré, reflets clairs gardés opaques, halos
lumineux en fondu). Les planches ne sont pas copiées dans le jeu ; les PNG sont importés en WebP avec perte
(≈ 20 Mo → 4 Mo dans l'APK). Familles → rôles : `AdvIsoWorld.NATION_FAMILY`, largeurs : `ROLE_WIDTH`.

### Planches « végétation » et « sol » (`prompts_sprites/decors/<nation>_vegetation.png`, `<nation>_sol.png`)

Découpées par `tools/decor_planches.py` (grille 5 × 5 et 4 × 4 sur fond blanc) :

- **végétation** → `decor/<nation>/` : `arbre_3`…`arbre_6`, `sapin`, `sapin_2`, `saule`, `arbre_ancien`,
  `buisson_2`…`buisson_4`, `haie`, `ble`, `soja`, `mais`, `potager`, `meule`, `cloture`, `epouvantail`, `herbe_2`,
  `herbe_3`, `fougeres`, `fleurs_champs`, `rocher_mousse`, `souche_champignons`. Elles enrichissent les familles
  (arbres, sapins, buissons, herbes…) et ajoutent la famille **champs** : autour de chaque hameau, quelques
  obstacles deviennent champs de blé, potager, meule, clôture, épouvantail (toujours des obstacles).
- **sol** → `decor/<nation>/sol/` : la face du losange est dépliée en carré (vue de dessus), bords fondus. Taches
  posées à plat sur le sol peint (`AdvIsoWorld.build_decals`) : herbes, trèfles, mousse, pâquerettes… dans les prés,
  terre, cailloux, pavés sur les sentiers, racines au pied des obstacles, sillons à côté des champs.

Les 10 Nations sont intégrées (`python3 tools/decor_planches.py [nation…]`). Quand le générateur a sauté ou
permuté des objets, l'ordre réel de la planche est noté dans `VEG_ORDER` (Cimes, Ombres). Les Terres de Cendre
restant une île peinte en vue Iso, les éléments du Brasier n'y apparaissent pas encore.

## Contraste du combat (façon Wakfu)

Pendant un combat sur la carte (et dès que les cases s'allument), le plateau 10 × 10 ressort :

- hors du plateau, sol, décor et île peinte s'assombrissent et se désaturent (bord doux) ;
- toute partie d'un grand élément (arbre, maison, calque de l'île peinte) qui, vue de la caméra, recouvre le
  plateau s'ajoure ; les herbes et fleurs restent pleines.

Paramètres globaux de shader `iso_arena` (plateau en mètres) et `iso_arena_on` (0 → 1 en 0,45 s), déclarés dans
`project.godot` et réglés par `AdvIsoWorld.set_arena()` / `set_arena_strength()`.

## Passages entre Nations

- Carte générée (Sylve) : la porte de bord (arche, voile vert ouvert / rouge fermé) a une trouée sans arbres devant
  elle (`GATE_GAP`) ; elle était cachée par la lisière.
- Île peinte (Cendres) : ses sentiers vers une autre Nation (« Sentier de la Sylve », « Portail vers les Brumes »)
  ont une vraie arche et l'étiquette « ➜ <Nation> » ; la carte plein écran les affiche comme « Accès autre carte ».

## Fortifications, marchés et grandes Nations (V542)

- **Cartes de Nation agrandies** : 54 × 36 → **92 × 56** (`ProgressionManager.ADVENTURE_ZONES`) ; POI générés, villages
  (3 → 5 par Nation, plus de maisons et de grands bâtiments), hameaux, portes de bord (`gate_cell`), paliers de donjon
  (ancres remises à l'échelle) et sentiers suivent la nouvelle taille.
- **Planches « fortifications » découpées** par `tools/fort_wk.py` dans `assets/sprites/decor/<nation>_wk/` :
  `fort_01..25` (châteaux, planche 5×5 uniforme), `mur_01..16` (murailles), `levi_01..16` (ponts levis), `mar_01..16` (marchés).
- **Pose** (`AdvIsoWorld`) : un **château** au lieu le plus éloigné du départ (donjon de la Nation), cerné de
  **murailles** sur les obstacles du pourtour ; un **pont-levis** devant chaque **portail** inter-Nations ;
  quelques **étals de marché** autour de chaque centre de village.

## Limites connues (bêta)

- Le combat sur la carte recharge la scène (même cadrage, même décor) ; HUD du combat Tactique.
- Décor des Nations : un seul visuel par rôle (une herbe, une fleur…) — la variété vient des tailles et des miroirs.
- Un seul modèle de monstre par biome, quel que soit le nom du groupe.
- HUD repris du monde ouvert 3D (la maquette prévoit des panneaux sombres bordés d'or).
- Non mesuré sur téléphone. Coût attendu modeste : sol en une maille, ≈ 4 000 sprites de décor en ~29 appels de
  dessin, 1 à 3 modèles par groupe de monstres (versions « mobile » des monstres).

Chantiers suivants : `TODO.md`, section « Vue Iso (bêta) ».

## Îles peintes à la main (prototype : Terres de Cendre)

Une Nation peut remplacer sa carte générée par **une île peinte** (illustration isométrique), seulement dans la
vue Iso (`BoardArt.PAINTED_BOARDS`, planche `data/boards/<zone>_peint.json`). Première île : les Terres de Cendre,
d'après `prompts_sprites/biomes/cendres.png`.

- **Sol** : l'illustration détourée (fond blanc transparent), reprojetée sur le sol. La caméra prend l'inclinaison
  de l'illustration (36,87° ici) : vue de la caméra, l'image est exactement celle qui a été peinte, falaises comprises.
- **Passer derrière les bâtiments et les arbres** : chaque élément haut est un calque détouré posé debout à son pied ;
  la profondeur décide qui est devant. Un élément qui cache un personnage s'ajoure.
- **Marche** : masque fin (4 points par mètre) — contour du plateau, eau, emprise au sol de chaque élément ;
  cases de 3 m pour la logique d'Aventure (monstres, lieux, chemins).
- **Lieux** : posés devant les bâtiments peints (forge, dôme, grottes, portail, arche, église…), sans bâtiment 3D.
- **Combat sur la carte** conservé : le plateau 10 × 10 se découpe dans la peinture, à l'endroit le plus dégagé
  autour de la rencontre (`IsoCombat.best_center`) ; les combattants passent derrière les maisons comme en exploration.

### Fabriquer une île

```bash
python3 tools/painted_biome.py tools/painted/brasier_cendres.json --preview /tmp/apercu.png
```

Le fichier de description donne l'échelle, l'inclinaison, le contour du plateau, les zones d'eau, chaque élément
(cadre, pied, largeur d'emprise), le départ et les lieux. L'outil produit `assets/boards/<dossier>/` (sol, calques,
masque de marche) et la planche. Prototype : les calques sont détourés automatiquement (GrabCut) dans l'illustration
complète ; avec un **sol seul** et des **éléments séparés** (même angle, même échelle), il suffira de remplacer le
découpage par ces images.

Tests : `tests/test_iso_peint.gd` ; captures : `tests/shot_iso_peint.gd -- <dossier> [combat]`.

## Lot 4 : plateau libre, monstres, proportions, finition

- **Plateau de combat de forme libre** (`IsoCombat.layout`) : une tache arrondie et irrégulière (rayon ≈ 6,5 cases)
  dans un cadre 16 × 16, rognée par la carte ; bâtiments, arbres et rochers restent des obstacles infranchissables,
  seule la plus grande région d'un seul tenant est jouable (40 à 150 cases). `GameManager.grid_size` remplace la
  constante pour ce combat (le Tactique garde 10 × 10). Le contraste suit la forme exacte (masque par case
  `iso_arena_mask`). Les deux camps démarrent à ≈ 5 m du centre, chacun de son côté.
- **Vrais monstres** : en combat, chaque ennemi ordinaire a son visuel de Nation (sprite de combat) ; les boss
  gardent leur modèle 3D. Sur la carte, les groupes montrent les monstres de la Nation (le premier nommé, puis ses
  compagnons). Plus jamais Zimut en remplacement.
- **Proportions** : héros 1,85 m (≈ ½ maison, ≈ ⅖ arbre), monstres 1,45 m (élites 1,85), bâtiments agrandis
  d'environ 15 % ; zoom par défaut resserré (13,5 m).
- **Finition** : contour encré autour des éléments de décor, volume (haut doré, pied plus sombre), lumière et
  étalonnage chauds (ombres légèrement bleutées), sol plus net. L'île peinte n'est pas retouchée.
- **Carte** : le joueur est une épingle avec le visage du héros (plus de flèche jaune).
- **Île peinte** : « Sentier de la Sylve » fait voyager (bouton « ➜ Vers … ») et l'on arrive devant la porte est de
  la Sylve ; « Portail vers les Brumes » reste fermé tant que la Nation n'est pas terminée.

## Sol « façon Wakfu » (Sylve)

- Planche `prompts_sprites/sols/sylvestre_tuiles.*` (grille 4 × 4) découpée par `tools/sol_tuiles.py` : face
  supérieure de chaque tuile ramenée au losange 2:1 des combats (256 × 128), variantes d'une même famille
  harmonisées (pas de damier). Tuiles : `assets/sprites/tiles/sylvestre_wk_*.png`.
- `AdvIsoWorld.TILESET_WK` : 6 herbes + 3 pavés pour la Forêt. Le sol passe en mode **net** : une tuile par
  case de combat, sans fondu ni grain, sentiers en pavés posés tuile par tuile (bord franc), ombre de contact
  discrète ; seulement des taches claires (pâquerettes, trèfles) sur l'herbe.
- Ambiance plus claire et plus chaude partout : luminosité +5 %, contraste neutre, ombres relevées, vignette
  très légère. Grille de combat en traits sombres sur ce sol clair.
- Les autres Nations s'ajoutent avec une planche `<nation>_tuiles.png` et une entrée dans `TILESET_WK`.

## Décor « façon Wakfu » (Sylve)

- Planches `prompts_sprites/decors_wk/sylvestre_vegetation.*` et `sylvestre_elements.*` (grilles 5 × 5) découpées
  par `tools/decor_wk.py` → `assets/sprites/decor/sylve_wk/` (mêmes noms de rôle que les autres Nations, plus
  `maison_2` et `caisses`). Planches reçues en petit format : éléments agrandis ×2 avec accentuation douce.
- La Forêt n'utilise plus que ce décor dessiné (plus de mélange avec les sprites peints de la Sylve) ; contour
  du shader réduit (les images sont déjà encrées) ; pas de taches de sol peintes sur ce sol net.
- Planches à déposer en fichier image (pas en texte ni en base64 : l'envoi par le connecteur les abîme).
- Héros : pieds recalés sur le sol une fois l'animation lancée (l'AABB des maillages à squelette est celle de la
  pose de liaison ; certains héros avaient les jambes sous terre).

## Planches v3 de la Sylve : village, grands bâtiments, sites, donjons

- `tools/decor_wk.py` lit toutes les planches `prompts_sprites/decors_wk/sylvestre_*` présentes (végétation_v3
  et village prioritaires sur les premières, grands_batiments, sites, donjons 4 × 4) → `decor/sylve_wk/`.
  Plaques de sable retirées sous la végétation ; pierre rose saumon ramenée au beige-gris (sites, pont,
  escalier, arche, mausolée). Les grands bâtiments gardent leur **parvis**.
- **Grands bâtiments** (église, auberge, moulin, bibliothèque, manoir…) : un par lieu quand un bloc de 2 × 2
  obstacles existe à moins de 5 cases (jamais devant le marqueur) ; la carte (7,9 m) a son pied à l'angle
  avant du bloc, les 3 autres cases n'ont pas de décor. Passage et combats inchangés (toujours des obstacles).
- **Sites** (cimetière, carrière, cercle de pierres, campement, ruines, cascade…) : jusqu'à 5 blocs 2 × 2 en
  lisière (hors zone, sans effet sur le jeu) ou dans les massifs, espacés ; plus 5 petits sites (tombe, crypte,
  mine, source, autel) sur des obstacles isolés.
- **Entrées de donjon** : chaque donjon prend une entrée dessinée (choix stable d'après sa case), la forteresse
  pour le donjon final de la Nation, la version fermée (grille, chaînes, sceau) tant qu'il est verrouillé.
  L'étiquette du marqueur reste. Nations sans planche : marqueur 3D habituel.
- Capture : `tests/shot_iso_lieux.gd` (grand bâtiment, site, donjon).

## Les 10 Nations façon Wakfu

- Planches Mistral des 9 autres Nations découpées (`tools/sol_tuiles.py <nation>`, `tools/decor_wk.py <nation>`) :
  `assets/sprites/decor/<nation>_wk/*.webp` (WebP : ≈ 4 Mo par Nation dans le dépôt au lieu de 20) et
  `assets/sprites/tiles/<nation>_wk_*.png`. Le jeu les prend automatiquement (`nation_dir`, `tileset_wk`).
- Découpe robuste : ordre de lecture réel des objets (rangées décalées, objets en trop en fin de planche,
  colonnes soudées par les parvis, étiquettes « [2×2] » et traits de grille effacés), grille régulière en repli ;
  plaques grises retirées sous la végétation des Ombres, losanges au trait fin retirés (Ombres, Marées).
- Tuiles : dégradé interne aplati (plus de rayures une fois répétées), bord sombre rogné, variantes harmonisées.
- **Sol en zones** : les variantes d'une Nation forment des plaques (bruit lent) au lieu d'un damier, avec des
  tuiles fleuries en touches rares. **Mélanges entre Nations** (`TILESET_WK`) : herbe fleurie des Rouages dans la
  Sylve, herbe de la Sylve dans les Rouages, sable des Dunes sur les Côtes des Marées, terre des Marées dans le
  Désert, herbes sèches dans le Brasier…
- **Terres de Cendre** : carte dessinée façon Wakfu par défaut, comme les autres Nations ; le bouton « 🎨 Île
  peinte » de la vue Iso rebascule sur l'île peinte (clé de sauvegarde `iso_peint`), « 🗺 Carte dessinée » revient.
- Absents des planches : l'école de magie des Ombres (la famille pioche dans les autres grands bâtiments).

## Lot 2 : bâtiments et vie de village

- Planches `prompts_sprites/batiments/<nation>_{habitations,artisans,places,eau,accessoires}.png` découpées par
  `tools/batiments_wk.py <nation>` (rôles lus dans `prompts_sprites/mistral/batiments/generer.py`) vers
  `<nation>_wk/` avec les préfixes `hab_`, `art_`, `pl_`, `eau_`, `acc_`. Intégrés : Sylve et Brasier (v2).
- Hameaux : maisons, artisans et commerces mêlés aux anciennes bâtisses (`building`), petits monuments
  (`prop`), **deux** grands bâtiments par lieu (`GRAND_PER_POI`) dont taverne, fontaine de place, moulin à eau,
  maison bourgeoise… ; un petit objet de village (`acc`) au pied de la plupart des bâtisses.
- Les éléments « eau » (ponts, pontons, bateaux) sont découpés mais pas encore posés (pas d'eau dans les zones).

## Rivières, lacs et ponts

- `AdventureTerrain.voids_of` : la faille et l'étang des îles deviennent de l'eau, et une rivière de 2 cases
  part d'un bord du fond (nord ou ouest), serpente puis se jette dans un lac (`_river`, 16 tracés essayés, on
  garde celui qui frôle le moins de lieux). Les cases d'eau sont des « vides » de valeur `"eau"` (infranchissables) ;
  les ponts (`bridges_of`, `t["bridges"]`) sont des trouées franchissables sur les tronçons droits, sans
  obstacle sur le pont ni à ses têtes. Pas de rivière sur le Plateau des Vents (`NO_RIVER`).
- Vue Iso : nappe d'eau (`_build_water`, `WATER_SHADER`) avec berge, écume et reflets, couleurs par Nation
  (`WATER_COLORS` : lave en Brasier, eau spectrale aux Ombres, glacée en Montagne…), l'eau passe sous les ponts ;
  ponts des planches « eau » orientés selon la traversée, roseaux et rochers sur les rives, une barque sur le lac.
- Vue 3D classique : la rivière apparaît comme les autres cases hors île (ravin).
- `tests/shot_iso_lieux.gd -- <dossier> <zone> pont,lac` : captures d'un pont et du lac.

## Vie de village (lot 2, suite)

- **Rives** : ponton et barque sur la rive du lac la plus proche d'un sentier, quai et navire quand un lieu est
  proche, et jusqu'à `RIVE_MAX` ouvrages (lavoir, cabane de pêcheur, séchoir, phare, moulin à eau, pilotis) à la
  place d'arbres au bord de l'eau. Familles orientées « nom:x|y » (pont, ponton, quai, rempart).
- **Portes de ville** : la porte fortifiée de la Nation juste derrière chaque passage, un pan de rempart de chaque côté.
- **Fête foraine** (`fete_wk/`, planche commune, `tools/batiments_wk.py fete`) : environ une zone sur trois, à la place
  du premier site ; chapiteau, manège ou grande roue et petits stands, clairière dégagée devant.
- **Obstacles bas** : les obstacles isolés à moins de `LOWOBS_RADIUS` cases d'un lieu deviennent caisses, tonneaux,
  charrettes, clôtures… (les combats s'y jouent : on voit mieux les combattants).
- **Places** : autour des lieux entourés de bâtisses, lampadaire, bancs, jardinières, fontaine murale, fanions.

## Proportions et villages

- **Proportions** : personnages de la vue Iso à 85 % (`AdvIsoActor.ISO_ACTOR_SCALE`), bâtiments agrandis et petits
  objets réduits par famille (`FAMILY_SCALE`) : les portes dépassent le héros, tonneaux et barques à sa mesure ;
  deux bâtisses d'un hameau ne se touchent plus.
- **Villages** (`AdventureTerrain`, cartes ≥ 30 cases de large) : 3 lieux bien répartis par zone deviennent des
  villages (`t["villages"]`) — jusqu'à 12 maisons espacées et 3 blocs 2 × 2 autour d'une place libre, rues
  laissées libres ; la vue Iso y met jusqu'à 14 bâtisses, 3 grands bâtiments et une place plus garnie. Les autres
  lieux gardent un petit hameau.

## Déplacement au toucher et combats dynamiques

- **Toucher l'écran** : le héros va jusqu'au centre de la tuile touchée (tuile de sol de 1,5 m = case de combat)
  et s'y arrête pile (`AdvIsoExplorer.tile_center`, `FINAL_DIST`) ; avant, le dernier pas ralenti finissait
  ~0,35 m avant. Test : `tests/test_iso_tap.gd`.
- **Combat sur la carte : règles dynamiques** (`GameManager.dynamic_rules`, activées par IsoCombat seulement ;
  le combat Tactique ne change pas) :
  - placement : chaque camp réparti au hasard dans sa moitié du plateau, jamais deux héros collés, face à l'adversaire ;
  - **tacle** : quitter une case au contact d'ennemis coûte +1 PM par ennemi (2 au plus) ; l'aperçu de
    déplacement et l'IA en tiennent compte ;
  - **zones préparées** : régulièrement, un monstre marque une zone 3 × 3 (5 × 5 pour un boss) sur le groupe de
    héros le plus serré ; elle frappe au début de son prochain tour (×1,35 sa force) — il faut en sortir ;
  - monstres plus mobiles (+1 PM), l'IA évite les zones adverses, cherche le dos de sa cible (dégâts de dos
    existants) et évite de s'agglutiner.

## Combat sur la carte (suite) : placement, monstres variés, difficulté

- **Placement** : chaque combattant, héros comme monstres, est tiré au hasard n'importe où sur le plateau (jamais
  collé à un autre), tourné vers l'adversaire le plus proche.
- **Phase de placement** (avant le premier tour, sauf mode auto et tests sans écran) : cases de départ bleues
  tirées au hasard (`ALT_STARTS` par héros) ; toucher un héros puis une case bleue l'y déplace ; « 🎲 Relancer »
  retire tout au hasard, « ⚔ Prêt ! » lance le combat (`IsoCombat.placement_ready`).
- **Monstres variés** (`Combat.enemy_spells`, tous modes) : Gobelin = lasso (attire), potion (soigne un allié) ;
  Squelette = coup d'épaule (repousse) puis tir ; Troll = onde de choc en zone (étourdit) ; Loup = +2 PM sur la carte.
- **Difficulté sur la carte** : un monstre de plus dans les groupes de moins de 4, monstres +20 % PV.

## Déplacement au toucher (suite) et décor bloquant

- **Trajet qui s'arrêtait au hasard** : la consigne du trajet passait par `stick_input`, que le pas physique suivant
  prenait pour le stick du joueur (deux pas physiques dans une même image, fréquent sur téléphone) → trajet annulé.
  Le trajet garde maintenant sa propre consigne (`_auto_stick`).
- Les cases des lieux (bâtiment au fond de la case) sont contournées par le chemin ; le héros glisse autour des
  obstacles ronds (`_try_move` à 30° près) et abandonne un trajet bloqué après 1,2 s au lieu de piétiner ; le cercle
  du toucher montre le vrai point d'arrivée ; passer près du PNJ n'interrompt plus le trajet.
- **Décor bloquant** (vue Iso) : une case d'obstacle bloque entièrement (`solid_cells`), et les objets solides posés
  sur des cases praticables — rochers, souches, troncs, buissons, tonneaux, bancs, stands — bloquent aussi
  (`t["decor_solids"]`, poussés vers un coin de la case pour laisser les passages) ; en combat, la case qu'ils
  occupent devient un obstacle. Les bords de sentier n'ont plus que de l'herbe et des fleurs.

## Ancrage du décor, rivières, portes et PNJ à quêtes

- **Bâtiments qui flottaient** : le pied des cartes des bâtiments 1×1 était au centre de la case, donc dessiné une
  demi-case trop au fond ; il est maintenant au coin avant de l'empreinte (`FOOT_FAMS`, `FOOT_K`), avec une ombre
  au sol de la taille de l'empreinte. Les ponts sont tournés en travers de la rivière (`BRIDGE_FLIP_X`) et
  décalés sur leur tablier ; le masque d'eau ne déborde plus sur les berges (agrandi d'abord sans lissage), si bien
  qu'on ne « traverse » plus visuellement l'eau ou la lave ailleurs que sur un pont.
- **Portes entre Nations** : après une porte, la sauvegarde réécrivait la position de la carte quittée par-dessus
  l'arrivée → on réapparaissait à côté de la porte suivante. Corrigé (`explorer = null` avant `_persist`) ;
  test `test_iso_gate_arrivee`.
- **PNJ et quêtes** (`Quests.gd`, logique pure ; état `adv["quests"]`) : un habitant par village (3 par carte, noms et
  villages par Nation, modèles 3D variés) + Aldric près de l'arrivée dans la Sylve. Chaque PNJ a une chaîne de 3
  quêtes : **chasse** (groupes vaincus sur la carte, comptés à la victoire par `ProgressionManager`), **lieux**
  (lieux explorés en plus), **trouvailles** (ramassées en plus), **message** (aller parler à un autre PNJ).
  Marques au-dessus des PNJ : `!` quête à prendre, `?` à rendre / message à recevoir, `…` en cours. Suivi des
  quêtes sous le bandeau de zone ; récompense or + XP selon le niveau de la carte. Les PNJ se placent près du centre
  du village, sur une case dégagée et pas cachée derrière un bâtiment. Test `test_quetes`.
- Pistes : quêtes de donjon et d'élite, objets de quête, PNJ qui marchent, journal de quêtes, dialogues à choix.

## Lot Mistral « ponts, portails, relief »

- `tools/ponts_portails_wk.py` découpe `prompts_sprites/ponts|portails|elevation` vers `assets/sprites/decor/<nation>_wk/`
  (`eau_pont_bois|pierre`, `eau_passerelle`, `portail_1..4`, `rel_chute|eboulis|aiguille|arche`).
- **Ponts** : tous dessinés en « \ » (iso 2:1). Taille réglée pour que le tablier couvre 3 cases le long de la
  traversée (`BRIDGE_LEN`), pied calculé pour que le centre du tablier tombe au milieu du passage (`sprite_axis`,
  `ground_shift`), miroir pour une traversée le long de z. Sur un pont on ne marche que sur le tablier
  (`t["bridge_lanes"]`, demi-largeur `BRIDGE_LANE_HALF`), le héros y monte (`bridge_lift`) et passe devant l'image
  du pont (`AdvIsoActor.set_on_bridge`). Test `test_iso_ponts` (traversée d'une berge à l'autre, pas d'eau à côté).
- **Portails entre Nations** : le portail de la Nation de destination, planté sur la case de passage, en travers
  du chemin (miroir pour les portes est/ouest), avec le nom de la destination (🔒 si fermée). Plus de porte de
  ville ni de remparts autour (`_make_gate_node`, `portal_for`, `PORTAL_PICK`).
- **Relief** (premier pas) : éboulis, aiguilles rocheuses et arches parmi les rochers et ruines (bloquants), chute
  d'eau / de lave là où la rivière sort du bord de la carte. Les plateaux praticables avec escaliers (vraie
  élévation) demandent des hauteurs par case : prochain chantier.

## PNJ dessinés (planches Mistral)

- `tools/pnj_wk.py` découpe `prompts_sprites/pnj/<nation>.png` (personnages de face sur fond uni, grille variable)
  vers `assets/sprites/npc/<nation>/pnj_NN.webp` (détourés, 256 px de haut ; `DROP` écarte les objets isolés).
- Les habitants donneurs de quêtes sont ces PNJ dessinés (Aldric reste le druide 3D). Chaque village a aussi
  4 figurants (`_spawn_villagers`) qui flânent autour de la place, ne bloquent pas le passage et lancent une phrase
  quand le héros passe près d'eux (`VILLAGER_LINES`) ; le mouton de chaque planche (`NPC_SHEEP`) fait « Bêêê ! ».

## Relief, passages, combat plus lisible et plus « flashy »

- **Relief (falaises)** : blocs de falaise de chaque Nation (`rel_bloc_1..4`, planche « elevation ») empilés en
  plateaux : par tronçons, le pourtour de la carte monte d'un étage puis de deux, forêt au sommet
  (`BORDER_CLIFF_PCT`) ; certains massifs d'obstacles intérieurs deviennent des plateaux (`mesa_cells`). Ce sont des
  obstacles : la marche ne change pas. Prochaine étape : plateaux praticables avec escaliers (hauteurs par case).
- **Passages** : arbres et rochers bloquent un cercle de 1,2 m (`VEG_RADIUS`), les bâtiments la case entière
  (`t["solid_full"]`) ; le chemin au toucher passe en diagonale entre deux troncs (`find_path(..., diagonal)`),
  sauf si le passage est encombré (`_diagonals_clear`). Marche plus rapide (`ISO_SPEED` 6,4 m/s).
- **Combat** : les bâtiments qui recouvrent le plateau ne sont plus qu'à peine ajourés ; barrières électriques du
  Couplage dessinées en 3D (arcs crépitants, cases qui palpitent) ; sorts plus vifs : couleur de l'élément, cercle
  sous le lanceur, projectile lumineux avec traînée, gerbe d'étincelles à l'impact, colonne de lumière sur les
  soins, secousse de caméra sur les critiques et les sorts de zone.

## Villages vivants (P7, premier lot)

- **Comportements autonomes (`AdvIsoVillagerLife`)** : chaque figurant reçoit un métier (forgeron,
  herboriste, pêcheur, cultivateur, garde) avec ses répliques, et enchaîne des comportements simples
  mais combinables, à durées variables — flâner, travailler près d'une bâtisse (va-et-vient doux du
  métier), se reposer au bord de l'eau quand la carte en a, marquer une pause, se tourner vers le
  héros qui passe (observation) et discuter avec un voisin (comme avant). Le moteur est statique et
  sans rendu : la scène valide chaque poste avec sa marche fine. Test `test_p7_villages`.
- **Discussions (P7.5)** : toucher un habitant (ou le mouton) amène à une fenêtre de dialogue — un
  prénom, son métier, une réplique, boutons « Discuter » (autre réplique, en bulle au-dessus de lui)
  et « Quitter ». Les accès existants (forge, inventaire, quêtes) ne changent pas ; les services des
  artisans s'y grefferont progressivement.
- **Intégration paysagère (P7.1)** : les bâtisses des villages rejoignent le réseau de sentiers par de
  petits chemins en L (`_village_stubs`, déterministes, îles en tuiles — l'île peinte du Brasier garde
  son illustration), et des lanternes jalonnent les sentiers de chaque village, posées à côté du
  chemin, jamais dessus (`_village_lanterns`, famille « plaza » de la Nation).
- **Optimisation (P7.7, coordonné avec le P1)** : un habitant hors écran n'est plus calculé du tout ;
  au-delà de 20 m du héros, ses comportements sont mis à jour toutes les 0,35 s (0,6 s en qualité
  Économie, qui allège aussi le nombre de figurants par village : 3 au lieu de 4).

Reste à venir sur P7 : les services des artisans dans les intérieurs ouverts (boutique, forge).

## Villages vivants — ambiance sonore (P7.6, deuxième lot)

- **Sources localisées (`AdvIsoVillageSound`)** : chaque village reçoit quelques sources sonores posées
  dans le monde, toutes synthétisées par code (aucun fichier audio, comme `Sfx.gd`) — le brouhaha doux
  du village (boucle continue au centre), le bruit de l'eau au bord de la rivière quand la carte en a
  (boucle), les coups de marteau de la forge (frappes saccadées près d'une bâtisse, avec de vraies
  pauses) et les bêlements du mouton (frappes espacées). Le moteur est statique et sans rendu : il
  propose les sources et le rythme ; la scène crée les `AudioStreamPlayer3D` et valide chaque case
  avec sa marche fine. Test `test_p7_sons`.
- **Audition (P7.7, coordonné avec le P1)** : plein volume à moins de 7 m du héros, plus rien au-delà
  de 26 m — une source hors d'audition est arrêtée (aucun nœud ne joue). Le suivi des sources tourne
  toutes les 0,3 s (0,6 s en Économie) ; le réglage « Sons » coupe tout, et les boucles sont refermées
  sur elles-mêmes (aucune couture qui claque). Toucher le mouton déclenche son bêlement.


## Villages vivants — intérieurs et poses (P7.2, P7.3, troisième lot)

- **Intérieurs visitables (`AdvIsoInterior`)** : certaines bâtisses des villages s'ouvrent sur une
  pièce vue de l'intérieur, dessinée par les images de l'archive de pré-intégration — la forge
  (`interior_01`) et l'herboristerie (`interior_00`). Le moteur est statique et sans rendu : il
  repère les bâtisses avec le même tirage déterministe que la passe de dessin (famille « building »,
  rang → image), propose au plus une bâtisse par intérieur et par village, et un seuil praticable
  collé à la bâtisse (la case libre la plus proche du lieu) ; la scène valide le seuil avec sa marche
  fine, dessine une enseigne au seuil et ouvre la pièce. Test `test_p7_interieurs`.
- **Visite (P7.2)** : toucher la bâtisse amène le héros à son seuil — la pièce s'ouvre à l'arrivée
  (comme un dialogue), fond opaque, points d'intérêt posés dans l'image (le fourneau, l'enclume, le
  chaudron…) qui réagissent au toucher par une réplique, et un bouton « QUITTER ». Aucun état de jeu
  n'est modifié ; les services des artisans s'y grefferont ensuite.
- **Poses de travail (P7.3)** : les artisans (forgeron, herboriste, pêcheur) gagnent leur pose animée
  — 4 images en boucle au poste (6 im/s, une boucle ≈ 0,667 s), reprises des planches `work/` de
  l'archive. À l'arrivée au poste, la pose apparaît en fondu (0,25 s) pendant que le sprite de
  l'habitant s'efface, et l'inverse en repartant (plus de saccade) ; le vieux balancement reste le
  repli pour les métiers sans pose dessinée (cultivateur, garde) et si une planche manque. Test
  `test_p7_poses`.
