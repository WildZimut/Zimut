# Phase 6 · Heal solo et rencontres ordinaires

## À essayer en jeu

| Situation | Comportement attendu | Comment y répondre |
|---|---|---|
| Heal seul au départ du combat, à 65 % de PV ou moins | Le premier soin direct qui lui rend des PV sous ce seuil ou au seuil donne 16 points de résistance physique et magique pour un tour. | Garder 1 PA pour Gouttes de rosée dès son déblocage, ou utiliser Toucher guérisseur avant de riposter. |
| Deux tirs identiques à la suite | Un adversaire peut chercher les hautes herbes, casser la ligne de vue ou attirer le tireur auprès d'un partenaire. | Varier les sorts, changer d'angle ou neutraliser le partenaire. |
| Deux frappes identiques au contact | Un adversaire équipé pour le faire peut repousser ou ralentir le héros. | Conserver des PM, prévoir un tir ou se placer pour éviter une collision. |
| Deux monstres de part et d'autre du héros | La tenaille devient prioritaire. | Déplacer ou étourdir un des deux monstres. |
| Un monstre à 35 % de PV ou moins | Un partenaire disposant d'un soin peut lui porter secours. | Couper la ligne de soin ou achever la cible avant le tour du soigneur. |
| Un glyphe hostile barre un chemin | Le monstre évalue la traversée. Un glyphe déjà déclenché sur lui ce tour ne le dissuade plus. | Poser le glyphe sur le passage qui oblige à choisir entre un détour et le risque. |

Le bonus du Heal dépend du groupe initial. Une invocation ne le supprime pas. La perte d’un coéquipier ne le débloque pas. Les soins périodiques seuls ne le déclenchent pas. Les statuts existants conservent la valeur la plus forte sans addition.

Les réponses tactiques des monstres ordinaires commencent en difficulté Normal. Elles interviennent dans le choix d'une action légale, sans modifier la puissance des attaques, les PA, les PM, les effectifs ni l'XP. Un autre sort lancé rompt la série. Un aperçu et une tentative invalide ne comptent pas. Le joueur peut continuer à employer le même sort. Les trois rencontres à rôles de la Sylve gardent leurs scénarios. Les boss conservent leurs mécaniques propres.

## Vérification reproductible

Depuis `prototype/zimut`, avec les ressources importées, exécuter les commandes suivantes.

```bash
godot --headless --path . -s res://tests/test_phase6_sylve.gd
godot --headless --path . -s res://tests/test_phase6_movement.gd
for taille in 1 2 3
do
  for mode in auto mono
  do
    godot --headless --path . -s res://tests/sim_phase6_sylve.gd -- 3 "$mode" "$taille" palier_carte
  done
done
```

Le test des nations vérifie l'ouverture d'un groupe errant dans chaque nation sur les deux types de plateau. Il ne couvre pas l'équilibre de chaque nation à haut niveau.

La simulation utilise six compositions par taille, trois graines sur trois terrains de la Sylve, en classique et en ISO. Chaque série comporte 108 combats. Les niveaux sont 10 en solo et en duo, 20 en trio. Le mode `mono` laisse les déplacements à l'IA et limite chaque héros à une attaque de référence. Le mode `auto` utilise toute la palette.

Le paramètre `palier_carte` reprend le multiplicateur de PV de la carte ISO. Les groupes atteignent déjà la limite de la partie progressive, soit un ennemi de plus que de héros. L'ancien paramètre `palier` reste disponible pour reproduire les mesures historiques. Pour comparer deux révisions, lancer le même simulateur sur les deux moteurs. Le placement manuel, le second tirage de départ ISO, l'animation et le confort sur téléphone restent à contrôler en jeu.
