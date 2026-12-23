# Phase 5 — Sylve : cohérence des effectifs carte / combat

**Statut : recette de diagnostic et contrat à valider, pas un correctif livré.** Base documentaire : `zimut-2.0` au head `516e3d03`. Priorité : groupes de la **Sylve en Aventure ISO**. Cette PR ne modifie ni code, ni données, ni sauvegardes et n’exécute aucun combat.

## 1. Signalement et limites des captures

- `1000077396.jpg` montre le libellé **« Araknea · niv. 4 ×4 »** sur la carte.
- `1000077390.jpg` montre un héros et deux ennemis visibles sur le plateau, avec trois portraits dans la timeline. Des unités peuvent toutefois être hors champ ou masquées.
- Les images seules ne prouvent ni que les deux captures appartiennent au même groupe/sauvegarde/build, ni le nombre total généré. Le rapprochement doit être reproduit avec identifiants et journaux ; ne pas annoncer « 4 contre 2 » comme cause déjà démontrée.
- Le nombre de modèles dessinés sur la carte n’est pas un compteur fiable : `AdventureIso._make_mob_group()` limite la représentation à un à trois modèles selon l’effectif, tandis que le libellé utilise le `count` brut du groupe.

Les captures fournies par Charlie restent des signalements hors dépôt. Les preuves attendues sont de nouvelles captures et journaux Zimut sur le build de la PR.

## 2. Transformations à auditer avant de corriger

| Étape | Existant à tracer |
|---|---|
| Groupe de carte | `AdventureMobs.roll_group()` définit `count`, niveau, élite/boss ; `AdventureMobs.label()` et `_make_mob_group()` affichent ce `count` brut |
| Entrée en combat | `pending_challenge`, `pending_count` et `pending_level` préparent le défi ; vérifier leur valeur juste avant la scène |
| Génération initiale | `GameManager.init_entities()` construit la liste des types puis applique les sélections et tranches applicables |
| Ajustement ISO | `IsoCombat._start_on_map()` utilise `EXTRA_UNTIL = 4` pour ajouter temporairement un monstre aux petits groupes, puis restaure `pending_count` |
| Progression | `HeroUnlock.enemy_limit()` retourne 4 pour une partie historique ; avec `progressive_team`, il retourne **2/3/4 ennemis pour 1/2/3 héros** |
| Variété visuelle | `Bestiaire.mix()` remplace des types de sbires ; vérifier séparément tout effet sur le nombre, sans le présumer |
| Spawn réel | Une donnée d’ennemi absente peut produire une erreur et un `continue` dans `GameManager` ; comparer la liste prévue aux entités réellement insérées |
| Résultat initial | Compter `gm.enemies.size()` après génération et placement, puis vérifier les unités visibles sans déduire le total de la seule capture |

La piste `progressive_team` est prioritaire pour une nouvelle partie solo, mais **elle n’est pas validée comme cause de la capture** tant que les indicateurs de sauvegarde et les compteurs ne sont pas relevés.

## 3. Contrat cible proposé

1. Définir l’**effectif initial ennemi** : entités ennemies réellement générées au démarrage, boss et sbires compris, héros exclus, renforts et invocations ultérieurs exclus.
2. Résoudre une seule fois un **plan de rencontre** à partir du groupe, de la sauvegarde, de l’équipe, du mode et de la graine. La carte et le combat doivent consommer ce même plan ; l’UI ne doit pas réimplémenter les ajustements du moteur.
3. Le moteur de combat reste l’autorité des entités et des résultats. Le libellé doit annoncer l’effectif initial résolu pour la sauvegarde et le mode courants, ou expliciter séparément base et ajustement si Charlie choisit une autre présentation.
4. **Ne pas supprimer `HeroUnlock.enemy_limit()`, l’ajout ISO ou les limiteurs de progression pour faire correspondre artificiellement le libellé au `count` brut.** Tout changement d’effectif réel est une décision d’équilibrage séparée, avec mesures et validation de Charlie.
5. Si le libellé brut doit être conservé pour des raisons de design, utiliser un texte non ambigu du type « groupe de 4 · 2 ennemis pour cette équipe », après aperçu validé. Ne pas laisser un simple `×4` contredire le combat.
6. Les fonctions étant partagées, limiter le changement à la Sylve par donnée/paramètre ou obtenir un accord explicite pour une évolution globale. Préserver les autres Nations, les cinq modes et JCC inchangé.

## 4. Protocole de reproduction

Pour le groupe incriminé, consigner dans un même rapport :

- build/SHA, mode, graine, slot et indicateurs `progressive_team` / `zimut2_roster`, niveau du joueur, héros débloqués et équipe réelle ;
- identifiant du groupe, `count`, niveau, élite/boss, libellé carte et nombre de modèles dessinés ;
- `pending_challenge`, `pending_count`, `pending_level` avant l’entrée ;
- liste prévue après chaque transformation : sélection initiale, ajustement ISO, limite de progression, mix et éventuelles erreurs de spawn ;
- `gm.enemies.size()` après génération, placement et début du combat, avec boss/sbires distingués ;
- captures carte puis combat du **même groupe**, à vitesse normale, en vérifiant hors champ et occlusions avant de conclure.

Rejouer après sauvegarde/rechargement, retour de combat, victoire et respawn du groupe. Ne changer ni format de sauvegarde ni identifiants pour obtenir la cohérence.

## 5. Matrice de tests attendue

- Nouvelles parties progressives avec 1, 2 et 3 héros : vérifier la limite 2/3/4 et le libellé résolu, sans modifier la règle de progression.
- Ancienne sauvegarde : vérifier la limite historique à 4 et l’absence de migration involontaire.
- Groupes ordinaires de 2, 3 et 4, élite et Gardien errant : comparer effectif affiché, plan résolu et entités initiales ; distinguer boss et sbires.
- **ISO** : couvrir l’ajout aux petits groupes et vérifier que `pending_count` est bien restauré après initialisation.
- Type d’ennemi manquant ou donnée invalide : le test doit échouer explicitement, pas accepter silencieusement un effectif réduit.
- Modes partageant le code : non-régression Tactique/Aventure 3D si leur génération est touchée ; Conquête et JCC inchangés. Les donjons restent hors périmètre sauf régression du socle commun.

Réutiliser et compléter `test_adventure_mobs.gd`, `test_hero_unlock.gd`, `test_iso_combat.gd`, `test_equipe_1_a_3.gd`, `test_gardien_errant.gd` et, pour le socle partagé, `test_dungeons.gd`. `shot_adventure_v22.gd` imprime déjà une comparaison utile entre effectif attendu et `gm.enemies.size()`.

## 6. Livraison et preuves

1. PR de diagnostic/instrumentation reproduisant l’écart et journalisant les compteurs, sans changer les règles.
2. PR indépendante pour le plan de rencontre partagé et le libellé, avec la matrice ci-dessus et l’accord de Charlie sur le wording.
3. Preuves originales Zimut : même groupe/sauvegarde/build sur carte et en combat, journaux des trois nombres (brut, résolu, généré), captures à vitesse normale et mesures Android.
4. Tests et verdict CI consignés séparément de la validation visuelle, de l’équilibrage et de la validation utilisateur. Aucune fusion sans accord de Charlie.

Le contrat général de phase reste dans [README.md](README.md) et [PHASE_05.md](../../../mistral/PHASE_05.md). La visibilité des modèles de carte est coordonnée avec `docs/zimut2/phase3/RECETTE_SYLVE.md`, cité en chemin inline pour ne pas dépendre d’une autre branche.
