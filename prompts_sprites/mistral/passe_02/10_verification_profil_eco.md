# 10 — Profil Économie : vérifier son influence réelle sur le rendu ISO

## Objectif
Chantier d'**audit** (pas d'ajout) : le profil Éco existe déjà, il faut vérifier comment il
influence le rendu des nouveautés ISO (canopées, cascades/fournaises, shaders de météo, villages,
salles de donjon).

## État actuel
- `GfxQuality.gd` pilote les qualités (Économie / Équilibré / Haute / Ultra) ; en Économie :
  `SpellVfx2D` coupe 5 familles lourdes (`ECONOMY_DISABLED_STYLES`), `CombatLook` désactivé,
  `AdvIsoVillagerLife` espace ses mises à jour, `IsoWeather` et canopées ont un chemin prévu.
- Ce qui n'est **pas mesuré** : l'impact réel (fluidité, RAM) sur un téléphone des canopées
  (`IsoArcades`), des shaders (`IsoWeather`, `IsoPlumes`, `IsoReflections`, `IsoInlay`) et des
  villages (habitants + sons) — le TODO « Mesure de fluidité des quatre Nations sur téléphone »
  est toujours ouvert.

## Périmètre proposé
1. Relecture : pour chaque nouveauté depuis V550 (salles, canopées, météo, villages, paysages),
   vérifier qu'un chemin Économie existe et est réellement pris (pas seulement prévu).
2. Captures comparatives Économie / Équilibré sur une scène représentative (Sylve village +
   salle de donjon) via les tests `shot_*` existants.
3. Mesure de fluidité sur appareil Android (le test headless ne suffit pas, rappel du dernier
   audit) — à faire par le propriétaire ou en CI dédiée si disponible.
4. Corriger les écarts trouvés (ex. shader actif en Économie qui devrait être réduit).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_vfx_tactique.gd tests/test_iso_paysages.gd tests/test_dungeon_salles.gd`
- Livrable : tableau (fonctionnalité × qualité × chemin pris / manquant) + captures.
