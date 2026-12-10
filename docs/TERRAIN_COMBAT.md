# Terrain de combat et zone de contrôle

Depuis la V477, le plateau n'est plus un sol uniforme : deux **terrains jouables** modifient les
déplacements et les dégâts, dans le mode Tactique **et** dans les combats du mode Aventure (même
moteur `GameManager`). La règle est centralisée :

- `GameManager.terrain` : `Vector2i -> "eau" | "herbe"` ;
- `Combat.TERRAIN_TILES` : ce que chaque terrain fait (`move_cost`, `mag`, `phys_ranged`) ;
- `GameManager._refresh_board_markers()` : recopie le terrain de la case sur l'unité (`e["tile"]`),
  comme l'encerclement (`e["flanked"]`), pour que `Combat.calc_damage` n'ait jamais besoin de la grille.

## Effets

| Terrain | Entrée | Dégâts subis | Lecture |
|---|---|---|---|
| Eau (mare, conductrice) | 2 PM | magiques **× 1,25** | on évite d'y camper contre un mage, et on y pousse les cibles magiques |
| Hautes herbes | 1 PM | physiques à distance **× 0,80** | couvert : les tireurs s'y placent, les brutes s'en méfient |
| Eau gelée (`glace`) | 1 PM | neutre | obtenue par un sort `[terrain glace]` sur une mare : praticable, plus conductrice |
| Herbes brûlées (`brule`) | 1 PM | neutre | obtenue par un sort `[terrain brule]` sur des herbes : le couvert disparaît |

### Terrain transformable (V481)

`GameManager._transform_terrain(caster, cell, spell, p)` s'exécute après chaque lancement : si le sort
porte `[terrain glace]` ou `[terrain brule]`, toutes les cases de sa zone qui sont du terrain d'origine
(`from` dans `Combat.TERRAIN_TILES` : `eau` → `glace`, `herbe` → `brule`) sont transformées. Le terrain
change donc **pendant** le combat : geler une mare avant d'y attirer un mage, brûler les herbes où un
tireur ennemi s'abrite. Rendu : `Cell._paint_terrain` gère les quatre natures (mare, herbes, glace
craquelée, sol noirci avec braises) et le plateau est re-cuit à chaque transformation.

Le bonus/malus est appliqué à la **cible** : c'est le terrain de la case où elle se tient qui compte,
pas celui du lanceur. Le corps à corps (`distance 1`) n'est jamais couvert par les herbes, et l'eau
n'aide jamais le physique : chaque terrain a une seule idée, lisible dans la fiche.

## Génération

`GameManager._generate_terrain()` (appelé par `init_grid`, donc à chaque combat) pose une mare de
2 à 3 cases et 3 à 4 cases de hautes herbes, en taches contiguës, **jamais sur un obstacle** et jamais
sur le bord du plateau. Le reste du plateau est du sol normal. Les tailles et le nombre de taches sont
dans `_generate_terrain()` (liste `specs`).

## Rendu

- **Tactique** (`Cell.gd`) : le terrain est peint avec le sol figé du plateau (`paint_static` →
  `_paint_terrain`), donc sans coût par image : losange bleu avec reflets pour l'eau, losange vert avec
  touffes dressées pour les hautes herbes. `GridManager.refresh_terrain()` applique le terrain aux
  cases et ne refait le sol figé que si la table change (comparaison de `hash()`).
- **Aventure** (`adventure_iso/IsoGridView.gd`) : la dalle de la case prend la couleur du terrain
  quand aucune surbrillance ne la couvre (`_paint`), pour rester sous la portée, la cible et la zone.

## Zone de contrôle (tacle)

Sortir d'une case collée à un ennemi coûte **+1 PM** (plafonné par `TACKLE_MAX`), dans les deux modes.
C'était déjà le cas en « règles dynamiques » ; c'est désormais une règle de base
(`GameManager.compute_reach` et `tackle_at`), ce qui rend l'engagement collant : on ne se désengage plus
gratuitement, et l'encerclement (V476) comme le guet (V476) deviennent des menaces réelles.

Le coût du terrain s'ajoute : entrer dans l'eau coûte 2 PM, plus le tacle éventuel.

## Zones en cône

`Combat.zone_cells(center, r, "cone", grid_size, origin)` ouvre un éventail plein devant le lanceur —
7 cases à r = 3, 12 à r = 4 (voir `docs/SORTS_PLACEMENT.md`, étiquette `[zone cone N]`). Deux sorts l'utilisent :
`Tir de dispersion` (Chasseur) et `Vague spectrale` (Invocateur).

## Intelligence artificielle

`TurnManager._cell_score` : hautes herbes **+6** pour une unité fragile (tireur, soigneur), eau **−4**
pour tout le monde ; le coût réel du déplacement (terrain + tacle) est déjà pris en compte puisque l'IA
planifie sur `GameManager.compute_reach`.

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_terrain.gd            # terrain, zone de contrôle, cônes
godot --headless --path . -s tests/test_sorts_placement.gd    # étiquettes, formes et surfaces
```

`test_terrain.gd` vérifie : eau conductrice (magie ×1,25, physique inchangé), couvert des herbes
(physique à distance ×0,80, corps à corps intact), coût de 2 PM dans l'eau, coût de la zone de contrôle,
géométrie des cônes (7 cases en cône 3, 10 en cône 4, jamais derrière le lanceur) et présence des zones
en cône dans les données.
