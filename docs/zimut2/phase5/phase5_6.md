# Phase 5.6 — Équilibrage mesuré : simulation déterministe et propositions chiffrées

> **Rapport initial du lot #631, conservé comme mesure datée.** Les corrections #635 à #639
> sont des PR ultérieures distinctes. Le tableau d'anomalies et la liste « Reste à faire »
> ci-dessous sont historiques ; ne pas les utiliser comme état courant. Le Poison à 4 PA (P2)
> est maintenant appliqué par #639. Suivre [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md)
> pour les compteurs, tests et ratios post-fusion, et [`mistral/PHASE_05.md`](../../../mistral/PHASE_05.md)
> pour les prochains chantiers. Toute PR cible `zimut-2.0`. Ne pas recréer les héros 3D.

Lot 5.6 de la Phase 5 (`mistral/PHASE_05.md`). Les lots 5.0 à 5.5 sont fusionnés
(PR #621 à #626, correctif fiche #627). **Le lot initial n'a modifié aucune donnée de jeu
ni aucune règle de combat** : il mesurait le système à cette date et proposait des changements
chiffrés, conformément à la consigne « proposer des changements chiffrés avant
équilibrage massif ». Les corrections ultérieures sont tracées en fin de document et dans
[l'état des lieux courant](../../../mistral/ETAT_DES_LIEUX.md).

- Outil reproductible : `prototype/zimut/tools/sim_equilibrage_phase56.py`
  (`--variantes --rapport docs/zimut2/phase5/phase5_6.tables.md --json`).
- Graine fixe `20261221`, 30 répétitions par combat, difficulté Normal.
- Audit de référence : `audit/AUDIT_GAMEPLAY_ZIMUT_2.MD` (présent sur `zimut-2.0`).

## État des anomalies au commit de préparation du lot #631 — HISTORIQUE

Vérification statique figée à la préparation de ce lot (branche `zimut-2.0`,
commit de tête de l'époque). **Ne pas lire ce tableau comme l'état courant** :

| ID | Pri. | Anomalie | État à la préparation du lot #631 |
|---|---|---|---|
| A01 | P0 | DoT fixes sans stat/résistance ; Poison 147/2 PA | **Ouvert** : `data/sorts.txt:35` porte toujours `49 dégâts/tour (3 tours)` à 2 PA |
| A02 | P0 | Projections Tank codées en dur (`Combat.PUSH`) | **Partiellement traité** : l'infobulle affiche désormais « Repousse de N case(s) » (`Combat.gd:1338`) ; la table `PUSH` reste une seconde source à documenter/tester |
| A03 | P0 | Cumuls poison non plafonnés (voie + vocation + style + objet jusqu'à +83 %) | **Ouvert** (aucun plafond ajouté) |
| A04 | P0 | Recettes `Épée du roi` / `Bouclier du roi légendaire` sans objet source, fallback objet vide | **Ouvert** : `data/craft.txt:12,113` toujours sans ligne `stuff.txt` correspondante |
| A06 | P1 | `Voies.reset` conserve la vocation avec la voie principale rang 0 | **Ouvert** (`Voies.gd:584-589`) |
| A07 | P1 | `auto_spells` dépense hors build actif | **Partiellement traité** : filtre `spell_allowed` ajouté en parcours moderne (`ProgressionManager.gd:1731`), mais toujours pas de filtre sur les 10 sorts actifs du build |

## Méthode et limites

- Formules reproduites du moteur : `StatEffects.gd` (résistances, critique, variance ±7 %), `Combat.scale_value` (au moins +1 par niveau de sort), `ClassRules` (capital, répartition automatique, paliers), `GameManager` (ennemis PV ×3 / attaque ×1,5, ligne de niveau la plus proche, kits `Combat.enemy_spells`), difficulté Normal ×1,26/×1,26, `MasteryCombat` (boost d'attaque des choix, plafonné à +30 % par coup).
- **Hors modèle** : voies/rangs, talents communs, passifs, équipement, pierres, bonus de trio, terrain, esquive, projections et collisions, familiers, zones et balises, mouvement (les héros frappent dès le tour 1). Les budgets sont donc pessimistes côté joueur ; les taux de victoire doivent être confirmés par `tests/sim_balance.gd` sous Godot et sur appareil (Android, lot 5.7).
- Le texte de `sorts.txt` fait foi pour les valeurs (audit §3.1) ; la colonne `Soins` n'est pas utilisée.

## Budgets par classe (hors équipement/voies, répartition automatique)

| Niv | Classe | PV | Déf | EHP phys | EHP mag | PA | PM | Dégâts/PA | Sort de référence | DoT/PA | Ratio DoT/direct | Soins/PA | Contrôles | Maîtrise |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---:|---:|
| 1 | Tank | 156 | 31 | 204 | 180 | 6 | 4 | 21.5 | Coup de bouclier | 0.0 | 0.0 | 13.3 | 1 | +10 % |
| 1 | Chasseur | 90 | 14 | 103 | 96 | 6 | 4 | 25.2 | Tir précis | 0.0 | 0.0 | 7.8 | 0 | +10 % |
| 1 | Assassin | 76 | 10 | 84 | 80 | 6 | 4 | 18.3 | Lame fatale | 75.0 | 4.11 | 9.9 | 0 | +10 % |
| 1 | Heal | 95 | 17 | 111 | 103 | 6 | 4 | 7.7 | Éclair sacré | 0.0 | 0.0 | 12.1 | 0 | +0 % |
| 1 | Mage | 66 | 4 | 69 | 67 | 6 | 4 | 16.0 | Boule de feu | 0.0 | 0.0 | 0.0 | 0 | +10 % |
| 1 | Sylvain | 85 | 18 | 100 | 93 | 6 | 4 | 12.7 | Ronce | 0.0 | 0.0 | 14.7 | 0 | +0 % |
| 10 | Tank | 197 | 40 | 276 | 236 | 6 | 4 | 23.0 | Coup de bouclier | 0.0 | 0.0 | 13.4 | 2 | +18 % |
| 10 | Chasseur | 107 | 18 | 126 | 117 | 6 | 4 | 36.6 | Tir précis | 0.0 | 0.0 | 7.9 | 0 | +18 % |
| 10 | Assassin | 92 | 11 | 102 | 97 | 6 | 4 | 27.9 | Coup bas | 100.5 | 3.6 | 10.0 | 1 | +20 % |
| 10 | Heal | 120 | 18 | 142 | 131 | 6 | 4 | 11.7 | Trait de lumière | 0.0 | 0.0 | 16.8 | 0 | +0 % |
| 10 | Mage | 83 | 6 | 88 | 85 | 6 | 4 | 29.0 | Explosion | 0.0 | 0.0 | 0.0 | 1 | +20 % |
| 10 | Sylvain | 99 | 19 | 118 | 108 | 6 | 4 | 15.0 | Lierre | 45.0 | 3.0 | 15.3 | 1 | +10 % |
| 30 | Tank | 285 | 58 | 450 | 368 | 6 | 4 | 27.1 | Entaille lourde | 12.0 | 0.44 | 13.7 | 3 | +30 % |
| 30 | Chasseur | 144 | 27 | 183 | 163 | 6 | 4 | 41.2 | Piège à loup | 13.3 | 0.32 | 8.1 | 1 | +30 % |
| 30 | Assassin | 131 | 14 | 149 | 140 | 6 | 4 | 38.5 | Coup bas | 112.5 | 2.92 | 10.2 | 3 | +30 % |
| 30 | Heal | 180 | 23 | 221 | 201 | 6 | 4 | 35.9 | Châtiment sacré | 4.7 | 0.13 | 18.3 | 0 | +12 % |
| 30 | Mage | 124 | 11 | 138 | 131 | 6 | 4 | 31.5 | Explosion | 21.0 | 0.67 | 0.0 | 2 | +20 % |
| 30 | Sylvain | 135 | 23 | 166 | 151 | 6 | 4 | 29.9 | Étreinte végétale | 51.0 | 1.7 | 16.5 | 2 | +10 % |
| 60 | Tank | 416 | 85 | 770 | 593 | 6 | 4 | 59.8 | Brise-armure | 11.3 | 0.19 | 26.7 | 7 | +30 % |
| 60 | Chasseur | 202 | 41 | 285 | 243 | 6 | 5 | 73.8 | Balle perforante | 33.0 | 0.45 | 8.3 | 5 | +30 % |
| 60 | Assassin | 187 | 19 | 223 | 205 | 6 | 5 | 92.1 | Exécution | 109.5 | 1.19 | 10.5 | 7 | +30 % |
| 60 | Heal | 267 | 30 | 347 | 307 | 6 | 4 | 80.1 | Sentence divine | 8.5 | 0.11 | 70.9 | 1 | +27 % |
| 60 | Mage | 177 | 17 | 207 | 192 | 6 | 4 | 65.8 | Nova arcanique | 21.0 | 0.32 | 0.0 | 10 | +30 % |
| 60 | Sylvain | 189 | 29 | 244 | 216 | 6 | 4 | 49.2 | Champignon explosif | 45.0 | 0.91 | 49.3 | 5 | +10 % |

## Combats calendaires (taille d'équipe conforme : solo 2 ennemis, duo 3, trio 4)

| Niv | Équipe | Ennemis | Victoires | Tours moy. | PV restants | Variante |
|---:|---|---|---|---:|---:|---|
| 1 | Tank | 2x Gobelin Lv1 | 30/30 | 5.0 | 56 % | dot_pa4 |
| 1 | Chasseur | 2x Gobelin Lv1 | 30/30 | 4.6 | 20 % | dot_pa4 |
| 1 | Assassin | 2x Gobelin Lv1 | 0/30 | 4.0 | 0 % | dot_pa4 |
| 1 | Heal | 2x Gobelin Lv1 | 30/30 | 17.7 | 68 % | dot_pa4 |
| 1 | Mage | 2x Gobelin Lv1 | 0/30 | 3.7 | 0 % | dot_pa4 |
| 1 | Sylvain | 2x Gobelin Lv1 | 30/30 | 10.1 | 72 % | dot_pa4 |
| 10 | Tank+Heal | 3x Gobelin Lv10 | 29/30 | 5.0 | 50 % | dot_pa4 |
| 10 | Chasseur+Heal | 3x Gobelin Lv10 | 30/30 | 4.1 | 44 % | dot_pa4 |
| 10 | Assassin+Heal | 3x Gobelin Lv10 | 24/30 | 5.1 | 28 % | dot_pa4 |
| 10 | Heal+Heal | 3x Gobelin Lv10 | 30/30 | 10.3 | 71 % | dot_pa4 |
| 10 | Mage+Heal | 3x Gobelin Lv10 | 0/30 | 5.2 | 0 % | dot_pa4 |
| 10 | Sylvain+Heal | 3x Gobelin Lv10 | 26/30 | 8.9 | 55 % | dot_pa4 |
| 30 | Tank+Tank+Heal | 4x Gobelin Lv30 | 30/30 | 4.7 | 63 % | dot_pa4 |
| 30 | Tank+Chasseur+Heal | 4x Gobelin Lv30 | 30/30 | 4.2 | 64 % | dot_pa4 |
| 30 | Tank+Assassin+Heal | 4x Gobelin Lv30 | 30/30 | 4.5 | 63 % | dot_pa4 |
| 30 | Tank+Heal+Heal | 4x Gobelin Lv30 | 30/30 | 4.4 | 67 % | dot_pa4 |
| 30 | Tank+Mage+Heal | 4x Gobelin Lv30 | 29/30 | 6.2 | 43 % | dot_pa4 |
| 30 | Tank+Sylvain+Heal | 4x Gobelin Lv30 | 30/30 | 4.8 | 61 % | dot_pa4 |
| 60 | Tank+Tank+Heal | 4x Gobelin Lv60 | 30/30 | 4.8 | 70 % | dot_pa4 |
| 60 | Tank+Chasseur+Heal | 4x Gobelin Lv60 | 30/30 | 4.0 | 75 % | dot_pa4 |
| 60 | Tank+Assassin+Heal | 4x Gobelin Lv60 | 30/30 | 4.0 | 65 % | dot_pa4 |
| 60 | Tank+Heal+Heal | 4x Gobelin Lv60 | 30/30 | 5.2 | 80 % | dot_pa4 |
| 60 | Tank+Mage+Heal | 4x Gobelin Lv60 | 29/30 | 4.8 | 66 % | dot_pa4 |
| 60 | Tank+Sylvain+Heal | 4x Gobelin Lv60 | 30/30 | 4.7 | 76 % | dot_pa4 |

## Matrice des 20 trios — niveau 30, 4 ennemis

| Trio | Victoires | Tours moy. | PV restants |
|---|---|---:|---:|
| Tank+Chasseur+Assassin | 30/30 | 3.6 | 46 % |
| Tank+Chasseur+Heal | 30/30 | 4.2 | 63 % |
| Tank+Chasseur+Mage | 24/30 | 5.2 | 15 % |
| Tank+Chasseur+Sylvain | 30/30 | 4.2 | 47 % |
| Tank+Assassin+Heal | 30/30 | 4.5 | 62 % |
| Tank+Assassin+Mage | 15/30 | 4.9 | 9 % |
| Tank+Assassin+Sylvain | 28/30 | 4.5 | 38 % |
| Tank+Heal+Mage | 29/30 | 6.1 | 40 % |
| Tank+Heal+Sylvain | 30/30 | 5.0 | 64 % |
| Tank+Mage+Sylvain | 27/30 | 5.4 | 22 % |
| Chasseur+Assassin+Heal | 30/30 | 3.6 | 60 % |
| Chasseur+Assassin+Mage | 22/30 | 3.8 | 8 % |
| Chasseur+Assassin+Sylvain | 30/30 | 4.1 | 22 % |
| Chasseur+Heal+Mage | 29/30 | 4.8 | 39 % |
| Chasseur+Heal+Sylvain | 30/30 | 4.4 | 60 % |
| Chasseur+Mage+Sylvain | 15/30 | 4.5 | 8 % |
| Assassin+Heal+Mage | 25/30 | 5.4 | 27 % |
| Assassin+Heal+Sylvain | 30/30 | 5.1 | 53 % |
| Assassin+Mage+Sylvain | 3/30 | 4.0 | 2 % |
| Heal+Mage+Sylvain | 27/30 | 7.1 | 36 % |


## Lecture des résultats

1. **DoT Assassin : dominance confirmée en simulation, conformément à l'audit (A01).**
   Le ratio DoT/direct vaut 4,11 au niveau 1, 3,60 au niveau 10 et 2,92 au niveau 30,
   loin au-dessus de la bande cible 1,5–2× (audit §13, P0-2). Au niveau 60, il retombe
   à 1,19 : les dégâts directs scalés par les caractéristiques rattrapent les DoT fixes.
   Toute correction doit donc viser les **niveaux 1–30** sans écraser le niveau 60.

2. **Ouverture solo trop brutale pour les classes fragiles.** Sans équipement ni voies,
   Mage et Assassin perdent 30/30 leurs combats solo niveau 1 (2 Gobelins Lv1, Normal),
   et Mage+Heal perd 30/30 en duo niveau 10. Tank, Chasseur, Heal et Sylvain passent.
   Le modèle est pessimiste (pas de mouvement, de terrain ni d'équipement), mais l'ordre
   de grandeur suggère que les deux premières heures de jeu en Mage ou Assassin reposent
   entièrement sur l'équipement et le placement — à confirmer sur appareil (5.7).

3. **Matrice des trios niveau 30 : écart très supérieur au critère ≤ 15 points (A14).**
   De 3/30 (`Assassin+Mage+Sylvain`) à 30/30. Les trios sans Tank ni Heal et contenant
   le Mage sont les plus fragiles. La recommandation de l'audit (identités de trio
   supplémentaires sans Chasseur) reste pertinente ; le critère chiffré proposé :
   aucun trio sous 40 % de victoire après réglage, dans les limites du modèle.

4. **La maîtrise moderne est budgétée de façon saine en l'état.** Le boost d'attaque
   par coup est plafonné à +30 % par le moteur (`MasteryCombat.MAX_BOOST`) ; avec un
   choix par palier, les classes atteignent +10 % (Vagabond), +18–20 % (Adepte) puis
   le plafond +30 %. Aucun combo dominé n'apparaît dans la matrice à cause de la
   maîtrise seule.

5. **Heal niveau 60 : soins/PA 70,9** (`Résurrection de masse`/`Bénédiction` scalés),
   soit 4 à 9× le direct des autres classes : la mise à l'échelle des petits effets
   (audit §5.4, A05) mérite sa propre décision avant équilibrage.

## Propositions chiffrées (à valider avant application)

| # | Proposition | Valeur proposée | Effet mesuré (cette simulation) |
|---|---|---|---|
| P1 | Budget du Poison (A01) — variante **valeur** | `49 dégâts/tour (3 tours)` → `25 dégâts/tour (3 tours)` dans `data/sorts.txt:35` | Ratio DoT/direct : 4,11 → 2,14 (niv 1), 3,60 → 1,83 (niv 10), 2,92 → 1,48 (niv 30), 1,19 → 0,60 (niv 60) |
| P2 | Budget du Poison (A01) — variante **coût** (recommandée, **retenue par le pilotage**) | 2 PA → 4 PA, valeur inchangée | 4,11 → 2,05 ; 3,60 → 1,80 ; 2,92 → 1,46 ; 1,19 → 0,59 |
| P3 | Plafond des cumuls poison (A03) | Somme voie + vocation + style + objet plafonnée à +30 % | Hors modèle (voies) ; à couvrir par un test Godot type S02 |
| P4 | Recettes sans source (A04) | Ajouter `Épée du roi` (Arme 1 main) et `Bouclier du roi légendaire` dans `stuff.txt`, et faire échouer explicitement `forged_item` sans source | 100 % des recettes avec objet non vide (S10) |
| P5 | `Voies.reset` (A06) | Retirer la vocation (`adv = ""`) ou refuser le reset sous le rang 4 | Invariant rétabli (S15) |
| P6 | `auto_spells` (A07) | Ne dépenser que sur les sorts actifs du build | Zéro point hors build (S14) |

**Recommandation** : P2 + P3 + P4 comme premier lot correctif mesurable (moins d'effets
de bord que P1, qui déclasserait le Poison au niveau 60 : 0,60 vs bande 1,5–2). Si P1
est préféré, compenser au niveau 60 (par exemple `+6 %/niveau de sort` appliqué au DoT,
valeur de base 25).

## Reste à faire à la rédaction du lot #631 — HISTORIQUE

- Exécuter `tests/sim_balance.gd`, `tests/sim_progression.gd`, `tests/sim_difficulte.gd`
  sous Godot headless (CI) pour les six classes et les builds de vocation — le sandbox de
  développement n'a pas Godot ; ce rapport est un budget statique déterministe.
- Scénarios S05/S06/S12 de l'audit (matrices à graines, parité Tactique/ISO) via les
  tests Godot existants.
- Choix du pilotage sur P1/P2 et P3–P6, puis lot correctif chiffré distinct (une PR par
  chantier).
- Lot 5.7 : migration des sauvegardes et recette Android (APK de test CI), captures des
  cinq onglets sur appareil.

## Suivi de phase — état courant renvoyé à `mistral/ETAT_DES_LIEUX.md`

- Lot initial 5.6 (mesure + propositions) : PR #631, merge `dcf52a73` ; ce rapport ne modifiait
  alors aucune donnée de jeu.
- Corrections fusionnées ultérieurement : #635 (`7a408792`, sources de forge, fallback restant),
  #636 (`908fd847`, reset des voies), #637 (`2784836f`, auto-spells du build actif) et
  #639 (`18cb78f8`, Poison 2 → 4 PA).
- Décision du pilotage : **P2 retenu et appliqué** ; P3 (plafond des cumuls poison) et P1
  (valeur 25/tour) non retenus pour l'instant. Ne pas les implémenter sans nouvelle décision.
- La simulation Python a été rejouée sur le head `8d763620` après ces fusions. Ses ratios et ses
  limites sont consignés dans [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md).
- Validation utilisateur et validation Android restent distinctes de la CI et de la fusion.
