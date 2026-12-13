# Le Gardien errant (V506)

En Aventure, les cartes de Nation n'opposaient que des groupes de monstres ordinaires (2 à 4
ennemis) et des bandes d'élite, liées aux contrats de chasse. Les **Gardiens de Nation**, eux,
ne se rencontraient qu'au dernier palier d'un donjon.

Depuis la V506, un **Gardien errant** rôde sur chaque carte : c'est un groupe de boss, séparé des
groupes ordinaires, qui apparaît tous les `AdventureMobs.BOSS_EVERY_KILLS` = 5 groupes vaincus sur
la carte. Un seul à la fois, il ne flâne pas et se bat seul.

## Ce qui change en jeu

- **Sur la carte** : médaillon orangé à double anneau, préfixe 👑 sur son étiquette de niveau ; en
  vue Iso et 3D, il prend la taille et les couleurs d'une élite.
- **Au contact** : la fenêtre de rencontre porte le titre de la Nation (« 👑 Gardien : Tharok le
  Végétal »), pas une bande anonyme.
- **Au combat** : `AdventureManager.start_mob_combat` marque `pending_boss` ; `GameManager` en fait
  un vrai combat de boss — le Gardien de la Nation entre avec ses sorts (`Combat.boss_spells` +
  `nation_boss_spells`), ses sbires sont deux niveaux en dessous, et la victoire compte comme un
  boss (succès, primes, statistiques).
- **Niveau** : `BOSS_BONUS_LEVEL` = 6 au-dessus du haut de la fourchette de la carte, pour rester un
  défi sans devenir infranchissable.

## Récompense

`ProgressionManager.adventure_boss_reward` : or (`90 + 12 × niveau de la carte`), ressources de rang
2 de la Nation et un objet tiré sur `_roll_loots(niveau + 4, garanti)`. La récompense est gardée dans
`adv["last_boss"]` (comme `last_contract` pour les contrats), et les Gardiens vaincus sont comptés
par carte dans `adv["boss_kills"]`.

## Où vit la logique

| Élément | Fichier |
|---|---|
| Tirage, apparition, étiquette, comptage | `scripts/AdventureMobs.gd` (`roll_group(..., boss = true)`, `ensure_boss`, `is_boss`, `defeat`) |
| Défi en attente | `scripts/AdventureManager.gd` (`start_mob_combat` → `pending_boss`) |
| Combat de boss | `scripts/GameManager.gd` (bloc `campaign_mode == "adventure"`) |
| Récompense | `scripts/ProgressionManager.gd` (`adventure_boss_reward`, branche « mob » de `register_victory`) |
| Affichage | `AdventureMapUI` (médaillon 2D), `AdventureIso` (Iso), `Adv3DActors` (3D) |

## Réglages

`AdventureMobs` : `BOSS_EVERY_KILLS` (fréquence), `BOSS_BONUS_LEVEL` (niveau au-dessus de la carte).
Les cartes neuves n'ont pas de Gardien : il faut y vaincre des groupes, ce qui laisse le temps de
monter avant de croiser le boss.

## Tests

`tests/test_gardien_errant.gd` (en CI par `tests/ci/test_gardien_errant.ci`) vérifie : le groupe de
boss (un seul ennemi, niveau au-dessus de la fourchette, étiquette « 👑 Gardien » avec le titre de la
Nation), l'apparition après cinq groupes vaincus et l'unicité, le fait qu'il ne flâne pas,
`pending_boss` posé par le contact puis consommé, le compteur `boss_kills`, la récompense versée (or
et butin) et le marquage `fight_is_boss` du combat.
