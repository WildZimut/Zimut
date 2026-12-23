# Phase 5.8.2 — Recette R2 : exécution des scénarios reproductibles headless

Exécution du cahier de recette [`phase5_8_2.md`](phase5_8_2.md) (PR #654) sur le head courant.
**PR de recette uniquement** — aucune règle, donnée, asset ni modèle gelé modifié ; les écarts et
options de mise en scène sont présentés à Charlie, aucune correction de rythme n'est appliquée.

## État de reproductibilité sur le head courant

Depuis la base de #651 (`44da0912`), le seul changement de code est `adventure3d/Adv3DCompanion.gd`
(+5 lignes, Aventure 3D — hors combat 2D/ISO). **Les mesures fusionnées restent valides** :
chronologies #645, accents critiques #647, matrice runtime #648 (786 contextes), salve 2D ~60 ms
vs ISO ~180 ms/dégât et fenêtre cosmétique ISO ~1,1 s (#651). Elles ne sont pas refaites.

## Scénarios exécutés headless (`tests/recette_r2.gd`, inscrit en CI, ~25 s)

| Scénario | Vérifications | Résultat |
|---|---|---|
| R2.4 — esquive | statut `dodge` → tir physique : **0 dégât**, événement « Esquive ! » émis, aucune réaction simulée | ✅ |
| R2.4 — immunité | statut `immune` → tir : **0 dégât**, événement « Immunisé » émis | ✅ |
| R2.4 — soin réel | PV à mi-vie → `Toucher guérisseur` : PV restaurés par le moteur, valeur affichée = perte constatée | ✅ |
| R4.4 — conformité | dégâts affichés (événements) = PV réellement perdus — **aucun dégât simulé sans résultat moteur** (règle « le moteur est l'unique autorité ») | ✅ |
| R2.5 — focus ISO | `focus_points()` : plafond **8 respecté** (6 points sur le plateau standard), unité active en premier point | ✅ |

```bash
cd prototype/zimut
godot --headless --path . -s tests/recette_r2.gd
```

## Scénarios couverts par les harnais fusionnés (re-vérifiés sur ce head par leurs tests CI)

| Scénario | Harnais | Statut |
|---|---|---|
| R2.2 — projectile/salve | `trace_transitions.gd` (#651) : cast → 2 dégâts même attaquant, 2D enchaîné, séquentiel I1 | ✅ (écart de rythme 2D ~60 ms vs ISO ~180 ms **consigné, non aligné** — décision de mise en scène) |
| R2.6 — interruption/K.O. | `trace_transitions.gd` (#651) : cast de lanceur mort, cast→mort, K.O. puis soin ; file non bloquée, animation orpheline absente | ✅ (fenêtre cosmétique ISO ~1,1 s **consignée, non corrigée** sans scénario réel reproduit) |
| R2.7 — options | `trace_transitions.gd` (#651, `--comparer`) : durées logiques inchangées caméra désactivée ; `matrice_vfx_runtime.gd` (#648) : replis Économie/Haute/Ultra sans anomalie, parité 2D/ISO | ✅ |

## Bloqués hors sandbox (à recette appareil/cadrage)

| Scénario | Bloquant | Relais proposé |
|---|---|---|
| R2.1 / R.2.3 — postures, temps forts | captures cadrées vitesse normale (rendu non disponible headless) | APK #646 + captures Zimut originales |
| R2.5 — composition > 8 vues | salle de donjon dense (pas de composition > 8 sur le plateau standard) | salle pilote phase 3 (D1–D8) |
| R2.8 — donjon/Android | appareil | protocole #646 + tableau Android de la charte |

## Proposition pilote 5.8.3 (décision Charlie)

**Classe pilote proposée : Assassin** — attaques emblématiques expressives (Lame fatale dos tourné,
Poisons/Hémorragie), mesures DoT fraîches (#662), identité « ombre » déjà marquée dans les familles
(`shadow`, `dagger`, `poison`). Salle pilote : une salle de donjon dense de la zone pilote phase 3
(à choisir avec `docs/zimut2/phase3/RECETTE_DONJON.md`), couvrant R2.5 > 8 vues et R2.8.

## Limites

- Headless desktop : ni rendu, ni appareil, ni validation utilisateur — CI verte ≠ validation appareil.
- Aucune décision de rythme (salves, fenêtre ISO, C1–C4) n'est appliquée : chaque option reste
  soumise à Charlie avec preuves avant intégration.
