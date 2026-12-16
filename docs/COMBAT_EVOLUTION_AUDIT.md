# Combat Evolution — audit technique initial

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

## 7. Première cartographie quantitative du catalogue

Lecture de `data/sorts.csv` au commit de base audité :

- 146 entrées de sorts au total.
- 7 classes représentées : Tank (21), Assassin (21), Chasseur (20), Mage (21), Support (21), Heal (20), Invocateur (22).
- Répartition par type déclaré : Attaque (47), Soin (41), Buff (35), Debuff (17), Invocation (6).
- Le catalogue d'invocations est séparé dans `data/sorts_invocations.csv` ; il devra être inclus dans l'audit visuel complet.
- Le répertoire `assets/vfx_combat/` contient 79 PNG au commit audité. Ce nombre inclut les images de familles et variantes ; ce n'est pas un nombre de sorts couverts.
- Les lecteurs 2D et isométrique contiennent chacun une sélection de 29 familles (avec des chemins de repli différents). La présence de 79 images ne signifie donc pas que chaque sort possède une animation dédiée.

### Conséquence pour la suite
La matrice ne doit pas compter uniquement les familles. Elle doit relier chaque entrée réelle du CSV à : classe, nom, type, effet parsé, famille choisie par `style_for`, texture réellement résolue, mode 2D/iso, comportement en qualité Économie et repli utilisé. Les sorts de soutien, d'invocation et les effets sans mot-clé doivent être explicitement audités : un style vide peut être intentionnel et ne doit pas être automatiquement considéré comme un défaut.
