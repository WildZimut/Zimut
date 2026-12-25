# Mission : marche du héros et passage des ponts en mode Découverte (vue iso)

Dépôt `WildZimut/Zimut`, branche de base `zimut-2.0`, projet `prototype/zimut/` (Godot 4, Android). Fais deux PR séparées.

## Bug 1 (prioritaire) : le héros disparaît à l'extrémité droite du pont
**Observé** (vidéo sur téléphone, Grande Forêt de la Sylve, pont de bois, héros arc en main) : en arrivant par le chemin pavé à l'extrémité droite (en bas à droite du tablier) et en montant sur le pont, le héros passe derrière l'image du pont pendant environ 0,3 s. Le corps est d'abord coupé, puis seuls les cheveux dépassent, puis il réapparaît d'un coup sur le tablier.

**Pistes à vérifier, sans les tenir pour acquises :**
- `AdvIsoExplorer._place_feet()` : `set_on_bridge` puis `set_front_bias(max(deck_cam_shift, on_deck))`.
- `AdvIsoWorld.bridge_lift` et `deck_cam_shift` : valeurs juste avant et juste après le seuil, là où `lift` passe de négatif à positif.
- `AdvIsoActor` : `BRIDGE_FRONT_BIAS`, et `front_bias` appliqué à tous les matériaux (corps **et** équipement).

**Attendu :** héros entièrement visible sur tout le trajet, dans les deux sens, aux deux extrémités, pour toutes les orientations de pont, au stick comme au toucher, sans saut de hauteur. Les garde-corps au premier plan ne doivent jamais l'effacer. Ne modifie pas les matériaux partagés.

**Preuve :** reproduis d'abord le bug avec un test qui échoue (voir `tests/test_iso_ponts.gd` et `tests/shot_pont_traversee.gd`), puis corrige. Fournis des captures avant/après à chaque extrémité.

## Bug 2 : le haut du corps est trop rigide pendant la marche
**Mesures sur `assets/heroes3d/chasseur.glb`, clip `Walk`** (écart de rotation par rapport à la première image) : thorax 6°, tête 0°, avant-bras 0°, bras 10° et 18°, cuisses 30°, tibias 38°. L'os `base` ne bouge pas. Les jambes marchent, mais le buste reste comme un bloc.

**Attendu :**
- Léger rebond et balancement du bassin (`base`), deux rebonds par cycle.
- Torsion du `thorax` opposée aux jambes et légère inclinaison vers l'avant.
- `tete` qui compense en partie pour garder le regard stable.
- Balancement des deux bras avec les coudes qui plient, en léger décalage. Le bras qui tient l'arme reste plus sobre.
- Cheveux et cape : ne les anime que si les os le permettent, sinon signale-le.
- Boucle sans à-coup, pieds qui ne glissent pas à toutes les vitesses du stick (`speed_scale` dans `set_moving`).

**Méthode :** modifie la génération dans `tools/anim_heros_blender.gd` (ou le script qui produit réellement chaque clip, à vérifier) plutôt que de retoucher les `.glb` à la main. Commence par le Chasseur et montre une courte vidéo avant/après **à la taille réelle à l'écran** : le héros est petit, donc les amplitudes doivent rester lisibles sans être caricaturales. Attends ma validation avant d'appliquer aux autres héros.

## Contraintes
- Pas de baisse de fluidité sur Android.
- Les animations de combat et les sauvegardes restent inchangées.
- Les tests de marche et de pont existants restent verts.
- Indique ce qui a été testé réellement et ce qui ne l'a pas été.
