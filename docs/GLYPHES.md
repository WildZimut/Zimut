# Glyphes : soutien, dégâts et glyphes ennemis

Un glyphe est une zone posée au sol (`GameManager.glyphs`) qui agit sur chaque créature qui s'y trouve,
une fois par tour et par créature (`_glyph_apply`, appelé par `_glyph_tick` au début du tour et à la pose).

Un sort devient un glyphe quand sa colonne `Effet` commence par :

```
Trace un glyphe (3x3|croix; N tours) : alliés <effets> | ennemis <effets>
```

`3x3` donne un carré de 3 de côté, `croix` une croix de bras 1 (5 cases, soit un losange 1). Un lanceur
ne peut avoir que `GLYPH_MAX_PER_CASTER` (2) glyphes actifs ; le plus ancien s'efface.

## Vocabulaire reconnu (V488)

Chaque segment `alliés …` / `ennemis …` accepte ces formulations, cumulables avec `+` :

| Écriture | Effet posé | Statut |
|---|---|---|
| `N dégâts` / `N dégâts magiques` | dégâts immédiats à l'entrée dans la zone | — |
| `N dégâts/tour (T tours)` | altération sur la durée (`brûle` → brûlure, `saigne` → saignement, sinon poison) | `burn` / `bleed` / `poison` |
| `soigne N` | soin immédiat | — |
| `régénération N (T tours)` | soigne N au début de chaque tour | `regen` |
| `purifie` | retire toutes les altérations négatives de l'allié | — |
| `+N PM (T tours)` / `+N PA (T tours)` | mobilité / action supplémentaires | `pm_up` / `pa_up` |
| `+N% défense` / `+N% résistance` / `+N% dégâts` | bonus de défense, de résistance magique, de dégâts | `def_up` / `mres_up` / `dmg_up` |
| `critique garanti` | le prochain coup porte un critique | `mark` |
| `invisible (T tours)` | invisible | `invisible` |
| `ralentis N pm (T tours)` | déplacement réduit | `slow` |
| `immobilisés` | ne peut plus se déplacer | `root` |
| `-N% dégâts (T tours)` | frappe moins fort | `weaken` |
| `-N% défense (T tours)` | **nouveau** : défense entamée de N % (plafond −60 %) | `def_down` |

`Défense −` entre dans `Combat.calc_damage` avant le calcul de résistance : la cible encaisse donc
davantage, physiquement comme magiquement, et l'aperçu de dégâts le montre.

## Roster des héros

| Classe | Sort | Zone | Alliés | Ennemis |
|---|---|---|---|---|
| Tank | Glyphe de ralliement **V489** | 3x3 | +20 % défense et +20 % résistance | — |
| Chasseur | Glyphe d'entrave | croix | — | ralentis 2 PM |
| Chasseur | Glyphe de flammes | 3x3 | — | 25 dégâts + brûlure 20 |
| Chasseur | Glyphe de capture | 3x3 | — | 45 dégâts + immobilisés |
| Assassin | Glyphe de venin | croix | — | poison 25 |
| Assassin | Glyphe d'ombre | croix | invisibles | — |
| Mage | — (aucun glyphe) | | | |
| Heal | Cercle de sève **V489** | 3x3 | régénération 14 + purifie | — |
| Invocateur | Cercle d'élan **V489** | croix | +2 PM | — |
| Druide | — (aucun glyphe) | | | |
| Géomancien | Glyphe de grès **révisé** | 3x3 | +25 % résistance | — |
| Géomancien | Glyphe de roche | 3x3 | +15 % défense | ralentis 1 PM |
| Géomancien | Glyphe sismique **révisé** | 3x3 | — | 30 dégâts magiques + Défense −25 % |
| Géomancien | Glyphe de fer | croix | +25 % dégâts | — |
| Géomancien | Rune de pierre | 3x3 | +25 % défense et soigne 10 | — |
| Géomancien | Sables mouvants | 3x3 | — | ralentis 2 PM + −20 % dégâts |
| Artificier | Glyphe de surcharge | croix | +25 % dégâts | 22 dégâts |
| Sylvain | Bosquet | 3x3 | soigne 15 | immobilisés |
| Sylvain | Jardin mortel | 3x3 | — | 40 dégâts + poison 20 |

Deux sorts ont été revus parce qu'ils doublonnaient (même signature d'effet qu'un sort de la même classe,
cf. `tests/test_sorts_distincts.gd`) :

- `Glyphe de grès` donnait +25 % défense, exactement ce que `Glyphe de roche` et `Rune de pierre` font
  déjà mieux : il porte désormais la résistance magique, qui manquait.
- `Glyphe sismique` ralentissait, comme `Glyphe d'entrave`, `Glyphe de roche` et `Sables mouvants` :
  il apporte maintenant `Défense −`, le debuff qui manquait à la famille.

## Glyphes ennemis (V490)

Les monstres utilisent le même mécanisme ; leurs glyphes agissent sur les héros (`ennemis` vu du lanceur).

| Monstre | Sort | Zone | Effet sur les héros |
|---|---|---|---|
| Gobelin | Totem de venin | croix | poison (≈ 0,75 × force par tour, 2 tours) |
| Squelette | Cercle de mort | 3x3 | dégâts magiques + Défense −25 % |
| Boss Dragonnet | Glyphe de cendres | 3x3 | dégâts + brûlure |
| Liche des Brumes (boss) | Glyphe de brume | croix | ralentis 2 PM + −20 % dégâts |

L'IA les joue déjà via `TurnManager._score_cast` (branche `"glyph"`) : elle compte les dégâts, les
altérations, les bonus alliés — et depuis la V488 les soins, la régénération et la purge (`cure`) d'un
glyphe de soutien. Un glyphe n'est tenté que si son intérêt dépasse le seuil (20 points).

## Ajouter un glyphe

1. Une ligne dans `data/sorts.txt` : `Classe,Nom,PA,PM,Portée,"Trace un glyphe (3x3; 3 tours) : alliés … | ennemis …",Niveau,Type,…`
   (pas de virgule ni de `|` dans un segment au-delà du séparateur de camps).
2. Une ligne dans `data/spell_icons.txt` avec un id d'icône **libre pour cette classe**
   (`tests/test_spell_icons_unique.gd` refuse un doublon).
3. Le test `tests/test_glyphes_soutien.gd` (inscrit en CI) vérifie le parsing et l'effet en combat.
