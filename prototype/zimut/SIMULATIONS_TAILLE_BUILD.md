# Faut-il réduire le nombre de sorts d'un build ? (simulations, déc. 2026)

Question : passer de **10 sorts actifs** par build à moins (8, 7, 6, 5) rendrait-il les builds plus stratégiques sans nuire au jeu ?

**Conclusion : garder 10.** Réduire affaiblit nettement les héros à tous les niveaux, alors que le gain en diversité de builds ne joue qu'en début de partie (avant le niveau 30), là où il coûte le plus cher en puissance.

## 1. Combats simulés (480 combats)

`tests/sim_taille_build.gd` : combats complets en mode Auto (nouvelle IA des deux côtés), difficulté **Difficile**, équipement tiré au sort. Chaque héros joue un **style** (rotation) avec sa voie conseillée (et sa classe avancée dès le niveau 40) et emporte les N meilleurs sorts de ce style. 4 équipes couvrant les 10 classes × 6 combats = 24 combats par case.

| niv | N | combats | victoires | tours moy | PV restants moy | tombés/combat | sorts différents lancés / héros / combat | % des sorts équipés utilisés | lancers/héros/combat |
|---|---|---|---|---|---|---|---|---|---|
| 20 | 5 | 24 | 12 % | 7.0 | 12 % | 2.62 | 2.04 | 41 % | 9.7 |
| 20 | 6 | 24 | 21 % | 7.9 | 19 % | 2.54 | 2.10 | 35 % | 11.5 |
| 20 | 7 | 24 | 29 % | 6.0 | 20 % | 2.38 | 2.15 | 31 % | 9.5 |
| 20 | 8 | 24 | 29 % | 6.2 | 17 % | 2.46 | 2.17 | 27 % | 9.1 |
| 20 | 10 | 24 | 38 % | 6.3 | 29 % | 2.21 | 2.58 | 26 % | 11.2 |
| 30 | 5 | 24 | 8 % | 7.2 | 8 % | 2.83 | 1.97 | 39 % | 9.0 |
| 30 | 6 | 24 | 12 % | 7.6 | 12 % | 2.71 | 1.85 | 31 % | 9.7 |
| 30 | 7 | 24 | 8 % | 8.3 | 8 % | 2.75 | 2.38 | 34 % | 11.4 |
| 30 | 8 | 24 | 8 % | 9.4 | 7 % | 2.75 | 2.53 | 32 % | 12.2 |
| 30 | 10 | 24 | 25 % | 7.5 | 20 % | 2.46 | 2.61 | 26 % | 12.2 |
| 50 | 5 | 24 | 4 % | 7.3 | 4 % | 2.92 | 1.71 | 34 % | 7.7 |
| 50 | 6 | 24 | 8 % | 8.0 | 7 % | 2.79 | 1.94 | 32 % | 10.2 |
| 50 | 7 | 24 | 0 % | 8.0 | 0 % | 3.00 | 2.11 | 30 % | 9.3 |
| 50 | 8 | 24 | 4 % | 7.5 | 4 % | 2.92 | 2.03 | 25 % | 9.7 |
| 50 | 10 | 24 | 4 % | 8.8 | 4 % | 2.92 | 2.49 | 25 % | 11.3 |
| 80 | 5 | 24 | 4 % | 9.9 | 4 % | 2.88 | 1.89 | 38 % | 11.6 |
| 80 | 6 | 24 | 8 % | 8.8 | 8 % | 2.83 | 2.22 | 37 % | 10.3 |
| 80 | 7 | 24 | 12 % | 10.1 | 9 % | 2.71 | 2.42 | 35 % | 11.6 |
| 80 | 8 | 24 | 8 % | 9.0 | 6 % | 2.83 | 2.36 | 30 % | 9.0 |
| 80 | 10 | 24 | 33 % | 10.7 | 25 % | 2.38 | 3.00 | 30 % | 14.5 |

- **10 sorts gagne le plus à 3 niveaux sur 4**, souvent de loin (niveau 80 : 33 % de victoires contre 4 à 12 % avec 5 à 8 sorts ; niveau 20 : 38 % contre 12 % avec 5 sorts).
- Les héros ne lancent que **2 à 3 sorts différents par combat**, quelle que soit la taille du build. Pourtant la taille compte : avec plus de sorts, l'IA trouve plus souvent **le** bon sort au bon moment (soin, contrôle, achèvement) ; un petit build centré sur un style perd ces sorts de secours.
- À 24 combats par case, l'écart-type est d'environ ±9 points : les différences entre 5, 6, 7 et 8 ne sont pas significatives, l'écart avec 10 l'est.
- À noter au passage : en Difficile, l'équipe automatique gagne très peu au niveau 50 (≈ 4 % même avec 10 sorts). Ce n'est pas lié à la taille des builds, mais mériterait une vérification de l'équilibrage Difficile (ou de l'IA en mode Auto).

## 2. Diversité des builds (analyse statique)

`tests/sim_taille_build_statique.gd` : pour chaque niveau et chaque taille N, sorts débloqués (hors sorts exclusifs), part emportée, sorts communs entre les builds proposés pour les 3 styles d'une classe, et part du build qui sert vraiment le style choisi.

| niveau | N | débloqués | part emportée | communs entre styles (sur N) | % du build commun | pureté du style |
|---|---|---|---|---|---|---|
| 10 | 10 | 7.3 | 100 % | 7.3 | 100 % | 35 % |
| 10 | 8 | 7.3 | 100 % | 7.1 | 98 % | 36 % |
| 10 | 7 | 7.3 | 96 % | 6.6 | 95 % | 37 % |
| 10 | 6 | 7.3 | 82 % | 5.2 | 87 % | 43 % |
| 10 | 5 | 7.3 | 68 % | 3.7 | 74 % | 49 % |
| 20 | 10 | 11.4 | 88 % | 9.1 | 91 % | 43 % |
| 20 | 8 | 11.4 | 70 % | 5.9 | 74 % | 53 % |
| 20 | 7 | 11.4 | 61 % | 4.6 | 66 % | 59 % |
| 20 | 6 | 11.4 | 53 % | 3.4 | 57 % | 66 % |
| 20 | 5 | 11.4 | 44 % | 2.2 | 44 % | 74 % |
| 30 | 10 | 14.6 | 68 % | 7.1 | 71 % | 53 % |
| 30 | 8 | 14.6 | 55 % | 4.2 | 53 % | 65 % |
| 30 | 7 | 14.6 | 48 % | 3.1 | 44 % | 71 % |
| 30 | 6 | 14.6 | 41 % | 2.2 | 36 % | 78 % |
| 30 | 5 | 14.6 | 34 % | 1.5 | 31 % | 83 % |
| 50 | 10 | 20.7 | 48 % | 4.4 | 44 % | 75 % |
| 50 | 8 | 20.7 | 39 % | 2.5 | 32 % | 85 % |
| 50 | 7 | 20.7 | 34 % | 2.1 | 30 % | 88 % |
| 50 | 6 | 20.7 | 29 % | 1.7 | 29 % | 89 % |
| 50 | 5 | 20.7 | 24 % | 1.5 | 29 % | 88 % |
| 80 | 10 | 27.3 | 37 % | 3.0 | 30 % | 88 % |
| 80 | 8 | 27.3 | 29 % | 2.1 | 26 % | 91 % |
| 80 | 7 | 27.3 | 26 % | 1.9 | 27 % | 91 % |
| 80 | 6 | 27.3 | 22 % | 1.7 | 28 % | 90 % |
| 80 | 5 | 27.3 | 18 % | 1.4 | 27 % | 88 % |

- **Niveau 20 (fin de la démo)** : avec 10 emplacements on emporte 88 % de ses sorts, et les builds des 3 styles sont identiques à 91 %. Les styles n'existent pas encore vraiment, quelle que soit la limite raisonnable (même à 6 : 57 % de sorts communs).
- **Dès le niveau 50**, les styles divergent déjà avec 10 emplacements (≈ 30 % de sorts communs, 75 à 90 % du build au service du style) : réduire n'apporte presque plus rien.

## 3. Pistes plutôt que de réduire la limite

1. **Garder 10 sorts.**
2. Pour que les styles existent dès le début : **plus de sorts avant le niveau 20** (aujourd'hui ≈ 11 en moyenne), pour que 10 emplacements soient un vrai choix pendant la démo.
3. **Récompenser la cohérence** plutôt que la contrainte : un bonus de style quand le build contient assez de sorts du style (ex. 5 sorts « Contrôle » → +10 % de durée de contrôle). Cela pousse à spécialiser sans affaiblir.
4. **IA du mode Auto** : elle ne lance que 2 à 3 sorts différents par combat ; la faire varier davantage rendrait les builds plus visibles en combat.

Reproduire : `godot --headless --path . -s tests/sim_taille_build.gd -- <N> <niveau> <combats> <Classe,Classe,Classe> <difficulté> <graine>` (≈ 12 s par combat en headless) et `godot --headless --path . -s tests/sim_taille_build_statique.gd`.
