# Zimut 2.0 — État des lieux et passation

Audit de pilotage réalisé le 22 décembre 2026 à 18:32 UTC sur **`zimut-2.0`**, head **`8d76362022c1f7d75bbde72dea3f33462c521cae`**. Aucune PR n'était ouverte à ce moment ; les issues #577, #578 et #579 restent ouvertes.

Ce document est le point d'entrée courant pour les prochaines sessions. Il réactualise les constats sans réécrire les rapports datés. En cas de contradiction, la décision utilisateur la plus récente et [README.md](README.md) priment, puis le code réellement présent sur `zimut-2.0` doit être vérifié.

## 1. Règles non négociables

### Branche et livraison

- Toute branche de travail est créée depuis la dernière **`origin/zimut-2.0`** et toute PR cible **`zimut-2.0`**. `main` sert uniquement à comparer les divergences ; il n'est jamais la branche cible des prochains travaux Zimut 2.0.
- Une PR indépendante par chantier ou sous-phase. Vérifier les PR et issues existantes avant de commencer, ne pas dupliquer un acquis et ne pas fusionner sans l'accord de Charlie.

### Gel absolu des six personnages 3D pour Zimut 2.0

**IL NE FAUT PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES SIX PERSONNAGES 3D.** Sont interdits dans les chantiers actuels : modification ou réexport des GLB/BLEND, changement de maillage, géométrie, proportions, silhouette, visage, couleur de peau, matériaux, textures, tenue de base, squelette, skinning ou équipement modulaire. Ne pas exécuter les générateurs Blender ou les anciens scripts V4 pour « améliorer » les héros.

Le style old-school/rétro actuel est assumé. Le plafond confirmé par Charlie est de **45 000 triangles par personnage** : c'est un maximum, pas une cible, et il n'autorise ni décimation ni remodelage. Les mesures de la matrice 4.3 sont comprises entre 23 814 et 33 584 triangles selon le périmètre compté.

Sont autorisés : clips et réglages d'animation séparés des modèles, positionnement externe, FX originaux, éclairage de scène, ombres de contact, ancrage, cadrage, caméra, son, lisibilité et optimisation Android mesurée. Toute exception technique touchant un asset de héros exige **l'accord explicite préalable de Charlie**, après démonstration de l'alternative et de l'absence de changement d'apparence ou de géométrie.

### Vidéo d'inspiration

`mistral/assets/Screen_Recording_20261222_161458_Google.mp4` montre visiblement une arène **Dofus** (titre « Volcasaurus - Pandawa - 3.8.4.9 - Release »). Elle est conservée dans `mistral/assets` comme exemple fourni par Charlie, **uniquement comme source d'inspiration**. IL NE FAUT PAS la reproduire à l'identique ni copier ses personnages, boss, arènes, cases, sorts, animations, FX, interfaces, textes, sons ou timings. Les preuves avant/après doivent être des captures et vidéos originales de **Zimut**, à vitesse normale.

### Invariants fonctionnels

Préserver les sauvegardes, la progression partagée, les six classes, les équipements modulaires visibles, les 522 entrées du catalogue de sorts et les cinq modes : Tactique, Aventure ISO, Aventure 3D, Conquête et JCC inchangé. Ne pas réintroduire Diorama. Le moteur de combat reste l'unique autorité des règles, cibles, dégâts et résultats. Android reste prioritaire ; une CI verte ou un test headless ne vaut ni validation visuelle, ni validation sur appareil, ni validation utilisateur.

## 2. Ordre de lecture obligatoire

1. [README.md](README.md) : décisions et règles de livraison.
2. Le présent état des lieux : acquis, mesures et prochaine répartition.
3. [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md), puis [PHASE_03.md](PHASE_03.md), [PHASE_04.md](PHASE_04.md) et [PHASE_05.md](PHASE_05.md).
4. [Audit gameplay historique](../audit/AUDIT_GAMEPLAY_ZIMUT_2.MD) : base figée au commit `3b266d06`, à ne pas présenter comme l'état courant.
5. [Rapport 5.6](../docs/zimut2/phase5/phase5_6.md) et documents Combat Evolution : rapports de travail datés, à lire avec leurs avertissements historiques.
6. Issues [#577](https://github.com/WildZimut/Zimut/issues/577), [#578](https://github.com/WildZimut/Zimut/issues/578) et [#579](https://github.com/WildZimut/Zimut/issues/579) pour les restes à faire 5.8.

## 3. Livraisons intégrées et validation distincte

Les SHA ci-dessous sont tronqués à huit caractères. « CI head PR » décrit les checks de la tête de la PR, pas le head consolidé ni un appareil. Les jobs de publication peuvent être skippés sur une PR. La validation utilisateur n'est jamais déduite de la fusion ou de la CI.

| Chantier | PR | SHA head / merge | CI head PR | Validation distincte à consigner |
|---|---|---|---|---|
| 5.0 — catalogue 522 sorts | [#621](https://github.com/WildZimut/Zimut/pull/621) | `e04ebff0` / `af1c2273` | verte | recette joueur à consigner |
| 5.1 — socle maîtrises/sauvegardes | [#622](https://github.com/WildZimut/Zimut/pull/622) | `b338c399` / `3b266d06` | verte | migration et recette à consigner |
| 5.2 — Tank / Chasseur | [#623](https://github.com/WildZimut/Zimut/pull/623) | `6d9a5d00` / `79fa389b` | verte | recette joueur à consigner |
| 5.3 — six classes | [#624](https://github.com/WildZimut/Zimut/pull/624) | `735a7183` / `fb75b194` | verte | recette joueur à consigner |
| 5.4 — fiche et parcours moderne | [#625](https://github.com/WildZimut/Zimut/pull/625) | `64beac53` / `ef3efed1` | verte | recette Android à consigner |
| 5.5 — cohérence des combats | [#626](https://github.com/WildZimut/Zimut/pull/626) | `2c7bb472` / `401e0a58` | verte | parité et appareil à consigner |
| Fiche unifiée | [#627](https://github.com/WildZimut/Zimut/pull/627) | `1416e115` / `bb3d872f` | verte | cinq onglets à valider sur APK |
| Pré-releases de test | [#628](https://github.com/WildZimut/Zimut/pull/628) | `d3c7e12b` / `84722485` | verte | publication et installation à consigner |
| 4.1 — locomotion | [#629](https://github.com/WildZimut/Zimut/pull/629) | `3f17ef5c` / `46d52980` | verte | ressentis Android/joueur à confirmer |
| 4.2 — haut du corps et esquive | [#630](https://github.com/WildZimut/Zimut/pull/630) | `c3611f5d` / `5e3d56aa` | verte | ressentis Android/joueur à confirmer |
| 5.6 — mesure déterministe | [#631](https://github.com/WildZimut/Zimut/pull/631) | `e6ec0d5a` / `dcf52a73` | verte | mesure, pas validation d'équilibrage |
| 3 — sol plat ISO | [#632](https://github.com/WildZimut/Zimut/pull/632) | `689f3637` / `2eeace78` | verte | contrôle appareil à confirmer |
| Couleur de maîtrise sélectionnée | [#633](https://github.com/WildZimut/Zimut/pull/633) | `4b9bf371` / `c96e2dcb` | verte | lisibilité APK à confirmer |
| 4.2b — gardes des six classes | [#634](https://github.com/WildZimut/Zimut/pull/634) | `06a7b8e6` / `67d78d96` | verte | ressentis Android/joueur à confirmer |
| A04 — sources de forge | [#635](https://github.com/WildZimut/Zimut/pull/635) | `dd2250bf` / `7a408792` | verte | recette joueur à confirmer ; fallback restant ci-dessous |
| A06 — reset des voies | [#636](https://github.com/WildZimut/Zimut/pull/636) | `a3dc8ff3` / `908fd847` | verte | recette joueur à confirmer |
| A07 — auto-spells du build actif | [#637](https://github.com/WildZimut/Zimut/pull/637) | `7449011d` / `2784836f` | verte | recette joueur à confirmer |
| 4.3 — pieds au sol et matrice | [#638](https://github.com/WildZimut/Zimut/pull/638) | `7fc8a9a2` / `8d763620` | verte | validation Android réelle non faite |
| A01/P2 — Poison 2 → 4 PA | [#639](https://github.com/WildZimut/Zimut/pull/639) | `2b9d560f` / `18cb78f8` | verte | P2 choisi par le pilotage ; effet en jeu à mesurer |

Le [run du head consolidé `8d763620`](https://github.com/WildZimut/Zimut/actions/runs/51135025132) était **in_progress** à 18:32. À 18:43:42 UTC, son job **Tests headless** était **success** (terminé à 18:43:26) et le job **Build APK + EXE PC** était encore **in_progress**. Ne pas déclarer le run global vert avant son verdict final, et ne jamais en déduire une validation sur appareil.

Acquis 5.8 antérieur : la PR [#576](https://github.com/WildZimut/Zimut/pull/576), initialement cible `main` mais dont le merge `b098c5da` est ancêtre du head audité, a déjà produit l'inventaire VFX, la parité Économie et les tests `test_vfx_sorts` / `test_vfx_tactique`. Les prochaines sessions doivent partir de ces acquis.

## 4. Vérifications réellement effectuées sur le head audité

### Données

| Contrôle | Résultat |
|---|---|
| `sorts.txt` | 522 lignes, 522 couples classe/nom uniques |
| `progression_sorts.txt` | 355 lignes, 522 couples uniques après expansion ; aucun manquant ni extra |
| `generate_spell_progression.py --check` | succès : index synchronisé |
| `stuff.txt` / `craft.txt` | 463 objets uniques / 461 recettes uniques |
| Recettes sans objet exact `(Type, Nom)` | aucune |
| Objets sans recette exacte | `Hache (1 main) / Hache de guerre` et `Hache (1 main) / Hache du berserker` ; statut intentionnel à documenter |
| Poison Assassin | 4 PA, 49 dégâts/tour pendant 3 tours ; colonne `Debuff_magique` toujours 88 |

### Tests Godot headless locaux

Les onze tests suivants ont été exécutés avec Godot 4.7.2 sur le head audité et ont tous retourné zéro échec : `test_craft_sources`, `test_voies_reset`, `test_auto_spells`, `test_phase4_matrice`, `test_phase5_catalog` (6 394 contrôles), `test_iso_sol_plat`, `test_hero_motion_polish`, `test_phase5_combat_parity`, `test_vfx_sorts`, `test_vfx_tactique` et `test_zimut_hero_art`.

Commande unitaire reproductible depuis la racine :

```bash
cd prototype/zimut
godot --headless -s tests/test_craft_sources.gd --path .
```

Remplacer le nom du test pour rejouer les autres. Un avertissement `libfontconfig.so.1` est apparu dans certains logs sans faire échouer les tests headless. Ces exécutions ne valident ni le rendu, ni les timings ressentis, ni Android.

### Simulation Python post-fusion

Commande : `PYTHONDONTWRITEBYTECODE=1 python3 prototype/zimut/tools/sim_equilibrage_phase56.py --json`.
Graine `20261221`, 30 répétitions, difficulté Normal, données actuelles à 4 PA.

| Niveau Assassin | DoT/PA | Direct/PA | Ratio DoT/direct | Bande historique 1,5–2× |
|---:|---:|---:|---:|---|
| 1 | 37,5 | 18,3 | 2,05 | légèrement au-dessus |
| 10 | 50,2 | 27,9 | 1,80 | dans la bande |
| 30 | 56,2 | 38,5 | 1,46 | sous la bande |
| 60 | 54,8 | 92,1 | 0,59 | sous la bande |

Dans ce modèle simplifié, Assassin et Mage solo perdent chacun 30/30 combats de niveau 1 ; la matrice de trios niveau 30 va de 3/30 (`Assassin+Mage+Sylvain`) à 30/30. **Ces résultats ne justifient pas un nouveau nerf automatique** : le modèle exclut notamment placement, terrain, équipement, voies, familiers et contrôles. Exécuter d'abord S01/S02/S05/S06 sous Godot, puis confirmer sur appareil avant toute nouvelle décision chiffrée.

## 5. Réactualisation de l'audit A01–A18

| ID | État sur `8d763620` | Preuve et prochaine action |
|---|---|---|
| A01 | **Partiellement traité** | Poison passé à 4 PA par #639 ; les DoT restent fixes dans `GameManager.gd:1471-1474`. Ratios post-fusion ci-dessus. Rejouer S01/S02 avant toute autre modification. |
| A02 | **Partiellement traité** | `Combat.PUSH` reste une table codée en dur (`Combat.gd:12,586-594`), malgré la lecture de « repousse de » dans le texte. Unifier source/infobulle et exécuter S03. |
| A03 | **Différé par le pilotage** | P3 (plafond des cumuls poison) n'est pas retenu pour l'instant dans le rapport 5.6. Ne pas l'implémenter sans nouvelle décision ; préparer seulement les mesures S02. |
| A04 | **Partiellement traité** | #635 ajoute les deux sources et `craft_item()` refuse une recette sans source. Les 461 recettes ont une source. Mais `forged_item()` conserve un fallback à statistiques nulles (`ProgressionManager.gd:1257-1266`). Supprimer ce fallback dans une PR dédiée avec test négatif ; documenter les deux haches sans recette. |
| A05 | **Ouvert** | `Combat.scale_value()` conserve le minimum +1/niveau (`Combat.gd:1039-1054`). Exécuter S04 et faire arbitrer la règle avant changement. |
| A06 | **Corrigé avec test dédié** | #636 conserve voie principale et vocation lorsque l'invariant l'exige ; `test_voies_reset` passe. Recette joueur toujours distincte. |
| A07 | **Corrigé avec test dédié** | #637 limite l'allocation aux sorts du build actif ; `test_auto_spells` passe. Recette joueur toujours distincte. |
| A08 | **Ouvert — décision requise** | XP de banc et éligibilité des douze classes : documenter le rattrapage voulu ou non, puis exécuter S07 avant modification. |
| A09 | **À mesurer** | Le creep et le plafond ennemi 150 ne sont pas validés par une longue partie réelle. Exécuter S08 ; ne pas conclure du seul calcul théorique. |
| A10 | **Ouvert** | Les TXT d'invocations et le moteur restent à réconcilier. Choisir la source canonique, aligner les fiches et exécuter S13. |
| A11 | **Ouvert** | Des colonnes restent divergentes du texte/runtime, exemple Poison 49 dans le texte contre 88 en colonne. Ajouter les tests parseur/infobulle avant toute édition de données. |
| A12 | **Ouvert** | Reculs de PV et sauts de PA ennemis à revérifier avec S09 ; toute exception narrative doit être documentée. |
| A13 | **À mesurer** | Effectif, PV, PM, zones, récompenses et relance ISO nécessitent S12 apparié Tactique/ISO ; ne pas uniformiser les cartes. |
| A14 | **Ouvert** | La table de trios n'a pas été rééquilibrée et la simulation post-fusion conserve un fort écart. Exécuter S06 sous Godot avant de proposer un changement. |
| A15 | **Ouvert** | Ordre des modificateurs de PM des familles ISO à expliciter et tester dans S12. |
| A16 | **Ouvert — priorité 2** | Corriger les anciens commentaires de budget de points de sorts avec les valeurs du code, sans changement de gameplay. |
| A17 | **Partiellement traité par cette PR de pilotage** | Les documents `mistral` et les principaux rapports trompeurs sont datés ou corrigés ici. Les anciens README/GUIDE de `prototype/zimut` listés dans l'audit historique restent à assainir dans un chantier documentaire séparé. |
| A18 | **Confirmé ouvert** | `dot_will_kill()` lit toujours `e.get("pv", 0)` (`GameManager.gd:2786-2790`) alors que les entités utilisent `current_pv`. Aligner le helper et ajouter un test sur entité réelle (S18), sans présumer du contrat d'un tick. |

Point technique phase 4 : les seuils de test ne sont pas harmonisés. `test_zimut_hero_art.gd:43,79` utilise encore **36 000**, tandis que `test_phase4_matrice.gd:30` utilise **45 000**. La limite décidée par Charlie est bien **45 000**. La prochaine session phase 4 devra aligner le test hérité dans une PR technique indépendante, **sans modifier, régénérer ou décimer aucun modèle**.

## 6. Répartition des sessions et prochains chantiers

| Session | Périmètre propriétaire | Acquis à réutiliser | Prochain livrable indépendant |
|---|---|---|---|
| Phase 4 — animations | Animations externes, transitions, appuis et recette des six classes ; aucun asset de héros | #629, #630, #634, #638 et `MATRICE_PHASE4.md` | Aligner le seuil de test 36/45 k sans toucher aux modèles ; puis recette Android et compléments d'animation justifiés par des captures Zimut |
| Phase 5 — gameplay | Règles, données, progression, maîtrises, sauvegarde et interface Personnage | #621 à #627, #631, #633 et #635 à #637, #639 | PR séparées pour A18 et le fallback A04 ; puis intégrité A02/A10/A11 et scénarios S01–S18. Toute modification A03/A05/A08/A09/A12–A15 nécessite une décision chiffrée préalable |
| Phase 3 — monde | Décors, nations, collisions, occlusion et lisibilité de l'environnement | #632 ; #638 pour les pieds | Reproduire les signalements des vidéos `Zimut~2/5/6` sur le build courant, consigner mode/scène/caméra et diagnostiquer avant correction ; puis zone pilote Sylve |
| Phase 5.8 — présentation | Événements de présentation, FX, caméra, son et lisibilité, sans règles ni refonte de héros | #576, #626, #630, #638 ; issues #577–#579 | Établir la référence Android, terminer la chronologie #578 et les gaps runtime #577 ; ne commencer #579 qu'après A/B. Une PR par sous-chantier |
| Phase 6 — vie du monde | PNJ, interactions, ambiances et donjon pilote | Zone pilote phase 3 validée | Commencer seulement après stabilisation de la zone pilote ; PR séparées PNJ/interactions/ambiance/donjon |
| Phase 7 — généralisation | Réutilisation, déploiement par nation et optimisation mesurée | Pilotes 3/5/6 validés | Conditionnée par ces pilotes et par une référence Android ; aucune généralisation anticipée |

Les audits phase 4 et 5.8 peuvent être menés en parallèle, mais pas deux PR modifiant le même système. La phase 3 possède l'occlusion d'environnement ; 5.8.4 consomme ce résultat pour l'ancrage/cadrage. La phase 4 possède les clips ; 5.8.1/5.8.2 consomment leurs événements sans créer un second rig. Les PR visuelles ne changent jamais la phase 5.6.

## 7. Définition de terminé et passation

Chaque PR doit indiquer : branche source et cible `zimut-2.0`, périmètre, dépendances, fichiers, PR/SHA réutilisés, tests réellement exécutés, verdict CI, artefacts ou pré-release, risques, reste à faire et validation utilisateur distincte. Pour un changement visuel, ajouter des preuves Zimut originales à vitesse normale et le tableau de mesures Android de la charte. Mettre à jour le suivi de phase et ce document dans la même PR documentaire ou dans une PR de suivi liée.

Consigner explicitement les mesures non faites, les décisions en attente et les blocages pour que ChatGPT ou une autre session puisse reprendre sans refaire l'audit.
