# 06 — Sylve : la vie nocturne des villages

## Objectif
Relier les deux systèmes déjà présents — comportements des habitants (`AdvIsoVillagerLife`) et
cycle du jour/nuit (480 s, `AdvIsoWorld.advance_day`) — pour que les villages vivent la nuit.

## État actuel
- Cycle du jour : aube dorée → journée → crépuscule orangé → nuit bleutée, sans saut au
  rebouclage (shader de lumière, P2.5).
- Habitants : métiers avec pondérations (forgeron, herboriste, pêcheur, cultivateur, garde),
  comportements flâner / travailler / repos / pause, observation et discussion déclenchées par la
  scène. **Aucun lien avec l'heure du jour.**

## Périmètre proposé
- La nuit : les habitants rentrent (ou se rassemblent près d'un foyer / d'un feu), activité
  réduite ; le garde reste de ronde.
- Fenêtres des bâtisses allumées la nuit (comme les lanternes de place de la ville de Conquête,
  `ConquestCityView._draw_night_glows`, qui sert de modèle).
- Sons : ambiance nocturne différente (les villages ont déjà leur ambiance localisée,
  `AdvIsoVillageSound`).
- Option : grilles/fumées des ateliers éteintes la nuit.

## Garde-fous
- Aucune collision ni chemin modifié : la scène valide chaque case comme aujourd'hui (le moteur
  propose, la scène dispose).
- Les quêtes et intérieurs visitables restent accessibles la nuit.
- Coût : aussi léger que le reste (réutiliser les comportements existants, pas de nouveaux nœuds
  par habitant).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_p7_villages.gd tests/test_iso_light_motion.gd`
- Nouveau test : à heure fixe (aube / nuit), les comportements tirés sont déterministes et les
  positions de nuit valides (pas d'habitant dans l'eau ou sur un sentier bloqué).
