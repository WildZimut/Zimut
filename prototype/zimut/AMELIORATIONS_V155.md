# V155 — P7, troisième lot : intérieurs visitables et poses de travail

Phase P7 « Villages, bâtiments et PNJ vivants » — troisième lot, en mode Aventure ISO.
Les villages s'ouvrent maintenant : certaines bâtisses se visitent de l'intérieur, et les artisans
travaillent sous les yeux du héros avec leur pose animée, dessinée par l'archive de pré-intégration.

## 1. Intérieurs visitables (`scripts/adventure_iso/AdvIsoInterior.gd`)

Nouveau moteur, statique et sans rendu (testé headless) : il repère les bâtisses à intérieur avec
le même tirage déterministe que la passe de dessin (famille « building », rang → image), propose au
plus une bâtisse par intérieur et par village, et un seuil praticable collé à la bâtisse (la case
libre la plus proche du lieu). La scène valide le seuil avec sa marche fine — le moteur propose,
la scène dispose.

- **La forge** (`interior_01`) : bâtisses `forge` et `art_forge`. Points d'intérêt : le fourneau,
  l'enclume, le coffre.
- **L'herboristerie** (`interior_00`) : bâtisses `echoppe`, `art_boutique`, `art_alchimiste`,
  `atelier_alchimiste`. Points d'intérêt : le chaudron, les fioles, l'herbier.

## 2. La visite (P7.2, dans `AdventureIso.gd`)

- Toucher une bâtisse à intérieur amène le héros à son seuil (une enseigne y est dessinée) ; la
  pièce s'ouvre à l'arrivée, comme un dialogue — abandon silencieux si le héros vaille ailleurs
  en route.
- La pièce s'affiche en fond opaque avec ses points d'intérêt posés dans l'image : chacun réagit au
  toucher par une réplique. Un bouton « QUITTER » referme. Aucun état de jeu n'est modifié ; les
  services des artisans s'y grefferont ensuite.

## 3. Poses de travail (P7.3, dans `AdvIsoVillagerLife.gd` et `AdventureIso.gd`)

- Les artisans (forgeron, herboriste, pêcheur) gagnent leur pose animée : 4 images en boucle au
  poste (6 im/s, une boucle ≈ 0,667 s), reprises des planches `work/` de l'archive, copiées dans
  `assets/sprites/villagers/` par le workflow d'intégration.
- À l'arrivée au poste, la pose apparaît en fondu (0,25 s) pendant que le sprite de l'habitant
  s'efface, et l'inverse en repartant : plus de saccade. Le vieux balancement reste le repli pour
  les métiers sans pose dessinée (cultivateur, garde) et si une planche manque au build.

## Tests

- `test_p7_poses` (inscrit à la CI) : 4 poses existantes, décodables et distinctes pour chacun des
  trois métiers artisans ; liste vide (repli) pour les métiers sans pose et pour un identifiant
  inconnu ; cadence (6 im/s), fondu (0,25 s) et durée de boucle (≈ 0,667 s).
- `test_p7_interieurs` (inscrit à la CI) : sur le terrain réel de la Sylve, détection déterministe,
  seuils libres et praticables collés à leur bâtisse dans le village, au plus une bâtisse par
  intérieur ; images présentes et décodables, points d'intérêt dans l'image avec répliques ; aucun
  proposé sans village ou sans bâtisse recensée.
