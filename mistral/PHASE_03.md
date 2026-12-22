# Phase 03 — Sylve et nations

## Consignes prioritaires — gel et inspiration

**Ne pas recréer, régénérer, remodeler ou refondre les six personnages 3D.** Ne modifier ni leurs GLB/BLEND, maillages, matériaux, textures, visages, couleurs de peau, proportions, silhouettes, squelettes, skinning ou équipements modulaires pour les rapprocher du décor ou des ennemis. Leur style old-school/rétro est assumé. Le plafond confirmé reste de **45 000 triangles par personnage**, sans décimation ni remodelage. Toute exception sur un asset exige l'accord explicite préalable de Charlie.

Améliorer la phase 3 par les décors, l'échelle apparente, l'éclairage de scène, les ombres, l'occlusion et la lisibilité. La vidéo Dofus ajoutée dans `mistral/assets` est une **inspiration uniquement** : ne reproduire à l'identique aucun de ses décors, cases, personnages, sorts, FX, interfaces ou timings. Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.**

## État et priorité

Partielle, en complément de la phase 6. Le sol plat ISO est intégré par #632 ; les pieds et la matrice des six classes ont été traités séparément par #638. La validation visuelle et Android reste distincte de la CI.

## Travail demandé

- Auditer la carte Sylve : ponts/pontons superposés, PNJ et loups mal placés, collisions, accès donjons et mini-carte.
- Construire une zone pilote village/hameaux, champs, pâturages, rivière, forêt et chemins cohérents.
- Reproduire puis diagnostiquer les signalements d'enfoncement, de disparition ou d'occlusion dans les vidéos `Zimut~2/5/6.mp4` sur le build courant. Consigner mode, scène, position, caméra, SHA et vidéo originale à vitesse normale. Les vidéos et les anciens échantillonnages ne suffisent pas à établir la cause : ne pas présumer un bug de cache ou d'occlusion sans reproduction.
- Préserver le correctif #632 et le relief des modes 3D ; ne pas rouvrir inutilement le sol plat ou le clipping traité par #638.
- Définir une charte originale par nation (matériaux, végétation, relief, architecture), soumettre les aperçus avant généralisation.
- Réutiliser les assets existants et éviter les bâtiments dispersés sans logique.

## Critères de livraison

Parcours complet sans blocage, diagnostic reproductible, captures Zimut avant/après à vitesse normale, cohérence visuelle, mesures Android et validation utilisateur distincte. Une PR par correction ou zone indépendante.

## Responsabilités et dépendances

La phase 3 possède l'occlusion d'environnement et la cohérence des décors. La phase 4 possède les clips et les appuis des héros. Le lot 5.8.4 consomme ces résultats pour l'ancrage, les ombres de contact et le cadrage ; il ne doit pas dupliquer les systèmes. Coordonner toute PR commune avant de modifier les mêmes fichiers.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR existantes, cibler `zimut-2.0`, exécuter les tests concernés et documenter les limites. CI verte avant Ready to Merge, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.

## Suivi

| Chantier | PR / SHA de merge | CI head PR | État | Validation distincte | Reste à faire |
|---|---|---|---|---|---|
| Sol plat ISO | [#632](https://github.com/WildZimut/Zimut/pull/632) / `2eeace78` | verte | fusionnée | enfoncement validé en jeu par Charlie | contrôler le relief 3D préservé |
| Pieds au sol, acquis lié | [#638](https://github.com/WildZimut/Zimut/pull/638) / `8d763620` | verte | fusionnée | Android réel non fait dans l'audit | ne pas dupliquer ; utiliser la matrice 4.3 |
| Tabliers de pont (disparition entrées/sorties) | [#644](https://github.com/WildZimut/Zimut/pull/644) / `05c3042a` | verte | fusionnée | appareil à confirmer | test S2 en jeu ; Gligli dérivé en chantier dédié |
| Diagnostic occlusion/disparition | cette PR (documentaire) | voir PR | consigné | à relire par Charlie | [DIAGNOSTIC_OCCLUSION_PHASE3.md](DIAGNOSTIC_OCCLUSION_PHASE3.md) : S3 ouvert (Gligli), S4 non reproduit, S5 piste |
| Zone pilote Sylve et charte des nations | à créer | à exécuter | partielle | aperçus et validation préalable | lots indépendants après diagnostic |
