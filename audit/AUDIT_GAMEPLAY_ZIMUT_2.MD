# AUDIT_GAMEPLAY_ZIMUT_2

## 1. Cadre, commit et méthode

| Élément | Valeur |
|---|---|
| Dépôt audité | `WildZimut/Zimut` |
| Branche | `zimut-2.0` |
| Commit | `3b266d062b12c32db6a03436722a7ad38aa0bcc2` |
| Date du commit | 2026-12-21 14:50:15 +01:00 |
| Objet du commit | Merge de la PR #622, `feat/zimut2-phase5-mastery-foundation` |
| Périmètre | Tank, Chasseur, Assassin, Heal, Mage, Sylvain ; Tactique et Aventure ISO |
| Hors périmètre | JCC, code de production, autres branches, pull requests et fusions |

La demande mentionne à la fois `main` et `zimut-2.0`. Le présent audit suit la branche explicitement nommée pour Zimut 2.0 et confirmée par `docs/zimut2/phase5/README.md`. `main` n'est pas audité ici.

Dans les références ci-dessous, `data/`, `scripts/` et `tests/` sont relatifs à `prototype/zimut/`. Les noms de fichiers `.gd` sans dossier désignent ceux de `prototype/zimut/scripts/`, sauf `IsoCombat.gd`, situé dans `scripts/adventure_iso/`. Les documents `.md` sans dossier sont ceux de `prototype/zimut/` ; les chemins commençant par `docs/` partent de la racine du dépôt.

### Preuves et limites

- **[F] Fait vérifié** : constante, formule, données ou enchaînement lu directement dans le commit.
- **[C] Calcul statique** : résultat reproduit en Python à partir des formules du moteur. Ce n'est pas un combat exécuté.
- **[H] Hypothèse à tester** : conséquence plausible sur le plaisir de jeu ou la difficulté, mais non mesurée en runtime.

Godot n'est pas installé dans l'environnement d'audit. Aucun test GDScript n'a donc été exécuté localement et aucun taux de victoire runtime n'est affirmé. Les simulations citées en fin de rapport sont des **protocoles à exécuter**, pas des résultats acquis. Le contrôle Python `generate_spell_progression.py --check` a été exécuté avec succès : `progression_sorts.txt` est synchronisé avec `sorts.txt`. Au moment de la rédaction, l'unique check GitHub du commit est encore `in_progress` ([Tests headless GDScript](https://github.com/WildZimut/Zimut/actions/runs/50815145289/job/156823075672)) ; il ne peut pas être utilisé comme preuve de validation.

Aucun fichier de production n'a été modifié. Seul ce rapport est ajouté.

---

## 2. Diagnostic général

### 2.1 Le commit est un socle de phase 5, pas le nouveau système de maîtrise jouable

**[F]** `docs/zimut2/phase5/mastery.md` indique explicitement que les stades Vagabond/Adepte/Maître/Héros sont préparés aux niveaux 1/10/30/60, sans activation des signatures, des nouveaux calculs de combat, des autorisations de sorts ou de l'interface moderne. `MasteryProgression.gd` stocke les choix, mais les combats utilisent encore les builds, voies, classes avancées, talents, passifs et styles historiques (`GameManager.gd:550-580`, `ProgressionManager.gd:2083-2150`).

**Conséquence pour l'audit** : les déséquilibres ci-dessous concernent le jeu réellement câblé à ce commit. Ils ne doivent pas être attribués aux futures mécaniques de maîtrise. Une nouvelle campagne d'équilibrage du système moderne devra être reprise après son activation.

### 2.2 Les six identités existent, mais plusieurs budgets de puissance sont hors cadre

Les classes ont bien des rôles lisibles : rempart et contrôle pour le Tank, tir et balises pour le Chasseur, exécution et altérations pour l'Assassin, soin pour le Heal, zone magique pour le Mage, invocations et relais pour le Sylvain. Le problème principal n'est donc pas l'absence d'identité, mais le coût de certaines identités :

1. **[F][C] Les DoT sont des dégâts fixes, sans stat ni résistance, et le Poison initial est fortement sous-coûté.** Le Poison de l'Assassin inflige 147 dégâts en trois tours pour 2 PA, contre environ 46 dégâts pour Lame fatale à 3 PA dans les mêmes conditions, ou 86 dans le dos avec critique forcé.
2. **[F][C] Le Tank possède des projections codées en dur absentes de ses fiches.** Coup de bouclier ajoute une projection et jusqu'à 15 dégâts de collision à 1 PA, en plus des 17 dégâts et de l'étourdissement annoncés.
3. **[F][C] Les spécialisations poison peuvent multiplier ces DoT déjà efficaces.** `Venin` rang 7 + `Alchimiste` rang 5 donne +58 % de poison ; style et objet peuvent porter le total à +83 %. Dans le build chiffré plus bas, un Poison à 2 PA retire 516 PV en trois ticks, ou 688 avec Venin tenace.
4. **[F] Deux recettes produisent des objets sans statistiques de base.** `Épée du roi` et `Bouclier du roi légendaire` n'ont aucune ligne source correspondante dans `stuff.txt`.
5. **[F] Les données d'invocation ne sont pas la source du combat.** Les fichiers `invocations.txt` et `sorts_invocations.txt` ne sont pas chargés par les scripts moteur trouvés ; les statistiques et sorts réels sont dans `Combat.SUMMONS` et `Combat.summon_spells`.

### 2.3 La progression et l'ISO peuvent amplifier les déséquilibres

- **[C][H]** Dans le scénario théorique où chaque combat est une victoire de frontière, la somme de `combats_for_level` est de **3 667 combats** de 1 à 100. Le niveau ennemi théorique atteint 149 au niveau héro 80 et 150 au niveau 81, puis reste au plafond pendant les vingt derniers niveaux. Le mur réel reste à simuler.
- **[F]** L'Aventure ISO n'est pas une simple vue : elle ajoute jusqu'à un ennemi, +20 % de PV ennemis, des monstres procéduraux, +1 PM ennemi par tour (+2 pour le Loup), des zones différées et un placement aléatoire relançable sans limite.
- **[F][H]** Les rejouables, groupes d'Aventure et donjons répétables donnent des récompenses sans faire avancer la frontière. Le farm est partiellement assumé par les commentaires du code, mais son rapport récompense/temps face à la frontière n'est pas mesuré.

### 2.4 Priorité de décision

Il faut d'abord **rendre les effets réels visibles, unifier les sources et poser des tests de budget**, puis ajuster les nombres. Nerfer les CSV sans corriger le parseur, les tables codées en dur ou les cumuls de rangs déplacerait le problème sans le résoudre.

---

## 3. Exploitation réelle des données par le moteur

| Fichier | Contenu mesuré | Usage réel à ce commit |
|---|---:|---|
| `data/sorts.txt` | 522 sorts, dont 144 exclusifs | Source des kits via `DataLoader.gd` et `GameManager._build_spells` (`GameManager.gd:925-957`). Le texte `Effet` est prioritaire pour dégâts directs, DoT et buffs (`Combat.gd:530-580,801-841,864-972`). Les colonnes de dégâts servent de repli pour une Attaque sans dégâts dans le texte. `Soins > 0` remplace la valeur textuelle du soin (`Combat.gd:801-807`). |
| `data/progression_sorts.txt` | 355 entrées d'index | Index descriptif, pas une autorisation de lancer. Contrôle `--check` réussi. Les niveaux réellement lus sont ceux de `sorts.txt` (`ProgressionManager.gd:988-1007`). |
| `data/sorts_styles.txt` | 6 entrées, toutes Artificier | Surcouches d'étiquettes seulement. Aucune des six classes cibles n'y figure. Les styles eux-mêmes restent actifs via `Styles.gd:31-43` et `ProgressionManager.gd:2119-2124`. |
| `data/styles.txt` | 36 styles, 3 par classe | Étiquettes calculées avec le vrai parseur ; bonus de cohérence dès 5 sorts du style. Bonus possibles : +15 % poison, +12 % invocations, +1 PM, +6 % de dégâts pour un style Zone, etc. |
| `data/invocations.txt` | 6 créatures | Aucun chargement trouvé dans `scripts/`. Valeurs descriptives non alignées avec le moteur. |
| `data/sorts_invocations.txt` | 40 sorts | Aucun chargement trouvé dans `scripts/`. Les sorts réels sont codés dans `Combat.gd:1434-1500` et instanciés dans `GameManager.gd:2941-3006`. |
| `data/voies.txt` | 24 voies, 12 pour les classes cibles | Actives : affinité, rendement et recette automatique (`Voies.gd:279-303`). Les rangs sont dans `voies_talents.txt`. |
| `data/voies_talents.txt` | 168 rangs = 24 × 7 | Actifs ; 84 rangs concernent les six classes cibles. |
| `data/classes_avancees.txt` | 48 vocations | Actives ; 4 par classe cible, 3 sorts exclusifs chacune aux niveaux 40/55/75. |
| `data/classes_avancees_rangs.txt` | 240 rangs = 48 × 5 | Actifs ; 120 rangs concernent les classes cibles. |
| `data/mastery_choices.txt` | 36 choix explicites | Stockage de phase 5. Avec les voies et vocations, ils forment 96 combinaisons de choix (16 par classe) ; aucun effet de combat moderne activé. |
| `data/ennemis.txt` | 620 entrées (626 lignes avec l'en-tête et 5 lignes vides) | Statistiques choisies à la ligne de niveau inférieur ou égal le plus proche (`GameManager.gd:728-752,958-972`), puis multiplicateurs globaux et kits codés dans `Combat.gd:1358-1431`. |
| `data/stuff.txt` / `craft.txt` | 461 objets / 461 recettes | Chargés par `ProgressionManager`. Les comptes égaux masquent deux recettes sans objet exact et deux objets sans recette exacte. |

### 3.1 Cohérence des colonnes de `sorts.txt`

**[F]** Le texte et les colonnes ne sont pas deux sources interchangeables :

- Une seule divergence de valeur directe a été trouvée dans les 522 sorts : `Artificier / Glyphe de surcharge`, 22 dans le texte contre 25 en colonne ; le moteur retient 22. Elle est hors périmètre.
- Trois divergences de DoT concernent le périmètre :
  - `data/sorts.txt:35`, Assassin `Poison` : 49/tour dans le texte, 88 en `Debuff_magique` ;
  - `data/sorts.txt:53`, Assassin `Éviscération` : 30/tour dans le texte, 88 en `Debuff_magique` ;
  - `data/sorts.txt:223`, Sylvain `Poison de ronce` : 33/tour dans le texte, 60 en `Debuff_physique`.
  Le moteur utilise les valeurs du texte ; ces colonnes sont donc des données trompeuses, pas la preuve de 88 ou 60 dégâts runtime.
- Dix lignes présentent un type déduit du moteur différent de la colonne numérique dominante. Quatre sont dans le périmètre : Mage `Boule de feu` (`:98`), `Éclair` (`:99`), `Chaîne de foudre` (`:119`) et Heal `Éclat de lumière` (`:171`). Leur valeur est portée par `Degats_physiques` alors que le moteur inflige du magique via le texte ou `magic_class` (`Combat.gd:554-565`).
- Aucune divergence n'a été détectée sur les soins directs de la forme `Restaure/Soigne N PV`. La priorité de la colonne reste néanmoins un risque futur à couvrir par tests.

**Conclusion** : ces incohérences sont des anomalies de maintenance **[F]**, pas des bugs de dégâts supplémentaires démontrés **[H]**. Il faut un test qui compare profil parsé, infobulle et colonnes avant toute édition massive.

---

## 4. Catalogue et identité des six classes

### 4.1 Composition des kits

Les sorts exclusifs de vocation sont comptés séparément. Les pourcentages de types portent sur les sorts de base.

| Classe | Base + exclusifs | Composition de base | Portée moyenne de base | Identité dominante |
|---|---:|---|---:|---|
| Tank | 33 + 12 = 45 | 17 Attaque, 11 Buff, 3 Soin, 2 Debuff | 1,45 | Encaisser, protéger, contrôler au contact |
| Chasseur | 34 + 12 = 46 | 25 Attaque, 4 Buff, 2 Debuff, 2 Invocation, 1 Soin | 6,32 | Tir lointain, zones et balises |
| Assassin | 29 + 12 = 41 | 17 Attaque, 6 Buff, 5 Debuff, 1 Soin | 1,69 | Cible unique, dos, critique et DoT |
| Heal | 31 + 12 = 43 | 18 Soin, 7 Attaque, 6 Buff | 2,52 | Soin direct, régénération, purge et protection |
| Mage | 29 + 12 = 41 | 19 Attaque, 7 Buff, 3 Debuff, **0 Soin** | 5,48 | Dégâts magiques et zones |
| Sylvain | 30 + 12 = 42 | 11 Attaque, 7 Soin, 6 Invocation, 4 Buff, 2 Debuff | 2,27 | Familiers, terrain, relais de soin et poison |

Les recouvrements à surveiller sont Chasseur/Mage sur les zones à distance, Assassin/Chasseur sur les DoT et l'exécution, et Heal/Sylvain sur les soins. Les mécaniques de balise, de dos et d'arbre relais les distinguent suffisamment pour justifier leur conservation.

### 4.2 Déblocages de sorts de base

| Classe | N1 | N10 | N20 | N40 | N60 | N100 |
|---|---:|---:|---:|---:|---:|---:|
| Tank | 3 | 9 | 13 | 19 | 24 | 33 |
| Chasseur | 3 | 6 | 10 | 19 | 26 | 34 |
| Assassin | 3 | 7 | 11 | 18 | 21 | 29 |
| Heal | 3 | 7 | 11 | 17 | 23 | 31 |
| Mage | 3 | 7 | 11 | 16 | 21 | 29 |
| Sylvain | 3 | 7 | 11 | 18 | 23 | 30 |

**[F]** Un build contient au maximum 10 sorts actifs (`Builds.gd:24-26,162-178`). Au niveau 20, le Chasseur a exactement ses 10 sorts de base ; les autres doivent déjà arbitrer. Les nouveaux sorts ne remplacent jamais un sort choisi : ils occupent seulement les places libres (`Builds.gd:253-282`). Les sorts de vocation deviennent accessibles aux niveaux 40/55/75 si la vocation correspondante est active (`Voies.gd:736-758`).

### 4.3 Durabilité comparée à niveau et allocation automatique identiques

**[C]** Calculs reproduisant `classes.txt`, `ClassRules.auto_allocate` et `member_stats`, **sans voie, vocation, talents, passifs, pierres ni équipement**. EHP = PV / (1 − résistance), avec résistance physique `D/(D+100)` et magique `(D/2)/(D/2+100)`, plafond 85 % non atteint ici.

| Classe | PV N1 | Défense N1 | EHP phys. N1 | EHP mag. N1 | PV N100 | Défense N100 | EHP phys. N100 | EHP mag. N100 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Tank | 156 | 31 | 204 | 180 | 567 | 113 | **1 208** | **887** |
| Chasseur | 90 | 14 | 103 | 96 | 272 | 56 | 424 | 348 |
| Assassin | 76 | 10 | 84 | 80 | 249 | 26 | 314 | 281 |
| Heal | 95 | 17 | 111 | 103 | 362 | 40 | 507 | 434 |
| Mage | 66 | 4 | 69 | 67 | 245 | 26 | 309 | 277 |
| Sylvain | 85 | 18 | 100 | 93 | 256 | 36 | 348 | 302 |

Au niveau 100, le Tank possède **3,91×** l'EHP physique et **3,21×** l'EHP magique du Mage. Au niveau 1, ces ratios sont de 2,98× et 2,68×. L'écart de Défense aggrave donc la différence de PV avec le niveau. C'est un écart structurel **[C]**, pas encore la preuve que le Tank domine les combats **[H]** : ses sorts, le positionnement et le type des ennemis doivent être simulés.

Autres repères N100 hors voies/équipement : Force/Intelligence = Tank 79/20, Chasseur 102/24, Assassin 99/22, Heal 20/101, Mage 28/136, Sylvain 30/89.

### 4.4 Premier kit : dégâts directs par PA

**[C]** Cible : Gobelin niveau 1, Défense 5, avant difficulté de partie et ISO. Formule : valeur du texte × (1 + stat/200) × (1 − résistance). Hors critique, dos, zone, variance ±7 %, projection et bonus. Le Gobelin a 240 PV avant réglages.

| Classe | Sort de référence | Coût | Dégâts ou soin par PA |
|---|---|---:|---:|
| Tank | Coup de bouclier | 1 PA | 17,8 dégâts, **+ projection non écrite et 50 % d'étourdissement** |
| Chasseur | Tir précis | 2 PA | 21,3 dégâts, portée 7 |
| Assassin | Lame fatale | 3 PA | 15,4 dégâts ; environ 28,8 dans le dos avec ×1,25 puis critique ×1,5 |
| Assassin | Poison | 2 PA | **73,5 dégâts fixes/PA** sur trois tours |
| Heal | Éclair sacré | 3 PA | 7,1 dégâts |
| Heal | Toucher guérisseur | 3 PA | environ 11,8 soin/PA avec Intelligence 18 et Sagesse 22 |
| Mage | Boule de feu | 4 PA | 13,7 dégâts |
| Mage | Éclair | 3 PA | 10,6 dégâts/cible, jusqu'à 2 cibles, 3 lancers/tour |
| Sylvain | Ronce | 2 PA | 11,6 dégâts |

Le Heal est volontairement moins offensif. Le Tank est en revanche à la fois le plus durable, deuxième en dégâts directs/PA hors dos et DoT, et doté d'un soin, d'un buff d'équipe et d'un contrôle dès le niveau 1. L'Assassin a le pire rapport dégâts directs/PA hors dos, mais le meilleur budget de DoT. Ces deux cas sont prioritaires.

---

## 5. Analyse par classe

### 5.1 Tank — identité solide, mais trop de puissance initiale et des effets cachés

**Constats [F][C]**

- Le kit initial cumule 156 PV, Défense 31, Coup de bouclier à 1 PA, Protection +15 % défense équipe, Soin de combat 24 PV. Il n'a pas le coût d'opportunité d'une spécialisation défensive pure.
- `Combat.PUSH` ajoute `Coup de bouclier = 1`, `Tremblement de terre = 1`, `Coup écrasant = 2` (`Combat.gd:11-25,581-587`). Les textes correspondants (`data/sorts.txt:2,22,29`) ne mentionnent pas ces projections.
- Une collision inflige `15 × cases restant à parcourir + niveau/3` à la cible et à l'entité bloquante (`GameManager.gd:3894-3926`). Au niveau 1, Coup de bouclier contre un mur vaut donc environ **17,8 + 15 = 32,8 dégâts** sur la cible principale, jusqu'à 15 sur une seconde entité, plus 50 % d'étourdissement, pour 1 PA.
- `Rempart` rang 7 + `Sentinelle` rang 5 cumule +22 % Défense, +14 % PV, +7 % résistance magique, 15 % de conversion Défense→Force et 35 % de résurrection. L'immunité aux altérations de départ reste à 1 tour car `Voies.total_bonus` prend le maximum pour cette clé (`Voies.gd:604-620`).
- `Briseur` rang 7 + `Berserker` rang 5 cumule +17 % dégâts physiques, +14 % dégâts généraux, +11 % critique, +6 % vol de vie et +1 PA, avant talents/style/équipement.

**Appréciation** : la complémentarité Rempart/Briseur est pertinente. Le problème est la lisibilité et le budget initial, pas la mécanique de projection elle-même.

**Propositions** :

1. Conserver les projections, mais les écrire dans `Effet` ou dans une table unique utilisée aussi par l'infobulle ; ajouter un test de collision.
2. Mesurer Coup de bouclier en terrain ouvert et contre mur avant de changer sa valeur. Si le ratio dépasse la cible de 2× un sort direct équivalent, ajuster le coût, la chance d'étourdissement ou les dégâts de collision, pas les trois au hasard.
3. Simuler Rempart/Sentinelle et Briseur/Berserker séparément ; ne pas moyenner les quatre vocations dans un seul coefficient.

### 5.2 Chasseur — excellente identité de placement, mais présent dans tous les trios à bonus spécifique

**Constats [F][C]**

- Tir précis porte à 7 dès le niveau 1 et fait 21,3 dégâts/PA dans le cas de référence. Volée de flèches et les balises donnent une vraie identité de zone.
- Trois balises maximum ; une zone qui en touche une se réplique autour de toutes les autres. Une même cible peut être touchée par la zone originale + une zone par balise, soit **jusqu'à 4 impacts** (`GameManager.gd:2941-2949,3040-3061`). C'est conditionnel au placement, donc cohérent avec la direction tactique.
- `Faucon` rang 7 + `Sniper` rang 5 donne +13 % physique, +17 % critique, +3 portée et +1 PA. Avec l'allocation automatique niveau 100, la critique de base est 5 % + 86/400 = 26,5 % ; le build porte ce total à 43,5 % avant autres sources, sous le plafond de 60 %.
- Seulement deux trios 100 % classes cibles ont un bonus de trio : `Assassin–Chasseur–Sylvain` et `Tank–Chasseur–Heal`. Tous deux incluent le Chasseur et donnent des dégâts (`ProgressionManager.gd:2350-2361`).

**Appréciation** : les balises doivent être préservées car elles récompensent la préparation du terrain. En revanche, le Chasseur risque de devenir un pick obligatoire pour des raisons de table de synergies plutôt que pour son gameplay.

**Propositions** :

1. Mesurer les 4 impacts maximaux, mais ne pas nerfer les balises sans comparer des placements ratés et réussis.
2. Réaffecter certaines synergies de trio actuellement inaccessibles en roster limité vers des trios sans Chasseur, en privilégiant contrôle, soin et placement plutôt qu'une nouvelle augmentation uniforme des dégâts.
3. Vérifier le plafond de critique dans les builds Sniper + talents + style ; le plafond de 60 % limite déjà la dérive.

### 5.3 Assassin — le DoT domine le budget d'action et les spécialisations l'amplifient

**Constats [F][C]**

- À chaque début de tour, poison/saignement/brûlure appelle `_apply_damage` avec une valeur fixe, un attaquant vide et le type `dot` (`GameManager.gd:1455-1463`). Il n'y a ni Force/Intelligence, ni résistance, ni esquive.
- Poison : 49 × 3 = **147 dégâts fixes pour 2 PA** (`data/sorts.txt:35`). C'est 61,25 % des 240 PV du Gobelin de référence avant réglages, ou environ 49 % de ses 302 PV en difficulté Normal. Sur la même cible survivant trois tours, son total/PA est 4,8× celui de Lame fatale hors dos et 2,55× celui de Lame fatale dans le dos.
- Les statuts de même identifiant ne s'empilent pas : `Combat.add_status` conserve la durée et la valeur maximales (`Combat.gd:134-142`). Les immunités, purges, la mort de la cible et le temps de tick sont donc de vrais contre-jeux à conserver.
- `Venin` rang 7 + `Alchimiste` rang 5 donne +58 % poison. Le style Empoisonneur ajoute +15 % et un objet `Venin +10 %` porte le total à +83 %. Au moins cinq sorts d'altération sont disponibles pour activer le style.
- Exemple niveau 100, Poison niveau 10, variante de voie +25 % : tick de base arrondi à 94. Avec +58 %, 148 par tick, soit **444 en 3 ticks** ; avec +83 %, 172 par tick, soit **516**. Venin tenace ajoute un tick : **592 ou 688**. Coût inchangé : 2 PA. Sur un Gobelin niveau 100 à 990 PV avant difficulté/ISO, 516 représente 52 % de ses PV et 688 environ 70 %.

**Appréciation** : c'est le déséquilibre structurel le plus net du commit. L'identité poison ne nécessite pas de supprimer les dégâts fixes, mais son prix et ses multiplicateurs doivent être budgétés ensemble.

**Propositions** :

1. Choisir une cible de budget, par exemple un total DoT/PA entre 1,5× et 2× celui d'un sort direct équivalent sur une cible qui survit à tous les ticks. À niveau 1, cela implique de réduire fortement la valeur ou d'augmenter le coût ; une piste de test est 20–25/tour ou 4 PA au lieu des valeurs actuelles, sans préjuger du réglage final.
2. Plafonner les bonus de poison ou leur appliquer une décroissance additive au lieu de laisser voie + vocation + style + objet se cumuler sans limite.
3. Conserver la non-cumulabilité des statuts, les purges et les immunités. Évaluer aussi Pandémie et les DoT de zone, pas uniquement Poison.

### 5.4 Heal — rôle indispensable, mais mise à l'échelle des petits soins et survivabilité à encadrer

**Constats [F][C]**

- 18 des 31 sorts de base sont des soins. Son attaque initiale ne fait que 7,1 dégâts/PA : le déficit offensif est cohérent avec son rôle.
- Les soins directs utilisent `(1 + Intelligence/300) × (1 + Sagesse/300)` (`StatEffects.gd:61-62`, `GameManager.gd:2831-2845`). La régénération posée restaure sa valeur fixe au début du tour (`GameManager.gd:1462-1463`), sans ces multiplicateurs.
- `scale_value` garantit au moins +1 par niveau de sort (`Combat.gd:1034-1049`). À niveau 10, le multiplicateur nominal est 1,54, mais Bénédiction de vie passe de 7 à **16 PV/tour**, soit ×2,286 ; sur trois tours, 21 → **48 PV** pour 2 PA.
- `Sanctuaire` rang 7 + `Grand prêtre` rang 5 donne +32 % soins, +9 % PV, +1 PA et 60 % de résurrection. Avec Second souffle de l'arbre commun (+25 %), la résurrection atteint 85 % une fois par combat, avant autres sources.

**Appréciation** : le Heal doit rester le meilleur soigneur, mais les petits effets ne devraient pas croître deux à trois fois plus vite que le multiplicateur annoncé sans décision explicite. La résurrection très élevée peut allonger les combats et doit être mesurée avec la montée des dégâts ennemis après le tour 14.

**Propositions** :

1. Décider si le bonus minimal additif est conservé ; dans ce cas, l'afficher et le budgéter séparément des +6 %/niveau.
2. Aligner la règle de mise à l'échelle des régénérations avec celle des soins directs, ou documenter pourquoi elles sont des effets fixes.
3. Tester Sanctuaire/Grand prêtre avec et sans Second souffle, notamment contre des boss en seconde phase et après le tour 14.

### 5.5 Mage — dégâts magiques et zones clairs, colonnes de données à fiabiliser

**Constats [F][C]**

- Intelligence 136 au niveau 100 hors voies/équipement, la plus élevée des six. EHP physique 309 et magique 277 : le canon de verre est bien réel.
- Éclair peut toucher deux cibles jusqu'à trois fois par tour. Dans le cas de référence, deux lancers à 3 PA peuvent produire quatre impacts, environ 127 dégâts au total si quatre cibles valides sont disponibles. C'est conditionnel au groupement ennemi.
- `Boule de feu`, `Éclair` et `Chaîne de foudre` portent leurs valeurs en `Degats_physiques` alors que le moteur inflige du magique (`data/sorts.txt:98-99,119`). Le type runtime est cohérent grâce à `magic_class` et au texte ; les colonnes sont trompeuses.
- `Pyromancien` rang 7 + `Archimage` rang 5 donne +28 % magie, +10 % dégâts généraux, +7 % critique et +1 PA. `Givre` + `Chronomancien` donne une option complètement différente : +10 % PV, +10 % résistance magique, +1 PA, +1 PM et 30 % de résurrection.

**Appréciation** : les deux voies sont complémentaires. Le recouvrement avec le Chasseur doit être arbitré par le coût en PA, la zone et la durabilité, pas seulement par les dégâts de base.

**Propositions** :

1. Corriger les colonnes de type après avoir figé des tests de parseur ; ne pas changer les valeurs runtime par effet de bord.
2. Comparer Pyromancien/Archimage à Faucon/Sniper sur cible unique et groupe, à équipement équivalent.
3. Conserver l'absence de soin de base du Mage comme choix d'identité ; ne pas lui ajouter un soin générique pour compenser un problème de dégâts.

### 5.6 Sylvain — mécanique riche, sources d'invocations fragmentées et mise à l'échelle incomplet

**Constats [F]**

- Six sorts d'invocation de base et sept sorts de soin ; trois familiers hors terrain au maximum et une invocation de créature par tour (`GameManager.gd:2127-2130`, `Combat.gd:1247-1253`).
- L'arbre est unique, bloque la vue et relaie le même soin aux alliés **et invocations** autour de lui (`Combat.gd:1445-1448`, `GameManager.gd:2848-2911`). C'est une identité de placement à préserver.
- Les PV et la Force des invocations héritent du niveau du Sylvain, de son Intelligence et du niveau du sort ; Défense, Agilité, PA et PM restent fixes (`GameManager.gd:2957-2965`). **[H]** Leur durabilité relative peut donc décroître face aux ennemis qui montent jusqu'au niveau 150.
- Les fiches et le moteur divergent :

| Invocation | Texte de `sorts.txt` | Moteur `Combat.SUMMONS` |
|---|---|---|
| Archer Sylvestre (`:217`) | 4 PA / 3 PM | 3 PA / 3 PM |
| Loup Spectral (`:231`) | 4 PA / 3 PM | 4 PA / 4 PM |
| Sarriette (`:236`) | 4 PA / 3 PM | 4 PA / 3 PM |
| Ent de Combat (`:240`) | 4 PA / 3 PM | 3 PA / 2 PM |
| Tronc (`:244`) | 4 PA / 3 PM | 4 PA / 2 PM |

- `invocations.txt` donne par exemple le Golem de Pierre à 150 PV/10 Attaque/30 Défense/4 PA/3 PM, contre 300 PV/25 Force/70 Défense/3 PA/2 PM dans le moteur. `sorts_invocations.txt` décrit quatre capacités par créature, alors que chaque entrée `SUMMONS` alimente généralement une seule attaque via `summon_spells`.
- `Ronces` rang 7 + `Rose noire` rang 5 donne +41 % poison et +23 % magie ; `Gardien` + `Esprit des bois` donne +30 % invocations. Ces bonus s'ajoutent aux problèmes de DoT et de mise à l'échelle des familiers.

**Appréciation** : le Sylvain ne peut pas être équilibré en éditant seulement les TXT d'invocation. Il faut choisir une source canonique et aligner fiches, statistiques et sorts réels.

**Propositions** :

1. Faire de `Combat.SUMMONS` la source temporaire documentée ou migrer vers un chargeur unique ; dans les deux cas, supprimer les doubles vérités.
2. Aligner les PA/PM affichés et tester la survie des familiers aux niveaux 1/32/65/100/150.
3. Mesurer la part de dégâts et de soins apportée par trois familiers et par l'arbre relais, afin de conserver une contribution significative sans économie d'action gratuite dominante.

---

## 6. Talents, spécialisations, rangs et builds

### 6.1 Budget au niveau 100

| Levier | Budget [F] | Commentaire |
|---|---:|---|
| Capital de caractéristiques | 198 points | 2/niveau ; coûts A/B/C de 1/2/3 selon affinité et nombre déjà investi (`ClassRules.gd:91-145,198-259`). PA/PM/PO achetables jusqu'à +3 chacun, 4 points/niveau. |
| Points de sort | 297 points | 45 pour passer un sort de 1 à 10. **6 sorts maximisés = 270, reste 27**, pas 5 + 72 comme l'indiquent certains commentaires. |
| Arbre de talents commun | 18 points | Débloqué au niveau 15, un point tous les 5 niveaux ; 37 points pour tout débloquer (`TalentTree.gd:19-45,172-180`). |
| Points de voie | 49 points | Voie complète 30 + vocation complète 16 = 46, reste 3 (`Voies.gd:32-40,445-472`). |
| Passifs | 3 emplacements | Ouverts aux niveaux 10/15/20, 20 passifs conditionnels communs (`Passives.gd:18-65`). |
| Builds / sorts actifs | 3 builds / 10 sorts | Niveaux de sort partagés ; équipement, talents, voie et choix de maîtrise copiés par build (`Builds.gd:1-26`). |

Les six classes cibles commencent avec 6 PA/4 PM dans `classes.txt`. Les paliers de classe ajoutent ensuite +1 PA entre les niveaux 70 et 90 selon la classe ; Chasseur, Assassin et Sylvain gagnent aussi +1 PM à 60/40/70 respectivement.

### 6.2 L'arbre commun peut gommer les identités

**[F]** Un build possible avec exactement 18 points combine Vétéran, Coup critique, Fureur, toute la branche Puissance et Action bonus : +30 % dégâts, +5 % critique, +15 % PV, +10 % soins, +25 % résurrection et +1 PA. Il est accessible à toutes les classes.

**[H]** Si ce build domine les simulations, les différences de classes seront réduites à leurs sorts et leurs stats de base. Il faut mesurer son taux de choix et privilégier des talents conditionnels ou des affinités de classe plutôt que d'ajouter une nouvelle couche de bonus généraux.

### 6.3 L'allocation automatique dilue les points de sort hors du build

**[F]** `auto_spells` parcourt `spells_of(classe)`, donc tous les sorts débloqués, sans filtrer `Builds.active_spells` (`ProgressionManager.gd:1712-1746`). Il privilégie les sorts principaux, puis le niveau le plus bas et le plus récent. Des sorts absents des dix emplacements actifs peuvent consommer des points et réduire `spell_points_free`.

**Proposition** : limiter l'allocation automatique aux sorts du build actif, tout en laissant le choix manuel libre. Critère : zéro point automatique dépensé sur un sort inactif ; à niveau 100, comparer la puissance du build automatique à une répartition manuelle de référence.

### 6.4 Anomalie de réinitialisation des vocations

**[F]** `Voies.lower` interdit de descendre sous le rang 4 lorsqu'une classe avancée est active, mais `Voies.reset` vide tous les rangs et met `adv_rank = 0` tout en conservant `adv` (`Voies.gd:556-575`). Or :

- `spell_allowed` vérifie seulement l'identifiant de vocation, pas le rang de la voie (`:742-745`) ;
- `efficiency_for` continue d'appliquer le renfort de vocation tant que `adv` et la voie principale correspondent (`:293-300`) ;
- `adv_block` exige pourtant le rang 4 pour choisir une vocation (`:748-758`).

Après reset, le héros peut donc conserver sorts exclusifs et renfort de vocation avec une voie principale rang 0, en contradiction avec les deux autres règles. **C'est un invariant cassé vérifié statiquement**, à couvrir avant tout équilibrage des rangs.

### 6.5 Styles historiques et maîtrise moderne

**[F]** Les styles ne sont plus la progression cible de Zimut 2.0, mais leurs bonus restent actifs jusqu'à migration explicite, comme le demande `docs/zimut2/phase5/README.md`. Il ne faut pas les supprimer brutalement. En revanche, toute simulation du système actuel doit les inclure ; toute simulation du futur système devra les isoler pour éviter une double progression.

---

## 7. Progression des héros et déblocages

### 7.1 Calendrier Zimut 2.0

| Niveau joueur | Recrutement | Places d'équipe | Limite ennemie |
|---:|---|---:|---:|
| 1 | 1 héros initial | 1 | 2 |
| 6 | +1 choix | 1 | 2 tant que solo |
| 10 | — | 2 | 3 en duo |
| 12 | +1 choix | 2 | 3 |
| 18 | +1 choix | 2 | 3 |
| 20 | — | 3 | 4 en trio |
| 24 | +1 choix | 3 | 4 |
| 30 | +1 choix, six classes disponibles | 3 | 4 |

Source du calendrier : `HeroUnlock.gd:21-32,40-48,61-97`. Le bonus d'équipe réduite est ×1,5 en solo et ×1,2 en duo sur XP et or (`ClassRules.gd:69-74`, `ProgressionManager.gd:2460-2487`) ; le joueur reçoit ×1,10 (`ProgressionManager.gd:2275-2280`). Tank et Heal ont ×1,10 d'XP de classe, Chasseur ×1,00, Assassin/Mage/Sylvain ×0,95 (`ClassRules.gd:98-145`).

**[F]** `ensure_roster` crée néanmoins les entrées des 12 classes (`ProgressionManager.gd:1835-1864`) et `award_xp` distribue à toutes sans tester `HeroUnlock.eligible` (`:2283-2313`). Les classes verrouillées ou hors roster limité reçoivent donc aussi 5 % d'XP de banc (`ClassRules.BENCH_XP_RATIO = 0.05`). Le commentaire à `ProgressionManager.gd:2290` dit 10 %, ce qui est incorrect.

**[H]** Cela peut créer une montée en puissance transparente des futurs recrutements et réduire le sens du déblocage. Il faut décider si c'est un rattrapage volontaire ; si oui, le documenter et le limiter aux six classes éligibles, sinon filtrer les classes inéligibles.

### 7.2 Courbe XP et creep de difficulté

**[C]** Estimation avec `combats_for_level`, multiplicateur de classe 1,0, une victoire de frontière par combat et niveau moyen suivi sans replay/défaite :

| Niveau héro | Combats cumulés estimés | Niveau ennemi théorique `héro + victoires/25` |
|---:|---:|---:|
| 10 | 40 | 11 |
| 20 | 106 | 24 |
| 30 | 199 | 37 |
| 40 | 331 | 53 |
| 50 | 521 | 70 |
| 60 | 793 | 91 |
| 70 | 1 183 | 117 |
| 80 | 1 740 | 149 |
| 81 | 1 807 | **150** |
| 100 | 3 667 | **150** |

La formule est dans `ProgressionManager.gd:2030-2042`, plafond héro 100 / ennemi 150 dans `ClassRules.gd:33-37`. À niveau héro 100 fixé, 1 250 victoires cumulées suffisent théoriquement à atteindre le plafond ennemi ; dans la trajectoire précédente, il est atteint bien plus tôt, vers le niveau 81.

**[H]** Si les victoires réelles suivent cette trajectoire, les vingt derniers niveaux se jouent contre des ennemis de 50 niveaux supérieurs. Les multiplicateurs de classe, les défaites, les rejouables et les combats d'Aventure modifient cette estimation. Il faut une simulation longue avec taux de victoire, pas conclure uniquement à partir de la formule.

**Proposition** : plafonner le creep par rapport au niveau héro, par exemple niveau ennemi ≤ niveau moyen + 15–20 jusqu'au niveau 90, ou ralentir le creep après 60. Conserver le plafond 150 pour du contenu explicitement post-100.

### 7.3 Défaite et rejouabilité

**[F]** Une défaite donne 15 % d'XP, aucun loot et aucun recul de frontière (`ProgressionManager.gd:2566-2589`). Les combats déjà gagnés peuvent être rejoués : ils donnent loots et ressources, 60 % de l'or, et une XP modifiée par le facteur de niveau, sans incrémenter `victories` (`:2446-2487`). L'XP de bas niveau est réduite jusqu'à 10 %, mais les tirages d'objets restent présents.

**[H]** Répéter des défaites rapides ou des rejouables faciles peut devenir une stratégie de progression sans risque. Le farm est partiellement voulu (« rejouer sert à farmer les objets », `:2078-2081`) ; il faut mesurer son efficacité plutôt que le supprimer.

---

## 8. Difficulté des combats et progression des ennemis

### 8.1 Multiplicateurs réels

**[F]** Hors difficulté de partie : PV ennemis ×3, attaque ×1,5 (`GameManager.gd:64-78,734-752`). Boss : PV supplémentaires ×1,2, attaque ×0,85, Défense ×1,5, +1 PA/+1 PM et régénération 8 (`GameManager.gd:817-847`). Sous 50 % PV, le boss gagne une fois +30 % dégâts, +1 PA et +1 PM (`:3732-3744`). Après le tour 14, les ennemis gagnent +10 % dégâts par tour supplémentaire (`:1434-1435`).

| Difficulté de partie | PV | Attaque | Produit PV × attaque |
|---|---:|---:|---:|
| Facile | 1,00 | 1,00 | 1,00 |
| Normal (défaut nouvelle partie) | 1,26 | 1,26 | 1,59 |
| Difficile | 1,65 | 1,32 | 2,18 |
| Enfer | 2,145 | 1,55 | 3,32 |

Source : `GameSettings.gd:12-24`, sauvegarde initialisée à Normal dans `ProgressionManager.gd:846-854`.

### 8.2 Courbe d'ennemis non monotone et sauts de PA

**[F]** Vingt-et-un reculs de PV ont été trouvés sur vingt types, tous entre paliers de `ennemis.txt`. Exemples :

- Gobelin : 80/81/76 PV aux niveaux 1/5/10 (`data/ennemis.txt:2-4`), soit −6,2 % de 5 à 10 ;
- Dragonnet : 154/147/130 (`data/ennemis.txt:98-100`), soit −15,6 % de 1 à 10 ;
- Troll : 176/177/164 (`data/ennemis.txt:130-132`), avec le même recul à 10.

Comme le moteur prend la ligne de niveau inférieur ou égal le plus proche, chaque recul est effectif à partir de son palier jusqu'à la ligne suivante : par exemple, le palier 10 s'applique aux niveaux 10–14 (`GameManager.gd:958-972`).

**[F]** Les seuils d'action créent des pics :

- niveau 15 : Squelette 2→3 PA (`data/ennemis.txt:36-37`) ;
- niveau 25 : Gobelin 2→3 (`:6-7`), Loup 3→4 (`:70-71`) ;
- niveau 35 : Dragonnet 4→5 (`:104-105`) ;
- niveau 45 : Troll 3→4 (`:138-139`) ;
- niveau 65 : Gobelin 3→4 (`:14-15`), Squelette 3→4 (`:46-47`), Dragonnet 5→6 (`:110-111`).

**Proposition** : imposer la monotonie des PV/Attaque/Défense sauf palier narratif explicite, et lisser ou annoncer les seuils de PA. Critère : aucun recul involontaire ; variation de taux de victoire autour de chaque seuil ≤ 10 points après lissage.

---

## 9. Économie, équipement, loots et récompenses

### 9.1 Loots et craft

**[F]** Un combat normal donne 1–3 objets, un boss 3–4 ; le premier objet de boss est rare ou mieux (`ProgressionManager.gd:4264-4276`). Raretés normales : 62/26/10/2 % ; premier loot de boss : 0/45/40/15 %. Multiplicateurs de stats : 1,00/1,15/1,30/1,50, avec 0/0/1/2 bonus aléatoires (`ItemRules.gd:27-46,70-88`).

Les ressources sont tirées avec poids Fer 4/Bois 3/Cuir 3/Magie 2/Venin 1. Or de victoire : `(50 + 10 × niveau) × (3 si boss) × bonus_équipe` (`ProgressionManager.gd:4280-4302,2483-2487`).

La rareté de craft déterministe est commune <34, rare 34–66, épique 67–89, légendaire ≥90 (`ProgressionManager.gd:1258-1268`). Le rang d'objet maximal 10 applique un facteur nominal de **2,08** (`1 + 0,12 × 9`), avec arrondi supérieur et minimum +1 par stat (`ProgressionManager.gd:1333-1350`). La montée en rang consomme des ressources du rang cible.

### 9.2 Deux recettes cassées et des fallbacks silencieux

**[F]** Le croisement exact `(Type, Nom)` donne :

- 461 objets et 461 recettes ;
- aucune clé dupliquée dans chaque table ;
- **2 recettes sans objet exact** : `Arme (1 main) / Épée du roi` (`data/craft.txt:12`) et `Bouclier / Bouclier du roi légendaire` (`:113`) ;
- **2 objets sans recette exacte** : `Hache (1 main) / Hache de guerre` et `Hache (1 main) / Hache du berserker`, à documenter comme butin exclusif ou à compléter.

`forged_item` cherche d'abord type+nom+niveau, puis nom seul, puis crée un objet vide (`ProgressionManager.gd:1230-1255`). Pour les deux recettes citées, aucun objet du même nom n'existe : le fallback produit donc un objet sans stats de base, avec seulement les bonus aléatoires de rareté, tout en consommant ressources et or via `craft_item` (`:1421-1445`).

**Priorité P0** : ajouter les objets sources ou corriger les recettes, et faire échouer explicitement toute recette sans source au lieu de fabriquer un objet vide. Critère : 100 % des recettes ont une source exacte, type/nom/niveau cohérents et somme de stats de base >0.

### 9.3 Effets d'objets et optimisation automatique

**[F]** Les 76 lignes avec effet spécial, réparties en 24 libellés, sont reconnus par une reproduction statique de `ItemRules.parse_effect` (`ItemRules.gd:116-146`). Aucun effet actuel non parsé n'a été trouvé.

`ItemRules.power` sert à `auto_equip`, avec Vitalité pondérée 0,34 et 4 points par clé d'effet parsée (`ItemRules.gd:91-100`, `ProgressionManager.gd:4488-4535`). **[H]** Ce score unique ne connaît ni le rôle de la classe ni les seuils de résistance/critique ; il peut produire un équipement globalement puissant mais tactiquement mauvais. Il faut comparer l'équipement automatique à des builds manuels Tank/Heal/Mage avant de modifier la pondération.

### 9.4 Boucles de farm à mesurer

**[F]**

- Groupes d'Aventure : réapparition après 12 pas (`AdventureMobs.gd:13-20,175-212`).
- Donjons : 4 salles, effectifs 3/4/4/4, bonus de dégâts 0/6/12/0 %, répétables et défaite sans reset (`Dungeons.gd:5-11,21-32`).
- Récompenses standard partagées entre modes, sans avancer la campagne Tactique (`ProgressionManager.gd:166-168,2451-2487`).
- Coffre de salle ISO : `15 + 3 × niveau + 5 × salle` or +1 ressource R2 (`IsoCombat.gd:661-681`), en plus des récompenses standard et de fin de donjon.

**[H]** Le donjon de plus bas palier répétable ou les rejouables peuvent devenir la meilleure source d'équipement par minute et rendre la frontière triviale. Conserver les premières récompenses complètes ; si la mesure confirme la dominance, appliquer une décroissance sur les répétitions plutôt que supprimer le farm.

---

## 10. Stratégies dominantes et complémentarité d'équipe

### 10.1 Synergies de classes dans le roster limité

**[F]** Sur les 20 trios possibles avec les six classes, **9 ne déclenchent aucun bonus**. Seulement deux ont un bonus spécifique de trio, tous deux avec le Chasseur. Les duos cibles sont Tank+Heal (+10 % Défense), Chasseur+Assassin (+8 % dégâts), Tank+Mage (+10 % résistance magique).

`Combat.add_status` prenant le maximum pour un même statut, Chasseur+Assassin `Traque` +8 % et le trio `Meute` +12 % donnent **+12 %, pas +20 %** (`Combat.gd:134-142`, `GameManager.gd:1228-1246`).

**Proposition** : réviser la table existante pour donner une identité à davantage de trios sans Chasseur. Critère : au moins six identités de trio distinctes, aucune classe présente dans plus de la moitié des bonus cibles, et écart de taux de victoire ≤ 15 points entre trios viables dans la matrice de test.

### 10.2 Registre des stratégies à surveiller

| Stratégie | Fait vérifié | Évaluation |
|---|---|---|
| Poison Assassin puis buffs poison | DoT fixe + cumuls de rangs/style/objet | **Dominance structurelle confirmée [F][C]**, ampleur runtime à mesurer |
| Tank contre les murs | Projection codée en dur + collision fixe | **Effet caché confirmé [F]**, dominance à mesurer |
| Chasseur dans tous les trios à bonus | Table de synergies | **Biais de composition confirmé [F]** |
| Build commun offensif/Puissance | Même arbre et 18 points pour tous | **[H]** uniformisation des classes |
| Solo carry | ×1,5 XP/or, 2 ennemis, recrutement joueur ×1,1 | **[H]** montée rapide d'un carry et des déblocages |
| Replay/Aventure/donjon répété | Loots sans creep de frontière | **[H]** farm supérieur à la frontière |
| Relance ISO + défaite sans recul | Placement aléatoire relançable, XP de consolation | **[H]** rechargements abusifs de position et d'issue |
| Allocation automatique | Points dépensés hors build | **Faiblesse automatique confirmée [F]**, pas une stratégie dominante volontaire |

---

## 11. Tactique contre Aventure ISO

| Aspect | Tactique | Aventure ISO | Conséquence |
|---|---|---|---|
| Grille | 10×10 (`GameManager.gd:29-31`) | Carte dans un cadre 16×16, 40–150 cases libres ; salles selon leur layout (`IsoCombat.gd:27-30,85-106`) | Portées et placement ne sont pas comparables directement |
| Effectif | 4 au maximum, limite progressive 2/3/4 | +1 monstre si groupe <4, puis limite d'équipe (`IsoCombat.gd:324-338`) | jusqu'à ×1,8 PV totaux pour 2→3, ×1,6 pour 3→4, avant modificateurs de familles procédurales |
| PV ennemis | Multiplicateurs de base/difficulté | **×1,2 supplémentaires** pour tous, y compris procéduraux (`:335-337`) | même effectif = +20 % PV |
| Bestiaire | Types de `ennemis.txt` | Mélange de 6 familles procédurales (`Bestiaire.gd:11-19,109-158`) | PV/Attaque/Défense/PA/PM et kits changent |
| Règles dynamiques | Désactivées par défaut | +1 PM ennemi/tour, +2 pour Loup ; zones préparées (`GameManager.gd:1445-1447`, `TurnManager.gd:125-164`) | économie d'action et contrôle supplémentaires |
| Zones différées | Sorts `[annonce]` | IA peut préparer une zone 3×3, rayon 2 pour boss ; base = Force ×1,35 (`GameManager.gd:1787-1841`) | un tour pour sortir, mais danger accru en groupe |
| Placement | Positions de camp | Positions aléatoires pour tous, puis choix parmi 2 cases de départ/héros (`IsoCombat.gd:785-945`) | variance de départ et affinités de rencontre |
| Relance | Absente | Bouton `Relancer` sans compteur ni coût (`:930-977`) | **[H]** recherche d'un départ favorable |
| Récompenses | Standard | Standard + coffres/bonus de donjon | comparaison économique nécessaire |

Le total de PV ISO se calcule après les plafonds d'équipe. Exemple : en duo, un groupe de 2 passe à 3 sans être plafonné, soit 3/2 × 1,2 = **×1,8 PV totaux** par rapport au Tactique ; en solo, la limite 2 absorbe l'ajout et il reste ×1,2.

### Incohérence secondaire du bestiaire ISO

**[F]** Les familles appliquent notamment Golem −1 PM, Élémentaire/Spectre +1 PM et Sentinelle −9 PM (`Bestiaire.gd:12-18`). Les règles dynamiques ajoutent ensuite +1 PM à chaque ennemi (`GameManager.gd:1445-1447`). Par rapport à la fiche de base sans règles dynamiques, Élémentaire/Spectre cumulent donc +2 PM, le −1 du Golem est compensé et la Sentinelle remonte de 0 à 1 PM. Par rapport à un ennemi normal soumis aux mêmes règles dynamiques, le différentiel de famille reste toutefois de −1/0/+1 PM. Il faut documenter ces deux références de comparaison et tester les familles séparément.

### Recommandation ISO

Ne pas aligner artificiellement les deux modes sur une seule grille. En revanche, publier un budget de menace commun : effectif, PV totaux, PA/PM, dégâts différés et récompenses. Limiter la relance initiale à un essai ou utiliser une graine stable par rencontre si la simulation confirme ces rechargements abusifs.

---

## 12. Registre consolidé des anomalies

| ID | Pri. | Constats vérifiés et références | Action attendue |
|---|---|---|---|
| A01 | P0 | DoT fixes sans stat/résistance (`GameManager.gd:1455-1463`) ; Poison 147/2 PA (`data/sorts.txt:35`) | Budget DoT et scénario S01/S02 |
| A02 | P0 | Projections Tank absentes des textes (`Combat.gd:11-25` ; `data/sorts.txt:2,22,29`) et collision (`GameManager.gd:3894-3926`) | Source unique + S03 |
| A03 | P0 | `Venin+Alchimiste` +58 % poison, style/objet jusqu'à +83 % (`data/voies_talents.txt`, `data/classes_avancees_rangs.txt`, `Styles.gd:33-40`) | Plafond/décroissance + S02 |
| A04 | P0 | Deux recettes sans source, fallback objet vide (`data/craft.txt:12,113` ; `ProgressionManager.gd:1230-1255`) | Corriger données et refuser fallback silencieux + S10 |
| A05 | P1 | `scale_value` donne au moins +1/niveau (`Combat.gd:1034-1049` ; `data/sorts.txt:156,220`) : poison d'Épine 5→14/tick (×2,8), Bénédiction 21→48 (×2,286) | Documenter/budgéter + S04 |
| A06 | P1 | Reset conserve vocation et renfort avec voie rang 0 (`Voies.gd:556-575,293-300,742-758`) | Rétablir invariant + S15 |
| A07 | P1 | `auto_spells` ignore les sorts actifs (`ProgressionManager.gd:1712-1746`) | Filtrer le build + S14 |
| A08 | P1 | XP de banc pour les 12 classes, y compris inéligibles (`ProgressionManager.gd:1835-1864,2283-2313`) | Décider et documenter le rattrapage + S07 |
| A09 | P1 | Creep ennemi jusqu'à 150 (`ProgressionManager.gd:2030-2042`) ; mur théorique vers héro 81 **[C][H]** | Simulation longue + S08 |
| A10 | P1 | TXT d'invocations non chargés ; stats et PA/PM divergents (`Combat.gd:1434-1500` ; `data/sorts.txt:217-244`) | Source canonique + S13 |
| A11 | P2 | Colonnes de sorts divergentes (`data/sorts.txt:35,53,98-99,119,171,223`) | Tests parseur/colonnes, sans changer le runtime par effet de bord |
| A12 | P1 | 21 reculs de PV et sauts de PA (`data/ennemis.txt:2-4,98-100,130-132` et seuils 15/25/35/45/65) | Monotonie et lissage + S09 |
| A13 | P1 | ISO : +20 % PV, effectif, PM, bestiaire, zones et relance illimitée (`IsoCombat.gd:324-345,930-977`) | Budget commun + S12 |
| A14 | P1 | 9/20 trios sans bonus ; Chasseur dans les deux bonus de trio (`ProgressionManager.gd:2334-2361`) | Rééquilibrer la table + S06 |
| A15 | P1 | PM de familles ISO modifiés par les règles dynamiques (`Bestiaire.gd:12-18` ; `GameManager.gd:1445-1447`) | Priorité de règles explicite + S12 |
| A16 | P2 | Commentaires 5 sorts max +72 alors que 6×45=270, reste 27 (`ClassRules.gd:38-41`, `ProgressionManager.gd:1531-1534`, `EQUILIBRAGE.md:10`) | Corriger la documentation |
| A17 | P2 | Documentation historique dérive : README 3 classes/6 sorts (`README.md:66-71`), GUIDE 8 classes/ancienne cadence (`GUIDE_CLASSES.md:3,16`), CLASSES_AVANCEES annonce 40 vocations contre 48 (`CLASSES_AVANCEES.md:3` ; `data/classes_avancees.txt`), textes ISO 10×10 contre cadre 16 (`AVENTURE_ISO.md:119,170` ; `IsoCombat.gd:27-30`) | Générer les chiffres depuis le commit ou les dater |
| A18 | P2 | `dot_will_kill` lit `pv`, absent des entités de combat qui utilisent `current_pv` ; les tests existants injectent un `pv` synthétique. `dot_damage_preview` additionne un tick, cohérent avec son commentaire « prochain tour » (`GameManager.gd:424-432,544-545,745-746,2730-2743` ; `tests/test_affichage_v491.gd:64-77`) | Aligner le helper sur `current_pv` et tester une entité réelle ; documenter tout changement du contrat d'un tick |

---

## 13. Propositions hiérarchisées et critères d'acceptation

### P0 — Intégrité et budgets avant équilibrage global

1. **Unifier les effets réels et affichés** : projections Tank, invocations, colonnes de sorts, recettes.
   - **Acceptation** : 100 % des sorts cibles ont un profil parsé couvert par test ; les PA/PM/PV/Force/Défense affichés des invocations correspondent au moteur ; 100 % des recettes produisent un objet sourcé non vide.
2. **Budgéter les DoT et leurs multiplicateurs**.
   - **Acceptation** : sur cible témoin survivant à tous les ticks, total DoT/PA dans la bande 1,5–2× du direct équivalent ; aucun sort à 2 PA ne retire >35 % des PV d'un mob normal de même niveau sans combo de placement ; non-cumul des statuts et purges toujours fonctionnels.
3. **Rendre les collisions Tank explicites puis mesurer**.
   - **Acceptation** : texte/profil/collision identiques ; écart de taux de victoire entre le Tank et les autres classes en terrain ouvert ≤ 15 points après réglage ; aucun effet non documenté dans les trois sorts cités.

### P1 — Progression, spécialisations et modes

4. **Corriger reset de vocation et allocation automatique**.
   - **Acceptation** : après reset, soit vocation retirée, soit voie principale ≥4 ; sorts exclusifs et renfort impossibles si invariant non satisfait ; zéro point auto hors build.
5. **Encoder le creep et les déblocages dans une simulation longue**.
   - **Acceptation** : écart médian ennemi−héro ≤ 15–20 niveaux jusqu'à 90, ou mur assumé avec alternative post-100 documentée ; pas plus de 10 niveaux consécutifs sous 35 % de victoire en Normal ; temps de recrutement solo/duo/trio dans une fourchette de ±20 %.
6. **Rééquilibrer les extrêmes de rangs et les trios**.
   - **Acceptation** : aucun bonus de poison non plafonné ; au moins six identités de trio ; aucune classe obligatoire ; écart de victoire ≤ 15 points dans la matrice.
7. **Normaliser la menace ISO sans uniformiser les cartes**.
   - **Acceptation** : écart médian de victoire ISO/Tactique ≤ 10 points après budget ; relance plafonnée si activée ; familles avec PM et kits conformes à leur fiche.
8. **Mesurer le farm avant de le nerfer**.
   - **Acceptation** : première réalisation récompensée à 100 % ; aucun mode répétable ne dépasse de plus de 25 % la meilleure source de frontière en équipement/heure après décroissance éventuelle ; XP de défaite<10 % du gain horaire d'une victoire.

### P2 — Maintenance et lisibilité

9. **Assainir les courbes des ennemis et la documentation**.
   - **Acceptation** : PV/Attaque/Défense monotones ou exception documentée ; aucun chiffre de documentation contredit par le commit ; commentaires de budgets exacts.
10. **Activer la maîtrise moderne seulement avec sa propre campagne de tests**.
    - **Acceptation** : ancienne sauvegarde préservée, styles historiques non supprimés silencieusement, aucun double bonus ancien/nouveau, effets modernes activés uniquement après validation des six classes.

---

## 14. Feuille de route corrective

| Phase | Contenu | Livrable de validation |
|---|---|---|
| 0. Geler la référence | Conserver le commit, exporter les profils de sorts et définir les cibles de budget | Manifeste des formules, graines et builds de référence |
| 1. Réparer l'intégrité P0 | Recettes, projections, invocations, reset, colonnes et helpers DoT | Tests unitaires S03/S10/S13/S15/S18, zéro fallback silencieux |
| 2. Budgéter le combat | DoT, petits effets, collisions, cumuls poison et résurrection | S01–S05, courbes dégâts/PA et temps de mise à mort par classe |
| 3. Stabiliser la progression | Auto-spells, XP de banc, creep, recrutements et farm | S07/S08/S11/S14, simulation 1→100 |
| 4. Ouvrir les builds | Rangs extrêmes, arbre commun et matrice de trios | S06 et picks de classes dans une fourchette cible |
| 5. Harmoniser ISO et économie | Menace, bestiaire, placement, récompenses répétables | S11/S12, comparaison appariée Tactique/ISO |
| 6. Préparer le moderne | Activation maîtrises, migration et documentation | Tests anciennes/nouvelles sauvegardes, campagne six classes et validation Android |

---

## 15. Scénarios de combat et tests mesurables

Sauf indication contraire : graine fixe, même niveau, même difficulté, même équipement, 30–100 répétitions, IA des deux côtés puis quelques parties manuelles pour valider le placement. Enregistrer victoire, tours, PV restants, morts, dégâts/PA, soins/PA, dégâts subis, durée d'activité des statuts et récompenses/heure.

| ID | Protocole | Mesures et critère d'acceptation |
|---|---|---|
| **S01 — DoT niveau 1** | Six classes solo contre 2 Gobelins niveau 1, Facile, sans équipement. Assassin avec Poison seul puis Lame fatale seule, cible obligée de survivre 3 tours. | Confirmer les 147 fixes et les ratios calculés. Après correction : DoT/PA dans la bande 1,5–2× du direct ; pas de victoire automatique par simple spam. |
| **S02 — Poison niveau 100** | Assassin Venin 7/Alchimiste 5, Poison niveau 10, avec/sans style Empoisonneur, objet Venin et Venin tenace. Cibles Gobelin 100 et Boss Dragon 100. | Relevé attendu avant correction : 444/516 en 3 ticks, 592/688 en 4 selon bonus. Après correction : plafond de part de PV et ratio DoT/direct respectés, y compris Pandémie. |
| **S03 — Tank et murs** | Coup de bouclier niveau 1 en terrain ouvert, contre mur, contre entité ; puis Tremblement de terre et Coup écrasant. | Vérifier projection 1/1/2 et collision 15 au niveau 1. Infobulle = profil = dégâts réels ; comparer temps de mise à mort ouvert/mur. |
| **S04 — Petites valeurs** | Épine et Bénédiction de vie aux niveaux de sort 1, 5, 8, 10, sans puis avec voie. | Avant correction : poison d'Épine 5→14/tick, soit 10→28 sur deux tours ; Bénédiction 21→48 au niveau 10. Chaque écart au ×1,54 nominal est expliqué et budgété. |
| **S05 — Miroir des classes** | Chaque classe solo aux niveaux 1/20/60/100, builds auto et builds manuels, mêmes rencontres. | Taux de victoire, tours, dégâts et soins/PA. Écart maximal visé ≤ 15 points ; chaque classe doit avoir au moins un build viable, pas six builds identiques. |
| **S06 — Matrice des 20 trios** | Toutes les combinaisons de 3 classes aux niveaux 20/60/100, mêmes graines. | Confirmer les 9 trios sans bonus et le max Traque/Meute = 12 %. Après révision : aucune classe obligatoire, écart ≤ 15 points. |
| **S07 — Recrutement et banc** | Progression 1→30 en solo, duo et trio ; journaliser XP des six classes éligibles et des six autres. | Temps de recrutement, écart de niveau à l'entrée, XP des inéligibles. Décision explicite sur le banc ; cadence de recrutement dans ±20 %. |
| **S08 — Longue frontière** | Simulation 1→100 avec victoires/défaites réelles, sans puis avec farm autorisé. | Niveau ennemi et taux de victoire par palier. Vérifier si le plafond 150 arrive vers 81 ; écart médian ≤ 15–20 ou mur documenté avec alternative. |
| **S09 — Courbe ennemie** | Chaque type aux niveaux 1–150, stats effectives et PA/PM, puis combats autour de 15/25/35/45/65. | Zéro recul involontaire de PV ; saut de taux de victoire ≤ 10 points après lissage. |
| **S10 — Intégrité économique** | Validation des 461 recettes et craft de chaque objet aux rangs 1 et 10. | 100 % source exacte, stats de base >0, type/nom/niveau corrects, coût consommé une seule fois. Cas spéciaux Épée du roi et Bouclier du roi légendaire. |
| **S11 — Farm comparé** | Temps simulé égal : frontière, replay facile, mobs Aventure, donjon bas palier. | Objets et puissance d'équipement/heure, or, ressources, XP, taux de victoire sur la frontière avant/après. Première réalisation intégrale ; répétitions dans le plafond choisi. |
| **S12 — Tactique vs ISO apparié** | Mêmes équipes/niveaux/groupes/graines, groupe 2/3/4, solo/duo/trio, avec chaque famille procédurale. | Effectif, PV totaux, PM, danger, distance initiale, taux de victoire. Vérifier ×1,2/×1,6/×1,8 et l'effet des relances ; écart final ≤ 10 points. |
| **S13 — Sylvain et familiers** | Niveaux 1/32/65/100/150, 0→3 familiers, arbre seul puis relais de soin. | PA/PM affichés = moteur ; EHP et dégâts des familiers, part des dégâts/soins équipe, survie relative aux mobs. |
| **S14 — Auto-spells** | Niveau 100, build de 10 sorts dont plusieurs utilitaires, allocation automatique puis inspection de chaque point. | Zéro point sur sort inactif ; comparaison du niveau moyen des sorts actifs à une allocation manuelle. |
| **S15 — Reset de vocation** | Voie rang 4 + vocation, achats de rangs, puis reset ; contrôle sorts, renfort et points. | Vocation retirée ou voie ≥ 4 conservée ; aucun sort exclusif/renfort avec invariant violé ; points recalculés exactement. |
| **S16 — Migration ancienne/nouvelle** | Sauvegardes avec styles, voies et maîtrises historiques, puis activation moderne. | Aucune perte de bonus historique non annoncée, aucun double bonus, choix de build isolés. |
| **S17 — Difficulté et boss** | Les 4 difficultés, boss à 100/50/1 % PV, tours 13/14/15, Tactique puis ISO. | Mesurer la furie du boss (+30 %/+1 PA/+1 PM), la montée des dégâts après le tour 14 (+10 %/tour) et la régénération ; temps de mise à mort et tours médians bornés. |
| **S18 — Fonction utilitaire DoT / UI** | Entité réelle créée par `_base_entity` puis enrichie de ses stats, poison de plusieurs durées, PV courants variables ; comparaison avec les tests synthétiques existants. | Alerte fatale basée sur `current_pv`, pas sur une clé absente ; aperçu d'un tick conforme au commentaire, ou nouveau contrat de total sur les tours restants explicitement documenté et testé. |

### Tests Godot existants à réutiliser

Les protocoles doivent s'appuyer sur `tests/test_phase5_catalog.gd`, `tests/audit_spell_scaling.gd`, `tests/sim_balance.gd`, `tests/sim_difficulte.gd`, `tests/sim_progression.gd`, `tests/test_xp_pacing.gd`, `tests/test_iso_combat.gd` et les tests de voies/talents déjà présents. Ils sont **inventoriés, non exécutés** dans cet audit. Les simulations actuelles limitées à trois classes (Tank/Mage/Heal ou Tank/Assassin/Mage par défaut) devront être paramétrées pour couvrir les six classes cibles et les builds de vocation.

---

## 16. Faits établis versus hypothèses restantes

### Faits établis sans exécution runtime

- Le nouveau domaine de maîtrise est stocké mais non activé ; les systèmes historiques sont ceux du combat.
- Les six classes ont des kits et des rôles distincts, avec 522 sorts au total et 12 sorts exclusifs par classe cible.
- Les DoT sont fixes et le Poison initial est très efficient par PA ; les projections Tank et les cumuls poison sont réels dans le code.
- Deux recettes sont sans source et produisent un fallback vide.
- Les TXT d'invocation ne pilotent pas le moteur ; plusieurs fiches PA/PM sont fausses.
- Le reset de vocation viole l'invariant de rang ; l'allocation automatique dépense hors build.
- Les 12 classes reçoivent de l'XP de banc, y compris hors roster limité.
- L'ISO modifie effectif, PV, PM, bestiaire, zones, placement et récompenses.
- Neuf trios sur vingt n'ont aucun bonus ; les deux bonus de trio cibles incluent le Chasseur.

### Hypothèses à valider en priorité

1. Taux de victoire et temps de mise à mort réels du Poison, du Tank contre murs et des builds de vocation extrêmes.
2. Mur de difficulté réel lié au creep et position du plafond 150 dans une partie normale.
3. Dominance du solo carry, des rejouables, des mobs Aventure et des donjons répétables en récompenses/heure.
4. Impact des rechargements abusifs par relance ISO et des défaites sans recul.
5. Pertinence de l'auto-équipement par classe et uniformisation causée par l'arbre commun.
6. Survie relative des invocations jusqu'au niveau 150 et contribution réelle de l'arbre relais.

**Recommandation finale** : traiter A01–A04 comme un lot d'intégrité et de budget avant toute modification globale des six classes. Les identités actuelles sont assez fortes pour être conservées ; les corrections doivent rendre leurs coûts lisibles et mesurables plutôt que réinventer les mécaniques.
