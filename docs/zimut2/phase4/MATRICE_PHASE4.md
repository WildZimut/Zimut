# Phase 4 — Matrice de vérification (6 classes × exigences)

Générée par `prototype/zimut/tests/test_phase4_matrice.gd` (Godot 4.7.2 headless, zéro échec).
Complète `mistral/PHASE_04.md` : budget triangles, pas de T-pose, pieds au sol, poses de combat, coût CPU.

## Budget triangles (GLB exportés, plafond 45 000)

| Classe | Tris (base) | Statut |
|---|---|---|
| Tank | 25 388 (parts 23 844) | ✔ |
| Chasseur | 24 202 (parts 23 814) | ✔ |
| Assassin | 30 312 | ✔ |
| Heal | 33 584 | ✔ |
| Mage | 33 182 | ✔ |
| Sylvain | 29 546 | ✔ |

Aucune décimation : le plafond de 45 000 est respecté avec marge ; qualité des silhouettes préservée.

## Pieds au sol (aucun pied enterré, aucun personnage flottant)

Vérifié par échantillonnage (15 poses par cycle × 6 classes × idle/marche/course) :

- Avant correction : jusqu'à **−0,154 m** enterré (Tank en marche, Chasseur/Sylvain en course ~−0,14).
- Cause : flexion de genou appliquée en phase d'appui (le tibia se redressait sous la hanche et le bout
  de botte pivotait sous le sol) + descente de bassin calibrée pour une jambe tendue.
- Correction : flexion au balancier (talon qui remonte), appui presque tendu, et bassin recalé sur la
  portée réelle de la jambe la plus basse (longueurs mesurées dans le rig, bout de botte inclus).
- Après : **0 pied enterré** (seuil −0,03 m) et 0 flottant (+0,12 m) sur les 6 classes.

## Pas de T-pose / garde cohérente

- À la mise en route et après chaque pose de combat (idle, attack, volley, ranged, cast, hit, dodge,
  dead, walk, run à 5 phases) : les bras pointent vers le bas (contrôle vectoriel épaule→coude).
- Garde de repos différenciée par classe (PR 4.2b) : appuis à plat (0,99997 ≥ 0,999).

## Cadre de l'aperçu équipement

Les 6 classes équipées (arme, casque, armure, bottes, gants, cape, bouclier) restent dans le cadre
caméra sur un cycle d'idle complet (60 échantillons) — exigence « barre de vie masquée » côté aperçu.

## Coût CPU de l'animation (desktop headless, indicatif)

`animate()` : 0,012–0,015 ms par pas (60 Hz) — ~0,1 % du budget image ; 6 héros animés simultanés
restent négligeables. La mesure Android réelle en situation de jeu reste à faire (limite du sandbox :
pas d'appareil) — APK de test disponible via la CI.

## Couverture par mode

| Mode | Animations concernées | Vérification |
|---|---|---|
| Aventure 3D | locomotion complète (vitesse réelle + virage) | tests rig + captures ; terrain : `Adv3DExplorer` passe la vitesse réelle (anti-glissement) |
| Aventure ISO | idle/marche + poses 0,60 s | `AdvIsoActor` (interface rig inchangée) |
| Tactique | poses de combat + esquive + mort | `Hero3D.combat_pose`, `EntityView.dodge_react` / `start_dead_anim` |
| Aperçu équipement | garde vivante | test cadre 6 classes |
| Conquête / JCC | non concernés (JCC inchangé) | — |

## Limites

- Le ressenti (fluidité, penché au départ, garde) doit être confirmé sur appareil Android.
- Captures : `docs/zimut2/phase4/locomotion/`, `combat/`, `gardes/`, `clipping/` (avant/après).
