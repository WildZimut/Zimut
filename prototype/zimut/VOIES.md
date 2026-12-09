# Voies de spécialisation (déc. 2026, V464)

Chaque héros a **deux voies**. Au niveau **4**, le joueur choisit sa **voie principale** (onglet VOIES/TALENTS de la fiche Personnages).

## Règles

- **Caractéristiques non « mono »** : la voie principale remplace les affinités de la classe (coût du capital A = 1, B = 2, C = 3) et donne un **rendement** à chaque point investi (×1,3, ×0,8…). La recette de la répartition auto suit aussi la voie. Un même héros n'a donc pas intérêt à monter les mêmes caractéristiques selon sa voie.
- **Conversions** : la Maîtrise (rang 4) fait souvent nourrir une caractéristique par une autre (ex. Rempart : 15 % de la Défense s'ajoute à la Force).
- **Points de voie** : 1 tous les 2 niveaux dès le niveau 4 (9 au niveau 20 de la démo, 49 au niveau 100).
- **7 rangs par voie**, coûts 1 · 2 · 2 · 3 · 4 · 6 · 12 = 30 points. Rang 4 = Maîtrise, rang 7 = Apogée.
- **Hybride possible** : les deux voies peuvent être montées, mais l'**Apogée est réservée à la voie principale** (la voie secondaire s'arrête au rang 6). Au niveau 100 : une voie complète + 6 rangs de l'autre.
- **Variantes de sorts** : rangs 2 et 5 = un sort de la classe amélioré (puissance, portée, coût en PA), appliqué en combat avant le calcul du sort.
- **Respec** : remise à zéro des rangs gratuite ; premier changement de voie principale gratuit, ensuite 40 or × niveau du héros. Changer de voie re-répartit le capital (en auto) ou le garde s'il reste payable (en manuel).
- **AUTO** : dépense les points de voie (principale d'abord) à chaque niveau.

Données : `data/voies.txt` (voies) et `data/voies_talents.txt` (rangs). Code : `scripts/Voies.gd`, branché dans `ClassRules` (affinités, recette), `ProgressionManager.member_stats` (rendements, bonus, conversions), `GameManager` (variantes de sorts, `summon_pct`, `mech_pct`). Test : `tests/test_voies.gd` ; captures : `tests/shot_voies.gd`.

## Mesures (sans équipement, capital et rangs répartis en auto)

Niveau 100 — multiplicateur de dégâts (stat × bonus × critique) / PV effectifs :

| Classe | Sans voie | Voie 1 | Voie 2 |
|---|---|---|---|
| Tank | ×1,48 / 1208 | Rempart ×1,63 / 1694 | Briseur ×2,33 / 993 (+1 PA) |
| Mage | ×1,79 / 309 | Pyromancien ×2,56 / 319 (+1 PA) | Cryomancien ×2,12 / 285, soins ×1,99 |
| Heal | soins ×1,81 / 507 | Sanctuaire soins ×2,27 / 588 | Inquisiteur ×2,12 / 358 |
| Géomancien | ×1,50 / 541 | Bâtisseur ×1,87 / 842 | Sismique ×2,29 / 423 |

Au niveau 50, l'écart est d'environ +20 à 25 % sur l'axe de la voie. **À surveiller en test réel** : la fin de jeu devient plus facile qu'avant (les ennemis ont été calibrés sans voies) ; si besoin, baisser les bonus en % de `voies_talents.txt` ou relever le facteur de niveau des ennemis.

## Tank — Rempart

Le mur de l'équipe : sa Défense nourrit aussi ses coups. La Force rapporte moins.
Rendements : Vitalité ×1,2, Défense ×1,25, Force ×0,75. Affinités : Vitalité A, Défense A, Sagesse B, Force C, Agilité C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Peau de pierre | +3 % défense |
| 2 | Bouclier lesté | *Coup de bouclier* : +25 % puissance, +1 portée |
| 3 | Inébranlable | +4 % PV · +3 % résistance magique |
| Maîtrise | Bouclier vivant | **15 % de la Défense → Force** |
| 5 | Égide renforcée | *Protection* : +30 % puissance, -1 PA |
| 6 | Forteresse | +6 % défense · +5 % PV |
| Apogée | Dernier rempart | renaît avec 35 % PV · insensible aux altérations au 1er tour |

## Tank — Briseur

Un colosse qui frappe fort et vite. La Défense rapporte moins.
Rendements : Force ×1,3, Agilité ×1,1, Défense ×0,8. Affinités : Force A, Vitalité A, Agilité B, Défense B, Sagesse C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Poigne de fer | +3 % dégâts physiques |
| 2 | Charge brutale | *Charge* : +25 % puissance, +1 portée |
| 3 | Brutalité | +3 % critique · +3 % dégâts physiques |
| Maîtrise | Rage du colosse | **20 % de l'Agilité → Force** |
| 5 | Frappe dévastatrice | *Frappe puissante* : +35 % puissance |
| 6 | Carnage | +6 % dégâts · 3 % vol de vie |
| Apogée | Titan déchaîné | +1 PA · +6 % dégâts physiques |

## Assassin — Lame

Critiques et exécutions : l'Agilité est reine. La Sagesse rapporte moins.
Rendements : Agilité ×1,25, Force ×1,15, Sagesse ×0,8. Affinités : Force A, Agilité A, Vitalité B, Sagesse C, Défense C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Fil tranchant | +2 % critique |
| 2 | Lame affûtée | *Lame fatale* : +20 % puissance, -1 PA |
| 3 | Précision mortelle | +4 % dégâts physiques |
| Maîtrise | Instinct du tueur | +5 % critique · **10 % de l'Agilité → Force** |
| 5 | Coup bas perfide | *Coup bas* : +30 % puissance, +1 portée |
| 6 | Exécuteur | +6 % dégâts |
| Apogée | Danse de mort | +1 PA · +4 % critique |

## Assassin — Venin

Poisons et altérations : la Sagesse renforce aussi ses lames. La Force rapporte moins.
Rendements : Sagesse ×1,3, Agilité ×1,1, Force ×0,8. Affinités : Sagesse A, Agilité A, Force B, Vitalité B, Défense C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Toxines | +6 % poisons |
| 2 | Poison concentré | *Poison* : +25 % puissance, +1 portée |
| 3 | Esprit vif | +3 % résistance magique · +2 % PV |
| Maîtrise | Lames venimeuses | **15 % de la Sagesse → Force** |
| 5 | Lame enduite | *Lame empoisonnée* : +35 % puissance, +1 portée |
| 6 | Fléau | +12 % poisons · 2 % vol de vie |
| Apogée | Peste noire | +15 % poisons · +1 PM |

## Chasseur — Œil de faucon

Tireur d'élite : portée et coups critiques. La Vitalité rapporte moins.
Rendements : Force ×1,2, Agilité ×1,15, Vitalité ×0,85. Affinités : Force A, Agilité A, Sagesse B, Vitalité B, Défense C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Visée | +2 % dégâts physiques |
| 2 | Tir appuyé | *Tir précis* : +20 % puissance, +1 portée |
| 3 | Œil perçant | +3 % critique |
| Maîtrise | Longue-vue | +1 portée · +3 % critique |
| 5 | Volée nourrie | *Volée de flèches* : +30 % puissance |
| 6 | Prédateur | +6 % dégâts physiques · +2 % critique |
| Apogée | Tireur légendaire | +1 PA · +1 portée |

## Chasseur — Trappeur

Pièges, glyphes et contrôle : la Sagesse guide ses tirs. L'Agilité rapporte moins.
Rendements : Sagesse ×1,3, Défense ×1,1, Agilité ×0,8. Affinités : Sagesse A, Force A, Défense B, Vitalité B, Agilité C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Collets | +2 % défense · +2 % PV |
| 2 | Entrave renforcée | *Glyphe d'entrave* : +30 % puissance, -1 PA |
| 3 | Patience | +3 % résistance magique · +2 % dégâts physiques |
| Maîtrise | Instinct du pisteur | **15 % de la Sagesse → Force** |
| 5 | Flèche vénéneuse | *Flèche empoisonnée* : +30 % puissance, +1 portée |
| 6 | Maître des pièges | +5 % dégâts · +9 % poisons |
| Apogée | Terrain de chasse | +1 PM · +5 % dégâts |

## Mage — Pyromancien

Canon de verre : dégâts magiques bruts. La Sagesse rapporte moins.
Rendements : Intelligence ×1,25, Agilité ×1,1, Sagesse ×0,85. Affinités : Intelligence A, Agilité B, Vitalité B, Sagesse C, Défense C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Étincelle intérieure | +3 % dégâts magiques |
| 2 | Boule ardente | *Boule de feu* : +25 % puissance, +1 portée |
| 3 | Ferveur | +3 % critique |
| Maîtrise | Combustion | +6 % dégâts magiques · **10 % de l'Agilité → Intelligence** |
| 5 | Explosion amplifiée | *Explosion* : +30 % puissance |
| 6 | Brasier | +6 % dégâts |
| Apogée | Avatar du feu | +1 PA · +6 % dégâts magiques |

## Mage — Cryomancien

Contrôle et survie : sa Sagesse renforce aussi sa magie. L'Intelligence rapporte un peu moins.
Rendements : Sagesse ×1,3, Défense ×1,15, Intelligence ×0,9. Affinités : Sagesse A, Intelligence A, Défense B, Vitalité B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Peau de givre | +3 % défense |
| 2 | Trait glacial | *Trait de glace* : +25 % puissance, +1 portée |
| 3 | Esprit clair | +5 % résistance magique |
| Maîtrise | Arcanes du givre | **15 % de la Sagesse → Intelligence** |
| 5 | Armure polaire | *Armure de givre* : +30 % puissance, -1 PA |
| 6 | Hiver éternel | +5 % PV · +5 % dégâts magiques |
| Apogée | Cœur de glace | renaît avec 30 % PV · +1 PM |

## Druide — Aube

Soutien : soins et bénédictions. La Force rapporte beaucoup moins.
Rendements : Sagesse ×1,3, Vitalité ×1,1, Force ×0,7. Affinités : Sagesse A, Intelligence A, Vitalité B, Défense B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Main douce | +4 % soins |
| 2 | Soin béni | *Soin* : +25 % puissance, +1 portée |
| 3 | Ferveur sereine | +4 % résistance magique · +2 % PV |
| Maîtrise | Grâce de l'aube | +7 % soins · bénit l'équipe (+5 % défense) |
| 5 | Sève de l'aube | *Régénération* : +40 % puissance |
| 6 | Lumière apaisante | +6 % soins · +4 % défense |
| Apogée | Avatar de l'aube | +1 PA · +6 % soins |

## Druide — Courroux

Colère de la nature : son Intelligence frappe aussi au corps à corps. La Sagesse rapporte moins.
Rendements : Intelligence ×1,25, Force ×1,15, Sagesse ×0,8. Affinités : Intelligence A, Force B, Agilité B, Vitalité B, Sagesse C, Défense C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Sève colérique | +2 % dégâts physiques · +2 % dégâts magiques |
| 2 | Frappe sauvage | *Attaque sacrée* : +25 % puissance, -1 PA |
| 3 | Ardeur | +3 % critique |
| Maîtrise | Fureur primitive | **20 % de l'Intelligence → Force** |
| 5 | Aurore ardente | *Éclat d'aurore* : +30 % puissance, +1 portée |
| 6 | Tempête sauvage | +6 % dégâts |
| Apogée | Colère de Gaïa | +1 PA · +5 % dégâts |

## Heal — Sanctuaire

Soigneur pur : soins et robustesse. L'Agilité rapporte moins.
Rendements : Sagesse ×1,25, Vitalité ×1,15, Agilité ×0,8. Affinités : Sagesse A, Intelligence A, Vitalité A, Défense B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Prière fervente | +4 % soins |
| 2 | Toucher lointain | *Toucher guérisseur* : +25 % puissance, +2 portée |
| 3 | Endurance | +4 % PV · +2 % résistance magique |
| Maîtrise | Sanctuaire | +7 % soins · bénit l'équipe (+6 % défense) |
| 5 | Source de vie | *Bénédiction de vie* : +40 % puissance |
| 6 | Halo protecteur | +5 % défense · +5 % soins |
| Apogée | Miracle vivant | renaît avec 40 % PV · +1 PA |

## Heal — Inquisiteur

Lumière vengeresse : sa Sagesse devient de la puissance magique. La Vitalité rapporte moins.
Rendements : Intelligence ×1,3, Agilité ×1,1, Vitalité ×0,85. Affinités : Intelligence A, Sagesse B, Agilité B, Vitalité B, Défense C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Zèle | +3 % dégâts magiques |
| 2 | Foudre sacrée | *Éclair sacré* : +40 % puissance, +1 portée |
| 3 | Ferveur ardente | +3 % critique |
| Maîtrise | Lumière vengeresse | **15 % de la Sagesse → Intelligence** |
| 5 | Trait purificateur | *Trait de lumière* : +30 % puissance |
| 6 | Jugement | +6 % dégâts · 2 % vol de vie |
| Apogée | Croisé céleste | +1 PA · +6 % dégâts magiques |

## Invocateur — Meneur de meute

Ses familiers deviennent redoutables. L'Agilité rapporte moins.
Rendements : Intelligence ×1,2, Vitalité ×1,2, Agilité ×0,8. Affinités : Intelligence A, Vitalité A, Sagesse B, Défense B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Lien vital | invocations +5 % |
| 2 | Golem renforcé | *Invoquer Golem de Pierre* : +30 % puissance |
| 3 | Âme robuste | +4 % PV |
| Maîtrise | Alpha | invocations +12 % |
| 5 | Lien d'âme puissant | *Lien d'âme* : +40 % puissance |
| 6 | Horde | invocations +9 % · +4 % défense |
| Apogée | Seigneur des familiers | +1 PA · invocations +9 % |

## Invocateur — Spirite

Magie spectrale directe : son Agilité nourrit aussi ses sorts. La Vitalité rapporte moins.
Rendements : Intelligence ×1,2, Agilité ×1,15, Vitalité ×0,85. Affinités : Intelligence A, Agilité A, Sagesse B, Vitalité B, Défense C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Voile spectral | +3 % dégâts magiques |
| 2 | Frappe hantée | *Frappe spectrale* : +30 % puissance, +1 portée |
| 3 | Esprit fuyant | +3 % critique |
| Maîtrise | Danse des esprits | **15 % de l'Agilité → Intelligence** |
| 5 | Trait des limbes | *Trait spectral* : +30 % puissance |
| 6 | Soif d'âmes | 4 % vol de vie · +5 % dégâts magiques |
| Apogée | Ombre éternelle | +1 PA · +5 % dégâts |

## Sylvain — Gardien

Protecteur de la forêt : soins, écorce et invocations robustes. L'Agilité rapporte moins.
Rendements : Sagesse ×1,25, Vitalité ×1,15, Agilité ×0,8. Affinités : Sagesse A, Vitalité A, Intelligence B, Défense B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Écorce dure | +3 % défense |
| 2 | Sève lointaine | *Sève vitale* : +30 % puissance, +2 portée |
| 3 | Racines profondes | +4 % PV · +3 % résistance magique |
| Maîtrise | Cœur de la forêt | +7 % soins · invocations +7 % |
| 5 | Écorce ancestrale | *Écorce* : +40 % puissance, -1 PA |
| 6 | Sylve protectrice | +5 % soins · +5 % défense |
| Apogée | Esprit de la Sylve | renaît avec 35 % PV · +1 PA |

## Sylvain — Ronces

Épines, poisons et zones. La Défense rapporte moins.
Rendements : Intelligence ×1,25, Agilité ×1,1, Défense ×0,85. Affinités : Intelligence A, Agilité B, Sagesse B, Vitalité B, Défense C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Épines acérées | +3 % dégâts magiques |
| 2 | Ronce griffue | *Ronce* : +30 % puissance, +1 portée |
| 3 | Sève toxique | +7 % poisons |
| Maîtrise | Ronces vivaces | +6 % dégâts magiques · **12 % de l'Agilité → Intelligence** |
| 5 | Venin de ronce | *Poison de ronce* : +35 % puissance |
| 6 | Jungle hostile | +5 % dégâts · +9 % poisons |
| Apogée | Fléau sylvestre | +1 PA · +5 % dégâts magiques |

## Géomancien — Bâtisseur

Maître des constructions : sa Défense devient de la puissance. L'Agilité rapporte moins.
Rendements : Défense ×1,3, Vitalité ×1,1, Agilité ×0,8. Affinités : Défense A, Intelligence A, Vitalité B, Sagesse B, Agilité C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Grès compact | +3 % défense |
| 2 | Pilier renforcé | *Invoquer Pilier* : +30 % puissance |
| 3 | Fondations | +4 % PV · mécanismes +6 % dégâts |
| Maîtrise | Puissance tellurique | **15 % de la Défense → Intelligence** |
| 5 | Glyphe de granit | *Glyphe de grès* : +35 % puissance |
| 6 | Citadelle | invocations +9 % · +5 % défense |
| Apogée | Architecte | +1 PA · mécanismes +12 % dégâts |

## Géomancien — Sismique

Séismes et zones dévastatrices. La Défense rapporte moins.
Rendements : Intelligence ×1,25, Sagesse ×1,1, Défense ×0,85. Affinités : Intelligence A, Sagesse B, Agilité B, Vitalité B, Défense C, Force C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Résonance | +3 % dégâts magiques |
| 2 | Éclat tranchant | *Éclat de grès* : +30 % puissance, +1 portée |
| 3 | Fissures | +3 % critique |
| Maîtrise | Onde sismique | +6 % dégâts magiques · **10 % de la Sagesse → Intelligence** |
| 5 | Lance de quartz | *Lance de cristal* : +30 % puissance |
| 6 | Faille | +6 % dégâts |
| Apogée | Cœur du séisme | +1 PA · +6 % dégâts magiques |

## Ingénieur — Démolisseur

Bombes, mines et explosions. La Défense rapporte moins.
Rendements : Force ×1,25, Sagesse ×1,1, Défense ×0,8. Affinités : Force A, Agilité A, Sagesse B, Vitalité B, Défense C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Poudre fine | mécanismes +6 % dégâts |
| 2 | Bombe lestée | *Poser Bombe* : +30 % puissance |
| 3 | Mèche courte | +3 % critique · +2 % dégâts physiques |
| Maîtrise | Pyrotechnie | mécanismes +12 % dégâts · **10 % de la Sagesse → Force** |
| 5 | Mine améliorée | *Poser Mine* : +35 % puissance |
| 6 | Déflagration | +6 % dégâts |
| Apogée | Arsenal explosif | +1 PA · mécanismes +12 % dégâts |

## Ingénieur — Mécanicien

Tourelles et mécanismes solides : sa Défense renforce ses tirs. L'Agilité rapporte moins.
Rendements : Défense ×1,2, Vitalité ×1,15, Agilité ×0,8. Affinités : Force A, Défense A, Vitalité B, Sagesse B, Agilité C, Intelligence C.

| Rang | Nom | Effet |
|---|---|---|
| 1 | Blindage | +3 % défense |
| 2 | Ressort tendu | *Pistolet à ressort* : +40 % puissance, +1 portée |
| 3 | Rouages huilés | invocations +6 % · +2 % PV |
| Maîtrise | Ingénierie défensive | **12 % de la Défense → Force** |
| 5 | Tourelle améliorée | *Poser Tourelle* : +30 % puissance |
| 6 | Atelier mobile | mécanismes +9 % dégâts · +4 % défense |
| Apogée | Chef-ingénieur | +1 PA · mécanismes +9 % dégâts |
