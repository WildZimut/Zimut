# Carte des nations (V504)

En Aventure (monde ouvert 3D, vue Iso ou 3D), la mini-carte du coin haut-droit ouvre une fenêtre
plein écran : la **carte des nations**. Elle remplace l'ancienne bascule « Instance / Monde » par
une barre d'onglets qui donne accès à la progression de chaque nation et à celle de la partie.

## Onglets

| Onglet | Contenu |
|---|---|
| 🌍 **Monde** | La carte du monde total : une nation par grande zone, portails ouverts (vert) ou scellés (rouge pointillé), nation courante entourée d'or, anneau vert = lieux accomplis, et depuis V504 le compte de donjons (`🏰 d/t`) sous chaque nom. Toucher un médaillon ouvre l'onglet de sa nation. |
| **Une nation** (un onglet par nation, dans l'ordre de progression) | Sa carte détaillée (lieux, donjons verrouillés, portails, position du héros si c'est la nation courante) et, à droite, ses chiffres et ses listes : lieux, donjons, portails, quêtes. Les nations non découvertes portent un 🔒 et expliquent ce qu'il reste à terminer. |
| 🏆 **Progression** | D'abord la prochaine étape (première nation encore verrouillée, avec ce qu'il reste à terminer en donjons), puis la partie entière : niveau du joueur, héros le plus haut, or, victoires, temps de jeu, nations découvertes, lieux et donjons du monde, quêtes rendues, Pierres élémentaires, Conquête (villes, nations unies, chapitres), succès (compteur, barre et prochains objectifs) et bestiaire. |

La nation courante est ouverte par défaut. La barre d'onglets défile horizontalement (onze nations
+ Monde + Progression).

## D'où viennent les chiffres

Rien n'est stocké dans la fenêtre : tout est relu à l'ouverture, donc l'atlas est juste après un
combat, une quête rendue ou un donjon terminé.

| Affichage | Source |
|---|---|
| Lieux accomplis / total, pourcentage | `ProgressionManager.adventure_zone_progress` (un donjon compte dès sa première victoire) |
| État d'un lieu | `ProgressionManager.adventure_poi_completed` (clé brute `x,y` ou préfixée `nation:x,y`) puis `Dungeons.clears` pour les donjons |
| Donjons : terminé / en cours / verrouillé | `Dungeons.clears`, `Dungeons.current_room`, `Dungeons.locked_by`, `Dungeons.room_level`, `Dungeons.tier_top` |
| Portails | `ProgressionManager.adventure_gates`, `adventure_gate_open`, `adventure_gate_lock_reason` |
| Quêtes (rendues, en cours, liste par PNJ) | `Quests.qid` + `Quests.state_of`, `Quests.tracked` |
| Succès, bestiaire, villes, nations unies, Pierres | `Achievements.LIST`, `Achievements.stat`, `Achievements.is_unlocked` |

Les PNJ d'une nation (et donc les identifiants de quête) sont reconstruits **exactement** comme
`AdventureManager` : mêmes villages (`AdventureTerrain._village_centers` sur `voids_of`, ou aucun
village sur une planche dessinée), même point de départ, même appel à `Quests.npcs_of`.

## Code

- `scripts/adventure3d/Adv3DAtlas.gd` — la fenêtre. Deux fonctions statiques portent la donnée et
  sont testables sans rendu : `nation_summary(adv, zone)` et `global_summary(save, adv)` ;
  `next_achievements(save, n)` propose les succès les plus proches.
- `AdventureOpen3D._open_full_map` (monde ouvert 3D et vue Iso) et `Adventure3D._open_full_map`
  (ancienne vue 3D) ouvrent toutes deux l'atlas ; `_toggle_full_map_tab` reste disponible pour les
  outils de capture.
- `scripts/adventure3d/Adv3DWorldMap.gd` — carte du monde (onglet Monde), enrichie du compte de
  donjons par nation ; elle émet `nation_picked(zone)` quand on touche un médaillon, ce que l'atlas
  traduit en changement d'onglet.

## Tests

`tests/test_carte_nations_v504.gd` (inscrit en CI par `tests/ci/test_carte_nations_v504.ci`) vérifie
la cohérence des résumés avec le moteur, la réaction des compteurs (lieu, donjon, quête), le résumé
global, les succès en cours, le nombre et les titres d'onglets, la navigation, l'ouverture d'une
nation verrouillée et le passage à l'onglet d'une nation touchée sur la carte du monde.

## Piège à connaître

Un test lancé par `-s` est compilé avant l'enregistrement des autoloads : nommer une classe globale
(`Adv3DAtlas`, `Adv3DWorldMap`) dans un test la fait compiler trop tôt, et ses accès directs à
`ProgressionManager` échouent alors en « Identifier not found ». Les tests chargent donc ces scripts
dans `_boot` (après un `await process_frame`) et retrouvent la carte du monde par le chemin de son
script plutôt que par son nom de classe.
