# Phase 5 — A11 : tests d'intégrité parseur / infobulle / colonnes

Anomalie **A11** de [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md) : « ajouter les
tests parseur/infobulle/colonnes avant toute édition massive » des données de sorts. **PR de tests
uniquement** — aucune donnée, règle ni asset modifié ; l'édition massive des données reste à faire
après ce filet de régression, sur décision.

## Chaîne d'autorité verrouillée par `tests/test_integrite_sorts.gd`

Le combat **et** l'infobulle dérivent du même parseur `Combat.parse()` ; le test verrouille ses
sources et l'infobulle, afin qu'aucune édition massive des données ne puisse modifier silencieusement
les valeurs en jeu ou affichées :

1. **Texte d'effet = autorité** : pour les 270 sorts à dégâts directs du texte et les 50 sorts à
   DoT (« N dégâts/tour », durée « (N tours) »), la valeur parsée égale exactement le texte
   (hors glyphes → `glyph_foes`, pièges → `trap`, dégâts adjacents → `adj_dmg`, invocations
   attaquantes — cases couvertes chacune).
2. **Repli colonnes** : une attaque **sans** nombre dans le texte lit `Degats_physiques` /
   `Degats_magiques` (le repli ne se déclenche pour **aucun** sort du catalogue actuel — le texte
   porte toujours le nombre ; utile à savoir avant édition).
3. **Soins : colonne d'abord** — pour les 42 soins, `Soins` prime sur le texte quand renseignée ;
   à l'inverse des dégâts. Inversion de priorité documentée et verrouillée par test.
4. **Infobulle** : `Combat.describe()` conforme au parse sur les **522 sorts** — description non
   vide, aucun crochet `[...]` brut non traduit, lignes « Repousse de N » et « Portée minimale »
   conformes au parse.
5. **Progression de niveau** : jamais décroissante entre niveau 1 et 5 (+6 %/niveau composé).

## Divergences colonnes/texte consignées (informatif, `user://integrite_sorts_colonnes.csv`)

| Classe | Sort | Champ | Texte (autorité) | Colonne (non lue pour ce champ) |
|---|---|---|---:|---:|
| Assassin | Poison | dot | 49 | 88 |
| Assassin | Éviscération | dot | 30 | 88 |
| Sylvain | Poison de ronce | dot | 33 | 60 |
| Artificier | Glyphe de surcharge | direct | 22 | 25 |

Le cas historique A11 (Poison 88) est confirmé : la colonne `Debuff_*` n'est **pas lue** pour les
DoT (le texte fait autorité) — ces colonnes sont obsolètes pour ces champs. Toute édition massive
devra d'abord décider si ces colonnes sont mises à jour, ignorées ou purgées ; le test consigne les
divergences sans les corriger.

## Exécution et CI

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_integrite_sorts.gd   # 7 vérifications, ~10 s
```

Inscrit en CI (`tests/ci/test_integrite_sorts.ci`), ~10 s — conforme au budget de 60 s.

## Limites

- Le test verrouille le comportement **actuel** : il ne juge pas si la priorité « colonne d'abord »
  des soins ou l'obsolescence des colonnes `Debuff_*`/`Buff_*` est le bon design — ce sont des
  décisions d'édition de données (à associer à A10 pour les invocations).
- Les colonnes `Buff_*`/`Resistance_*` ne sont pas lues par le parseur (aucun repli) : non testées
  au-delà de la consignation.
