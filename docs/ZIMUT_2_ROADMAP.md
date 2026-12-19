# Zimut 2.0 — contrat de refonte et feuille de route

Base figée : `87e1c7279c7c94fd68d39d23a2ec08023960e679` (PR #602, villages de la Sylve).
Branches : `main` et `backup/pre-zimut-2.0` préservées ; développement exclusivement par PR vers `zimut-2.0`.
Pas de fusion vers main avant validation utilisateur. Les références Dofus Touch et Wakfu PC concernent la qualité, la lisibilité et l’ergonomie, sans copier leurs assets ou leurs interfaces.

## Contrat fonctionnel
- Cinq modes à préserver : Tactique, Aventure Iso, Aventure 3D, Conquête et JCC (hors chantier, aucune modification).
- Retenir ISO comme vue d’Aventure isométrique cible ; inventorier et récupérer les briques utiles du Diorama avant tout retrait de son accès. Ne pas supprimer ses données ou assets tant que les sauvegardes et accès ne sont pas migrés et testés.
- Aventure 3D indépendante ; pas de bascule directe entre modes. XP, roster, objets, équipements, ressources et déblocages communs.
- Interfaces familières : amélioration progressive des composants, sans bouleversement des parcours.
- Aucune suppression définitive de classe, sort ou sauvegarde ; une réduction du périmètre pilote est possible, sans bloquer les classes existantes. Refonte des sprites possible, après inventaire et validation.
- Android prioritaire ; validation réelle sur appareil et comparaison avec le projet actuel. PC également conservé.
- Une seule zone pilote Sylve avant toute généralisation aux autres nations.

## Phases et portes de validation
| Phase | Lot | Porte de validation |
|---|---|---|
| 0 | Stabilisation, référence, CI dédiée au périmètre | branches intactes, tests et référence visuelle/perf sur Android |
| 1 | Noyau combat (géométrie, RNG, état, commandes, événements) | tests de règles, scénarios reproductibles, compatibilité Tactique et Iso |
| 2 | Catalogues et progression | migration, absence de perte/duplication, isolation spatiale des modes |
| 3 | Exploration Iso et Sylve | comparaison 2D/2,5D, accès, collisions, composition et fluidité |
| 4 | Personnages et animations | palette, échelle, poses, orientation, couverture des actions |
| 5 | Combat visuel et sorts | prévisualisations, respect des règles, caméra optionnelle |
| 6 | Villages, PNJ, activités, donjon | parcours quête-combat-récompense validé |
| 7 | Interfaces | ergonomie familière, tests tactiles et lisibilité |
| 8 | Performance Android (transversal) | mesures de frame time, mémoire, chauffe, stabilité |
| 9 | Généralisation | Sylve validée avant extension aux nations et autres modes |

## Premier lot (0/1)
- Extraire la géométrie tactique de Combat.gd dans CombatGeometry.gd, avec façade de compatibilité et mêmes algorithmes/ordre de parcours.
- Injecter le RNG de GameManager dans les calculs des coups critiques et de la variance des dégâts. Prévisualisations sans consommation du flux. API historique conservée pour les appels externes sans RNG.
- Exposer set_combat_seed pour les scénarios de tests ; ce lot ne promet pas encore un replay déterministe de toute une partie (récompenses, IA et dépendances externes à auditer).
- Activer le workflow existant pour PR vers zimut-2.0 ; ne pas écrire le journal de main ni publier build-latest depuis cette branche.
- Ajouter deux tests headless inscrits en CI ; garder les tests existants. Pas de changement d’interface, de catalogue ni de mode dans ce premier lot.
- À suivre : extraire état et commandes du GameManager, remplacer les accès directs aux scènes par des interfaces/événements ; vérifier les transitions et la compatibilité des sauvegardes avant de désactiver le Diorama.

## Statut
Branche de référence créée ; premier lot soumis à validation. Les résultats GitHub Actions et les mesures sur appareil doivent être reportés séparément ; aucune performance ni CI verte ne peut être présumée.
