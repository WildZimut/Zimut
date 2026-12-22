# Phase 04 — Personnages et animations

## Gel absolu des modèles — décision confirmée par Charlie

**IL NE FAUT PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES SIX PERSONNAGES 3D POUR ZIMUT 2.0.** Ne pas modifier ou réexporter leurs GLB/BLEND ; ne pas changer les maillages, géométries, proportions, silhouettes, visages, couleurs de peau, matériaux, textures, tenues de base, squelettes, skinning ou équipements modulaires. **Ne pas exécuter les générateurs Blender, scripts V4 ou commandes de reproduction présentes dans les anciens documents.** Le style old-school/rétro actuel est assumé.

Le plafond confirmé par Charlie est de **45 000 triangles par personnage**. C'est un maximum, pas une cible ; il n'autorise ni décimation ni remodelage. Les anciennes limites de 30 000 ou 36 000 triangles et les objectifs de « proportions non chibi » ou de refonte cel-shading ne sont plus des consignes applicables aux héros actuels.

Sont autorisés : clips et réglages d'animation séparés des fichiers de modèle, positionnement externe, transitions, appuis, FX originaux, éclairage de scène, ombres, ancrage, cadrage et optimisation mesurée. Si une exception technique impose de modifier un asset, documenter les alternatives, prouver que l'apparence et la géométrie restent identiques et obtenir **l'accord explicite préalable de Charlie** avant toute modification.

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.** Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

## NOUVELLES CONSIGNES PRIORITAIRES — Postures d’attaque et ancrage en donjon

Rechercher des postures **naturelles et dynamiques**, des attaques expressives et une articulation continue entre préparation, geste, émission du FX, impact, réaction et récupération. Les héros, cibles et invocations restent visibles et bien ancrés ; les effets ne masquent ni les appuis, ni les barres d’information, ni le code `BoardColors`. La vidéo Dofus inspire uniquement la fluidité et l’intensité, jamais une reproduction de posture, de geste, d’effet ou de timing.

Ces objectifs s’évaluent d’abord avec les clips et réglages externes existants, sans modifier les modèles, squelettes, skinning, matériaux ou proportions. Ne produire un complément d’animation que sur un écart reproductible consigné dans [`RECETTE_ANDROID.md`](../docs/zimut2/phase4/RECETTE_ANDROID.md), avec aperçus Zimut et accord de Charlie. Une PR indépendante par classe ou défaut, coordonnée avec 5.8.2 pour les réactions et 5.8.3 pour les FX ; ne pas rouvrir les chronologies #645/#651 ni les acquis #629/#630/#634/#638 sans preuve.

## État et priorité

Priorité P0. Au head `91331eb2`, les lots 4.1 à 4.5 sont fusionnés : animations (#629/#630/#634/#638), seuil de test harmonisé à 45 000 (#643) et protocole Android (#646). La matrice headless passe ; les mesures et le ressenti sur appareil restent à obtenir avec le protocole existant. Ne pas refaire ces lots.

## Travail demandé

- Auditer les `AnimationPlayer`/`AnimationTree`, états et événements réels avant toute intervention.
- Améliorer avec des clips séparés ou des réglages externes : idle, marche, course, départ/arrêt, virage, garde, attaque mêlée/distance, incantation, impact, esquive, mort et retour idle.
- Réduire la rigidité par la flexion, le transfert de poids, le bassin/les épaules, l'anticipation, le suivi et la récupération, sans toucher au squelette ou au skinning des assets.
- Synchroniser pieds et vitesse, éviter glissement, double root motion et clipping par les systèmes d'animation et de positionnement externes.
- Tester en Aventure ISO/3D les transitions, diagonales, pentes, origine pieds/sol et caméra ; en Tactique et combat Aventure, l'orientation vers la cible et le timing piloté par le moteur sans modifier les règles.
- Fournir des vidéos/PNG originaux de Zimut avant/après à vitesse normale et faire valider toute évolution artistique importante avant intégration.

## Critères de livraison

Matrice 6 classes × modes applicables × animations, aucun pied enterré ni barre de vie masquée, pas de T-pose, impacts synchronisés sans bloquer le tour, tests et CI, mesures Android et validation utilisateur distincte. Aucun changement de règles, de progression, de sauvegarde ou d'équipement dans une PR d'animation.

## Acquis techniques récents

La PR [#643](https://github.com/WildZimut/Zimut/pull/643) (`ea339a3d`) a harmonisé les deux contrôles de `test_zimut_hero_art.gd` à **45 000 triangles**, sans modifier, régénérer ou décimer aucun modèle. La PR [#646](https://github.com/WildZimut/Zimut/pull/646) (`fb8b90b7`) a ajouté le protocole et le tableau de [`RECETTE_ANDROID.md`](../docs/zimut2/phase4/RECETTE_ANDROID.md). Ces chantiers sont clos côté préparation ; seule la mesure sur appareil reste à consigner.

## Responsabilités et dépendances

La phase 4 possède les clips, les postures et leur lecture. Les lots 5.8.1/5.8.2 consomment les animations et événements pour la synchronisation et les réactions ; 5.8.3 consomme les mêmes gestes pour l’intensité des FX, sans créer un second rig. La phase 3 possède les décors, l’occlusion et l’échelle apparente des donjons ; 5.8.4 coordonne ancrage et cadrage. Les PR visuelles ne modifient jamais l'équilibrage 5.6.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR existantes, cibler `zimut-2.0`, exécuter les tests concernés et documenter les limites. Une PR par chantier indépendant, CI verte avant Ready to Merge, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.

## Suivi

| Chantier | PR / SHA head / SHA merge | CI head PR | Fusion | Validation distincte | Reste à faire |
|---|---|---|---|---|---|
| 4.1 — locomotion | [#629](https://github.com/WildZimut/Zimut/pull/629) / `3f17ef5c` / `46d52980` | verte | fusionnée | ressentis Android/joueur à confirmer | recette sur appareil |
| 4.2 — haut du corps et esquive | [#630](https://github.com/WildZimut/Zimut/pull/630) / `c3611f5d` / `5e3d56aa` | verte | fusionnée | ressentis Android/joueur à confirmer | timings réels et transitions à mesurer avec 5.8 |
| 4.2b — gardes des six classes | [#634](https://github.com/WildZimut/Zimut/pull/634) / `06a7b8e6` / `67d78d96` | verte | fusionnée | ressentis Android/joueur à confirmer | recette des six classes |
| 4.3 — pieds au sol et matrice | [#638](https://github.com/WildZimut/Zimut/pull/638) / `7fc8a9a2` / `8d763620` | verte | fusionnée | Android réel non fait dans l'audit | validation en situation |
| 4.4 — harmonisation seuil de test 45 000 | [#643](https://github.com/WildZimut/Zimut/pull/643) / `3f233c46` / `ea339a3d` | verte | fusionnée | tests verts, aucun modèle changé | aucun sur le seuil ; préserver les assets |
| 4.5 — recette Android : protocole et tableau de référence | [#646](https://github.com/WildZimut/Zimut/pull/646) / `d20b260b` / `fb8b90b7` | workflow non déclenché (docs) | fusionnée | protocole prêt, mesures appareil à obtenir | remplir le tableau et R1–R11, puis reporter les verdicts |
| 4.6 — postures d’attaque et ancrage en donjon | PR documentaire dédiée / SHA à reporter | workflow non déclenché | consignes préparées | écarts et aperçus à valider par Charlie | documenter les gaps R6/R9/R11, puis PR indépendantes par classe/défaut |

Références : [matrice 4.3](../docs/zimut2/phase4/MATRICE_PHASE4.md), captures `locomotion/`, `combat/`, `gardes/` et `clipping/`. Le document [README V4](../docs/zimut2/phase4/README.md) est une **archive historique gelée** : ne pas suivre ses commandes de génération.

## Prochains chantiers proposés

1. Exécuter la recette Android existante, remplir ses champs « À mesurer » et consigner R1–R11 sans inventer de résultat.
2. Documenter tout écart de posture, d’ancrage ou d’articulation geste–FX avec une reproduction Zimut à vitesse normale.
3. Ne produire un complément d’animation que sur écart validé, dans une PR indépendante par classe ou défaut, coordonnée avec 5.8.2/5.8.3 et sans modifier les modèles actuels.
