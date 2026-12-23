# 08 — Consommables dans Équipements + PNJ acheteur de matériel

## Objectif
Créer la boucle économique des consommables : un **emplacement spécifique dans la fenêtre
Équipements**, des effets consommés à chaque combat, et un **PNJ qui achète du matériel contre de
l'or**. Chantier **phase 5/6** (règles + PNJ) — l'équilibrage exige une décision chiffrée
préalable.

## Spécification validée par Charlie
- Les consommables ne sont PAS du stuff : **emplacement spécifique** dans la fenêtre Équipements.
- **À chaque combat, l'effet se lance et débite une quantité de l'item** (automatique, début de
  combat).
- Exemples d'effets : + force (ou + intelligence), + vita, + drop, « invocation ennemie en plus et
  plus dure à battre » (pari volontaire, gain supérieur), extensible.
- **PNJ acheteur** : vend le matériel (stuff libre) contre de l'or, en priorité dans un village de
  la Sylve.

## État actuel (`zimut-2.0`)
- Inventaire et équipement : `data["inventory"]` (bag partagé) + `hero_equipment` par classe ;
  `ProgressionManager.equip_hero_item` gère les échanges (l'objet remplacé retourne à
  l'inventaire) ; forge (`ForgeUI`, broyage/fusion harmonisés) ; or et ressources déjà
  sauvegardés.
- Fenêtre Équipements : `TeamEquipmentUI.gd` (cases autour du portrait).
- La fiche Personnage a cinq onglets (PR #627) — voir `13_onglet_inventaire_personnage.md` pour
  l'onglet INVENTAIRE ; **les deux chantiers partagent la même structure de données**.

## Périmètre proposé
1. Modèle de données des consommables (id, effet, valeur, pile) + sauvegarde rétro-compatible.
2. Emplacement « Consommables » dans Équipements (par héros ou par équipe — à trancher ;
   proposer par héros).
3. Application au début de chaque combat : effet appliqué via le moteur (autorité des règles),
   quantité débitée, indicateur dans le bandeau de préparation ; consommable épuisé = plus
   d'effet, jamais de blocage.
4. PNJ acheteur : vente du **stuff libre** → or ; prix cohérents avec le broyage (ne pas créer
   deux économies contradictoires).

## Garde-fous
- Aucune suppression d'item sans action du joueur ; le débit est affiché explicitement.
- « Invocation ennemie en plus et plus dure » : effet optionnel, équilibrage chiffré avant
  livraison.

## Vérifications
- `godot --headless -s tests/test_combat.gd tests/test_progression.gd tests/test_forge_filtres.gd`
- Nouveau test : effet appliqué et quantité débitée une seule fois par combat ; vente du stuff
  libre seulement ; ancienne sauvegarde lisible.
