# CR — Audit complet de Zimut (passe 02)

> Base d'audit : `main`, commit `87e1c727`. Périmètre depuis le dernier audit (`b6f2fea0`) : 84 commits
> (matrice VFX + chronologie, animations de lanceur, villages vivants P2/P7, cycle jour/nuit ISO,
> canopées/cascades/fournaises, salles de donjon ISO, pontons et caméras).
> Décisions prises avec le propriétaire le jour de l'audit ; les chantiers détaillés sont un fichier
> par thème dans ce dossier (`passe_02/`), chacun destiné à devenir une session de travail dédiée.

## Constat général

Le socle est devenu très mature : règles de combat profondes (dos, encerclement, ligne de front,
aura de chef, terrain, passifs), 522 sorts × voies × classes avancées, IA qui se positionne et se
soigne, catalogue VFX riche dans les deux vues (tactique 2D et Aventure ISO), villages de la Sylve
vivants, salles de donjon modulaires dessinées par code. Les recommandations ci-dessous ne
modifient aucune règle de combat existante sauf indication explicite dans le fichier du chantier.

## Décisions prises (retour du propriétaire)

| # | Sujet | Décision |
|---|---|---|
| 1.1 | Phase de placement avant combat | Déjà en place en Aventure (mode découverte). **À implémenter en mode Tactique** → `01_placement_precombat_tactique.md` |
| 1.2 | Télégraphes des zones (boss / AoE) | **Go** → `02_telegraphes_zones_boss.md` |
| 1.3 | Objectifs de combat variés | **Go** → `03_objectifs_de_combat.md` |
| 1.4 | Multiplicateur d'XP en réglage | **Déjà existant** : `GameSettings.xp_mult()` (réglage « rapidité d'XP »). Rien à faire. |
| 1.5 | Règles propres à chaque salle de donjon | **Go** → `04_regles_de_salle_donjon.md` |
| 2 | Combat : lancement / réception / effets | **Go pour tout** → `05_combat_sensation_impacts.md` |
| 3.1 | Vie nocturne des villages | **Go** → `06_sylve_vie_nocturne.md` |
| 3.2 | Intérieurs supplémentaires | **Go**, et surtout **identifier les bâtisses visitables sur la carte**. Contenu envisagé : des PNJ donnant / recevant des quêtes → `07_interieurs_pnj_quetes.md` |
| 3.3 | Services villageois | Potions / consommables : **emplacement spécifique dans la fenêtre Équipements** ; l'effet se lance à chaque combat et débite l'item (force+, vita+, drop+, invocation ennemie en plus et plus dure…). Prévoir aussi un **PNJ acheteur de matériel contre de l'or** → `08_consommables_equipements.md` |
| 3.4 | Brouillard de découverte | **Go**, et **revoir la notion de découverte** : le compteur de lieux découverts existe mais il est difficile d'identifier lesquels → `09_lieux_decouverts_brouillard.md` |
| 3.5 | Profil Éco sur les canopées / shaders | Le profil Éco existe déjà ; chantier = **vérifier comment il influence le rendu** (audit, pas d'ajout) → `10_verification_profil_eco.md` |
| 4.1 | `ROOM_ART` des salles de donjon | **Go**, mais **priorité Sylve et Terre de Cendre (Brasier)** — les deux seules nations déjà couvertes : enrichir leurs 8 salles avant d'étendre aux autres nations → `11_donjons_pieces_sylve_brasier.md` |
| 4.2 | Relief visuel des salles 1→4 | **Go**, avec surtout l'**affichage du numéro de salle** quelque part → `04_regles_de_salle_donjon.md` (regroupé) |
| 4.3 | Décor destructible dans les salles | **Go** → `12_donjons_destructibles_ambiance.md` |
| 4.4 | Fond de donjon en vue tactique 2D | **Go** → `12_donjons_destructibles_ambiance.md` |
| 4.5 | Ambiance sonore des salles | **Go** → `12_donjons_destructibles_ambiance.md` |
| +A | Fenêtre Personnage : onglet **INVENTAIRE** | **Go** (surtout avec les consommables) ; la fenêtre n'est aujourd'hui accessible que depuis Mes Parties → `13_onglet_inventaire_personnage.md` |
| +B | Bouton « Équiper le meilleur » | Doit équiper **parmi le stuff libre uniquement** : ne jamais retirer du stuff d'un personnage pour en équiper un autre → `14_equiper_le_meilleur_libre.md` |

## Priorité suggérée pour les sessions

1. `14_equiper_le_meilleur_libre.md` (petit, très visible)
2. `02_telegraphes_zones_boss.md` + `05_combat_sensation_impacts.md` (combat)
3. `01_placement_precombat_tactique.md` (gameplay)
4. `08_consommables_equipements.md` + `13_onglet_inventaire_personnage.md` (boucle d'inventaire)
5. `11_donjons_pieces_sylve_brasier.md` + `04_regles_de_salle_donjon.md` (donjons)
6. `06` / `07` / `09` / `12` (Sylve + ambiance)
7. `03` et `10` (secondaires)

## Vérifications

- Aucun test Godot n'a été exécuté lors de cet audit (pas de binaire Godot dans la sandbox) ;
  chaque chantier doit passer la suite headless (`tests/`, 378 fichiers) et la CI avant livraison.
- Ne jamais casser : règles de dégâts, sauvegardes (compatibilité rétro exigée), positions,
  contrôles ; tout effet visuel doit se réduire en qualité Économie sans masquer cases / cibles /
  télégraphies.
