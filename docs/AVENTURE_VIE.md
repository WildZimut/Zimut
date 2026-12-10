# Mode Aventure : vie du monde et lecture du combat (V496 → V497)

Deuxième passe graphique sur le mode Aventure, après la refonte du mode Tactique (V491 → V493). Rien
n'y touche aux règles : ce sont des ajouts de décor et un repère de combat.

## Oiseaux (V496, `scripts/adventure3d/Adv3DBirds.gd`)

Une volée tournoie au-dessus de l'île, à 9-15 m du sol, sur un rayon de 7 à 19 m : le ciel ne reste plus
vide au-dessus du diorama.

- Construit **en code** (`Adv3DBirds.build(size, seed, biome)`), aucun asset : un corps et deux ailes en
  `BoxMesh`, matériau non éclairé (silhouette sombre, plus claire sur les Marées).
- Chaque oiseau suit un cercle propre, s'oriente dans le sens du vol (`rotation.y = -a`) et bat des ailes
  en opposition de phase (`rotation.z = ± flap`).
- Graine déterministe par zone : la même île a toujours la même volée.
- Qualité Économie : 4 oiseaux au lieu de 9, vol et battement ralentis.
- Posé par les deux vues 3D : `Adventure3D` (exploration) et `AdventureOpen3D` (ouverture du monde).

## Empreintes de pas (V496, `Adv3DExplorer`)

L'explorateur laisse des empreintes qui s'effacent en 7 s.

- Un pas par demi-cycle de marche (`floor(_walk_t / PI)`), alterné pied gauche / droit (± 0,15 m).
- Quad 0,26 × 0,36 m posé à plat (`rotation = (-90°, cap, 0)`), matériau non éclairé donc lisible sur
  toutes les lumières de biome.
- Teinte selon le sol (`_track_tint`) : bleu-gris sur la neige des Cimes, brun clair au Désert, vert
  sombre en Forêt, brun neutre ailleurs.
- Fondu quadratique (`alpha × k²`) : l'empreinte s'efface vite sans « pop ».
- Pool fixe de 24 empreintes (10 en Économie) : aucun nœud créé pendant la marche, et `_process`
  s'arrête dès qu'il n'y a plus rien à effacer.

## Barre de vie des combats d'Aventure (V497, `IsoGridView`)

Parité avec le mode Tactique : la part de vie déjà condamnée par le poison, le saignement ou la brûlure
est peinte en fin de barre (`BarDot`), dans la couleur du statut dominant, à partir de
`GameManager.dot_damage_preview`.

- Le segment s'ancre au milieu de la barre (`_bar_span(sp, from, to)`), là où commence la zone rongée,
  sans déplacer le bord gauche de la barre de vie.
- Si ce total suffit à tuer au prochain tour (`dot >= PV affichés`), le segment passe au **rouge vif** :
  le joueur voit venir la perte de l'unité avant qu'elle n'arrive.
- Rafraîchi aux mêmes moments que le reste des informations au-dessus des combattants
  (`_update_label`, `_update_hp`), donc sans coût par image.

## Où c'est appliqué

- `Adv3DBirds` ← `Adventure3D._ready`, `AdventureOpen3D._ready`.
- `Adv3DExplorer._animate_walk` → `_drop_track` ; effacement dans `Adv3DExplorer._process`.
- `IsoGridView._make_overhead` (sprite `BarDot`) et `_refresh_overhead` (mise à jour).

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_aventure_vie_v496.gd
```

Le test construit une volée et vérifie qu'elle s'anime hors du sol, pose une empreinte puis la voit
s'effacer, contrôle que les deux vues 3D appellent `Adv3DBirds.build`, et que la barre de vie du combat
d'Aventure porte bien le segment des altérations et l'alerte rouge — en s'appuyant sur la même prévision
de dégâts que le mode Tactique (`dot_damage_preview` / `dot_will_kill`).
