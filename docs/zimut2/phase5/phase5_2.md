# Phase 5.2 — Prototype Tank et Chasseur

Les décisions 5.0/5.1 restent inchangées. Ce lot introduit un moteur de règles
conditionnelles, **inactif pour toutes les sauvegardes actuelles et nouvelles** :
il requiert le marqueur de partie `mastery_rules_version: 1` et une sélection
valide obtenue auprès de MasteryProgression. Aucun code ne définit encore le
marqueur. Les tests l'activent uniquement sur des données en mémoire.

- Tank : proximité protectrice, percée après déplacement, Rempart près des
  alliés ou Briseur au contact, couverture, ancrage immobile, percussion sur
  cible entravée, élan et effets orientés selon la vocation.
- Chasseur : position de tir, mobilité, longue portée, pièges/glyphes, piège
  réactif ralentissant et réseau de balises du lanceur.
- Effets offensifs directs et de terrain séparés ; cumul de maîtrise plafonné
  à +30 %, réduction totale à 30 %, protection de voisinage plafonnée à 25 %.
  Les protections de plusieurs Tanks adjacents ne s'empilent pas.
- Les effets sont décrits dans MasteryCombat ; les chiffres sont des
  **valeurs de prototype à valider** lors de l'équilibrage (aucune modification
  du catalogue des sorts ni des rangs existants).
- Snapshot de la sélection au déploiement, sans mutation de la sauvegarde.
  Calcul des dégâts partagé par Combat.calc_damage (résolution, aperçu, IA).
  Les soins des héros préparés utilisent aussi le calcul réel dans le score IA.
  Les pièges sont figés au placement ; les glyphes conservent le snapshot.
- Tests de contrat et de résolution inscrits dans tests/ci ; aucun test supprimé.

À vérifier sur la CI complète : compilation de GameManager, Combat, TurnManager,
exécution des anciens tests, résolution réelle avec un RNG déterministe. Aucun
nouveau gameplay n'est activé avant la fiche et le contrôle de migration.
