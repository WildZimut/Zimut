# 07 — Sylve : compléter les intérieurs et les identifier sur la carte (PNJ de quêtes)

## Objectif
Étendre les bâtisses visitables, les rendre identifiables sur la carte, et y installer des PNJ qui
**donnent / reçoivent des quêtes**.

## État actuel
- Intérieurs visitables : 2 sur 4 ateliers définis dans `AdvIsoSettlement.WORKSHOPS`
  (`art_forge`, `art_alchimiste` ; il reste **boulangerie** et **boutique** — planches déjà
  disponibles). Poses de travail animées des artisans (lot 3), seuils reliés aux sentiers.
- PNJ actuels : Aldric (druide, arrivée dans la Sylve) + un habitant par village
  (`Quests.npcs_of`) ; les autres habitants sont décoratifs.
- **Problème identifié par le propriétaire** : les bâtisses visitables ne sont pas identifiables
  sur la carte.

## Périmètre proposé
1. **Identifier sur la carte** : marqueur/enseigne visible sur les bâtisses à intérieur visitable
   (icône au-dessus du seuil, style cohérent avec les lieux d'intérêt), + sur la mini-carte.
2. **Compléter les intérieurs** : boulangerie et boutique (réutiliser le lot 3 : `AdvIsoInterior`,
   poses de travail, répliques).
3. **PNJ de quêtes** : chaque atelier/intérieur héberge un PNJ qui donne ou reçoit des quêtes
   (chaîne du même type qu'Aldric). Contenu à définir par métier — le propriétaire opte d'abord
   pour des PNJ donneurs/receveurs de quêtes plutôt que des marchands (les achats sont traités
   dans `08_consommables_equipements.md`).

## Garde-fous
- Aucun déplacement de lieu ni de porte ; le planificateur `AdvIsoSettlement` reste maître des
  emprises.
- Quêtes : même mécanique que `Quests.gd` (une chaîne active à la fois par PNJ).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_sylve_settlements.gd tests/test_p7_villages.gd`
- Nouveau test : chaque village expose ses bâtisses visitables avec marqueur, seuil atteignable,
  PNJ de quête présent et chaîne active possible.
