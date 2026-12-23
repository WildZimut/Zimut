# Passation Mistral — Zimut 2.0

## Point d'entrée obligatoire

Lire d'abord **[ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md)**, qui conserve l'audit historique du head `8d763620` et ajoute une réactualisation au head `91331eb2`, les PR fusionnées, les tests réellement exécutés, les anomalies restantes et la répartition des sessions. Les rapports plus anciens sont des documents datés, pas des constats courants.

**Toute branche de travail doit partir de la dernière `origin/zimut-2.0` et toute PR doit cibler `zimut-2.0`.** `main` peut servir à comparer les divergences, jamais de branche cible pour les prochains travaux Zimut 2.0. Vérifier les PR et issues ouvertes avant de choisir un chantier.

## Gel des personnages 3D — décision confirmée par Charlie

**IL NE FAUT PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES SIX PERSONNAGES 3D POUR ZIMUT 2.0.** Leur style old-school/rétro est assumé et acceptable, y compris lorsqu'il contraste avec les décors ou les ennemis.

Sont interdits dans les chantiers actuels : modification ou réexport des GLB/BLEND, changement de maillage, géométrie, proportions, silhouette, visage, couleur de peau, matériaux, textures, tenue de base, squelette, skinning ou équipement modulaire. **Ne pas exécuter les générateurs Blender, scripts V4 ou anciennes commandes de reproduction des héros.** Les documents `docs/zimut2/phase4/` décrivant ces opérations sont historiques.

Le plafond confirmé par Charlie reste de **45 000 triangles par personnage**. C'est un maximum, pas un objectif ni une autorisation de décimation ou de remodelage. Toute référence à 30 000 ou 36 000 triangles comme limite courante est obsolète.

Sont autorisés : animations et clips séparés des modèles, réglage de leur lecture, positionnement externe, FX originaux, éclairage de scène, ombres de contact, ancrage, cadrage, caméra, son, lisibilité et optimisation Android mesurée. Si une exception technique impose réellement de toucher un asset de héros, il faut d'abord documenter les alternatives, prouver que l'apparence et la géométrie resteront identiques et obtenir **l'accord explicite préalable de Charlie**. À défaut, ne pas modifier l'asset.

## Vidéo d'exemple — inspiration uniquement

`mistral/assets/Screen_Recording_20261222_161458_Google.mp4` montre visiblement une arène **Dofus**. Charlie la fournit comme source d'inspiration pour la finition et la lisibilité. **IL NE FAUT PAS CHERCHER À LA REPRODUIRE À L'IDENTIQUE.** Ne copier ni ses personnages, boss, arènes, cases, sorts, animations, FX, interfaces, textes, sons ou timings. Ne pas en extraire des assets et ne pas dupliquer la vidéo ou ses captures ailleurs dans le dépôt.

Les comparatifs de livraison doivent être des captures et vidéos originales de **Zimut**, à vitesse normale, avec scènes et cadrages comparables. Les vidéos `Zimut~2/5/6.mp4` servent au diagnostic de la phase 3, pas de modèle artistique à copier. Voir [assets/info.md](assets/info.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

## NOUVELLES CONSIGNES PRIORITAIRES — FX d’attaque et décors de donjon

Renforcer la fluidité et l’intensité des attaques ainsi que les décors, principalement en donjon, en s’inspirant uniquement des principes généraux de la vidéo. Les critères communs à toutes les sessions sont :

- héros, ennemis et invocations restent visibles ; les effets spectaculaires ne masquent ni les cibles, ni les barres de vie, ni les informations tactiques ;
- conserver le code couleur Zimut de `BoardColors.gd` : vert `#126b14` pour les déplacements, bleu `#080f70` pour les portées de sorts, orange pour la zone d’effet et rouge pour le danger selon les usages existants ; ne pas recolorer ni recouvrir ces repères et ne pas faire porter une information par la seule couleur ;
- obtenir des postures naturelles et dynamiques, des attaques expressives, des personnages ancrés dans leur environnement et des proportions cohérentes entre personnages et décors ;
- articuler précisément geste, déplacement, émission, impact, réaction et récupération, sans accumuler les particules ni modifier les résultats du moteur ;
- composer des décors denses mais lisibles, avec une échelle et un cadrage cohérents, puis mesurer les effets et l’éclairage sur Android.

**Analyser et réutiliser l’existant avant toute intervention.** Les salles procédurales et leurs décors, la matrice de 786 contextes et 32 familles de la PR #648, les chronologies des PR #645/#651, l’inventaire critique #647, le protocole Android #646 et les corrections de visibilité #644/#649/#650 ne doivent pas être refaits. Une absence de preuve visuelle ou Android ne doit pas être transformée en réécriture du système.

Les consignes sont réparties dans **cinq PR documentaires indépendantes**, toutes basées sur `zimut-2.0` :

| Chantier documentaire | Documents propriétaires |
|---|---|
| Pilotage transversal — cette PR | `mistral/README.md`, `REFERENCE_QUALITE_VISUELLE.md`, `ETAT_DES_LIEUX.md`, `assets/info.md` et index `PHASE_05.md` |
| Phase 3 — décors de donjon, [#652](https://github.com/WildZimut/Zimut/pull/652) | `PHASE_03.md`, `docs/COMBATS_DONJON.md`, `docs/zimut2/phase3/RECETTE_DONJON.md` |
| Phase 4 — postures et ancrage, [#653](https://github.com/WildZimut/Zimut/pull/653) | `PHASE_04.md`, `docs/zimut2/phase4/RECETTE_ANDROID.md` |
| Phase 5.8.2 — réactions et rythme, [#654](https://github.com/WildZimut/Zimut/pull/654) | `docs/zimut2/phase5/phase5_8_2.md` |
| Phase 5.8.3 — FX d’attaque, [#655](https://github.com/WildZimut/Zimut/pull/655) | `docs/zimut2/phase5/phase5_8_3.md` |

Ces chemins de cahiers peuvent n’exister que dans leur PR dédiée : les documents transversaux les citent en code inline pour rester fusionnables indépendamment. Pour l’implémentation, choisir avec Charlie une salle et une classe pilotes, reproduire le gap sur le build courant et présenter des aperçus Zimut originaux avant intégration. Une PR d’implémentation indépendante par classe, thème, scénario ou défaut ; aucune modification des six héros et aucune fusion sans accord de Charlie.

## Priorités et répartition

1. Phase 4 : postures d’attaque, appuis et ancrage en donjon, à modèles strictement inchangés.
2. Phase 5 : maîtrises, spécialisations, intégrité, équilibrage mesuré, progression et interface Personnage ; A18 et le fallback A04 sont désormais corrigés par #641/#642.
3. Phase 5.8 : réactions et rythme en 5.8.2, puis exemples originaux de FX d’attaque en 5.8.3, en réutilisant les PR #645/#647/#648/#651.
4. Phase 3 puis phase 6 : décors et visibilité des donjons dans la zone pilote, puis vie du monde ; la phase 6 conserve scénarios, rencontres, récompenses et progression.
5. Phase 7 : généralisation et optimisation seulement après validation des pilotes et mesures Android.

La matrice détaillée des propriétaires et dépendances est dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md). Une PR indépendante par chantier ou sous-phase ; ne jamais regrouper plusieurs phases. Présenter les modifications artistiques importantes et les décisions structurantes de gameplay avant leur intégration. Ne pas fusionner sans l'accord de Charlie.

## Invariants fonctionnels

Préserver les sauvegardes, la progression partagée, les six classes, les équipements modulaires visibles, les 522 entrées du catalogue de sorts et les cinq modes : Tactique, Aventure ISO, Aventure 3D, Conquête et JCC inchangé. Ne pas réintroduire Diorama. Le moteur de combat reste l'unique autorité des règles, cibles, dégâts et résultats. Une PR visuelle ne modifie ni PA, dégâts, équilibrage, maîtrises, progression ou sauvegardes.

Android reste prioritaire. Ne jamais confondre CI verte, test headless, validation sur appareil et validation utilisateur.

## Audits et documents historiques

- Audit gameplay initial : **[`audit/AUDIT_GAMEPLAY_ZIMUT_2.MD`](../audit/AUDIT_GAMEPLAY_ZIMUT_2.MD)**, extension `.MD` majuscule, base figée au commit `3b266d06`.
- Réactualisation courante : **[ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md)**, section A01–A18.
- Rapport de simulation : [`docs/zimut2/phase5/phase5_6.md`](../docs/zimut2/phase5/phase5_6.md), avec les corrections postérieures consignées dans l'état des lieux.
- Les documents Combat Evolution et les anciens lots de phase 4/5 doivent être lus avec leur date et leurs avertissements ; ne pas réutiliser leurs compteurs ou leurs commandes de génération sans vérifier le code courant.

## Découpage, CI et traçabilité des PR

- Nommer la PR avec sa phase/sous-phase et identifier les dépendances ainsi que la cible `zimut-2.0`.
- Décrire objectifs, fichiers, changements, critères d'acceptation, tests réellement exécutés, résultats CI, risques, décisions et reste à faire.
- Joindre captures/vidéos Zimut pour les changements visuels, mesures Android et APK ou artefact de test lorsque pertinent.
- Mettre à jour le suivi de phase avec lien de PR, SHA, statut CI, statut de fusion et **validation utilisateur distincte**.
- **Draft** : implémentation en cours. **Ready for Review** : périmètre terminé et preuves disponibles pour revue. **Ready to Merge** : CI verte et preuves requises réunies. La fusion reste soumise à l'accord explicite de Charlie.
- Le workflow ne se déclenche que pour `prototype/zimut/**` ou sa propre modification. Pour une PR uniquement documentaire, consigner les vérifications de liens et de contenu et ne pas déclarer une CI verte si aucun run n'a été déclenché.
- Les artefacts d'une PR non fusionnée restent disponibles dans CI ; les pré-releases sont publiées après intégration selon la configuration en vigueur.
