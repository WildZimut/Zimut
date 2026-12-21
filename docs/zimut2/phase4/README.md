# Zimut 2.0 · Phase 4 — les six classes en tenue de départ

![Tank, Assassin, Heal, Mage, Sylvain et Chasseur, de gauche à droite](Equipe.png)

Les images proviennent des GLB réimportés dans Blender avec une caméra orthographique, les mêmes lumières et la même échelle. Les armes et le carquois du duo de référence sont masqués pour la comparaison. Les fichiers du Tank et du Chasseur restent inchangés. Chaque PNG individuel montre le personnage de face, de trois quarts et de dos. Le rendu du shader Godot peut différer.

| Classe | Silhouette et tenue | Triangles de base | Avec équipement de test | Fichiers |
|---|---|---:|---:|---|
| Assassin | Frange oblique, cicatrice, veste croisée et foulard grenat | 21 376 | 17 604 | [GLB](../../../prototype/zimut/assets/heroes/Assassin.glb) · [BLEND](Assassin.blend) · [PNG](Assassin.png) |
| Heal | Tresse blonde sur le côté, manches bouffantes et tunique turquoise | 24 440 | 20 388 | [GLB](../../../prototype/zimut/assets/heroes/Heal.glb) · [BLEND](Heal.blend) · [PNG](Heal.png) |
| Mage | Mèches argentées, barbiche, col haut et pans violets | 24 110 | 20 080 | [GLB](../../../prototype/zimut/assets/heroes/Mage.glb) · [BLEND](Mage.blend) · [PNG](Mage.png) |
| Sylvain | Oreilles pointues, queue haute, tunique safran et pantalon vert ample | 21 014 | 18 064 | [GLB](../../../prototype/zimut/assets/heroes/Sylvain.glb) · [BLEND](Sylvain.blend) · [PNG](Sylvain.png) |

Les nombres indiquent les triangles visibles mesurés dans Godot. Le jeu de test comprend deux épées, une cape, un casque, une armure, des bottes et des gants. Le casque remplace le volume supérieur des cheveux et le plastron remplace le pourpoint. Ces substitutions expliquent les totaux inférieurs après habillage. Le plafond de 30 000 s’applique aux quatre nouveaux héros. Le test conserve le seuil historique de 18 000 pour le duo de base.

## Intégration

Les quatre fichiers de base contiennent seulement la tenue de départ et le corps. Chaque fichier compagnon `*Gear.glb` contient uniquement `ArmureOption` et `CasqueOption`. HeroGlb charge ce dernier à la demande puis partage les maillages entre instances. Les pièces optionnelles sont masquées à l’ouverture des sources Blender. Les autres emplacements utilisent HeroGearRig et les objets de la sauvegarde. Gants et bottes utilisent les volumes de base avec une teinte de matériau.

Le jeu assemble les maillages en couleurs de sommets à l’exécution, avec les axes +Y vers le haut et +Z vers l’avant dans Godot. La hauteur minimale des semelles est de 0,001 unité. Les largeurs d’épaules et de hanches sont propres à chaque silhouette. Adv3DHeroRig pilote les animations et les quatre squelettes de tissu à deux os. Les exports GLB ne contiennent donc pas d’animations autonomes. Les BLEND et les PNG restent hors du projet Godot et de l’APK.

## Reproduction depuis la racine du dépôt

```bash
blender -b --python-exit-code 1 --python docs/zimut2/generate_heroes_phase4.py -- \
  --output prototype/zimut/assets/heroes --blend-output docs/zimut2/phase4
blender -b --python-exit-code 1 --python docs/zimut2/phase4/render.py -- \
  prototype/zimut/assets/heroes docs/zimut2/phase4
godot --headless --editor --path prototype/zimut --import
godot --headless --path prototype/zimut -s tests/test_zimut_hero_art.gd
godot --headless --path prototype/zimut -s tests/test_modular_hero_bridge.gd
```

Génération avec Blender 4.3.2. Les contrôles locaux isolés sous Godot 4.8 couvrent la géométrie, les pivots, les squelettes, les poses, la réversibilité des équipements, la fiche Personnage, le combat tactique, l’explorateur 3D et les acteurs ISO. Le test de pont vérifie les pigments du shader des six GLB et l’indépendance des matériaux entre personnages. La CI du dépôt exécute les tests dans le projet complet sous Godot 4.7.2.

Avant fusion, valider l’aspect en jeu, les intersections en mouvement, le cadrage et la fluidité sur appareil Android. Les comptages de triangles ne mesurent pas la fréquence d’affichage.
