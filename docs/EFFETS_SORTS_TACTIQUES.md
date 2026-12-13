# Effets de sorts du combat tactique (V506)

Le combat tactique (plateau 2D, `scenes/Main.tscn` → `GridManager`) avait ses effets dessinés par
code (`SpellFx` : projectiles, éclats, runes, colonnes). Le combat d'Aventure (`scenes/IsoCombat.tscn`
→ `IsoGridView`) avait en plus les **effets dessinés** de `IsoSpellVfx` : rocher qui tombe, météore,
explosion, séisme, éclairs, plante carnivore, ronces, cristaux, glace, bouclier lancé, flèches, coup
de lame, poison, feuilles, ombre, rayon sacré, vague, soin, bulle, glyphe, marteau, tornade, dague,
orbe, ange, obus, onde de choc, piège, bannière.

Depuis la V506, le plateau tactique joue **les mêmes familles d'effet** avec **les mêmes images**
(`assets/vfx_combat`), grâce à `scripts/SpellVfx2D.gd`.

## Comment un sort choisit son effet

Rien n'est écrit dans les données : `IsoSpellVfx.style_for(nom du sort, genre, type, à distance,
classe)` range le sort dans une famille par mots-clés (« météore », « glace », « ronce », « tir »…).
Le combat tactique appelle **la même fonction**, donc un sort a le même effet dans les deux modes.

`GridManager._play_cast` :

| Cas | Avant | Maintenant |
|---|---|---|
| Sort à distance (attaque) | projectile dessiné par code | l'effet de la famille part de la main du lanceur et frappe la cible ; le projectile par code reste le repli (famille inconnue, qualité « Économie » pour les grosses familles) |
| Attaque au contact | arc dessiné par code | l'effet de la famille au point d'impact (coup de lame, dague, ronces…) |
| Soin / soutien | étincelle qui rejoint l'allié | idem, puis l'effet de la famille sur la zone soignée |

La voix des sorts n'y perd rien : charge du lanceur, rune sous ses pieds, pose d'incantation et
secousses d'écran sont conservées, l'effet de famille venant à la place du projectile générique.

## Réglages

- `SpellVfx2D.HEAVY` : familles gourmandes (météore, séisme, marteau, tornade, explosion) non jouées
  en qualité « Économie » ; les autres familles y perdent seulement des éclats.
- Une zone n'anime que `MAX_CELLS` = 9 cases (le centre compris) pour rester lisible et tenir sur
  mobile ; `Effets simultanés` reste borné par `_fx_ok` côté plateau.
- Les effets se libèrent d'eux-mêmes (tween + `queue_free`), aucun nœud ne survit à son animation.

## Tests

`tests/test_vfx_tactique.gd` (inscrit en CI par `tests/ci/test_vfx_tactique.ci`) vérifie :

- la présence des images de chaque famille ;
- que la famille choisie pour une quinzaine de sorts réels est bien prise en charge en 2D ;
- que les 29 familles se jouent sans erreur sur un nœud nu et que leurs sprites se libèrent ;
- que le plateau tactique expose les effets (`_fx_cells`) et son emplacement d'effets (`vfx`).

Le test charge les scripts dans `_boot` : nommer une classe globale (`SpellVfx2D`, `GridManager`)
dans un test `-s` la ferait compiler avant l'enregistrement des autoloads qu'elle lit.
