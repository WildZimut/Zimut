# Phase 05 — Combat, maîtrises et gameplay

## Gel des héros et inspiration visuelle

**Ne pas recréer, régénérer, remodeler ou refondre les six personnages 3D.** Ne modifier ni leurs GLB/BLEND, maillages, matériaux, textures, visages, couleurs de peau, proportions, silhouettes, squelettes, skinning ou équipements modulaires. Le style old-school/rétro est assumé et le plafond confirmé reste de **45 000 triangles par personnage**, sans décimation ni remodelage. Toute exception sur un asset exige l'accord explicite préalable de Charlie.

La phase 5.8 porte uniquement sur les animations externes, FX originaux, lumière et ombres de scène, ancrage, caméra, lisibilité, son et performance Android. La vidéo Dofus de `mistral/assets` est une **inspiration uniquement** : ne reproduire à l'identique aucun personnage, décor, sort, animation, FX, interface, son ou timing. Une PR visuelle ne touche ni aux maîtrises, ni à l'équilibrage, ni aux règles du moteur.

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.** Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

## État courant au head `8d763620`

- Les lots 5.0 à 5.5 (#621 à #626) sont fusionnés. La fiche Personnage unifiée (#627) et la couleur de maîtrise (#633) sont intégrées : **cinq onglets — HÉROS, Équipements, Caractéristiques, Maîtrise, Sorts**.
- La mesure 5.6 (#631) est fusionnée. Les corrections #635 (sources de forge), #636 (reset des voies), #637 (auto-spells du build actif) et #639 (Poison 2 → 4 PA) sont également fusionnées. Aucune PR n'était ouverte au moment de l'audit.
- A06 et A07 sont corrigés avec tests dédiés. Le chantier A04 reste partiel : les recettes ont une source et `craft_item()` refuse une source absente, mais `forged_item()` conserve un fallback à statistiques nulles. A01 reste à remesurer après le passage à 4 PA.
- La simulation Python post-fusion donne pour le ratio DoT/direct de l'Assassin : **2,05 / 1,80 / 1,46 / 0,59** aux niveaux 1/10/30/60. Ne pas en déduire un nouveau nerf automatique : exécuter S01/S02 sous Godot puis valider sur appareil avant toute décision.
- Restent notamment A18 (`dot_will_kill` lit `pv` au lieu de `current_pv`), le fallback A04, les chantiers d'intégrité A02/A10/A11 et les mesures/décisions A03/A05/A08/A09/A12–A15. Le détail et les preuves sont dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md).
- Lot 5.7 : migration des sauvegardes et recette Android à poursuivre, sans suppression silencieuse des bonus historiques ni double progression.

## Sources obligatoires

1. [État des lieux courant](ETAT_DES_LIEUX.md), section A01–A18 et mesures post-fusion.
2. [Audit gameplay historique](../audit/AUDIT_GAMEPLAY_ZIMUT_2.MD) — extension `.MD` majuscule, base figée au commit `3b266d06`.
3. [Rapport 5.6](../docs/zimut2/phase5/phase5_6.md) — mesures et décisions datées ; son tableau d'anomalies initial n'est plus l'état courant.
4. Cartographier `prototype/zimut/data/{sorts,progression_sorts,sorts_styles,spell_icons,sorts_invocations,voies,voies_talents,classes_avancees_rangs}.txt` et `prototype/zimut/data/i18n/en.txt` sur la branche de travail avant modification.

## Travail demandé — une PR par chantier

### Intégrité avant équilibrage global

- Corriger indépendamment A18 avec un test sur entité réelle, puis le fallback restant d'A04 avec un test de recette sans source. Documenter le statut des deux haches sans recette exacte.
- Pour A02, unifier projections, infobulles et collisions avant S03. Pour A10, choisir la source canonique des invocations et aligner les fiches avant S13. Pour A11, ajouter les tests parseur/infobulle/colonnes avant toute édition massive.
- Conserver les 522 couples classe/nom du catalogue et l'index de progression synchronisé. Ne supprimer aucun contenu arbitrairement.

### Mesures puis décisions de gameplay

- Exécuter les scénarios S01–S18 pertinents avec graines, builds et résultats consignés. Commencer par S01/S02 après le Poison à 4 PA, puis S05/S06/S12 pour les classes, trios et la parité Tactique/ISO.
- A03 (plafond poison), A05 (minimum +1/niveau), A08 (XP de banc), A09 (creep), A12 (courbes ennemies), A13/A15 (menace et PM ISO) et A14 (trios) nécessitent une proposition chiffrée et une décision de Charlie avant intégration.
- Ne pas imposer une composition, supprimer le farm ou uniformiser les modes sans mesure. Préserver les identités des six classes et la possibilité de gagner par le placement.
- Pour 5.7, tester anciennes/nouvelles sauvegardes, migration, absence de double bonus et recette Android des cinq onglets.

## Critères de livraison

PR par sous-phase, tests de seuils et migration, captures des cinq onglets sur APK, matrice six classes, rapport avant/après avec graines, parité combat ISO/Tactique, mesures Android, CI verte et validation utilisateur distincte. Aucune fusion sans accord de Charlie.

## Suivi gameplay récent

| Chantier | PR / SHA merge | CI head PR | État courant | Validation distincte |
|---|---|---|---|---|
| 5.6 — mesure déterministe | [#631](https://github.com/WildZimut/Zimut/pull/631) / `dcf52a73` | verte | fusionnée | mesure, pas validation d'équilibrage |
| A04 — sources de forge | [#635](https://github.com/WildZimut/Zimut/pull/635) / `7a408792` | verte | fusionnée, fallback restant | recette joueur à confirmer |
| A06 — reset des voies | [#636](https://github.com/WildZimut/Zimut/pull/636) / `908fd847` | verte | corrigée, test local passé | recette joueur à confirmer |
| A07 — auto-spells | [#637](https://github.com/WildZimut/Zimut/pull/637) / `2784836f` | verte | corrigée, test local passé | recette joueur à confirmer |
| A01/P2 — Poison 4 PA | [#639](https://github.com/WildZimut/Zimut/pull/639) / `18cb78f8` | verte | appliquée, ratios à confirmer sous Godot/appareil | P2 choisi ; effet en jeu à mesurer |

Le suivi complet #621–#639, avec SHA head/merge et validations, est dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md).

## Phase 5.8 — Qualité visuelle et mise en scène des combats

Aucun lot 5.8.x n'est déclaré terminé ci-dessous : le tableau indique les **acquis à réutiliser** et le prochain livrable, pas une validation visuelle ou Android. Une PR indépendante par sous-chantier. Ne pas créer 522 effets uniques et ne pas copier la vidéo de référence.

| Lot | Acquis à vérifier avant intervention | Prochain livrable indépendant |
|---|---|---|
| 5.8.1 — synchronisation | #576, #626, files d'événements et audit statique #578 | Chronologie 2D/ISO des frames contact, projectile, son et résultat ; corrections limitées aux désynchronisations reproduites |
| 5.8.2 — réactions | #578 et esquive/réactions #630 | Réactions mesurées sur résultats réels : dégât, critique, soin, esquive, mort, sans animation orpheline |
| 5.8.3 — identités FX | Inventaire #576/#577 ; `test_vfx_sorts` et `test_vfx_tactique` passent sur le head audité | Compléter les gaps runtime de la matrice, puis proposer un exemple original par classe avec aperçus avant intégration |
| 5.8.4 — ombres/ancrage/cadrage | Sol ISO #632 et pieds/matrice #638 | Référence appareil et coordination phase 3/4 ; ne pas rouvrir les correctifs sans reproduction |
| 5.8.5 — critiques | Hit stop et feedback existants recensés dans [`docs/COMBAT_EVOLUTION_AUDIT.md`](../docs/COMBAT_EVOLUTION_AUDIT.md) | Inventaire des appels puis accent original mesuré, sans changement de dégâts |
| 5.8.6 — transitions/caméra | Files séquentielles décrites dans #578 | Cas d'interruption, multi-cible, KO et caméra désactivée, sans bloquer le tour |
| 5.8.7 — son | Familles `STYLE_SFX` existantes à inventorier | Signaux originaux/licenciés, provenance, volumes et absence de saturation multi-cible |
| 5.8.8 — tactile/Android | Tests headless et mesures desktop existantes, aucune référence Android consolidée | Remplir le tableau Android de la charte avant toute optimisation, puis comparer les mêmes scènes |

**Dépendances :** établir la référence Android et terminer les audits runtime #577/#578 avant le démonstrateur #579. La phase 4 possède les clips, la phase 3 l'occlusion d'environnement et la phase 5.6 les règles. La 5.8 consomme ces systèmes sans les dupliquer.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR/issues existantes, cibler `zimut-2.0`, exécuter les tests réellement pertinents et documenter les limites. **Draft** pendant l'implémentation, **Ready for Review** avec le lot et les preuves, **Ready to Merge** avec CI verte et preuves requises. Aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.
