# 10 — Profil Économie : vérifier son influence réelle sur le rendu

## Objectif
Chantier d'**audit** (pas d'ajout) : le profil Éco existe déjà ; vérifier comment il influence le
rendu des nouveautés (canopées, shaders de météo, villages, salles de donjon, effets de combat).

## Méthode
1. Relecture de `GfxQuality.gd` et de chaque lecteur : pour chaque fonctionnalité récente,
   vérifier qu'un chemin Économie existe et est réellement pris (pas seulement prévu) —
   familles coupées (`ECONOMY_DISABLED_STYLES`), shaders (`IsoWeather`, `IsoArcades`,
   `IsoPlumes`, `IsoReflections`, `IsoInlay`), villages (`AdvIsoVillagerLife` espace ses mises à
   jour), salles.
2. Captures comparatives Économie / Équilibré sur scènes représentatives (village Sylve + salle de
   donjon) via les tests `shot_*` existants.
3. **Mesure sur appareil Android** selon le protocole #646 (le test headless ne suffit jamais) —
   remplir les champs « À mesurer » des docs existants.
4. Corriger les écarts trouvés en PR indépendantes (un défaut = une PR).

## Livrable
Tableau (fonctionnalité × qualité × chemin pris / manquant) + captures ; les « À mesurer » du
protocole Android mis à jour.

## Vérifications
- `godot --headless -s tests/test_vfx_tactique.gd tests/test_iso_paysages.gd tests/test_dungeon_salles.gd`
