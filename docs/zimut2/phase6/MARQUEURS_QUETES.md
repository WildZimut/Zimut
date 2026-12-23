# Phase 6 — Sylve : marqueurs de quête des PNJ

**Statut : convention à implémenter après revue, pas un constat de livraison.** Base documentaire : `zimut-2.0` au head `516e3d03`. Périmètre des nouveaux changements : **Sylve ISO**. Cette PR ne modifie ni code, ni données de quête, ni assets et n’exécute aucun test.

## 1. Existant à réutiliser

- `Quests.npcs_of()`, `Quests.current()` et `Quests.delivery_for()` déduisent les PNJ et leurs états depuis la carte et la sauvegarde.
- `Quests.mark_for()` fournit déjà le symbole ; `AdventureIso._spawn_npc()` crée le `Label3D` nommé `Mark` et `_refresh_npc_marks()` le met à jour.
- `prototype/zimut/tests/test_quetes.gd` couvre déjà les états `offer`, `active`, `ready`, `done` et la remise d’un message. Il devra être migré avec la convention, sans être supprimé.
- La visibilité des PNJ et de leurs marqueurs dépend du chantier phase 3 décrit dans `mistral/PHASE_03.md` et `docs/zimut2/phase3/RECETTE_SYLVE.md`, cités en chemins inline car ils peuvent appartenir à une autre PR.

**La convention actuelle est inverse de celle demandée par Charlie** : le commentaire de `Quests.mark_for()` documente `!` pour une quête à prendre et `?` pour une quête à rendre ou un message à recevoir. Il ne faut donc pas ajouter un second système de marqueurs ni inverser tous les symboles sans examiner chaque état.

## 2. Convention cible proposée par Charlie

| Situation du PNJ | Symbole actuel | Symbole cible | Action attendue |
|---|---:|---:|---|
| `offer` : une quête peut être proposée/acceptée | `!` | **`?`** | Inverser et mettre à jour le commentaire et le test |
| `active`, objectif non terminé chez le donneur | `…` | `…` | Conserver ; aucun changement demandé |
| `ready` hors `MESSAGE` : objectif atteint, récompense à remettre au donneur | `?` | **`!`** | Inverser : le PNJ attend la fin de la quête |
| `MESSAGE` actif chez son donneur | `…` | `…` | Conserver : le pli est à porter chez un autre PNJ |
| `delivery_for()` : destinataire qui attend le message/la remise | `?` | **`!`** | Inverser : ce PNJ attend la fin de la remise |
| `ready` de type `MESSAGE` chez le donneur | `…` | `…` | Conserver par défaut : le dialogue indique que le pli n’est pas encore arrivé ; toute autre convention requiert une décision explicite |
| `done`, chaîne terminée ou aucun état courant | aucun | aucun | Conserver |

`delivery_for()` est évalué avant l’état propre du PNJ. Conserver cette priorité sauf décision contraire de Charlie, et tester un PNJ qui reçoit un message tout en ayant sa propre quête à proposer. Ne pas déduire une règle de priorité de la seule couleur ou du symbole.

## 3. Contraintes d’implémentation

- Modifier la brique existante `Quests.mark_for()`, ses commentaires, les libellés associés et `test_quetes.gd` ; ne pas créer un parallèle entre logique et affichage.
- **Portée partagée** : `Quests.mark_for()` peut servir à plusieurs Nations. Ne pas changer silencieusement la convention partout pour un besoin limité à la Sylve. Prévoir un paramètre/donnée de zone ou obtenir l’accord explicite de Charlie pour une convention globale, avec tests de non-régression des autres Nations.
- Ne changer ni identifiants de quête, ni états sauvegardés, ni compteurs, ni dialogues, ni récompenses, ni idempotence. La migration concerne la présentation des états, pas leur résolution.
- Conserver le marqueur au-dessus du bon PNJ, lisible sur Android et identifiable par le symbole lui-même, pas par la couleur seule. Il doit suivre la visibilité et l’occlusion traitées en phase 3, sans rester flottant lorsque le PNJ est absent.
- Recenser tous les PNJ réellement instanciés dans `foret_sylve` et ses variantes ; ne pas présumer leur nombre à partir d’un ancien échantillon.

## 4. Recette fonctionnelle et visuelle

1. **Table d’états** : vérifier chaque ligne du tableau ci-dessus, y compris `ready` de type `MESSAGE`, chaîne terminée et PNJ avec message entrant + quête personnelle.
2. **Transitions** : proposer → accepter → objectif en cours → objectif prêt → remettre → récompense versée. Le symbole se met à jour après dialogue, combat, exploration, trouvaille, message et retour de sauvegarde.
3. **Sauvegarde** : fermer/rouvrir la partie à chaque état important ; aucun marqueur ne doit inverser la logique, dupliquer une récompense ou faire réapparaître une quête terminée.
4. **Cohérence UI** : le symbole au-dessus du PNJ, le suivi des quêtes et le journal doivent raconter le même état. Ne pas modifier le texte des quêtes pour compenser un marqueur incorrect.
5. **Visibilité Sylve** : contrôler chaque PNJ et son marqueur à la caméra par défaut et aux zooms réellement disponibles, avec captures Zimut originales à vitesse normale. Reproduire d’abord le cas du saule en coordination avec la phase 3.
6. **Non-régression** : rejouer `test_quetes.gd` et les tests des autres Nations si la fonction partagée change ; vérifier que les anciennes sauvegardes conservent leurs états et leurs récompenses.

## 5. Livraison

- Une PR d’implémentation pour la convention logique et ses tests, puis une PR visuelle distincte si le rendu des marqueurs doit changer.
- Présenter les aperçus à Charlie avant intégration ; aucune fusion sans son accord.
- Consigner tests réellement exécutés, verdict CI, captures et mesures Android séparément. Une CI verte ne vaut ni validation visuelle ni validation utilisateur.

La responsabilité générale reste dans [PHASE_06.md](../../../mistral/PHASE_06.md).
