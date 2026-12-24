# Mission : les quêtes principales de Zimut (Sylve et Terre des Cendres)

## Contexte
- Dépôt : `WildZimut/Zimut`, branche de base `zimut-2.0`, projet Godot 4 dans `prototype/zimut/`. Cible Android : la fluidité est prioritaire.
- Sylve = biome `Forêt` (zone `foret_sylve`, monstres niv. 1-12). Terre des Cendres = biome `Brasier` (plateaux `brasier_cendres_*`, niv. 13-19). Vérifie l'identifiant de zone dans le code.
- Histoire existante (`scripts/Gultur.gd`) : les Pierres Élémentaires, une par Nation, ont disparu. Le joueur, venu d'un autre monde, est le seul à pouvoir les retrouver. Gultur, gardien des Pierres, est son guide.
- Gardiens : Tharok le Végétal (Sylve), Kharaz le Flamboyant (Brasier).
- Les quêtes actuelles (`scripts/Quests.gd`) deviennent les quêtes **secondaires**. Tu les conserves telles quelles.

Avant tout, lis : `Quests.gd`, `Gultur.gd`, `Dungeons.gd`, `Nations.gd`, `ProgressionManager.gd` (niveau joueur, CONSUMABLES, butin), `data/stuff.txt`, `tests/test_quetes.gd`, `docs/zimut2/phase6/MARQUEURS_QUETES.md`.

## Objectif
15 quêtes principales pour la Sylve et 15 pour la Terre des Cendres, avec de nouveaux PNJ, reliées par un fil rouge narratif.

## Fil rouge
- Débloqué au **niveau joueur 10**, lancé par Gultur.
- Sylve : 3 actes de 5 quêtes (indices sur la disparition de la Pierre, montée de la menace, confrontation avec Tharok).
- Terre des Cendres : même structure jusqu'à Kharaz. La fin de la Sylve doit expliquer pourquoi la piste mène au Brasier.
- Introduis un antagoniste ou un mystère commun aux deux Nations, avec une ouverture vers les Brumes.
- Respecte la règle d'accès aux Nations (tous les donjons de la précédente terminés). Appuie des quêtes sur les 5 donjons, sans jamais bloquer le joueur.
- Ne modifie pas l'obtention des Pierres gérée par les donjons.

## Quêtes
- Chaîne strictement ordonnée, une quête principale active à la fois.
- Varie les objectifs : parler, explorer un lieu précis, rapporter un objet de quête, chasser, vaincre une élite, terminer un donjon, combattre un boss, choix de dialogue. Jamais deux objectifs identiques de suite.
- Dialogues en français, courts (3 à 5 bulles à l'offre, 1 à 3 au rendu), lisibles sur téléphone.
- Difficulté : Sylve jouable à partir du niv. 10, Brasier calé sur 13-19.

## Récompenses
- Référence secondaire actuelle : or = 20 + 5 × niv, XP = 30 + 10 × niv (multipliés selon l'étape).
- Quête principale : **au moins 3 fois** une secondaire de même niveau. Fin d'acte : 5 fois.
- Butin à chaque quête : objets existants et/ou consommables (`elixir_force`, `philtre_intelligence`, `tonique_vita`, `gris_gris`, `corne_rituelle`). Meilleur butin garanti en fin d'acte.
- Récompense versée une seule fois. Fournis un tableau récapitulatif XP / or / butin et vérifie que l'XP totale ne fait pas sauter la tranche de niveaux de la Nation.

## Gultur et interface
- Gultur annonce le déblocage et le début de chaque acte.
- Attention : `Gultur.say` n'affiche rien si le tutoriel est désactivé ou l'étape déjà vue. Le lancement et la progression des quêtes ne doivent **pas** en dépendre.
- Les quêtes principales se distinguent visuellement des secondaires (marqueur doré, rubrique séparée dans le suivi ou le journal).
- Convention des marqueurs : `?` = quête à prendre, `!` = PNJ qui attend la remise.

## PNJ 3D
- 5 à 7 nouveaux PNJ par Nation, chacun avec un nom, un rôle, une personnalité et une silhouette reconnaissable. Des PNJ récurrents portent l'histoire.
- Installe Blender et crée-les par script Python (reproductible). Livre les `.blend`, les `.glb` et les scripts.
- Style chibi léger cohérent avec les PNJ existants (inspiration Dofus/Waven, sans copie).
- **20 000 triangles maximum** par PNJ, une texture de 1024 px maximum, pieds à l'origine, squelette avec animation `idle` (et `talk` si possible).
- Inspire-toi de `tools/blend_vers_glb.py`.
- Pour chaque PNJ, fournis un rendu de face et de 3/4 et le nombre de triangles. Vérifie l'affichage en jeu et l'impact sur les performances.

## Technique
- Quêtes décrites dans un fichier de données (pas en dur), logique séparée du rendu.
- Sauvegardes existantes compatibles : nouvelles clés, valeurs par défaut.
- PNJ placés sur des cases accessibles.
- GDScript typé, textes ajoutés à `data/i18n/`, fichiers en UTF-8.
- Tests headless : déblocage au niv. 10, ordre de la chaîne, récompense unique, ancienne sauvegarde, les 30 quêtes terminables, `test_quetes.gd` toujours vert.

## Déroulement
1. **Phase 1, puis STOP** : bible narrative (1 page), fiches PNJ, tableau des 30 quêtes (titre, donneur, objectif, lieu, récompense). Attends ma validation avant de coder.
2. **Phase 2** : système de quêtes et Sylve (PR).
3. **Phase 3** : PNJ Blender (PR).
4. **Phase 4** : Terre des Cendres (PR).

À chaque phase, indique ce qui a été testé réellement et ce qui ne l'a pas été.
