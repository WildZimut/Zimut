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
Lire [README.md](README.md) et [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md). Créer la branche depuis la dernière `origin/zimut-2.0` et cibler obligatoirement `zimut-2.0` ; `main` n'est pas une cible. Vérifier le code, les PR et la zone pilote phase 3 avant intervention. Ne pas recréer ou modifier les héros 3D et ne pas copier la vidéo Dofus d'inspiration. Une PR par chantier, CI verte, tests et limites consignés, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec SHA, PR, reste à faire et validation utilisateur distincte.
