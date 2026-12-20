# Zimut 2.0 — génération graphique commune des six héros

Itération 1 de la direction artistique, à valider sur Android.

## Architecture

- `ZimutHeroArt` fournit des maillages originaux en couleurs de sommets, mis en cache par classe et pièce.
- `Adv3DHeroModel._make_zimut2_hero` conserve les articulations de `Adv3DHeroRig` (marche, course, combat). Les modèles historiques restent disponibles.
- `HeroGearRig.build` est le constructeur de référence. La fiche transmet l'équipement du héros inspecté ; le combat, l'aventure ISO et l'exploration 3D lisent l'équipement de la sauvegarde active.
- Le niveau de maîtrise (Vagabond/Adepte/Maître) et les statistiques ne sont pas modifiés. Les pièces d'équipement sont attachées aux articulations, réversibles, sans mutation de l'inventaire.
- Les maillages nus partagent un matériau et restent sous 8 000 triangles par héros ; pas de texture ou de modèle GLB supplémentaire dans l'APK. Les maillages d'équipements sont également mis en cache.
- Les anciens héros, les anciennes sauvegardes et le JCC ne sont pas supprimés ni convertis.

## Art

Tank : cheveux gris et barbe, tenue plus large; Assassin : cheveux sombres et tissu prune; Chasseur : cheveux roux et queue-de-cheval; Mage : cheveux argentés et tissu violet; Heal : cheveux blonds et tissu bleu-vert; Sylvain : cheveux châtain et tissu vert.

La tenue initiale est une tenue textile simple. La silhouette, les yeux, les cheveux, le col, les coutures et la ceinture sont intégrés au maillage. Les armes, casque, armure, gants, bottes, cape et bouclier sont ajoutés exclusivement si équipés.

Les accessoires fins (collier, bague, boucle d'oreille), les variantes par objet exact, les poses de prise d'arme spécialisées, les animations de visage avancées et le remplacement éventuel par des modèles sculptés / skinnés sont les évolutions suivantes. La maîtrise ne force pas l'apparition de pièces non équipées.

## Contrôle

`godot --headless --path prototype/zimut -s tests/test_zimut_hero_art.gd`

Test des six classes, des budgets de triangles, des maillages partagés, du modèle de l'explorateur 3D et du viewport tactique, de l'équipement réversible et des poses. Un test visuel sur Android et un profilage FPS/mémoire sont nécessaires avant de déclarer l'art final.

## Aperçu

Planche rendue hors moteur dans Blender à partir des maillages exportés par Godot, en tenue de départ. L'éclairage peut différer du jeu Android.

![Six héros Vagabond](hero-art-vagabonds.jpg)

Exemples équipés (armes et protections de test, pas des objets ajoutés à la sauvegarde) :

![Six héros équipés](hero-art-equipped.jpg)
