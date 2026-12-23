# Phase 01 — Noyau combat

## État et priorité
Validée : préserver les acquis.

## Travail demandé
- Vérifier séparation règles/scènes, actions et événements, déterminisme avec seed, ordre timeline et invocations après invocateur.
- Tester placement aléatoire valide, victoire/défaite, effets et ressources.
- Préserver 522 entrées de sorts de référence, vérifier nombre réel et expliquer écarts.

## Critères de livraison
Tests déterministes reproductibles, parité ISO/tactique, aucun changement d'équilibrage non documenté.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.
