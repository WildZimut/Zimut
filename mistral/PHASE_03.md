# Phase 03 — Sylve et nations

## Consignes prioritaires — gel et inspiration

**Ne pas recréer, régénérer, remodeler ou refondre les six personnages 3D.** Ne modifier ni leurs GLB/BLEND, maillages, matériaux, textures, visages, couleurs de peau, proportions, silhouettes, squelettes, skinning ou équipements modulaires pour les rapprocher du décor ou des ennemis. Leur style old-school/rétro est assumé. Le plafond confirmé reste de **45 000 triangles par personnage**, sans décimation ni remodelage. Toute exception sur un asset exige l'accord explicite préalable de Charlie.

Améliorer la phase 3 par les décors, l'échelle apparente, l'éclairage de scène, les ombres, l'occlusion et la lisibilité. La vidéo Dofus ajoutée dans `mistral/assets` est une **inspiration uniquement** : ne reproduire à l'identique aucun de ses décors, cases, personnages, sorts, FX, interfaces ou timings. Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.**

## PRIORITÉS SYLVE — ponts, PNJ et composition de la carte

Les nouveaux signalements de Charlie sont limités à la **Sylve en vue ISO** et sont détaillés dans [RECETTE_SYLVE.md](../docs/zimut2/phase3/RECETTE_SYLVE.md) :

- **Sorties de pont** : reproduire le passage encore derrière le tablier ou les garde-corps avec héros et Gligli, dans les deux sens et sur tous les ponts de la Sylve. Préserver #644/#650 et ne rouvrir une correction qu’après reproduction sur le build courant.
- **Visibilité des PNJ** : inventorier tous les PNJ réellement instanciés et vérifier silhouette, pieds, nom et marqueur. Identifier l’unité masquée par le saule sur la capture avant de choisir entre placement, décor et focus ; ne pas augmenter le plafond de foci sans preuve et mesure Android.
- **Intégration de la carte** : contrôler accès, collisions, ancrage, échelle, chemins, points de repère, répétitions et mini-carte. Corriger des placements localisés après aperçu Charlie, sans régénérer toute la Sylve.

Les captures fournies sont des signalements, pas des preuves avant/après ; produire des captures Zimut originales à vitesse normale. Les marqueurs de quête relèvent de la phase 6 (`mistral/PHASE_06.md`) et la cohérence des effectifs carte/combat de la phase 5 (`docs/zimut2/phase5/EFFECTIFS_GROUPES.md`), sans dupliquer ces chantiers ici.

## NOUVELLES CONSIGNES PRIORITAIRES — Décors et combats de donjon

Renforcer les décors de donjon et leur lisibilité **sans reconstruire les salles existantes ni copier la vidéo Dofus**. Les héros, ennemis et invocations doivent rester identifiables ; les FX spectaculaires ne doivent jamais masquer les combattants, les cases, les obstacles, la timeline, les PA/PM/PV ou les zones de sélection/danger. Conserver le code `BoardColors` : vert `#126b14` pour les déplacements, bleu `#080f70` pour la portée des sorts, orange pour la zone d’effet et rouge pour le danger selon les usages actuels.

Auditer d’abord `AdvIsoRoom.gd`, `AdvIsoPiece.gd` et `AdvIsoDecor.gd`, notamment les meubles sur le plateau, les voiles d’ombre et les effets lave/braises/brume/bulles/poissons/rayons/lucioles/vapeur. Vérifier les proportions et l’ancrage sans redimensionner les héros, ainsi que la limite de huit points de `IsoGridView.focus_points()` avec une composition contenant des invocations. Ne pas présumer de bug ni modifier ce plafond sans reproduction et mesure Android.

Le protocole et les critères D1–D8 sont dans [`docs/zimut2/phase3/RECETTE_DONJON.md`](../docs/zimut2/phase3/RECETTE_DONJON.md). Choisir la salle pilote avec Charlie, fournir des aperçus originaux Zimut avant intégration et ouvrir une PR indépendante par thème ou défaut validé. Ne pas généraliser aux dix Nations avant validation. La phase 6 conserve le scénario, les rencontres, les récompenses et la progression.

## État et priorité

Partielle, en complément de la phase 6. Au head `516e3d03`, le sol plat ISO (#632), les pieds (#638), les tabliers (#644), le diagnostic d’occlusion (#649), la visibilité de Gligli (#650) et la recette de donjon (#652) sont fusionnés. Les salles de donjon procédurales existent déjà : la priorité est leur recette visuelle, pas leur reconstruction. La validation visuelle et Android reste distincte de la CI.

## Travail demandé

- Auditer la carte Sylve : ponts/pontons superposés, PNJ et loups mal placés, collisions, accès donjons et mini-carte, en exécutant [RECETTE_SYLVE.md](../docs/zimut2/phase3/RECETTE_SYLVE.md) avant toute retouche.
- Construire une zone pilote village/hameaux, champs, pâturages, rivière, forêt et chemins cohérents.
- Reproduire puis diagnostiquer les signalements d'enfoncement, de disparition ou d'occlusion dans les vidéos `Zimut~2/5/6.mp4` sur le build courant. Consigner mode, scène, position, caméra, SHA et vidéo originale à vitesse normale. Les vidéos et les anciens échantillonnages ne suffisent pas à établir la cause : ne pas présumer un bug de cache ou d'occlusion sans reproduction.
- Préserver le correctif #632 et le relief des modes 3D ; ne pas rouvrir inutilement le sol plat ou le clipping traité par #638.
- Définir une charte originale par nation (matériaux, végétation, relief, architecture), soumettre les aperçus avant généralisation.
- Réutiliser les assets existants et éviter les bâtiments dispersés sans logique.
- Pour les donjons, auditer les salles et effets d’ambiance existants avec [`docs/COMBATS_DONJON.md`](../docs/COMBATS_DONJON.md) et [`RECETTE_DONJON.md`](../docs/zimut2/phase3/RECETTE_DONJON.md) avant toute retouche ; préserver obstacles, graines, portails et progression.

## Critères de livraison

Parcours complet sans blocage, diagnostic reproductible, captures Zimut avant/après à vitesse normale, cohérence visuelle, mesures Android et validation utilisateur distincte. Une PR par correction ou zone indépendante.

## Responsabilités et dépendances

La phase 3 possède l'occlusion d'environnement, les décors de donjon et leur échelle apparente. La phase 4 possède les clips et les appuis des héros. Les lots 5.8.2/5.8.3 consomment ces décors pour les réactions et les FX ; 5.8.4 coordonne ancrage et cadrage sans dupliquer les systèmes. La phase 6 possède les PNJ, les interactions, les marqueurs de quête, le scénario et la progression du donjon ; la phase 5 possède la génération des rencontres et le contrat d’effectif carte/combat. Tester la visibilité des invocations avec la limite de huit focus, sans modifier les règles ni les collisions. Coordonner toute PR commune avant de modifier les mêmes fichiers.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR existantes, cibler `zimut-2.0`, exécuter les tests concernés et documenter les limites. CI verte avant Ready to Merge, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.

## Suivi

| Chantier | PR / SHA de merge | CI head PR | État | Validation distincte | Reste à faire |
|---|---|---|---|---|---|
| Sol plat ISO | [#632](https://github.com/WildZimut/Zimut/pull/632) / `2eeace78` | verte | fusionnée | enfoncement validé en jeu par Charlie | contrôler le relief 3D préservé |
| Pieds au sol, acquis lié | [#638](https://github.com/WildZimut/Zimut/pull/638) / `8d763620` | verte | fusionnée | Android réel non fait dans l'audit | ne pas dupliquer ; utiliser la matrice 4.3 |
| Tabliers de pont (disparition entrées/sorties) | [#644](https://github.com/WildZimut/Zimut/pull/644) / `05c3042a` | verte | fusionnée | appareil à confirmer | nouveau signalement S2b de sortie à reproduire ; préserver l’acquis sans le rouvrir sans preuve |
| Diagnostic occlusion/disparition | [#649](https://github.com/WildZimut/Zimut/pull/649) / `ece89330` | verte | fusionnée | à relire par Charlie | [DIAGNOSTIC_OCCLUSION_PHASE3.md](DIAGNOSTIC_OCCLUSION_PHASE3.md) : S4 non reproduit, S5 historique complété par le signalement S5b |
| Gligli visible sur les tabliers (S3) | [#650](https://github.com/WildZimut/Zimut/pull/650) / `97c88253` | verte | fusionnée | appareil à confirmer | acquis à préserver ; recette S2b héros + Gligli sur appareil, sans dupliquer le biais |
| Visibilité PNJ/décor et composition Sylve | cette PR (consignation + `tests/diag_sylve_unites.gd`) | voir PR | S2b et S5b exécutés sur le head courant : non reproduits ; S6 en partie bloqué sur la capture Charlie | inventaire 72 unités consigné, à relire par Charlie | défauts à re-signaler avec sauvegarde/case si encore visibles ; composition locale avec aperçus |
| Donjons — décors, FX d’ambiance et visibilité | [#652](https://github.com/WildZimut/Zimut/pull/652) / `516e3d03` | workflow non déclenché | fusionnée | salle pilote et validation Charlie à obtenir | exécuter [RECETTE_DONJON.md](../docs/zimut2/phase3/RECETTE_DONJON.md), puis PR indépendantes par thème/défaut |
| Audit décors donjon (52 salles) | cette PR (consignation + `tests/shot_salles_audit.gd`) | voir PR | D5 audité sur 52 salles : conforme ; D3 logique vérifiée en moteur (plafond 8, unité active d'abord) ; D1/D2/D4/D6/D7 en attente de la salle pilote, D8 appareil | audit à relire par Charlie ; salle pilote à choisir | scénarios en jeu sur la salle pilote, puis PR indépendantes par thème si défaut |
| Zone pilote Sylve et charte des nations | à créer | à exécuter | partielle | aperçus et validation préalable | lots indépendants après diagnostic |
