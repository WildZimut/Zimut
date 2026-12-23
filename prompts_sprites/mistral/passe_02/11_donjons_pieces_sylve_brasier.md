# 11 — Donjons : pièces maîtresses de la Sylve et du Brasier (priorité)

## Objectif
Faire avancer les décors de donjons avec la priorité fixée par le propriétaire : **la Sylve et
Terre de Cendre (Brasier) d'abord**. Ce sont les deux seules nations disposant de salles
maîtresses (`AdvIsoPiece.ROOM_ART`) : enrichir leurs 8 salles avant d'étendre la table aux autres
nations.

## État actuel
- `AdvIsoRoom` : kit modulaire complet (dalles, murs, piliers, porte, torches, bannières, autel /
  trône, textures dessinées par code, palettes des 12 nations).
- `AdvIsoPiece` : pièces « écran entier » (trône, cachot, bibliothèque) avec rosaces (`IsoInlay`)
  et frontons ; `ROOM_ART` = 4 thèmes Sylve (serre, bibliothèque, trône, arbre ancien) + 4
  Brasier (forge, cachot, trône, volcan). Les autres nations retombent sur le kit générique sans
  emblème ni fronton.
- Salles hautes (château, donjon final) vs salles basses (paliers intermédiaires) : pierre plus
  sombre, mousse, autel au lieu du trône.

## Périmètre proposé
1. **Enrichir les 8 salles existantes** Sylve + Brasier : une pièce maîtresse et ses émaux par
   salle, motivées par la nation (lotus/grimoire/cerf/ancien et enclume/cage/bélier/œuf déjà
   posés — à étendre aux 4 salles de chaque palier, et harmoniser thèmes ↔ paliers).
2. **Varier les accessoires** par palier (`SAL_ROLES` des planches `<nation>_salles` : sarcophage,
   cage, crânes, éboulis… déjà décrits dans `salles_et_abords.md`, cf. `passe_01/`).
3. Étendre ensuite `ROOM_ART` aux autres nations (chantier suivant, hors priorité).

## Garde-fous
- Plateau de combat jamais masqué ni empiété (règle des lots précédents : « sans empiéter sur le
  plateau »).
- Déterminisme conservé (graine = biome + type + salle).
- Collisions inchangées dans les deux qualités graphiques.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_dungeon_salles.gd tests/test_cimes_donjons.gd`
- Captures : `tests/shot_iso_combat.gd` / `shot_donjon_3d.gd` comparées par palier.
