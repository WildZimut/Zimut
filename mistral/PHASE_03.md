# Phase 03 — Sylve et nations

## NOUVELLES CONSIGNES PRIORITAIRES — 22 décembre 2026

**Décision confirmée par Charlie : conserver les six personnages 3D actuels pour Zimut 2.0.** Leur esthétique old-school/rétro est assumée et acceptable, même si elle contraste encore avec les décors ou les ennemis. La refonte graphique des héros (modélisation, géométrie, proportions, visages, couleurs de peau, textures, tenues de base et direction artistique) est reportée à une évolution future distincte, qui requerra une nouvelle décision utilisateur. Ce gel artistique prime sur les anciennes suggestions de retouche des héros ; il ne signifie pas l'abandon des travaux d'animation ou de mise en scène. Le plafond de **45 000 triangles par personnage** reste applicable, sans décimation ni remodelage imposé.

Pour la phase 3, améliorer la cohérence par les décors, l'échelle apparente, l'éclairage, les ombres de scène, l'occlusion et la lisibilité. Ne pas modifier les modèles des héros pour les rapprocher du décor ou des ennemis, ni remodeler ces derniers uniquement pour supprimer le contraste rétro. Les nouveaux objectifs transversaux ci-dessous complètent les travaux existants ; comparer avec les PR déjà fusionnées avant intervention. Voir [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).


## État et priorité
Partielle.

## Travail demandé
- Auditer carte Sylve, corriger ponts/pontons superposés, PNJ et loups mal placés, collisions, accès donjons et mini-carte.
- Construire zone pilote village/hameau, champs, pâturages, rivière, forêt et chemins cohérents.
-  Corriger les effets d’enfoncement ou de disparition des personnages tels qu’on peut le voir dans 2 videos de la Sylve postées dans /mistral/assets
- Définir charte par nation (matériaux, végétation, relief, architecture), soumettre aperçus avant généralisation.
- Réutiliser assets existants, éviter bâtiments dispersés sans logique.

## Critères de livraison
Parcours complet sans blocage, captures avant/après, cohérence visuelle et performances Android.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.

## Nouvelles consignes — Référence visuelle transversale (22 décembre 2026)

Appliquer [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md), notamment les sections Monde, lumière et échelle et 5.8.4. Construire une identité originale des nations et une zone pilote lisible ; cohérence des ombres, échelles et occlusions, sans copie des jeux de référence. La vidéo transmise est accélérée : ne pas en déduire le rythme de jeu. La PR #632 (sol ISO plat) est fusionnée : contrôler le résultat sur appareil, préserver le relief des modes 3D et éviter de rouvrir inutilement le correctif. Fournir comparatifs de Zimut, mesures Android et validation utilisateur ; PR indépendante pour chaque chantier. Les travaux 5.8.4 dépendants de la phase 3 doivent être coordonnés, pas dupliqués.
