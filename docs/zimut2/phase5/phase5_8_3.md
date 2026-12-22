# Phase 5.8.3 — Matrice runtime des familles VFX (issue #577)

Sous-phase 5.8.3 de la charte [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../mistral/REFERENCE_QUALITE_VISUELLE.md)
et de [`mistral/PHASE_05.md`](../../mistral/PHASE_05.md) : compléter les gaps runtime de la matrice
de couverture. **Aucune règle de jeu, aucun équilibrage, aucun asset ni modèle gelé modifié.**

## Écart comblé

- L'audit #577 notait que `test_vfx_sorts.gd` « ne reflète pas le contexte runtime » : la matrice
  simulée appelait `IsoSpellVfx.style_for()` directement, alors que les deux lecteurs de combat
  passent en réalité par `IsoSpellVfx.cast_recipe(event)` (`GridManager.gd:1335` en Tactique 2D,
  `IsoGridView.gd:2391` en ISO), qui combine la préparation de classe (`SpellFx.cast_profile`),
  le `ranged` reçu de l'événement du moteur (source : `Combat.manhattan(lanceur, cible) > 1`,
  `GameManager.gd:2332`), l'override `ranged` des volées, l'élément et la garde qualité.
- Nouveau harnais : `prototype/zimut/tests/matrice_vfx_runtime.gd` — pour chacun des **522 sorts**
  des **12 classes**, il reconstruit l'événement runtime et appelle `cast_recipe()` pour chaque
  contexte de distance admissible (soi / contact / distance, d'après portée et portée minimale
  parsées) et chaque profil qualité (Économie, Haute, Ultra), en mode 2D et ISO.
  ```bash
  cd prototype/zimut
  godot --headless --path . -s tests/matrice_vfx_runtime.gd
  ```
  Sortie : `user://combat_vfx_runtime.csv` (une ligne par sort × contexte, avec une colonne par
  mode × qualité). Le CSV de référence de ce head est archivé ici :
  [`phase5_8_3_matrice.csv`](phase5_8_3_matrice.csv) (786 contextes).
- Assertions ajoutées pour les anomalies confirmées : attaque sans famille (contact physique ou
  distance), texture de famille absente, famille inactive hors Économie (`anomalie_qualite`),
  clé de sort dupliquée, portée incohérente, parité 2D/ISO sur chaque cellule. **Toutes passent**
  sur ce head : aucune anomalie confirmée à ce jour.
- Test inscrit en CI (`tests/ci/matrice_vfx_runtime.ci`), exécution headless sans lecture de scène
  (aucun budget d'animation), conforme au plafond de 60 s.

## Résultats (786 contextes, head de la branche)

| Classification | Contextes | Statut |
|---|---:|---|
| Famille dédiée rendue (toutes qualités) | 628 cellules de rendu | couvert |
| Repli Économie (5 familles lourdes) | 126 cellules | **intentionnel** — `quake` 16, `explosion` 27, `hammer` 6, `meteor` 7, `tornado` 7 |
| `generique_buff` | 80 | **intentionnel** — pas de famille dédiée prévue (garde-fou #577 : ne pas en attribuer arbitrairement) |
| `generique_summon` | 35 | **intentionnel** — idem |
| `generique_magie_contact` | 17 | **intentionnel** — attaque magique au corps à corps sans famille |
| `action_speciale` | 26 | la suite est traitée par GameManager (`glyph` 8, `teleport` 4, `recall` 2, `recall_mech` 2, `recall_summon` 2, `revive` 2, `trigger` 2, `trigger_all` 1, `transpose` 2, `reinforce` 1) — présence à l'écran à contrôler en combat |
| Anomalie confirmée | 0 | — |

- Familles distinctes sélectionnées : **32** (dont 5 lourdes désactivées en Économie), au lieu des
  29 déclarées dans l'audit statique — la matrice runtime confirme que `magnet` (Magnétiseur),
  `volley` (Chasseur) et `wave` comptent parmi les familles effectivement choisies.
- Répartition par distance : contact 358, distance 336, soi 92.
- Éléments dominants : arcane 213, physical 206, holy 128, earth 66, shadow 40, nature 40.
- Spécificité runtime visible dans la matrice : `cast_recipe` force `ranged=true` pour les
  préparations `flames` (Boule de feu) et `levitate` (Éclair/Étincelle) même au contact — la
  colonne `profile` du CSV rend ce cas traçable.

## Limites

- La matrice simule les contextes de distance admissibles (portée vs portée minimale) ; elle ne
  simule ni les obstacles, ni les variantes de voie (`Voies.gd`), ni les restrictions de cible,
  ni les images réellement affichées sur Android.
- Une cellule « famille » prouve la sélection de la famille et la présence de la texture, pas la
  qualité du rendu en jeu ; les `action_speciale` exigent un contrôle visuel en combat.

## Prochain livrable de 5.8.3 (PR distincte)

Proposer **un exemple original par classe** (comparatif Tactique/ISO, catalogue préservé, aperçus
avant intégration) — artistique, nécessite des aperçus et la validation de Charlie ; cette PR ne
traite que la couverture runtime.
