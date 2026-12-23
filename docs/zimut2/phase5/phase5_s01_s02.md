# Phase 5 — S01/S02 sous Godot : remesure DoT Assassin après le Poison à 4 PA

Scénarios **S01** et **S02** du protocole d'audit ([AUDIT_GAMEPLAY_ZIMUT_2.MD](../../../audit/AUDIT_GAMEPLAY_ZIMUT_2.MD)),
réclamés par [`mistral/PHASE_05.md`](../../../mistral/PHASE_05.md) : « Rejouer S01/S02 avant toute
autre modification ». **PR de mesure uniquement** — aucune règle, donnée, équilibrage, asset ni
modèle gelé modifié. Toute décision chiffrée (A01/A03) reste soumise à Charlie.

## Méthode

- Nouveau harnais : `prototype/zimut/tests/s01_s02_dot.gd` — chaque configuration part d'une partie
  neuve (graine fixe `20261222`), démarre un **vrai combat Tactique 2D** (jeu non automatique) et
  lance les sorts par `GameManager.cast_spell()` : le pipeline complet du jeu est donc mesuré
  (parse, niveaux de sorts, voies et classe avancée, style, objets, passifs, résistances, variance).
  ```bash
  cd prototype/zimut
  godot --headless --path . -s tests/s01_s02_dot.gd            # S01 + S02 (~2 min)
  godot --headless --path . -s tests/s01_s02_dot.gd -- s01     # ou s02 seul
  ```
- 20 répétitions par configuration ; PV de la cible restaurés et limite « par tour » neutralisée
  entre essais (banc de mesure — la valeur mesurée est celle que le moteur appliquera en jeu).
- Le DoT mesuré est la valeur du statut `poison` posé par le moteur (le tick de début de tour
  applique exactement cette valeur : `GameManager.gd` traitement `poison/bleed/burn`) ; le direct
  est l'événement `damage` réel (crit distigué).

## S01 — DoT niveau 1 (Assassin solo, sans équipement, Facile)

| Mesure | Valeur | Détail |
|---|---:|---|
| Poison (tick) | **49 fixe** | n=20, min=max=49 — 147 fixes confirmés (49 × 3 tours) |
| Poison (total) | **147 sur 4 PA** | 36,8 dégâts/PA |
| Lame fatale (médian) | **94, tous critiques dos tourné** | base texte 45 ; n=20, 87–99 |
| Lame fatale/PA | 31,3 (3 PA) | — |
| **Ratio DoT/direct** | **1,17× contre le critique dos tourné** ; ≈ 2,4× contre la base texte (45/3) | — |

**Constat pour décision** : la bande 1,5–2× de l'audit n'est tenue contre aucune des deux références
possibles — sous la bande contre le critique dos tourné (systématique au contact dos tourné),
au-dessus contre la base texte. La référence directe à retenir (base, critique, ou mixte) est un
choix d'équilibrage **à arbitrer par Charlie** ; aucune modification n'est faite ici.
« Pas de victoire automatique par spam » : les combats complets S01 (IA des deux côtés) restent à
jouer ; le banc mesure les valeurs unitaires.

## S02 — Poison niveau 100 (voies Venin 7 + classe avancée Alchimiste 5, Poison niv. 10)

Cible : Gobelin niv 101, PV max 951. 20 répétitions par configuration, zéro variance constatée
(DoT fixe à tous les paliers).

| Configuration | poison_pct cumulé | tick | tours | Total |
|---|---:|---:|---:|---:|
| Zéro bonus (Poison niv. 10 seul) | 0 % | 75 | 3 | 225 |
| Voies Venin 7 + Alchimiste 5 | **+58 %** | 148 | 3 | 444 |
| + style Empoisonneur (build cohérent) | +73 % | 162 | 3 | 486 |
| + objet Venin (Bague du serpent +10 %) | +83 % | 172 | 3 | 516 |
| + passif Venin tenace | +83 % | 172 | **4** | **688** |

- Le cumul **+58 %** (voies) mesuré correspond exactement à l'anomalie A03 documentée
  (Venin + Alchimiste +58 %), et les totaux **444 / 516 / 688** correspondent aux relevés attendus
  par le protocole S02 : les bonus se composent de façon multiplicative, sans plafond.
- **Boss** (Loup forestier niv 98, PV max 897 — boss du biome Forêt actuel ; le protocole historique
  citait « Boss Dragon 100 ») tout cumulé : 172/tick × 4 = **688, soit 76,7 % des PV du boss en un
  seul sort**. **Aucun plafond de part de PV n'existe dans le moteur** — le critère d'acceptation
  S02 (« plafond de part de PV respecté ») n'est pas atteint. C'est la mesure d'appui de la décision
  A03 (différée par le pilotage, rapport 5.6) : proposition chiffrée à soumettre à Charlie, aucune
  implémentation ici.
- **Pandémie** (classe avancée Alchimiste, DoT de zone autour du lanceur, tout cumulé) :
  98/tick × 4 tours = 392 par ennemi touché (zone autour du lanceur, ~2 cases) — même absence de
  plafond, mais le budget par ennemi reste inférieur au Poison mono-cible.
- **Ratio DoT/direct niveau 100** (Poison vs Lame fatale, deux sorts niv. 10, tout cumulé) :
  688/4 PA contre 164 (critique dos tourné)/3 PA → **3,15×**, au-dessus de la bande 1,5–2× de
  l'audit — écart d'équilibrage à arbitrer (A01/A03), aucune correction ici.

## Limites

- Banc de mesure : PV restaurés, limite de lancers par tour neutralisée, difficulté Facile ;
  ni la victoire par spam (combats complets S01), ni l'appareil Android ne sont couverts ici.
- Le protocole historique S01 parle de « 2 Gobelins » ; le moteur actuel engage les 4 ennemis du
  kit du biome (Gobelin/Araknéa…) — la mesure porte sur une cible unique, l'écart est consigné.
- Les rangs de voie modifiant les sorts (Venin : +25 % de puissance sur Poison mesurés dans le
  tick parsé 75 → 94) s'appliquent via le chemin legacy ; une partie utilisant la nouvelle
  Maîtrise (mastery v2, activée à l'usage) emprunte un autre chemin, hors périmètre de cette mesure.

## Livrables

- `prototype/zimut/tests/s01_s02_dot.gd` (harnais reproductible, non inscrit en CI : durée ~2 min,
  au-delà du budget CI de 60 s) ; log de référence consigné dans la PR.
- Aucune règle, donnée, équilibrage, asset ni modèle gelé modifié. Décisions attendues :
  référence directe pour la bande DoT/direct (S01), proposition de plafond A03 (S02).
