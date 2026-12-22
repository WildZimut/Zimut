# Phase 04 — Personnages et animations

## État et priorité
Priorité P0. Tank et Chasseur validés ; Assassin, Heal, Mage, Sylvain intégrés selon pilotage, tests utilisateur à confirmer.

## Travail demandé
- Auditer rigs, AnimationPlayer/AnimationTree, états et événements réels.
- Produire clips idle, marche, course, départ/arrêt, virage, attaque mêlée/distance, incantation, impact, esquive si existante, mort et retour idle.
- Réduire rigidité : flexion genoux/coudes, transfert poids, mouvement bassin/épaules, anticipation, suivi et récupération, poses distinctes par classe.
- Synchroniser pieds et vitesse, éviter glissement, root motion double et clipping.
- En Aventure ISO/3D tester transitions, diagonales, pentes, origine pieds/sol et caméra.
- En Tactique et combat Aventure tester déplacement case à case, orientation vers cible conservée après attaque, arc du Chasseur, timing impact piloté par moteur sans modifier règles.
- Préserver squelette compatible, équipements modulaires, silhouettes, proportions non chibi, cel-shading et budget maximal de 45 000 triangles par personnage.
- Ce plafond remplace celui de 30 000 triangles, qui conduisait parfois à des modèles réduits à environ 19 000 triangles. Ne pas appliquer de décimation systématique ni de marge arbitraire sous le plafond : privilégier la qualité des silhouettes, des déformations et des détails utiles. 45 000 est un maximum, pas un minimum ni une cible obligatoire. Mesurer le nombre réel de triangles exportés et vérifier les performances Android en situation de jeu.
- Ne pas dégrader modèles validés ; fournir vidéos/PNG comparatifs avant push de changements artistiques.
- Découper PR locomotion, combat, corrections clipping/perf.

## Critères de livraison
Matrice 6 classes × modes applicables × animations, vidéos avant/après, aucun pied enterré ni barre de vie masquée, pas de T-pose, impacts synchronisés, CI/APK et test Android. Les animations ne doivent pas bloquer le tour.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.

## Suivi
- Phase 4.1 — Locomotion (départ/freinage, cadence de virage, enrôlement des hanches) : branche `vibe/phase4-1-locomotion-d4dee4`, PR à compléter avec son numéro après ouverture, SHA du commit à reporter. Tests locaux : test_hero_motion_polish (4 nouveaux contrôles), test_modular_hero_bridge, test_zimut_hero_art, test_glb_equipment, test_p7_poses, test_hero3d_direct, test_sprite_animation_coverage, test_visual_polish, test_adventure_mode_isolation — tous verts. Captures avant/après : docs/zimut2/phase4/locomotion/. Reste à faire : 4.2 (esquive, mort→retour idle, poses par classe), 4.3 (clipping/perf, matrice complète), validation Android. Validation utilisateur : en attente.
- Phase 4.2 — Combat, vie du haut du corps + esquive : branche `vibe/phase4-2-combat-d4dee4`, PR à compléter. Garde de combat animée (respiration amplifiée, balancement d'épaules et de tête en harmoniques de la pose, transfert de poids dans la marge validée par test_glb_equipment), attaques avec torsion de colonne + transfert de poids + tête qui suit, impact renforcé (torse), nouvelle pose `dodge` câblée à `GridManager._play_status` (« Esquive ! » → `EntityView.dodge_react()`), clip `dodge` ajouté aux modèles modulaires. Tests : test_hero_motion_polish (5 nouveaux contrôles) + batterie héros et CI verte localement. Captures : docs/zimut2/phase4/combat/. Reste à faire : mort → retour idle, poses par classe, 4.3. Validation utilisateur : en attente.

## Référence visuelle transversale (22 décembre 2026)

Lire [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md), sections Personnages et animations, FX et mise en scène, 5.8.1/2/4/6. Priorité à la souplesse, aux appuis, à l'anticipation, aux réactions et à l'identité des six classes, en exploitant les travaux 4.1/4.2 existants. Le budget maximal reste **45 000 triangles par personnage**, sans décimation systématique ; squelette, équipements modulaires et modèles validés préservés. Ne pas copier les animations, silhouettes ou assets reconnaissables de jeux tiers ; proposer des aperçus originaux de Zimut avant toute évolution artistique majeure. Les animations doivent alimenter la mise en scène 5.8 sans dupliquer les systèmes ni modifier les règles du moteur. Recette des modes concernés, comparatifs à vitesse normale, CI et performances Android. Une PR par sous-phase ou chantier indépendant.
