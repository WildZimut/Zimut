# 06 — Sylve : la vie nocturne des villages

## Objectif
Relier deux systèmes déjà présents — comportements des habitants (`AdvIsoVillagerLife`) et cycle
du jour/nuit (480 s, `AdvIsoWorld.advance_day`) — pour que les villages vivent la nuit.
Chantier **phase 6** (vie du monde) : PR séparée, démarrer après stabilisation de la zone pilote.

## État actuel (vérifié sur `zimut-2.0`)
- Cycle du jour : aube → journée → crépuscule → nuit, sans saut au rebouclage.
- Habitants : métiers avec pondérations (forgeron, herboriste, pêcheur, cultivateur, garde),
  comportements flâner/travailler/repos/pause + observation et discussion. **Aucun lien avec
  l'heure du jour** (vérifié : pas de logique jour/nuit dans `AdvIsoVillagerLife.gd`).

## Périmètre proposé
- La nuit : les habitants rentrent ou se rassemblent (foyer/feu), activité réduite ; le garde
  reste en ronde.
- Fenêtres des bâtisses allumées la nuit (modèle : lanternes nocturnes de Conquête).
- Ambiance sonore nocturne distincte (`AdvIsoVillageSound`).

## Garde-fous
- Aucune collision ni chemin modifié : le moteur propose, la scène dispose (marche fine).
- Quêtes et intérieurs visitables restent accessibles la nuit.
- Coût léger (réutiliser les comportements existants).

## Vérifications
- `godot --headless -s tests/test_p7_villages.gd tests/test_iso_light_motion.gd`
- Nouveau test : comportements déterministes à heure fixe (aube/nuit), positions de nuit valides.
