# CR — Audit complet de Zimut (passe 02)

> **Branche auditée : `zimut-2.0`, head `3abfbce2`** (fusion PR #667). Première tentative d'audit
> réalisée par erreur sur `main` (head `87e1c727`) ; les constats clés ont été **revérifiés sur le
> code de `zimut-2.0`** avant ce CR. `main` compte 176 commits de retard sur `zimut-2.0` : tout ce
> qui suit se rapporte à `zimut-2.0` uniquement.
>
> Les documents de passation précédents sont déplacés dans [passe_01/](passe_01/) — lire d'abord
> [passe_01/README.md](passe_01/README.md) puis [passe_01/ETAT_DES_LIEUX.md](passe_01/ETAT_DES_LIEUX.md),
> qui restent le point d'entrée des règles (branche, gel des héros 3D, invariants, phases).

## Constat général

Sur `zimut-2.0`, le socle est structuré et déjà audité en interne : six héros 3D gelés (plafond
45 000 tris), catalogue de 522 sorts, matrice VFX de 786 contextes / 32 familles (PR #648),
chronologies 2D/ISO (PR #645/#651), inventaire critique (#647), protocole Android (#646), audit
des 52 salles de donjon rendues in-engine
([passe_01/AUDIT_DECORS_DONJON.md](passe_01/AUDIT_DECORS_DONJON.md)). Les chantiers ci-dessous
s'insèrent dans les phases existantes (3 = monde/donjons, 5 = gameplay, 5.8 = présentation,
6 = vie du monde, 7 = généralisation) **sans refaire** ce qui y est déjà consigné.

## Rappel des règles de livraison (passe_01/README.md)

- Branche depuis la dernière `origin/zimut-2.0`, PR ciblant `zimut-2.0`, **une PR par chantier**.
- Vérifier les PR et issues ouvertes avant de commencer un chantier.
- Gel absolu des six personnages 3D ; invariants : sauvegardes, 522 sorts, cinq modes,
  moteur de combat unique autorité des règles ; Android prioritaire ; CI verte ≠ validation
  visuelle/appareil.
- Code couleur `BoardColors.gd` inchangé ; rien ne masque cases, cibles, barres de vie.

## Décisions prises avec Charlie (retour sur l'audit)

| # | Sujet | Décision | Chantier |
|---|---|---|---|
| 1.1 | Placement avant combat | Déjà en place en Aventure ISO (`IsoCombat._begin_placement`) ; **à implémenter en Tactique 2D** | `01_placement_tactique.md` |
| 1.2 | Télégraphes des zones | **Go** — existants (`[annonce]` V484, `vfx.telegraph` 2D + ISO) : chantier = **généraliser la couverture** | `02_telegraphes_zones.md` |
| 1.3 | Objectifs de combat variés | **Go** | `03_objectifs_de_combat.md` |
| 1.4 | Multiplicateur d'XP | **Déjà existant** : `GameSettings.xp_mult()` (rapidité d'XP). Rien à faire. | — |
| 1.5 | Règles de salle de donjon | **Go**, avec **affichage permanent du numéro de salle** | `04_regles_de_salle_donjon.md` |
| 2 | Combat (lancement / réception / effets) | **Go pour tout** | `05_combat_sensation_impacts.md` |
| 3.1 | Vie nocturne des villages | **Go** | `06_sylve_vie_nocturne.md` |
| 3.2 | Intérieurs | **Go** : compléter + **identifier les bâtisses sur la carte** ; contenu = **PNJ donnant/recevant des quêtes** | `07_interieurs_pnj_quetes.md` |
| 3.3 | Consommables | **Emplacement spécifique dans Équipements** ; effet lancé et débité à chaque combat (force+, vita+, drop+, invocation ennemie en plus et plus dure…) ; + **PNJ acheteur de matériel contre de l'or** | `08_consommables_equipements.md` |
| 3.4 | Découverte | **Go** + **revoir la notion de découverte** : le compteur de lieux existe mais on ne peut pas identifier lesquels | `09_lieux_decouverts_brouillard.md` |
| 3.5 | Profil Éco | Existe déjà ; chantier = **vérifier son influence réelle sur le rendu** (audit, pas d'ajout) | `10_verification_profil_eco.md` |
| 4.1 | Pièces de donjon | **Go, priorité Sylve et Terre de Cendre (Brasier)** — enrichir leurs salles avant d'étendre | `11_donjons_pieces_sylve_brasier.md` |
| 4.2 | Relief visuel des salles 1→4 | **Go**, avec numéro de salle visible (regroupé dans 04) | `04_regles_de_salle_donjon.md` |
| 4.3 | Décor destructible en salle | **Go** | `12_donjons_destructibles_ambiance.md` |
| 4.4 | Fond de donjon en Tactique 2D | **Go** | `12_donjons_destructibles_ambiance.md` |
| 4.5 | Ambiance sonore des salles | **Go** | `12_donjons_destructibles_ambiance.md` |
| +A | Fenêtre Personnage : onglet **INVENTAIRE** | **Go** (avec les consommables) ; fenêtre à rendre accessible au-delà de Mes Parties | `13_onglet_inventaire_personnage.md` |
| +B | « Équiper le meilleur » | **Parmi le stuff libre uniquement** : ne jamais retirer du stuff d'un personnage pour en équiper un autre | `14_equiper_le_meilleur_libre.md` |

## Rattachement aux phases existantes

- Phase 3 (monde/donjons) : `11`, `12` — la zone pilote et la recette D1–D8
  (`docs/zimut2/phase3/RECETTE_DONJON.md`) priment ; ne pas dupliquer les décors.
- Phase 5 (gameplay) : `01`, `03`, `04`, `08`, `13`, `14` — les anomalies A02/A10/A11 et les
  scénarios S01–S18 d'[passe_01/ETAT_DES_LIEUX.md](passe_01/ETAT_DES_LIEUX.md) restent à traiter
  avant/à côté ; toute modif d'équilibrage exige une décision chiffrée préalable.
- Phase 5.8 (présentation) : `02`, `05` — réutiliser la matrice #648, les chronologies #645/#651
  et `docs/zimut2/phase5/phase5_8_2.md` (R2.1–R2.8) ; ne pas refaire les traces.
- Phase 6 (vie du monde) : `06`, `07`, `09` — démarrer après stabilisation de la zone pilote ;
  PR séparées PNJ / interactions / ambiance.
- Phase 7 (généralisation) : conditionnée par les pilotes validés — ne pas généraliser aux dix
  Nations avant.

## Ordre de lancement suggéré

1. `14` (petit, très visible, sans dépendance)
2. `02` + `05` (présentation combat, phase 5.8)
3. `01` (placement Tactique)
4. `08` + `13` (boucle consommables/inventaire — modèle de données partagé)
5. `04` + `11` (donjons, après la zone pilote phase 3)
6. `06`, `07`, `09` (phase 6)
7. `03`, `10`, `12` (secondaires)

## Vérifications et garde-fous

- Audit statique : `Combat.gd`, `GridManager.gd`, `SpellFx.gd`, `ProgressionManager.auto_equip`
  (`_auto_equip_classes`), `TeamEquipmentUI.gd`, `Dungeons.gd`, `GameSettings.xp_mult()`,
  `AdvIsoInterior.gd`, `AdvIsoSettlement.gd`, `AdvIsoVillagerLife.gd`, `AdvIsoPiece.ROOM_ART`,
  `IsoCombat.gd` (phase de placement), télégraphes (`vfx.telegraph` 2D + ISO).
- Aucun test Godot exécuté dans cette passe (pas de binaire dans la sandbox) : chaque chantier
  doit repasser les tests headless concernés et la CI, et suivre le protocole Android #646 pour
  toute validation d'apparence ou de fluidité.
