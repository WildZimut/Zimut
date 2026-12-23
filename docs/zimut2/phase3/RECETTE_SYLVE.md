# Phase 3 — Sylve : visibilité, ponts et cohérence de la carte

**Statut : recette à exécuter, pas un constat de correction.** Base documentaire : `zimut-2.0` au head `516e3d03` (#652 fusionnée). Les nouvelles interventions sont limitées à la **Sylve en vue ISO**. Les captures fournies par Charlie dans la conversation sont des signalements à reproduire sur le build courant ; elles ne sont ni commitées ni utilisées comme preuve avant/après. Cette PR ne modifie ni code, ni assets et ne rejoue aucun test.

## 1. Acquis à préserver

- Sol plat ISO #632, pieds au sol #638, tabliers #644, diagnostic #649 et visibilité de Gligli #650. Ne pas rouvrir ces chantiers sans une reproduction nouvelle sur le head courant.
- `tests/shot_pont_traversee.gd`, `test_iso_ponts.gd`, `test_modular_hero_bridge.gd`, `test_iso_light_motion.gd`, `test_adventure_iso.gd` et `test_iso_paysages.gd` : les réutiliser et les compléter si un écart est démontré.
- Positions logiques, collisions, franchissements, graines, lieux, groupes, portails et sauvegardes. Une retouche visuelle ne déplace pas silencieusement un PNJ, un groupe ou un accès.
- Héros 3D strictement gelés : aucun changement de modèle, matériau, texture, proportion, silhouette, squelette, skinning ou équipement. Le maximum reste de 45 000 triangles par personnage, sans décimation.

Les responsabilités et le protocole général restent dans [PHASE_03.md](../../../mistral/PHASE_03.md), [DIAGNOSTIC_OCCLUSION_PHASE3.md](../../../mistral/DIAGNOSTIC_OCCLUSION_PHASE3.md) et [RECETTE_DONJON.md](RECETTE_DONJON.md) pour les salles intérieures.

## 2. Nouveaux signalements Charlie à reproduire

| Référence | Constat visible sur la capture fournie | Travail demandé avant toute correction |
|---|---|---|
| S2b — `1000077394.jpg` | Personnage rouge à l’extrémité inférieure d’un pont, entre les poteaux de sortie ; le signalement indique qu’il passe encore derrière la sortie | Identifier pont, cases, sens, héros/compagnon, build et caméra. Reproduire entrée, traversée et sortie dans les deux sens sur les ponts de la Sylve, avec héros et Gligli. Ne pas présumer une régression de #644/#650 ni une cause de profondeur. |
| S5b — `1000077395.jpg` | Une unité est partiellement cachée par le feuillage d’un saule ; le texte voisin « Arak'na · niv. 4 » impose d’identifier s’il s’agit d’un PNJ, d’un compagnon ou d’une créature | Recenser l’identité et la position exactes, puis reproduire avec la même caméra. Contrôler ensuite **tous les PNJ réellement instanciés dans la Sylve et ses variantes**, sans se limiter à l’échantillon historique du diagnostic. |
| S6 — `1000077392.jpg` | Chemins, trois portails/ruines semblables, stèle, végétation et plans d’eau composent la carte ; la capture seule ne démontre ni chevauchement ni cause procédurale | Auditer l’intégration au sol, les accès, les collisions, l’échelle, les répétitions et la lecture des points de repère. Proposer des retouches localisées plutôt qu’une régénération globale. |

Le décalage entre l’effectif affiché sur la carte et le combat est traité séparément par la phase 5 dans `docs/zimut2/phase5/EFFECTIFS_GROUPES.md`, cité ici en chemin inline pour préserver l’indépendance des branches.

## 3. Protocole de visibilité des PNJ et des personnages

1. Établir l’inventaire dynamique des PNJ de `foret_sylve` et de ses variantes : identifiant, nom, case, modèle/sprite, village, état de quête et position de la caméra. Ne pas déduire ce nombre d’un ancien échantillon.
2. Pour chaque unité, consigner build/SHA, sauvegarde, graine, mode, zoom/caméra, décor devant elle et captures à vitesse normale. Vérifier silhouette, pieds, nom et marqueur de quête ; une occlusion durable ou une information perdue est un écart.
3. Auditer le focus réel de `AdventureIso.gd` et d’`AdvIsoWorld` : l’historique ne décrit qu’un `set_focus(explorer.position)`, alors que `set_foci()` peut recevoir plusieurs points. Vérifier si le héros monopolise l’ajourage et si un PNJ important reste masqué.
4. Ne pas augmenter le plafond de huit foci ni appliquer un biais global sans reproduction et mesure Android. Tester d’abord une correction localisée au décor ou au focus, avec témoin avant/après dans la même scène.
5. Si la capture concerne une créature plutôt qu’un PNJ, traiter ce cas comme un signalement distinct mais mutualiser seulement la brique dont la cause est démontrée. Ne pas élargir le chantier hors Sylve.

## 4. Protocole des sorties de pont

- Inventorier les ponts de la Sylve et parcourir chaque accès dans les deux sens : berge → première case → milieu → dernière case → berge opposée.
- Répéter avec le héros seul, Gligli et un équipement modulaire représentatif ; étendre aux six héros seulement si le défaut est reproduit sur leur rendu.
- Vérifier que le personnage reste visible **et ancré** : pas de passage derrière le tablier ou les garde-corps, pas de lévitation, saut de caméra ou décalage entre case logique et passage visible.
- Préserver le plan de tablier et le biais adaptatif de #644 ainsi que le correctif compagnon de #650. Toute nouvelle retouche doit passer les tests existants et une capture de la sortie incriminée, pas seulement du milieu du pont.
- Les tests de non-régression peuvent conserver leurs couvertures Sylve + Brasier ; cela n’ouvre pas un nouveau chantier artistique hors Sylve.

## 5. Cohérence et intégration des éléments de la Sylve

Auditer `AdventureTerrain.gd`, `AdvIsoWorld.gd`, `AdventureIso.gd` et les JSON de `data/boards` selon leur rôle réel : les JSON décrivent la carte du monde, pas les salles de donjon.

| Contrôle | Critère d’acceptation |
|---|---|
| Accès et collisions | Chemins, ponts, villages, PNJ, groupes, portails et donjons restent accessibles ; le visible correspond au franchissable et aux obstacles logiques |
| Intégration au sol | Aucun objet flottant, enfoncé, coupé par l’eau ou posé sur un accès sans intention documentée ; ombres et échelle restent cohérentes |
| Composition | Les chemins structurent les déplacements ; les décors forment des ensembles et non une dispersion aléatoire ; densité et dégagement préservent les unités et les informations |
| Points de repère | Portails, ruines, stèles et bâtiments sont identifiables ; toute répétition est intentionnelle et hiérarchisée, sans confusion sur la fonction du lieu |
| Palette et lumière | Matériaux, végétation, eau et éclairage appartiennent à la Sylve ; les ajouts ne cassent pas la lisibilité Android ni le style gelé des héros |
| Mini-carte et sauvegarde | La mini-carte reflète les lieux réels ; graines, identifiants, positions sauvegardées et progression ne changent pas sans migration validée |

Consigner chaque anomalie avec coordonnées, asset/famille, graine et capture. Présenter à Charlie un aperçu localisé avant intégration ; ne pas régénérer toute la carte pour corriger quelques placements.

## 6. Livraison et preuves

- Une PR d’implémentation indépendante par défaut reproduit ou thème validé : sortie de pont, visibilité PNJ/décor, puis composition localisée.
- Preuves originales de Zimut à vitesse normale, même build/scène/caméra avant/après ; les captures Charlie restent des signalements et ne sont pas copiées dans le dépôt.
- Mesures Android sur appareil et réglages identiques : FPS ou frame-time p95, mémoire, draw calls et stabilité, sans seuil inventé.
- Tests réellement exécutés et verdict CI consignés séparément de la validation visuelle, Android et utilisateur. Aucune fusion sans accord de Charlie.
