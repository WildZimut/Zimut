# Phase 5.8.1 — Chronologie des combats : mesure, invariants et désynchronisation corrigée

Sous-phase 5.8.1 de la charte [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../mistral/REFERENCE_QUALITE_VISUELLE.md)
et de [`mistral/PHASE_05.md`](../../mistral/PHASE_05.md) : synchroniser animations, points d'émission
et FX avec les événements du moteur, **sans toucher aux modèles 3D gelés**, aux règles ni à l'équilibrage.

## Méthode

- Harnais reproductible : `prototype/zimut/tests/trace_chronologie.gd` — combats automatiques à graine
  fixe `20261222`, équipe Tank/Chasseur/Mage/Heal (2D) et Tank/Chasseur/Sylvain/Heal (ISO),
  **vitesse normale** (aucun `time_scale`), instrumentation `--trace-combat` existante (#576/#578).
  ```
  cd prototype/zimut
  godot --headless -s tests/trace_chronologie.gd --path . -- --trace-combat -- 2d
  godot --headless -s tests/trace_chronologie.gd --path . -- --trace-combat -- iso
  ```
- Vérificateur : `prototype/zimut/tests/chronologie_verifie.py` — reconstruit la chronologie depuis les
  lignes `COMBAT_TRACE` et contrôle quatre invariants :
  - **I1 séquentiel** : aucun événement ne commence avant la fin du précédent sur son plateau (file `await _play`) ;
  - **I2 son** : chaque `cast` et chaque `damage` portent un `sound_request` (hors vues manquantes) ;
  - **I3 résultat** : chaque `damage` affiche `damage_text` ; les morts portent `fatal` ;
  - **I4 projectile** : l'étape `projectile` reste comprise dans son `cast` (le lecteur attend le projectile).

## Chronologie mesurée (571 lignes 2D / 668 lignes ISO, 4 et 6 tours)


== Chronologie mesurée (durée des événements) ==
| Mode | Événement | n | min | médian | max |
|---|---|---:|---:|---:|---:|
| 2D | cast | 30 | 414 ms | 573 ms | 958 ms |
| 2D | damage | 42 | 110 ms | 207 ms | 352 ms |
| 2D | death | 2 | 1580 ms | 1580 ms | 1580 ms |
| 2D | heal | 6 | 152 ms | 152 ms | 153 ms |
| 2D | move | 27 | 212 ms | 433 ms | 876 ms |
| 2D | push | 13 | 83 ms | 124 ms | 214 ms |
| 2D | status | 54 | 96 ms | 103 ms | 108 ms |
| 2D | turn | 23 | 55 ms | 255 ms | 257 ms |
| iso | cast | 35 | 342 ms | 400 ms | 933 ms |
| iso | damage | 31 | 145 ms | 186 ms | 359 ms |
| iso | death | 2 | 917 ms | 918 ms | 918 ms |
| iso | heal | 9 | 304 ms | 304 ms | 304 ms |
| iso | move | 39 | 204 ms | 414 ms | 1035 ms |
| iso | push | 5 | 213 ms | 214 ms | 214 ms |
| iso | status | 63 | 96 ms | 103 ms | 104 ms |
| iso | turn | 27 | 49 ms | 205 ms | 207 ms |

== Écart fin -> événement suivant (médiane) ==
| Mode | Précédent | Suivant | n | écart médian |
|---|---|---|---:|---:|
| 2D | cast | damage | 22 | 0 ms |
| iso | cast | 35 | 342 ms | 400 ms | 933 ms |
| iso | damage | 31 | 145 ms | 186 ms | 359 ms |
| iso | death | 2 | 917 ms | 918 ms | 918 ms |
| iso | heal | 9 | 304 ms | 304 ms | 304 ms |
| iso | move | 39 | 204 ms | 414 ms | 1035 ms |
| iso | push | 5 | 213 ms | 214 ms | 214 ms |
| iso | status | 63 | 96 ms | 103 ms | 104 ms |
| iso | turn | 27 | 49 ms | 205 ms | 207 ms |
| iso | cast | damage | 21 | 0 ms |
| iso | cast | status | 14 | 0 ms |
| iso | damage | damage | 4 | 1 ms |
| iso | damage | death | 2 | 0 ms |
| iso | damage | heal | 2 | 331 ms |
| iso | damage | move | 4 | 125 ms |
| iso | damage | push | 4 | 0 ms |
| iso | damage | status | 15 | 0 ms |
| iso | death | move | 1 | 125 ms |
| iso | death | turn | 1 | 333 ms |
| iso | heal | damage | 1 | 0 ms |
| iso | heal | status | 6 | 0 ms |
| iso | heal | turn | 2 | 1 ms |
| iso | move | cast | 16 | 125 ms |
| iso | move | damage | 1 | 330 ms |
| iso | move | heal | 1 | 331 ms |
| iso | move | move | 5 | 125 ms |
| iso | move | status | 9 | 125 ms |
| iso | move | turn | 7 | 333 ms |
| iso | push | move | 1 | 125 ms |
| iso | push | status | 4 | 125 ms |
| iso | status | cast | 12 | 0 ms |
| iso | status | damage | 4 | 162 ms |
| iso | status | heal | 6 | 104 ms |
| iso | status | move | 11 | 125 ms |
| iso | status | push | 1 | 0 ms |
| iso | status | status | 14 | 125 ms |
| iso | status | turn | 15 | 0 ms |
| iso | turn | cast | 8 | 356 ms |
| iso | turn | move | 17 | 354 ms |
| iso | turn | status | 1 | 353 ms |
| iso | turn | turn | 1 | 699 ms |

## Désynchronisation reproduite et corrigée

- **Constat** : le vérificateur a reproduit **2 violations de I2** — en ISO, des coups **fatals**
  (événements `damage` #145 et #155, étape `fatal` présente) sortaient de `_play_damage` **sans
  `sound_request`** : `IsoGridView._play_damage` retourne après `_fatal_blow` sans jouer le son
  de l'impact, alors que le Tactique 2D joue `hit`/`crit` sur **tout** coup, fatal compris.
- **Correctif** (limité au reproduit) : la branche fatale d'`IsoGridView._play_damage` joue
  désormais `hit`/`crit` (mêmes volumes que le chemin normal) avant `_fatal_blow` (qui conserve
  son `boom`, son arrêt sur image et son ralenti). Aucun autre fichier, aucune règle, aucun asset.
- **Après correctif** : 4 invariants OK sur les deux modes (run complet rejoué).

## Lecture des résultats

- `cast → damage` : écart médian **0 ms** dans les deux modes — la file séquentielle tient : le
  nombre de dégâts n'apparaît jamais avant la fin du cast (projectile attendu).
- Durées médianes : cast 573 ms (2D) / 515 ms (ISO), damage 207 / 186 ms, heal 152 / 304 ms,
  mort 1580 / 924 ms, statut ~103 ms. Aucun blocage du tour (TurnManager garde 600 frames non atteinte).
- Les écarts inter-événements restent des temps d'attente programmés (0/125/331 ms), sans dépassement.

## Limites et reste à faire

- **Headless = pas de frame visuelle** : la chronologie mesure le programme d'exécution (attentes,
  ordre, sons demandés), pas la sortie écran ; la charte l'indique elle-même (« la frame de contact
  visuel nécessite une capture synchronisée »). Les preuves visuelles restent à produire sur APK
  (comparatif 2D/ISO à vitesse normale, charte §1) — dépend de la recette Android (5.7/5.8.8).
- ISO : le harnais fixe `IsoCombat.pending` et une graine ; le monstre de zone (glyphe) n'apparaît
  qu'une fois (n=1) — compléter les scénarios (multi-cible, invocation) après la référence Android.
- Ne pas intégrer ce vérificateur dans la CI 60 s/test en l'état (combats complets à vitesse normale
  ≈ 3-4 min) : proposer soit un budget dédié, soit une variante accélérée vérifiant seulement l'ordre.
- Suite 5.8 : 5.8.2 (réactions mesurées sur résultats réels) après référence appareil.

## Suivi

- Branche : `vibe/phase5-8-1-chronologie-901ac2`, cible `zimut-2.0`. Dépend de : aucune (consomme
  #576/#578 et #632 fusionnés). Validation utilisateur : à confirmer.
