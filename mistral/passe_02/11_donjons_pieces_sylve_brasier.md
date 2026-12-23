# 11 — Donjons : pièces maîtresses de la Sylve et du Brasier (priorité)

## Objectif
Faire avancer les décors de donjon avec la priorité fixée par Charlie : **la Sylve et Terre de
Cendre (Brasier) d'abord** — enrichir leurs salles maîtresses avant d'étendre la table aux autres
zones. Rattaché à la **phase 3** (monde), dans le sillage de
[passe_01/AUDIT_DECORS_DONJON.md](passe_01/AUDIT_DECORS_DONJON.md) (52 salles rendues, verdicts
par zone) et de la recette D1–D8 (`docs/zimut2/phase3/RECETTE_DONJON.md`) : **choisir une salle
pilote avec Charlie** avant de généraliser.

## État actuel (vérifié sur `zimut-2.0`)
- `AdvIsoPiece.ROOM_ART` : pièces maîtresses (rosaces `IsoInlay`, frontons) uniquement pour
  **Forêt** (serre, bibliothèque, trône, arbre ancien) et **Brasier** (forge, cachot, trône,
  volcan). Les autres zones retombent sur le kit générique.
- Les 52 salles (13 zones × 4) se rendent via `AdvIsoRoom.build` (kit modulaire, palettes par
  zone) ; l'audit visuel liste les défauts par zone (ex. Marées s3 très sombre, Montagne s2 pilier
  masquant 2–3 cases).
- Salles hautes (château) vs basses (paliers) : pierre plus sombre, mousse, autel au lieu du trône.

## Périmètre proposé
1. **Salle pilote** (règle phase 3) dans la Sylve ou le Brasier, validée par Charlie avec captures
   originales de Zimut (inspiration vidéo : principes généraux uniquement, jamais la copier).
2. **Enrichir les 8 salles** Sylve + Brasier : pièce maîtresse, émaux, accessoires par palier
   (`SAL_ROLES` des planches salles) — échelle et proportions cohérentes avec les personnages,
   ancrage, densité lisible.
3. Étendre ensuite `ROOM_ART` aux autres zones = **phase 7** (généralisation), conditionnée aux
   pilotes validés.

## Garde-fous
- Plateau, portes et cases jamais masqués ; graines/déterminisme inchangés ; collisions identiques
  dans les deux qualités.
- Corriger en priorité les défauts déjà consignés par l'audit des salles (pénombres, masquages)
  avant d'ajouter du nouveau décor.

## Vérifications
- `godot --headless -s tests/test_dungeon_salles.gd`
- Captures : `tests/shot_salles_audit.gd` (script réutilisable) comparées avant/après, par palier.
