# Aura de chef, couvert partiel et rune d'objectif

Trois règles de combat arrivées avec les V479-V480. Toutes sont lisibles dans les aperçus : ce que la
fiche annonce est ce que la résolution applique.

## Aura de chef

Le chef de combat (l'ennemi le plus résistant, `GameManager._chief_uid`) porte le statut `chief` et
rayonne sur **2 cases** :

| Effet | Valeur | Où |
|---|---|---|
| Dégâts infligés par ses troupes | **× 1,15** | `StatEffects.CHIEF_AURA_DMG` |
| Dégâts subis par ses troupes | **× 0,90** | `StatEffects.CHIEF_AURA_DEF` |

`GameManager._refresh_board_markers` pose `e["aura"]` pour chaque unité alliée à portée (le chef
exclu : il ne s'inspire pas lui-même), et `Combat.calc_damage` applique les deux facteurs. Le chef est
donc une cible prioritaire : l'abattre retire le bonus à tout le groupe.

Rendu : halo doré très discret sur les cases de l'aura (`Cell.aura_hl`, posé par
`GridManager._show_chief_aura`), sous toutes les autres surbrillances pour ne pas gêner la lecture des
portées.

## Couvert partiel

Un tir qui **traverse une case occupée** par une créature vivante (ni mécanisme, ni balise) perd 20 %
de ses dégâts (`StatEffects.COVER_MULT`).

`GameManager.cover_factor(caster, tgt)` marche en ligne de la case du lanceur vers celle de la cible
(axe le plus long d'abord) et renvoie :

- `0,60` (`StatEffects.HEAVY_COVER_MULT`) si la ligne traverse un **mur / pilier / muraille** invoqué
  (`terrain: true`) — couvert lourd, V482 ;
- `0,80` (`StatEffects.COVER_MULT`) si elle traverse une **créature** vivante — couvert partiel ;
- `1,0` sinon. Le couvert le plus fort l'emporte.

Le facteur est appliqué **partout** :

- à la résolution (`_hit_target`), avec le message « Couvert » ;
- à l'aperçu (`estimate_damage`, `estimate_damage_range`), donc à la fiche, aux infobulles et à l'IA.

Corollaire tactique : se placer derrière un allié protège des tirs, et tirer à travers un compagnon
coûte 20 %. Le corps à corps (distance 1) n'est jamais concerné.

## Démoralisation (V482)

Quand le chef meurt, `_check_deaths` applique `demoralise` (2 tours) à toutes ses troupes vivantes :
`Combat.calc_damage` multiplie alors leurs dégâts par `StatEffects.DEMORALIZED_MULT` (0,90). L'aura
disparaît d'elle-même (elle n'existe que tant qu'un chef vivant est à portée). Le statut est négatif,
donc affiché comme un malus et bloqué par « immunité aux effets négatifs ».

## Focus d'équipe (V483)

`GameManager.focus_mult(caster, tgt)` : chaque **autre** combattant qui a déjà frappé cette cible
pendant le round courant ajoute **+5 %** de dégâts, plafonné à **+15 %** (`mini(3, autres)`). Le caster
ne se compte pas lui-même (son propre enchaînement est déjà géré par `chain`). `_register_focus`
mémorise les uids par round (`focus_round` / `focus_uids`), donc le compteur repart de zéro au round
suivant sans nettoyage. Appliqué à la résolution (`_hit_target`, message « Focus ») et aux aperçus
(`estimate_damage`, `estimate_damage_range`).

## Rune d'objectif (« tenir la rune »)

Quand le tirage d'objectif de combat donne `hold` (`ProgressionManager.combat_objective`) :

- `GameManager.objective_cell` reçoit la case libre la plus proche du centre (`_pick_rune_cell`) ;
- à chaque changement de round, **à partir du round 3**, `_check_objective_hold` vérifie qu'un héros
  vivant occupe la rune ; sinon `_rune_lost` passe à vrai et l'objectif est définitivement perdu ;
- le panneau d'objectifs (`objectives_status`) affiche la case et « tenue / libre » ;
- la victoire transmet `rune_held` au bilan (`_battle_info`), et `ProgressionManager._objective_met`
  valide ou non la récompense.

Rendu : losange violet avec un ◆ au centre du plateau (`Cell.rune_hl`, posé par
`GridManager._show_objective_rune`).

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_aura_rune.gd
godot --headless --path . -s tests/test_terrain_combo.gd
godot --headless --path . -s tests/test_objectives.gd
```

`test_terrain_combo.gd` (V481-483) couvre : transformation des herbes en cendres (et la perte du
couvert), gel de l'eau (et la fin de la conductivité), couvert lourd d'un mur invoqué, démoralisation
après la mort du chef et plafond du focus d'équipe.

`test_aura_rune.gd` couvre : aura absente sans chef, présente à 1 case, absente à l'autre bout du
plateau, chef non bénéficiaire, dégâts subis réduits sous aura, couvert à 0,8 quand une unité est dans
la ligne (et 1,0 sinon), aperçu de dégâts qui suit le couvert, placement de la rune, tenue, perte au
round 3, panneau d'objectifs et validation de la récompense.
