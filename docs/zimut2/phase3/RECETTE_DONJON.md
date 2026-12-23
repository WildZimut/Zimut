# Phase 3 — Recette visuelle des décors et combats de donjon

**Statut : cahier de recette à exécuter, pas un constat de validation.** Base de préparation : `zimut-2.0` au head `91331eb2`. Les salles, les effets et les tests cités existent déjà ; cette PR documentaire ne modifie ni leur code ni leurs assets et ne rejoue pas les combats.

## 1. Acquis à préserver et à auditer avant toute retouche

- Salles modulaires et procédurales par Nation : `AdvIsoRoom.gd`, `AdvIsoPiece.gd`, `AdvIsoDecor.gd`, documentées dans [`docs/COMBATS_DONJON.md`](../../COMBATS_DONJON.md).
- Sol plat ISO #632, pieds au sol #638, tabliers #644, diagnostic #649 et visibilité de Gligli #650. Ne pas rouvrir ces correctifs sans reproduction nouvelle.
- Obstacles `decor`, formes jouables, graines déterministes, portails et progression salle par salle. Une PR visuelle ne change ni les collisions, ni la ligne de vue, ni les règles, ni les sauvegardes.
- Effets d’ambiance déjà présents à examiner en priorité : lave, braises, brume, bulles, poissons, rayons, lucioles et vapeur, ainsi que les voiles d’ombre et les meubles placés sur le plateau.

La vidéo Dofus de `mistral/assets` guide uniquement des principes de fluidité, d’intensité et de composition. **Elle ne doit pas être reproduite à l’identique** : aucun décor, personnage, sort, FX, interface, son ou timing n’est copié. Les preuves sont exclusivement des captures et vidéos originales de Zimut à vitesse normale.

## 2. Règles non négociables

- **Ne pas recréer, régénérer, remodeler ou refondre les personnages 3D actuels.** Ne pas changer leurs modèles, matériaux, textures, proportions, silhouettes, squelettes, skinning ou équipements. Le maximum reste de 45 000 triangles par personnage, sans décimation. Travailler sur les décors, l’éclairage, les ombres, le cadrage et le positionnement externe.
- Les héros, ennemis et **invocations restent identifiables**, avec leurs barres d’information lisibles. Toute occlusion involontaire ou masque durable constitue un écart à documenter.
- Les FX peuvent être spectaculaires, mais ne masquent ni les combattants, ni les cases jouables, ni les obstacles, ni la timeline, ni les PA/PM/PV, ni les zones de sélection et de danger.
- Conserver le code fonctionnel de `BoardColors.gd` : **vert `#126b14` pour les déplacements**, **bleu `#080f70` pour la portée des sorts**, orange pour la zone d’effet et rouge pour le danger selon les usages actuels. Les FX ne recolorent pas ces overlays et ne portent jamais une information par la couleur seule.
- Conserver des proportions cohérentes entre acteurs et décors sans redimensionner les héros. Les appuis, ombres de contact et hauteurs visibles doivent rester cohérents avec le sol réel.
- Une PR indépendante par salle pilote, thème ou défaut reproduit. Présenter les aperçus artistiques importants à Charlie avant intégration et ne pas généraliser aux dix Nations sans validation.

## 3. Protocole de la salle pilote

Choisir la salle pilote avec Charlie. Pour chaque comparatif, consigner : SHA/build, Nation, type et numéro de salle, graine, caméra, qualité, équipe, ennemis, invocations, équipements, scénario et durée. Utiliser exactement les mêmes paramètres avant/après.

| Scénario | Composition et action | Points à vérifier |
|---|---|---|
| D1 — contact | Héros actif, cible et attaque de mêlée | anticipation, contact, réaction, récupération, appuis et visibilité |
| D2 — projectile/zone | Tir ou sort de zone multi-cible | trajectoire lisible, impact synchronisé, cases et cibles toujours lisibles |
| D3 — composition dense | Équipe complète, ennemis et au moins deux invocations | aucune unité essentielle masquée ; comportement de la limite de focus documenté |
| D4 — temps fort | Critique, coup fatal ou boss | intensité expressive sans flash ni secousse masquant le résultat |
| D5 — ambiance | Salle avec lave/braises, brume, bulles/poissons/rayons ou vapeur | densité, opacité et localisation des effets sans voile sur les informations |
| D6 — options | Caméra de sort désactivée puis qualité Économie/Haute/Ultra | même résultat logique, repli lisible et aucune information perdue |
| D7 — circuit | Entrée, victoire, portail, salle suivante et reprise de sauvegarde | décor déterministe, progression et lisibilité préservées |
| D8 — Android | Même salle et même scénario avant/après sur appareil | FPS/frame-time p95, mémoire, draw calls, particules, chargement et stabilité mesurés |

### Point de focus à tester explicitement

`IsoGridView.focus_points()` place l’unité active en premier puis ajoute les vues jusqu’à **8 points**, et `IsoCombat.gd:1032` transmet ces points à `AdvIsoWorld.set_foci()`. Ce mécanisme existant doit être testé avec une composition dense : vérifier qu’une invocation, une cible ou un ennemi important n’est pas laissé masqué par la limite ou par l’ordre des vues. **Ne pas présumer un bug ni augmenter le plafond sans reproduction et mesure Android.**

## 4. Critères d’acceptation visuelle

1. **Visibilité** : lanceur, cible, alliés, ennemis et invocations restent identifiables ; barres de vie et statuts essentiels lisibles pendant l’action.
2. **Information tactique** : cases, obstacles, portée, zone d’effet, danger, timeline et PA/PM/PV restent lisibles pendant les FX les plus intenses et les salves.
3. **Ancrage et échelle** : pieds au sol, ombres de contact cohérentes, aucune lévitation ou enfoncement nouveau ; mobilier et murs n’écrasent pas visuellement les acteurs.
4. **Expressivité** : préparation, geste, émission, trajectoire, impact, réaction et récupération forment une action continue. L’intensité vient d’abord de cette articulation, pas d’une accumulation de particules, de flashs ou de secousses.
5. **Décor** : matière, éclairage et accessoires racontent une salle originale de Zimut ; les effets d’ambiance restent localisés et ne transforment pas le plateau en écran opaque.
6. **Performance** : comparaison sur le même téléphone, la même salle, la même graine et les mêmes réglages. Aucun seuil chiffré n’est inventé ; toute régression acceptée doit être explicitée et validée.

## 5. Preuves et tests à réutiliser

- Captures et vidéos **originales de Zimut**, à vitesse normale, avec les mêmes cadrages avant/après ; aucune capture de la vidéo Dofus comme preuve.
- Tableau Android de [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../../mistral/REFERENCE_QUALITE_VISUELLE.md), champs appareil laissés « À mesurer » tant qu’ils ne sont pas relevés.
- Tests existants à réutiliser dans les PR d’implémentation, **non rejoués pour cette PR documentaire** : `test_dungeon_salles`, `test_iso_sol_plat`, `test_iso_ponts`, `test_phase5_combat_parity`, `matrice_vfx_runtime` et `trace_transitions`.
- Pour tout défaut visuel, joindre la reproduction, la scène, la graine, la position/caméra et la cause démontrée avant de proposer un correctif.

## 6. Découpage de livraison

1. Auditer la salle pilote existante et remplir D1–D8 sans rien reconstruire.
2. Présenter à Charlie les écarts et les aperçus de la salle pilote.
3. Livrer une PR indépendante par thème ou défaut validé, avec tests, preuves Zimut et mesures Android.
4. Ne généraliser aux autres Nations qu’après validation de la salle pilote. La phase 6 conserve la propriété du scénario, des rencontres, des récompenses et de la progression du donjon.
