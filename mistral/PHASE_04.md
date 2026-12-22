# Phase 04 — Personnages et animations

## Gel absolu des modèles — décision confirmée par Charlie

**IL NE FAUT PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES SIX PERSONNAGES 3D POUR ZIMUT 2.0.** Ne pas modifier ou réexporter leurs GLB/BLEND ; ne pas changer les maillages, géométries, proportions, silhouettes, visages, couleurs de peau, matériaux, textures, tenues de base, squelettes, skinning ou équipements modulaires. **Ne pas exécuter les générateurs Blender, scripts V4 ou commandes de reproduction présentes dans les anciens documents.** Le style old-school/rétro actuel est assumé.

Le plafond confirmé par Charlie est de **45 000 triangles par personnage**. C'est un maximum, pas une cible ; il n'autorise ni décimation ni remodelage. Les anciennes limites de 30 000 ou 36 000 triangles et les objectifs de « proportions non chibi » ou de refonte cel-shading ne sont plus des consignes applicables aux héros actuels.

Sont autorisés : clips et réglages d'animation séparés des fichiers de modèle, positionnement externe, transitions, appuis, FX originaux, éclairage de scène, ombres, ancrage, cadrage et optimisation mesurée. Si une exception technique impose de modifier un asset, documenter les alternatives, prouver que l'apparence et la géométrie restent identiques et obtenir **l'accord explicite préalable de Charlie** avant toute modification.

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.** Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

## État et priorité

Priorité P0. Les lots 4.1, 4.2, 4.2b et 4.3 sont fusionnés. La matrice headless des six classes passe, mais le ressenti, les timings et les performances en situation réelle sur Android restent à valider. Ne pas refaire ces lots.

## Travail demandé

- Auditer les `AnimationPlayer`/`AnimationTree`, états et événements réels avant toute intervention.
- Améliorer avec des clips séparés ou des réglages externes : idle, marche, course, départ/arrêt, virage, garde, attaque mêlée/distance, incantation, impact, esquive, mort et retour idle.
- Réduire la rigidité par la flexion, le transfert de poids, le bassin/les épaules, l'anticipation, le suivi et la récupération, sans toucher au squelette ou au skinning des assets.
- Synchroniser pieds et vitesse, éviter glissement, double root motion et clipping par les systèmes d'animation et de positionnement externes.
- Tester en Aventure ISO/3D les transitions, diagonales, pentes, origine pieds/sol et caméra ; en Tactique et combat Aventure, l'orientation vers la cible et le timing piloté par le moteur sans modifier les règles.
- Fournir des vidéos/PNG originaux de Zimut avant/après à vitesse normale et faire valider toute évolution artistique importante avant intégration.

## Critères de livraison

Matrice 6 classes × modes applicables × animations, aucun pied enterré ni barre de vie masquée, pas de T-pose, impacts synchronisés sans bloquer le tour, tests et CI, mesures Android et validation utilisateur distincte. Aucun changement de règles, de progression, de sauvegarde ou d'équipement dans une PR d'animation.

## Point technique à corriger sans toucher aux modèles

Au head audité `8d763620`, `test_zimut_hero_art.gd:43,79` utilise encore un seuil de **36 000** triangles, tandis que `test_phase4_matrice.gd:30` contrôle la limite confirmée de **45 000**. Les mesures actuelles passent dans les deux cas. La prochaine session doit proposer une PR technique indépendante pour harmoniser le test hérité à **45 000**, sans modifier, régénérer ou décimer aucun GLB/BLEND et sans changer les équipements.

## Responsabilités et dépendances

La phase 4 possède les clips et leur lecture. La phase 5.8.1/5.8.2 consomme les animations et événements pour la mise en scène ; elle ne crée pas un second rig. La phase 3 possède l'occlusion d'environnement ; 5.8.4 coordonne ancrage et cadrage. Les PR visuelles ne modifient jamais l'équilibrage 5.6.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR existantes, cibler `zimut-2.0`, exécuter les tests concernés et documenter les limites. Une PR par chantier indépendant, CI verte avant Ready to Merge, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.

## Suivi

| Chantier | PR / SHA head / SHA merge | CI head PR | Fusion | Validation distincte | Reste à faire |
|---|---|---|---|---|---|
| 4.1 — locomotion | [#629](https://github.com/WildZimut/Zimut/pull/629) / `3f17ef5c` / `46d52980` | verte | fusionnée | ressentis Android/joueur à confirmer | recette sur appareil |
| 4.2 — haut du corps et esquive | [#630](https://github.com/WildZimut/Zimut/pull/630) / `c3611f5d` / `5e3d56aa` | verte | fusionnée | ressentis Android/joueur à confirmer | timings réels et transitions à mesurer avec 5.8 |
| 4.2b — gardes des six classes | [#634](https://github.com/WildZimut/Zimut/pull/634) / `06a7b8e6` / `67d78d96` | verte | fusionnée | ressentis Android/joueur à confirmer | recette des six classes |
| 4.3 — pieds au sol et matrice | [#638](https://github.com/WildZimut/Zimut/pull/638) / `7fc8a9a2` / `8d763620` | verte | fusionnée | Android réel non fait dans l'audit | validation en situation |
| 4.4 — harmonisation seuil de test 45 000 | PR à compléter / SHA à reporter | verte | à fusionner | — | recette Android (chantier 2) |
| 4.5 — recette Android : protocole et tableau de référence | PR à compléter / SHA à reporter | (PR documentaire : workflow non déclenché) | à fusionner | protocole prêt, mesure appareil en attente du testeur | mesure réelle + report dans le suivi |

Références : [matrice 4.3](../docs/zimut2/phase4/MATRICE_PHASE4.md), captures `locomotion/`, `combat/`, `gardes/` et `clipping/`. Le document [README V4](../docs/zimut2/phase4/README.md) est une **archive historique gelée** : ne pas suivre ses commandes de génération.

## Prochains chantiers proposés

1. Harmoniser le seuil de test 36/45 k sans toucher aux modèles.
2. Établir la recette Android des animations déjà fusionnées avec le tableau de la charte visuelle.
3. Ne produire un complément d'animation que sur écart reproductible documenté, dans une PR indépendante et coordonnée avec 5.8.1/5.8.2.
