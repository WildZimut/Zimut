# Combat Evolution — audit technique initial

> **DOCUMENT HISTORIQUE — base `main` `b6f2fea0`.** Ne pas utiliser ses verdicts CI « en cours »
> ni son état comme constats courants. La PR #576 est un acquis présent sur `zimut-2.0` ;
> `test_vfx_sorts` et `test_vfx_tactique` passent sur le head audité `8d763620`.
> Suivre [`mistral/ETAT_DES_LIEUX.md`](../mistral/ETAT_DES_LIEUX.md) et les issues #577–#579
> pour les mesures restantes. Toute nouvelle branche part de `origin/zimut-2.0` et toute PR cible
> `zimut-2.0`. Ne pas recréer les héros 3D ni copier la vidéo Dofus d'inspiration.

> Chantier prioritaire : améliorer la sensation, la lisibilité et la mise en scène des combats sans modifier les règles de gameplay.
> Base d'audit : `main`, commit `b6f2fea0f6943012166f7c166fe115434100afcf`.
> État : audit statique initial. Aucun test Godot ni test sur appareil n'est déclaré exécuté dans cette livraison.

## 1. Périmètre et garde-fous

- Godot 4.x / GDScript ; Android reste la plateforme prioritaire.
- Préserver les règles de combat, les sauvegardes, les données de sorts, les positions et les contrôles.
- Conserver les modes tactique 2D et Aventure isométrique 3D.
- Réutiliser les ressources existantes avant de créer de nouveaux assets.
- Toute nouvelle mise en scène doit pouvoir être réduite par les réglages graphiques et ne jamais masquer les cases, cibles ou télégraphies.

## 2. État existant confirmé par lecture du dépôt

### Effets de sorts

- `scripts/SpellVfx2D.gd` est le lecteur d'effets du plateau tactique 2D.
- `scripts/adventure_iso/IsoSpellVfx.gd` est le lecteur d'effets du combat isométrique.
- Les deux utilisent `assets/vfx_combat/` et le résolveur partagé `IsoSpellVfx.style_for(...)` pour sélectionner les familles par nom/type/classe.
- `docs/EFFETS_SORTS_TACTIQUES.md` décrit la reprise en tactique des familles utilisées en Aventure.
- Le test `tests/test_vfx_tactique.gd` vérifie les textures, plusieurs correspondances de sorts, la lecture des familles et la libération des sprites.
- Les effets de zone sont bornés à neuf cases dans les deux lecteurs (`MAX_CELLS = 9`) afin de préserver lisibilité et performances.
- En qualité Économie, certaines familles lourdes sont désactivées côté 2D.

### Feedback et présentation

- `GridManager.gd` instancie `SpellVfx2D`, orchestre `_play_cast`, expose `_hit_stop` et `_shake`.
- Le hit stop est déjà utilisé notamment sur les coups critiques ; il ne faut donc pas créer un doublon avant d'avoir cartographié les appels et leur temporalité.
- `CombatLook.gd` applique un étalonnage plein écran avec shader et est désactivé en qualité Économie, selon `test_combat_look.gd`.
- `IsoSpellVfx.gd` définit déjà des familles sonores via `STYLE_SFX`.
- Le dépôt comporte déjà des tests dédiés aux effets tactiques, aux effets isométriques, à la lisibilité, à l'intensité, aux boss et au rendu.

### Couverture des tests repérée

- `tests/test_vfx_tactique.gd`
- `tests/test_vfx_sorts.gd`
- `tests/test_spell_vfx.gd`
- `tests/test_spellfx.gd`
- `tests/test_combat_intensite.gd`
- `tests/test_iso_combat.gd`
- `tests/test_combat_look.gd`
- `tests/test_lisibilite_combat_v573.gd`
- `tests/test_boss_flow.gd`
- `tests/perf_boss.gd`

Cette liste est une première sélection, pas un relevé exhaustif de la suite CI.

## 3. Conclusions et points à vérifier

1. Il existe déjà un socle conséquent d'effets. La priorité n'est pas d'ajouter immédiatement des particules, mais de vérifier la couverture réelle, la qualité de synchronisation et la lisibilité en situation.
2. Les deux rendus partagent la sélection des familles et les textures, mais conservent des lecteurs et des implémentations d'animation distincts. Un pipeline événementiel commun n'est pas considéré comme existant à ce stade.
3. Le hit stop, les secousses, les sons et l'étalonnage sont déjà partiellement présents. Ils doivent être audités et harmonisés plutôt que remplacés.
4. Le test headless confirme des propriétés de scripts/ressources, mais ne prouve pas à lui seul la qualité visuelle, le timing ressenti ou les performances sur téléphone.
5. Le document `Evolution_base.md` marque encore la présentation des combats comme « À venir » ; il faut le mettre à jour seulement après des livraisons vérifiées.

## 4. Plan de travail proposé

### Lot A — Cartographie des sorts et des VFX
- Extraire le catalogue réel des sorts et leur famille résolue.
- Relever les familles sans texture, les replis génériques et les collisions de mots-clés.
- Comparer les résultats 2D/3D pour un échantillon représentatif puis pour tout le catalogue.
- Produire une matrice sort × famille × mode × qualité graphique.

### Lot B — Audit animation et synchronisation
- Tracer le flux complet d'un sort dans les deux modes : préparation, pose, lancement, trajectoire, impact, résultat et fin.
- Identifier les animations de lanceur/cible disponibles et les replis utilisés.
- Mesurer les attentes/tweens et détecter les désynchronisations entre dégâts, impact et son.
- Ne pas présumer que toutes les classes ou tous les monstres ont des poses dédiées.

### Lot C — Contrat commun de mise en scène
- Définir un contrat léger d'événements de présentation, sans déplacer les règles de combat hors de GameManager.
- Adapter progressivement les deux lecteurs existants ; aucune réécriture big-bang.
- Garantir que l'absence d'un lecteur ou d'un asset déclenche un repli sûr.

### Lot D — Combat démonstrateur Sylvestre
- Sélectionner des sorts représentatifs (projectile, contact, zone, soin, statut, poussée).
- Capturer les mêmes séquences en tactique 2D et en isométrique.
- Valider les impacts, la lisibilité des zones, les nombres, les sons et la durée totale.
- Prévoir une comparaison Économie / Équilibré / Élevé.

### Lot E — Boss et feedback avancé
- Auditer les phases et télégraphies déjà présentes avant extension.
- Ajouter des séquences seulement si elles renforcent l'anticipation tactique.
- Garder les fenêtres de réaction et les zones dangereuses clairement lisibles.

### Lot F — Validation Android
- Exécuter les tests Godot concernés et les workflows CI existants.
- Mesurer les scènes sur appareil Android réel, notamment le nombre d'effets simultanés et le coût de `CombatLook`.
- Ne déclarer les performances validées qu'avec des mesures sur appareil.

## 5. Critères d'acceptation des prochaines livraisons

- Aucun changement des dégâts, PA/PM, portée, ligne de vue, initiative ou sauvegardes.
- Parité de sélection des familles de sorts entre tactique et isométrique.
- Aucun asset manquant non traité silencieusement.
- Impact visuel synchronisé avec le résultat gameplay.
- Zones de danger, cibles et cases restent visibles.
- Repli propre en qualité Économie.
- Tests automatisés concernés réussis.
- Captures comparatives fournies ; validation Android explicitement séparée des tests headless.

## 6. Prochaine action

Terminer le Lot A et le Lot B par extraction des catalogues et lecture des points d'entrée réels (`GridManager._play_cast`, `IsoGridView` et les lecteurs VFX), puis proposer un premier changement de code limité et testable. Aucun nouveau système de pipeline ni asset supplémentaire ne doit être ajouté avant cette cartographie.

## 7. Cartographie quantitative corrigée

La première version de cet audit citait à tort `data/sorts.csv`. La source correcte et actuelle est `prototype/zimut/data/sorts.txt`. Les anciens chiffres (146 sorts / 7 classes) sont obsolètes et ne doivent plus être utilisés.

La vérification statique du catalogue actuel donne 522 sorts héros répartis sur 12 classes. Elle a aussi relié les tables de progression, voies, classes avancées, icônes, styles de jeu, sorts d'invocations et traductions anglaises.

Le détail des volumes, des responsabilités de chaque fichier, de la sélection VFX, des profils de qualité et de la couverture CI est maintenant documenté dans **`docs/COMBAT_VFX_CATALOGUE.md`**.

### Conclusions immédiates

- Tous les noms de sorts héros de `sorts.txt` ont une entrée dans `spell_icons.txt`.
- `sorts_styles.txt` contient des corrections d'étiquettes de styles de jeu, pas les familles VFX ; les étiquettes sont calculées par `Styles.gd` via `Combat.parse()`.
- `sorts_invocations.txt` décrit les capacités des invocations, distinctes des 25 sorts héros de type Invocation.
- Les lecteurs 2D et isométrique partagent le résolveur et les images. La parité du profil Économie a été corrigée dans la PR #576 : les deux lecteurs désactivent les mêmes cinq familles lourdes et laissent le repli générique prendre le relais.
- Le test VFX tactique et le test d'animations isométriques `test_vfx_sorts.gd` sont maintenant inscrits dans la CI. Ce dernier analyse le catalogue avec `Combat.parse()`, la classe du lanceur et des contextes de distance autorisés.

Cette cartographie initiale reste en partie statique. Les verdicts CI cités dans ce rapport sont
historiques. Sur le head `8d763620`, `test_vfx_sorts` et `test_vfx_tactique` ont été rejoués
localement avec zéro échec ; le suivi courant et les mesures restant à faire sont dans
[`mistral/ETAT_DES_LIEUX.md`](../mistral/ETAT_DES_LIEUX.md).
