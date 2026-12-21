# Zimut 2.0 — Phase 4 : les quatre héros restants

Cette livraison complète la génération V3 utilisée par les deux héros validés
(Tank et Chasseur, non modifiés). Elle ne remplace ni les animations ni les
équipements historiques ni les données de gameplay. Les six classes de la
nouvelle partie utilisent maintenant le chargeur HeroGlb.

| Classe | Identité | Triangles portés sans équipement | Source |
|---|---|---:|---|
| Assassin | silhouette fine, cheveux sombres balayés, tenue prune | 12 834 | [GLB](../../../prototype/zimut/assets/heroes/Assassin.glb) · [BLEND](Assassin.blend) · [PNG](Assassin.png) |
| Heal | tresse blonde, tenue turquoise et lin clair, traits doux | 13 520 | [GLB](../../../prototype/zimut/assets/heroes/Heal.glb) · [BLEND](Heal.blend) · [PNG](Heal.png) |
| Mage | cheveux argentés et chignon, barbiche, violet | 13 800 | [GLB](../../../prototype/zimut/assets/heroes/Mage.glb) · [BLEND](Mage.blend) · [PNG](Mage.png) |
| Sylvain | stature plus large, cheveux châtains, tenue végétale | 14 186 | [GLB](../../../prototype/zimut/assets/heroes/Sylvain.glb) · [BLEND](Sylvain.blend) · [PNG](Sylvain.png) |

Les PNG proviennent des véritables GLB importés dans Blender, en tenue de départ,
pas de concepts illustrés. L'éclairage du jeu diffère. Les modèles et maillages
sont séparés (même nomenclature V3, matériaux en couleurs de sommets, +Y haut, +Z
avant dans Godot, pieds proches de Y=0). Les fichiers Blender contiennent les
pièces d'armure et de casque optionnelles, masquées en tenue de base. Le casque
et l'armure changent de géométrie à l'équipement pour ces quatre héros ; les
armes, boucliers, capes, gants et bottes utilisent le système partagé existant.
Aucune pièce optionnelle n'est affichée gratuitement.

Les coordonnées d'épaule et de hanche sont propres à la silhouette, mais les
hauteurs restent celles de V3. Les modèles ne contiennent pas de rig Mixamo :
le jeu applique le rig articulé Adv3DHeroRig et les quatre squelettes de tissu
à deux os du chargeur HeroGlb, y compris les poses de combat et la marche.
Les sources .blend et PNG sont hors du dossier Godot, donc hors de l'APK.

## Reproduire et contrôler

Depuis la racine du dépôt (Blender 4.3+) :

```bash
blender -b --python docs/zimut2/generate_heroes_phase4.py -- \
  --output prototype/zimut/assets/heroes --blend-output docs/zimut2/phase4
blender -b --python docs/zimut2/phase4/render.py -- \
  prototype/zimut/assets/heroes docs/zimut2/phase4
godot --headless --editor --path prototype/zimut --import
godot --headless --path prototype/zimut -s tests/test_zimut_hero_art.gd
```

Le test CI existant contrôle dorénavant le GLB des six héros, les quatre
squelettes de tissu, les points d'articulation, les budgets de triangles,
les poses, les équipements amovibles, les maillages distincts de casque/armure
et l'accès au modèle partagé depuis l'aperçu, le viewport combat, l'acteur AdvIsoActor du mode ISO et
l'explorateur Aventure 3D.
Le test local isolé a exécuté le chargeur, le rig, les maillages et l'équipement
avec Godot 4.8 (157 assertions OK, 0 échec), sans le monde ni les autoloads du
jeu complet ; celui-ci relève de la CI du dépôt et du test Android.

La direction artistique et les poses doivent encore être validées sur Android
(éclairage, lisibilité, flexions, intersections en mouvement, FPS). Pas de
montée en qualité globale ni de modifications de gameplay, autres phases ou JCC.
