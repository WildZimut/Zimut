# 08 — Consommables dans Équipements + PNJ acheteur de matériel

## Objectif
Créer la boucle économique autour des consommables : un **emplacement spécifique dans la fenêtre
Équipements**, des effets consommés à chaque combat, et un **PNJ villageois qui achète du
matériel contre de l'or**.

## Spécification validée par le propriétaire
- Les consommables ne sont PAS du stuff : ils ont un **emplacement spécifique** dans la fenêtre
  Équipements.
- **À chaque combat, l'effet se lance et débite une quantité de l'item** (automatique, au début du
  combat).
- Exemples d'effets attendus :
  - + de force (ou + d'intelligence) pour le combat ;
  - + de vita (PV max pour le combat) ;
  - + de drop (chances de butin) ;
  - « invocation ennemie en plus et plus dure à battre » — **risque** volontaire pour un gain
    supérieur (type pari, à équilibrer) ;
  - extensible (d'autres effets après).
- Un **PNJ** (village, Sylve en priorité) **achète du matériel** (stuff libre) contre de l'or.

## État actuel à étudier
- Équipement : `TeamEquipmentUI.gd`, `ItemRules.gd`, `Builds.gd`, stuff dans `data/stuff.txt` ;
  forge (`ForgeUI.gd`) pour la fabrication / amélioration / broyage (fusion, broyage récemment
  harmonisés).
- Or et ressources : `ProgressionManager.gd` (production d'empire, spécialités V59), bourses déjà
  sauvegardées.
- L'inventaire des items non-stuff n'existe pas encore (voir `13_onglet_inventaire_personnage.md`
  pour l'onglet INVENTAIRE de la fenêtre Personnage — les deux chantiers doivent s'aligner sur la
  même structure de données).

## Périmètre proposé
1. Modèle de données des consommables (id, effet, valeur, pile) + sauvegarde rétro-compatible.
2. Emplacement « Consommables » dans la fenêtre Équipements (par héros ? ou par équipe — à
   trancher à l'implémentation ; proposer par héros pour coller à la fenêtre).
3. Application au début de chaque combat : effet appliqué aux stats du combat, quantité débitée,
   indicateur visible (icône + effet dans le bandeau de préparation), et consommable épuisé =
   plus d'effet (jamais de blocage du combat).
4. PNJ acheteur : interface de vente du stuff libre → or (prix selon niveau / rareté, même
   économie que le broyage à recalibrer pour ne pas décréter deux prix contradictoires).

## Garde-fous
- Aucune suppression d'item sans action du joueur ; le débit de consommable est affiché
  explicitement.
- Équilibrage des effets en fin de chantier (le pari « invocation en plus » doit rester optionnel).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_combat.gd tests/test_progression.gd tests/test_forge_filtres.gd`
- Nouveau test : effet appliqué et quantité débitée à chaque combat (pas de double débit), vente
  du stuff libre seulement (le stuff équipé n'est jamais vendable), sauvegarde ancienne lisible.
