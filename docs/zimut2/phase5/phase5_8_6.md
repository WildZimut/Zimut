# Phase 5.8.6 — Transitions et caméra : interruption, salve, K.O., caméra désactivée

Sous-phase 5.8.6 de la charte [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../mistral/REFERENCE_QUALITE_VISUELLE.md)
et de [`mistral/PHASE_05.md`](../../mistral/PHASE_05.md) : étendre le harnais de chronologie (#645)
aux cas de transition, **sans toucher aux modèles gelés, aux règles ni à l'équilibrage**.

## Méthode

- Nouveau harnais : `prototype/zimut/tests/trace_transitions.gd` — plateau réel (Tactique 2D ou ISO,
  graine fixe `20261222`, vitesse normale, jeu **non automatique**) dans lequel les événements sont
  injectés dans la file du lecteur par le même chemin `_on_fx` que les émissions de GameManager.
  Trois cas scriptés par mode :
  - **S1 salve multi-cible** : un cast puis deux `damage` du même attaquant (chaîne `_salvo_next`) ;
  - **S2 interruption** : mort d'un lanceur puis cast émis depuis ce lanceur sans vue ; puis cast
    suivi immédiatement de la mort du lanceur puis d'un second cast (ordre de la file) ;
  - **S3 K.O.** : `damage` fatal (`pv_after ≤ 0`) suivi de la mort, puis un soin pour prouver que
    la file continue de se lire sans blocage ni animation orpheline.
  ```bash
  cd prototype/zimut
  godot --headless --path . -s tests/trace_transitions.gd -- --trace-combat -- 2d
  godot --headless --path . -s tests/trace_transitions.gd -- --trace-combat -- iso
  ```
- Vérificateur étendu : `tests/chronologie_verifie.py` gagne un mode
  `--comparer reference.log variante.log` qui compare les durées médianes par (mode, événement) et
  échoue si une durée **logique** (cast, damage, heal, status) varie de plus de 30 %.
- **Caméra désactivée** : chaque cas est rejoué avec `GameSettings.spell_camera = false`
  (argument `sans-camera`) et comparé à la référence.
- Smoke test CI : sans argument de mode, le harnais enchaîne 2D puis ISO sans trace
  (~20 s, inscrit via `tests/ci/trace_transitions.ci`).

## Résultats (4 journaux, invariants I1–I4 : OK sur tous)

### S1 — salve multi-cible

- **2D** : la salve se lit en chaîne (`_salvo_next`, `GridManager.gd:1819`) : écart nul entre les
  deux dégâts, le premier est raccourci (~56 ms au lieu de ~200 ms) pour enchaîner à 60 ms.
- **ISO** : pas d'équivalent `_salvo_next` — chaque dégât garde son attente fixe (~0,18 s,
  `IsoGridView.gd` fin de `_play_damage`), écart entre dégâts ~1 ms. Le rythme d'un sort de zone
  diffère donc entre les deux plateaux (plus lent, mais séquentiel et lisible, en ISO).
  Différence **documentée, non corrigée** : tout alignement du rythme ISO relèverait d'une décision
  de mise en scène (5.8.2/5.8.3), pas d'un correctif de synchronisation.

### S2 — interruption d'un sort en cours

- Un cast d'un lanceur **déjà mort** (vue supprimée) trace `missing_caster_view`, se termine
  immédiatement et ne bloque pas la file (2D) ; l'invariant I1 reste vérifié.
- Cast suivi immédiatement de la mort du lanceur : le cast se joue **entièrement** avant la mort
  (file `await _play`), aucun événement n'est coupé ni dupliqué.
- **Écart 2D/ISO** : en ISO, la vue du vaincu subsiste ~1,1 s pendant la dissolution
  (`_play_death` ne retire la vue qu'à la fin du tween) ; un cast émis dans cette fenêtre
  s'anime encore sur le corps mourant (pas de `missing_caster_view`). Cosmétique et sans effet sur
  les règles — GameManager n'émet jamais de cast d'une entité morte — mais à connaître si un futur
  mécanisme d'interruption réelle est envisagé.

### S3 — K.O.

- Dégât fatal puis mort : séquence respectée sur les deux plateaux ; en ISO, le coup fatal passe
  par `_fatal_blow` (arrêt sur image, assombrissement, « K.O. ») **dans** l'événement damage, la
  mort enchaîne ensuite (écart médian ~14 ms). Le soin suivant se lit normalement : ni blocage ni
  animation orpheline après un K.O.

### Caméra désactivée (`spell_camera = false`)

| Mode | Événement | caméra on | caméra off | écart |
|---|---|---:|---:|---:|
| 2D | cast | 611 ms | 612 ms | +0 % |
| 2D | damage | 199 ms | 204 ms | +2 % |
| 2D | heal | 151 ms | 154 ms | +1 % |
| iso | cast | 623 ms | 624 ms | +0 % |
| iso | damage | 168 ms | 177 ms | +5 % |
| iso | heal | 303 ms | 303 ms | +0 % |

Les durées logiques sont **inchangées** : les mouvements de caméra (`_frame_spell` 2D,
`cam_action`/`cam_punch` ISO) sont des tweens non bloquants, jamais attendus par la file. Désactiver
la caméra de sort ne modifie ni la chronologie ni le tour de jeu — confirmé par `--comparer`
(seuil 30 %, aucun dépassement ; seul `turn` varie de +10 %, événement non logique de quelques ms).

## Limites

- L'interruption testée est celle que le moteur permet aujourd'hui (événements déjà en file) :
  il n'existe pas d'interruption d'un événement **en cours de lecture**, la file étant strictement
  séquentielle — c'est précisément ce que confirme I1.
- Les cas sont mesurés en headless desktop ; aucune validation Android ici (5.8.8).

## Livrables

- `prototype/zimut/tests/trace_transitions.gd` + `tests/ci/trace_transitions.ci` (smoke 2D+ISO) ;
- `prototype/zimut/tests/chronologie_verifie.py` : mode `--comparer` (rétrocompatible, les modes
  d'invocation #645 sont inchangés) ;
- aucun fichier de rendu, de règle, d'équilibrage ni d'asset modifié.
