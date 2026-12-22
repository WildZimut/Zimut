# Phase 06 — Vie du monde et immersion

## État et priorité
Priorité P1 après stabilisation locale phase 3.

## Travail demandé
- Sur zone pilote, définir PNJ et horaires simples, déplacements sur chemins accessibles, activités contextualisées (ferme, forge, commerce), éviter collisions et blocages.
- Ajouter commerces/intérieurs avec entrées/sorties cohérentes, dialogues et quêtes courtes, récoltes avec respawn et économie sans duplication.
- Puis ambiances sonores, cycle jour/nuit et météo optionnelle selon budget Android.
- Construire donjon pilote complet : entrée, rencontre, progression, boss, récompense, sortie et reprise après sauvegarde.
- Réutiliser services existants, limiter simulation hors écran.
- PR séparées PNJ, interactions, ambiance, donjon.

## Critères de livraison
Scénario de visite complet, quêtes et récompenses idempotentes, sauvegarde/reprise, aucun PNJ bloquant, audio réglable, mesures Android et captures.

## Méthode
Lire README.md dans ce dossier. Vérifier le code et les PR avant intervention, identifier fichiers et dépendances, proposer un plan testable. Branche de travail dédiée, PR vers zimut-2.0 après vérification de la cible. CI verte, bilan des tests réellement exécutés et des limites, pas de fusion sans accord utilisateur. Ne pas modifier les autres phases sans justification. Mettre à jour le suivi de cette phase avec SHA, PR, reste à faire et validation utilisateur.
