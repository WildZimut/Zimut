# 03 — Objectifs de combat variés

## Objectif
Sortir du « éliminez tous les ennemis » : objectifs de victoire alternatifs pour renouveler la
boucle tactique (idée gardée au TODO du jeu, validée ici).

## Idées validées
- **Survivre X tours** (vague assaillante, renforts).
- **Protéger un allié / un PNJ** (lieu à défendre).
- **Capturer / tenir une case** N tours.
- Mélange possible : victoire principale + bonus secondaire (terminer en ≤ N tours).

## État actuel (`zimut-2.0`)
- Victoire = ennemis KO ; système de balises/mécanismes déjà présent et testé (IA qui sait jouer
  les balises, cf. tests `test_ia_balises`).
- Les donjons enchaînent 4 salles avec la même condition de victoire.

## Périmètre proposé
- Champ « objectif » dans la préparation du combat (défaut = élimination, rétro-compatible).
- Affichage de l'objectif dans le HUD + fenêtre de résultat.
- Réutiliser les balises pour l'objectif « tenir une case ».

## Garde-fous
- Moteur de combat reste l'autorité des règles : l'objectif change la condition de fin, pas les
  calculs. Équilibrage : décision chiffrée préalable (règle phase 5).
- Sauvegardes rétro-compatibles (objectif absent = élimination).

## Vérifications
- `godot --headless -s tests/test_combat.gd tests/test_ia_balises.gd tests/test_donjon.gd`
- Nouveau test : chaque objectif atteint → victoire ; échec (allié KO, tours écoulés) → défaite.
