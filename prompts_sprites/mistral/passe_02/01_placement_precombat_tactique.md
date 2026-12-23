# 01 — Phase de placement avant combat (mode Tactique)

## Objectif
Ajouter une phase de placement avant le premier tour dans le **mode Tactique** (2D), sur le modèle
de ce qui existe déjà dans les combats du mode découverte (Aventure ISO) : le joueur choisit les
cases de départ de son équipe, puis le combat démarre.

## État actuel
- Aventure ISO : la phase de placement existe (combat sur place, plateau découpé dans la carte).
- Tactique 2D : les positions de départ sont imposées ; `GridManager` démarre directement le
  premier tour après l'apparition des combattants.

## Périmètre proposé
- État « placement » avant le premier tour : cases de départ proposées, zone autorisée en
  surbrillance (moitié ou périmètre du côté joueur).
- Sélection au toucher : héros → case libre ; validation explicite pour lancer le combat.
- Montrer la portée de la pire menace ennemie pour éclairer le choix (réutiliser la prévisualisation
  de portée existante).
- Ennemis posés par les règles actuelles (aucun changement de spawn IA).
- Interface cohérente avec la préparation de vague existante (popup de préparation).

## Garde-fous
- Aucune règle de dégâts / PA / PM / initiative modifiée.
- Sauvegardes inchangées (état transitoire, jamais sauvegardé).
- Repli propre en qualité Économie.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_combat.gd`
- Nouveau test : placement refusé hors zone / case occupée, validation lance le tour 1, initiative
  tirée après validation (pas pendant).
