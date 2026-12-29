# Phase 7 · Sylve

## 7.1 — Ombres et lumière en Aventure ISO

Première passe du 29 décembre 2026, à valider visuellement sur Android.
La scène de référence est `foret_sylve`. Le rendu utilise le biome Forêt,
y compris en combat sur place. La vue Aventure 3D a son propre éclairage.

- En Haute et Ultra, les grands arbres projettent une ombre plus longue que les arbres ordinaires. Rochers, haies et souches gardent une ombre courte. Le masque suit les catégories du terrain, donc une variante de décor peut avoir une silhouette différente.
- La direction est fixe vers la droite de l'écran. Les ombres se combinent par maximum. La lumière perce entre les feuilles et devient diffuse sous la pluie et à la nuit tombée. En combat, l'atténuation commune garde la priorité aux cases.
- Le canal alpha du masque et les deux lectures de bruit existantes suffisent. Aucun éclairage dynamique supplémentaire. En Économie, la préparation des empreintes et le calcul des trouées sont désactivés. Les ombres de contact restent présentes.

## Vérification

Depuis `prototype/zimut`, avec le projet importé sous Godot 4.7.2, lancer
`godot --headless -s tests/test_iso_light_motion.gd` puis
`godot --headless -s tests/test_iso_paysages.gd`.
Le premier contrôle les shaders, la direction et la portée des empreintes, les recouvrements et les paliers graphiques. Le second contrôle notamment les collisions.

Pour la recette sur téléphone, reprendre la même sauvegarde et le même zoom sur la version de référence et sur la PR.

1. Observer la limite d'un bosquet et une souche près d'un sentier. Marcher puis dézoomer. Vérifier l'ancrage et l'absence de scintillement.
2. Comparer un passage ensoleillé et une averse puis suivre le cycle de 480 s jusqu'au retour de l'aube. Surveiller les verts brûlés et les ombres trop denses.
3. Déclencher un combat à la lisière. Contrôler les cases vertes et bleues, les marqueurs et les silhouettes.
4. Pour la 7.12, comparer Économie et Haute après rechargement. Relever modèle, résolution, temps de chargement, temps d'image médian et 95e centile sur le même trajet de 60 s. Mesures Android encore à faire.

## 7.2 à 7.12 — Première passe du 29 décembre 2026

La Sylve ISO reste la scène pilote. Les effets de sorts sont communs au combat ISO et au mode Tactique. Les modèles, les collisions, la progression et les sauvegardes restent inchangés.

| Lot | Évolution | Contrôle visuel sur Android |
| --- | --- | --- |
| 7.2 Sol | Raccord continu entre herbe et pavés, bordure de terre non semée et berges humides. | Examiner les deux entrées du pont et le tour d'un champ à deux niveaux de zoom. |
| 7.3 Vent | Les rafales traversent les cultures, les roseaux et les cimes avec un décalage. Le sens tient compte des plantes en miroir. | Observer deux touffes voisines. Les pieds, le pont et la maison dans l'arbre doivent rester fixes. |
| 7.4 Eau | Écume mobile sur les hauts-fonds, reflets atténués la nuit et cercles sous la pluie. | Surveiller le bord de l'eau au dézoom et les raccords sous le tablier. |
| 7.5 Villages | Les seuils reçoivent la lumière des maisons. Les halos s'éteignent le jour et sont actualisés au plus 20 fois par seconde la nuit. | Suivre une façade et sa porte au crépuscule puis à l'aube. |
| 7.6 Faune | Les envolées partent des arbres et buissons hors des emprises bâties. Les oiseaux déploient leurs ailes pour planer. | Comparer un rocher, un bosquet et une entrée de village. |
| 7.7 Héros | Sur les matériaux illustrés de l'explorateur, le reflet sur les contours se refroidit sous la pluie et la nuit. | Comparer le visage, les épaules et le métal équipé avec la fiche personnage. |
| 7.8 Sorts | Deux arcs de protection entourent la cible. Une gerbe jaillit au contact de la vague. Un seul maillage animé supplémentaire par lancement en Haute et Ultra. | Comparer les deux plateaux sur une zone de plusieurs cases et vérifier la disparition des effets. |
| 7.9 Météo | Papillons et rayons s'atténuent la nuit, les lucioles de la nappe météo apparaissent. La pluie atténue les papillons. | Observer la transition de nuit puis la reprise du jour. |
| 7.10 Lointain | Voile atmosphérique sur le tiers supérieur du paysage, renforcé par l'averse et retiré en combat. | Vérifier les silhouettes au bord supérieur pendant un panoramique. |
| 7.11 Interface | L'indication de marche s'efface après le premier changement de case. Les onglets Combat et Graphismes utilisent moins d'espace entre les lignes. | Vérifier la lisibilité des boutons et l'accès à la dernière ligne. |
| 7.12 Fluidité | Le mode Debug de la Sylve ISO affiche les durées d'image sur des intervalles successifs de 60 s. | Mesurer sur le téléphone après une première minute de chauffe. |

### Mesurer sur le Galaxy S23+

Dans Réglages → Général, activer le mode Debug avant d'entrer dans la Sylve ISO. Dans Graphismes, choisir le palier puis recharger la scène. Auto conserve le choix automatique du jeu. La nappe météo de proximité est absente en Économie, avec 128 instances en Haute et 160 en Ultra. Les 32 instances supplémentaires en Ultra sont réservées à la pluie.

Après la première minute, conserver une capture des deux lignes du relevé sous le compteur court. Elles restent visibles pendant la minute suivante. La première donne la durée réelle, le débit, la médiane, le 95e centile et le nombre d’images dépassant 25 ms. La seconde donne le 99e centile, l’image la plus lente, le nombre d’images, le profil et les dimensions logiques de la vue. Auto précise le palier choisi par le jeu. Les dimensions affichées sont celles de la vue Godot et peuvent différer de la résolution physique de l’écran.

Un blocage actif compte intégralement, même si le dernier intervalle dépasse une minute. La mise en veille ou la perte de focus efface le relevé. Une nouvelle minute commence lorsque le jeu est de nouveau actif au premier plan. Refaire le même parcours, du chemin à la berge puis au village. À 60 images/s, le budget moyen est de 16,7 ms par image. Conserver les mesures et captures séparément pour chaque palier et pour chaque version.

### Contrôles automatisés

Depuis un projet importé sous Godot 4.7.2, utiliser un profil de test isolé. Certains scénarios écrivent dans des emplacements de sauvegarde de test.

- `test_iso_light_motion.gd` vérifie les accès aux ponts, la réaction des plantes, les paliers météo, les envolées, les matériaux, les interruptions Android simulées et deux séries synthétiques de 60 et 61 s.
- `test_iso_ponts.gd` charge les groupes de monstres après les autoloads. `test_iso_combat.gd` valide le départ solo puis recrute les deux compagnons au niveau du troisième emplacement. Il vérifie les modèles des trois classes, l'alignement des tuiles même aux coordonnées négatives et l'issue du combat automatique.
- `test_attack_vfx_polish.gd` contrôle les 11 motifs, leur budget de géométrie, le moment de l'impact, les deux vues et le nettoyage. `test_debug_reglages.gd` mesure la hauteur du contenu des six onglets.

### Prochaine validation

Le rendu sur appareil, les captures et les mesures de fluidité restent à réaliser. Comparer les mêmes cadrages avant toute extension à d'autres régions.

## Deuxième passe du 29 décembre 2026

La scène de référence reste la Sylve ISO. Les modèles des héros, les collisions et les emplacements des commerces ne changent pas.

| Lot | Changement | Contrôle de jeu |
|---|---|---|
| 7.1 et 7.10 | Les ombres de feuillage se resserrent à midi. Les brumes du lointain changent selon la position dans le monde et la lumière de l’aube. | Comparer un même arbre à midi et en fin de journée. Vérifier la stabilité en déplaçant la caméra. |
| 7.2, 7.3 et 7.9 | Le pavage sèche après l’averse. Un mouvement de lumière traverse les sillons dans le sens du vent. | Observer la bordure du champ et le chemin au changement de météo. |
| 7.4 | La surface de l’eau prend une teinte chaude près du lever et du coucher du soleil. | Comparer la rive au pont et le milieu du cours d’eau, avec puis sans pluie. |
| 7.5 et 7.11 | Les seuils reflètent les lumières des maisons. En cas de chevauchement des noms, la bâtisse visée passe en premier, puis la plus proche. | Dézoomer au village et sélectionner deux entrées voisines. Les zones tactiles et les repères de la carte restent disponibles. |
| 7.6 et 7.7 | Les papillons s’écartent et s’élèvent au passage du héros. Les pas soulèvent des brins verts hors des sentiers et une poussière plus longue sur les pavés. | Marcher de la prairie au pont puis s’arrêter sur le tablier. |
| 7.8 | Les spores, la tornade et les runes sont livrées séparément dans la [PR 731](https://github.com/WildZimut/Zimut/pull/731). | Lancer le même sort dans les deux vues et vérifier la cible au centre de la zone. |
| 7.12 | Les textures des particules sont préparées selon le biome. Le compteur de 60 s donne aussi le débit et les images de plus de 25 ms. | Relever la médiane, le p95, les images lentes et le profil. Le p99, le maximum et les dimensions sont visibles à l’écran et dans le journal. |

La mise en veille interrompt la mesure. Un blocage du jeu pendant une session active reste comptabilisé. Ne pas confondre les valeurs de test sur une minute synthétique avec des mesures Android.

### Quatre cadrages reproductibles

Lancer depuis le projet importé dans Godot 4.7.2. Chaque processus construit le paysage, les fenêtres et un Tank sans charger de partie. Le profil 0 est automatique, 1 économique, 2 haute qualité et 3 ultra.

```sh
godot --path . -s tests/shot_sylve_profiles.gd -- 0
godot --path . -s tests/shot_sylve_profiles.gd -- 1
godot --path . -s tests/shot_sylve_profiles.gd -- 2
godot --path . -s tests/shot_sylve_profiles.gd -- 3
```

Avec affichage, le script prévoit quatre fichiers PNG dans un nouveau dossier sous `user://`. Sans écran, ajouter `--headless` pour contrôler le cadrage et la composition des scènes. L’heure de la journée est imposée, la pluie et les particules évoluent avec l’horloge du rendu. Le contrôle ne reproduit ni l’interface ni les PNJ.

Vérification locale sans écran sur les quatre profils, aux quatre étapes de la lisière, du pont, du champ et du village. Le héros reste dans le champ de la caméra dans les 16 cas. Les 47 fenêtres sont présentes. La nappe météo compte 0 instance en Économie, 128 en Haute et 160 en Ultra. Sur l’hôte de test, Auto a choisi 128 instances. Les captures graphiques et la cible de 60 images/s sur Galaxy S23+ restent à valider sur matériel.
