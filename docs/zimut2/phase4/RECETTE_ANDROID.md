# Phase 4 — Recette Android des animations fusionnées

Chantier 2 de [PHASE_04.md](../../../mistral/PHASE_04.md) : recette sur appareil des lots d'animation
déjà fusionnés (4.1 locomotion, 4.2 haut du corps + esquive, 4.2b gardes par classe, 4.3 pieds au
sol), **modèles strictement gelés** (consignes 22/12). Ce document fournit le protocole et le
tableau de référence de la charte visuelle, pré-rempli avec tout ce qui est vérifiable hors appareil.

> **Priorité courante — postures et donjons.** Les scénarios R6, R9 et R11 évaluent aussi les postures naturelles et dynamiques, l’ancrage, la visibilité des héros/cibles/invocations et l’articulation geste–FX. Ils ne valident pas ces objectifs tant que les mesures et captures ne sont pas produites. Aucun modèle actuel ne doit être recréé ou modifié ; la vidéo Dofus reste une inspiration de principes uniquement.

## 1. Installation du build de test

1. Prendre l'APK de la dernière pré-release `test-zimut-2.0` publiée après le merge du head courant
   (les pré-releases sont publiées après intégration ; vérifier que le SHA du nom correspond au head
   de `zimut-2.0` contenant les lots 4.1–4.5 et les acquis visuels utilisés pour le comparatif).
2. Noter le nom exact de la release et le SHA qu'elle contient (ligne « Build, SHA » du tableau).
3. Installer sur l'appareil de test, lancer une partie, activer la qualité d'effets normale.

## 2. Tableau de référence (charte visuelle §7)

Ne pas inventer de valeur : les champs « À mesurer » le sont sur l'appareil, avec le même
protocole avant/après. Les champs connus du sandbox sont pré-remplis.

| Champ | Référence | Après |
|---|---|---|
| Téléphone, version Android, date et testeur | À mesurer | À mesurer |
| Build, SHA, pré-release ou artefact CI | pré-release à installer (voir §1) | À mesurer |
| Version Godot, renderer et qualité | Godot 4.7.2 · renderer du projet (Forward Plus exporté selon configuration CI) · qualité normale | À mesurer |
| Mode, scène, graine, équipe, ennemis et équipements | Tactique : équipe 3 héros variés + 2–3 ennemis + invocation si possible ; Aventure ISO : village + combat et salle de donjon avec invocation ; Aventure 3D : exploration + combat | À consigner (graine, Nation, salle et équipements) |
| Caméra, qualité FX et durée de capture | caméra activée puis désactivée, 2 × 60 s minimum par mode | À mesurer |
| FPS médian / bas percentile ou frame-time p95 | À mesurer (profiler Godot Android ou overlay) | À mesurer |
| Mémoire maximale | À mesurer | À mesurer |
| Draw calls / particules simultanées | À mesurer | À mesurer |
| Chargement et stabilité | À mesurer (retour de mode, reprise de sauvegarde) | À mesurer |
| Vidéo Zimut originale à vitesse normale et captures | À fournir (déposer dans `mistral/assets`, compléter `assets/info.md`) | À fournir |
| Tests headless et verdict CI | `test_hero_motion_polish`, `test_phase4_matrice`, `test_zimut_hero_art`, `test_glb_equipment`, `test_modular_hero_bridge`, `test_p7_poses` : 0 échec (Godot 4.7.2, sandbox) · CI verte sur les PR #629/#630/#634/#638/#643 | À consigner |
| Validation appareil et validation utilisateur | À consigner séparément | À consigner séparément |

Comme il s'agit de la première référence Android des animations, la colonne « Référence » **est** la
mesure de départ : les futurs changements visuels se compareront à elle (non-régression mesurée).

## 3. Scénarios de recette (ce qu'il faut regarder)

Chaque scénario : à vitesse normale, captures/vidéos Zimut originales si un écart est constaté.

| # | Mode | Scénario | Points de contrôle (critères 4.1–4.5 et priorités courantes) |
|---|---|---|---|
| R1 | Aventure 3D | marcher, partir à l'arrêt, s'arrêter en course | penché en avant au départ, bascule arrière au freinage, aucun pied enterré, pas de glissement |
| R2 | Aventure 3D | virages serrés en course, diagonales, pentes | inclinaison dans le virage, pieds au sol en pente, caméra lisible |
| R3 | Aventure ISO | déplacement + changement de direction | pas de glissement, ancrage au sol (sol plat ISO #632) |
| R4 | Tactique | laisser un héros en attente 10 s | garde vivante : respiration, balancement d'épaules, regard — pas de figurine figée |
| R5 | Tactique | garde des six classes (une par héros recruté ou aperçu) | postures différenciées, appuis à plat, barre de vie visible |
| R6 | Tactique et donjon ISO | attaque mêlée, tir à l'arc, sort et soin, avec une invocation présente | posture naturelle et dynamique, transfert de poids, appuis au sol, geste et FX articulés, impact synchronisé sans bloquer le tour, orientation conservée et unités visibles |
| R7 | Tactique | esquive réussie (statut « Esquive ! ») | pose d'esquive visible, pas de flash de dégât, retour en garde |
| R8 | Tactique | KO d'un héros, puis résurrection | mort → dissolution, résurrection → nouvelle vue en idle (pas de pose orpheline) |
| R9 | Multi et donjon ISO | salve multi-cible et enchaînements rapides avec effets d’ambiance | rythme lisible, aucune unité ou information masquée, pas de blocage, transitions propres et code `BoardColors` préservé |
| R10 | Multi | caméra désactivée puis réactivée, qualité d'effets réduite | aucune différence de règles/durées, lisibilité conservée |
| R11 | Donjon ISO | contact, projectile et zone avec héros, cible, invocation et effets lave/brume/bulles/vapeur selon la salle | postures expressives sans raideur, ancrage et proportions cohérents, héros/invocation/cible identifiables, FX intenses sans masquer cases, barres d’information ou overlays |

## 4. Rapport

Remplir le tableau §2, consigner chaque scénario R1–R11 (OK / écart + description + capture), puis :

1. déposer captures/vidéos dans `mistral/assets/` et compléter `mistral/assets/info.md` ;
2. reporter le verdict dans le suivi de `mistral/PHASE_04.md` (colonne « validation distincte » des
   lignes 4.1–4.5) ;
3. signaler tout écart reproductible : il nourrira un éventuel complément d'animation en PR
   indépendante (chantier 4.6 proposé), coordonné avec 5.8.2/5.8.3 et soumis aux aperçus de Charlie.

## 5. Limites connues (consignées honnêtement)

- Ce protocole est produit depuis le sandbox : **aucune mesure d'appareil n'a été faite ici** ;
  tous les champs « À mesurer » attendent le testeur.
- Un test headless ne valide ni le rendu, ni la fluidité, ni les timings ressentis.
- Les comparatifs vidéo Dofus fournis par le pilotage sont une inspiration uniquement — aucun élément
  ne doit être copié (cf. README §« Vidéo d'exemple »).
