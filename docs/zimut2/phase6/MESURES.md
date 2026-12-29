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

Le duo Tank et Chasseur est au niveau 12. Il tire un lot d’objets par niveau du 1 au 12 avec la graine 61234 et utilise l’équipement automatique, soit 15 pièces équipées. Le test réinitialise les identifiants avant chaque essai, car le comportement des sbires en dépend. En ISO, il reconstruit la géométrie de la quatrième salle de la Forêt, applique les PV du mode ISO, utilise les monstres procéduraux et fixe la graine du placement.

Dès que le Gardien annonce les racines, le héros tente de sortir des cases rouges ou privilégie une frappe directe sur le Gardien. Après sa sortie, il peut se soigner ou attaquer les sbires. Les deux réponses peuvent réduire la défense du Gardien de 40 %. Quand les racines ne touchent personne, il perd aussi un tour.

### Quatre exemples de victoire

Le contrôle exige le contre prévu, la fin de la salle, la première victoire, un gain d’or et la cohérence entre la Pierre reçue et le tirage. Le résultat est enregistré en mémoire.

| Plateau | Premier héros | Sortir de la zone | Briser les racines par des frappes |
|---|---|---|---|
| Classique | Tank | 5 rounds, graine 803 | 5 rounds, graine 803 |
| ISO | Chasseur | 10 rounds, graine 809 | 6 rounds, graine 822 |

Ces exemples ont été retenus pour vérifier que chaque réponse est jouable. En ISO, le placement diffère entre ces deux exemples. Ils ne mesurent ni l’avantage d’une réponse sur l’autre ni la difficulté moyenne.

### Série ISO avec les défaites

```sh
godot --headless --path . -s tests/sim_phase6_gardien.gd -- serie_iso
```

La série utilise les graines 802 à 823 et les deux ordres du duo. Pour chacun des 44 départs, les deux stratégies jouent sur le même placement. Un combat inachevé ou une action refusée fait échouer le contrôle. Une défaite est un résultat valide.

| Consigne | Combats | Victoires | Contres réalisés | Victoires avec le contre prévu |
|---|---:|---:|---:|---:|
| Sortie | 44 | 6 | 14 | 2 |
| Frappe | 44 | 9 | 8 | 2 |

Sur les 44 départs, les deux consignes gagnent dans 6 cas. La frappe l’emporte seule dans 3 cas. Aucun départ ne donne une victoire à la seule sortie. Les deux stratégies échouent dans 35 cas. Une victoire peut survenir sans que le contre soit réalisé, par exemple si le Gardien tombe avant la résolution des racines.

Le placement initial et la capacité du duo à survivre jusqu’aux racines restent à examiner en jeu. Ces essais concernent un duo et un équipement précis. Ils ne mesurent ni le taux de victoire des joueurs ni le confort tactile. Une série exploratoire antérieure a donné 8 victoires sur 88, mais le planificateur et les actions autorisées après la sortie ont aussi évolué. La différence ne permet donc pas d’isoler l’effet de l’étourdissement.

### Grouper avant le combat

Le bouton **Grouper** est disponible à deux ou trois héros, dans la quatrième salle du premier donjon de la Forêt en ISO. Il propose une disposition à partir des cases bleues et des cases de départ des héros. Il privilégie la proximité entre alliés et une position du Tank plus près des ennemis. La distance est mesurée sur la grille et ne tient pas compte des détours autour des obstacles. Le placement initial reste aléatoire et le combat automatique conserve ce tirage.

**Annuler** restaure les positions et les cases bleues avant la proposition. Une modification manuelle ou une relance remplace cette proposition. **Déjà groupés** indique que le calcul conserve les positions actuelles. Seul **Prêt** lance le combat.

Depuis le répertoire du jeu importé, avec Godot 4.7.2, le premier test contrôle le placement sur 100 duos et 100 trios. Les deux simulations requièrent aussi les racines de la PR 726. Elles rejouent les mêmes 44 départs et deux réactions par départ. Le tirage des cases bleues utilise le générateur du placement après le tirage des combattants, pour reproduire les essais.

```sh
godot --headless --path . -s tests/test_phase6_formation.gd
godot --headless --path . -s tests/sim_phase6_gardien.gd -- serie_iso
godot --headless --path . -s tests/sim_phase6_gardien.gd -- formation_iso
```

| Consigne | Combats par variante | Victoires au départ initial | Victoires après regroupement | Défaites devenues victoires | Victoires devenues défaites |
|---|---:|---:|---:|---:|---:|
| Sortie | 44 | 6 | 9 | 7 | 4 |
| Frappe | 44 | 9 | 10 | 5 | 4 |
| Ensemble | 88 | 15 | 19 | 12 | 8 |

Les deux placements gagnent dans 7 cas et perdent dans 61 cas. Le regroupement change donc l’issue dans les deux sens. Les 88 situations ne sont pas indépendantes et ne concernent que le duo Tank et Chasseur de niveau 12. Elles ne suffisent pas à valider la difficulté du Gardien pour les joueurs.

Le contrôle du placement donne 188 propositions différentes sur 200 essais, sans modification des positions ennemies ni des statistiques. Vérifier sur Android le confort des trois boutons, l’annulation avant le combat, le déplacement manuel après regroupement et la relance.
