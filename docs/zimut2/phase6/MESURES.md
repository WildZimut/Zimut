# Les choix qui changent le combat en Sylve

Série du 29 décembre 2026 sur la branche `zimut-2.0` à `b13330de`. Le script de mesure utilise Godot 4.7.2, la difficulté normale et des héros seuls, au niveau du lieu, sans équipement ajouté. Le protocole est décrit dans [la recette des trois rencontres](SYLVE.md).

## Résultat principal

Avec les six classes et les deux plateaux, l’IA gagne 719 fois sur 720 avec le catalogue disponible et 708 fois en ne conservant qu’une attaque. La différence se concentre sur le Mage. Pour les autres classes, le choix des sorts influe surtout sur les PV conservés et la durée du combat. Les déplacements et l’orientation restent automatiques dans les deux séries.

| Classe | Victoires sur 120, tous les sorts | Victoires sur 120, une attaque | PV moyens en fin de combat, tous / un | Attaque du témoin | Part des lancements dans la série complète |
|---|---:|---:|---:|---|---:|
| Assassin | 120 | 120 | 85,3 % / 73,8 % | Lame fatale | 44,7 % |
| Chasseur | 120 | 120 | 96,7 % / 96,9 % | Tir précis | 98,5 % |
| Heal | 120 | 120 | 79,9 % / 64,5 % | Éclair sacré | 87,4 % |
| Mage | 119 | 108 | 76,4 % / 56,6 % | Boule de feu | 45,3 % |
| Sylvain | 120 | 120 | 93,8 % / 82,4 % | Ronce | 61,5 % |
| Tank | 120 | 120 | 96,4 % / 92,5 % | Coup de bouclier | 59,8 % |

Les pourcentages de PV sont des moyennes des fractions individuelles, défaites incluses. Le témoin utilise une attaque fréquente de chaque classe, sans modifier les statistiques. L’écart mesuré dépend du choix de cette attaque.

## Trois situations à rejouer

| Lieu | Victoires sur 240, tous / un | Rounds médians, tous / un | 95e centile, tous / un | PV moyens, tous / un |
|---|---:|---:|---:|---:|
| Tanière du sanglier | 240 / 240 | 4 / 5 | 7 / 7 | 99,5 % / 98,2 % |
| Embuscade sous les pins | 239 / 235 | 4 / 5 | 8 / 8 | 77,8 % / 64,4 % |
| Meute de loups gris | 240 / 233 | 3 / 4 | 5 / 7 | 86,9 % / 70,8 % |

- **Charge du sanglier.** Sur les 240 mêmes départs, masquer l’annonce à l’IA pendant ses décisions fait passer les fins à pleine vie de 235 à 145 et les PV moyens de 99,5 % à 88,1 %. Les deux séries donnent 240 victoires. La charge est annoncée dans 216 combats de chaque série. Son effet se voit sur les dégâts subis.
- **Embuscade.** Le Mage en ISO perd à la graine 811. Le Sylvain sur le plateau classique passe une activation sans action à la graine 671 et gagne ensuite. L’écart maximal de victoires entre classes est de 5 points avec tous les sorts. Aucun dépassement de tours ni aucune action refusée sur les trois séries.
- **Diversité.** L’Assassin joue 56 enchaînements sur 66 occasions et le Mage déclenche 18 réactions de terrain sur 27 occasions. Une occasion correspond à un lancement pour lequel au moins une option compatible est jouable depuis la position courante, PA disponibles. Les déplacements hypothétiques sont exclus. Ces données concernent le solo aux niveaux 2 et 3. Elles ne mesurent pas la coordination entre joueurs.

La priorité de la recette est de comparer un tir direct à une intervention sur la charge avec le Chasseur, puis de vérifier si le Heal trouve une alternative utile à Éclair sacré. Les deux dépassent le seuil de 70 %. Avant de durcir les rencontres, observer si les joueurs comprennent le danger et tentent une deuxième approche. Les pourcentages de victoire de l’IA ne mesurent pas le plaisir de jeu.

## Reproduction

Depuis `prototype/zimut` après import, chaque exécution utilise les mêmes graines. Le script ne charge et n’écrit aucun emplacement de sauvegarde.

```sh
godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20 auto
godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20 mono
godot --headless --path . -s tests/sim_phase6_sylve.gd -- 20 sans_annonce
```

Les deux premières commandes produisent 720 combats chacune. La dernière se limite aux 240 combats du sanglier. Elle retire temporairement les seules annonces de charge de la liste consultée par le planificateur du héros et les restaure avant toute action. Elle maintient le trajet de la charge, sa résolution et tous les sorts.

Les lignes `P6` donnent les essais individuels. `BILAN` regroupe par lieu, plateau et classe. `ÉCART` compare le meilleur et le moins bon taux de victoire par lieu et plateau. Les temps correspondent au moteur sans animation, calcul des indicateurs compris. Pour la série complète, la médiane locale est de 77,8 ms par combat et le p95 de 150,7 ms. Ces valeurs dépendent de la charge de la machine. Elles ne permettent aucune estimation de la fluidité Android.

## Gardien de la Sylve

Cette recette complémentaire requiert le mécanisme de la [PR 726](https://github.com/WildZimut/Zimut/pull/726). Sans celui-ci, le script signale explicitement le prérequis et sort avec le code 2.

```sh
godot --headless --path . -s tests/sim_phase6_gardien.gd
```

Le test forme un duo Tank et Chasseur de niveau 12. Il tire un lot d’objets par niveau du 1 au 12 avec la graine 61234 et utilise l’équipement automatique, soit 15 pièces équipées. Il lance le vrai combat de la quatrième salle avec la graine 802 et réinitialise les identifiants avant chaque essai, car le comportement des sbires en dépend. L’ordre du duo est le même pour les deux stratégies sur un même plateau.

| Configuration du moteur | Premier héros | Sortir de la zone | Briser les racines par des frappes |
|---|---|---|---|
| Classique | Tank | Victoire en 14 rounds | Victoire en 10 rounds |
| Règles ISO | Chasseur | Victoire en 6 rounds | Victoire en 5 rounds |

La décision change pendant la fenêtre des racines. Pour la sortie, le héros quitte la zone et conserve sa position. Pour la frappe, il privilégie un sort d’attaque jouable sur le Gardien. Le contrôle exige une vraie fenêtre de faiblesse avant la victoire, une salle terminée, un gain d’or et la cohérence entre la Pierre reçue et le tirage. Le résultat est enregistré en mémoire.

Il s’agit de scénarios gagnants sélectionnés pour tester les deux réponses. Les essais exploratoires ont aussi produit des défaites, en particulier sans équipement. Ne pas comparer la vitesse des deux plateaux à partir de ces quatre cas. La disposition réelle d’une salle à l’écran et les actions au toucher sont hors du périmètre du simulateur.
