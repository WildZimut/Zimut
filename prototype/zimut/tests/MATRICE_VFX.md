# Couverture des sorts héros

Depuis prototype/zimut après import Godot, lancer `godot --headless --path . -s tests/test_vfx_sorts.gd`. Le test affiche le chemin absolu de `user://combat_vfx.csv` (écrasé à chaque exécution).

Chaque ligne décrit une décision du lecteur 2D ou isométrique en Économie, Haute ou Ultra. Auto choisit un profil selon le matériel. La texture est la sonde de la famille candidate, même quand le profil empêche sa lecture.

La matrice simule les distances admissibles selon la portée de base et le minimum parsé. Elle distingue portée nulle, contact et distance sans simuler les obstacles, les variantes de voie ni les restrictions de cible.

- famille indique un effet dédié disponible.
- repli_economie signale une famille lourde désactivée.
- generique_* indique une branche sans famille dédiée prévue par le résolveur.
- action_speciale identifie les sorts dont le traitement se poursuit dans GameManager. La colonne suite_possible décrit un événement potentiel ou un traitement dépendant du mécanisme. Elle ne confirme pas sa lecture à l’écran.
- a_examiner isole les actions spéciales à contrôler en combat. L’absence de famille ne prouve pas une absence d’animation.
- anomalie_* signale une texture ou une famille attendue absente. La CI vérifie aussi la parité des deux lecteurs.

Le test ne mesure ni les performances ni les images effectivement affichées sur Android.
