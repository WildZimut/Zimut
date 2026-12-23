# 12 — Donjons : décor destructible, fond tactique et ambiance sonore

## Objectif
Trois améliorations d'ambiance validées ensemble (phase 3 pour les décors, PR indépendantes) :

## A — Décor destructible dans les salles (4.3)
- Rendre une couche d'accessoires destructible par les sorts de zone : poussière + décal au sol
  (`GroundMark`), l'accessoire disparaît pour le reste du combat.
- Purement visuel : aucune case, aucun dégât, aucune collision modifiée ; réduit en Économie.
- Ne pas toucher aux graines ni à la disposition (l'audit des 52 salles reste valable).

## B — Fond de donjon en vue Tactique 2D (4.4)
- Réutiliser les **textures de dalles/pierre de `AdvIsoRoom`** (dessinées par code, par zone) pour
  le rebord/fond du plateau tactique (aujourd'hui palette générique « Donjon » de
  `BattleScenery`), comme le partage de familles déjà réalisé entre vues.
- Plateau toujours lisible au premier plan ; contraste « Lisibilité » conservé.

## C — Ambiance sonore des salles (4.5)
- Une **nappe sonore par zone** (gouttes, murmures, crépitements, grincements) via le mécanisme
  des villages (`AdvIsoVillageSound`, sons synthétisés dans `Sfx.gd`), démarrée à l'entrée en
  salle, coupée au retour carte ; volume lié aux réglages existants.

## Vérifications
- `godot --headless -s tests/test_dungeon_salles.gd tests/test_iso_combat.gd`
- `check_assets.py` si des textures sont réutilisées ; aucune règle de combat changée.
