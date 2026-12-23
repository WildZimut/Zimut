# 07 — Intérieurs : compléter, identifier sur la carte, PNJ de quêtes

## Objectif
Étendre les bâtisses visitables, les rendre identifiables sur la carte, et y installer des PNJ qui
**donnent / reçoivent des quêtes** (choix de Charlie pour le contenu de ces intérieurs).
Chantier **phase 6** (PNJ / interactions), PR séparée.

## État actuel (vérifié sur `zimut-2.0`)
- Intérieurs visitables : **2** (`AdvIsoInterior.INTERIORS` = forge, herboristerie), déclenchés
  par les kinds de bâtisses (`art_forge`, `echoppe`, `art_boutique`, `art_alchimiste`…) —
  `AdvIsoSettlement.WORKSHOPS` en définit 4 : il manque **boulangerie** et **boutique** en tant
  qu'intérieurs dédiés.
- Le doc du moteur prévoit « les services des artisans s'y grefferont progressivement (P7.5) ».
- PNJ actuels : Aldric + un habitant par village (`Quests.npcs_of`) ; le reste est décoratif
  (`AdvIsoVillagerLife`).
- **Problème soulevé par Charlie** : les bâtisses visitables ne sont pas identifiables sur la
  carte.

## Périmètre proposé
1. **Identification sur la carte** : enseigne/marqueur visible au-dessus des bâtisses à intérieur
   (icône cohérente avec les lieux d'intérêt) + mini-carte.
2. **Compléter les intérieurs** : boulangerie et boutique (réutiliser le mécanisme
   `AdvIsoInterior` : image, seuil praticable validé par la scène, points d'intérêt).
3. **PNJ de quêtes** : un PNJ par intérieur qui donne ou reçoit des quêtes, chaîne du même type
   que `Quests.gd` (une chaîne active à la fois par PNJ). Les achats/ventes sont traités dans
   `08_consommables_equipements.md` — ne pas doubler.

## Garde-fous
- Aucun déplacement de lieu ni de porte ; `AdvIsoSettlement` reste maître des emprises.
- PR séparée PNJ / interactions (règle phase 6) ; le décor reste du périmètre phase 3.

## Vérifications
- `godot --headless -s tests/test_p7_interieurs.gd tests/test_p7_villages.gd tests/test_sylve_settlements.gd`
- Nouveau test : chaque village expose ses bâtisses visitables avec marqueur, seuil atteignable,
  PNJ de quête actif.
