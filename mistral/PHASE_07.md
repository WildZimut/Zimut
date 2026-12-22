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
Lire [README.md](README.md) et [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md). Créer la branche depuis la dernière `origin/zimut-2.0` et cibler obligatoirement `zimut-2.0` ; `main` n'est pas une cible. Ne commencer qu'après validation des pilotes 3/5/6 et établir la référence Android. Vérifier le code et les PR avant intervention. Ne pas recréer ou modifier les héros 3D et ne pas copier la vidéo Dofus d'inspiration. Une PR par chantier, CI verte, tests et limites consignés, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec SHA, PR, reste à faire et validation utilisateur distincte.
