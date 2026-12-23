# 14 — « Équiper le meilleur » : n'utiliser que le stuff libre

## Objectif
Corriger le bouton **« Équiper le meilleur »** : il doit équiper le meilleur stuff **parmi les
items libres**, et **ne jamais retirer du stuff d'un personnage pour en équiper un autre**.

## État actuel (vérifié sur `zimut-2.0`) — cause exacte
- Bouton : `TeamEquipmentUI.gd:148` → `ProgressionManager.auto_equip(_save)`.
- `ProgressionManager._auto_equip_classes` (ProgressionManager.gd:4585) boucle jusqu'à 80 fois :
  elle prend le meilleur item de `data["inventory"]` (donc des items **libres**) pour le héros au
  meilleur gain… mais `equip_hero_item` **remet dans l'inventaire l'objet que le héros venait de
  porter**. Au tour de boucle suivant, cet objet fraîchement déséquipé redevient candidat et peut
  être équipé sur **un autre héros** : l'algorithme fait donc circuler le stuff déjà porté d'un
  personnage à l'autre (cascade), ce que Charlie refuse.

## Périmètre proposé
- Candidats = items **libres au début de l'action uniquement**.
- Un item qu'un héros enlève pendant l'action est **exclu** des candidats pour les autres héros
  (marquer les items déplacés, ou interdire l'équipement d'un item sorti d'un équipement pendant
  la même passe).
- Par héros : ne remplacer un slot que si l'item libre est strictement meilleur (métrique
  `ItemRules.power` actuelle) ; règles 2 mains/bouclier conservées.
- Compte-rendu de l'action (toast : « 3 objets posés, aucun retrait »).

## Garde-fous
- Aucune perte d'item ; un item équipé ne bouge pas de porteur.
- Aucun lien avec broyage/vente (`08`) : jamais déclenché par ce bouton.

## Vérifications
- `godot --headless -s tests/test_progression.gd`
- Nouveau test : deux héros équipés + un item libre supérieur → seul le héros concerné change ;
  dans tous les cas de figure (équipes incomplètes, stuff insuffisant, arme 2 mains), aucun item
  équipé ne change de porteur.
