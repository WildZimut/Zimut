# Sylve — recette des trois rencontres pilotes

## Vérifier sur Android

Télécharger l'artefact **Zimut-debug** de la PR 6.1. Utiliser une partie de test où les lieux ne sont pas déjà terminés. Garder une copie avant la première victoire pour comparer les vues. Les coordonnées indiquées sont celles de la Sylve libre. Les planches historiques peuvent différer.

| Lieu | Manipulation | Résultat attendu |
|---|---|---|
| Tanière du sanglier, niv. 2 (8,15) | Laisser le sanglier s'aligner, puis sortir de la ligne rouge. Recommencer en restant dedans. Chercher à placer un rocher derrière soi. | Il ne corrige jamais sa trajectoire. Il paie le tacle et l'eau, s'arrête au premier contact, perd son tour de résolution sur un échec et se blesse contre un obstacle réel. Une immobilisation ou un déplacement interrompt la charge. |
| Embuscade sous les pins, niv. 2 (16,10) | Viser l'archer à travers le brigand puis essayer de côté. Bloquer la ligne de vue, ou se placer au contact du tireur. | La garde peut fournir le couvert normal. L'archer recherche une case de tir à 2–5 cases, privilégie les herbes et ne tire pas à travers les arbres. |
| Meute de loups gris, niv. 3 (21,16) | Comparer un espace ouvert avec un passage étroit. Éliminer un seul loup. Si possible, séparer deux alliés ou une invocation. | Les loups privilégient les proies isolées, cherchent des côtés opposés. Le survivant renonce à une attaque pour se remettre à distance puis reprend la chasse. |

En ISO, approcher le lieu, utiliser le bouton contextuel, accepter et vérifier le placement sur la carte. Pour le plateau Tactique, ouvrir le même lieu en Aventure 3D puis valider l'équipe. Le mode Tactique hors Aventure conserve ses rencontres habituelles. Refuser un défi, perdre, réessayer puis gagner. Vérifier la clé de lieu, le butin, le bestiaire et la position après reprise. Contrôler aussi le premier groupe errant voisin et le donjon. Répéter en Économie, Haute, Ultra. Vérifier en particulier la lisibilité des hachures avec un sort sélectionné et les PM réellement consommés.

## Mesure sur le moteur

Godot 4.7.2, depuis `prototype/zimut` après import. Tests sans écriture de slot.

```sh
godot --headless --path . -s tests/test_phase6_sylve.gd
godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20
```

Le contrôle court est inscrit à la CI. Le second script imprime une ligne JSON préfixée par P6 par combat. Il rejoue `TurnManager.plan`, les tours, déplacements et lancements du moteur avec six héros seuls, sans équipement ajouté, niveau du lieu, difficulté normale. Pour chaque rencontre, 20 graines par classe sur plateau classique et 20 sur les obstacles calculés par `IsoCombat.layout`. Les départs utilisent le tirage du moteur, sans la redistribution supplémentaire de la scène ISO ni placement manuel. Les animations et temps de réflexion sont exclus. Un dépassement de 40 rounds ou 300 activations est signalé. Les tests de scènes sont distincts.

Mesures locales du 28 décembre 2026 sur la branche 6.1 seule, après réintroduction des obstacles classiques. Les PR 6.2 et 6.3 sont indépendantes.

| Rencontre | Victoires automatiques | Tours moyens | Médiane | p95 | Hors délai |
|---|---:|---:|---:|---:|---:|
| Sanglier | 240/240 | 4,01 | 4 | 7 | 0 |
| Embuscade | 237/240 | 4,61 | 4 | 8 | 0 |
| Loups | 240/240 | 3,55 | 3 | 5 | 0 |

- Charge annoncée dans 220 combats sur 240. Les contrôles et les victoires rapides peuvent l'empêcher. Le héros finit en moyenne à 95 % de ses PV dans la Tanière. Vérifier avec des débutants si les conséquences d'une mauvaise décision sont perceptibles.
- Les défaites surviennent dans l'embuscade avec le Heal sur grille classique (graine 681) et le Mage en ISO (741 et 811). Le Heal y joue 7,7 tours en moyenne, le Chasseur 2,8. Examiner les replays avant de modifier les statistiques.
- Le Chasseur a lancé Tir précis 219 fois sur 219 contre le sanglier et 271 fois sur 271 contre les brigands. Au niveau 2, ses deux autres sorts sont un soin et un glyphe. Piste suivante, comparer l'avantage d'un glyphe posé dans la ligne de charge avec un tir direct. Le taux de victoire ne mesure ni la créativité ni le plaisir ressenti.

## Périmètre et limites

Ces profils sont associés aux seuls lieux résolus de la Sylve. Les définitions existantes Loup et Gobelin restent les bases de calcul des caractéristiques et récompenses. Facteurs de PV appliqués après difficulté, sanglier 1,15, garde 0,60, archer 0,45, loups 0,60. Les pilotes ne reçoivent ni la majoration de PV ISO ni les PM dynamiques ni une deuxième annonce générique. La corne rituelle reste un pari supplémentaire. Le nombre d'ennemis peut modifier le gain par rencontre. Aucun changement de formule globale, de modèle 3D ni de format de sauvegarde.

Les textures du sanglier moussu, du bandit, de l'archer et du loup proviennent du jeu. Le sanglier réutilise une image de carte en pose ouverte, sans planche d'animation dédiée. Les tests headless ne valident pas son rendu, les performances Android ou le confort tactile.
