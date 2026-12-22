# Phase 05 — Combat maîtrises gameplay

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
