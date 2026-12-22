# Phase 5.8.5 — Accents de critique : inventaire, temporalité et proposition mesurée

Sous-phase 5.8.5 de la charte [`mistral/REFERENCE_QUALITE_VISUELLE.md`](../../mistral/REFERENCE_QUALITE_VISUELLE.md)
et de [`mistral/PHASE_05.md`](../../mistral/PHASE_05.md). Cette PR est un **inventaire factuel et des
mesures** ; elle ne modifie ni les dégâts, ni les règles, ni aucun asset. Conformément à la charte (§2),
toute modification artistique proposée attendra des aperçus comparatifs Zimut et votre accord avant
intégration.

## 1. Inventaire des appels (head `44da0912`)

Le résultat est résolu par le moteur **avant** tout rendu : `Combat.calc_damage` décide du critique
(`StatEffects.crit_chance`, plafond 60 %, ×1,5), et l'accent visuel/sonore ne fait que le relayer.
Aucun doublon de résolution détecté.

### Tactique 2D (`GridManager.gd`)

| Appel | Valeur sur critique | Valeur normale | Garde qualité |
|---|---|---|---|
| `v.hit_react(1.6, src)` (`:1779`) | ×1,6 d'intensité de réaction | ×1,0 (dot : ×0,35) | aucune |
| `_float_text` taille `dmg_size(w, crit) × 1,30` (`:1791`) | +10 taille (`SpellFx.dmg_size`) et texte « -N ! » | de 28 à 44 selon le poids du coup | aucune |
| `_impact(…, crit)` (`:1714-1723`) | éclat + étoile : rayon 96 px, 12 rayons, glow 74 px | rayon 66 px, 8 rayons, glow 52 px | accent joué même en qualité Économique (`crit or not GfxQuality.low()`) |
| `_ring(…, 46.0, …)` onde au sol (`:1803`) | rayon 46 px, couleur dorée `Color(1.0, 0.84, 0.32)` | 34 px, couleur d'élément | aucune |
| `_burst` directionnel vers la source (`:1807-1810`) | 9 particules | 5 particules | aucune |
| `_hit_stop(0.07)` (`:1808`) | `SlowMo.pulse(0.12, 0.07)` : quasi-arrêt 70 ms | 0,05 s sur coup lourd/fatal | aucune (SlowMo s'applique au moteur entier) |
| `Sfx.play("crit")` + `Sfx.buzz(25)` (`:1812-1814`) | son critique dédié (banque : double tonalité 900→400 Hz puis 200→50 Hz) **+ vibration 25 ms** | `Sfx.play("hit")` | aucune |
| `_shake(maxf(7.0 si crit…))` (`:1815`) | tremblement ≥ 7 px | 2 à 9 px selon le poids | aucune |
| salve de zone `_salvo_next` (`:1819`) | les cibles d'un même sort s'enchaînent à 60 ms (micro-tremblement chacune) | — | — |

### Vue ISO (`IsoGridView.gd` + `IsoSpellVfx.gd`)

| Appel | Valeur sur critique | Valeur normale | Garde qualité |
|---|---|---|---|
| `_impact_light(…, crit)` (`:2547-2549`) | lumière d'impact jouée | aussi sur coup lourd ou élément feu/foudre/glace | **coupée en qualité Économique** (`not GfxQuality.low()`) sauf critique |
| `_float` taille +10 (`:2545,2551`) | taille 36–46 + 10, « -N ! » | 36–46 | aucune |
| `vfx.impact_elem(…, crit)` (`IsoSpellVfx.gd:1035-1057`) | sprite d'impact ×2,15 vs ×1,53, **anneau `impact_anneau` doré** (`SpellFx.impact_accent` : doré fixe si critique), **son `"crit"` −3 dB** | sprite ×1,53, anneau 0,8 m couleur d'élément | anneau joué même en Économique si critique |
| `vfx.hit_stop(0.07 / 0.05)` (`:2571`) | `SlowMo.pulse(0.05, 0.07)` : facteur 0,05 (plus figé que le 2D) | 0,05 s coup lourd | aucune |
| `cam_punch(0.02 / 0.012)` (`:2567`) | pincement caméra 2 % + retour 0,22 s | 1,2 % | **coupé** si caméra désactivée, Économique ou `low()` |
| `vfx.ground_kick` (`:2569-2570`) | poussière au sol si critique ou coup lourd | — | — |
| `_shake(0.22, 0.25)` (`:2578`) | secousse caméra 0,22/0,25 s | — | aucune |
| `Sfx.play("hit", -2.0)` (`:2581`) | `"hit"` **plus fort** (pas de son `"crit"` dédié à ce niveau) | `"hit"` −4 dB | aucune |
| coup fatal (`:2613-2620`) | `Sfx.play("hit")` (#645) + `_fatal_blow` : `boom` −3 dB, arrêt 0,14 s, ralenti 0,3, écran assombri, « K.O. » | — | dim via vfx |

## 2. Temporalité mesurée (constantes du code, un coup critique non fatal)

- **2D** : réaction (×1,6) + nombre + éclat/étoile → hit stop 70 ms (facteur 0,12) → son `crit` + vibration 25 ms → secousse ≥ 7 px → attente du lecteur 280 ms (`:2582` équivalent 2D : la salve enchaîne à 60 ms en zone).
- **ISO** : lumière → nombre (+10) → coup de caméra 2 % (retour 0,22 s) → hit stop 70 ms (facteur 0,05) → impact élémentaire ×2,15 + anneau doré (fade 0,16 s) → poussière → secousse 0,25 s → `hit` −2 dB → attente 280 ms.
- Mesures #645 sur les événements `damage` non fatals : durée médiane 207 ms (2D) / 186 ms (ISO), max 358 ms — l'accent critique tient dans l'événement, aucun dépassement de la garde 600 frames.

## 3. Constats (écarts et points à décider)

1. **Identité sonore différente entre les deux modes** : un critique joue `"crit"` (son dédié + vibration) en 2D, mais `"hit"` renforcé **plus** `"crit"` en chaîne via `impact_elem` en ISO — soit **deux sons simultanés** sur le même impact ISO, ce que la charte demande d'éviter (cumul sonore).
2. **Hit stop plus figé en ISO** (facteur SlowMo 0,05 vs 0,12) : sensation différente du même événement selon le mode, sans raison documentée.
3. **Gardes qualité hétérogènes** : `cam_punch` et `_impact_light` respectent la qualité Économique, mais le hit stop/SlowMo, les éclats 2D et l'anneau ISO passent **même en Économique** sur critique — cohérent pour la lisibilité, à confirmer pour Android (aucune mesure FPS).
4. **Aucun accent critique spécifique par classe** : l'anneau doré (`impact_accent`) est fixe, quelle que soit la classe ou l'élément — c'est le point d'entrée naturel d'une identité mesurée.

## 4. Propositions (chiffrées, à valider avec aperçus avant intégration)

| # | Proposition | Valeur proposée | Justification mesurée |
|---|---|---|---|
| C1 | Unifier l'accent sonore critique ISO sur un seul son | `impact_elem` garde `"crit"` −3 dB, `_play_damage` ISO joue `"hit"` **seulement si non-critique** (le critique a déjà son son) | supprime le cumul 2 sons ISO ; aligne 2D (1 son + vibration) et ISO (1 son) |
| C2 | Aligner le facteur de hit stop ISO sur le 2D | `SlowMo.pulse(0.12, 0.07)` au lieu de `(0.05, 0.07)` | même sensation d'impact dans les deux modes ; durée inchangée (0,07 s mesurée non bloquante) |
| C3 | Accent critique par élément (identité, original) | `SpellFx.impact_accent` : garder le doré pour physique, teinter l'anneau par élément (feu ambre, foudre blanc-bleu, glace cyan, sacré or pâle…) — l'anneau existe déjà, aucun nouvel asset | lisible sans dépendre de la couleur seule (le « ! » et la taille restent), zéro asset nouveau |
| C4 | Garder les accents critiques actifs en qualité Économique | inchangé | le critique est rare et bref (70 ms) ; à mesurer en FPS sur appareil avant généralisation (5.8.8) |

C1 et C2 sont des corrections de cohérence purement rendu (testables headless : sons et constantes) ;
C3 est artistique — aperçus comparatifs à produire et accord avant intégration ; C4 dépend des mesures Android.

## 5. Reste à faire

- Validation des sons/vibrations sur appareil (5.7/5.8.8) ; captures comparatives Zimut pour C3.
- Vérifier le ressenti du hit stop aligné (C2) en 60 FPS vs 30 FPS avant intégration.

## Suivi

- Branche `vibe/phase5-8-5-critiques-901ac2`, cible `zimut-2.0`. Aucun fichier de rendu modifié dans
  cette PR (inventaire et mesures uniquement). Validation utilisateur : à confirmer.
