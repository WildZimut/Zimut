# Phase 5.8.3 — Matrice runtime des familles VFX (issue #577)

Sous-phase 5.8.3 de la charte [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../../mistral/REFERENCE_QUALITE_VISUELLE.md)
et de [`mistral/PHASE_05.md`](../../../mistral/PHASE_05.md) : compléter les gaps runtime de la matrice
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

## Prochain livrable de 5.8.3 — FX d’attaque expressifs et lisibles (PR distinctes)

**Addendum de cadrage préparé sur `zimut-2.0` au head `91331eb2`.** Les résultats de la matrice ci-dessus sont conservés comme acquis ; ils ne sont pas rejoués pour cet addendum. Le prochain chantier porte sur le rendu réel des attaques, pas sur une nouvelle cartographie.

### Acquis et limite à respecter

- Réutiliser les **786 contextes**, les **32 familles sélectionnées**, les replis Économie intentionnels et le harnais `matrice_vfx_runtime.gd` de #648. Ne pas refaire cet inventaire.
- Une famille et une texture sélectionnées ne prouvent ni l’intensité, ni la fluidité, ni la visibilité à l’écran. Les `action_speciale`, les obstacles, les invocations et les compositions denses doivent être contrôlés en combat.
- À terme, produire **un exemple original significatif par classe**, avec comparatif Tactique/ISO et aperçus validés par Charlie. Commencer par un seul pilote, puis ouvrir une PR indépendante par classe ou famille ; ne pas livrer six refontes en une PR monolithique.

### Règles non négociables

- **Ne pas recréer, régénérer, remodeler ou refondre les personnages 3D actuels.** Ne modifier ni modèles, matériaux, textures, proportions, silhouettes, squelettes, skinning ou équipements. Le maximum reste de 45 000 triangles par personnage, sans décimation.
- Le moteur reste l’unique autorité des résultats. Ne changer ni dégâts, PA/PM, portée, équilibrage, maîtrises, catalogue de 522 sorts, sauvegardes ou durées logiques dans une PR de FX.
- La vidéo Dofus guide uniquement la fluidité et l’intensité. **Ne reproduire à l’identique aucun personnage, décor, sort, geste, trajectoire, FX, interface, son ou timing.** Créer des effets originaux de Zimut et documenter leur provenance.
- Présenter les choix artistiques importants avant intégration. Toute proposition C1–C4 de #647 et tout alignement du rythme des salves de #651 reste soumis à une décision séparée.

### Critères d’acceptation des exemples

| Besoin | Critère mesurable en jeu |
|---|---|
| Personnages et invocations visibles | Lanceur, cible, alliés, ennemis et invocations identifiables ; barres de vie et statuts essentiels lisibles pendant le FX |
| Intensité sans masque | FX expressif sans occulter cases, obstacles, timeline, PA/PM/PV, sélection ou dangers ; pas de simple accumulation de particules/flashs |
| Code couleur Zimut | Vert `#126b14` pour les déplacements, bleu `#080f70` pour la portée des sorts, orange pour la zone d’effet et rouge pour le danger selon `BoardColors.gd`, sans recoloration par les FX |
| Postures naturelles et dynamiques | Anticipation, transfert de poids, contact, réaction et récupération lisibles avec les clips externes existants, sans raideur ni animation orpheline |
| Ancrage et proportions | Pieds et ombres de contact cohérents avec le sol ; échelle cohérente entre acteurs et décors, sans redimensionner les héros |
| Articulation mouvement–FX | Préparation, geste, émission, trajectoire, impact, réaction et récupération continus, vérifiés par traces et captures à vitesse normale |
| Options et performance | Repli lisible en Économie/Haute/Ultra et caméra désactivée ; mesures Android avant/après sur la même scène, sans seuil inventé |

### Scénarios minimaux du pilote

1. **Contact** : une attaque de mêlée avec cible unique, en Tactique et dans une salle ISO.
2. **Projectile** : un tir avec trajectoire et point d’émission lisibles.
3. **Zone multi-cible** : une salve avec plusieurs cibles et au moins une invocation présente.
4. **Soutien** : un soin ou une protection, sans lui attribuer arbitrairement une famille d’attaque.
5. **Temps fort** : un critique ou coup fatal, sans modifier le résultat du moteur.
6. **Donjon dense** : la même action dans une salle avec meubles et effets d’ambiance, en composition dépassant huit vues pour tester le focus.

Coordonner les postures avec la phase 4 et les réactions avec le cahier `docs/zimut2/phase5/phase5_8_2.md`, les décors avec `docs/zimut2/phase3/RECETTE_DONJON.md` et la recette appareil avec `docs/zimut2/phase4/RECETTE_ANDROID.md`. Ces documents sont livrés dans des PR dédiées ; leurs chemins sont donnés ici sans créer de dépendance de branche.

### Preuves et livraison

- Réutiliser `matrice_vfx_runtime.gd`, `trace_chronologie.gd`, `trace_transitions.gd`, `chronologie_verifie.py`, `test_vfx_sorts`, `test_vfx_tactique` et `test_dungeon_salles` dans les PR d’implémentation. **Ils ne sont pas rejoués pour cet addendum.**
- Fournir des captures et vidéos originales de Zimut à vitesse normale, avec mêmes scène, graine, équipe, caméra et qualité avant/après. Ne jamais utiliser de capture Dofus comme preuve.
- Remplir le tableau Android de [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../../mistral/REFERENCE_QUALITE_VISUELLE.md) : appareil, build/SHA, scène, FPS/frame-time p95, mémoire, draw calls, particules, chargement et stabilité restent « À mesurer » tant qu’ils ne sont pas relevés.
- Présenter le pilote et ses écarts à Charlie, puis livrer une PR indépendante par classe ou famille avec tests, preuves et mesures. Ne généraliser qu’après validation du pilote.
