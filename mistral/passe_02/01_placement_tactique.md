# 01 — Phase de placement avant combat (mode Tactique)

## Objectif
Porter la phase de placement (déjà en place dans l'Aventure ISO) dans le **mode Tactique 2D** :
le joueur choisit les cases de départ de son équipe avant le premier tour.

## État actuel (vérifié sur `zimut-2.0`)
- **Aventure ISO : fait.** `IsoCombat.gd` a une « Phase de placement (façon Wakfu) »
  (`_begin_placement`, `_placement_wanted`, `ALT_STARTS = 2` cases de départ en plus par héros) ;
  chaque combattant est tiré au hasard puis le placement se fait au toucher.
- **Tactique 2D : absent.** `GridManager` démarre le premier tour sur les positions imposées.

## Périmètre proposé
- Transposer le modèle ISO en 2D : état « placement » avant le tour 1, cases autorisées en
  surbrillance (vert `#126b14` de `BoardColors.gd`), sélection héros → case libre, validation.
- Reprendre la même règle que l'ISO (placement dans le camp joueur, cases de départ en plus), pour
  une expérience cohérente entre modes.
- Montrer la portée des menaces ennemies pendant le placement (réutiliser la prévisualisation).
- Les ennemis restent posés par les règles actuelles ; l'initiative est tirée après validation.

## Garde-fous
- Moteur de combat inchangé (règles, dégâts, PA/PM) ; état transitoire jamais sauvegardé.
- Le placement ne doit pas masquer la lisibilité du plateau ; repli Économie identique.

## Vérifications
- `godot --headless -s tests/test_combat.gd` puis les tests tactiques existants.
- Nouveau test : placement refusé hors zone/case occupée, validation lance le tour 1, parité des
  règles avec l'ISO.
