# Phase 05 — Combat maîtrises gameplay

## NOUVELLES CONSIGNES PRIORITAIRES — 22 décembre 2026

**Décision confirmée par Charlie : conserver les six personnages 3D actuels pour Zimut 2.0.** Leur esthétique old-school/rétro est assumée et acceptable, même si elle contraste encore avec les décors ou les ennemis. La refonte graphique des héros (modélisation, géométrie, proportions, visages, couleurs de peau, textures, tenues de base et direction artistique) est reportée à une évolution future distincte, qui requerra une nouvelle décision utilisateur. Ce gel artistique prime sur les anciennes suggestions de retouche des héros ; il ne signifie pas l'abandon des travaux d'animation ou de mise en scène. Le plafond de **45 000 triangles par personnage** reste applicable, sans décimation ni remodelage imposé.

La phase 5.8 ci-dessous est une **nouvelle consigne de développement**, pas une demande de remplacement des personnages ni un lot déjà livré. Travailler avec les modèles actuels : animations, FX, lumière et ombres de scène, ancrage, caméra, lisibilité, son et performance Android. Ne modifier ni les meshes, ni l'apparence intrinsèque des héros, ni leur équipement modulaire. Ne pas toucher aux maîtrises, à l'équilibrage ou aux règles du moteur dans une PR visuelle. Conserver une PR indépendante par sous-chantier ; contrôler les travaux déjà réalisés avant toute nouvelle implémentation. Voir [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).


## État et priorité
Priorité P0. Phase en cours, PR #627 fusionnée selon pilotage, validation utilisateur à confirmer.
Lot 5.6 : mesure d'équilibrage réalisée (rapport docs/zimut2/phase5/phase5_6.md, outil tools/sim_equilibrage_phase56.py, graine 20261221) et propositions chiffrées en attente de validation ; aucun changement de gameplay appliqué. Reste à faire : exécution des simulations Godot (S05/S06/S12), lot correctif chiffré, lot 5.7 migration + recette Android. Validation utilisateur : à confirmer.

## Travail demandé
- Lire audit/AUDIT_GAMEPLAY_ZIMUT_2.md (si absent sur branche, rechercher main/branches et signaler).
- Cartographier prototype/zimut/data/{sorts,progression_sorts,sorts_styles,spell_icons,sorts_invocations,voies,voies_talents,classes_avancees_rangs}.txt et i18n/en.txt (vérifier chemins).
- Comparer audit au code et prioriser anomalies.
- 5.1 diagnostic; 5.2 quatre maîtrises Vagabond départ, Adepte niveau 10, Maître 30, Héros 60; 5.3 choix de voie/style à chaque stade, talents fins, mécaniques distinctes pour six classes, pas seulement dégâts; proposer synergies, contre-jeu, coûts, limites et respec à valider.
- 5.4 interface : HEROS tout à gauche (vue globale, héros verrouillés grisés non sélectionnables), puis Équipements, Caractéristiques, Maîtrise, Sorts.
- Limiter scroll, modèle équipé visible.
- Vérifier scène réellement ouverte dans chaque mode, pas seulement nouvelle scène inutilisée.
- 5.5 parité FX, placement, prévisualisation, caméra désactivable, orientation après attaque, timeline, invocations, couleurs vert déplacement/bleu sorts, supprimer doublon à nous de jouer.
- 5.6 équilibrage : commencer un héros, deux slots progressifs, six classes débloquées vers niveau 30, pas deux au niveau 3; séparer déblocage classes et rangs HL.
- Simuler combats déterministes à niveaux 1/10/30/60, comparer dégâts par PA, mobilité, contrôle, soins, survie, durée, diversité des compositions et stratégies; tester victoire avec équipe moins puissante grâce au placement.
- Ne pas imposer une composition, éviter boucles infinies et combos dominants.
- Proposer changements chiffrés avant équilibrage massif.
- 5.7 migration et tests Android.
- Préserver 522 entrées de sorts de référence, expliquer écarts, ne pas supprimer contenu arbitrairement.

## Critères de livraison
PR par sous-phase, tests de seuils et migration, captures des cinq onglets sur APK, matrice six classes, rapport d'équilibrage avant/après avec seeds, parité combat ISO/tactique, CI verte.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.

## Nouvelles consignes — Phase 5.8 : Qualité visuelle et mise en scène des combats

La nouvelle référence transversale [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md) définit les objectifs originaux de Zimut à partir des principes de lisibilité et de finition observés dans la vidéo accélérée. Celle-ci ne fixe ni le rythme réel des actions ni le contenu sonore. Elle ne constitue pas un modèle à reproduire.

Découpage proposé, **une PR distincte par sous-chantier** (ou plusieurs PR testables si nécessaire), avec dépendances phase 3/4/5.5 et critères détaillés dans la charte :
- 5.8.1 — Synchronisation animation, lancement, FX et impact à partir des événements du moteur.
- 5.8.2 — Réactions aux impacts et aux différents résultats réellement résolus.
- 5.8.3 — Identité visuelle originale des sorts des six classes et familles FX réutilisables.
- 5.8.4 — Ombres de contact, ancrage au sol, échelle et cadrage.
- 5.8.5 — Mise en valeur des coups critiques, sans modification de leur puissance.
- 5.8.6 — Transitions, interruptions, fluidité et caméra dynamique désactivable.
- 5.8.7 — Ambiances sonores et signaux d'action originaux/licenciés.
- 5.8.8 — Lisibilité tactile et mesures/optimisation Android.

Préserver les sous-phases 5.1 à 5.7, les quatre maîtrises aux seuils déjà fixés, les cinq onglets Personnage, les 522 entrées de sorts de référence, la progression partagée, les sauvegardes et les règles d'équilibrage. Conserver vert pour déplacement et bleu pour sorts. Le moteur reste seul responsable du résultat logique, indépendamment des animations/FX. Vérifier la parité Tactique/Aventure ISO ; tester les autres combats d'aventure lorsqu'applicables. Les travaux existants doivent être vérifiés avant intervention ; ne pas créer un système redondant.
Les comparatifs avant/après de Zimut à vitesse normale, tests réels, liens des PR/SHA, mesures Android et validation utilisateur seront consignés au suivi de chaque lot. Aucun changement de gameplay ou d'art majeur sans validation préalable, aucune fusion sans accord utilisateur.
