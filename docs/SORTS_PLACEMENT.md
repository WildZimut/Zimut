# Sorts : contraintes de placement

Depuis la V473, un sort peut imposer **où** et **à quelle distance** il se lance, et sa zone
d'effet peut prendre plusieurs formes. Tout se déclare dans la colonne `Effet` de
`prototype/zimut/data/sorts.txt`, entre crochets, à la fin du texte : c'est `Combat.parse`
(`scripts/Combat.gd`, `_apply_placement_tags`) qui les lit.

Aucun guillemet et **aucune virgule** dans un texte d'effet : `DataLoader.gd` lit le CSV avec un
simple `split(",")`.

## Étiquettes

| Étiquette | Effet |
|---|---|
| `[min 2]` | Portée minimale : impossible de viser plus près que 2 cases (zone morte). Bornée à `portée - 1`. |
| `[ligne]` | Le sort ne part que sur la même ligne ou la même colonne que le lanceur. |
| `[croix]` | Même ligne, même colonne ou même diagonale. |
| `[diagonale]` | Uniquement sur une diagonale. |
| `[zone ligne 4]` | Zone de 4 cases, projetée depuis la case visée à l'opposé du lanceur. |
| `[zone croix 2]` | Croix de 2 cases de bras, soit 9 cases (équivalent plein d'un 3x3). |
| `[zone anneau 2]` | Couronne à 2 cases du centre, soit 8 cases (n'inclut pas le centre). |
| `[zone losange 2]` | Losange (« rond » du plateau), soit 13 cases. |
| `[zone carre 4]` | Carré de 4 × 4, soit 16 cases. |
| `[tir ami]` | La zone touche aussi les alliés (et les invocations alliées), jamais le lanceur. |

Les formes historiques restent valables : `en zone (3x3)` = carré de 9 cases.

## Nombre de cases

| Forme | Cases |
|---|---|
| `ligne r` | `r` |
| `anneau r` | `4r` |
| `croix r` | `1 + 4r` |
| `losange r` | `1 + 2r(r+1)` |
| `carre r` | `r²` |

Repères utiles pour rester équilibré : une croix 2 = 9 cases (même surface qu'un 3x3, sans les
angles), un losange 2 = 13 cases (≈ +45 % de surface, à compenser par −10 à −15 % de dégâts), une
ligne 4 = 4 cases (bien plus étroit : garder les dégâts par cible, éventuellement +5 à +10 %).

## Croissance avec le niveau du sort

`Combat.level_perks` donne `+1` case de zone aux **niveaux 4 et 8** (comme la portée des sorts
utilitaires), plafonnée par `Combat.ZONE_CAP` et réservée aux **sorts d'attaque** (les glyphes et
les zones de soin gardent leur taille). La fiche et l'infobulle l'annoncent
(« zone +1 au niv. 4 »), et `CharacterSheetUI` affiche la portée sous la forme `2-8`.

## Où ces règles s'appliquent

- `GameManager.spell_range_cells` : portée, portée minimale, ligne de vue, alignement (joueur + IA).
- `GameManager.get_aoe_cells` / `_attack_targets` : forme de zone, orientation, tirs amis.
- `TurnManager._candidate_cells` / `_plan_move` (`_fit_range`) : l'IA ne se place plus hors de la
  bande `[min, portée]` de ses sorts et évite de bombarder ses alliés.
- `GridManager` et `adventure_iso/IsoGridView` : cases grisées, aperçu de zone, texte « ALLIÉ ».

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_combat.gd            # formes, étiquettes, croissance
godot --headless --path . -s tests/test_sorts_placement.gd   # contrôle des données réelles
```

`test_sorts_placement.gd` échoue si une étiquette est mal orthographiée, ignorée, si une portée
minimale dépasse la portée, ou si une famille de contrainte disparaît des données.
