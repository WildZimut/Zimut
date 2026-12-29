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

Le compteur court reste disponible. La ligne « 60 s » affiche la médiane et le 95e centile du dernier intervalle complet. Durant le relevé, éviter de suspendre l'application ou de changer de scène. Refaire le même parcours, du chemin à la berge puis au village. À 60 images/s, le budget moyen est de 16,7 ms par image. Conserver les mesures et captures séparément pour chaque palier et pour chaque version.

### Contrôles automatisés

Depuis un projet importé sous Godot 4.7.2, utiliser un profil de test isolé. Certains scénarios écrivent dans des emplacements de sauvegarde de test.

- `test_iso_light_motion.gd` vérifie les accès aux ponts, la réaction des plantes, les paliers météo, les envolées, les matériaux et un intervalle synthétique de 60 s.
- `test_iso_ponts.gd` charge les groupes de monstres après les autoloads. `test_iso_combat.gd` valide le départ solo puis recrute les deux compagnons au niveau du troisième emplacement. Il vérifie les modèles des trois classes, l'alignement des tuiles même aux coordonnées négatives et l'issue du combat automatique.
- `test_attack_vfx_polish.gd` contrôle les 11 motifs, leur budget de géométrie, le moment de l'impact, les deux vues et le nettoyage. `test_debug_reglages.gd` mesure la hauteur du contenu des six onglets.

### Prochaine validation

Le rendu sur appareil, les captures et les mesures de fluidité restent à réaliser. Comparer les mêmes cadrages avant toute extension à d'autres régions.
