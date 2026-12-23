# 03 — Objectifs de combat variés

## Objectif
Sortir du « éliminez tous les ennemis » : introduire des objectifs de victoire alternatifs pour
renouveler la boucle tactique.

## Idées validées (idée gardée au TODO, à prioriser)
- **Survivre X tours** (vague assaillante, renforts qui arrivent).
- **Protéger un allié / un PNJ** (lieu à défendre).
- **Capturer / tenir une case** N tours (balise à activer).
- Mélange possible : victoire principale + bonus secondaire (terminer en ≤ N tours).

## État actuel
- La victoire = tous les ennemis KO ; le système de balises existe déjà (`tests/test_ia_balises.gd`,
  mécanismes / balises dans `Combat.gd` et `GameManager`), il est donc déjà proche d'un objectif
  « activer N balises ».
- Les donjons (`Dungeons.gd`) enchaînent 4 salles identiques dans leur condition de victoire.

## Périmètre proposé
- Champ « objectif » dans la préparation du combat (Dungeons, Conquête, Aventure peuvent en passer
  un ; défaut = élimination).
- Affichage de l'objectif dans le HUD (ligne mode / timeline) + rappel dans la fenêtre de résultat.
- IA compatible : l'IA ennemie sait déjà jouer les balises ; vérifier qu'elle ne « meurt » pas sur
  un objectif survivre (plan de repli existant `_plan_retreat`).

## Garde-fous
- Aucun changement d'équilibrage des dégâts ; les récompenses restent celles du combat.
- Sauvegardes rétro-compatibles (objectif absent = élimination).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_combat.gd tests/test_ia_balises.gd tests/test_donjon.gd`
- Nouveau test : chaque objectif atteint → victoire ; échec de l'objectif (allié protégé KO, tours
  écoulés sans tenir la case) → défaite.
