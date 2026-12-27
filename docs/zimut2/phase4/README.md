# Zimut 2.0 · Phase 4 — les six classes en tenue de départ (variante B retenue)

## Nouvelle consigne du 26 décembre 2026 · Tenue de vagabond et objets équipés

Les six héros commencent en tenue de vagabond. Le tissu, la ceinture et les chaussures simples font partie du personnage. Sa couleur et sa silhouette permettent de reconnaître la classe. Aucune arme, armure, cape, coiffe, paire de gants ou parure ne doit apparaître par défaut. Un objet ramassé reste dans l’inventaire tant qu’il n’est pas équipé. Le retirer doit rendre au héros son apparence précédente.

La classe ne verrouille aucune famille d’armes. Le type et le nom de l’objet porté déterminent l’arme et le nombre de mains mobilisées. La morphologie règle la prise et la posture. Le carquois, les cordes et la flèche de visée font partie de l’arc. Une arme tenue à deux mains ne laisse pas de place à un bouclier dans la main libre. Le rendu ne modifie jamais la sauvegarde, les bonus ou les règles de butin.

Pour les modifications suivantes, vérifier la fiche, le combat et l’aventure avec un inventaire vide puis avec des objets de `data/stuff.txt`. Contrôler particulièrement le Tank à l’arc, au bâton à une main et au grand bâton. Exécuter après import, depuis `prototype/zimut` avec Godot 4.7.2.

```sh
godot --headless --path . -s tests/test_vagabond_gear.gd
godot --headless --path . -s tests/test_hero_finish.gd
```

Le premier test utilise une sauvegarde en mémoire et équipe séparément chaque objet du catalogue sur les six héros. Il vérifie également les appuis du bâton, le contact des paumes, le tir et le retour à la tenue de départ. Le second contrôle des combinaisons de pièces et le plafond de 45 000 triangles visibles. Une vérification visuelle reste nécessaire sur Android.

Pour la variante B du Sylvain, du Mage, de l’Assassin et de la Soigneuse, `hero_portraits.py` produit le visage et les yeux destinés au rig commun. Les fichiers de la Chasseuse et du Tank conservent leurs visages.

## Nouvelle consigne du 26 décembre 2026 · Finition des six héros

Charlie a validé six illustrations de référence puis demandé de lancer leur modélisation 3D. Cette autorisation concerne les six héros modulaires de cette passe, leurs équipements et leur animation. Le gel historique rappelé plus bas reste applicable aux autres travaux. Les anciens modèles de `assets/heroes3d` restent inchangés.

Les fichiers Blender de ce dossier sont les sources modulaires en pose de construction. Les deux générateurs V4 utilisent `hero_atelier.py` pour la variante B. Les GLB du jeu se trouvent dans `prototype/zimut/assets/heroes`. Godot construit les articulations et les accessoires au chargement, en fonction des objets réellement portés. Une main ouverte supplémentaire est disponible dans les fichiers Gear de Heal et Mage.

Pour reproduire cette passe dans une copie de travail avec Blender 4.3.2, depuis la racine du dépôt, écrire les résultats dans un dossier de comparaison avant intégration.

```sh
blender -b --python-exit-code 1 --python docs/zimut2/generate_heroes_duo_v4.py -- --variant B --output /tmp/zimut/glb --blend-output /tmp/zimut/blend
blender -b --python-exit-code 1 --python docs/zimut2/generate_heroes_v4.py -- --variant B --output /tmp/zimut/glb --blend-output /tmp/zimut/blend
```

Après import, vérifier `test_hero_finish.gd`, `test_phase4_matrice.gd` et `test_glb_equipment.gd`. Le plafond de 45 000 triangles inclut les pièces visibles. Sur téléphone, contrôler le coût GPU et mémoire, le cadrage en fiche, le mouvement des coiffures, le port des armes et les contacts en marche et en combat.

## Historique avant cette passe

> **ARCHIVE HISTORIQUE — GEL ABSOLU DES HÉROS POUR ZIMUT 2.0.**
> **NE PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES PERSONNAGES 3D.** Ne pas exécuter les générateurs Blender, scripts V4 ou commandes de ce document et ne modifier aucun GLB/BLEND, maillage, matériau, texture, proportion, silhouette, squelette, skinning ou équipement modulaire. Le style old-school/rétro actuel est assumé.
>
> La limite actuellement confirmée par Charlie est de **45 000 triangles par personnage**, sans décimation ni remodelage. Les consignes courantes sont dans [`mistral/README.md`](../../../mistral/README.md) et [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md). Toute exception sur un asset exige son accord explicite préalable.

![Tank, Assassin, Heal, Mage, Sylvain et Chasseur, de gauche à droite](Equipe.png)

Itération 4 de la phase 4 : la **variante « B · fantastique » est retenue pour les six
classes** (choix validé sur la planche comparative), avec un **affinage géométrique** :
modelé plus lisse (profils 3 pas, lofts ×2), mèches de cheveux supplémentaires, plis de
tissu renforcés, barbe du Tank en touffes, queue de cheval du Chasseur allongée.

Identités retenues : Tank « pierre vécue » (peau grisée, cheveux cendrés) · Chasseur du
Brasier (peau cuivrée, cornes de suie, pupille ambrée) · Assassin de l'Ombre (peau
gris-violet, iris sans reflet, marque de ronce) · Heal des Marées (oreilles-palmes nacrées,
peau perlée, iris turquoise) · Mage cristallin (couronne de cristaux, peau translucide) ·
Sylvain des Vents (oreilles longues, bois de branche, peau dorée-olive).

Deux **traitements d'épaule** sont répartis entre les classes (dictionnaire `SHOULDERS` du
générateur) : *dôme* (Tank, Heal, Sylvain — calotte deltoïde haute et arrondie) et *pente*
(Chasseur, Assassin, Mage — calotte plus basse, la ligne cou→épaule descend du cou).

Les images proviennent des GLB réimportés dans Blender avec une caméra orthographique, les
mêmes lumières et la même échelle (`render_comparative.py`, `render_vues.py`). Chaque PNG
individuel montre le personnage de face, de trois quarts, de profil et de dos
(`<Classe>.png`), avec un gros plan du visage (`<Classe>_visage.png`) et une version équipée
(`<Classe>_equipe.png`, casque + armure des fichiers Gear pour les quatre classes V4 ; armes
d'origine pour le duo). Le rendu du shader Godot peut différer.

## Budgets de triangles (comptés dans les GLB, tenue de départ)

| Classe | Triangles B | Équipé (test CI) | Fichiers |
|---|---:|---:|---|
| Tank | 25 388 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Tank.glb) · [BLEND](Tank.blend) · [PNG](Tank.png) |
| Chasseur | 24 202 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Chasseur.glb) · [BLEND](Chasseur.blend) · [PNG](Chasseur.png) |
| Assassin | 30 312 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Assassin.glb) · [BLEND](Assassin.blend) · [PNG](Assassin.png) |
| Heal | 33 584 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Heal.glb) · [BLEND](Heal.blend) · [PNG](Heal.png) |
| Mage | 33 182 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Mage.glb) · [BLEND](Mage.blend) · [PNG](Mage.png) |
| Sylvain | 29 546 | mesuré en CI | [GLB](../../../prototype/zimut/assets/heroes/Sylvain.glb) · [BLEND](Sylvain.blend) · [PNG](Sylvain.png) |

Dans cette archive V4, le test hérité (`test_zimut_hero_art.gd`) utilisait un plafond de
**36 000** pour les six classes (avant : 18 000 pour le duo, 30 000 pour les quatre autres).
**Ce chiffre est historique, pas la limite courante.** Charlie confirme **45 000 triangles par
personnage**. Au head `8d763620`, le test hérité à 36 000 et `test_phase4_matrice.gd` à 45 000
coexistent ; leur harmonisation devra se faire dans une PR technique sans modifier aucun modèle.
Les comparatifs historiques sont les PNG versionnés dans ce dossier.

## Intégration

Les quatre fichiers de base V4 contiennent seulement la tenue de départ et le corps. Chaque
fichier compagnon `*Gear.glb` contient uniquement `ArmureOption` et `CasqueOption`. HeroGlb
charge ce dernier à la demande puis partage les maillages entre instances. Le duo
Tank/Chasseur garde ses armes (marteau, bouclier, arc, carquois) dans son GLB de base, comme
avant. Les pièces optionnelles sont masquées à l'ouverture des sources Blender.

Le jeu assemble les maillages en couleurs de sommets à l'exécution, avec les axes +Y vers le
haut et +Z vers l'avant dans Godot. La hauteur minimale des semelles est de 0,001 unité.
`HeroGlb.WIDTHS` est synchronisé avec les nouvelles largeurs d'épaules et de hanches
(générateurs `generate_heroes_v4.py` / `generate_heroes_duo_v4.py`). Adv3DHeroRig pilote les
animations et les quatre squelettes de tissu à deux os. Les exports GLB ne contiennent donc
pas d'animations autonomes. Les BLEND et les PNG restent hors du projet Godot et de l'APK.

## Archive de reproduction V4 — NE PAS EXÉCUTER pour Zimut 2.0

```bash
blender -b --python-exit-code 1 --python docs/zimut2/generate_heroes_v4.py -- \
  --output prototype/zimut/assets/heroes --variant B --blend-output docs/zimut2/phase4
blender -b --python-exit-code 1 --python docs/zimut2/generate_heroes_duo_v4.py -- \
  --output prototype/zimut/assets/heroes --variant B --blend-output docs/zimut2/phase4
blender -b --python-exit-code 1 --python docs/zimut2/phase4/render_comparative.py -- \
  prototype/zimut/assets/heroes prototype/zimut/assets/heroes prototype/zimut/assets/heroes docs/zimut2/phase4
blender -b --python-exit-code 1 --python docs/zimut2/phase4/render_vues.py -- \
  prototype/zimut/assets/heroes docs/zimut2/phase4
blender -b --python-exit-code 1 --python docs/zimut2/phase4/render_equipped.py -- \
  prototype/zimut/assets/heroes docs/zimut2/phase4
godot --headless --editor --path prototype/zimut --import
godot --headless --path prototype/zimut -s tests/test_zimut_hero_art.gd
godot --headless --path prototype/zimut -s tests/test_modular_hero_bridge.gd
```

Génération avec Blender 4.3.2. Les variantes disponibles sont `base` (état antérieur),
`A` (modérée) et `B` (fantastique, retenue) ; le filtre `--only Classe1,Classe2` limite la
régénération. La CI du dépôt exécute les tests dans le projet complet sous Godot 4.7.2.

Dans le lot V4 historique, la validation portait sur l'aspect en jeu, les intersections en
mouvement, le cadrage et la fluidité Android. Les comptages ci-dessus proviennent des GLB de
cette archive. Pour tout travail courant, conserver ces assets inchangés et suivre les consignes
actuelles de `mistral/`.
