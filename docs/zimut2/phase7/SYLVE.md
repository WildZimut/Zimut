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

## Reprise 7.2 — Sol

Comparer les raccords herbe, pavés, terres cultivées et berges aux deux extrémités d'un pont. Partir de `crisp_ground` et `settlement_ground` dans `AdvIsoWorld.gd`. Préserver les masques de circulation et le canal alpha des ombres. Vérifier les PR ouvertes avant de toucher au shader commun.
