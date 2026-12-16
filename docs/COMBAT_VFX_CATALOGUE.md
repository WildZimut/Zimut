# Combat Evolution — cartographie des données et des VFX

> Audit statique du dépôt `WildZimut/Zimut`, branche `main`, base `b6f2fea0f6943012166f7c166fe115434100afcf`.
> Source de vérité des sorts héros : `prototype/zimut/data/sorts.txt` (et non `sorts.csv`).
> Aucun test Godot, rendu temps réel ou essai Android n'est déclaré exécuté dans ce document.

## 1. Sources de données et responsabilités

| Fichier | Responsabilité constatée |
|---|---|
| `data/sorts.txt` | Catalogue principal des sorts héros : coûts, portée, effet, niveau requis, type et valeurs numériques. |
| `data/progression_sorts.txt` | Table de progression lisible/générée : niveaux et noms des sorts débloqués. |
| `data/sorts_styles.txt` | Corrections manuelles des étiquettes de styles de jeu ; ce n'est pas une table de familles VFX. |
| `data/spell_icons.txt` | Correspondance nom de sort → identifiant d'icône. |
| `data/sorts_invocations.txt` | Capacités des créatures invoquées et capacités génériques de l'Invocateur ; distinctes des sorts héros qui invoquent. |
| `data/voies.txt` | Deux voies de spécialisation par classe. |
| `data/voies_talents.txt` | Sept rangs par voie, avec bonus de caractéristiques et, pour certains rangs, variantes de sorts. |
| `data/classes_avancees.txt` | Définitions des spécialisations avancées et leurs trois sorts associés. |
| `data/classes_avancees_rangs.txt` | Cinq rangs par classe avancée, avec bonus et variantes de sorts. |
| `data/i18n/en.txt` | Traductions anglaises explicites des libellés, noms et textes présents dans le dictionnaire. |

### Point important sur la progression runtime

`ProgressionManager._load_spell_levels()` lit directement `data/sorts.txt` et construit les niveaux de déblocage depuis la colonne `Niveau_requis`. `spells_of()` et `spells_unlocked_between()` utilisent cette table en mémoire. La lecture de code actuelle ne montre pas `progression_sorts.txt` comme source runtime de ces déblocages.

En conséquence, une différence entre `sorts.txt` et `progression_sorts.txt` doit être traitée comme un écart de cohérence documentaire/génération à examiner, pas automatiquement comme un sort inaccessible en jeu.

## 2. Volumétrie vérifiée

### Catalogue héros

`sorts.txt` contient **522 entrées**, sur 12 classes, avec 17 colonnes et sans doublon de clé classe/nom détecté.

| Classe | Sorts |
|---|---:|
| Tank | 45 |
| Assassin | 41 |
| Chasseur | 46 |
| Mage | 41 |
| Druide | 42 |
| Heal | 43 |
| Invocateur | 44 |
| Sylvain | 42 |
| Géomancien | 43 |
| Artificier | 46 |
| Champion | 44 |
| Magnétiseur | 45 |
| **Total** | **522** |

| Type déclaré dans `sorts.txt` | Entrées |
|---|---:|
| Attaque | 279 |
| Buff | 129 |
| Soin | 63 |
| Debuff | 26 |
| Invocation | 25 |
| **Total** | **522** |

Le type déclaré n'est pas à lui seul le type d'événement utilisé par le lecteur VFX : `Combat.parse()` déduit le `kind` effectif à partir de la classe, du nom et du texte d'effet. Un sort déclaré Buff peut par exemple devenir un événement de type glyphe, téléportation ou mécanisme selon son effet.

### Progression, voies et spécialisations avancées

- `progression_sorts.txt` : 351 lignes de progression, contenant 380 références classe/nom distinctes.
- `voies.txt` : 24 définitions, soit deux voies par classe.
- `voies_talents.txt` : 168 rangs (7 × 2 × 12 classes), dont 48 portent une variante de sort et 120 ne portent que des bonus.
- `classes_avancees.txt` : 48 spécialisations avancées (4 par classe), chacune déclarant trois sorts, soit 144 associations classe/sort.
- `classes_avancees_rangs.txt` : 240 rangs (5 × 48), dont 144 portent une variante de sort et 96 ne portent que des bonus.

Les rangs sont bien pris en compte par `Voies.gd` : les variantes `mult`, `po` et `pa` sont agrégées par nom de sort, puis appliquées aux sorts avant leur analyse par `Combat.parse()`. Les bonus de voies et de classes avancées ne doivent donc pas être confondus avec de nouveaux sorts.

L'écart entre le catalogue héros et les 380 références de `progression_sorts.txt` comprend les sorts associés aux classes avancées. Trois sorts ajoutés au catalogue des glyphes de soutien V489 — `Glyphe de ralliement` (Tank), `Cercle de sève` (Heal) et `Cercle d'élan` (Invocateur) — n'ont pas de ligne dans cette table. Le code runtime consulté lit toutefois leurs niveaux dans `sorts.txt`; il reste à décider si le fichier de progression doit être régénéré ou complété pour rester cohérent.

### Styles de jeu, icônes et traductions

- `styles.txt` : 36 styles, soit trois par classe.
- `sorts_styles.txt` : 6 corrections manuelles, toutes pour l'Artificier. `Styles.gd` calcule d'abord les étiquettes à partir de `Combat.parse()`, puis applique ces ajouts/retraits. L'absence de ligne dans ce fichier ne signifie donc pas l'absence d'étiquettes.
- `spell_icons.txt` : 629 lignes et 629 noms distincts. Chaque nom de sort héros de `sorts.txt` dispose d'une entrée d'icône. Les 110 noms supplémentaires ne sont pas des sorts héros absents : le fichier couvre aussi d'autres capacités, notamment des capacités d'invocations et d'ennemis.
- `i18n/en.txt` : 365 des 522 lignes de sorts ont un nom correspondant exactement à une entrée anglaise ; 157 noms ne disposent pas d'une correspondance exacte dans ce dictionnaire. Le fichier prévoit un repli sur le français pour les chaînes non traduites : ce constat est une mesure de couverture, pas à lui seul une anomalie d'affichage.

### Sorts des invocations

`sorts_invocations.txt` contient 40 lignes :

- 4 capacités pour chacun des six profils d'invocation listés (Golem de Pierre, Loup Spectral, Requin des Marées, Élémentaire de Cristal, Ombre, Esprit de la Forêt) ;
- 16 capacités génériques de l'Invocateur.

Ces 40 lignes ne doivent pas être ajoutées aux 522 sorts héros. Elles ne sont pas non plus équivalentes aux 25 lignes de type Invocation de `sorts.txt`, qui décrivent les actions des héros servant à invoquer ou poser une entité.

## 3. Sélection des familles VFX

Les deux lecteurs utilisent `IsoSpellVfx.style_for()` :

- tactique 2D : `GridManager._play_cast()` appelle le résolveur partagé, puis `SpellVfx2D.supports()` ;
- aventure isométrique : `IsoGridView._play_cast()` appelle le même résolveur et vérifie l'image via `IsoSpellVfx._probe()`.

Les paramètres réels sont le nom, le `kind` et le `dtype` issus de l'événement de combat, le booléen `ranged` et la classe du lanceur. Dans `GameManager.gd`, `ranged` est calculé à partir de la distance réelle lanceur/cible (Manhattan > 1), pas simplement à partir de la portée maximale inscrite dans le fichier. Un sort autorisant plusieurs distances peut donc choisir une famille différente selon la case ciblée.

Le résolveur est ordonné : la première famille dont un mot-clé correspond gagne. Il applique ensuite des règles de classe aux tirs génériques : Chasseur et Artificier conservent la flèche, Assassin reçoit la dague (ou la lame pour « Danse »), les classes de lanceurs de sorts reçoivent l'orbe, et les autres classes peuvent retomber sur le coup de lame.

Les replis intentionnels comprennent notamment :
- soin → `heal` ;
- certains buffs de protection → `bubble`, certains cris/rages → `banner` ;
- attaque magique à distance sans mot-clé plus spécifique → `orb` ;
- attaque physique sans mot-clé spécifique → `slash` au contact ou `arrow` à distance, avec adaptation par classe ;
- invocation et certains buffs sans mot-clé → famille vide, donc effet générique du lecteur.

Un style vide n'est pas automatiquement un défaut : il faut le juger avec le `kind` réellement parsé et l'effet générique effectivement joué.

## 4. Images et profils de qualité

- `assets/vfx_combat/` contient 79 PNG.
- Le résolveur définit 29 familles de style. `_probe()` pointe vers 28 noms de texture distincts, car `explosion` et `quake` partagent actuellement `explosion_feu.png`.
- Les 28 textures pointées par `_probe()` existent dans le répertoire.
- Les deux lecteurs bornent les grandes zones à `MAX_CELLS = 9`.

**Écart de qualité à traiter :** `SpellVfx2D.play()` refuse cinq familles en qualité Économie : `meteor`, `quake`, `hammer`, `tornado`, `explosion`. Le lecteur isométrique `IsoSpellVfx.play()` ne contient pas de contrôle équivalent via `GfxQuality.low()`. Il utilise `BIG_STYLES` pour assombrir la scène, avec une liste différente : `meteor`, `quake`, `hammer`, `holy`, `angel`, `plant`, `explosion`, `lightning`, `rock`.

La parité des familles et des textures est donc meilleure que la parité des profils de qualité. Il faut décider explicitement si le profil Économie doit aussi limiter les effets isométriques, puis tester le coût réel sur Android avant de fixer les listes.

## 5. Couverture des tests constatée

- `tests/test_vfx_tactique.gd` est enregistré dans `tests/ci/test_vfx_tactique.ci` et donc dans la boucle headless du workflow. Il vérifie les textures, 16 correspondances de noms/classe et le déroulement complet d'un échantillon de 12 animations 2D. Il ne parcourt pas les 522 sorts.
- `tests/test_vfx_sorts.gd` n'a pas de marqueur `.ci` correspondant et n'est pas dans la liste fixe du workflow actuel. Il couvre un échantillon manuel d'animations isométriques, mais sa boucle de couverture lit les colonnes du fichier sans passer la classe à `style_for()`, n'utilise pas le `kind`/`dtype` réel de `Combat.parse()`, et déduit `ranged` de la portée maximale. Son résultat de couverture ne représente donc pas la sélection runtime réelle du catalogue.
- Une assertion de ce test contient `... or true` et ne peut pas échouer ; elle ne protège rien dans son état actuel.
- Le marqueur CI VFX trouvé est celui de `test_vfx_tactique`. Aucun marqueur `test_vfx_sorts.ci` ni `test_iso_combat.ci` n'a été trouvé dans le répertoire `tests/ci`.

## 6. Synchronisation animation / impact / dégâts

Le flux observé est séquentiel :

1. `GameManager` émet un événement `cast` avec le lanceur, le sort, le type parsé, la distance réelle et les cases touchées.
2. Les files d'événements des lecteurs attendent la fin de `_play_cast()` avant de traiter l'événement suivant.
3. En isométrique, `IsoGridView._play_cast()` attend la préparation/pose, puis `IsoSpellVfx.play()` si une famille est jouée ; le lecteur annonce explicitement que les dégâts s'affichent ensuite.
4. En tactique, `GridManager._play_cast()` attend l'impact de la pose, puis l'effet VFX ou le repli générique.
5. Les événements de dégâts et leurs réactions sont traités ensuite dans la file.

La structure évite en principe que l'événement de dégâts dépasse le cast encore en cours. Les durées et l'impression de synchronisation restent à mesurer en jeu : un ordre séquentiel correct ne prouve pas que le frame d'impact du geste, le son et le résultat visuel coïncident parfaitement.

## 7. Suite proposée

1. Ajouter un test Godot de catalogue qui construit chaque sort, appelle réellement `Combat.parse()`, puis `IsoSpellVfx.style_for()` avec la classe et des contextes de distance valides. Vérifier les textures et les replis des deux lecteurs.
2. Enregistrer ce test dans `tests/ci` afin qu'il soit exécuté par le workflow headless.
3. Corriger la parité du profil Économie entre 2D et isométrique, si le comportement attendu est bien le même.
4. Produire ensuite un échantillon de combat démonstrateur Sylvestre couvrant contact, projectile, zone, glyphe, soin, altération, invocation et poussée.
5. Capturer et mesurer le même scénario en 2D et en isométrique, puis sur Android.

Aucun changement des règles de dégâts, PA/PM, portée, ligne de vue, initiative ou sauvegardes n'est requis pour ces étapes.
