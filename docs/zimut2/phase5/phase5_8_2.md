# Phase 5.8.2 — Réactions, rythme et lisibilité des attaques

**Statut : cadrage et cahier de recette du prochain lot, pas un constat de livraison.** Base de préparation : `zimut-2.0` au head `91331eb2`. Ce document ne modifie ni le moteur, ni les animations, ni les assets et ne rejoue pas les combats.

## 1. Acquis à réutiliser sans les refaire

- [#645](https://github.com/WildZimut/Zimut/pull/645) et [`phase5_8_1.md`](phase5_8_1.md) : chronologies 2D/ISO, invariants séquentiel/son/résultat/projectile et correction du son des coups fatals ISO.
- [#647](https://github.com/WildZimut/Zimut/pull/647) et [`phase5_8_5.md`](phase5_8_5.md) : inventaire des accents critiques et propositions C1–C4, **toujours soumises à décision**.
- [#651](https://github.com/WildZimut/Zimut/pull/651) et [`phase5_8_6.md`](phase5_8_6.md) : salve multi-cible, interruptions, K.O. et caméra désactivée.
- Clips et appuis des phases 4.1/4.2/4.2b/4.3 (#629/#630/#634/#638), protocole Android #646 et recette du donjon en phase 3.

La matrice VFX #648 prouve la sélection des familles, pas leur qualité visuelle. Les traces headless prouvent l’ordre et les durées programmées, pas le frame de contact perçu ni le rendu Android.

## 2. Règles non négociables

- **Ne pas recréer, régénérer, remodeler ou refondre les personnages 3D actuels.** Utiliser les clips et réglages externes existants ; ne modifier ni modèles, matériaux, textures, proportions, squelettes, skinning ou équipements. Toute exception requiert l’accord explicite préalable de Charlie.
- Le moteur reste l’unique autorité des cibles, dégâts, soins, critiques, esquives, morts et autres résultats. Une réaction ne doit jamais simuler un résultat que le moteur n’a pas produit.
- Préserver les règles, PA/PM, dégâts, équilibrage, catalogue de 522 sorts, sauvegardes et durées logiques. La caméra désactivée ou un FX manquant ne doit pas bloquer le tour.
- La vidéo Dofus inspire uniquement la fluidité et l’intensité. **Ne reproduire à l’identique aucun geste, personnage, sort, FX, interface, son ou timing.** Les preuves sont des captures et vidéos originales de Zimut à vitesse normale.
- Une PR indépendante par scénario, classe ou défaut validé. Présenter les choix artistiques et tout alignement de rythme à Charlie avant intégration.

## 3. Objectifs de réaction et de lisibilité

1. **Postures naturelles et dynamiques** : anticipation, transfert de poids, contact, réaction et retour en garde lisibles, sans raideur, T-pose, retour idle prématuré ou animation orpheline. Conserver l’orientation correcte après l’action.
2. **Visibilité** : lanceur, cible, alliés, ennemis et invocations restent identifiables, avec barres de vie et statuts essentiels lisibles pendant la réaction et les FX.
3. **Information tactique** : cases, obstacles, timeline, PA/PM/PV, sélection et dangers restent lisibles pendant les salves et les effets les plus intenses.
4. **Code couleur Zimut** : conserver `BoardColors.gd` — vert `#126b14` pour les déplacements, bleu `#080f70` pour la portée des sorts, orange pour la zone d’effet et rouge pour le danger selon les usages actuels. Ne pas recolorer ces overlays avec les FX.
5. **Ancrage et proportions** : appuis et ombres de contact cohérents avec le sol, aucune lévitation ou enfoncement nouveau, aucune modification d’échelle des héros pour compenser le décor.
6. **Articulation geste–FX** : émission, trajectoire, impact, réaction et récupération forment une action continue. L’expressivité ne doit pas reposer uniquement sur plus de particules, de flashs ou de secousses.

## 4. Scénarios de recette R2.1–R2.8

Utiliser la même graine, la même équipe, les mêmes équipements, la même salle et le même cadrage avant/après. Consigner build/SHA, mode, qualité, caméra et durée.

| Scénario | Action et composition | Résultat attendu à vérifier |
|---|---|---|
| R2.1 — contact normal | Attaque de mêlée sur cible unique | anticipation, contact, réaction proportionnée au résultat et récupération naturelle |
| R2.2 — projectile/zone | Tir puis sort multi-cible, dont une salve | trajectoire et impacts lisibles, rythme compréhensible, aucune cible masquée |
| R2.3 — temps fort | Critique non fatal puis coup fatal/boss | accent distinct sans changement de dégâts ni masque du résultat |
| R2.4 — autres résultats | Soin, esquive, immunité et statut réel | réaction conforme à l’événement, aucun faux dégât ni fausse esquive |
| R2.5 — invocations | Équipe complète, ennemis et au moins deux invocations | unités et barres visibles ; comportement de la limite de huit focus documenté |
| R2.6 — interruption/K.O. | Vue manquante, mort du lanceur, cast puis mort, soin après K.O. | repli sûr, file non bloquée, aucune animation orpheline |
| R2.7 — options | Caméra de sort désactivée, qualité Économie/Haute/Ultra | durées logiques inchangées, informations et replis lisibles |
| R2.8 — donjon/Android | Contact, projectile et zone dans une salle avec effets d’ambiance | ancrage, proportions, visibilité et mesures avant/après sur le même appareil |

### Points de focus et salves à ne pas présumer

- `IsoGridView.focus_points()` place l’unité active en premier puis ajoute les vues jusqu’à **8 points**. Tester explicitement qu’une invocation ou une cible importante n’est pas laissée masquée dans R2.5 ; ne pas augmenter ce plafond sans reproduction et mesure Android. Coordonner avec le cahier phase 3 `docs/zimut2/phase3/RECETTE_DONJON.md`, livré dans une PR dédiée.
- #651 mesure une salve 2D enchaînée à environ **60 ms**, contre une attente ISO d’environ **180 ms par dégât**. Ne pas aligner automatiquement ces durées : produire d’abord une comparaison à vitesse normale sur appareil, puis soumettre les options de mise en scène à Charlie.
- #651 signale aussi une fenêtre cosmétique ISO d’environ **1,1 s** pendant la dissolution du vaincu. Le moteur n’émet pas de cast pour une entité morte ; ne pas corriger ce cas sans scénario réel reproduit.
- Les propositions C1–C4 de #647 (son unique, hit stop, accent par élément et qualité Économie) ne sont **pas réputées approuvées** par cette consigne générale. Les présenter séparément avec preuves et décision explicite.

## 5. Critères d’acceptation

- Réaction identique au résultat réellement résolu, sans double résolution ni effet fictif.
- Geste et réaction lisibles, posture naturelle, orientation conservée et retour en garde sans animation orpheline.
- Héros, cibles et invocations identifiables ; cases, overlays `BoardColors`, barres d’information et timeline lisibles pendant toute la séquence.
- Frame de contact et enchaînement geste–FX documentés par traces et captures Zimut, sans déduction de timing depuis la vidéo Dofus.
- Caméra désactivée, clip/FX manquant ou interruption : repli sûr et tour non bloqué, sans changement des règles ou des durées logiques non validées.
- Mesures Android avant/après sur la même scène : FPS/frame-time p95, mémoire, draw calls, particules, chargement et stabilité. Aucun seuil n’est inventé.

## 6. Preuves, tests et découpage

- Réutiliser `trace_chronologie.gd`, `trace_transitions.gd`, `chronologie_verifie.py`, `test_phase5_combat_parity`, `matrice_vfx_runtime` et `test_dungeon_salles` dans les PR d’implémentation. **Ils ne sont pas rejoués pour ce document.**
- Compléter le tableau Android de [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../../mistral/REFERENCE_QUALITE_VISUELLE.md) et les scénarios R6/R9/R11 du protocole `docs/zimut2/phase4/RECETTE_ANDROID.md`, enrichi dans une PR phase 4 dédiée.
- Commencer par la référence Android et les scénarios qui présentent un écart reproductible. Présenter les constats et options à Charlie, puis livrer une PR indépendante par scénario, classe ou défaut avec tests, captures Zimut originales et mesures.
