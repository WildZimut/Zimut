# Combats de donjon dans une salle intérieure (arène = décor)

Objectif : les quatre salles d'un donjon de Nation du mode Aventure ne se jouent plus « sur la carte, à
l'endroit de la rencontre » mais **dans la salle intérieure du château ou du donjon**. Comme partout en
Aventure, le décor *est* l'aire de combat ; une fois la salle nettoyée, un portail s'allume dans la porte du
fond et mène à la salle suivante.

## Ce qui tourne aujourd'hui

Tout le circuit est branché sur la vue Iso du mode Aventure (`AdventureIso` → `IsoCombat`), sans dépendre des
planches : la salle est construite avec les ouvrages de fortification déjà installés.

| Élément | Où |
|---|---|
| Salle courante d'un donjon (1..4), noms, paliers | `prototype/zimut/scripts/Dungeons.gd` |
| Construction de la salle (sol, murs, porte, portail éteint) | `prototype/zimut/scripts/adventure_iso/AdvIsoRoom.gd` |
| Combat en mode salle, portail, enchaînement | `prototype/zimut/scripts/adventure_iso/IsoCombat.gd` |
| Entrée du donjon sans écran d'équipe | `AdventureIso._enter_dungeon` |
| Test headless | `prototype/zimut/tests/test_dungeon_salles.gd` (inscrit par `tests/ci/test_dungeon_salles.ci`) |

## La salle

`AdvIsoRoom.build(biome, type, salle)` renvoie `{root, layout, portal_node, door, background}` :

- **plateau** de `N = 10` cases (`IsoGridView.STEP`), posé à l'origine, sans aucun obstacle : `layout` est
  exactement ce qu'`IsoCombat` attend d'une arène de carte (`origin`, `n`, `obs`, `free`) ;
- **sol** pavé : le shader de sol des Nations (`AdvIsoWorld.GROUND_SHADER`) avec un masque plein (pavés
  partout) et une ombre de contact au pied des murs ;
- **deux murs arrière** (côtés −x et −z, ceux que la caméra a dans le dos) : segments d'ouvrage de la Nation
  (`mur_01`…`mur_16`), hauteur 4,2 m, place laissée libre au coin du fond pour la porte ;
- **porte fermée** au coin du fond (`donjon_portail_ferme`, ou l'équivalent de la Nation) : aucune lueur tant
  que la salle n'est pas gagnée ;
- **portail éteint** : le portail de la Nation (`portails/`), caché, posé dans la porte ;
- **accessoires** de la Nation (caisses, tonneaux, statues, lanternes, étals) rangés le long des murs,
  uniquement dans la marge d'une case — rien sur le plateau ;
- **pas d'ajourage** sur ces cartes (`fade_radius = 0`) : les murs ne s'effacent pas quand un combattant
  passe devant ;
- tout est **déterministe** (graine = biome + type + salle) : une salle a toujours le même décor.

Le type de salle suit le palier : salles hautes du château pour le donjon final (celui du Gardien et de la
Pierre), salles basses (crypte, oubliettes, réserve, antre) pour les paliers intermédiaires.

## Le portail de fin de salle

1. La porte est peinte fermée : une seule image, aucun état à charger pendant le combat.
2. À la victoire, `GameManager.game_ended(true)` déclenche `IsoCombat._on_game_ended` : après
   `PORTAL_DELAY` (1,1 s, le temps que la fenêtre de résultat s'ouvre), `show_portal()` affiche le portail de
   la Nation avec un halo de la couleur du biome et une animation d'allumage (0,6 s), et propose un bouton
   « SALLE 2/4 — Galerie » (ou « SORTIR DU DONJON » après la 4e).
3. `through_portal()` : `Dungeons.begin()` prépare la salle suivante (`current_room` a déjà été avancé par
   `Dungeons.win_room` pendant la victoire) puis la scène de combat est rechargée — on enchaîne sans repasser
   par la carte, avec les ennemis, le niveau et l'effet de salle (`ROOM_POWER`) de la nouvelle salle.
4. Après la 4e salle, le portail ramène à la carte (`GameSettings.adventure_scene()`), l'expédition est
   terminée.
5. La fenêtre de résultat garde son bouton « RETOUR À L'AVENTURE » : quitter le donjon reste possible à tout
   moment, la progression est conservée salle par salle.

## Ce qui reste

- **Reprise par les planches peintes** : `prompts_sprites/interieurs/` + `tools/planches_salles.py` écrivent
  `assets/sprites/decor/salles/<nation_du_jeu>/<type>/salle_N.png` + `salles.json`. Quand une Nation aura sa
  planche, `AdvIsoRoom.build` prendra cette image (et le `salles.json` : coins du losange de sol, porte,
  largeur de grille) à la place du sol pavé et des murs procéduraux. Le reste — plateau, combat, portail —
  ne bouge pas : c'est le verrou de géométrie des fiches qui garantit la correspondance.
- **Vue Monde ouvert 3D** (`Adventure3D`, `AdventureOpen3D`) : l'entrée de donjon y passe encore par
  l'écran d'équipe puis le combat Tactique. Router cette vue vers la salle suppose d'appliquer le même décor
  au plateau Tactique (`GridManager`) ; c'est une étape séparée.

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_dungeon_salles.gd    # salle, portail, enchaînement
godot --headless --path . -s tests/test_iso_combat.gd        # combat sur la carte : non régressé
```

Le test de salle contrôle : le type de salle par palier, le plateau 10 × 10 sans obstacle, le sol, les murs,
la porte, le portail éteint avant la victoire, puis en jeu (scène `IsoCombat` chargée depuis `AdventureIso`)
le plateau de la salle, l'allumage du portail et le passage à la salle 2.
