# 14 — « Équiper le meilleur » : n'utiliser que le stuff libre

## Objectif
Corriger le comportement du bouton **« Équiper le meilleur »** : il doit équiper **le meilleur
stuff parmi les items libres**, et **ne jamais retirer du stuff d'un personnage pour en équiper un
autre**.

## État actuel
- Le bouton est très utile mais son algorithme part du pool global d'items : il peut déséquiper un
  héros au profit d'un autre.
- Code concerné (à confirmer à l'implémentation) : équipement d'équipe `TeamEquipmentUI.gd`,
  `GearUi.gd`, règles d'objets `ItemRules.gd`, sélections d'équipe `TeamPresets.gd`,
  suggestions de passifs `Passives.suggest` (modèle de « suggestion » à suivre).

## Périmètre proposé
- Le pool de candidats = **stuff non équipé uniquement** (inventaire libre).
- Par héros : choisir le meilleur item libre pour chaque slot (comparaison par la métrique
  existante — EHP / dégâts / rôle), sans toucher à ce qu'il porte déjà, sauf si l'item libre est
  strictement meilleur.
- Si plusieurs héros convoquent le même item libre : résoudre par meilleur gain individuel (ordre
  de l'équipe), jamais par dépose d'un item équipé.
- Compte-rendu de l'action (toast ou liste : « 3 items posés, aucun retrait »).

## Garde-fous
- Aucune perte d'item possible : un item équipé ne bouge pas.
- Le broyage / la vente (`08`) ne sont jamais déclenchés par ce bouton.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_equipe_retour.gd tests/test_progression.gd`
- Nouveau test : équipe A + B équipés, un item libre supérieur → seul le héros concerné change ;
  aucun item équipé ne quitte son porteur dans tous les cas de figure (y compris équipes
  incomplètes et stuff insuffisant).
