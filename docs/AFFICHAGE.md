# Affichage : lisibilité, décor réactif et qualité (V491 → V493)

Ces lots ne changent aucune règle de combat : ils rendent le plateau plus lisible et plus vivant,
sur téléphone comme sur PC.

## 1. Mode « Affichage lisible » (Réglages → Graphismes)

Un second jeu de couleurs pour le plateau, commuté à chaud par `BoardColors.apply_mode(on)`.
Les appelants (`Cell.gd` en Tactique, `IsoGridView.gd` en Aventure) continuent de lire
`BoardColors.MOVE`, `RANGE`, `TARGET`… : seul le contenu change.

### Couleurs imposées (V494)

Deux codes valent pour **tout le jeu** — tous les sorts, tous les personnages, Tactique comme Aventure —
et **ne changent pas** avec le mode d'affichage :

| Case | Code | Rendu |
|---|---|---|
| Déplacement | `#7db81b` | vert franc, aplat à 66 % en Tactique, 82 % en Aventure |
| Portée du sort | `#080f70` | bleu nuit, aplat 70 % (82 % sur une cible valable) en Tactique, 85 % en Aventure |

Les états secondaires ne repeignent plus la case (ils l'auraient éclaircie) : ils allument le contour.

| État | Tactique | Aventure |
|---|---|---|
| Cible valable | même bleu, contour bleu clair pulsant | même bleu éclairci vers `TARGET` |
| Cible alliée | même bleu, contour turquoise | même bleu mêlé de turquoise |
| Sans ligne de vue | gris-bleu, aplat | gris-bleu |
| Zone touchée (AoE) | orange | orange |

En mode lisibilité, la portée garde exactement ce bleu et gagne en plus une **trame animée**.

En plus de la palette :

- traits de surbrillance épaissis (`BoardColors.edge_width`), grille du sol plus marquée ;
- contour des unités renforcé (shader `outline` d'`EntityView`) ;
- pastilles d'état agrandies (16 → 20 px) avec le tour restant plus gros ;
- portée du sort en **hachures qui défilent** au lieu d'un aplat, pour se repérer même en plein soleil.

Le réglage est mémorisé (`readable_display` dans `user://settings.json`) et refait cuire le sol
(`CanvasBake`) au basculement, via le signal `GameSettings.settings_changed`.

## 2. Bords de terrain adoucis

`Cell.terrain_neighbors` reçoit les quatre terrains voisins (rempli par `GridManager.refresh_terrain`
et `_build_cells`, dans l'ordre `TerrainShape.DIRECTIONS`). `TerrainShape.diamond` — appelé par
`Cell._terrain_shape` — étend un losange de terrain vers le plein (échelle 1,0) sur les côtés qui
touchent la **même matière** : une mare ou une plaque de glace n'a plus de couture interne. Les autres côtés gardent leur bord rentré, et `_terrain_fill` ajoute deux halos décroissants
(1,02 et 1,06) qui fondent la frontière dans le sol au lieu d'un losange net.

## 3. Décor réactif (`CellReactions.gd`)

Le sol répond aux personnages, sans effet de jeu :

| Terrain foulé | Réaction |
|---|---|
| `eau` | éclaboussures bleues |
| `herbe` | gerbe de tiges vertes |
| `brule` | cendres et braises |
| `glace` | éclats de givre |

Branché sur `GridManager._react_step`, appelé à chaque case d'un déplacement (`_play_move`) et à
l'impact d'un coup (`_play_damage`). Les éclats sont dessinés à la main dans un seul `Node2D`
(120 au plus), se raréfient en qualité Économie (`GfxQuality.density`) et se redessinent une image
sur trois dans ce même palier.

## 4. Impacts en zone décalés

`GridManager._salvo_next` détecte que la cible suivante de la file d'événements est frappée par le
**même lanceur** : l'attente entre deux cibles d'un sort de zone tombe à 60 ms (au lieu de 200 ms),
chaque cible gardant son micro-tremblement, son nombre flottant et son onde au sol. Une salve se lit
comme un seul impact qui balaie la zone.

## 5. Barre de vie enrichie (`GameManager.dot_damage_preview`)

La part de PV déjà condamnée par le poison, le saignement ou la brûlure est peinte en fin de barre
dans la couleur du statut dominant. Si ce total suffit à tuer (`dot_will_kill`), la barre prend une
bordure rouge pulsante : le joueur voit venir le coup avant de perdre l'unité.

## 6. HUD et zone sûre (`UIManager.safe_insets`)

`DisplayServer.get_display_safe_area()` est comparée à la taille de la fenêtre ; les quatre retraits
(gauche, haut, droite, bas) sont appliqués à tous les contrôles de `_hud_layout`, boutons de combat
compris (`FIN DU TOUR`, `ATTENDRE`, `PIVOTER`, `Quitter`). Plus de bouton sous l'encoche ou sous la
barre de navigation Android, et la surveillance `ensure_hud_layout` compare désormais la position
attendue **avec** le retrait, sans oscillation.

## 7. Palier « Ultra » et allègement des tapis de sol

`GfxQuality` propose quatre paliers : Auto, Économie, Haute, Ultra.

| | Économie | Haute | Ultra |
|---|---|---|---|
| `density()` (herbe, particules) | 0,5 | 1,0 | 1,4 |
| `redraw_stride()` (images entre deux redessins) | 3 | 1 | 1 |
| `glow()` (halos) | non | oui | oui |

Les glyphes sont scindés en deux nœuds : `SpellFx.GlyphBase` dessine les remplissages de cases **une
seule fois**, `SpellFx.GlyphMark` ne redessine plus que ses runes, une image sur `redraw_stride()`.
Les cases (`Cell._process`) suivent la même cadence en Économie.
