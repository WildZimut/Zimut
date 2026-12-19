# Zimut 2.0 — lot P1/P2

Dépend de #603. Extraction du pont de présentation et du stockage JSON. Le noyau ne recherche plus GridManager/UIManager par chemin fixe ; les scènes Tactique et Iso attachent/détachent leurs vues. La sauvegarde garde son format et ses clés : remplacement via temporaire vérifié, secours préservé si le principal est corrompu, lecture même si le principal manque, suppression explicite des fichiers auxiliaires.

Tests isolés Godot 4.8 : test_zimut2_storage et test_zimut2_presentation, 0 échec. La suite intégrée Godot 4.7.2 et les essais Android restent à effectuer. Les services de progression et les commandes de combat restent à extraire progressivement. Pas de changement JCC, catalogues ou règles.
