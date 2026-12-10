# Positionnement avancé : orientation, ligne de front, zones annoncées, murs destructibles

Quatre règles arrivées avec la V484 → V487. Elles partagent un même objectif : une case n'est plus
« un endroit d'où l'on tape », c'est une décision (qui protège qui, qui regarde où, où l'on ose rester).

Tout est lisible dans les aperçus : ce que la fiche annonce est ce que la résolution applique.

## Orientation payante (V484)

`GameManager.pivot_unit(e)` tourne l'unité d'un quart de tour dans le sens horaire :

| Situation | Coût |
|---|---|
| L'unité n'a pas encore de direction (`facing == Vector2i.ZERO`) | 0 PM |
| Tout quart de tour suivant | `StatEffects.ROTATE_PM` = 1 PM |

- Bouton **PIVOTER**, raccourci **R** (`UIManager` → `pivot_requested` → `GameManager.pivot_active`).
  V494 : il occupe la place de l'ancien bouton ATTENDRE (retiré), n'est plus grisé faute de PM (le clic
  répond « n'a plus de PM pour pivoter »), et `pivot_active` ne dépend plus de la file d'effets — un clic
  juste après un déplacement était ignoré sans rien dire. La **flèche au sol** sous chaque unité passe de
  9 à 14 px et se cercle de sombre : un quart de tour se voit immédiatement.
- Une orientation héritée hors des quatre quarts (diagonale après une poussée) est traitée comme une
  première orientation : gratuite, et l'unité repart de l'est.
- L'IA fait de même en fin de tour (`TurnManager._pivot_toward_foe`) : avec des PM restants, un monstre
  se retourne vers le héros le plus proche. Tourner le dos à un ennemi n'est donc plus gratuit, ni
  pour lui ni pour vous.
- Le dos (`Combat.is_behind`) reste × 1,25 : l'orientation devient une ressource tactique réelle.

## Ligne de front (V485)

Calculée à chaque rafraîchissement du plateau (`GameManager._refresh_board_markers`) :

| Marqueur | Condition | Effet |
|---|---|---|
| `bond` | au moins un allié vivant sur une case voisine | dégâts subis × `StatEffects.BOND_DEF` (0,92) |
| `lonely` | aucun allié au contact | dégâts infligés × `StatEffects.LONELY_DMG` (1,08) |

- Les constructions (murs, piliers) et les balises ne comptent pas comme des camarades de ligne.
- Les deux marqueurs sont lus par `Combat.calc_damage`, donc l'aperçu, la fiche et l'IA voient la même
  valeur que la résolution.
- Conséquence : coller deux unités protège les deux (−8 % subis) mais supprime le bonus d'isolé ; un
  tireur esseulé frappe plus fort mais n'a personne pour amortir les coups.

## Zones annoncées (V486)

Nouvelle étiquette `[annonce]` (colonne `Effet`) : le sort ne frappe pas à l'instant du lancer.

1. `GameManager.cast_spell` détecte `p["annonce"]` sur un sort d'attaque et appelle `_announce_spell` :
   les cases de la zone visée entrent dans `GameManager.dangers` (`base` = dégâts du sort ×
   `DANGER_MULT`), les PA sont dépensés, rien n'est frappé.
2. La zone est peinte en rouge pulsant (`Cell.blast_hl`, `GridManager._show_dangers`) : le joueur a un
   tour pour en sortir.
3. Au début du prochain tour du lanceur, `_resolve_dangers` frappe toute créature ennemie restée dans
   la zone, avec le type de dégâts du sort (`dtype` conservé dans l'entrée de `dangers`).

L'ancien mécanisme de « zone préparée » des monstres (`TurnManager._maybe_prepare`) utilise la même
file : il est désormais **visible sur le plateau**, ce qui était l'objectif du télégraphe.

Sorts actuellement annoncés : `Onde de choc` (Troll), `Boule de feu` (boss Dragonnet),
`Coulée de lave` (Seigneur de Lave). Leurs dégâts ont été relevés pour compenser le tour d'attente.

## Constructions destructibles (V487)

- `GameManager._crossed_construction` retrouve la première construction (entité `terrain: true`) sur la
  ligne de tir ; `cover_factor` la traite déjà en couvert lourd (× 0,60).
- `GameManager._chip_construction` fait perdre à cette construction `WALL_CHIP_PCT` (40 %) des dégâts
  réellement infligés à la cible, à chaque tir qui la traverse.
- Une construction à 0 PV est retirée du plateau par `_check_deaths` : le couvert lourd disparaît avec
  elle, et la ligne de tir s'ouvre. `Faille` reste `indestructible`.

## Où c'est appliqué

| Règle | Code | Données |
|---|---|---|
| Orientation | `GameManager.pivot_unit` / `pivot_active` / `can_pivot`, `TurnManager._pivot_toward_foe` | — |
| Ligne de front | `GameManager._refresh_board_markers`, `Combat.calc_damage` | — |
| Zones annoncées | `Combat._apply_placement_tags`, `GameManager._announce_spell` / `_resolve_dangers`, `Cell.blast_hl` | `[annonce]` dans `Effet` |
| Murs destructibles | `GameManager._crossed_construction` / `_chip_construction` | PV des constructions (`Combat.SUMMONS`) |

## Vérifications

`tests/test_positionnement_v484.gd` (inscrit via `tests/ci/test_positionnement_v484.ci`) couvre les
quatre règles : pivot gratuit puis payant et blocage sans PM, marqueurs `bond` / `lonely` et leur effet
mesuré sur les dégâts, annonce d'un sort (aucun dégât immédiat, dégâts au tour suivant, file vidée), et
érosion d'une construction jusqu'à son effondrement (couvert lourd qui disparaît).
