# 02 — Télégraphes des zones : généraliser la couverture

## Objectif
Le télégraphe existe déjà sur `zimut-2.0` : zones annoncées V484 (sorts `[annonce]`, attaques
préparées — « un tour pour en sortir ») avec `vfx.telegraph(...)` dans les deux vues
(`GridManager.gd:1294,1356`, `adventure_iso/IsoSpellVfx.gd:1422`). Le chantier est de
**généraliser la couverture** pour que toute zone ennemie dangereuse — en particulier celle des
boss et des gros sorts de zone — soit lisible AVANT l'impact, sans modifier les règles.

## État actuel
- Zones `[annonce]` et attaques préparées : marquées un tour avant.
- Les autres sorts de zone : la case s'allume seulement pendant le lancement (`cn.flash`), pas
  d'annonce.
- Couleur de zone = orange, danger = rouge (`BoardColors.gd`) — à conserver impérativement.

## Périmètre proposé
1. Inventorier, via la matrice #648 (786 contextes / 32 familles), quels sorts ennemis de zone ne
   passent PAS par `[annonce]` / attaque préparée aujourd'hui.
2. Étendre le marquage pré-impact (pendant l'animation de cast) à ces cas, sans tour d'annonce
   supplémentaire (l'annonce complète reste réservée aux attaques préparées existantes).
3. Boss : garantir que toute AoE boss est télégraphée ; éventuel tour d'annonce uniquement si
   Charlie décide d'un changement de règle (décision chiffrée préalable, phase 5).
4. Lisibilité : le marquage ne masque jamais cases/cibles/barres ; se réduit en Économie
   (le marquage reste, les fioritures partent).

## Garde-fous
- Aucune règle modifiée si l'on reste sur le marquage visuel ; tout tour d'annonce nouveau = règle
  de gameplay → décision chiffrée + scénario S de phase 5 d'abord.
- Ne pas dupliquer les traces/chronologies #645/#651 : s'y rattacher.

## Vérifications
- `godot --headless -s tests/test_vfx_tactique.gd tests/test_iso_combat.gd tests/test_vfx_sorts.gd`
- Nouveau test : zone télégraphée == zone réellement frappée (même `zone_cells`), 2D et ISO.
