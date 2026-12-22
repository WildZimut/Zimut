# Phase 5.5 — Cohérence Tactique / ISO et préparation des tests Android

> **Rapport historique du lot 5.5.** La recette ci-dessous décrit le protocole préparé à cette
> étape, pas une validation Android actuelle. Les mentions « quatre onglets » sont obsolètes :
> l'interface courante en compte cinq, HÉROS compris. Suivre [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md)
> pour les tests réellement exécutés et les validations restant à faire. Toute PR cible `zimut-2.0`.

## Noyau partagé

Le combat Tactique (Main) et le combat sur carte (IsoCombat) utilisent le même
GameManager, Combat, UIManager et TurnManager. ISO garde ses règles propres
(tacle, zones annoncées, difficulté et plateau). On ne supprime pas ces
différences volontairement choisies.

- Les marqueurs de proximité sont recalculés à l'ouverture du combat après
  placement, y compris si ISO a repositionné les unités. En parcours moderne,
  recalcul avant les réactions lors des déplacements, ruées, téléportations
  et poussées : pas de protection ou balise fantôme.
- Les balises/invocations pertinentes sont indexées dans au plus 13 cellules
  chacune ; les autres ne sont pas indexées, y compris dans les anciennes
  parties. Le moteur ne reparcourt plus toutes les invocations pour chaque
  combattant. L'index ne persiste pas dans les sauvegardes.
- Affichage du multiplicateur net de maîtrise à l'impact via le signal de
  statut déjà partagé par les deux vues, au plus une fois par lancer.
  Les estimations/IA et le calcul des dégâts utilisent les mêmes règles.
  Le score IA des pièges/glyphes prend en compte les règles de terrain.

Le test de parité prépare le même état des combattants, des cases et du RNG,
compare estimations et résolution entre les deux configurations et vérifie
la disparition d'une balise déplacée. Il ne prétend pas simuler un appareil.

## Recette Android (APK de la PR après CI verte)

| Scénario | Critère d'acceptation |
|---|---|
| Créer une nouvelle partie | 1 héros, quatre onglets, approche Vagabond sélectionnable sans or |
| Charger une partie historique | mêmes classe, équipement, sorts, effets historiques et progression ; aucun basculement automatique |
| Tank voisin / éloigné | protection indiquée uniquement à la proximité prévue, dès le premier tour après placement |
| Chasseur posé / mobile, avec balise déplacée | effet conditionnel visible, dégâts estimés cohérents, disparition du bonus lorsque la condition cesse |
| Assassin / Heal / Mage / Sylvain | une entrave ou protection par tour, bonus de soin/summon selon la sélection, aucun effet sur le JCC |
| Combat Tactique et ISO sur cas comparables | mêmes règles de maîtrise (hors règles volontairement propres à ISO), animation et feedback sans blocage |
| Fiche à Lv10/30/60 | Adepte, Maître, Héros ; accès conditionnel aux sorts réservés, prévisualisation d'équipement conservée |
| Android paysage | aucun libellé coupé, sélection tactile, maintien de la fluidité sur une série de combats (cible ≥30 FPS, à mesurer sur l'appareil réel) |
| Persistance | fermeture/rechargement : choix et build inchangés, pas de régression de l'équipement |

L'APK et les tests physiques restent nécessaires ; aucun résultat FPS ou
verdict Android n'est simulé. Le Héros garde le modèle de Maître tant qu'une
tenue supplémentaire spécifique n'a pas été validée.
