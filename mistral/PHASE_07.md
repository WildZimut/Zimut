# Phase 07 — Généralisation et optimisation

## État et priorité
Priorité P2, conditionnée par validation des pilotes 3/5/6.

## Travail demandé
- Inventorier nations et modes réels.
- Extraire modèles réutilisables de zones, données et interactions sans copier aveuglément Sylve.
- Déployer une zone à la fois, préserver identité locale.
- Vérifier Tactique, Aventure ISO, Aventure 3D, Conquête et JCC inchangé; progression partagée, temps de jeu, mini-carte, navigation et zoom tactile Conquête.
- Optimiser Android sur mesures : LOD si utile, instancing, culling, textures, chargement, pooling FX, simulation hors écran.
- Ne pas sacrifier qualité sans accord.
- Préparer matrice de non-régression et migration, APK de release.

## Critères de livraison
Validation pilote préalable, tests par nation/mode, comparaison FPS/mémoire/chargement avec phase 0, aucune perte de progression, CI verte et validation utilisateur.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.
