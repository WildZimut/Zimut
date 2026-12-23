# 12 — Donjons : décor destructible, fond tactique et ambiance sonore

## Objectif
Trois améliorations d'ambiance validées ensemble, toutes secondaires par rapport à `11` :

## A — Décor destructible dans les salles (4.3)
- Les accessoires de salle (`sal_*`, caisses, tonneaux — `AdvIsoRoom._props`) sont fixes.
- Rendre une couche d'accessoires **destructible par les sorts de zone** : poussière + décal au
  sol (`SpellFx.GroundMark` existe déjà), l'accessoire disparaît pour le reste du combat.
- Purement visuel : aucune case, aucun dégât, aucune collision modifiée.
- Réduite en Économie (les accessoires restent simples mais restent destructibles si le coût le
  permet, sinon inchangés).

## B — Fond de donjon en vue tactique 2D (4.4)
- Le biome « Donjon » de `BattleScenery` reste générique (palette + piliers/torches/caisses,
  `SceneryAmbient` : braises).
- Réutiliser les **textures de dalles et de pierre de `AdvIsoRoom`** (déjà dessinées par code par
  nation) pour le rebord et le fond du plateau tactique, comme le partage de familles déjà réalisé
  entre les deux vues (`IsoSpellVfx.style_for`).
- Le plateau reste lisible en premier plan (contraste réglable « Lisibilité » conservé).

## C — Ambiance sonore des salles (4.5)
- Les villages ont leur ambiance localisée (`AdvIsoVillageSound`) ; les salles n'ont que des SFX
  ponctuels.
- Une **nappe par nation** (gouttes, murmures, crépitements, grincements) via le même mécanisme
  (sons synthétisés dans `Sfx.gd`), démarrée à l'entrée en salle, coupée au retour carte.
- Volume lié au réglage audio existant ; désactivée en Économie si le mélange coûte.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_dungeon_salles.gd tests/test_iso_combat.gd`
- Aucune collision ni règle de combat changée (A) ; les textures réutilisées ne cassent pas
  `check_assets.py`.
