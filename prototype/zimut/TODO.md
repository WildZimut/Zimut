# Zimut — chantiers à venir

Liste tenue à jour à chaque version. Les quatre Nations existantes (Sylve, Brasier, Brumes, Cimes) sont
peaufinées avant d'en créer d'autres.

## Rendu

- [ ] **Diorama des Cimes (carte 2D)** : neige sur les pins et les rochers, toits enneigés, bord de plateau
      en pierre avec congères. Demande de relancer la chaîne `tools/diorama` ; le *Stylized Nature MegaKit*
      de Quaternius n'est pas dans le dépôt et doit être fourni (ou versionné).
- [ ] **Cimes 3D** : neige sur les constructions des lieux et des donjons (`Adv3DActors`), stalactites de
      glace sous le bord de l'île, cabanes du kit Kenney *Holiday* (déjà dans `atelier_3d/kenney/holiday`).
- [x] **Sylve, Brasier, Brumes en 3D** : même passe que les Cimes (V143).
- [ ] Mesure de fluidité des quatre Nations sur téléphone après V142 et V143.

## Mode Tactique

- [x] Fond de scène par nation et cases variées pour Sylve, Brasier, Brumes, Cimes (V144).
- [x] Sylve : tuiles redessinées en 3 niveaux (calme / détail / accident) (V150).
- [ ] Décor non bloquant au milieu du plateau, flancs de falaise plus travaillés.
- [ ] Teinte d'ambiance par nation sur les personnages, ombres au sol plus marquées.
- [ ] Fond de scène des six autres nations.

- [x] Aperçu des dégâts sur la cible : fourchette min~max, « KO » / « KO ? » (V152).
- [x] Frise de l'ordre des tours : déjà assurée par la timeline.
- [x] IA tactique : se placer puis frapper, concentrer les attaques, frapper puis reculer, soigneurs en retrait (V152).
- [x] Équilibrage avec l'IA : attaque ennemie relevée en Difficile et en Enfer (V152). À réajuster après retours.
- [ ] Objectifs variés : survivre X tours, protéger un allié, capturer une case. *Idée gardée, pas pour l'instant.*
- [ ] Capture de familiers : prochaine version majeure.

## Mode Aventure

- [ ] Brouillard de découverte dans les vues 3D.
- [ ] Quêtes par Nation, qui mènent d'un donjon au suivant.
- [ ] Capture des familiers (idée Rappelz).
- [ ] Énigmes dans le monde 3D (aujourd'hui : par la carte 2D).

### Vue « Iso (bêta) » façon Wakfu (voir `AVENTURE_ISO.md`)

- [x] Première version : monde isométrique peint, héros/PNJ/monstres en modèles 3D, déplacement au toucher, grille de combat allumée au sol.
- [x] Combat **sur place** façon Wakfu : plateau découpé dans la carte, modèles 3D, mêmes règles / IA / HUD / récompenses.
- [x] Sol peint (tuiles fondues sans liseré, sentiers doux, ombres de contact, nuages, vignette).
- [x] Île peinte jouable (prototype Terres de Cendre) : sol reprojeté, calques pour passer derrière, marche fine, combat sur la peinture.
- [ ] Île des Cendres : remplacer le découpage automatique par le sol seul + éléments séparés (à fournir).
- [ ] Îles peintes des autres Nations (même outil : tools/painted_biome.py).
- [ ] Phase de placement avant le combat (choisir sa case de départ, comme dans Wakfu).
- [ ] Effets de sorts 3D par élément (aujourd'hui : projectile, anneaux, chiffres flottants).
- [ ] HUD aux couleurs de la maquette (panneaux sombres bordés d'or, barre d'actions en bas, quête suivie).
- [x] Décor propre à chaque Nation (éléments `decor/<nation>/` redécoupés des planches, hameaux autour des lieux).
- [x] Planches « végétation » et « sol » de la Sylvestre et du Brasier : champs autour des hameaux, taches de sol.
- [x] Contraste du plateau en combat (décor assombri au-dehors, éléments qui masquent le plateau ajourés).
- [x] Passages entre Nations visibles (trouée devant les portes, arche sur les sentiers de l'île peinte, carte).
- [x] Planches « végétation »/« sol » des 8 autres Nations découpées et intégrées.
- [x] `prompts_sprites/` rangé (biomes, elements, decors, planches, notes).
- [ ] Cendres : utiliser les éléments du Brasier (île peinte aujourd'hui) ; ponts et escaliers posés sur le relief.
- [ ] Monstres 3D par espèce (aujourd'hui : lutin, yeti ou harpie selon le biome, quel que soit le nom du groupe).
- [ ] Équipe visible qui suit le héros (modèles 3D des autres membres).
- [ ] Mesure de fluidité sur téléphone (≈ 4 000 sprites de décor en 29 MultiMesh, 3 modèles 3D par groupe au plus).

## Mode Conquête

Le mode est déjà riche (garnisons, gouverneurs, offensives, généraux, diplomatie, villes à 5 niveaux) :
les idées ci-dessous visent le rythme, le lien avec les autres modes et le confort, pas de nouveaux
systèmes d'économie. Production par ville et défense chiffrée existent déjà (lignes retirées de la liste).

### Jeu

- [x] **Défendre en personne** (V145). Une offensive annoncée peut se jouer en combat Tactique ; le niveau
      des assaillants dépend de la défense de la ville ; le gouverneur peut se battre.
- [ ] **Défense en personne, suite**. Soldats de la garnison présents sur le plateau comme alliés, muraille
      en cases d'obstacle, général en personne (boss) quand il mène l'offensive.
- [x] **Empire vivant** (V146). Offensives pendant l'absence (3 jours de grâce, 2 villes perdues au plus),
      bilan « Pendant votre absence », impôts accumulés, première victoire du jour doublée, offensives
      pendant les autres modes.
- [x] **Notification Android avant une offensive** (V147). Module Notification Scheduler, export Gradle,
      permission demandée au premier rappel utile, réglage pour couper, icônes Zimut. À valider sur téléphone.
- [ ] **Empire vivant, réglages**. Ajuster les valeurs après quelques semaines de jeu réel (délai de
      grâce, rythme, plafond de pertes, fréquence des alertes hors Conquête).
- [x] **Nation complète** (V151). Bannière par Nation (bonus pour tous les héros dans les trois modes, +5 de
      défense à ses villes), suspendue si une ville est perdue.
- [x] **Chapitres de campagne** (V151). Huit étapes récompensées, de « Les premiers pas » à la chute du Roi.
- [ ] **Routes commerciales**. Relier deux villes de spécialités différentes rapporte de l'or à chaque
      victoire ; un raid coupe la route tant que la ville est pillée. Donne un enjeu à la géographie.
- [ ] **Riposte du Roi Squelette**. Après la chute d'un général, une contre-offensive ciblée sur la
      ville la moins défendue, annoncée à l'avance.

### Lien avec les autres modes

- [ ] **Bâtiments utiles ailleurs**. Une ville au niveau Cité ouvre un service dans les autres modes :
      forge à prix réduit, point de voyage rapide en Aventure, entraînement d'un familier.
- [ ] **Généraux croisés en Aventure**. Un général encore en vie patrouille dans la zone d'Aventure de
      sa Nation ; le battre là-bas affaiblit sa forteresse en Conquête.

### Confort

- [x] **Vue d'ensemble de l'empire** (V148). Tableau de toutes les villes, « recruter partout »,
      « améliorer ce qui est payable », « réparer les ruines ».
- [ ] **Pastilles d'action sur la carte**. Marquer les villes où quelque chose est possible ou urgent :
      amélioration payable, garnison vide, ville ruinée.
- [ ] **Bilan après bataille**. Regrouper sur un seul écran ce qui s'est passé (revenus, raid, événement,
      avancée d'une offensive) au lieu de nouvelles dispersées.

### Rendu

- [x] **Écran de ville** (V149). Sol par Nation, rues courbes, chantiers, arbres propres aux Nations.
- [ ] **Carte**. Flèche d'attaque animée vers la cible choisie ; noms de villes masqués au dézoom pour
      alléger.

## Personnages, sorts, forge

- [x] Spécialisation par classe à certains paliers de niveau (V464 : voies de spécialisation, cf. `VOIES.md`).
- [ ] Synergies d'équipe entre éléments ou Nations — **à garder pour le contenu haut niveau** (déc. 2026) : déjà beaucoup à apprendre en début de partie. Pistes : éléments liés aux Nations, synergies entre héros précis, bonus de groupe selon les styles de l'équipe.
- [x] Équipes enregistrées et bonus de style (V468).
- [ ] Forge : panoplies avec bonus de set, comparaison avant / après.

- **Voies de spécialisation (V464, `VOIES.md`)** — à faire après les premiers essais :
  - vérifier en jeu l'équilibrage de fin de partie (les voies donnent ≈ +30 à 45 % sur leur axe au niveau 100) ; ajuster `data/voies_talents.txt` ou le facteur de niveau des ennemis ;
  - titre de la voie sous le nom du héros (fiche, écran d'équipe, fin de combat) et petit liseré de couleur de voie ;
  - mode Cartes : une variante de carte de héros par voie ;
  - Pierres Élémentaires et objets de forge qui favorisent une voie (bonus de panoplie « Rempart », etc.) ;
  - IA ennemie : boss avec leur propre voie pour varier les combats.

- **Styles de jeu (V466, `STYLES.md`)** — à faire après les premiers essais :
  - vérifier en combat que chaque style tient la route (surtout Inquisiteur, Colère de la nature, Ombre, Pisteur) ;
  - IA des alliés en combat automatique : jouer selon le style du build (ex. Provocateur provoque d'abord) ;
  - ~~montrer le style sur l'écran de sélection d'équipe~~ (V468) ; y ajouter la voie ;
  - régler les valeurs du bonus de style (`Styles.TAG_BONUS`) après les essais ;
  - talents communs ou objets qui renforcent un style (panoplies « Contrôle », « Zone »…).

- **Classes avancées (V467, `CLASSES_AVANCEES.md`)** — à faire après les premiers essais :
  - vérifier l'équilibrage des 120 sorts exclusifs en combat réel (niveaux 40 à 100) ;
  - skins : une variante d'apparence par classe avancée (couleurs, accessoire), et le titre affiché en combat et sur l'écran d'équipe ;
  - noms des rangs propres à chaque classe avancée (aujourd'hui : Éveil, Technique secrète, Discipline, Technique ultime, Consécration) ;
  - 6 voies ont leurs deux classes avancées sur le même style (Mage Cryomancien, Druide Courroux, Heal Inquisiteur, Invocateur Spirite, Sylvain Ronces, Ingénieur Mécanicien) : envisager d'en réorienter une ;
  - mode Cartes : une carte par classe avancée.

## Équilibrage et confort

- [ ] Simulateur de combats automatiques pour caler la courbe des niveaux 1 à 94 à partir des CSV.
- [ ] Tutoriel des premières minutes.
- [ ] Le compteur de performances reste visible derrière la carte plein écran : le masquer quand une
      fenêtre est ouverte.
- [ ] `tests/test_adventure_world.gd` : 16 villes de Conquête ne sont révélées par aucune zone d'Aventure
      (échec antérieur à V142).
- [ ] `tests/test_board_bake.gd` a échoué une fois sur la vague de tests complète puis passé seul (gouffres re-cuits) : à surveiller.
- [ ] `tests/test_bomb_chain.gd` échoue par intermittence (environ 1 lancement sur 3, déjà avant V144).
