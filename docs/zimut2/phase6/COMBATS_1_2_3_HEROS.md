# Phase 6 — Combats à un, deux et trois héros

## Ce que le joueur peut essayer

Les bonus s’appliquent aussi en jeu manuel. Le marqueur de combo et l’aperçu des dégâts utilisent les mêmes conditions que la résolution. Un état peut venir d’un allié. Les enchaînements demandent au même héros de lancer le premier sort pendant son tour.

| Classe | Décision |
| --- | --- |
| Tank | Après un étourdissement réussi, Lancer de bouclier gagne 35 % et peut affaiblir la cible pour le Mage. |
| Assassin | Profiter d’un dos exposé ou préparer Lame fatale sur une cible empoisonnée pour 20 % de bonus. |
| Chasseur | Piéger une approche avec le Glyphe d’entrave puis gagner 40 % sur Tir précis si le ralentissement a pris. Un tir direct reste intéressant pour achever ou tirer dans le dos. |
| Mage | Boule de feu gagne 25 % sur une cible affaiblie. Explosion gagne 25 % sur chaque cible ralentie dans la zone. |
| Heal | Bénédiction de vie soigne dans la durée et inflige 9 dégâts de base aux ennemis adjacents au bénéficiaire. Éclair sacré gagne 30 % après la bénédiction. Trait de lumière coûte 2 PA, reste limité à deux tirs et gagne 25 % sur une cible affaiblie. |
| Sylvain | Épine ou le poison de l’Assassin prépare Ronce, qui gagne 25 % contre une cible empoisonnée. |

Les sorts avancés conservent leurs combos et offrent une option distincte quand on dispose des deux sorts dans son jeu.

- Au niveau 15, Fouet épineux attire sa cible d’une case. Ronce la laisse sur place.
- Au niveau 38, Tir du chasseur repousse d’une case. Tir précis préserve le placement.
- Au niveau 44, Frappe sournoise ignore 15 % de la défense au contact. Lame fatale permet toujours de frapper à deux cases.

L’IA tient compte du renouvellement des états, des PA disponibles pour la suite et des occasions de survie. Dans les trois lieux pilotes, elle évite un retour immédiat à sa case de départ quand approche et repli se contredisent.

## Trois lieux de la Sylve

| Lieu | Solo | Duo | Trio |
| --- | --- | --- | --- |
| Tanière du sanglier | 1 sanglier | 2 sangliers | 3 sangliers |
| Embuscade sous les pins | 1 brigand et 1 archer | 1 brigand et 2 archers | 2 brigands et 2 archers |
| Meute de loups gris | 2 loups | 3 loups | 4 loups |

La formation dépend des héros admis au départ. Les invocations et les K.O. ne la modifient pas. Les renforts automatiques ne rapportent pas d’XP supplémentaire. La corne rituelle conserve son effet distinct. Les autres rencontres gardent leurs effectifs habituels.

À portée de mêlée, le sanglier peut frapper directement, y compris après une charge manquée. Les ennemis privilégient une cible accessible, tout en respectant provocation et invisibilité. Un archer bloqué par un arbre peut changer de cible.

### Résultats sur les lieux d’introduction

Chaque ligne regroupe 144 combats par variante. Les héros ont le niveau du lieu, 2 ou 3. Le compte de test déverrouille les emplacements nécessaires. Le relevé des PV en fin de combat inclut les soins.

| Héros | Tours moyens avant → après | Fin au premier tour avant → après | Tous les PV à la fin avant → après | Victoires après, mono / auto |
| --- | --- | --- | --- | --- |
| 1 | 3,98 → 3,92 | 0 → 0 | 73 → 59 | 144 / 144 |
| 2 | 2,50 → 3,29 | 7 → 0 | 89 → 53 | 144 / 144 |
| 3 | 1,92 → 3,11 | 30 → 0 | 105 → 49 | 144 / 144 |

### Groupes errants de référence

Chaque ligne regroupe 108 combats par variante. On affronte un ennemi de plus que le nombre de héros. Chaque héros reçoit ses points automatiques. L’équipe utilise le meilleur équipement du même tirage de butin par niveau. Ce scénario de test impose le niveau du groupe et son effectif sur les mêmes reliefs. Il ne modifie pas les groupes de la carte.

| Héros | Niveau | Victoires auto avant | Victoires mono après | Victoires auto après | Tours moyens auto après | Combos auto avant → après |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 10 | 64 | 26 | 76 | 5,01 | 22 → 176 |
| 2 | 10 | 90 | 44 | 94 | 5,07 | 26 → 338 |
| 3 | 20 | 101 | 63 | 102 | 4,66 | 82 → 381 |

Détail en solo sur 18 combats par classe et par variante.

| Héros seul au niveau 10 | Victoires auto avant | Victoires auto après | Victoires mono après |
| --- | --- | --- | --- |
| Tank | 16 | 16 | 10 |
| Assassin | 8 | 11 | 2 |
| Chasseur | 14 | 16 | 13 |
| Mage | 11 | 10 | 0 |
| Heal | 0 | 7 | 0 |
| Sylvain | 15 | 16 | 1 |

## Méthode et limites

- Comparaison locale sous Godot 4.8 sans rendu. Le projet de test utilise le moteur de combat, les données, le terrain et le calcul des arènes ISO du dépôt. Les services de présentation, le son et les dépendances hors combat sont isolés. Le placement initial vient de `init_entities`, sans second tirage ISO ni placement manuel.
- Référence avant modification sur `5cd1393d`. La branche de livraison inclut les fusions #750 et #751. Elles ajoutent notamment le signal visuel d’esquive. Les mesures de la version finale utilisent `72aa2c0e` avec les changements de ce lot.
- Six équipes par taille, en faisant tourner la classe de tête et ses voisines dans `HeroUnlock.ACTIVE_CLASSES`. Trois sites, deux plateaux, quatre graines par lieu d’introduction ou trois par groupe errant. Ce sous-ensemble ne couvre pas toutes les équipes possibles.
- Le témoin `mono` garde ses déplacements et une attaque de référence par héros. Le mode `auto` utilise toute la palette. Un combo compté correspond à un lancement avec bonus disponible sur au moins une cible. L’écart entre les deux stratégies comprend les soins, les invocations et les autres sorts. Pour isoler le changement de version, comparer les colonnes auto avant et après.
- Les séries ne mesurent ni le ressenti ni le temps d’image sur Android. À vérifier en jeu sur téléphone, notamment la lisibilité des charges simultanées, le Heal isolé et les possibilités de repli des trios.

## Reproduire depuis prototype/zimut

```bash
godot --headless --path . -s res://tests/test_phase6_sylve.gd
for taille in 1 2 3
do
  for mode in auto mono
  do
    godot --headless --path . -s res://tests/sim_phase6_sylve.gd -- 4 "$mode" "$taille"
    godot --headless --path . -s res://tests/sim_phase6_sylve.gd -- 3 "$mode" "$taille" palier
  done
done
```

Pour la référence, utiliser ces deux scripts de test avec le code et les données de l’ancienne version et exécuter uniquement les simulations. Les assertions des nouvelles règles ciblent la version modifiée.
