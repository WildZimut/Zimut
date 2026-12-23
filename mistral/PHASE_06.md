# Phase 06 — Vie du monde et immersion

## État et priorité
Priorité P1 après stabilisation locale phase 3. Pour la Sylve, traiter d’abord la convention des marqueurs de quête dans [MARQUEURS_QUETES.md](../docs/zimut2/phase6/MARQUEURS_QUETES.md).

## Priorité Sylve — marqueurs de quête

- **`?`** au-dessus du PNJ qui propose une quête (`offer`) ; **`!`** au-dessus de celui qui attend la remise de l’objectif ou du message (`ready` hors message et `delivery_for`).
- La convention actuelle de `Quests.mark_for()` est inverse pour ces états. Migrer la brique et `test_quetes.gd` état par état, sans ajouter un second système.
- Conserver `…` pour une quête active non terminée et pour les cas `MESSAGE` documentés dans la recette, ainsi que l’absence de marqueur pour une chaîne terminée. Tester la priorité d’un message entrant sur la quête propre du PNJ.
- `Quests.mark_for()` étant partagé, ne pas changer toutes les Nations silencieusement : limiter la convention à la Sylve par donnée/paramètre ou obtenir l’accord explicite de Charlie pour une convention globale.
- Ne modifier ni sauvegarde, compteurs, dialogues, récompenses ou idempotence. Coordonner la visibilité des PNJ et des marqueurs avec la phase 3 ; les effectifs carte/combat restent un chantier phase 5.

## Travail demandé
- Exécuter la table d’états et la recette de [MARQUEURS_QUETES.md](../docs/zimut2/phase6/MARQUEURS_QUETES.md) sur tous les PNJ réellement instanciés dans la Sylve et ses variantes.
- Sur zone pilote, définir PNJ et horaires simples, déplacements sur chemins accessibles, activités contextualisées (ferme, forge, commerce), éviter collisions et blocages.
- Ajouter commerces/intérieurs avec entrées/sorties cohérentes, dialogues et quêtes courtes, récoltes avec respawn et économie sans duplication.
- Puis ambiances sonores, cycle jour/nuit et météo optionnelle selon budget Android.
- Construire donjon pilote complet : entrée, rencontre, progression, boss, récompense, sortie et reprise après sauvegarde.
- Réutiliser services existants, limiter simulation hors écran.
- PR séparées PNJ, interactions, ambiance, donjon.

## Critères de livraison
Scénario de visite complet, table des marqueurs `?`/`!`/`…` validée pour chaque état, quêtes et récompenses idempotentes, sauvegarde/reprise, tous les PNJ et leurs marqueurs visibles et non bloquants, audio réglable, mesures Android et captures originales Zimut.

## Méthode
Lire [README.md](README.md) et [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md). Créer la branche depuis la dernière `origin/zimut-2.0` et cibler obligatoirement `zimut-2.0` ; `main` n'est pas une cible. Vérifier le code, les PR et la zone pilote phase 3 avant intervention. Ne pas recréer ou modifier les héros 3D et ne pas copier la vidéo Dofus d'inspiration. Une PR par chantier, CI verte, tests et limites consignés, aucune fusion sans accord utilisateur. Mettre à jour le suivi avec SHA, PR, reste à faire et validation utilisateur distincte.
